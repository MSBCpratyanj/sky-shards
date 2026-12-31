extends RefCounted
## Collects bevelled boxes, wedges, tubes and gems into one mesh with a surface per material,
## plus the simple solids used for collision and for the selection outline.
##
## Two families:
## - piece() and extrude() make the wood, stone, slate and metal of the buildings (looks of materials.gd). They all
##   go into one surface, leave out the faces nobody sees, and bring their own simpler versions for the distance.
## - box(), wedge(), tube() and gem() use a material of part_materials.gd each.
##
## Vertex colour: r = random number per piece, g = look (pieces only), b = how dark (hidden core), a = 1 on bevels.
## UV: metres along the grain, and across it 0..1 per board for the old wood, metres for the rest.

const PartMaterials = preload("res://scripts/building/part_materials.gd")
const Mats = preload("res://scripts/core/materials.gd")

## The surface of all pieces.
const BUILDING := "building"

## How far a simpler version is off, in metres: without bevels, then also without small things.
const LOD_FLAT := 0.034
const LOD_ROUGH := 0.09

var whole: ArrayMesh ## a finished model from elsewhere, used instead of what is made here
var solids: Array[Dictionary] = [] ## { centre, size, basis } or { corners: 8 points }
## Neighbouring parts both make the piece on the corner they share. While this is true pieces look the same
## in every part, so it does not matter which of the two is in front.
var shared := false
## For the crystal versions of the stone parts, see crystal_shapes.gd: which look is replaced by which, and whether walls are
## filled with cut crystal instead of stones.
var instead := {}
var cut := false
var _surfaces := {}
var _rng := RandomNumberGenerator.new()


func _init(rng_seed := 1) -> void:
	_rng.seed = rng_seed


func random(low: float, high: float) -> float:
	return _rng.randf_range(low, high)


# --- Pieces of buildings ----------------------------------------------------

## A block. `faces` says for -x +x -y +y -z +z what each side is:
##   r  seen, with bevelled edges         f  seen, but cut off square
##   s  hidden against a neighbour: only the bevels towards it are made, as a groove
##   n  hidden, nothing is made
func piece(look: String, centre: Vector3, size: Vector3, faces := "rrrrrr", bevel := 0.02, turn := Basis.IDENTITY, dark := 0.0) -> void:
	var x := size.x * 0.5
	var y := size.y * 0.5
	var grain := Vector3.ZERO
	grain[size.max_axis_index()] = 1.0
	extrude(look, PackedVector2Array([Vector2(-x, -y), Vector2(x, -y), Vector2(x, y), Vector2(-x, y)]), size.z, Transform3D(turn, centre),
			faces[2] + faces[1] + faces[3] + faces[0], faces[4] + faces[5], bevel, grain, dark)


## A convex outline in x and y (counter-clockwise), `depth` thick around z = 0. `sides` has a letter as in piece()
## for each edge of the outline, `caps` one for -z and one for +z.
func extrude(look: String, outline: PackedVector2Array, depth: float, at := Transform3D.IDENTITY, sides := "rrrr", caps := "rr",
		bevel := 0.02, grain := Vector3.RIGHT, dark := 0.0) -> void:
	var s := _surface(BUILDING)
	look = instead.get(look, look)
	var count := outline.size()
	var half := depth * 0.5
	var color := Color(0.0 if shared else _rng.randf_range(0.02, 1.0), Mats.LOOKS.keys().find(look) / 255.0, dark, 0.0)
	var groove := Color(color, 0.0)
	groove.b = maxf(dark, 0.65)
	var ways := PackedVector2Array()
	var least := depth
	var most := depth
	for i in count:
		var side := outline[(i + 1) % count] - outline[i]
		ways.append(side.normalized())
		least = minf(least, side.length())
		most = maxf(most, side.length())
	bevel = minf(bevel, least * 0.42)
	var out := [Vector3.FORWARD, Vector3.BACK] # normals: two caps, then the sides
	var kinds := caps + sides
	for way in ways:
		out.append(Vector3(way.y, -way.x, 0))
	# Width of the bevels: of the edges along z, and between each cap and side.
	var upright := PackedFloat32Array()
	var rims := [PackedFloat32Array(), PackedFloat32Array()]
	for i in count:
		upright.append(bevel if _soft(sides[i - 1], sides[i]) else 0.0)
		for c in 2:
			rims[c].append(bevel if _soft(caps[c], sides[i]) else 0.0)

	# Where each face begins and ends inside its bevels. Needed for hidden faces too, as bevels lead there.
	var cap_ids := [PackedInt32Array(), PackedInt32Array()]
	var side_ids := [] # per side: [start at -z, end at -z, end at +z, start at +z]
	var frame := _frame(at, grain)
	for c in 2:
		var z := half * (c * 2 - 1)
		var rim: PackedFloat32Array = rims[c]
		var points := PackedVector3Array()
		for i in count:
			var before := (i + count - 1) % count
			var turned := ways[before].cross(ways[i])
			var p := outline[i]
			if turned > 0.001:
				p += (ways[i] * rim[before] - ways[before] * rim[i]) / turned
			points.append(Vector3(p.x, p.y, z))
		cap_ids[c] = _face_points(s, points, out[c], frame, _edges(outline, ways, points, kinds), groove if caps[c] == "s" else color)
		if caps[c] == "r":
			_fan(s.indices, s, cap_ids[c], out[c], frame)
		elif caps[c] == "f": # cut square through the bevels
			var cut := PackedVector3Array()
			for i in count:
				if upright[i] > 0.0:
					var p := outline[i] - ways[(i + count - 1) % count] * upright[i]
					cut.append(Vector3(p.x, p.y, z))
				var q := outline[i] + ways[i] * upright[i]
				cut.append(Vector3(q.x, q.y, z))
			_fan(s.indices, s, _face_points(s, cut, out[c], frame, _edges(outline, ways, cut, kinds), color), out[c], frame)
		if caps[c] in "rf":
			var full := PackedVector3Array()
			for p in outline:
				full.append(Vector3(p.x, p.y, z))
			_simple(s, _face_points(s, full, out[c], frame, _edges(outline, ways, full, kinds), color), out[c], frame, most, INF)
	for k in count:
		var from := outline[k] + ways[k] * upright[k]
		var to := outline[(k + 1) % count] - ways[k] * upright[(k + 1) % count]
		var low := -half + float(rims[0][k])
		var high := half - float(rims[1][k])
		var normal: Vector3 = out[2 + k]
		var points := PackedVector3Array([Vector3(from.x, from.y, low), Vector3(to.x, to.y, low), Vector3(to.x, to.y, high), Vector3(from.x, from.y, high)])
		side_ids.append(_face_points(s, points, normal, frame, _side_edges(outline, k, points, half, kinds), groove if sides[k] == "s" else color))
		if sides[k] == "r":
			_fan(s.indices, s, side_ids[k], normal, frame)
		elif sides[k] == "f":
			var a := outline[k]
			var b := outline[(k + 1) % count]
			var cut := PackedVector3Array()
			for corner: Array in [[a, 1.0, 0, k], [b, -1.0, 0, k + 1], [b, -1.0, 1, k + 1], [a, 1.0, 1, k]]:
				var z: float = half * (corner[2] * 2 - 1)
				var beside: int = (k + 1) % count if corner[1] < 0.0 else (k + count - 1) % count
				var off: float = rims[corner[2]][beside]
				var on_cap := Vector3(corner[0].x + ways[k].x * off * corner[1], corner[0].y + ways[k].y * off * corner[1], z)
				var on_side := Vector3(corner[0].x, corner[0].y, z - signf(z) * off)
				if off <= 0.0:
					cut.append(on_cap)
				elif (corner[1] > 0.0) == (corner[2] == 0): # always once around
					cut.append_array([on_side, on_cap])
				else:
					cut.append_array([on_cap, on_side])
			_fan(s.indices, s, _face_points(s, cut, normal, frame, _side_edges(outline, k, cut, half, kinds), color), normal, frame)
		if sides[k] in "rf":
			var a := outline[k]
			var b := outline[(k + 1) % count]
			var full := PackedVector3Array([Vector3(a.x, a.y, -half), Vector3(b.x, b.y, -half), Vector3(b.x, b.y, half), Vector3(a.x, a.y, half)])
			_simple(s, _face_points(s, full, normal, frame, _side_edges(outline, k, full, half, kinds), color), normal, frame, most, minf(a.distance_to(b), depth))

	# The bevels use the points of the faces beside them, so the light runs round the edge.
	for k in count:
		var next := (k + 1) % count
		for c in 2:
			if rims[c][k] > 0.0:
				var ids: PackedInt32Array = side_ids[k]
				_fan(s.indices, s, PackedInt32Array([cap_ids[c][k], cap_ids[c][next], ids[1 if c == 0 else 2], ids[0 if c == 0 else 3]]), out[c] + out[2 + k], frame)
		if upright[k] > 0.0:
			var before: int = (k + count - 1) % count
			_fan(s.indices, s, PackedInt32Array([side_ids[before][1], side_ids[before][2], side_ids[k][3], side_ids[k][0]]), out[2 + before] + out[2 + k], frame)
			for c in 2:
				if rims[c][k] > 0.0 and rims[c][before] > 0.0:
					_fan(s.indices, s, PackedInt32Array([cap_ids[c][k], side_ids[before][1 if c == 0 else 2], side_ids[k][0 if c == 0 else 3]]), out[c] + out[2 + k] + out[2 + before], frame)


## A thin sheet in the xy plane that is seen from both sides, for materials without culling such as glass.
func pane(material: String, outline: PackedVector2Array, z: float) -> void:
	var s := _surface(material)
	var first := s.points.size()
	for p in outline:
		s.points.append(Vector3(p.x, p.y, z))
		s.normals.append(Vector3.BACK)
		s.tangents.append_array([1.0, 0.0, 0.0, 1.0])
		s.uvs.append(p)
		s.colors.append(Color(0.5, 0.0, 0.0, 0.0))
	for i in range(1, outline.size() - 1):
		s.indices.append_array([first, first + i + 1, first + i])


## Small round-topped nail or rivet, pointing to local +z of `at`.
func stud(look: String, at: Transform3D, size := 0.05, height := 0.02) -> void:
	piece(look, at * Vector3(0, 0, height * 0.5), Vector3(size, size, height), "ssssnr", height * 0.9, at.basis)


## Cuts a convex outline along the line through `on`, keeps the side `keep` points to. The new edge gets `kind`.
## Returns [outline, sides]; the outline is empty if (almost) nothing is left.
static func sliced(outline: PackedVector2Array, sides: String, on: Vector2, keep: Vector2, kind := "n") -> Array:
	var points := PackedVector2Array()
	var letters := ""
	var count := outline.size()
	for i in count:
		var a := outline[i]
		var b := outline[(i + 1) % count]
		var da := (a - on).dot(keep)
		var db := (b - on).dot(keep)
		if da >= 0.0:
			points.append(a)
			letters += sides[i] if db >= 0.0 or da > 0.0 else kind
		if da * db < 0.0:
			points.append(a.lerp(b, da / (da - db)))
			letters += kind if da > 0.0 else sides[i]
	var clean := PackedVector2Array()
	var kept := ""
	for i in points.size(): # without edges of no length
		if points[i].distance_to(points[(i + 1) % points.size()]) > 0.012:
			clean.append(points[i])
			kept += letters[i]
	var area := 0.0
	for i in clean.size():
		area += clean[i].cross(clean[(i + 1) % clean.size()]) * 0.5
	return [clean, kept] if clean.size() > 2 and area > 0.0025 else [PackedVector2Array(), ""]


static func _soft(a: String, b: String) -> bool:
	return (a == "r" or b == "r") and (a == "r" or a == "s") and (b == "r" or b == "s")


# Everything needed to put local points into the mesh: [transform, matrix for normals, grain, mirrored].
func _frame(at: Transform3D, grain: Vector3) -> Array:
	return [at, at.basis.inverse().transposed(), grain, at.basis.determinant() < 0.0]


func _face_points(s: Surface, points: PackedVector3Array, normal: Vector3, frame: Array, edges: PackedFloat32Array, color: Color) -> PackedInt32Array:
	var at: Transform3D = frame[0]
	var grain: Vector3 = frame[2]
	var along := grain - normal * grain.dot(normal)
	if along.length_squared() < 0.05:
		along = Vector3.UP if absf(normal.y) < 0.7 else Vector3.RIGHT
		along -= normal * along.dot(normal)
	along = along.normalized()
	var across := normal.cross(along)
	var up: Vector3 = (frame[1] * normal).normalized()
	var tangent := at.basis * along
	tangent = (tangent - up * tangent.dot(up)).normalized()
	var hand := 1.0 if frame[3] else -1.0
	var ids := PackedInt32Array()
	for p in points:
		ids.append(s.points.size())
		s.points.append(at * p)
		s.normals.append(up)
		s.tangents.append_array([tangent.x, tangent.y, tangent.z, hand])
		s.uvs.append(Vector2(p.dot(along), p.dot(across)))
		s.colors.append(color)
	s.edges.append_array(edges)
	return ids


## Distance of points on a cap to up to four edges of the outline, the longest ones with a bevel.
static func _edges(outline: PackedVector2Array, ways: PackedVector2Array, points: PackedVector3Array, kinds: String) -> PackedFloat32Array:
	var seen := []
	for k in ways.size():
		if kinds[2 + k] in "rs":
			seen.append(k)
	if seen.size() > 4:
		seen.sort_custom(func(a: int, b: int) -> bool: return outline[a].distance_squared_to(outline[(a + 1) % ways.size()]) > outline[b].distance_squared_to(outline[(b + 1) % ways.size()]))
	var result := PackedFloat32Array()
	for p in points:
		for i in 4:
			result.append(ways[seen[i]].cross(Vector2(p.x, p.y) - outline[seen[i]]) if i < seen.size() else 1.0)
	return result


static func _side_edges(outline: PackedVector2Array, k: int, points: PackedVector3Array, half: float, kinds: String) -> PackedFloat32Array:
	var count := outline.size()
	var a := outline[k]
	var b := outline[(k + 1) % count]
	var before := kinds[2 + (k + count - 1) % count] in "rs"
	var after := kinds[2 + (k + 1) % count] in "rs"
	var result := PackedFloat32Array()
	for p in points:
		var flat := Vector2(p.x, p.y)
		result.append_array([p.z + half if kinds[0] in "rs" else 1.0, half - p.z if kinds[1] in "rs" else 1.0,
				flat.distance_to(a) if before else 1.0, flat.distance_to(b) if after else 1.0])
	return result


## Triangles over a convex face, turned so that it is seen from where `normal` points.
func _fan(list: PackedInt32Array, s: Surface, ids: PackedInt32Array, normal: Vector3, frame: Array) -> void:
	var up: Vector3 = frame[1] * normal
	for i in range(1, ids.size() - 1):
		var a := s.points[ids[0]]
		var facing := (s.points[ids[i]] - a).cross(s.points[ids[i + 1]] - a).dot(up)
		if absf(facing) > 1e-9:
			list.append_array([ids[0], ids[i + 1], ids[i]] if facing > 0.0 else [ids[0], ids[i], ids[i + 1]])


## A face for the distance. `most` is the largest size of its piece, `least` the width of this face.
func _simple(s: Surface, ids: PackedInt32Array, normal: Vector3, frame: Array, most: float, least: float) -> void:
	_fan(s.flat, s, ids, normal, frame)
	if most > 0.17 and least > 0.06:
		_fan(s.rough, s, ids, normal, frame)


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
		_quad(s, at, at + 1, at + 3, at + 2, side.cross(front).dot(up) < 0.0)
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
	if whole:
		return whole
	var importer := ImporterMesh.new()
	for material: String in _surfaces:
		if material != BUILDING:
			importer.add_surface(Mesh.PRIMITIVE_TRIANGLES, _surfaces[material].arrays(), [], {}, PartMaterials.get_material(material))
	importer.generate_lods(40.0, 0.0, [])
	if not _surfaces.has(BUILDING):
		return importer.get_mesh()
	var result := ArrayMesh.new()
	var pieces: Surface = _surfaces[BUILDING]
	var arrays := pieces.arrays()
	arrays[Mesh.ARRAY_CUSTOM0] = pieces.edges
	var simpler := {}
	if not pieces.flat.is_empty():
		simpler[LOD_FLAT] = pieces.flat
		if not pieces.rough.is_empty():
			simpler[LOD_ROUGH] = pieces.rough
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], simpler, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	result.surface_set_material(0, Mats.building())
	for i in importer.get_surface_count():
		var lods := {}
		for k in importer.get_surface_lod_count(i):
			lods[importer.get_surface_lod_size(i, k)] = importer.get_surface_lod_indices(i, k)
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, importer.get_surface_arrays(i), [], lods)
		result.surface_set_material(result.get_surface_count() - 1, importer.get_surface_material(i))
	return result


class Surface:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var tangents := PackedFloat32Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var edges := PackedFloat32Array() # pieces only: distance to four edges, and the two simpler versions
	var flat := PackedInt32Array()
	var rough := PackedInt32Array()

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
