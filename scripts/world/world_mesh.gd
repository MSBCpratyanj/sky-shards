extends RefCounted
## Collects vertices for one mesh surface: tubes, balls, leaves, crystals.
## `add_smooth` lets Godot compute shared normals; `add_raw` keeps the given ones.
## Front faces are clockwise; every shape here faces outwards.

var verts := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var uvs := PackedVector2Array()
var uv2s := PackedVector2Array() ## x = flutter, y = occlusion (see foliage.gdshader)
var indices := PackedInt32Array()


func add(at: Vector3, normal: Vector3, color: Color, uv := Vector2.ZERO, uv2 := Vector2(0.0, 1.0)) -> void:
	verts.append(at)
	normals.append(normal)
	colors.append(color)
	uvs.append(uv)
	uv2s.append(uv2)


## Joins two rows of `columns` quads (columns + 1 vertices each), `low` being the lower/outer one.
func join_rows(low: int, high: int, columns: int) -> void:
	for i in columns:
		indices.append_array([low + i, low + i + 1, high + i, low + i + 1, high + i + 1, high + i])


## Same, for rows that wrap around with exactly `count` vertices.
func join_loops(low: int, high: int, count: int) -> void:
	for i in count:
		var j := (i + 1) % count
		indices.append_array([low + i, low + j, high + i, low + j, high + j, high + i])


## Tapered tube along a curve. UV.x repeats `wraps` times around, UV.y runs in metres.
func tube(points: PackedVector3Array, radii: PackedFloat32Array, sides: int, from_color: Color, to_color: Color,
		wraps := 1.0, lumps := 0.0, flutter := 0.0) -> void:
	var count := points.size()
	var side := Vector3.RIGHT
	var length := 0.0
	var first := verts.size()
	for i in count:
		var ahead := (points[mini(i + 1, count - 1)] - points[maxi(i - 1, 0)]).normalized()
		side = (side - ahead * side.dot(ahead)).normalized()
		if side.length_squared() < 0.5:
			side = ahead.cross(Vector3.FORWARD).normalized()
		var other := side.cross(ahead) # side x other = -ahead, so faces point outwards
		if i > 0:
			length += points[i].distance_to(points[i - 1])
		var t := float(i) / (count - 1)
		var color := from_color.lerp(to_color, t)
		for s in sides + 1:
			var angle := TAU * (s % sides) / sides
			var out := side * cos(angle) + other * sin(angle)
			var r := radii[i] * (1.0 + lumps * sin(angle * 3.0 + i * 0.9))
			add(points[i] + out * r, out, color, Vector2(wraps * s / sides, length), Vector2(flutter * t, 1.0))
		if i > 0:
			join_rows(first + (i - 1) * (sides + 1), first + i * (sides + 1), sides)


## Smooth ellipsoid. `lower` colours the bottom.
func ball(center: Vector3, size: Vector3, rings: int, sides: int, color: Color, lower: Color, occlusion := 1.0) -> void:
	var first := verts.size()
	for r in rings + 1:
		var v := PI * r / rings
		var y := -cos(v)
		var flat := sin(v)
		for s in sides + 1:
			var angle := TAU * (s % sides) / sides
			var unit := Vector3(cos(angle) * flat, y, sin(angle) * flat)
			add(center + unit * size, (unit / size).normalized(), lower.lerp(color, y * 0.5 + 0.5),
					Vector2(0.25, y * 0.5 + 0.5), Vector2(0.0, occlusion))
		if r > 0:
			join_rows(first + (r - 1) * (sides + 1), first + r * (sides + 1), sides)


## Rounded leaf of 4 triangles, folded a little along the middle and drooping at the tip.
func leaf(at: Vector3, along: Vector3, up: Vector3, length: float, width: float, color: Color,
		shade_normal: Vector3, flutter: float, occlusion: float) -> void:
	var side := along.cross(up).normalized() * width * 0.5
	var first := verts.size()
	var info := Vector2(flutter, occlusion)
	var root_info := Vector2(flutter * 0.3, occlusion * 0.8)
	add(at, shade_normal, color, Vector2(0.5, 0.0), root_info)
	var mid := at + along * length * 0.38 + up * length * 0.10
	add(mid - side, shade_normal, color, Vector2(0.0, 0.4), info)
	add(mid + side, shade_normal, color, Vector2(1.0, 0.4), info)
	var upper := at + along * length * 0.74 + up * length * 0.06
	add(upper - side * 0.72, shade_normal, color, Vector2(0.1, 0.75), info)
	add(upper + side * 0.72, shade_normal, color, Vector2(0.9, 0.75), info)
	add(at + along * length - up * length * 0.10, shade_normal, color, Vector2(0.5, 1.0), info)
	indices.append_array([first, first + 1, first + 2, first + 1, first + 3, first + 2,
			first + 3, first + 4, first + 2, first + 3, first + 5, first + 4])


## Leaf of two triangles, for petals and fern leaflets.
func blade(at: Vector3, along: Vector3, up: Vector3, length: float, width: float, color: Color,
		shade_normal: Vector3, flutter: float, occlusion: float) -> void:
	var side := along.cross(up).normalized() * width * 0.5
	var first := verts.size()
	var info := Vector2(flutter, occlusion)
	var middle := at + (along * 0.52 + up * 0.08) * length
	add(at, shade_normal, color, Vector2(0.5, 0.0), info)
	add(middle - side, shade_normal, color, Vector2(0.0, 0.55), info)
	add(middle + side, shade_normal, color, Vector2(1.0, 0.55), info)
	add(at + along * length, shade_normal, color, Vector2(0.5, 1.0), info)
	indices.append_array([first, first + 1, first + 2, first + 1, first + 3, first + 2])


## Flat triangle facing `out`, with its own vertices.
func facet(a: Vector3, b: Vector3, c: Vector3, out: Vector3, color: Color, uv_a: Vector2, uv_b: Vector2, uv_c: Vector2) -> void:
	var normal := (a - c).cross(a - b)
	if normal.length_squared() < 0.0000001:
		return
	normal = normal.normalized()
	var first := verts.size()
	var flip := normal.dot(out) < 0.0
	if flip:
		normal = -normal
	add(a, normal, color, uv_a)
	add(b, normal, color, uv_b)
	add(c, normal, color, uv_c)
	indices.append_array([first, first + 2, first + 1] if flip else [first, first + 1, first + 2])


## Sphere made from a cube: even triangles, good for displacing. `shape` maps a direction to a point.
func cube_ball(detail: int, shape: Callable, color: Color) -> void:
	var axes: Array[Basis] = [
		Basis(Vector3.RIGHT, Vector3.BACK, Vector3.UP), Basis(Vector3.LEFT, Vector3.UP, Vector3.BACK),
		Basis(Vector3.UP, Vector3.RIGHT, Vector3.BACK), Basis(Vector3.DOWN, Vector3.BACK, Vector3.RIGHT),
		Basis(Vector3.BACK, Vector3.UP, Vector3.RIGHT), Basis(Vector3.FORWARD, Vector3.RIGHT, Vector3.UP),
	]
	for face in axes:
		var first := verts.size()
		for row in detail + 1:
			for column in detail + 1:
				# tan() evens out the spacing towards the cube corners
				var a := tan((2.0 * column / detail - 1.0) * PI * 0.25)
				var b := tan((2.0 * row / detail - 1.0) * PI * 0.25)
				var unit := (face.x + face.y * a + face.z * b).normalized()
				add(shape.call(unit), unit, color)
			if row > 0:
				join_rows(first + (row - 1) * (detail + 1), first + row * (detail + 1), detail)


func arrays() -> Array:
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = verts
	data[Mesh.ARRAY_NORMAL] = normals
	data[Mesh.ARRAY_COLOR] = colors
	data[Mesh.ARRAY_TEX_UV] = uvs
	data[Mesh.ARRAY_TEX_UV2] = uv2s
	data[Mesh.ARRAY_INDEX] = indices
	return data


## Arrays with smooth normals across every vertex that shares a position.
func smooth_arrays(tangents := false) -> Array:
	var tool := SurfaceTool.new()
	tool.create_from_arrays(arrays())
	tool.generate_normals()
	if tangents:
		tool.generate_tangents()
	return tool.commit_to_arrays()


func add_raw(mesh: ArrayMesh, material: Material) -> void:
	_add(mesh, arrays(), material)


func add_smooth(mesh: ArrayMesh, material: Material, tangents := false) -> void:
	_add(mesh, smooth_arrays(tangents), material)


func _add(mesh: ArrayMesh, data: Array, material: Material) -> void:
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	mesh.surface_set_material(mesh.get_surface_count() - 1, material)
