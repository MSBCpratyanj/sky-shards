extends RefCounted
## Frostcrown: firs under snow, spires and cliffs of blue ice, a waterfall that stands still, rime crystals and frost flowers.

const MeshBuilder = preload("res://scripts/world/world_mesh.gd")
const Props = preload("res://scripts/world/world_props.gd")
const Wild = preload("res://scripts/biomes/wild.gd")

const SEED := 50211
const RIME := Color(0.62, 0.84, 1.0)
const LOOKS := {
	"Snow Fir": ["pine", [Color(0.86, 0.94, 0.98), Color(0.70, 0.86, 0.90)], 2.4],
	"Frostthorn": ["crown", [Color(0.74, 0.84, 0.95)], 1.0],
	"Rime Crystal": ["crystal", [Color(0.66, 0.90, 1.0), Color(0.80, 0.84, 1.0)], 1.6],
	"Snowed Boulder": ["stone", [Color(0.84, 0.90, 0.98), Color(0.72, 0.80, 0.92)], 1.3],
}


static func rock() -> ShaderMaterial:
	return Wild.stone("frost", { "tint": Color(0.70, 0.80, 0.98), "living": 0.2, "moss": 0.95, "cover": "snow", "cover_tint": Vector3(1.10, 0.72, 2.15), "brightness": 1.9 })


static func kinds(_world: Node3D) -> Dictionary:
	var firs: Array[Dictionary] = []
	for i in 3:
		var tall: float = [7.2, 9.4, 5.4][i]
		firs.append({ "near": fir(tall, SEED + i, 3), "far": fir(tall, SEED + i, 2), "shadow": fir(tall, SEED + i, 1), "distant": fir(tall, SEED + i, 1), "mass": fir(tall, SEED + i, 0),
				"contact": 0.7, "shapes": [Wild.post(0.32, tall * 0.8)] })
	var bushes: Array[Dictionary] = []
	for i in 2:
		bushes.append({ "near": thorn(SEED + 10 + i, 2), "distant": thorn(SEED + 10 + i, 1), "contact": 0.6, "seen": 160.0, "shapes": [Wild.post(0.4, 1.0)] })
	var gems: Array[Dictionary] = []
	for i in 3:
		var mesh := star([1.35, 1.75, 1.1][i], SEED + 20 + i)
		gems.append({ "near": mesh, "shapes": [[mesh.create_convex_shape(), Vector3.ZERO]], "contact": 1.0, "glow": RIME, "seen": 300.0 })
	var stones: Array[Dictionary] = []
	for i in 3:
		var size: float = [1.0, 1.35, 0.8][i]
		var mesh := Wild.clad(Props.boulder(size, SEED + 30 + i, 7), rock())
		stones.append({ "near": mesh, "distant": Wild.clad(Props.boulder(size, SEED + 30 + i, 4, 1), rock()), "shapes": [[mesh.create_convex_shape(), Vector3.ZERO]], "contact": 1.1 })
	var cliffs: Array[Dictionary] = []
	for i in 4:
		var mesh := serac(SEED + 40 + i, 2)
		cliffs.append({ "near": mesh, "distant": serac(SEED + 40 + i, 1), "shapes": [[mesh.create_convex_shape(), Vector3.ZERO]], "contact": 1.6 })
	var spires: Array[Dictionary] = []
	for i in 3:
		var low := spire(SEED + 50 + i, 1, 13.0, 0.10, 5)
		spires.append({ "near": spire(SEED + 50 + i, 3, 13.0, 0.10, 5), "distant": low, "mass": low, "shadow": low, "shapes": [[low.create_trimesh_shape(), Vector3.ZERO]], "contact": 2.4, "reach": 8.0, "full": 90.0, "landmark": true })
	var crown: Array[Dictionary] = []
	for i in 2:
		var low := spire(SEED + 60 + i, 1, 27.0, 0.24, 4)
		crown.append({ "near": spire(SEED + 60 + i, 4, 27.0, 0.24, 4), "distant": low, "mass": low, "shadow": low, "shapes": [[low.create_trimesh_shape(), Vector3.ZERO]], "contact": 3.4, "reach": 18.0, "full": 120.0, "landmark": true })
	var blocks: Array[Dictionary] = []
	for i in 2:
		var low := spire(SEED + 70 + i, 1, 4.2, 0.16, 4)
		blocks.append({ "near": spire(SEED + 70 + i, 2, 4.2, 0.16, 4), "distant": low, "shapes": [[low.create_convex_shape(), Vector3.ZERO]], "contact": 1.0 })
	var fall := frozen_fall(1)
	var span := bridge(1)
	return {
		"frost_pine": ["wood", "Snow Fir", firs, 3, 6],
		"frost_bush": ["wood", "Frostthorn", bushes, 1, 2],
		"frost_crystal": ["rime", "Rime Crystal", gems, 1, 3],
		"frost_boulder": ["stone", "Snowed Boulder", stones, 2, 5],
		"frost_cliff": ["", "", cliffs, 1, 1],
		"frost_ice": ["", "", blocks, 1, 1],
		"frost_spire": ["", "", spires, 1, 1],
		"frost_crown": ["", "", crown, 1, 1],
		"frost_fall": ["", "", [{ "near": frozen_fall(2), "distant": fall, "mass": fall, "shadow": fall, "shapes": [[fall.create_trimesh_shape(), Vector3.ZERO]], "contact": 0.1, "reach": 18.0, "full": 100.0, "landmark": true }], 1, 1],
		"frost_arch": ["", "", [{ "near": bridge(2), "distant": span, "mass": span, "shadow": span, "shapes": [[span.create_trimesh_shape(), Vector3.ZERO]], "contact": 0.1, "reach": 14.0, "full": 100.0, "landmark": true }], 1, 1],
	}


static func plants() -> Dictionary:
	return {
		"frost_flower": Wild.plant(flower()),
		"frost_tuft": Wild.plant(Wild.tuft(10, 0.5, 0.05, Color(0.46, 0.58, 0.66, 0.0), Color(0.86, 0.94, 1.0, 0.0), 0.7, 4)),
		"frost_shards": shards(),
	}


# --- Plants -----------------------------------------------------------------

## A fir whose boughs carry snow: under each white cushion some dark green looks out. detail 3 near ... 0 outline.
static func fir(tall: float, rng_seed: int, detail: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var mesh := ArrayMesh.new()
	var leaves := MeshBuilder.new()
	var wood := MeshBuilder.new() if detail > 1 else leaves
	var stem := Color.WHITE if detail > 1 else Color(0.30, 0.24, 0.30, 0.0)
	wood.tube(PackedVector3Array([Vector3(0, -0.3, 0), Vector3(0, 0.3, 0), Vector3(0.1, tall * 0.5, 0), Vector3(0.05, tall * 0.96, 0)]), PackedFloat32Array([0.36, 0.23, 0.14, 0.03]), [3, 4, 5, 8][detail], stem, stem, 2.0, 0.04)
	var dark := Color(0.07, 0.24, 0.27, 0.0)
	var green := Color(0.20, 0.46, 0.44, 0.0)
	var white := Color(0.86, 0.93, 1.0, 0.0)
	if detail == 0:
		for ring in 3:
			var t := ring / 3.0
			var y := lerpf(0.16, 0.66, t) * tall
			var wide := tall * lerpf(0.24, 0.12, t)
			for k in 6:
				var a := TAU * (k + ring * 0.5) / 6.0
				var b := TAU * (k + 1 + ring * 0.5) / 6.0
				var out := Vector3(cos((a + b) * 0.5), 0.7, sin((a + b) * 0.5))
				var top := Vector3(0, y + tall * 0.36, 0)
				var p := Vector3(cos(a) * wide, y - 0.2, sin(a) * wide)
				var q := Vector3(cos(b) * wide, y - 0.2, sin(b) * wide)
				leaves.facet(p, q, top, out, green.lerp(white, 0.62 if k % 2 else 0.80), Vector2(0.2, 0.4), Vector2(0.2, 0.4), Vector2(0.2, 1))
				leaves.facet(p, q, Vector3(0, y + 0.1, 0), Vector3.DOWN, dark, Vector2(0.2, 0.4), Vector2(0.2, 0.4), Vector2(0.2, 0.3))
		for i in leaves.verts.size():
			leaves.uv2s[i] = Vector2(0, 1)
		return Wild.raw(leaves, Props.material("foliage"))
	var rings: int = [0, 7, 10, 13][detail]
	for ring in rings:
		var t := (ring + 0.2) / rings
		var y := lerpf(tall * 0.15, tall * 0.96, t)
		var wide := lerpf(tall * 0.27, 0.25, pow(t, 0.85))
		var count := int(lerpf(9.0, 5.0, t) * [0.0, 0.75, 1.15, 1.4][detail])
		var turn := rng.randf() * TAU
		for i in count:
			var angle := turn + TAU * i / count + rng.randf_range(-0.2, 0.2)
			var out := Vector3(cos(angle), 0, sin(angle))
			var droop := rng.randf_range(0.42, 0.68) * (1.15 - t * 0.6)
			var along := (out + Vector3.DOWN * droop).normalized()
			var up := (Vector3.UP + out * droop).normalized()
			var long := wide * rng.randf_range(0.85, 1.12)
			var from := Vector3(0.08, y, 0) + out * 0.05
			var width: float = long * [0.0, 0.92, 0.52, 0.22][detail]
			var tone := dark.lerp(green, clampf(t * 0.5 + rng.randf_range(0.05, 0.45), 0.0, 1.0))
			leaves.leaf(from, along, up, long, width, tone, (up + out * 0.8).normalized(), 0.006, lerpf(0.55, 0.95, t))
			var load := rng.randf_range(0.62, 0.90)
			leaves.leaf(from + along * long * 0.10 + up * long * 0.055, along, up, long * load, width * 0.70, white.darkened(rng.randf_range(0.0, 0.10)), (up + Vector3.UP * 0.4).normalized(), 0.004, lerpf(0.82, 1.0, t))
			if detail > 2:
				for side: float in [-1.0, 1.0]: # twigs like a comb, shorter towards the tip, each with its own snow
					for twig in 4:
						var k := 0.16 + twig * 0.20
						var way := (along + out.cross(Vector3.UP) * side * rng.randf_range(0.75, 1.0) + Vector3.DOWN * 0.12).normalized()
						var reach := long * (0.50 - k * 0.34) * rng.randf_range(0.85, 1.15)
						var root := from + along * long * k
						leaves.leaf(root, way, up, reach, reach * 0.42, tone.lightened(rng.randf_range(0.0, 0.10)), (up + way * 0.5).normalized(), 0.008, lerpf(0.6, 1.0, t))
						if twig % 2 == 0 or rng.randf() < 0.4:
							leaves.leaf(root + up * long * 0.035, way, up, reach * 0.74, reach * 0.30, white, (up + Vector3.UP * 0.4).normalized(), 0.006, 1.0)
	leaves.leaf(Vector3(0.05, tall * 0.9, 0), Vector3.UP, Vector3.BACK, tall * 0.14, 0.22, white, Vector3.UP, 0.006, 1.0)
	if wood != leaves:
		wood.add_smooth(mesh, Wild.bark("frost", Color(0.80, 0.80, 0.92), 0.7), true)
	leaves.add_raw(mesh, Props.material("foliage"))
	return mesh


## Bare twigs covered with frost, with cold berries that shine.
static func thorn(rng_seed: int, detail: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var b := MeshBuilder.new()
	var tips := []
	for i in 5:
		var angle := TAU * i / 5.0 + rng.randf_range(-0.3, 0.3)
		Wild.branches(b, Vector3(0, -0.05, 0), Vector3(cos(angle), 1.3, sin(angle)).normalized(), 0.6, 0.032, detail, rng, 4 if detail > 1 else 3, tips, 0.7, Color(0.62, 0.74, 0.88, 0.0))
	for i in tips.size():
		var tip: Array = tips[i]
		if i % 3 == 0:
			b.ball(tip[0], Vector3.ONE * (0.045 if detail > 1 else 0.07), 3, 5, Color(0.55, 0.86, 1.0, 0.8), Color(0.30, 0.55, 1.0, 0.7))
		else:
			b.leaf(tip[0] - tip[1] * 0.05, tip[1], Vector3.UP, 0.20, 0.07, Color(0.88, 0.95, 1.0, 0.0), Vector3.UP, 0.02, 1.0)
	return Wild.raw(b, Props.material("foliage"))


## Six feathers of ice around a heart that glows.
static func flower() -> MeshBuilder:
	var b := MeshBuilder.new()
	for ring in 2:
		for i in 6:
			var angle := TAU * (i + ring * 0.5) / 6.0
			var out := Vector3(cos(angle), 0, sin(angle))
			var way := (out + Vector3.UP * (0.55 + ring * 0.9)).normalized()
			b.leaf(Vector3.UP * 0.14, way, Vector3.UP, 0.20 - ring * 0.05, 0.085, Color(0.58, 0.82, 1.0, 0.16).lerp(Color(0.92, 0.96, 1.0, 0.25), ring), (out + Vector3.UP).normalized(), 0.004, 1.0)
	b.ball(Vector3.UP * 0.18, Vector3(0.028, 0.04, 0.028), 3, 6, Color(0.80, 1.0, 1.0, 0.9), Color(0.40, 0.75, 1.0, 0.8))
	b.tube(PackedVector3Array([Vector3.ZERO, Vector3.UP * 0.16]), PackedFloat32Array([0.012, 0.009]), 3, Color(0.44, 0.66, 0.74, 0.0), Color(0.60, 0.82, 0.90, 0.0))
	for i in 4:
		var angle := i * 1.7 + 0.4
		var out := Vector3(cos(angle), 0, sin(angle))
		b.leaf(Vector3.ZERO, (out + Vector3.UP * 0.35).normalized(), Vector3.UP, 0.16, 0.05, Color(0.50, 0.70, 0.78, 0.0), (out + Vector3.UP).normalized(), 0.0, 0.9)
	return b


# --- Ice --------------------------------------------------------------------

static func shards() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED + 5
	var b := MeshBuilder.new()
	for i in 5:
		var angle := rng.randf() * TAU
		_column(b, Vector3(cos(angle), 0, sin(angle)) * rng.randf_range(0.0, 0.28) - Vector3.UP * 0.05, Vector3(rng.randf_range(-0.8, 0.8), 1.0, rng.randf_range(-0.8, 0.8)).normalized(), rng.randf_range(0.10, 0.30), rng.randf_range(0.03, 0.07), 4, 1, rng, 1.0)
	return Wild.flat(b, Wild.ice("bare", 0.0))


## A column of ice with flat sides that gets thinner in uneven steps.
static func _column(b: MeshBuilder, foot: Vector3, way: Vector3, tall: float, wide: float, sides: int, rows: int, rng: RandomNumberGenerator, blunt := 0.0, bend := Vector3.ZERO) -> void:
	var side := way.cross(Vector3.FORWARD if absf(way.z) < 0.9 else Vector3.RIGHT).normalized()
	var other := way.cross(side)
	var turn := rng.randf() * TAU
	var spread := PackedFloat32Array()
	var ends := PackedFloat32Array()
	for i in sides:
		spread.append(rng.randf_range(0.78, 1.18))
		ends.append(rng.randf_range(0.80, 0.93))
	var steps := PackedFloat32Array()
	for row in rows + 1:
		var t := float(row) / rows
		steps.append(lerpf(1.0, 0.42 + blunt * 0.3, t) * (rng.randf_range(0.93, 1.07) if row > 0 else 1.12))
	var spot := func(k: int, row: int) -> Vector3:
		var i := k % sides
		var t := float(row) / rows
		var angle := turn + TAU * i / sides + 0.12 * sin(i * 2.7)
		return foot + way * tall * t * ends[i] + bend * t * t + (side * cos(angle) + other * sin(angle)) * wide * spread[i] * steps[row]
	var tone := func() -> Color:
		var v := rng.randf_range(0.90, 1.08)
		return Color(v, v, v, 0.0)
	for k in sides:
		var color: Color = tone.call()
		for row in rows:
			var out: Vector3 = (spot.call(k, row) + spot.call(k + 1, row)) * 0.5 - foot - way * tall * row / rows * 0.87 - bend * pow(float(row) / rows, 2.0)
			b.facet(spot.call(k, row), spot.call(k + 1, row), spot.call(k + 1, row + 1), out, color, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO)
			b.facet(spot.call(k, row), spot.call(k + 1, row + 1), spot.call(k, row + 1), out, color, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO)
		b.facet(spot.call(k, rows), spot.call(k + 1, rows), foot + way * tall + bend * 1.05 + side * wide * 0.16, way + ((spot.call(k, rows) as Vector3) - foot - way * tall * 0.87 - bend) * 0.4 / wide, color.lightened(0.06), Vector2.ZERO, Vector2.ZERO, Vector2.ZERO)


## A tower of ice with smaller ones at its foot. `lean` lets it hang over towards +z.
static func spire(rng_seed: int, rows: int, tall: float, lean: float, small: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var b := MeshBuilder.new()
	var way := Vector3(rng.randf_range(-0.05, 0.05), 1.0, lean).normalized()
	rng.seed = rng_seed + 1
	_column(b, Vector3(0, -1.5, 0), way, tall, tall * 0.105, 7, rows, rng, 0.0, Vector3(0, 0, lean * tall * 0.35))
	for i in small:
		rng.seed = rng_seed * 10 + i # the same in every version
		var angle := TAU * i / small + rng.randf_range(-0.4, 0.4)
		var out := Vector3(cos(angle), 0, sin(angle))
		var high := tall * rng.randf_range(0.22, 0.62) * (0.8 if out.z > 0.3 else 1.0)
		_column(b, out * tall * rng.randf_range(0.09, 0.14) - Vector3.UP * 1.4, (Vector3.UP + out * rng.randf_range(0.10, 0.34) + Vector3(0, 0, lean * 0.6)).normalized(), high, high * rng.randf_range(0.11, 0.15), 6, maxi(rows - 1, 1), rng)
	return Wild.flat(b, Wild.ice("", 0.45))


## A broken block of the glacier, for its front: 6 m wide, 5 m high, looks towards +z.
static func serac(rng_seed: int, rows: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var b := MeshBuilder.new()
	for i in 6:
		rng.seed = rng_seed * 10 + i
		var x := (i - 2.5) * 1.05 + rng.randf_range(-0.2, 0.2)
		_column(b, Vector3(x, -1.9, rng.randf_range(-0.7, 0.5)), Vector3(rng.randf_range(-0.10, 0.10), 1.0, rng.randf_range(-0.12, 0.10)).normalized(), rng.randf_range(4.0, 7.2), rng.randf_range(0.85, 1.35), 5, rows, rng, 1.6)
	return Wild.flat(b, Wild.ice("", 0.62))


## A star of needles that grow from one point.
static func star(size: float, rng_seed: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var b := MeshBuilder.new()
	for i in 15:
		var turn := i * 2.39996
		var up := lerpf(1.0, 0.12, i / 14.0)
		var flat := sqrt(1.0 - up * up)
		var way := Vector3(cos(turn) * flat, up, sin(turn) * flat)
		var long := size * lerpf(1.7, 0.8, i / 14.0) * rng.randf_range(0.8, 1.15)
		Props._crystal(b, Vector3(0, 0.05, 0) + way * 0.08, way, long, long * rng.randf_range(0.055, 0.085), RIME.lerp(Color(0.80, 0.80, 1.0), rng.randf() * 0.7), rng)
	var mesh := Wild.raw(b, Props.material("prop_crystal"))
	var foot := MeshBuilder.new()
	Props._stone(foot, Vector3(0, -0.05, 0), Vector3(0.62, 0.20, 0.58) * size, 5, rng)
	return Wild.smooth(foot, rock(), mesh)


## The waterfall that stopped: curtains of ice 34 m wide and 23 m high that look towards +z. In the middle, over the cave,
## they hang free.
static func frozen_fall(detail: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	var b := MeshBuilder.new()
	const HIGH := 22.0
	for layer in 2:
		var count: int = [17, 22][layer]
		for i in count:
			rng.seed = SEED + 300 + layer * 100 + i
			var share := (i + 0.5) / count * 2.0 - 1.0
			var x: float = share * [17.5, 15.5][layer] + rng.randf_range(-0.35, 0.35)
			var top: float = HIGH + 0.6 - share * share * 1.5 + rng.randf_range(-0.6, 0.4)
			var foot: float = -1.0 if absf(x) > 6.2 else 8.4 + (6.2 - absf(x)) * 0.35 + rng.randf_range(-1.2, 1.2) + layer * 1.3
			if absf(x) > 6.2 and rng.randf() < 0.22 and layer == 1:
				foot = rng.randf_range(4.0, 11.0) # broken off
			var wide: float = rng.randf_range(0.75, 1.35) * [1.25, 0.85][layer]
			var out: float = [0.4, 1.7][layer] + rng.randf_range(-0.2, 0.5)
			var hangs := foot > 0.0
			var rows := 9 if detail > 1 else 4
			var spot := func(turn: float, t: float) -> Vector3:
				var y := lerpf(foot, top, t)
				var bulge := 1.0 + 0.16 * sin(y * 0.9 + i * 1.7) + 0.09 * sin(y * 2.3 + i)
				var r: float = wide * bulge * (minf(t * 3.2 + 0.06, 1.0) if hangs else 1.0 + 0.9 * exp(-t * 7.0))
				var ridge := 1.0 + 0.10 * cos(turn * 3.0 + i)
				var slope := -2.6 * pow(t, 5.0) + 1.0 * (1.0 - t) # it curves over the edge
				return Vector3(x + cos(turn) * r * ridge, y - 0.9 * pow(maxf(t - 0.86, 0.0) / 0.14, 2.0), out + slope + sin(turn) * r * ridge * 0.85)
			var v := rng.randf_range(0.92, 1.10)
			Wild.lathe(b, 8 if detail > 1 else 5, rows, spot, func(_t: float) -> Color: return Color(v, v, v, 0.06))
	return Wild.smooth(b, Wild.ice("fall", 0.30, Color(0.14, 0.50, 0.76), Color(0.78, 0.95, 1.0)))


## A bow of ice across 17 m that one walks through.
static func bridge(detail: int) -> ArrayMesh:
	var noise := FastNoiseLite.new()
	noise.seed = SEED + 8
	noise.frequency = 0.22
	var b := MeshBuilder.new()
	var rows := 26 if detail > 1 else 11
	var sides := 11 if detail > 1 else 6
	var spot := func(turn: float, t: float) -> Vector3:
		var a := PI * (1.12 - t * 1.24)
		var middle := Vector3(cos(a) * 9.5, sin(a) * 11.0, sin(t * 5.0) * 1.0)
		var out := Vector3(cos(a), sin(a), 0)
		var r := lerpf(3.3, 1.35, sin(clampf(t, 0.0, 1.0) * PI)) * (1.0 + noise.get_noise_3dv(middle + out * cos(turn) * 3.0 + Vector3.BACK * sin(turn) * 3.0) * 0.55)
		return middle + out * cos(turn) * r + Vector3.BACK * -sin(turn) * r * 1.05
	Wild.lathe(b, sides, rows, spot, func(_t: float) -> Color: return Color(1.0, 1.0, 1.0, 0.0))
	for i in 9 if detail > 1 else 5: # icicles below it
		var rng := RandomNumberGenerator.new()
		rng.seed = SEED + 90 + i
		var a := PI * lerpf(0.72, 0.28, i / (8.0 if detail > 1 else 4.0))
		_column(b, Vector3(cos(a) * 8.6, sin(a) * 9.9, sin((1.12 - a / PI) / 1.24 * 5.0) + rng.randf_range(-0.6, 0.6)), Vector3.DOWN, rng.randf_range(1.2, 3.4), 0.30, 5, 1, rng, -0.8)
	return Wild.smooth(b, Wild.ice("", 0.5))
