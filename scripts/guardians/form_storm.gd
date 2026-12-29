extends RefCounted
## The bird of rings: hoops of bronze and slate that were told to circle. It has no body to speak of,
## only a storm in the middle that the rings hold together.

const Sculpt = preload("res://scripts/guardians/sculpt.gd")
const Pose = preload("res://scripts/guardians/pose.gd")

const SLATE := Color(0.34, 0.41, 0.62, 0)
const PALE := Color(0.74, 0.80, 0.95, 0)
const BRONZE := Color(0.98, 0.66, 0.32, 0)
const LINE := Color(1, 1, 1, 1)
const SPARK := Color(0.45, 0.62, 1.0, 1.0)


static func look() -> Dictionary:
	return {
		"texture": "stone_block",
		"skin": { "tiles": 0.6, "grain": 0.65, "own_color": 0.05, "brightness": 1.35, "bump": 0.35, "moss": 0.10,
			"glow_wild": Color(0.55, 0.50, 1.0), "glow_calm": Color(0.40, 1.0, 0.95), "eye_color": Color(1.0, 0.86, 0.50) },
		"gem": { "calm_color": Color(0.30, 0.85, 0.95), "glow": 1.5 },
	}


static func build(s: Sculpt) -> void:
	s.bone("root", "", Vector3.ZERO)
	s.bone("body", "root", Vector3(0, 1.9, 0))
	s.bone("neck", "body", Vector3(0, 2.1, -0.75))
	s.bone("head", "neck", Vector3(0, 2.45, -1.35))
	s.bone("beak", "head", Vector3(0, 2.36, -1.62))
	s.bone("ring_0", "body", Vector3(0, 1.95, -0.62))
	s.bone("ring_1", "body", Vector3(0, 1.88, -0.05))
	s.bone("ring_2", "body", Vector3(0, 1.82, 0.52))
	s.bone("tail_0", "body", Vector3(0, 1.80, 1.02))
	s.bone("tail_1", "tail_0", Vector3(0, 1.80, 1.52))
	s.bone("tail_2", "tail_1", Vector3(0, 1.80, 1.95))
	for side in [["l", -1.0], ["r", 1.0]]:
		var x: float = side[1]
		var n: String = side[0]
		s.bone("wing_%s0" % n, "body", Vector3(x * 0.62, 2.05, -0.30))
		s.bone("wing_%s1" % n, "wing_%s0" % n, Vector3(x * 1.75, 2.18, -0.62))
		s.bone("wing_%s2" % n, "wing_%s1" % n, Vector3(x * 2.95, 2.18, -0.42))
		s.bone("leg_" + n, "body", Vector3(x * 0.30, 1.45, 0.25))
		s.bone("claw_" + n, "leg_" + n, Vector3(x * 0.34, 0.75, 0.30))
	# The storm in the middle.
	var lying := Basis(Vector3.RIGHT, PI * 0.5)
	s.gem("body", Vector3(0, 1.90, -0.05), Vector3(0, 0.05, -1), 1.75, 0.30, SPARK, 4, true)
	for i in 6:
		var angle := TAU * i / 6.0
		s.gem("ring_1", Vector3(cos(angle) * 0.40, 1.88 + sin(angle) * 0.36, -0.05), Vector3(cos(angle) * 0.15, sin(angle) * 0.15, -1 if i % 2 == 0 else 1), 0.62, 0.075, SPARK, 10 + i, true)
	s.hoop("ring_0", s.at("ring_0"), lying, 0.62, 0.17, 0.11, 0.0, TAU, SLATE, LINE, 0.0, 20, 28)
	s.hoop("ring_0", s.at("ring_0") + Vector3(0, 0, -0.20), lying, 0.60, 0.05, 0.07, 0.0, TAU, BRONZE, BRONZE, 1.0, 0, 22)
	s.hoop("ring_1", s.at("ring_1"), lying, 0.74, 0.20, 0.12, 0.0, TAU, SLATE.lightened(0.06), LINE, 0.0, 24, 32)
	s.hoop("ring_1", s.at("ring_1") + Vector3(0, 0, 0.24), lying, 0.71, 0.05, 0.07, 0.0, TAU, BRONZE, BRONZE, 1.0, 0, 24)
	s.hoop("ring_2", s.at("ring_2"), lying, 0.56, 0.16, 0.10, 0.0, TAU, SLATE, LINE, 0.0, 18, 26)
	# A keel of slate, so that it reads as a breast.
	s.blob("body", Vector3(0, 1.55, -0.30), [
		Sculpt.egg(Vector3(0, 1.52, -0.38), Vector3(0.40, 0.34, 0.72), SLATE),
		Sculpt.egg(Vector3(0, 1.36, -0.55), Vector3(0.16, 0.24, 0.50), PALE),
		Sculpt.egg(Vector3(0, 1.55, 0.45), Vector3(0.28, 0.22, 0.45), SLATE.darkened(0.1)),
	] as Array[Sculpt.Lump], 13, 0.18, 0.03, 2.0)
	for i in 5: # breast feathers
		for x: float in ([-1.0, 1.0] if i > 0 else [0.0]):
			s.feather("body", Vector3(x * 0.13 * i, 1.74 - 0.015 * i, -1.06 + i * 0.10), Vector3(x * 0.25, -0.75, 0.85), Vector3(1, 0, 0), 0.62, 0.24, 0.0, PALE.darkened(0.04 * i), BRONZE, 0.1)
	# Neck and head.
	for i in 4:
		var t := i / 3.0
		var at := Vector3(0, 2.02 + t * 0.34 + t * t * 0.05, -0.86 - t * 0.36)
		var turn := Basis(Vector3.RIGHT, PI * 0.5 - 0.65 - t * 0.2)
		s.hoop("neck", at, turn, 0.44 - t * 0.14, 0.085, 0.08, 0.0, TAU, SLATE if i % 2 == 0 else BRONZE, LINE if i % 2 == 0 else BRONZE, 0.0 if i % 2 == 0 else 1.0, 14 if i % 2 == 0 else 0, 18)
	s.gem("neck", Vector3(0, 2.18, -1.05), Vector3(0, 0.9, -0.8), 0.85, 0.15, SPARK, 21, true)
	s.blob("head", Vector3(0, 2.56, -1.50), [
		Sculpt.egg(Vector3(0, 2.60, -1.46), Vector3(0.30, 0.28, 0.36), SLATE),
		Sculpt.egg(Vector3(0, 2.52, -1.68), Vector3(0.21, 0.19, 0.28), PALE),
		Sculpt.bar(Vector3(-0.25, 2.74, -1.62), Vector3(-0.06, 2.64, -1.90), 0.07, 0.05, SLATE.darkened(0.2)),
		Sculpt.bar(Vector3(0.25, 2.74, -1.62), Vector3(0.06, 2.64, -1.90), 0.07, 0.05, SLATE.darkened(0.2)),
	] as Array[Sculpt.Lump], 13, 0.10, 0.02, 2.4)
	s.tube(["head"], PackedVector3Array([Vector3(0, 2.56, -1.80), Vector3(0, 2.58, -2.06), Vector3(0, 2.48, -2.30), Vector3(0, 2.26, -2.40)]), [0.155, 0.125, 0.08, 0.012], 10, BRONZE, BRONZE.darkened(0.2), 5, 0.0, 1.0, Vector3.UP, 1.0)
	s.tube(["beak"], PackedVector3Array([Vector3(0, 2.42, -1.74), Vector3(0, 2.40, -1.98), Vector3(0, 2.36, -2.16)]), [0.11, 0.075, 0.012], 8, BRONZE.darkened(0.15), BRONZE.darkened(0.25), 4, 0.0, 0.7, Vector3.UP, 1.0)
	for x: float in [-1.0, 1.0]:
		s.ball("head", Vector3(x * 0.205, 2.62, -1.70), Vector3(0.062, 0.062, 0.075), LINE, 1.0)
		for i in 4: # the crest
			s.feather("head", Vector3(x * (0.05 + i * 0.055), 2.80 - i * 0.045, -1.42 + i * 0.03), Vector3(x * (0.10 + i * 0.22), 0.95 - i * 0.22, 0.95), Vector3(x, 0, 0), 1.05 - i * 0.14, 0.17, x * 0.10, SLATE.lerp(PALE, i / 4.0), LINE, 0.3)
	# Wings.
	for side in [["l", -1.0], ["r", 1.0]]:
		var x: float = side[1]
		var n: String = side[0]
		var joints := ["wing_%s0" % n, "wing_%s1" % n, "wing_%s2" % n]
		s.tube(joints, PackedVector3Array([Vector3(x * 0.55, 2.02, -0.28), Vector3(x * 1.15, 2.16, -0.52), s.at(joints[1]), Vector3(x * 2.35, 2.20, -0.60), s.at(joints[2]), Vector3(x * 3.55, 2.16, -0.18)]), [0.24, 0.20, 0.17, 0.14, 0.12, 0.05], 9, SLATE, SLATE.lightened(0.1), 4, 0.04)
		for k in 3:
			var at: Vector3 = s.at(joints[k])
			s.hoop(joints[k], at, Basis(Vector3.BACK, PI * 0.5) * Basis(Vector3.RIGHT, 0.2), [0.34, 0.31, 0.25][k], 0.10, 0.07, 0.0, TAU, BRONZE, LINE, 1.0, 12, 16)
			s.gem(joints[k], at, Vector3(x, 0.1, 0.05), 0.55 - k * 0.08, 0.10, SPARK, 30 + k, true)
		var flat := Vector3(x, 0, 0)
		for i in 4: # near the body
			var t := i / 4.0
			s.feather(joints[0], Vector3(x * lerpf(0.72, 1.62, t), 2.08 + 0.08 * t, -0.28 - 0.22 * t), Vector3(x * (0.05 + 0.10 * t), -0.03, 1), flat, 1.42 + 0.22 * t, 0.36, x * 0.05, SLATE, LINE, 0.3)
		for i in 5:
			var t := i / 5.0
			s.feather(joints[1], Vector3(x * lerpf(1.78, 2.80, t), 2.17, -0.50 + 0.10 * t), Vector3(x * (0.18 + 0.28 * t), -0.02, 1), flat, 1.72 + 0.22 * t, 0.37, x * 0.12, SLATE.lerp(PALE, 0.12 * i), LINE, 0.3)
		for i in 7:
			var t := i / 6.0
			var angle := lerpf(0.52, 1.52, t)
			s.feather(joints[2], Vector3(x * lerpf(2.95, 3.60, t), 2.17 + 0.01 * i, -0.36 + 0.18 * t), Vector3(x * sin(angle), 0.02, cos(angle)), Vector3(x * cos(angle), 0, -sin(angle)), 2.12 - absf(t - 0.45) * 0.75, 0.35, -0.22, SLATE.lerp(PALE, 0.35 + 0.08 * i), LINE, 0.3)
		for i in 10: # short ones over the roots of the long ones
			var t := i / 9.0
			var on: String = joints[0] if t < 0.33 else (joints[1] if t < 0.72 else joints[2])
			s.feather(on, Vector3(x * lerpf(0.75, 3.35, t), 2.27 - 0.03 * absf(t - 0.4), -0.48 - 0.16 * sin(t * PI) + 0.22 * t), Vector3(x * (0.08 + 0.55 * t * t), 0.02, 1), flat, 0.78, 0.32, x * 0.05, BRONZE.darkened(0.12 + 0.1 * (i % 2)), BRONZE, 0.85)
		# Legs folded under it.
		s.tube(["leg_" + n, "claw_" + n], PackedVector3Array([Vector3(x * 0.28, 1.50, 0.22), Vector3(x * 0.33, 1.15, 0.12), Vector3(x * 0.34, 0.75, 0.30), Vector3(x * 0.34, 0.32, 0.20)]), [0.17, 0.12, 0.075, 0.07], 8, SLATE, BRONZE, 4, 0.0, 1.0, Vector3.UP, 0.4)
		for k in 4:
			var angle := (k - 1) * 0.55 if k < 3 else PI
			var way := Vector3(sin(angle), 0, -cos(angle))
			var from := Vector3(x * 0.34, 0.30, 0.20)
			s.tube(["claw_" + n], PackedVector3Array([from, from + way * 0.24 + Vector3.UP * 0.02, from + way * 0.42 + Vector3.DOWN * 0.24]), [0.07, 0.06, 0.012], 6, BRONZE, BRONZE.darkened(0.3), 3, 0.0, 1.0, Vector3.UP, 1.0)
	# The tail: smaller and smaller rings, then three long plumes.
	for i in 3:
		var on := "tail_%d" % i
		s.hoop(on, s.at(on), lying, 0.42 - i * 0.10, 0.12 - i * 0.02, 0.085 - i * 0.012, 0.0, TAU, SLATE if i % 2 == 0 else BRONZE, LINE, 0.0 if i % 2 == 0 else 1.0, 14, 20)
		s.gem(on, s.at(on), Vector3(0, 0.02, 1), 0.52, 0.11, SPARK, 40 + i, true)
	for i in 5:
		var t := (i - 2) / 2.0
		s.feather("tail_2", Vector3(t * 0.16, 1.80, 2.05), Vector3(t * 0.42, 0.0, 1), Vector3(1, 0, 0), 2.05 - absf(t) * 0.45, 0.33, t * 0.35, SLATE.lerp(PALE, 0.6 - 0.25 * absf(t)), LINE, 0.3)


static func pose(p: Pose) -> void:
	var awake := 1.0 - p.sleep
	var fold := maxf(p.sleep, p.more("fold")) # wings at its sides, standing on its feet
	var fly := 1.0 - fold
	var beat := p.time * lerpf(3.2, 6.5, p.wind)
	var flap := sin(beat) * lerpf(0.34, 0.55, p.wind) * fly * (1.0 - 0.6 * p.more("glide"))
	p.move("body", Vector3(0, -flap * 0.35 - 0.10 * fold - 0.55 * p.sleep, 0))
	p.turn("body", 0.10 * fly * p.wind + 0.38 * fold - 0.30 * p.strike * fly, 0, p.more("bank") * fly)
	p.turn("neck", -0.10 * p.wind - 0.20 * fold - 0.85 * p.sleep, p.look * 0.4 + 0.35 * p.sleep)
	p.turn("head", 0.05 * sin(p.time * 1.3) - 0.10 * fold - 0.55 * p.sleep, p.look * 0.6 + 0.5 * p.sleep)
	p.turn("beak", -0.45 * maxf(p.wind * 0.6, p.strike))
	for i in 3:
		p.turn("ring_%d" % i, 0, 0, p.time * [0.7, -0.5, 0.9][i] * awake)
		p.turn("tail_%d" % i, -0.05 * fly + sin(beat - 0.7 * (i + 1)) * 0.10 * fly - 0.12 * fold, sin(p.time * 0.9 - i * 0.6) * 0.08 * awake)
	for side in [["l", -1.0], ["r", 1.0]]:
		var n: String = side[0]
		var x: float = side[1]
		p.turn("wing_%s0" % n, 0, 0, x * (flap + 0.12 * fly))
		p.turn("wing_%s1" % n, 0, 0, x * (sin(beat - 0.6) * 0.30 * fly * (1.0 - 0.6 * p.more("glide")) - 0.05))
		p.turn("wing_%s2" % n, 0, 0, x * (sin(beat - 1.2) * 0.34 * fly * (1.0 - 0.6 * p.more("glide")) + 0.06 * fly))
		# Folding: back along the body, on edge so that the feathers hang down, and drawn in.
		p.turn("wing_%s0" % n, 1.32 * fold, x * -1.40 * fold, 0)
		p.size("wing_%s0" % n, 1.0 - 0.34 * fold)
		p.turn("wing_%s1" % n, 0, x * 0.10 * fold, 0)
		p.turn("wing_%s2" % n, 0, x * -0.22 * fold, 0)
		p.turn("leg_" + n, -0.85 * fly - 0.38 * fold + 0.55 * p.sleep)
		p.turn("claw_" + n, 0.75 * fly - 0.75 * p.sleep)
	p.turn("body", 0, 0, sin(p.time * 7.0) * 0.16 * p.stagger)
	p.turn("head", 0, sin(p.time * 7.0) * 0.3 * p.stagger)
	if p.more("rest") > 0.0:
		p.turn("neck", 0.10 * p.calm)
		p.turn("head", -0.05 * p.calm, 0, 0.22 * sin(p.time * 0.8) * p.calm)
