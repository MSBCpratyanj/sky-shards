extends RefCounted
## Sporewood: mushrooms as large as trees with gills that shine, brackets on their stems, caps that throw one into the
## air, and what glows between them. See scripts/biomes/biomes.gd.

const Growth = preload("res://scripts/biomes/growth.gd")
const Props = preload("res://scripts/world/world_props.gd")
const MeshBuilder = preload("res://scripts/world/world_mesh.gd")

## The colours have no alpha here: that is how much a thing shines, see Growth.lit().
const SEED := 5100
const CYAN := Color(0.22, 0.95, 0.88, 0.0)
const VIOLET := Color(0.66, 0.42, 1.0, 0.0)
const GOLD := Color(1.0, 0.66, 0.28, 0.0)
const STEM := Color(0.62, 0.55, 0.62, 0.0)
## [cap, rim, gills] of each species
const PARASOLS := [[Color(0.34, 0.07, 0.24, 0.0), Color(0.66, 0.26, 0.42, 0.0), CYAN], [Color(0.05, 0.22, 0.31, 0.0), Color(0.20, 0.56, 0.56, 0.0), VIOLET], [Color(0.36, 0.20, 0.12, 0.0), Color(0.78, 0.58, 0.38, 0.0), CYAN]]
const BELLS := [[Color(0.19, 0.12, 0.42, 0.0), Color(0.50, 0.38, 0.78, 0.0), VIOLET], [Color(0.06, 0.28, 0.32, 0.0), Color(0.36, 0.70, 0.62, 0.0), CYAN]]
const TABLES := [[Color(0.52, 0.34, 0.22, 0.0), Color(0.90, 0.72, 0.50, 0.0), GOLD], [Color(0.24, 0.26, 0.44, 0.0), Color(0.58, 0.66, 0.82, 0.0), CYAN]]
const LOOKS := {
	"Stalkwood": ["crown", [Color(0.62, 0.32, 0.56), Color(0.28, 0.58, 0.62), Color(0.72, 0.54, 0.36)], 2.8],
	"Glowcap": ["crown", [Color(0.40, 1.0, 0.90), Color(0.76, 0.56, 1.0)], 1.2],
	"mushroom_parasol": ["crown", [Color(0.56, 0.26, 0.56), Color(0.22, 0.52, 0.58), Color(0.68, 0.50, 0.36)], 7.0],
	"mushroom_bell": ["crown", [Color(0.44, 0.36, 0.72), Color(0.28, 0.62, 0.62)], 4.0],
	"mushroom_table": ["crown", [Color(0.86, 0.68, 0.54), Color(0.58, 0.62, 0.78)], 5.0],
	"mushroom_bouncer": ["crown", [Color(1.0, 0.60, 0.36)], 2.0],
	"mushroom_log": ["stone", [Color(0.56, 0.48, 0.56)], 5.0],
}


static func kinds(_world: Node3D) -> Dictionary:
	var parasols: Array[Dictionary] = []
	for i in PARASOLS.size():
		parasols.append(Growth.versions(_parasol.bind(i), 2.4, [[Growth.pillar_shape(1.25, 14.0), Vector3(0, 7.0, 0)], [_parasol_top(i), Vector3.ZERO]], false, { "glow": PARASOLS[i][2], "glow_at": 6.5, "glow_reach": 17.0, "glow_power": 5.0 }))
	var bells: Array[Dictionary] = []
	for i in BELLS.size():
		bells.append(Growth.versions(_bell.bind(i), 1.5, [[Growth.pillar_shape(0.75, 9.0), Vector3(0, 4.5, 0)]], false, { "glow": BELLS[i][2], "glow_at": 4.0, "glow_reach": 10.0, "glow_power": 3.0 }))
	var tables: Array[Dictionary] = []
	for i in TABLES.size():
		tables.append(Growth.versions(_table.bind(i), 2.2, [[_table(i, 1).create_trimesh_shape(), Vector3.ZERO]], false, { "glow": TABLES[i][2], "glow_at": 4.0, "glow_reach": 12.0, "glow_power": 3.5 }))
	var stalks: Array[Dictionary] = []
	for i in 3:
		stalks.append(Growth.versions(_stalks.bind(i), 0.9, [[Growth.pillar_shape(0.5, 4.0), Vector3(0, 2.0, 0)]], true))
	var bouncer := Growth.pillar_shape(1.75, 1.30)
	var glowcaps: Array[Dictionary] = []
	for i in 2:
		glowcaps.append({ "near": _glowcap(i, 3), "distant": _glowcap(i, 1), "shapes": [[Growth.pillar_shape(0.5, 1.0), Vector3(0, 0.5, 0)]], "contact": 0.6, "seen": 260.0, "glow": [CYAN, VIOLET][i] })
	var look := Growth.stone("mushroom", "rock", Color(0.74, 0.80, 0.90, 0.0), 0.45, 0.62, 1.15)
	look.set_shader_parameter("cover_tint", Vector3(0.86, 0.60, 1.85))
	return {
		"mushroom_parasol": ["", "mushroom_parasol", parasols, 1, 1],
		"mushroom_bell": ["", "mushroom_bell", bells, 1, 1],
		"mushroom_table": ["", "mushroom_table", tables, 1, 1],
		"mushroom_stalks": ["wood", "Stalkwood", stalks, 4, 6],
		"mushroom_bouncer": ["", "mushroom_bouncer", [Growth.versions(_bouncer, 1.7, [[bouncer, Vector3(0, 0.65, 0)]], false, { "bounce": 9.0, "glow": GOLD, "glow_at": 0.7, "glow_reach": 5.0 })], 1, 1],
		"mushroom_glowcap": ["glowcap", "Glowcap", glowcaps, 1, 3],
		"mushroom_log": ["", "mushroom_log", [Growth.versions(_log, 2.0, [[_log(1).create_trimesh_shape(), Vector3.ZERO]], false)], 1, 1],
		"mushroom_cliff": ["", "", Growth.cliffs(SEED + 40, look), 1, 1],
	}


static func plants() -> Dictionary:
	return {
		"mushroom_lamps": Props.mushrooms(Color(0.20, 0.52, 0.56, 0.0), Growth.lit(CYAN, 1.0)),
		"mushroom_violets": Props.mushrooms(Color(0.50, 0.26, 0.62, 0.0), Growth.lit(VIOLET, 1.0)),
		"mushroom_threads": _threads(),
		"mushroom_cups": _cups(),
		"mushroom_fern": Props.fern(Color(0.10, 0.22, 0.36, 0.0), Color(0.34, 0.50, 0.72, 0.0)),
	}


# --- Materials ----------------------------------------------------------------

static func _skin() -> ShaderMaterial:
	return Growth.flesh("mushroom", "mycel", 0.27, 0.30, 0.42, 0.55, 0.30)


# --- Great mushrooms ------------------------------------------------------------

static func _rng(number: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED + number
	return rng


## A stem with a foot like a bulb. Returns where the cap sits.
static func _stem(b: MeshBuilder, points: Array, sizes: Array, detail: int, foot: Color, neck: Color) -> Vector3:
	var count: int = [3, 5, 8, 11][detail]
	var line := Growth.along(points, count)
	b.tube(line, Growth.radii(sizes, count), [5, 7, 10, 14][detail], foot, neck, 1.0, 0.05 if detail > 1 else 0.0)
	return line[-1]


## Brackets that grow on a stem like half plates.
static func _brackets(b: MeshBuilder, points: Array, sizes: Array, from: float, to: float, count: int, wide: float, color: Color, glow: Color, detail: int, rng: RandomNumberGenerator) -> void:
	var line := Growth.along(points, 20)
	var thick := Growth.radii(sizes, 20)
	var turn := rng.randf() * TAU
	for i in count:
		var t := lerpf(from, to, float(i) / maxf(count - 1, 1.0))
		var k := clampi(int(t * 20), 0, 20)
		var size := wide * rng.randf_range(0.65, 1.1) * (1.1 - t * 0.5)
		turn += rng.randf_range(0.8, 1.5)
		var at := line[k] + Vector3(cos(turn), 0, sin(turn)) * thick[k] * 0.85
		var place := Transform3D(Basis(Vector3(sin(turn), 0, -cos(turn)), rng.randf_range(0.05, 0.2)), at)
		Growth.lathe(b, place, [[0.0, -size * 0.10, Growth.lit(glow, 0.55), 0.8], [size * 0.85, -size * 0.10, Growth.lit(glow, 0.8), 1.0], [size, 0.0, color.lightened(0.35), 1.0], [size * 0.7, size * 0.16, color, 1.0], [0.0, size * 0.26, color.darkened(0.25), 0.9]],
				[5, 6, 9, 12][detail], 0.05, 3.0, turn)


## Warts on a cap: `height` gives the cap at a share of its radius.
static func _warts(b: MeshBuilder, at: Transform3D, radius: float, profile: Array, count: int, size: float, color: Color, detail: int, rng: RandomNumberGenerator) -> void:
	for i in count:
		var share := sqrt((i + 0.7) / count) * 0.92
		var angle := i * 2.39996 + rng.randf_range(-0.4, 0.4)
		var y := 0.0
		for k in range(1, profile.size()):
			if float(profile[k][0]) <= share * radius and float(profile[k - 1][0]) >= share * radius:
				y = lerpf(profile[k][1], profile[k - 1][1], inverse_lerp(float(profile[k][0]), float(profile[k - 1][0]), share * radius))
		var s := size * rng.randf_range(0.5, 1.2) * (1.15 - share * 0.5)
		var place := at * Transform3D(Basis(Vector3(-sin(angle), 0, cos(angle)), -share * 0.6), Vector3(cos(angle) * share * radius, y, sin(angle) * share * radius))
		Growth.lathe(b, place, [[s, -s * 0.2, color.darkened(0.2), 0.75], [s * 0.85, s * 0.18, color, 1.0], [0.0, s * 0.36, color.lightened(0.15), 1.0]], 9 if detail == 3 else 5, 0.10, 2.0, angle)


## The rows of a cap with gills below, from a list of [share of the radius, height as share, kind]: g gills, r rim, c cap.
static func _cap_rows(shape: Array, radius: float, colors: Array, glow: float, fold: float, detail: int) -> Array:
	var rows := []
	for i in shape.size():
		var part: Array = shape[i]
		if detail < 2 and part.size() > 3: # only from close by
			continue
		var color: Color
		var share: float = part[0]
		match part[2]:
			"g":
				color = Growth.lit((colors[2] as Color).darkened(0.35 * (1.0 - share)), glow * lerpf(1.0, 0.62, share))
			"r":
				color = Growth.lit((colors[1] as Color).lightened(0.10), 0.05)
			_:
				color = Growth.lit((colors[0] as Color).lerp(colors[1], smoothstep(0.45, 1.05, share)), 0.0)
		rows.append([share * radius, float(part[1]) * radius, color, 0.72 if part[2] == "g" and share < 0.3 else 1.0, fold * share if part[2] == "g" and share > 0.2 and share < 0.95 and detail > 1 else 0.0])
	return rows


const PARASOL := [[0.13, -0.02, "g"], [0.40, 0.045, "g"], [0.70, 0.01, "g"], [0.94, -0.12, "g"], [1.0, -0.13, "r"], [1.01, -0.07, "r", 0], [0.93, 0.07, "c"], [0.76, 0.21, "c", 0], [0.55, 0.32, "c"], [0.34, 0.385, "c", 0], [0.16, 0.45, "c"], [0.0, 0.48, "c"]]


static func _parasol_cap(i: int) -> Array:
	var radius: float = [7.4, 6.6, 7.9][i]
	var top := [Vector3(0.9, 13.6, 0.3), Vector3(-0.8, 15.2, 0.5), Vector3(0.4, 11.6, -0.9)][i] as Vector3
	return [radius, Transform3D(Basis(Vector3(top.z, 0, -top.x).normalized(), 0.10), top)]


## The tallest: a slender stem, a wide cap and a ring of skin below it.
static func _parasol(detail: int, i: int) -> ArrayMesh:
	var rng := _rng(i)
	var b := MeshBuilder.new()
	var cap := _parasol_cap(i)
	var radius: float = cap[0]
	var place: Transform3D = cap[1]
	var top := place.origin
	var colors: Array = PARASOLS[i]
	var points := [Vector3(0, -0.8, 0), Vector3(-top.x * 0.4, top.y * 0.12, 0), Vector3(-top.x * 0.7, top.y * 0.45, -top.z * 0.5), top + Vector3.UP * 0.4]
	var sizes := [2.1, 1.5, 1.0, 0.82, 0.95]
	var foot := STEM.lerp(colors[0], 0.55).darkened(0.35)
	_stem(b, points, sizes, detail, foot, STEM.lightened(0.15))
	if detail > 0:
		var skirt: Vector3 = Growth.along(points, 20)[15]
		Growth.lathe(b, Transform3D(place.basis, skirt), [[0.75, 0.35, STEM.darkened(0.3), 0.7], [1.9, -0.75, Growth.lit(STEM, 0.10), 1.0], [2.05, -0.80, STEM.lightened(0.2), 1.0], [1.5, 0.0, STEM, 1.0], [0.8, 0.55, STEM, 0.9]], [0, 8, 14, 20][detail], 0.10, 4.0, i)
		_brackets(b, points, sizes, 0.12, 0.42, [0, 3, 6, 6][detail], 1.25, (colors[1] as Color).darkened(0.25), colors[2], detail, rng)
	var rows := _cap_rows(PARASOL, radius, colors, 0.85, radius * 0.055, detail)
	Growth.lathe(b, place, rows, [9, 14, 32, 48][detail], 0.022, 3.0, i * 2.0)
	if detail > 0:
		_warts(b, place, radius, rows.slice(-7 if detail > 1 else -4), [0, 9, 18, 22][detail], radius * 0.075, (colors[1] as Color).lightened(0.35), detail, rng)
	if detail > 1: # threads that hang from the rim
		for k in 16 if detail == 3 else 8:
			var angle := TAU * k / (16.0 if detail == 3 else 8.0) + rng.randf_range(-0.15, 0.15)
			var from := place * Vector3(cos(angle) * radius * 0.96, -0.12 * radius, sin(angle) * radius * 0.96)
			var long := rng.randf_range(0.7, 2.6)
			b.tube(PackedVector3Array([from, from + Vector3.DOWN * long]), PackedFloat32Array([0.045, 0.02]), 3, Growth.lit(colors[2], 0.3), Growth.lit(colors[2], 0.9))
			b.ball(from + Vector3.DOWN * (long + 0.06), Vector3(0.10, 0.15, 0.10), 3, 5, Growth.lit(colors[2], 1.0), Growth.lit(colors[2], 1.0))
	return Growth.finish(b, _skin())


## One can land on a cap: a shape for its top alone.
static func _parasol_top(i: int) -> ConvexPolygonShape3D:
	var cap := _parasol_cap(i)
	var points := PackedVector3Array()
	for row: Array in PARASOL.slice(4):
		for s in 12 if float(row[0]) > 0.0 else 1:
			points.append((cap[1] as Transform3D) * (Vector3(cos(TAU * s / 12.0) * float(row[0]), float(row[1]), sin(TAU * s / 12.0) * float(row[0])) * float(cap[0])))
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	return shape


const BELL := [[0.22, 0.42, "g"], [0.60, 0.25, "g"], [0.90, -0.40, "g"], [1.0, -0.62, "r"], [1.04, -0.55, "r", 0], [0.98, -0.25, "c"], [0.88, 0.15, "c", 0], [0.72, 0.55, "c"], [0.50, 0.88, "c", 0], [0.24, 1.10, "c"], [0.10, 1.22, "c", 0], [0.0, 1.28, "c"]]


## High bells that lean on each other, two or three from one foot.
static func _bell(detail: int, i: int) -> ArrayMesh:
	var rng := _rng(10 + i)
	var b := MeshBuilder.new()
	var colors: Array = BELLS[i]
	for k in 3:
		var tall: float = [9.6, 6.4, 3.9][k] * rng.randf_range(0.92, 1.1)
		var angle := rng.randf() * TAU
		var out := Vector3(cos(angle), 0, sin(angle)) * (0.0 if k == 0 else 1.0)
		var top := out * tall * 0.30 + Vector3(0.3, tall, 0.1)
		var points := [out * 0.4 + Vector3.DOWN * 0.6, out * tall * 0.16 + Vector3(-0.3, tall * 0.35, 0.2), top]
		var thick := tall * 0.062
		_stem(b, points, [thick * 1.9, thick * 1.1, thick * 0.8], maxi(detail - (1 if k > 0 else 0), 0), STEM.lerp(colors[0], 0.5), STEM)
		var radius := tall * [0.27, 0.30, 0.33][k] as float
		var lean := (top - (points[1] as Vector3)).normalized()
		var place := Transform3D(Basis(Quaternion(Vector3.UP, lean.lerp(Vector3.UP, 0.4).normalized())), top - lean * radius * 0.35)
		var rows := _cap_rows(BELL, radius, colors, 0.8, radius * 0.07, detail)
		Growth.lathe(b, place, rows, [7, 10, 20, 28][detail], 0.05, 4.0, k * 2.0 + i)
		if detail > 1: # a fringe of drops
			for s in 12 if k == 0 else 7:
				var turn := TAU * s / (12.0 if k == 0 else 7.0)
				var at := place * Vector3(cos(turn) * radius * 0.97, -0.66 * radius, sin(turn) * radius * 0.97)
				b.ball(at, Vector3(0.09, 0.17, 0.09) * (0.7 + tall * 0.05), 3, 5, Growth.lit(colors[2], 0.9), Growth.lit(colors[2], 1.0))
	return Growth.finish(b, _skin())


const TABLE := [[0.24, -0.50, "g"], [0.55, -0.26, "g"], [0.90, -0.06, "g"], [1.0, 0.0, "r"], [1.02, 0.06, "r", 0], [0.94, 0.10, "c"], [0.70, 0.075, "c", 0], [0.35, 0.03, "c"], [0.0, 0.015, "c"]]


## A flat one like a table, which one can stand on.
static func _table(detail: int, i: int) -> ArrayMesh:
	var rng := _rng(20 + i)
	var b := MeshBuilder.new()
	var colors: Array = TABLES[i]
	var tall: float = [7.6, 6.2][i]
	var points := [Vector3(0, -0.8, 0), Vector3(0.25, tall * 0.3, 0.1), Vector3(0, tall * 0.72, 0)]
	var sizes := [2.2, 1.45, 1.35]
	_stem(b, points, sizes, detail, STEM.lerp(colors[0], 0.6).darkened(0.2), STEM)
	if detail > 0:
		_brackets(b, points, sizes, 0.1, 0.8, [0, 3, 7, 7][detail], 1.1, colors[0], colors[2], detail, rng)
	Growth.lathe(b, Transform3D(Basis.IDENTITY, Vector3(0, tall, 0)), _cap_rows(TABLE, 5.4, colors, 0.75, 0.32, detail), [8, 14, 30, 52][detail], 0.02, 3.0, i)
	return Growth.finish(b, _skin())


## A few stems from one foot, each with a cap of its own: the wood of this isle.
static func _stalks(detail: int, i: int) -> ArrayMesh:
	var rng := _rng(30 + i)
	var b := MeshBuilder.new()
	var colors: Array = [[Color(0.42, 0.10, 0.30, 0.0), Color(0.76, 0.36, 0.52, 0.0), CYAN], [Color(0.07, 0.30, 0.38, 0.0), Color(0.32, 0.68, 0.64, 0.0), VIOLET], [Color(0.44, 0.24, 0.12, 0.0), Color(0.86, 0.66, 0.42, 0.0), CYAN]][i]
	var turn := rng.randf() * TAU
	for k in 4:
		var tall: float = [4.4, 3.2, 2.4, 1.5][k] * rng.randf_range(0.9, 1.15)
		var angle := turn + k * 2.2 + rng.randf_range(-0.3, 0.3)
		var out := Vector3(cos(angle), 0, sin(angle)) * (0.35 if k == 0 else 1.0)
		var points := [out * 0.22 + Vector3.DOWN * 0.4, out * tall * 0.24 + Vector3.UP * tall * 0.4, out * tall * 0.34 + Vector3.UP * tall]
		var thick := 0.10 + tall * 0.045
		_stem(b, points, [thick * 1.8, thick, thick * 0.8], detail if k == 0 else maxi(detail - 1, 0), STEM.lerp(colors[0], 0.5).darkened(0.1), STEM)
		var radius := (0.52 + tall * 0.27) * rng.randf_range(0.9, 1.1)
		var place := Transform3D(Basis(Vector3(out.z, 0, -out.x).normalized(), 0.16), points[2])
		var rows := _cap_rows(PARASOL, radius, colors, 0.6, radius * 0.07, detail)
		Growth.lathe(b, place, rows, [6, 9, 12, 24][detail], 0.03, 3.0, k + i)
		if detail > 1:
			_warts(b, place, radius, rows.slice(-7), 7 if detail == 3 else 5, radius * 0.11, (colors[1] as Color).lightened(0.4), detail, rng)
	return Growth.finish(b, _skin())


## Round and springy: whoever lands on it is thrown up.
static func _bouncer(detail: int) -> ArrayMesh:
	var b := MeshBuilder.new()
	var colors := [Color(0.86, 0.26, 0.10, 0.0), Color(1.0, 0.60, 0.26, 0.0), GOLD]
	_stem(b, [Vector3(0, -0.5, 0), Vector3(0, 0.3, 0), Vector3(0, 0.8, 0)], [1.15, 0.85, 0.95], detail, STEM.darkened(0.2), STEM)
	var shape := [[0.40, -0.18, "g"], [0.72, -0.20, "g"], [0.92, -0.18, "g"], [1.03, -0.02, "r"], [1.04, 0.10, "c", 0], [0.94, 0.26, "c"], [0.74, 0.38, "c", 0], [0.45, 0.45, "c"], [0.0, 0.47, "c"]]
	var rows := _cap_rows(shape, 1.8, colors, 0.9, 0.14, detail)
	Growth.lathe(b, Transform3D(Basis.IDENTITY, Vector3(0, 0.52, 0)), rows, [8, 12, 24, 40][detail], 0.015, 3.0, 1.0)
	if detail > 0:
		var rng := _rng(39)
		_warts(b, Transform3D(Basis.IDENTITY, Vector3(0, 0.52, 0)), 1.8, rows.slice(-5 if detail > 1 else -3), 13, 0.20, Color(1.0, 0.93, 0.76, 0.12), detail, rng)
	return Growth.finish(b, _skin())


## A clump of bulbs full of light, on short stems: the thing to gather here.
static func _glowcap(i: int, detail: int) -> ArrayMesh:
	var rng := _rng(50 + i)
	var b := MeshBuilder.new()
	var glow: Color = [CYAN, VIOLET][i]
	for k in 7:
		var angle := k * 2.4 + rng.randf_range(-0.2, 0.2)
		var away := 0.0 if k == 0 else rng.randf_range(0.28, 0.62)
		var out := Vector3(cos(angle), 0, sin(angle))
		var tall := (1.25 if k == 0 else rng.randf_range(0.35, 0.95))
		var top := out * away * 1.35 + Vector3.UP * tall
		_stem(b, [out * away * 0.7 + Vector3.DOWN * 0.15, out * away * 0.9 + Vector3.UP * tall * 0.5, top], [0.11, 0.065, 0.055], mini(detail, 2) - 1, STEM.darkened(0.25), Growth.lit(STEM, 0.15))
		var r := 0.17 + tall * 0.17
		var rows := [[0.0, -0.12 * r, Growth.lit(glow, 1.0), 1.0], [r * 0.80, -0.22 * r, Growth.lit(glow, 1.0), 1.0], [r, 0.0, Growth.lit(glow.lightened(0.25), 0.75), 1.0], [r * 0.93, 0.42 * r, Growth.lit(glow.lightened(0.1), 0.60), 1.0], [r * 0.58, 0.82 * r, Growth.lit(glow.darkened(0.12), 0.5), 1.0], [0.0, 1.0 * r, Growth.lit(glow.darkened(0.2), 0.45), 1.0]]
		Growth.lathe(b, Transform3D(Basis(Vector3(out.z, 0, -out.x), 0.2 if k > 0 else 0.0), top), rows, 14 if detail == 3 else 7, 0.0)
	return Growth.finish(b, _skin())


## A giant that fell long ago. It lies along x, is hollow, and one can walk through it.
static func _log(detail: int) -> ArrayMesh:
	var rng := _rng(60)
	var b := MeshBuilder.new()
	const LONG := 13.0
	var rows: int = [4, 8, 14, 20][detail]
	var sides: int = [7, 10, 16, 24][detail]
	var noise := FastNoiseLite.new()
	noise.seed = SEED
	noise.frequency = 0.22
	var out_color := STEM.lerp(Color(0.40, 0.24, 0.42, 0.0), 0.62)
	for inner: bool in [false, true]:
		var first := b.verts.size()
		for r in rows + 1:
			var t := float(r) / rows
			var x := lerpf(-LONG, LONG, t)
			var middle := Vector3(x, 1.35 + sin(t * PI) * 0.25, sin(t * 4.0) * 0.9)
			for s in sides + 1:
				var angle := TAU * (s % sides) / sides
				var way := Vector3(0, sin(angle), cos(angle))
				var ragged := noise.get_noise_2d(way.y * 9.0, way.z * 9.0 + t * 4.0) * (3.2 if r in [0, rows] else 0.0)
				var size := (3.5 - t * 0.45) * (1.0 + noise.get_noise_3d(x * 0.8, way.y * 3.0, way.z * 3.0) * 0.16) - (0.55 if inner else 0.0)
				var color := out_color if not inner else Color(0.70, 0.50, 0.56, 0.05)
				b.add(middle + way * size + Vector3.RIGHT * ragged, way, color.darkened(0.25 * noise.get_noise_2d(x * 2.0, angle * 3.0) + 0.1), Vector2.ZERO, Vector2(0.0, 0.62 if inner else 1.0))
			if r > 0:
				if inner:
					b.join_rows(first + (r - 1) * (sides + 1), first + r * (sides + 1), sides)
				else:
					b.join_rows(first + r * (sides + 1), first + (r - 1) * (sides + 1), sides)
	if detail > 0: # small ones grow on it in rows
		for k in [0, 8, 26, 34][detail]:
			var x := rng.randf_range(-LONG * 0.9, LONG * 0.9)
			var angle := rng.randf_range(0.35, 2.75)
			var way := Vector3(0, sin(angle), cos(angle))
			var at := Vector3(x, 1.45, sin((x / LONG * 0.5 + 0.5) * 4.0) * 0.9) + way * 3.2
			var size := rng.randf_range(0.35, 1.0)
			var glow: Color = CYAN if k % 3 else VIOLET
			var tint := Color(0.92, 0.62, 0.44, 0.0) if k % 4 == 0 else Color(0.62, 0.40, 0.70, 0.0)
			Growth.lathe(b, Transform3D(Basis(Vector3.RIGHT, 0.0), at), [[0.0, -size * 0.12, Growth.lit(glow, 0.7), 0.9], [size * 0.9, -size * 0.12, Growth.lit(glow, 0.9), 1.0], [size, 0.0, tint.lightened(0.3), 1.0], [size * 0.7, size * 0.15, tint, 1.0], [0.0, size * 0.24, tint.darkened(0.2), 1.0]], 8 if detail > 1 else 5, 0.05, 3.0, x)
	return Growth.finish(b, Growth.flesh("mushroom_log", "bark", 0.22, 0.75, 0.42, 0.2, 0.05))


# --- Small plants ----------------------------------------------------------------

## Threads that stand up from the ground with a light on each tip.
static func _threads() -> ArrayMesh:
	var rng := _rng(70)
	var b := MeshBuilder.new()
	for i in 9:
		var angle := i * 2.4
		var out := Vector3(cos(angle), 0, sin(angle))
		var foot := out * rng.randf_range(0.03, 0.30)
		var tip := foot + out * rng.randf_range(0.02, 0.22) + Vector3.UP * rng.randf_range(0.28, 0.85)
		var glow := Growth.lit(CYAN if i % 3 else VIOLET, 1.0)
		b.leaf(foot, (tip - foot).normalized(), out, foot.distance_to(tip), 0.028, Color(0.30, 0.62, 0.66, 0.15), (out + Vector3.UP).normalized(), 0.02, 1.0)
		b.ball(tip, Vector3.ONE * rng.randf_range(0.022, 0.042), 2, 4, glow, glow)
	return Props._plant(b)


## Cups like little bowls with light in them.
static func _cups() -> ArrayMesh:
	var rng := _rng(71)
	var b := MeshBuilder.new()
	for i in 4:
		var angle := i * 2.2
		var r := rng.randf_range(0.05, 0.11)
		var at := Vector3(cos(angle), 0, sin(angle)) * (0.0 if i == 0 else 0.16) + Vector3.UP * r * 0.2
		var tint := Color(0.86, 0.36, 0.42, 0.0)
		Growth.lathe(b, Transform3D(Basis.IDENTITY, at), [[r * 0.25, -r * 0.3, tint.darkened(0.4), 0.7], [r * 0.8, r * 0.35, tint, 1.0], [r, r * 0.9, tint.lightened(0.3), 1.0], [r * 0.82, r * 0.75, Color(1.0, 0.62, 0.42, 0.35), 1.0], [r * 0.4, r * 0.25, Color(1.0, 0.72, 0.36, 0.8), 0.9], [0.0, r * 0.12, Color(1.0, 0.80, 0.42, 0.9), 0.9]], 8, 0.05, 3.0, angle)
	return Props._plant(b)
