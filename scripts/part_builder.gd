extends RefCounted
## Collects bevelled boxes, wedges, tubes and gems into one mesh with a surface per material,
## plus the simple solids used for collision and for the selection outline.
##
## Vertex colour: r = random number per piece, b = how dark (hidden core), a = 1 on bevels.
## UV: metres along the grain, and across it 0..1 per board for wood, metres for the rest.

const PartMaterials = preload("res://scripts/part_materials.gd")

var solids: Array[Dictionary] = [] ## { centre, size, basis } or { corners: 8 points }
var _surfaces := {}
var _rng := RandomNumberGenerator.new()


func _init(rng_seed := 1) -> void:
	_rng.seed = rng_seed


func random(low: float, high: float) -> float:
	return _rng.randf_range(low, high)


# --- Shapes -----------------------------------------------------------------

func box(material: String, centre: Vector3, size: Vector3, bevel := 0.018, turn := Basis.IDENTITY, dark := 0.0) -> void:
	var s := _surface(material)
	var half := size * 0.5
	bevel = minf(bevel, minf(half.x, minf(half.y, half.z)) * 0.9)
	var grain := size.max_axis_index()
	var boards := material.begins_with("wood") or material.begins_with("shingle")
	var tone := _rng.randf()
	var start := _rng.randf() * 3.0
	for axis in 3:
		var u := grain if grain != axis else (axis + 1) % 3
		var v := 3 - axis - u
		var along := Vector3.ZERO
		along[u] = 1.0
		var across := Vector3.ZERO
		across[v] = 1.0
		var us := _steps(half[u], bevel)
		var vs := _steps(half[v], bevel)
		var n := us.size()
		for direction: float in [-1.0, 1.0]:
			var face := Vector3.ZERO
			face[axis] = direction
			var first: int = s.points.size()
			for b in vs:
				for a in us:
					var p := face * half[axis] + along * a + across * b
					var normal := face
					if bevel > 0.0:
						var inner := p.clamp(bevel * Vector3.ONE - half, half - bevel * Vector3.ONE)
						normal = (p - inner).normalized()
						p = inner + normal * bevel
					var tangent := turn * (along - normal * along.dot(normal)).normalized()
					var edge := 1.0 - maxf(absf(normal.x), maxf(absf(normal.y), absf(normal.z)))
					s.points.append(centre + turn * p)
					s.normals.append(turn * normal)
					s.tangents.append_array([tangent.x, tangent.y, tangent.z, -face.cross(along).dot(across)])
					s.uvs.append(Vector2(a + start, b / size[v] + 0.5 if boards else b + start))
					s.colors.append(Color(tone, 0.0, dark, clampf(edge * 3.4, 0.0, 1.0)))
			var flip := along.cross(across).dot(face) > 0.0
			for y in n - 1:
				for x in n - 1:
					_quad(s, first + y * n + x, first + y * n + x + 1, first + (y + 1) * n + x + 1, first + (y + 1) * n + x, flip)


## Any block with 8 corners: 4 around the bottom, then the 4 above them. Flat faces.
func wedge(material: String, corners: Array, dark := 0.0) -> void:
	var s := _surface(material)
	var middle := _middle(corners)
	var tone := _rng.randf()
	var boards := material.begins_with("wood") or material.begins_with("shingle")
	for face: Array in _faces(corners):
		var normal: Vector3 = face[1]
		var points: Array = face[0]
		if normal.dot(points[0] - middle) < 0.0:
			normal = -normal
		var along: Vector3 = points[1] - points[0]
		for i in points.size(): # the longest side sets the grain
			var side: Vector3 = points[(i + 1) % points.size()] - points[i]
			if side.length() > along.length():
				along = side
		along = along.normalized()
		var across := normal.cross(along)
		var width := 0.001
		for p: Vector3 in points:
			width = maxf(width, absf((p - points[0]).dot(across)))
		var first: int = s.points.size()
		for p: Vector3 in points:
			var from: Vector3 = p - points[0]
			s.points.append(p)
			s.normals.append(normal)
			s.tangents.append_array([along.x, along.y, along.z, -1.0])
			s.uvs.append(Vector2(from.dot(along), absf(from.dot(across)) / width if boards else from.dot(across)))
			s.colors.append(Color(tone, 0.0, dark, 0.0))
		var flip: bool = (points[1] - points[0]).cross(points[2] - points[0]).dot(normal) > 0.0
		for i in range(1, points.size() - 1):
			s.indices.append_array([first, first + i + 1, first + i] if flip else [first, first + i, first + i + 1])


## Round bar between two points; different end radii make a cone.
func tube(material: String, from: Vector3, to: Vector3, radius: float, end_radius := -1.0, sides := 10) -> void:
	var s := _surface(material)
	if end_radius < 0.0:
		end_radius = radius
	var up := (to - from).normalized()
	var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.BACK).normalized()
	var front := side.cross(up)
	var tone := _rng.randf()
	var first: int = s.points.size()
	for i in sides + 1:
		var angle := TAU * i / sides
		var out := side * cos(angle) + front * sin(angle)
		for end in 2:
			s.points.append((from if end == 0 else to) + out * (radius if end == 0 else end_radius))
			s.normals.append(out)
			s.tangents.append_array([up.x, up.y, up.z, -1.0])
			s.uvs.append(Vector2(from.distance_to(to) * end, float(i) / sides))
			s.colors.append(Color(tone, 0.0, 0.0, 0.0))
	for i in sides:
		var at := first + i * 2
		_quad(s, at, at + 1, at + 3, at + 2, side.cross(front).dot(up) > 0.0)
	for end in 2:
		var middle: int = s.points.size()
		var size := radius if end == 0 else end_radius
		var normal := -up if end == 0 else up
		if size < 0.005:
			continue
		for i in sides + 1:
			var angle := TAU * i / sides
			var out := side * cos(angle) + front * sin(angle)
			s.points.append((from if end == 0 else to) + out * size * float(i > 0))
			s.normals.append(normal)
			s.tangents.append_array([side.x, side.y, side.z, -1.0])
			s.uvs.append(Vector2(cos(angle), sin(angle)) * size)
			s.colors.append(Color(tone, 0.0, 0.0, 0.0))
		s.points[middle] = from if end == 0 else to
		s.points.append(s.points[middle + 1]) # closes the ring; point 0 is the centre
		s.normals.append(normal)
		s.tangents.append_array([side.x, side.y, side.z, -1.0])
		s.uvs.append(Vector2.ZERO)
		s.colors.append(Color(tone, 0.0, 0.0, 0.0))
		var angles := side.cross(front).dot(normal) > 0.0
		for i in range(1, sides + 1):
			s.indices.append_array([middle, middle + i + 1, middle + i] if angles else [middle, middle + i, middle + i + 1])


## Pointed six-sided crystal with flat facets, standing around `centre`.
func gem(material: String, centre: Vector3, radius: float, height: float, turn := Basis.IDENTITY) -> void:
	var s := _surface(material)
	var levels := [Vector2(0.0, -0.5), Vector2(0.86, -0.22), Vector2(1.0, 0.12), Vector2(0.0, 0.5)]
	for level in 3:
		for i in 6:
			var ring := []
			for corner: Array in [[level, i], [level, i + 1], [level + 1, i + 1], [level + 1, i]]:
				var spec: Vector2 = levels[corner[0]]
				var angle: float = TAU * (int(corner[1]) % 6) / 6.0
				ring.append(Vector3(cos(angle) * spec.x * radius, spec.y * height, sin(angle) * spec.x * radius))
			var normal: Vector3 = (ring[2] - ring[0]).cross(ring[3] - ring[1]).normalized()
			if normal.dot(ring[0] + ring[1] + ring[2] + ring[3]) < 0.0:
				normal = -normal
			var first: int = s.points.size()
			var tone := _rng.randf()
			for p: Vector3 in ring:
				s.points.append(centre + turn * p)
				s.normals.append(turn * normal)
				s.tangents.append_array([1.0, 0.0, 0.0, 1.0])
				s.uvs.append(Vector2(p.x + p.z, p.y))
				s.colors.append(Color(tone, 0.0, 0.0, 0.0))
			_quad(s, first, first + 1, first + 2, first + 3, (ring[2] - ring[0]).cross(ring[3] - ring[1]).dot(normal) > 0.0)


# --- Solids -----------------------------------------------------------------

func solid(centre: Vector3, size: Vector3, turn := Basis.IDENTITY) -> void:
	solids.append({ "centre": centre, "size": size, "basis": turn })


func solid_wedge(corners: Array) -> void:
	solids.append({ "corners": corners })


## The solids as one closed mesh with smooth normals, which the outline shader needs.
func outline_mesh() -> ArrayMesh:
	var hull := new_like()
	for entry in solids:
		if entry.has("corners"):
			hull.wedge("outline", entry["corners"])
		else:
			hull.box("outline", entry["centre"], entry["size"], 0.05, entry["basis"])
	var s: Surface = hull._surfaces.get("outline")
	var mesh := ArrayMesh.new()
	if s == null:
		return mesh
	var sums := {}
	for i in range(0, s.indices.size(), 3):
		var a := s.points[s.indices[i]]
		var b := s.points[s.indices[i + 1]]
		var c := s.points[s.indices[i + 2]]
		var normal := (c - a).cross(b - a)
		for p: Vector3 in [a, b, c]:
			var key := Vector3i((p * 1000.0).round())
			sums[key] = sums.get(key, Vector3.ZERO) + normal
	for i in s.points.size():
		s.normals[i] = sums.get(Vector3i((s.points[i] * 1000.0).round()), Vector3.UP).normalized()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, s.arrays())
	return mesh


func new_like() -> RefCounted:
	return get_script().new()


# --- Result -----------------------------------------------------------------

## The finished mesh, with materials and with simpler versions for the distance.
func mesh() -> ArrayMesh:
	var importer := ImporterMesh.new()
	for material: String in _surfaces:
		importer.add_surface(Mesh.PRIMITIVE_TRIANGLES, _surfaces[material].arrays(), [], {}, PartMaterials.get_material(material))
	importer.generate_lods(40.0, 0.0, [])
	return importer.get_mesh()


class Surface:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var tangents := PackedFloat32Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()

	func arrays() -> Array:
		var result := []
		result.resize(Mesh.ARRAY_MAX)
		result[Mesh.ARRAY_VERTEX] = points
		result[Mesh.ARRAY_NORMAL] = normals
		result[Mesh.ARRAY_TANGENT] = tangents
		result[Mesh.ARRAY_TEX_UV] = uvs
		result[Mesh.ARRAY_COLOR] = colors
		result[Mesh.ARRAY_INDEX] = indices
		return result


func _surface(material: String) -> Surface:
	if not _surfaces.has(material):
		_surfaces[material] = Surface.new()
	return _surfaces[material]


func _steps(half: float, bevel: float) -> PackedFloat32Array:
	if bevel <= 0.0:
		return PackedFloat32Array([-half, half])
	return PackedFloat32Array([-half, -half + bevel, half - bevel, half])


func _quad(s: Surface, a: int, b: int, c: int, d: int, flip: bool) -> void:
	s.indices.append_array([a, c, b, a, d, c] if flip else [a, b, c, a, c, d])


static func _middle(corners: Array) -> Vector3:
	var sum := Vector3.ZERO
	for p: Vector3 in corners:
		sum += p
	return sum / corners.size()


## The sides of a wedge as [points, normal], without the ones that have no area.
static func _faces(c: Array) -> Array:
	var result := []
	for quad: Array in [[0, 1, 2, 3], [4, 5, 6, 7], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]]:
		var points := []
		for i: int in quad:
			if points.is_empty() or (not c[i].is_equal_approx(points[-1]) and not c[i].is_equal_approx(points[0])):
				points.append(c[i])
		if points.size() < 3:
			continue
		var normal: Vector3 = (points[1] - points[0]).cross(points[2] - points[0])
		if normal.length() > 0.0001:
			result.append([points, normal.normalized()])
	return result
