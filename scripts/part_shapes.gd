extends RefCounted
## The 3D models of the building parts, made in code and shared by all parts of a kind.
##
## get_shape("wall", "wood") -> { mesh, outline, shapes: [[Shape3D, Transform3D]], solids }
## Floors have their top at y = 0. Walls run along x, centred on z = 0, front towards +z.
## Stairs and roofs rise towards -z.
##
## A new part needs a function here (see _build) and an entry in data/parts.json.

const Builder = preload("res://scripts/part_builder.gd")
const Grid = preload("res://scripts/building_grid.gd")

const HALF := Grid.TILE * 0.5
const WALL := Grid.STOREY - 0.02
const ROOF_RISE := 1.5
const ROOF_BASE := 0.10
const DOOR := Vector2(1.2, 2.1)

static var _cache := {}


static func get_shape(shape: String, style: String) -> Dictionary:
	var key := shape + "/" + style
	if not _cache.has(key):
		var b := Builder.new(hash(key))
		_build(b, shape, style)
		_cache[key] = { "mesh": b.mesh(), "outline": b.outline_mesh(), "shapes": _collision(b), "solids": b.solids }
	return _cache[key]


static func _build(b: Builder, shape: String, style: String) -> void:
	match shape:
		"foundation": _foundation(b, style)
		"leg": _leg(b, style)
		"floor": _floor(b, style)
		"wall": _wall(b, style)
		"window": _window(b, style)
		"doorway": _doorway(b, style)
		"door": _door(b, style)
		"half_wall": _half_wall(b, style)
		"railing": _railing(b, style)
		"post": _post(b, style, WALL)
		"short_post": _post(b, style, 1.08)
		"stairs": _stairs(b, style)
		"ramp": _ramp(b, style)
		"roof": _roof(b, style)
		"roof_corner": _roof_corner(b, style)
		"ridge": _ridge(b, style)
		"gable_left": _gable(b, style, 0.0, ROOF_RISE)
		"gable_right": _gable(b, style, ROOF_RISE, 0.0)
		"gable_full": _gable(b, style, ROOF_RISE, ROOF_RISE)
		"bridge": _bridge(b, style)
		"anchor_tower": _anchor_tower(b)
		"lamp": _lamp(b)
		"campfire": _campfire(b)
		"crate": _crate(b)
		"workbench": _workbench(b)
		_: push_error("Building: there is no shape called " + shape)


static func _collision(b: Builder) -> Array:
	var result := []
	for solid in b.solids:
		if solid.has("corners"):
			var hull := ConvexPolygonShape3D.new()
			hull.points = PackedVector3Array(solid["corners"])
			result.append([hull, Transform3D.IDENTITY])
		else:
			var box := BoxShape3D.new()
			box.size = solid["size"]
			result.append([box, Transform3D(solid["basis"], solid["centre"])])
	return result


# --- Surfaces shared by several parts ---------------------------------------

## Fills an upright rectangle with boards or stones. Its middle is at z = 0.
static func _fill(b: Builder, style: String, x0: float, x1: float, y0: float, y1: float) -> void:
	var width := x1 - x0
	var height := y1 - y0
	if style == "wood":
		var count := maxi(roundi(width / 0.3), 1)
		var w := width / count
		b.box("wood", Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, 0), Vector3(width, height, 0.04), 0.0, Basis.IDENTITY, 1.0)
		for i in count:
			b.box("wood", Vector3(x0 + w * (i + 0.5), (y0 + y1) * 0.5, b.random(-0.006, 0.006)), Vector3(w - 0.008, height, 0.10), 0.016)
		return
	b.box("stone", Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, 0), Vector3(width, height, 0.17), 0.0, Basis.IDENTITY, 0.75)
	var rows := maxi(roundi(height / 0.36), 1)
	var h := height / rows
	for row in rows:
		var x := x0
		var first := true
		while x < x1 - 0.01:
			var length := b.random(0.42, 0.78)
			if first and row % 2 == 1:
				length *= 0.55
			first = false
			if x1 - x - length < 0.24:
				length = x1 - x
			b.box("stone", Vector3(x + length * 0.5, y0 + h * (row + 0.5), b.random(-0.012, 0.012)), Vector3(length - 0.012, h - 0.012, 0.23), 0.026)
			x += length


static func _beam(b: Builder, style: String, centre: Vector3, size: Vector3) -> void:
	b.box("wood_beam" if style == "wood" else "stone_trim", centre, size, 0.022)


## Boards or slabs lying flat with their top at y = 0.
static func _deck(b: Builder, style: String, x: float, z: float, thickness: float) -> void:
	b.box("wood" if style == "wood" else "stone", Vector3(0, -thickness * 0.55, 0), Vector3(x * 2.0 - 0.04, thickness * 0.7, z * 2.0 - 0.04), 0.0, Basis.IDENTITY, 1.0 if style == "wood" else 0.75)
	if style == "wood":
		var count := roundi(z * 2.0 / 0.3)
		var w := z * 2.0 / count
		for i in count:
			b.box("wood", Vector3(0, -thickness * 0.5 - b.random(0.0, 0.004), -z + w * (i + 0.5)), Vector3(x * 2.0, thickness, w - 0.01), 0.012)
		return
	var rows := roundi(z * 2.0 / 0.75)
	var d := z * 2.0 / rows
	for row in rows:
		var at := -x
		var length := 0.5 if row % 2 == 1 else 1.0
		while at < x - 0.01:
			length = minf(length, x - at)
			b.box("stone", Vector3(at + length * 0.5, -thickness * 0.5 - b.random(0.0, 0.005), -z + d * (row + 0.5)), Vector3(length - 0.014, thickness, d - 0.014), 0.02)
			at += length
			length = 1.0


# --- Base -------------------------------------------------------------------

static func _foundation(b: Builder, style: String) -> void:
	if style == "wood":
		_deck(b, style, HALF, HALF, 0.08)
		for side: float in [-1.0, 1.0]:
			_beam(b, style, Vector3(0, -0.21, side * (HALF - 0.11)), Vector3(3.0, 0.24, 0.20))
			_beam(b, style, Vector3(side * (HALF - 0.11), -0.21, 0), Vector3(0.198, 0.236, 2.6))
	else:
		_deck(b, style, HALF, HALF, 0.12)
		var skirt := Builder.new(5)
		for side in 4: # two courses of blocks all round
			var turn := Basis(Vector3.UP, side * PI * 0.5)
			for row in 2:
				var x := -HALF
				while x < HALF - 0.01:
					var length := minf(b.random(0.5, 0.95), HALF - x)
					if HALF - x - length < 0.3:
						length = HALF - x
					b.box("stone_trim", turn * Vector3(x + length * 0.5, -0.12 - 0.4 * (row + 0.5), HALF - 0.16 + b.random(-0.012, 0.004)), Vector3(length - 0.014, 0.388, 0.30), 0.03, turn)
					x += length
	b.solid(Vector3(0, -0.17, 0), Vector3(3.0, 0.34, 3.0))


## Runs far enough down that its foot is in the ground.
static func _leg(b: Builder, style: String) -> void:
	if style == "wood":
		b.box("wood_beam", Vector3(0, -1.75, 0), Vector3(0.24, 3.0, 0.24), 0.03)
	else:
		for i in 6:
			b.box("stone_trim", Vector3(0, -1.0 - 0.4 * (i + 0.5), 0), Vector3(0.52, 0.39, 0.52), 0.04)
	b.solid(Vector3(0, -1.75, 0), Vector3(0.24, 3.0, 0.24))


static func _floor(b: Builder, style: String) -> void:
	_deck(b, style, HALF, HALF, 0.08 if style == "wood" else 0.16)
	if style == "wood":
		for x: float in [-1.0, 0.0, 1.0]:
			_beam(b, style, Vector3(x, -0.13, 0), Vector3(0.13, 0.12, 2.98))
	b.solid(Vector3(0, -0.09, 0), Vector3(3.0, 0.18, 3.0))


# --- Walls ------------------------------------------------------------------

static func _wall(b: Builder, style: String) -> void:
	if style == "wood":
		_fill(b, style, -HALF, HALF, 0.12, WALL - 0.12)
		_beam(b, style, Vector3(0, 0.08, 0), Vector3(3.0, 0.16, 0.18))
		_beam(b, style, Vector3(0, WALL - 0.08, 0), Vector3(3.0, 0.16, 0.18))
		_beam(b, style, Vector3(0, WALL * 0.5, 0), Vector3(3.0, 0.14, 0.15))
	else:
		_fill(b, style, -HALF, HALF, 0.0, WALL)
	b.solid(Vector3(0, WALL * 0.5, 0), Vector3(3.0, WALL, 0.2))


static func _window(b: Builder, style: String) -> void:
	const X := 0.72
	const LOW := 0.92
	const TOP := 2.0
	_fill(b, style, -HALF, -X, 0.0, WALL)
	_fill(b, style, X, HALF, 0.0, WALL)
	_fill(b, style, -X, X, 0.0, LOW)
	_fill(b, style, -X, X, TOP, WALL)
	if style == "wood":
		_beam(b, style, Vector3(0, 0.08, 0), Vector3(3.0, 0.16, 0.18))
		_beam(b, style, Vector3(0, WALL - 0.08, 0), Vector3(3.0, 0.16, 0.18))
	for side: float in [-1.0, 1.0]:
		_beam(b, style, Vector3(side * X, (LOW + TOP) * 0.5, 0), Vector3(0.12, TOP - LOW + 0.1, 0.26))
	_beam(b, style, Vector3(0, TOP, 0), Vector3(X * 2.0 + 0.2, 0.12, 0.27))
	_beam(b, style, Vector3(0, LOW, 0.02), Vector3(X * 2.0 + 0.32, 0.11, 0.36))
	b.box("wood_beam", Vector3(0, (LOW + TOP) * 0.5, 0), Vector3(0.05, TOP - LOW, 0.07), 0.01)
	b.box("wood_beam", Vector3(0, (LOW + TOP) * 0.5, 0), Vector3(X * 2.0, 0.05, 0.065), 0.01)
	b.box("glass", Vector3(0, (LOW + TOP) * 0.5, 0), Vector3(X * 2.0 - 0.02, TOP - LOW - 0.02, 0.024), 0.0)
	b.solid(Vector3(0, WALL * 0.5, 0), Vector3(3.0, WALL, 0.2))


static func _doorway(b: Builder, style: String) -> void:
	var x := DOOR.x * 0.5 + 0.06
	_fill(b, style, -HALF, -x, 0.0, WALL)
	_fill(b, style, x, HALF, 0.0, WALL)
	_fill(b, style, -x, x, DOOR.y + 0.08, WALL)
	if style == "wood":
		_beam(b, style, Vector3(0, WALL - 0.08, 0), Vector3(3.0, 0.16, 0.18))
	for side: float in [-1.0, 1.0]:
		_beam(b, style, Vector3(side * x, (DOOR.y + 0.1) * 0.5, 0), Vector3(0.13, DOOR.y + 0.1, 0.28))
	_beam(b, style, Vector3(0, DOOR.y + 0.09, 0), Vector3(x * 2.0 + 0.32, 0.17, 0.29))
	var side_width := HALF - DOOR.x * 0.5
	for side: float in [-1.0, 1.0]:
		b.solid(Vector3(side * (HALF - side_width * 0.5), WALL * 0.5, 0), Vector3(side_width, WALL, 0.2))
	b.solid(Vector3(0, (DOOR.y + WALL) * 0.5, 0), Vector3(DOOR.x, WALL - DOOR.y, 0.2))


## The leaf, with its hinge at the origin.
static func _door(b: Builder, _style: String) -> void:
	var width := DOOR.x - 0.02
	var height := DOOR.y - 0.03
	for i in 4:
		var w := width / 4.0
		b.box("wood", Vector3(w * (i + 0.5), height * 0.5 + 0.015, 0), Vector3(w - 0.006, height, 0.06), 0.012)
	for y: float in [0.35, height - 0.3]:
		b.box("wood_beam", Vector3(width * 0.5, y, 0), Vector3(width - 0.06, 0.15, 0.10), 0.014)
		b.box("metal", Vector3(0.20, y, 0), Vector3(0.40, 0.055, 0.125), 0.008)
	b.box("wood_beam", Vector3(width * 0.5, height * 0.5, 0), Vector3(1.62, 0.12, 0.085), 0.014, Basis(Vector3.BACK, 0.93))
	for side: float in [-1.0, 1.0]:
		b.tube("metal", Vector3(width - 0.11, 0.98, side * 0.03), Vector3(width - 0.11, 0.98, side * 0.09), 0.018)
		b.box("metal", Vector3(width - 0.11, 1.0, side * 0.10), Vector3(0.035, 0.22, 0.035), 0.012)
	b.solid(Vector3(width * 0.5, DOOR.y * 0.5, 0), Vector3(width, DOOR.y - 0.03, 0.09))


static func _half_wall(b: Builder, style: String) -> void:
	_fill(b, style, -HALF, HALF, 0.0, 0.95)
	_beam(b, style, Vector3(0, 1.0, 0), Vector3(3.0, 0.12, 0.28))
	if style == "wood":
		_beam(b, style, Vector3(0, 0.08, 0), Vector3(3.0, 0.16, 0.18))
	b.solid(Vector3(0, 0.53, 0), Vector3(3.0, 1.06, 0.2))


static func _railing(b: Builder, style: String) -> void:
	_beam(b, style, Vector3(0, 0.98, 0), Vector3(3.0, 0.10, 0.15))
	_beam(b, style, Vector3(0, 0.16, 0), Vector3(3.0, 0.09, 0.10))
	if style == "wood":
		for i in 9:
			b.box("wood", Vector3(-1.2 + 0.3 * i, 0.57, 0), Vector3(0.07, 0.76, 0.06), 0.012)
	else:
		for i in 7:
			var x := -1.2 + 0.4 * i
			b.tube("stone", Vector3(x, 0.2, 0), Vector3(x, 0.5, 0), 0.055, 0.085)
			b.tube("stone", Vector3(x, 0.5, 0), Vector3(x, 0.94, 0), 0.085, 0.05)
	b.solid(Vector3(0, 0.52, 0), Vector3(3.0, 1.04, 0.12))


static func _post(b: Builder, style: String, height: float) -> void:
	if style == "wood":
		b.box("wood_beam", Vector3(0, height * 0.5, 0), Vector3(0.25, height, 0.25), 0.03)
	else:
		var count := roundi(height / 0.36)
		for i in count:
			var size := 0.36 if i % 2 == 0 else 0.33
			b.box("stone_trim", Vector3(0, height / count * (i + 0.5), 0), Vector3(size, height / count - 0.01, size), 0.03)
	b.solid(Vector3(0, height * 0.5, 0), Vector3(0.25, height, 0.25))


# --- Ways up ----------------------------------------------------------------

static func _slope_solid(b: Builder, half_width: float) -> void:
	var h := Grid.STOREY
	b.solid_wedge([Vector3(-half_width, 0, HALF), Vector3(half_width, 0, HALF), Vector3(half_width, h - 0.4, -HALF), Vector3(-half_width, h - 0.4, -HALF),
			Vector3(-half_width, 0.03, HALF), Vector3(half_width, 0.03, HALF), Vector3(half_width, h, -HALF), Vector3(-half_width, h, -HALF)])


static func _stringers(b: Builder, material: String, x: float, width: float, lift: float) -> void:
	var h := Grid.STOREY
	for side: float in [-1.0, 1.0]:
		var a := side * x - width * 0.5
		var c := side * x + width * 0.5
		b.wedge(material, [Vector3(a, 0, HALF), Vector3(c, 0, HALF), Vector3(c, h - 0.42, -HALF + 0.02), Vector3(a, h - 0.42, -HALF + 0.02),
				Vector3(a, 0.16 + lift, HALF), Vector3(c, 0.16 + lift, HALF), Vector3(c, minf(h + lift, h - 0.01), -HALF + 0.02), Vector3(a, minf(h + lift, h - 0.01), -HALF + 0.02)])


static func _stairs(b: Builder, style: String) -> void:
	const COUNT := 10
	var rise := Grid.STOREY / COUNT
	var run := Grid.TILE / COUNT
	for i in COUNT:
		var y := rise * (i + 1)
		var z := HALF - run * (i + 0.5)
		if style == "wood":
			b.box("wood", Vector3(0, y - 0.035, z), Vector3(2.62, 0.07, run + 0.05), 0.014)
			b.box("wood", Vector3(0, y - rise * 0.5 - 0.03, z + run * 0.42), Vector3(2.5, rise - 0.05, 0.03), 0.0, Basis.IDENTITY, 0.35)
		else:
			for k in 3:
				var width := 2.76 / 3.0
				b.box("stone", Vector3((k - 1) * width, y - rise * 0.75, z), Vector3(width - 0.012, rise * 1.5, run + 0.03), 0.022)
	_stringers(b, "wood_beam" if style == "wood" else "stone_trim", 1.34, 0.12, -0.02)
	_slope_solid(b, 1.4)


static func _ramp(b: Builder, style: String) -> void:
	var angle := atan2(Grid.STOREY, Grid.TILE)
	var length := Vector2(Grid.STOREY, Grid.TILE).length()
	var turn := Basis(Vector3.RIGHT, angle)
	var count := 13 if style == "wood" else 6
	var w := length / count
	for i in count:
		var t := (i + 0.5) / count
		var at := Vector3(0, Grid.STOREY * t, HALF - Grid.TILE * t) - turn.y * 0.05
		if style == "wood":
			b.box("wood", at, Vector3(2.62, 0.08, w - 0.01), 0.012, turn)
			if i % 3 == 1:
				b.box("wood_beam", at + turn.y * 0.05, Vector3(2.3, 0.05, 0.06), 0.012, turn)
		else:
			for k in 2:
				b.box("stone", at + Vector3(k * 1.36 - 0.68, 0, 0) - turn.y * 0.03, Vector3(1.345, 0.15, w - 0.014), 0.02, turn)
	_stringers(b, "wood_beam" if style == "wood" else "stone_trim", 1.34, 0.12, 0.03)
	_slope_solid(b, 1.4)


# --- Roofs ------------------------------------------------------------------

## Overlapping shingles on the plane that rises towards `turn * -z`. `cut` shortens each row
## by its distance from the eave, for the diagonal of a corner.
static func _shingles(b: Builder, style: String, turn: Basis, cut: bool, mirror := 1.0) -> void:
	var angle := atan2(ROOF_RISE, Grid.TILE)
	var tilt := turn * Basis(Vector3.RIGHT, angle - 0.06)
	const ROWS := 8
	const OVERHANG := 0.28
	var step := (Grid.TILE + OVERHANG) / ROWS
	for row in ROWS:
		var s := step * (row + 0.5) - OVERHANG
		var length := Grid.TILE - (maxf(s, 0.0) if cut else 0.0)
		var x := -HALF
		if row % 2 == 1:
			x -= 0.18
		var end := -HALF + length
		while x < end - 0.05:
			var left := maxf(x, -HALF)
			var right := minf(x + 0.375, end)
			x += 0.375
			if right - left < 0.05:
				continue
			var y := ROOF_BASE + ROOF_RISE * s / Grid.TILE + 0.035 + b.random(0.0, 0.012)
			b.box("shingle_" + style, turn * Vector3((left + right) * 0.5 * mirror, y, HALF - s), Vector3(right - left - 0.012, 0.045, step * 1.32), 0.0, tilt)


static func _roof_sheet(b: Builder, corners: Array) -> void:
	var points := []
	for drop: float in [0.13, 0.0]:
		for p: Vector3 in corners:
			points.append(p + Vector3(0, ROOF_BASE - drop, 0))
	b.wedge("wood_beam", points, 0.25)
	b.solid_wedge(points)


static func _roof(b: Builder, style: String) -> void:
	_shingles(b, style, Basis.IDENTITY, false)
	_roof_sheet(b, [Vector3(-HALF, 0, HALF), Vector3(HALF, 0, HALF), Vector3(HALF, ROOF_RISE, -HALF), Vector3(-HALF, ROOF_RISE, -HALF)])
	var turn := Basis(Vector3.RIGHT, atan2(ROOF_RISE, Grid.TILE))
	_beam(b, style, Vector3(0, 0.05, HALF - 0.02), Vector3(3.0, 0.16, 0.2)) # closes the gap above the wall
	for x: float in [-1.0, 0.0, 1.0]: # rafters
		b.box("wood_beam", Vector3(x, ROOF_BASE + ROOF_RISE * 0.5 - 0.19, 0), Vector3(0.10, 0.12, 3.3), 0.014, turn)


## Outer corner: eaves at the front (+z) and the right (+x), highest at the back left.
static func _roof_corner(b: Builder, style: String) -> void:
	_shingles(b, style, Basis.IDENTITY, true)
	_shingles(b, style, Basis(Vector3.UP, PI * 0.5), true, -1.0)
	var top := Vector3(-HALF, ROOF_RISE, -HALF)
	var low := Vector3(HALF, 0, HALF)
	_roof_sheet(b, [Vector3(-HALF, 0, HALF), low, top, top])
	_roof_sheet(b, [low, Vector3(HALF, 0, -HALF), top, top])
	_beam(b, style, Vector3(0, 0.05, HALF - 0.02), Vector3(3.0, 0.16, 0.2))
	_beam(b, style, Vector3(HALF - 0.02, 0.05, 0), Vector3(0.2, 0.16, 3.0))
	var along := (top - low).normalized()
	var side := along.cross(Vector3.UP).normalized()
	b.box("wood_beam", (top + low) * 0.5 + Vector3(0.05, ROOF_BASE + 0.07, 0.05), Vector3(0.24, 0.11, (top - low).length() + 0.3), 0.03, Basis(side, side.cross(along) * -1.0, -along).orthonormalized())


## Cap over the line where two slopes meet, along x at the high side of a roof.
static func _ridge(b: Builder, style: String) -> void:
	for side: float in [-1.0, 1.0]:
		b.box("shingle_" + style, Vector3(0, ROOF_BASE + ROOF_RISE + 0.03, side * 0.13), Vector3(3.02, 0.05, 0.34), 0.014, Basis(Vector3.RIGHT, side * 0.46))
	b.box("wood_beam", Vector3(0, ROOF_BASE + ROOF_RISE + 0.075, 0), Vector3(3.04, 0.10, 0.12), 0.02)
	b.solid(Vector3(0, ROOF_BASE + ROOF_RISE, 0), Vector3(3.0, 0.1, 0.2))


## Closes the upright side of a roof. Heights are at x = -HALF and x = +HALF.
static func _gable(b: Builder, style: String, left: float, right: float) -> void:
	const COUNT := 10
	var w := Grid.TILE / COUNT
	var material := "wood" if style == "wood" else "stone"
	for i in COUNT:
		var x0 := -HALF + w * i + 0.004
		var x1 := -HALF + w * (i + 1) - 0.004
		var h0 := lerpf(left, right, float(i) / COUNT) + ROOF_BASE - 0.02
		var h1 := lerpf(left, right, float(i + 1) / COUNT) + ROOF_BASE - 0.02
		b.wedge(material, [Vector3(x0, -0.02, 0.05), Vector3(x1, -0.02, 0.05), Vector3(x1, -0.02, -0.05), Vector3(x0, -0.02, -0.05),
				Vector3(x0, h0, 0.05), Vector3(x1, h1, 0.05), Vector3(x1, h1, -0.05), Vector3(x0, h0, -0.05)])
	b.solid_wedge([Vector3(-HALF, 0, 0.08), Vector3(HALF, 0, 0.08), Vector3(HALF, 0, -0.08), Vector3(-HALF, 0, -0.08),
			Vector3(-HALF, left + 0.05, 0.08), Vector3(HALF, right + 0.05, 0.08), Vector3(HALF, right + 0.05, -0.08), Vector3(-HALF, left + 0.05, -0.08)])


# --- Sky --------------------------------------------------------------------

## Runs along z, with rails on both sides.
static func _bridge(b: Builder, style: String) -> void:
	if style == "wood":
		for i in 10:
			b.box("wood", Vector3(b.random(-0.02, 0.02), -0.045 - b.random(0.0, 0.008), -HALF + 0.3 * (i + 0.5)), Vector3(2.72, 0.09, 0.265), 0.016, Basis(Vector3.UP, b.random(-0.012, 0.012)))
	else:
		_deck(b, style, 1.36, HALF, 0.16)
	for side: float in [-1.0, 1.0]:
		b.box("wood_beam" if style == "wood" else "stone_trim", Vector3(side * 1.0, -0.19, 0), Vector3(0.18, 0.20, 3.0), 0.025)
		for z: float in [-0.75, 0.75]:
			_beam(b, style, Vector3(side * 1.38, 0.38, z), Vector3(0.13, 1.16, 0.13))
			b.box("metal", Vector3(side * 1.38, 0.86, z), Vector3(0.155, 0.05, 0.155), 0.01)
		for y: float in [0.5, 0.88]:
			if style == "wood":
				b.tube("wood", Vector3(side * 1.38, y, -HALF), Vector3(side * 1.38, y, HALF), 0.032)
			else:
				b.box("stone_trim", Vector3(side * 1.38, y, 0), Vector3(0.10, 0.09, 3.0), 0.02)
		b.solid(Vector3(side * 1.38, 0.45, 0), Vector3(0.12, 0.96, 3.0))
	b.solid(Vector3(0, -0.14, 0), Vector3(2.8, 0.28, 3.0))


static func _anchor_tower(b: Builder) -> void:
	for i in 2:
		var size := 2.1 - 0.4 * i
		for x: float in [-0.25, 0.25]:
			for z: float in [-0.25, 0.25]:
				b.box("stone_trim" if i == 0 else "stone", Vector3(x * size, 0.15 + 0.28 * i, z * size), Vector3(size * 0.5 - 0.014, 0.28, size * 0.5 - 0.014), 0.03)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			b.tube("wood_beam", Vector3(x * 0.72, 0.5, z * 0.72), Vector3(x * 0.34, 3.75, z * 0.34), 0.105, 0.085)
			b.box("metal", Vector3(x * 0.72, 0.62, z * 0.72), Vector3(0.27, 0.16, 0.27), 0.02)
	for ring: Array in [[1.55, 0.62], [2.75, 0.48]]:
		for side: float in [-1.0, 1.0]:
			b.box("wood_beam", Vector3(0, ring[0], side * ring[1]), Vector3(ring[1] * 2.0 + 0.3, 0.12, 0.10), 0.016)
			b.box("wood_beam", Vector3(side * ring[1], ring[0] + 0.12, 0), Vector3(0.10, 0.12, ring[1] * 2.0 + 0.3), 0.016)
	b.box("metal", Vector3(0, 3.8, 0), Vector3(1.0, 0.12, 1.0), 0.03) # platform and claws around the crystal
	for i in 4:
		var way := Vector3(cos(i * PI * 0.5), 0, sin(i * PI * 0.5))
		b.tube("metal", Vector3(0, 3.85, 0) + way * 0.44, Vector3(0, 4.45, 0) + way * 0.52, 0.05, 0.04)
		b.tube("metal", Vector3(0, 4.45, 0) + way * 0.52, Vector3(0, 4.95, 0) + way * 0.26, 0.04, 0.012)
	b.gem("crystal", Vector3(0, 4.62, 0), 0.32, 1.35)
	b.tube("wood", Vector3(-0.42, 1.05, 0), Vector3(0.42, 1.05, 0), 0.22, -1.0, 14) # chain drum
	for x: float in [-0.44, 0.44]:
		b.tube("metal", Vector3(x - 0.03, 1.05, 0), Vector3(x + 0.03, 1.05, 0), 0.32, -1.0, 14)
	for i in 7:
		b.tube("metal", Vector3(-0.36 + i * 0.105, 1.05, 0), Vector3(-0.29 + i * 0.105, 1.05, 0), 0.255, -1.0, 12)
	for i in 14: # links from the drum up to the platform
		var turn := Basis(Vector3.UP, PI * 0.5 * (i % 2))
		b.box("metal", Vector3(0, 1.32 + i * 0.17, 0.2 - 0.013 * i), Vector3(0.10, 0.19, 0.03), 0.012, turn)
	b.solid(Vector3(0, 0.28, 0), Vector3(2.1, 0.56, 2.1))
	b.solid(Vector3(0, 2.15, 0), Vector3(1.5, 3.2, 1.5))
	b.solid(Vector3(0, 4.4, 0), Vector3(1.0, 1.4, 1.0))


# --- Decoration -------------------------------------------------------------

static func _lamp(b: Builder) -> void:
	b.box("stone_trim", Vector3(0, 0.06, 0), Vector3(0.40, 0.14, 0.40), 0.03)
	b.box("wood_beam", Vector3(0, 0.72, 0), Vector3(0.12, 1.25, 0.12), 0.025)
	b.box("metal", Vector3(0, 1.32, 0), Vector3(0.30, 0.05, 0.30), 0.012)
	for x: float in [-0.12, 0.12]:
		for z: float in [-0.12, 0.12]:
			b.box("metal", Vector3(x, 1.55, z), Vector3(0.026, 0.44, 0.026), 0.006)
	b.box("metal", Vector3(0, 1.78, 0), Vector3(0.34, 0.05, 0.34), 0.012)
	b.box("metal", Vector3(0, 1.83, 0), Vector3(0.20, 0.06, 0.20), 0.02)
	b.gem("crystal", Vector3(0, 1.55, 0), 0.095, 0.38)
	b.solid(Vector3(0, 0.93, 0), Vector3(0.32, 1.86, 0.32))


static func _campfire(b: Builder) -> void:
	for i in 9:
		var angle := TAU * i / 9.0
		var turn := Basis(Vector3.UP, -angle + b.random(-0.2, 0.2)) * Basis(Vector3.BACK, b.random(-0.15, 0.15))
		b.box("stone", Vector3(cos(angle) * 0.52, 0.08, sin(angle) * 0.52), Vector3(0.22, 0.24, 0.29) * b.random(0.85, 1.1), 0.07, turn)
	b.tube("ember", Vector3(0, -0.02, 0), Vector3(0, 0.05, 0), 0.38, 0.30, 12)
	for i in 5:
		var angle := TAU * i / 5.0 + 0.3
		var foot := Vector3(cos(angle), 0, sin(angle))
		b.tube("wood_beam", foot * 0.40 + Vector3(0, 0.06, 0), foot * -0.06 + Vector3(0, 0.50, 0), 0.055, 0.045, 8)
	b.tube("flame", Vector3(0, 0.05, 0), Vector3(0, 0.95, 0), 0.26, 0.03, 14)
	b.tube("flame", Vector3(0.05, 0.05, 0.03), Vector3(0.03, 0.72, 0.02), 0.16, 0.02, 12)
	b.solid(Vector3(0, 0.15, 0), Vector3(1.1, 0.34, 1.1))


static func _crate(b: Builder) -> void:
	const S := 0.86
	b.box("wood", Vector3(0, S * 0.5, 0), Vector3.ONE * (S - 0.10), 0.0, Basis.IDENTITY, 1.0)
	for i in 4:
		var y := 0.06 + (S - 0.12) / 4.0 * (i + 0.5)
		for side: float in [-1.0, 1.0]:
			b.box("wood", Vector3(0, y, side * (S * 0.5 - 0.05)), Vector3(S - 0.08, (S - 0.12) / 4.0 - 0.008, 0.05), 0.010)
			b.box("wood", Vector3(side * (S * 0.5 - 0.05), y, 0), Vector3(0.05, (S - 0.12) / 4.0 - 0.008, S - 0.08), 0.010)
		b.box("wood", Vector3(0, S - 0.05, -S * 0.5 + 0.09 + (S - 0.18) / 4.0 * (i + 0.5)), Vector3(S - 0.1, 0.05, (S - 0.18) / 4.0 - 0.008), 0.010)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			b.box("wood_beam", Vector3(x * (S * 0.5 - 0.045), S * 0.5, z * (S * 0.5 - 0.045)), Vector3(0.10, S, 0.10), 0.014)
			b.box("metal", Vector3(x * (S * 0.5 - 0.05), S - 0.05, z * (S * 0.5 - 0.05)), Vector3(0.135, 0.12, 0.135), 0.014)
		for y: float in [0.05, S - 0.05]:
			b.box("wood_beam", Vector3(0, y, x * (S * 0.5 - 0.04)), Vector3(S - 0.18, 0.095, 0.085), 0.012)
			b.box("wood_beam", Vector3(x * (S * 0.5 - 0.04), y, 0), Vector3(0.085, 0.095, S - 0.18), 0.012)
	b.solid(Vector3(0, S * 0.5, 0), Vector3.ONE * S)


static func _workbench(b: Builder) -> void:
	for i in 3:
		b.box("wood", Vector3(0, 0.90, -0.27 + 0.27 * i), Vector3(1.9, 0.09, 0.262), 0.014)
	for x: float in [-0.80, 0.80]:
		for z: float in [-0.30, 0.30]:
			b.box("wood_beam", Vector3(x, 0.43, z), Vector3(0.13, 0.86, 0.13), 0.018)
		b.box("wood_beam", Vector3(x, 0.24, 0), Vector3(0.09, 0.10, 0.56), 0.012)
	b.box("wood", Vector3(0, 0.29, 0), Vector3(1.52, 0.05, 0.50), 0.012)
	b.box("wood_beam", Vector3(0, 1.28, -0.38), Vector3(1.84, 0.66, 0.05), 0.012) # tool board
	b.box("metal", Vector3(-0.52, 1.30, -0.33), Vector3(0.05, 0.36, 0.03), 0.008) # saw, hammer, chisel
	b.box("wood", Vector3(0.0, 1.24, -0.33), Vector3(0.045, 0.34, 0.04), 0.012)
	b.box("metal", Vector3(0.0, 1.42, -0.32), Vector3(0.20, 0.08, 0.07), 0.014)
	b.box("metal", Vector3(0.45, 1.34, -0.33), Vector3(0.035, 0.22, 0.025), 0.006)
	b.box("wood", Vector3(0.45, 1.17, -0.33), Vector3(0.05, 0.14, 0.045), 0.014)
	b.box("metal", Vector3(0.70, 1.02, 0.18), Vector3(0.20, 0.16, 0.24), 0.02) # vice
	b.box("stone", Vector3(-0.55, 0.99, 0.08), Vector3(0.34, 0.09, 0.17), 0.018, Basis(Vector3.UP, 0.4)) # whetstone
	b.gem("crystal", Vector3(0.18, 1.02, 0.12), 0.06, 0.20, Basis(Vector3.BACK, 1.2))
	b.solid(Vector3(0, 0.48, 0), Vector3(1.9, 0.96, 0.82))
	b.solid(Vector3(0, 1.28, -0.38), Vector3(1.84, 0.68, 0.08))
