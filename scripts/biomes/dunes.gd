extends RefCounted
## The Long Dunes: palms, candle cacti, dry shrubs, sunglass, red rock, and what the builders left in the sand.

const MeshBuilder = preload("res://scripts/world/world_mesh.gd")
const Props = preload("res://scripts/world/world_props.gd")
const Wild = preload("res://scripts/biomes/wild.gd")
const Kit = preload("res://scripts/ancient/kit.gd")
const Ancient = preload("res://scripts/ancient/looks.gd")

const SEED := 40107
const GLASS := Color(1.0, 0.50, 0.10)
const LOOKS := {
	"Sand Palm": ["crown", [Color(0.45, 0.66, 0.34), Color(0.56, 0.70, 0.36)], 3.0],
	"Candle Cactus": ["pine", [Color(0.36, 0.60, 0.48), Color(0.42, 0.66, 0.46)], 1.3],
	"Windbush": ["crown", [Color(0.78, 0.58, 0.34)], 1.0],
	"Sunglass": ["crystal", [Color(1.0, 0.76, 0.30), Color(1.0, 0.62, 0.24)], 1.6],
	"Red Boulder": ["stone", [Color(0.86, 0.52, 0.38), Color(0.78, 0.46, 0.36)], 1.3],
}


static func rock() -> ShaderMaterial:
	return Wild.stone("dunes", { "albedo": "strata", "tint": Color(1.0, 0.92, 0.88), "living": 0.9, "moss": 0.36, "cover": "sand", "cover_tint": Vector3(1.75, 0.70, 0.98), "brightness": 1.35, "tiles": 0.26 })


static func kinds(_world: Node3D) -> Dictionary:
	var palms: Array[Dictionary] = []
	for i in 3:
		var tall: float = [6.4, 8.2, 5.2][i]
		palms.append({ "near": palm(tall, SEED + i, 2), "far": palm(tall, SEED + i, 1), "shadow": palm(tall, SEED + i, 1), "distant": palm(tall, SEED + i, 0), "mass": palm(tall, SEED + i, -1),
				"contact": 0.7, "shapes": [Wild.post(0.28, tall * 0.9)] })
	var cacti: Array[Dictionary] = []
	for i in 3:
		cacti.append({ "near": cactus(SEED + 10 + i, 2), "far": cactus(SEED + 10 + i, 1), "shadow": cactus(SEED + 10 + i, 1), "distant": cactus(SEED + 10 + i, 0), "contact": 0.6, "seen": 300.0, "shapes": [Wild.post(0.45, 2.4)] })
	var bushes: Array[Dictionary] = []
	for i in 2:
		bushes.append({ "near": bush(SEED + 20 + i, 2), "distant": bush(SEED + 20 + i, 1), "contact": 0.7, "seen": 170.0, "shapes": [Wild.post(0.45, 1.0)] })
	var glass: Array[Dictionary] = []
	for i in 3:
		var mesh := Wild.fan([1.3, 1.7, 1.05][i], [GLASS, Color(1.0, 0.40, 0.08), Color(1.0, 0.60, 0.14)][i], SEED + 30 + i, [7, 9, 6][i])
		glass.append({ "near": mesh, "shapes": [[mesh.create_convex_shape(), Vector3.ZERO]], "contact": 1.0, "glow": GLASS, "seen": 320.0 })
	var stones: Array[Dictionary] = []
	for i in 3:
		var size: float = [1.0, 1.3, 0.8][i]
		var mesh := Wild.clad(Props.boulder(size, SEED + 40 + i, 7), rock())
		stones.append({ "near": mesh, "distant": Wild.clad(Props.boulder(size, SEED + 40 + i, 4, 1), rock()), "shapes": [[mesh.create_convex_shape(), Vector3.ZERO]], "contact": 1.1 })
	var cliffs: Array[Dictionary] = []
	for i in 4:
		var mesh := ledge(SEED + 50 + i, 8)
		cliffs.append({ "near": mesh, "far": ledge(SEED + 50 + i, 6), "distant": ledge(SEED + 50 + i, 3), "shapes": [[mesh.create_convex_shape(), Vector3.ZERO]], "contact": 1.6 })
	var spires: Array[Dictionary] = []
	for i in 3:
		var low := hoodoo(SEED + 60 + i, 7, 9)
		spires.append({ "near": hoodoo(SEED + 60 + i, 22, 34), "far": hoodoo(SEED + 60 + i, 14, 20), "distant": hoodoo(SEED + 60 + i, 9, 12), "mass": low, "shadow": low, "shapes": [[low.create_trimesh_shape(), Vector3.ZERO]],
				"contact": 2.4, "reach": 8.0, "full": 90.0, "landmark": true })
	var ruins: Array[Dictionary] = []
	for i in 3:
		ruins.append(_built(ruin.bind(i), 1.5, 5.0))
	var ribs: Array[Dictionary] = []
	for i in 3:
		ribs.append(_built(rib.bind(i), 1.5, 12.0))
	return {
		"dunes_palm": ["wood", "Sand Palm", palms, 3, 5],
		"dunes_cactus": ["fiber", "Candle Cactus", cacti, 2, 4],
		"dunes_bush": ["wood", "Windbush", bushes, 1, 2],
		"dunes_crystal": ["sunglass", "Sunglass", glass, 1, 3],
		"dunes_boulder": ["stone", "Red Boulder", stones, 2, 5],
		"dunes_cliff": ["", "", cliffs, 1, 1],
		"dunes_spire": ["", "", spires, 1, 1],
		"dunes_ruin": ["", "", ruins, 1, 1],
		"dunes_rib": ["", "", ribs, 1, 1],
		"dunes_paving": ["", "", [_paving(0), _paving(1)], 1, 1],
		"dunes_ring": ["", "", [_built(ring, 0.1, 22.0)], 1, 1],
	}


static func plants() -> Dictionary:
	var bloom := Wild.tuft(9, 0.20, 0.10, Color(0.34, 0.52, 0.42, 0.0), Color(0.62, 0.74, 0.50, 0.0), 1.5, 5)
	for i in 6:
		var out := Vector3(cos(i * TAU / 6.0), 0, sin(i * TAU / 6.0))
		bloom.leaf(Vector3.UP * 0.12, (out + Vector3.UP * 0.8).normalized(), Vector3.UP, 0.13, 0.075, Color(1.0, 0.46, 0.34, 0.22), (out + Vector3.UP).normalized(), 0.0, 1.0)
	return {
		"dunes_tuft": Wild.plant(Wild.tuft(11, 0.55, 0.045, Color(0.72, 0.55, 0.28, 0.0), Color(0.93, 0.80, 0.48, 0.0), 0.8, 3)),
		"dunes_bloom": Wild.plant(bloom),
		"dunes_pebbles": Wild.clad(Props.pebbles(SEED + 3), rock()),
	}


# --- Plants -----------------------------------------------------------------

## A ringed trunk that bends with the wind and fronds that hang over at their ends. detail 2 near, 1, 0, -1 outline.
static func palm(tall: float, rng_seed: int, detail: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var mesh := ArrayMesh.new()
	var leaves := MeshBuilder.new()
	var wood := MeshBuilder.new() if detail > 0 else leaves
	var lean := Vector3(rng.randf_range(0.7, 1.5), 0, rng.randf_range(-0.6, 0.6)) * tall * 0.16
	var tint := Color.WHITE if detail > 0 else Color(0.50, 0.34, 0.26, 0.0)
	var spine := PackedVector3Array()
	var radii := PackedFloat32Array()
	var steps: int = [2, 3, 6, 16][detail + 1]
	for i in steps + 1:
		var t := float(i) / steps
		spine.append(lean * t * t + Vector3.UP * (t * (tall + 0.4) - 0.4))
		radii.append(lerpf(0.27, 0.13, pow(t, 0.7)) + 0.16 * exp(-t * 12.0) + (0.018 if i % 2 == 0 and detail > 1 else 0.0))
	wood.tube(spine, radii, [3, 4, 6, 9][detail + 1], tint, tint, 2.0, 0.03)
	var top := spine[-1]
	var dark := Color(0.16, 0.38, 0.24, 0.0)
	var light := Color(0.62, 0.74, 0.32, 0.0)
	var count: int = [7, 9, 11, 13][detail + 1]
	for i in count:
		rng.seed = rng_seed * 50 + i
		var angle := i * 2.39996
		var out := Vector3(cos(angle), 0, sin(angle))
		var rise := lerpf(1.25, -0.10, float(i) / count) + rng.randf_range(-0.12, 0.12)
		var long := tall * rng.randf_range(0.40, 0.50)
		var side := out.cross(Vector3.UP)
		var tone := dark.lerp(light, clampf(0.25 + rise * 0.45 + rng.randf_range(-0.12, 0.12), 0.0, 1.0))
		var spot := func(t: float) -> Vector3: return top + out * long * (t - 0.10 * t * t) + Vector3.UP * long * (rise * t - (0.55 + rise * 0.55) * t * t)
		var parts: int = [2, 3, 5, 11][detail + 1]
		for k in parts:
			var t := (k + 0.6) / parts
			var at: Vector3 = spot.call(t)
			var along: Vector3 = ((spot.call(minf(t + 0.08, 1.1)) as Vector3) - at).normalized()
			var up := side.cross(along).normalized()
			if up.y < 0.0:
				up = -up
			if detail > 1:
				var reach := long * 0.36 * sin(PI * clampf(t * 0.86 + 0.12, 0.0, 1.0))
				for s: float in [-1.0, 1.0]:
					leaves.blade(at, (along * 0.75 + side * s - Vector3.UP * 0.35).normalized(), up, reach, 0.17 * tall / 7.0, tone.lerp(light, t * 0.5), (up + Vector3.UP * 0.5).normalized(), 0.02, lerpf(0.6, 1.0, t))
			else:
				var wide: float = [0.55, 0.42, 0.34][detail + 1] * long * sin(PI * clampf(t * 0.8 + 0.18, 0.0, 1.0))
				leaves.leaf(at - along * long / parts * 0.7, along, up, long / parts * 1.7, wide, tone.lerp(light, t * 0.4).darkened(0.08), (up + Vector3.UP * 0.5).normalized(), 0.01, lerpf(0.65, 1.0, t))
		if detail > 1:
			leaves.tube(PackedVector3Array([spot.call(0.0), spot.call(0.35), spot.call(0.7), spot.call(1.0)]), PackedFloat32Array([0.045, 0.034, 0.02, 0.006]), 3, tone.darkened(0.2), tone, 1.0, 0.0, 0.01)
	if detail > -1: # dates that shine a little
		rng.seed = rng_seed + 9
		for i in 3:
			var angle := i * 2.1 + rng.randf()
			var out := Vector3(cos(angle), 0, sin(angle))
			for k in 7 if detail > 1 else 2:
				var size := 0.075 if detail > 1 else 0.10
				leaves.ball(top + out * (0.28 + k % 3 * 0.07) + Vector3.DOWN * (0.18 + k * (0.09 if detail > 1 else 0.3)), Vector3(size, size * 1.35, size), 4 if detail > 1 else 2, 6 if detail > 1 else 4, Color(1.0, 0.62, 0.24, 0.45), Color(0.80, 0.30, 0.16, 0.35))
	if wood != leaves:
		wood.add_smooth(mesh, Wild.bark("dunes", Color(1.0, 0.86, 0.74), 0.8), true)
	leaves.add_raw(mesh, Props.material("foliage"))
	return mesh


## Ribbed columns that rise from one foot like the candles of a lamp, each with a flower on top that opens at night.
static func cactus(rng_seed: int, detail: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var b := MeshBuilder.new()
	var arms := rng.randi_range(4, 6)
	var ribs: int = 7
	var sides: int = [6, 14, 28][detail]
	for i in arms:
		var tall := rng.randf_range(1.1, 1.9) if i > 0 else rng.randf_range(2.4, 3.1)
		var angle := TAU * i / (arms - 1) + rng.randf_range(-0.3, 0.3)
		var out := Vector3(cos(angle), 0, sin(angle)) * (0.0 if i == 0 else rng.randf_range(0.55, 0.85))
		var wide := rng.randf_range(0.17, 0.23) * (1.25 if i == 0 else 0.9)
		var base := 0.0 if i == 0 else rng.randf_range(0.25, 0.6)
		var middle := func(t: float) -> Vector3: return Vector3.UP * (base + tall * t - 0.15) + out * (smoothstep(-0.15, 0.32, t)) - Vector3.UP * (0.22 * float(i > 0) * exp(-t * 6.0))
		var rows: int = [3, 6, 11][detail]
		var first := b.verts.size()
		for row in rows + 1:
			var t := float(row) / rows
			var fat := wide * (0.72 + 0.4 * sin(PI * minf(t * 0.75 + 0.2, 1.0))) * sqrt(maxf(1.0 - pow(t, 7.0), 0.0))
			for k in sides:
				var turn := TAU * k / sides
				var ridge := absf(cos(turn * ribs * 0.5)) if detail > 0 else 0.7
				var way := Vector3(cos(turn), 0, sin(turn))
				var tone := Color(0.10, 0.30, 0.27, 0.0).lerp(Color(0.52, 0.74, 0.50, 0.0), ridge * 0.75 + t * 0.2)
				b.add((middle.call(t) as Vector3) + way * fat * (0.78 + 0.24 * ridge), (way + Vector3.UP * (t * t * 1.4 - 0.1)).normalized(), tone, Vector2(0.25, 0.4 + t * 0.5), Vector2(0.0, lerpf(0.55, 1.0, minf(t * 3.0, 1.0)) * lerpf(0.7, 1.0, ridge)))
			if row > 0:
				b.join_loops(first + (row - 1) * sides, first + row * sides, sides)
		var top: Vector3 = middle.call(0.99)
		if detail > 0:
			for k in 6 if detail > 1 else 4:
				var turn := k * TAU / (6.0 if detail > 1 else 4.0) + i
				var way := Vector3(cos(turn), 0, sin(turn))
				b.leaf(top, (way * 0.8 + Vector3.UP).normalized(), Vector3.UP, 0.24, 0.13, Color(1.0, 0.44, 0.50, 0.30), (way + Vector3.UP).normalized(), 0.0, 1.0)
			b.ball(top + Vector3.UP * 0.05, Vector3.ONE * 0.05, 3, 5, Color(1.0, 0.86, 0.45, 0.9), Color(1.0, 0.7, 0.3, 0.8))
	return Wild.raw(b, Props.material("foliage"))


## Dry twigs, bent by the wind, with a few leaves like coins.
static func bush(rng_seed: int, detail: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var b := MeshBuilder.new()
	var tips := []
	for i in 6:
		var angle := TAU * i / 6.0 + rng.randf_range(-0.3, 0.3)
		Wild.branches(b, Vector3(0, -0.05, 0), (Vector3(cos(angle), 0.9, sin(angle)) + Vector3(0.35, 0, 0.1)).normalized(), 0.55, 0.035, 2 if detail > 1 else 1, rng, 4 if detail > 1 else 3, tips, 0.8, Color(0.52, 0.40, 0.33, 0.0))
	for tip: Array in tips:
		for i in 3 if detail > 1 else 2:
			var way := Vector3(rng.randf_range(-1, 1), rng.randf_range(0.0, 0.9), rng.randf_range(-1, 1)).normalized()
			var size := 0.17 if detail > 1 else 0.30
			b.leaf(tip[0] - tip[1] * rng.randf_range(0.0, 0.18), way, Vector3.UP, size, size * 0.62, Color(0.72, 0.46, 0.22, 0.0).lerp(Color(0.95, 0.76, 0.40, 0.0), rng.randf()), (way + Vector3.UP).normalized(), 0.03, rng.randf_range(0.75, 1.0))
	return Wild.raw(b, Props.material("foliage"))


# --- Stone ------------------------------------------------------------------

## Layers of red rock of uneven hardness: some stand out, some are eaten away.
static func ledge(rng_seed: int, detail: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var b := MeshBuilder.new()
	var y := -1.4
	for layer in 5:
		var tall := rng.randf_range(0.42, 0.85)
		var hard := layer % 2 == 0
		var wide := rng.randf_range(2.6, 3.3) * (1.0 if hard else 0.92)
		Props._slab(b, Vector3(rng.randf_range(-0.4, 0.4), y + tall, -0.12 * layer - (0.0 if hard else 0.35)), Vector3(wide, tall * (0.9 if hard else 1.15), rng.randf_range(1.5, 1.9)), rng.randf_range(-0.09, 0.09), detail if hard else maxi(detail - 2, 3), rng)
		y += tall * 1.55
	return Wild.smooth(b, rock())


## A tower that the wind has cut out of layers: a wide foot, a waist, and a hard stone that it carries.
static func hoodoo(rng_seed: int, sides: int, rows: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var noise := FastNoiseLite.new()
	noise.seed = rng_seed
	noise.frequency = 1.0
	var tall := rng.randf_range(13.0, 17.0)
	var waist := rng.randf_range(0.58, 0.72)
	var lean := Vector3(rng.randf_range(-0.9, 0.9), 0, rng.randf_range(-0.9, 0.9))
	var b := MeshBuilder.new()
	var spot := func(turn: float, t: float) -> Vector3:
		var y := t * tall
		var foot := 3.2 * exp(-t * 3.4) + 0.95
		var cap := 1.55 * exp(-pow((t - waist - 0.22) / 0.13, 2.0))
		var r := (foot + cap) * (1.0 - smoothstep(waist + 0.24, 1.0, t))
		r *= 1.0 + noise.get_noise_2d(y * 0.75, 3.0) * 0.42 + noise.get_noise_2d(y * 2.1, 9.0) * 0.20
		r *= 1.0 + noise.get_noise_3d(cos(turn) * 1.1, y * 0.13, sin(turn) * 1.1) * 0.55
		return lean * sin(t * 2.6) + Vector3(cos(turn) * r, y - 1.6, sin(turn) * r)
	var tone := func(t: float) -> Color:
		var band := noise.get_noise_2d(t * tall * 0.75, 3.0)
		return Color(1.16, 1.08, 1.0, 0.0) if band > 0.12 else (Color(0.86, 0.78, 0.76, 0.0) if band < -0.16 else Color(1.0, 0.94, 0.90, 0.0))
	Wild.lathe(b, sides, rows, spot, tone)
	return Wild.smooth(b, rock())


# --- What the builders left -------------------------------------------------

## `make(kit)` puts the stones together. The mesh has its own simpler versions for the distance.
static func _built(make: Callable, contact: float, reach: float) -> Dictionary:
	var kit := Kit.new(SEED + int(contact * 10.0), "dunes")
	make.call(kit)
	var mesh: ArrayMesh = kit.mesh()
	_sandy(mesh.surface_get_material(0))
	var shapes := []
	for solid in kit.solids:
		if solid.has("corners"):
			var hull := ConvexPolygonShape3D.new()
			hull.points = solid["corners"]
			shapes.append([hull, Vector3.ZERO])
		else:
			var hull := ConvexPolygonShape3D.new()
			var points := PackedVector3Array()
			for i in 8:
				points.append(solid["centre"] + solid["basis"] * (solid["size"] * 0.5 * Vector3(1 if i & 1 else -1, 1 if i & 2 else -1, 1 if i & 4 else -1)))
			hull.points = points
			shapes.append([hull, Vector3.ZERO])
	return { "near": mesh, "mass": mesh, "shadow": mesh, "shapes": shapes, "contact": contact, "reach": reach, "full": 90.0, "landmark": true }


## Warm stone with sand instead of moss, and light like the evening sun.
static func _sandy(material: ShaderMaterial) -> void:
	if material.has_meta("sandy"):
		return
	material.set_meta("sandy", true)
	var tints: PackedColorArray = material.get_shader_parameter("tints")
	for i in tints.size():
		if Ancient.LOOKS[i][0] == Ancient.ASHLAR_LAYER:
			tints[i] = Color(tints[i].r * 1.22, tints[i].g * 1.02, tints[i].b * 0.76, tints[i].a)
	material.set_shader_parameter("tints", tints)
	material.set_shader_parameter("moss_tint", Color(0.80, 0.62, 0.38))
	material.set_shader_parameter("moss_tex", load("res://assets/textures/sand_albedo.png"))
	material.set_shader_parameter("moss", 0.42)
	material.set_shader_parameter("energy", Color(1.0, 0.72, 0.28))
	material.set_shader_parameter("power", 0.75)


## A ring of 34 m across that fell from the sky and stuck in the sand. The road leads through it.
static func ring(kit: Kit) -> void:
	kit.place = Transform3D(Basis(Vector3.RIGHT, -0.20) * Basis(Vector3.BACK, 0.16), Vector3(0, 6.2, 0))
	var gap := [5, 17] # stones that are missing
	const COUNT := 26
	for i in COUNT:
		var a := TAU * i / COUNT
		var b := TAU * (i + 1) / COUNT
		if sin((a + b) * 0.5) * 17.0 < -11.0 or i in gap:
			continue
		kit.vault(kit.STONE if i % 3 else kit.PALE, Vector3.ZERO, 13.6, 17.0, 3.0, a, b, 1, 0.05, 0.12, 0, kit.PANEL if i % 2 else kit.PLAIN)
		kit.vault(kit.BRONZE, Vector3.ZERO, 13.25, 13.7, 2.2, a, b, 1, 0.02, 0.04)
		for z: float in [-1.0, 1.0]:
			kit.vault(kit.BRONZE, Vector3(0, 0, z * 1.55), 14.5, 14.75, 0.22, a, b, 1, 0.0, 0.03)
			kit.vault(kit.BRONZE, Vector3(0, 0, z * 1.55), 15.85, 16.1, 0.22, a, b, 1, 0.0, 0.03)
			var from := Vector3(cos(a), sin(a), 0)
			var to := Vector3(cos(b), sin(b), 0)
			var on := Vector3(0, 0, z * 1.53)
			if i % 4 != 1:
				kit.sheet(kit.ENERGY, PackedVector3Array([from * 15.15 + on, to * 15.15 + on, to * 15.45 + on, from * 15.45 + on]), Vector3(0, 0, z))
		var middle := Vector3(cos((a + b) * 0.5), sin((a + b) * 0.5), 0) * 15.3
		var corners := PackedVector3Array()
		for z: float in [-1.5, 1.5]:
			for p: Vector2 in [Vector2(a, 13.4), Vector2(b, 13.4), Vector2(a, 17.0), Vector2(b, 17.0)]:
				corners.append(Vector3(cos(p.x) * p.y, sin(p.x) * p.y, z))
		kit.solid_wedge(corners)
		if i % 6 == 2: # claws that once held it
			kit.tilted(kit.DARK, Transform3D(Basis(Vector3.BACK, (a + b) * 0.5), middle * 1.15), Vector3(2.6, 1.9, 3.8), 0.16, 0, kit.SIGN)
			kit.tilted(kit.BRONZE, Transform3D(Basis(Vector3.BACK, (a + b) * 0.5), middle * 1.245), Vector3(0.4, 1.3, 2.8), 0.08)
	# The two stones that are missing lie in front of it.
	kit.place = Transform3D.IDENTITY
	for spot: Array in [[Vector3(-10.5, 0.4, 9.0), 0.5, 0.5], [Vector3(12.5, 0.3, -8.0), 2.0, -0.35]]:
		kit.tilted(kit.STONE, Transform3D(Basis(Vector3.UP, spot[1]) * Basis(Vector3.BACK, spot[2]), spot[0]), Vector3(3.4, 3.3, 3.0), 0.14, 0, kit.PANEL, 0.2)
		kit.solid(spot[0], Vector3(3.2, 3.2, 3.0), spot[1])


## One rib of a hall whose roof is gone: it rises from the sand and bends inwards.
static func rib(kit: Kit, which: int) -> void:
	var whole := which != 1
	var stones := 9 if whole else 5
	const FAR := 9.5
	for i in stones:
		var a := PI - i * 0.155
		var b := a - 0.150
		var thick := lerpf(1.35, 0.75, i / 9.0)
		var from := Vector3(cos(a), sin(a) * 1.35, 0) * FAR + Vector3(FAR, -1.2, 0)
		var to := Vector3(cos(b), sin(b) * 1.35, 0) * FAR + Vector3(FAR, -1.2, 0)
		var way := (to - from).normalized()
		var out := way.cross(Vector3.BACK)
		var z := Vector3(0, 0, thick * 0.62)
		var w := out * thick
		var v := out * thick * 0.95
		var corners := PackedVector3Array([from - w - z, from + w - z, from + w + z, from - w + z, to - v - z, to + v - z, to + v + z, to - v + z])
		kit.block(kit.STONE if i % 3 else kit.PALE, corners, 0.10, 0, kit.PANEL if i % 3 == 1 else kit.PLAIN, 0.12 if i < 2 else 0.0)
		kit.solid_wedge(corners)
		if i % 3 == 2:
			var on := from.lerp(to, 0.94)
			kit.tilted(kit.BRONZE, Transform3D(Basis(out, way, Vector3.BACK), on), Vector3(thick * 2.2, 0.26, thick * 1.42), 0.05)
	if which == 2: # what is left of the ridge
		kit.gem(kit.EMBER, Vector3(8.2, 11.0, 0), 0.35, 1.7)


## A few flagstones of the old road, half under the sand.
static func _paving(which: int) -> Dictionary:
	var made := _built(func(kit: Kit) -> void:
		for i in 5:
			var x := (i % 2 - 0.5) * 1.5 + kit.random(-0.12, 0.12)
			if (i + which) % 4 != 3:
				kit.tilted(kit.STONE if (i + which) % 3 else kit.PALE, Transform3D(Basis(Vector3.UP, kit.random(-0.07, 0.07)) * Basis(Vector3.BACK, kit.random(-0.06, 0.06)) * Basis(Vector3.RIGHT, kit.random(-0.05, 0.05)), Vector3(x, 0.0, i * 0.82 - 1.6)), Vector3(1.38, 0.26, 1.42), 0.05, kit.DOWN, kit.PLAIN, kit.random(0.0, 0.25)), 0.0, 0.0)
	made["shapes"] = []
	made["seen"] = 150.0
	for key: String in ["mass", "shadow", "landmark", "reach"]:
		made.erase(key)
	return made


static func ruin(kit: Kit, which: int) -> void:
	match which:
		0:
			kit.place = Transform3D(Basis(Vector3.BACK, 0.22) * Basis(Vector3.RIGHT, 0.10), Vector3(0, -1.6, 0))
			kit.obelisk(Vector3.ZERO, 9.5, 2.0, 0.0, { "point": kit.EMBER })
		1:
			kit.place = Transform3D(Basis(Vector3.RIGHT, -0.16), Vector3(0, -1.2, 0))
			kit.pillar(Vector3.ZERO, 7.5, 1.5, 0.0, { "broken": 0.75, "moss": 0.05, "faces": [0.0, PI] })
			kit.place = Transform3D(Basis(Vector3.UP, 0.7) * Basis(Vector3.BACK, 1.45), Vector3(4.6, 0.55, 1.4))
			kit.pillar(Vector3.ZERO, 5.5, 1.2, 0.0, { "broken": 0.9 })
		2:
			kit.place = Transform3D(Basis(Vector3.BACK, -0.12), Vector3(0, -1.5, 0))
			kit.arch(Vector3.ZERO, 4.2, 6.0, 0.0, { "deep": 1.5, "pier": 1.4, "moss": 0.05 })
