extends "res://scripts/bosses/boss.gd"
## Tidecrown: a crab as large as a house that carries a living reef with a drowned palace. Under the shell lies a pearl;
## the shell gapes after a rush, a spin, or while its large claw is stuck in the floor.
## sweep: a claw, then the other. pin: the crusher comes down, the last time it stays stuck. rush: sideways through the
## court. bubbles: they float after the player and lock him up until he breaks them. geysers: water shoots up under him.
## tide (2): walls of water, one stands in the gap. spin (3): in its shell from edge to edge.

const Things = preload("res://scripts/bosses/things.gd")
const Target = preload("res://scripts/bosses/target.gd")

const DEEP := 8.0
const BUBBLE := 0.95 ## its radius
const HELD := 3.2 ## seconds in a bubble for who does nothing
const PUSH := 0.5 ## seconds that each jump or blow takes off that
const WALL := 2.3 ## height of a wall of water

var walls: Array[Dictionary] = [] ## { way, gap (metres from the middle), half, at, on, node, harm, warns }
var bubbles: Array[Dictionary] = [] ## { target, node, age }
var held := 0.0 ## seconds that the player is still locked in

var _gape := 0.0
var _crouch := 0.0
var _tuck := 0.0 # legs and claws in the shell
var _stuck := false
var _from := Vector2.ZERO
var _to := Vector2.ZERO
var _run_time := 0.5
var _hit_at := Vector2.ZERO
var _circling := 1.0
var _circling_for := 2.0
var _spouts: Array[Dictionary] = [] # { node, time }
var _cage: MeshInstance3D
var _spinning := false
var _drip := 0.0


func prepare() -> void:
	Court.ring_look("water", Color("1b7f8c"), Color("e6fffb"), 0.35)
	var wall := _wall_mesh(court.radius + 2.0)
	for i in 3:
		walls.append({ "on": false, "node": _water(wall), "warns": 0.0, "at": 0.0, "way": Vector2.RIGHT, "gap": 0.0, "half": 2.0, "harm": 0.0 })
	var column := _column_mesh()
	for i in 14:
		var node := _water(column)
		(node.material_override as ShaderMaterial).set_shader_parameter("round", true)
		_spouts.append({ "node": node, "time": 9.0 })
	_cage = _bubble()
	_cage.visible = false
	_cage.scale = Vector3.ONE * 1.35
	court.add_child(_cage)
	high = -DEEP


func _water(mesh: Mesh) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/bosses/boss_tide.gdshader")
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visible = false
	court.add_child(node)
	return node


## A breaking wall along x that runs towards -z.
static func _wall_mesh(half: float) -> ArrayMesh:
	var profile := [Vector2(3.0, 0.0), Vector2(2.0, 0.65), Vector2(1.2, 1.6), Vector2(0.55, 2.4), Vector2(-0.05, 2.9), Vector2(-0.65, 3.0), Vector2(-1.2, 2.75), Vector2(-1.45, 2.25), Vector2(-1.05, 2.1), Vector2(-0.6, 1.6), Vector2(-0.45, 0.8), Vector2(-0.75, 0.0)]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := 84
	for i in count + 1:
		var x := lerpf(-half, half, float(i) / count)
		for k in profile.size():
			tool.set_uv(Vector2(x, float(k) / (profile.size() - 1)))
			tool.add_vertex(Vector3(x, profile[k].y, profile[k].x))
			if i > 0 and k > 0:
				var n := i * profile.size() + k
				for index: int in [n, n - 1, n - profile.size(), n - 1, n - profile.size() - 1, n - profile.size()]:
					tool.add_index(index)
	tool.generate_normals()
	var mesh := tool.commit()
	mesh.custom_aabb = AABB(Vector3(-half, -0.5, -3), Vector3(half * 2.0, 5.0, 7))
	return mesh


static func _column_mesh() -> ArrayMesh:
	var profile := [Vector2(1.5, 0.0), Vector2(1.0, 0.35), Vector2(0.72, 1.2), Vector2(0.66, 2.4), Vector2(0.74, 3.5), Vector2(1.05, 4.4), Vector2(1.5, 4.7), Vector2(1.6, 4.3)]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 19:
		var way := Vector2.from_angle(TAU * i / 18.0)
		for k in profile.size():
			tool.set_uv(Vector2(absf(i - 9.0) / 9.0, float(k) / (profile.size() - 1)))
			tool.add_vertex(Vector3(way.x * profile[k].x, profile[k].y, way.y * profile[k].x))
			if i > 0 and k > 0:
				var n := i * profile.size() + k
				for index: int in [n, n - 1, n - profile.size(), n - 1, n - profile.size() - 1, n - profile.size()]:
					tool.add_index(index)
	tool.generate_normals()
	return tool.commit()


static var _ball: SphereMesh
static var _film: ShaderMaterial


static func _bubble() -> MeshInstance3D:
	if _ball == null:
		_ball = SphereMesh.new()
		_ball.radius = BUBBLE
		_ball.height = BUBBLE * 2.0
		_ball.radial_segments = 28
		_ball.rings = 14
		_film = ShaderMaterial.new()
		_film.shader = load("res://shaders/bosses/boss_bubble.gdshader")
	var node := MeshInstance3D.new()
	node.mesh = _ball
	node.material_override = _film
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


# --- Coming, walking, changing ------------------------------------------------------

func entrance(t: float) -> void:
	high = lerpf(-DEEP, 0.0, 1.0 - pow(1.0 - clampf((t - 0.3) / 1.9, 0.0, 1.0), 2.0))
	if t < 0.05 and _spouts[0]["time"] > 8.0:
		for i in 9:
			_spout(spot + Vector2.from_angle(TAU * i / 9.0) * 4.2, 0.1 * i)
		court.sound("splash", spot, 6.0, 0.6)
	if t > 2.3 and t < 2.4:
		pose("roar", 0.5)


## It never comes straight on: it walks around the player and looks at him.
func roam(delta: float) -> void:
	var to := court.here() - spot
	_circling_for -= delta
	if _circling_for < 0.0:
		_circling = -_circling
		_circling_for = randf_range(1.6, 3.4)
	var keep: Array = info["keep"]
	var near := clampf((to.length() - (float(keep[0]) + float(keep[1])) * 0.5) / 3.0, -1.0, 1.0)
	var way := (to.normalized().orthogonal() * _circling + to.normalized() * near * 1.4).normalized()
	var goal := spot + way * 2.5
	if goal.length() > court.radius - 4.0:
		_circling = -_circling
		goal = court.inside(goal, 4.0)
	walk(goal, walk_speed())
	turn_to(court.here(), float(info["turn"]))


func turned(_at: int) -> void:
	for i in 9:
		_spout(spot + Vector2.from_angle(TAU * i / 9.0) * 5.0, 0.06 * i)
	court.circle(spot, 3.2, secs(0.9), 0.0, { "look": "", "done": func() -> void: court.wave(spot, 6.0, power("sweep", 0.7), "water") })
	queue("tide" if _at == 2 else "spin")


func opened() -> void:
	if _stuck:
		pose("stuck", 0.25)


func closed() -> void:
	_stuck = false


func ending(t: float) -> void:
	_crouch = minf(t * 0.6, 1.5)


# --- Attacks ---------------------------------------------------------------------------

func attack(id: String, t: float) -> bool:
	match id:
		"sweep": return _sweep(t)
		"pin": return _pin(t)
		"rush": return _rush(t)
		"bubbles": return _blow(t)
		"geysers": return _geysers(t)
		"tide": return _tide(t)
		"spin": return _spin(t)
	return true


func _sweep(t: float) -> bool:
	var times := 2 if phase < 3 else 3
	for i in times:
		var at := 1.6 * i
		var right := i % 2 == 0
		if t >= at and t < at + 0.4:
			turn_to(court.here(), 150.0)
		if now(at):
			pose("right" if right else "left", 0.75)
		if now(at + 0.3):
			court.fan(spot, court.here() - spot, 60.0, 7.6, secs(1.15), power(), { "look": "", "push": 9.0, "shake": 0.3 })
		if now(at + 1.27):
			pose("right_hit" if right else "left_hit", 0.18, "strike")
			court.sound("swing", spot, 4.0, 0.6)
	return t > 1.6 * times + 0.25


## The crusher comes down on the player; the last time it cannot get it out again.
func _pin(t: float) -> bool:
	var times := phase
	for i in times:
		var at := 1.95 * i
		if t >= at and t < at + 0.55:
			turn_to(court.here(), 220.0)
		if now(at):
			pose("raise", 0.6)
		if now(at + 0.6):
			_hit_at = court.here()
			walk(court.inside(_hit_at - (_hit_at - spot).normalized() * 5.4, 2.0), 7.5)
			court.circle(_hit_at, 2.6, secs(1.1), power(), { "look": "stone", "shake": 0.7, "does": "root" if i == times - 1 else "", "push": 3.0, "tall": 3.6, "sound": "boss_break" })
		if t > at + 0.6 and t < at + 1.5:
			turn_to(_hit_at, 200.0)
		if now(at + 1.52):
			pose("slam", 0.18, "strike")
	if t > 1.95 * times + 0.1:
		_stuck = true
		say("stuck")
		return true
	return false


## Sideways through the court, over whoever stands in the way.
func _rush(t: float) -> bool:
	var times := phase
	for i in times:
		var at := 2.35 * i
		if now(at):
			var way := (court.here() - spot).normalized()
			_from = spot
			_to = _far_edge(spot, way, 3.5)
			_run_time = clampf(_from.distance_to(_to) / 19.0, 0.35, 1.0)
			court.strip(_from, _to + way * 3.0, 3.3, secs(1.2), 0.0, { "look": "" })
			pose("brace", 0.5)
			court.sound("boss_phase", spot, -5.0, 1.4)
		if t >= at and t < at + 1.2:
			var side := yaw_to((_to - _from).orthogonal())
			if absf(angle_difference(yaw, side)) > PI * 0.5:
				side += PI
			yaw = rotate_toward(yaw, side, 3.4 * get_physics_process_delta_time())
		if t >= at + 1.2 and t < at + 1.2 + _run_time + 0.05:
			spot = _from.lerp(_to, smoothstep(0.0, 1.0, (t - at - 1.2) / _run_time * 0.94 + 0.06))
			court.strike_circle(spot, 3.3, power(), 3.6, "", 11.0)
			if each(0.12, at + 1.2, at + 1.2 + _run_time):
				court.puff("splash", spot, 1.0)
		if now(at + 1.2 + _run_time):
			court.puff("dust", spot, 3.5)
			_player.shake(0.4)
			court.sound("boss_stagger", spot, -2.0)
	return t > 2.35 * (times - 1) + 1.2 + _run_time + 0.25


## Where the court ends in this direction, `gap` metres before its edge.
func _far_edge(from: Vector2, way: Vector2, gap: float) -> Vector2:
	var r_ := court.radius - gap
	var b := from.dot(way)
	return from + way * maxf(-b + sqrt(maxf(b * b - from.length_squared() + r_ * r_, 0.0)), 1.0)


func _blow(t: float) -> bool:
	turn_to(court.here(), 70.0)
	if now(0.0):
		pose("blow", 0.6)
		say("bubbles")
	var count := 3 + phase
	if each(0.32, 0.6, 0.6 + 0.32 * count - 0.05):
		var node := _bubble()
		var from := bone_at("mouth", Vector3(0, 0, -0.5))
		var target := court.target_at(from, BUBBLE, 18.0 * power("sweep") / float(info["attacks"]["sweep"]["harm"]), node)
		var one := { "target": target, "node": node, "age": 0.0, "speed": (ahead2().rotated(randf_range(-0.9, 0.9)) * randf_range(4.0, 7.0)), "up": randf_range(0.9, 1.5) }
		bubbles.append(one)
		court.sound("splash", spot, 0.0, 1.7)
		target.broken.connect(func(_by_player: bool) -> void: _pop(one))
	return t > 0.6 + 0.32 * count + 0.5


func _pop(one: Dictionary) -> void:
	bubbles.erase(one)
	var target: Target = one["target"]
	court.puff("splash", Vector2(target.spot.x, target.spot.z), 0.5, target.spot.y)
	court.sound("splash", Vector2(target.spot.x, target.spot.z), 2.0, 1.9)
	court.remove(target)


func _step_bubbles(delta: float) -> void:
	for one: Dictionary in bubbles.duplicate():
		if not is_instance_valid(one["target"]) or not one["target"] in court.targets:
			bubbles.erase(one)
			continue
		var target: Target = one["target"]
		one["age"] += delta
		var goal := court.lift(court.here(), court.above() + float(one["up"]))
		var way := goal - target.spot
		var speed: Vector2 = one["speed"]
		speed = speed.move_toward(Vector2(way.x, way.z).normalized() * (2.3 + 0.35 * phase), delta * 4.5)
		one["speed"] = speed
		target.place(target.spot + Vector3(speed.x, clampf(way.y, -1.0, 1.0) * 0.8 + 0.3 * sin(one["age"] * 2.4), speed.y) * delta)
		target.scale = Vector3.ONE * smoothstep(0.0, 0.5, one["age"])
		if one["age"] > 11.0:
			_pop(one)
		elif one["age"] > 0.8 and held <= 0.0 and _player.mount == null and _player.health > 0.0 and way.length() < BUBBLE + 0.25 and part in ["rest", "attack", "open"]:
			_pop(one)
			held = HELD
			say("held")


## Locked in: it lifts him off the floor; jumping and striking breaks it. Who does nothing is hurt when it bursts.
func _hold(delta: float) -> void:
	_cage.visible = held > 0.0
	if held <= 0.0:
		return
	held -= delta
	if Input.is_action_just_pressed("jump") or Input.is_action_just_pressed("break_block"):
		held -= PUSH
		court.sound("splash", court.here(), -2.0, 2.2)
	if part in ["turn", "stagger", "end", "away", "gone"] or _player.mount != null:
		held = -1.0
	_player.velocity = Vector3.ZERO
	var up := court.above()
	if up < 1.1:
		_player.nudge(Vector3.UP * minf(1.6 * delta, 1.1 - up))
	_cage.position = court.lift(court.here(), up + 0.95)
	if held <= 0.0:
		var here := court.here()
		_cage.visible = false
		court.puff("splash", here, 1.0, 1.2)
		court.sound("splash", here, 3.0, 1.5)
		if held > -delta * 1.5 and part in ["rest", "attack", "open"]: # it burst by itself
			court.strike_circle(here, 0.8, power("bubbles"), 9.0)


func _geysers(t: float) -> bool:
	turn_to(court.here(), 40.0)
	if now(0.0):
		pose("call", 0.6)
	var last := 0.4 + 0.5 * (5 + 2 * phase)
	if each(0.5, 0.4, last):
		var pace := court.global_basis.inverse() * _player.velocity
		var aside := Vector2.from_angle(randf() * TAU) * randf_range(3.0, 5.0) if int(_attack_time / 0.5) % 3 == 2 else Vector2.ZERO # every third one misses
		_geyser(court.inside(court.here() + aside + Vector2(pace.x, pace.z).limit_length(6.0) * 0.45, 1.0))
		if phase > 1:
			_geyser(court.anywhere(2.0))
	return t > last + 1.2


func _geyser(at: Vector2) -> void:
	court.circle(at, 1.9, secs(1.05), power(), { "look": "", "tall": 5.0, "push": 7.0, "shake": 0.15, "done": _spout.bind(at) })


func _spout(at: Vector2, wait := 0.0) -> void:
	for one in _spouts:
		if one["time"] > 1.1:
			one["time"] = -wait
			one["node"].position = court.lift(at)
			one["node"].rotation.y = randf() * TAU
			court.puff("splash", at, 1.0)
			court.sound("splash", at, 1.0, 0.8)
			return


## Walls of water from different sides. What will be flooded is marked; the gap stays dry.
func _tide(t: float) -> bool:
	var count := phase
	turn_to(court.here(), 40.0)
	if now(0.0):
		pose("call", 0.7)
		say("tide")
		court.sound("boss_phase", spot, 0.0, 0.7)
	for i in count:
		if now(0.6 + 3.3 * i):
			_send_wall(i)
	return t > 0.6 + 3.3 * (count - 1) + 4.9


func _send_wall(number: int) -> void:
	var wall := walls[number]
	var way := Vector2.from_angle(randf() * TAU)
	if number > 0: # from another side than the last one
		way = (walls[number - 1]["way"] as Vector2).rotated((PI * 0.5 if randf() < 0.5 else -PI * 0.5) + randf_range(-0.4, 0.4))
	var side := way.orthogonal()
	var half := 2.3 - 0.2 * phase
	var gap := clampf(court.here().dot(side) + randf_range(3.0, 6.5) * (1.0 if randf() < 0.5 else -1.0), -court.radius * 0.6, court.radius * 0.6)
	wall.merge({ "on": true, "way": way, "gap": gap, "half": half, "at": -court.radius - 2.0, "harm": power("tide"), "warns": secs(1.8) }, true)
	var edge := court.radius + 1.0
	for s: float in [-1.0, 1.0]: # what lies on both sides of the gap
		var inner := gap * s + half
		var middle := side * s * (inner + edge) * 0.5
		court.strip(middle - way * edge, middle + way * edge, (edge - inner) * 0.5, secs(1.8), 0.0, { "look": "", "color": Color(0.25, 0.75, 1.0) })
	var node: MeshInstance3D = wall["node"]
	node.rotation.y = yaw_to(way)
	(node.material_override as ShaderMaterial).set_shader_parameter("gap_at", gap * (1.0 if node.basis.x.dot(Vector3(side.x, 0, side.y)) > 0.0 else -1.0))
	(node.material_override as ShaderMaterial).set_shader_parameter("gap_half", half - 0.2)


func _step_walls(delta: float) -> void:
	for wall in walls:
		var node: MeshInstance3D = wall["node"]
		if not wall["on"]:
			node.visible = false
			continue
		if part in ["turn", "end", "away", "gone"]:
			wall["on"] = false
			continue
		var material: ShaderMaterial = node.material_override
		var way: Vector2 = wall["way"]
		if wall["warns"] > 0.0:
			wall["warns"] -= delta
			if wall["warns"] <= 0.0:
				court.sound("splash", way * -court.radius * 0.7, 8.0, 0.5)
		else:
			wall["at"] += 10.5 * delta
		var at: float = wall["at"]
		node.visible = true
		node.position = court.lift(way * at)
		var wide := sqrt(maxf(pow(court.radius + 2.0, 2.0) - at * at, 4.0))
		material.set_shader_parameter("half_wide", wide)
		material.set_shader_parameter("rise", clampf(1.0 - float(wall["warns"]) / 1.6, 0.0, 1.0) * smoothstep(court.radius + 2.0, court.radius - 1.0, at))
		if at > court.radius + 1.5:
			wall["on"] = false
		elif wall["warns"] <= 0.0:
			var side := way.orthogonal()
			court.strike(way * (at - 3.0), func(p: Vector2) -> bool: return absf(p.dot(way) - at) < 0.75 and absf(p.dot(side) - float(wall["gap"])) > float(wall["half"]) + 0.15, wall["harm"], WALL, "", 9.0)


## For the test: seconds until a wall of water reaches this place, and how far it is to the gap (Vector2 along the wall).
func water_near(at: Vector2) -> Vector2:
	var best := Vector2.ZERO
	var least := INF
	for wall in walls:
		if not wall["on"]:
			continue
		var gap: float = at.dot(wall["way"]) - wall["at"]
		if gap > -0.9 and gap < least:
			least = gap
			var side: Vector2 = (wall["way"] as Vector2).orthogonal()
			best = side * (float(wall["gap"]) - at.dot(side))
	return best


## Into the shell, and like a top from edge to edge.
func _spin(t: float) -> bool:
	var times := 4
	if now(0.0):
		pose("brace", 0.5)
		say("spin")
		_spinning = true
	yaw += get_physics_process_delta_time() * tempo * 13.0 * smoothstep(0.3, 1.2, t)
	for i in times:
		var at := 0.7 + 2.2 * i
		if now(at):
			_from = spot
			_to = _far_edge(spot, (court.here() - spot).normalized(), 3.6)
			_run_time = clampf(_from.distance_to(_to) / 20.0, 0.3, 0.8)
			court.strip(_from, _to + (_to - _from).normalized() * 3.0, 3.0, secs(1.25), 0.0, { "look": "" })
		if t >= at + 1.25 and t <= at + 1.25 + _run_time:
			spot = _from.lerp(_to, clampf((t - at - 1.25) / _run_time, 0.0, 1.0))
			court.strike_circle(spot, 3.0, power(), 3.6, "", 12.0)
		if now(at + 1.25 + _run_time):
			spot = _to
			if i == 1: # one ring in the middle
				court.wave(spot, 6.2, power("", 0.6), "water")
			court.puff("stone", spot, 3.0)
			court.sound("boss_break", spot, 2.0, 0.6)
			_player.shake(0.4)
	if t > 0.7 + 2.2 * times:
		_spinning = false
		return true
	return false


## Nothing gets through the closed shell.
func soften(_zone: Dictionary, amount: float, _mine_: bool) -> float:
	if _spinning:
		court.puff("spark", spot, 1.0, 2.5)
		say("closed")
		return amount * 0.25
	return amount


# --- Every step --------------------------------------------------------------------------

func think(delta: float, night: float) -> void:
	super(delta, night)
	if court == null or not is_inside_tree():
		return
	if part != "attack" or attacking != "spin":
		_spinning = false
	_step_bubbles(delta)
	_hold(delta)
	_step_walls(delta)
	for one in _spouts:
		if one["time"] > 1.1:
			continue
		one["time"] += delta
		var t: float = one["time"]
		one["node"].visible = t > 0.0 and t < 1.1
		(one["node"].material_override as ShaderMaterial).set_shader_parameter("rise", (1.0 - pow(1.0 - clampf(t / 0.2, 0.0, 1.0), 2.0)) * (1.0 - smoothstep(0.45, 1.05, t)))


func pose_more(delta: float) -> void:
	var bare := weak_open and part != "end"
	_gape = lerpf(_gape, 1.0 if bare else 0.0, 1.0 - exp(-(8.0 if bare else 5.0) * delta))
	_tuck = lerpf(_tuck, 1.0 if _spinning else 0.0, 1.0 - exp(-6.0 * delta))
	if part != "end":
		_crouch = lerpf(_crouch, 1.15 if bare else 0.0, 1.0 - exp(-5.0 * delta))
	body.flight = _tuck
	body.shift["body"] = Vector3(0, -_crouch - _tuck * 1.05, 0)
	body.bend["crest1"] = Vector3(_gape * (0.50 + 0.03 * sin(_clock * 5.0)), 0, 0)
	if _tuck > 0.01:
		for side: String in ["l", "r"]:
			var s := -1.0 if side == "l" else 1.0
			body.bend["arm_%s_a" % side] = Vector3(-0.1, s * 0.5, 0) * _tuck
			body.bend["arm_%s_c" % side] = Vector3(0, s * 0.35, 0) * _tuck
