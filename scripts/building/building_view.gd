extends Node3D
## What the player sees while building: the hologram of the part, the grid under it, and the
## outline around whatever a click would act on.

const Gfx = preload("res://scripts/core/gfx.gd")
const Shapes = preload("res://scripts/building/part_shapes.gd")
const Grid = preload("res://scripts/building/building_grid.gd")
const MAX_OUTLINE_PARTS := 16

var _ghost: MeshInstance3D
var _ghost_material: ShaderMaterial
var _ghost_goal := Transform3D.IDENTITY
var _ghost_wanted := false
var _ghost_valid := true
var _ghost_fade := 0.0
var _grid: MeshInstance3D
var _grid_material: ShaderMaterial
var _grid_wanted := false

var _outline_parts: Array[MeshInstance3D] = []
var _outline_target: Object
var _outline_meshes: Dictionary = {} # Mesh -> Mesh with smooth normals
var _outline_tasks: Array[int] = []
var _outline_material: ShaderMaterial


func _ready() -> void:
	_build_ghost()
	_build_outline()
	_prewarm()
	for prop in get_tree().get_nodes_in_group("harvestable"):
		for source: MeshInstance3D in prop.find_children("*", "MeshInstance3D", true, false):
			if source.mesh != null:
				_smooth_copy(source)


# --- Hologram and grid ------------------------------------------------------

func _build_ghost() -> void:
	_ghost_material = _shader_material("ghost_part")
	_ghost_material.render_priority = 2
	var depth := _shader_material("ghost_depth")
	depth.render_priority = 1
	depth.next_pass = _ghost_material
	_ghost = _overlay(depth)

	var box := BoxMesh.new()
	box.size = Vector3(9.0, 6.4, 9.0)
	_grid_material = _shader_material("ghost_grid")
	_grid_material.render_priority = 1
	_grid = _overlay(_grid_material)
	_grid.mesh = box


## Shows where a part would go (see building.gd for `spec`); an empty spec hides it.
func show_ghost(spec: Dictionary, valid: bool) -> void:
	_ghost_wanted = not spec.is_empty()
	if not _ghost_wanted:
		return
	var def: Dictionary = get_parent().definition(spec["id"])
	_ghost_valid = valid
	_ghost_goal = spec["at"]
	_ghost.mesh = Shapes.get_shape(def["shape"], spec["style"])["mesh"]
	_grid_wanted = def["slot"] == "base" or def["slot"] == "free"
	var bounds := _ghost.mesh.get_aabb()
	var half := Vector2(maxf(-bounds.position.x, bounds.end.x), maxf(-bounds.position.z, bounds.end.z))
	_grid_material.set_shader_parameter("size", half)
	_grid_material.set_shader_parameter("tile", Grid.TILE if def["slot"] == "base" else 60.0)


func _process(delta: float) -> void:
	if _ghost_wanted:
		if _ghost_fade <= 0.01 or _ghost.position.distance_to(_ghost_goal.origin) > 7.0:
			_ghost.transform = _ghost_goal
			_ghost_material.set_shader_parameter("valid", float(_ghost_valid))
		_ghost.transform = _ghost.transform.interpolate_with(_ghost_goal, 1.0 - exp(-24.0 * delta))
	_ghost_fade = move_toward(_ghost_fade, 1.0 if _ghost_wanted else 0.0, delta * 9.0)
	_ghost.visible = _ghost_fade > 0.01
	_grid.visible = _ghost.visible and _grid_wanted
	if not _ghost.visible:
		return
	var valid := move_toward(float(_ghost_material.get_shader_parameter("valid")), float(_ghost_valid), delta * 10.0)
	_grid.transform = _ghost.transform
	_grid_material.set_shader_parameter("to_local", _ghost.global_transform.affine_inverse())
	for material: ShaderMaterial in [_ghost_material, _grid_material]:
		material.set_shader_parameter("valid", valid)
		material.set_shader_parameter("fade", _ghost_fade)


# --- Outline ----------------------------------------------------------------

func _build_outline() -> void:
	var wide := _shader_material("ghost_outline")
	wide.set_shader_parameter("width", 0.0095)
	wide.set_shader_parameter("opacity", 0.22)
	_outline_material = _shader_material("ghost_outline")
	_outline_material.next_pass = wide
	wide.next_pass = _shader_material("ghost_sheen")


## Call before freeing something that may be outlined.
func forget(target: Object) -> void:
	if target == _outline_target:
		show_outline(null, null)


## Outlines `target` with a simple `hull`, or without one by following its own meshes.
## Costs something only when the target changes.
func show_outline(target: Object, hull: Mesh) -> void:
	if target == _outline_target and (target == null or is_instance_valid(target)):
		return
	_outline_target = target
	for part in _outline_parts:
		part.visible = false
	if target == null:
		return
	_set_sway(0.0)
	if hull != null:
		_outline_part(0, hull, target.global_transform)
		return
	var meshes: Array = target.find_children("*", "MeshInstance3D", true, false)
	for i in mini(meshes.size(), MAX_OUTLINE_PARTS):
		var source: MeshInstance3D = meshes[i]
		if source.mesh == null or not source.is_visible_in_tree():
			continue
		_outline_part(i, _smooth_copy(source), source.global_transform)
		var look := source.get_active_material(0) as ShaderMaterial
		if look != null and look.shader.resource_path.contains("foliage"):
			var softness: Variant = look.get_shader_parameter("softness")
			_set_sway(softness if softness != null else 0.006)


func _outline_part(index: int, mesh: Mesh, at: Transform3D) -> void:
	while index >= _outline_parts.size():
		_outline_parts.append(_overlay(_outline_material))
	_outline_parts[index].mesh = mesh
	_outline_parts[index].global_transform = at
	_outline_parts[index].visible = true


## Lets the outline bend with a plant in the wind, by the same amount as its own shader.
func _set_sway(softness: float) -> void:
	var material: Material = _outline_material
	while material != null:
		material.set_shader_parameter("softness", softness)
		material = material.next_pass


## The outline is pushed along the normals, which only stays closed if they are smooth.
## Smoothing a big mesh takes a while, so it runs in the background, for the props of the
## world at the start. Until a copy is ready the outline uses the mesh as it is.
func _smooth_copy(source: MeshInstance3D) -> Mesh:
	var mesh := source.mesh
	if not _outline_meshes.has(mesh):
		_outline_meshes[mesh] = mesh
		var surfaces := []
		for s in mesh.get_surface_count():
			# Loose leaves would give a tangle of lines: a tree is outlined by its trunk.
			var look := source.get_active_material(s) as ShaderMaterial
			if look == null or not look.shader.resource_path.ends_with("/foliage.gdshader"):
				surfaces.append(mesh.surface_get_arrays(s))
		if surfaces.is_empty():
			return mesh
		_outline_tasks.append(WorkerThreadPool.add_task(_smooth_in_background.bind(mesh, surfaces)))
	return _outline_meshes[mesh]


func _smooth_in_background(mesh: Mesh, surfaces: Array) -> void:
	var results := []
	for arrays: Array in surfaces:
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices := PackedInt32Array(range(points.size()))
		if arrays[Mesh.ARRAY_INDEX] != null:
			indices = arrays[Mesh.ARRAY_INDEX]
		var smooth := []
		smooth.resize(Mesh.ARRAY_MAX)
		smooth[Mesh.ARRAY_VERTEX] = points
		smooth[Mesh.ARRAY_INDEX] = indices
		smooth[Mesh.ARRAY_NORMAL] = _smooth_normals(points, indices)
		results.append(smooth)
	_use_smooth_copy.call_deferred(mesh, results)


func _use_smooth_copy(mesh: Mesh, surfaces: Array) -> void:
	var result := ArrayMesh.new()
	for arrays: Array in surfaces:
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_outline_meshes[mesh] = result
	for part in _outline_parts:
		if part.mesh == mesh:
			part.mesh = result


func _exit_tree() -> void:
	for task in _outline_tasks:
		WorkerThreadPool.wait_for_task_completion(task)
	_outline_tasks.clear()


func _overlay(material: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.material_override = material
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	part.layers = Gfx.AIDS
	part.visible = false
	add_child(part)
	return part


## Draws everything once, out of sight, so the first placement does not stutter.
func _prewarm() -> void:
	var samples: Array[MeshInstance3D] = []
	for part: Array in [["window", "wood"], ["wall", "stone"], ["roof", "stone"], ["lamp", "wood"], ["campfire", "wood"]]:
		for material: Material in [null, _ghost.material_override, _outline_material]:
			var sample := _overlay(material)
			sample.mesh = Shapes.get_shape(part[0], part[1])["mesh"]
			sample.position = Vector3(0, -60, 0)
			sample.scale = Vector3.ONE * 0.01
			sample.extra_cull_margin = 500.0
			sample.visible = true
			samples.append(sample)
	for i in 4:
		await get_tree().process_frame
	for sample in samples:
		sample.queue_free()


func _shader_material(file: String) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/building/%s.gdshader" % file)
	return material


## Area weighted normals, shared by all vertices at the same place.
func _smooth_normals(points: PackedVector3Array, indices: PackedInt32Array) -> PackedVector3Array:
	var sums := {}
	for i in range(0, indices.size() - 2, 3):
		var a := points[indices[i]]
		var b := points[indices[i + 1]]
		var c := points[indices[i + 2]]
		var normal := (c - a).cross(b - a)
		for p: Vector3 in [a, b, c]:
			var key := Vector3i((p * 2000.0).round())
			sums[key] = sums.get(key, Vector3.ZERO) + normal
	var normals := PackedVector3Array()
	normals.resize(points.size())
	for i in points.size():
		var sum: Vector3 = sums.get(Vector3i((points[i] * 2000.0).round()), Vector3.UP)
		normals[i] = sum.normalized() if sum.length_squared() > 0.0 else Vector3.UP
	return normals
