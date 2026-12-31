extends RefCounted
## The 3D models of the building parts, made in code and shared by all parts of a kind.
##
## get_shape("wall", "wood") -> { mesh, outline, shapes: [[Shape3D, Transform3D]], solids }
## Floors have their top at y = 0. Walls run along x, centred on z = 0, front towards +z.
## Stairs and roofs rise towards -z.
##
## A new part needs a function here (see _build) and an entry in data/parts.json.

const TrophiesB = preload("res://scripts/bosses/trophies_b.gd")
const Builder = preload("res://scripts/building/part_builder.gd")
const Grid = preload("res://scripts/building/building_grid.gd")
const Machines = preload("res://scripts/machines/machine_shapes.gd")
const Tower = preload("res://scripts/ancient/tower.gd")
const Trophies = preload("res://scripts/bosses/trophies.gd")
const Gate = preload("res://scripts/outer/gate_model.gd")
const Goods = preload("res://scripts/outer/goods.gd")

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
	if Machines.has(shape):
		Machines.build(b, shape, style)
		return
	if Trophies.has(shape):
		Trophies.build(b, shape)
		return
	if TrophiesB.has(shape):
		TrophiesB.build(b, shape)
		return
	if Goods.has(shape):
		Goods.build(b, shape)
		return
	if style == "crystal": # not preloaded, as it uses the pieces of this file
		load("res://scripts/building/crystal_shapes.gd").build(b, shape)
		return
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
		"skygate": _skygate(b)
		"lamp": _lamp(b)
		"campfire": _campfire(b)
		"crate": _crate(b)
		"workbench": _workbench(b)
		"arch": _arch(b, style)
		"planter": _planter(b, style)
		"pillar": _pillar(b)
		"vault": _vault(b)
		"bed": _bed(b, style)
		"generator": _generator(b)
		"relay": _relay(b)
		"energy_lamp": _energy_lamp(b)
		"battery": _battery(b)
		"sun_leaf": _sun_leaf(b)
		"storm_rod": _storm_rod(b)
		"garden_bed": _garden_bed(b, style)
		"crusher": _crusher(b)
		"harvester": _harvester(b)
		"purifier": _purifier(b)
		"wind_catcher": _wind_catcher(b)
		"crystal_bench": _crystal_bench(b)
		"lift": _lift(b)
		"lift_plate": _lift_plate(b)
		"wind_wheel": _wind_wheel(b)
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


# --- Pieces shared by several parts -----------------------------------------
# Pieces and their face letters (r, f, s, n) are explained in part_builder.gd.
# Whatever two neighbouring parts both build on the corner they share is made with b.shared.

const FLOOR_AT := Transform3D(Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP), Vector3.ZERO) ## x and y of a panel become x and -z


## Upright boards, seen from both sides. `at` places the xy plane they are in.
static func _planks(b: Builder, area: Rect2, at := Transform3D.IDENTITY, depth := 0.10, slope := []) -> void:
	var count := maxi(roundi(area.size.x / 0.3), 1)
	var x := area.position.x
	_backing(b, "plank", area, at, depth - 0.05, slope, "ff", 0.8)
	for i in count:
		var end := area.end.x if i == count - 1 else area.position.x + area.size.x * (i + 1 + b.random(-0.13, 0.13)) / count
		var outline := PackedVector2Array([Vector2(x, area.position.y), Vector2(end, area.position.y), Vector2(end, area.end.y), Vector2(x, area.end.y)])
		var sides := "n%sn%s" % ["f" if i == count - 1 else "s", "f" if i == 0 else "s"]
		if not slope.is_empty():
			var left := Builder.sliced(outline, sides, slope[0], slope[1])
			outline = left[0]
			sides = left[1]
		if not outline.is_empty():
			b.extrude("plank", outline, depth + b.random(-0.014, 0.014), at, sides, "rr", 0.017, Vector3.UP)
		x = end


## What is seen between boards or stones.
static func _backing(b: Builder, look: String, area: Rect2, at: Transform3D, depth: float, slope: Array, caps: String, dark: float) -> void:
	var outline := PackedVector2Array([area.position, Vector2(area.end.x, area.position.y), area.end, Vector2(area.position.x, area.end.y)])
	if not slope.is_empty():
		outline = Builder.sliced(outline, "nnnn", slope[0], slope[1])[0]
	b.extrude(look, outline, depth, at, "nnnn", caps, 0.0, Vector3.UP, dark)


## Stones of different sizes in courses, with grooves between them. `edges` has the letters of the lower, right,
## upper and left border, `caps` of the back and the front. `slope` is a line [point, direction to keep].
static func _masonry(b: Builder, look: String, area: Rect2, depth: float, at := Transform3D.IDENTITY, edges := "nfnf", caps := "rr",
		course := 0.38, longest := 0.92, slope := [], bevel := 0.028) -> void:
	if b.cut:
		load("res://scripts/building/crystal_shapes.gd").fill(b, look, area, depth, at, edges, caps, slope)
		return
	var rows := maxi(roundi(area.size.y / course), 1)
	var weights := []
	var sum := 0.0
	for row in rows:
		weights.append(b.random(0.84, 1.2))
		sum += weights[-1]
	var back := depth * 0.5 - bevel - 0.012 if caps[0] != "n" else 0.0 # mortar, seen at the bottom of the grooves
	var front := depth * 0.5 - bevel - 0.012 if caps[1] != "n" else 0.0
	_backing(b, "mortar", area, at.translated_local(Vector3(0, 0, (front - back) * 0.5)), front + back, slope, caps.replace("r", "f"), 0.0)
	var y := area.position.y
	var joints := [] # of the row below
	for row in rows:
		var top: float = y + area.size.y * weights[row] / sum
		var mine := []
		var x := area.position.x
		while x < area.end.x - 0.001:
			var end := x + b.random(longest * 0.5, longest)
			for joint: float in joints: # joints should not stand above each other
				if absf(joint - end) < 0.09:
					end = joint + (0.12 if b.random(0.0, 1.0) > 0.5 else -0.12)
			if area.end.x - end < longest * 0.4:
				end = area.end.x
			var halves := [[y, top]]
			if top - y > 0.33 and end - x > 0.4 and b.random(0.0, 1.0) < 0.16:
				halves = [[y, lerpf(y, top, 0.5)], [lerpf(y, top, 0.5), top]]
			for half: Array in halves:
				var outline := PackedVector2Array([Vector2(x, half[0]), Vector2(end, half[0]), Vector2(end, half[1]), Vector2(x, half[1])])
				var sides := (edges[0] if half[0] == area.position.y else "s") + (edges[1] if end == area.end.x else "s") \
						+ (edges[2] if row == rows - 1 and half[1] == top else "s") + (edges[3] if x == area.position.x else "s")
				if not slope.is_empty():
					var left := Builder.sliced(outline, sides, slope[0], slope[1])
					outline = left[0]
					sides = left[1]
				if not outline.is_empty():
					var shift := b.random(-0.011, 0.011) if caps == "rr" else 0.0
					b.extrude(look, outline, depth + b.random(-0.022, 0.012), at.translated_local(Vector3(0, 0, shift)), sides, caps, bevel)
			mine.append(end)
			x = end
		joints = mine
		y = top


## The filling of a wall between its frame, from x0 to x1 and y0 to y1.
static func _panel(b: Builder, style: String, x0: float, x1: float, y0: float, y1: float, edges := "nfnf") -> void:
	if style == "wood":
		_planks(b, Rect2(x0, y0, x1 - x0, y1 - y0))
	else:
		_masonry(b, "ashlar", Rect2(x0, y0, x1 - x0, y1 - y0), 0.23, Transform3D.IDENTITY, edges)


static func _frame(style: String) -> String:
	return "beam" if style == "wood" else "trim"


## A beam from one point to another. `up` is where its height points to.
static func _strut(b: Builder, look: String, from: Vector3, to: Vector3, height: float, width: float, faces := "nnrrrr", up := Vector3.UP, bevel := 0.02) -> void:
	var along := (to - from).normalized()
	var side := along.cross(up).normalized()
	b.piece(look, (from + to) * 0.5, Vector3(from.distance_to(to), height, width), faces, bevel, Basis(along, side.cross(along), side))


## Studs on both sides of a wall.
static func _studs(b: Builder, look: String, places: Array, depth: float, size := 0.05) -> void:
	for place: Vector2 in places:
		b.stud(look, Transform3D(Basis.IDENTITY, Vector3(place.x, place.y, depth * 0.5 - 0.002)), size)
		b.stud(look, Transform3D(Basis(Vector3.UP, PI), Vector3(place.x, place.y, -depth * 0.5 + 0.002)), size)


## A metal plate with a stud on both sides of a wall.
static func _fitting(b: Builder, at: Vector2, size: Vector2, depth: float) -> void:
	b.piece("bronze", Vector3(at.x, at.y, 0), Vector3(size.x, size.y, depth), "rrrrrr", 0.012)
	_studs(b, "bronze", [at], depth, minf(size.x, size.y) * 0.42)


## Lower and upper beam of a wooden wall, or plinth and cornice of a stone one, over its whole length.
static func _sill(b: Builder, style: String, gap := 0.0) -> void:
	for side: float in ([-1.0, 1.0] if gap > 0.0 else [0.0]):
		var length := (HALF - gap) if gap > 0.0 else HALF * 2.0
		var ends := "ff" if side == 0.0 else ("fr" if side < 0.0 else "rf")
		if style == "wood":
			b.piece("beam", Vector3(side * (HALF + gap) * 0.5, 0.075, 0), Vector3(length, 0.19, 0.22), ends + "nrrr", 0.024)
		else:
			_course(b, side * (HALF + gap) * 0.5, length, -0.02, 0.22, 0.29, ends, "nr")


static func _plate(b: Builder, style: String) -> void:
	if style == "wood":
		b.piece("beam", Vector3(0, WALL - 0.10, 0), Vector3(HALF * 2.0, 0.20, 0.22), "ffrrrr", 0.024)
	else:
		_course(b, 0.0, HALF * 2.0, WALL - 0.20, WALL, 0.29, "ff", "rr")


## One row of long stones that stands out a little.
static func _course(b: Builder, x: float, length: float, low: float, high: float, depth: float, ends: String, below_above: String) -> void:
	var count := maxi(roundi(length / 0.8), 1)
	var from := x - length * 0.5
	b.piece("mortar", Vector3(x, (low + high) * 0.5, 0), Vector3(length, high - low - 0.07, depth - 0.08), "nnffff", 0.0)
	for i in count:
		var to := x + length * 0.5 if i == count - 1 else x - length * 0.5 + length * (i + 1 + b.random(-0.12, 0.12)) / count
		b.piece("trim", Vector3((from + to) * 0.5, (low + high) * 0.5, 0), Vector3(to - from, high - low, depth + b.random(-0.012, 0.006)),
				(ends[0] if i == 0 else "s") + (ends[1] if i == count - 1 else "s") + below_above + "rr", 0.026)
		from = to


# --- Base -------------------------------------------------------------------

## Boards or slabs lying flat with their top at y = 0.
static func _deck(b: Builder, style: String, x: float, z: float, thickness: float, below := "r") -> void:
	var at := FLOOR_AT.translated_local(Vector3(0, 0, -thickness * 0.5))
	if style != "wood":
		_masonry(b, "paving", Rect2(-x, -z, x * 2.0, z * 2.0), thickness, at, "ffff", below + "r", 0.62, 1.15, [], 0.022)
		return
	var count := roundi(z * 2.0 / 0.3)
	b.piece("plank", Vector3(0, -thickness * 0.5 - 0.004, 0), Vector3(x * 2.0, thickness - 0.034, z * 2.0), "nnffnn", 0.0, Basis.IDENTITY, 0.8 if below != "n" else 0.5)
	var from := -z
	for i in count:
		var to := z if i == count - 1 else -z + z * 2.0 * (i + 1 + b.random(-0.10, 0.10)) / count
		var low := b.random(0.0, 0.006)
		b.piece("plank", Vector3(0, -thickness * 0.5 - low * 0.5, (from + to) * 0.5), Vector3(x * 2.0, thickness - low, to - from),
				"ff%sr%s%s" % [below, "f" if i == 0 else "s", "f" if i == count - 1 else "s"], 0.015)
		from = to


static func _foundation(b: Builder, style: String) -> void:
	const OUT := HALF + 0.13 # the base stands out below the walls
	if style == "wood":
		_deck(b, style, HALF, HALF, 0.09, "n")
	else:
		_deck(b, style, HALF, HALF, 0.12, "n")
		b.piece("ashlar", Vector3(0, -0.90, 0), Vector3(HALF * 2.0 + 0.2, 0.04, HALF * 2.0 + 0.2), "nnfnnn", 0.0, Basis.IDENTITY, 0.4)
	for side in 4:
		var turn := Basis(Vector3.UP, side * PI * 0.5)
		var at := Transform3D(turn, turn * Vector3(0, 0, OUT))
		b.shared = true
		if style == "wood":
			b.piece("beam", turn * Vector3(HALF, -0.23, HALF), Vector3(0.42, 0.40, 0.42), "rrrrrr", 0.035, turn)
			b.piece("bronze", turn * Vector3(HALF, -0.20, HALF), Vector3(0.45, 0.09, 0.45), "rrrrrr", 0.012, turn)
		else:
			b.piece("trim", turn * Vector3(HALF, -0.245, HALF), Vector3(0.50, 0.43, 0.50), "rrsrrr", 0.045, turn)
			b.piece("trim", turn * Vector3(HALF, -0.70, HALF), Vector3(0.54, 0.50, 0.54), "rrnrrr", 0.045, turn)
		b.shared = false
		if style == "wood":
			b.piece("beam", at * Vector3(0, -0.17, -0.11), Vector3(HALF * 2.0 - 0.38, 0.27, 0.22), "nnrrfr", 0.026, turn)
		else:
			var from := -HALF + 0.22
			for i in 3:
				var to := HALF - 0.22 if i == 2 else from + (HALF - 0.22) * b.random(0.58, 0.76)
				b.piece("trim", at * Vector3((from + to) * 0.5, -0.135, -0.09), Vector3(to - from, 0.21, 0.24), "sssrnr", 0.03, turn)
				from = to
			_masonry(b, "ashlar", Rect2(-HALF + 0.22, -0.93, HALF * 2.0 - 0.44, 0.69), 0.20, at.translated_local(Vector3(0, 0, -0.10)), "nnsn", "nr", 0.345, 0.95)
	b.solid(Vector3(0, -0.17, 0), Vector3(3.0, 0.34, 3.0))


## Runs far enough down that its foot is in the ground.
static func _leg(b: Builder, style: String) -> void:
	if style == "wood":
		b.piece("beam", Vector3(0, -1.75, 0), Vector3(0.24, 3.0, 0.24), "rrnnrr", 0.03)
		b.piece("bronze", Vector3(0, -0.46, 0), Vector3(0.29, 0.10, 0.29), "rrrrrr", 0.014)
	else:
		for i in 6:
			var size := 0.50 if i % 2 == 0 else 0.46
			b.piece("ashlar", Vector3(0, -0.90 - 0.42 * (i + 0.5), 0), Vector3(size, 0.42, size), "rrrrrr", 0.04)
	b.solid(Vector3(0, -1.75, 0), Vector3(0.24, 3.0, 0.24))


static func _floor(b: Builder, style: String) -> void:
	_deck(b, style, HALF, HALF, 0.08 if style == "wood" else 0.16)
	if style == "wood":
		for x: float in [-1.0, 0.0, 1.0]:
			b.piece("beam", Vector3(x, -0.145, 0), Vector3(0.14, 0.14, HALF * 2.0 - 0.02), "rrrnff", 0.018)
	b.solid(Vector3(0, -0.09, 0), Vector3(3.0, 0.18, 3.0))


# --- Walls ------------------------------------------------------------------
# Lower and upper beam are 0.22 deep, posts 0.31; in stone 0.29 and 0.46 or 0.40. No two faces share a plane.

static func _wall(b: Builder, style: String) -> void:
	_sill(b, style)
	_plate(b, style)
	if style == "wood":
		_panel(b, style, -HALF, HALF, 0.15, WALL - 0.18)
		_braces(b, 1.62)
	else:
		_panel(b, style, -HALF, HALF, 0.22, WALL - 0.20, "sfsf")
	b.solid(Vector3(0, WALL * 0.5, 0), Vector3(3.0, WALL, 0.2))


## Diagonal braces from the posts to the upper beam, with pegs where they are joined.
static func _braces(b: Builder, low: float) -> void:
	for side: float in [-1.0, 1.0]:
		var foot := Vector2(side * (HALF - 0.08), low)
		var head := foot + Vector2(-side, 1.0) * (WALL - 0.14 - low)
		_strut(b, "beam", Vector3(foot.x, foot.y, 0), Vector3(head.x, head.y, 0), 0.13, 0.17)
		_studs(b, "pale", [foot.lerp(head, 0.26), foot.lerp(head, 0.80)], 0.17, 0.045)


static func _window(b: Builder, style: String) -> void:
	if style == "wood":
		_wood_window(b)
	else:
		_stone_window(b)
	b.solid(Vector3(0, WALL * 0.5, 0), Vector3(3.0, WALL, 0.2))


static func _wood_window(b: Builder) -> void:
	const X := 0.72
	const LOW := 0.92
	const TOP := 2.0
	_sill(b, "wood")
	_plate(b, "wood")
	_panel(b, "wood", -HALF, -X, 0.15, WALL - 0.18)
	_panel(b, "wood", X, HALF, 0.15, WALL - 0.18)
	_panel(b, "wood", -X, X, 0.15, LOW)
	_panel(b, "wood", -X, X, TOP, WALL - 0.18)
	for side: float in [-1.0, 1.0]:
		b.piece("beam", Vector3(side * (X + 0.01), (LOW + TOP) * 0.5, 0), Vector3(0.15, TOP - LOW + 0.02, 0.25), "rrnnrr", 0.022)
	b.piece("beam", Vector3(0, TOP + 0.05, 0), Vector3(X * 2.0 + 0.36, 0.16, 0.28), "rrrrrr", 0.026)
	b.piece("beam", Vector3(0, LOW - 0.04, 0.0), Vector3(X * 2.0 + 0.40, 0.13, 0.36), "rrrrrr", 0.026)
	_studs(b, "bronze", [Vector2(-X - 0.05, TOP + 0.05), Vector2(X + 0.05, TOP + 0.05)], 0.28, 0.06)
	for side: float in [-1.0, 1.0]: # corbels under the window board
		b.piece("beam", Vector3(side * 0.56, LOW - 0.17, 0), Vector3(0.11, 0.15, 0.25), "rrrnrr", 0.02)
	_panes(b, PackedVector2Array([Vector2(-X, LOW), Vector2(X, LOW), Vector2(X, TOP), Vector2(-X, TOP)]), X, LOW, TOP)


## Glass with crossed bars, and a thin inner frame.
static func _panes(b: Builder, outline: PackedVector2Array, x: float, low: float, top: float) -> void:
	b.piece("pale", Vector3(0, (low + top) * 0.5, 0), Vector3(0.055, top - low, 0.085), "rrnnrr", 0.012)
	for y: float in [low + (top - low) * 0.5]:
		b.piece("pale", Vector3(0, y, 0), Vector3(x * 2.0, 0.055, 0.08), "nnrrrr", 0.012)
	if outline.size() == 4:
		for side: float in [-1.0, 1.0]:
			b.piece("pale", Vector3(side * (x - 0.085), (low + top) * 0.5, 0), Vector3(0.05, top - low, 0.10), "rrnnrr", 0.012)
			b.piece("pale", Vector3(0, (top if side > 0.0 else low) - side * 0.04 + maxf(-side, 0.0) * 0.01, 0), Vector3(x * 2.0 - 0.12, 0.05, 0.095), "nnrrrr", 0.012)
	b.pane("glass", outline, 0.0)


static func _stone_window(b: Builder) -> void:
	const X := 0.60 # half of the opening, which ends in a half circle
	const LOW := 0.90
	const SPRING := 1.46
	const RING := 0.20
	const OUT := X + RING - 0.02
	_sill(b, "stone")
	_plate(b, "stone")
	_panel(b, "stone", -HALF, -OUT, 0.22, WALL - 0.20, "sfsf")
	_panel(b, "stone", OUT, HALF, 0.22, WALL - 0.20, "sfsf")
	_panel(b, "stone", -OUT, OUT, 0.22, LOW - 0.02, "sfff")
	for side: float in [-1.0, 1.0]:
		var corner := Vector2(side * OUT, WALL - 0.20)
		var middle := Vector2(side * OUT * 0.7071, SPRING + OUT * 0.7071)
		for outline: Array in [[Vector2(side * OUT, SPRING), corner, middle], [corner, Vector2(0, corner.y), Vector2(0, SPRING + X + 0.05), middle]]:
			var points := PackedVector2Array(outline)
			if side < 0.0:
				points.reverse()
			b.extrude("ashlar", points, 0.22, Transform3D.IDENTITY, "ssss".substr(0, points.size()), "rr", 0.024)
		for i in 2: # the stones beside the opening, long and short
			var wide := RING + 0.05 * (1 - i)
			var h := (SPRING - LOW) * 0.5
			b.piece("trim", Vector3(side * (X + wide * 0.5), LOW + h * (i + 0.5), 0), Vector3(wide, h, 0.30), "rrrrrr", 0.026)
	_bow(b, Vector2(0, SPRING), X, RING, 0.31, 0.0, PI, 7, "trim")
	b.piece("trim", Vector3(0, LOW - 0.06, 0), Vector3(OUT * 2.0 + 0.16, 0.13, 0.38), "rrrrrr", 0.028)
	var outline := PackedVector2Array([Vector2(-X, LOW), Vector2(X, LOW)])
	for i in 7:
		var way := Vector2.from_angle(PI * i / 6.0)
		outline.append(Vector2(0, SPRING) + way * X)
		if i < 6:
			var next := Vector2.from_angle(PI * (i + 1) / 6.0)
			b.extrude("pale", PackedVector2Array([way * (X - 0.06), way * (X + 0.02), next * (X + 0.02), next * (X - 0.06)]), 0.12,
					Transform3D(Basis.IDENTITY, Vector3(0, SPRING, 0)), "nnnr", "rr", 0.012)
	for side: float in [-1.0, 1.0]:
		b.piece("pale", Vector3(side * (X - 0.025), (LOW + SPRING) * 0.5, 0), Vector3(0.07, SPRING - LOW, 0.12), "rrnnrr", 0.012)
	b.piece("pale", Vector3(0, LOW + 0.03, 0), Vector3(X * 2.0, 0.06, 0.115), "nnnrrr", 0.012)
	b.piece("pale", Vector3(0, SPRING, 0), Vector3(X * 2.0, 0.05, 0.08), "nnrrrr", 0.012)
	b.piece("pale", Vector3(0, (LOW + SPRING + X) * 0.5, 0), Vector3(0.05, SPRING + X - LOW, 0.085), "rrnnrr", 0.012)
	b.pane("glass", outline, 0.0)


## The wedge-shaped stones of an arch round `middle`, with a taller one at its top.
static func _bow(b: Builder, middle: Vector2, inner: float, ring: float, depth: float, from: float, to: float, count: int, look: String) -> void:
	for i in count:
		var a := Vector2.from_angle(lerpf(from, to, float(i) / count))
		var c := Vector2.from_angle(lerpf(from, to, float(i + 1) / count))
		var key := i == count / 2
		var r := inner - (0.03 if key else 0.0)
		var R := inner + ring + (0.045 if key else 0.0)
		b.extrude(look, PackedVector2Array([middle + a * r, middle + a * R, middle + c * R, middle + c * r]), depth + (0.05 if key else 0.0),
				Transform3D.IDENTITY, "rrrr" if key else "srsr", "rr", 0.028)


static func _doorway(b: Builder, style: String) -> void:
	var x := DOOR.x * 0.5
	_plate(b, style)
	_sill(b, style, x + 0.10)
	if style == "wood":
		_panel(b, style, -HALF, -x - 0.06, 0.15, WALL - 0.18)
		_panel(b, style, x + 0.06, HALF, 0.15, WALL - 0.18)
		_panel(b, style, -x - 0.06, x + 0.06, DOOR.y + 0.05, WALL - 0.18)
		for side: float in [-1.0, 1.0]:
			b.piece("beam", Vector3(side * (x + 0.071), (DOOR.y + 0.02) * 0.5 - 0.01, 0), Vector3(0.158, DOOR.y + 0.02, 0.27), "rrnnrr", 0.026)
			b.piece("bronze", Vector3(side * (x + 0.077), 0.10, 0), Vector3(0.18, 0.18, 0.30), "rrrrrr", 0.014)
			_strut(b, "beam", Vector3(side * (x + 0.10), 1.68, 0), Vector3(side * (HALF - 0.06), 2.30, 0), 0.12, 0.17)
			_fitting(b, Vector2(side * (x + 0.12), DOOR.y + 0.08), Vector2(0.13, 0.13), 0.335)
		b.piece("beam", Vector3(0, DOOR.y + 0.08, 0), Vector3(x * 2.0 + 0.46, 0.18, 0.31), "rrrrrr", 0.028)
	else:
		_panel(b, style, -HALF, -x - 0.12, 0.22, WALL - 0.20, "sfsf")
		_panel(b, style, x + 0.12, HALF, 0.22, WALL - 0.20, "sfsf")
		for side: float in [-1.0, 1.0]:
			for i in 5: # long and short stones beside the door
				var wide := 0.27 if i % 2 == 0 else 0.19
				var h := (DOOR.y + 0.02) / 5.0
				b.piece("trim", Vector3(side * (x + wide * 0.5 - 0.008), h * (i + 0.5) - 0.02, 0), Vector3(wide, h, 0.33 if i % 2 == 0 else 0.315), "rrrrrr", 0.03)
		var tops := [-0.90, -0.52, -0.17, 0.17, 0.52, 0.90]
		var feet := [-0.78, -0.42, -0.12, 0.12, 0.42, 0.78]
		for i in 5: # a flat arch
			var key := i == 2
			b.extrude("trim", PackedVector2Array([Vector2(feet[i], DOOR.y - (0.02 if key else 0.0)), Vector2(feet[i + 1], DOOR.y - (0.02 if key else 0.0)), Vector2(tops[i + 1], WALL - 0.14 + (0.06 if key else -0.05)), Vector2(tops[i], WALL - 0.14 + (0.06 if key else -0.05))]),
					0.37 if key else 0.33, Transform3D.IDENTITY, "rrrr" if key else "rsrs", "rr", 0.03)
	var side_width := HALF - DOOR.x * 0.5
	for side: float in [-1.0, 1.0]:
		b.solid(Vector3(side * (HALF - side_width * 0.5), WALL * 0.5, 0), Vector3(side_width, WALL, 0.2))
	b.solid(Vector3(0, (DOOR.y + WALL) * 0.5, 0), Vector3(DOOR.x, WALL - DOOR.y, 0.2))


## The leaf, with its hinge at the origin.
static func _door(b: Builder, _style: String) -> void:
	var width := DOOR.x - 0.02
	var height := DOOR.y - 0.03
	for i in 5:
		var w := width / 5.0
		b.piece("plank", Vector3(w * (i + 0.5), height * 0.5 + 0.015, 0), Vector3(w, height, 0.07 + b.random(-0.006, 0.006)), "%s%sffrr" % ["f" if i == 0 else "s", "f" if i == 4 else "s"], 0.014)
	b.piece("plank", Vector3(width * 0.5, height * 0.5 + 0.015, 0), Vector3(width, height - 0.01, 0.036), "nnnnff", 0.0, Basis.IDENTITY, 0.8)
	for y: float in [0.34, height - 0.32]:
		b.piece("iron", Vector3(0.43, y, 0), Vector3(0.84, 0.11, 0.105), "rrrrrr", 0.014) # hinges
		b.piece("iron", Vector3(0.90, y, 0), Vector3(0.13, 0.13, 0.10), "rrrrrr", 0.014, Basis(Vector3.BACK, PI * 0.25))
		b.piece("iron", Vector3(0.02, y, 0), Vector3(0.09, 0.17, 0.135), "rrrrrr", 0.03)
		_studs(b, "iron", [Vector2(0.20, y), Vector2(0.50, y), Vector2(0.76, y)], 0.105, 0.05)
	b.piece("beam", Vector3(width * 0.5 + 0.03, height * 0.5, 0), Vector3(width - 0.10, 0.12, 0.10), "ffrrrr", 0.016)
	b.piece("iron", Vector3(width - 0.12, 1.03, 0), Vector3(0.11, 0.26, 0.115), "rrrrrr", 0.014) # lock and rings
	for side: float in [-1.0, 1.0]:
		var middle := Vector3(width - 0.12, 0.98, side * 0.085)
		for i in 6:
			var a := Vector2.from_angle(TAU * i / 6.0 + 0.52)
			var c := Vector2.from_angle(TAU * (i + 1) / 6.0 + 0.52)
			b.extrude("iron", PackedVector2Array([a * 0.055, a * 0.085, c * 0.085, c * 0.055]), 0.026, Transform3D(Basis.IDENTITY, middle), "nrnr", "rr", 0.008)
	b.solid(Vector3(width * 0.5, DOOR.y * 0.5, 0), Vector3(width, DOOR.y - 0.03, 0.09))


static func _half_wall(b: Builder, style: String) -> void:
	_sill(b, style)
	if style == "wood":
		_panel(b, style, -HALF, HALF, 0.15, 0.95)
		b.piece("beam", Vector3(0, 0.99, 0), Vector3(3.0, 0.14, 0.27), "ffrrrr", 0.028)
		_studs(b, "pale", [Vector2(-1.18, 0.075), Vector2(1.18, 0.075), Vector2(0, 0.075)], 0.22, 0.05)
		b.piece("beam", Vector3(0, 0.55, 0), Vector3(0.16, 0.76, 0.16), "rrnnrr", 0.022)
	else:
		_panel(b, style, -HALF, HALF, 0.22, 0.92, "sfsf")
		_course(b, 0.0, 3.0, 0.92, 1.06, 0.34, "ff", "rr")
	b.solid(Vector3(0, 0.53, 0), Vector3(3.0, 1.06, 0.2))


static func _railing(b: Builder, style: String) -> void:
	if style == "wood":
		b.piece("beam", Vector3(0, 0.98, 0), Vector3(3.0, 0.12, 0.17), "ffrrrr", 0.024)
		b.piece("beam", Vector3(0, 0.15, 0), Vector3(3.0, 0.11, 0.13), "ffrrrr", 0.02)
		b.piece("beam", Vector3(0, 0.56, 0), Vector3(0.14, 0.76, 0.14), "rrnnrr", 0.02)
		for side: float in [-1.0, 1.0]: # crossed bars in both halves
			for way: float in [-1.0, 1.0]:
				_strut(b, "plank", Vector3(side * 0.71 - 0.66, 0.56 - 0.36 * way, 0.012 * way), Vector3(side * 0.71 + 0.66, 0.56 + 0.36 * way, 0.012 * way), 0.085, 0.065, "nnrrrr", Vector3.UP, 0.014)
			_studs(b, "pale", [Vector2(side * 0.71, 0.56)], 0.088, 0.05)
	else:
		_course(b, 0.0, 3.0, 0.90, 1.04, 0.27, "ff", "rr")
		_course(b, 0.0, 3.0, -0.01, 0.17, 0.24, "ff", "nr")
		for i in 6:
			var x := -1.25 + 0.5 * i
			b.piece("ashlar", Vector3(x, 0.535, 0), Vector3(0.13, 0.75, 0.13), "rrnnrr", 0.03)
			b.piece("ashlar", Vector3(x, 0.50, 0), Vector3(0.19, 0.20, 0.19), "rrrrrr", 0.05)
	b.solid(Vector3(0, 0.52, 0), Vector3(3.0, 1.04, 0.12))


static func _post(b: Builder, style: String, height: float) -> void:
	if style == "wood":
		b.piece("beam", Vector3(0, height * 0.5, 0), Vector3(0.31, height, 0.31), "rrnfrr", 0.034)
		b.piece("bronze" if height > 2.0 else "beam", Vector3(0, 0.09, 0), Vector3(0.36, 0.22, 0.36), "rrnrrr", 0.022)
		b.piece("bronze", Vector3(0, height - 0.095, 0), Vector3(0.36, 0.17 if height > 2.0 else 0.13, 0.36), "rrrrrr", 0.022)
		for i in 4:
			var turn := Basis(Vector3.UP, PI * 0.5 * i)
			b.stud("bronze", Transform3D(turn, turn * Vector3(0, height - 0.095, 0.178)), 0.07, 0.025)
			if height > 2.0:
				b.stud("bronze", Transform3D(turn, turn * Vector3(0, 0.10, 0.178)), 0.07, 0.025)
	else:
		var low := -0.02
		var count := roundi(height / 0.41)
		var h := (height - 0.18 + 0.02) / count
		for i in count: # wide and narrow stones hold the corner together
			var size := 0.46 if i % 2 == 0 else 0.395
			b.piece("trim", Vector3(0, low + h * (i + 0.5), 0), Vector3(size, h, size), "rrrrrr", 0.036)
		b.piece("trim", Vector3(0, height - 0.09, 0), Vector3(0.50, 0.18, 0.50), "rrrrrr", 0.036)
	b.solid(Vector3(0, height * 0.5, 0), Vector3(0.25, height, 0.25))


# --- Ways up ----------------------------------------------------------------

static func _slope_solid(b: Builder, half_width: float) -> void:
	var h := Grid.STOREY
	b.solid_wedge([Vector3(-half_width, 0, HALF), Vector3(half_width, 0, HALF), Vector3(half_width, h - 0.4, -HALF), Vector3(-half_width, h - 0.4, -HALF),
			Vector3(-half_width, 0.03, HALF), Vector3(half_width, 0.03, HALF), Vector3(half_width, h, -HALF), Vector3(-half_width, h, -HALF)])


## The two sides of a way up. `lift` is how far they stand above the line of the steps.
static func _stringers(b: Builder, style: String, lift: float) -> void:
	const X := 1.35
	const WIDE := 0.17
	var h := Grid.STOREY - 0.01
	var slope := Grid.STOREY / Grid.TILE
	var back := HALF - 0.015
	# x of the outline is the way up, from the foot at 0
	var turn := Basis(Vector3.FORWARD, Vector3.UP, Vector3.RIGHT)
	for side: float in [-1.0, 1.0]:
		var at := Transform3D(turn, Vector3(side * X, 0, HALF))
		var length := HALF + back
		var outline := PackedVector2Array([Vector2(0, 0), Vector2(0.52, 0), Vector2(length, (length - 0.52) * slope), Vector2(length, h), Vector2((h - lift) / slope, h), Vector2(0, lift)])
		if style == "wood":
			b.extrude("beam", outline, WIDE, at, "nrrrrr", "rr", 0.026, Vector3(1, slope, 0).normalized())
			for t: float in [0.16, length - 0.16]: # iron-bound ends
				var y := clampf(t * slope + lift - 0.17, 0.12, h - 0.13)
				b.piece("bronze", at * Vector3(t, y, 0), Vector3(WIDE + 0.03, 0.22, 0.20), "rrrrrr", 0.016)
				b.stud("bronze", Transform3D(Basis(Vector3.UP, side * PI * 0.5), at * Vector3(t, y, 0) + Vector3(side * (WIDE * 0.5 + 0.013), 0, 0)), 0.08, 0.025)
		else:
			var from := 0.0
			for i in 5:
				var to := length if i == 4 else length * (i + 1 + b.random(-0.1, 0.1)) / 5.0
				var left := Builder.sliced(outline, "nrrrrr", Vector2(from, 0), Vector2.RIGHT, "s") if i > 0 else [outline, "nrrrrr"]
				left = Builder.sliced(left[0], left[1], Vector2(to, 0), Vector2.LEFT, "s") if i < 4 else left
				b.extrude("trim", left[0], WIDE, at, left[1], "rr", 0.028)
				from = to


static func _stairs(b: Builder, style: String) -> void:
	const COUNT := 10
	var rise := Grid.STOREY / COUNT
	var run := Grid.TILE / COUNT
	for i in COUNT:
		var y := rise * (i + 1)
		var z := HALF - run * (i + 0.5)
		if style == "wood":
			b.piece("plank", Vector3(0, y - 0.04, z + 0.015), Vector3(2.56, 0.08, run + 0.05), "nnrrrr", 0.018)
			b.piece("plank", Vector3(0, y - rise * 0.5 - 0.04, z - run * 0.35), Vector3(2.56, rise - 0.07, 0.03), "nnnnff", 0.0, Basis.IDENTITY, 0.45)
		else:
			var middle := b.random(-0.35, 0.35)
			for part: Array in [[-1.28, middle, "ns"], [middle, 1.28, "sn"]]:
				b.piece("paving", Vector3((part[0] + part[1]) * 0.5, y - rise * 0.75, z + 0.01), Vector3(part[1] - part[0], rise * 1.5, run + 0.04), part[2] + "rrrr", 0.026)
	_stringers(b, style, 0.34)
	_slope_solid(b, 1.4)


static func _ramp(b: Builder, style: String) -> void:
	var angle := atan2(Grid.STOREY, Grid.TILE)
	var length := Vector2(Grid.STOREY, Grid.TILE).length()
	var turn := Basis(Vector3.RIGHT, angle)
	# x runs across, y up the slope
	var at := Transform3D(turn * FLOOR_AT.basis, Vector3(0, 0, HALF)).translated_local(Vector3(0, 0, -0.06))
	if style == "wood":
		var count := 12
		for i in count:
			var w := (length - 0.02) / count
			var low := 0.008 * float(i % 2)
			b.piece("plank", at * Vector3(0, w * (i + 0.5), -low * 0.5), Vector3(2.56, w, 0.10 - low), "nn%s%srr" % ["f" if i == 0 else "s", "f" if i == count - 1 else "s"], 0.016, at.basis)
			if i % 3 == 1: # a hold for the feet
				b.piece("beam", at * Vector3(0, w * (i + 0.5), 0.06), Vector3(2.56, 0.07, 0.05), "nnrrnr", 0.014, at.basis)
		b.piece("plank", at * Vector3(0, length * 0.5, 0), Vector3(2.56, length - 0.04, 0.05), "nnnnff", 0.0, at.basis, 0.8)
	else:
		_masonry(b, "paving", Rect2(-1.28, 0.0, 2.56, length - 0.02), 0.15, at, "fnfn", "rr", 0.56, 1.2, [], 0.024)
	_stringers(b, "wood", 0.17)
	_slope_solid(b, 1.4)


# --- Roofs ------------------------------------------------------------------

const PITCH := 0.4636476 ## angle of the roofs, atan(ROOF_RISE / TILE)
const RISE := 3.3541020 ## length of the slope from the eave line to the ridge
const EAVE := 0.30 ## how far the tiles hang over, along the slope


## The sloping plane of a roof that rises towards `turn * -z`: x along the eave, y up the slope from the eave line.
static func _slope(turn: Basis) -> Transform3D:
	return Transform3D(turn * Basis(Vector3.RIGHT, PITCH - PI * 0.5), turn * Vector3(0, ROOF_BASE, HALF))


## Overlapping tiles. `hip` cuts them along the diagonal of a corner: 1 at the right end, -1 at the left, 0 not.
static func _tiles(b: Builder, style: String, turn: Basis, hip: float) -> void:
	if b.cut:
		load("res://scripts/building/crystal_shapes.gd").scales(b, turn, hip)
		return
	const ROWS := 7
	var plane := _slope(turn)
	var look := "tile_" + style
	var step := (RISE + EAVE) / ROWS
	for row in ROWS:
		var low := step * row - EAVE
		var high := minf(low + step * 1.32, RISE + 0.02)
		var x := -HALF
		var end := HALF
		if hip > 0.0:
			end = HALF - low * cos(PITCH)
		elif hip < 0.0:
			x = -HALF + low * cos(PITCH)
		var count := maxi(roundi((end - x) / 0.5), 1)
		var width := (end - x) / count
		var joints := [x]
		if row % 2 == 0 or hip != 0.0:
			for i in range(1, count):
				joints.append(x + width * (i + b.random(-0.12, 0.12)))
		else:
			for i in count:
				joints.append(x + width * (i + 0.5 + b.random(-0.12, 0.12)))
		joints.append(end)
		for i in joints.size() - 1:
			var tail := low + b.random(-0.022, 0.012) * float(row > 0)
			var outline := PackedVector2Array([Vector2(joints[i], tail), Vector2(joints[i + 1], tail), Vector2(joints[i + 1], high), Vector2(joints[i], high)])
			var sides := "r%sn%s" % ["f" if i == joints.size() - 2 else "s", "f" if i == 0 else "s"]
			if hip != 0.0:
				var left := Builder.sliced(outline, sides, Vector2(hip * HALF, 0), Vector2(-hip, -cos(PITCH)).normalized())
				outline = left[0]
				sides = left[1]
			if outline.is_empty():
				continue
			# Each row rests on the one below it.
			var lie := Transform3D(Basis(Vector3.RIGHT, -0.075), Vector3(0, high, 0.0)) * Transform3D(Basis.IDENTITY, Vector3(0, -high, 0.045 + b.random(0.0, 0.010)))
			b.extrude(look, outline, 0.055, plane * lie, sides, "nr", 0.017, Vector3.RIGHT)


## The boards under the tiles, seen from inside and below the eaves, and the board along the eave.
static func _roof_boards(b: Builder, turn: Basis, hip: float) -> void:
	const COUNT := 5
	var plane := _slope(turn).translated_local(Vector3(0, 0, -0.065))
	for i in COUNT:
		var low := lerpf(-EAVE + 0.06, RISE - 0.02, float(i) / COUNT)
		var high := lerpf(-EAVE + 0.06, RISE - 0.02, float(i + 1) / COUNT)
		var over := HALF + EAVE
		var outline := PackedVector2Array([Vector2(-over if hip < 0.0 else -HALF, low), Vector2(over if hip > 0.0 else HALF, low), Vector2(over if hip > 0.0 else HALF, high), Vector2(-over if hip < 0.0 else -HALF, high)])
		var sides := "%sf%sf" % ["f" if i == 0 else "s", "f" if i == COUNT - 1 else "s"]
		if hip != 0.0:
			var left := Builder.sliced(outline, sides, Vector2(hip * HALF, 0), Vector2(-hip, -cos(PITCH)).normalized())
			outline = left[0]
			sides = left[1]
		if not outline.is_empty():
			b.extrude("plank", outline, 0.10, plane, sides, "rn", 0.014)
	var eave := (-EAVE + 0.045)
	var from := -HALF + (eave * cos(PITCH) if hip < 0.0 else 0.0)
	var to := HALF - (eave * cos(PITCH) if hip > 0.0 else 0.0)
	b.piece("beam", _slope(turn) * Vector3((from + to) * 0.5, eave, -0.035), Vector3(to - from, 0.07, 0.21), "ffrrrr", 0.02, plane.basis)


## Closes the gap between wall and roof. The ends stay behind the post.
static func _eave_beam(b: Builder, turn: Basis, more_left := 0.0, more_right := 0.0) -> void:
	b.piece("beam", turn * Vector3((more_right - more_left) * 0.5, 0.05, HALF - 0.01 - more_left * 0.1), Vector3(3.0 + more_left + more_right, 0.16, 0.20), "ffrnrr", 0.02, turn)


static func _roof_solid(b: Builder, corners: Array) -> void:
	var points := []
	for drop: float in [0.13, 0.0]:
		for p: Vector3 in corners:
			points.append(p + Vector3(0, ROOF_BASE - drop, 0))
	b.solid_wedge(points)


static func _roof(b: Builder, style: String) -> void:
	_tiles(b, style, Basis.IDENTITY, 0.0)
	_roof_boards(b, Basis.IDENTITY, 0.0)
	_eave_beam(b, Basis.IDENTITY)
	var plane := _slope(Basis.IDENTITY)
	for x: float in [-1.0, 0.0, 1.0]: # rafters, whose ends show under the eave
		b.piece("beam", plane * Vector3(x, (RISE - EAVE) * 0.5, -0.17), Vector3(0.11, RISE + EAVE - 0.22, 0.12), "rrfnrn", 0.016, plane.basis)
	_roof_solid(b, [Vector3(-HALF, 0, HALF), Vector3(HALF, 0, HALF), Vector3(HALF, ROOF_RISE, -HALF), Vector3(-HALF, ROOF_RISE, -HALF)])


## Outer corner: eaves at the front (+z) and the right (+x), highest at the back left.
static func _roof_corner(b: Builder, style: String) -> void:
	var right := Basis(Vector3.UP, PI * 0.5)
	_tiles(b, style, Basis.IDENTITY, 1.0)
	_tiles(b, style, right, -1.0)
	_roof_boards(b, Basis.IDENTITY, 1.0)
	_roof_boards(b, right, -1.0)
	_eave_beam(b, Basis.IDENTITY, 0.0, 0.09)
	_eave_beam(b, right, 0.07)
	for turn: Basis in [Basis.IDENTITY, right]:
		var plane := _slope(turn)
		for k in 2:
			var x := (-1.0 + k) * (1.0 if turn == Basis.IDENTITY else -1.0)
			var length := (2.5 - k) / cos(PITCH) - 0.10
			b.piece("beam", plane * Vector3(x, (length - EAVE + 0.10) * 0.5, -0.17), Vector3(0.11, length + EAVE - 0.10, 0.12), "rrfnrn", 0.016, plane.basis)
	var top := Vector3(-HALF, ROOF_RISE, -HALF)
	var low := Vector3(HALF, 0, HALF)
	_roof_solid(b, [Vector3(-HALF, 0, HALF), low, top, top])
	_roof_solid(b, [low, Vector3(HALF, 0, -HALF), top, top])
	var over := EAVE * cos(PITCH) + 0.03
	var foot := Vector3(HALF + over, ROOF_BASE + 0.085 - over * ROOF_RISE / Grid.TILE, HALF + over)
	var head := top + Vector3(0, ROOF_BASE + 0.085, 0)
	_strut(b, _frame(style), foot, head, 0.17, 0.21, "rnrrrr", Vector3.UP, 0.045)
	_strut(b, "bronze", foot.lerp(head, -0.004), foot.lerp(head, 0.05), 0.205, 0.25, "rrrrrr", Vector3.UP, 0.02)
	_strut(b, "beam", foot.lerp(head, 0.06) - Vector3(0, 0.27, 0), head - Vector3(0, 0.27, 0), 0.14, 0.14, "nnrnrr")
	_peak(b, style, top)


## The block that covers the point where ridges and hips meet. The same from all sides.
static func _peak(b: Builder, style: String, top: Vector3) -> void:
	b.shared = true
	b.piece(_frame(style), top + Vector3(0, ROOF_BASE + 0.13, 0), Vector3(0.42, 0.25, 0.42), "rrrrrr", 0.045)
	b.piece("bronze", top + Vector3(0, ROOF_BASE + 0.11, 0), Vector3(0.455, 0.08, 0.455), "rrrrrr", 0.014)
	b.shared = false


## Cap over the line where two slopes meet, along x at the high side of a roof.
static func _ridge(b: Builder, style: String) -> void:
	var y := ROOF_BASE + ROOF_RISE
	for i in 6: # ridge tiles, bent over the edge
		for side: float in [-1.0, 1.0]:
			var turn := Basis(Vector3.RIGHT, side * (PITCH + 0.03))
			b.piece("tile_" + style, Vector3(-HALF + 0.5 * (i + 0.5), y + 0.055 + 0.004 * float(i % 2), 0) + turn * Vector3(0, 0, side * 0.14), Vector3(0.5, 0.05, 0.30),
					"%s%snr%s" % ["f" if i == 0 else "s", "f" if i == 5 else "s", "nr" if side > 0.0 else "rn"], 0.016, turn)
	b.piece(_frame(style), Vector3(0, y + 0.115, 0), Vector3(3.0, 0.13, 0.17), "ffnrrr", 0.03)
	for x: float in [-HALF, HALF]:
		_peak(b, style, Vector3(x, ROOF_RISE, 0))
	b.solid(Vector3(0, ROOF_BASE + ROOF_RISE, 0), Vector3(3.0, 0.1, 0.2))


## Closes the upright side of a roof. Heights are at x = -HALF and x = +HALF, +z is outside.
static func _gable(b: Builder, style: String, left: float, right: float) -> void:
	b.solid_wedge([Vector3(-HALF, 0, 0.08), Vector3(HALF, 0, 0.08), Vector3(HALF, 0, -0.08), Vector3(-HALF, 0, -0.08),
			Vector3(-HALF, left + 0.05, 0.08), Vector3(HALF, right + 0.05, 0.08), Vector3(HALF, right + 0.05, -0.08), Vector3(-HALF, left + 0.05, -0.08)])
	if left == right:
		_high_side(b, style)
		return
	var flip := Transform3D(Basis.from_scale(Vector3(1.0 if right > left else -1.0, 1, 1))) # made rising to the right
	var grade := ROOF_RISE / Grid.TILE
	var line := [Vector2(-HALF, ROOF_BASE - 0.05), Vector2(grade, -1.0).normalized()]
	if style == "wood":
		_planks(b, Rect2(-HALF, 0.05, HALF * 2.0, ROOF_RISE + 0.05), flip, 0.11, line)
		b.extrude("beam", PackedVector2Array([Vector2(-HALF, -0.05), Vector2(HALF, -0.05), Vector2(HALF, 0.13), Vector2(-HALF, 0.13)]), 0.21, flip, "nfrf", "rr", 0.022)
		b.extrude("beam", PackedVector2Array([Vector2(HALF - 0.11, 0.12), Vector2(HALF, 0.12), Vector2(HALF, ROOF_RISE), Vector2(HALF - 0.11, ROOF_RISE - 0.055)]), 0.19, flip, "nfnr", "rr", 0.022, Vector3.UP)
		var foot := Vector2(HALF - 0.10, 0.20)
		var head := Vector2(0.62, (0.62 + HALF) * grade)
		var side := (head - foot).normalized().orthogonal() * 0.06
		b.extrude("beam", PackedVector2Array([foot - side, foot + side, head + side, head - side]), 0.17, flip, "nrnr", "rr", 0.02, Vector3(head.x - foot.x, head.y - foot.y, 0).normalized())
	else:
		_masonry(b, "ashlar", Rect2(-HALF, -0.05, HALF * 2.0, ROOF_RISE + 0.15), 0.23, flip, "nffn", "rr", 0.4, 0.92, line)
	# The board along the slope covers the ends of the tiles.
	var from := -HALF - EAVE * cos(PITCH) - 0.03
	var outline := PackedVector2Array()
	for p: Array in [[from, -0.13], [HALF, -0.13], [HALF, 0.17], [from, 0.17]]:
		outline.append(Vector2(p[0], (p[0] + HALF) * grade + ROOF_BASE + p[1]))
	var place := flip.translated_local(Vector3(0, 0, 0.105))
	b.extrude("beam", outline, 0.23, place, "rfrr", "rr", 0.03, Vector3(1, grade, 0).normalized())
	var end := PackedVector2Array()
	for p: Array in [[from - 0.015, -0.15], [from + 0.17, -0.15], [from + 0.17, 0.19], [from - 0.015, 0.19]]:
		end.append(Vector2(p[0], (p[0] + HALF) * grade + ROOF_BASE + p[1]))
	b.extrude("bronze", end, 0.26, place, "rrrr", "rr", 0.018)
	for x: float in [-0.55, 0.55]:
		b.stud("pale", place * Transform3D(Basis.IDENTITY, Vector3(x, (x + HALF) * grade + ROOF_BASE + 0.02, 0.113)), 0.07, 0.025)


## The tall side of a roof that has no second slope.
static func _high_side(b: Builder, style: String) -> void:
	var top := ROOF_RISE + ROOF_BASE
	if style == "wood":
		_planks(b, Rect2(-HALF, 0.10, HALF * 2.0, top - 0.10), Transform3D.IDENTITY, 0.11)
		b.piece("beam", Vector3(0, 0.04, 0), Vector3(3.0, 0.18, 0.21), "ffnrrr", 0.022)
		for side: float in [-1.0, 1.0]:
			_strut(b, "beam", Vector3(side * 1.42, 0.10, 0), Vector3(side * 0.10, top - 0.05, 0), 0.12, 0.17)
	else:
		_masonry(b, "ashlar", Rect2(-HALF, -0.05, HALF * 2.0, top + 0.05), 0.23, Transform3D.IDENTITY, "nfnf")
	b.piece("beam", Vector3(0, top + 0.06, 0.04), Vector3(3.0, 0.17, 0.34), "ffrrrr", 0.03)


# --- Sky --------------------------------------------------------------------

## Runs along z, with rails on both sides.
static func _bridge(b: Builder, style: String) -> void:
	const X := 1.38
	if style == "wood":
		for i in 10:
			b.piece("plank", Vector3(b.random(-0.015, 0.015), -0.045 - b.random(0.0, 0.006), -HALF + 0.3 * (i + 0.5)), Vector3(2.72, 0.09, 0.285), "ffrrrr", 0.018)
	else:
		_masonry(b, "paving", Rect2(-1.36, -HALF, 2.72, 3.0), 0.16, FLOOR_AT.translated_local(Vector3(0, 0, -0.08)), "ffff", "rr", 0.6, 1.2, [], 0.022)
	# Below each side a flat arch from one end to the other. z of the bridge is x of its outline.
	var turn := Basis(Vector3.BACK, Vector3.UP, Vector3.LEFT)
	var count := 4 if style == "wood" else 7
	for side: float in [-1.0, 1.0]:
		for i in count:
			var from := lerpf(-HALF, HALF, float(i) / count)
			var to := lerpf(-HALF, HALF, float(i + 1) / count)
			var key := style == "stone" and i == 3
			var low := [-0.25 - 0.22 * pow(absf(from) / HALF, 2.0), -0.25 - 0.22 * pow(absf(to) / HALF, 2.0)]
			b.extrude(_frame(style), PackedVector2Array([Vector2(from, low[0] - 0.03 * float(key)), Vector2(to, low[1] - 0.03 * float(key)), Vector2(to, -0.07), Vector2(from, -0.07)]),
					0.30 if key else 0.26, Transform3D(turn, Vector3(side * 1.22, 0, 0)), "r%sn%s" % ["f" if i == count - 1 else ("n" if style == "wood" else "s"), "f" if i == 0 else ("n" if style == "wood" else "s")], "rr", 0.026)
		for z: float in [-0.75, 0.75]:
			if style == "wood":
				b.piece("beam", Vector3(side * X, 0.33, z), Vector3(0.16, 1.26, 0.16), "rrfnrr", 0.024)
				b.piece("bronze", Vector3(side * X, 0.98, z), Vector3(0.20, 0.09, 0.20), "rrrrrr", 0.018)
				b.piece("bronze", Vector3(side * X, -0.12, z), Vector3(0.20, 0.10, 0.20), "rrrrrr", 0.014)
			else:
				b.piece("trim", Vector3(side * X, 0.36, z), Vector3(0.24, 1.10, 0.24), "rrfnrr", 0.032)
				b.piece("trim", Vector3(side * X, 0.95, z), Vector3(0.30, 0.12, 0.30), "rrrrrr", 0.03)
		b.piece("beam", Vector3(side * X, 0.84, 0), Vector3(0.10, 0.10, 3.0), "rrrrff", 0.024)
		b.piece("beam", Vector3(side * X, 0.44, 0), Vector3(0.075, 0.085, 3.0), "rrrrff", 0.02)
		b.solid(Vector3(side * 1.38, 0.45, 0), Vector3(0.12, 0.96, 3.0))
	b.solid(Vector3(0, -0.14, 0), Vector3(2.8, 0.28, 3.0))


static func _anchor_tower(b: Builder) -> void:
	b.whole = Tower.mesh()
	b.solid(Vector3(0, 0.28, 0), Vector3(2.1, 0.56, 2.1))
	b.solid(Vector3(0, 2.15, 0), Vector3(1.5, 3.2, 1.5))
	b.solid(Vector3(0, 4.4, 0), Vector3(1.0, 1.4, 1.0))


## See outer/gate_model.gd; the light in it comes from outer/gates.gd.
static func _skygate(b: Builder) -> void:
	var model := Gate.get_model(Gate.HOME)
	b.whole = model["mesh"]
	b.solids = model["solids"]


# --- Decoration -------------------------------------------------------------

static func _lamp(b: Builder) -> void:
	b.piece("trim", Vector3(0, 0.05, 0), Vector3(0.42, 0.16, 0.42), "rrnrrr", 0.035)
	b.piece("trim", Vector3(0, 0.17, 0), Vector3(0.28, 0.10, 0.28), "rrnrrr", 0.03)
	b.piece("beam", Vector3(0, 0.75, 0), Vector3(0.13, 1.08, 0.13), "rrnnrr", 0.026)
	b.piece("iron", Vector3(0, 0.34, 0), Vector3(0.16, 0.07, 0.16), "rrrrrr", 0.012)
	for i in 4: # struts under the lantern
		var way := Vector3(cos(i * PI * 0.5), 0, sin(i * PI * 0.5))
		_strut(b, "beam", Vector3(0, 1.02, 0) + way * 0.05, Vector3(0, 1.28, 0) + way * 0.15, 0.05, 0.05, "nnrrrr", way, 0.01)
	b.piece("iron", Vector3(0, 1.31, 0), Vector3(0.34, 0.06, 0.34), "rrrrrr", 0.016)
	for x: float in [-0.125, 0.125]:
		for z: float in [-0.125, 0.125]:
			b.piece("iron", Vector3(x, 1.55, z), Vector3(0.032, 0.44, 0.032), "rrnnrr", 0.007)
	b.piece("iron", Vector3(0, 1.55, 0), Vector3(0.275, 0.025, 0.275), "rrrrrr", 0.006)
	b.piece("bronze", Vector3(0, 1.785, 0), Vector3(0.38, 0.05, 0.38), "rrrrrr", 0.018)
	b.extrude("iron", PackedVector2Array([Vector2(-0.15, 0), Vector2(0.15, 0), Vector2(0.05, 0.10), Vector2(-0.05, 0.10)]), 0.30, Transform3D(Basis.IDENTITY, Vector3(0, 1.81, 0)), "nrrr", "rr", 0.05)
	b.gem("crystal", Vector3(0, 1.55, 0), 0.095, 0.38)
	b.solid(Vector3(0, 0.93, 0), Vector3(0.32, 1.86, 0.32))


static func _campfire(b: Builder) -> void:
	for i in 9:
		var angle := TAU * i / 9.0
		var turn := Basis(Vector3.UP, -angle + b.random(-0.2, 0.2)) * Basis(Vector3.BACK, b.random(-0.15, 0.15))
		b.piece("ashlar", Vector3(cos(angle) * 0.52, 0.08, sin(angle) * 0.52), Vector3(0.22, 0.24, 0.31) * b.random(0.85, 1.1), "rrnrrr", 0.06, turn)
	b.tube("ember", Vector3(0, -0.02, 0), Vector3(0, 0.05, 0), 0.38, 0.30, 12)
	for i in 5:
		var angle := TAU * i / 5.0 + 0.3
		var foot := Vector3(cos(angle), 0, sin(angle))
		_strut(b, "plank", foot * 0.42 + Vector3(0, 0.05, 0), foot * -0.06 + Vector3(0, 0.50, 0), 0.10, 0.10, "rrrrrr", Vector3.UP, 0.03)
	b.tube("flame", Vector3(0, 0.05, 0), Vector3(0, 0.95, 0), 0.26, 0.03, 14)
	b.tube("flame", Vector3(0.05, 0.05, 0.03), Vector3(0.03, 0.72, 0.02), 0.16, 0.02, 12)
	b.solid(Vector3(0, 0.15, 0), Vector3(1.1, 0.34, 1.1))


static func _crate(b: Builder) -> void:
	const S := 0.86
	for i in 4:
		var turn := Basis(Vector3.UP, PI * 0.5 * i)
		_planks_one_side(b, Transform3D(turn, turn * Vector3(0, S * 0.5, S * 0.5 - 0.06)), S - 0.16)
		_strut(b, "beam", turn * Vector3(-0.30, 0.13, S * 0.5 - 0.03), turn * Vector3(0.30, S - 0.13, S * 0.5 - 0.03), 0.10, 0.05, "nnrrrr", Vector3.UP, 0.012)
		for y: float in [0.055, S - 0.055]:
			b.piece("beam", turn * Vector3(0, y, S * 0.5 - 0.05), Vector3(S - 0.18, 0.11, 0.09), "nnrrrr", 0.014, turn)
		b.piece("beam", turn * Vector3(S * 0.5 - 0.055, S * 0.5, S * 0.5 - 0.055), Vector3(0.115, S, 0.115), "rrrrrr", 0.018, turn)
		for y: float in [0.06, S - 0.06]:
			b.piece("iron", turn * Vector3(S * 0.5 - 0.055, y, S * 0.5 - 0.055), Vector3(0.14, 0.13, 0.14), "rrrrrr", 0.014, turn)
	_planks_one_side(b, FLOOR_AT.translated_local(Vector3(0, 0, S - 0.045)), S - 0.16)
	b.solid(Vector3(0, S * 0.5, 0), Vector3.ONE * S)


## A square of boards seen from +z only.
static func _planks_one_side(b: Builder, at: Transform3D, size: float) -> void:
	for i in 4:
		b.piece("plank", at * Vector3(0, -size * 0.5 + size * 0.25 * (i + 0.5), 0), Vector3(size, size * 0.25, 0.05), "nnssnr", 0.012, at.basis)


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


# --- Researched parts -------------------------------------------------------
# In the style of the ancient builders: stone, bronze trim, glowing crystal.

## A stepped foot with a bronze edge.
static func _plinth(b: Builder, size: float, height := 0.22) -> void:
	b.box("stone_trim", Vector3(0, height * 0.5, 0), Vector3(size, height, size), 0.04)
	b.box("gold", Vector3(0, height + 0.02, 0), Vector3(size * 0.82, 0.05, size * 0.82), 0.015)


static func _claws(b: Builder, foot: Vector3, spread: float, height: float) -> void:
	for i in 4:
		var way := Vector3(cos(i * PI * 0.5 + PI * 0.25), 0, sin(i * PI * 0.5 + PI * 0.25))
		b.tube("gold", foot + way * spread * 0.6, foot + way * spread + Vector3.UP * height * 0.55, 0.045, 0.04, 6)
		b.tube("gold", foot + way * spread + Vector3.UP * height * 0.55, foot + way * spread * 0.5 + Vector3.UP * height, 0.04, 0.012, 6)


static func _arch(b: Builder, style: String) -> void:
	var stone := style == "stone"
	for side: float in [-1.0, 1.0]:
		b.solid(Vector3(side * (HALF - 0.17), WALL * 0.36, 0), Vector3(0.34, WALL * 0.72, 0.30))
	b.solid(Vector3(0, WALL - 0.12, 0), Vector3(HALF * 2.0, 0.24, 0.30))
	_plate(b, style)
	# The bow is part of a circle round `middle`; it starts on the pillars at `start`.
	const INNER := HALF - 0.34
	const START := 1.35
	const CROWN := 2.04
	const RADIUS := (INNER * INNER + (CROWN - START) * (CROWN - START)) / (2.0 * (CROWN - START))
	var middle := Vector2(0, CROWN - RADIUS)
	var from := asin((START - middle.y) / RADIUS)
	if stone:
		_bow(b, middle, RADIUS, 0.23, 0.32, from, PI - from, 9, "trim")
		var out := RADIUS + 0.20
		for side: float in [-1.0, 1.0]:
			var y := -0.02
			for i in 3: # pillar
				var h: float = [0.26, 0.56, 0.57][i]
				b.piece("trim" if i == 0 else "ashlar", Vector3(side * (HALF + INNER) * 0.5 - side * (0.02 if i == 0 else 0.0), y + h * 0.5, 0), Vector3(HALF - INNER + (0.04 if i == 0 else 0.0), h, 0.36 if i == 0 else 0.29),
						("rf" if side > 0.0 else "fr") + ("nr" if i == 0 else ("ns" if i == 1 else "ss")) + "rr", 0.03)
				y += h
			b.piece("trim", Vector3(side * (HALF + INNER) * 0.5 - side * 0.02, y - 0.05, 0), Vector3(HALF - INNER + 0.04, 0.12, 0.35), ("rf" if side > 0.0 else "fr") + "rrrr", 0.024)
			var xs := [HALF, 1.12, 0.74, 0.36, 0.0]
			for i in 4: # what is between bow and cornice
				var a: float = xs[i]
				var c: float = xs[i + 1]
				var ya := START if i == 0 else middle.y + sqrt(out * out - a * a)
				var yc := middle.y + sqrt(out * out - c * c)
				if i == 0:
					yc = minf(yc, 1.72)
				var points := PackedVector2Array([Vector2(side * a, ya), Vector2(side * a, WALL - 0.19), Vector2(side * c, WALL - 0.19), Vector2(side * c, minf(yc, WALL - 0.21))])
				if side > 0.0:
					b.extrude("ashlar", points, 0.23, Transform3D.IDENTITY, "fsss" if i == 0 else "ssss", "rr", 0.026)
				else:
					points.reverse()
					b.extrude("ashlar", points, 0.23, Transform3D.IDENTITY, "ssfs" if i == 0 else "ssss", "rr", 0.026)
		for side: float in [-1.0, 1.0]: # a little crystal in the keystone
			b.piece("bronze", Vector3(0, CROWN + 0.11, side * 0.185), Vector3(0.13, 0.13, 0.035), "rrrr" + ("nr" if side > 0.0 else "rn"), 0.012, Basis(Vector3.BACK, PI * 0.25))
			b.gem("crystal", Vector3(0, CROWN + 0.11, side * 0.205), 0.04, 0.15)
		return
	for side: float in [-1.0, 1.0]:
		b.piece("beam", Vector3(side * (HALF - 0.15), (WALL - 0.18) * 0.5, 0), Vector3(0.28, WALL - 0.16, 0.26), "rrnnrr", 0.03)
		b.piece("bronze", Vector3(side * (HALF - 0.15), START - 0.02, 0), Vector3(0.32, 0.12, 0.29), "rrrrrr", 0.018)
		_fitting(b, Vector2(side * 0.28, WALL - 0.10), Vector2(0.16, 0.235), 0.25)
	const PARTS := 8
	for i in PARTS: # bent braces that meet in the middle
		var a := Vector2.from_angle(lerpf(from, PI - from, float(i) / PARTS))
		var c := Vector2.from_angle(lerpf(from, PI - from, float(i + 1) / PARTS))
		b.extrude("beam", PackedVector2Array([middle + a * RADIUS, middle + a * (RADIUS + 0.17), middle + c * (RADIUS + 0.17), middle + c * RADIUS]), 0.19,
				Transform3D.IDENTITY, "nrnr", "rr", 0.026, Vector3((c - a).x, (c - a).y, 0).normalized())
		if i in [1, 3, 4, 6]:
			_studs(b, "pale", [middle + (a + c).normalized() * (RADIUS + 0.085)], 0.19, 0.05)
	for x: float in [-0.95, 0.95]: # and boards that fill the corners above them
		b.piece("beam", Vector3(x, 2.10, 0), Vector3(0.12, 0.42, 0.14), "rrnnrr", 0.02)


static func _planter(b: Builder, style: String) -> void:
	var stone := style == "stone"
	for i in 4:
		var turn := Basis(Vector3.UP, PI * 0.5 * i)
		var length := 1.2 if i % 2 == 0 else 0.56
		var out := 0.28 if i % 2 == 0 else 0.60
		var at := Transform3D(turn, turn * Vector3(0, 0.22, out - 0.045))
		if stone:
			_masonry(b, "ashlar", Rect2(-length * 0.5 + 0.06, -0.22, length - 0.12, 0.38), 0.09, at, "nnsn", "nr", 0.2, 0.42)
			b.piece("trim", at * Vector3(0, 0.205, -0.01), Vector3(length - 0.10, 0.09, 0.13), "nnrrrr", 0.022, turn)
			b.piece("trim", turn * Vector3(length * 0.5 - 0.05, 0.24, out - 0.05), Vector3(0.15, 0.48, 0.15), "rrnrrr", 0.03, turn)
		else:
			for k in 2:
				b.piece("plank", at * Vector3(0, -0.10 + 0.20 * k, 0), Vector3(length - 0.10, 0.20, 0.06), "nn%srnr" % ("r" if k == 0 else "s"), 0.014, turn)
			b.piece("beam", at * Vector3(0, 0.205, 0), Vector3(length - 0.08, 0.06, 0.10), "nnrrrr", 0.016, turn)
			b.piece("beam", turn * Vector3(length * 0.5 - 0.045, 0.235, out - 0.045), Vector3(0.12, 0.47, 0.12), "rrnrrr", 0.02, turn)
			b.piece("bronze", turn * Vector3(length * 0.5 - 0.045, 0.40, out - 0.045), Vector3(0.14, 0.06, 0.14), "rrrrrr", 0.012, turn)
	b.box("soil", Vector3(0, 0.34, 0), Vector3(1.08, 0.12, 0.44), 0.0)
	_flowers(b, 7, Vector2(0.44, 0.13), 0.40)
	b.solid(Vector3(0, 0.24, 0), Vector3(1.24, 0.48, 0.56))


static func _flowers(b: Builder, count: int, area: Vector2, height: float) -> void:
	for i in count:
		var at := Vector3(lerpf(-area.x, area.x, (i + 0.5) / count), height, b.random(-area.y, area.y))
		var tall := b.random(0.18, 0.40)
		b.tube("plant", at, at + Vector3.UP * tall, 0.016, 0.010, 5)
		for k in 3:
			var way := Vector3(cos(k * 2.1 + i), 0.5, sin(k * 2.1 + i))
			b.tube("plant", at + Vector3.UP * 0.02, at + way * 0.17, 0.035, 0.004, 4)
		b.gem("petal" if i % 2 == 0 else "violet", at + Vector3.UP * (tall + 0.04), 0.055, 0.12)


static func _pillar(b: Builder) -> void:
	b.piece("trim", Vector3(0, 0.09, 0), Vector3(0.74, 0.20, 0.74), "rrnrrr", 0.045)
	b.piece("trim", Vector3(0, 0.27, 0), Vector3(0.62, 0.18, 0.62), "rrnrrr", 0.045)
	b.piece("bronze", Vector3(0, 0.37, 0), Vector3(0.55, 0.05, 0.55), "rrrrrr", 0.014)
	var y := 0.38
	for i in 5: # a niche runs up through the middle stones, with crystal in it
		var h := 0.40
		if i in [1, 2, 3]:
			for x: float in [-1.0, 1.0]:
				for z: float in [-1.0, 1.0]:
					b.piece("ashlar", Vector3(x * 0.155, y + h * 0.5, z * 0.155), Vector3(0.19, h, 0.19), "rrssrr", 0.026)
		else:
			b.piece("ashlar", Vector3(0, y + h * 0.5, 0), Vector3(0.51, h, 0.51), "rrssrr", 0.04)
		y += h
	b.box("crystal", Vector3(0, 1.38, 0), Vector3(0.16, 1.2, 0.42), 0.0)
	b.box("crystal", Vector3(0, 1.38, 0), Vector3(0.42, 1.2, 0.16), 0.0)
	b.piece("bronze", Vector3(0, 0.80, 0), Vector3(0.56, 0.07, 0.56), "rrrrrr", 0.018)
	b.piece("bronze", Vector3(0, 1.96, 0), Vector3(0.56, 0.07, 0.56), "rrrrrr", 0.018)
	b.piece("trim", Vector3(0, 2.45, 0), Vector3(0.60, 0.16, 0.60), "rrrnrr", 0.05)
	b.piece("trim", Vector3(0, 2.64, 0), Vector3(0.74, 0.24, 0.74), "rrrrrr", 0.045)
	b.solid(Vector3(0, 1.38, 0), Vector3(0.66, 2.76, 0.66))


## The head is at -z.
static func _bed(b: Builder, style: String) -> void:
	var stone := style == "stone"
	const WIDE := 1.24
	const LONG := 2.14
	for z: float in [-1.0, 1.0]:
		var end := z * (LONG * 0.5 - 0.06)
		var high := 1.02 if z < 0.0 else 0.62
		for x: float in [-1.0, 1.0]:
			var post := Vector3(x * (WIDE * 0.5 - 0.06), high * 0.5, end)
			b.piece("trim" if stone else "beam", post, Vector3(0.15, high, 0.15), "rrnrrr", 0.026)
			b.piece("bronze", post + Vector3(0, high * 0.5 - 0.09, 0), Vector3(0.17, 0.05, 0.17), "rrrrrr", 0.012)
			b.gem("crystal" if stone else "ember", post + Vector3(0, high * 0.5 + 0.05, 0), 0.045, 0.12)
		if stone:
			b.piece("ashlar", Vector3(0, high * 0.5 - 0.02, end), Vector3(WIDE - 0.24, high - 0.10, 0.11), "nnnrrr", 0.03)
			b.piece("trim", Vector3(0, high - 0.05, end), Vector3(WIDE - 0.22, 0.10, 0.15), "nnrrrr", 0.024)
		else:
			for i in 5:
				b.piece("plank", Vector3(-0.42 + 0.21 * i, high * 0.5 - 0.02, end), Vector3(0.205, high - 0.14, 0.055), "ssrrrr", 0.012)
			b.piece("beam", Vector3(0, high - 0.07, end), Vector3(WIDE - 0.24, 0.11, 0.10), "nnrrrr", 0.02)
	for x: float in [-1.0, 1.0]:
		b.piece("trim" if stone else "beam", Vector3(x * (WIDE * 0.5 - 0.06), 0.25, 0), Vector3(0.11, 0.20, LONG - 0.26), "rrrrnn", 0.022)
	b.piece("plank", Vector3(0, 0.24, 0), Vector3(WIDE - 0.24, 0.08, LONG - 0.26), "nnrrnn", 0.01)
	b.box("linen", Vector3(0, 0.37, 0), Vector3(WIDE - 0.20, 0.19, LONG - 0.24), 0.06)
	b.box("linen", Vector3(0, 0.50, -0.70), Vector3(0.74, 0.17, 0.38), 0.075, Basis(Vector3.RIGHT, 0.18))
	b.box("blanket_blue" if stone else "blanket", Vector3(0, 0.405, 0.27), Vector3(WIDE - 0.10, 0.20, 1.38), 0.065)
	b.box("linen", Vector3(0, 0.425, -0.40), Vector3(WIDE - 0.09, 0.19, 0.17), 0.06) # the edge that is turned over
	b.solid(Vector3(0, 0.26, 0), Vector3(WIDE, 0.52, LONG))
	b.solid(Vector3(0, 0.51, -LONG * 0.5 + 0.06), Vector3(WIDE, 1.02, 0.15))


static func _vault(b: Builder) -> void:
	b.box("stone_trim", Vector3(0, 0.08, 0), Vector3(1.3, 0.16, 0.95), 0.03)
	b.box("stone", Vector3(0, 0.50, 0), Vector3(1.16, 0.70, 0.80), 0.05)
	for x: float in [-0.44, 0.44]:
		b.box("gold", Vector3(x, 0.52, 0), Vector3(0.10, 0.76, 0.86), 0.015)
	b.box("stone_trim", Vector3(0, 0.95, 0), Vector3(1.22, 0.20, 0.88), 0.06)
	b.gem("crystal", Vector3(0, 0.62, 0.42), 0.10, 0.26)
	b.box("gold", Vector3(0, 0.62, 0.40), Vector3(0.26, 0.30, 0.04), 0.012)
	b.solid(Vector3(0, 0.52, 0), Vector3(1.3, 1.06, 0.95))


static func _generator(b: Builder) -> void:
	_plinth(b, 1.3, 0.26)
	b.box("stone", Vector3(0, 0.46, 0), Vector3(0.86, 0.34, 0.86), 0.05)
	_claws(b, Vector3(0, 0.6, 0), 0.52, 1.25)
	b.gem("crystal", Vector3(0, 1.32, 0), 0.26, 1.15)
	for x: float in [-0.46, 0.46]:
		b.box("crystal", Vector3(x, 0.46, 0), Vector3(0.03, 0.12, 0.44), 0.0)
	b.solid(Vector3(0, 0.33, 0), Vector3(1.3, 0.66, 1.3))
	b.solid(Vector3(0, 1.3, 0), Vector3(0.8, 1.3, 0.8))


static func _relay(b: Builder) -> void:
	_plinth(b, 0.56, 0.18)
	b.box("stone", Vector3(0, 1.0, 0), Vector3(0.26, 1.6, 0.26), 0.04)
	b.box("crystal", Vector3(0, 1.0, 0), Vector3(0.06, 1.3, 0.28), 0.0)
	b.box("gold", Vector3(0, 1.82, 0), Vector3(0.36, 0.07, 0.36), 0.015)
	b.gem("crystal", Vector3(0, 2.2, 0), 0.12, 0.52)
	b.solid(Vector3(0, 1.1, 0), Vector3(0.42, 2.2, 0.42))


static func _energy_lamp(b: Builder) -> void:
	_plinth(b, 0.5, 0.16)
	b.tube("gold", Vector3(0, 0.2, 0), Vector3(0, 2.3, 0), 0.05, 0.035, 8)
	b.tube("gold", Vector3(0, 2.3, 0), Vector3(0.34, 2.62, 0), 0.035, 0.025, 8)
	b.tube("gold", Vector3(0.34, 2.62, 0), Vector3(0.62, 2.50, 0), 0.025, 0.02, 8)
	b.gem("crystal", Vector3(0.62, 2.16, 0), 0.15, 0.56)
	b.box("gold", Vector3(0.62, 2.46, 0), Vector3(0.24, 0.05, 0.24), 0.012)
	b.solid(Vector3(0, 1.2, 0), Vector3(0.36, 2.4, 0.36))


static func _battery(b: Builder) -> void:
	_plinth(b, 0.95, 0.2)
	for i in 3:
		b.box("stone_trim", Vector3(0, 0.36 + i * 0.36, 0), Vector3(0.66, 0.12, 0.66), 0.03)
		b.box("violet", Vector3(0, 0.54 + i * 0.36, 0), Vector3(0.48, 0.24, 0.48), 0.03)
	b.box("gold", Vector3(0, 1.45, 0), Vector3(0.72, 0.08, 0.72), 0.02)
	b.gem("violet", Vector3(0, 1.68, 0), 0.10, 0.34)
	b.solid(Vector3(0, 0.75, 0), Vector3(0.9, 1.5, 0.9))


static func _sun_leaf(b: Builder) -> void:
	_plinth(b, 0.9, 0.2)
	b.tube("gold", Vector3(0, 0.2, 0), Vector3(0, 1.6, 0), 0.09, 0.05, 8)
	for i in 6:
		var turn := Basis(Vector3.UP, TAU * i / 6.0) * Basis(Vector3.RIGHT, -0.5)
		b.box("violet" if i % 2 == 0 else "crystal", Vector3(0, 1.68, 0) + turn * Vector3(0, 0, 0.62), Vector3(0.42, 0.03, 0.86), 0.012, turn)
		b.box("gold", Vector3(0, 1.66, 0) + turn * Vector3(0, 0, 0.58), Vector3(0.05, 0.05, 1.0), 0.01, turn)
	b.gem("ember", Vector3(0, 1.82, 0), 0.13, 0.36)
	b.solid(Vector3(0, 0.9, 0), Vector3(0.5, 1.8, 0.5))
	b.solid(Vector3(0, 1.85, 0), Vector3(1.7, 0.4, 1.7))


static func _storm_rod(b: Builder) -> void:
	_plinth(b, 0.9, 0.3)
	b.box("stone", Vector3(0, 0.9, 0), Vector3(0.42, 1.2, 0.42), 0.05)
	b.tube("gold", Vector3(0, 1.5, 0), Vector3(0, 4.6, 0), 0.07, 0.03, 8)
	for i in 3:
		b.tube("gold", Vector3(0, 2.2 + i * 0.7, 0), Vector3(0, 2.26 + i * 0.7, 0), 0.30 - i * 0.06, -1.0, 12)
	for i in 3:
		var way := Vector3(cos(i * 2.094), 0, sin(i * 2.094))
		b.tube("gold", Vector3(0, 4.3, 0), Vector3(0, 5.1, 0) + way * 0.34, 0.035, 0.008, 6)
	b.gem("crystal", Vector3(0, 4.85, 0), 0.10, 0.44)
	b.solid(Vector3(0, 1.0, 0), Vector3(0.8, 2.0, 0.8))
	b.solid(Vector3(0, 3.2, 0), Vector3(0.3, 2.8, 0.3))


static func _garden_bed(b: Builder, style: String) -> void:
	var body := "stone_trim" if style == "stone" else "wood_beam"
	for side: float in [-1.0, 1.0]:
		b.box(body, Vector3(0, 0.16, side * 0.94), Vector3(2.0, 0.32, 0.12), 0.02)
		b.box(body, Vector3(side * 0.94, 0.16, 0), Vector3(0.12, 0.32, 1.78), 0.02)
	b.box("soil", Vector3(0, 0.16, 0), Vector3(1.8, 0.22, 1.8), 0.02)
	for z: float in [-0.55, 0.0, 0.55]:
		for i in 4:
			var at := Vector3(-0.62 + i * 0.41, 0.26, z + b.random(-0.06, 0.06))
			for k in 5:
				var way := Vector3(cos(k * 1.257 + i), 0.9, sin(k * 1.257 + i))
				b.tube("plant", at, at + way * b.random(0.18, 0.28), 0.05, 0.005, 4)
			b.gem("petal", at + Vector3(0.05, 0.24, 0.04), 0.055, 0.13)
	b.solid(Vector3(0, 0.16, 0), Vector3(2.0, 0.34, 2.0))


static func _crusher(b: Builder) -> void:
	b.box("stone_trim", Vector3(0, 0.14, 0), Vector3(1.5, 0.28, 1.1), 0.04)
	for x: float in [-0.56, 0.56]:
		b.box("stone", Vector3(x, 0.85, 0), Vector3(0.26, 1.2, 0.84), 0.05)
		b.box("gold", Vector3(x, 1.48, 0), Vector3(0.32, 0.08, 0.90), 0.02)
	for z: float in [-0.20, 0.20]:
		b.tube("metal", Vector3(-0.46, 0.95, z), Vector3(0.46, 0.95, z), 0.21, -1.0, 12)
		for i in 5:
			b.tube("gold", Vector3(-0.36 + i * 0.17, 0.95, z), Vector3(-0.32 + i * 0.17, 0.95, z), 0.235, -1.0, 8)
	b.wedge("metal", [Vector3(-0.42, 1.25, -0.26), Vector3(0.42, 1.25, -0.26), Vector3(0.42, 1.25, 0.26), Vector3(-0.42, 1.25, 0.26), Vector3(-0.44, 1.62, -0.5), Vector3(0.44, 1.62, -0.5), Vector3(0.44, 1.62, 0.5), Vector3(-0.44, 1.62, 0.5)])
	b.box("crystal", Vector3(0, 0.42, 0.40), Vector3(0.5, 0.14, 0.2), 0.03)
	b.solid(Vector3(0, 0.8, 0), Vector3(1.5, 1.6, 1.1))


static func _harvester(b: Builder) -> void:
	_plinth(b, 1.1, 0.24)
	b.box("stone", Vector3(0, 0.62, 0), Vector3(0.6, 0.7, 0.6), 0.05)
	b.tube("gold", Vector3(0, 0.95, 0), Vector3(0, 1.75, 0), 0.10, 0.08, 10)
	for i in 3:
		var way := Vector3(cos(i * 2.094), 0, sin(i * 2.094))
		b.tube("metal", Vector3(0, 1.6, 0), way * 0.75 + Vector3(0, 1.95, 0), 0.055, 0.045, 8)
		b.tube("metal", way * 0.75 + Vector3(0, 1.95, 0), way * 1.05 + Vector3(0, 1.2, 0), 0.045, 0.02, 8)
		b.gem("crystal", way * 1.05 + Vector3(0, 1.16, 0), 0.06, 0.24)
	b.gem("crystal", Vector3(0, 2.05, 0), 0.15, 0.5)
	b.solid(Vector3(0, 0.95, 0), Vector3(1.0, 1.9, 1.0))


static func _purifier(b: Builder) -> void:
	_plinth(b, 1.4, 0.24)
	for i in 8:
		var angle := TAU * i / 8.0
		b.box("stone", Vector3(cos(angle) * 0.5, 0.48, sin(angle) * 0.5), Vector3(0.20, 0.44, 0.40), 0.03, Basis(Vector3.UP, -angle))
	b.tube("crystal", Vector3(0, 0.40, 0), Vector3(0, 0.60, 0), 0.44, -1.0, 16)
	_claws(b, Vector3(0, 0.62, 0), 0.40, 1.1)
	b.gem("crystal", Vector3(0, 1.35, 0), 0.17, 0.7)
	for i in 4: # petals, as on the bloom of Grove
		var turn := Basis(Vector3.UP, PI * 0.5 * i) * Basis(Vector3.RIGHT, 0.7)
		b.box("petal", Vector3(0, 0.74, 0) + turn * Vector3(0, 0, 0.52), Vector3(0.34, 0.03, 0.5), 0.012, turn)
	b.solid(Vector3(0, 0.5, 0), Vector3(1.4, 1.0, 1.4))
	b.solid(Vector3(0, 1.4, 0), Vector3(0.6, 0.9, 0.6))


static func _wind_catcher(b: Builder) -> void:
	_plinth(b, 0.9, 0.24)
	b.box("stone", Vector3(0, 0.7, 0), Vector3(0.42, 0.9, 0.42), 0.05)
	b.tube("wood_beam", Vector3(0, 1.1, 0), Vector3(0, 3.6, 0), 0.11, 0.08, 10)
	b.box("gold", Vector3(0, 3.62, 0), Vector3(0.26, 0.24, 0.5), 0.04)
	b.solid(Vector3(0, 0.6, 0), Vector3(0.8, 1.2, 0.8))
	b.solid(Vector3(0, 2.4, 0), Vector3(0.3, 2.6, 0.3))


## Turned by energy.gd, faster in the wind.
static func _wind_wheel(b: Builder) -> void:
	b.tube("gold", Vector3(0, 0, -0.1), Vector3(0, 0, 0.16), 0.13, 0.07, 10)
	for i in 5:
		var turn := Basis(Vector3.BACK, TAU * i / 5.0)
		b.box("wood_beam", turn * Vector3(0, 0.62, 0), Vector3(0.06, 1.2, 0.05), 0.012, turn)
		b.box("crystal", turn * Vector3(0.17, 0.78, 0), Vector3(0.30, 0.82, 0.025), 0.0, turn * Basis(Vector3.UP, 0.35))


static func _crystal_bench(b: Builder) -> void:
	for x: float in [-0.72, 0.72]:
		b.box("stone", Vector3(x, 0.42, 0), Vector3(0.30, 0.84, 0.72), 0.04)
		b.box("crystal", Vector3(x, 0.46, 0.35), Vector3(0.10, 0.5, 0.05), 0.0)
	b.box("stone_trim", Vector3(0, 0.92, 0), Vector3(1.96, 0.16, 0.92), 0.04)
	b.box("gold", Vector3(0, 0.92, 0.45), Vector3(1.8, 0.07, 0.05), 0.012)
	b.box("wood", Vector3(0, 1.02, 0.05), Vector3(1.5, 0.05, 0.66), 0.012)
	b.box("stone", Vector3(0, 1.42, -0.38), Vector3(1.7, 0.86, 0.14), 0.03)
	b.gem("crystal", Vector3(0, 1.5, -0.28), 0.14, 0.5)
	b.box("metal", Vector3(0.52, 1.10, 0.1), Vector3(0.30, 0.10, 0.16), 0.02)
	b.tube("wood_beam", Vector3(-0.6, 1.08, 0.2), Vector3(-0.25, 1.08, 0.02), 0.025, 0.02, 6)
	b.solid(Vector3(0, 0.5, 0), Vector3(1.96, 1.0, 0.92))
	b.solid(Vector3(0, 1.42, -0.38), Vector3(1.7, 0.86, 0.14))


static func _lift(b: Builder) -> void:
	b.box("stone_trim", Vector3(0, 0.05, 0), Vector3(2.2, 0.10, 2.2), 0.03)
	b.box("gold", Vector3(0, 0.09, 0), Vector3(2.0, 0.05, 2.0), 0.02)
	b.box("stone", Vector3(0, 0.55, -1.22), Vector3(0.7, 1.1, 0.34), 0.04)
	b.box("crystal", Vector3(0, 0.6, -1.04), Vector3(0.14, 0.8, 0.05), 0.0)
	b.gem("crystal", Vector3(0, 1.4, -1.22), 0.12, 0.44)
	b.solid(Vector3(0, 0.05, 0), Vector3(2.2, 0.10, 2.2))
	b.solid(Vector3(0, 0.55, -1.22), Vector3(0.7, 1.1, 0.34))


## The platform itself, moved by energy.gd.
static func _lift_plate(b: Builder) -> void:
	b.box("stone", Vector3(0, 0.0, 0), Vector3(1.9, 0.16, 1.9), 0.04)
	b.box("gold", Vector3(0, 0.02, 0), Vector3(1.98, 0.07, 1.98), 0.02)
	b.box("crystal", Vector3(0, 0.082, 0), Vector3(0.5, 0.01, 0.5), 0.0, Basis(Vector3.UP, PI * 0.25))
	for x: float in [-0.6, 0.6]:
		for z: float in [-0.6, 0.6]:
			b.gem("crystal", Vector3(x, -0.22, z), 0.11, 0.36)
	b.solid(Vector3.ZERO, Vector3(1.9, 0.16, 1.9))
