extends RefCounted
## The counter of the hollow: a hooded figure of crystal and carved stone that floats. It has counted
## every night. The five lights in its halo show how far it is.

const Sculpt = preload("res://scripts/guardians/sculpt.gd")
const Pose = preload("res://scripts/guardians/pose.gd")

const STONE := Color(0.60, 0.53, 0.72, 0)
const DARK := Color(0.26, 0.22, 0.34, 0)
const GOLD := Color(0.98, 0.72, 0.36, 0)
const LINE := Color(1, 1, 1, 1)
const VIOLET := Color(0.56, 0.34, 0.95, 1.0)
const ROSE := Color(0.88, 0.42, 0.85, 1.0)
const DEEP := Color(0.32, 0.30, 0.85, 1.0)


static func look() -> Dictionary:
	return {
		"texture": "stone_block",
		"skin": { "tiles": 0.5, "grain": 0.7, "own_color": 0.15, "brightness": 1.35, "bump": 0.45, "moss": 0.16,
			"glow_wild": Color(0.82, 0.42, 1.0), "glow_calm": Color(0.35, 1.0, 0.95), "eye_color": Color(0.55, 1.0, 1.0) },
		"gem": { "calm_color": Color(0.22, 0.72, 0.92), "glow": 1.15 },
	}


static func build(s: Sculpt) -> void:
	s.bone("root", "", Vector3.ZERO)
	s.bone("body", "root", Vector3(0, 2.35, 0))
	s.bone("chest", "body", Vector3(0, 3.0, 0))
	s.bone("head", "chest", Vector3(0, 3.62, -0.12))
	s.bone("halo", "chest", Vector3(0, 3.70, 0.46))
	s.bone("skirt", "body", Vector3(0, 2.2, 0))
	for i in 5:
		var angle := PI * 0.5 + (i - 2) * 0.52
		s.bone("count_%d" % i, "halo", s.at("halo") + Vector3(cos(angle) * -1.32, sin(angle) * 1.32, 0))
	for i in 8:
		var angle := TAU * i / 8.0 + 0.2
		s.bone("shard_%d" % i, "skirt", Vector3(cos(angle) * 0.62, 2.05, sin(angle) * 0.55))
	for side in [["l", -1.0], ["r", 1.0]]:
		s.bone("shoulder_" + side[0], "chest", Vector3(side[1] * 0.98, 3.12, 0.02))
		s.bone("hand_" + side[0], "root", Vector3(side[1] * 1.55, 2.05, -0.55))
	# The core: a tall crystal in a corset of stone.
	s.gem("body", Vector3(0, 2.15, 0), Vector3.DOWN, 3.0, 0.50, VIOLET, 3, true)
	s.gem("body", Vector3(0, 1.75, 0.0), Vector3(0.12, -1, 0.1), 1.35, 0.20, DEEP, 5)
	s.gem("body", Vector3(0.10, 1.8, 0.05), Vector3(-0.22, -1, -0.12), 1.05, 0.16, ROSE, 6)
	s.blob("chest", Vector3(0, 2.95, 0.02), [
		Sculpt.egg(Vector3(0, 3.02, 0.06), Vector3(0.80, 0.48, 0.52), STONE),
		Sculpt.bar(Vector3(-0.55, 3.16, 0.04), Vector3(0.55, 3.16, 0.04), 0.33, 0.33, STONE),
		Sculpt.egg(Vector3(0, 2.62, 0.06), Vector3(0.56, 0.36, 0.42), STONE.darkened(0.12)),
		Sculpt.cut(Vector3(0, 2.96, -0.52), Vector3(0.27, 0.36, 0.26), DARK),
	] as Array[Sculpt.Lump], 16, 0.2, 0.05, 1.8)
	s.gem("chest", Vector3(0, 2.96, -0.42), Vector3.UP, 0.62, 0.15, ROSE, 8, true)
	s.hoop("chest", Vector3(0, 2.96, -0.40), Basis(Vector3.RIGHT, PI * 0.5), 0.33, 0.06, 0.05, 0.0, TAU, GOLD, LINE, 1.0, 0, 28)
	s.hoop("chest", Vector3(0, 2.50, 0.05), Basis.IDENTITY, 0.52, 0.09, 0.07, 0.0, TAU, GOLD, LINE, 1.0, 18, 36)
	s.hoop("body", Vector3(0, 2.16, 0.02), Basis.IDENTITY, 0.58, 0.11, 0.09, 0.0, TAU, STONE, LINE, 0.0, 16, 32)
	# A hood of stone around a face with one great eye.
	s.blob("head", Vector3(0, 3.95, 0.0), [
		Sculpt.egg(Vector3(0, 3.98, 0.08), Vector3(0.52, 0.62, 0.50), STONE),
		Sculpt.bar(Vector3(0, 4.35, 0.10), Vector3(0, 4.86, 0.32), 0.34, 0.08, STONE),
		Sculpt.bar(Vector3(-0.40, 3.80, -0.18), Vector3(-0.22, 3.42, -0.22), 0.17, 0.10, STONE.lightened(0.05)),
		Sculpt.bar(Vector3(0.40, 3.80, -0.18), Vector3(0.22, 3.42, -0.22), 0.17, 0.10, STONE.lightened(0.05)),
		Sculpt.bar(Vector3(-0.40, 4.10, -0.22), Vector3(0, 4.40, -0.34), 0.13, 0.13, STONE.lightened(0.05)),
		Sculpt.bar(Vector3(0.40, 4.10, -0.22), Vector3(0, 4.40, -0.34), 0.13, 0.13, STONE.lightened(0.05)),
		Sculpt.cut(Vector3(0, 3.92, -0.46), Vector3(0.33, 0.40, 0.24), DARK),
	] as Array[Sculpt.Lump], 18, 0.12, 0.035, 2.2)
	s.ball("head", Vector3(0, 3.95, -0.20), Vector3(0.30, 0.40, 0.14), DARK, 0.0, 0.0, 10, 16)
	s.ball("head", Vector3(0, 4.00, -0.35), Vector3(0.145, 0.145, 0.07), LINE, 1.0, 0.0, 10, 18)
	s.hoop("head", Vector3(0, 4.00, -0.34), Basis(Vector3.RIGHT, PI * 0.5), 0.205, 0.035, 0.03, 0.0, TAU, GOLD, GOLD, 1.0, 0, 24)
	for i in 3: # small lights under the eye
		s.ball("head", Vector3((i - 1) * 0.11, 3.70 - 0.015 * (1 - absi(i - 1)), -0.33), Vector3.ONE * 0.028, LINE, 1.0, 0.0, 5, 7)
	for x: float in [-1.0, 1.0]:
		s.gem("head", Vector3(x * 0.40, 4.12, 0.10), Vector3(x * 0.85, 1.0, 0.32), 0.85, 0.11, VIOLET, 20 + int(x))
		s.gem("head", Vector3(x * 0.44, 3.92, 0.12), Vector3(x * 1.0, 0.42, 0.42), 0.62, 0.09, ROSE, 24 + int(x))
	# The halo with its five marks, behind the head.
	var upright := Basis(Vector3.RIGHT, -PI * 0.5)
	s.hoop("halo", s.at("halo"), upright, 1.32, 0.07, 0.10, -0.52 - TAU * 0.0, PI + 0.52, STONE.lightened(0.05), LINE, 0.0, 42, 70)
	s.hoop("halo", s.at("halo"), upright, 1.10, 0.035, 0.035, -0.62, PI + 0.62, GOLD, GOLD, 1.0, 0, 50)
	for i in 5:
		var at: Vector3 = s.at("count_%d" % i)
		s.hoop("halo", at, upright, 0.17, 0.06, 0.035, 0.0, TAU, GOLD, GOLD, 1.0, 0, 18)
		s.gem("count_%d" % i, at, (at - s.at("halo")).normalized(), 0.52, 0.12, Color(0.45, 1.0, 0.95, 0.3), 30 + i, true)
	for i in 7:
		var angle := PI * 0.5 + (i - 3) * 0.47 + 0.0
		var out := Vector3(cos(angle), sin(angle), 0)
		s.gem("halo", s.at("halo") + out * (1.62 if i % 2 == 1 else 1.70), out, 0.62 if i % 2 == 1 else 0.38, 0.09, DEEP, 40 + i)
	# Shoulders and floating hands.
	for side in [["l", -1.0], ["r", 1.0]]:
		var x: float = side[1]
		var on: String = "shoulder_" + side[0]
		var at: Vector3 = s.at(on)
		s.blob(on, at, [
			Sculpt.egg(at + Vector3(x * 0.05, 0.04, 0), Vector3(0.42, 0.30, 0.42), STONE, Vector3(0, 0, x * -0.35)),
			Sculpt.egg(at + Vector3(x * 0.26, -0.18, 0), Vector3(0.26, 0.30, 0.34), STONE.darkened(0.08), Vector3(0, 0, x * -0.35)),
		] as Array[Sculpt.Lump], 11, 0.12, 0.05, 2.0)
		s.hoop(on, at + Vector3(x * 0.10, -0.03, 0), Basis(Vector3.BACK, x * -0.95), 0.44, 0.05, 0.04, 0.0, TAU, GOLD, LINE, 1.0, 0, 26)
		for i in 3:
			s.gem(on, at + Vector3(x * 0.08, 0.20, (i - 1) * 0.20), Vector3(x * 0.55, 1.0, (i - 1) * 0.45), 0.72 - absf(i - 1) * 0.2, 0.12, VIOLET, 50 + i + int(x) * 5)
		var hand: String = "hand_" + side[0]
		var palm: Vector3 = s.at(hand)
		s.blob(hand, palm, [
			Sculpt.egg(palm + Vector3(0, 0.20, 0.02), Vector3(0.21, 0.34, 0.19), STONE),
			Sculpt.egg(palm + Vector3(0, -0.12, -0.02), Vector3(0.25, 0.20, 0.17), STONE.lightened(0.05)),
		] as Array[Sculpt.Lump], 9, 0.12, 0.04, 2.0)
		s.hoop(hand, palm + Vector3(0, 0.24, 0.02), Basis.IDENTITY, 0.235, 0.05, 0.04, 0.0, TAU, GOLD, LINE, 1.0, 0, 20)
		for i in 4:
			var t := (i - 1.5) / 1.5
			s.gem(hand, palm + Vector3(t * 0.18, -0.22, -0.03), Vector3(t * 0.42, -1.0, -0.22), 0.62 - absf(t) * 0.12, 0.075, VIOLET, 60 + i)
		s.gem(hand, palm + Vector3(-x * 0.22, -0.02, -0.05), Vector3(-x * 1.0, -0.55, -0.45), 0.42, 0.07, VIOLET, 66)
		s.gem(hand, palm + Vector3(0, 0.45, 0.04), Vector3(-x * 0.35, 1.0, 0.25), 0.66, 0.12, DEEP, 67)
	# A skirt of hanging shards.
	for i in 8:
		var on := "shard_%d" % i
		var at: Vector3 = s.at(on)
		var out := Vector3(at.x, 0, at.z).normalized()
		s.gem(on, at + Vector3(0, 0.12, 0), out * 0.24 + Vector3.DOWN, 1.65 - 0.35 * (i % 2), 0.21, [VIOLET, DEEP, ROSE][i % 3], 70 + i)
		s.stone(on, at + Vector3(0, 0.08, 0) + out * 0.06, Vector3(0.24, 0.17, 0.20), Vector3(0, -atan2(at.z, at.x), 0), 5, 90 + i, STONE)


static func pose(p: Pose) -> void:
	var awake := 1.0 - p.sleep
	var bob := sin(p.time * 1.2) * 0.10 * awake
	p.move("body", Vector3(0, bob - 0.68 * p.sleep + 0.22 * p.wind * awake - 0.35 * p.stagger, 0.0))
	p.turn("body", -0.06 * p.sleep + 0.10 * p.wind - 0.16 * p.strike + 0.05 * p.walk * sin(p.phase), 0, sin(p.time * 0.7) * 0.02 * awake)
	p.turn("head", -0.42 * p.sleep + 0.14 * p.wind + sin(p.time * 0.9) * 0.03 * awake, p.look, sin(p.time * 0.5) * 0.05 * awake)
	p.turn("halo", 0, 0, sin(p.time * 0.4) * 0.10 * awake)
	p.move("halo", Vector3(0, -0.10 * p.sleep, 0.08 * sin(p.time * 0.8) * awake))
	p.turn("skirt", 0, p.time * 0.25 * awake)
	for i in 8:
		var angle := TAU * i / 8.0 + 0.2
		var out := Vector3(cos(angle), 0, sin(angle))
		var open := 0.10 + 0.10 * sin(p.time * 1.4 + i) * awake + 0.75 * p.wind + 0.25 * p.stagger + 0.35 * p.more("rest") * p.calm - 0.06 * p.sleep
		p.spin("shard_%d" % i, Quaternion(Vector3.UP.cross(out).normalized(), -open))
		p.move("shard_%d" % i, out * 0.25 * p.wind + Vector3(0, sin(p.time * 1.2 - 0.6) * 0.05 * awake, 0))
	for side in [["l", -1.0], ["r", 1.0]]:
		var x: float = side[1]
		var n: String = side[0]
		p.move("shoulder_" + n, Vector3(x * 0.05, sin(p.time * 1.2 - 0.5) * 0.05 * awake + 0.12 * p.wind, 0))
		var rest := Vector3(0, sin(p.time * 1.2 - 0.9 + x) * 0.12, sin(p.time * 0.7 + x) * 0.08) * awake
		var asleep := Vector3(-x * 1.12, 0.10, -0.12) * p.sleep # folded over the heart
		var raised := Vector3(x * 0.35, 1.75, -0.25) * p.wind + Vector3(-x * 0.1, -0.35, -0.75) * p.strike
		var peace := Vector3(-x * 0.65, 0.25, -0.30) * p.more("rest") * p.calm * awake
		p.move("hand_" + n, rest + asleep + raised + peace)
		p.turn("hand_" + n, 0.5 * p.sleep + 2.4 * p.wind + 1.1 * p.strike + 1.9 * p.more("rest") * p.calm * awake, 0, x * (0.9 * p.sleep + 0.25 * p.wind))
	p.turn("body", 0, 0, sin(p.time * 6.0) * 0.10 * p.stagger)
	p.turn("head", -0.3 * p.stagger, sin(p.time * 5.0) * 0.3 * p.stagger)
	for i in 5: # `count` = how many lights of the halo are on
		p.size("count_%d" % i, lerpf(0.42, 1.0, clampf(p.more("count") - i, 0.0, 1.0)) * (1.0 + 0.25 * sin(p.time * 5.0 + i) * float(p.more("count") > i) * 0.3))
