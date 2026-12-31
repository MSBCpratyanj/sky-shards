extends Node3D
## Grass in square chunks on one island. All chunks share two MultiMeshes (detailed
## near tufts, light far tufts); the shader places them with the ground map. Changing quality
## only changes the visible instance count and a few uniforms, so it is instant.

const Gfx = preload("res://scripts/core/gfx.gd")
const MeshBuilder = preload("res://scripts/world/world_mesh.gd")
const Props = preload("res://scripts/world/world_props.gd")

const CHUNK := 6.0
const NEAR_PER_M2 := 17.0 ## tufts per square metre at density 1
const FAR_PER_M2 := 13.0
const MAX_DENSITY := 1.6
const OVERLAP := 3.0 ## metres over which near tufts hand over to far ones

var _near := MultiMesh.new()
var _far := MultiMesh.new()
var _near_material: ShaderMaterial
var _far_material: ShaderMaterial
var _chunks: Array[MultiMeshInstance3D] = [] ## near, far, near, far ...


## `map` holds height, density and moss (see grass.gdshader) and covers `map_size` metres.
## `place` is where the island is; it must not move any more.
func setup(map: Texture2D, map_size: float, radius: float, island := "", place := Transform3D.IDENTITY) -> void:
	_near_material = Props.material("grass", "near" + island)
	_far_material = Props.material("grass", "far" + island)
	for material: ShaderMaterial in [_near_material, _far_material]:
		material.set_shader_parameter("ground_map", map)
		material.set_shader_parameter("map_size", map_size)
		material.set_shader_parameter("to_island", Projection(place.affine_inverse()))
	_fill(_near, _tuft(4, 3, 0.052, 1), _near_material, NEAR_PER_M2, 1)
	_fill(_far, _tuft(6, 1, 0.10, 2), _far_material, FAR_PER_M2, 2)

	var turns := 0
	var reach := ceili(radius / CHUNK)
	for cx in range(-reach, reach):
		for cz in range(-reach, reach):
			var center := Vector3(cx + 0.5, 0.0, cz + 0.5) * CHUNK
			if center.length() > radius + CHUNK * 0.4:
				continue
			turns += 1
			for multimesh: MultiMesh in [_near, _far]:
				var chunk := MultiMeshInstance3D.new()
				chunk.multimesh = multimesh
				chunk.position = center
				chunk.rotation.y = (turns * 7 % 4) * PI * 0.5
				chunk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				chunk.custom_aabb = AABB(Vector3(-CHUNK * 0.5 - 0.3, -1.5, -CHUNK * 0.5 - 0.3), Vector3(CHUNK + 0.6, 5.5, CHUNK + 0.6))
				add_child(chunk)
				_chunks.append(chunk)


## Lets the grass come up slowly.
func grow() -> void:
	var tween := create_tween()
	tween.tween_method(func(size: float) -> void:
		_near_material.set_shader_parameter("grown", size)
		_far_material.set_shader_parameter("grown", size), 0.0, 1.0, 3.0)


func _ready() -> void:
	Gfx.instance.changed.connect(_apply)
	_apply()


func _apply() -> void:
	var density: float = clampf(Gfx.instance.value("grass_density"), 0.0, MAX_DENSITY)
	var distance: float = Gfx.instance.value("grass_distance")
	var near_end := clampf(distance * 0.33, 7.0, 18.0)
	visible = density > 0.01
	_near.visible_instance_count = int(_near.instance_count * density / MAX_DENSITY)
	_far.visible_instance_count = int(_far.instance_count * density / MAX_DENSITY)
	_near_material.set_shader_parameter("fade_out", Vector2(near_end - OVERLAP, near_end))
	_far_material.set_shader_parameter("fade_in", Vector2(near_end - OVERLAP, near_end))
	_far_material.set_shader_parameter("fade_out", Vector2(distance * 0.7, distance))
	var half := CHUNK * 0.75 # range is measured from the chunk centre
	for i in _chunks.size():
		if i % 2 == 0:
			_chunks[i].visibility_range_end = near_end + half
		else:
			_chunks[i].visibility_range_begin = maxf(near_end - OVERLAP - half, 0.0)
			_chunks[i].visibility_range_end = distance + half


func _fill(multimesh: MultiMesh, mesh: Mesh, material: Material, per_m2: float, rng_seed: int) -> void:
	mesh.surface_set_material(0, material)
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	multimesh.instance_count = int(CHUNK * CHUNK * per_m2 * MAX_DENSITY)
	for i in multimesh.instance_count:
		var size := rng.randf_range(0.75, 1.25)
		multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * size),
				Vector3(rng.randf_range(-0.5, 0.5), 0.0, rng.randf_range(-0.5, 0.5)) * CHUNK))


## Curved, tapered blades. UV.y runs from root to tip.
func _tuft(blades: int, segments: int, width: float, rng_seed: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var b := MeshBuilder.new()
	for blade in blades:
		var angle := TAU * blade / blades + rng.randf_range(-0.4, 0.4)
		var out := Vector3(cos(angle), 0.0, sin(angle))
		var side := Vector3(-out.z, 0.0, out.x).rotated(Vector3.UP, rng.randf_range(-0.7, 0.7)) * width * 0.5
		var foot := out * rng.randf_range(0.02, 0.15)
		var height := rng.randf_range(0.2, 0.42)
		var curl := rng.randf_range(0.10, 0.24)
		var first := b.verts.size()
		for i in segments:
			var t := float(i) / segments
			var at := foot + Vector3.UP * height * t + out * curl * t * t
			var w := side * (1.0 - t * t * 0.75)
			b.add(at - w, out, Color.WHITE, Vector2(0.0, t))
			b.add(at + w, out, Color.WHITE, Vector2(1.0, t))
			if i > 0:
				b.join_rows(first + i * 2 - 2, first + i * 2, 1)
		b.add(foot + Vector3.UP * height * 0.96 + out * curl, out, Color.WHITE, Vector2(0.5, 1.0))
		var last := b.verts.size() - 1
		b.indices.append_array([last - 2, last - 1, last])
	var mesh := ArrayMesh.new()
	b.add_raw(mesh, null)
	return mesh
