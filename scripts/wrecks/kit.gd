extends RefCounted
## Builds the shapes of one drifting wreck: carved stone, planks, gold, glass, crystal, rock, plants.
## Everything of one material becomes one surface, so a whole wreck costs few draw calls. This is only
## arithmetic and runs in a worker thread (see wreck.gd); materials and nodes are made afterwards.
##
## Stone, rock, ground and plants use the shaders of the islands. Boards, metal and leaves look a little
## different at each place of the world, which would flicker while a wreck moves, so look() has copies
## of those without that.

const MeshBuilder = preload("res://scripts/world/world_mesh.gd")
const Props = preload("res://scripts/world/world_props.gd")
const Island = preload("res://scripts/world/world_island.gd")
const PartMaterials = preload("res://scripts/building/part_materials.gd")
const PartBuilder = preload("res://scripts/building/part_builder.gd")

const PARTS := ["wood", "beam", "shingle", "gold", "metal", "glass"] ## with tangents, as part_builder.gd
const SMOOTH := ["rock", "terrain", "bark"] ## normals are computed at the end
const NO_SHADOW := ["glass", "leaf", "water", "fall", "gem", "gold", "metal"]
const CYAN := Color(0.35, 1.0, 0.95)

const FACES := [[0, 1, 2, 3], [4, 5, 6, 7], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]]
const EDGES := [[0, 1, 0, 2], [1, 2, 0, 3], [2, 3, 0, 4], [3, 0, 0, 5], [4, 5, 1, 2], [5, 6, 1, 3], [6, 7, 1, 4], [7, 4, 1, 5],
	[0, 4, 5, 2], [1, 5, 2, 3], [2, 6, 3, 4], [3, 7, 4, 5]]
const CORNERS := [[0, 2, 5], [0, 2, 3], [0, 3, 4], [0, 4, 5], [1, 2, 5], [1, 2, 3], [1, 3, 4], [1, 4, 5]]

static var _looks := {}

var rng := RandomNumberGenerator.new()
var noise := FastNoiseLite.new()
var solids: Array = [] ## [kind, transform, size]: box, drum (radius, height)
var faces := PackedVector3Array() ## triangles that are walked on
var spots := {} ## name -> Transform3D, for what is placed later
var plants: Array[Vector3] = [] ## where small plants stand
var pieces := {} ## name -> kit of a part that moves or is used
var rough := 0.02 ## how weathered stone is

var _builders := {}
var _surfaces := {}


func _init(number := 1) -> void:
	rng.seed = number
	noise.seed = number
	noise.frequency = 0.7
	noise.fractal_octaves = 2


## A part of its own, for example a lid.
func piece(name: String, at := Transform3D.IDENTITY) -> RefCounted:
	var part: RefCounted = get_script().new(int(rng.randi() % 100000))
	part.rough = 0.006
	pieces[name] = part
	spots[name] = at
	return part


func chance(share: float) -> bool:
	return rng.randf() < share


func any(from: float, to: float) -> float:
	return rng.randf_range(from, to)


# --- Materials (main thread) ------------------------------------------------

static func look(name: String) -> Material:
	match name:
		"carved":
			return Props.material("prop_stone", "carved")
		"rock":
			return Props.material("prop_stone")
		"terrain":
			return Props.material("terrain")
		"gem":
			return Props.material("prop_crystal")
		"bark":
			return Props.material("foliage_bark")
		"fall":
			return Props.material("prop_waterfall")
		"glass":
			return PartMaterials.get_material("glass")
		"water":
			return load("res://scripts/ruins/ruin_props.gd").water_material()
	if not _looks.has(name):
		var origin: ShaderMaterial = Props.material("foliage") if name == "leaf" else PartMaterials.get_material({ "beam": "wood_beam", "shingle": "shingle_wood" }.get(name, name))
		var result: ShaderMaterial = origin.duplicate()
		var shader := Shader.new()
		shader.code = origin.shader.code.replace("#include \"part", "#include \"res://shaders/part").replace("part_seed(MODEL_MATRIX, COLOR.r)", "part_seed(mat4(1.0), COLOR.r)").replace("fract(sin(dot(root.xz, vec2(12.9898, 78.233))) * 43758.5453)", "0.5")
		result.shader = shader
		if name == "leaf":
			result.set_shader_parameter("softness", 0.002)
		_looks[name] = result
	return _looks[name]


## A little of every material, so that the graphics card has met all of them before a wreck comes.
static func sample() -> Dictionary:
	var k: RefCounted = new(1)
	for name: String in PARTS + ["carved"]:
		k.block(name, Vector3.ZERO, Vector3.ONE * 0.02)
	k.rock(Vector3.ZERO, Vector3.ONE * 0.02, 1)
	k.islet(Vector3.ZERO, 0.02, 0.02, func(_x: float, _z: float) -> float: return 0.0, func(_a: float) -> float: return 0.02, 2, 1)
	k.gem(Vector3.ZERO, 0.02, 0.01)
	k.root([Vector3.ZERO, Vector3.UP * 0.01, Vector3.UP * 0.02], 0.01)
	k.glow(Vector3.ZERO, 0.01, CYAN)
	k.water(Vector3.ZERO, 0.02, 4)
	k.falls(Vector3.ZERO, Vector3.BACK, 0.01, 0.01)
	return k.surfaces()


# --- Result -----------------------------------------------------------------

## material -> arrays of a mesh
func surfaces() -> Dictionary:
	var result := {}
	for name: String in _builders:
		var b: MeshBuilder = _builders[name]
		if not b.indices.is_empty():
			result[name] = b.smooth_arrays(name == "bark") if name in SMOOTH else b.arrays()
	for name: String in _surfaces:
		if not _surfaces[name].indices.is_empty():
			result[name] = _surfaces[name].arrays()
	return result


func triangles() -> int:
	var sum := 0
	for name: String in _builders:
		sum += _builders[name].indices.size() / 3
	for name: String in _surfaces:
		sum += _surfaces[name].indices.size() / 3
	for name: String in pieces:
		sum += pieces[name].triangles()
	return sum


func builder(name: String) -> MeshBuilder:
	if not _builders.has(name):
		_builders[name] = MeshBuilder.new()
	return _builders[name]


func _part(name: String) -> PartBuilder.Surface:
	if not _surfaces.has(name):
		_surfaces[name] = PartBuilder.Surface.new()
	return _surfaces[name]


func _vert(name: String, p: Vector3, n: Vector3, t: Vector3, color: Color, uv: Vector2) -> int:
	if name in PARTS:
		var s := _part(name)
		s.points.append(p)
		s.normals.append(n)
		s.tangents.append_array([t.x, t.y, t.z, -1.0])
		s.uvs.append(uv)
		s.colors.append(color)
		return s.points.size() - 1
	var b := builder(name)
	b.add(p, n, color, uv)
	return b.verts.size() - 1


func _points(name: String) -> PackedVector3Array:
	return _part(name).points if name in PARTS else builder(name).verts


func _tri(name: String, a: int, b: int, c: int, pa: Vector3, pb: Vector3, pc: Vector3, out: Vector3) -> void:
	var facing := (pa - pc).cross(pa - pb).dot(out)
	if absf(facing) < 1e-10:
		return
	var list: PackedInt32Array = [a, b, c] if facing > 0.0 else [a, c, b]
	if name in PARTS:
		_part(name).indices.append_array(list)
	else:
		builder(name).indices.append_array(list)


func _quad(name: String, i: Array, p: Array, out: Vector3) -> void:
	_tri(name, i[0], i[1], i[2], p[0], p[1], p[2], out)
	_tri(name, i[0], i[2], i[3], p[0], p[2], p[3], out)


func _worn(p: Vector3) -> Vector3:
	if rough <= 0.0:
		return p
	return p + Vector3(noise.get_noise_3dv(p * 1.7), noise.get_noise_3dv(p * 1.7 + Vector3.ONE * 31.0), noise.get_noise_3dv(p * 1.7 - Vector3.ONE * 17.0)) * rough * 2.5


func _tone(name: String, dark := 0.0) -> Color:
	if name in PARTS:
		return Color(rng.randf(), 0.0, dark, 0.0)
	var shade := rng.randf_range(0.84, 1.10) * (1.0 - dark)
	return Color(shade, shade, shade * 1.01, 0.0)


# --- Solid shapes -----------------------------------------------------------

## Any block with 8 corners (4 around the bottom, then those above them) and softened edges.
func hexa(name: String, c: Array, bevel := 0.04, dark := 0.0) -> void:
	var middle := Vector3.ZERO
	for p: Vector3 in c:
		middle += p / 8.0
	var color := _tone(name, dark)
	var boards := name in ["wood", "beam", "shingle"]
	var grain := Vector3.RIGHT
	var longest := 0.0
	for edge: Array in EDGES:
		var way: Vector3 = c[edge[1]] - c[edge[0]]
		if way.length() > longest:
			longest = way.length()
			grain = way
	grain = grain.normalized()
	var start := rng.randf() * 3.0
	var index := {}
	var place := {}
	var normals: Array[Vector3] = []
	for f in 6:
		var face: Array = FACES[f]
		var normal: Vector3 = (c[face[2]] - c[face[0]]).cross(c[face[3]] - c[face[1]]).normalized()
		if normal.dot(c[face[0]] - middle) < 0.0:
			normal = -normal
		normals.append(normal)
		var along := grain - normal * grain.dot(normal)
		if along.length() < 0.3:
			along = c[face[1]] - c[face[0]]
			along -= normal * along.dot(normal)
		along = along.normalized()
		var across := normal.cross(along)
		var width := 0.001
		var least := INF
		for i: int in face:
			least = minf(least, c[i].dot(across))
		for i: int in face:
			width = maxf(width, c[i].dot(across) - least)
		var ids := []
		var at := []
		for k in 4:
			var p: Vector3 = c[face[k]]
			var one: Vector3 = c[face[(k + 1) % 4]] - p
			var other: Vector3 = c[face[(k + 3) % 4]] - p
			var q := p + one.normalized() * minf(bevel, one.length() * 0.4) + other.normalized() * minf(bevel, other.length() * 0.4)
			var uv := Vector2(q.dot(along) + start, (q.dot(across) - least) / width if boards else q.dot(across) + start)
			q = _worn(q) if name == "carved" else q
			var id := _vert(name, q, normal, along, color, uv)
			index[f * 8 + face[k]] = id
			place[f * 8 + face[k]] = q
			ids.append(id)
			at.append(q)
		_quad(name, ids, at, normal)
	for edge: Array in EDGES:
		var keys := [edge[2] * 8 + edge[0], edge[2] * 8 + edge[1], edge[3] * 8 + edge[1], edge[3] * 8 + edge[0]]
		_quad(name, keys.map(func(k: int) -> int: return index[k]), keys.map(func(k: int) -> Vector3: return place[k]), normals[edge[2]] + normals[edge[3]])
	for i in 8:
		var k: Array = CORNERS[i].map(func(f: int) -> int: return f * 8 + i)
		_tri(name, index[k[0]], index[k[1]], index[k[2]], place[k[0]], place[k[1]], place[k[2]], normals[CORNERS[i][0]] + normals[CORNERS[i][1]] + normals[CORNERS[i][2]])


func block(name: String, centre: Vector3, size: Vector3, turn := Basis.IDENTITY, bevel := 0.045, taper := 0.0, dark := 0.0) -> void:
	var c := []
	for y: float in [-0.5, 0.5]:
		var k := 1.0 - (taper if y > 0.0 else 0.0)
		for corner: Vector2 in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)]:
			c.append(centre + turn * (Vector3(corner.x * k, y, corner.y * k) * size))
	hexa(name, c, bevel, dark)


## A block that also stops whoever walks into it.
func wall(name: String, centre: Vector3, size: Vector3, turn := Basis.IDENTITY, bevel := 0.045, taper := 0.0) -> void:
	block(name, centre, size, turn, bevel, taper)
	solid_box(centre, size, turn)


## A shape turned around the y axis of `at`. `profile` has [radius, height] from the bottom middle outwards,
## up, and back to the top middle. Options: corners (a polygon instead of a circle), sides, from and to (an
## angle), closed (the profile is a ring), bevel, runes (numbers of the glowing segments), snap (above this
## height it is broken off), tint.
func lathe(name: String, at: Transform3D, profile: Array, o := {}) -> void:
	var closed: bool = o.get("closed", false)
	var from: float = o.get("from", 0.0)
	var to: float = o.get("to", TAU)
	var full := to - from > TAU - 0.001
	var bevel: float = o.get("bevel", 0.05)
	var runes: Array = o.get("runes", [])
	var snap: float = o.get("snap", INF)
	var columns := [] # angle, angle of the normal, how much further out
	var corners: int = o.get("corners", 0)
	if corners > 0:
		var wedge := TAU / corners
		var soft: float = o.get("soft", 0.05)
		var cuts: int = o.get("cuts", 1)
		for k in corners:
			for i in cuts + 1:
				var angle := wedge * (k + lerpf(soft, 1.0 - soft, float(i) / cuts))
				if angle >= from - 0.001 and angle <= to + 0.001:
					columns.append([angle, wedge * (k + 0.5), cos(wedge * 0.5) / cos(angle - wedge * (k + 0.5))])
	else:
		var sides: int = o.get("sides", 24)
		for i in sides if full else sides + 1:
			var angle := lerpf(from, to, float(i) / sides)
			columns.append([angle, angle, 1.0])
	var count := columns.size()
	var joins := count if full else count - 1
	var tone := _tone(name)
	if o.has("tint"):
		tone = o["tint"]
	var boards := name in ["wood", "beam", "shingle"]
	var segments := profile.size() if closed else profile.size() - 1
	var strips := [] # [first row, second row, runes?, normal]
	for i in segments:
		var p := Vector2(profile[i][0], profile[i][1])
		var q := Vector2(profile[(i + 1) % profile.size()][0], profile[(i + 1) % profile.size()][1])
		var way := (q - p).normalized()
		var length := p.distance_to(q)
		var cut := minf(bevel, length * 0.4)
		var a := p + way * (cut if closed or i > 0 else 0.0)
		var b := q - way * (cut if closed or i < segments - 1 else 0.0)
		strips.append([a, b, i in runes, Vector2(way.y, -way.x)])
	var rows := []
	var metres := 0.0
	for strip: Array in strips:
		var pair := []
		for end in 2:
			pair.append(_ring(name, at, strip[end], strip[3], columns, tone, metres if not boards else float(end), snap))
			metres += strip[0].distance_to(strip[1]) if end == 0 else 0.0
		if strip[2]: # the band has its own points, as the glow must not run into the edges
			var glow := []
			var color := Color(tone.r, tone.g, tone.b, 1.0)
			for end in 2:
				glow.append(_ring(name, at, strip[end], strip[3], columns, color, float(end), snap, strip[0].distance_to(strip[1])))
			_join(name, at, glow[0], glow[1], columns, joins, strip[3])
		else:
			_join(name, at, pair[0], pair[1], columns, joins, strip[3])
		rows.append(pair)
	for i in segments if closed else segments - 1:
		var next := (i + 1) % segments
		_join(name, at, rows[i][1], rows[next][0], columns, joins, strips[i][3] + strips[next][3])
	if closed and not full:
		for end in 2:
			var angle: float = columns[0 if end == 0 else count - 1][0]
			var out := Vector3(cos(angle), 0, sin(angle))
			var normal := at.basis * (Vector3(sin(angle), 0, -cos(angle)) * (1.0 if end == 0 else -1.0))
			var ids := []
			var place := []
			for k in profile.size():
				var p: Vector3 = at * (out * float(profile[k][0]) + Vector3.UP * float(profile[k][1]))
				p += normal * noise.get_noise_3dv(p * 2.3) * float(o.get("jag", 0.0)) if name == "carved" else Vector3.ZERO
				ids.append(_vert(name, p, normal, at.basis * out, tone, Vector2(profile[k][0], profile[k][1])))
				place.append(p)
			for k in range(1, profile.size() - 1):
				_tri(name, ids[0], ids[k], ids[k + 1], place[0], place[k], place[k + 1], normal)


## One row of points: [first index, places].
func _ring(name: String, at: Transform3D, point: Vector2, normal: Vector2, columns: Array, color: Color, v: float, snap: float, band := 0.0) -> Array:
	var first := -1
	var list := PackedVector3Array()
	for column: Array in columns:
		var out := Vector3(cos(column[0]), 0, sin(column[0]))
		var facing := Vector3(cos(column[1]), 0, sin(column[1]))
		var y := point.y
		if y > snap:
			y = snap + (y - snap) * clampf(0.55 + 0.45 * cos(column[0] - 2.3) + noise.get_noise_2d(cos(column[0]) * 2.0 + at.origin.x, sin(column[0]) * 2.0 + at.origin.z) * 0.6, 0.3, 1.2)
		var p := at * (out * point.x * float(column[2]) + Vector3.UP * y)
		if name == "carved":
			p = _worn(p)
		var u: float = column[0] * point.x
		var id := _vert(name, p, (at.basis * (facing * normal.x + Vector3.UP * normal.y)).normalized(), at.basis * Vector3(-sin(column[0]), 0, cos(column[0])),
				color, Vector2(u / band + 20.0, v) if band > 0.0 else Vector2(u, v))
		if first < 0:
			first = id
		list.append(p)
	return [first, list]


func _join(name: String, at: Transform3D, low: Array, high: Array, columns: Array, joins: int, normal: Vector2) -> void:
	var count := columns.size()
	for i in joins:
		var j := (i + 1) % count
		var angle: float = columns[i][0]
		var out := at.basis * (Vector3(cos(angle), 0, sin(angle)) * normal.x + Vector3.UP * normal.y)
		_quad(name, [low[0] + i, low[0] + j, high[0] + j, high[0] + i], [low[1][i], low[1][j], high[1][j], high[1][i]], out)


## A bent beam: part of a ring around the y axis of `at`.
func arc(name: String, at: Transform3D, radius: float, width: float, height: float, from := 0.0, to := TAU, sides := 24, o := {}) -> void:
	var w := width * 0.5
	var h := height * 0.5
	o.merge({ "closed": true, "from": from, "to": to, "sides": sides, "bevel": minf(0.05, minf(w, h) * 0.5) })
	lathe(name, at, [[radius - w, -h], [radius + w, -h], [radius + w, h], [radius - w, h]], o)


## Bent round bar or rope.
func pipe(name: String, points: PackedVector3Array, radii: PackedFloat32Array, sides := 7) -> void:
	var tone := _tone(name)
	var side := Vector3.RIGHT
	var rows := []
	var length := 0.0
	var count := points.size()
	for i in count:
		var ahead := (points[mini(i + 1, count - 1)] - points[maxi(i - 1, 0)]).normalized()
		side = (side - ahead * side.dot(ahead)).normalized()
		if side.length_squared() < 0.5:
			side = ahead.cross(Vector3.FORWARD).normalized()
		var other := side.cross(ahead)
		length += points[i].distance_to(points[i - 1]) if i > 0 else 0.0
		var list := PackedVector3Array()
		var first := -1
		for s in sides + 1:
			var angle := TAU * (s % sides) / sides
			var out := side * cos(angle) + other * sin(angle)
			var p := points[i] + out * radii[i]
			var id := _vert(name, p, out, ahead, tone, Vector2(length, float(s) / sides))
			first = id if first < 0 else first
			list.append(p)
		if i > 0:
			var before: Array = rows[-1]
			for s in sides:
				_quad(name, [before[0] + s, before[0] + s + 1, first + s + 1, first + s], [before[1][s], before[1][s + 1], list[s + 1], list[s]], list[s] - points[i])
		rows.append([first, list])


## Rope or cable that hangs between two points.
func rope(name: String, from: Vector3, to: Vector3, sag: float, radius := 0.03, steps := 8, sides := 5) -> PackedVector3Array:
	var points := PackedVector3Array()
	var radii := PackedFloat32Array()
	for i in steps + 1:
		var t := float(i) / steps
		points.append(from.lerp(to, t) + Vector3.DOWN * sag * 4.0 * t * (1.0 - t))
		radii.append(radius)
	pipe(name, points, radii, sides)
	return points


# --- Stone, crystal, light --------------------------------------------------

func rock(at: Vector3, size: Vector3, detail := 5) -> void:
	Props._stone(builder("rock"), at, size, detail, rng)


## Two-pointed crystal that floats.
func gem(at: Vector3, height: float, radius: float, color := CYAN, turn := Basis.IDENTITY) -> void:
	var b := builder("gem")
	const SIDES := 6
	color.a = 1.0
	var start := rng.randf() * TAU
	var rows := [[], []]
	for i in SIDES:
		var angle := start + TAU * (i + any(-0.1, 0.1)) / SIDES
		var out := turn * Vector3(cos(angle), 0, sin(angle)) * radius
		rows[0].append(at + out * any(0.96, 1.04) + turn.y * height * any(-0.06, 0.0))
		rows[1].append(at + out * any(0.74, 0.82) + turn.y * height * any(0.17, 0.25))
	var low := at - turn.y * height * 0.52
	var high := at + turn.y * height * 0.48 + turn.x * radius * any(-0.12, 0.12)
	for i in SIDES:
		var j := (i + 1) % SIDES
		var a: Vector3 = rows[0][i]
		var a2: Vector3 = rows[0][j]
		var c: Vector3 = rows[1][i]
		var c2: Vector3 = rows[1][j]
		var out := (a + a2) * 0.5 - at
		b.facet(low, a2, a, out - turn.y * radius * 0.3, color, Vector2(0.5, 0.0), Vector2(1, 0.5), Vector2(0, 0.5))
		b.facet(a, a2, c2, out, color, Vector2(0, 0.5), Vector2(1, 0.5), Vector2(1, 0.75))
		b.facet(a, c2, c, out, color, Vector2(0, 0.5), Vector2(1, 0.75), Vector2(0, 0.75))
		b.facet(c, c2, high, out + turn.y * radius * 0.4, color, Vector2(0, 0.75), Vector2(1, 0.75), Vector2(0.5, 1.0))


## Crystals that grow out of something.
func cluster(at: Vector3, size: float, color: Color, up := Vector3.UP, count := 5) -> void:
	var b := builder("gem")
	Props._crystal(b, at - up * 0.1, up + Vector3(any(-0.1, 0.1), 0, any(-0.1, 0.1)), 1.5 * size, 0.24 * size, color, rng)
	for i in count:
		var side := up.cross(Vector3(cos(i * 2.4), 0.3, sin(i * 2.4))).normalized()
		var tall := any(0.5, 1.05) * size
		Props._crystal(b, at + side * any(0.2, 0.34) * size - up * 0.1, side * any(0.35, 0.8) + up, tall, tall * any(0.15, 0.2), color.lightened(any(0.0, 0.12)), rng)


## A ball that glows by itself. `color.a` says how much.
func glow(at: Vector3, size: float, color: Color) -> void:
	builder("leaf").ball(at, Vector3.ONE * size, 5, 8, color.lightened(0.15), color)


func lantern(at: Vector3, size := 0.2, color := Color(1.0, 0.72, 0.32, 0.95)) -> void:
	glow(at, size * 0.72, color)
	for y: float in [-0.85, 0.85]:
		lathe("gold", Transform3D(Basis.IDENTITY, at + Vector3.UP * size * y), [[0.0, -size * 0.18], [size * 0.75, -size * 0.18], [size * 0.55, size * 0.2], [0.0, size * 0.3]], { "sides": 6, "bevel": 0.01 })
	for i in 4:
		var out := Vector3(cos(i * PI * 0.5), 0, sin(i * PI * 0.5)) * size * 0.72
		pipe("gold", [at + out + Vector3.DOWN * size * 0.8, at + out * 1.12, at + out + Vector3.UP * size * 0.8], [0.012, 0.012, 0.012], 3)


## Colored cloth between four corners; `torn` is the share of it that is missing at the lower end.
func cloth(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color, stripe: Color, torn := 0.0, belly := 0.4, columns := 8, rows := 7) -> void:
	var s := builder("leaf")
	color.a = 0.0
	stripe.a = 0.0
	var out := (b - a).cross(d - a).normalized()
	for x in columns:
		var last := rows if torn <= 0.0 else clampi(rows - int(absf(noise.get_noise_1d(x * 47.0 + rng.seed % 97)) * torn * rows * 3.0), 2, rows)
		for y in last:
			var tint := stripe if x % 4 == 1 else color
			var first := s.verts.size()
			for corner: Vector2 in [Vector2(x, y), Vector2(x + 1, y), Vector2(x + 1, y + 1), Vector2(x, y + 1)]:
				var u := corner.x / columns
				var v := corner.y / rows
				var bulge := sin(u * PI) * sin(clampf(v * 1.1, 0.0, 1.0) * PI * 0.8)
				var p := a.lerp(b, u).lerp(d.lerp(c, u), v) + out * belly * bulge
				if torn > 0.0 and corner.y >= last:
					p += (Vector3.DOWN if int(corner.x) % 2 == 0 else Vector3.UP) * (0.12 + absf(noise.get_noise_2d(corner.x * 91.0, 5.0)) * 0.6)
				var shade := (out + (b - a).normalized() * cos(u * PI) * 0.5).normalized()
				s.add(p, shade, tint.darkened(0.12 * absf(sin(u * 9.0))), Vector2(0.22, 0.65), Vector2(0.012 * v, 1.0))
			s.indices.append_array([first, first + 1, first + 2, first, first + 2, first + 3])


## A row of little flags on a rope.
func pennants(from: Vector3, to: Vector3, sag: float, colors: Array, size := 0.34) -> void:
	var points := rope("beam", from, to, sag, 0.018, 12, 4)
	var s := builder("leaf")
	for i in range(1, points.size() - 1):
		var along := (points[i + 1] - points[i - 1]).normalized() * size * 0.42
		var color: Color = colors[i % colors.size()]
		color.a = 0.0
		var first := s.verts.size()
		var face := along.cross(Vector3.UP).normalized()
		s.add(points[i] - along, face, color, Vector2(0.2, 0.5), Vector2(0.0, 1.0))
		s.add(points[i] + along, face, color, Vector2(0.2, 0.5), Vector2(0.0, 1.0))
		s.add(points[i] + Vector3.DOWN * size * 1.25, face, color.darkened(0.1), Vector2(0.2, 0.9), Vector2(0.03, 1.0))
		s.indices.append_array([first, first + 1, first + 2])


# --- Ground and plants ------------------------------------------------------

## A piece of an island. `height` gives the ground around its middle, `rim` the shore at an angle.
func islet(at: Vector3, radius: float, depth: float, height: Callable, rim: Callable, rings := 14, spikes := 5, bare: Array = []) -> void:
	var data := Island.shell(rings, height, rim, depth, 5, rng.randi() % 9999, spikes)
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	var b := builder("terrain")
	var first := b.verts.size()
	for i in points.size():
		var p := points[i]
		var up := normals[i].y
		var wobble := noise.get_noise_3dv((p + at) * 0.9)
		var dirt := smoothstep(0.92, 0.74, up + wobble * 0.2) * smoothstep(-radius * 0.24, -radius * 0.08, p.y)
		var stone := maxf(smoothstep(0.80, 0.55, up + wobble * 0.2) * (1.0 - dirt * 0.6), smoothstep(-radius * 0.10, -radius * 0.24, p.y))
		var free := 1.0
		if up > 0.3:
			for spot: Vector3 in bare: # x, z and radius of a place without grass
				free = minf(free, smoothstep(spot.z * 0.8, spot.z * 1.5 + 0.2, Vector2(p.x - spot.x, p.z - spot.y).length() + wobble * 0.5))
		b.add(p + at, normals[i], Color(maxf(dirt, 0.85 * (1.0 - free)), smoothstep(-0.05, 0.25, wobble), stone, (1.0 if p.y > -0.3 else lerpf(0.95, 0.4, clampf(-p.y / depth, 0.0, 1.0))) * lerpf(0.8, 1.0, free)))
	for i in indices:
		b.indices.append(first + i)
	for i in range(0, indices.size(), 3):
		if points[indices[i]].y > -depth * 0.45:
			for k in 3:
				faces.append(points[indices[i + k]] + at)


## look: { height, lean, spread, canopy, light, fruit }, as in world_props.gd, but into this mesh.
func tree(at: Vector3, look_: Dictionary, detail := 0.34, turn := 0.0) -> void:
	var wood := builder("bark")
	var leaves := builder("leaf")
	var marks := [wood.verts.size(), leaves.verts.size()]
	var height: float = look_["height"]
	var lean: float = look_["lean"]
	var spread: float = look_["spread"]
	var thick: float = look_.get("thick", 1.0)
	var spine := PackedVector3Array()
	var radii := PackedFloat32Array()
	for i in 8:
		var t := i / 7.0
		spine.append(Props._trunk_point(t, height, lean))
		radii.append((lerpf(0.27, 0.13, pow(t, 0.8)) + 0.22 * exp(-t * 9.0)) * thick)
	wood.tube(spine, radii, 9, Color.WHITE, Color.WHITE, 2.0, 0.09)
	for i in 5:
		var angle := TAU * i / 5.0 + any(-0.3, 0.3)
		var out := Vector3(cos(angle), 0, sin(angle)) * thick
		wood.tube(PackedVector3Array([out * 0.1 + Vector3.UP * 0.45 * thick, out * 0.4 + Vector3.UP * 0.14, out * any(0.9, 1.4) + Vector3.DOWN * 0.15]),
				PackedFloat32Array([0.14 * thick, 0.11 * thick, 0.03]), 5, Color.WHITE, Color.WHITE)
	var top: Vector3 = Props._trunk_point(1.0, height, lean)
	var pads: Array[Array] = [[top + Vector3(0, 0.28, 0) * spread, Vector3(1.15, 0.58, 1.15) * spread], [top + Vector3(0.1, 0.82, -0.1) * spread, Vector3(0.74, 0.44, 0.74) * spread]]
	for i in 5:
		var angle := TAU * i / 5.0 + any(-0.35, 0.35)
		var start: Vector3 = Props._trunk_point(any(0.55, 0.8), height, lean)
		var out := Vector3(cos(angle), 0, sin(angle))
		var end := top + out * any(0.9, 1.3) * spread + Vector3.DOWN * any(-0.05, 0.6) * spread
		var size := any(0.6, 0.85) * spread
		pads.append([end + Vector3.UP * 0.1, Vector3(size, size * 0.56, size)])
		wood.tube(PackedVector3Array([start, start.lerp(end, 0.5) + Vector3.DOWN * 0.1 + out * 0.1, end]), PackedFloat32Array([0.11 * thick, 0.07 * thick, 0.03]), 5, Color.WHITE, Color.WHITE)
	var canopy: Color = look_["canopy"]
	var light: Color = look_["light"]
	canopy.a = 0.0
	light.a = 0.0
	for pad in pads:
		Props._leaf_pad(leaves, pad, pads, canopy.darkened(0.34), canopy, light, detail / maxf(spread * spread, 1.0) * 1.25, rng)
	var fruit: Color = look_["fruit"]
	fruit.a = 0.85
	for i in 7:
		var pad: Array = pads[2 + i % 5]
		var angle := rng.randf() * TAU
		var from: Vector3 = pad[0] + Vector3(cos(angle) * pad[1].x * 0.6, -pad[1].y * 0.55, sin(angle) * pad[1].z * 0.6)
		var drop := any(0.2, 0.5)
		leaves.tube(PackedVector3Array([from, from + Vector3.DOWN * drop]), PackedFloat32Array([0.012, 0.008]), 3, Props.BARK, Props.BARK)
		leaves.ball(from + Vector3.DOWN * (drop + 0.09), Vector3(0.085, 0.115, 0.085), 4, 6, fruit.lightened(0.15), fruit)
	_move(wood, marks[0], Transform3D(Basis(Vector3.UP, turn), at))
	_move(leaves, marks[1], Transform3D(Basis(Vector3.UP, turn), at))


func _move(b: MeshBuilder, from: int, by: Transform3D) -> void:
	for i in range(from, b.verts.size()):
		b.verts[i] = by * b.verts[i]
		b.normals[i] = by.basis * b.normals[i]


## A root or branch through these points.
func root(points: PackedVector3Array, thick: float, end := 0.03, sides := 6) -> void:
	var radii := PackedFloat32Array()
	for i in points.size():
		radii.append(lerpf(thick, end, float(i) / (points.size() - 1)))
	builder("bark").tube(points, radii, sides, Color.WHITE, Color.WHITE, 1.0, 0.08)


## Hanging or creeping shoot with leaves, sometimes with a bulb that shines at night.
func vine(points: PackedVector3Array, color := Color(0.16, 0.50, 0.42), leaf := 0.2, bulb := Color(0.3, 0.95, 0.85, 0.8)) -> void:
	var b := builder("leaf")
	color.a = 0.0
	b.tube(points, _thin(points.size(), 0.028), 4, color.darkened(0.5), color.darkened(0.3), 1.0, 0.0, 0.01)
	for i in range(1, points.size()):
		var way := points[i] - points[i - 1]
		for k in maxi(int(way.length() / 0.2), 1):
			var at := points[i - 1] + way * (k + 0.5) / maxi(int(way.length() / 0.2), 1)
			var out := Vector3(any(-1, 1), any(-0.5, 0.35), any(-1, 1)).normalized()
			var up := out.cross(way.normalized()).cross(out).normalized()
			b.leaf(at, out, up if up.length() > 0.5 else Vector3.UP, leaf * any(0.8, 1.3), leaf * 0.62, color.lerp(Color(0.42, 0.78, 0.5, 0.0), rng.randf() * 0.7), (out * 0.5 + Vector3.UP).normalized(), 0.02, any(0.7, 1.0))
	if bulb.a > 0.0:
		b.ball(points[-1], Vector3(0.06, 0.09, 0.06), 4, 6, bulb.lightened(0.2), bulb)


func _thin(count: int, size: float) -> PackedFloat32Array:
	var list := PackedFloat32Array()
	for i in count:
		list.append(lerpf(size, size * 0.3, float(i) / (count - 1)))
	return list


## Vines that hang down around an edge.
func hanging(centre: Vector3, radius: float, count: int, longest: float, squash := 1.0) -> void:
	for i in count:
		var angle := TAU * i / count + any(-0.2, 0.2)
		var at := centre + Vector3(cos(angle) * radius, 0, sin(angle) * radius * squash)
		var out := Vector3(cos(angle), 0, sin(angle)) * 0.25
		var length := any(0.35, 1.0) * longest
		vine([at, at + out + Vector3.DOWN * length * 0.3, at + out * 0.9 + Vector3.DOWN * length * 0.7, at + out * 0.6 + Vector3.DOWN * length], Color(0.14, 0.46, 0.42), 0.24, Color(0.3, 0.95, 0.85, 0.8 if chance(0.5) else 0.0))


## Long grass in small bunches.
func tuft(at: Vector3, size := 0.4, tint := Color(0.24, 0.62, 0.46)) -> void:
	var b := builder("leaf")
	tint.a = 0.0
	for i in 5:
		var angle := rng.randf() * TAU
		var out := Vector3(cos(angle), 0, sin(angle))
		b.blade(at - Vector3.UP * 0.03, (Vector3.UP + out * any(0.2, 0.7)).normalized(), out, size * any(0.7, 1.3), size * 0.2, tint.lerp(Color(0.62, 0.86, 0.5, 0.0), rng.randf() * 0.5), (Vector3.UP + out * 0.3).normalized(), 0.012, any(0.75, 1.0))


## Large leaves around a middle, with a flower on a stalk if `petal` is not transparent.
func bloom(at: Vector3, size: float, leaf: Color, petal := Color(0, 0, 0, 0), petals := 7) -> void:
	var b := builder("leaf")
	leaf.a = 0.0
	for i in 7:
		var angle := TAU * i / 7.0 + any(-0.2, 0.2)
		var out := Vector3(cos(angle), 0, sin(angle))
		b.leaf(at, (out + Vector3.UP * any(0.35, 0.8)).normalized(), (Vector3.UP - out * 0.5).normalized(), size * any(0.75, 1.1), size * 0.34, leaf.lerp(Color(0.4, 0.8, 0.55, 0.0), rng.randf() * 0.4), (Vector3.UP + out * 0.4).normalized(), 0.008, 0.9)
	if petal.a <= 0.0 and petal.r + petal.g <= 0.0:
		return
	var top := at + Vector3(any(-0.1, 0.1), 1.05, any(-0.1, 0.1)) * size
	b.tube(PackedVector3Array([at, at.lerp(top, 0.5) + Vector3(0.04, 0, 0.03), top]), PackedFloat32Array([0.03, 0.024, 0.02]), 4, leaf.darkened(0.3), leaf)
	for i in petals:
		var angle := TAU * i / petals
		var out := Vector3(cos(angle), 0, sin(angle))
		b.leaf(top, (out + Vector3.UP * 0.45).normalized(), (Vector3.UP - out * 0.45).normalized(), size * 0.5, size * 0.26, petal, (Vector3.UP + out * 0.5).normalized(), 0.004, 1.0)
	b.ball(top + Vector3.UP * size * 0.08, Vector3.ONE * size * 0.1, 4, 6, Color(1.0, 0.9, 0.5, 0.9), Color(1.0, 0.7, 0.3, 0.9))


## A mushroom one can stand under.
func mushroom(at: Vector3, height: float, radius: float, cap: Color, gills: Color) -> void:
	var b := builder("leaf")
	cap.a = 0.0
	var pale := Color(0.86, 0.80, 0.90, 0.0)
	b.tube(PackedVector3Array([at + Vector3.DOWN * 0.15, at + Vector3(0.05, 0.5, 0) * height, at + Vector3.UP * height]), PackedFloat32Array([radius * 0.24, radius * 0.13, radius * 0.17]), 8, pale.darkened(0.35), pale)
	var top := at + Vector3.UP * height
	var rows := [[0.12, 0.02, gills, 0.75], [0.9, -0.10, gills, 0.45], [1.0, -0.03, cap.lightened(0.3), 0.0], [0.93, 0.18, cap, 0.0], [0.66, 0.40, cap, 0.0], [0.33, 0.52, cap.lightened(0.1), 0.0], [0.0, 0.56, cap.lightened(0.15), 0.0]]
	var first := b.verts.size()
	const SIDES := 14
	for i in rows.size():
		var color: Color = rows[i][2]
		color.a = rows[i][3]
		for s in SIDES + 1:
			var angle := TAU * (s % SIDES) / SIDES
			var out := Vector3(cos(angle), 0, sin(angle))
			var r: float = rows[i][0] * radius * (1.0 + 0.05 * sin(angle * 3.0 + at.x))
			b.add(top + out * r + Vector3.UP * radius * float(rows[i][1]), (out * float(rows[i][0]) + Vector3.UP * (i * 0.5 - 0.9)).normalized(), color, Vector2(0.25, 0.9))
		if i > 0:
			b.join_rows(first + (i - 1) * (SIDES + 1), first + i * (SIDES + 1), SIDES)


## Still water, and water that falls from `lip` towards `out`.
func water(at: Vector3, radius: float, sides := 24) -> void:
	var b := builder("water")
	var first := b.verts.size()
	b.add(at, Vector3.UP, Color.WHITE, Vector2(0.5, 0.5))
	for i in sides:
		var way := Vector3(cos(TAU * i / sides), 0, sin(TAU * i / sides))
		b.add(at + way * radius, Vector3.UP, Color.WHITE, Vector2(way.x, way.z) * 0.5 + Vector2(0.5, 0.5))
	for i in sides:
		b.indices.append_array([first, first + 1 + i, first + 1 + (i + 1) % sides])


func falls(lip: Vector3, out: Vector3, width: float, length: float) -> void:
	var b := builder("fall")
	var side := Vector3(-out.z, 0, out.x)
	var first := b.verts.size()
	const ROWS := 9
	for row in ROWS + 1:
		var t := float(row) / ROWS
		var at := lip + out * (0.15 + 0.6 * sqrt(t)) + Vector3.DOWN * length * (t * t * 0.6 + t * 0.4)
		for i in 5:
			var u := i / 4.0
			b.add(at + side * width * (0.5 + 0.2 * t) * (u * 2.0 - 1.0) + out * 0.2 * sin(u * PI), out, Color.WHITE, Vector2(u, t))
		if row > 0:
			b.join_rows(first + row * 5, first + (row - 1) * 5, 4)


# --- What stops the player --------------------------------------------------

func solid_box(centre: Vector3, size: Vector3, turn := Basis.IDENTITY) -> void:
	solids.append(["box", Transform3D(turn.orthonormalized(), centre), size])


func solid_drum(foot: Vector3, radius: float, height: float) -> void:
	solids.append(["drum", Transform3D(Basis.IDENTITY, foot + Vector3.UP * height * 0.5), Vector3(radius, height, 0)])


## A ring of walls. The gap is left where `open` angles are.
func solid_ring(centre: Vector3, radius: float, thick: float, height: float, from: float, to: float) -> void:
	var count := maxi(ceili((to - from) * radius / 1.6), 1)
	for i in count:
		var angle := lerpf(from, to, (i + 0.5) / count)
		var out := Vector3(cos(angle), 0, sin(angle))
		solid_box(centre + out * radius + Vector3.UP * height * 0.5, Vector3(thick, height, (to - from) * radius / count + 0.1), Basis(Vector3.UP, -angle))
