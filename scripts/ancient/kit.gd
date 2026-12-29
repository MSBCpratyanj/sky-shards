extends "res://scripts/ancient/stonework.gd"
## The modules of the ancient builders: pillars, arches, walls and gates, floor tiles, stairs, pedestals, sockets, tiers,
## floating rings, dials, and what is left of them. All of them look towards -Z of their `turn` and bring simple solids.
## docs/ANCIENT.md has a table of them. scripts/ruins/ruin_builder.gd puts together what all five ruins share.

## Metres from the foot of a pillar to the ground below it, so that it also stands on uneven ground.
const SUNK := 0.35


## Works at another place until leave() is called with the result.
func enter(at: Vector3, turn := 0.0) -> Transform3D:
	var before := place
	place = place * Transform3D(Basis(Vector3.UP, turn), at)
	return before


func leave(before: Transform3D) -> void:
	place = before


# --- Pillars ----------------------------------------------------------------

## A thick pillar: plinth, foot, bronze collar, tapered shaft with a lit slot, heavy cap.
## how: "broken" 0..1 = where it snapped off, "side" -1, 1 or 2 = a buttress on the left, the right or both,
## "faces" = turns of the lit slots, "moss" = more moss, "plain" = without slots, "soft" = without solids.
func pillar(at: Vector3, height: float, width := 1.1, turn := 0.0, how := {}) -> void:
	var before := enter(at, turn)
	var w := width
	var moss: float = how.get("moss", 0.0)
	var broken: float = how.get("broken", 1.0)
	var low := 0.24 * height
	box(STONE, Vector3(0, 0.16 - SUNK * 0.5, 0), Vector3(w * 1.62, 0.36 + SUNK, w * 1.62), 0.05, 0.0, DOWN, PLAIN, moss + 0.12)
	taper(STONE, Vector3(0, 0.34, 0), Vector2(w, w) * 1.42, Vector2(w, w) * 1.28, low, 0.05, DOWN, SIGN if w > 0.85 else PANEL, Vector3.ZERO, moss + 0.06)
	box(BRONZE, Vector3(0, 0.34 + low + 0.06, 0), Vector3(w * 1.36, 0.15, w * 1.36), 0.035)
	var foot := 0.34 + low + 0.13
	var top := height - 0.86 * minf(w, 1.3)
	var end := lerpf(foot, top, broken)
	var steps := maxi(int(ceilf((end - foot) / 1.35)), 1)
	var wide := func(y: float) -> float: return w * lerpf(1.14, 0.84, clampf((y - foot) / (top - foot), 0.0, 1.0))
	for i in steps:
		var a := lerpf(foot, end, float(i) / steps)
		var b := lerpf(foot, end, (i + 1.0) / steps)
		var wa: float = wide.call(a)
		var wb: float = wide.call(b)
		if broken < 1.0 and i == steps - 1: # snapped off along a slant
			var h := b - a
			block(STONE, PackedVector3Array([Vector3(-wa, a * 2.0, -wa) * 0.5, Vector3(wa, a * 2.0, -wa) * 0.5, Vector3(wa, a * 2.0, wa) * 0.5, Vector3(-wa, a * 2.0, wa) * 0.5,
					Vector3(-wb * 0.5, a + h * 1.25, -wb * 0.5), Vector3(wb * 0.42, a + h * 0.75, -wb * 0.5), Vector3(wb * 0.46, a + h * 0.35, wb * 0.4), Vector3(-wb * 0.45, a + h * 0.95, wb * 0.46)]), 0.05, DOWN, PLAIN, moss + 0.1)
		else:
			taper(STONE, Vector3(random(-0.012, 0.012), a, random(-0.012, 0.012)), Vector2(wa, wa), Vector2(wb, wb), b - a, 0.035, DOWN, PLAIN, Vector3.ZERO, moss)
	if not how.has("plain"):
		for face: float in how.get("faces", [0.0]):
			var tall := (end - foot) * (0.92 if broken >= 1.0 else 0.62)
			_slot(face, foot + 0.02, tall, wide.call(foot) * 0.5, wide.call(foot + tall) * 0.5, w)
	if broken >= 1.0:
		var y := top
		var s := minf(w, 1.3) # heavy cap, but not taller on giants
		box(BRONZE, Vector3(0, y + 0.05 * s, 0), Vector3(w * 0.98, 0.12 * s, w * 0.98), 0.025, 0.0)
		taper(STONE, Vector3(0, y + 0.11 * s, 0), Vector2(w, w) * 1.0, Vector2(w, w) * 1.2, 0.20 * s, 0.03, 0)
		box(BRONZE, Vector3(0, y + 0.36 * s, 0), Vector3(w * 1.26, 0.12 * s, w * 1.26), 0.03)
		box(STONE, Vector3(0, y + 0.55 * s, 0), Vector3(w * 1.08, 0.28 * s, w * 1.08), 0.035, 0.0, DOWN, PLAIN, moss)
		box(BRONZE, Vector3(0, y + 0.74 * s, 0), Vector3(w * 1.16, 0.12 * s, w * 1.16), 0.03)
		box(STONE, Vector3(0, y + 0.79 * s, 0), Vector3(w * 0.92, 0.08 * s, w * 0.92), 0.02, 0.0, DOWN, PLAIN, moss + 0.2)
	var side: int = how.get("side", 0)
	for s: float in [-1.0, 1.0]:
		if side == 2 or side == int(s):
			_buttress(s, w, foot + (end - foot) * 0.55, moss)
	if not how.has("soft"):
		solid_taper(Vector3(0, -SUNK, 0), Vector2(w, w) * 1.62, Vector2(w, w) * 0.9, (end if broken < 1.0 else height) + SUNK) # one piece without a lip, so nobody gets caught
	leave(before)


## The lit slot of a pillar with its diamond, in a frame of bronze.
func _slot(face: float, low: float, tall: float, near_low: float, near_high: float, w: float) -> void:
	var before := place
	place = place * Transform3D(Basis(Vector3.UP, face), Vector3.ZERO) * Transform3D(Basis(Vector3.RIGHT, atan2(near_low - near_high, tall)), Vector3(0, low, -near_low))
	var s := clampf(w * 0.085, 0.05, 0.14)
	var d := w * 0.27
	var h := tall * 0.95
	var kite := minf(w * 0.86, tall * 0.42)
	var from := h - kite
	band(BRONZE, PackedVector2Array([Vector2(-s, 0.02), Vector2(-s, from), Vector2(-d, from + kite * 0.52), Vector2(0, h), Vector2(d, from + kite * 0.52), Vector2(s, from), Vector2(s, 0.02)]), -w * 0.085, 0.01, 0.15, false, 0.018, BACK)
	sheet(ENERGY, PackedVector3Array([Vector3(-s, 0.02, -0.02), Vector3(-s, from, -0.02), Vector3(s, from, -0.02), Vector3(s, 0.02, -0.02)]), Vector3.FORWARD)
	var mid := from + kite * 0.52
	var k := 0.72
	sheet(ENERGY, PackedVector3Array([Vector3(0, mid - kite * 0.40 * k, -0.03), Vector3(-d * k, mid, -0.03), Vector3(0, mid + kite * 0.46 * k, -0.03), Vector3(d * k, mid, -0.03)]), Vector3.FORWARD)
	place = before


## A stone that leans against a pillar.
func _buttress(s: float, w: float, high: float, moss: float) -> void:
	var z := w * 0.42
	var a := w * 0.60
	var stones := [[0.0, w * 1.42, 0.62], [0.62, w * 1.06, 1.0]]
	for i in 2:
		var y0: float = high * float(stones[i][0]) - (SUNK if i == 0 else 0.0)
		var y1: float = high * float(stones[i][2])
		var x0: float = stones[i][1]
		var x1: float = w * 1.10 if i == 0 else w * 0.58
		block(STONE, PackedVector3Array([Vector3(s * a * 0.6, y0, -z), Vector3(s * x0, y0, -z), Vector3(s * x0, y0, z), Vector3(s * a * 0.6, y0, z),
				Vector3(s * a * 0.6, y1, -z * 0.92), Vector3(s * x1, y1, -z * 0.92), Vector3(s * x1, y1, z * 0.92), Vector3(s * a * 0.6, y1, z * 0.92)]), 0.045, DOWN | (LEFT if s > 0.0 else RIGHT), PLAIN, moss + 0.12)
	var foot := w * 0.81 # the solid has the depth of the pillar, so that there is no groove between them
	var top := w * 0.5
	solid_wedge(PackedVector3Array([Vector3(0, -SUNK, -foot), Vector3(s * w * 1.45, -SUNK, -foot), Vector3(s * w * 1.45, -SUNK, foot), Vector3(0, -SUNK, foot),
			Vector3(0, high * 1.15, -top), Vector3(s * top, high * 1.15, -top), Vector3(s * top, high * 1.15, top), Vector3(0, high * 1.15, top)]))


## An obelisk with a point of bronze or crystal.
func obelisk(at: Vector3, height: float, width := 1.2, turn := 0.0, how := {}) -> void:
	var before := enter(at, turn)
	var w := width
	box(STONE, Vector3(0, 0.12 - SUNK * 0.5, 0), Vector3(w * 1.5, 0.32 + SUNK, w * 1.5), 0.05, 0.0, DOWN, PLAIN, 0.1)
	box(BRONZE, Vector3(0, 0.34, 0), Vector3(w * 1.2, 0.14, w * 1.2), 0.03, 0.0, DOWN)
	var lean: Vector3 = how.get("lean", Vector3.ZERO)
	var steps := maxi(int(height / 1.7), 2)
	var end: float = height * float(how.get("broken", 1.0))
	var last := Vector3(0, 0.4, 0)
	for i in steps:
		var a := float(i) / steps
		var b := (i + 1.0) / steps
		if b * height > end + 0.1:
			break
		var wa := w * lerpf(1.0, 0.34, a)
		var wb := w * lerpf(1.0, 0.34, b)
		var next := Vector3(0, 0.4, 0) + (Vector3.UP * (height - 0.4) + lean) * b
		taper(STONE if i % 3 != 1 else DARK, last, Vector2(wa, wa), Vector2(wb, wb), next.y - last.y, 0.035, DOWN, PANEL if i == 0 else PLAIN, Vector3(next.x - last.x, 0, next.z - last.z))
		last = next
	if end >= height:
		box(BRONZE, last + Vector3.UP * 0.04, Vector3(w * 0.42, 0.13, w * 0.42), 0.025)
		gem(how.get("point", CYAN), last + Vector3.UP * (0.14 + w * 0.42), w * 0.15, w * 0.95)
	_slot(0.0, 0.44, minf(end - 0.5, height * 0.52), w * 0.5, w * lerpf(0.5, 0.34, minf(end - 0.5, height * 0.52) / height), w * 0.8)
	if not how.has("soft"):
		solid_taper(Vector3(0, -SUNK, 0), Vector2(w, w) * 1.4, Vector2(w, w) * 0.4, end + SUNK, lean)
	leave(before)


# --- Arches, walls and gates ------------------------------------------------

## A gate of two piers and a beam with chamfered corners, a bronze line along the opening, and a sign over it.
## how: "broken" = the beam has fallen, "moss", "deep" = thickness, "pier" = width of the piers.
func arch(at: Vector3, span: float, height: float, turn := 0.0, how := {}) -> void:
	var before := enter(at, turn)
	var deep: float = how.get("deep", 1.15)
	var pier: float = how.get("pier", 1.0)
	var moss: float = how.get("moss", 0.0)
	var s := span * 0.5
	var cut := minf(span * 0.20, height * 0.2)
	var beam := pier * 0.82
	for side: float in [-1.0, 1.0]:
		var x := side * (s + pier * 0.5)
		var standing: bool = not how.has("broken") or side < 0.0
		box(STONE, Vector3(x, 0.15 - SUNK * 0.5, 0), Vector3(pier * 1.36, 0.4 + SUNK, deep * 1.34), 0.05, 0.0, DOWN, PLAIN, moss + 0.14)
		var y := 0.35
		var courses := maxi(int(round((height - 0.35) / 1.05)), 2)
		var top := height if standing else height * 0.62
		for i in courses:
			var next := lerpf(0.35, height, (i + 1.0) / courses)
			if next > top + 0.2:
				break
			taper(STONE, Vector3(x, y, 0), Vector2(pier * lerpf(1.12, 1.0, float(i) / courses), deep * lerpf(1.1, 1.0, float(i) / courses)),
					Vector2(pier * lerpf(1.12, 1.0, (i + 1.0) / courses), deep * lerpf(1.1, 1.0, (i + 1.0) / courses)), next - y, 0.04, DOWN, SIGN if i == 0 else PLAIN, Vector3.ZERO, moss)
			y = next
		box(BRONZE, Vector3(x, 0.35 + (height - 0.35) / courses, 0), Vector3(pier * 1.2, 0.13, deep * 1.18), 0.03)
		if standing:
			for z: float in [-1.0, 1.0]: # the lit line on both sides
				var low := 0.55 + (height - 0.35) / courses
				var high := height - 0.25
				var on := deep * 0.5 + 0.045
				sheet(ENERGY, PackedVector3Array([Vector3(x - 0.075, low, z * (on + 0.02)), Vector3(x - 0.075, high, z * on), Vector3(x + 0.075, high, z * on), Vector3(x + 0.075, low, z * (on + 0.02))]), Vector3(0, 0, z))
				for edge: float in [-1.0, 1.0]:
					box(BRONZE, Vector3(x + edge * 0.115, (low + high) * 0.5, z * on), Vector3(0.075, high - low + 0.08, 0.10), 0.015, 0.0, FRONT if z > 0.0 else BACK)
		if standing: # the corner stone under the beam
			var cx := side * s
			block(STONE, PackedVector3Array([Vector3(cx, height - cut, -deep * 0.48), Vector3(cx + side * 0.05, height - cut, -deep * 0.48), Vector3(cx + side * 0.05, height - cut, deep * 0.48), Vector3(cx, height - cut, deep * 0.48),
					Vector3(cx - side * cut, height, -deep * 0.48), Vector3(cx + side * 0.05, height, -deep * 0.48), Vector3(cx + side * 0.05, height, deep * 0.48), Vector3(cx - side * cut, height, deep * 0.48)]), 0.0, UP)
		if not how.has("soft"):
			solid(Vector3(x, top * 0.5 - SUNK * 0.5, 0), Vector3(pier * 1.2, top + SUNK, deep * 1.15))
	if how.has("broken"):
		var piece := s + pier * 1.1
		tilted(STONE, Transform3D(Basis(Vector3.BACK, -0.10), Vector3(-s - pier * 0.5 + piece * 0.36, height + beam * 0.5 - 0.03, 0)), Vector3(piece * 0.72, beam, deep * 1.06), 0.05, 0, ANGLES, moss)
		tilted(STONE, Transform3D(Basis(Vector3.UP, 0.5) * Basis(Vector3.BACK, 0.32), Vector3(s * 0.75, 0.42, -deep * 1.0)), Vector3(piece * 0.7, beam, deep), 0.05, 0, ANGLES, moss + 0.15)
		solid(Vector3(-s - pier * 0.5 + piece * 0.36, height + beam * 0.5, 0), Vector3(piece * 0.7, beam, deep))
	else:
		var whole := span + pier * 2.0
		var y := height + beam * 0.5
		for side: float in [-1.0, 1.0]:
			box(STONE, Vector3(side * (whole * 0.5 - pier * 0.46), y, 0), Vector3(pier * 1.16, beam, deep * 1.1), 0.045, 0.0, 0, PANEL, moss)
			var from := side * (whole * 0.5 - pier * 1.04)
			var to := side * 0.5
			box(STONE, Vector3((from + to) * 0.5, y, 0), Vector3(absf(from - to), beam * 0.92, deep), 0.045, 0.0, 0, ANGLES, moss)
			coping(Vector3(side * (whole * 0.25 + 0.12), height + beam + 0.05, 0), whole * 0.5 - 0.3, deep * 1.16, 0.13, moss + 0.16)
		for z: float in [-1.0, 1.0]: # the bronze line along the opening
			band(BRONZE, PackedVector2Array([Vector2(-s, height * 0.36), Vector2(-s, height - cut), Vector2(-s + cut, height), Vector2(s - cut, height), Vector2(s, height - cut), Vector2(s, height * 0.36)]), -0.13, z * (deep * 0.5 + 0.03), 0.12, false, 0.02)
		_keystone(Vector3(0, y + 0.10, 0), beam * 0.78, deep * 0.5 + 0.10)
		if not how.has("soft"):
			solid(Vector3(0, y, 0), Vector3(whole, beam, deep))
	leave(before)


## A slab on top of something along x: stone between two edges of bronze.
func coping(at: Vector3, long: float, deep: float, high: float, moss := 0.0) -> void:
	var edge := minf(deep * 0.16, 0.16)
	box(STONE, at + Vector3.UP * high * 0.12, Vector3(long - 0.04, high, deep - edge * 1.6), 0.025, 0.0, DOWN, PLAIN, moss)
	for z: float in [-1.0, 1.0]:
		box(BRONZE, at + Vector3(0, 0, z * (deep - edge) * 0.5), Vector3(long, high, edge), 0.025)


## Bronze along both edges of a round arch, on its inner or its outer side.
func arch_rims(centre: Vector3, low: float, high: float, depth: float, from: float, to: float, count: int) -> void:
	for z: float in [-1.0, 1.0]:
		vault(BRONZE, centre + Vector3(0, 0, z * (depth * 0.5 - 0.11)), low, high, 0.24, from, to, count, 0.0, 0.025)


## A six-sided stone with a crystal in a frame, on both sides of a beam.
func _keystone(at: Vector3, size: float, deep: float) -> void:
	var six := PackedVector2Array()
	for i in 6:
		six.append(Vector2(at.x + cos(TAU * i / 6.0) * size, at.y + sin(TAU * i / 6.0) * size))
	for half in 2: # two blocks make the six sides
		var p := [six[3], six[0], six[1], six[2]] if half == 0 else [six[4], six[5], six[0], six[3]]
		block(STONE, PackedVector3Array([Vector3(p[0].x, p[0].y, at.z - deep), Vector3(p[1].x, p[1].y, at.z - deep), Vector3(p[1].x, p[1].y, at.z + deep), Vector3(p[0].x, p[0].y, at.z + deep),
				Vector3(p[3].x, p[3].y, at.z - deep), Vector3(p[2].x, p[2].y, at.z - deep), Vector3(p[2].x, p[2].y, at.z + deep), Vector3(p[3].x, p[3].y, at.z + deep)]), 0.03, UP if half == 1 else DOWN)
	for z: float in [-1.0, 1.0]:
		band(BRONZE, six, -size * 0.17, at.z + z * deep, 0.12, true)
		diamond(Vector3(at.x, at.y, at.z + z * (deep + 0.02)), size * 0.52, z)


## A lit diamond in a frame of bronze on something that looks to -z (or +z when `z` is 1).
func diamond(at: Vector3, size: float, z := -1.0) -> void:
	var four := PackedVector2Array([Vector2(at.x + size, at.y), Vector2(at.x, at.y + size * 1.15), Vector2(at.x - size, at.y), Vector2(at.x, at.y - size * 1.15)])
	band(BRONZE, four, size * 0.30, at.z, 0.09, true)
	sheet(ENERGY, PackedVector3Array([Vector3(four[0].x, four[0].y, at.z + z * 0.012), Vector3(four[1].x, four[1].y, at.z + z * 0.012), Vector3(four[2].x, four[2].y, at.z + z * 0.012), Vector3(four[3].x, four[3].y, at.z + z * 0.012)]), Vector3(0, 0, z))


## A wall in courses with a plinth, a carved band under the coping, and bronze lines.
## how: "ends" = [height at its left end, at its right end] as parts of the whole when it has crumbled,
## "door" = [x, width, height], "moss", "thick".
func wall(at: Vector3, length: float, height: float, turn := 0.0, how := {}) -> void:
	var before := enter(at, turn)
	var thick: float = how.get("thick", 0.9)
	var moss: float = how.get("moss", 0.0)
	var ends: Array = how.get("ends", [1.0, 1.0])
	var whole: bool = ends[0] >= 1.0 and ends[1] >= 1.0
	var door: Array = how.get("door", [99.0, 0.0, 0.0])
	var half := length * 0.5
	var high := func(x: float) -> float: return height * lerpf(ends[0], ends[1], smoothstep(-half, half, x))
	box(STONE, Vector3(0, 0.12 - SUNK * 0.5, 0), Vector3(length + 0.24, 0.42 + SUNK, thick * 1.36), 0.05, 0.0, DOWN, PLAIN, moss + 0.14) if door[1] <= 0.0 else _sill(length, thick, door, moss)
	var courses := maxi(int(round((height - 0.33) / 0.56)), 2)
	var tall := (height - 0.33) / courses
	for i in courses:
		var y := 0.33 + i * tall
		var frieze := i == courses - 1 and height > 1.6
		var x := -half
		var first := true
		while x < half - 0.02:
			var long := random(1.15, 1.75) * (0.6 if first and i % 2 == 1 else 1.0) if not frieze else maxf(length / ceilf(length / 2.0), 0.8)
			var to := minf(x + long, half)
			if half - to < 0.45:
				to = half
			first = false
			var from := x
			x = to
			if y + tall * 0.75 > high.call((from + to) * 0.5): # crumbled away
				continue
			var spans := [[from, to]]
			if y < float(door[2]) - 0.05: # around the door
				var a: float = door[0] - door[1] * 0.5
				var b: float = door[0] + door[1] * 0.5
				if to > a and from < b:
					spans = [[from, a], [b, to]]
			for span: Array in spans:
				if span[1] - span[0] > 0.06:
					box(STONE if not frieze else DARK, Vector3((span[0] + span[1]) * 0.5, y + tall * 0.5, random(-0.015, 0.015)), Vector3(span[1] - span[0] - 0.012, tall, thick * (1.0 if not frieze else 0.94)), 0.035, 0.0, DOWN, ANGLES if frieze else PLAIN, moss)
	if whole:
		if height > 1.6:
			box(BRONZE, Vector3(0, height - tall + 0.01, 0), Vector3(length + 0.03, 0.10, thick * 1.10), 0.025, 0.0)
		var stones := maxi(int(length / 1.7), 1)
		for i in stones:
			box(STONE, Vector3(-half + length * (i + 0.5) / stones, height + 0.13, 0), Vector3(length / stones - 0.01, 0.26, thick * 1.3), 0.045, 0.0, 0, PLAIN, moss + 0.16)
	if door[1] > 0.0:
		var a: float = door[1] * 0.5
		var c: float = a * 0.42
		var line_ := PackedVector2Array([Vector2(door[0] - a, 0.0), Vector2(door[0] - a, door[2] - c), Vector2(door[0] - a + c, door[2]), Vector2(door[0] + a - c, door[2]), Vector2(door[0] + a, door[2] - c), Vector2(door[0] + a, 0.0)])
		band(BRONZE, line_, 0.05, 0.0, thick * 1.14)
		for z: float in [-1.0, 1.0]:
			band(BRONZE, line_, -0.18, z * (thick * 0.5 + 0.03), 0.16)
			for side: float in [-1.0, 1.0]:
				var lx: float = door[0] + side * (a + 0.36)
				sheet(ENERGY, PackedVector3Array([Vector3(lx - 0.05, 0.5, z * (thick * 0.5 + 0.03)), Vector3(lx - 0.05, 1.1, z * (thick * 0.5 + 0.03)), Vector3(lx + 0.05, 1.1, z * (thick * 0.5 + 0.03)), Vector3(lx + 0.05, 0.5, z * (thick * 0.5 + 0.03))]), Vector3(0, 0, z))
		var left := Vector2(-half, door[0] - a)
		var right := Vector2(door[0] + a, half)
		for part_: Vector2 in [left, right]:
			solid(Vector3((part_.x + part_.y) * 0.5, height * 0.5, 0), Vector3(part_.y - part_.x, height + SUNK, thick))
		solid(Vector3(door[0], (height + door[2]) * 0.5, 0), Vector3(door[1], height - door[2], thick))
	elif whole:
		solid(Vector3(0, height * 0.5, 0), Vector3(length, height + 0.5, thick * 1.1))
	else:
		var parts := maxi(int(length / 1.6), 1)
		for i in parts:
			var x := -half + length * (i + 0.5) / parts
			var tall_: float = maxf(high.call(x) - tall * 0.3, 0.33)
			solid(Vector3(x, tall_ * 0.5 - 0.1, 0), Vector3(length / parts, tall_ + 0.2, thick * 1.1))
	leave(before)


func _sill(length: float, thick: float, door: Array, moss: float) -> void:
	var a: float = door[0] - door[1] * 0.5 - 0.02
	var b: float = door[0] + door[1] * 0.5 + 0.02
	for span: Array in [[-length * 0.5 - 0.12, a], [b, length * 0.5 + 0.12]]:
		box(STONE, Vector3((span[0] + span[1]) * 0.5, 0.12 - SUNK * 0.5, 0), Vector3(span[1] - span[0], 0.42 + SUNK, thick * 1.36), 0.05, 0.0, DOWN, PLAIN, moss + 0.14)


# --- Floors and stairs ------------------------------------------------------

## A square tile: four stones in a frame of bronze, with a lit cross and a socket in the middle. Its top is at `at`.
func tile(at: Vector3, size: float, turn := 0.0, lit := true) -> void:
	var before := enter(at, turn)
	var h := size * 0.5
	var gap := size * 0.035 if lit else 0.012
	box(DARK, Vector3(0, -0.17, 0), Vector3(size, 0.2, size), 0.0, 0.0, DOWN)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			var a := gap
			var b := h - 0.13
			box(STONE, Vector3(x * (a + b) * 0.5, -0.06, z * (a + b) * 0.5), Vector3(b - a, 0.12, b - a), 0.025, 0.0, DOWN)
		box(BRONZE, Vector3(x * (h - 0.06), -0.055, 0), Vector3(0.12, 0.13, size), 0.02, 0.0, DOWN)
		box(BRONZE, Vector3(0, -0.055, x * (h - 0.06)), Vector3(size - 0.24, 0.13, 0.12), 0.02, 0.0, DOWN)
	if lit:
		stream(Vector3(0, -0.03, -h + 0.12), Vector3(0, -0.03, h - 0.12), gap * 1.7)
		stream(Vector3(-h + 0.12, -0.031, 0), Vector3(h - 0.12, -0.031, 0), gap * 1.7)
		socket(Vector3(0, 0.004, 0), size * 0.13)
	leave(before)


## A round eye of bronze with energy in it, level with the floor.
func socket(at: Vector3, radius: float) -> void:
	ring(BRONZE, at, radius * 0.62, radius, -0.1, 0.0, PI / 8.0, TAU + PI / 8.0, 8, 0.0, 0.015, DOWN)
	for i in 4:
		var a := PI / 8.0 + i * PI * 0.5
		sheet(ENERGY, PackedVector3Array([at + Vector3(0, -0.012, 0), at + Vector3(cos(a) * radius * 0.64, -0.012, sin(a) * radius * 0.64), at + Vector3(cos(a + PI * 0.25) * radius * 0.64, -0.012, sin(a + PI * 0.25) * radius * 0.64),
				at + Vector3(cos(a + PI * 0.5) * radius * 0.64, -0.012, sin(a + PI * 0.5) * radius * 0.64)]), Vector3.UP)


## A channel in the floor from one place to another: energy between two edges of bronze.
func channel(from: Vector3, to: Vector3, width := 0.2, edge := 0.09) -> void:
	var way := to - from
	var turn := atan2(way.x, way.z)
	var long := Vector2(way.x, way.z).length()
	var middle := (from + to) * 0.5
	var side := Vector3(cos(turn), 0, -sin(turn))
	stream(from + Vector3.DOWN * 0.012, to + Vector3.DOWN * 0.012, width)
	for s: float in [-1.0, 1.0]:
		tilted(BRONZE, Transform3D(Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, -atan2(way.y, long)), middle + side * s * (width + edge) * 0.5 + Vector3.DOWN * 0.04), Vector3(edge, 0.1, way.length()), 0.014, DOWN)


## Stairs that go up in the direction of `turn` (+Z when 0), with cheeks at both sides. A smooth ramp is what one walks on.
func stairs(at: Vector3, turn: float, width: float, count: int, deep: float, rise: float, cheeks := true) -> void:
	var before := enter(at, turn)
	var pieces := maxi(int(width / 1.3), 1)
	for i in count:
		var high := rise * (i + 1)
		var x := -width * 0.5
		for k in pieces:
			var to := lerpf(-width * 0.5, width * 0.5, (k + 1.0) / pieces) + (random(-0.18, 0.18) if k < pieces - 1 else 0.0)
			box(STONE if (i + k) % 3 != 0 else PALE, Vector3((x + to) * 0.5, high - rise * 0.5 - 0.06, deep * (i + 0.5) + 0.03), Vector3(to - x - 0.01, rise + 0.12, deep + 0.06), 0.028, 0.0, DOWN | BACK)
			x = to
	var rise_all := rise * count
	var deep_all := deep * count
	if cheeks:
		var wide := clampf(width * 0.17, 0.24, 0.5)
		for s: float in [-1.0, 1.0]:
			var x := s * (width + wide) * 0.5
			var w := wide * 0.5
			var up := rise + 0.13
			block(STONE, PackedVector3Array([Vector3(x - w, -0.3, 0.02), Vector3(x + w, -0.3, 0.02), Vector3(x + w, -0.3, deep_all), Vector3(x - w, -0.3, deep_all),
					Vector3(x - w, up, 0.02), Vector3(x + w, up, 0.02), Vector3(x + w, rise_all + 0.13, deep_all), Vector3(x - w, rise_all + 0.13, deep_all)]), 0.03, DOWN)
			for edge: float in [-1.0, 1.0]:
				var a := x + edge * (w + 0.02)
				var c := x + edge * (w - wide * 0.24)
				block(BRONZE, PackedVector3Array([Vector3(a, up - 0.05, 0.0), Vector3(c, up - 0.05, 0.0), Vector3(c, rise_all + 0.08, deep_all), Vector3(a, rise_all + 0.08, deep_all),
						Vector3(a, up + 0.045, 0.0), Vector3(c, up + 0.045, 0.0), Vector3(c, rise_all + 0.175, deep_all), Vector3(a, rise_all + 0.175, deep_all)]), 0.015, DOWN)
			box(STONE, Vector3(x, up * 0.5 - 0.06, -wide * 0.5 + 0.05), Vector3(wide * 1.3, up + 0.36, wide * 1.25), 0.03, 0.0, DOWN)
			box(BRONZE, Vector3(x, up + 0.15, -wide * 0.5 + 0.05), Vector3(wide * 1.4, 0.09, wide * 1.35), 0.02)
			var z := -wide * 1.14 + 0.03
			sheet(ENERGY, PackedVector3Array([Vector3(x - wide * 0.16, 0.03, z), Vector3(x - wide * 0.16, up, z), Vector3(x + wide * 0.16, up, z), Vector3(x + wide * 0.16, 0.03, z)]), Vector3.FORWARD)
	var w := width * 0.5
	solid_wedge(PackedVector3Array([Vector3(-w, -0.3, 0), Vector3(w, -0.3, 0), Vector3(w, -0.3, deep_all), Vector3(-w, -0.3, deep_all), Vector3(-w, 0, 0), Vector3(w, 0, 0), Vector3(w, rise_all, deep_all), Vector3(-w, rise_all, deep_all)]))
	leave(before)


## A round tier with straight sides: stones around it, bronze along its rim, paving on top.
## `carve` is on its wall, `inner` leaves a hole in the paving for the next tier.
func tier(centre: Vector3, radius: float, low: float, high: float, sides := 8, how := {}) -> void:
	var from: float = how.get("from", PI / sides)
	var per: int = how.get("per", 1) # stones for each side
	var count := sides * per
	var rim: float = how.get("rim", 0.12)
	var moss: float = how.get("moss", 0.0)
	var inner: float = how.get("inner", radius * 0.3)
	var wide := minf(0.55, (radius - inner) * 0.6)
	var slope: float = how.get("slope", 0.05)
	ring(STONE, centre, radius - wide, radius, low, high - rim, from, from + TAU, count, 0.008, 0.03, DOWN | FRONT | UP, how.get("carve", PANEL), slope, moss + 0.05)
	ring(BRONZE, centre, radius - wide * 0.42, radius + 0.03 - slope, high - rim - 0.02, high, from, from + TAU, count, 0.0, 0.025, DOWN | FRONT, PLAIN, 0.0, moss + 0.05)
	ring(STONE, centre, inner, radius - wide * 0.42 - 0.02, high - 0.14, high - 0.004, from, from + TAU, count, 0.010, 0.022, DOWN, PLAIN, 0.0, moss)


## A pedestal with a stepped foot, a bronze head and something shining on it. `at` is the ground.
func pedestal(at: Vector3, height: float, width := 0.8, turn := 0.0) -> void:
	var before := enter(at, turn)
	var w := width
	box(STONE, Vector3(0, 0.0, 0), Vector3(w * 1.5, 0.3, w * 1.5), 0.035, 0.0, DOWN, PLAIN, 0.12)
	box(DARK, Vector3(0, 0.21, 0), Vector3(w * 1.2, 0.16, w * 1.2), 0.03, 0.0, DOWN)
	taper(STONE, Vector3(0, 0.28, 0), Vector2(w, w), Vector2(w, w) * 0.66, height - 0.44, 0.035, DOWN, PANEL)
	for i in 4: # corner straps
		var s := Vector2([-1, 1, 1, -1][i], [-1, -1, 1, 1][i])
		block(BRONZE, PackedVector3Array([_strap(s, w * 0.40, w * 0.52, 0.26), _strap(s, w * 0.52, w * 0.40, 0.26), _strap(s, w * 0.53, w * 0.53, 0.26), _strap(s, w * 0.42, w * 0.42, 0.26),
				_strap(s, w * 0.24, w * 0.35, height - 0.15), _strap(s, w * 0.35, w * 0.24, height - 0.15), _strap(s, w * 0.36, w * 0.36, height - 0.15), _strap(s, w * 0.26, w * 0.26, height - 0.15)]), 0.0, DOWN)
	box(BRONZE, Vector3(0, height - 0.12, 0), Vector3(w * 0.78, 0.10, w * 0.78), 0.02)
	box(STONE, Vector3(0, height - 0.03, 0), Vector3(w * 0.66, 0.12, w * 0.66), 0.02)
	leave(before)


static func _strap(s: Vector2, x: float, z: float, y: float) -> Vector3:
	return Vector3(s.x * x, y, s.y * z)


# --- Rings and dials --------------------------------------------------------

## A piece of a floating ring: carved stones between two rims of bronze, lit from inside.
func halo(centre: Vector3, radius: float, width: float, high: float, from: float, to: float, count: int, how := {}) -> void:
	var a := radius - width * 0.5
	var b := radius + width * 0.5
	var h := high * 0.5
	ring(STONE, centre, a, b, -h, h, from, to, count, 0.010, 0.05, 0, ANGLES if high > 0.6 else PANEL, 0.0, how.get("moss", 0.0))
	var edge := high * 0.17
	var off := 0.02 / radius
	for y: float in [-h + edge * 0.5, h - edge * 0.5]:
		ring(BRONZE, centre, b - 0.06, b + 0.07, y - edge * 0.5, y + edge * 0.5, from + off, to - off, count, 0.0, 0.025, FRONT)
		ring(BRONZE, centre, a - 0.06, a + 0.07, y - edge * 0.5, y + edge * 0.5, from + off, to - off, count, 0.0, 0.025, BACK)
	for i in count: # the lit line on the inner side and below
		var wa := lerpf(from + off * 2.0, to - off * 2.0, float(i) / count)
		var wb := lerpf(from + off * 2.0, to - off * 2.0, (i + 1.0) / count)
		var pa := Vector3(cos(wa), 0, sin(wa))
		var pb := Vector3(cos(wb), 0, sin(wb))
		var r := (a - 0.015) * 1.0
		sheet(ENERGY, PackedVector3Array([centre + pa * r + Vector3.UP * -h * 0.34, centre + pb * r + Vector3.UP * -h * 0.34, centre + pb * r + Vector3.UP * h * 0.34, centre + pa * r + Vector3.UP * h * 0.34]), -(pa + pb))
		sheet(ENERGY, PackedVector3Array([centre + pa * (radius - width * 0.13) + Vector3.UP * (-h - 0.01), centre + pb * (radius - width * 0.13) + Vector3.UP * (-h - 0.01),
				centre + pb * (radius + width * 0.13) + Vector3.UP * (-h - 0.01), centre + pa * (radius + width * 0.13) + Vector3.UP * (-h - 0.01)]), Vector3.DOWN)
	if how.get("sign", true): # a sign in the middle of its outer side
		var before := place
		var mid := (from + to) * 0.5 if count % 2 == 1 else lerpf(from, to, (count / 2 + 0.5) / count)
		var out := Vector3(cos(mid), 0, sin(mid))
		place = place * Transform3D(Basis(Vector3.UP, atan2(-out.x, -out.z)), centre + out * b * cos((to - from) * 0.5 / count))
		diamond(Vector3(0, 0, -0.05), high * 0.36)
		place = before


## A dial of the machines: a toothed ring of bronze that lies on something. The top is at `at`.
func dial(at: Vector3, radius: float, teeth := 12, thick := 0.1) -> void:
	ring(BRONZE, at, radius * 0.72, radius, -thick, 0.0, 0.0, TAU, teeth, 0.0, 0.015, DOWN)
	for i in teeth:
		var a := TAU * (i + 0.5) / teeth
		box(BRONZE, at + Vector3(cos(a), 0, sin(a)) * radius * 1.03 + Vector3.DOWN * thick * 0.5, Vector3(radius * 0.16, thick * 0.8, radius * 0.16), 0.012, -a, DOWN)
	ring(DARK, at, radius * 0.2, radius * 0.71, -thick, -thick * 0.3, 0.0, TAU, 6, 0.008, 0.015, DOWN, PANEL)


# --- What time left ---------------------------------------------------------

## Loose stones that fell from somewhere above. The larger ones can be walked into.
func rubble(at: Vector3, count: int, spread: float, size := 0.55) -> void:
	for i in count:
		var s := random(0.4, 1.0) * size
		var turn := Basis.from_euler(Vector3(random(-0.4, 0.4), random(0.0, TAU), random(-0.4, 0.4)))
		var to := at + Vector3(random(-spread, spread), s * 0.22, random(-spread, spread))
		tilted(STONE if i % 3 != 2 else DARK, Transform3D(turn, to), Vector3(s * 1.4, s * 0.85, s), 0.05, 0, PANEL if i % 4 == 1 and s > 0.4 else PLAIN, 0.12)


## Leaves that hang over an edge from `from` to `to`, down to `down` metres. `out` is where the wall looks.
func ivy(from: Vector3, to: Vector3, down: float, out: Vector3, thick := 1.0) -> void:
	var was := fine
	fine = split
	var long := from.distance_to(to)
	for i in maxi(int(long * 6.5 * thick), 3):
		var t := random(0.0, 1.0)
		var at := from.lerp(to, t) + out * random(0.0, 0.05)
		var deep := down * random(0.25, 1.0) * (1.0 - 0.6 * absf(t - 0.5))
		for k in maxi(int(deep / 0.13), 2):
			var size := random(0.15, 0.24) * (1.0 - 0.35 * k * 0.13 / maxf(deep, 0.1))
			var side := out.cross(Vector3.UP) * (1.0 if k % 2 == 0 else -1.0)
			leaf(at + side * 0.03 + out * 0.03, (Vector3.DOWN * 0.7 + side * random(0.3, 0.9) + out * random(0.25, 0.6)).normalized(), (side.cross(out) + out * random(-0.3, 0.3)).normalized(), size)
			at += Vector3.DOWN * 0.13 + side * random(-0.03, 0.03)
	fine = was


## A cushion of leaves on something flat.
func tuft(at: Vector3, radius: float, count := 26) -> void:
	var was := fine
	fine = split
	for i in count:
		var angle := random(0.0, TAU)
		var out := Vector3(cos(angle), 0, sin(angle))
		leaf(at + out * radius * sqrt(random(0.0, 1.0)), (out + Vector3.UP * random(0.3, 1.4)).normalized(), out.cross(Vector3.UP), random(0.16, 0.30))
	fine = was


## A root that creeps along some points.
func root(points: PackedVector3Array, thick: float) -> void:
	var curve := Curve3D.new()
	for i in points.size():
		var way := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]) * 0.22
		curve.add_point(points[i], -way, way)
	var long := curve.get_baked_length()
	var count := maxi(int(long / 0.55), 3)
	var along := PackedVector3Array()
	var radii := PackedFloat32Array()
	for i in count + 1:
		var t := float(i) / count
		along.append(curve.sample_baked(long * t) + Vector3(random(-0.05, 0.05), random(-0.03, 0.05), random(-0.05, 0.05)))
		radii.append(thick * lerpf(1.0, 0.22, t) * random(0.88, 1.12))
	pipe(BARK, along, radii, 7)


## A chain or a rope between two points that hangs through by `sag` metres.
func chain(from: Vector3, to: Vector3, sag := 0.0, thick := 0.05) -> void:
	var points := PackedVector3Array()
	var radii := PackedFloat32Array()
	var count := 8 if sag > 0.0 else 1
	for i in count + 1:
		var t := float(i) / count
		points.append(from.lerp(to, t) + Vector3.DOWN * sag * 4.0 * t * (1.0 - t))
		radii.append(thick)
	pipe(IRON, points, radii, 5)
