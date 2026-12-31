extends RefCounted
## The sign that floats over a friend that has mastered its craft: a crystal of the builders, with a
## bronze ring from the second rank on, and small crystals and a soft glow for masters. Made once for
## each rank and shared; plain materials, so nothing is kept per creature.

const MeshBuilder = preload("res://scripts/world/world_mesh.gd")

const CYAN := Color(0.35, 0.95, 0.92)
const GOLD := Color(1.0, 0.80, 0.42)

static var _meshes := {}
static var _crystal_look: StandardMaterial3D
static var _bronze_look: StandardMaterial3D


static func mesh(rank: int) -> ArrayMesh:
	if not _meshes.has(rank):
		_meshes[rank] = _make(rank)
	return _meshes[rank]


static func _make(rank: int) -> ArrayMesh:
	var result := ArrayMesh.new()
	var gems := MeshBuilder.new()
	var size: float = [0.0, 0.8, 1.0, 1.15][rank]
	_gem(gems, Vector3.ZERO, 0.15 * size, 0.062 * size, CYAN if rank < 3 else GOLD)
	if rank == 3:
		for i in 3:
			_gem(gems, Vector3(0.21, 0.0, 0.0).rotated(Vector3.UP, i * TAU / 3.0), 0.06, 0.026, CYAN)
	gems.add_raw(result, crystal())
	if rank >= 2:
		var ring := MeshBuilder.new()
		var points := PackedVector3Array()
		var radii := PackedFloat32Array()
		for i in 25:
			points.append(Vector3(0.135, 0, 0).rotated(Vector3.UP, i * TAU / 24.0))
			radii.append(0.011)
		ring.tube(points, radii, 6, Color.WHITE, Color.WHITE)
		ring.add_raw(result, bronze())
	if rank == 3:
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, spark(0.42, Color(1.0, 0.82, 0.5, 0.34)))
		result.surface_set_material(result.get_surface_count() - 1, glow())
	return result


## Six sided, pointed at both ends.
static func _gem(b: MeshBuilder, at: Vector3, height: float, radius: float, color: Color) -> void:
	for i in 6:
		var a := Vector3(radius, 0, 0).rotated(Vector3.UP, i * TAU / 6.0)
		var c := Vector3(radius, 0, 0).rotated(Vector3.UP, (i + 1) * TAU / 6.0)
		var out := a + c
		for tip: float in [1.0, -0.85]:
			b.facet(at + a, at + c, at + Vector3.UP * height * tip, out + Vector3.UP * tip * radius, color.lightened(0.18 if i % 2 == 0 else 0.0), Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN)


## A square for shaders/effects/fx_glow.gdshader, which turns it to the camera.
static func spark(size: float, color: Color) -> Array:
	var b := MeshBuilder.new()
	for corner: Vector2 in [Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		b.add(Vector3(corner.x, corner.y, 0) * size * 0.5, Vector3.BACK, color, Vector2(corner.x * 0.5 + 0.5, 0.5 - corner.y * 0.5))
	b.indices.append_array([0, 1, 2, 0, 2, 3])
	return b.arrays()


static func glow() -> ShaderMaterial:
	var look := ShaderMaterial.new()
	look.shader = load("res://shaders/effects/fx_glow.gdshader")
	return look


static func crystal() -> StandardMaterial3D:
	if _crystal_look == null:
		_crystal_look = StandardMaterial3D.new()
		_crystal_look.vertex_color_use_as_albedo = true
		_crystal_look.vertex_color_is_srgb = true
		_crystal_look.roughness = 0.15
		_crystal_look.emission_enabled = true
		_crystal_look.emission = Color(0.16, 0.42, 0.40)
		_crystal_look.emission_energy_multiplier = 1.0
	return _crystal_look


static func bronze() -> StandardMaterial3D:
	if _bronze_look == null:
		_bronze_look = StandardMaterial3D.new()
		_bronze_look.albedo_color = Color(0.86, 0.58, 0.27)
		_bronze_look.metallic = 0.55
		_bronze_look.roughness = 0.35
	return _bronze_look
