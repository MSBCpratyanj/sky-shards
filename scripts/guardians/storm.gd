extends "res://scripts/guardians/encounter.gd"
## The Bird of Rings. It circles because it was told to. Its lightning always strikes beside one of
## five conductors; if that is raised in time it catches the bolt, and the bird can let go of a part of
## the storm. In the air three rings follow it: flying through one does the same. At the end it wants
## to land, and needs room.

const Sculpt = preload("res://scripts/guardians/sculpt.gd")
const FAR := 0.95 ## of the radius: how wide it circles
const UP := 3.0 ## seconds that a conductor stays raised, at least

static var _meshes := {}

var rods: Array[Dictionary] = [] ## at, body, mast, up (seconds), lift
var rings: Array[Dictionary] = [] ## node, back (seconds until it returns)
var caught := 0
var target := -1 ## the conductor that is struck next
var landing := false
var _angle := 0.0
var _wait := 2.6
var _left := 0.0
var _gust := 0.0
var _count := 0
var _room := 0.0
var _mark: Variant = null
var _height := 0.0
var _down := 0.0


func prepare() -> void:
	for i in 5:
		var angle := -PI * 0.5 + PI / 5.0 + TAU * i / 5.0
		var at := Vector2(cos(angle), sin(angle)) * radius * 0.72
		var rod := { "at": at, "up": 0.0, "lift": 0.0 }
		rod["body"] = device(at, 0.6, 1.5, _text.bind(i), _raise.bind(i))
		add_mesh(_mesh("foot"), rod["body"])
		rod["mast"] = add_mesh(_mesh("mast"), rod["body"])
		rods.append(rod)
	for i in 3:
		var node := add_mesh(_mesh("ring"), self, false)
		node.visible = false
		rings.append({ "node": node, "back": 0.0 })


func begin() -> void:
	say("begin")
	_angle = spot.angle()


func _text(which: int) -> String:
	if step != "play" or landing:
		return ""
	return "Raise the conductor" if rods[which]["up"] <= 0.0 else "!It is raised already"


func _raise(which: int) -> void:
	if step != "play" or rods[which]["up"] > 0.0:
		return
	rods[which]["up"] = UP * (1.4 if gentle else 1.0)
	main.player.play_action("place")
	puff("dust", rods[which]["at"])


func need() -> int:
	return int(info["need_gentle"] if gentle else info["need"])


func play(delta: float) -> void:
	for rod in rods:
		rod["up"] = maxf(rod["up"] - delta, 0.0)
	pose.strike = move_toward(pose.strike, 0.0, delta * 1.6)
	pose.stagger = move_toward(pose.stagger, 0.0, delta * 0.9)
	if landing:
		_land(delta)
		return
	title("raise the conductor that it strikes")
	_height = lerpf(_height, float(info["height"]) - caught * 0.35, delta * 0.8)
	var pace := float(info["pace"]) * (0.8 if gentle else 1.0)
	_angle += pace / (radius * FAR) * delta * minf(time * 0.4, 1.0)
	_glide(Vector2.from_angle(_angle) * radius * FAR, _height, _angle, delta)
	_follow(delta)
	if target >= 0:
		_left -= delta
		pose.wind = clampf(1.0 - _left / 1.4, 0.0, 1.0)
		if fmod(time, 0.22) < delta:
			var at := lift(rods[target]["at"], 1.2)
			bolt(at + Vector3(randf_range(-0.8, 0.8), 1.6, randf_range(-0.8, 0.8)), at, Color(0.6, 0.7, 1.0))
		if _left <= 0.0:
			_strike()
	else:
		pose.wind = move_toward(pose.wind, 0.0, delta * 2.0)
		_wait -= delta
		if _wait <= 0.0:
			_count += 1
			if _count % 3 == 0:
				_blow()
			else:
				_choose()


## Flies in a curve; `angle` is where it is on its circle.
func _glide(to: Vector2, height: float, angle: float, delta: float) -> void:
	spot = spot.lerp(to, minf(delta * 2.4, 1.0))
	high = lerpf(high, height - marks.ground(spot), minf(delta * 1.6, 1.0))
	yaw = lerp_angle(yaw, -(angle + PI * 0.5) - PI * 0.5, minf(delta * 3.0, 1.0))
	pose.extra["bank"] = lerpf(pose.more("bank"), 0.36, delta * 2.0)
	pose.extra["glide"] = 0.5 + 0.5 * sin(time * 0.7)
	pose.extra["fold"] = move_toward(pose.more("fold"), 0.0, delta * 1.2)


func _choose() -> void:
	var last := target
	var best := -1
	var least := INF
	for i in rods.size(): # one that can be reached: not where the player is, not the furthest
		var worth := absf(here().distance_to(rods[i]["at"]) - radius * 0.8) + randf() * radius * 0.7 + (100.0 if i == last else 0.0)
		if worth < least:
			least = worth
			best = i
	target = best
	_left = float(info["lead"]) * (1.35 if gentle else 1.0) + (0.7 if helpers("scout") > 0 else 0.0)
	marks.circle(rods[target]["at"], info["bolt_reach"], _left, Color(0.62, 0.66, 1.0))
	say("conductor")


func _strike() -> void:
	var rod := rods[target]
	var at: Vector2 = rod["at"]
	var from := lift(spot, high + 1.8)
	pose.strike = 1.0
	pose.wind = 0.0
	target = -1
	_wait = float(info["pause"]) * (1.3 if gentle else 1.0)
	if rod["up"] > 0.0:
		for i in 3:
			bolt(from, lift(at, 3.3), Color(0.55, 1.0, 1.0))
		puff("crystal", at, 3.0)
		_catch()
	else:
		for i in 3:
			bolt(from, lift(at + Vector2.from_angle(randf() * TAU) * 0.6, 0.1), Color(0.68, 0.62, 1.0))
		main.player.shake(0.35)
		puff("stone", at + Vector2(0.4, 0.3))
		strike(at, info["bolt_reach"], info["bolt_damage"], 3.0)
		say("missed", true)


func _catch() -> void:
	caught += 1
	pose.stagger = 1.0
	marks.wave(spot, 7.0, radius * 1.6, Color(0.5, 0.95, 1.0))
	calm = minf(caught / float(need() + 1), float(need()) / (need() + 1))
	if caught >= need():
		landing = true
		marks.clear()
		target = -1
		for ring in rings:
			ring["node"].visible = false
		_mark = marks.spot(Vector2.ZERO, info["land_reach"], Color(0.45, 1.0, 0.85))
		say("land")
	else:
		say("caught")


## A gust along a line through the player.
func _blow() -> void:
	_wait = float(info["pause"]) + 0.8
	var way := (here() - spot).normalized()
	var along := here().dot(way) # over the whole court, but not beyond it
	var half := sqrt(maxf(pow(radius + 0.4, 2.0) - (here() - way * along).length_squared(), 4.0))
	var from := here() + way * (-along - half)
	var to := here() + way * (-along + half)
	pose.wind = 0.8
	marks.strip(from, to, info["gust_half"], float(info["warning"]) * (1.35 if gentle else 1.0), Color(0.70, 0.90, 1.0), func() -> void:
		pose.strike = 1.0
		for i in 5:
			puff("dust", from.lerp(to, 0.15 + i * 0.18))
		if beside(here(), from, to) < float(info["gust_half"]) + 0.1 and above() < 3.0 and hurt(info["gust_damage"], here() - way):
			if main.player.mount == null:
				main.player.velocity = global_basis * Vector3(way.x * 9.0, 4.0, way.y * 9.0))


## The rings trail behind it; only somebody who flies gets there.
func _follow(delta: float) -> void:
	for i in rings.size():
		var ring := rings[i]
		var node: MeshInstance3D = ring["node"]
		ring["back"] = maxf(ring["back"] - delta, 0.0)
		node.visible = ring["back"] <= 0.0 and time > 2.0
		var angle := _angle - 0.75 - i * 0.62
		var at := Vector2.from_angle(angle) * radius * FAR
		node.position = lift(at, high + 1.6 + sin(time * 1.2 + i) * 0.5)
		node.rotation = Vector3(0, -angle, 0)
		node.rotate_object_local(Vector3.BACK, time * 0.8)
		if node.visible and to_local(main.player.global_position + Vector3.UP).distance_to(node.position) < 2.4:
			ring["back"] = 7.0
			puff("glints", at, high + 1.6)
			puff("crystal", at, high + 1.6)
			say("ring")
			_catch()


func _land(delta: float) -> void:
	var away := here().length()
	var room: bool = away > float(info["land_reach"]) or above() > 4.0
	title("give it room to land" if not room else "let it land")
	_angle += float(info["pace"]) * 0.7 / (radius * FAR) * delta
	if room and _room < 2.0:
		_room += delta
	elif not room and _down <= 0.0:
		_room = 0.0
	if _room >= 2.0:
		_down = move_toward(_down, 1.0, delta / 3.2)
	var t := smoothstep(0.0, 1.0, _down)
	if t <= 0.0:
		_glide(Vector2.from_angle(_angle) * radius * FAR * 0.85, 4.6, _angle, delta)
		return
	spot = spot.lerp(Vector2.ZERO, minf(delta * (0.8 + 3.0 * t), 1.0))
	high = lerpf(high, lerpf(4.0, 0.0, t), minf(delta * 4.0, 1.0))
	yaw = lerp_angle(yaw, yaw_to(here()) if t > 0.6 else yaw, delta * 2.0)
	pose.extra["bank"] = lerpf(pose.more("bank"), 0.0, delta * 3.0)
	pose.extra["glide"] = 0.0
	pose.wind = 0.6 * sin(t * PI)
	pose.extra["fold"] = smoothstep(0.85, 1.0, t) * 0.8
	if _down >= 1.0:
		puff("dust", spot)
		calm = 1.0


func pose_more(delta: float) -> void:
	for rod in rods:
		rod["lift"] = move_toward(rod["lift"], 1.0 if rod["up"] > 0.0 or step in ["peace", "home"] else 0.0, delta * (3.6 if rod["up"] > 0.0 else 1.5))
		rod["mast"].position.y = -1.55 * (1.0 - smoothstep(0.0, 1.0, rod["lift"]))
		rod["mast"].rotation.y = rod["lift"] * 3.0


func end() -> void:
	target = -1
	for ring in rings:
		ring["node"].visible = false


func peace(delta: float) -> void:
	super(delta)
	high = lerpf(high, 0.0, delta * 3.0)
	pose.extra["fold"] = move_toward(pose.more("fold"), 1.0, delta)


func give_up() -> void:
	super()
	if step == "tired": # it glides back
		spot = Vector2(home.x, home.z)
		high = 0.0
		pose.extra["fold"] = 1.0


func _go_home(delta: float) -> bool:
	# One slow turn of the wings, then it is there.
	pose.extra["rest"] = 0.0
	var to := Vector2(home.x, home.z)
	var gap := spot.distance_to(to)
	if gap > 0.12:
		turn_to(to, 2.5, delta)
		pose.extra["fold"] = move_toward(pose.more("fold"), 0.0, delta * 2.0)
		spot = spot.move_toward(to, delta * 4.0)
		high = lerpf(high, home.y - marks.ground(spot) + clampf(gap, 0.0, 2.0), delta * 3.0)
		return false
	high = move_toward(high, home.y - marks.ground(to), delta * 2.0)
	pose.extra["fold"] = move_toward(pose.more("fold"), 1.0, delta * 1.5)
	yaw = rotate_toward(yaw, home_yaw, delta * 2.4)
	return absf(angle_difference(yaw, home_yaw)) < 0.05


static func _mesh(kind: String) -> ArrayMesh:
	if _meshes.has(kind):
		return _meshes[kind]
	var mesh := ArrayMesh.new()
	if kind == "foot":
		var b := MeshBuilder.new()
		Props._carve(b, [[-0.4, 0.86, 0, 0], [0.10, 0.84, 0, 0], [0.18, 0.74, 0, 0], [0.26, 0.58, 0, 0], [0.62, 0.52, 0, 0], [0.64, 0.48, 1, 0], [0.92, 0.47, 1, 1], [0.95, 0.54, 0, 0], [1.10, 0.52, 0, 0], [1.16, 0.40, 0, 0], [1.14, 0.20, 0, 0], [1.0, 0.0, 0, 0]], Ruin._noise(17), 8, 0.0, 0.05)
		b.add_smooth(mesh, ruin_stone())
	else:
		var s := Sculpt.new()
		s.bone("root", "", Vector3.ZERO)
		var bronze := Color(0.98, 0.66, 0.32, 0)
		if kind == "mast":
			s.tube(["root"], PackedVector3Array([Vector3(0, 0.9, 0), Vector3(0, 1.8, 0), Vector3(0, 2.6, 0), Vector3(0, 3.0, 0)]), [0.12, 0.10, 0.085, 0.05], 10, bronze, bronze, 2, 0.0, 1.0, Vector3.UP, 1.0)
			for i in 3:
				s.hoop("root", Vector3(0, 1.95 + i * 0.33, 0), Basis.IDENTITY, 0.34 - i * 0.08, 0.035, 0.035, 0.0, TAU, bronze, Color(1, 1, 1, 1), 1.0, 0, 20)
			s.gem("root", Vector3(0, 3.28, 0), Vector3.UP, 0.75, 0.15, Color(0.45, 0.85, 1.0, 0), 4, true)
			for i in 3:
				var way := Vector3(cos(TAU * i / 3.0), 0, sin(TAU * i / 3.0))
				s.tube(["root"], PackedVector3Array([Vector3(0, 2.75, 0), way * 0.24 + Vector3.UP * 2.95, way * 0.26 + Vector3.UP * 3.35]), [0.04, 0.035, 0.01], 6, bronze, bronze, 3, 0.0, 1.0, Vector3.UP, 1.0)
		else:
			s.hoop("root", Vector3.ZERO, Basis(Vector3.RIGHT, PI * 0.5), 1.9, 0.12, 0.10, 0.0, TAU, Color(0.36, 0.44, 0.66, 0), Color(1, 1, 1, 1), 0.2, 40, 64)
			s.hoop("root", Vector3.ZERO, Basis(Vector3.RIGHT, PI * 0.5), 1.72, 0.04, 0.05, 0.0, TAU, bronze, bronze, 1.0, 0, 48)
			for i in 6:
				var way := Vector3(cos(TAU * i / 6.0), sin(TAU * i / 6.0), 0)
				s.gem("root", way * 2.12, way, 0.5, 0.08, Color(0.45, 0.85, 1.0, 0), 5 + i, true)
		var pose_: Array[Transform3D] = [Transform3D.IDENTITY]
		for entry: Array in s.finish(pose_):
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, entry[1], [], {}, Body.CUSTOM)
			mesh.surface_set_material(mesh.get_surface_count() - 1, Body._material(entry[0], { "texture": "stone_block", "skin": { "moss": 0.0, "grain": 0.5, "own_color": 0.05, "bump": 0.3, "calm": 1.0, "glow_calm": Color(0.4, 0.85, 1.0), "glow": 1.4 }, "gem": { "glow": 1.5 } }))
	_meshes[kind] = mesh
	return mesh
