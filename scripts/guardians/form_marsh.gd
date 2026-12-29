extends RefCounted
## The keeper of the marsh: half newt, half lantern. It rises out of pools, listens with its frilled
## gills, and hates violet water. The model stands in the water: y = 0 is the surface.

const Sculpt = preload("res://scripts/guardians/sculpt.gd")
const Pose = preload("res://scripts/guardians/pose.gd")

const SKIN := Color(0.16, 0.50, 0.52, 0)
const BACK := Color(0.12, 0.30, 0.42, 0)
const BELLY := Color(0.80, 0.84, 0.62, 0)
const SPOT := Color(0.8, 0.5, 1.0, 1.0)
const FRILL := Color(0.95, 0.38, 0.62, 0.25)


static func look() -> Dictionary:
	return {
		"texture": "fabric",
		"skin": { "tiles": 0.8, "grain": 0.30, "own_color": 0.0, "brightness": 1.0, "bump": 0.25, "wet": 0.85, "moss": 0.0,
			"glow_wild": Color(0.72, 0.30, 1.0), "glow_calm": Color(0.25, 1.0, 0.85), "eye_color": Color(0.55, 1.0, 0.85) },
		"gem": { "calm_color": Color(0.35, 1.0, 0.85) },
		"leaf": { "dry_tint": Color(0.85, 0.62, 0.85), "glow": 0.5 },
	}


static func build(s: Sculpt) -> void:
	s.bone("root", "", Vector3.ZERO)
	s.bone("belly", "root", Vector3(0, 0.0, 0.10))
	s.bone("chest", "belly", Vector3(0, 1.05, 0.10))
	s.bone("neck", "chest", Vector3(0, 1.85, 0.0))
	s.bone("head", "neck", Vector3(0, 2.45, -0.20))
	s.bone("jaw", "head", Vector3(0, 2.35, -0.40))
	s.bone("stalk_0", "head", Vector3(0, 3.0, -0.25))
	s.bone("stalk_1", "stalk_0", Vector3(0, 3.75, -0.55))
	s.bone("lamp", "stalk_1", Vector3(0, 3.62, -1.45))
	s.bone("tail_0", "root", Vector3(0.1, 0.0, 1.05))
	s.bone("tail_1", "tail_0", Vector3(0.35, 0.85, 1.45))
	s.bone("tail_2", "tail_1", Vector3(0.75, 1.35, 1.35))
	s.bone("lotus", "head", Vector3(0.0, 2.98, 0.15))
	for side in [["l", -1.0], ["r", 1.0]]:
		var n: String = side[0]
		var x: float = side[1]
		s.bone("arm_" + n, "chest", Vector3(x * 0.72, 1.35, -0.12))
		s.bone("elbow_" + n, "arm_" + n, Vector3(x * 1.32, 0.88, -0.40))
		s.bone("hand_" + n, "elbow_" + n, Vector3(x * 1.18, 0.34, -1.10))
		for i in 3:
			s.bone("gill_%s%d" % [n, i], "head", Vector3(x * 0.78, 2.72 - i * 0.22, 0.02 + i * 0.05))
	s.blob("chest", Vector3(0, 1.0, 0.05), [
		Sculpt.egg(Vector3(0, 0.0, 0.15), Vector3(0.98, 0.95, 0.92), SKIN),
		Sculpt.egg(Vector3(0, 1.05, 0.10), Vector3(0.92, 0.78, 0.78), SKIN),
		Sculpt.bar(Vector3(0, 1.55, 0.02), Vector3(0, 2.25, -0.10), 0.66, 0.56, SKIN),
		Sculpt.egg(Vector3(0, 0.95, -0.42), Vector3(0.66, 0.92, 0.48), BELLY),
		Sculpt.egg(Vector3(0, 1.10, 0.62), Vector3(0.45, 1.05, 0.40), BACK),
		Sculpt.bar(Vector3(-0.72, 1.38, -0.10), Vector3(-1.0, 1.15, -0.22), 0.34, 0.27, SKIN),
		Sculpt.bar(Vector3(0.72, 1.38, -0.10), Vector3(1.0, 1.15, -0.22), 0.34, 0.27, SKIN),
	] as Array[Sculpt.Lump], 20, 0.35, 0.03, 1.6, ["belly", Vector3(0, -0.2, 0.1), 1.1])
	# Folds across the belly.
	for i in 5:
		var y := 0.42 + i * 0.29
		var deep := -0.86 + 0.09 * absf(i - 1.6)
		s.tube(["chest"], PackedVector3Array([Vector3(-0.52, y + 0.10, deep + 0.32), Vector3(-0.26, y, deep + 0.07), Vector3(0, y - 0.03, deep + 0.01), Vector3(0.26, y, deep + 0.07), Vector3(0.52, y + 0.10, deep + 0.32)]), [0.03, 0.055, 0.06, 0.055, 0.03], 6, BELLY.lightened(0.1), BELLY.lightened(0.1), 3)
	# The head: broad and friendly, a wide mouth, eyes on top at the sides.
	s.blob("head", Vector3(0, 2.52, -0.45), [
		Sculpt.egg(Vector3(0, 2.60, -0.30), Vector3(0.92, 0.52, 0.72), SKIN),
		Sculpt.egg(Vector3(0, 2.48, -0.82), Vector3(0.74, 0.33, 0.52), SKIN.lightened(0.10)),
		Sculpt.egg(Vector3(0, 2.92, 0.05), Vector3(0.50, 0.22, 0.52), BACK),
		Sculpt.egg(Vector3(-0.62, 2.88, -0.58), Vector3(0.30, 0.28, 0.30), SKIN.lightened(0.05)),
		Sculpt.egg(Vector3(0.62, 2.88, -0.58), Vector3(0.30, 0.28, 0.30), SKIN.lightened(0.05)),
		Sculpt.cut(Vector3(-0.18, 2.58, -1.34), Vector3(0.05, 0.05, 0.08), BACK),
		Sculpt.cut(Vector3(0.18, 2.58, -1.34), Vector3(0.05, 0.05, 0.08), BACK),
	] as Array[Sculpt.Lump], 19, 0.18, 0.02, 1.6)
	s.blob("jaw", Vector3(0, 2.26, -0.62), [
		Sculpt.egg(Vector3(0, 2.28, -0.68), Vector3(0.70, 0.16, 0.54), BELLY),
		Sculpt.egg(Vector3(0, 2.12, -0.40), Vector3(0.50, 0.26, 0.44), BELLY.darkened(0.06)),
	] as Array[Sculpt.Lump], 12, 0.2)
	for x: float in [-1.0, 1.0]:
		s.ball("head", Vector3(x * 0.70, 2.92, -0.70), Vector3(0.205, 0.205, 0.17), Color(1, 1, 1, 1), 1.0, 0.0, 10, 16)
		s.tube(["head"], PackedVector3Array([Vector3(x * 0.44, 3.06, -0.84), Vector3(x * 0.66, 3.16, -0.86), Vector3(x * 0.90, 3.02, -0.68)]), [0.05, 0.075, 0.04], 6, BACK, BACK, 4) # lid
		for i in 6: # lights along the lip and the flanks
			s.ball("head", Vector3(x * (0.30 + i * 0.095), 2.42 + i * 0.022, -1.28 + i * i * 0.026), Vector3.ONE * (0.042 + 0.004 * i), SPOT, 0.0, 0.0, 5, 7)
		for i in 9:
			var t := i / 8.0
			s.ball("chest", Vector3(x * (0.80 + 0.12 * sin(t * PI)) * (1.0 - 0.22 * smoothstep(0.55, 1.0, t)), 0.35 + t * 1.65, 0.36 - 0.14 * t), Vector3.ONE * (0.085 - 0.035 * t) * (1.0 if i % 2 == 0 else 0.65), SPOT, 0.0, 0.0, 6, 8)
	# Frilled gills.
	for side in [["l", -1.0], ["r", 1.0]]:
		var n: String = side[0]
		var x: float = side[1]
		for i in 3:
			var on := "gill_%s%d" % [n, i]
			var root: Vector3 = s.at(on)
			var out := Vector3(x * 1.0, 0.62 - i * 0.42, 0.30 + i * 0.12).normalized()
			var long: float = [1.25, 1.35, 1.05][i]
			var path := PackedVector3Array([root, root + out * long * 0.4 + Vector3.UP * 0.04, root + out * long * 0.75 + Vector3.UP * 0.14, root + out * long + Vector3.UP * 0.32])
			s.tube([on], path, [0.105, 0.085, 0.06, 0.015], 7, SKIN.lightened(0.05), Color(0.80, 0.30, 0.50, 0.0), 4)
			_frills(s, on, path, 0.40, 13)
		# Arms with webbed hands that lean on the rim of the pool.
		var arm := ["arm_" + n, "elbow_" + n, "hand_" + n]
		s.tube(arm, PackedVector3Array([s.at(arm[0]), s.at(arm[0]).lerp(s.at(arm[1]), 0.5) + Vector3(x * 0.08, 0.06, 0), s.at(arm[1]), s.at(arm[1]).lerp(s.at(arm[2]), 0.5) + Vector3(x * 0.06, 0.02, 0), s.at(arm[2])]), [0.30, 0.25, 0.21, 0.19, 0.20], 10, SKIN, SKIN.lightened(0.08), 4)
		s.ball(arm[1], s.at(arm[1]) + Vector3(x * 0.02, 0.02, 0.04), Vector3(0.235, 0.23, 0.235), SKIN, 0.0, 0.0, 7, 10)
		var palm: Vector3 = s.at(arm[2])
		var tips := []
		for k in 4:
			var angle := (k - 1.5) * 0.48 - x * 0.25
			var way := Vector3(sin(angle), 0, -cos(angle))
			tips.append(palm + way * 0.62 + Vector3.DOWN * 0.10)
			s.tube([arm[2]], PackedVector3Array([palm, palm + way * 0.34 + Vector3.UP * 0.07, tips[k]]), [0.13, 0.085, 0.055], 7, SKIN.lightened(0.06), BELLY.darkened(0.1), 3)
			s.ball(arm[2], tips[k], Vector3(0.10, 0.075, 0.10), BELLY.darkened(0.05), 0.0, 0.0, 6, 8)
		var web := Sculpt.MeshBuilder.new()
		for k in 3:
			var middle: Vector3 = palm.lerp((tips[k] + tips[k + 1]) * 0.5, 0.72)
			for tri: Array in [[palm, tips[k], middle], [palm, middle, tips[k + 1]]]:
				var first := web.verts.size()
				for c in 3:
					web.add(tri[c] + Vector3.UP * 0.03, Vector3.UP, Color(0.85, 0.42, 0.62, 0.1), Vector2(0.5, 0.3 + 0.3 * c), Vector2(0, 0.9))
				web.indices.append_array([first, first + 1, first + 2])
		s.take(Sculpt.LEAF, web, arm[2])
	# A fin along the back, tail loops with fins.
	_fin(s, "chest", PackedVector3Array([Vector3(0, 2.35, 0.42), Vector3(0, 1.9, 0.62), Vector3(0, 1.4, 0.88), Vector3(0, 0.8, 1.0), Vector3(0, 0.2, 1.02)]), Vector3.BACK, 0.42)
	var tail := PackedVector3Array([Vector3(0.0, -0.7, 0.75), Vector3(0.1, 0.0, 1.10), Vector3(0.32, 0.80, 1.48), Vector3(0.72, 1.32, 1.40), Vector3(1.18, 1.52, 1.02), Vector3(1.52, 1.86, 0.72)])
	s.tube(["tail_0", "tail_1", "tail_2"], tail, [0.52, 0.44, 0.32, 0.22, 0.13, 0.03], 10, SKIN, BACK, 5)
	_fin(s, "tail_2", PackedVector3Array([Vector3(0.72, 1.45, 1.42), Vector3(1.10, 1.62, 1.08), Vector3(1.40, 1.80, 0.82), Vector3(1.58, 1.98, 0.62)]), Vector3(-0.2, 1, 0.2), 0.46)
	_fin(s, "tail_2", PackedVector3Array([Vector3(1.00, 1.36, 1.18), Vector3(1.24, 1.48, 0.95), Vector3(1.54, 1.80, 0.68)]), Vector3(0.6, -1, 0.1), 0.30)
	# The lantern.
	s.tube(["stalk_0", "stalk_1", "lamp"], PackedVector3Array([Vector3(0, 2.95, -0.22), Vector3(0, 3.45, -0.32), Vector3(0, 3.78, -0.62), Vector3(0, 3.86, -1.05), Vector3(0, 3.66, -1.42)]), [0.11, 0.075, 0.055, 0.045, 0.035], 7, SKIN, BELLY.darkened(0.2), 5)
	s.ball("lamp", Vector3(0, 3.42, -1.46), Vector3(0.21, 0.25, 0.21), SPOT, 0.0, 0.0, 10, 14)
	for i in 4:
		var angle := TAU * i / 4.0 + 0.4
		s.tube(["lamp"], PackedVector3Array([Vector3(0, 3.68, -1.45), Vector3(cos(angle) * 0.25, 3.50, -1.46 + sin(angle) * 0.25), Vector3(cos(angle) * 0.17, 3.18, -1.46 + sin(angle) * 0.17)]), [0.035, 0.035, 0.012], 5, SKIN, BACK, 3)
	# Pads of water lilies on its shoulders and a lotus that opens when it is calm.
	for pad: Array in [[Vector3(-0.42, 3.10, 0.12), 0.34, 0.12], [Vector3(0.40, 3.10, 0.28), 0.28, -0.15], [Vector3(-0.62, 1.78, 0.32), 0.36, 0.5], [Vector3(0.70, 1.70, 0.38), 0.30, -0.55]]:
		_pad(s, "head" if pad[0].y > 2.5 else "chest", pad[0], pad[1], pad[2])
	s.flower("lotus", s.at("lotus") + Vector3(0, 0.08, 0), Vector3(0, 1, 0.1), 0.42, Color(1.0, 0.62, 0.82, 0.2), Color(1.0, 0.85, 0.45, 0.9))


static func _frills(s: Sculpt, on: String, path: PackedVector3Array, length: float, count: int) -> void:
	var b := Sculpt.MeshBuilder.new()
	var way := Sculpt.curve(path, 6)
	for i in count:
		var t := 0.10 + 0.88 * i / (count - 1)
		var k := mini(int(t * (way.size() - 1)), way.size() - 2)
		var at := way[k].lerp(way[k + 1], t * (way.size() - 1) - k)
		var ahead := (way[k + 1] - way[k]).normalized()
		for side: float in [-1.0, 1.0]:
			var out := (Vector3.UP * side + ahead * 0.75 + Vector3.BACK * 0.25).normalized()
			b.leaf(at, out, ahead.cross(out).normalized(), length * (0.55 + 0.6 * sin(t * PI)), 0.12, FRILL.lerp(Color(1.0, 0.70, 0.75, 0.35), t), Vector3(0, 0.3, -1).normalized(), 0.02, 1.0)
	s.take(Sculpt.LEAF, b, on)


static func _fin(s: Sculpt, on: String, root: PackedVector3Array, out: Vector3, high: float) -> void:
	var b := Sculpt.MeshBuilder.new()
	var way := Sculpt.curve(root, 4)
	for i in way.size():
		var t := float(i) / (way.size() - 1)
		var tall := high * (0.35 + 0.65 * sin(t * PI)) * (0.80 + 0.20 * cos(i * PI))
		b.add(way[i] - out * 0.12, Vector3.RIGHT, Color(0.10, 0.40, 0.46, 0), Vector2(t, 0.1), Vector2(0, 0.8))
		b.add(way[i] + out.normalized() * tall, Vector3.RIGHT, Color(0.90, 0.40, 0.66, 0.2), Vector2(t, 1.0), Vector2(0.015, 1.0))
		if i > 0:
			var k := i * 2
			b.indices.append_array([k - 2, k - 1, k, k - 1, k + 1, k])
	s.take(Sculpt.LEAF, b, on)


static func _pad(s: Sculpt, on: String, at: Vector3, size: float, lean: float) -> void:
	var b := Sculpt.MeshBuilder.new()
	var turn := Basis(Vector3.BACK, lean)
	b.add(at, turn * Vector3.UP, Color(0.18, 0.50, 0.30, 0), Vector2(0.5, 0.3), Vector2(0, 1))
	for i in 15:
		var angle := 0.25 + (TAU - 0.5) * i / 14.0
		b.add(at + turn * Vector3(cos(angle) * size, 0.05 + 0.03 * sin(i * 1.7), sin(angle) * size), turn * Vector3.UP, Color(0.34, 0.72, 0.40, 0), Vector2(0.5 + 0.5 * cos(angle), 0.9), Vector2(0, 1))
		if i > 0:
			b.indices.append_array([0, i, i + 1])
	s.take(Sculpt.LEAF, b, on)


static func pose(p: Pose) -> void:
	var awake := 1.0 - p.sleep
	var under := p.more("under") # 1 = below the water
	var breath := sin(p.time * 1.5)
	p.move("root", Vector3(0, -4.6 * smoothstep(0.0, 1.0, under), 0))
	p.turn("belly", -0.10 * p.sleep + 0.5 * under * awake, 0, sin(p.time * 0.8) * 0.03 * awake)
	p.move("belly", Vector3(0, -0.62 * p.sleep + breath * 0.03 * awake, 0.35 * p.sleep))
	p.turn("chest", -0.40 * p.sleep + breath * 0.015, 0, sin(p.time * 0.8 + 0.8) * 0.03 * awake)
	p.turn("neck", -0.30 * p.sleep, p.look * 0.5, 0)
	p.turn("head", 0.30 * p.sleep + sin(p.time * 0.9) * 0.03 * awake, p.look * 0.5, sin(p.time * 0.55) * 0.05 * awake)
	p.turn("jaw", -0.05 - 0.05 * maxf(breath, 0.0) * awake - 0.62 * p.strike - 0.18 * p.wind)
	p.turn("stalk_0", sin(p.time * 1.2) * 0.06 + 0.75 * p.sleep, 0, sin(p.time * 0.8) * 0.10)
	p.turn("stalk_1", sin(p.time * 1.2 - 0.7) * 0.08 + 0.55 * p.sleep, 0, sin(p.time * 0.8 - 0.7) * 0.10)
	p.turn("lamp", -(sin(p.time * 1.2 - 0.7) * 0.08) + 0.6 * p.sleep, 0, sin(p.time * 0.8 - 1.4) * 0.16)
	p.turn("tail_0", 0, sin(p.time * 0.9) * 0.10 + 0.2 * p.sleep, 0)
	p.turn("tail_1", 0.2 * p.sleep, sin(p.time * 0.9 - 0.8) * 0.18, 0.35 * p.sleep)
	p.turn("tail_2", 0, sin(p.time * 0.9 - 1.6) * 0.28, 0.30 * sin(p.time * 0.7) * awake)
	for side in [["l", -1.0], ["r", 1.0]]:
		var n: String = side[0]
		var x: float = side[1]
		p.turn("arm_" + n, -0.22 * p.sleep, 0, 0.0)
		p.move("arm_" + n, Vector3(0, 0.42, 0) * p.sleep)
		p.turn("elbow_" + n, 0.10 * p.sleep)
		p.turn("hand_" + n, 0.45 * p.sleep)
		for i in 3:
			var on := "gill_%s%d" % [n, i]
			var listen := p.more("listen") # the gills stand up when it hears something
			p.turn(on, 0, x * (sin(p.time * 1.4 + i * 0.7) * 0.09 + 0.35 * p.sleep - 0.3 * listen), x * (sin(p.time * 1.1 + i * 0.6) * 0.08 + 0.22 * listen - 0.30 * p.sleep))
		# Leaning back to spit, and the splash of both hands.
		p.turn("arm_" + n, 0.9 * p.wind * (1.0 if p.kind == "splash" else 0.12), 0, 0.5 * x * p.wind * (1.0 if p.kind == "splash" else 0.1))
		p.turn("elbow_" + n, 0.45 * p.wind * (1.0 if p.kind == "splash" else 0.1))
	p.turn("chest", 0.24 * p.wind - 0.30 * p.strike)
	p.turn("neck", 0.26 * p.wind - 0.25 * p.strike)
	p.turn("head", 0.10 * p.wind + 0.05 * p.strike)
	p.turn("chest", 0, 0, sin(p.time * 4.0) * 0.12 * p.stagger)
	p.turn("head", 0.1 * p.stagger, sin(p.time * 4.0 + 1.0) * 0.25 * p.stagger)
	if p.more("rest") > 0.0:
		p.turn("head", 0.10 * p.calm, 0, 0.12 * sin(p.time * 0.9) * p.calm)
		p.move("belly", Vector3(0, -0.25, 0) * p.calm)
	p.size("lotus", smoothstep(0.25, 1.0, p.calm) if p.sleep < 0.99 else 0.0)
