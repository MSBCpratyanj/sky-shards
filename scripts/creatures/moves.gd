extends Node3D
## Everything that creatures do to others: attacks, abilities, and what these look like. The numbers
## are in data/species.json ("primary", "secondary", "special").
##
## A move begins with a pose; the harm comes `wait` seconds later, so it can be seen and dodged.
## Balls, circles, beams and clouds come from small pools and are never made during play.

signal struck(at: Vector3)

const Species = preload("res://scripts/creatures/species.gd")
const Gfx = preload("res://scripts/core/gfx.gd")
const Modes = preload("res://scripts/saves/modes.gd")

const TO_PLAYER := 0.42 ## wild ones do this much of their harm to people
const TO_MOUNT := 0.7
const COLORS := { "poison": "b56be0", "burn": "ff9a3d", "shock": "6ff4ff", "acid": "ffc93d", "root": "7fbf5a", "heal": "8dffb0" }

var _m: Node3D
var _player: CharacterBody3D
var _building: Node3D
var _world: Node3D
var _waiting: Array[Dictionary] = [] # moves that have begun
var _balls: Array[Dictionary] = []
var _circles: Array[Dictionary] = []
var _beams: Array[Dictionary] = []
var _clouds: Array[Dictionary] = []
var _marks: Array[MeshInstance3D] = []
var _marks_left := 0.0


func setup(manager: Node3D, player: CharacterBody3D, building: Node3D, world: Node3D) -> void:
	_m = manager
	_player = player
	_building = building
	_world = world


func _ready() -> void:
	var sphere := SphereMesh.new()
	sphere.radius = 0.5
	sphere.height = 1.0
	sphere.radial_segments = 16
	sphere.rings = 8
	for i in 18:
		_balls.append({ "node": _part(sphere, "fx_orb"), "on": false })
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	quad.orientation = PlaneMesh.FACE_Y
	for i in 14:
		_circles.append({ "node": _part(quad, "fx_area"), "on": false })
	for i in 10:
		_beams.append({ "node": _part(ImmediateMesh.new(), "fx_beam"), "on": false })
	for i in 6:
		_clouds.append({ "node": _make_cloud(), "on": false })
	for i in 24:
		var mark := _part(sphere, "fx_orb")
		(mark.material_override as ShaderMaterial).render_priority = 5
		_marks.append(mark)


func _part(mesh: Mesh, shader: String) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/effects/%s.gdshader" % shader)
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.top_level = true
	node.visible = false
	add_child(node)
	return node


func _make_cloud() -> GPUParticles3D:
	var puffs := GPUParticles3D.new()
	puffs.amount = 26
	puffs.lifetime = 2.6
	puffs.emitting = false
	puffs.top_level = true
	var way := ParticleProcessMaterial.new()
	way.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	way.emission_sphere_radius = 1.0
	way.gravity = Vector3(0, 0.15, 0)
	way.initial_velocity_max = 0.4
	way.spread = 180.0
	way.angle_max = 360.0
	way.scale_min = 0.7
	way.scale_max = 1.3
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.25, 0.7, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.42), Color(1, 1, 1, 0.34), Color(1, 1, 1, 0)])
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	way.color_ramp = ramp
	puffs.process_material = way
	var quad := QuadMesh.new()
	quad.size = Vector2(1.9, 1.9)
	puffs.draw_pass_1 = quad
	var look := ShaderMaterial.new()
	look.shader = load("res://shaders/effects/fx_puff.gdshader")
	puffs.material_override = look
	puffs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(puffs)
	return puffs


# --- Beginning a move -------------------------------------------------------

## Whether a special is meant for fighting.
func fights(move: Dictionary) -> bool:
	return move.has("power") or move.get("ability", "") in ["roots", "chain", "cloud"]


func color_of(move: Dictionary) -> Color:
	return Color.html(move.get("color", COLORS.get(move.get("does", ""), "ffd9a0")))


## `target` is a creature, the player, or with a rider the place that is aimed at (Vector3).
func begin(c: Node3D, kind: String, target: Variant, warning := 0.0) -> bool:
	var move: Dictionary = c.info[kind]
	if c.cool[kind] > 0.0 or c.r.stamina < float(move.get("cost", 0)):
		return false
	c.cool[kind] = float(move["pause"])
	c.r.stamina -= float(move.get("cost", 0)) * (_m.companions.stamina_factor(c.r) if _m.companions and c.r.tamed else 1.0)
	var wait := float(move.get("wait", 0.28)) + warning
	if c.rig:
		c.rig.act(move["move"], wait)
	_waiting.append({ "c": c, "kind": kind, "move": move, "target": target, "left": wait })
	if warning > 0.2 and c.hostile() and (move.get("shape", "") == "area" or move.get("ability", "") in ["quake", "roots", "discharge", "cloud"]):
		_circle(c.floor_point(), float(move["reach"]) + c.radius(), color_of(move), wait, true, c)
	return true


## For pictures and tests: how many moves are under way.
func waiting() -> int:
	return _waiting.size()


func _physics_process(delta: float) -> void:
	for entry: Dictionary in _waiting.duplicate():
		entry["left"] -= delta
		if entry["left"] <= 0.0:
			_waiting.erase(entry)
			if is_instance_valid(entry["c"]) and entry["c"].alive() and not entry["c"].dazed():
				_carry_out(entry["c"], entry["kind"], entry["move"], entry["target"])
	_move_balls(delta)
	_move_circles(delta)
	_move_clouds(delta)
	for beam in _beams:
		if beam["on"]:
			beam["left"] -= delta
			beam["node"].material_override.set_shader_parameter("strength", clampf(beam["left"] / 0.22, 0.0, 1.0))
			if beam["left"] <= 0.0:
				beam["on"] = false
				beam["node"].visible = false
	if _marks_left > 0.0:
		_marks_left -= delta
		if _marks_left <= 0.0:
			for mark in _marks:
				mark.visible = false


func _place_of(target: Variant, c: Node3D) -> Vector3:
	if target is Vector3:
		return target
	if target != null and is_instance_valid(target):
		return target.middle() if target.has_method("middle") else target.global_position + Vector3.UP * 0.9
	return c.middle() + c.ahead() * 8.0


func _carry_out(c: Node3D, kind: String, move: Dictionary, target: Variant) -> void:
	var at := _place_of(target, c)
	var way: Vector3 = at - c.middle()
	var flat: Vector3 = (way * Vector3(1, 0, 1)).normalized() if Vector2(way.x, way.z).length() > 0.2 else c.ahead()
	if kind == "special":
		_ability(c, move, at, flat)
		return
	match move["shape"]:
		"hit":
			_hit(c, move, c.ahead() if c.ridden else flat)
			if c.ridden and move.has("gathers") and c.r.tamed:
				_m.mount_harvests(c, float(move["reach"]))
		"area":
			_area(c, move, c.floor_point())
		"spit":
			_ball(c, move, at)
		"bolt":
			_bolt(c, move, at)
		"dash":
			c.dash(flat, 17.0, float(move["reach"]), move)


# --- Harm -------------------------------------------------------------------

func harm(c: Node3D, victim: Node3D, power: float, does := "") -> void:
	var amount: float = c.r.most("damage") * power
	if victim == _player:
		amount *= TO_PLAYER * (0.5 if _m.guarded > 0.0 else 1.0)
		if _player.take_damage(amount, c.global_position):
			struck.emit(_player.global_position + Vector3.UP)
			_player.afflict(does)
		return
	if not c.r.tamed:
		amount *= TO_MOUNT * Modes.number("friends_harm")
	if victim.hurt(amount, c.global_position, c, does):
		struck.emit(victim.middle())


## Everyone that this creature fights: the player's side against the wild hostile ones.
func foes_of(c: Node3D, at: Vector3, reach: float) -> Array[Node3D]:
	var list: Array[Node3D] = []
	for other: Node3D in _m.around(at, reach + 2.0):
		if other == c or not other.alive() or other.buried and not other.ridden:
			continue
		if other.middle().distance_to(at) > reach + other.radius() + 0.6:
			continue
		if c.r.tamed:
			if other.r.tamed or not other.hostile() and other.foe != c:
				continue
			if other.dazed() and other != c.order: # nobody disturbs a creature that is being tamed
				continue
		elif not other.r.tamed and not other.r.species in c.info.get("prey", []):
			continue
		list.append(other)
	if not c.r.tamed and _player.mount == null and _m.can_be_hurt(_player) and (_player.global_position + Vector3.UP * 0.9).distance_to(at) < reach + 0.9:
		list.append(_player)
	return list


func _hit(c: Node3D, move: Dictionary, way: Vector3) -> void:
	var reach: float = float(move["reach"]) + c.radius() * 0.5
	var any := false
	for victim in foes_of(c, c.middle(), reach):
		var to: Vector3 = (victim.global_position - c.global_position) * Vector3(1, 0, 1)
		if to.length() > 1.2 + c.radius() and to.normalized().dot(way) < 0.35:
			continue
		harm(c, victim, float(move["power"]), move.get("does", ""))
		any = true
	if not any and c.hostile():
		c.taming.missed()


func _area(c: Node3D, move: Dictionary, at: Vector3) -> void:
	var reach: float = float(move["reach"]) + c.radius()
	_circle(at, reach, color_of(move), 0.5, false)
	_m.dust.emit(at, false)
	var any := false
	for victim in foes_of(c, at + Vector3.UP * 0.6, reach):
		harm(c, victim, float(move["power"]), move.get("does", ""))
		any = true
	if not any and c.hostile():
		c.taming.missed()
	if move.get("mines", false) and c.ridden:
		for body: Node3D in _m.harvests_near(at, reach):
			if body.get_meta("resource", "") in ["stone", "crystal"]:
				_building.harvest(body, Vector3.INF, 1.25)


## Called all through a dash: everyone it touches, once.
func dash_hits(c: Node3D, move: Dictionary, already: Array) -> void:
	for victim in foes_of(c, c.middle() + c.ahead() * c.radius(), 1.1 + c.radius() * 0.5):
		if victim not in already:
			already.append(victim)
			harm(c, victim, float(move.get("power", 1.0)), move.get("does", ""))
	if move.get("mines", false) and c.ridden:
		for body: Node3D in _m.harvests_near(c.global_position + c.ahead() * (c.radius() + 0.6), 1.7):
			if body.get_meta("resource", "") in ["stone", "crystal"]:
				_building.harvest(body, Vector3.INF, 1.25)


# --- Balls ------------------------------------------------------------------

func _ball(c: Node3D, move: Dictionary, at: Vector3) -> void:
	for ball in _balls:
		if ball["on"]:
			continue
		var from: Vector3 = c.mouth()
		var way := at - from
		var speed := 17.0
		var time := clampf(way.length() / speed, 0.15, 1.6)
		ball.merge({ "on": true, "c": c, "move": move, "left": 2.4, "speed": way / time + Vector3.UP * 4.5 * time, "from": from }, true)
		var node: MeshInstance3D = ball["node"]
		node.global_position = from
		node.scale = Vector3.ONE * 0.45
		node.material_override.set_shader_parameter("color", color_of(move))
		node.visible = true
		return


func _move_balls(delta: float) -> void:
	var space := get_world_3d().direct_space_state
	for ball in _balls:
		if not ball["on"]:
			continue
		var node: MeshInstance3D = ball["node"]
		ball["left"] -= delta
		ball["speed"].y -= 9.0 * delta
		var to: Vector3 = node.global_position + ball["speed"] * delta
		var c: Variant = ball["c"]
		var over: bool = ball["left"] <= 0.0 or not is_instance_valid(c)
		if not over:
			var ray := PhysicsRayQueryParameters3D.create(node.global_position, to, 1, [_player.get_rid()])
			var hit := space.intersect_ray(ray)
			if not hit.is_empty():
				to = hit["position"]
				over = true
			elif not foes_of(c, to, 0.35).is_empty():
				over = true
		node.global_position = to
		if over:
			ball["on"] = false
			node.visible = false
			if is_instance_valid(c):
				var move: Dictionary = ball["move"]
				_circle(to + Vector3.UP * 0.1, 1.6, color_of(move), 0.35, false)
				struck.emit(to)
				for victim in foes_of(c, to, 1.3):
					harm(c, victim, float(move["power"]), move.get("does", ""))
				if move.has("pool"):
					_cloud(c, to, float(move["pool"]), 5.0, 0.15, move)


# --- Beams ------------------------------------------------------------------

func _bolt(c: Node3D, move: Dictionary, at: Vector3) -> void:
	var from: Vector3 = c.mouth()
	var reach := float(move["reach"])
	var way := (at - from).normalized()
	var best: Node3D = null
	var least := 0.80
	for victim in foes_of(c, c.middle(), reach):
		var to: Vector3 = (victim.middle() if victim != _player else _player.global_position + Vector3.UP) - from
		if to.length() < reach + 1.0 and to.normalized().dot(way) > least:
			least = to.normalized().dot(way)
			best = victim
	# The beam was aimed when it began; whoever moved away from there is not hit.
	if best == _player and _player.velocity.length() > 4.0 and randf() < 0.65:
		best = null
		if c.hostile():
			c.taming.missed()
	var end: Vector3 = (best.middle() if best != _player else _player.global_position + Vector3.UP) if best else from + way * minf(reach, (at - from).length() + 0.5)
	beam(from, end, color_of(move))
	if best:
		harm(c, best, float(move["power"]), move.get("does", ""))


func beam(from: Vector3, to: Vector3, color: Color, straight := false) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	for entry in _beams:
		if entry["on"]:
			continue
		entry["on"] = true
		entry["left"] = 0.32
		var node: MeshInstance3D = entry["node"]
		node.global_transform = Transform3D.IDENTITY
		node.material_override.set_shader_parameter("color", color)
		node.material_override.set_shader_parameter("strength", 1.0)
		node.visible = true
		var mesh: ImmediateMesh = node.mesh
		mesh.clear_surfaces()
		mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		var length := from.distance_to(to)
		var count := clampi(ceili(length / 0.7), 2, 26)
		var across := (to - from).cross(camera.global_position - from).normalized()
		var up := (to - from).cross(across).normalized()
		for i in count + 1:
			var t := float(i) / count
			var swing := sin(t * PI) * minf(length * 0.10, 0.6) * (0.0 if straight else 1.0)
			var p := from.lerp(to, t) + (across * randf_range(-1, 1) + up * randf_range(-1, 1)) * swing
			for s: float in [-1.0, 1.0]:
				mesh.surface_set_uv(Vector2(t, 0.5 + s * 0.5))
				mesh.surface_add_vertex(p + across * s * 0.16)
		mesh.surface_end()
		return


# --- Circles and clouds -----------------------------------------------------

func _circle(at: Vector3, reach: float, color: Color, seconds: float, warning: bool, with: Node3D = null) -> void:
	for circle in _circles:
		if circle["on"]:
			continue
		circle.merge({ "on": true, "time": 0.0, "length": seconds, "warning": warning, "with": with }, true)
		var node: MeshInstance3D = circle["node"]
		node.global_position = at + Vector3.UP * 0.14
		node.scale = Vector3(reach, 1.0, reach)
		node.material_override.set_shader_parameter("color", color)
		node.visible = true
		return


func _move_circles(delta: float) -> void:
	for circle in _circles:
		if not circle["on"]:
			continue
		circle["time"] += delta
		var t: float = circle["time"] / circle["length"]
		var node: MeshInstance3D = circle["node"]
		if t >= 1.0:
			circle["on"] = false
			node.visible = false
			continue
		if circle["with"] != null and is_instance_valid(circle["with"]):
			node.global_position = circle["with"].floor_point() + Vector3.UP * 0.14
		node.material_override.set_shader_parameter("fill", maxf(t, 0.01) if circle["warning"] else 0.0)
		node.material_override.set_shader_parameter("wave", 0.0 if circle["warning"] else maxf(t, 0.01))


func _cloud(c: Node3D, at: Vector3, reach: float, seconds: float, power: float, move: Dictionary) -> void:
	for cloud in _clouds:
		if cloud["on"]:
			continue
		cloud.merge({ "on": true, "c": c, "left": seconds, "reach": reach, "power": power, "move": move, "next": 0.0, "at": at }, true)
		var puffs: GPUParticles3D = cloud["node"]
		puffs.global_position = at + Vector3.UP * 0.7
		var way: ParticleProcessMaterial = puffs.process_material
		way.emission_sphere_radius = reach * 0.75
		way.color = color_of(move)
		puffs.visibility_aabb = AABB(Vector3.ONE * -reach * 1.5, Vector3.ONE * reach * 3.0)
		puffs.amount_ratio = clampf(reach / 5.0, 0.35, 1.0)
		puffs.emitting = true
		return


func _move_clouds(delta: float) -> void:
	for cloud in _clouds:
		if not cloud["on"]:
			continue
		cloud["left"] -= delta
		cloud["next"] -= delta
		if cloud["left"] < 1.5:
			cloud["node"].emitting = false
		if cloud["left"] <= 0.0 or not is_instance_valid(cloud["c"]):
			cloud["on"] = false
			cloud["node"].emitting = false
			continue
		if cloud["next"] <= 0.0:
			cloud["next"] = 0.8
			for victim in foes_of(cloud["c"], cloud["at"] + Vector3.UP * 0.6, cloud["reach"]):
				harm(cloud["c"], victim, cloud["power"], cloud["move"].get("does", ""))


# --- Abilities --------------------------------------------------------------

func _ability(c: Node3D, move: Dictionary, at: Vector3, way: Vector3) -> void:
	var reach := float(move.get("reach", 0.0))
	var color := color_of(move)
	var here: Vector3 = c.floor_point()
	match move["ability"]:
		"dash", "charge":
			if c.ridden:
				way = c.ahead()
			c.dash(way, float(move["speed"]), reach, move)
			if move["ability"] == "dash":
				beam(c.middle(), c.middle() + way * reach, color, true)
		"roll", "twin":
			_hit(c, move, c.ahead() if c.ridden else way)
			struck.emit(c.mouth())
		"cloud":
			_cloud(c, here, reach, float(move["lasts"]), float(move["power"]), move)
			_circle(here, reach, color, 0.6, false)
		"roots":
			_circle(here, reach + c.radius(), color, 0.6, false)
			for victim in foes_of(c, here + Vector3.UP * 0.6, reach + c.radius()):
				harm(c, victim, float(move["power"]), "root")
				_m.dust.emit(victim.global_position, false)
				_m.leaves.emit(victim.global_position + Vector3.UP * 0.4)
		"quake":
			_player.shake(0.5)
			_area(c, move, here)
			for i in 6:
				_m.crumbled.emit(here + Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 6.0) * reach * 0.6)
		"discharge":
			_area(c, move, here)
			for i in 7:
				var out := Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 7.0 + randf()) * reach * randf_range(0.6, 1.0)
				beam(c.middle() + Vector3.UP * 0.5, here + out + Vector3.UP * randf_range(0.0, 1.2), color)
			c.taming.discharged()
		"chain":
			var from: Vector3 = c.mouth()
			var hit := []
			for i in int(move["jumps"]):
				var next: Node3D = null
				for victim in foes_of(c, from if i > 0 else c.middle(), reach if i == 0 else 9.0):
					if victim not in hit and (next == null or victim.global_position.distance_to(from) < next.global_position.distance_to(from)):
						next = victim
				if next == null:
					break
				var to: Vector3 = next.middle() if next != _player else _player.global_position + Vector3.UP
				beam(from, to, color)
				harm(c, next, float(move["power"]) * pow(0.8, i), "shock")
				hit.append(next)
				from = to
			if hit.is_empty():
				beam(from, from + way * 12.0 + Vector3.UP * 2.0, color)
		"dive":
			if c.ridden:
				_player.riding.dive()
			else:
				c.throw(Vector3.UP * 7.0)
				c.dash(way, 15.0, minf(c._flat(at), 10.0), move)
		"leap":
			if c.ridden:
				_player.riding.leap(float(move["height"]), float(move["ahead"]))
			else:
				c.throw(way * 5.0 + Vector3.UP * 7.0)
		"updraft":
			_m.leaves.emit(c.middle())
			if c.ridden:
				_player.riding.rush(1.7, 4.0, 5.0)
		"tailwind":
			_m.leaves.emit(c.middle())
			c.afflict("tailwind", 8.0)
			if c.ridden:
				_player.riding.rush(1.25, 8.0, 0.0)
		"burrow":
			c.buried = not c.buried and c.ridden # by itself it is under already, and bursts out
			_m.crumbled.emit(here)
			if not c.buried:
				_area(c, move, here)
				_player.shake(0.3)
		"lantern":
			c.lantern = not c.lantern
			if c.lantern:
				_m.loved.emit(c.middle())
		"guard":
			_circle(here, reach, Color("ffd6f2"), 0.8, false)
			_m.guarded = 12.0
			for friend in _friends_near(here, reach):
				friend.afflict("guard", 12.0)
		"heal":
			_circle(here, reach, Color.html(COLORS["heal"]), 1.0, false)
			mend_around(c, reach, 0.35)
			if _player.global_position.distance_to(here) < reach + 2.0:
				_player.heal(45.0)
		"feast":
			_circle(here, reach, Color("ffcf5a"), 1.0, false)
			for friend in _friends_near(here, reach):
				friend.r.hunger = minf(friend.r.hunger + 45.0, 100.0)
				friend.r.happiness = minf(friend.r.happiness + 20.0, 100.0)
				friend.cheer(1.5)
				_m.loved.emit(friend.middle())
			_player.heal(15.0)
		"bloom":
			_circle(here, reach, Color("8dffb0"), 1.0, false)
			var count := 0
			for bush in _m.bushes_near(here, reach):
				if not bush.ripe():
					bush.pick(0.0)
					count += 1
				_m.leaves.emit(bush.global_position + Vector3.UP * 0.5)
			_m.message.emit("%d bushes are ripe again" % count if count > 0 else "There is nothing to ripen here")
		"harvest":
			_circle(here, reach, Color("ffb45c"), 1.0, false)
			var picked := 0
			for bush in _m.bushes_near(here, reach):
				if bush.ripe():
					_building.harvest(bush, Vector3.INF, 1.5)
					picked += 1
			var back: int = _world.regrow_near(here, reach, 3)
			_m.message.emit("%d bushes picked, %d plants grown back" % [picked, back])
		"timber":
			_area(c, { "reach": reach * 0.5, "power": 1.0 }, here)
			var felled := 0
			for body: Node3D in _m.harvests_near(here, reach):
				if body.get_meta("resource", "") == "wood" and not body.has_method("ripe") and felled < 5:
					_building.harvest(body, Vector3.INF, 1.5)
					felled += 1
			if felled == 0:
				_m.message.emit("There are no trees within reach")
		"sense":
			_circle(here, 12.0, Color("c08cff"), 1.0, false)
			_show_crystals(c, here, reach * (2.0 if _m.masters(c, "deep_sense") else 1.0))


func _friends_near(at: Vector3, reach: float) -> Array[Node3D]:
	var list: Array[Node3D] = []
	for friend: Node3D in _m.friends():
		if friend.alive() and friend.global_position.distance_to(at) < reach + friend.radius():
			list.append(friend)
	return list


func mend_around(c: Node3D, reach: float, part: float) -> void:
	for friend in _friends_near(c.global_position, reach):
		if friend.r.health < friend.r.most("health") - 1.0:
			_m.deed(c, "heal", minf(part, 1.0 - friend.r.health / friend.r.most("health")))
			friend.r.health = minf(friend.r.health + friend.r.most("health") * part, friend.r.most("health"))
			beam(c.middle(), friend.middle(), Color.html(COLORS["heal"]), true)


## Lights over the crystals, seen through everything.
func _show_crystals(c: Node3D, at: Vector3, reach: float) -> void:
	var found: Array = _m.harvests_near(at, reach).filter(func(b: Node3D) -> bool: return b.get_meta("resource", "") == "crystal")
	found.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.global_position.distance_to(at) < b.global_position.distance_to(at))
	var spots: Array[Vector3] = []
	var fresh := 0
	for body: Node3D in found:
		spots.append(body.global_position + Vector3.UP * 1.6)
		if not body.has_meta("sensed"):
			body.set_meta("sensed", true)
			fresh += 1
	_m.deed(c, "sense", fresh)
	var stones: Array[Vector3] = []
	if _m.masters(c, "deep_sense"):
		stones = _m.companions.stones_here()
	show_marks(spots, Color("c08cff"), 14.0, stones)
	_m.message.emit("%d crystals nearby" % found.size() + (", and %d marker stones" % stones.size() if not stones.is_empty() else ""))


## Lights at these places, seen through everything; `others` are cyan.
func show_marks(at: Array[Vector3], color: Color, seconds: float, others: Array[Vector3] = []) -> void:
	var spots := others + at
	for i in _marks.size():
		_marks[i].visible = i < spots.size()
		if i < spots.size():
			_marks[i].global_position = spots[i]
			_marks[i].scale = Vector3.ONE * 0.55
			var material: ShaderMaterial = _marks[i].material_override
			material.shader = _through()
			material.set_shader_parameter("color", color if i >= others.size() else Color("5ff2e6"))
	_marks_left = seconds


static var _seen_through: Shader

static func _through() -> Shader:
	if _seen_through == null:
		_seen_through = Shader.new()
		_seen_through.code = load("res://shaders/effects/fx_orb.gdshader").code.replace("shadows_disabled;", "shadows_disabled, depth_test_disabled;")
	return _seen_through
