extends RefCounted
## The Risen Reef: corals as large as trees, shells one can walk around, worn arches and sea stacks, trees of kelp, and
## what grows on the sand and in the lagoons. See scripts/biomes/biomes.gd.

const Growth = preload("res://scripts/biomes/growth.gd")
const Props = preload("res://scripts/world/world_props.gd")
const MeshBuilder = preload("res://scripts/world/world_mesh.gd")

## The colours have no alpha here: that is how much a thing shines, see Growth.lit().
const SEED := 6200
const RED := Color(0.74, 0.12, 0.10, 0.0)
const ORANGE := Color(0.90, 0.36, 0.08, 0.0)
const MAGENTA := Color(0.62, 0.08, 0.34, 0.0)
const VIOLET := Color(0.32, 0.13, 0.56, 0.0)
const YELLOW := Color(0.88, 0.62, 0.12, 0.0)
const TEAL := Color(0.05, 0.46, 0.46, 0.0)
const CREAM := Color(0.96, 0.84, 0.70, 0.0)
const ROSE := Color(0.90, 0.46, 0.46, 0.0)
const PEARL := Color(1.0, 0.88, 0.94, 0.0)
const LOOKS := {
	"Kelpwood": ["crown", [Color(0.42, 0.56, 0.22), Color(0.56, 0.60, 0.24), Color(0.30, 0.52, 0.34)], 2.4],
	"Pearl Shell": ["crystal", [Color(1.0, 0.88, 0.94)], 1.6],
	"Reefstone": ["stone", [Color(0.94, 0.86, 0.76), Color(0.90, 0.76, 0.72)], 1.3],
	"coral_branch": ["crown", [Color(0.92, 0.30, 0.24), Color(0.98, 0.54, 0.20), Color(0.84, 0.24, 0.52)], 3.2],
	"coral_fan": ["crown", [Color(0.56, 0.34, 0.82), Color(0.96, 0.76, 0.28)], 3.0],
	"coral_brain": ["stone", [Color(0.90, 0.72, 0.34), Color(0.40, 0.72, 0.66), Color(0.88, 0.58, 0.60)], 2.6],
	"coral_tube": ["crystal", [Color(0.62, 0.40, 0.86), Color(0.98, 0.66, 0.24)], 2.6],
	"coral_table": ["crown", [Color(0.36, 0.70, 0.66), Color(0.92, 0.56, 0.56)], 4.0],
	"coral_arch": ["stone", [Color(0.92, 0.84, 0.74)], 6.0],
	"coral_stack": ["stone", [Color(0.92, 0.84, 0.74)], 4.0],
	"coral_conch": ["stone", [Color(1.0, 0.84, 0.76)], 3.4],
}


static func kinds(_world: Node3D) -> Dictionary:
	var branches: Array[Dictionary] = []
	for i in 3:
		branches.append(Growth.versions(_branch.bind(i), 1.6, [[Growth.pillar_shape(1.1, 3.0), Vector3(0, 1.5, 0)]], false))
	var fans: Array[Dictionary] = []
	for i in 2:
		var plate := BoxShape3D.new()
		plate.size = Vector3(4.4, 5.0, 0.5)
		fans.append(Growth.versions(_fan.bind(i), 1.0, [[plate, Vector3(0, 2.5, 0)]], false))
	var brains: Array[Dictionary] = []
	for i in 3:
		brains.append(Growth.versions(_brain.bind(i), 2.3, [[_brain(1, i).create_convex_shape(), Vector3.ZERO]], false))
	var tubes: Array[Dictionary] = []
	for i in 2:
		tubes.append(Growth.versions(_tubes.bind(i), 1.8, [[Growth.pillar_shape(1.7, 5.0), Vector3(0, 2.5, 0)]], false, { "glow": [Color(0.72, 0.42, 1.0, 0.0), Color(1.0, 0.62, 0.24, 0.0)][i], "glow_at": 5.5, "glow_reach": 9.0, "glow_power": 2.4 }))
	var tables: Array[Dictionary] = []
	for i in 2:
		tables.append(Growth.versions(_table.bind(i), 1.7, [[_table(1, i).create_trimesh_shape(), Vector3.ZERO]], false))
	var kelps: Array[Dictionary] = []
	for i in 3:
		kelps.append(Growth.versions(_kelp.bind(i), 0.7, [[Growth.pillar_shape(0.35, 5.0), Vector3(0, 2.5, 0)]], true))
	var clams: Array[Dictionary] = [{ "near": _clam(3), "distant": _clam(1), "seen": 300.0, "contact": 1.3, "glow": PEARL, "shapes": [[_clam(1).create_convex_shape(), Vector3.ZERO]] }]
	var arches: Array[Dictionary] = []
	var stacks: Array[Dictionary] = []
	var stones: Array[Dictionary] = []
	for i in 2:
		arches.append(Growth.versions(_arch.bind(i), 2.6, [[_arch(1, i).create_trimesh_shape(), Vector3.ZERO]], false))
		stacks.append(Growth.versions(_stack.bind(i), 2.8, [[_stack(1, i).create_trimesh_shape(), Vector3.ZERO]], false))
		var rock := Growth.in_stone(Props.boulder(1.15, SEED + 60 + i, 8), _reef())
		stones.append({ "near": rock, "distant": Growth.in_stone(Props.boulder(1.15, SEED + 60 + i, 4, 1), _reef()), "shapes": [[rock.create_convex_shape(), Vector3.ZERO]], "contact": 1.2, "seen": 260.0 })
	return {
		"coral_branch": ["", "coral_branch", branches, 1, 1],
		"coral_fan": ["", "coral_fan", fans, 1, 1],
		"coral_brain": ["", "coral_brain", brains, 1, 1],
		"coral_tube": ["", "coral_tube", tubes, 1, 1],
		"coral_table": ["", "coral_table", tables, 1, 1],
		"coral_kelp": ["wood", "Kelpwood", kelps, 3, 5],
		"coral_clam": ["pearl", "Pearl Shell", clams, 1, 1],
		"coral_conch": ["", "coral_conch", [Growth.versions(_conch, 2.6, [[_conch(1).create_trimesh_shape(), Vector3.ZERO]], false)], 1, 1],
		"coral_arch": ["", "coral_arch", arches, 1, 1],
		"coral_stack": ["", "coral_stack", stacks, 1, 1],
		"coral_stone": ["stone", "Reefstone", stones, 3, 5],
		"coral_cliff": ["", "", Growth.cliffs(SEED + 40, _reef()), 1, 1],
	}


static func plants() -> Dictionary:
	return {
		"coral_anemone": _anemone(Color(0.86, 0.30, 0.46, 0.0), Color(1.0, 0.72, 0.62, 0.0)),
		"coral_anemone_blue": _anemone(Color(0.22, 0.40, 0.72, 0.0), Color(0.46, 1.0, 0.92, 0.0)),
		"coral_finger": _finger(ORANGE, YELLOW),
		"coral_finger_rose": _finger(MAGENTA, ROSE),
		"coral_star": _star(),
		"coral_seagrass": _seagrass(),
		"coral_snail": _snail(),
	}


# --- Materials ----------------------------------------------------------------

static func _flesh() -> ShaderMaterial:
	return Growth.flesh("coral", "reefrock", 0.75, 0.62, 0.62, 0.35, 0.15)


## Branches come with fibres like wood; corals have none.
static func _grown(b: MeshBuilder) -> ArrayMesh:
	for v in b.uv2s.size():
		b.uv2s[v].x = 1.0
	return Growth.finish(b, _flesh())


static func _shell() -> ShaderMaterial:
	return Growth.flesh("coral_shell", "reefsand", 0.45, 0.45, 0.76, 0.35, 0.85)


static func _reef() -> ShaderMaterial:
	return Growth.stone("coral", "reefrock", Color(1.0, 0.84, 0.70, 0.0), 0.30, 0.0, 1.12)


static func _rng(number: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED + number
	return rng


# --- Corals -------------------------------------------------------------------

## Branches that fork again and again, like antlers. The tips are pale.
static func _branch(detail: int, i: int) -> ArrayMesh:
	var b := MeshBuilder.new()
	var color: Color = [RED, ORANGE, MAGENTA][i]
	var rng := _rng(i)
	var turn := rng.randf() * TAU
	for k in 6:
		var angle := turn + TAU * k / 6.0 + rng.randf_range(-0.3, 0.3)
		var lean := 0.10 if k == 0 else rng.randf_range(0.35, 0.75)
		var way := Vector3(cos(angle) * lean, 1.0, sin(angle) * lean).normalized()
		_fork(b, way * -0.3 + Vector3(cos(angle), 0, sin(angle)) * 0.25, way, rng.randf_range(1.5, 2.2), 0.34, 0, [2, 2, 3, 3][detail], detail, color, hash([i, k]))
	return _grown(b)


static func _fork(b: MeshBuilder, from: Vector3, way: Vector3, long: float, thick: float, level: int, most: int, detail: int, color: Color, key: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = key
	var bend := Vector3(rng.randf_range(-1, 1), 0.7, rng.randf_range(-1, 1)) * 0.22
	var to := from + (way + bend).normalized() * long
	var last := level >= most - 1
	var low := color.darkened(0.30 - level * 0.10)
	var high := color.lerp(CREAM, 0.12 + 0.20 * level)
	var end := thick * (0.72 if not last else 0.55)
	if detail == 0:
		thick *= 1.7
		end *= 1.9
	var middle := from.lerp(to, 0.5) - bend * long * 0.25
	b.tube(PackedVector3Array([from, middle, to] if detail > 1 else [from, to]), PackedFloat32Array([thick, thick * 0.84, end] if detail > 1 else [thick, end]), [3, 4, 5, 8][detail], low, high, 1.0, 0.05 if detail == 3 else 0.0)
	if last:
		if detail > 0: # a round tip
			b.ball(to, Vector3.ONE * end * 1.12, 3 if detail > 1 else 2, [3, 4, 5, 8][detail], Growth.lit(CREAM.lerp(color, 0.25), 0.75), high)
		return
	for k in 3 if level > 0 or rng.randf() < 0.4 else 2:
		var side := way.cross(Vector3(cos(k * 2.1 + rng.randf()), 0.2, sin(k * 2.1 + rng.randf()))).normalized()
		var next := (way * 0.8 + side * rng.randf_range(0.55, 0.95) + Vector3.UP * 0.35).normalized()
		_fork(b, to - way * thick * 0.3, next, long * rng.randf_range(0.62, 0.84), end, level + 1, most, detail, color, hash([key, k]))


## A sheet like a fan, with ribs that fork, across x. Seen from both sides.
static func _fan(detail: int, i: int) -> ArrayMesh:
	var b := MeshBuilder.new()
	var rng := _rng(10 + i)
	var color: Color = [VIOLET, YELLOW][i]
	var pale: Color = [Color(0.72, 0.44, 0.90, 0.0), Color(1.0, 0.88, 0.48, 0.0)][i]
	var columns: int = [5, 10, 20, 32][detail]
	var rows: int = [2, 4, 7, 10][detail]
	var size := func(turn: float) -> float: # how far it reaches in each direction
		return 5.6 * (1.0 - 0.16 * absf(turn)) * (1.0 + 0.10 * sin(turn * 6.0 + i) + 0.05 * sin(turn * 17.0))
	var place := func(u: float, v: float) -> Vector3:
		var turn := u * 1.25
		var r: float = size.call(turn) * v
		return Vector3(sin(turn) * r, cos(turn) * r * 0.96 + 0.2, (sin(turn * 3.0 + v * 3.0) * 0.35 + sin(turn * 9.0) * 0.10) * v)
	for face: float in [1.0, -1.0]:
		var first := b.verts.size()
		for r in rows + 1:
			var v := lerpf(0.10, 1.0, float(r) / rows)
			for c in columns + 1:
				var u := float(c) / columns * 2.0 - 1.0
				var web := 0.5 + 0.5 * sin(u * 40.0) * sin(v * 26.0)
				b.add(place.call(u, v) + Vector3.BACK * face * 0.02, Vector3.BACK * face, Growth.lit(color.lerp(pale, v * v * 0.55 + web * 0.12), 0.04 + 0.34 * v * v), Vector2.ZERO, Vector2(1.0, lerpf(0.6, 1.0, v)))
			if r > 0:
				if face > 0.0:
					b.join_rows(first + (r - 1) * (columns + 1), first + r * (columns + 1), columns)
				else:
					b.join_rows(first + r * (columns + 1), first + (r - 1) * (columns + 1), columns)
	b.tube(PackedVector3Array([Vector3(0, -0.5, 0), Vector3(0.06, 0.4, 0), place.call(0.0, 0.2)]), PackedFloat32Array([0.42, 0.24, 0.16]), 4 + detail, color.darkened(0.3), color)
	if detail > 0:
		for k in [0, 7, 13, 17][detail]:
			var u: float = (float(k) / ([1, 6, 12, 16][detail]) * 2.0 - 1.0) * 0.95
			var line := PackedVector3Array()
			var thick := PackedFloat32Array()
			var steps := 2 + detail
			var start := 0.06 if k % 2 == 0 else 0.38
			for s in steps + 1:
				var v := lerpf(start, rng.randf_range(0.94, 1.02) if s == steps else 1.0, float(s) / steps)
				line.append(place.call(u * lerpf(0.55 if k % 2 == 0 else 0.85, 1.0, float(s) / steps), v))
				thick.append(lerpf(0.13, 0.05, float(s) / steps))
			b.tube(line, thick, 3 + detail / 2, color, Growth.lit(pale, 0.25))
	return _grown(b)


## A dome with winding furrows.
static func _brain(detail: int, i: int) -> ArrayMesh:
	var b := MeshBuilder.new()
	var ridge: Color = [Color(0.86, 0.62, 0.22, 0.0), Color(0.14, 0.52, 0.46, 0.0), Color(0.84, 0.44, 0.42, 0.0)][i]
	var furrow: Color = [Color(0.42, 0.20, 0.08, 0.0), Color(0.05, 0.20, 0.26, 0.0), Color(0.42, 0.10, 0.20, 0.0)][i]
	var noise := FastNoiseLite.new()
	noise.seed = SEED + i
	noise.frequency = 1.0
	noise.fractal_type = FastNoiseLite.FRACTAL_NONE
	var domes := [[Vector3(0, 0.6, 0), 2.3], [Vector3(1.9, 0.1, 0.9), 1.2], [Vector3(-1.2, 0.0, 1.7), 0.95]]
	for k in domes.size() if detail > 0 else 1:
		var at: Vector3 = domes[k][0]
		var size: float = domes[k][1]
		var deep := func(unit: Vector3) -> float: # 0 in a furrow, 1 on a ridge
			var bent := unit * size * 0.62 + Vector3(noise.get_noise_3dv(unit * size * 1.3), noise.get_noise_3dv(unit * size * 1.3 + Vector3.ONE * 9.0), 0.0) * 0.45
			return smoothstep(0.02, 0.24, absf(noise.get_noise_3dv(bent * 1.9)))
		var first := b.verts.size()
		b.cube_ball(maxi([3, 5, 8, 10][detail] - k * 2, 3), func(unit: Vector3) -> Vector3:
				var lump := 1.0 + noise.get_noise_3dv(unit * 0.9 + at) * 0.22
				var y := unit.y * 0.80 if unit.y > 0.0 else unit.y * 0.35
				return at + Vector3(unit.x, y, unit.z) * size * (lump + (0.06 * deep.call(unit) if detail > 1 else 0.05)), ridge)
		for v in range(first, b.verts.size()):
			var unit := b.normals[v]
			var high: float = deep.call(unit) if detail > 0 else 0.7
			b.colors[v] = Growth.lit(furrow.lerp(ridge, high).lerp(ridge.lightened(0.3), maxf(unit.y, 0.0) * high * 0.4), (1.0 - high) * 0.35)
			b.uv2s[v] = Vector2(1.0, lerpf(0.55, 1.0, high))
	return _grown(b)


## Pipes of different height that grow together. Their mouths shine at night.
static func _tubes(detail: int, i: int) -> ArrayMesh:
	var b := MeshBuilder.new()
	var rng := _rng(20 + i)
	var color: Color = [VIOLET, ORANGE][i]
	var lip: Color = [Color(0.86, 0.58, 1.0, 0.0), Color(1.0, 0.82, 0.40, 0.0)][i]
	for k in 10:
		var angle := k * 2.4 + rng.randf_range(-0.2, 0.2)
		var away := 0.0 if k == 0 else 0.55 + 0.13 * k
		var tall := lerpf(8.4, 2.2, k / 9.0) * rng.randf_range(0.85, 1.1)
		var r := rng.randf_range(0.36, 0.62) * lerpf(1.15, 0.8, k / 9.0)
		if detail == 0 and k > 4:
			continue
		var out := Vector3(cos(angle), 0, sin(angle))
		var place := Transform3D(Basis(Vector3(out.z, 0, -out.x), 0.035 * k * 0.5 + 0.03), out * away + Vector3.DOWN * 0.5)
		var rows := []
		var rings: int = [1, 2, 5, 8][detail]
		for s in rings + 1:
			var t := float(s) / rings
			var swell := 1.0 + 0.09 * sin(t * tall * 2.1 + k) + 0.22 * smoothstep(0.75, 1.0, t)
			rows.append([r * swell * (1.0 + 0.25 * exp(-t * 7.0)), t * tall, Growth.lit(color.darkened(0.35 * (1.0 - t)).lerp(lip, smoothstep(0.7, 1.0, t) * 0.45), 0.45 * smoothstep(0.72, 1.0, t)), lerpf(0.55, 1.0, minf(t * 3.0, 1.0))])
		rows.append([r * 1.10, tall + r * 0.14, Growth.lit(lip, 0.5), 1.0])
		rows.append([r * 0.88, tall + r * 0.02, Growth.lit(lip, 0.8), 1.0])
		if detail > 0:
			rows.append([r * 0.70, tall - r * 1.1, Growth.lit(lip.darkened(0.3), 0.55), 0.6])
		rows.append([0.0, tall - r * (1.9 if detail > 0 else 0.1), Color(0.05, 0.02, 0.08, 0.0), 0.3])
		Growth.lathe(b, place, rows, [4, 6, 9, 12][detail], 0.015, 3.0, k)
	return _grown(b)


## Wide plates on one foot, which one can stand on.
static func _table(detail: int, i: int) -> ArrayMesh:
	var b := MeshBuilder.new()
	var rng := _rng(30 + i)
	var color: Color = [TEAL, ROSE.darkened(0.15)][i]
	var rim: Color = [Color(0.66, 0.94, 0.80, 0.0), CREAM][i]
	for k in 3:
		var high: float = [3.9, 2.5, 1.35][k]
		var size: float = [4.4, 3.0, 2.0][k]
		var turn := rng.randf() * TAU
		var off := Vector3(cos(turn), 0, sin(turn)) * (0.3 + k * 0.7)
		var place := Transform3D(Basis(Vector3(-sin(turn), 0, cos(turn)), 0.05), off + Vector3.UP * high)
		b.tube(PackedVector3Array([Vector3(0, -0.6, 0), off * 0.4 + Vector3.UP * high * 0.5, off + Vector3.UP * (high - 0.1)]), PackedFloat32Array([1.0 - k * 0.15, 0.42, 0.95 - k * 0.2]), 4 + detail * 2, color.darkened(0.45), color.darkened(0.2))
		var rows := [[size * 0.2, -0.55, color.darkened(0.5), 0.6], [size * 0.7, -0.20, color.darkened(0.25), 0.8, -0.10], [size * 0.98, 0.02, Growth.lit(rim, 0.15), 1.0], [size, 0.13, Growth.lit(rim, 0.25), 1.0], [size * 0.86, 0.19, color.lerp(rim, 0.35), 1.0], [size * 0.5, 0.15, color, 1.0, 0.05], [0.0, 0.08, color.darkened(0.1), 1.0]]
		Growth.lathe(b, place, rows, [8, 12, 26, 44][detail], 0.035, 5.0, turn)
		if detail > 1: # little fingers on top
			for s in 26 if detail == 3 else 12:
				var share := sqrt((s + 0.5) / (26.0 if detail == 3 else 12.0)) * 0.9
				var at := place * Vector3(cos(s * 2.4) * share * size, 0.12, sin(s * 2.4) * share * size)
				b.tube(PackedVector3Array([at, at + Vector3.UP * rng.randf_range(0.14, 0.30)]), PackedFloat32Array([0.09, 0.05]), 4, color, Growth.lit(rim, 0.2))
	return _grown(b)


# --- Shells -------------------------------------------------------------------

## One half of a shell: from the hinge at the middle towards +z, with ribs. `open` turns it up.
static func _valve(b: MeshBuilder, open: float, over: float, detail: int, outside: Color, inside: Color) -> void:
	var columns: int = [6, 12, 20, 34][detail]
	var rows: int = [2, 3, 5, 8][detail]
	var turned := Basis(Vector3.RIGHT, -open)
	for face in 2:
		var first := b.verts.size()
		for r in rows + 1:
			var v := float(r) / rows
			for c in columns + 1:
				var u := float(c) / columns * 2.0 - 1.0
				var ribs := cos(u * PI * 3.0) # three folds that lock into those of the other half
				var angle := u * 1.45
				var reach := v * 1.65 * (1.0 + 0.10 * ribs)
				var bulge := sin(minf(v, 1.0) * PI * 0.80) * 0.62 * (1.0 - 0.35 * u * u)
				var p := Vector3(sin(angle) * reach * 1.05, -bulge * over + ribs * 0.20 * v * v, cos(angle) * reach * 0.92)
				p.y -= 0.05 * over * (1.0 if face == 0 else -1.0) * v
				var rib := 0.5 + 0.5 * cos(u * PI * 12.0)
				var color := outside.darkened(0.25 * (1.0 - rib)).lerp(CREAM, v * 0.4) if face == 0 else Growth.lit(inside.lerp(PEARL, 0.4 * v), 0.10)
				b.add(turned * p, turned * Vector3(0, -over if face == 0 else over, 0), color, Vector2.ZERO, Vector2(1.0, 1.0 if face == 0 else lerpf(0.65, 1.0, v)))
			if r > 0:
				if (face == 0) == (over > 0.0):
					b.join_rows(first + (r - 1) * (columns + 1), first + r * (columns + 1), columns)
				else:
					b.join_rows(first + r * (columns + 1), first + (r - 1) * (columns + 1), columns)


## A giant shell that stands open, with its pearl.
static func _clam(detail: int) -> ArrayMesh:
	var b := MeshBuilder.new()
	_valve(b, 0.10, 1.0, detail, Color(0.72, 0.44, 0.52, 0.0), Color(0.92, 0.66, 0.84, 0.0))
	_valve(b, 0.95, -1.0, detail, Color(0.72, 0.44, 0.52, 0.0), Color(0.70, 0.80, 0.94, 0.0))
	b.ball(Vector3(0, -0.10, 0.86), Vector3(0.86, 0.17, 0.44), 2 + detail, 6 + detail * 3, Color(0.86, 0.30, 0.52, 0.15), Color(0.40, 0.10, 0.36, 0.1)) # its soft body
	b.ball(Vector3(0, 0.24, 0.86), Vector3.ONE * 0.28, 3 + detail * 2, 6 + detail * 4, Growth.lit(PEARL, 0.55), Growth.lit(Color(0.86, 0.80, 1.0, 0.0), 0.55))
	for v in b.verts.size():
		b.verts[v] += Vector3(0, 0.74, -0.8)
	return Growth.finish(b, _shell())


## A spiral as large as a hut, washed up on its side.
static func _conch(detail: int) -> ArrayMesh:
	var b := MeshBuilder.new()
	var steps: int = [14, 26, 52, 84][detail]
	var sides: int = [5, 8, 12, 18][detail]
	var first := b.verts.size()
	var tilt := Basis(Vector3.BACK, 1.22) * Basis(Vector3.UP, 0.5)
	for s in steps + 1:
		var t := float(s) / steps
		var angle := t * TAU * 4.6
		var grow := pow(t, 1.7)
		var ring := lerpf(0.12, 2.0, grow) # how far the middle of the pipe is from the axis
		var pipe := lerpf(0.12, 1.75, grow) * (1.0 + 0.10 * absf(sin(angle * 3.0)))
		if t > 0.93: # the mouth flares
			pipe *= 1.0 + (t - 0.93) * 5.0
		var out := Vector3(cos(angle), 0, sin(angle))
		var middle := out * ring + Vector3.UP * (lerpf(6.6, 0.0, pow(t, 0.8)))
		for k in sides + 1:
			var turn := TAU * (k % sides) / sides
			var way := out * cos(turn) + Vector3.UP * sin(turn)
			var thorn := 1.0 + (0.32 * pow(maxf(sin(turn * 1.0 - 0.6), 0.0), 6.0) * pow(maxf(sin(angle * 3.0), 0.0), 4.0) if detail > 0 else 0.0)
			var band := 0.5 + 0.5 * sin(turn * 5.0 + angle * 0.3)
			var color := Color(0.96, 0.80, 0.64, 0.0).lerp(Color(0.80, 0.40, 0.30, 0.0), band * 0.55).lerp(Color(0.98, 0.66, 0.62, 0.05), smoothstep(0.90, 1.0, t))
			b.add(tilt * (middle + way * pipe * thorn), tilt * way, color, Vector2.ZERO, Vector2(1.0, 1.0))
		if s > 0:
			b.join_rows(first + s * (sides + 1), first + (s - 1) * (sides + 1), sides)
	var last := first + steps * (sides + 1) # inside of the mouth
	var deep := b.verts.size()
	var heart := Vector3.ZERO
	for k in sides:
		heart += b.verts[last + k] / sides
	for k in sides + 1:
		b.add(b.verts[last + k], b.normals[last + k], Color(1.0, 0.56, 0.52, 0.12), Vector2.ZERO, Vector2(1.0, 0.9))
	var back := heart - (heart - (b.verts[last - sides * 2] + b.verts[last - sides * 2 + sides / 2]) * 0.5) * 1.6
	b.add(back, Vector3.UP, Color(0.42, 0.10, 0.16, 0.0), Vector2.ZERO, Vector2(1.0, 0.4))
	for k in sides:
		b.indices.append_array([deep + k, deep + sides + 1, deep + k + 1])
	for v in b.verts.size():
		b.verts[v] += Vector3(2.8, 1.5, 0)
	return Growth.finish(b, _shell())


# --- Rock ----------------------------------------------------------------------

## A bow of rock that the sea has washed out, across x: wide enough for a road.
static func _arch(detail: int, i: int) -> ArrayMesh:
	var noise := FastNoiseLite.new()
	noise.seed = SEED + 70 + i
	noise.frequency = 0.16
	noise.fractal_octaves = 3
	var b := MeshBuilder.new()
	var steps: int = [6, 10, 18, 28][detail]
	var sides: int = [5, 8, 12, 18][detail]
	var wide: float = [8.2, 9.6][i]
	var high: float = [10.5, 12.5][i]
	for s in steps + 1:
		var t := float(s) / steps
		var angle := PI * t
		var middle := Vector3(-cos(angle) * wide, pow(sin(angle), 0.75) * high - 1.6, sin(t * 5.0 + i) * 0.9)
		var ahead := Vector3(sin(angle) * wide, cos(angle) * high * 0.9, 0.0).normalized()
		var side := Vector3.BACK
		var up := side.cross(ahead)
		var thick := lerpf(3.6, 1.55, pow(sin(angle), 0.6)) * (1.0 if t < 0.5 else 1.18)
		for k in sides + 1:
			var turn := TAU * (k % sides) / sides
			var way := side * cos(turn) * 1.12 + up * sin(turn)
			var p := middle + way * thick
			var layer := noise.get_noise_2d(roundf(p.y * 0.55) * 9.0, 3.0) * 0.55 # ledges
			p += way * (noise.get_noise_3dv(p) * 1.9 + layer) * (0.55 + 0.45 * thick / 3.0)
			var shade := 0.92 + 0.16 * noise.get_noise_3dv(p * 0.7)
			b.add(p, way, Color(shade, shade, shade, 0.0))
		if s > 0:
			b.join_rows(s * (sides + 1), (s - 1) * (sides + 1), sides)
	return Growth.finish(b, _reef())


## A sea stack: worn thin at the foot, wide above, with terraces of old corals.
static func _stack(detail: int, i: int) -> ArrayMesh:
	var noise := FastNoiseLite.new()
	noise.seed = SEED + 80 + i
	noise.frequency = 0.20
	noise.fractal_octaves = 3
	var b := MeshBuilder.new()
	var tall: float = [9.5, 13.5][i]
	var rows: int = [6, 9, 18, 26][detail]
	var sides: int = [6, 9, 16, 24][detail]
	for r in rows + 1:
		var t := float(r) / rows
		var y := t * tall - 1.0
		var size := 2.1 + 1.9 * exp(-t * 9.0) + 2.3 * smoothstep(0.25, 0.68, t) - 1.6 * smoothstep(0.74, 1.0, t)
		size += (0.5 if int(t * 9.0) % 2 == 0 else -0.15)
		if r == rows:
			size = 0.0
		for s in sides + 1:
			var angle := TAU * (s % sides) / sides
			var way := Vector3(cos(angle), 0, sin(angle))
			var p := way * size + Vector3(sin(t * 2.4 + i) * 0.8, y, cos(t * 2.0) * 0.5)
			p += way * noise.get_noise_3dv(p) * 1.7 * minf(size, 1.0)
			p.y += noise.get_noise_2d(p.x * 2.0, p.z * 2.0) * 1.1 * smoothstep(0.7, 1.0, t)
			var shade := 0.90 + 0.18 * noise.get_noise_3dv(p * 0.7) + 0.06 * t
			b.add(p, way, Color(shade, shade, shade, 0.0))
		if r > 0:
			b.join_rows((r - 1) * (sides + 1), r * (sides + 1), sides)
	return Growth.finish(b, _reef())


# --- Kelp ----------------------------------------------------------------------

## A tree of kelp: a bent stem, long ribbons that stream in the wind and bladders that shine.
static func _kelp(detail: int, i: int) -> ArrayMesh:
	var b := MeshBuilder.new()
	var rng := _rng(90 + i)
	var dark: Color = [Color(0.20, 0.26, 0.05, 0.0), Color(0.22, 0.22, 0.05, 0.0), Color(0.08, 0.26, 0.14, 0.0)][i]
	var light: Color = [Color(0.62, 0.66, 0.18, 0.0), Color(0.72, 0.66, 0.24, 0.0), Color(0.36, 0.66, 0.34, 0.0)][i]
	var tall: float = [9.6, 12.0, 7.6][i]
	var line := Growth.along([Vector3(0, -0.4, 0), Vector3(0.5, tall * 0.35, 0.2), Vector3(0.1, tall * 0.7, -0.3), Vector3(0.7, tall, 0.1)], 12)
	b.tube(line if detail > 1 else PackedVector3Array([line[0], line[5], line[12]]), Growth.radii([0.34, 0.20, 0.12, 0.05], 12) if detail > 1 else PackedFloat32Array([0.34, 0.2, 0.06]), [3, 4, 6, 9][detail], dark.darkened(0.3), dark.lerp(light, 0.3))
	var count: int = [8, 18, 40, 66][detail]
	var broad: float = [2.9, 1.9, 1.25, 1.0][detail]
	for k in count:
		var t := lerpf(0.24, 1.0, (k + 0.5) / count)
		var at := line[clampi(roundi(t * 12.0), 0, 12)]
		var angle := k * 2.39996
		var out := Vector3(cos(angle), 0, sin(angle))
		var long := lerpf(3.8, 2.0, t) * rng.randf_range(0.8, 1.2)
		var tone := dark.lerp(light, clampf(t * 0.6 + rng.randf_range(-0.1, 0.45), 0.0, 1.0))
		var wide := 0.30 * broad
		var middle := at + (out * 0.75 + Vector3.UP * 0.45).normalized() * long * 0.5
		b.leaf(at, (out * 0.75 + Vector3.UP * 0.45).normalized(), (Vector3.UP - out * 0.5).normalized(), long * 0.58, wide, tone.darkened(0.12), (out + Vector3.UP).normalized(), 0.03, lerpf(0.55, 1.0, t))
		b.leaf(middle, (out + Vector3.DOWN * 0.75).normalized(), (Vector3.UP + out * 0.5).normalized(), long * 0.75, wide * 0.85, tone.lightened(0.08), (out + Vector3.UP * 0.8).normalized(), 0.07, lerpf(0.7, 1.0, t))
		if detail > 1 and k % 3 == 0:
			var glow := Color(1.0, 0.78, 0.34, 0.75)
			b.ball(at + out * 0.28, Vector3(0.11, 0.15, 0.11), 3 if detail == 2 else 5, 5 if detail == 2 else 8, glow, glow)
	var mesh := ArrayMesh.new()
	b.add_raw(mesh, Props.material("foliage"))
	return mesh


# --- Small things ---------------------------------------------------------------

static func _anemone(low: Color, tip: Color) -> ArrayMesh:
	var b := MeshBuilder.new()
	var rng := _rng(100)
	b.tube(PackedVector3Array([Vector3(0, -0.05, 0), Vector3(0, 0.12, 0)]), PackedFloat32Array([0.13, 0.17]), 7, Growth.lit(low.darkened(0.4), 0.0), Growth.lit(low, 0.0))
	for k in 14:
		var angle := k * 2.4
		var out := Vector3(cos(angle), 0, sin(angle))
		var away := sqrt((k + 0.5) / 14.0)
		var from := out * away * 0.15 + Vector3.UP * 0.10
		var way := (out * away * rng.randf_range(0.8, 1.2) + Vector3.UP * rng.randf_range(0.6, 1.0)).normalized()
		var long := rng.randf_range(0.20, 0.32)
		b.leaf(from, way, out, long, 0.05, Growth.lit(low.lerp(tip, 0.35), 0.08), (out + Vector3.UP).normalized(), 0.025, 0.9)
		b.ball(from + way * long, Vector3.ONE * 0.022, 2, 4, Growth.lit(tip, 0.8), Growth.lit(tip, 0.8))
	return Props._plant(b)


static func _finger(low: Color, tip: Color) -> ArrayMesh:
	var b := MeshBuilder.new()
	var rng := _rng(101)
	for k in 9:
		var angle := k * 2.4
		var out := Vector3(cos(angle), 0, sin(angle))
		var from := out * 0.05 * sqrt(float(k)) + Vector3.DOWN * 0.04
		var to := from + out * rng.randf_range(0.04, 0.16) + Vector3.UP * rng.randf_range(0.16, 0.42)
		b.tube(PackedVector3Array([from, to, to + Vector3.UP * 0.03]), PackedFloat32Array([0.045, 0.034, 0.012]), 5, Growth.lit(low.darkened(0.2), 0.0), Growth.lit(tip, 0.20))
	return Props._plant(b)


static func _star() -> ArrayMesh:
	var b := MeshBuilder.new()
	var color := Color(0.92, 0.36, 0.20, 0.0)
	b.add(Vector3(0, 0.05, 0), Vector3.UP, color.lightened(0.25), Vector2(0.5, 1.0))
	for k in 10:
		var angle := TAU * k / 10.0
		var r := 0.20 if k % 2 == 0 else 0.07
		b.add(Vector3(cos(angle) * r, 0.012, sin(angle) * r), Vector3.UP, color if k % 2 == 0 else color.lightened(0.15), Vector2(0.0, 0.9))
	for k in 10:
		b.indices.append_array([0, 1 + k, 1 + (k + 1) % 10])
	return Props._plant(b)


static func _seagrass() -> ArrayMesh:
	var b := MeshBuilder.new()
	var rng := _rng(102)
	for k in 11:
		var angle := k * 2.4
		var out := Vector3(cos(angle), 0, sin(angle))
		var tone := Color(0.16, 0.40, 0.24, 0.0).lerp(Color(0.62, 0.76, 0.36, 0.0), rng.randf())
		b.leaf(out * rng.randf_range(0.0, 0.14), (Vector3.UP + out * rng.randf_range(0.1, 0.55)).normalized(), out, rng.randf_range(0.35, 0.85), 0.055, tone, (Vector3.UP + out).normalized(), 0.03, 0.95)
	return Props._plant(b)


static func _snail() -> ArrayMesh:
	var b := MeshBuilder.new()
	var points := PackedVector3Array()
	var sizes := PackedFloat32Array()
	for s in 15:
		var t := s / 14.0
		var angle := t * TAU * 2.2
		points.append(Vector3(cos(angle) * 0.07 * t, 0.02 + 0.13 * (1.0 - t), sin(angle) * 0.07 * t))
		sizes.append(0.012 + 0.055 * t)
	b.tube(points, sizes, 6, Color(0.96, 0.66, 0.56, 0.0), Color(1.0, 0.92, 0.80, 0.0))
	return Props._plant(b)
