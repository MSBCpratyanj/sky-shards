extends "res://scripts/wrecks/wreck.gd"
## An old sky barge: planks on a keel of stone, carried by crystals. Puzzle: a scale holds the hatch
## shut. Three ballast stones of 1, 2 and 4 weights have to balance what lies in the other pan.

const LONG := 9.6 ## half its length
const WIDE := 3.3 ## half its width
const POST := Vector3(3.6, 0, -0.9) ## where the scale stands

var _tilt := 0.0


## Half the width at -1 (stern) .. 1 (bow), and the height of the rail there.
static func _half(t: float) -> float:
	return WIDE * pow(maxf(1.0 - pow(absf(t), 2.7), 0.0), 0.72) + 0.06


static func _rail(t: float) -> float:
	return 0.85 + 1.5 * pow(absf(t), 3.4) + (0.5 * t * t * t if t > 0.0 else 0.0)


static func _keel(t: float) -> float:
	return -2.7 + 2.6 * pow(absf(t), 3.0)


## A point of the hull: t along it, v from the keel (0) to the rail (1).
static func _skin(t: float, v: float, side: float) -> Vector3:
	var low := _keel(t)
	var high := _rail(t)
	var bend := pow(sin(v * PI * 0.5), 0.62)
	return Vector3(t * LONG, lerpf(low, high, pow(v, 1.35)), side * _half(t) * lerpf(bend, 1.0, smoothstep(0.6, 1.0, v) * 0.6))


func _plan(k: Kit) -> void:
	var hue: Color = [Color(0.2, 0.9, 1.0), Color(0.68, 0.32, 1.0), Color(1.0, 0.35, 0.68)][number % 3]
	var cloth_: Array = [[Color(0.86, 0.36, 0.36), Color(0.96, 0.84, 0.66)], [Color(0.24, 0.46, 0.66), Color(0.93, 0.86, 0.70)], [Color(0.86, 0.56, 0.24), Color(0.95, 0.88, 0.74)]][(number / 3) % 3]
	k.rough = 0.03
	_hull(k)
	_keel_stones(k, hue)
	_deck(k)
	for t: float in [-0.52, 0.5]:
		for side: float in [-1.0, 1.0]:
			_lifter(k, t, side, hue, not (t > 0.0 and side < 0.0 and number % 2 == 0))
	_mast(k, Vector3(0.6, 0, -0.5), cloth_)
	_cabin(k, cloth_)
	_cargo(k)
	_scale_frame(k)
	# The hatch over the cache lies in front of the cabin.
	casket(k, Vector3(-2.6, 0.02, -0.9), 0.0, hue)
	if has_pick("record"):
		lectern(k, Vector3(-3.4, 0, 1.6), PI * 0.75, hue)
	if has_pick("machine"):
		engine(k, Vector3(6.4, 0.0, 0.2), 0.4, Color(1.0, 0.7, 0.3))
	if has_pick("resources"):
		crate(k, Vector3(5.6, 0, 1.3), -0.3, "box_0")
		crate(k, Vector3(-6.7, 0.0, 0.9), PI * 0.5, "box_1")
	k.spots["creature"] = Transform3D(Basis.IDENTITY, Vector3(2.2, 0, 1.4))
	k.spots["dock"] = Transform3D(Basis.IDENTITY, Vector3(0, 0.0, WIDE + 0.25))
	k.spots["light"] = Transform3D(Basis.IDENTITY, Vector3(-1.0, 3.0, 0.4))
	for i in 12:
		var t := k.any(-0.8, 0.8)
		var side := 1.0 if i % 2 == 0 else -1.0
		var at := _skin(t, 0.95, side) + Vector3(0, 0, side * 0.1)
		if absf(t) < 0.18 and side > 0.0:
			continue
		var length := k.any(1.0, 2.6)
		k.vine([at, at + Vector3(0.1, -length * 0.4, side * 0.12), at + Vector3(-0.1, -length, side * 0.02)], Color(0.2, 0.5, 0.4), 0.22, Color(1.0, 0.75, 0.4, 0.8 if i % 3 == 0 else 0.0))


## Overlapping planks from the keel to the rail, a dark inside, ribs and a rail.
func _hull(k: Kit) -> void:
	const PLANKS := 8
	const PARTS := 11
	var hole := Vector2(k.any(-0.55, 0.45), k.rng.randi_range(4, 5))
	for side: float in [-1.0, 1.0]:
		for row in PLANKS:
			for cell in PARTS:
				var t0 := lerpf(-1.0, 1.0, float(cell) / PARTS)
				var t1 := lerpf(-1.0, 1.0, (cell + 1.0) / PARTS)
				var door := side > 0.0 and absf(t0 + t1) * 0.5 < 0.16 and row >= PLANKS - 2
				if door or side > 0.0 and absf((t0 + t1) * 0.5 - hole.x) < 0.14 and absf(row - hole.y) < 1.1:
					continue
				var v0 := float(row) / PLANKS
				var v1 := (row + 1.0) / PLANKS
				var thick := 0.10
				var corner := []
				for v: float in [v0, v1]:
					var lap := 0.07 if v == v0 else 0.0 # the lower edge stands out
					for p: Vector2 in [Vector2(t0, 0), Vector2(t1, 0), Vector2(t1, 1), Vector2(t0, 1)]:
						var at := _skin(p.x, v, side)
						at.z += side * (lap if p.y > 0.5 else -thick)
						at.y += 0.015 * k.noise.get_noise_2d(cell * 40.0, row * 31.0) if v == v0 else 0.02
						corner.append(at)
				k.hexa("wood", corner, 0.02)
		# Rail and ribs.
		for part in 2:
			var points := PackedVector3Array()
			var radii := PackedFloat32Array()
			for i in 9:
				var t := lerpf(-1.0, -0.17, i / 8.0) if part == 0 else lerpf(0.17, 1.0, i / 8.0)
				if side < 0.0:
					t = lerpf(-1.0, 0.0, i / 8.0) if part == 0 else lerpf(0.0, 1.0, i / 8.0)
				points.append(_skin(t, 1.0, side) + Vector3(0, 0.05, 0))
				radii.append(0.12)
			k.pipe("beam", points, radii, 6)
		for i in 7:
			var t := lerpf(-0.82, 0.82, i / 6.0)
			if side > 0.0 and absf(t) < 0.1:
				continue
			var points := PackedVector3Array()
			for n in 7:
				points.append(_skin(t, lerpf(0.05, 1.03, n / 6.0), side) + Vector3(0, 0, side * 0.1))
			k.pipe("beam", points, [0.13, 0.13, 0.13, 0.12, 0.12, 0.12, 0.10], 5)
			k.glow(points[-1] + Vector3.UP * 0.12, 0.09, Color(1.0, 0.7, 0.3, 0.85))
		# What stops people: the rail, in pieces.
		for i in 14:
			var t := lerpf(-0.97, 0.97, (i + 0.5) / 14.0)
			if side > 0.0 and absf(t) < 0.17:
				continue
			var a := _skin(t - 0.07, 1.0, side)
			var b := _skin(t + 0.07, 1.0, side)
			var way := b - a
			k.solid_box((a + b) * 0.5 - Vector3.UP * 0.9, Vector3(way.length() + 0.05, 2.0, 0.24), Basis(Vector3.UP, atan2(-way.z, way.x)))


func _keel_stones(k: Kit, hue: Color) -> void:
	for i in 13:
		var t := lerpf(-0.93, 0.93, i / 12.0)
		var at := Vector3(t * LONG, _keel(t) - 0.18, 0)
		var slope := (_keel(t + 0.02) - _keel(t - 0.02)) / (0.04 * LONG)
		k.block("carved", at, Vector3(1.5, 0.95 - absf(t) * 0.3, 1.15 - absf(t) * 0.4), Basis(Vector3.BACK, atan(slope)), 0.09)
	for end: float in [-1.0, 1.0]: # a stem of stone that curls over at both ends, higher at the bow
		var big := 1.0 if end > 0.0 else 0.72
		var middle := Vector3(end * (LONG + 0.1 * big), _rail(end) + 0.55 * big, 0)
		k.arc("carved", Transform3D(Basis(Vector3.RIGHT, PI * 0.5), middle), 1.15 * big, 0.55 * big, 0.62 * big, PI * 0.42 if end > 0.0 else -PI * 0.45, PI * 1.45 if end > 0.0 else PI * 0.58, 16)
		k.gem(middle, 1.15 * big, 0.3 * big, hue)
		k.arc("gold", Transform3D(Basis(Vector3.RIGHT, PI * 0.5), middle), 0.8 * big, 0.10, 0.2, 0.0, TAU, 20)
	k.lathe("carved", Transform3D(Basis.IDENTITY, Vector3(-0.4, -4.6, 0)), [[0.0, 0.0], [0.5, 0.2], [0.8, 0.8], [0.8, 1.2], [1.05, 1.5], [0.8, 2.0], [0.0, 2.0]], { "corners": 6, "runes": [2] })
	k.gem(Vector3(-0.4, -5.7, 0), 1.9, 0.42, hue)
	k.solid_box(Vector3(0, -1.6, 0), Vector3(12, 2.2, 3.0))


func _deck(k: Kit) -> void:
	const BOARD := 0.44
	var rows := int(WIDE * 2.0 / BOARD)
	for i in rows:
		var z := -WIDE + (i + 0.5) * BOARD
		var t := 0.0
		while t < 0.985 and _half(t) > absf(z) + 0.12:
			t += 0.015
		var from := -t * LONG
		var to := t * LONG
		var x := from
		while x < to - 0.1:
			var length := minf(k.any(2.6, 4.4), to - x)
			if to - x - length < 0.7:
				length = to - x
			if not (k.chance(0.05) and absf(x) > 4.0): # here and there one is missing
				k.block("wood", Vector3(x + length * 0.5, -0.05 + k.any(-0.012, 0.012), z), Vector3(length - 0.02, 0.1, BOARD - 0.02), Basis.IDENTITY, 0.012)
			x += length
	k.block("beam", Vector3(0, -0.16, 0), Vector3(15.5, 0.08, 4.4), Basis.IDENTITY, 0.0, 0.0, 0.75) # dark below the gaps
	for i in 7: # the floor one stands on
		var t := lerpf(-0.86, 0.86, i / 6.0)
		k.solid_box(Vector3(t * LONG, -0.2, 0), Vector3(LONG * 0.29, 0.4, _half(t) * 2.0))
	k.block("beam", Vector3(0, -0.05, WIDE + 0.1), Vector3(2.7, 0.14, 0.7), Basis.IDENTITY, 0.03)
	k.solid_box(Vector3(0, -0.1, WIDE + 0.15), Vector3(2.7, 0.2, 0.9))


## Crystal in a ring on an arm beside the hull: these carry the ship.
func _lifter(k: Kit, t: float, side: float, hue: Color, whole: bool) -> void:
	var foot := _skin(t, 0.62, side)
	var at := foot + Vector3(0, 0.15, side * 1.5)
	k.block("carved", foot + Vector3(0, 0, side * 0.2), Vector3(1.0, 0.8, 0.6), Basis.IDENTITY, 0.07)
	k.block("carved", foot + Vector3(0, 0.05, side * 0.62), Vector3(0.44, 0.36, 0.9), Basis.IDENTITY, 0.05)
	var turn := Transform3D(Basis(Vector3.UP, 0.0), at)
	k.arc("gold", turn, 0.72, 0.17, 0.26, 0.0, TAU, 26)
	k.arc("carved", turn * Transform3D(Basis.IDENTITY, Vector3(0, -0.02, 0)), 0.92, 0.20, 0.4, (-side * PI * 0.5) - 1.15, (-side * PI * 0.5) + 1.15, 10)
	if whole:
		k.gem(at, 2.7, 0.52, hue)
	else:
		k.gem(at + Vector3(0, -0.5, 0), 1.0, 0.42, hue.darkened(0.45), Basis(Vector3.RIGHT, 0.5))


func _mast(k: Kit, at: Vector3, cloth_: Array) -> void:
	k.lathe("carved", Transform3D(Basis.IDENTITY, at), [[0.0, 0.0], [0.5, 0.0], [0.5, 0.25], [0.34, 0.4], [0.0, 0.4]], { "corners": 8, "bevel": 0.04 })
	var top := at + Vector3(0.25, 6.9, 0)
	k.pipe("beam", [at + Vector3.UP * 0.2, at + Vector3(0.1, 3.4, 0), top], [0.2, 0.17, 0.11], 9)
	k.solid_drum(at, 0.3, 6.0)
	for y: float in [1.2, 3.2, 5.4]:
		k.arc("gold", Transform3D(Basis.IDENTITY, at + Vector3(0.04 * y, y, 0)), 0.18, 0.07, 0.14, 0.0, TAU, 12)
	k.gem(top + Vector3.UP * 0.55, 0.8, 0.2, Color(1.0, 0.74, 0.36))
	# Two yards lie along the ship, the torn sail between them can be seen from home.
	var high := at + Vector3(0.2, 6.0, 0.28)
	var low := at + Vector3(0.1, 2.75, 0.55)
	k.pipe("beam", [high + Vector3(-2.7, 0.1, 0), high, high + Vector3(2.8, -0.1, 0)], [0.05, 0.10, 0.05], 6)
	k.pipe("beam", [low + Vector3(-2.9, 0.05, 0), low, low + Vector3(3.0, 0.15, 0)], [0.05, 0.10, 0.05], 6)
	k.cloth(high + Vector3(-2.5, 0.05, 0), high + Vector3(2.6, -0.1, 0), low + Vector3(2.8, 0.2, 0), low + Vector3(-2.7, 0.1, 0), cloth_[0], cloth_[1], 0.32, 0.9, 12, 9)
	for end: Vector3 in [Vector3(8.7, 2.6, 0), Vector3(-8.7, 1.7, 0)]:
		var line := k.rope("beam", top, end, 0.35, 0.025, 10, 4)
		for i in range(1, 10, 2):
			k.lantern(line[i] + Vector3.DOWN * 0.24, 0.13)
	for side: float in [-1.0, 1.0]:
		k.rope("beam", top, _skin(-0.18, 1.0, side), 0.05, 0.022, 4, 4)
		k.rope("beam", top, _skin(0.3, 1.0, side), 0.05, 0.022, 4, 4)


func _cabin(k: Kit, cloth_: Array) -> void:
	var at := Vector3(-5.35, 0, -0.55)
	var size := Vector3(2.7, 2.0, 2.9)
	for side: float in [-1.0, 1.0]:
		for n in 5:
			k.block("wood", at + Vector3(0, 0.22 + n * 0.4, side * size.z * 0.5), Vector3(size.x, 0.39, 0.12), Basis.IDENTITY, 0.02)
			if side < 0.0 or n < 1 or n > 3:
				k.block("wood", at + Vector3(side * size.x * 0.5, 0.22 + n * 0.4, 0), Vector3(0.12, 0.39, size.z), Basis.IDENTITY, 0.02)
			else: # room for a round window
				for s: float in [-1.0, 1.0]:
					k.block("wood", at + Vector3(size.x * 0.5, 0.22 + n * 0.4, s * 1.05), Vector3(0.12, 0.39, 0.8), Basis.IDENTITY, 0.02)
		for s: float in [-1.0, 1.0]:
			k.block("beam", at + Vector3(side * size.x * 0.5, 1.05, s * size.z * 0.5), Vector3(0.24, 2.2, 0.24), Basis.IDENTITY, 0.03)
	var window := Transform3D(Basis(Vector3.BACK, PI * 0.5), at + Vector3(size.x * 0.5 + 0.05, 1.02, 0))
	k.arc("gold", window, 0.6, 0.14, 0.18, 0.0, TAU, 22)
	k.lathe("leaf", window, [[0.0, 0.0], [0.56, 0.0]], { "sides": 18, "tint": Color(1.0, 0.72, 0.34, 0.75) })
	k.lathe("leaf", Transform3D(Basis(Vector3.BACK, -PI * 0.5), at + Vector3(size.x * 0.5 + 0.04, 1.02, 0)), [[0.0, 0.0], [0.56, 0.0]], { "sides": 18, "tint": Color(1.0, 0.72, 0.34, 0.75) })
	for bar in 2:
		k.block("gold", window.origin, Vector3(0.05, 1.1 if bar == 0 else 0.05, 0.05 if bar == 0 else 1.1), Basis.IDENTITY, 0.01)
	for i in 9: # a curved roof of boards
		var a := lerpf(0.42, PI - 0.42, i / 8.0)
		var p := at + Vector3(0, 1.62 + sin(a) * 1.05, cos(a) * 2.0)
		k.block("shingle", p, Vector3(size.x + 0.7, 0.13, 0.66), Basis(Vector3.RIGHT, PI * 0.5 - a), 0.03)
	k.solid_box(at + Vector3(0, 1.3, 0), Vector3(size.x + 0.1, 2.6, size.z + 0.1))
	k.lantern(at + Vector3(size.x * 0.5 + 0.4, 2.1, 1.3), 0.2)
	k.cloth(at + Vector3(size.x * 0.5 + 0.1, 2.25, -1.4), at + Vector3(size.x * 0.5 + 0.1, 2.25, 0.8), at + Vector3(size.x * 0.5 + 1.35, 1.95, 0.8), at + Vector3(size.x * 0.5 + 1.35, 1.95, -1.4), cloth_[1], cloth_[0], 0.0, 0.12, 8, 3)
	for z: float in [-1.4, 0.8]:
		k.pipe("beam", [at + Vector3(size.x * 0.5 + 1.35, 0, z), at + Vector3(size.x * 0.5 + 1.35, 1.97, z)], [0.05, 0.04], 5)


## Boxes, jars and seeds of six kinds that did not wait.
func _cargo(k: Kit) -> void:
	for spot: Array in [[Vector3(7.0, 0.0, -0.9), 0.9, 0.3], [Vector3(6.1, 0.0, -1.35), 0.75, 1.0], [Vector3(6.75, 0.86, -1.0), 0.6, 0.7]]:
		var size: float = spot[1]
		var turn := Basis(Vector3.UP, spot[2])
		var at: Vector3 = spot[0] + Vector3.UP * size * 0.45
		k.block("wood", at, Vector3(size, size * 0.9, size), turn, 0.03)
		for s: float in [-1.0, 1.0]:
			k.block("beam", at + Vector3.UP * s * size * 0.36, Vector3(size * 1.06, size * 0.14, size * 1.06), turn, 0.015)
		k.solid_box(at, Vector3(size, size * 0.9, size), turn)
	for i in 3:
		var at := Vector3(5.1 + i * 0.62, 0, -2.0 + i * 0.18)
		var h := k.any(0.6, 0.85)
		k.lathe("carved", Transform3D(Basis.IDENTITY, at), [[0.0, 0.0], [0.16, 0.0], [0.28, h * 0.45], [0.16, h * 0.86], [0.2, h], [0.0, h * 0.95]], { "sides": 12, "bevel": 0.03 })
	var petals: Array[Color] = [Color(1.0, 0.6, 0.8), Color(0.65, 0.75, 1.0), Color(1.0, 0.8, 0.4), Color(0.8, 0.55, 1.0), Color(0.5, 1.0, 0.85), Color(1.0, 0.5, 0.45)]
	for i in 6: # planters along the far rail
		var at := Vector3(-1.4 + i * 0.95, 0.0, -2.62 + absf(i - 2.0) * 0.02)
		if i == 5:
			at = Vector3(2.4, 0, 2.35)
		k.block("beam", at + Vector3.UP * 0.18, Vector3(0.82, 0.36, 0.5), Basis.IDENTITY, 0.03)
		k.solid_box(at + Vector3.UP * 0.2, Vector3(0.82, 0.4, 0.5))
		var big := 0.9 if i == number % 6 else 0.42
		k.bloom(at + Vector3.UP * 0.34, big, Color(0.14, 0.5, 0.42), petals[(i + number) % 6])
		k.tuft(at + Vector3(0.25, 0.34, 0), 0.3)


# --- The scale --------------------------------------------------------------

func _scale_frame(k: Kit) -> void:
	k.lathe("carved", Transform3D(Basis.IDENTITY, POST), [[0.0, 0.0], [0.55, 0.0], [0.55, 0.2], [0.3, 0.32], [0.2, 1.2], [0.18, 2.1], [0.28, 2.2], [0.28, 2.36], [0.0, 2.36]], { "corners": 8, "bevel": 0.035 })
	k.solid_drum(POST, 0.3, 2.4)
	k.spots["post"] = Transform3D(Basis.IDENTITY, POST)
	var bar: Kit = k.piece("bar", Transform3D(Basis.IDENTITY, POST + Vector3.UP * 2.5))
	bar.pipe("gold", [Vector3(-1.35, 0.06, 0), Vector3(-0.6, 0.12, 0), Vector3(0, 0.0, 0), Vector3(0.6, 0.12, 0), Vector3(1.35, 0.06, 0)], [0.05, 0.08, 0.12, 0.08, 0.05], 8)
	bar.gem(Vector3(0, 0.32, 0), 0.45, 0.12, Color(1.0, 0.75, 0.35))
	for i in 2:
		var pan: Kit = k.piece("pan_%d" % i, Transform3D(Basis.IDENTITY, POST + Vector3(-1.35 if i == 0 else 1.35, 2.5, 0)))
		for n in 3:
			var out := Vector3(cos(n * TAU / 3.0 + 0.5), 0, sin(n * TAU / 3.0 + 0.5)) * 0.42
			pan.pipe("gold", [Vector3.ZERO, out + Vector3.DOWN * 1.25], [0.018, 0.018], 4)
		pan.lathe("gold", Transform3D(Basis.IDENTITY, Vector3.DOWN * 1.42), [[0.0, 0.0], [0.3, 0.02], [0.5, 0.17], [0.46, 0.17], [0.28, 0.06], [0.0, 0.05]], { "sides": 18, "bevel": 0.01 })
	# The other pan holds a stone with as many lights as it weighs.
	var weight := goal()
	var load_: Kit = k.pieces["pan_0"]
	load_.lathe("carved", Transform3D(Basis.IDENTITY, Vector3.DOWN * 1.34), [[0.0, 0.0], [0.3, 0.0], [0.34, 0.36], [0.24, 0.48], [0.0, 0.48]], { "corners": 7, "bevel": 0.03 })
	for i in weight:
		var a := i * TAU / weight
		load_.glow(Vector3(cos(a) * 0.36, -1.12, sin(a) * 0.36), 0.055, Color(0.35, 1.0, 0.92, 1.0))
	var x := [2.3, 3.0, 4.1]
	for i in 3:
		var size: float = [0.24, 0.31, 0.4][i]
		var at := Vector3(x[i], 0, 0.75 + 0.1 * i)
		var stone: Kit = k.piece("ballast_%d" % i, Transform3D(Basis(Vector3.UP, i * 1.3), at))
		stone.lathe("carved", Transform3D.IDENTITY, [[0.0, 0.0], [size, 0.0], [size * 1.1, size * 0.8], [size * 0.7, size * 1.2], [0.0, size * 1.2]], { "corners": 7, "bevel": 0.04 })
		for n in 1 << i:
			var a := n * TAU / (1 << i) + 0.4
			stone.glow(Vector3(cos(a) * size * 1.02, size * 0.5, sin(a) * size * 1.02), 0.05, Color(1.0, 0.72, 0.3, 1.0))


## 3, 5, 6 or 7: always at least two stones.
func goal() -> int:
	return [3, 5, 6, 7][absi(number) % 4]


func _start() -> void:
	var on := 0
	if state["puzzle"].has("on"):
		on = clampi(int(Save.number(state["puzzle"]["on"], 0)), 0, 7)
	state["puzzle"] = { "on": on if on != goal() or state["solved"] else 0 }
	for i in 3:
		usable("ballast_%d" % i, Vector3.ONE * [0.7, 0.8, 1.0][i], func() -> String: return _stone_text(i), func() -> void: move_stone(i))
	usable("post", Vector3(1.0, 2.4, 1.0), func() -> String: return "" if state["solved"] or state["puzzle"]["on"] == 0 else "Take the stones off again", reset)
	_tilt = _wanted_tilt()


func _stone_text(i: int) -> String:
	if state["solved"]:
		return ""
	return ("Take it off the scale" if _on(i) else "Put it on the scale") + " (weight %d)" % (1 << i)


func _on(i: int) -> bool:
	return int(state["puzzle"]["on"]) & (1 << i) != 0


func move_stone(i: int) -> void:
	if state["solved"]:
		return
	state["puzzle"]["on"] = int(state["puzzle"]["on"]) ^ (1 << i)
	sparkle("post", "stone")
	_show()
	if int(state["puzzle"]["on"]) == goal():
		solve()


func reset() -> void:
	if not state["solved"]:
		state["puzzle"]["on"] = 0
		_show()


func _wanted_tilt() -> float:
	return clampf((goal() - int(state["puzzle"]["on"])) * 0.07, -0.3, 0.3)


func _show() -> void:
	_hang()


func _animate(delta: float) -> void:
	var wanted := _wanted_tilt()
	if absf(_tilt - wanted) > 0.0005:
		_tilt = lerpf(_tilt, wanted, 1.0 - exp(-3.0 * delta))
		_hang()


## The bar turns, the pans hang from its ends, and the stones lie in the right one or on the deck.
func _hang() -> void:
	nodes["bar"].rotation.z = _tilt
	for i in 2:
		nodes["pan_%d" % i].position = nodes["bar"].transform * Vector3(-1.35 if i == 0 else 1.35, 0.06, 0)
	var slot := 0
	for i in 3:
		var stone: Node3D = nodes["ballast_%d" % i]
		if _on(i):
			stone.position = nodes["pan_1"].position + [Vector3(0.2, -1.36, 0.1), Vector3(-0.2, -1.36, 0.12), Vector3(0.0, -1.33, -0.12)][i]
			stone.scale = Vector3.ONE * 0.62
			slot += 1
		else:
			stone.position = spots["ballast_%d" % i].origin
			stone.scale = Vector3.ONE
