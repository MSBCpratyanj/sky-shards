extends Node3D
## Flowers, ferns, mushrooms and pebbles of a large island. They are laid out in squares, and only the squares around the
## camera exist.

const CELL := 24.0 ## as FLORA_CELL in tools/world/land.py
const Gfx = preload("res://scripts/core/gfx.gd")
const REACH := 50.0
const SEEN := 37.0 ## the shader has shrunk everything by then

var _land: Node3D
var _meshes: Dictionary
var _covered: Callable
var _rows: PackedFloat32Array
var _squares := {} ## Vector2i -> Array of [kind, first, count]
var _shown := {} ## Vector2i -> Array of MultiMeshInstance3D
var _wait := 0.0


## `covered(world place, margin)` is true under a building.
func setup(land: Node3D, meshes: Dictionary, covered: Callable) -> void:
	name = "Flora"
	_land = land
	_meshes = meshes
	_covered = covered
	Gfx.instance.changed.connect(_apply)
	process_mode = PROCESS_MODE_ALWAYS # it follows the camera, also in photo mode
	if land.meta["flora"].is_empty():
		return
	_rows = land.blob("flora").to_float32_array()
	for entry: Array in land.meta["flora"]:
		var square := Vector2i(int(entry[1]), int(entry[2]))
		if not _squares.has(square):
			_squares[square] = []
		_squares[square].append([entry[0], int(entry[3]), int(entry[4])])


func _process(delta: float) -> void:
	_wait -= delta
	var camera := get_viewport().get_camera_3d()
	if _wait > 0.0 or camera == null or not is_visible_in_tree():
		return
	_wait = 0.25
	var at := to_local(camera.global_position)
	for square: Vector2i in _shown.keys():
		if _away(square, at) > REACH + 12.0:
			for node: Node in _shown[square]:
				node.queue_free()
			_shown.erase(square)
	var made := 0
	for dx in range(-3, 4):
		for dz in range(-3, 4):
			var square := Vector2i(floori(at.x / CELL) + dx, floori(at.z / CELL) + dz)
			if made < 3 and _squares.has(square) and not _shown.has(square) and _away(square, at) < REACH:
				_show(square)
				made += 1


## Distance from the nearest side of a square.
static func _away(square: Vector2i, at: Vector3) -> float:
	var x := maxf(maxf(square.x * CELL - at.x, at.x - (square.x + 1) * CELL), 0.0)
	var z := maxf(maxf(square.y * CELL - at.z, at.z - (square.y + 1) * CELL), 0.0)
	return sqrt(x * x + z * z)


## Weaker computers draw fewer of them.
static func _share(count: int) -> int:
	return ceili(count * clampf(Gfx.instance.value("grass_density") * 0.85, 0.25, 1.0))


func _apply() -> void:
	for square: Vector2i in _shown:
		for node: MultiMeshInstance3D in _shown[square]:
			node.multimesh.visible_instance_count = _share(node.multimesh.instance_count)


func _show(square: Vector2i) -> void:
	var nodes: Array[MultiMeshInstance3D] = []
	for entry: Array in _squares[square]:
		if not _meshes.has(entry[0]):
			continue
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = _meshes[entry[0]]
		many.instance_count = entry[2]
		many.visible_instance_count = _share(entry[2])
		many.buffer = _rows.slice(entry[1] * 12, (entry[1] + entry[2]) * 12)
		var node := MultiMeshInstance3D.new()
		node.multimesh = many
		node.visibility_range_end = SEEN + CELL * 0.7
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.set_meta("first", entry[1])
		add_child(node)
		nodes.append(node)
	_shown[square] = nodes
	_hide_covered(square, Vector3.ZERO, INF)


func _hide_covered(square: Vector2i, around: Vector3, reach: float) -> void:
	for node: MultiMeshInstance3D in _shown[square]:
		var first: int = node.get_meta("first")
		for i in node.multimesh.instance_count:
			var row := (first + i) * 12
			var at := Vector3(_rows[row + 3], _rows[row + 7], _rows[row + 11])
			if Vector2(at.x - around.x, at.z - around.z).length() > reach:
				continue
			var hidden: bool = _covered.call(to_global(at), 0.15)
			if not hidden and is_inf(reach):
				continue # it is shown already
			var size := 0.001 if hidden else 1.0
			node.multimesh.set_instance_transform(i, Transform3D(Basis(Vector3(_rows[row], 0, _rows[row + 8]), Vector3(0, _rows[row + 5], 0), Vector3(_rows[row + 2], 0, _rows[row + 10])).scaled(Vector3.ONE * size), at))


## Something was built or removed at this place on the island.
func refresh(around: Vector3, reach: float) -> void:
	for square: Vector2i in _shown:
		if _away(square, around) < reach:
			_hide_covered(square, around, reach)
