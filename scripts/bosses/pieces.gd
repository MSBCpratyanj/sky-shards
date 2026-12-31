extends RefCounted
## Shapes of what is thrown, falls or stands in the boss fights: each is made once. Colours are in the vertices, their alpha
## is how much they shine (see material()).

const MeshBuilder = preload("res://scripts/world/world_mesh.gd")

static var _kept := {}


static func _keep(key: String, make: Callable) -> Mesh:
	if not _kept.has(key):
		var b := MeshBuilder.new()
		make.call(b)
		var mesh := ArrayMesh.new()
		b.add_raw(mesh, material())
		_kept[key] = mesh
	return _kept[key]


static var _material: ShaderMaterial

static func material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = load("res://shaders/bosses/boss_piece.gdshader")
	return _material


## A long crystal along +y with its foot at 0 (or its middle), six sides, and smaller ones at its foot.
static func shard(length: float, wide: float, low: Color, high: Color, around := 0, middle := false) -> Mesh:
	return _keep("shard %s %s %s %s %d %s" % [length, wide, low, high, around, middle], func(b: MeshBuilder) -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		var foot := Vector3.DOWN * (length * 0.5 if middle else 0.0)
		_spike(b, foot, Vector3(0.04, 1, 0.02), length, wide, low, high, rng)
		for i in around:
			var out := Vector2.from_angle(TAU * i / around + 0.4)
			_spike(b, foot + Vector3(out.x, 0, out.y) * wide * 0.7, Vector3(out.x * 0.55, 1, out.y * 0.55), length * rng.randf_range(0.35, 0.6), wide * 0.55, low, high, rng))


static func _spike(b: MeshBuilder, foot: Vector3, way: Vector3, length: float, wide: float, low: Color, high: Color, rng: RandomNumberGenerator) -> void:
	way = way.normalized()
	var side := way.cross(Vector3(0.3, 0.1, 1.0)).normalized()
	var other := way.cross(side)
	var rows := [PackedVector3Array(), PackedVector3Array()]
	for i in 6:
		var turn := TAU * i / 6.0
		var out := side * cos(turn) + other * sin(turn)
		rows[0].append(foot + out * wide * 0.8)
		rows[1].append(foot + out * wide * rng.randf_range(0.85, 1.1) + way * length * rng.randf_range(0.55, 0.68))
	var tip := foot + way * length + side * wide * 0.2
	for i in 6:
		var k := (i + 1) % 6
		var out: Vector3 = rows[0][i] + rows[0][k] - foot * 2.0
		var mid := low.lerp(high, 0.35 + 0.12 * (i % 3))
		_face(b, rows[0][i], rows[0][k], rows[1][k], out, low.lerp(high, 0.06 * (i % 3)))
		_face(b, rows[0][i], rows[1][k], rows[1][i], out, mid)
		_face(b, rows[1][i], rows[1][k], tip, out, high.lerp(low, 0.10 * (i % 3)))


static func _face(b: MeshBuilder, p: Vector3, q: Vector3, r: Vector3, out: Vector3, color: Color) -> void:
	b.facet(p, q, r, out, color, Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN)


## Two crossed strips along +y, see boss_streak.gdshader.
static func streak(length: float, wide: float) -> Mesh:
	return _keep("streak %s %s" % [length, wide], func(b: MeshBuilder) -> void:
		for side: Vector3 in [Vector3(wide * 0.5, 0, 0), Vector3(0, 0, wide * 0.5)]:
			var first := b.verts.size()
			for end in 2:
				for hand in 2:
					b.add(side * (hand * 2.0 - 1.0) + Vector3.UP * length * (end - 0.5), side.cross(Vector3.UP).normalized(), Color.WHITE, Vector2(hand, end))
			b.indices.append_array([first, first + 1, first + 3, first, first + 3, first + 2]))


## A broken stone with a middle at 0. `veins`: some of its faces shine in this colour.
static func boulder(size: float, color: Color, veins := Color(0, 0, 0, 0), rng_seed := 3) -> Mesh:
	return _keep("boulder %s %s %s %d" % [size, color, veins, rng_seed], func(b: MeshBuilder) -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = rng_seed
		_stone(b, Vector3.ZERO, Vector3.ONE * size, color, veins, rng))


static func _stone(b: MeshBuilder, at: Vector3, size: Vector3, color: Color, veins: Color, rng: RandomNumberGenerator) -> void:
	var rows: Array[PackedVector3Array] = []
	for k in 4:
		var up: float = [-0.85, -0.32, 0.38, 0.88][k]
		var reach: float = [0.45, 0.98, 0.92, 0.42][k]
		var row := PackedVector3Array()
		for i in 7:
			var turn := TAU * (i + 0.5 * (k % 2)) / 7.0
			row.append(at + Vector3(cos(turn) * reach, up, sin(turn) * reach) * size * rng.randf_range(0.86, 1.1))
		rows.append(row)
	for k in 3:
		for i in 7:
			var n := (i + 1) % 7
			var out := rows[k][i] + rows[k + 1][n] - at * 2.0
			var tone := color.lightened(maxf(0.10 * (k - 1), 0.0)).darkened(0.05 * ((i + k) % 4) + (0.18 if k == 0 else 0.0))
			tone.a = color.a
			var hot := veins.a > 0.0 and (i * 3 + k * 5) % 4 == 0
			_face(b, rows[k][i], rows[k][n], rows[k + 1][n], out, veins if hot else tone)
			_face(b, rows[k][i], rows[k + 1][n], rows[k + 1][i], out, tone)
	for i in 7:
		var n := (i + 1) % 7
		_face(b, rows[3][i], rows[3][n], at + Vector3.UP * size.y * 0.98, Vector3.UP, color.lightened(0.12))
		_face(b, rows[0][i], rows[0][n], at + Vector3.DOWN * size.y * 0.95, Vector3.DOWN, color.darkened(0.3))


## Ground that something pushes up from below: a soft heap of sand with tongues that run out, slabs of the floor stand in it,
## crumbs lie around. Radius about 1.
static func heap(color: Color, light: Color) -> Mesh:
	return _keep("heap %s" % color, func(b: MeshBuilder) -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = 11
		var tall := func(x: float, z: float) -> float:
			var far := Vector2(x, z).length()
			var turn := atan2(z, x)
			var edge := 1.0 + 0.13 * sin(turn * 3.0 + 0.7) + 0.08 * sin(turn * 7.0) + 0.05 * sin(turn * 11.0 + 2.0)
			var u := clampf(far / edge, 0.0, 1.2)
			return 0.56 * pow(maxf(1.0 - u, 0.0), 1.25) * (1.0 + 0.10 * sin(turn * 9.0 + far * 6.0)) + 0.05 * exp(-pow((u - 0.42) / 0.12, 2.0)) - 0.05 * smoothstep(0.92, 1.1, u)
		const AROUND := 30
		const OUT := 9
		var first := b.verts.size()
		for k in OUT + 1:
			for i in AROUND + 1:
				var turn := TAU * (i % AROUND) / AROUND
				var far := pow(float(k) / OUT, 0.8) * 1.28
				var x := cos(turn) * far
				var z := sin(turn) * far
				var normal := Vector3(tall.call(x - 0.04, z) - tall.call(x + 0.04, z), 0.08, tall.call(x, z - 0.04) - tall.call(x, z + 0.04)).normalized()
				var tone := color.lerp(light, clampf(normal.y * 1.3 - 0.35 + 0.18 * sin(turn * 9.0 + far * 6.0), 0.0, 1.0)).darkened(0.30 * smoothstep(0.8, 1.2, far))
				tone.a = 0.0
				b.add(Vector3(x, tall.call(x, z), z), normal, tone)
			if k > 0:
				b.join_rows(first + k * (AROUND + 1), first + (k - 1) * (AROUND + 1), AROUND)
		var slab := Color(0.40, 0.36, 0.34, 0.0)
		for i in 7: # slabs that were lifted
			var turn := TAU * i / 7.0 + rng.randf_range(-0.25, 0.25)
			var far := rng.randf_range(0.42, 0.86)
			var out := Vector3(cos(turn), 0, sin(turn))
			_slab(b, out * far + Vector3.UP * (float(tall.call(out.x * far, out.z * far)) + 0.02), Basis(out.cross(Vector3.UP), rng.randf_range(0.35, 1.0)) * Basis(Vector3.UP, turn + rng.randf()), Vector3(0.17, 0.045, 0.13) * rng.randf_range(0.7, 1.35), slab.darkened(rng.randf() * 0.2))
		for i in 12:
			var turn := rng.randf() * TAU
			var far := rng.randf_range(0.75, 1.35)
			_stone(b, Vector3(cos(turn) * far, 0.02, sin(turn) * far), Vector3(0.06, 0.045, 0.05) * rng.randf_range(0.5, 1.3), (slab if i % 3 == 0 else color.darkened(0.12)), Color(0, 0, 0, 0), rng))


## A broken plate with uneven corners.
static func _slab(b: MeshBuilder, at: Vector3, turn: Basis, half: Vector3, color: Color) -> void:
	var low := PackedVector3Array()
	var top := PackedVector3Array()
	var corners := [Vector2(-1.0, -0.7), Vector2(0.1, -1.05), Vector2(1.0, -0.5), Vector2(0.85, 0.8), Vector2(-0.3, 1.0), Vector2(-1.1, 0.4)]
	for corner: Vector2 in corners:
		low.append(at + turn * Vector3(corner.x * half.x, -half.y, corner.y * half.z))
		top.append(at + turn * Vector3(corner.x * half.x * 0.93, half.y, corner.y * half.z * 0.93))
	var side := color.darkened(0.22)
	side.a = color.a
	for i in 6:
		var n := (i + 1) % 6
		var out := (low[i] + top[n]) * 0.5 - at
		_face(b, low[i], low[n], top[n], out, side)
		_face(b, low[i], top[n], top[i], out, side)
		if i > 0 and i < 5:
			_face(b, top[0], top[i], top[n], turn.y, color)
			_face(b, low[0], low[i], low[n], -turn.y, side)
