extends "res://scripts/wrecks/wreck.gd"
## A garden adrift: a rock with a spring, giant roots, a flowering tree and mushrooms, and smaller rocks
## tied to it by roots. Puzzle: three dry roots each want some water. The jug from the spring holds two.

const JUG := 2 ## fillings
const POND := Vector3(0.9, 0.0, 1.2)

var _need: Array[int] = []


func _plan(k: Kit) -> void:
	var side := 1.0 if number % 2 == 0 else -1.0
	var look_: Array = [[Color(0.78, 0.48, 0.92), Color(0.98, 0.78, 1.0)], [Color(0.30, 0.68, 0.74), Color(0.62, 0.98, 0.88)], [Color(0.98, 0.58, 0.66), Color(1.0, 0.86, 0.78)]][number % 3]
	k.noise.frequency = 0.45
	var hill := Vector2(-3.4 * side, -4.0)
	var height := func(x: float, z: float) -> float:
		var up := 1.5 * smoothstep(3.6, 0.6, Vector2(x, z).distance_to(hill))
		var dip := 0.5 * smoothstep(1.75, 1.0, Vector2(x - POND.x, z - POND.z).length())
		return up - dip + k.noise.get_noise_2d(x * 0.8, z * 0.8) * 0.28 * smoothstep(6.5, 3.0, z)
	var rim := func(a: float) -> float:
		return 7.2 + 0.8 * sin(a * 2.0 + number * 2.1) * 0.7 + 0.6 * sin(a * 3.0 + number) + 0.4 * sin(a * 5.0)
	k.islet(Vector3.ZERO, 7.2, 7.0, height, rim, 18, 6, [Vector3(POND.x, POND.z, 1.5)])
	var up := func(at: Vector3) -> Vector3: return Vector3(at.x, height.call(at.x, at.z), at.z)
	# Smaller rocks around it.
	for i in 3:
		var a: float = [2.75, 0.35, 4.9][i]
		var r: float = [1.9, 1.5, 1.3][i]
		var at := Vector3(cos(a) * side * 9.0, [0.7, -0.9, 1.9][i], sin(a) * 8.6)
		k.islet(at, r, r * 1.5, func(x: float, z: float) -> float: return 0.25 * (1.0 - Vector2(x, z).length() / r), func(b: float) -> float: return r * (1.0 + 0.16 * sin(b * 3.0 + i)), 6, 3)
		k.bloom(at + Vector3.UP * 0.2, 1.0, Color(0.16, 0.52, 0.44), look_[1])
		k.tuft(at + Vector3(0.6, 0.15, 0.3), 0.5)
		k.tuft(at + Vector3(-0.5, 0.15, 0.4), 0.5)
		var from := Vector3(cos(a) * side, 0, sin(a)) * 6.3
		k.root([from + Vector3(0, -0.5, 0), from.lerp(at, 0.35) + Vector3.UP * 0.35, from.lerp(at, 0.75) + Vector3.UP * 0.1, at + Vector3.DOWN * 0.25], 0.26, 0.12)
		k.hanging(at + Vector3.DOWN * 0.1, r * 0.95, 5, 1.5)
	_tree_on_hill(k, up, hill, look_)
	_arch(k, up, side)
	_spring(k, up)
	for spot: Array in [[Vector3(4.7 * side, 0, -2.4), 2.7, 1.5], [Vector3(5.6 * side, 0, -0.9), 1.6, 0.9], [Vector3(3.7 * side, 0, -3.8), 1.2, 0.75], [Vector3(-5.5 * side, 0, 1.0), 1.0, 0.65], [Vector3(-5.9 * side, 0, 0.1), 0.6, 0.42]]:
		var at := up.call(spot[0]) as Vector3
		k.mushroom(at, spot[1], spot[2], Color(0.36, 0.42, 0.86) if number % 2 == 0 else Color(0.86, 0.40, 0.62), Color(0.45, 1.0, 0.92))
		k.solid_drum(at, spot[2] * 0.2, spot[1])
	casket(k, up.call(Vector3(2.4 * side, 0, -3.3)) + Vector3.UP * 0.02, -0.35 * side, Color(0.75, 0.6, 1.0))
	if has_pick("record"):
		lectern(k, up.call(Vector3(-2.7 * side, 0, 3.6)), 0.6 * side, Color(0.6, 1.0, 0.7))
	if has_pick("machine"):
		engine(k, up.call(Vector3(-4.6 * side, 0, 2.6)), 0.4, Color(0.4, 1.0, 0.9))
	if has_pick("resources"):
		crate(k, up.call(Vector3(4.6 * side, 0, 1.9)), 0.9, "box_0")
		crate(k, up.call(Vector3(-0.4 * side, 0, -4.9)), 0.2, "box_1")
	k.spots["creature"] = Transform3D(Basis.IDENTITY, up.call(Vector3(-1.4 * side, 0, 4.4)))
	k.spots["dock"] = Transform3D(Basis.IDENTITY, up.call(Vector3(0, 0, rim.call(PI * 0.5) - 0.4)))
	k.spots["light"] = Transform3D(Basis.IDENTITY, Vector3(1.0, 2.6, 0.5))
	# Three thick roots that come out of the ground; their tips are a flower each.
	var roots := [Vector3(-2.9 * side, 0, 0.6), Vector3(3.6 * side, 0, 3.4), Vector3(-0.6 * side, 0, -2.2)]
	for i in 3:
		var at := up.call(roots[i]) as Vector3
		k.spots["root_%d" % i] = Transform3D(Basis.IDENTITY, at)
		var a := k.any(0, TAU)
		var out := Vector3(cos(a), 0, sin(a))
		k.root([at - out * 1.7 + Vector3.DOWN * 0.3, at - out * 0.9 + Vector3.UP * 0.35, at - out * 0.2 + Vector3.UP * 0.2, at + out * 0.15 + Vector3.UP * 0.5], 0.26, 0.10, 8)
		k.root([at - out * 0.9 + Vector3.UP * 0.25, at - out * 0.6 + out.cross(Vector3.UP) * 0.7 + Vector3.UP * 0.1, at + out.cross(Vector3.UP) * 1.2 + Vector3.DOWN * 0.2], 0.13, 0.04)
		var tip := at + out * 0.15 + Vector3.UP * 0.46
		var dry: Kit = k.piece("dry_%d" % i, Transform3D(Basis.IDENTITY, tip))
		dry.bloom(Vector3.ZERO, 0.42, Color(0.46, 0.38, 0.30))
		dry.builder("leaf").ball(Vector3(0, 0.18, 0), Vector3(0.13, 0.22, 0.13), 5, 7, Color(0.52, 0.42, 0.36, 0.0), Color(0.40, 0.30, 0.30, 0.0))
		var wet: Kit = k.piece("wet_%d" % i, Transform3D(Basis.IDENTITY, tip))
		wet.bloom(Vector3.ZERO, 0.75, Color(0.18, 0.62, 0.46), Color(look_[1].lightened(0.1), 0.25), 9)
		wet.glow(Vector3(0, 0.88, 0), 0.10, Color(1.0, 0.85, 0.45, 1.0))
	k.hanging(Vector3(0, -0.7, 0), 6.9, 10, 4.2)
	k.gem(Vector3(0.4, -8.6, 0), 2.2, 0.5, Color(0.5, 1.0, 0.85))
	for i in 5:
		var a := i * TAU / 5.0 + 0.4
		k.cluster(Vector3(cos(a) * 3.6, -3.1, sin(a) * 3.6), 0.8, Color(0.5, 1.0, 0.85) if i % 2 == 0 else Color(0.8, 0.6, 1.0), Vector3(cos(a) * 0.7, -1.0, sin(a) * 0.7).normalized(), 3)
	for i in 72:
		var a := k.any(0, TAU)
		var at := Vector3(cos(a), 0, sin(a)) * sqrt(k.rng.randf()) * 6.6
		if Vector2(at.x - POND.x, at.z - POND.z).length() < 2.0 or absf(at.x) < 0.9 and at.z > 3.0 or Vector2(at.x - 2.4 * side, at.z + 3.3).length() < 1.2:
			continue
		if i % 9 == 0:
			k.bloom(up.call(at), k.any(0.4, 0.75), Color(0.16, 0.52, 0.44), [look_[1], Color(0.65, 0.85, 1.0), Color(1.0, 0.8, 0.5)][i % 3])
		elif i % 3 == 0:
			k.tuft(up.call(at), 0.5)
		else:
			k.plants.append(up.call(at))


func _tree_on_hill(k: Kit, up: Callable, hill: Vector2, look_: Array) -> void:
	var at := up.call(Vector3(hill.x, 0, hill.y)) as Vector3
	k.tree(at + Vector3.DOWN * 0.1, { "height": 4.4, "lean": 0.7, "spread": 1.7, "canopy": look_[0], "light": look_[1], "fruit": Color(1.0, 0.82, 0.45), "thick": 1.7 }, 0.5, 0.8)
	k.solid_drum(at, 0.5, 4.0)
	for i in 6: # roots that run down the hill and over the edge
		var a := i * TAU / 6.0 + 0.3
		var points := PackedVector3Array()
		for n in 5:
			var r := 0.4 + n * 0.95
			var p := up.call(at + Vector3(cos(a + n * 0.14), 0, sin(a + n * 0.14)) * r) as Vector3
			points.append(p + Vector3.UP * lerpf(0.3, -0.12, n / 4.0) * (1.0 if n % 2 == 0 else 0.5))
		k.root(points, 0.30, 0.06, 7)
	for i in 6: # long shoots from the crown
		var a := i * TAU / 6.0
		var p := at + Vector3(cos(a) * 1.9 + 0.7, 4.4, sin(a) * 1.9)
		k.vine([p, p + Vector3(0.1, -0.8, 0), p + Vector3(-0.05, -k.any(1.4, 2.3), 0.1)], look_[0].lerp(Color(0.2, 0.6, 0.5), 0.5), 0.2, Color(1.0, 0.85, 0.5, 0.9))


## A natural bow of rock that one walks under, coming from the bridge.
func _arch(k: Kit, up: Callable, side: float) -> void:
	var a := up.call(Vector3(-2.1, 0, 5.5)) as Vector3
	var b := up.call(Vector3(2.0, 0, 5.7)) as Vector3
	var points := PackedVector3Array()
	var radii := PackedFloat32Array()
	for i in 15:
		var t := i / 14.0
		points.append(a.lerp(b, t) + Vector3.UP * (pow(sin(t * PI), 0.75) * 3.1 - 0.35) + Vector3(0, 0, 0.35 * sin(t * 5.0)))
		radii.append(0.95 - 0.5 * pow(sin(t * PI), 0.6) + k.any(-0.05, 0.07))
	k.builder("rock").tube(points, radii, 12, Color(1, 1, 1, 0), Color(1, 1, 1, 0), 2.0, 0.3)
	for i in 5: # where it stands, and a loose stone on top
		var foot: Vector3 = [a, a, b, b, a.lerp(b, 0.36) + Vector3.UP * 3.0][i]
		var size: float = [0.8, 0.5, 0.75, 0.45, 0.4][i]
		k.rock(foot + Vector3([-0.4, 0.2, 0.5, -0.1, 0.0][i], 0.1, [0.1, 0.7, -0.2, 0.75, 0.0][i]), Vector3(size, size * 0.7, size), 4)
	k.solid_drum(a + Vector3.LEFT * 0.1, 0.65, 2.0)
	k.solid_drum(b + Vector3.RIGHT * 0.1, 0.65, 2.0)
	for i in 5:
		var t := 0.22 + i * 0.14
		var p := a.lerp(b, t) + Vector3.UP * (sin(t * PI) * 3.0 - 0.35)
		k.vine([p, p + Vector3(0.05, -0.4, 0.05), p + Vector3(0, -k.any(0.6, 1.0), 0)], Color(0.2, 0.58, 0.46), 0.18, Color(0.4, 1.0, 0.9, 0.9))
	k.bloom(a.lerp(b, 0.5) + Vector3.UP * 3.2, 0.6, Color(0.16, 0.52, 0.44), Color(1.0, 0.8, 0.5))
	k.rock(up.call(Vector3(5.6 * side, 0, 4.0)) + Vector3.UP * 0.1, Vector3(0.7, 0.5, 0.6), 4)


func _spring(k: Kit, up: Callable) -> void:
	k.spots["spring"] = Transform3D(Basis.IDENTITY, POND + Vector3(0, -0.5, -1.65))
	k.water(POND + Vector3.DOWN * 0.2, 1.62, 26)
	for i in 13:
		var a := i * TAU / 13.0
		var p := up.call(POND + Vector3(cos(a), 0, sin(a)) * 1.72) as Vector3
		k.rock(Vector3(p.x, -0.12, p.z), Vector3(k.any(0.26, 0.42), k.any(0.18, 0.28), k.any(0.26, 0.4)), 3)
	var top := POND + Vector3(0, 0, -1.75)
	for i in 5:
		k.rock(top + Vector3([-0.45, 0.4, 0.0, -0.2, 0.3][i], [0.1, 0.2, 0.75, 1.15, 0.9][i], [0.0, -0.1, -0.2, -0.35, -0.3][i]), Vector3.ONE * float([0.62, 0.6, 0.55, 0.42, 0.4][i]), 4)
	k.solid_drum(top + Vector3(0, -0.4, -0.15), 0.72, 1.9)
	k.falls(top + Vector3(0, 0.95, 0.42), Vector3.BACK, 0.62, 1.1)
	k.cluster(top + Vector3(0.55, 1.05, -0.3), 0.45, Color(0.45, 1.0, 0.92))
	for i in 3: # water lilies
		k.builder("leaf").leaf(POND + Vector3(0.5 - i * 0.5, -0.17, 0.5 - (i % 2) * 0.35), Vector3(cos(i * 2.0), 0.02, sin(i * 2.0)).normalized(), Vector3.UP, 0.42, 0.4, Color(0.24, 0.66, 0.46, 0.0), Vector3.UP, 0.0, 1.0)


# --- Water for the roots ----------------------------------------------------

func _start() -> void:
	_need.assign([[1, 2, 1], [2, 1, 1], [1, 1, 2], [2, 2, 1]][absi(number) % 4])
	var given := []
	var saved := Save.list(state["puzzle"].get("given"))
	for i in 3:
		given.append(clampi(int(Save.number(saved[i], 0)) if i < saved.size() else 0, 0, _need[i]))
	state["puzzle"] = { "given": given, "jug": clampi(int(Save.number(state["puzzle"].get("jug"), 0)), 0, JUG) }
	if given == _need and not state["solved"]:
		state["puzzle"]["given"] = [0, 0, 0]
	usable("spring", Vector3(1.9, 1.7, 1.3), _spring_text, fill)
	for i in 3:
		usable("root_%d" % i, Vector3(1.0, 1.1, 1.0), func() -> String: return _root_text(i), func() -> void: water_root(i))


func _spring_text() -> String:
	if state["solved"]:
		return ""
	return "!The jug is full" if int(state["puzzle"]["jug"]) >= JUG else "Fill the jug"


func fill() -> void:
	if not state["solved"] and int(state["puzzle"]["jug"]) < JUG:
		state["puzzle"]["jug"] = JUG
		sparkle("spring")


func _root_text(i: int) -> String:
	var missing := _need[i] - int(state["puzzle"]["given"][i])
	if state["solved"] or missing <= 0:
		return ""
	if int(state["puzzle"]["jug"]) == 0:
		return "!This root is dry. There is water at the spring"
	return "Water the root (%s)" % ("a little" if missing == 1 else "very dry")


func water_root(i: int) -> void:
	if state["solved"] or int(state["puzzle"]["jug"]) == 0 or int(state["puzzle"]["given"][i]) >= _need[i]:
		return
	state["puzzle"]["jug"] = int(state["puzzle"]["jug"]) - 1
	state["puzzle"]["given"][i] = int(state["puzzle"]["given"][i]) + 1
	sparkle("root_%d" % i, "berry")
	_show()
	for n in 3:
		if int(state["puzzle"]["given"][n]) < _need[n]:
			return
	solve()


func reset() -> void:
	if not state["solved"]:
		state["puzzle"] = { "given": [0, 0, 0], "jug": 0 }
		_show()


func _show() -> void:
	for i in 3:
		var wet := bool(state["solved"]) or int(state["puzzle"]["given"][i]) >= _need[i]
		nodes["dry_%d" % i].visible = not wet
		nodes["wet_%d" % i].visible = wet
