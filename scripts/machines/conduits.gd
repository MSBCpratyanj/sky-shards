extends Node3D
## The cables between the devices of a network. They leave the ports, sink to the ground and lie on it.
## A faint pulse runs through them while energy flows. All cables of a piece of land are one MultiMesh.
## While building, energy.gd also shows straight bright lines (`show_lines`).

const Shapes = preload("res://scripts/machines/machine_shapes.gd")
const CELL := 24.0 ## metres of land per MultiMesh, so that what is behind the player is not drawn
const STEP := 0.45
const THICK := 0.026
const FAR := 60.0

var _chunks := {} # Vector2i -> { node, items: [[Transform3D, start, length, net]] }
var _flows := {} # net -> bool
var _mesh: ArrayMesh
var _lines := MultiMeshInstance3D.new()
var _line_look: ShaderMaterial
var _line_ends: Array = [] # [from, to, net]
var _lines_shown := -2 # -2 nothing, -1 all, or the number of a network
var _fade := 0.0


func _ready() -> void:
	_mesh = _tube("machine_cable")
	_lines.multimesh = MultiMesh.new()
	_lines.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_lines.multimesh.mesh = _tube("machine_line")
	_line_look = _lines.multimesh.mesh.surface_get_material(0)
	_lines.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lines.extra_cull_margin = 400.0
	_lines.visible = false
	add_child(_lines)


## Links: [device, device, net]; `tops` gives the ends of the bright lines.
func rebuild(links: Array, top: Callable, solid_ones: Array[RID]) -> void:
	_line_ends.clear()
	for chunk: Dictionary in _chunks.values():
		chunk["node"].queue_free()
	_chunks.clear()
	_flows.clear()
	for link: Array in links:
		_line_ends.append([top.call(link[0]), top.call(link[1]), link[2]])
		_lay(_route(link[0], link[1], solid_ones), link[2])
	for key: Vector2i in _chunks:
		_fill(_chunks[key], key)
	var shown := _lines_shown
	_lines_shown = -2
	show_lines(shown)


## Whether energy runs through a network.
func set_flow(net: int, flows: bool) -> void:
	if _flows.get(net, false) == flows:
		return
	_flows[net] = flows
	for chunk: Dictionary in _chunks.values():
		var items: Array = chunk["items"]
		for i in items.size():
			if items[i][3] == net:
				chunk["node"].multimesh.set_instance_custom_data(i, Color(items[i][1], items[i][2], float(flows), 0.0))


## -1 shows the lines of all networks, a number those of one, -2 none.
func show_lines(net: int) -> void:
	if net == _lines_shown:
		return
	_lines_shown = net
	if net == -2:
		return # they fade out as they are
	var ends := _line_ends.filter(func(e: Array) -> bool: return net == -1 or e[2] == net)
	_lines.multimesh.instance_count = ends.size()
	for i in ends.size():
		_lines.multimesh.set_instance_transform(i, _between(ends[i][0], ends[i][1], 0.022))


func lines_shown() -> int:
	return _lines_shown


func cable_pieces() -> int:
	var sum := 0
	for chunk: Dictionary in _chunks.values():
		sum += chunk["items"].size()
	return sum


func _process(delta: float) -> void:
	var goal := float(_lines_shown != -2)
	if _fade == goal:
		return
	_fade = move_toward(_fade, goal, delta * 5.0)
	_lines.visible = _fade > 0.0
	_line_look.set_shader_parameter("fade", _fade)


# --- The way of a cable -----------------------------------------------------

## From the port of one device to the best port of the other.
func _route(a: Node3D, b: Node3D, solid_ones: Array[RID]) -> PackedVector3Array:
	var best := INF
	var from: Array = []
	var to: Array = []
	for p: Array in _ports(a):
		for q: Array in _ports(b):
			var way: Vector3 = q[0] - p[0]
			var cost: float = way.length() - 0.5 * way.normalized().dot(p[1]) + 0.5 * way.normalized().dot(q[1])
			if cost < best:
				best = cost
				from = p
				to = q
	var start: Vector3 = from[0] + from[1] * 0.20
	var end: Vector3 = to[0] + to[1] * 0.20
	var flat := Vector3(end.x - start.x, 0, end.z - start.z)
	var length := flat.length()
	var side := flat.normalized().cross(Vector3.UP) * minf(length * 0.06, 0.45) * (1.0 if int(absf(start.x + end.z) * 10.0) % 2 == 0 else -1.0)
	var points := PackedVector3Array([from[0], from[0] + from[1] * 0.10])
	var count := maxi(ceili(length / STEP), 2)
	var space := get_world_3d().direct_space_state
	for i in count + 1:
		var t := float(i) / count
		var spot := start.lerp(end, t) + side * sin(PI * t)
		var hanging := lerpf(start.y, end.y, t) - 0.10 * sin(PI * t) * length
		var query := PhysicsRayQueryParameters3D.create(Vector3(spot.x, maxf(start.y, end.y) + 0.7, spot.z), Vector3(spot.x, minf(start.y, end.y) - 7.0, spot.z), 1, solid_ones)
		var hit := space.intersect_ray(query)
		if not hit.is_empty():
			var ground: float = hit["position"].y + THICK * 0.7
			var away := minf(t, 1.0 - t) * length
			var edge := start.y if t < 0.5 else end.y
			hanging = maxf(lerpf(edge, ground, smoothstep(0.0, 0.75, away)), ground)
		points.append(Vector3(spot.x, hanging, spot.z))
	points.append(to[0] + to[1] * 0.10)
	points.append(to[0])
	return points


func _ports(device: Node3D) -> Array:
	var result := []
	for port: Array in Shapes.PORTS.get(device.get_meta("part"), [[Vector3(0, 0.4, 0), Vector3.UP]]):
		result.append([device.to_global(port[0]), (device.global_basis * port[1]).normalized()])
	return result


func _lay(points: PackedVector3Array, net: int) -> void:
	var start := 0.0
	for i in points.size() - 1:
		var length := points[i].distance_to(points[i + 1])
		if length < 0.005:
			continue
		var key := Vector2i((Vector2(points[i].x, points[i].z) / CELL).floor())
		if not _chunks.has(key):
			_chunks[key] = { "items": [] }
		_chunks[key]["items"].append([_between(points[i], points[i + 1], THICK), start, length, net])
		start += length


func _fill(chunk: Dictionary, key: Vector2i) -> void:
	var node := MultiMeshInstance3D.new()
	var items: Array = chunk["items"]
	# The node stands in the middle of its cables, because the distance is measured from there.
	var middle: Vector3 = items[0][0].origin
	middle = Vector3((key.x + 0.5) * CELL, middle.y, (key.y + 0.5) * CELL)
	node.multimesh = MultiMesh.new()
	node.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	node.multimesh.use_custom_data = true
	node.multimesh.mesh = _mesh
	node.multimesh.instance_count = items.size()
	for i in items.size():
		var t: Transform3D = items[i][0]
		node.multimesh.set_instance_transform(i, Transform3D(t.basis, t.origin - middle))
		node.multimesh.set_instance_custom_data(i, Color(items[i][1], items[i][2], 0.0, 0.0))
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = FAR
	node.visibility_range_end_margin = 4.0
	add_child(node)
	node.global_position = middle
	chunk["node"] = node


static func _between(a: Vector3, b: Vector3, thick: float) -> Transform3D:
	var up := (b - a).normalized()
	var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.BACK).normalized()
	return Transform3D(Basis(side * thick, b - a + up * thick * 0.5, side.cross(up) * thick), (a + b) * 0.5)


## A six-sided tube of radius 1 and length 1; UV.y runs along it.
static func _tube(shader: String) -> ArrayMesh:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for i in 7:
		var out := Vector3(cos(TAU * i / 6.0), 0, sin(TAU * i / 6.0))
		for end in 2:
			points.append(out + Vector3.UP * (end - 0.5))
			normals.append(out)
			uvs.append(Vector2(i / 6.0, end))
		if i < 6:
			indices.append_array([i * 2, i * 2 + 2, i * 2 + 1, i * 2 + 1, i * 2 + 2, i * 2 + 3])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/machines/%s.gdshader" % shader)
	mesh.surface_set_material(0, material)
	return mesh
