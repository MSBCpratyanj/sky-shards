extends RefCounted
## The last guardian: five rings, one from each island, that hold a calm face and a heart that is not
## whole. The rings turn against each other; when it is convinced they lie down like the petals of a
## flower.

const Sculpt = preload("res://scripts/guardians/sculpt.gd")
const Pose = preload("res://scripts/guardians/pose.gd")

const STONE := Color(0.90, 0.82, 0.86, 0)
const DARK := Color(0.36, 0.30, 0.44, 0)
const GOLD := Color(1.0, 0.74, 0.38, 0)
const LINE := Color(1, 1, 1, 1)
const RADII := [2.62, 2.22, 1.84, 1.48, 3.05] ## grove, quarry, marsh, hollow, storm
const HEARTS := [Color(0.45, 0.95, 0.45, 0.25), Color(1.0, 0.62, 0.22, 0.25), Color(0.25, 0.80, 0.90, 0.25), Color(0.68, 0.42, 1.0, 0.25), Color(0.50, 0.68, 1.0, 0.25)]


static func look() -> Dictionary:
	return {
		"texture": "stone_block",
		"skin": { "tiles": 0.6, "grain": 0.75, "own_color": 0.12, "brightness": 1.35, "bump": 0.4, "moss": 0.12,
			"glow_wild": Color(1.0, 0.62, 0.85), "glow_calm": Color(0.45, 1.0, 0.95), "eye_color": Color(0.75, 1.0, 1.0) },
		"gem": { "calm_color": Color(0.55, 1.0, 0.98), "glow": 1.4 },
		"leaf": { "dry_tint": Color(0.75, 0.50, 0.34) },
	}


static func build(s: Sculpt) -> void:
	var c := Vector3(0, 3.1, 0)
	s.bone("root", "", Vector3.ZERO)
	s.bone("core", "root", c)
	s.bone("face", "core", c + Vector3(0, 0.05, -0.62))
	for i in 5:
		s.bone("ring_%d" % i, "core", c)
		s.bone("heart_%d" % i, "core", c + Vector3(cos(TAU * i / 5.0 + PI * 0.5) * 0.42, sin(TAU * i / 5.0 + PI * 0.5) * 0.42, 0.12))
	# The heart: one light, five pieces around it.
	s.gem("core", c, Vector3.UP, 1.35, 0.26, Color(1.0, 0.92, 0.97, 0.7), 2, true)
	for i in 5:
		var at: Vector3 = s.at("heart_%d" % i)
		s.gem("heart_%d" % i, at, (at - c).normalized() + Vector3(0, 0, 0.1), 0.92, 0.17, HEARTS[i], 3 + i, true)
	# The face: a mask that looks as if it listened.
	var f: Vector3 = s.at("face")
	s.blob("face", f + Vector3(0, 0, 0.12), [
		Sculpt.egg(f + Vector3(0, 0.12, 0.05), Vector3(0.50, 0.56, 0.24), STONE),
		Sculpt.egg(f + Vector3(0, -0.34, 0.0), Vector3(0.30, 0.34, 0.20), STONE),
		Sculpt.bar(f + Vector3(0, 0.22, -0.18), f + Vector3(0, -0.10, -0.27), 0.045, 0.075, STONE.lightened(0.1)),
		Sculpt.bar(f + Vector3(-0.38, 0.26, -0.10), f + Vector3(-0.08, 0.24, -0.20), 0.05, 0.05, STONE.lightened(0.06)),
		Sculpt.bar(f + Vector3(0.38, 0.26, -0.10), f + Vector3(0.08, 0.24, -0.20), 0.05, 0.05, STONE.lightened(0.06)),
		Sculpt.egg(f + Vector3(0, -0.33, -0.19), Vector3(0.12, 0.045, 0.06), STONE.darkened(0.12)),
		Sculpt.cut(f + Vector3(-0.21, 0.10, -0.24), Vector3(0.15, 0.075, 0.11), DARK),
		Sculpt.cut(f + Vector3(0.21, 0.10, -0.24), Vector3(0.15, 0.075, 0.11), DARK),
	] as Array[Sculpt.Lump], 19, 0.09, 0.015, 2.5)
	for x: float in [-1.0, 1.0]:
		s.ball("face", f + Vector3(x * 0.21, 0.095, -0.155), Vector3(0.105, 0.045, 0.04), LINE, 1.0, 0.0, 8, 14)
		for i in 3: # tears of light, one line on each cheek
			s.ball("face", f + Vector3(x * (0.225 + 0.012 * i), -0.04 - i * 0.10, -0.175 + 0.018 * i), Vector3.ONE * (0.026 - i * 0.004), LINE, 0.0, 0.0, 5, 7)
	s.hoop("face", f + Vector3(0, 0.08, 0.08), Basis(Vector3.RIGHT, -PI * 0.5), 0.62, 0.07, 0.05, -0.35, PI + 0.35, GOLD, LINE, 1.0, 26, 40)
	for i in 5: # a crown with a point for every island
		var angle := PI * 0.5 + (i - 2) * 0.42
		var out := Vector3(cos(angle), sin(angle), 0)
		s.gem("face", f + Vector3(0, 0.08, 0.08) + out * 0.64, out, 0.62 - absf(i - 2) * 0.10, 0.075, HEARTS[i], 12 + i)
	_grove(s, c)
	_quarry(s, c)
	_marsh(s, c)
	_hollow(s, c)
	_storm(s, c)


## Each ring lies flat (its axis is y) at rest.
static func _circle(c: Vector3, radius: float, angle: float, up := 0.0) -> Vector3:
	return c + Vector3(cos(angle) * radius, up, sin(angle) * radius)


static func _grove(s: Sculpt, c: Vector3) -> void:
	var wood := Color(0.66, 0.50, 0.44, 0)
	for n in 3:
		var path := PackedVector3Array()
		var thick := []
		for i in 61:
			var angle := TAU * i / 60.0
			var wound := angle * 7.0 + TAU * n / 3.0
			path.append(_circle(c, RADII[0] + cos(wound) * 0.085, angle, sin(wound) * 0.085))
			thick.append(0.085 + 0.015 * sin(angle * 5.0 + n))
		s.tube(["ring_0"], path, thick, 6, wood, wood.lightened(0.1), 1)
	for i in 10:
		var angle := TAU * i / 10.0
		s.tuft("ring_0", _circle(c, RADII[0] + 0.02, angle, 0.08), Vector3(0.22, 0.15, 0.22), 14, 0.20, Color(0.10, 0.38, 0.28, 0), Color(0.48, 0.82, 0.46, 0), i, false)
		if i % 2 == 0:
			s.flower("ring_0", _circle(c, RADII[0] + 0.05, angle + 0.28, 0.12), Vector3(cos(angle) * 0.5, 1, sin(angle) * 0.5), 0.20, [Color(1.0, 0.58, 0.72, 0.15), Color(1.0, 0.84, 0.50, 0.15)][i / 2 % 2], Color(1, 0.9, 0.5, 0.9))


static func _quarry(s: Sculpt, c: Vector3) -> void:
	for i in 11:
		var angle := TAU * i / 11.0
		s.stone("ring_1", _circle(c, RADII[1], angle), Vector3(0.20, 0.19, 0.56), Vector3(0, -angle, 0), 4, 100 + i, Color(0.72, 0.56, 0.50, 0).lerp(Color(0.44, 0.38, 0.46, 0), float(i % 3) / 2.5))
		var gap := angle + PI / 11.0
		s.gem("ring_1", _circle(c, RADII[1] + 0.04, gap), Vector3(cos(gap), 0.55, sin(gap)), 0.40, 0.085, Color(1.0, 0.56, 0.16, 0.15), 120 + i)
	s.hoop("ring_1", c, Basis.IDENTITY, RADII[1] - 0.12, 0.05, 0.05, 0.0, TAU, GOLD, LINE, 1.0, 0, 44)


static func _marsh(s: Sculpt, c: Vector3) -> void:
	var path := PackedVector3Array()
	var thick := []
	for i in 57:
		var angle := TAU * i / 56.0
		path.append(_circle(c, RADII[2], angle, 0.05 * sin(angle * 4.0)))
		thick.append(0.125 + 0.03 * sin(angle * 8.0))
	s.tube(["ring_2"], path, thick, 9, Color(0.16, 0.55, 0.58, 0), Color(0.16, 0.55, 0.58, 0), 1)
	for i in 28:
		var angle := TAU * i / 28.0
		s.ball("ring_2", _circle(c, RADII[2] + 0.115, angle, 0.05 * sin(angle * 4.0) + 0.03), Vector3.ONE * (0.045 if i % 2 == 0 else 0.028), LINE, 0.0, 0.0, 5, 7)
	for i in 7:
		var angle := TAU * i / 7.0
		s.flower("ring_2", _circle(c, RADII[2] + 0.02, angle, 0.12), Vector3(cos(angle) * 0.7, 1, sin(angle) * 0.7), 0.17, Color(0.98, 0.62, 0.86, 0.2), Color(1, 0.86, 0.5, 0.9))


static func _hollow(s: Sculpt, c: Vector3) -> void:
	for i in 16:
		var angle := TAU * i / 16.0
		var ahead := Vector3(-sin(angle), 0.0, cos(angle))
		s.gem("ring_3", _circle(c, RADII[3], angle), (ahead + Vector3(cos(angle), 0, sin(angle)) * 0.22 + Vector3.UP * (0.25 if i % 2 == 0 else -0.25)).normalized(), 0.82, 0.10, [Color(0.56, 0.34, 0.95, 0.2), Color(0.88, 0.42, 0.85, 0.2)][i % 2], 140 + i, true)
	s.hoop("ring_3", c, Basis.IDENTITY, RADII[3] - 0.02, 0.035, 0.035, 0.0, TAU, Color(0.62, 0.55, 0.70, 0), LINE, 0.4, 0, 36)


static func _storm(s: Sculpt, c: Vector3) -> void:
	var slate := Color(0.36, 0.43, 0.64, 0)
	s.hoop("ring_4", c, Basis.IDENTITY, RADII[4], 0.15, 0.10, 0.0, TAU, slate, LINE, 0.0, 60, 80)
	for x: float in [-1.0, 1.0]:
		s.hoop("ring_4", c + Vector3(0, x * 0.18, 0), Basis.IDENTITY, RADII[4] - 0.02, 0.035, 0.07, 0.0, TAU, GOLD, GOLD, 1.0, 0, 44)
	for i in 20:
		var angle := TAU * i / 20.0
		var out := Vector3(cos(angle), 0, sin(angle))
		s.feather("ring_4", _circle(c, RADII[4] + 0.06, angle), out + Vector3(-sin(angle), 0, cos(angle)) * 0.55, Vector3(-sin(angle), 0, cos(angle)), 0.62 if i % 2 == 0 else 0.46, 0.20, 0.10, slate.lerp(Color(0.65, 0.72, 0.90, 0), 0.5 * (i % 2)), LINE, 0.3)


static func pose(p: Pose) -> void:
	var awake := 1.0 - p.sleep
	var open := p.calm * p.more("rest") * awake
	var t := p.more("turning", p.time) # its own clock, that runs faster before a blow
	p.move("core", Vector3(0, -2.25 * p.sleep + sin(p.time * 0.9) * 0.14 * awake - 0.3 * p.stagger, 0))
	p.turn("core", -0.10 * p.strike, p.look * 0.3 * awake, sin(p.time * 0.5) * 0.03 * awake)
	p.turn("face", -0.55 * p.sleep + 0.10 * p.wind + 0.18 * open + sin(p.time * 0.8) * 0.03, p.look * 0.6, sin(p.time * 0.6) * 0.04)
	p.move("face", Vector3(0, 0.55 * p.sleep + 0.55 * open, -0.12 * p.wind - 0.25 * open + 0.25 * p.sleep))
	p.size("core", 1.0)
	var axes: Array[Vector3] = [Vector3(1, 0.15, 0.3), Vector3(0.25, 0.1, 1), Vector3(1, 0.2, -0.6), Vector3(-0.4, 0.1, 1), Vector3(1, 0.0, 0.05)]
	var tilts := [0.95, 1.20, -0.85, 1.45, 1.42]
	var speeds := [0.45, -0.55, 0.62, -0.75, 0.30]
	var pushed := int(p.more("leader", -1.0)) # the ring whose turn it is
	for i in 5:
		var name := "ring_%d" % i
		var axis := axes[i].normalized()
		var lean: float = tilts[i] + sin(t * speeds[i] * 0.7 + i) * 0.45
		# Awake: every ring on its own axis. Asleep: a leaning pile. At peace: petals.
		var alive := Quaternion(axis, lean) * Quaternion(Vector3.UP, t * speeds[i] * 1.6)
		var asleep := Quaternion(Vector3(1, 0, 0.4 * i - 0.8).normalized(), 0.10 + 0.07 * i) * Quaternion(Vector3.UP, i * 1.3)
		var angle := TAU * i / 5.0 + PI * 0.5
		var petal := Quaternion(Vector3.RIGHT, 0.12 * sin(p.time * 0.6 + i)) * Quaternion(Vector3.UP, t * 0.25 * (1.0 if i % 2 == 0 else -1.0))
		var turned := alive.slerp(asleep, smoothstep(0.0, 1.0, p.sleep)).slerp(petal, smoothstep(0.0, 1.0, open))
		p.spin(name, turned)
		p.move(name, Vector3(0, (0.10 + 0.17 * [2, 3, 4, 5, 1][i] - 0.55) * p.sleep - (0.55 - 0.24 * [2, 3, 4, 5, 1][i]) * open, 0))
		if i == pushed:
			p.size(name, 1.0 + 0.14 * awake + 0.10 * p.wind)
		else:
			p.size(name, 1.0 - 0.05 * p.wind + 0.12 * open)
		var out := Vector3(cos(angle), sin(angle), 0)
		var beat := 1.0 + 0.10 * sin(p.time * 2.2 + i) + 0.55 * p.wind - 0.25 * open
		p.move("heart_%d" % i, out * 0.10 * beat * awake + out * 0.35 * p.stagger + Vector3(0, 0, sin(p.time * 1.4 + i * 1.2) * 0.08) * awake)
		p.turn("heart_%d" % i, 0, p.time * 0.4 * awake, 0)
	p.turn("core", sin(p.time * 6.0) * 0.12 * p.stagger, 0, cos(p.time * 5.0) * 0.12 * p.stagger)
