extends RefCounted
## The golden savanna: umbrella trees, bottle trees, towers of clay, high grass, and the bones of a giant of the sky.
## See scripts/biomes/biomes.gd. The ribs, the spine and the skull only stand there; marrowstone grows in the old bones.

const Props = preload("res://scripts/world/world_props.gd")
const MeshBuilder = preload("res://scripts/world/world_mesh.gd")
const Carving = preload("res://scripts/biomes/carving.gd")

const LOOKS := {
	"Umbrella Tree": ["crown", [Color(0.70, 0.70, 0.30), Color(0.62, 0.66, 0.28), Color(0.78, 0.72, 0.34)], 4.4],
	"Bottle Tree": ["crown", [Color(0.52, 0.62, 0.34)], 4.0],
	"Clay Tower": ["stone", [Color(0.86, 0.50, 0.34), Color(0.80, 0.46, 0.32)], 2.0],
	"Rib of Oru": ["stone", [Color(0.97, 0.93, 0.82)], 2.6],
	"Spine of Oru": ["stone", [Color(0.95, 0.90, 0.78)], 2.6],
	"Skull of Oru": ["stone", [Color(1.0, 0.96, 0.86)], 15.0],
	"Old Bones": ["stone", [Color(0.93, 0.88, 0.76)], 1.4],
	"Marrowstone": ["crystal", [Color(1.0, 0.76, 0.36)], 1.8],
	"Sun Rock": ["stone", [Color(0.88, 0.70, 0.52), Color(0.82, 0.64, 0.48)], 1.5],
}
const IVORY := Color(1.0, 0.95, 0.83, 0.0)
const OLD := Color(0.74, 0.60, 0.46, 0.0) ## bone that lay in the ground
const HOLLOW := Color(0.40, 0.31, 0.25, 0.0)
const FIRST := 5100
const HOLES := [[10.8, 3.5, 0.58, 0.20, 1.15], [28.6, 2.3, 0.22, 0.14, 0.6], [-8.0, 5.2, 0.78, 0.10, 0.8]] ## in the skull: eye, nose, temple as z, half its length, share of the way down the side, half of that, thickness of its rim


static func kinds(_world: Node3D) -> Dictionary:
	var bone := _bone()
	var acacias: Array[Dictionary] = []
	for i in 4:
		var n := FIRST + i
		var crown := []
		var near := acacia(n, 1.0, 1.0, crown)
		acacias.append({ "near": near, "far": acacia(n, 0.34), "shadow": acacia(n, 0.2, 0.9), "distant": acacia(n, 0.13), "contact": 0.8, "crown": crown,
				"mass": Props.mass(crown[0][0] - Vector3.UP * 0.5, crown, _greens(n)[0], _greens(n)[1], 0.3, false, Color(0.44, 0.33, 0.25, 0.0)), "shapes": Carving.column(0.4, 4.0) })
	var bottles: Array[Dictionary] = []
	for i in 2:
		var n := FIRST + 20 + i
		var crown := []
		var near := bottle(n, 1.0, 1.0, crown)
		bottles.append({ "near": near, "far": bottle(n, 0.34), "shadow": bottle(n, 0.2, 0.9), "distant": bottle(n, 0.13), "contact": 2.0,
				"mass": Props.mass(Vector3(0, 7.4, 0), crown, Color(0.26, 0.38, 0.16), Color(0.58, 0.68, 0.32), 1.7, false, Color(0.44, 0.33, 0.25, 0.0)), "shapes": Carving.column(1.7, 8.0) })
	var towers: Array[Dictionary] = []
	for i in 4:
		var n := FIRST + 30 + i
		towers.append({ "near": tower(n, 11), "distant": tower(n, 6), "mass": tower(n, 4), "shadow": tower(n, 5), "contact": 1.5, "shapes": Carving.solid(tower(n, 5)) })
	var ribs: Array[Dictionary] = []
	for i in 3:
		ribs.append({ "near": rib(FIRST + 40 + i, 22, 9), "distant": rib(FIRST + 40 + i, 12, 6), "mass": rib(FIRST + 40 + i, 8, 4), "shadow": rib(FIRST + 40 + i, 10, 4),
				"contact": 1.6, "reach": 24.0, "full": 90.0, "landmark": true, "shapes": Carving.solid(rib(FIRST + 40 + i, 10, 5)) })
	var broken: Array[Dictionary] = []
	for i in 2:
		broken.append({ "near": rib(FIRST + 45 + i, 14, 9, 0.44 + i * 0.16), "distant": rib(FIRST + 45 + i, 8, 6, 0.44 + i * 0.16), "mass": rib(FIRST + 45 + i, 5, 4, 0.44 + i * 0.16),
				"shadow": rib(FIRST + 45 + i, 6, 4, 0.44 + i * 0.16), "contact": 1.6, "reach": 12.0, "full": 90.0, "landmark": true, "shapes": Carving.solid(rib(FIRST + 45 + i, 6, 5, 0.44 + i * 0.16)) })
	var spine: Array[Dictionary] = []
	for i in 3:
		spine.append({ "near": vertebra(FIRST + 50 + i, 1.0), "distant": vertebra(FIRST + 50 + i, 0.5), "mass": vertebra(FIRST + 50 + i, 0.3), "shadow": vertebra(FIRST + 50 + i, 0.4),
				"contact": 1.2, "full": 80.0, "landmark": true, "shapes": Carving.solid(vertebra(FIRST + 50 + i, 0.5)) })
	var head := { "near": skull(1.0), "distant": skull(0.55), "mass": skull(0.34), "shadow": skull(0.4), "contact": 0.1, "reach": 46.0, "full": 130.0, "landmark": true, "shapes": Carving.solid(skull(0.5)) }
	var remains: Array[Dictionary] = []
	for i in 3:
		remains.append({ "near": carcass(FIRST + 60 + i, 7), "distant": carcass(FIRST + 60 + i, 4), "seen": 190.0, "contact": 0.8, "shapes": [] })
	var marrow: Array[Dictionary] = []
	for i in 3:
		var mesh := marrowstone(FIRST + 70 + i, 7)
		marrow.append({ "near": mesh, "distant": marrowstone(FIRST + 70 + i, 4), "seen": 260.0, "contact": 1.0, "glow": Color(1.0, 0.66, 0.26), "shapes": [[mesh.create_convex_shape(), Vector3.ZERO]] })
	var rocks: Array[Dictionary] = []
	var rock := _rock()
	for i in 3:
		var size: float = [1.1, 1.7, 0.8][i]
		var mesh := Carving.dressed(Props.boulder(size, FIRST + 80 + i, 7), rock)
		rocks.append({ "near": mesh, "distant": Carving.dressed(Props.boulder(size, FIRST + 80 + i, 4, 1), rock), "seen": 240.0, "contact": size * 0.9, "shapes": [[mesh.create_convex_shape(), Vector3.ZERO]] })
	var cliffs: Array[Dictionary] = []
	for i in 3:
		var mesh := Carving.dressed(Props.cliff(FIRST + 90 + i, 7), rock)
		cliffs.append({ "near": mesh, "distant": Carving.dressed(Props.cliff(FIRST + 90 + i, 3), rock), "contact": 1.8, "shapes": [[mesh.create_convex_shape(), Vector3.ZERO]] })
	var sheaves: Array[Dictionary] = []
	for i in 2:
		sheaves.append({ "near": sheaf(FIRST + 95 + i, 60), "distant": sheaf(FIRST + 95 + i, 12), "seen": 170.0, "contact": 0.55, "shapes": [] })
	assert(bone != null)
	return {
		"bones_acacia": ["wood", "Umbrella Tree", acacias, 4, 6],
		"bones_bottle": ["wood", "Bottle Tree", bottles, 10, 14],
		"bones_tower": ["", "Clay Tower", towers, 1, 1],
		"bones_rib": ["", "Rib of Oru", ribs, 1, 1],
		"bones_stump": ["", "Rib of Oru", broken, 1, 1],
		"bones_spine": ["", "Spine of Oru", spine, 1, 1],
		"bones_skull": ["", "Skull of Oru", [head], 1, 1],
		"bones_carcass": ["", "Old Bones", remains, 1, 1],
		"bones_marrow": ["marrowstone", "Marrowstone", marrow, 2, 3],
		"bones_rock": ["stone", "Sun Rock", rocks, 3, 5],
		"bones_cliff": ["", "", cliffs, 1, 1],
		"bones_sheaf": ["", "High Grass", sheaves, 1, 1],
	}


static func plants() -> Dictionary:
	return {
		"bones_grass": _tuft(1, 15, 1.15, Color(0.52, 0.36, 0.10, 0.0), Color(0.96, 0.78, 0.36, 0.0), true),
		"bones_sedge": _tuft(2, 11, 0.62, Color(0.40, 0.40, 0.12, 0.0), Color(0.82, 0.72, 0.28, 0.0), false),
		"bones_poppy": Props.flower(Color(1.0, 0.36, 0.20, 0.10), Color(0.30, 0.14, 0.14, 0.0), 5, 0.10),
		"bones_star": Props.flower(Color(1.0, 0.93, 0.72, 0.15), Color(1.0, 0.62, 0.20, 0.7), 7, 0.075),
		"bones_shard": _shards(),
	}


static func _bone() -> ShaderMaterial:
	return Carving.stone_of("bone", "bones_bone", Color(1.0, 0.94, 0.82), 0.0, 0.22, 1.02, 0.9)


static func _rock() -> ShaderMaterial:
	return Carving.stone("bones_rock", Color(1.0, 0.76, 0.56), 0.0, 0.42, 1.85, 0.22)


static func _greens(n: int) -> Array:
	return [[Color(0.36, 0.42, 0.12), Color(0.80, 0.76, 0.26)], [Color(0.30, 0.42, 0.14), Color(0.70, 0.76, 0.30)], [Color(0.46, 0.44, 0.12), Color(0.94, 0.78, 0.30)], [Color(0.34, 0.40, 0.10), Color(0.84, 0.80, 0.34)]][n % 4]


# --- Trees ------------------------------------------------------------------

## Limbs that part low above the ground and carry a wide, flat roof of leaves. About 7 m high.
static func acacia(n: int, detail: float, inset := 1.0, outline: Array = []) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = n
	var near := detail > 0.6
	var wood := MeshBuilder.new()
	var leaves := MeshBuilder.new()
	var high := rng.randf_range(5.6, 7.4)
	var lean := Vector3(rng.randf_range(-0.7, 0.7), 0, rng.randf_range(-0.7, 0.7))
	var fork := lean * 0.5 + Vector3.UP * high * rng.randf_range(0.26, 0.36)
	wood.tube(PackedVector3Array([Vector3.DOWN * 0.4, Vector3.UP * 0.35 + lean * 0.08, fork]), PackedFloat32Array([0.55, 0.34, 0.27]), 9 if near else 5, Color.WHITE, Color.WHITE, 2.0, 0.1)
	var pads: Array[Array] = [[lean + Vector3.UP * (high + 0.42), Vector3(2.3, 0.50, 2.3)]]
	var twist := rng.randf() * TAU
	var limbs := 5
	for i in limbs:
		var angle := twist + TAU * i / limbs + rng.randf_range(-0.3, 0.3)
		var out := Vector3(cos(angle), 0, sin(angle))
		var reach := rng.randf_range(2.2, 3.5)
		var tip := lean + out * reach + Vector3.UP * (high + rng.randf_range(-0.35, 0.25))
		var size := rng.randf_range(1.5, 2.2)
		pads.append([tip + Vector3.UP * 0.12, Vector3(size, size * 0.20, size)])
		var bend := fork.lerp(tip, 0.45) + out * 0.35 + Vector3.DOWN * 0.35
		wood.tube(PackedVector3Array([fork + Vector3.DOWN * 0.15, bend, tip]), PackedFloat32Array([0.19, 0.12, 0.05]), 6 if near else 3, Color.WHITE, Color.WHITE, 2.0)
		if near:
			wood.tube(PackedVector3Array([bend, bend.lerp(tip, 0.5) + out.cross(Vector3.UP) * 0.7 + Vector3.UP * 0.3, tip + out.cross(Vector3.UP) * 1.3]), PackedFloat32Array([0.09, 0.06, 0.025]), 4, Color.WHITE, Color.WHITE)
	outline.append_array(pads.duplicate(true))
	var tints := _greens(n)
	for pad in pads:
		pad[1] *= inset
		Props._leaf_pad(leaves, pad, pads, (tints[0] as Color).darkened(0.42), tints[0], tints[1], detail * 0.55, rng)
	var mesh := ArrayMesh.new()
	wood.add_smooth(mesh, _bark(), true)
	leaves.add_raw(mesh, Props.material("foliage"))
	return mesh


## A swollen trunk with a few short boughs. About 11 m high.
static func bottle(n: int, detail: float, inset := 1.0, outline: Array = []) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = n
	var near := detail > 0.6
	var wood := MeshBuilder.new()
	var leaves := MeshBuilder.new()
	var steps := 12 if near else 6
	var spine := PackedVector3Array()
	var radii := PackedFloat32Array()
	for i in steps + 1:
		var t := float(i) / steps
		spine.append(Vector3(sin(t * 2.6) * 0.35, t * 8.2 - 0.5, sin(t * 4.0) * 0.18))
		radii.append(1.45 + 0.55 * sin(clampf(t * 1.25, 0.0, 1.0) * PI) - 0.75 * smoothstep(0.55, 1.0, t) + 0.55 * exp(-t * 14.0))
	wood.tube(spine, radii, 14 if near else 7, Color.WHITE, Color.WHITE, 3.0, 0.06)
	var pads: Array[Array] = []
	var twist := rng.randf() * TAU
	for i in 8:
		var angle := twist + TAU * i / 8.0 + rng.randf_range(-0.2, 0.2)
		var out := Vector3(cos(angle), 0, sin(angle))
		var from := spine[-1] + Vector3.DOWN * rng.randf_range(0.3, 1.0)
		var tip := from + out * rng.randf_range(2.0, 3.8) + Vector3.UP * rng.randf_range(1.2, 3.0)
		wood.tube(PackedVector3Array([from, from.lerp(tip, 0.55) + out * 0.5 + Vector3.DOWN * 0.3, tip]), PackedFloat32Array([0.50, 0.28, 0.08]), 7 if near else 4, Color.WHITE, Color.WHITE, 2.0, 0.06)
		var size := rng.randf_range(0.95, 1.5)
		pads.append([tip + Vector3.UP * 0.2, Vector3(size, size * 0.5, size)])
	outline.append_array(pads.duplicate(true))
	for pad in pads:
		pad[1] *= inset
		Props._leaf_pad(leaves, pad, pads, Color(0.14, 0.22, 0.09, 0.0), Color(0.28, 0.42, 0.16, 0.0), Color(0.62, 0.72, 0.32, 0.0), detail * 0.6, rng)
	var mesh := ArrayMesh.new()
	wood.add_smooth(mesh, Carving.bark("bones_bottle", Color(1.10, 0.96, 0.76), 0.85, 0.0, 0.002), true)
	leaves.add_raw(mesh, Props.material("foliage"))
	return mesh


static func _bark() -> ShaderMaterial:
	return Carving.bark("bones", Color(1.25, 0.92, 0.70), 0.8)


# --- Grass ------------------------------------------------------------------

static func _blades(b: MeshBuilder, rng: RandomNumberGenerator, count: int, wide: float, tall: float, thick: float, foot: Color, tip: Color, heads: bool) -> void:
	for i in count:
		var angle := i * 2.39996 + rng.randf_range(-0.3, 0.3)
		var out := Vector3(cos(angle), 0, sin(angle))
		var at := out * wide * sqrt(rng.randf())
		var high := tall * rng.randf_range(0.6, 1.1)
		var way := (Vector3.UP + out * rng.randf_range(0.10, 0.45)).normalized()
		var side := out.cross(Vector3.UP).rotated(Vector3.UP, rng.randf_range(-0.8, 0.8)) * thick * 0.5
		var first := b.verts.size()
		var normal := (Vector3.UP + out * 0.35).normalized()
		var bend := out * high * rng.randf_range(0.12, 0.35)
		b.add(at - side, normal, foot, Vector2(0.0, 0.1), Vector2(0.0, 0.55))
		b.add(at + side, normal, foot, Vector2(1.0, 0.1), Vector2(0.0, 0.55))
		b.add(at + way * high * 0.55 - side * 0.8, normal, foot.lerp(tip, 0.6), Vector2(0.0, 0.5), Vector2(0.012, 0.9))
		b.add(at + way * high * 0.55 + side * 0.8, normal, foot.lerp(tip, 0.6), Vector2(1.0, 0.5), Vector2(0.012, 0.9))
		b.add(at + way * high + bend, normal, tip, Vector2(0.5, 1.0), Vector2(0.03, 1.0))
		b.indices.append_array([first, first + 1, first + 2, first + 1, first + 3, first + 2, first + 2, first + 3, first + 4])
		if heads and i % 3 == 0: # an ear that nods
			var top := at + way * high + bend * 0.9
			b.leaf(top - way * high * 0.12, (way + out * 0.55).normalized(), out, high * 0.30, thick * 1.5, tip.lightened(0.12), normal, 0.03, 1.0)


static func _tuft(rng_seed: int, count: int, tall: float, foot: Color, tip: Color, heads: bool) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var b := MeshBuilder.new()
	_blades(b, rng, count, 0.30, tall, 0.05, foot, tip, heads)
	return Props._plant(b)


## A stand of grass as high as a man that is seen from further away than the small plants.
static func sheaf(n: int, count: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = n
	var b := MeshBuilder.new()
	_blades(b, rng, count, 1.25, 1.7, 0.055 if count > 30 else 0.24, Color(0.44, 0.31, 0.09, 0.0), Color(0.98, 0.80, 0.38, 0.0), count > 30)
	return Carving.finish(b, Props.material("foliage"), false)


# --- Clay -------------------------------------------------------------------

## A tower that insects have built: fluted spires that lean on each other. 4 to 8 m high.
static func tower(n: int, sides: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = n
	var b := MeshBuilder.new()
	var lumps := Carving.noise(n, 0.7, 3)
	var spires := rng.randi_range(4, 6)
	var tall := rng.randf_range(5.0, 7.6)
	var twist := rng.randf() * TAU
	var steps := maxi(sides - 2, 4)
	for i in spires:
		var angle := twist + TAU * i / (spires - 1.0) + rng.randf_range(-0.3, 0.3)
		var out := Vector3(cos(angle), 0, sin(angle)) * (0.0 if i == 0 else rng.randf_range(0.7, 1.3))
		var high := tall * (1.0 if i == 0 else rng.randf_range(0.35, 0.80))
		var wide := 0.95 if i == 0 else rng.randf_range(0.5, 0.8)
		var bend := Vector3(rng.randf_range(-0.5, 0.5), 0, rng.randf_range(-0.5, 0.5))
		var line := Carving.curve([out * 1.25 + Vector3.DOWN * 0.8, out + Vector3.UP * high * 0.3, out * 0.8 + bend * 0.4 + Vector3.UP * high * 0.7, out * 0.75 + bend + Vector3.UP * high], steps)
		var half := Carving.sizes([Vector2(1.7, 1.7) * wide, Vector2(1.05, 1.0) * wide, Vector2(0.72, 0.8) * wide, Vector2(0.10, 0.10) * wide], steps)
		for k in half.size():
			half[k] *= 1.0 + 0.10 * sin(k * 2.1 + i) # rings, as they built year after year
		Carving.loft(b, line, half, Vector3.RIGHT.rotated(Vector3.UP, angle), sides, [Color(0.66, 0.50, 0.44, 0.0), Color(1.12, 1.02, 0.94, 0.0)], 0.55, lumps)
	return Carving.finish(b, Carving.stone("bones_clay", Color(1.0, 0.66, 0.46), 0.0, 0.7, 2.6, 0.15))


# --- The giant --------------------------------------------------------------

## A rib that comes out of the ground, bulges towards -x and arches over to +x. About 26 m high; with `part` < 1 it broke off there.
static func rib(n: int, steps: int, sides: int, part := 1.0) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = n
	var b := MeshBuilder.new()
	var wild := rng.randf_range(-1.2, 1.2)
	var points := [Vector3(3.0, -4.0, 0), Vector3(-1.4, 1.5, 0), Vector3(-4.2, 8.5, wild * 0.3), Vector3(-3.6, 16.0, wild * 0.8), Vector3(1.2, 22.6, wild), Vector3(8.6, 25.8, wild * 0.6), Vector3(15.0, 24.6, -wild * 0.4)]
	var whole := Carving.curve(points, 48)
	var line := PackedVector3Array()
	var half := PackedVector2Array()
	var colors := []
	for i in steps + 1:
		var t := float(i) / steps * part
		var at := t * 48.0
		var k := mini(int(at), 47)
		line.append(whole[k].lerp(whole[k + 1], at - k))
		var thick := lerpf(1.35, 0.74, smoothstep(0.0, 0.7, t)) * (1.0 - 0.75 * smoothstep(0.86, 1.0, t))
		half.append(Vector2(thick * 1.25, thick * 0.72))
		colors.append(OLD.lerp(IVORY, smoothstep(0.05, 0.34, t)).lerp(Color(0.92, 0.84, 0.72, 0.0), smoothstep(0.7, 1.0, t) * 0.6))
	if part < 1.0: # a jagged end
		for k in 2:
			line.append(line[-1] + (line[-1] - line[-2]).normalized() * 0.7 + Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.3, 0.3)))
			half.append(half[-1] * [0.62, 0.12][k])
			colors.append(HOLLOW.lerp(OLD, 0.5))
	Carving.loft(b, line, half, Vector3.BACK, sides, colors, 0.35, Carving.noise(n, 0.30, 2))
	return Carving.finish(b, _bone())


## One piece of the spine, sunk into the ridge: a low drum one walks over along z, and a horn on both sides.
static func vertebra(n: int, detail: float) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = n
	var b := MeshBuilder.new()
	var lumps := Carving.noise(n, 0.5, 2)
	var near := detail > 0.6
	var shape := func(unit: Vector3) -> Vector3:
		var k := pow(pow(absf(unit.x), 3.0) + pow(absf(unit.y), 5.0) + pow(absf(unit.z), 5.0), -1.0 / 4.0)
		var p := unit * k * Vector3(2.7, 1.5, 1.75)
		p.x *= 1.0 - 0.16 * cos(clampf(p.z / 1.75, -1.0, 1.0) * PI * 0.5) # a waist
		p.y *= 1.0 - 0.10 * (p.x * p.x) / 7.0
		return p * (1.0 + lumps.get_noise_3dv(p) * 0.10) + Vector3.DOWN * 1.32
	b.cube_ball(9 if near else 5 if detail > 0.35 else 3, shape, Color(0.94, 0.86, 0.72, 0.0))
	var steps := 9 if near else 5
	for side: float in [-1.0, 1.0]:
		var tall := rng.randf_range(3.4, 4.8)
		var back := rng.randf_range(-0.9, 0.2)
		var line := Carving.curve([Vector3(side * 1.6, -1.0, 0), Vector3(side * 3.3, 0.3, back * 0.2), Vector3(side * 4.5, tall * 0.5, back * 0.6), Vector3(side * 4.4, tall, back)], steps)
		Carving.loft(b, line, Carving.sizes([Vector2(1.15, 0.8), Vector2(0.95, 0.62), Vector2(0.62, 0.40), Vector2(0.10, 0.08)], steps), Vector3.BACK, 8 if near else 5, [OLD, OLD.lerp(IVORY, 0.7), IVORY, IVORY] if steps == 3 else [OLD.lerp(IVORY, 0.3), IVORY], 0.4, lumps)
	return Carving.finish(b, _bone())


## The skull, resting on its teeth with the mouth towards +z. Below its roof is room for a circle of 15 m; about 24 m high
## and 52 m long, with horns that reach to 38 m.
static func skull(detail: float) -> ArrayMesh:
	var b := MeshBuilder.new()
	var lumps := Carving.noise(FIRST, 0.10, 3)
	# Along the skull, from the back to the snout: z, half width inside, height inside, thickness, how far down it reaches (0 = to the ground)
	var rows := [[-23.0, 6.5, 8.5, 1.6, 0.0], [-21.0, 12.0, 14.0, 2.0, 0.0], [-15.0, 16.8, 18.6, 2.2, 0.0], [-7.0, 18.6, 20.8, 2.2, 0.02], [1.0, 18.4, 20.6, 2.2, 0.10], [6.0, 17.4, 19.4, 2.4, 0.20], [10.5, 14.4, 16.6, 2.4, 0.27], [14.5, 10.8, 13.4, 2.0, 0.30], [19.0, 9.0, 11.8, 1.8, 0.31], [25.0, 8.6, 11.2, 1.8, 0.33], [30.0, 7.8, 10.6, 1.6, 0.40], [33.0, 5.2, 9.6, 0.9, 0.60]]
	var along := int(lerpf(12.0, 40.0, clampf((detail - 0.34) / 0.66, 0.0, 1.0)))
	var around := int(lerpf(12.0, 44.0, clampf((detail - 0.34) / 0.66, 0.0, 1.0)))
	var grids: Array[int] = []
	for layer in 2: # outside, then inside
		grids.append(b.verts.size())
		for i in along + 1:
			var row := _between(rows, float(i) / along)
			for k in around + 1:
				var u := float(k) / around * 2.0 - 1.0 # -1 left, 1 right
				var angle: float = u * PI * 0.5 * (1.0 - row[4] * 0.62)
				var out := Vector2(sin(angle), cos(angle))
				var pear := pow(pow(absf(out.x), 2.5) + pow(absf(out.y), 2.5), -1.0 / 2.5)
				var at := Vector3(out.x * pear * row[1], out.y * pear * row[2] - 0.6 * absf(u), row[0])
				var push: float = 0.0
				if layer == 0:
					push = row[3] + _relief(at, u)
				at += Vector3(out.x, out.y, 0.0) * (push + lumps.get_noise_3dv(at * 1.6 + Vector3.ONE * layer * 40.0) * (0.9 if layer == 0 else 0.5))
				var shade := IVORY if layer == 0 else Color(0.62, 0.50, 0.40, 0.0)
				var low := smoothstep(4.0, -0.5, at.y)
				var crease := smoothstep(0.1, -0.9, push - row[3]) if layer == 0 else 0.0
				b.add(at, Vector3.UP, shade.lerp(OLD, low * 0.7).lerp(HOLLOW, crease * 0.55))
	var wide := around + 1
	for i in along:
		for k in around:
			if _hole(rows, (i + 0.5) / along, (k + 0.5) / around * 2.0 - 1.0):
				continue
			var a := grids[0] + i * wide + k
			b.indices.append_array([a, a + 1, a + wide, a + 1, a + wide + 1, a + wide])
			a = grids[1] + i * wide + k
			b.indices.append_array([a, a + wide, a + 1, a + 1, a + wide, a + wide + 1])
	# The edges between outside and inside: both ends, both sides and around the holes.
	for i in along:
		for k in around:
			if _hole(rows, (i + 0.5) / along, (k + 0.5) / around * 2.0 - 1.0):
				continue
			var a := i * wide + k
			for edge: Array in [[i + 1, k, a + wide, a + wide + 1], [i - 1, k, a + 1, a], [i, k + 1, a + wide + 1, a + 1], [i, k - 1, a, a + wide]]:
				if edge[0] < 0 or edge[0] >= along or edge[1] < 0 or edge[1] >= around or _hole(rows, (edge[0] + 0.5) / along, (edge[1] + 0.5) / around * 2.0 - 1.0):
					var p: int = edge[2]
					var q: int = edge[3]
					b.indices.append_array([grids[0] + p, grids[0] + q, grids[1] + p, grids[0] + q, grids[1] + q, grids[1] + p])
	var near := detail > 0.6
	var steps := 12 if near else 6
	var sides := 9 if near else 5
	var rng := RandomNumberGenerator.new()
	rng.seed = FIRST + 1
	for side: float in [-1.0, 1.0]:
		# A rim around every opening, brow, cheek and the horns.
		for part in HOLES.size() * 2:
			var hole: Array = HOLES[part / 2]
			var depth := 0.75 if part % 2 == 0 else 0.0 # both edges of the opening
			var ring := PackedVector3Array()
			var thick := PackedVector2Array()
			var turns := steps * 2
			for i in turns + 1:
				var way := TAU * i / turns
				ring.append(_on_skull(rows, hole[0] + cos(way) * hole[1], side * (hole[2] + sin(way) * hole[3]), depth))
				thick.append(Vector2(hole[4], hole[4]) * (1.0 + 0.25 * sin(way + 1.0)))
			Carving.loft(b, ring, thick, _on_skull(rows, hole[0], side * hole[2], 1.0) - _on_skull(rows, hole[0], side * hole[2], 0.0), sides, [IVORY, IVORY], 0.4, lumps)
		var brow := Carving.curve([Vector3(side * 4.0, 23.8, 1.0), Vector3(side * 10.6, 22.6, 8.4), Vector3(side * 17.0, 18.4, 11.0), Vector3(side * 20.4, 12.4, 7.6), Vector3(side * 21.2, 7.5, -2.0)], steps)
		Carving.loft(b, brow, Carving.sizes([Vector2(0.6, 0.5), Vector2(1.9, 1.5), Vector2(2.1, 1.7), Vector2(1.6, 1.4), Vector2(0.7, 0.8)], steps), Vector3.BACK, sides, [IVORY, IVORY], 0.4, lumps)
		var cheek := Carving.curve([Vector3(side * 10.8, 7.4, 21.0), Vector3(side * 17.0, 6.2, 13.0), Vector3(side * 22.6, 5.2, 2.0), Vector3(side * 21.6, 3.4, -8.0), Vector3(side * 19.0, 1.6, -14.0)], steps)
		Carving.loft(b, cheek, Carving.sizes([Vector2(0.8, 1.1), Vector2(1.0, 1.7), Vector2(1.1, 2.1), Vector2(1.2, 2.0), Vector2(1.0, 1.4)], steps), Vector3.RIGHT, sides, [IVORY, OLD.lerp(IVORY, 0.4)], 0.4, lumps)
		var horn := Carving.curve([Vector3(side * 10.0, 19.0, -10.0), Vector3(side * 17.0, 26.5, -15.0), Vector3(side * 26.0, 31.0, -14.0), Vector3(side * 33.0, 34.0, -4.0), Vector3(side * 34.0, 38.5, 8.0)], steps + 2)
		Carving.loft(b, horn, Carving.sizes([Vector2(3.4, 3.2), Vector2(2.9, 2.7), Vector2(2.2, 2.0), Vector2(1.3, 1.2), Vector2(0.12, 0.12)], steps + 2), Vector3.BACK, sides + 2, [Color(0.80, 0.68, 0.54, 0.0), Color(0.62, 0.50, 0.42, 0.0)], 0.4, lumps)
		var small := Carving.curve([Vector3(side * 15.0, 15.0, -14.0), Vector3(side * 23.0, 17.5, -21.0), Vector3(side * 29.0, 21.5, -22.0)], steps)
		Carving.loft(b, small, Carving.sizes([Vector2(1.7, 1.6), Vector2(1.1, 1.0), Vector2(0.1, 0.1)], steps), Vector3.BACK, sides, [Color(0.80, 0.68, 0.54, 0.0), Color(0.66, 0.54, 0.45, 0.0)], 0.4, lumps)
		# Upper teeth: two fangs that carry the snout, and smaller ones behind them.
		var teeth := [[29.4, 6.6, 1.45, 10.0], [25.2, 9.2, 0.80, 4.4], [21.6, 9.6, 1.05, 6.2], [18.0, 10.2, 0.80, 4.2], [14.6, 11.8, 0.95, 5.0], [11.2, 15.2, 0.75, 3.8]]
		for t: Array in teeth:
			var z: float = t[0]
			var x: float = side * t[1]
			var top := 6.4 if z > 24.0 else lerpf(3.8, 5.6, clampf((z - 9.0) / 11.0, 0.0, 1.0))
			var low := maxf(top - float(t[3]), -1.2)
			var tooth := Carving.curve([Vector3(x, top + 1.6, z - 0.3), Vector3(x * 1.02, lerpf(top, low, 0.45), z + 0.5), Vector3(x * 0.97, low, z - 0.2)], maxi(steps / 2, 3))
			Carving.loft(b, tooth, Carving.sizes([Vector2(t[2], t[2] * 0.85), Vector2(t[2] * 0.82, t[2] * 0.7), Vector2(0.12, 0.12) if low > -1.0 else Vector2(t[2] * 0.3, t[2] * 0.3)], maxi(steps / 2, 3)), Vector3.BACK, maxi(sides - 2, 4), [Color(1.06, 1.0, 0.88, 0.0), Color(1.12, 1.08, 1.0, 0.0)])
		# The lower jaw has slid forwards and lies half in the ground, a wall on both sides of the way.
		var jaw := Carving.curve([Vector3(side * 21.5, 1.6, 0.0), Vector3(side * 20.6, 0.4, 13.0), Vector3(side * 18.0, -1.0, 25.0), Vector3(side * 13.6, -6.0, 34.0), Vector3(side * 9.4, -11.0, 41.0), Vector3(side * 7.4, -12.5, 44.0)], steps)
		Carving.loft(b, jaw, Carving.sizes([Vector2(1.2, 2.6), Vector2(1.5, 1.9), Vector2(1.5, 1.7), Vector2(1.6, 1.6), Vector2(1.5, 1.5), Vector2(0.15, 0.15)], steps), Vector3.RIGHT, sides, [OLD.lerp(IVORY, 0.3), IVORY], 0.4, lumps)
		for i in 6:
			var t := 0.30 + i * 0.11
			var foot := jaw[int(t * steps)]
			var long := (3.6 if i == 5 else rng.randf_range(1.6, 2.6))
			var tooth := Carving.curve([foot + Vector3.UP * 0.9, foot + Vector3(-side * 0.3, 1.3 + long * 0.5, 0.2), foot + Vector3(side * 0.1, 1.3 + long, -0.3)], 3)
			Carving.loft(b, tooth, Carving.sizes([Vector2(0.75, 0.6), Vector2(0.55, 0.45), Vector2(0.08, 0.08)], 3), Vector3.BACK, maxi(sides - 2, 4), [IVORY, Color(1.12, 1.08, 1.0, 0.0)])
	return Carving.finish(b, _bone())


static func _between(rows: Array, t: float) -> Array:
	var at := t * (rows.size() - 1)
	var k := mini(int(at), rows.size() - 2)
	var f := at - k
	var result := []
	for i in 5:
		var a: float = rows[maxi(k - 1, 0)][i]
		var d: float = rows[mini(k + 2, rows.size() - 1)][i]
		result.append(cubic_interpolate(rows[k][i], rows[k + 1][i], a, d, f))
	return result


## Eye sockets, the openings of the nose and the hollow at the temples.
static func _hole(rows: Array, t: float, u: float) -> bool:
	var z: float = _between(rows, t)[0]
	return HOLES.any(func(hole: Array) -> bool: return Vector2((z - hole[0]) / hole[1], (absf(u) - hole[2]) / hole[3]).length() < 1.0)


## A place on the shell of the skull, 0 = inside, 1 = outside.
static func _on_skull(rows: Array, z: float, u: float, depth: float) -> Vector3:
	var t := 0.0
	for i in rows.size() - 1:
		if z >= rows[i][0]:
			t = (i + clampf((z - rows[i][0]) / (rows[i + 1][0] - rows[i][0]), 0.0, 1.0)) / (rows.size() - 1.0)
	var row := _between(rows, t)
	var angle: float = u * PI * 0.5 * (1.0 - row[4] * 0.62)
	var out := Vector2(sin(angle), cos(angle))
	var pear := pow(pow(absf(out.x), 2.5) + pow(absf(out.y), 2.5), -1.0 / 2.5)
	return Vector3(out.x * (pear * row[1] + row[3] * depth), out.y * (pear * row[2] + row[3] * depth) - 0.6 * absf(u), row[0])


## Ridges and hollows of the outside.
static func _relief(at: Vector3, u: float) -> float:
	var eye := Vector2((at.z - HOLES[0][0]) / HOLES[0][1], (absf(u) - HOLES[0][2]) / HOLES[0][3]).length()
	var crest := exp(-pow(u / 0.10, 2.0)) * 1.6 * smoothstep(-24.0, -8.0, at.z) * smoothstep(24.0, 6.0, at.z)
	return crest + 1.1 * exp(-pow((eye - 1.25) / 0.35, 2.0)) - 1.5 * exp(-pow((at.z + 8.0) / 6.0, 2.0) - pow((absf(u) - 0.62) / 0.16, 2.0)) - 0.9 * exp(-pow((at.z - 17.0) / 4.0, 2.0) - pow((absf(u) - 0.45) / 0.2, 2.0))


## What is left of a smaller animal: a few ribs in the grass and a skull beside them.
static func carcass(n: int, sides: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = n
	var b := MeshBuilder.new()
	var lumps := Carving.noise(n, 1.0, 2)
	var steps := sides
	Carving.loft(b, Carving.curve([Vector3(-1.9, 0.05, 0.3), Vector3(-0.6, 0.26, 0.0), Vector3(0.8, 0.24, 0.1), Vector3(2.4, 0.0, -0.4)], steps + 3), Carving.sizes([Vector2(0.10, 0.10), Vector2(0.17, 0.16), Vector2(0.17, 0.16), Vector2(0.04, 0.04)], steps + 3), Vector3.BACK, sides, [IVORY, OLD], 0.8, lumps)
	for i in 6:
		for side: float in [-1.0, 1.0]:
			if rng.randf() < 0.2:
				continue
			var x := -1.2 + i * 0.42
			var tall := (0.75 + 0.35 * sin(i * 0.6)) * rng.randf_range(0.75, 1.1)
			var line := Carving.curve([Vector3(x, 0.12, side * 0.1), Vector3(x + 0.06, tall * 0.55, side * 0.58), Vector3(x + 0.12, tall, side * 0.34)], maxi(steps - 2, 3))
			Carving.loft(b, line, Carving.sizes([Vector2(0.07, 0.06), Vector2(0.06, 0.05), Vector2(0.012, 0.012)], maxi(steps - 2, 3)), Vector3.RIGHT, maxi(sides - 3, 3), [OLD, IVORY])
	var turn := Basis(Vector3.UP, rng.randf_range(-0.7, 0.7))
	var head := Vector3(-2.5, 0.22, 0.35)
	Carving.lump(b, head, Vector3(0.42, 0.28, 0.32), turn, maxi(sides - 2, 3), IVORY, lumps, 0.3, 2.3)
	Carving.lump(b, head + turn * Vector3(-0.5, -0.06, 0), Vector3(0.36, 0.16, 0.19), turn, maxi(sides - 3, 3), IVORY, lumps, 0.3, 2.6)
	for side: float in [-1.0, 1.0]:
		var horn := Carving.curve([head + turn * Vector3(0.2, 0.15, side * 0.2), head + turn * Vector3(0.35, 0.5, side * 0.6), head + turn * Vector3(0.0, 0.85, side * 0.7)], 4)
		Carving.loft(b, horn, Carving.sizes([Vector2(0.09, 0.09), Vector2(0.06, 0.06), Vector2(0.01, 0.01)], 4), Vector3.RIGHT, 4, [OLD, HOLLOW])
	return Carving.finish(b, _bone())


## A piece of old bone that has turned to stone, broken open: inside is amber marrow.
static func marrowstone(n: int, detail: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = n
	var shell := MeshBuilder.new()
	var gems := MeshBuilder.new()
	var lumps := Carving.noise(n, 0.8, 3)
	var twist := rng.randf() * TAU
	for i in 5: # splinters of the shell, open to one side
		var angle := twist + 0.7 + i * 0.95
		var out := Vector3(cos(angle), 0, sin(angle))
		var tall := rng.randf_range(0.8, 1.7)
		var line := Carving.curve([out * 0.62 + Vector3.DOWN * 0.3, out * 0.80 + Vector3.UP * tall * 0.5, out * 0.66 + Vector3.UP * tall], maxi(detail - 2, 3))
		Carving.loft(shell, line, Carving.sizes([Vector2(0.50, 0.22), Vector2(0.44, 0.17), Vector2(0.10, 0.06)], maxi(detail - 2, 3)), out.cross(Vector3.UP), maxi(detail, 5), [OLD, IVORY], 0.7, lumps)
	var amber := Color(1.0, 0.62, 0.20)
	Props._crystal(gems, Vector3.DOWN * 0.1, Vector3(rng.randf_range(-0.2, 0.2), 1.0, rng.randf_range(-0.2, 0.2)), 1.35, 0.26, amber, rng)
	for i in 5:
		var angle := rng.randf() * TAU
		Props._crystal(gems, Vector3(cos(angle), 0, sin(angle)) * 0.28 + Vector3.DOWN * 0.1, Vector3(cos(angle) * 0.6, 1.0, sin(angle) * 0.6), rng.randf_range(0.5, 1.0), rng.randf_range(0.11, 0.17), amber.lightened(rng.randf() * 0.2), rng)
	var mesh := ArrayMesh.new()
	gems.add_raw(mesh, Props.material("prop_crystal"))
	shell.add_smooth(mesh, _bone())
	return mesh


static func _shards() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var b := MeshBuilder.new()
	for i in 3:
		var angle := rng.randf() * TAU
		var at := Vector3(cos(angle), 0, sin(angle)) * rng.randf_range(0.05, 0.4)
		var way := Vector3(rng.randf_range(-1, 1), rng.randf_range(0.1, 0.6), rng.randf_range(-1, 1)).normalized()
		Carving.loft(b, Carving.curve([at - way * 0.16, at + Vector3.UP * 0.05, at + way * 0.2], 3), Carving.sizes([Vector2(0.045, 0.04), Vector2(0.03, 0.03), Vector2(0.05, 0.03)], 3), Vector3.UP.cross(way).normalized(), 5, [IVORY, OLD])
	return Carving.finish(b, _bone())
