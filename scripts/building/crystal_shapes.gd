extends RefCounted
## The crystal versions of the building parts: cut crystal between frames of pale stone, with a little bronze. They have the
## size, the joints and the solids of the stone parts. Many are made by the functions of part_shapes.gd with other looks
## (`instead`) and with cut crystal in place of masonry (`cut`); what needs a form of its own is here.
##
## The looks are "moon", "gem", "gem_deep" and "tile_crystal" of materials.gd: all in the one material of the buildings, so
## a crystal part is one draw call like the others. Their glow at night comes from shaders/building/part_build.gdshader.

const Shapes = preload("res://scripts/building/part_shapes.gd")
const Builder = preload("res://scripts/building/part_builder.gd")

const INSTEAD := { "trim": "moon", "ashlar": "gem", "paving": "gem_deep", "mortar": "gem_deep", "tile_stone": "tile_crystal", "beam": "moon", "plank": "gem_deep", "pale": "bronze" }
const HALF := Shapes.HALF
const WALL := Shapes.WALL
const LOW := 0.22 ## where the crystal of a wall begins and ends
const HIGH := WALL - 0.20


static func build(b: Builder, shape: String) -> void:
	b.instead = INSTEAD
	b.cut = true
	match shape:
		"wall": _wall(b)
		"window": _window(b)
		"doorway": _doorway(b)
		"door": _door(b)
		"half_wall": _half_wall(b)
		"railing": _railing(b)
		"post": _post(b, WALL)
		"short_post": _post(b, 1.08)
		"bridge": _bridge(b)
		"leg":
			b.instead = { "ashlar": "moon" }
			Shapes._build(b, shape, "stone")
		_: Shapes._build(b, shape, "stone")


# --- Cut crystal ------------------------------------------------------------

## Fills an area where the stone version has masonry; the parameters are those of _masonry() in part_shapes.gd.
static func fill(b: Builder, look: String, area: Rect2, depth: float, at: Transform3D, edges: String, caps: String, slope: Array) -> void:
	if look == "paving":
		inlay(b, area, depth, at, caps, edges)
	else:
		shards(b, look, area, depth, at, edges, caps, slope)


## Tall leaning crystals side by side, each cut once across. They differ in depth and tone, so the light breaks between them.
static func shards(b: Builder, look: String, area: Rect2, depth: float, at := Transform3D.IDENTITY, edges := "nfnf", caps := "rr", slope := [], wide := 0.52) -> void:
	var back := (depth * 0.5 - 0.085) if caps[0] != "n" else 0.0
	var front := (depth * 0.5 - 0.085) if caps[1] != "n" else 0.0
	Shapes._backing(b, "gem_deep", area, at.translated_local(Vector3(0, 0, (front - back) * 0.5)), maxf(front + back, 0.02), slope, caps.replace("r", "f"), 0.25)
	var count := maxi(roundi(area.size.x / wide), 1)
	var flat := area.size.y < 0.5
	var step := area.size.x / count
	var low := [area.position.x]
	var high := [area.position.x]
	for i in range(1, count):
		var x := area.position.x + step * (i + b.random(-0.16, 0.16))
		var lean := step * (0.30 if i % 2 == 0 else -0.30) * b.random(0.5, 1.0) * (0.5 if flat else 1.0)
		low.append(x - lean)
		high.append(x + lean)
	low.append(area.end.x)
	high.append(area.end.x)
	for i in count:
		var whole := PackedVector2Array([Vector2(low[i], area.position.y), Vector2(low[i + 1], area.position.y), Vector2(high[i + 1], area.end.y), Vector2(high[i], area.end.y)])
		var letters := edges[0] + (edges[1] if i == count - 1 else "s") + edges[2] + (edges[3] if i == 0 else "s")
		var parts := [[whole, letters]]
		if not flat:
			var share := b.random(0.30, 0.46) if i % 2 == 0 else b.random(0.56, 0.72)
			var on := Vector2(lerpf(low[i], low[i + 1], 0.5), area.position.y + area.size.y * share)
			var way := Vector2.UP.rotated((0.55 if i % 2 == 0 else -0.55) * b.random(0.7, 1.2)) # keeps the lower one
			parts = [Builder.sliced(whole, letters, on, way, "s"), Builder.sliced(whole, letters, on, -way, "s")]
		for part: Array in parts:
			if not slope.is_empty() and not part[0].is_empty():
				part = Builder.sliced(part[0], part[1], slope[0], slope[1])
			if not part[0].is_empty():
				b.extrude(look, part[0], depth + b.random(-0.05, 0.012), at, part[1], caps, 0.075)


## A polished floor: a large diamond of crystal in pale stone, edged with bronze. The diamonds of neighbours meet.
static func inlay(b: Builder, area: Rect2, depth: float, at: Transform3D, caps: String, edges: String) -> void:
	var rows := maxi(roundi(area.size.y / area.size.x), 1)
	Shapes._backing(b, "gem_deep", area.grow(-0.01), at, depth - 0.03, [], caps.replace("r", "f"), 0.45)
	for row in rows:
		var half := Vector2(area.size.x, area.size.y / rows) * 0.5
		var middle := Vector2(area.get_center().x, area.position.y + half.y * (row * 2 + 1))
		var tips := [Vector2(0, -half.y), Vector2(half.x, 0), Vector2(0, half.y), Vector2(-half.x, 0)]
		var corners := [Vector2(half.x, -half.y), Vector2(half.x, half.y), Vector2(-half.x, half.y), Vector2(-half.x, -half.y)]
		var letters := [edges[0] + edges[1], edges[1] + edges[2], edges[2] + edges[3], edges[3] + edges[0]]
		for i in 4:
			var a: Vector2 = tips[i]
			var c: Vector2 = tips[(i + 1) % 4]
			var out := (a + c).normalized()
			b.extrude("moon", PackedVector2Array([middle + a + (corners[i] - a) * 0.0, middle + corners[i], middle + c]), depth, at, letters[i] + "s", caps, 0.02)
			var strip := out * 0.055
			b.extrude("bronze", PackedVector2Array([middle + c - strip, middle + a - strip, middle + a, middle + c]), depth + 0.006, at, "nnnn", caps.replace("r", "f"), 0.0)
			b.extrude("gem_deep", PackedVector2Array([middle, middle + a * 0.965, middle + c * 0.965]), depth - 0.004, at, "sss", caps, 0.035)


static func _strip(b: Builder, y: float, depth := 0.265, x0 := -HALF, x1 := HALF) -> void:
	b.piece("bronze", Vector3((x0 + x1) * 0.5, y, 0), Vector3(x1 - x0, 0.045, depth), "ffrrrr", 0.012)


# --- Walls ------------------------------------------------------------------

static func _wall(b: Builder) -> void:
	Shapes._wall(b, "stone")
	_strip(b, LOW + 0.012)
	_strip(b, HIGH - 0.012)


## A tall window with six corners, set in crystal and framed with bronze.
static func _window(b: Builder) -> void:
	const X := 0.66
	const FOOT := 0.46
	const HEAD := 2.18
	const RISE := 0.40
	Shapes._sill(b, "stone")
	Shapes._plate(b, "stone")
	for side: float in [-1.0, 1.0]:
		shards(b, "gem", Rect2(X if side > 0.0 else -HALF, LOW, HALF - X, HIGH - LOW), 0.23, Transform3D.IDENTITY, "sfsf", "rr", [], 0.42)
		for part: Array in [[Vector2(0, LOW), Vector2(X, LOW), Vector2(X, FOOT + RISE), Vector2(0, FOOT)], [Vector2(0, HEAD), Vector2(X, HEAD - RISE), Vector2(X, HIGH), Vector2(0, HIGH)]]:
			var points := PackedVector2Array()
			for p: Vector2 in part:
				points.append(Vector2(p.x * side, p.y))
			if side < 0.0:
				points.reverse()
			b.extrude("gem", points, 0.215 + b.random(-0.02, 0.02), Transform3D.IDENTITY, "ssss", "rr", 0.06)
	var ring := [Vector2(0, FOOT), Vector2(X, FOOT + RISE), Vector2(X, HEAD - RISE), Vector2(0, HEAD), Vector2(-X, HEAD - RISE), Vector2(-X, FOOT + RISE)]
	for i in 6:
		var from: Vector2 = ring[i]
		var to: Vector2 = ring[(i + 1) % 6]
		Shapes._strut(b, "moon", Vector3(from.x, from.y, 0), Vector3(to.x, to.y, 0), 0.13, 0.29, "nnrrrr", Vector3(0, 1, 0) if absf(from.x - to.x) > 0.1 else Vector3.RIGHT, 0.03)
		var inner := 0.90
		Shapes._strut(b, "bronze", Vector3(from.x * inner, lerpf(1.32, from.y, 0.945), 0), Vector3(to.x * inner, lerpf(1.32, to.y, 0.945), 0), 0.055, 0.315, "nnrrrr", Vector3(0, 1, 0) if absf(from.x - to.x) > 0.1 else Vector3.RIGHT, 0.012)
	var knots := [Vector2(0, FOOT), Vector2(X, FOOT + RISE), Vector2(X, HEAD - RISE), Vector2(0, HEAD), Vector2(-X, HEAD - RISE), Vector2(-X, FOOT + RISE)]
	for knot: Vector2 in knots: # covers the joints of the frame
		b.piece("bronze", Vector3(knot.x, knot.y, 0), Vector3(0.15, 0.15, 0.335), "rrrrrr", 0.02, Basis(Vector3.BACK, PI * 0.25))
	# Thin bars: a diamond in the middle, held by the frame.
	var bars := [Vector2(0, 1.86), Vector2(0.40, 1.32), Vector2(0, 0.78), Vector2(-0.40, 1.32)]
	for i in 4:
		var from: Vector2 = bars[i]
		var to: Vector2 = bars[(i + 1) % 4]
		Shapes._strut(b, "bronze", Vector3(from.x, from.y, 0), Vector3(to.x, to.y, 0), 0.032, 0.07, "nnrrrr", Vector3.UP, 0.008)
	for part: Array in [[Vector2(0, HEAD - 0.08), Vector2(0, 1.86)], [Vector2(0, 0.78), Vector2(0, FOOT + 0.08)], [Vector2(0.40, 1.32), Vector2(X - 0.05, 1.32)], [Vector2(-X + 0.05, 1.32), Vector2(-0.40, 1.32)]]:
		Shapes._strut(b, "bronze", Vector3(part[0].x, part[0].y, 0), Vector3(part[1].x, part[1].y, 0), 0.032, 0.07, "nnrrrr", Vector3.UP if absf(part[0].x - part[1].x) > 0.1 else Vector3.RIGHT, 0.008)
	b.pane("glass", PackedVector2Array(ring), 0.0)
	b.solid(Vector3(0, WALL * 0.5, 0), Vector3(3.0, WALL, 0.2))


static func _doorway(b: Builder) -> void:
	var x := Shapes.DOOR.x * 0.5
	var top := Shapes.DOOR.y
	Shapes._plate(b, "stone")
	Shapes._sill(b, "stone", x + 0.10)
	for side: float in [-1.0, 1.0]:
		var from := x + 0.12
		shards(b, "gem", Rect2(from if side > 0.0 else -HALF, LOW, HALF - from, HIGH - LOW), 0.23, Transform3D.IDENTITY, "sfsf", "rr", [], 0.42)
		_strip(b, LOW + 0.012, 0.265, from if side > 0.0 else -HALF, HALF if side > 0.0 else -from)
		b.piece("moon", Vector3(side * (x + 0.085), 0.12, 0), Vector3(0.22, 0.28, 0.36), "rrnrrr", 0.03)
		b.piece("gem", Vector3(side * (x + 0.085), (0.26 + top) * 0.5 - 0.02, 0), Vector3(0.16, top - 0.26, 0.29), "rrnnrr", 0.05)
		b.piece("bronze", Vector3(side * (x + 0.085), 0.275, 0), Vector3(0.20, 0.05, 0.33), "rrrrrr", 0.014)
		b.piece("bronze", Vector3(side * (x + 0.085), top - 0.05, 0), Vector3(0.20, 0.05, 0.33), "rrrrrr", 0.014)
		# The two halves of the lintel rise to the middle.
		var points := [Vector2(side * (x + 0.20), top - 0.02), Vector2(0, top), Vector2(0, WALL - 0.03), Vector2(side * (x + 0.20), WALL - 0.17)]
		if side > 0.0:
			points.reverse()
		b.extrude("moon", PackedVector2Array(points), 0.34, Transform3D.IDENTITY, "rsrr" if side < 0.0 else "rsrr", "rr", 0.032)
	b.piece("bronze", Vector3(0, top + 0.17, 0), Vector3(0.27, 0.27, 0.375), "rrrrrr", 0.02, Basis(Vector3.BACK, PI * 0.25))
	b.piece("gem", Vector3(0, top + 0.17, 0), Vector3(0.18, 0.18, 0.43), "rrrrrr", 0.07, Basis(Vector3.BACK, PI * 0.25))
	var side_width := HALF - x
	for side: float in [-1.0, 1.0]:
		b.solid(Vector3(side * (HALF - side_width * 0.5), WALL * 0.5, 0), Vector3(side_width, WALL, 0.2))
	b.solid(Vector3(0, (top + WALL) * 0.5, 0), Vector3(x * 2.0, WALL - top, 0.2))


## Crystal in a frame of bronze, with its hinge at the origin.
static func _door(b: Builder) -> void:
	var width := Shapes.DOOR.x - 0.02
	var height := Shapes.DOOR.y - 0.03
	var middle := height * 0.5 + 0.015
	for side: float in [0.045, width - 0.045]:
		b.piece("bronze", Vector3(side, middle, 0), Vector3(0.09, height, 0.085), "rrffrr", 0.018)
	for y: float in [0.075, height - 0.045]:
		b.piece("bronze", Vector3(width * 0.5, y, 0), Vector3(width - 0.17, 0.12 if y < 1.0 else 0.09, 0.08), "nnrrrr", 0.016)
	var field := Rect2(0.085, 0.13, width - 0.17, height - 0.215)
	var a := Vector2(field.position.x, 0.78)
	var c := Vector2(field.end.x, 1.36)
	for part: Array in [[field.position, Vector2(field.end.x, field.position.y), c, a], [a, c, field.end, Vector2(field.position.x, field.end.y)]]:
		b.extrude("gem", PackedVector2Array(part), 0.055, Transform3D.IDENTITY, "ssss", "rr", 0.022)
	b.piece("gem_deep", Vector3(width * 0.5, middle, 0), Vector3(width - 0.17, height - 0.2, 0.02), "nnnnff", 0.0)
	Shapes._strut(b, "bronze", Vector3(a.x, a.y, 0), Vector3(c.x, c.y, 0), 0.05, 0.078, "nnrrrr", Vector3.UP, 0.014)
	b.piece("bronze", Vector3(width - 0.115, 1.03, 0), Vector3(0.10, 0.30, 0.11), "rrrrrr", 0.016)
	for side: float in [-1.0, 1.0]:
		b.piece("moon", Vector3(width - 0.115, 1.03, side * 0.095), Vector3(0.045, 0.22, 0.045), "rrrrrr", 0.016)
	b.solid(Vector3(width * 0.5, Shapes.DOOR.y * 0.5, 0), Vector3(width, Shapes.DOOR.y - 0.03, 0.09))


static func _half_wall(b: Builder) -> void:
	Shapes._half_wall(b, "stone")
	_strip(b, LOW + 0.012)


## A rail of pale stone on standing crystals, with thin bronze bars between them.
static func _railing(b: Builder) -> void:
	Shapes._course(b, 0.0, 3.0, 0.90, 1.04, 0.25, "ff", "rr")
	Shapes._course(b, 0.0, 3.0, -0.01, 0.15, 0.24, "ff", "nr")
	for i in 6:
		var x := -1.25 + 0.5 * i
		b.extrude("gem", PackedVector2Array([Vector2(x, 0.17), Vector2(x + 0.115, 0.44), Vector2(x + 0.075, 0.72), Vector2(x, 0.88), Vector2(x - 0.075, 0.72), Vector2(x - 0.115, 0.44)]), 0.13,
				Transform3D.IDENTITY, "rrrrrr", "rr", 0.045)
		if i < 5:
			b.piece("bronze", Vector3(x + 0.25, 0.525, 0), Vector3(0.035, 0.77, 0.035), "rrnnrr", 0.01)
			b.piece("bronze", Vector3(x + 0.25, 0.52, 0), Vector3(0.09, 0.09, 0.06), "rrrrrr", 0.016, Basis(Vector3.BACK, PI * 0.25))
	b.solid(Vector3(0, 0.52, 0), Vector3(3.0, 1.04, 0.12))


## A column of crystal between a foot and a head of pale stone.
static func _post(b: Builder, height: float) -> void:
	var tall := height > 2.0
	var foot := 0.30 if tall else 0.20
	var head := 0.22 if tall else 0.16
	b.piece("moon", Vector3(0, foot * 0.5 - 0.02, 0), Vector3(0.47, foot + 0.04, 0.47), "rrnrrr", 0.04)
	b.piece("bronze", Vector3(0, foot + 0.02, 0), Vector3(0.41, 0.05, 0.41), "rrrrrr", 0.014)
	b.piece("gem", Vector3(0, (foot + height - head) * 0.5, 0), Vector3(0.375, height - head - foot, 0.375), "rrnnrr", 0.065)
	b.piece("bronze", Vector3(0, height - head - 0.02, 0), Vector3(0.41, 0.05, 0.41), "rrrrrr", 0.014)
	b.piece("moon", Vector3(0, height - head * 0.5, 0), Vector3(0.49, head, 0.49), "rrrrrr", 0.045)
	b.solid(Vector3(0, height * 0.5, 0), Vector3(0.25, height, 0.25))


# --- Roofs ------------------------------------------------------------------

## Pointed sheets of crystal that lie over each other like scales; the parameters are those of _tiles() in part_shapes.gd.
static func scales(b: Builder, turn: Basis, hip: float) -> void:
	const ROWS := 5
	const WIDE := 0.75
	var plane := Shapes._slope(turn)
	var step := (Shapes.RISE + Shapes.EAVE) / ROWS
	for row in ROWS:
		var low := step * row - Shapes.EAVE
		var high := minf(low + step * 1.42, Shapes.RISE + 0.02)
		var tip := 0.05 if row == 0 else 0.17
		var shift := 0.0 if row % 2 == 0 else 0.5
		for i in range(-2, 6): # over a hip they reach out to the edge of the other slope
			var x := -HALF + WIDE * (i + shift)
			var tail := low + b.random(-0.012, 0.012) * float(row > 0)
			var outline := PackedVector2Array([Vector2(x, tail + tip), Vector2(x + WIDE * 0.5, tail), Vector2(x + WIDE, tail + tip), Vector2(x + WIDE, high), Vector2(x, high)])
			var part := [outline, "rrsns"]
			if hip >= 0.0:
				part = Builder.sliced(part[0], part[1], Vector2(-HALF, 0), Vector2.RIGHT, "f")
			if hip <= 0.0 and not part[0].is_empty():
				part = Builder.sliced(part[0], part[1], Vector2(HALF, 0), Vector2.LEFT, "f")
			if hip != 0.0 and not part[0].is_empty():
				part = Builder.sliced(part[0], part[1], Vector2(hip * HALF, 0), Vector2(-hip, -cos(Shapes.PITCH)).normalized())
			if part[0].is_empty():
				continue
			var lie := Transform3D(Basis(Vector3.RIGHT, -0.066), Vector3(0, high, 0.0)) * Transform3D(Basis.IDENTITY, Vector3(0, -high, 0.045 + b.random(0.0, 0.010)))
			b.extrude("tile_crystal", part[0], 0.06, plane * lie, part[1], "nr", 0.024, Vector3.RIGHT)


# --- Sky --------------------------------------------------------------------

static func _bridge(b: Builder) -> void:
	Shapes._bridge(b, "stone")
	for side: float in [-1.0, 1.0]: # a crystal on each post
		for z: float in [-0.75, 0.75]:
			b.piece("gem", Vector3(side * 1.38, 1.07, z), Vector3(0.15, 0.26, 0.15), "rrnrrr", 0.06)
