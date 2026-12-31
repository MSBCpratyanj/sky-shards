extends RefCounted
## Thousand Petals: karst pillars with gardens on top, trees whose flowering branches hang to the ground, tall canes, and
## what the builders left behind: lanterns, rings of stone and a long stair. See scripts/biomes/biomes.gd.

const Growth = preload("res://scripts/biomes/growth.gd")
const Props = preload("res://scripts/world/world_props.gd")
const MeshBuilder = preload("res://scripts/world/world_mesh.gd")

const SEED := 7300
const LANTERN := Color(1.0, 0.72, 0.36)
const SILK := Color(1.0, 0.56, 0.80)
## [shade, colour, light] of the flowers of each tree
const FLOWERS := [[Color(0.72, 0.28, 0.44, 0.0), Color(0.97, 0.56, 0.68, 0.0), Color(1.0, 0.84, 0.88, 0.0)], [Color(0.74, 0.46, 0.58, 0.0), Color(0.99, 0.80, 0.85, 0.0), Color(1.0, 0.97, 0.95, 0.0)], [Color(0.52, 0.32, 0.62, 0.0), Color(0.80, 0.62, 0.90, 0.0), Color(0.96, 0.88, 1.0, 0.0)]]
const PILLARS := [[25.0, 5.6], [36.0, 7.0], [47.0, 8.2]] ## height, radius
const LOOKS := {
	"Petalwood": ["crown", [Color(0.94, 0.50, 0.66), Color(0.98, 0.76, 0.82), Color(0.76, 0.52, 0.86)], 3.6],
	"Canewood": ["crown", [Color(0.50, 0.66, 0.28), Color(0.34, 0.58, 0.34)], 2.2],
	"Silkpetal": ["crown", [Color(1.0, 0.60, 0.82)], 1.3],
	"Karststone": ["stone", [Color(0.80, 0.82, 0.80)], 1.3],
	"blossom_pillar": ["stone", [Color(0.66, 0.72, 0.64)], 7.0],
	"blossom_lantern": ["crystal", [Color(1.0, 0.80, 0.50)], 1.6],
	"blossom_ring": ["stone", [Color(0.76, 0.76, 0.80)], 5.0],
}


static func kinds(_world: Node3D) -> Dictionary:
	var pillars: Array[Dictionary] = []
	for i in PILLARS.size():
		pillars.append(Growth.versions(_pillar.bind(i, true), 0.0, [[_pillar(1, i, false).create_trimesh_shape(), Vector3.ZERO]], false))
	var trees: Array[Dictionary] = []
	for i in FLOWERS.size():
		trees.append(Growth.versions(_tree.bind(i), 0.8, [[Growth.pillar_shape(0.5, 4.0), Vector3(0, 2.0, 0)]], true))
	var canes: Array[Dictionary] = []
	for i in 2:
		canes.append(Growth.versions(_canes.bind(i), 1.0, [[Growth.pillar_shape(0.9, 5.0), Vector3(0, 2.5, 0)]], true))
	var silks: Array[Dictionary] = [{ "near": _silk(3), "distant": _silk(1), "shapes": [[Growth.pillar_shape(0.45, 1.4), Vector3(0, 0.7, 0)]], "contact": 0.6, "seen": 260.0, "glow": SILK }]
	var stones: Array[Dictionary] = []
	for i in 2:
		var rock := Growth.in_stone(Props.boulder(1.15, SEED + 60 + i, 8), _karst())
		stones.append({ "near": rock, "distant": Growth.in_stone(Props.boulder(1.15, SEED + 60 + i, 4, 1), _karst()), "shapes": [[rock.create_convex_shape(), Vector3.ZERO]], "contact": 1.2, "seen": 260.0 })
	var steps: Array[Dictionary] = []
	for i in 3:
		steps.append({ "near": _step(i), "shapes": [], "contact": 0.0 })
	return {
		"blossom_pillar": ["", "blossom_pillar", pillars, 1, 1],
		"blossom_tree": ["wood", "Petalwood", trees, 4, 6],
		"blossom_cane": ["wood", "Canewood", canes, 3, 5],
		"blossom_silk": ["silkpetal", "Silkpetal", silks, 1, 3],
		"blossom_stone": ["stone", "Karststone", stones, 3, 5],
		"blossom_lantern": ["", "blossom_lantern", [Growth.versions(_lantern, 0.9, [[Growth.pillar_shape(0.55, 3.0), Vector3(0, 1.5, 0)]], false, { "glow": LANTERN, "glow_at": 1.9, "glow_reach": 9.0, "glow_power": 3.0 })], 1, 1],
		"blossom_ring": ["", "blossom_ring", [Growth.versions(_ring, 0.0, [[_ring(1).create_trimesh_shape(), Vector3.ZERO]], false)], 1, 1],
		"blossom_step": ["", "", steps, 1, 1],
		"blossom_cliff": ["", "", Growth.cliffs(SEED + 40, _karst()), 1, 1],
		"blossom_mist": ["", "", [{ "near": _mist(), "shapes": [], "contact": 0.0 }], 1, 1],
	}


static func plants() -> Dictionary:
	return {
		"blossom_lotus": _lotus(),
		"blossom_rice": _rice(),
		"blossom_fallen": _fallen(),
		"blossom_bell": Props.flower(Color(0.98, 0.72, 0.82, 0.0), Color(1.0, 0.86, 0.46, 0.4), 6, 0.20),
		"blossom_fern": Props.fern(Color(0.10, 0.30, 0.12, 0.0), Color(0.50, 0.70, 0.30, 0.0)),
	}


# --- Materials ----------------------------------------------------------------

static func _karst() -> ShaderMaterial:
	return Growth.stone("blossom", "karst", Color(0.90, 0.92, 0.88), 0.22, 0.75, 1.12)


static func _carved() -> ShaderMaterial:
	return Growth.stone("blossom_carved", "stone_block", Color(0.92, 0.94, 0.94), 0.5, 0.42, 1.2)


## Leaves on things so high that the wind of the meadows would tear them off.
static func _still() -> ShaderMaterial:
	var result := Props.material("foliage", "still")
	result.set_shader_parameter("softness", 0.0)
	return result


static func _rng(number: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED + number
	return rng


# --- Pillars --------------------------------------------------------------------

## A tower of limestone: ribs that the rain has cut, ledges, a waist below and a garden on its head.
static func _pillar(detail: int, i: int, green: bool) -> ArrayMesh:
	var noise := FastNoiseLite.new()
	noise.seed = SEED + i
	noise.frequency = 0.10
	noise.fractal_octaves = 4
	var tall: float = PILLARS[i][0]
	var wide: float = PILLARS[i][1]
	var b := MeshBuilder.new()
	var rows: int = [7, 13, 26, 32][detail]
	var sides: int = [7, 11, 20, 24][detail]
	var ledges := []
	for r in rows + 1:
		var t := float(r) / rows
		var y := t * tall - 3.0
		var layer := noise.get_noise_2d(floorf(y / 3.4) * 31.0, 7.0) # each layer of rock has its own width
		var step_in := fposmod(y / 3.4, 1.0)
		var size := wide * (0.80 + 0.42 * exp(-t * 7.0) + 0.16 * sin(t * 3.6 + i) + layer * 0.42)
		size *= 1.0 + 0.10 * smoothstep(0.55, 1.0, step_in) - 0.06 * smoothstep(0.0, 0.3, step_in)
		size *= 1.0 - 0.45 * smoothstep(0.90, 1.0, t)
		var middle := Vector3(sin(t * 2.6 + i * 2.0) * wide * 0.22, y, cos(t * 2.0 + i) * wide * 0.18)
		if r == rows:
			size = 0.0
		for s in sides + 1:
			var angle := TAU * (s % sides) / sides
			var way := Vector3(cos(angle), 0, sin(angle))
			var ribs := absf(noise.get_noise_3d(way.x * 16.0, y * 0.16, way.z * 16.0)) * 0.55
			var p := middle + way * size * (1.0 + noise.get_noise_3d(way.x * 9.0, y * 0.9, way.z * 9.0) * 0.55 - ribs)
			if t > 0.9:
				p.y += noise.get_noise_2d(p.x * 3.0, p.z * 3.0) * 1.6
			var shade := clampf(1.02 - ribs * 1.1 + layer * 0.25, 0.55, 1.15)
			b.add(p, way, Color(shade, shade, shade, 0.0))
		if r > 0:
			b.join_rows((r - 1) * (sides + 1), r * (sides + 1), sides)
	var mesh := ArrayMesh.new()
	b.add_smooth(mesh, _karst())
	if not green:
		return mesh
	# The garden: crowns of leaves and flowers on the head, tufts and hanging plants on the ledges.
	var rng := _rng(10 + i)
	var leaves := MeshBuilder.new()
	var share: float = [0.02, 0.07, 0.16, 0.22][detail]
	var top := (b.verts[-1] as Vector3)
	for k in 6:
		var angle := k * 2.4 + i
		var at := top + Vector3(cos(angle), 0, sin(angle)) * wide * (0.0 if k == 0 else 0.46) + Vector3.UP * (2.4 if k == 0 else rng.randf_range(0.2, 1.4))
		var size := Vector3(1.0, 0.62, 1.0) * wide * (0.40 if k == 0 else rng.randf_range(0.22, 0.34))
		var flowers := k in [0, 3]
		var tones: Array = FLOWERS[(i + k) % 3] if flowers else [Color(0.12, 0.30, 0.12, 0.0), Color(0.30, 0.52, 0.20, 0.0), Color(0.56, 0.70, 0.30, 0.0)]
		if k == 0 and detail > 0:
			leaves.tube(PackedVector3Array([top + Vector3.DOWN, at]), PackedFloat32Array([0.5, 0.3]), 5, Color(0.24, 0.17, 0.14, 0.0), Color(0.24, 0.17, 0.14, 0.0))
		_cloud(leaves, at, size, tones, share, rng)
	for k in 26 if detail > 1 else (12 if detail == 1 else 5):
		var t := rng.randf_range(0.22, 0.86)
		var row := int(t * rows)
		var s := rng.randi() % sides
		var at: Vector3 = b.verts[row * (sides + 1) + s]
		var out := Vector3(at.x, 0, at.z).normalized()
		var size := wide * rng.randf_range(0.10, 0.20) * (1.0 if detail > 1 else 1.35)
		_cloud(leaves, at - out * size * 0.3, Vector3(size, size * 0.7, size), [Color(0.12, 0.30, 0.12, 0.0), Color(0.27, 0.49, 0.19, 0.0), Color(0.50, 0.66, 0.28, 0.0)], share * 0.8, rng)
		if detail > 1: # what hangs down from it
			for h in 5:
				var from := at + out * size * 0.5 + Vector3(-out.z, 0, out.x) * (h - 2.0) * size * 0.35
				leaves.leaf(from, (Vector3.DOWN + out * 0.12).normalized(), out, rng.randf_range(1.6, 4.4), 0.42, Color(0.16, 0.36, 0.13, 0.0).lightened(rng.randf() * 0.15), (out + Vector3.UP * 0.5).normalized(), 0.02, 0.85)
	leaves.add_raw(mesh, _still())
	return mesh


## A round mass of leaves. `share` says how many there are; few ones are larger.
static func _cloud(b: MeshBuilder, at: Vector3, size: Vector3, tones: Array, share: float, rng: RandomNumberGenerator) -> void:
	b.ball(at, size * (0.72 if share > 0.05 else 0.95), 5 if share > 0.1 else 3, 9 if share > 0.1 else 6, (tones[1] as Color).lerp(tones[0], 0.35), tones[0], 0.75)
	if share < 0.05:
		return
	var count := int(clampf(size.x * size.x * 90.0 * share, 9.0, 190.0))
	var big := size.x * 2.3 / sqrt(count)
	for i in count:
		var y := 1.0 - 1.9 * (i + 0.5) / count
		var flat := sqrt(1.0 - y * y)
		var angle := i * 2.399963 + rng.randf_range(-0.2, 0.2)
		var unit := Vector3(cos(angle) * flat, y, sin(angle) * flat)
		var along := (Vector3(unit.x, -0.4, unit.z) + Vector3(rng.randf_range(-0.5, 0.5), 0, rng.randf_range(-0.5, 0.5))).normalized()
		along = (along + unit * rng.randf_range(0.25, 0.7)).normalized()
		var bright := clampf(y * 0.5 + 0.5 + rng.randf_range(-0.22, 0.22), 0.0, 1.0)
		var color := (tones[0] as Color).lerp(tones[1], smoothstep(0.0, 0.55, bright)).lerp(tones[2], smoothstep(0.55, 1.0, bright) * 0.85)
		b.leaf(at + unit * size * 0.76, along, (unit + Vector3.UP * 0.4).normalized(), big * rng.randf_range(0.9, 1.4), big * 0.8, color, (unit + Vector3.UP * 0.2).normalized(), 0.012, lerpf(0.65, 1.0, bright))


# --- Trees ----------------------------------------------------------------------

## A tree with a bent stem, wide arms and curtains of flowers that hang from them.
static func _tree(detail: int, i: int) -> ArrayMesh:
	var rng := _rng(20 + i)
	var wood := MeshBuilder.new()
	var leaves := MeshBuilder.new()
	var stem := wood if detail > 1 else leaves
	var bark := Color.WHITE if detail > 1 else Color(0.22, 0.15, 0.15, 0.0)
	var tones: Array = FLOWERS[i]
	var tall: float = [5.4, 6.6, 4.8][i]
	var lean := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized() * tall * 0.16
	var count: int = [2, 4, 7, 10][detail]
	var spine := Growth.along([Vector3(0, -0.4, 0), lean * 0.9 + Vector3.UP * tall * 0.30, -lean * 0.4 + Vector3.UP * tall * 0.68, lean * 0.5 + Vector3.UP * tall], maxi(count, 2))
	stem.tube(spine, Growth.radii([0.62, 0.34, 0.25, 0.10], maxi(count, 2)), [4, 5, 7, 11][detail], bark, bark, 2.0, 0.09 if detail > 1 else 0.0)
	var share: float = [0.0, 0.06, 0.20, 0.7][detail]
	var turn := rng.randf() * TAU
	for k in 8:
		var angle := turn + k * 0.785 + rng.randf_range(-0.2, 0.2)
		var out := Vector3(cos(angle), 0, sin(angle))
		var high := 0.62 + 0.36 * float(k % 3) / 2.0
		var from: Vector3 = spine[clampi(int(high * (spine.size() - 1)), 1, spine.size() - 1)]
		var reach := tall * rng.randf_range(0.46, 0.66)
		var rise := tall * rng.randf_range(0.10, 0.26)
		var arm := PackedVector3Array()
		for s in 6:
			var t := s / 5.0
			arm.append(from + out * reach * t + Vector3.UP * (rise * sin(t * PI * 0.62) * 1.6 - tall * 0.12 * t * t))
		if detail > 0:
			stem.tube(arm, PackedFloat32Array([0.17, 0.14, 0.11, 0.08, 0.05, 0.02]), 3 + detail, bark, bark, 1.0)
		for s in range(2, 6): # tufts along the arm
			if detail < 2 and s % 3 != 0:
				continue
			var size := lerpf(0.85, 0.52, s / 5.0) * tall * 0.17 * (1.35 if detail < 2 else 1.0)
			_cloud(leaves, arm[s] + Vector3.UP * size * 0.15, Vector3(size, size * 0.62, size), tones, maxf(share * 1.7, 0.02), rng)
		for h: int in [0, 3, 6, 11][detail]: # curtains
			var t := rng.randf_range(0.35, 1.0)
			var at := arm[int(t * 5.0)].lerp(arm[mini(int(t * 5.0) + 1, 5)], fposmod(t * 5.0, 1.0)) + Vector3(-out.z, 0, out.x) * rng.randf_range(-0.55, 0.55)
			var long := minf(rng.randf_range(0.35, 0.70) * tall, at.y - 0.7)
			_strand(leaves, at, out, long, tones, detail, rng)
	_cloud(leaves, spine[-1] + Vector3.UP * 0.1, Vector3(1.0, 0.62, 1.0) * tall * 0.22, tones, maxf(share * 1.4, 0.02), rng)
	var mesh := ArrayMesh.new()
	if detail > 1:
		wood.add_raw(mesh, Props.material("foliage_bark"))
	leaves.add_raw(mesh, Props.material("foliage"))
	return mesh


## Flowers on a thread: pairs of petals that get smaller towards the end.
static func _strand(b: MeshBuilder, at: Vector3, out: Vector3, long: float, tones: Array, detail: int, rng: RandomNumberGenerator) -> void:
	var count := int(long * [0.0, 0.7, 1.6, 4.0][detail]) + 1
	var size: float = [0.0, 1.25, 0.74, 0.37][detail]
	for s in count:
		var t := (s + 0.4) / count
		var place := at + Vector3.DOWN * long * t + out * sin(t * 2.2) * 0.22
		var angle := s * 2.2 + long * 7.0
		var way := Vector3(cos(angle), 0, sin(angle))
		var color := (tones[1] as Color).lerp(tones[2], clampf(t * 0.8 + rng.randf_range(-0.15, 0.25), 0.0, 1.0)).lerp(tones[0], 0.35 * (1.0 - t))
		b.leaf(place, (way * 0.55 + Vector3.DOWN).normalized(), (way + Vector3.UP * 0.5).normalized(), size * lerpf(1.25, 0.8, t), size * lerpf(0.72, 0.45, t), color, (way + out + Vector3.UP * 0.6).normalized(), 0.05 * t + 0.01, lerpf(0.78, 1.0, t))


## Tall canes with joints. They stand close and lean apart above.
static func _canes(detail: int, i: int) -> ArrayMesh:
	var rng := _rng(40 + i)
	var b := MeshBuilder.new()
	var low: Color = [Color(0.34, 0.44, 0.10, 0.0), Color(0.10, 0.34, 0.20, 0.0)][i]
	var high: Color = [Color(0.72, 0.74, 0.26, 0.0), Color(0.34, 0.60, 0.36, 0.0)][i]
	for k: int in [5, 7, 11, 13][detail]:
		var angle := k * 2.4
		var out := Vector3(cos(angle), 0, sin(angle))
		var foot := out * 0.22 * sqrt(float(k))
		var tall := rng.randf_range(7.0, 11.5)
		var bend := out * rng.randf_range(0.5, 1.7) * tall * 0.13
		var joints := int(tall / 0.85) if detail > 1 else 2
		var points := PackedVector3Array()
		var sizes := PackedFloat32Array()
		var thick := rng.randf_range(0.075, 0.12) * (1.0 if detail > 1 else 1.5)
		for s in joints + 1:
			var t := float(s) / joints
			var p := foot + bend * t * t + Vector3.UP * (tall * t - 0.3)
			var r := thick * lerpf(1.0, 0.35, t)
			points.append(p)
			sizes.append(r)
			if detail == 3 and s > 0 and s < joints: # a ring at each joint
				points.append_array([p + Vector3.UP * 0.03, p + Vector3.UP * 0.07, p + Vector3.UP * 0.10])
				sizes.append_array([r * 1.45, r * 1.45, r])
		b.tube(points, sizes, [3, 3, 5, 7][detail], low, high)
		for s: int in [2, 5, 10, 13][detail]: # leaves in the upper half
			var t := lerpf(0.42, 1.0, (s + rng.randf()) / [2, 5, 10, 13][detail])
			var turn := s * 2.4 + k
			var way := Vector3(cos(turn), 0, sin(turn))
			var at := foot + bend * t * t + Vector3.UP * (tall * t - 0.3)
			var tone := low.lerp(high, rng.randf_range(0.2, 1.0))
			for h: int in [1, 1, 2, 2][detail]:
				var side := way.rotated(Vector3.UP, (h - 1) * 0.6)
				b.leaf(at + way * 0.25, (side + Vector3.DOWN * rng.randf_range(0.0, 0.7)).normalized(), Vector3.UP, rng.randf_range(0.8, 1.35) * [2.0, 1.7, 1.15, 1.0][detail], [0.9, 0.6, 0.24, 0.17][detail], tone, (side + Vector3.UP * 1.4).normalized(), 0.05, lerpf(0.7, 1.0, t))
	var mesh := ArrayMesh.new()
	b.add_raw(mesh, Props.material("foliage"))
	return mesh


## A low plant whose long petals are as fine as silk: the thing to gather here.
static func _silk(detail: int) -> ArrayMesh:
	var rng := _rng(50)
	var b := MeshBuilder.new()
	for k in 5:
		var angle := k * 1.256
		var out := Vector3(cos(angle), 0, sin(angle)) * (0.12 if k == 0 else 1.0)
		var tall := 1.45 if k == 0 else rng.randf_range(0.75, 1.15)
		var head := out * 0.42 + Vector3.UP * tall
		b.tube(PackedVector3Array([out * 0.05 + Vector3.DOWN * 0.1, out * 0.22 + Vector3.UP * tall * 0.6, head]), PackedFloat32Array([0.035, 0.028, 0.02]), 3 + detail, Color(0.16, 0.32, 0.16, 0.0), Color(0.40, 0.54, 0.30, 0.0))
		for h in 9 if detail > 1 else 5:
			var turn: float = h * TAU / (9.0 if detail > 1 else 5.0) + k
			var way := Vector3(cos(turn), 0, sin(turn))
			var color := Color(1.0, 0.44, 0.70, 0.22).lerp(Color(1.0, 0.88, 0.94, 0.40), rng.randf())
			b.leaf(head, (way * 0.8 + Vector3.UP * 0.35).normalized(), Vector3.UP, 0.24, 0.13, color, (way + Vector3.UP).normalized(), 0.02, 1.0)
			b.leaf(head + (way * 0.8 + Vector3.UP * 0.35).normalized() * 0.2, (way * 0.35 + Vector3.DOWN).normalized(), way, rng.randf_range(0.36, 0.66), 0.12, color, (way + Vector3.UP * 0.6).normalized(), 0.09, 1.0)
		b.ball(head + Vector3.UP * 0.03, Vector3.ONE * 0.06, 3, 5, Color(1.0, 0.86, 0.48, 0.9), Color(1.0, 0.70, 0.36, 0.8))
	for k in 9:
		var angle := k * 0.7
		var out := Vector3(cos(angle), 0, sin(angle))
		b.leaf(out * 0.06, (out + Vector3.UP * 0.55).normalized(), Vector3.UP, 0.55, 0.15, Color(0.14, 0.36, 0.18, 0.0), (out + Vector3.UP).normalized(), 0.01, 0.85)
	var mesh := ArrayMesh.new()
	b.add_raw(mesh, Props.material("foliage"))
	return mesh


# --- What the builders left -------------------------------------------------------

## A ring with corners: `corners` points around, from rows of [radius, height, shade, glow].
static func _turned(b: MeshBuilder, at: Vector3, rows: Array, corners: int, turn := 0.0) -> void:
	for r in range(1, rows.size()):
		for s in corners:
			var first := b.verts.size()
			for part: Array in [[r - 1, s], [r - 1, s + 1], [r, s + 1], [r, s]]:
				var row: Array = rows[part[0]]
				var angle := turn + TAU * float(part[1]) / corners
				var middle := turn + TAU * (s + 0.5) / corners
				b.add(at + Vector3(cos(angle) * float(row[0]), row[1], sin(angle) * float(row[0])), Vector3(cos(middle), 0.2, sin(middle)), Color(row[2], row[2], row[2], row[3] if row.size() > 3 else 0.0))
			b.indices.append_array([first, first + 3, first + 1, first + 1, first + 3, first + 2])


## A lantern of stone: a foot like a lotus, a stem, a chamber with a flame of crystal and a hat with raised corners.
static func _lantern(detail: int) -> ArrayMesh:
	var b := MeshBuilder.new()
	var corners := 6 if detail > 0 else 4
	_turned(b, Vector3.ZERO, [[0.62, -0.5, 0.7], [0.62, 0.16, 0.85], [0.50, 0.26, 1.0], [0.30, 0.34, 0.9], [0.24, 0.52, 0.8], [0.20, 1.20, 0.95], [0.28, 1.34, 0.9], [0.52, 1.46, 1.0], [0.54, 1.58, 1.05], [0.30, 1.60, 0.8]], corners)
	for s in 6 if detail > 0 else 3: # posts of the chamber
		var angle: float = TAU * s / (6.0 if detail > 0 else 3.0)
		_turned(b, Vector3(cos(angle) * 0.36, 0, sin(angle) * 0.36), [[0.065, 1.56, 0.9], [0.065, 2.22, 1.0]], 4, angle)
	_turned(b, Vector3.ZERO, [[0.36, 2.20, 0.6], [0.86, 2.24, 0.75], [0.88, 2.32, 1.1], [0.52, 2.52, 1.0], [0.26, 2.84, 0.95], [0.13, 2.92, 0.9], [0.17, 3.04, 1.1], [0.0, 3.26, 1.1]], corners)
	if detail > 1:
		for s in 6: # corners that turn up
			var angle := TAU * s / 6.0
			var out := Vector3(cos(angle), 0, sin(angle))
			b.tube(PackedVector3Array([out * 0.78 + Vector3.UP * 2.30, out * 1.0 + Vector3.UP * 2.36, out * 1.10 + Vector3.UP * 2.52]), PackedFloat32Array([0.08, 0.06, 0.02]), 5, Color(1, 1, 1, 0), Color(1, 1, 1, 0))
	var mesh := ArrayMesh.new()
	b.add_smooth(mesh, _carved())
	var flame := MeshBuilder.new()
	_turned(flame, Vector3(0, 1.62, 0), [[0.0, 0.0, 1.0], [0.17, 0.16, 1.0], [0.13, 0.36, 1.0], [0.0, 0.60, 1.0]], 5, 0.3)
	for v in flame.colors.size():
		flame.colors[v] = Growth.lit(LANTERN, 1.0)
	flame.add_smooth(mesh, Growth.flesh("lantern", "crystal", 0.5, 0.0, 0.5, 0.2, 0.6))
	return mesh


## A ring of great stones that stands upright, across x. Two of its stones have fallen.
static func _ring(detail: int) -> ArrayMesh:
	var b := MeshBuilder.new()
	var noise := FastNoiseLite.new()
	noise.seed = SEED + 70
	noise.frequency = 0.5
	var stones := 15
	for k in stones:
		if k in [2, 3]:
			continue
		var from := PI * 0.5 + TAU * (k - 0.46) / stones
		var to := PI * 0.5 + TAU * (k + 0.46) / stones
		_wedge(b, from, to, 5.2, 7.0, Vector3(0, 5.4, 0), 0.0, noise, detail)
	_wedge(b, 0.2, 0.6, 5.2, 7.0, Vector3(1.6, -4.6, 3.6), 0.5, noise, detail)
	_wedge(b, 0.0, 0.4, 5.2, 7.0, Vector3(-9.4, -0.6, 3.4), -0.4, noise, detail)
	for side: float in [-1.0, 1.0]: # feet
		for y in 3:
			_turned(b, Vector3(side * 5.3, 0, 0), [[2.3 - y * 0.4, y * 0.55 - 1.5, 0.8], [2.3 - y * 0.4, y * 0.55 + 0.3 - 1.1, 0.95], [2.1 - y * 0.4, y * 0.55 + 0.4 - 1.05, 1.1], [0.0, y * 0.55 + 0.4 - 1.05, 1.0]], 8, 0.39)
	var mesh := ArrayMesh.new()
	b.add_smooth(mesh, _carved())
	return mesh


## One stone of the ring, with a band of signs on both faces.
static func _wedge(b: MeshBuilder, from: float, to: float, inner: float, outer: float, at: Vector3, tilt: float, noise: FastNoiseLite, detail: int) -> void:
	var turned := Basis(Vector3.RIGHT, tilt)
	var steps := 2 if detail > 1 else 1
	var profile := [[inner, -0.75, 0.0], [inner - 0.0, 0.75, 0.0], [inner + 0.25, 0.92, 0.0], [outer - 0.25, 0.92, 0.0], [outer, 0.75, 0.0], [outer, -0.75, 0.0], [outer - 0.25, -0.92, 0.0], [inner + 0.25, -0.92, 0.0]]
	for p in profile.size():
		var q := (p + 1) % profile.size()
		var face := p in [2, 6] and detail > 0
		for s in steps:
			var first := b.verts.size()
			for part: Array in [[p, s], [p, s + 1], [q, s + 1], [q, s]]:
				var row: Array = profile[part[0]]
				var angle := lerpf(from, to, float(part[1]) / steps)
				var r: float = row[0]
				var place := Vector3(cos(angle) * r, sin(angle) * r, row[1])
				place += place.normalized() * noise.get_noise_3dv(place) * 0.22
				var shade := 0.95 + noise.get_noise_3dv(place * 0.7) * 0.3
				b.add(turned * place + at, turned * Vector3(0, 0, signf(row[1])), Color(shade, shade, shade, 0.28 if face else 0.0), Vector2(angle * 6.0, 0.0 if part[0] == p else 1.0))
			b.indices.append_array([first, first + 1, first + 2, first, first + 2, first + 3])
	for end: float in [from, to]: # its two ends
		var first := b.verts.size()
		var middle := Vector3.ZERO
		for row: Array in profile:
			middle += Vector3(cos(end) * float(row[0]), sin(end) * float(row[0]), row[1]) / profile.size()
		var normal := Vector3(sin(end), -cos(end), 0) * (1.0 if end == from else -1.0)
		b.add(turned * middle + at, turned * normal, Color(0.7, 0.7, 0.7, 0.0))
		for row: Array in profile:
			var place := Vector3(cos(end) * float(row[0]), sin(end) * float(row[0]), row[1])
			b.add(turned * (place + place.normalized() * noise.get_noise_3dv(place) * 0.22) + at, turned * normal, Color(0.8, 0.8, 0.8, 0.0))
		for p in profile.size():
			var q := (p + 1) % profile.size()
			b.indices.append_array([first, first + 1 + q, first + 1 + p] if end == from else [first, first + 1 + p, first + 1 + q])


## One step of the stair: a worn slab, wide across x.
static func _step(i: int) -> ArrayMesh:
	var rng := _rng(80 + i)
	var noise := FastNoiseLite.new()
	noise.seed = SEED + 80 + i
	noise.frequency = 0.8
	var b := MeshBuilder.new()
	var parts: Array = [[[-0.02, 1.72]], [[-0.92, 0.80], [0.86, 0.86]], [[-0.55, 1.12], [1.22, 0.56]]][i]
	for part: Array in parts:
		var half := Vector3(part[1], 0.24, 0.52)
		var turn := Basis(Vector3.UP, rng.randf_range(-0.05, 0.05))
		b.cube_ball(4, func(unit: Vector3) -> Vector3:
				var most := maxf(absf(unit.x), maxf(absf(unit.y), absf(unit.z)))
				var box := (unit / most).lerp(unit * 1.25, 0.16)
				return Vector3(part[0], 0.0, 0.0) + turn * (box * half * (1.0 + noise.get_noise_3dv(unit * half * 1.6 + Vector3.ONE * float(part[0])) * 0.14)), Color(0.98, 0.98, 0.98, 0.0))
	var mesh := ArrayMesh.new()
	b.add_smooth(mesh, _carved())
	return mesh


## A few soft clouds that lie in the valley.
static func _mist() -> ArrayMesh:
	var rng := _rng(90)
	var b := MeshBuilder.new()
	for i in 3:
		var first := b.verts.size()
		var at := Vector3(rng.randf_range(-7, 7), rng.randf_range(3.6, 5.4), rng.randf_range(-7, 7))
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			b.add(at, Vector3.UP, Color.WHITE, corner, Vector2(rng.randf_range(4.6, 6.2), i * 0.31))
		b.indices.append_array([first, first + 1, first + 2, first, first + 2, first + 3])
	var mesh := ArrayMesh.new()
	b.add_raw(mesh, Props.material("land_mist"))
	mesh.custom_aabb = AABB(Vector3(-15, -6, -15), Vector3(30, 18, 30))
	return mesh


# --- Small plants -------------------------------------------------------------------

static func _lotus() -> ArrayMesh:
	var b := MeshBuilder.new()
	var rng := _rng(100)
	for k in 5:
		var angle := k * 1.35
		var r := rng.randf_range(0.18, 0.30)
		var at := Vector3(cos(angle), 0, sin(angle)) * (0.0 if k == 0 else rng.randf_range(0.42, 0.62)) + Vector3.UP * (0.01 + k * 0.008)
		var tone := Color(0.12, 0.38, 0.24, 0.0).lerp(Color(0.42, 0.60, 0.28, 0.0), rng.randf())
		var first := b.verts.size()
		b.add(at, Vector3.UP, tone.lightened(0.15), Vector2(0.5, 0.5))
		for s in 9:
			var turn := 0.25 + s * (TAU - 0.5) / 8.0 + angle
			b.add(at + Vector3(cos(turn) * r, 0.02, sin(turn) * r), Vector3.UP, tone, Vector2(0.2, 0.9))
		for s in 8:
			b.indices.append_array([first, first + 1 + s, first + 2 + s])
	for ring in 2:
		for k in 7:
			var angle := k * TAU / 7.0 + ring * 0.45
			var out := Vector3(cos(angle), 0, sin(angle))
			b.leaf(Vector3(0.05, 0.10, 0.05), (out * [0.9, 0.45][ring] + Vector3.UP * [0.5, 0.9][ring]).normalized(), (Vector3.UP - out * 0.4).normalized(), 0.24, 0.12, Color(1.0, 0.62, 0.76, 0.06).lerp(Color(1.0, 0.92, 0.94, 0.06), ring * 0.7), (out + Vector3.UP).normalized(), 0.0, 1.0)
	b.ball(Vector3(0.05, 0.16, 0.05), Vector3.ONE * 0.045, 3, 5, Color(1.0, 0.84, 0.36, 0.5), Color(1.0, 0.70, 0.26, 0.3))
	return Props._plant(b)


static func _rice() -> ArrayMesh:
	var b := MeshBuilder.new()
	var rng := _rng(101)
	for k in 13:
		var angle := k * 2.4
		var out := Vector3(cos(angle), 0, sin(angle))
		var tone := Color(0.26, 0.52, 0.12, 0.0).lerp(Color(0.74, 0.80, 0.32, 0.0), rng.randf())
		b.leaf(out * rng.randf_range(0.0, 0.07), (Vector3.UP + out * rng.randf_range(0.15, 0.6)).normalized(), out, rng.randf_range(0.45, 0.80), 0.035, tone, (Vector3.UP + out * 0.6).normalized(), 0.025, 0.95)
	return Props._plant(b)


## Petals that lie on the ground.
static func _fallen() -> ArrayMesh:
	var b := MeshBuilder.new()
	var rng := _rng(102)
	for k in 14:
		var at := Vector3(rng.randf_range(-0.6, 0.6), rng.randf_range(0.02, 0.05), rng.randf_range(-0.6, 0.6))
		var angle := rng.randf() * TAU
		b.blade(at, Vector3(cos(angle), 0.06, sin(angle)).normalized(), Vector3.UP, rng.randf_range(0.07, 0.13), 0.075, Color(1.0, 0.58, 0.72, 0.0).lerp(Color(1.0, 0.92, 0.94, 0.0), rng.randf()), Vector3.UP, 0.0, 1.0)
	return Props._plant(b)
