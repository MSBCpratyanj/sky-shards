extends RefCounted
## Models in the style of the ancient builders, shared by restoration, ruins and the spire. All of
## them are made once and kept.

const Props = preload("res://scripts/world/world_props.gd")
const MeshBuilder = preload("res://scripts/world/world_mesh.gd")

const CYAN := Color(0.35, 1.0, 0.95)
const BLIGHT := Color(0.42, 0.05, 0.38)

static var _made := {}


static func _once(key: String, build: Callable) -> Variant:
	if not _made.has(key):
		_made[key] = build.call()
	return _made[key]


static func _noise(number: int) -> FastNoiseLite:
	var noise := FastNoiseLite.new()
	noise.seed = number
	noise.frequency = 1.0
	noise.fractal_octaves = 3
	return noise


## A shoulder-high pylon with a band of runes, whole or snapped off.
static func pylon(whole: bool) -> ArrayMesh:
	return _once("pylon %s" % whole, func() -> ArrayMesh:
		var b := MeshBuilder.new()
		var profile := [[-0.4, 0.52, 0, 0], [0.12, 0.50, 0, 0], [0.18, 0.42, 0, 0], [0.24, 0.32, 0, 0], [0.80, 0.27, 0, 0]]
		if whole:
			profile.append_array([[0.82, 0.25, 1, 0], [1.10, 0.24, 1, 1], [1.12, 0.29, 0, 0], [1.24, 0.30, 0, 0], [1.60, 0.22, 0, 0], [1.66, 0.12, 0, 0], [1.66, 0.0, 0, 0]])
		else:
			profile.append_array([[0.95, 0.24, 0, 0], [0.98, 0.15, 0, 0], [0.86, 0.0, 0, 0]])
		Props._carve(b, profile, _noise(12), 4, 0.0, 0.06)
		if not whole:
			var rng := RandomNumberGenerator.new()
			rng.seed = 4
			Props._block(b, Vector3(0.75, 0.10, 0.2), 0.24, _noise(9), rng)
			Props._block(b, Vector3(-0.5, 0.08, 0.6), 0.17, _noise(10), rng)
		var mesh := ArrayMesh.new()
		b.add_smooth(mesh, Props.material("prop_stone", "carved"))
		if whole:
			_gem(mesh, Vector3(0, 2.05, 0), 0.30, 0.10, CYAN)
		return mesh)


static func _gem(mesh: ArrayMesh, at: Vector3, height: float, radius: float, color: Color) -> void:
	var b := MeshBuilder.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	Props._crystal(b, at - Vector3.UP * height * 0.08, Vector3.UP, height, radius, color, rng)
	Props._crystal(b, at + Vector3.UP * height * 0.08, Vector3.DOWN, height * 0.8, radius * 0.96, color, rng)
	b.add_raw(mesh, Props.material("prop_crystal"))


## Two-pointed crystal that floats, as in every machine of the builders.
static func gem(height: float, radius: float, color := CYAN) -> ArrayMesh:
	return _once("gem %s %s %s" % [height, radius, color], func() -> ArrayMesh:
		var mesh := ArrayMesh.new()
		_gem(mesh, Vector3.ZERO, height, radius, color)
		return mesh)


## A bare, thorny shrub: what is left where nothing grows any more.
static func withered() -> ArrayMesh:
	return _once("withered", func() -> ArrayMesh:
		var b := MeshBuilder.new()
		var rng := RandomNumberGenerator.new()
		rng.seed = 21
		for i in 7:
			var angle := TAU * i / 7.0 + rng.randf_range(-0.3, 0.3)
			var out := Vector3(cos(angle), 0, sin(angle))
			var tip := out * rng.randf_range(0.35, 0.65) + Vector3.UP * rng.randf_range(0.35, 0.75)
			var bend := tip * 0.5 + out * 0.12
			b.tube(PackedVector3Array([out * 0.05 - Vector3.UP * 0.1, bend, tip]), PackedFloat32Array([0.045, 0.03, 0.006]), 5, Color(0.62, 0.55, 0.60), Color(0.62, 0.55, 0.60))
			b.tube(PackedVector3Array([bend, bend + out.rotated(Vector3.UP, 0.9) * 0.2 + Vector3.UP * 0.18]), PackedFloat32Array([0.018, 0.004]), 4, Color(0.62, 0.55, 0.60), Color(0.62, 0.55, 0.60))
		var mesh := ArrayMesh.new()
		b.add_smooth(mesh, Props.material("foliage_bark"), true)
		return mesh)


static func crystals(clear: bool, number: int) -> ArrayMesh:
	return _once("crystals %s %d" % [clear, number], func() -> ArrayMesh:
		return Props.crystals(1.0, CYAN if clear else BLIGHT, 60 + number, true))


## A round basin of stones with water in it. The second surface is the water.
static func basin(radius: float, clear: bool) -> ArrayMesh:
	return _once("basin %s %s" % [radius, clear], func() -> ArrayMesh:
		var b := MeshBuilder.new()
		var rng := RandomNumberGenerator.new()
		rng.seed = 33
		var count := int(radius * 9.0)
		for i in count:
			var angle := TAU * i / count
			Props._block(b, Vector3(cos(angle) * radius, 0.04, sin(angle) * radius), rng.randf_range(0.22, 0.32), _noise(33 + i), rng)
		var mesh := ArrayMesh.new()
		b.add_smooth(mesh, Props.material("prop_stone"))
		water(mesh, Vector3(0, 0.12, 0), radius, clear)
		return mesh)


static func water(mesh: ArrayMesh, at: Vector3, radius: float, clear := true, sides := 28) -> void:
	var b := MeshBuilder.new()
	b.add(at, Vector3.UP, Color.WHITE, Vector2(0.5, 0.5))
	for i in sides:
		var way := Vector3(cos(TAU * i / sides), 0, sin(TAU * i / sides))
		b.add(at + way * radius, Vector3.UP, Color.WHITE, Vector2(way.x, way.z) * 0.5 + Vector2(0.5, 0.5))
	for i in sides:
		b.indices.append_array([0, 1 + i, 1 + (i + 1) % sides])
	b.add_raw(mesh, water_material(clear))


## Several round pools in one mesh: [middle, radius] each.
static func waters(pools: Array, sides := 24) -> ArrayMesh:
	var b := MeshBuilder.new()
	for pool: Array in pools:
		var first := b.verts.size()
		b.add(pool[0], Vector3.UP, Color.WHITE, Vector2(0.5, 0.5))
		for i in sides:
			var way := Vector3(cos(TAU * i / sides), 0, sin(TAU * i / sides))
			b.add(pool[0] + way * float(pool[1]), Vector3.UP, Color.WHITE, Vector2(way.x, way.z) * 0.5 + Vector2(0.5, 0.5))
		for i in sides:
			b.indices.append_array([first, first + 1 + i, first + 1 + (i + 1) % sides])
	var mesh := ArrayMesh.new()
	b.add_raw(mesh, water_material())
	return mesh


static func water_material(clear := true) -> ShaderMaterial:
	return _once("water %s" % clear, func() -> ShaderMaterial:
		var look := ShaderMaterial.new()
		look.shader = load("res://shaders/world/water.gdshader")
		if not clear:
			look.set_shader_parameter("deep", Color(0.16, 0.03, 0.22))
			look.set_shader_parameter("shallow", Color(0.62, 0.16, 0.70))
		return look)
