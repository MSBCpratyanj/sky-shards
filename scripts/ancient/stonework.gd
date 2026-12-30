extends RefCounted
## Makes the stones of the ancient builders: chamfered blocks of any eight corners, flat sheets, pipes, crystals and
## leaves, all in one mesh with one material (looks.gd), and the simple solids for the collision.
## kit.gd builds pillars, arches and stairs from it.
##
## `place` is put before everything that is made: a module sets it, works around its own middle, and sets it back.
## While `fine` is true things go into a second mesh for small detail, which is not drawn far away and casts no shadow.

const Looks = preload("res://scripts/ancient/looks.gd")

const STONE := Looks.STONE
const PALE := Looks.PALE
const DARK := Looks.DARK
const BRONZE := Looks.BRONZE
const ENERGY := Looks.ENERGY
const LEAF := Looks.LEAF
const CYAN := Looks.CYAN
const VIOLET := Looks.VIOLET
const WOOD := Looks.WOOD
const IRON := Looks.IRON
const BARK := Looks.BARK
const SOIL := Looks.SOIL
const EMBER := Looks.EMBER
const DUST := Looks.DUST
const GROWTH := Looks.GROWTH
const GLOW := Looks.GLOW

## Sides of a block that nobody sees. They are left out, and the edges beside them stay sharp.
const DOWN := 1
const UP := 2
const FRONT := 4 ## -z
const RIGHT := 8 ## +x
const BACK := 16 ## +z
const LEFT := 32 ## -x
const AROUND := FRONT | RIGHT | BACK | LEFT

## Carvings, see the shader.
const PLAIN := 0
const PANEL := 1
const SIGN := 2
const ANGLES := 3
const RUNES := 4

const FACES := [[0, 1, 2, 3], [4, 5, 6, 7], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]]
## The face on the other side of each edge of a face.
const BESIDE := [[2, 3, 4, 5], [2, 3, 4, 5], [0, 3, 1, 5], [0, 4, 1, 2], [0, 5, 1, 3], [0, 2, 1, 4]]
const FLAT_PATTERN := 64
const DETAIL_END := 55.0
## How far a simpler version is off, in metres: without chamfers, then also without thin trim.
const LOD_FLAT := 0.034
const LOD_ROUGH := 0.10
const THIN := 0.15

var place := Transform3D.IDENTITY
var fine := false
var split := false ## leaves go into the second mesh by themselves (for large things; small ones use mesh() alone)
var solids: Array[Dictionary] = [] ## { centre, size, basis } or { corners: 8 points }
var where := "home" ## whose material it gets

var _rng := RandomNumberGenerator.new()
var _bulk := Heap.new()
var _small := Heap.new()

static var _patterns := {} ## hidden sides -> triangles of a block


func _init(rng_seed := 1, of := "home") -> void:
	_rng.seed = rng_seed
	where = of


func random(low: float, high: float) -> float:
	return _rng.randf_range(low, high)


# --- Stones -----------------------------------------------------------------

## A block with 8 corners: 4 around the bottom, then the 4 above them.
func block(look: int, corners: PackedVector3Array, bevel := 0.03, hidden := 0, carve := 0, moss := 0.0) -> void:
	var c := place * corners
	if (c[2] - c[0]).cross(c[3] - c[1]).dot(c[4] - c[0] + c[6] - c[2]) > 0.0: # the other way round
		c = PackedVector3Array([c[1], c[0], c[3], c[2], c[5], c[4], c[7], c[6]])
		hidden = (hidden & ~(LEFT | RIGHT)) | (LEFT if hidden & RIGHT else 0) | (RIGHT if hidden & LEFT else 0)
	var h := _small if fine else _bulk
	var first := h.points.size()
	var sharp := first if bevel <= 0.0 or fine else first + 24 # where the points without chamfers are
	h.grow(24 if sharp == first else 48)
	var points := h.points
	var normals := h.normals
	var tangents := h.tangents
	var uvs := h.uvs
	var colors := h.colors
	var edges := h.edges
	var color := Color(_rng.randf_range(0.02, 1.0), look / 255.0, moss, carve / 8.0)
	var ways := PackedVector3Array([Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO])
	var into := PackedVector3Array([Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO])
	var off := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	for f in 6:
		if hidden >> f & 1:
			continue
		var face: Array = FACES[f]
		var beside: Array = BESIDE[f]
		var p := PackedVector3Array([c[face[0]], c[face[1]], c[face[2]], c[face[3]]])
		var up := (p[2] - p[0]).cross(p[3] - p[1]).normalized()
		if f > 0:
			up = -up
		var least := INF
		for k in 4:
			var way := p[(k + 1) & 3] - p[k]
			var long := way.length()
			if long > 0.001:
				least = minf(least, long)
				way /= long
			ways[k] = way
			into[k] = way.cross(up) if f > 0 else up.cross(way)
		for k in 4:
			off[k] = 0.0 if hidden >> int(beside[k]) & 1 else minf(bevel, least * 0.4)
		var middle := (p[0] + p[1] + p[2] + p[3]) * 0.25
		var along := ways[0] if ways[0] != Vector3.ZERO else ways[2]
		var across := up.cross(along)
		var at := first + f * 4
		for i in 4:
			var q := p[i] + ways[i] * off[(i + 3) & 3] - ways[(i + 3) & 3] * off[i]
			points[at] = q
			normals[at] = up
			var t := at * 4
			tangents[t] = along.x
			tangents[t + 1] = along.y
			tangents[t + 2] = along.z
			tangents[t + 3] = -1.0
			uvs[at] = Vector2((q - middle).dot(along), (q - middle).dot(across))
			colors[at] = color
			edges[t] = absf((q - p[0]).dot(into[0]))
			edges[t + 1] = absf((q - p[1]).dot(into[1]))
			edges[t + 2] = absf((q - p[2]).dot(into[2]))
			edges[t + 3] = absf((q - p[3]).dot(into[3]))
			if sharp != first:
				var s := at + 24
				q = p[i]
				points[s] = q
				normals[s] = up
				uvs[s] = Vector2((q - middle).dot(along), (q - middle).dot(across))
				colors[s] = color
				t = s * 4
				tangents[t] = along.x
				tangents[t + 1] = along.y
				tangents[t + 2] = along.z
				tangents[t + 3] = -1.0
				edges[t] = absf((q - p[0]).dot(into[0]))
				edges[t + 1] = absf((q - p[1]).dot(into[1]))
				edges[t + 2] = absf((q - p[2]).dot(into[2]))
				edges[t + 3] = absf((q - p[3]).dot(into[3]))
			at += 1
	h.use(h.indices, _pattern(hidden | FLAT_PATTERN if bevel <= 0.0 else hidden), first)
	if not fine:
		h.use(h.flat, _pattern(hidden | FLAT_PATTERN), sharp)
		var sizes := [c[0].distance_to(c[1]), c[0].distance_to(c[3]), c[0].distance_to(c[4])]
		sizes.sort()
		if sizes[1] > THIN:
			h.use(h.rough, _pattern(hidden | FLAT_PATTERN), sharp)


## A box by its middle.
func box(look: int, centre: Vector3, size: Vector3, bevel := 0.03, turn := 0.0, hidden := 0, carve := 0, moss := 0.0) -> void:
	tilted(look, Transform3D(Basis(Vector3.UP, turn), centre), size, bevel, hidden, carve, moss)


func tilted(look: int, at: Transform3D, size: Vector3, bevel := 0.03, hidden := 0, carve := 0, moss := 0.0) -> void:
	var h := size * 0.5
	block(look, at * PackedVector3Array([Vector3(-h.x, -h.y, -h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, -h.y, h.z), Vector3(-h.x, -h.y, h.z),
			Vector3(-h.x, h.y, -h.z), Vector3(h.x, h.y, -h.z), Vector3(h.x, h.y, h.z), Vector3(-h.x, h.y, h.z)]), bevel, hidden, carve, moss)


## A block that changes its width on the way up. `at` is the middle of its foot.
func taper(look: int, at: Vector3, foot: Vector2, top: Vector2, height: float, bevel := 0.04, hidden := DOWN, carve := 0, lean := Vector3.ZERO, moss := 0.0) -> void:
	var a := foot * 0.5
	var b := top * 0.5
	var over := at + Vector3.UP * height + lean
	block(look, PackedVector3Array([at + Vector3(-a.x, 0, -a.y), at + Vector3(a.x, 0, -a.y), at + Vector3(a.x, 0, a.y), at + Vector3(-a.x, 0, a.y),
			over + Vector3(-b.x, 0, -b.y), over + Vector3(b.x, 0, -b.y), over + Vector3(b.x, 0, b.y), over + Vector3(-b.x, 0, b.y)]), bevel, hidden, carve, moss)


## Stones of a flat ring, or of a part of it. FRONT is the inner side, BACK the outer one.
func ring(look: int, centre: Vector3, inner: float, outer: float, low: float, high: float, from := 0.0, to := TAU, count := 16, gap := 0.012, bevel := 0.03, hidden := DOWN, carve := 0, slope := 0.0, moss := 0.0) -> void:
	for i in count:
		var a := lerpf(from, to, float(i) / count)
		var b := lerpf(from, to, (i + 1.0) / count)
		var wa := Vector3(cos(a), 0, sin(a))
		var wb := Vector3(cos(b), 0, sin(b))
		var side := (wb - wa).normalized() * gap
		var y0 := Vector3.UP * low + centre
		var y1 := Vector3.UP * high + centre
		block(look, PackedVector3Array([y0 + wa * inner + side, y0 + wb * inner - side, y0 + wb * outer - side, y0 + wa * outer + side,
				y1 + wa * inner + side, y1 + wb * inner - side, y1 + wb * (outer - slope) - side, y1 + wa * (outer - slope) + side]), bevel, hidden, carve, moss)


## Stones of a standing ring or arch in the xy plane. Angle 0 is its right, a quarter turn its top. DOWN is the inner side.
func vault(look: int, centre: Vector3, inner: float, outer: float, depth: float, from: float, to: float, count: int, gap := 0.012, bevel := 0.04, hidden := 0, carve := 0) -> void:
	for i in count:
		var a := lerpf(from, to, float(i) / count)
		var b := lerpf(from, to, (i + 1.0) / count)
		var wa := Vector3(cos(a), sin(a), 0)
		var wb := Vector3(cos(b), sin(b), 0)
		var side := (wb - wa).normalized() * gap
		var z := Vector3(0, 0, depth * 0.5)
		block(look, PackedVector3Array([centre + wb * inner - side - z, centre + wa * inner + side - z, centre + wa * inner + side + z, centre + wb * inner - side + z,
				centre + wb * outer - side - z, centre + wa * outer + side - z, centre + wa * outer + side + z, centre + wb * outer - side + z]), bevel, hidden, carve)


## A strip that follows an outline in the xy plane, with proper corners. `out` is where its thickness goes: to the right
## of the way of the outline when positive.
func band(look: int, outline: PackedVector2Array, thick: float, z: float, depth: float, closed := false, bevel := 0.018, hidden := 0) -> void:
	var count := outline.size()
	var shifted := PackedVector2Array()
	for i in count:
		var before := (outline[i] - outline[(i + count - 1) % count]).normalized() if closed or i > 0 else Vector2.ZERO
		var after := (outline[(i + 1) % count] - outline[i]).normalized() if closed or i < count - 1 else Vector2.ZERO
		if before == Vector2.ZERO:
			before = after
		if after == Vector2.ZERO:
			after = before
		var half := (before + after).normalized()
		var out := Vector2(half.y, -half.x)
		shifted.append(outline[i] + out * thick / maxf(out.dot(Vector2(before.y, -before.x)), 0.4))
	var a := z - depth * 0.5
	var b := z + depth * 0.5
	for i in count if closed else count - 1:
		var k := (i + 1) % count
		var p := [outline[i], outline[k], shifted[k], shifted[i]]
		var ends := (RIGHT if closed or k < count - 1 else 0) | (LEFT if closed or i > 0 else 0)
		block(look, PackedVector3Array([Vector3(p[0].x, p[0].y, a), Vector3(p[1].x, p[1].y, a), Vector3(p[1].x, p[1].y, b), Vector3(p[0].x, p[0].y, b),
				Vector3(p[3].x, p[3].y, a), Vector3(p[2].x, p[2].y, a), Vector3(p[2].x, p[2].y, b), Vector3(p[3].x, p[3].y, b)]), bevel, hidden | ends)


# --- Thin things ------------------------------------------------------------

## A flat four-sided sheet that is seen from where `up` points. Its first side is the way in which energy flows.
func sheet(look: int, corners: PackedVector3Array, up: Vector3) -> void:
	var c := place * corners
	up = (place.basis * up).normalized()
	var h := _small if fine else _bulk
	var first := h.points.size()
	var along := (c[1] - c[0]).normalized()
	var across := up.cross(along)
	var middle := (c[0] + c[1] + c[2] + c[3]) * 0.25
	var color := Color(_rng.randf(), look / 255.0, 0.0, 0.0)
	for i in 4:
		h.points.append(c[i])
		h.normals.append(up)
		h.tangents.append_array([along.x, along.y, along.z, -1.0])
		h.uvs.append(Vector2((c[i] - middle).dot(along), (c[i] - middle).dot(across)))
		h.colors.append(color)
		for k in 4:
			var way := (c[(k + 1) & 3] - c[k]).normalized()
			h.edges.append(absf((c[i] - c[k]).dot(way.cross(up))) if way != Vector3.ZERO else 1.0)
	for i in 2:
		var facing := (c[i + 1] - c[0]).cross(c[i + 2] - c[0]).dot(up)
		h.add([first, first + i + 2, first + i + 1] if facing > 0.0 else [first, first + i + 1, first + i + 2])


## A flat strip of energy on the ground from one place to another.
func stream(from: Vector3, to: Vector3, width: float) -> void:
	var side := (to - from).cross(Vector3.UP).normalized() * width * 0.5
	sheet(ENERGY, PackedVector3Array([from - side, to - side, to + side, from + side]), Vector3.UP)


## A round bar along some points.
func pipe(look: int, points: PackedVector3Array, radii: PackedFloat32Array, sides := 6) -> void:
	var c := place * points
	var h := _small if fine else _bulk
	var first := h.points.size()
	var color := Color(_rng.randf_range(0.02, 1.0), look / 255.0, 0.0, 0.0)
	var side := Vector3.ZERO
	var far := 0.0
	for i in c.size():
		var up := (c[mini(i + 1, c.size() - 1)] - c[maxi(i - 1, 0)]).normalized()
		if side == Vector3.ZERO:
			side = up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.BACK)
		side = (side - up * side.dot(up)).normalized()
		var front := side.cross(up)
		if i > 0:
			far += c[i].distance_to(c[i - 1])
		for k in sides + 1:
			var angle := TAU * k / sides
			var out := side * cos(angle) + front * sin(angle)
			h.points.append(c[i] + out * radii[i])
			h.normals.append(out)
			h.tangents.append_array([up.x, up.y, up.z, -1.0])
			h.uvs.append(Vector2(far, angle * radii[0]))
			h.colors.append(color)
			h.edges.append_array([1.0, 1.0, 1.0, 1.0])
	for i in c.size() - 1:
		for k in sides:
			var at := first + i * (sides + 1) + k
			h.add([at, at + sides + 1, at + sides + 2, at, at + sides + 2, at + 1])


## A pointed crystal with flat sides around `at`.
func gem(look: int, at: Vector3, radius: float, height: float, turn := Basis.IDENTITY, sides := 6) -> void:
	var h := _small if fine else _bulk
	var all := place * Transform3D(turn, at)
	var levels := [Vector2(0.0, -0.5), Vector2(0.86, -0.22), Vector2(1.0, 0.14), Vector2(0.0, 0.5)]
	for level in 3:
		for i in sides:
			var corners := PackedVector3Array()
			for corner: Array in [[level, i], [level, i + 1], [level + 1, i + 1], [level + 1, i]]:
				var spec: Vector2 = levels[corner[0]]
				var angle: float = TAU * (int(corner[1]) % sides) / sides
				corners.append(all * Vector3(cos(angle) * spec.x * radius, spec.y * height, sin(angle) * spec.x * radius))
			var up := (corners[2] - corners[0]).cross(corners[3] - corners[1]).normalized()
			if up.dot(corners[0] + corners[1] - 2.0 * all.origin + corners[2] + corners[3] - 2.0 * all.origin) < 0.0:
				up = -up
			var first := h.points.size()
			var color := Color(_rng.randf(), look / 255.0, 0.0, 0.0)
			for p in corners:
				h.points.append(p)
				h.normals.append(up)
				h.tangents.append_array([1.0, 0.0, 0.0, 1.0])
				h.uvs.append(Vector2(p.x + p.z, p.y))
				h.colors.append(color)
				h.edges.append_array([1.0, 1.0, 1.0, 1.0])
			var facing := (corners[2] - corners[0]).cross(corners[3] - corners[1]).dot(up) > 0.0
			h.add([first, first + 2, first + 1, first, first + 3, first + 2] if facing else [first, first + 1, first + 2, first, first + 2, first + 3])


## A pointed leaf that is seen from both sides.
func leaf(at: Vector3, way: Vector3, side: Vector3, size: float) -> void:
	var h := _small if fine else _bulk
	var first := h.points.size()
	var c := place * PackedVector3Array([at, at + way * size * 0.45 + side * size * 0.32, at + way * size, at + way * size * 0.45 - side * size * 0.32])
	var up := (c[1] - c[0]).cross(c[3] - c[0]).normalized()
	if up.y < 0.0:
		up = -up
	up = (up + Vector3.UP * 0.6).normalized()
	var color := Color(_rng.randf(), LEAF / 255.0, 0.0, 0.0)
	for i in 4:
		h.points.append(c[i])
		h.normals.append(up)
		h.tangents.append_array([1.0, 0.0, 0.0, 1.0])
		h.uvs.append(Vector2(0.0, [0.0, 0.5, 1.0, 0.5][i]))
		h.colors.append(color)
		h.edges.append_array([1.0, 1.0, 1.0, 1.0])
	h.indices.append_array([first, first + 1, first + 2, first, first + 2, first + 3, first, first + 2, first + 1, first, first + 3, first + 2])


# --- Solids -----------------------------------------------------------------

func solid(centre: Vector3, size: Vector3, turn := 0.0) -> void:
	var at := place * Transform3D(Basis(Vector3.UP, turn), centre)
	solids.append({ "centre": at.origin, "size": size, "basis": at.basis })


func solid_wedge(corners: PackedVector3Array) -> void:
	solids.append({ "corners": place * corners })


## It leans at most so far that it is nowhere wider than its foot: under an overhang one could be caught.
func solid_taper(at: Vector3, foot: Vector2, top: Vector2, height: float, lean := Vector3.ZERO) -> void:
	var room := ((foot - top) * 0.5).max(Vector2.ZERO)
	lean = Vector3(clampf(lean.x, -room.x, room.x), 0.0, clampf(lean.z, -room.y, room.y))
	var corners := PackedVector3Array()
	for level: Array in [[foot * 0.5, at], [top * 0.5, at + Vector3.UP * height + lean]]:
		for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			corners.append(level[1] + Vector3(c.x * level[0].x, 0, c.y * level[0].y))
	solid_wedge(corners)


## A flat round solid with straight sides.
func solid_disc(centre: Vector3, radius: float, low: float, high: float, sides := 12) -> void:
	var corners := PackedVector3Array()
	for y: float in [low, high]:
		for i in sides:
			var angle := TAU * (i + 0.5) / sides
			var wide := radius + (minf((high - low) * 0.18, 0.2) if y == low else 0.0) # not quite upright: a capsule can stick to an exactly upright face
			corners.append(centre + Vector3(cos(angle) * wide, y, sin(angle) * wide))
	solid_wedge(corners)


## The solids as shapes under a body.
func add_solids(body: CollisionObject3D) -> void:
	for entry in solids:
		var node := CollisionShape3D.new()
		if entry.has("corners"):
			var shape := ConvexPolygonShape3D.new()
			shape.points = entry["corners"]
			node.shape = shape
		else:
			var shape := BoxShape3D.new()
			shape.size = entry["size"]
			node.shape = shape
			node.transform = Transform3D(entry["basis"], entry["centre"])
		body.add_child(node)


# --- Result -----------------------------------------------------------------

## Everything in one mesh, with simpler versions for the distance.
func mesh() -> ArrayMesh:
	return _finish(_bulk)


## The small detail, or null if there is none.
func detail() -> ArrayMesh:
	return _finish(_small) if not _small.indices.is_empty() else null


## Puts both meshes under a node.
func add_models(parent: Node3D) -> MeshInstance3D:
	var model := MeshInstance3D.new()
	model.name = "Masonry"
	model.mesh = mesh()
	parent.add_child(model)
	var small := detail()
	if small:
		var near := MeshInstance3D.new()
		near.name = "Detail"
		near.mesh = small
		near.visibility_range_end = DETAIL_END
		near.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(near)
	return model


func triangles() -> Vector2i:
	return Vector2i(_bulk.indices.size() / 3, _small.indices.size() / 3)


func _finish(h: Heap) -> ArrayMesh:
	var simpler := {}
	if not h.flat.is_empty() and h.flat.size() < h.indices.size():
		simpler[LOD_FLAT] = h.flat
		if not h.rough.is_empty() and h.rough.size() < h.flat.size():
			simpler[LOD_ROUGH] = h.rough
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, h.arrays(), [], simpler,
			Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	result.surface_set_material(0, Looks.of(where))
	return result


## The triangles of a block without its hidden sides, for points in the order in which block() makes them.
static func _pattern(hidden: int) -> PackedInt32Array:
	if _patterns.has(hidden):
		return _patterns[hidden]
	var cube := [Vector3(-1, -1, -1), Vector3(1, -1, -1), Vector3(1, -1, 1), Vector3(-1, -1, 1), Vector3(-1, 1, -1), Vector3(1, 1, -1), Vector3(1, 1, 1), Vector3(-1, 1, 1)]
	var points := []
	var ids := {} # [face, corner] -> number of the point
	var ups := [Vector3.DOWN, Vector3.UP, Vector3.FORWARD, Vector3.RIGHT, Vector3.BACK, Vector3.LEFT]
	for f in 6:
		for i in 4:
			var corner: int = FACES[f][i]
			ids[Vector2i(f, corner)] = points.size()
			points.append(ups[f] + (cube[corner] - ups[f]) * 0.8)
	var list := PackedInt32Array()
	var add := func(ring: Array, up: Vector3) -> void:
		for i in range(1, ring.size() - 1):
			var facing: float = (points[ring[i]] - points[ring[0]]).cross(points[ring[i + 1]] - points[ring[0]]).dot(up)
			list.append_array([ring[0], ring[i + 1], ring[i]] if facing > 0.0 else [ring[0], ring[i], ring[i + 1]])
	for f in 6:
		if hidden >> f & 1:
			continue
		add.call([f * 4, f * 4 + 1, f * 4 + 2, f * 4 + 3], ups[f])
		if hidden & FLAT_PATTERN:
			continue
		for k in 4:
			var other: int = BESIDE[f][k]
			if other < f or hidden >> other & 1:
				continue
			var a: int = FACES[f][k]
			var b: int = FACES[f][(k + 1) % 4]
			add.call([ids[Vector2i(f, a)], ids[Vector2i(f, b)], ids[Vector2i(other, b)], ids[Vector2i(other, a)]], ups[f] + ups[other])
	for corner in 8 if hidden & FLAT_PATTERN == 0 else 0:
		var ring := []
		var up := Vector3.ZERO
		for f in 6:
			if ids.has(Vector2i(f, corner)):
				if hidden >> f & 1:
					ring.clear()
					break
				ring.append(ids[Vector2i(f, corner)])
				up += ups[f]
		if ring.size() == 3:
			add.call(ring, up)
	_patterns[hidden] = list
	return list


class Heap:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var tangents := PackedFloat32Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	var edges := PackedFloat32Array()
	var indices := PackedInt32Array()
	var flat := PackedInt32Array() ## without chamfers
	var rough := PackedInt32Array() ## and without thin things
	var lights := PackedFloat32Array() ## red, green, blue at each point: only in dungeons, see scripts/dungeons/mason.gd

	func grow(by: int) -> void:
		var count := points.size() + by
		points.resize(count)
		normals.resize(count)
		tangents.resize(count * 4)
		uvs.resize(count)
		colors.resize(count)
		edges.resize(count * 4)

	func use(list: PackedInt32Array, pattern: PackedInt32Array, first: int) -> void:
		var at := list.size()
		list.resize(at + pattern.size())
		for i in pattern.size():
			list[at + i] = pattern[i] + first

	## Triangles that are the same in every version.
	func add(three: Array) -> void:
		indices.append_array(three)
		flat.append_array(three)
		rough.append_array(three)

	func arrays() -> Array:
		var result := []
		result.resize(Mesh.ARRAY_MAX)
		result[Mesh.ARRAY_VERTEX] = points
		result[Mesh.ARRAY_NORMAL] = normals
		result[Mesh.ARRAY_TANGENT] = tangents
		result[Mesh.ARRAY_TEX_UV] = uvs
		result[Mesh.ARRAY_COLOR] = colors
		result[Mesh.ARRAY_CUSTOM0] = edges
		result[Mesh.ARRAY_INDEX] = indices
		return result
