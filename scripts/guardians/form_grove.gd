extends RefCounted
## The warden of the grove: old wood and patience. It walks on its knuckles, with a garden on its back
## that comes into flower again as it grows calm.

const Sculpt = preload("res://scripts/guardians/sculpt.gd")
const Pose = preload("res://scripts/guardians/pose.gd")

const WOOD := Color(0.68, 0.52, 0.47, 0)
const PALE := Color(0.93, 0.78, 0.64, 0)
const DARK := Color(0.50, 0.40, 0.42, 0)
const SAP := Color(1.0, 0.72, 0.30, 1.0)
const FLOWERS := 9


static func look() -> Dictionary:
	return {
		"texture": "bark",
		"skin": { "tiles": 0.42, "grain": 0.95, "own_color": 0.2, "brightness": 1.55, "bump": 1.3, "moss": 0.72, "moss_tint": Color(0.72, 1.05, 0.72),
			"glow_wild": Color(1.0, 0.50, 0.16), "glow_calm": Color(0.45, 1.0, 0.62), "eye_color": Color(0.72, 1.0, 0.62) },
		"gem": { "calm_color": Color(0.5, 1.0, 0.65) },
		"leaf": { "dry_tint": Color(0.75, 0.50, 0.34) },
	}


static func build(s: Sculpt) -> void:
	s.bone("root", "", Vector3.ZERO)
	s.bone("hips", "root", Vector3(0, 1.65, 0.55))
	s.bone("chest", "hips", Vector3(0, 2.35, -0.05))
	s.bone("neck", "chest", Vector3(0, 2.55, -0.95))
	s.bone("head", "neck", Vector3(0, 2.45, -1.35))
	s.bone("beard", "head", Vector3(0, 1.95, -1.75))
	s.bone("crown", "chest", Vector3(0, 3.1, 0.15))
	for side in [["l", -1.0], ["r", 1.0]]:
		var n: String = side[0]
		var x: float = side[1]
		s.bone("arm_" + n, "chest", Vector3(x * 1.15, 2.65, -0.45))
		s.bone("elbow_" + n, "arm_" + n, Vector3(x * 1.68, 1.55, -0.50))
		s.bone("hand_" + n, "elbow_" + n, Vector3(x * 1.55, 0.42, -0.95))
		s.bone("leg_" + n, "hips", Vector3(x * 0.62, 1.45, 0.72))
		s.bone("knee_" + n, "leg_" + n, Vector3(x * 0.92, 0.82, 0.50))
		s.bone("foot_" + n, "knee_" + n, Vector3(x * 0.88, 0.22, 0.85))
	# The trunk: a great hump over a narrow waist.
	s.blob("chest", Vector3(0, 2.4, 0.0), [
		Sculpt.egg(Vector3(0, 2.62, -0.12), Vector3(1.22, 0.98, 1.10), WOOD),
		Sculpt.egg(Vector3(0, 3.02, 0.22), Vector3(0.92, 0.72, 0.88), WOOD),
		Sculpt.egg(Vector3(0, 1.72, 0.55), Vector3(0.82, 0.72, 0.74), WOOD.darkened(0.12)),
		Sculpt.egg(Vector3(0, 2.05, -0.55), Vector3(0.72, 0.70, 0.62), PALE.darkened(0.15)),
		Sculpt.bar(Vector3(-1.05, 2.72, -0.38), Vector3(-1.32, 2.35, -0.45), 0.52, 0.40, WOOD),
		Sculpt.bar(Vector3(1.05, 2.72, -0.38), Vector3(1.32, 2.35, -0.45), 0.52, 0.40, WOOD),
		Sculpt.bar(Vector3(0, 2.62, -0.8), Vector3(0, 2.50, -1.25), 0.52, 0.40, WOOD),
	] as Array[Sculpt.Lump], 20, 0.42, 0.14, 1.5, ["hips", Vector3(0, 1.55, 0.6), 1.0])
	# A hollow in the chest where the sap glows, framed by roots.
	for i in 5:
		var t := (i - 2) / 2.0
		s.tube(["chest"], PackedVector3Array([Vector3(t * 0.80, 2.9 - absf(t) * 0.12, -1.02 + absf(t) * 0.22), Vector3(t * 0.62, 2.35, -1.22 + absf(t) * 0.22), Vector3(t * 0.42, 1.80, -1.02 + absf(t) * 0.12), Vector3(t * 0.30, 1.35, -0.45)]),
				[0.10, 0.13, 0.11, 0.07], 6, WOOD.lightened(0.05), DARK, 3)
	s.ball("chest", Vector3(0, 2.12, -1.0), Vector3(0.42, 0.46, 0.22), SAP)
	# The head: a mask of pale heartwood under a heavy brow.
	s.blob("head", Vector3(0, 2.42, -1.62), [
		Sculpt.egg(Vector3(0, 2.55, -1.55), Vector3(0.62, 0.50, 0.52), WOOD),
		Sculpt.egg(Vector3(0, 2.25, -1.82), Vector3(0.40, 0.46, 0.34), PALE),
		Sculpt.bar(Vector3(-0.52, 2.66, -1.82), Vector3(-0.08, 2.52, -2.08), 0.17, 0.15, WOOD.lightened(0.05)),
		Sculpt.bar(Vector3(0.52, 2.66, -1.82), Vector3(0.08, 2.52, -2.08), 0.17, 0.15, WOOD.lightened(0.05)),
		Sculpt.bar(Vector3(0, 2.50, -2.06), Vector3(0, 2.12, -2.20), 0.09, 0.14, PALE.lightened(0.08)),
		Sculpt.egg(Vector3(0, 1.92, -1.92), Vector3(0.27, 0.18, 0.22), PALE.darkened(0.05)),
		Sculpt.cut(Vector3(-0.26, 2.36, -2.14), Vector3(0.15, 0.10, 0.16), DARK),
		Sculpt.cut(Vector3(0.26, 2.36, -2.14), Vector3(0.15, 0.10, 0.16), DARK),
	] as Array[Sculpt.Lump], 18, 0.14, 0.05, 2.4)
	for x: float in [-1.0, 1.0]:
		s.ball("head", Vector3(x * 0.255, 2.35, -2.02), Vector3(0.10, 0.085, 0.07), Color(1, 1, 1, 1), 1.0)
		# Antlers of branches, each with a few leaves.
		var root := Vector3(x * 0.40, 2.85, -1.55)
		s.tube(["head"], PackedVector3Array([root, root + Vector3(x * 0.42, 0.42, 0.10), root + Vector3(x * 0.72, 1.00, -0.02), root + Vector3(x * 0.60, 1.62, -0.20)]), [0.15, 0.12, 0.085, 0.03], 8, WOOD, PALE, 4, 0.07)
		s.tube(["head"], PackedVector3Array([root + Vector3(x * 0.42, 0.42, 0.10), root + Vector3(x * 0.95, 0.56, 0.28), root + Vector3(x * 1.35, 0.98, 0.30)]), [0.10, 0.07, 0.025], 6, WOOD, PALE, 4, 0.05)
		s.tube(["head"], PackedVector3Array([root + Vector3(x * 0.70, 0.95, 0.0), root + Vector3(x * 1.05, 1.28, -0.10), root + Vector3(x * 1.12, 1.68, -0.02)]), [0.075, 0.05, 0.02], 6, WOOD, PALE, 3, 0.05)
		s.tube(["head"], PackedVector3Array([root + Vector3(x * 0.15, 0.2, 0.0), root + Vector3(x * 0.12, 0.62, -0.28), root + Vector3(x * 0.28, 0.98, -0.42)]), [0.07, 0.05, 0.02], 6, WOOD, PALE, 3, 0.05)
		for tip: Vector3 in [Vector3(x * 0.60, 1.66, -0.20), Vector3(x * 1.36, 1.0, 0.30), Vector3(x * 1.12, 1.70, -0.02)]:
			s.tuft("head", root + tip, Vector3(0.24, 0.16, 0.24), 16, 0.20, Color(0.10, 0.36, 0.30, 0), Color(0.45, 0.80, 0.48, 0), int(tip.length() * 90.0), false)
	# The beard, of hanging roots.
	for i in 9:
		var t := (i - 4) / 4.0
		var from := Vector3(t * 0.26, 1.98 + absf(t) * 0.10, -2.02 + absf(t) * 0.18)
		s.tube(["head", "beard"], PackedVector3Array([from, from + Vector3(t * 0.06, -0.28, -0.04), from + Vector3(t * 0.12, -0.62 + absf(t) * 0.15, 0.03), from + Vector3(t * 0.08, -0.95 + absf(t) * 0.32, -0.02)]), [0.06, 0.05, 0.034, 0.008], 5, PALE.darkened(0.12), DARK, 3)
	# Limbs of wound roots.
	for side in [["l", -1.0], ["r", 1.0]]:
		var n: String = side[0]
		var x: float = side[1]
		var arm := ["arm_" + n, "elbow_" + n, "hand_" + n]
		var path := PackedVector3Array([s.at(arm[0]) + Vector3(-x * 0.15, 0.10, 0.05), s.at(arm[0]) + Vector3(x * 0.32, -0.45, 0.02), s.at(arm[1]), s.at(arm[1]) + Vector3(-x * 0.02, -0.55, -0.25), s.at(arm[2])])
		s.braid(arm, path, [0.50, 0.44, 0.36, 0.42, 0.40], 5, 0.56, 0.55, 8, WOOD, PALE.darkened(0.12), 3)
		s.blob(arm[2], s.at(arm[2]) + Vector3(0, -0.05, -0.05), [
			Sculpt.egg(s.at(arm[2]) + Vector3(0, -0.02, 0), Vector3(0.46, 0.38, 0.46), WOOD),
			Sculpt.egg(s.at(arm[2]) + Vector3(0, -0.22, -0.22), Vector3(0.42, 0.22, 0.36), PALE.darkened(0.1)),
		] as Array[Sculpt.Lump], 9, 0.2, 0.10, 2.2)
		for k in 4: # knuckles that end in roots
			var spread := (k - 1.5) * 0.30
			var from: Vector3 = s.at(arm[2]) + Vector3(spread * 0.75, -0.08, -0.28)
			s.tube([arm[2]], PackedVector3Array([from, from + Vector3(spread * 0.35, 0.0, -0.26), from + Vector3(spread * 0.7, -0.20, -0.44), from + Vector3(spread * 0.95, -0.36, -0.52)]), [0.15, 0.14, 0.10, 0.03], 7, WOOD, PALE, 3, 0.05)
		var leg := ["leg_" + n, "knee_" + n, "foot_" + n]
		s.braid(leg, PackedVector3Array([s.at(leg[0]) + Vector3(-x * 0.1, 0.12, 0), s.at(leg[1]), s.at(leg[2])]), [0.46, 0.38, 0.34], 4, 0.62, 0.35, 7, WOOD.darkened(0.08), WOOD, 5)
		for k in 5:
			var angle := -0.5 * PI + (k - 2) * 0.62
			var out := Vector3(cos(angle), 0, sin(angle))
			var from: Vector3 = s.at(leg[2]) + out * 0.12
			s.tube([leg[2]], PackedVector3Array([from + Vector3.UP * 0.08, from + out * 0.32, from + out * 0.62 + Vector3.DOWN * 0.18]), [0.17, 0.12, 0.035], 6, WOOD, DARK, 3, 0.05)
		# Bracket mushrooms on the shoulders, softly lit.
		for k in 3:
			var at := Vector3(x * (1.32 + k * 0.10), 3.02 - k * 0.22, 0.05 + k * 0.20)
			s.ball("chest", at, Vector3(0.27 - k * 0.04, 0.07, 0.24 - k * 0.03), Color(0.95, 0.62, 0.42, 0.0), 0.0, 0.0, 6, 12)
			s.ball("chest", at + Vector3.DOWN * 0.05, Vector3(0.23 - k * 0.04, 0.04, 0.20 - k * 0.03), Color(1.0, 0.8, 0.5, 0.55), 0.0, 0.0, 4, 10)
	# The garden on its back.
	s.tuft("crown", Vector3(0, 3.62, 0.32), Vector3(0.88, 0.42, 0.78), 150, 0.30, Color(0.07, 0.30, 0.27, 0), Color(0.42, 0.78, 0.46, 0), 3)
	s.tuft("crown", Vector3(-0.62, 3.40, 0.62), Vector3(0.52, 0.32, 0.50), 70, 0.26, Color(0.07, 0.28, 0.28, 0), Color(0.36, 0.72, 0.52, 0), 4)
	s.tuft("crown", Vector3(0.66, 3.44, 0.48), Vector3(0.50, 0.34, 0.48), 70, 0.26, Color(0.08, 0.32, 0.26, 0), Color(0.50, 0.80, 0.44, 0), 5)
	s.tube(["crown"], PackedVector3Array([Vector3(0.1, 3.4, 0.4), Vector3(0.0, 4.0, 0.50), Vector3(0.22, 4.45, 0.42), Vector3(0.12, 4.85, 0.30)]), [0.16, 0.12, 0.09, 0.05], 7, WOOD, PALE, 4, 0.06)
	s.tuft("crown", Vector3(0.12, 4.92, 0.30), Vector3(0.62, 0.34, 0.62), 90, 0.27, Color(0.10, 0.36, 0.28, 0), Color(0.56, 0.86, 0.46, 0), 6)
	# Hanging moss at the sides.
	for i in 12:
		var angle := PI * 0.12 + PI * 0.76 * i / 11.0
		var out := Vector3(cos(angle), 0, sin(angle))
		var from := Vector3(0, 3.02, 0.1) + out * Vector3(1.15, 0, 1.08)
		s.tube(["chest"], PackedVector3Array([from, from + out * 0.12 + Vector3.DOWN * 0.35, from + out * 0.08 + Vector3.DOWN * (0.75 + 0.25 * sin(i * 2.7))]), [0.05, 0.05, 0.01], 5, Color(0.36, 0.62, 0.42, 0), Color(0.36, 0.66, 0.42, 0), 3)
	var petals := [Color(1.0, 0.55, 0.72, 0.15), Color(1.0, 0.82, 0.45, 0.15), Color(0.80, 0.62, 1.0, 0.15)]
	var spots := [Vector3(0.0, 4.02, -0.05), Vector3(-0.62, 3.74, 0.25), Vector3(0.68, 3.78, 0.18), Vector3(-0.30, 3.98, 0.55), Vector3(0.42, 3.95, 0.72), Vector3(0.12, 5.26, 0.22), Vector3(-0.88, 3.60, 0.75), Vector3(0.55, 5.02, 0.05), Vector3(-0.30, 5.05, 0.05)]
	for i in FLOWERS:
		s.bone("flower_%d" % i, "crown", spots[i])
		s.flower("flower_%d" % i, spots[i], spots[i] - Vector3(0, 3.0, 0.3) if i not in [5, 7, 8] else Vector3(spots[i].x, 1, -0.6), 0.30, petals[i % 3], Color(1.0, 0.9, 0.5, 0.9))


static func pose(p: Pose) -> void:
	var awake := 1.0 - p.sleep
	var breath := sin(p.time * 1.3)
	# Asleep: sunk on its haunches, head on its arms.
	p.move("hips", Vector3(0, -0.72, 0.10) * p.sleep)
	p.turn("hips", -0.10 * p.sleep)
	p.turn("chest", -0.34 * p.sleep + breath * 0.012 * awake)
	p.turn("neck", 0.10 * p.sleep)
	p.turn("head", 0.02 * p.sleep)
	p.move("neck", Vector3(0, 0.25, -0.20) * p.sleep)
	for side in [["l", -1.0, 0.0], ["r", 1.0, 0.5]]:
		var n: String = side[0]
		var x: float = side[1]
		p.turn("arm_" + n, 0.62 * p.sleep, 0.22 * x * p.sleep, 0.16 * x * p.sleep)
		p.turn("elbow_" + n, 0.52 * p.sleep, 0, -0.55 * x * p.sleep)
		p.turn("hand_" + n, -0.70 * p.sleep)
		p.turn("leg_" + n, 0.95 * p.sleep, 0, 0.18 * x * p.sleep)
		p.turn("knee_" + n, -1.35 * p.sleep)
		p.turn("foot_" + n, 0.50 * p.sleep)
		# Walking on its knuckles: an arm and the leg across go together.
		var step := fposmod(p.phase + float(side[2]), 1.0)
		var lift := maxf(sin(step * TAU), 0.0) * p.walk
		var swing := cos(step * TAU) * p.walk
		p.turn("arm_" + n, swing * 0.30 + lift * 0.25, 0, lift * 0.12 * x)
		p.turn("elbow_" + n, lift * 0.45)
		p.turn("hand_" + n, -swing * 0.22 - lift * 0.3)
		var other := fposmod(p.phase + float(side[2]) + 0.5, 1.0)
		var up := maxf(sin(other * TAU), 0.0) * p.walk
		p.turn("leg_" + n, cos(other * TAU) * 0.30 * p.walk + up * 0.40)
		p.turn("knee_" + n, -up * 0.75)
	p.move("hips", Vector3(0, absf(sin(p.phase * TAU)) * 0.07 * p.walk, 0))
	p.turn("hips", 0, 0, sin(p.phase * TAU) * 0.045 * p.walk)
	p.turn("neck", breath * 0.02 * awake, p.look * 0.5, 0)
	p.turn("head", 0, p.look * 0.5, sin(p.time * 0.6) * 0.03 * awake)
	p.turn("beard", sin(p.time * 1.7) * 0.06 - p.walk * 0.05, 0, sin(p.time * 1.1) * 0.05 + sin(p.phase * TAU) * 0.10 * p.walk)
	p.turn("crown", sin(p.time * 1.1) * 0.015, 0, cos(p.time * 0.9) * 0.018 + sin(p.phase * TAU) * 0.03 * p.walk)
	# The stamp: it rears up with both arms and comes down.
	var up_ := smoothstep(0.0, 1.0, p.wind) * (1.0 - p.sleep)
	var down := p.strike
	p.turn("hips", 0.34 * up_ - 0.10 * down)
	p.turn("chest", 0.42 * up_ - 0.16 * down)
	p.turn("head", -0.30 * up_ + 0.12 * down)
	p.move("hips", Vector3(0, 0.18 * up_ - 0.25 * down, 0.15 * up_))
	for side in [["l", -1.0], ["r", 1.0]]:
		p.turn("arm_" + side[0], 1.25 * up_ + 0.10 * down, 0, 0.35 * up_ * side[1])
		p.turn("elbow_" + side[0], 0.55 * up_ - 0.2 * down)
		p.turn("leg_" + side[0], -0.34 * up_ + 0.15 * down)
	# Tripped, or at peace: it sways, or sits down and looks up.
	p.turn("chest", 0, 0, sin(p.time * 5.0) * 0.08 * p.stagger)
	p.turn("head", -0.35 * p.stagger, sin(p.time * 5.0 + 1.0) * 0.2 * p.stagger)
	var rest := p.calm if p.more("rest") > 0.0 else 0.0
	p.move("hips", Vector3(0, -0.42, 0.12) * rest * awake)
	p.turn("neck", 0.22 * rest * awake)
	p.turn("head", 0.16 * rest * awake, 0, 0.08 * sin(p.time * 0.8) * rest)
	for side in [["l", -1.0], ["r", 1.0]]:
		p.turn("arm_" + side[0], 0.36 * rest * awake, 0, 0.10 * rest * side[1] * awake)
		p.turn("elbow_" + side[0], 0.30 * rest * awake)
		p.turn("leg_" + side[0], 0.60 * rest * awake)
		p.turn("knee_" + side[0], -0.85 * rest * awake)
		p.turn("foot_" + side[0], 0.3 * rest * awake)
	for i in FLOWERS:
		p.size("flower_%d" % i, smoothstep(float(i) / FLOWERS, float(i + 1.5) / FLOWERS, p.calm * 1.15) * 1.25 * (1.0 if p.sleep < 0.99 else 0.0))
