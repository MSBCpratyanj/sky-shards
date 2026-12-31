extends RefCounted
## Emberfell: basalt in columns, teeth of black stone on a crater, burnt trees whose last leaves still glow, emberstone, smoke.

const MeshBuilder = preload("res://scripts/world/world_mesh.gd")
const Props = preload("res://scripts/world/world_props.gd")
const Wild = preload("res://scripts/biomes/wild.gd")

const SEED := 60318
const EMBER := Color(1.0, 0.22, 0.10)
const LOOKS := {
	"Cinder Tree": ["crown", [Color(0.86, 0.32, 0.16), Color(0.42, 0.26, 0.26)], 2.2],
	"Emberstone": ["crystal", [Color(1.0, 0.36, 0.16), Color(1.0, 0.24, 0.16)], 1.6],
	"Basalt Columns": ["stone", [Color(0.40, 0.36, 0.42), Color(0.34, 0.31, 0.37)], 1.4],
	"Cinder Boulder": ["stone", [Color(0.32, 0.28, 0.32), Color(0.38, 0.32, 0.35)], 1.3],
}


static func rock() -> ShaderMaterial:
	return Wild.stone("ember", { "albedo": "basalt", "tint": Color(0.80, 0.73, 0.78), "living": 0.8, "moss": 0.30, "cover": "ash", "cover_tint": Vector3(0.95, 0.55, 1.50), "brightness": 1.25, "tiles": 0.42 })


static func kinds(_world: Node3D) -> Dictionary:
	var trees: Array[Dictionary] = []
	for i in 3:
		var tall: float = [5.6, 7.2, 4.4][i]
		trees.append({ "near": tree(tall, SEED + i, 3), "far": tree(tall, SEED + i, 2), "shadow": tree(tall, SEED + i, 2), "distant": tree(tall, SEED + i, 1), "mass": tree(tall, SEED + i, 0),
				"contact": 0.7, "shapes": [Wild.post(0.3, tall * 0.7)] })
	var gems: Array[Dictionary] = []
	for i in 3:
		var mesh := geode([1.0, 1.3, 0.8][i], SEED + 20 + i)
		gems.append({ "near": mesh, "shapes": [[mesh.create_convex_shape(), Vector3.ZERO]], "contact": 1.1, "glow": EMBER, "seen": 300.0 })
	var stones: Array[Dictionary] = []
	for i in 3:
		var size: float = [1.0, 1.35, 0.8][i]
		var mesh := Wild.clad(Props.boulder(size, SEED + 30 + i, 7), rock())
		stones.append({ "near": mesh, "distant": Wild.clad(Props.boulder(size, SEED + 30 + i, 4, 1), rock()), "shapes": [[mesh.create_convex_shape(), Vector3.ZERO]], "contact": 1.1 })
	var small: Array[Dictionary] = []
	for i in 3:
		var mesh := columns(SEED + 40 + i, 0.34, Vector2(1.25, 1.1), 2.1, 0.0)
		small.append({ "near": mesh, "shapes": [[mesh.create_convex_shape(), Vector3.ZERO]], "contact": 1.2 })
	var pipes: Array[Dictionary] = []
	for i in 3:
		var mesh := columns(SEED + 50 + i, 0.62, Vector2(4.2, 2.4), [10.5, 13.0, 8.6][i], 0.55)
		pipes.append({ "near": mesh, "distant": mesh, "mass": columns(SEED + 50 + i, 1.5, Vector2(4.2, 2.4), [10.5, 13.0, 8.6][i], 0.55), "shadow": mesh, "shapes": [[mesh.create_trimesh_shape(), Vector3.ZERO]],
				"contact": 2.6, "reach": 6.0, "landmark": true })
	var cliffs: Array[Dictionary] = []
	for i in 4:
		var mesh := columns(SEED + 60 + i, 0.66, Vector2(3.0, 1.7), 5.6, 0.35, -2.6)
		cliffs.append({ "near": mesh, "distant": columns(SEED + 60 + i, 1.1, Vector2(3.0, 1.7), 5.6, 0.35, -2.6), "shapes": [[mesh.create_convex_shape(), Vector3.ZERO]], "contact": 1.6 })
	var teeth: Array[Dictionary] = []
	for i in 3:
		var low := tooth(SEED + 70 + i, 6, 5)
		teeth.append({ "near": tooth(SEED + 70 + i, 11, 14), "distant": tooth(SEED + 70 + i, 8, 8), "mass": low, "shadow": low, "shapes": [[low.create_trimesh_shape(), Vector3.ZERO]],
				"contact": 2.6, "reach": 8.0, "full": 110.0, "landmark": true })
	var vents: Array[Dictionary] = []
	for i in 2:
		var mesh := vent(SEED + 80 + i, true)
		vents.append({ "near": mesh, "distant": vent(SEED + 80 + i, false), "shapes": [[mesh.create_convex_shape(), Vector3.ZERO]], "contact": 2.0, "glow": Color(1.0, 0.42, 0.12), "seen": 400.0 })
	var span := bridge(9)
	var clouds := smoke()
	return {
		"ember_tree": ["wood", "Cinder Tree", trees, 3, 5],
		"ember_crystal": ["emberstone", "Emberstone", gems, 1, 3],
		"ember_basalt": ["stone", "Basalt Columns", small, 3, 6],
		"ember_boulder": ["stone", "Cinder Boulder", stones, 2, 5],
		"ember_columns": ["", "", pipes, 1, 1],
		"ember_cliff": ["", "", cliffs, 1, 1],
		"ember_spine": ["", "", teeth, 1, 1],
		"ember_vent": ["", "", vents, 1, 1],
		"ember_bridge": ["", "", [{ "near": bridge(18), "distant": span, "mass": span, "shapes": [[span.create_trimesh_shape(), Vector3.ZERO]], "contact": 0.1, "reach": 7.0 }], 1, 1],
		"ember_smoke": ["", "", [{ "near": clouds, "distant": clouds, "mass": clouds, "shapes": [], "contact": 0.0, "reach": 60.0, "landmark": true }], 1, 1],
	}


static func plants() -> Dictionary:
	var bloom := Wild.tuft(7, 0.18, 0.05, Color(0.30, 0.26, 0.16, 0.0), Color(0.60, 0.52, 0.18, 0.0), 1.3, 5)
	for i in 7: # crusts of sulphur in the shape of petals
		var out := Vector3(cos(i * TAU / 7.0), 0, sin(i * TAU / 7.0))
		bloom.leaf(Vector3.UP * 0.13, (out + Vector3.UP * 0.7).normalized(), Vector3.UP, 0.12, 0.08, Color(1.0, 0.86, 0.22, 0.14), (out + Vector3.UP).normalized(), 0.0, 1.0)
	bloom.ball(Vector3.UP * 0.16, Vector3(0.03, 0.035, 0.03), 3, 6, Color(1.0, 0.50, 0.14, 0.9), Color(1.0, 0.30, 0.08, 0.8))
	return {
		"ember_grass": Wild.plant(Wild.tuft(11, 0.50, 0.045, Color(0.15, 0.09, 0.12, 0.0), Color(0.66, 0.20, 0.12, 0.05), 0.8, 3)),
		"ember_bloom": Wild.plant(bloom),
		"ember_cinders": Wild.clad(Props.pebbles(SEED + 3), rock()),
	}


# --- Stone ------------------------------------------------------------------

## Six-sided columns side by side, `half` metres to each side. In front (+z) they are lower: `stairs` 0 none ... 1 much.
## Only the sides that can be seen are made.
static func columns(rng_seed: int, wide: float, half: Vector2, tall: float, stairs: float, foot := -0.8) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var noise := FastNoiseLite.new()
	noise.seed = rng_seed
	noise.frequency = 0.16
	var b := MeshBuilder.new()
	var high := {} # Vector2i -> height
	var step_x := wide * 1.5
	var step_z := wide * sqrt(3.0)
	var spot := func(k: Vector2i) -> Vector2: return Vector2(k.x * step_x, (k.y + 0.5 * absi(k.x % 2)) * step_z)
	for i in range(-ceili(half.x / step_x), ceili(half.x / step_x) + 1):
		for j in range(-ceili(half.y / step_z), ceili(half.y / step_z) + 1):
			var k := Vector2i(i, j)
			var at: Vector2 = spot.call(k)
			var away := Vector2(at.x / half.x, at.y / half.y).length()
			if away > 1.02:
				continue
			var share := 1.0 - 0.45 * away * away - stairs * clampf(at.y / half.y * 0.5 + 0.5, 0.0, 1.0) * 0.8
			share *= 1.0 + noise.get_noise_2dv(at) * 0.55
			high[k] = maxf(tall * share, tall * 0.08) + (float(absi(hash([rng_seed, roundi(at.x * 2.0), roundi(at.y * 2.0)])) % 100) / 100.0 - 0.5) * tall * 0.10
	for k: Vector2i in high:
		var at: Vector2 = spot.call(k)
		var top: float = high[k]
		var v := rng.randf_range(0.84, 1.14)
		var tone := Color(v, v, v, 0.0)
		var tilt := Vector2(rng.randf_range(-0.10, 0.10), rng.randf_range(-0.10, 0.10)) * wide
		for side in 6:
			var a := TAU * side / 6.0
			var c := TAU * (side + 1) / 6.0
			var out := Vector3(cos((a + c) * 0.5), 0, sin((a + c) * 0.5))
			var p := Vector3(at.x + cos(a) * wide * 0.985, 0, at.y + sin(a) * wide * 0.985)
			var q := Vector3(at.x + cos(c) * wide * 0.985, 0, at.y + sin(c) * wide * 0.985)
			var from := foot
			var towards := at + Vector2(out.x, out.z) * step_z
			for near: Vector2i in [k + Vector2i(1, 0), k + Vector2i(1, 1), k + Vector2i(1, -1), k + Vector2i(-1, 0), k + Vector2i(-1, 1), k + Vector2i(-1, -1), k + Vector2i(0, 1), k + Vector2i(0, -1)]:
				if high.has(near) and (spot.call(near) as Vector2).distance_to(towards) < wide * 0.3:
					from = maxf(foot, high[near] - 0.12)
			var y_p := top + Vector2(cos(a), sin(a)).dot(tilt)
			var y_q := top + Vector2(cos(c), sin(c)).dot(tilt)
			if from < minf(y_p, y_q):
				var bevel := wide * 0.10
				b.facet(p + Vector3.UP * from, q + Vector3.UP * from, q + Vector3.UP * (y_q - bevel), out, tone, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO)
				b.facet(p + Vector3.UP * from, q + Vector3.UP * (y_q - bevel), p + Vector3.UP * (y_p - bevel), out, tone, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO)
				var middle := Vector3(at.x, 0, at.y)
				var pi := p.lerp(middle, 0.12) + Vector3.UP * y_p
				var qi := q.lerp(middle, 0.12) + Vector3.UP * y_q
				b.facet(p + Vector3.UP * (y_p - bevel), q + Vector3.UP * (y_q - bevel), qi, out + Vector3.UP, tone.lightened(0.12), Vector2.ZERO, Vector2.ZERO, Vector2.ZERO)
				b.facet(p + Vector3.UP * (y_p - bevel), qi, pi, out + Vector3.UP, tone.lightened(0.12), Vector2.ZERO, Vector2.ZERO, Vector2.ZERO)
			var inner := Vector3(at.x, top, at.y)
			var share := 0.12 if from < minf(y_p, y_q) else 0.0
			b.facet(p.lerp(Vector3(at.x, 0, at.y), share) + Vector3.UP * y_p, q.lerp(Vector3(at.x, 0, at.y), share) + Vector3.UP * y_q, inner, Vector3.UP, tone, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO)
	return Wild.flat(b, rock())


## A black tooth on the brink, 13 m high, bent outwards and torn at its edge.
static func tooth(rng_seed: int, sides: int, rows: int) -> ArrayMesh:
	var noise := FastNoiseLite.new()
	noise.seed = rng_seed
	noise.frequency = 0.17
	noise.fractal_octaves = 3
	var b := MeshBuilder.new()
	for part in 3:
		var side: float = [0.0, -3.6, 3.3][part]
		var tall: float = [13.0, 7.6, 5.8][part] * (1.0 + noise.get_noise_1d(part * 40.0) * 0.4)
		var spot := func(turn: float, t: float) -> Vector3:
			var r := 2.9 * tall / 13.0 * (1.0 - pow(t, 1.35)) + 0.12
			var middle := Vector3(side * (1.0 - t * 0.25) + sin(t * 2.4 + part) * 0.5, t * (tall + 2.2) - 2.2, part * 0.5 + 2.8 * t * t * tall / 13.0)
			var at := middle + Vector3(cos(turn) * 1.35, 0, sin(turn) * 0.72) * r
			var push := noise.get_noise_3dv(at * Vector3(1.6, 0.55, 1.6)) * 1.5 + absf(noise.get_noise_3dv(at * 2.7)) * 0.5
			return at + Vector3(cos(turn), 0, sin(turn)) * push * minf(r, 1.0)
		Wild.cut(b, sides, rows, spot, func(t: float) -> Color: return Color(0.94, 0.94, 0.94, 0.0) * lerpf(0.86, 1.1, t))
	return Wild.flat(b, rock())


## A small cone that breathes fire.
static func vent(rng_seed: int, fine: bool) -> ArrayMesh:
	var noise := FastNoiseLite.new()
	noise.seed = rng_seed
	noise.frequency = 0.5
	var b := MeshBuilder.new()
	var spot := func(turn: float, t: float) -> Vector3:
		var row := minf(t * 1.25, 1.0)
		var r := lerpf(2.5, 0.72, pow(row, 0.6))
		var y := lerpf(-0.5, 2.3, pow(row, 1.25)) + cos(turn * 2.0 + rng_seed) * 0.22 * row
		if t > 0.8: # over the lip and down into its throat
			r -= (t - 0.8) * 1.6
			y -= (t - 0.8) * 4.5 - 0.1
		var out := Vector3(cos(turn), 0, sin(turn))
		return out * r * (1.0 + noise.get_noise_3dv(out * 2.0 + Vector3.UP * y) * 0.5) + Vector3.UP * y
	Wild.cut(b, 11 if fine else 7, 10 if fine else 5, spot, func(_t: float) -> Color: return Color(0.95, 0.95, 0.95, 0.0))
	var mesh := Wild.flat(b, rock())
	var fire := MeshBuilder.new()
	fire.ball(Vector3.UP * 1.62, Vector3(0.62, 0.20, 0.62), 4, 9, Color(1.0, 0.62, 0.16, 1.0), Color(1.0, 0.26, 0.05, 1.0))
	return Wild.raw(fire, Props.material("foliage"), mesh)


## Black stone that has cooled across the stream, 11 m long, along z. One walks on it at the height 0.
static func bridge(rows: int) -> ArrayMesh:
	var noise := FastNoiseLite.new()
	noise.seed = SEED + 9
	noise.frequency = 0.35
	var b := MeshBuilder.new()
	const RING := [Vector2(-1.0, 0.0), Vector2(-0.45, 1.0), Vector2(0.45, 1.0), Vector2(1.0, 0.0), Vector2(0.62, -1.0), Vector2(-0.62, -1.0)]
	var spot := func(k: int, t: float) -> Vector3:
		var v: Vector2 = RING[k % 6]
		var z := (t - 0.5) * 12.5
		var end := pow(absf(t - 0.5) * 2.0, 2.2)
		var at := Vector3(v.x * lerpf(1.9, 2.7, end), 0.0, z)
		at.y = 0.03 + sin(t * PI) * 0.16 if v.y > 0.5 else (-0.30 if v.y > -0.5 else -lerpf(0.75, 2.6, end))
		var rough := noise.get_noise_3dv(at)
		return at + (Vector3(rough * 0.9 * signf(v.x), 0, 0) if v.y > 0.5 else Vector3(rough * 1.3 * signf(v.x), rough * 0.5, 0))
	for row in rows:
		var low := float(row) / rows
		var high := (row + 1.0) / rows
		for k in 6:
			var out := Vector3(RING[k].x + RING[(k + 1) % 6].x, RING[k].y + RING[(k + 1) % 6].y, 0)
			var shade := Color(0.96, 0.96, 0.96, 0.0) * (1.0 + noise.get_noise_2d(row * 9.0, k * 9.0) * 0.3)
			b.facet(spot.call(k, low), spot.call(k + 1, low), spot.call(k + 1, high), out, shade, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO)
			b.facet(spot.call(k, low), spot.call(k + 1, high), spot.call(k, high), out, shade, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO)
	return Wild.flat(b, rock())


## Emberstone: a black shell that has burst, with fire inside.
static func geode(size: float, rng_seed: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var b := MeshBuilder.new()
	for i in 9:
		var turn := i * 2.39996
		var flat := lerpf(0.10, 0.75, i / 8.0)
		var way := Vector3(cos(turn) * flat, 1.0, sin(turn) * flat).normalized()
		Props._crystal(b, Vector3(cos(turn), 0, sin(turn)) * flat * 0.35 * size, way, size * rng.randf_range(0.85, 1.75) * (1.1 - flat * 0.5), size * rng.randf_range(0.13, 0.20), EMBER.lerp(Color(1.0, 0.50, 0.12), rng.randf() * 0.8), rng)
	var mesh := Wild.raw(b, Props.material("prop_crystal"))
	var shell := MeshBuilder.new()
	for i in 4:
		var angle := TAU * i / 4.0 + rng.randf_range(-0.3, 0.3)
		var out := Vector3(cos(angle), 0, sin(angle))
		Props._stone(shell, out * size * 0.78 + Vector3.UP * size * 0.18, Vector3(0.50, rng.randf_range(0.45, 0.85), 0.50) * size, 5, rng)
	return Wild.smooth(shell, rock(), mesh)


# --- Burnt wood -------------------------------------------------------------

## A charred tree. Its last leaves burn without end. detail 3 near ... 0 outline.
static func tree(tall: float, rng_seed: int, detail: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var mesh := ArrayMesh.new()
	var wood := MeshBuilder.new()
	var leaves := MeshBuilder.new()
	var tips := []
	var coal := Color.WHITE if detail > 1 else Color(0.13, 0.10, 0.12, 0.0)
	var lean := Vector3(rng.randf_range(-0.25, 0.25), 1.0, rng.randf_range(-0.25, 0.25)).normalized()
	var fork := Vector3(0, -0.4, 0) + lean * tall * 0.36
	wood.tube(PackedVector3Array([Vector3(0, -0.5, 0), Vector3(0, 0.1, 0), fork * 0.6, fork]), PackedFloat32Array([0.52, 0.34, 0.25, 0.22]), [3, 4, 6, 9][detail], coal, coal, 2.0, 0.08)
	for i in 4: # the same limbs in every version
		var own := RandomNumberGenerator.new()
		own.seed = rng_seed * 20 + i
		var angle := TAU * i / 4.0 + own.randf_range(-0.4, 0.4)
		var way := (Vector3(cos(angle), 0, sin(angle)) * own.randf_range(0.45, 0.95) + Vector3.UP).normalized()
		var from := fork - lean * own.randf_range(0.0, 0.5)
		if detail == 0:
			wood.tube(PackedVector3Array([from, from + way * tall * 0.55]), PackedFloat32Array([0.16, 0.03]), 3, coal, coal)
			tips.append([from + way * tall * 0.45, way])
		else:
			Wild.branches(wood, from, way, tall * own.randf_range(0.20, 0.26), 0.15, [0, 1, 2, 3][detail], own, [3, 3, 4, 6][detail], tips, 0.8, coal, 0.2)
	for i in tips.size():
		var tip: Array = tips[i]
		if detail == 3 and i % 3 == 0:
			continue # this one is bare
		var count: int = [4, 4, 3, 3][detail]
		for k in count:
			var own := RandomNumberGenerator.new()
			own.seed = rng_seed + i * 31 + k
			var out := Vector3(own.randf_range(-1, 1), own.randf_range(-0.5, 0.7), own.randf_range(-1, 1)).normalized()
			var hot := own.randf()
			var color := Color(0.62, 0.10, 0.07).lerp(Color(1.0, 0.46, 0.12), hot)
			color.a = 0.05 + hot * hot * 0.45
			var size: float = [1.3, 0.85, 0.55, 0.42][detail] * own.randf_range(0.7, 1.2)
			leaves.leaf(tip[0] - tip[1] * own.randf_range(0.0, 0.35), (out + tip[1] * 0.6).normalized(), Vector3.UP, size, size * 0.42, color, (out + Vector3.UP).normalized(), 0.025, own.randf_range(0.7, 1.0))
	if detail > 1:
		wood.add_smooth(mesh, Wild.bark("ember", Color(0.34, 0.29, 0.33), 0.85), true)
	else:
		wood.add_raw(mesh, Props.material("foliage"))
	leaves.add_raw(mesh, Props.material("foliage"))
	return mesh


# --- Smoke ------------------------------------------------------------------

static func smoke() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED + 1
	var b := MeshBuilder.new()
	const COUNT := 18
	for i in COUNT:
		var angle := rng.randf() * TAU
		var at := Vector3(cos(angle) * rng.randf_range(1.0, 7.0), 88.0 * i / COUNT, sin(angle) * rng.randf_range(1.0, 7.0))
		var more := Vector2(rng.randf_range(10.0, 15.0), rng.randf())
		var first := b.verts.size()
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			b.add(at, Vector3.UP, Color.WHITE, corner, more)
		b.indices.append_array(PackedInt32Array([first, first + 1, first + 2, first, first + 2, first + 3]))
	var mesh := Wild.raw(b, Props.material("ember_smoke"))
	mesh.custom_aabb = AABB(Vector3(-34, -16, -34), Vector3(100, 134, 68))
	return mesh
