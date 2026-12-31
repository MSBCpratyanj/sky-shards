extends "res://scripts/world/world_grass.gd"
## Grass for a large island: the same tufts, but only one carpet of them that follows the camera. A chunk that falls behind
## is laid out again in front.

const Land = preload("res://scripts/world/land.gd")

var _land: Land
var _cover: ImageTexture
var _sets: Array[Dictionary] = [] ## { nodes, reach }: near and far tufts
var _at := Vector2i(99999, 99999)
var _bare := {} ## cells: whether nothing at all grows there
var _place := Transform3D.IDENTITY ## where the island was last


func lay(land: Land, cover: Texture2D) -> void:
	_land = land
	name = "Grass"
	process_mode = PROCESS_MODE_ALWAYS # it follows the camera, also in photo mode and when a setting changes in the menu
	_near_material = Props.material("grass", "near" + land.id)
	_far_material = Props.material("grass", "far" + land.id)
	for material: ShaderMaterial in [_near_material, _far_material]:
		material.set_shader_parameter("ground_map", land.ground_map)
		material.set_shader_parameter("cover_map", cover)
		material.set_shader_parameter("map_size", land.map_size)
	_fill(_near, _tuft(4, 3, 0.052, 1), _near_material, NEAR_PER_M2, 1)
	_fill(_far, _tuft(6, 1, 0.10, 2), _far_material, FAR_PER_M2, 2)


func _apply() -> void:
	super._apply()
	for one in _sets:
		for node: Node in one["nodes"]:
			node.queue_free()
	_sets.clear()
	var distance: float = Gfx.instance.value("grass_distance")
	var near_end := clampf(distance * 0.33, 7.0, 18.0)
	for i in 2:
		var reach := ceili((near_end if i == 0 else distance) / CHUNK + 0.5)
		var nodes: Array[MultiMeshInstance3D] = []
		for n in (reach * 2 + 1) * (reach * 2 + 1):
			var node := MultiMeshInstance3D.new()
			node.multimesh = _near if i == 0 else _far
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.custom_aabb = AABB(Vector3(-CHUNK * 0.5 - 0.3, -7.0, -CHUNK * 0.5 - 0.3), Vector3(CHUNK + 0.6, 15.0, CHUNK + 0.6))
			add_child(node)
			nodes.append(node)
		_sets.append({ "nodes": nodes, "reach": reach, "from": 0.0 if i == 0 else maxf(near_end - OVERLAP - CHUNK * 0.75, 0.0), "to": (near_end if i == 0 else distance) + CHUNK * 0.75 })
	_at = Vector2i(99999, 99999)


func _process(_delta: float) -> void:
	if not is_visible_in_tree() or _land == null:
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	# The grass stands upright in the world, on ground that may be turned: it is laid out on the island.
	if _land.global_transform != _place:
		_place = _land.global_transform
		for material: ShaderMaterial in [_near_material, _far_material]:
			material.set_shader_parameter("to_island", Projection(_place.affine_inverse()))
	var local := _land.to_local(camera.global_position)
	var at := Vector2i(floori(local.x / CHUNK), floori(local.z / CHUNK))
	if at == _at:
		return
	_at = at
	for one in _sets:
		var reach: int = one["reach"]
		var wide := reach * 2 + 1
		var nodes: Array[MultiMeshInstance3D] = one["nodes"]
		for dx in range(-reach, reach + 1):
			for dz in range(-reach, reach + 1):
				var cell := at + Vector2i(dx, dz)
				var node := nodes[posmod(cell.x, wide) * wide + posmod(cell.y, wide)]
				var middle := Vector3(cell.x + 0.5, 0.0, cell.y + 0.5) * CHUNK
				var away := Vector2(dx, dz).length() * CHUNK
				node.visible = away >= one["from"] - CHUNK and away <= one["to"] and _land.inside(middle.x, middle.z, -CHUNK) and not _is_bare(cell)
				if not node.visible:
					continue
				middle.y = _land.height_at(middle.x, middle.z)
				node.position = middle
				node.rotation.y = absi(hash(cell)) % 4 * PI * 0.5


## Sand, snow, rock and water: a piece of the carpet without a single blade would cost as much as a meadow.
func _is_bare(cell: Vector2i) -> bool:
	if not _bare.has(cell):
		var none := true
		for x in range(-1, int(CHUNK) + 2):
			for z in range(-1, int(CHUNK) + 2):
				if none and _land.green_at(cell.x * CHUNK + x, cell.y * CHUNK + z) > 0.0:
					none = false
		_bare[cell] = none
	return _bare[cell]
