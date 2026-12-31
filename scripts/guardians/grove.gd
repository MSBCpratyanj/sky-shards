extends "res://scripts/guardians/encounter.gd"
## The Root Warden. Three dried roots want care: loosen the soil, plant, water, and give each time to
## drink. The warden comes after whoever is there and stamps; where it stamps on a young plant one
## step is lost, so it has to be led away. It dislikes hurry: running makes it stamp more often.

const Sculpt = preload("res://scripts/guardians/sculpt.gd")
const STEPS := ["Loosen the dry soil", "Plant a seedling", "Water the root"]
const FULL := 3

static var _meshes := {}

var roots: Array[Dictionary] = [] ## at, body, cared, drink, green, size
var _wait := 2.5
var _count := 0
var _aim := Vector2.ZERO
var _winding := 0.0
var _wonder := 0.0
var _help := 0.0


func prepare() -> void:
	for i in 3:
		var angle := PI * 0.5 + TAU * i / 3.0 + PI / 3.0
		var at := Vector2(cos(angle), sin(angle)) * radius * 0.66
		var root := { "at": at, "cared": 0, "drink": 0.0, "size": 0.0, "body": null, "green": null, "flash": 0.0 }
		root["body"] = device(at, 0.75, 0.8, _text.bind(root), _care.bind(root))
		var bed := add_mesh(_mesh("bed"), root["body"])
		bed.rotation.y = i * 2.1
		root["dry"] = add_mesh(_mesh("dry"), root["body"])
		root["dry"].rotation.y = i * 1.3
		root["green"] = add_mesh(_mesh("green"), root["body"])
		root["green"].visible = false
		roots.append(root)


func begin() -> void:
	say("begin")


func _text(root: Dictionary) -> String:
	if step != "play" or root["cared"] >= FULL and root["drink"] <= 0.0:
		return ""
	if root["drink"] > 0.0:
		return "!It is drinking. Give it a moment."
	return STEPS[root["cared"]]


func _care(root: Dictionary) -> void:
	if step != "play" or root["drink"] > 0.0 or root["cared"] >= FULL:
		return
	root["cared"] += 1
	root["drink"] = float(info["drink"]) * (0.55 if helpers("farm") > 0 else 1.0) * (0.7 if gentle else 1.0)
	puff("dust" if root["cared"] == 1 else ("leaves" if root["cared"] == 2 else "splash"), root["at"], 0.4)
	main.player.play_action("gather")
	if root["cared"] == 1:
		say("care")


func cared() -> int:
	var sum := 0
	for root in roots:
		sum += root["cared"]
	return sum


func play(delta: float) -> void:
	_grow(delta)
	if _wonder > 0.0: # it stands and looks at the flowers
		_wonder -= delta
		stand(delta)
		pose.wind = move_toward(pose.wind, 0.0, delta * 2.0)
		return
	var hurry := noise > 0.72 and main.player.mount == null
	if hurry:
		say("hurry")
	title("it dislikes hurry" if hurry else "tend the dried roots")
	_wait -= delta * (1.35 if hurry else 1.0)
	pose.strike = move_toward(pose.strike, 0.0, delta * 1.6)
	if _winding > 0.0:
		_winding -= delta
		pose.wind = smoothstep(0.0, 1.0, 1.0 - _winding / float(info["warning"]) * 1.05)
		stand(delta)
		if _winding <= 0.0:
			_stamp()
		return
	pose.wind = move_toward(pose.wind, 0.0, delta * 3.0)
	var to := here()
	if to.length() > radius + 1.0: # it does not leave its court
		to = to.normalized() * (radius + 1.0)
	if spot.distance_to(to) > 3.0:
		walk(spot.move_toward(to, spot.distance_to(to) - 2.6), float(info["pace"]) * (0.75 if gentle else 1.0), delta)
	else:
		turn_to(to, 1.6, delta)
		stand(delta)
	pose.look = lerpf(pose.look, clampf(angle_difference(yaw, yaw_to(to)), -0.7, 0.7), delta * 3.0)
	if _wait <= 0.0:
		_begin_stamp()


func _begin_stamp() -> void:
	_count += 1
	var warning: float = float(info["warning"]) * (1.3 if gentle else 1.0)
	_wait = (float(info["pause"]) + randf_range(0.0, 0.8)) * (1.35 if gentle else 1.0)
	if _count % 3 == 0: # roots break out where the player goes, one after the other
		var at := here()
		var way := Vector2(main.player.velocity.x, main.player.velocity.z)
		var going := to_local(global_position + Vector3(way.x, 0, way.y))
		var reach: float = info["root_reach"]
		for i in 3:
			var there := at + Vector2(going.x, going.z) * 0.45 * i
			marks.circle(there, reach, warning + i * 0.35, Color(0.62, 0.95, 0.35), func() -> void:
				puff("stone", there)
				puff("leaves", there)
				strike(there, reach, info["root_damage"]))
		pose.strike = 0.4
		return
	_winding = warning
	_aim = spot + ahead() * 2.1
	marks.circle(_aim, info["stamp_reach"], warning, Color(1.0, 0.55, 0.22))


func _stamp() -> void:
	pose.wind = 0.0
	pose.strike = 1.0
	main.player.shake(0.45)
	puff("dust", _aim)
	puff("stone", _aim)
	strike(_aim, info["stamp_reach"], info["stamp_damage"])
	marks.wave(_aim, float(info["wave_speed"]) * (0.8 if gentle else 1.0), radius * 1.7, Color(1.0, 0.72, 0.35), info["wave_damage"])
	for root in roots:
		if root["cared"] > 0 and root["cared"] < FULL and _aim.distance_to(root["at"]) < float(info["stamp_reach"]) + 0.3:
			root["cared"] -= 1
			root["drink"] = 0.0
			puff("leaves", root["at"])
			say("trampled", true)


## Roots drink, plants grow, friends that farm do some of the work.
func _grow(delta: float) -> void:
	if helpers("farm") > 0:
		_help += delta
		if _help > float(info["friend_seconds"]) / helpers("farm"):
			_help = 0.0
			say("friend")
			for root in roots:
				if root["cared"] < FULL and root["drink"] <= 0.0:
					_care(root)
					break
	var sum := 0.0
	for root in roots:
		if root["drink"] > 0.0:
			root["drink"] -= delta
			if root["drink"] <= 0.0 and root["cared"] == FULL:
				_flower(root)
		root["size"] = move_toward(root["size"], [0.0, 0.0, 0.45, 0.62][root["cared"]] if root["drink"] > 0.0 or root["cared"] < FULL else 1.0, delta * 0.8)
		var green: MeshInstance3D = root["green"]
		green.visible = root["size"] > 0.02
		green.scale = Vector3.ONE * maxf(root["size"], 0.02) * (1.0 + 0.03 * sin(time * 2.0 + root["at"].x))
		root["dry"].scale = Vector3.ONE * (1.0 - 0.6 * root["size"])
		sum += root["cared"]
	calm = minf(sum / (FULL * roots.size()), 0.995)
	if roots.all(func(root: Dictionary) -> bool: return root["cared"] == FULL and root["drink"] <= 0.0):
		calm = 1.0


func _flower(root: Dictionary) -> void:
	puff("leaves", root["at"], 0.8)
	puff("glints", root["at"], 0.8)
	marks.wave(root["at"], 5.0, 6.0, Color(0.55, 1.0, 0.55))
	_wonder = 2.6
	_winding = 0.0
	marks.circles = marks.circles.filter(func(mark: Dictionary) -> bool: return mark["color"].g > 0.6) as Array[Dictionary]
	yaw = yaw
	say("flower")


func peace(delta: float) -> void:
	super(delta)
	for root in roots:
		root["size"] = move_toward(root["size"], 1.15, delta)
		root["green"].scale = Vector3.ONE * root["size"]


static func _mesh(kind: String) -> ArrayMesh:
	if _meshes.has(kind):
		return _meshes[kind]
	var mesh := ArrayMesh.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	match kind:
		"bed": # a ring of stones around dark soil
			var b := MeshBuilder.new()
			for i in 11:
				var angle := TAU * i / 11.0
				Props._block(b, Vector3(cos(angle) * 1.0, 0.05, sin(angle) * 1.0), rng.randf_range(0.17, 0.24), Ruin._noise(50 + i), rng)
			b.add_smooth(mesh, ruin_stone())
			var soil := MeshBuilder.new()
			soil.ball(Vector3(0, 0.0, 0), Vector3(0.95, 0.20, 0.95), 7, 18, Color(0.62, 0.46, 0.42), Color(0.4, 0.3, 0.3))
			soil.add_smooth(mesh, load("res://scripts/core/materials.gd").surface("dirt", 0.8, Color(0.62, 0.55, 0.60)))
		"dry":
			var b := MeshBuilder.new()
			for i in 6:
				var angle := TAU * i / 6.0 + rng.randf_range(-0.2, 0.2)
				var out := Vector3(cos(angle), 0, sin(angle))
				var side := out.rotated(Vector3.UP, 1.2)
				b.tube(Sculpt.curve(PackedVector3Array([out * 0.06 + Vector3.UP * 0.05, out * 0.18 + Vector3.UP * (0.55 + 0.1 * (i % 3)), out * 0.55 + side * 0.10 + Vector3.UP * (0.80 + 0.12 * (i % 2)), out * 0.80 + side * 0.25 + Vector3.UP * 0.42, out * 0.70 + side * 0.42 + Vector3.UP * 0.22]), 3), Sculpt.values([0.12, 0.10, 0.075, 0.05, 0.012], 3), 6, Color(0.7, 0.6, 0.6), Color(0.7, 0.6, 0.6), 1.0, 0.08)
			b.add_smooth(mesh, Props.material("foliage_bark"), true)
		"green":
			var s := Sculpt.new()
			s.bone("root", "", Vector3.ZERO)
			s.tuft("root", Vector3(0, 0.95, 0), Vector3(0.62, 0.45, 0.62), 70, 0.30, Color(0.10, 0.40, 0.30, 0), Color(0.56, 0.90, 0.48, 0), 2)
			s.tuft("root", Vector3(0.1, 1.65, 0), Vector3(0.40, 0.30, 0.40), 36, 0.26, Color(0.12, 0.44, 0.30, 0), Color(0.64, 0.95, 0.50, 0), 3)
			for i in 9:
				var angle := i * 2.4
				var out := Vector3(cos(angle), 0, sin(angle))
				s.flower("root", Vector3(0, 0.95 + 0.11 * i, 0) + out * (0.66 - 0.045 * i), out + Vector3.UP * (0.3 + 0.12 * i), 0.24, [Color(1.0, 0.55, 0.72, 0.15), Color(1.0, 0.82, 0.45, 0.15), Color(0.80, 0.62, 1.0, 0.15)][i % 3], Color(1.0, 0.9, 0.5, 0.9))
			var pose_: Array[Transform3D] = [Transform3D.IDENTITY]
			for entry: Array in s.finish(pose_):
				mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, entry[1], [], {}, Body.CUSTOM)
				mesh.surface_set_material(mesh.get_surface_count() - 1, Body._material(entry[0], {}))
			var stem := MeshBuilder.new()
			stem.tube(PackedVector3Array([Vector3.ZERO, Vector3(0.05, 0.5, 0), Vector3(0, 1.0, 0.04), Vector3(0.1, 1.6, 0)]), PackedFloat32Array([0.11, 0.08, 0.06, 0.03]), 7, Color.WHITE, Color.WHITE)
			stem.add_smooth(mesh, Props.material("foliage_bark"), true)
	_meshes[kind] = mesh
	return mesh
