extends RefCounted
## Makes the meshes of the machines: bevelled blocks, plates, turned parts, pipes, crystals and leaves.
## Everything solid goes into one surface with one material, everything of glass into a second one, so
## a machine costs one or two draw calls. The shaders are machine_body and machine_glass.
##
## Vertex colour: r = look (number in LOOKS), g = tone of the piece or the value that the look needs,
## b = how dark, a = 1 on bevels. UV: metres, plus 64 for each moving group (see look.gd).

## The numbers are the same as in shaders/machines/machine_body.gdshader.
const LOOKS := {
	"stone": 0, "stone_dark": 1, "cream": 2, "mauve": 3, "teal": 4, "iron": 5, "bronze": 6, "copper": 7,
	"wood": 8, "wood_dark": 9, "porcelain": 10, "soil": 11, "green": 12, "deep_green": 13, "pink": 14,
	"steel": 15, "rubber": 16, "rubble": 17, "orange": 18, "cloth": 19, "slate": 20,
	"crystal": 32, "glyph": 33, "bar": 34, "amber": 35, "water": 36, "murk": 37, "stream": 38, "leaf_panel": 39,
	"screen": 40, "hole": 41, "violet": 42, "cell": 43, "berry": 44,
}

const NEAR := 1
const DISTANT := 2
const SMALL := 0.075 ## pieces below this size are left out in the distance

var place := Transform3D.IDENTITY ## moves everything that is added after it
var group := 0 ## which moving piece the next shapes belong to, 0 = none
var dark := 0.0
var detail := NEAR | DISTANT ## which versions of the mesh the next faces belong to, see finished()

var _b: RefCounted # part_builder.gd
var _body: Surface
var _glass: Surface
var _to: Surface
var _name: String


func _init(builder: RefCounted, shape: String) -> void:
	_b = builder
	_name = shape
	_body = _surface("machine_" + shape)
	_to = _body


## part_builder.gd turns whatever stands in its list into surfaces of the finished mesh.
func _surface(material: String) -> Surface:
	var surface := Surface.new()
	_b._surfaces[material] = surface
	return surface


class Surface:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var tangents := PackedFloat32Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var distant := PackedInt32Array()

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


## Runs one of two ways to make a piece: bevelled for near, plain for the distance.
func _versions(near: Callable, far: Callable, size: float) -> void:
	var before := detail
	if before & NEAR:
		detail = NEAR
		near.call()
	if before & DISTANT and size >= SMALL:
		detail = DISTANT
		far.call()
	detail = before


## The mesh with a plain version for the distance and a light one for shadows. Automatic simplification
## cannot do this, because the machines consist of many small closed pieces.
func finished(materials: Callable) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for surface: Surface in [_body, _glass]:
		if surface == null:
			continue
		var name := "machine_glass" if surface == _glass else "machine_" + _name
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surface.arrays(), [], { 0.03: surface.distant } if not surface.distant.is_empty() else {})
		mesh.surface_set_material(mesh.get_surface_count() - 1, materials.call(name))
	return mesh


func random(low: float, high: float) -> float:
	return _b.random(low, high)


## What is added inside `make` becomes glass.
func glass(make: Callable) -> void:
	if _glass == null:
		_glass = _surface("machine_glass")
	_to = _glass
	make.call()
	_to = _body


## Runs `make` with everything moved to `where`, inside the present place.
func at(where: Transform3D, make: Callable) -> void:
	var before := place
	place = place * where
	make.call()
	place = before


static func turn_y(angle: float, origin := Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, angle), origin)


## A place whose +z looks along `out` and whose +y is as far up as possible.
static func facing(origin: Vector3, out: Vector3) -> Transform3D:
	return Transform3D(Basis.looking_at(-out, Vector3.UP if absf(out.normalized().y) < 0.99 else Vector3.FORWARD), origin)


# --- Faces ------------------------------------------------------------------

## One flat polygon (or a smooth one with `normals`), turned away from the point `inside`.
func face(look: String, points: PackedVector3Array, inside: Vector3, tone: float, edge := 0.0, normals := PackedVector3Array(), uvs := PackedVector2Array()) -> void:
	var a := points[0]
	var normal := (points[2] - a).cross(points[1] - a)
	if normal.length_squared() < 1e-12 and points.size() > 3:
		normal = (points[3] - a).cross(points[2] - a)
	if normal.length_squared() < 1e-14:
		return
	normal = normal.normalized()
	var flip := normal.dot(a - inside) < 0.0
	if flip:
		normal = -normal
	var along := points[1] - a
	if points.size() < 9:
		for i in range(1, points.size()):
			var side := points[(i + 1) % points.size()] - points[i]
			if side.length_squared() > along.length_squared():
				along = side
	along = along.normalized()
	var across := normal.cross(along)
	var tangent := place.basis * along
	tangent = tangent.normalized()
	var first := _to.points.size()
	var color := Color(LOOKS[look] / 255.0, tone, dark, edge)
	var shift := Vector2(group * 64.0 + tone * 5.0, tone * 11.0)
	for i in points.size():
		var p := points[i]
		_to.points.append(place * p)
		_to.normals.append((place.basis * (normals[i] if normals.size() > 0 else normal)).normalized())
		_to.tangents.append(tangent.x)
		_to.tangents.append(tangent.y)
		_to.tangents.append(tangent.z)
		_to.tangents.append(-1.0)
		_to.uvs.append(uvs[i] + Vector2(group * 64.0, 0) if uvs.size() > 0 else Vector2((p - a).dot(along), (p - a).dot(across)) + shift)
		_to.colors.append(color)
	if place.basis.determinant() < 0.0:
		flip = not flip
	for i in range(1, points.size() - 1):
		var b := first + (i + 1 if flip else i)
		var c := first + (i if flip else i + 1)
		if detail & NEAR:
			_to.indices.append_array([first, b, c])
		if detail & DISTANT:
			_to.distant.append_array([first, b, c])


## Joins rings of the same number of points. Rings that are close together count as bevels.
func loft(look: String, rings: Array[PackedVector3Array], caps := 3, smooth := false, tone := -1.0, edge_below := 0.045) -> void:
	if tone < 0.0:
		tone = _b.random(0.0, 1.0)
	var middles := PackedVector3Array()
	for ring in rings:
		var sum := Vector3.ZERO
		for p in ring:
			sum += p
		middles.append(sum / ring.size())
	var count := rings[0].size()
	for level in rings.size() - 1:
		var low := rings[level]
		var high := rings[level + 1]
		var inside := (middles[level] + middles[level + 1]) * 0.5
		var edge := 1.0 if low[0].distance_to(high[0]) < edge_below else 0.0
		for i in count:
			var k := (i + 1) % count
			if smooth:
				var n := PackedVector3Array([low[i] - middles[level], low[k] - middles[level], high[k] - middles[level + 1], high[i] - middles[level + 1]])
				face(look, PackedVector3Array([low[i], low[k], high[k], high[i]]), inside, tone, edge, n)
			else:
				face(look, PackedVector3Array([low[i], low[k], high[k], high[i]]), inside, tone, edge)
	if caps & 1:
		face(look, rings[0], middles[0] + (middles[1] - middles[0]).normalized() * 0.01 if middles[0].distance_to(middles[1]) > 0.0001 else middles[0], tone)
	if caps & 2:
		var end := rings.size() - 1
		face(look, rings[end], middles[end] + (middles[end - 1] - middles[end]).normalized() * 0.01, tone)


# --- Blocks and plates ------------------------------------------------------

static func rect(width: float, depth: float, cut := 0.0) -> PackedVector2Array:
	var x := width * 0.5
	var y := depth * 0.5
	if cut <= 0.0:
		return PackedVector2Array([Vector2(-x, -y), Vector2(x, -y), Vector2(x, y), Vector2(-x, y)])
	return PackedVector2Array([Vector2(-x + cut, -y), Vector2(x - cut, -y), Vector2(x, -y + cut), Vector2(x, y - cut),
			Vector2(x - cut, y), Vector2(-x + cut, y), Vector2(-x, y - cut), Vector2(-x, -y + cut)])


static func ngon(sides: int, radius: float, turn := 0.5) -> PackedVector2Array:
	var result := PackedVector2Array()
	for i in sides:
		result.append(Vector2.from_angle(TAU * (i + turn) / sides) * radius)
	return result


static func _inset(outline: PackedVector2Array, by: float) -> PackedVector2Array:
	var result := PackedVector2Array()
	var count := outline.size()
	var turning := signf((outline[1] - outline[0]).cross(outline[2] - outline[1]))
	for i in count:
		var before := (outline[i] - outline[i - 1]).normalized().orthogonal() * -turning
		var after := (outline[(i + 1) % count] - outline[i]).normalized().orthogonal() * -turning
		var way := before + after
		result.append(outline[i] + way * by / maxf(1.0 + before.dot(after), 0.35))
	return result


## A plate with this outline (x, z) between two heights, with bevelled edges. `top` scales its upper end.
func plate(look: String, outline: PackedVector2Array, low: float, high: float, bevel := 0.015, top := Vector2.ONE, shift := Vector2.ZERO, plain := PackedVector2Array()) -> void:
	if bevel > 0.0 and detail & NEAR:
		var size := high - low
		for p in outline:
			size = maxf(size, p.length() * 2.0)
		_versions(_plate.bind(look, outline, low, high, bevel, top, shift), _plate.bind(look, plain if not plain.is_empty() else outline, low, high, 0.0, top, shift), size)
	else:
		_plate(look, outline, low, high, bevel, top, shift)


func _plate(look: String, outline: PackedVector2Array, low: float, high: float, bevel: float, top: Vector2, shift: Vector2) -> void:
	bevel = minf(bevel, (high - low) * 0.4)
	var small := _inset(outline, bevel)
	var rings: Array[PackedVector3Array] = []
	var levels: Array = [[small, low], [outline, low + bevel], [outline, high - bevel], [small, high]] if bevel > 0.0 else [[outline, low], [outline, high]]
	for level: Array in levels:
		var t: float = (level[1] - low) / (high - low)
		var ring := PackedVector3Array()
		for p: Vector2 in level[0]:
			var q := p * Vector2.ONE.lerp(top, t) + shift * t
			ring.append(Vector3(q.x, level[1], q.y))
		rings.append(ring)
	loft(look, rings)


## The same, but the outline stands upright (x, y) and the plate is as thick as `from` to `to` along z.
func panel(look: String, outline: PackedVector2Array, from: float, to: float, bevel := 0.012, top := Vector2.ONE) -> void:
	at(Transform3D(Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN), Vector3.ZERO), func() -> void:
		var flipped := PackedVector2Array()
		for p in outline:
			flipped.append(Vector2(p.x, -p.y))
		plate(look, flipped, from, to, bevel, top))


## A block with bevels all round. `top` makes it narrower above, `shift` lets it lean.
func block(look: String, centre: Vector3, size: Vector3, bevel := 0.02, turn := Basis.IDENTITY, top := Vector2.ONE, shift := Vector2.ZERO) -> void:
	bevel = minf(bevel, minf(size.x, minf(size.y, size.z)) * 0.3)
	at(Transform3D(turn, centre), func() -> void:
		plate(look, rect(size.x, size.z, bevel), -size.y * 0.5, size.y * 0.5, bevel, top, shift, rect(size.x, size.z)))


## A block whose lower and upper ends are at these points, for legs, braces and arms.
func strut(look: String, from: Vector3, to: Vector3, size: Vector2, end := Vector2.ZERO, bevel := 0.014, front := Vector3.BACK) -> void:
	var up := (to - from).normalized()
	var side := up.cross(front).normalized()
	var top := end / size if end != Vector2.ZERO else Vector2.ONE
	block(look, (from + to) * 0.5, Vector3(size.x, from.distance_to(to), size.y), bevel, Basis(side, up, side.cross(up)), top)


## A flat shape just in front of a surface, for signs and lights. It looks along +z.
func mark(look: String, outline: PackedVector2Array, z := 0.0, tone := 0.5) -> void:
	var points := PackedVector3Array()
	for p in outline:
		points.append(Vector3(p.x, p.y, z))
	face(look, points, Vector3(0, 0, z - 1.0), tone)


## A ring between two outlines with the same number of points, open in the middle. It lies flat.
func rim(look: String, outer: PackedVector2Array, inner: PackedVector2Array, low: float, high: float, bevel := 0.014) -> void:
	_versions(_rim.bind(look, outer, inner, low, high, bevel), _rim.bind(look, outer, inner, low, high, 0.0), 1.0)


func _rim(look: String, outer: PackedVector2Array, inner: PackedVector2Array, low: float, high: float, bevel: float) -> void:
	var tone: float = _b.random(0.0, 1.0)
	var small := _inset(outer, bevel)
	var levels := [[inner, low], [outer, low], [outer, high], [inner, high], [inner, low]] if bevel <= 0.0 else [[inner, low], [small, low], [outer, low + bevel], [outer, high - bevel], [small, high], [inner, high], [inner, low]]
	for s in levels.size() - 1:
		for i in outer.size():
			var k := (i + 1) % outer.size()
			var points := PackedVector3Array()
			for spec: Array in [[s, i], [s, k], [s + 1, k], [s + 1, i]]:
				var q: Vector2 = levels[spec[0]][0][spec[1]]
				points.append(Vector3(q.x, levels[spec[0]][1], q.y))
			var centre := (outer[i] + outer[k] + inner[i] + inner[k]) * 0.25
			face(look, points, Vector3(centre.x, (low + high) * 0.5, centre.y), tone, 1.0 if bevel > 0.0 and (s == 1 or s == 3) else 0.0)


## The same ring standing upright, as deep as `from` to `to` along z.
func frame(look: String, outer: PackedVector2Array, inner: PackedVector2Array, from: float, to: float, bevel := 0.014) -> void:
	at(Transform3D(Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN), Vector3.ZERO), func() -> void:
		var outlines: Array[PackedVector2Array] = [PackedVector2Array(), PackedVector2Array()]
		for i in outer.size():
			outlines[0].append(outer[i] * Vector2(1, -1))
			outlines[1].append(inner[i] * Vector2(1, -1))
		rim(look, outlines[0], outlines[1], from, to, bevel))


## An open box or hopper: walls that may widen upwards, and a bottom.
func bowl(look: String, lining: String, below: PackedVector2Array, above: PackedVector2Array, low: float, high: float, wall := 0.05) -> void:
	var tone: float = _b.random(0.0, 1.0)
	var inner_below := _inset(below, wall)
	var inner_above := _inset(above, wall)
	var levels := [[below, low], [above, high - 0.012], [_inset(above, 0.012), high], [inner_above, high], [inner_below, low + wall]]
	for s in levels.size() - 1:
		for i in below.size():
			var k := (i + 1) % below.size()
			var points := PackedVector3Array()
			for spec: Array in [[s, i], [s, k], [s + 1, k], [s + 1, i]]:
				var q: Vector2 = levels[spec[0]][0][spec[1]]
				points.append(Vector3(q.x, levels[spec[0]][1], q.y))
			var middle := (points[0] + points[1] + points[2] + points[3]) * 0.25
			var inside := Vector3(0, middle.y, 0) if s < 2 else (middle + Vector3.DOWN if s == 2 else middle * Vector3(2, 1, 2) + Vector3.DOWN * 0.1)
			face(look if s < 3 else lining, points, inside, tone, 1.0 if s == 1 else 0.0)
	var ends: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
	for i in below.size():
		ends[0].append(Vector3(below[i].x, low, below[i].y))
		ends[1].append(Vector3(inner_below[i].x, low + wall, inner_below[i].y))
	face(look, ends[0], Vector3(0, low + 1.0, 0), tone)
	face(lining, ends[1], Vector3(0, low - 1.0, 0), tone)


# --- Turned parts, pipes ----------------------------------------------------

## Turned around the y axis. Profile: x = radius, y = height, from below to above.
func lathe(look: String, profile: PackedVector2Array, sides := 8, smooth := false, turn := 0.5, caps := 3) -> void:
	var plain := PackedVector2Array([profile[0]])
	var size := absf(profile[-1].y - profile[0].y)
	for i in range(1, profile.size()):
		size = maxf(size, maxf(profile[i].x, profile[i - 1].x) * 2.0)
		if i == profile.size() - 1 or profile[i].distance_to(plain[-1]) > 0.05:
			plain.append(profile[i])
	_versions(_lathe.bind(look, profile, sides, smooth, turn, caps), _lathe.bind(look, plain, mini(sides, 8), smooth, turn, caps), size)


func _lathe(look: String, profile: PackedVector2Array, sides: int, smooth: bool, turn: float, caps: int) -> void:
	var rings: Array[PackedVector3Array] = []
	for step in profile:
		var ring := PackedVector3Array()
		for p in ngon(sides, maxf(step.x, 0.0005), turn):
			ring.append(Vector3(p.x, step.y, p.y))
		rings.append(ring)
	loft(look, rings, caps, smooth)


## A ring with a square section: a bronze band, a rim.
func band(look: String, inner: float, outer: float, low: float, high: float, sides := 8, turn := 0.5, bevel := 0.012) -> void:
	_versions(_band.bind(look, inner, outer, low, high, sides, turn, bevel), _band.bind(look, inner, outer, low, high, sides if sides <= 8 else maxi(sides / 2, 8), turn, 0.0), outer * 2.0)


func _band(look: String, inner: float, outer: float, low: float, high: float, sides: int, turn: float, bevel: float) -> void:
	var tone: float = _b.random(0.0, 1.0)
	var profile := [Vector2(inner, low), Vector2(outer, low), Vector2(outer, high), Vector2(inner, high), Vector2(inner, low)] if bevel <= 0.0 else [Vector2(inner, low), Vector2(outer - bevel, low), Vector2(outer, low + bevel), Vector2(outer, high - bevel), Vector2(outer - bevel, high), Vector2(inner, high), Vector2(inner, low)]
	for s in profile.size() - 1:
		for i in sides:
			var a := Vector2.from_angle(TAU * (i + turn) / sides)
			var c := Vector2.from_angle(TAU * (i + 1 + turn) / sides)
			var p: Vector2 = profile[s]
			var q: Vector2 = profile[s + 1]
			var centre := (a + c) * 0.25 * (inner + outer)
			face(look, PackedVector3Array([Vector3(a.x * p.x, p.y, a.y * p.x), Vector3(c.x * p.x, p.y, c.y * p.x), Vector3(c.x * q.x, q.y, c.y * q.x), Vector3(a.x * q.x, q.y, a.y * q.x)]),
					Vector3(centre.x, (low + high) * 0.5, centre.y), tone, 1.0 if bevel > 0.0 and (s == 1 or s == 3) else 0.0)


## A round pipe through these points. Ribs make it look like a hose. For streams UV.x runs along it.
func pipe(look: String, way: PackedVector3Array, radius: float, sides := 6, ribs := 0.0, caps := 3) -> void:
	var rough := PackedVector3Array()
	for i in way.size():
		if i % 3 == 0 or i == way.size() - 1 or way.size() < 9:
			rough.append(way[i])
	_versions(_pipe.bind(look, way, radius, sides, ribs, caps), _pipe.bind(look, rough, radius, 4, 0.0, 0), 1.0)


func _pipe(look: String, way: PackedVector3Array, radius: float, sides: int, ribs: float, caps: int) -> void:
	var rings: Array[PackedVector3Array] = []
	var side := Vector3.ZERO
	for i in way.size():
		var along := (way[mini(i + 1, way.size() - 1)] - way[maxi(i - 1, 0)]).normalized()
		side = along.cross(Vector3.UP if absf(along.y) < 0.9 else Vector3.RIGHT).normalized() if side == Vector3.ZERO else (side - along * side.dot(along)).normalized()
		var front := side.cross(along)
		var ring := PackedVector3Array()
		var r := radius * (1.0 + (ribs if i % 2 == 1 else 0.0))
		for k in sides:
			ring.append(way[i] + (side * cos(TAU * k / sides) + front * sin(TAU * k / sides)) * r)
		rings.append(ring)
	if LOOKS[look] != LOOKS["stream"]:
		loft(look, rings, caps, true, -1.0, 0.0)
		return
	var length := 0.0
	for i in way.size() - 1:
		var next := length + way[i].distance_to(way[i + 1])
		for k in sides:
			var m := (k + 1) % sides
			face(look, PackedVector3Array([rings[i][k], rings[i][m], rings[i + 1][m], rings[i + 1][k]]), (way[i] + way[i + 1]) * 0.5, 0.5, 0.0,
					PackedVector3Array([rings[i][k] - way[i], rings[i][m] - way[i], rings[i + 1][m] - way[i + 1], rings[i + 1][k] - way[i + 1]]),
					PackedVector2Array([Vector2(length, float(k) / sides), Vector2(length, float(k + 1) / sides), Vector2(next, float(k + 1) / sides), Vector2(next, float(k) / sides)]))
		length = next


## A smooth way through a few points.
static func bend(points: PackedVector3Array, steps := 5) -> PackedVector3Array:
	var result := PackedVector3Array()
	for i in points.size() - 1:
		var a := points[maxi(i - 1, 0)]
		var d := points[mini(i + 2, points.size() - 1)]
		for s in steps:
			result.append(points[i].cubic_interpolate(points[i + 1], a, d, float(s) / steps))
	result.append(points[-1])
	return result


# --- Crystals, plants, details ----------------------------------------------

## A cut crystal with flat facets and an uneven tip, standing around `centre`.
func gem(look: String, centre: Vector3, radius: float, height: float, sides := 6, turn := Basis.IDENTITY, blunt := 0.0) -> void:
	var versions := detail
	if radius < 0.03 and detail & NEAR:
		detail = NEAR
	var before := place
	place = place * Transform3D(turn, centre)
	var lean: float = _b.random(0.0, 1.0)
	var rings: Array[PackedVector3Array] = []
	for level: Vector2 in [Vector2(blunt, -0.5), Vector2(0.88, -0.26), Vector2(1.0, 0.10), Vector2(0.62, 0.30), Vector2(0.0, 0.5)]:
		var ring := PackedVector3Array()
		for i in sides:
			var angle: float = TAU * (i + lean) / sides
			var y := level.y
			if level.y > 0.0 and level.y < 0.4:
				y += 0.07 * sin(i * 2.3 + lean * 6.0)
			ring.append(Vector3(cos(angle) * level.x * radius, y * height, sin(angle) * level.x * radius))
		rings.append(ring)
	for level in 4:
		for i in sides:
			var k := (i + 1) % sides
			var points := PackedVector3Array([rings[level][i], rings[level][k], rings[level + 1][k], rings[level + 1][i]])
			if level == 3:
				points.remove_at(3)
			elif level == 0 and blunt == 0.0:
				points.remove_at(1)
			var uvs := PackedVector2Array()
			for p in points:
				uvs.append(Vector2(0.0 if p == points[0] or p == points[-1] and points.size() == 4 else 1.0, p.y / height + 0.5))
			face(look, points, Vector3(0, clampf(points[0].y, -height * 0.2, height * 0.2), 0), _b.random(0.0, 1.0), 0.0, PackedVector3Array(), uvs)
	if blunt > 0.0:
		face(look, rings[0], Vector3.ZERO, 0.3)
	place = before
	detail = versions


## A leaf that is folded along its middle, seen from both sides.
func leaf(look: String, foot: Vector3, way: Vector3, length: float, width: float, droop := 0.25) -> void:
	var out := Vector3(way.x, 0, way.z).normalized()
	var side := out.cross(Vector3.UP) * width * 0.5
	var middle := foot + way.normalized() * length * 0.55
	var tip := foot + way.normalized() * length + Vector3.DOWN * droop * length
	var tone: float = _b.random(0.0, 1.0)
	var lift := Vector3.UP * width * 0.16
	for way_out: float in [-1.0, 1.0]:
		var edge := middle + side * way_out + lift
		for up: float in [-1.0, 1.0]:
			detail = NEAR if up < 0.0 else NEAR | DISTANT
			face(look, PackedVector3Array([foot, edge, middle]), middle - Vector3.UP * up, tone, 0.35 * float(up > 0.0))
			face(look, PackedVector3Array([middle, edge, tip]), middle - Vector3.UP * up, tone, 0.35 * float(up > 0.0))
	detail = NEAR | DISTANT


func plant(look: String, foot: Vector3, size: float, leaves := 6, rise := 0.8) -> void:
	var start: float = _b.random(0.0, TAU)
	for i in leaves:
		var angle: float = start + TAU * i / leaves + _b.random(-0.25, 0.25)
		leaf(look, foot, Vector3(cos(angle), rise * _b.random(0.7, 1.3), sin(angle)), size * _b.random(0.8, 1.15), size * 0.42)


## A rough lump: stones in the hopper, clods in the bed.
func lump(look: String, centre: Vector3, radius: float, flat := 0.8) -> void:
	var rings: Array[PackedVector3Array] = []
	for level: Vector2 in [Vector2(0.55, -0.7), Vector2(1.0, -0.1), Vector2(0.75, 0.55), Vector2(0.28, 0.9)]:
		var ring := PackedVector3Array()
		for i in 5:
			var way: Vector2 = Vector2.from_angle(TAU * i / 5.0 + level.y + centre.x * 9.0) * level.x * radius * _b.random(0.8, 1.15)
			ring.append(centre + Vector3(way.x, level.y * radius * flat, way.y))
		rings.append(ring)
	loft(look, rings, 2, false, -1.0, 0.0)


## A bolt head on a surface that looks along `out`.
func bolt(look: String, where: Vector3, out: Vector3, radius := 0.022) -> void:
	at(facing(where, out), func() -> void:
		at(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO), func() -> void:
			lathe(look, PackedVector2Array([Vector2(radius, -0.002), Vector2(radius * 0.92, radius * 0.5), Vector2(radius * 0.5, radius * 0.8)]), 6, false, 0.5, 2)))


## An energy port: an eight-sided bronze housing with a glowing ring. Cables start here.
func port(where: Vector3, out: Vector3, size := 0.15, depth := 0.12, shell := "bronze") -> void:
	at(facing(where, out), func() -> void:
		panel(shell, ngon(8, size), -depth, -depth * 0.25, 0.016)
		panel("iron", ngon(8, size * 0.80), -depth * 0.3, 0.0, 0.014)
		panel(shell, ngon(8, size * 0.62), -0.03, 0.022, 0.012)
		mark("hole", ngon(8, size * 0.46), 0.0235)
		for i in 4:
			arc("glyph", size * 0.24, size * 0.38, TAU * (i + 0.12) / 4.0, TAU * (i + 0.88) / 4.0, 0.026, 3)
		for i in 4:
			bolt("copper", Vector3.RIGHT.rotated(Vector3.BACK, PI * 0.5 * i + PI * 0.25) * size * 0.88 + Vector3.BACK * -depth * 0.25, Vector3.BACK, size * 0.09))


## A piece of a flat ring that looks along +z.
func arc(look: String, inner: float, outer: float, from: float, to: float, z: float, steps := 3, tone := 0.5) -> void:
	_versions(_arc.bind(look, inner, outer, from, to, z, steps, tone), _arc.bind(look, inner, outer, from, to, z, 1, tone), outer * 1.4)


func _arc(look: String, inner: float, outer: float, from: float, to: float, z: float, steps: int, tone: float) -> void:
	for s in steps:
		var a := Vector2.from_angle(lerpf(from, to, float(s) / steps))
		var c := Vector2.from_angle(lerpf(from, to, float(s + 1) / steps))
		mark(look, PackedVector2Array([a * inner, a * outer, c * outer, c * inner]), z, tone)


## A dark window with bars of light in it, which show how full something is. It looks along +z.
func gauge(where: Transform3D, count: int, size: Vector2, frame := "bronze", look := "bar", slant := 0.0) -> void:
	at(where, func() -> void:
		panel(frame, rect(size.x, size.y, size.y * 0.22), -0.03, 0.018, 0.012)
		var edge := minf(0.045, size.y * 0.32)
		mark("hole", rect(size.x - edge, size.y - edge, size.y * 0.18), 0.0195)
		var step := (size.x - 0.09) / count
		for i in count:
			var x := (i - (count - 1) * 0.5) * step
			var h := size.y * 0.5 - edge
			var lean := slant * h
			mark(look, PackedVector2Array([Vector2(x - step * 0.32 - lean, -h), Vector2(x + step * 0.32 - lean, -h), Vector2(x + step * 0.32 + lean, h), Vector2(x - step * 0.32 + lean, h)]), 0.022, (i + 0.5) / count))


## The mark of the builders: a crystal between two leaves.
func emblem(where: Transform3D, size: float, look := "glyph") -> void:
	at(where, func() -> void:
		mark(look, PackedVector2Array([Vector2(0, -0.35), Vector2(0.17, 0.05), Vector2(0, 0.6), Vector2(-0.17, 0.05)].map(func(p: Vector2) -> Vector2: return p * size)), 0.0)
		for side: float in [-1.0, 1.0]:
			mark(look, PackedVector2Array([Vector2(0.06 * side, -0.5), Vector2(0.42 * side, -0.05), Vector2(0.46 * side, 0.3), Vector2(0.2 * side, -0.02)].map(func(p: Vector2) -> Vector2: return p * size)), 0.0))
