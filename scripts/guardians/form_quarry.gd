extends RefCounted
## The bearer of the quarry: a mountain on four legs. Three plates of old stone lie over the bell that
## it carries in its back; they come off when it runs into something as hard as itself.

const Sculpt = preload("res://scripts/guardians/sculpt.gd")
const Pose = preload("res://scripts/guardians/pose.gd")

const ROCK := Color(0.52, 0.46, 0.58, 0)
const DEEP := Color(0.38, 0.33, 0.44, 0)
const PLATE := Color(0.90, 0.72, 0.60, 0)
const VEIN := Color(1.0, 0.66, 0.30, 1.0)
const AMBER := Color(1.0, 0.56, 0.16, 1.0)
const GOLD := Color(0.95, 0.70, 0.36, 0)


static func look() -> Dictionary:
	return {
		"texture": "rock",
		"skin": { "tiles": 0.40, "grain": 0.95, "own_color": 0.25, "brightness": 1.5, "bump": 1.2, "moss": 0.40,
			"glow_wild": Color(1.0, 0.46, 0.12), "glow_calm": Color(0.30, 1.0, 0.92), "eye_color": Color(0.55, 1.0, 0.95) },
		"gem": { "calm_color": Color(0.20, 0.85, 0.80), "glow": 1.25 },
	}


static func build(s: Sculpt) -> void:
	s.bone("root", "", Vector3.ZERO)
	s.bone("body", "root", Vector3(0, 1.95, 0.35))
	s.bone("chest", "body", Vector3(0, 2.0, -0.55))
	s.bone("neck", "chest", Vector3(0, 1.95, -1.35))
	s.bone("head", "neck", Vector3(0, 1.75, -1.85))
	s.bone("jaw", "head", Vector3(0, 1.40, -2.0))
	s.bone("tail", "body", Vector3(0, 1.75, 1.75))
	s.bone("club", "tail", Vector3(0, 1.35, 2.55))
	for i in 3:
		s.bone("plate_%d" % i, "chest" if i == 0 else "body", Vector3(0, 2.75 - absf(i - 0.6) * 0.18, -0.85 + i * 1.02))
	for side in [["l", -1.0], ["r", 1.0]]:
		var n: String = side[0]
		var x: float = side[1]
		s.bone("arm_" + n, "chest", Vector3(x * 1.10, 1.90, -0.85))
		s.bone("elbow_" + n, "arm_" + n, Vector3(x * 1.34, 1.08, -0.80))
		s.bone("hand_" + n, "elbow_" + n, Vector3(x * 1.32, 0.36, -0.98))
		s.bone("leg_" + n, "body", Vector3(x * 0.92, 1.62, 1.15))
		s.bone("knee_" + n, "leg_" + n, Vector3(x * 1.08, 0.98, 1.02))
		s.bone("foot_" + n, "knee_" + n, Vector3(x * 1.05, 0.32, 1.22))
	s.blob("body", Vector3(0, 1.95, 0.20), [
		Sculpt.egg(Vector3(0, 2.10, -0.72), Vector3(1.28, 0.98, 0.98), ROCK),
		Sculpt.egg(Vector3(0, 1.98, 0.45), Vector3(1.10, 0.86, 1.15), ROCK),
		Sculpt.egg(Vector3(0, 1.78, 1.20), Vector3(0.98, 0.76, 0.78), ROCK.darkened(0.1)),
		Sculpt.egg(Vector3(0, 1.42, 0.10), Vector3(0.82, 0.45, 1.30), DEEP),
		Sculpt.bar(Vector3(0, 2.0, -1.2), Vector3(0, 1.85, -1.75), 0.72, 0.58, ROCK),
	] as Array[Sculpt.Lump], 15, 0.35, 0.18, 1.3, ["chest", Vector3(0, 2.0, -1.0), 1.7])
	# Veins of ore between the slabs of its flanks.
	for x: float in [-1.0, 1.0]:
		for i in 4:
			var z := -1.15 + i * 0.72
			s.tube(["chest" if i < 2 else "body"], PackedVector3Array([Vector3(x * 1.02, 2.62, z), Vector3(x * (1.27 - absf(i - 1.0) * 0.05), 2.1, z + 0.18), Vector3(x * 1.10, 1.55, z + 0.05), Vector3(x * 0.72, 1.15, z + 0.2)]), [0.03, 0.075, 0.07, 0.03], 5, VEIN, VEIN, 3, 0.12)
			s.stone("chest" if i < 2 else "body", Vector3(x * 1.10, 1.92 - (i % 2) * 0.12, z + 0.46), Vector3(0.24, 0.52, 0.33), Vector3(0.1, x * 0.2, x * 0.14), 4, 40 + i + int(x * 10.0), PLATE.darkened(0.18))
	# The bell in its back.
	s.ball("body", Vector3(0, 2.62, 0.10), Vector3(0.70, 0.46, 0.95), VEIN, 0.0, 0.0, 10, 18)
	s.hoop("body", Vector3(0, 2.72, 0.10), Basis.IDENTITY, 0.86, 0.12, 0.12, 0.0, TAU, GOLD, VEIN, 0.9, 24, 40)
	for i in 9:
		var angle := TAU * i / 9.0
		var out := Vector3(cos(angle) * 0.62, 0.0, sin(angle) * 0.86)
		s.gem("body", Vector3(0, 2.66, 0.10) + out * 0.62, out * 0.7 + Vector3.UP, 0.62 + 0.22 * (i % 2), 0.13, AMBER, 60 + i)
	s.gem("body", Vector3(0, 2.72, 0.10), Vector3(0.05, 1, 0.02), 1.10, 0.23, AMBER, 70)
	# The three plates, each of layered slabs with crystals along the ridge.
	for i in 3:
		var on := "plate_%d" % i
		var at: Vector3 = s.at(on)
		var wide: float = [1.0, 1.08, 0.9][i]
		s.stone(on, at + Vector3(0, 0.36, 0), Vector3(0.92 * wide, 0.40, 0.66), Vector3(-0.10 + i * 0.10, 0, 0), 7, 11 + i * 7, PLATE)
		for x: float in [-1.0, 1.0]:
			s.stone(on, at + Vector3(x * 0.96 * wide, -0.02, 0.02), Vector3(0.52, 0.36, 0.62), Vector3(0.05, 0, x * -0.85), 5, 12 + i * 7 + int(x), PLATE.darkened(0.08))
			s.stone(on, at + Vector3(x * 1.26 * wide, -0.50, 0.06), Vector3(0.32, 0.30, 0.50), Vector3(0, 0, x * -1.15), 4, 15 + i * 7 + int(x), PLATE.darkened(0.16))
			s.gem(on, at + Vector3(x * 0.40, 0.58, 0.05), Vector3(x * 0.45, 1, 0.15), 0.62, 0.13, AMBER, 80 + i * 4 + int(x))
		s.gem(on, at + Vector3(0, 0.62, 0), Vector3(0.04, 1, 0.20), [0.95, 1.25, 0.85][i], 0.19, AMBER, 90 + i)
		s.gem(on, at + Vector3(0.08, 0.60, -0.28), Vector3(0.15, 1, -0.30), 0.50, 0.11, AMBER, 95 + i)
	# The head, low and broad, made to push.
	s.blob("head", Vector3(0, 1.72, -2.10), [
		Sculpt.egg(Vector3(0, 1.80, -2.02), Vector3(0.72, 0.52, 0.62), ROCK),
		Sculpt.egg(Vector3(0, 1.58, -2.48), Vector3(0.50, 0.36, 0.42), ROCK.lightened(0.08)),
		Sculpt.bar(Vector3(-0.62, 2.02, -2.22), Vector3(-0.12, 1.92, -2.62), 0.19, 0.16, ROCK.lightened(0.05)),
		Sculpt.bar(Vector3(0.62, 2.02, -2.22), Vector3(0.12, 1.92, -2.62), 0.19, 0.16, ROCK.lightened(0.05)),
		Sculpt.cut(Vector3(-0.40, 1.80, -2.56), Vector3(0.20, 0.12, 0.18), DEEP),
		Sculpt.cut(Vector3(0.40, 1.80, -2.56), Vector3(0.20, 0.12, 0.18), DEEP),
	] as Array[Sculpt.Lump], 12, 0.16, 0.08, 1.9)
	s.stone("head", Vector3(0, 2.18, -2.22), Vector3(0.70, 0.26, 0.60), Vector3(0.32, 0, 0), 6, 31, PLATE)
	s.stone("head", Vector3(0, 1.98, -2.70), Vector3(0.36, 0.24, 0.24), Vector3(0.5, 0, 0), 5, 32, PLATE.lightened(0.05))
	s.blob("jaw", Vector3(0, 1.36, -2.32), [
		Sculpt.egg(Vector3(0, 1.36, -2.30), Vector3(0.46, 0.17, 0.46), ROCK.darkened(0.1)),
		Sculpt.egg(Vector3(0, 1.32, -2.62), Vector3(0.30, 0.13, 0.18), PLATE.darkened(0.1)),
	] as Array[Sculpt.Lump], 9, 0.15, 0.06, 2.0)
	for x: float in [-1.0, 1.0]:
		s.ball("head", Vector3(x * 0.40, 1.80, -2.47), Vector3(0.095, 0.075, 0.06), Color(1, 1, 1, 1), 1.0)
		# Horns that sweep forwards, with a band of bronze.
		s.tube(["head"], PackedVector3Array([Vector3(x * 0.60, 2.06, -1.92), Vector3(x * 1.05, 2.18, -2.02), Vector3(x * 1.30, 1.98, -2.42), Vector3(x * 1.18, 1.78, -2.88), Vector3(x * 0.96, 1.84, -3.14)]), [0.27, 0.24, 0.19, 0.12, 0.03], 10, PLATE.darkened(0.2), PLATE.lightened(0.12), 5, 0.07)
		var turn := Basis(Quaternion(Vector3.UP, Vector3(x * 0.60, -0.25, -0.70).normalized()))
		s.hoop("head", Vector3(x * 1.18, 2.10, -2.20), turn, 0.235, 0.09, 0.04, 0.0, TAU, GOLD, VEIN, 1.0, 0, 16)
	# Legs like piled boulders.
	for side in [["l", -1.0], ["r", 1.0]]:
		var n: String = side[0]
		var x: float = side[1]
		for front in [true, false]:
			var a: String = ("arm_" if front else "leg_") + n
			var b: String = ("elbow_" if front else "knee_") + n
			var c: String = ("hand_" if front else "foot_") + n
			var big := 1.0 if front else 0.88
			s.blob(a, s.at(a).lerp(s.at(b), 0.4), [
				Sculpt.egg(s.at(a) + Vector3(0, 0.05, 0), Vector3(0.52, 0.62, 0.58) * big, ROCK),
				Sculpt.bar(s.at(a), s.at(b), 0.46 * big, 0.36 * big, ROCK),
			] as Array[Sculpt.Lump], 7, 0.2, 0.12, 1.8)
			s.stone(a, s.at(a) + Vector3(x * 0.30, 0.16, -0.02), Vector3(0.32, 0.50, 0.50) * big, Vector3(0, 0, x * -0.12), 5, 50 + int(x) + int(front) * 3, PLATE.darkened(0.06))
			s.blob(b, s.at(b).lerp(s.at(c), 0.5), [
				Sculpt.bar(s.at(b), s.at(c), 0.36 * big, 0.42 * big, ROCK.darkened(0.08)),
				Sculpt.egg(s.at(b) + Vector3(0, 0.02, 0), Vector3(0.40, 0.36, 0.42) * big, ROCK),
			] as Array[Sculpt.Lump], 7, 0.18, 0.10, 2.0)
			s.hoop(b, s.at(b).lerp(s.at(c), 0.45), Basis.from_euler(Vector3(-0.18 if front else 0.2, 0, 0)), 0.44 * big, 0.08, 0.05, 0.0, TAU, GOLD, VEIN, 1.0, 12, 18)
			s.blob(c, s.at(c), [
				Sculpt.egg(s.at(c) + Vector3(0, -0.06, -0.06), Vector3(0.55, 0.36, 0.60) * big, ROCK.darkened(0.05)),
			] as Array[Sculpt.Lump], 6, 0.2, 0.10, 2.0)
			for k in 3:
				s.stone(c, s.at(c) + Vector3((k - 1) * 0.33 * big, -0.20, -0.50 * big + absf(k - 1) * 0.10), Vector3(0.17, 0.17, 0.24) * big, Vector3(0.1, (1 - k) * 0.3, 0), 3, 70 + k, PLATE)
	s.tube(["tail", "club"], PackedVector3Array([Vector3(0, 1.85, 1.55), Vector3(0, 1.72, 2.05), Vector3(0, 1.42, 2.5), Vector3(0, 1.28, 2.85)]), [0.46, 0.34, 0.24, 0.20], 10, ROCK, ROCK, 4, 0.06)
	s.stone("club", Vector3(0, 1.28, 3.02), Vector3(0.44, 0.38, 0.46), Vector3(0.2, 0.3, 0), 5, 77, PLATE.darkened(0.05))
	s.gem("club", Vector3(0, 1.45, 3.05), Vector3(0.1, 1, 0.5), 0.55, 0.13, AMBER, 78)


static func pose(p: Pose) -> void:
	var awake := 1.0 - p.sleep
	var breath := sin(p.time * 1.1)
	p.move("body", Vector3(0, -0.92 * p.sleep + breath * 0.02 * awake, 0))
	p.turn("neck", -0.28 * p.sleep + breath * 0.015)
	p.turn("head", 0.10 * p.sleep, p.look * 0.45)
	p.turn("neck", 0, p.look * 0.55, 0)
	p.move("neck", Vector3(0, -0.12, 0.05) * p.sleep)
	p.turn("tail", -0.25 * p.sleep + sin(p.time * 0.9) * 0.05, sin(p.time * 0.7) * 0.18 * awake + 0.5 * p.sleep)
	p.turn("club", 0.35 * p.sleep, sin(p.time * 0.7 - 0.8) * 0.22 * awake + 0.6 * p.sleep)
	p.turn("jaw", -0.06 * (1.0 + breath) * awake - 0.35 * p.strike)
	for side in [["l", -1.0, 0.0], ["r", 1.0, 0.5]]:
		var n: String = side[0]
		var x: float = side[1]
		p.turn("arm_" + n, 1.05 * p.sleep, 0, 0.22 * x * p.sleep)
		p.turn("elbow_" + n, -0.35 * p.sleep - 0.9 * p.sleep)
		p.turn("hand_" + n, 0.28 * p.sleep)
		p.turn("leg_" + n, 1.05 * p.sleep, 0, 0.28 * x * p.sleep)
		p.turn("knee_" + n, -1.45 * p.sleep)
		p.turn("foot_" + n, 0.45 * p.sleep)
		for front in [true, false]:
			var step := fposmod(p.phase + float(side[2]) + (0.0 if front else 0.55), 1.0)
			var lift := maxf(sin(step * TAU), 0.0) * p.walk
			var swing := cos(step * TAU) * p.walk
			p.turn(("arm_" if front else "leg_") + n, swing * 0.36 + lift * 0.2)
			p.turn(("elbow_" if front else "knee_") + n, -lift * 0.75 - swing * 0.05)
			p.turn(("hand_" if front else "foot_") + n, -swing * 0.25 + lift * 0.45)
	p.move("body", Vector3(0, absf(sin(p.phase * TAU)) * 0.08 * p.walk, 0))
	p.turn("body", sin(p.phase * TAU * 2.0) * 0.03 * p.walk, 0, sin(p.phase * TAU) * 0.04 * p.walk)
	if p.kind == "drop": # it rises on its hind legs and calls the stones down
		p.turn("body", 0.52 * p.wind - 0.10 * p.strike)
		p.move("body", Vector3(0, 0.42, 0.35) * p.wind + Vector3(0, -0.28, 0) * p.strike)
		p.turn("head", 0.30 * p.wind)
		for side in [["l", -1.0], ["r", 1.0]]:
			p.turn("arm_" + side[0], 0.75 * p.wind, 0, 0.25 * side[1] * p.wind)
			p.turn("elbow_" + side[0], 0.55 * p.wind)
			p.turn("leg_" + side[0], -0.52 * p.wind)
	else: # it lowers its horns and scrapes the ground
		p.turn("neck", -0.38 * p.wind - 0.30 * p.strike)
		p.turn("head", 0.10 * p.wind)
		p.move("body", Vector3(0, -0.26, 0.38) * p.wind)
		p.turn("body", -0.06 * p.wind)
		for side in [["l", -1.0], ["r", 1.0]]:
			p.turn("arm_" + side[0], -0.30 * p.wind)
			p.turn("elbow_" + side[0], 0.30 * p.wind)
			p.turn("leg_" + side[0], 0.30 * p.wind)
			p.turn("knee_" + side[0], -0.55 * p.wind)
			p.turn("foot_" + side[0], 0.25 * p.wind)
		p.turn("arm_r", maxf(sin(p.time * 9.0), 0.0) * 0.5 * p.wind)
	p.turn("body", 0.05 * p.stagger, 0, sin(p.time * 4.0) * 0.10 * p.stagger)
	p.turn("head", -0.25 * p.stagger, sin(p.time * 3.4) * 0.35 * p.stagger, sin(p.time * 4.0) * 0.12 * p.stagger)
	p.move("body", Vector3(0, -0.32, 0) * p.stagger)
	for n: String in ["l", "r"]:
		p.turn("arm_" + n, 0.45 * p.stagger)
		p.turn("elbow_" + n, -0.80 * p.stagger)
		p.turn("hand_" + n, 0.35 * p.stagger)
	var rest := p.calm * awake if p.more("rest") > 0.0 else 0.0
	p.move("body", Vector3(0, -0.70, 0) * rest)
	p.turn("neck", 0.24 * rest)
	for n: String in ["l", "r"]:
		p.turn("arm_" + n, 0.85 * rest)
		p.turn("elbow_" + n, -1.10 * rest)
		p.turn("hand_" + n, 0.25 * rest)
		p.turn("leg_" + n, 0.80 * rest)
		p.turn("knee_" + n, -1.20 * rest)
		p.turn("foot_" + n, 0.40 * rest)
	for i in 3: # 0 = in its place, 1 = gone
		var off := p.more("off_%d" % i)
		if off > 0.0:
			p.move("plate_%d" % i, Vector3([-1.4, 1.5, -1.2][i], 1.4, 0.4) * off + Vector3.DOWN * 3.6 * off * off)
			p.turn("plate_%d" % i, 0.8 * off, 0, [2.0, -2.2, 1.8][i] * off)
			p.size("plate_%d" % i, 1.0 - smoothstep(0.55, 1.0, off))
