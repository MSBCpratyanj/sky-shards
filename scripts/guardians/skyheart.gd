extends "res://scripts/guardians/encounter.gd"
## The Fifth Voice, the last guardian. It hovers over the broken spire and asks once more what each
## island asked: care, a hard place, quiet, order, the right moment. Everything happens with lights and
## marks on open ground, so it works among trees, rocks and buildings and touches none of them.

const VOICES := ["grove", "quarry", "marsh", "hollow", "storm"]
const TINTS: Array[Color] = [Color(0.50, 1.0, 0.50), Color(1.0, 0.66, 0.25), Color(0.30, 0.95, 0.90), Color(0.75, 0.50, 1.0), Color(0.55, 0.75, 1.0)]
const ARM := 0.28 ## half the width of the arm of light
const TOUCH := 2.0 ## how near one has to come to a light

var voice := -1 ## which island it speaks for
var lights: Array[Dictionary] = [] ## at, on, done, work, mark, node, number, left
var order: Array[int] = []
var showing := false
var places: Array[Vector2] = [] ## open ground that can be reached
var _rest := 0.0
var _wait := 0.0
var _turning := 0.0
var _showed := 0
var _next := 0
var _angle := 0.0
var _arm: Dictionary = {}
var _wall: MeshInstance3D
var _stuck := 0.0
var _bow := 0.0
var _nodes: Array[Node3D] = []


func prepare() -> void:
	_find_places()
	for i in 5:
		var node := Node3D.new()
		var gem := add_mesh(Ruin.gem(0.62, 0.20, TINTS[i]), node, false)
		gem.name = "Gem"
		var halo := _flyer("orb")
		halo.reparent(node, false)
		halo.visible = true
		halo.scale = Vector3.ONE * 1.8
		halo.name = "Halo"
		var ray := MeshInstance3D.new() # stands over grass and bushes
		ray.mesh = _ray()
		ray.name = "Ray"
		ray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ray.material_override = halo.material_override.duplicate()
		ray.material_override.shader = load("res://shaders/effects/fx_beam.gdshader")
		node.add_child(ray)
		node.visible = false
		add_child(node)
		_nodes.append(node)
	_wall = MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(1, 1)
	_wall.mesh = quad
	var look := ShaderMaterial.new()
	look.shader = load("res://shaders/effects/fx_beam.gdshader")
	look.set_shader_parameter("color", TINTS[3])
	_wall.material_override = look
	_wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_wall.visible = false
	add_child(_wall)
	high = home.y - marks.ground(spot)


## Open ground: even, under the sky, with room to stand and not walled in.
func _find_places() -> void:
	var space := get_world_3d().direct_space_state
	var shape := CapsuleShape3D.new()
	shape.radius = 0.75
	shape.height = 1.9
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = 1
	query.exclude = [main.player.get_rid()]
	var world: Node = main.world
	for ring in 3:
		var reach: float = [0.52, 0.74, 0.98][ring] * radius
		for i in 16:
			var at := Vector2.from_angle(TAU * (i + 0.5 * ring) / 16.0) * reach
			if not marks.has_ground(at):
				continue
			var y := marks.ground(at)
			var steep := maxf(absf(marks.ground(at + Vector2(0.8, 0)) - marks.ground(at - Vector2(0.8, 0))), absf(marks.ground(at + Vector2(0, 0.8)) - marks.ground(at - Vector2(0, 0.8))))
			if steep > 0.9:
				continue
			var there := to_global(Vector3(at.x, y, at.y))
			var flat := Vector2(there.x, there.z)
			if world and (flat.length() > world.home_rim(flat.angle()) - 1.5 or absf(world.ground_height(there.x, there.z) - there.y) > 0.5):
				continue # over the edge, or a floor or a roof and not the ground
			query.transform.origin = there + Vector3.UP * 1.45
			if space.intersect_shape(query, 1).is_empty():
				places.append(at)
	if places.size() < 5: # everything is built over: then wherever there is ground
		for i in 12:
			var at := Vector2.from_angle(TAU * i / 12.0) * radius * (0.7 if i % 2 == 0 else 1.05)
			if marks.has_ground(at) and marks.ground(at) < 1.5:
				places.append(at)
	if places.is_empty():
		places.append(Vector2(0, -radius * 0.7))


## `count` places far from each other, the first one not too far from the player.
func _pick(count: int) -> Array[Vector2]:
	var chosen: Array[Vector2] = []
	var left := places.duplicate()
	left.shuffle()
	while chosen.size() < count and not left.is_empty():
		var best := 0
		var most := -INF
		for i in left.size():
			var worth := randf()
			if chosen.is_empty():
				worth -= absf(here().distance_to(left[i]) - 4.0) * 0.5
			else:
				var near := INF
				for other in chosen:
					near = minf(near, other.distance_to(left[i]))
				worth += minf(near, 7.0)
			if worth > most:
				most = worth
				best = i
		chosen.append(left[best])
		left.remove_at(best)
	return chosen


func begin() -> void:
	say("begin")
	_rest = 1.5


func play(delta: float) -> void:
	_float(delta)
	pose.strike = move_toward(pose.strike, 0.0, delta * 1.4)
	pose.stagger = move_toward(pose.stagger, 0.0, delta * 0.8)
	if _rest > 0.0:
		_rest -= delta
		pose.wind = move_toward(pose.wind, 0.0, delta)
		if _rest <= 0.0:
			if voice >= 4:
				calm = 1.0
			else:
				_begin_voice(voice + 1)
		return
	title(info["voices"][voice])
	_wait -= delta * (0.7 if gentle else 1.0)
	_stuck += delta
	match VOICES[voice]:
		"grove": _care(delta)
		"quarry": _blocks(delta)
		"marsh": _quiet(delta)
		"hollow": _count(delta)
		"storm": _moment(delta)
	var done := lights.filter(func(light: Dictionary) -> bool: return light["done"]).size()
	calm = minf((voice + float(done) / maxi(lights.size(), 1)) / 5.0, 0.99)
	if step == "play" and done == lights.size():
		_end_voice()
	elif _stuck > 25.0: # perhaps one cannot get there: other places
		_stuck = 0.0
		_move_lights()


## It keeps to the far side of the court, over everything that stands there and beside the frame of
## the spire.
func _float(delta: float) -> void:
	var angle := spot.angle() if spot.length() > 0.5 else here().angle() + PI * 0.8
	if here().length() > 1.0:
		angle = rotate_toward(angle, here().angle() + PI * 0.8, delta * 0.25)
	spot = Vector2.from_angle(angle) * lerpf(spot.length(), radius * 0.92, minf(delta * 0.8, 1.0))
	high = lerpf(high, float(info["height"]) - marks.ground(spot), minf(delta * 0.8, 1.0))
	turn_to(here(), 1.5, delta)


func _begin_voice(next: int) -> void:
	voice = next
	_stuck = 0.0
	lights.clear()
	var count: int = int((info["lights_gentle"] if gentle else info["lights"])[voice])
	for at in _pick(count):
		lights.append({ "at": at, "on": true, "done": false, "work": 0.0, "mark": null, "flash": 0.0, "left": 0.0, "home": at })
	_wait = 2.2
	marks.wave(spot, 8.0, radius + 3.0, TINTS[voice])
	say("voice_%d" % voice, true)
	match VOICES[voice]:
		"quarry":
			for light in lights:
				light["mark"] = marks.spot(light["at"], info["stone_reach"], TINTS[1])
		"marsh":
			for light in lights:
				light["mark"] = marks.spot(light["at"], info["pool_reach"], Color(0.72, 0.35, 1.0))
		"hollow":
			order.clear()
			for i in lights.size():
				order.append(i)
			order.shuffle()
			_show()
		"storm":
			for light in lights:
				light["on"] = false
			_wait = 1.0


func _end_voice() -> void:
	for light in lights:
		if light["mark"] != null:
			marks.forget(light["mark"])
			light["mark"] = null
	_drop_arm()
	pose.stagger = 1.0
	main.player.shake(0.25)
	_rest = 2.6
	puff("crystal", spot, high + 3.0)


func _finish_light(light: Dictionary) -> void:
	light["done"] = true
	_stuck = 0.0
	puff("glints", light["at"], 1.0)
	puff("leaves" if voice == 0 else "crystal", light["at"], 1.0)
	marks.wave(light["at"], 5.0, 4.5, TINTS[voice])
	bolt(lift(light["at"], 1.2), lift(spot, high + 3.1), TINTS[voice], true)
	if light["mark"] != null:
		marks.forget(light["mark"])
		light["mark"] = null


func _move_lights() -> void:
	var new := _pick(lights.size())
	for i in mini(new.size(), lights.size()):
		if not lights[i]["done"]:
			lights[i]["at"] = new[i]
			if lights[i]["mark"] != null:
				lights[i]["mark"]["at"] = new[i]


func near(light: Dictionary, reach := TOUCH) -> bool:
	return here().distance_to(light["at"]) < reach and above() < 4.5


# --- The five voices --------------------------------------------------------

## Grove: stay with each light until it has grown. Rings run over the ground: jump.
func _care(delta: float) -> void:
	for light in lights:
		if not light["done"]:
			light["work"] = clampf(light["work"] + (delta / float(info["care_seconds"]) * (1.6 if helpers("farm") > 0 else 1.0) if near(light, 2.4) else -delta * 0.08), 0.0, 1.0)
			if light["work"] >= 1.0:
				_finish_light(light)
	if _ready_in(0.9):
		pass
	if _wait <= 0.0:
		_wait = info["pause"]
		pose.strike = 1.0
		main.player.shake(0.15)
		marks.wave(Vector2.ZERO, info["wave_speed"], radius * 1.35, TINTS[0], info["wave_damage"])


## Quarry: blocks fall where the player stands. Each amber place wants one.
func _blocks(_delta: float) -> void:
	if _ready_in(0.8):
		pass
	if _wait > 0.0:
		return
	_wait = float(info["pause"]) * 0.8
	pose.strike = 1.0
	var warning: float = float(info["warning"]) * (1.35 if gentle else 1.0)
	for i in 3 if helpers("stone") == 0 else 4:
		var at := here() + Vector2.from_angle(randf() * TAU) * (0.0 if i == 0 else randf_range(3.0, 4.5))
		throw_at("stone", Vector3.ZERO, at, info["block_reach"], warning + 0.15 * i, info["block_damage"], TINTS[1], func() -> void:
			if step != "play" or voice != 1:
				return
			for light in lights:
				if not light["done"] and at.distance_to(light["at"]) < float(info["stone_reach"]) + 0.5:
					_finish_light(light))


## Marsh: stand still in the violet water until it is clear. Drops look for whoever makes noise.
func _quiet(delta: float) -> void:
	for light in lights:
		if light["done"]:
			continue
		if near(light, info["pool_reach"]) and noise < 0.35:
			light["work"] += delta / float(info["quiet_seconds"]) * (1.5 if helpers("heal") + helpers("farm") > 0 else 1.0)
			if fmod(time, 0.5) < delta:
				puff("splash", light["at"] + Vector2.from_angle(randf() * TAU), 0.2)
		light["mark"]["color"] = Color(0.72, 0.35, 1.0).lerp(TINTS[2], clampf(light["work"], 0.0, 1.0))
		if light["work"] >= 1.0:
			_finish_light(light)
	if _ready_in(0.8):
		pass
	if _wait > 0.0:
		return
	_wait = float(info["pause"]) * 0.7
	pose.strike = 1.0
	var mouth := lift(spot, high + 3.1)
	for i in 3:
		var at := here() + Vector2.from_angle(randf() * TAU) * 1.2 * i
		if noise < 0.35:
			at = here() + Vector2.from_angle(randf() * TAU) * randf_range(4.0, 6.5)
		throw_at("orb", mouth, at, info["drop_reach"], float(info["warning"]) * (1.35 if gentle else 1.0) + i * 0.2, info["drop_damage"], Color(0.72, 0.35, 1.0))


## Hollow: the lights shine in an order; touch them in the same one. One arm of light goes round.
func _show() -> void:
	showing = true
	_showed = 0
	_next = 0
	_wait = 1.0
	for light in lights:
		light["done"] = false


func _count(delta: float) -> void:
	_sweep(delta)
	if showing:
		if _wait <= 0.0:
			if _showed < order.size():
				var light := lights[order[_showed]]
				light["flash"] = 1.0
				bolt(lift(spot, high + 3.1), lift(light["at"], 1.2), Color(1.0, 0.85, 0.5), true)
				puff("glints", light["at"], 1.2)
				_showed += 1
				_wait = info["count_seconds"]
			else:
				showing = false
				_wait = info["again"]
		return
	for i in lights.size():
		if lights[i]["done"] or not near(lights[i], 1.5):
			lights[i]["left"] = 0.0
			continue
		if i == order[_next]:
			_next += 1
			_finish_light(lights[i])
			_wait = info["again"]
			return
		# Passing by is no answer; standing there is.
		lights[i]["left"] += delta
		if lights[i]["left"] > 0.7:
			lights[i]["left"] = -2.0
			say("wrong", true)
			_show()
			return
	if _wait <= 0.0:
		var before := _next
		_show()
		for i in before: # what was right stays right
			lights[order[i]]["done"] = true
		_next = before
		_showed = before


func _sweep(delta: float) -> void:
	if _arm.is_empty():
		_arm = marks.strip(Vector2.ZERO, Vector2.RIGHT, ARM, 1.0, TINTS[3])
		_arm["stays"] = true
		_arm["warm"] = 0.0
		_angle = here().angle() + PI
	_arm["warm"] = minf(float(_arm["warm"]) + delta / float(info["warning"]), 1.0)
	var on: bool = _arm["warm"] >= 1.0
	if on:
		_angle += float(info["sweep"]) * (0.7 if gentle else 1.0) * delta
	var way := Vector2.from_angle(_angle)
	_arm["from"] = way * 2.4
	_arm["to"] = way * (radius + 1.0)
	_arm["strength"] = 1.0 if on else 0.45
	var length := radius - 1.4
	_wall.visible = on
	var a := lift(way * 2.4, 0.34)
	var b := lift(way * (radius + 1.0), 0.34)
	_wall.position = (a + b) * 0.5
	_wall.basis = Basis(Quaternion(Vector3.RIGHT, (b - a).normalized())).scaled_local(Vector3(length, 0.6, 1))
	if on and beside(here(), _arm["from"], _arm["to"]) < ARM + 0.08 and above() < 0.4:
		hurt(info["sweep_damage"], here() - way.orthogonal())


func _drop_arm() -> void:
	if not _arm.is_empty():
		marks.forget(_arm)
		_arm = {}
	if _wall:
		_wall.visible = false


## Storm: a light sparkles; whoever touches it before the lightning comes has caught it.
func _moment(delta: float) -> void:
	for light in lights:
		if not light["on"]:
			continue
		light["left"] -= delta
		if fmod(time, 0.24) < delta:
			var at := lift(light["at"], 1.2)
			bolt(at + Vector3(randf_range(-0.9, 0.9), 1.5, randf_range(-0.9, 0.9)), at, TINTS[4])
		if near(light):
			light["on"] = false
			marks.forget(light["mark"])
			bolt(lift(spot, high + 3.1), lift(light["at"], 1.2), TINTS[4])
			_finish_light(light)
			_wait = 0.9
		elif light["left"] <= 0.0:
			light["on"] = false
			light["mark"] = null
			for i in 3:
				bolt(lift(spot, high + 3.1), lift(light["at"], 0.1), TINTS[4])
			puff("stone", light["at"])
			strike(light["at"], info["bolt_reach"], info["bolt_damage"], 3.0)
			pose.strike = 1.0
			light["at"] = _pick(1)[0]
			_wait = 1.2
	if _wait <= 0.0 and not lights.any(func(light: Dictionary) -> bool: return light["on"]):
		for light in lights:
			if not light["done"]:
				light["on"] = true
				light["left"] = float(info["lead"]) * (1.35 if gentle else 1.0) + (0.7 if helpers("scout") > 0 else 0.0)
				light["mark"] = marks.circle(light["at"], info["bolt_reach"], light["left"], TINTS[4])
				break


## Winds up in the last moments before it acts.
func _ready_in(seconds: float) -> bool:
	pose.wind = clampf(1.0 - _wait / seconds, 0.0, 1.0) if _wait < seconds else move_toward(pose.wind, 0.0, 0.03)
	return _wait < seconds


# --- Showing ----------------------------------------------------------------

func pose_more(delta: float) -> void:
	_turning += delta * (1.0 + pose.wind * 3.5 + pose.stagger * 2.0)
	pose.extra["turning"] = _turning
	# It rises out of the frame of the spire, and at the end it goes back into it.
	var there := smoothstep(0.0, 1.2, time) if step == "wake" else (1.0 - smoothstep(0.3, 1.0, pose.sleep) if step in ["home", "tired"] else 1.0)
	# Open like a flower it bows, so that one can look into it from below.
	_bow = move_toward(_bow, 1.0 if step == "peace" else 0.0, delta * 0.7)
	var core := Vector3(0, 3.1, 0)
	var straight := body.transform * core
	body.basis = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -0.95 * smoothstep(0.0, 1.0, _bow))
	body.position = straight - body.basis * core
	body.scale = Vector3.ONE * maxf(there, 0.02)
	pose.extra["leader"] = float(voice) if step == "play" and _rest <= 0.0 else -1.0
	for i in _nodes.size():
		var node := _nodes[i]
		var light: Dictionary = lights[i] if i < lights.size() else {}
		node.visible = step == "play" and not light.is_empty() and (light["on"] or light["done"]) and _rest <= 0.0
		if not node.visible:
			continue
		light["flash"] = move_toward(light["flash"], 0.0, delta * 1.2)
		node.position = lift(light["at"], 1.15 + 0.12 * sin(time * 2.0 + i) + (0.5 if light["done"] else 0.0))
		var gem: MeshInstance3D = node.get_node("Gem")
		gem.mesh = Ruin.gem(0.62, 0.20, TINTS[voice])
		gem.rotation.y = time * 1.4 + i
		var size: float = 1.0 + 0.75 * float(light["work"]) + 0.7 * float(light["flash"]) + (0.35 if light["done"] else 0.0)
		gem.scale = Vector3.ONE * size
		var halo: MeshInstance3D = node.get_node("Halo")
		halo.scale = Vector3.ONE * (1.35 + 1.6 * float(light["flash"]) + 0.8 * float(light["done"]))
		var ray: MeshInstance3D = node.get_node("Ray")
		ray.material_override.set_shader_parameter("color", TINTS[voice])
		ray.material_override.set_shader_parameter("strength", 0.9 if light["flash"] > 0.0 else 0.45)
		ray.visible = not light["done"] or light["flash"] > 0.0
		if get_viewport().get_camera_3d():
			var eye := node.to_local(get_viewport().get_camera_3d().global_position)
			ray.basis = Basis(Vector3.UP, atan2(eye.x, eye.z)) * Basis(Vector3.BACK, PI * 0.5)
			ray.position.y = 2.2
		var look: ShaderMaterial = halo.material_override
		look.set_shader_parameter("color", TINTS[voice])
		look.set_shader_parameter("strength", 0.8 if light["done"] or light["flash"] > 0.0 or light["work"] > 0.0 else 0.45)


## An upright ribbon, 5 m high.
static func _ray() -> QuadMesh:
	if _ribbon == null:
		_ribbon = QuadMesh.new()
		_ribbon.size = Vector2(5.0, 0.5)
		_ribbon.orientation = PlaneMesh.FACE_Z
	return _ribbon

static var _ribbon: QuadMesh


func end() -> void:
	_drop_arm()
	lights.clear()


func peace(delta: float) -> void:
	super(delta)
	high = lerpf(high, float(info["height"]) - 1.6 - marks.ground(spot), minf(delta * 1.2, 1.0))
	turn_to(here(), 1.5, delta)
	if fmod(time, 0.5) < delta:
		puff("glints", Vector2.from_angle(randf() * TAU) * radius * randf_range(0.2, 0.8), randf_range(1.0, 4.0))
