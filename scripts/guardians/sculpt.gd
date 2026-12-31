extends RefCounted
## Builds the body of a guardian: smooth blobs, tubes, stones, hoops, feathers and crystals that hang
## on bones. All of it becomes one mesh with up to three surfaces, so a guardian is a few draw calls.
##
## Models look towards -z and stand on y = 0. Bones have no turn at rest, only a place. Everything
## here is plain numbers, so it may run on another thread; materials are added later (body.gd).
##
## What the shaders get: COLOR = tint, alpha = how much it glows. Skin: UV and UV2.x = place at rest,
## UV2.y = 1 for eyes, CUSTOM0 = normal at rest and how metallic it is. Crystal: UV as in
## world_props.gd, CUSTOM0 = place at rest.

const MeshBuilder = preload("res://scripts/world/world_mesh.gd")
const Props = preload("res://scripts/world/world_props.gd")

enum { SKIN, GEM, LEAF }

var names := {} ## bone -> number
var parents := PackedInt32Array()
var places := PackedVector3Array()
var layers: Array[Layer] = [Layer.new(), Layer.new(), Layer.new()]
var tints := PackedColorArray() # of the blob that is being made


class Layer:
	var b := MeshBuilder.new() ## uv2.x carries metal, uv2.y the eye mark until the end
	var first := PackedInt32Array()
	var second := PackedInt32Array()
	var share := PackedFloat32Array() ## of the second bone


## A soft shape that melts together with others: an egg, or a bar with two thick ends.
class Lump:
	var bar := false
	var a := Vector3.ZERO
	var b := Vector3.ZERO
	var size := Vector3.ONE
	var turn := Basis.IDENTITY
	var color := Color.WHITE
	var cuts := false ## takes away instead
	var metal := 0.0

	func away(p: Vector3) -> float:
		if bar:
			var along := b - a
			var way := p - a
			var t := clampf(way.dot(along) / along.length_squared(), 0.0, 1.0)
			return (way - along * t).length() - lerpf(size.x, size.y, t)
		var q := turn * (p - a)
		var k := (q / size).length()
		var g := (q / (size * size)).length()
		return k * (k - 1.0) / maxf(g, 0.0001)


static func egg(at: Vector3, size: Vector3, color: Color, turn := Vector3.ZERO) -> Lump:
	var lump := Lump.new()
	lump.a = at
	lump.size = size
	lump.color = color
	if turn != Vector3.ZERO:
		lump.turn = Basis.from_euler(turn).inverse()
	return lump


static func bar(a: Vector3, b: Vector3, thick_a: float, thick_b: float, color: Color) -> Lump:
	var lump := Lump.new()
	lump.bar = true
	lump.a = a
	lump.b = b
	lump.size = Vector3(thick_a, thick_b, 0)
	lump.color = color
	return lump


static func cut(at: Vector3, size: Vector3, color: Color, turn := Vector3.ZERO) -> Lump:
	var lump := egg(at, size, color, turn)
	lump.cuts = true
	return lump


# --- Bones ------------------------------------------------------------------

func bone(name: String, parent: String, at: Vector3) -> void:
	names[name] = parents.size()
	parents.append(names.get(parent, -1))
	places.append(at)


func at(name: String) -> Vector3:
	return places[names[name]]


## Takes over what `b` has collected since vertex 0. `chain` is a bone, or [[bone, from], ...] for
## something that bends: the second number is the share of the way at which that bone begins.
## `along` gives this share for every vertex.
func take(layer: int, b: MeshBuilder, chain: Variant, along := PackedFloat32Array(), eye := 0.0, metal := 0.0) -> void:
	var to: Layer = layers[layer]
	var start := to.b.verts.size()
	to.b.verts.append_array(b.verts)
	to.b.normals.append_array(b.normals)
	to.b.colors.append_array(b.colors)
	to.b.uvs.append_array(b.uvs)
	var count := b.verts.size()
	if layer == SKIN:
		var marks := PackedVector2Array()
		marks.resize(count)
		marks.fill(Vector2(metal, eye))
		to.b.uv2s.append_array(marks)
	else:
		to.b.uv2s.append_array(b.uv2s)
	for index in b.indices:
		to.b.indices.append(start + index)
	var one := PackedInt32Array()
	one.resize(count)
	var none := PackedFloat32Array()
	none.resize(count)
	if chain is String:
		one.fill(names[chain])
		to.first.append_array(one)
		to.second.append_array(one)
		to.share.append_array(none)
		return
	var numbers := PackedInt32Array()
	var from := PackedFloat32Array()
	for link: Array in chain:
		numbers.append(names[link[0]])
		from.append(link[1])
	var two := one.duplicate()
	for i in count:
		var t := along[i]
		var k := 0
		while k + 1 < from.size() and from[k + 1] <= t:
			k += 1
		one[i] = numbers[k]
		two[i] = numbers[k]
		var end := from[k + 1] if k + 1 < from.size() else 1.2
		var soft := (end - from[k]) * 0.4
		if k + 1 < from.size() and t > end - soft:
			two[i] = numbers[k + 1]
			none[i] = 0.5 * smoothstep(end - soft, end, t)
		elif k > 0 and t < from[k] + soft:
			two[i] = numbers[k - 1]
			none[i] = 0.5 * smoothstep(from[k] + soft, from[k], t)
	to.first.append_array(one)
	to.second.append_array(two)
	to.share.append_array(none)


# --- Shapes -----------------------------------------------------------------

## Lumps that melt into each other, seen from `center`. `melt` = how softly, `rough` = height of the
## bumps, `soft` = [other bone, place, reach]: near that place the skin follows the other bone.
func blob(on: String, center: Vector3, lumps: Array[Lump], detail: int, melt := 0.25, rough := 0.0, bumps := 1.4, soft := []) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = int(center.y * 100.0) + detail
	noise.frequency = 1.0
	noise.fractal_octaves = 3
	var far := 0.0
	for lump in lumps:
		if not lump.cuts:
			far = maxf(far, lump.a.distance_to(center) + maxf(lump.size.x, maxf(lump.size.y, lump.size.z)))
			if lump.bar:
				far = maxf(far, lump.b.distance_to(center) + lump.size.y)
	tints.clear()
	var colors := tints
	var shape := func(unit: Vector3) -> Vector3:
		var t := far + 0.05
		var color := Color.WHITE
		for step in 22:
			var p := center + unit * t
			var gap := 1e6
			for lump in lumps:
				var d := lump.away(p)
				if lump.cuts:
					var h := clampf(0.5 - 0.5 * (gap + d) / (melt * 0.4), 0.0, 1.0)
					gap = lerpf(gap, -d, h) + melt * 0.4 * h * (1.0 - h)
					color = color.lerp(lump.color, h)
				elif gap > 1e5:
					gap = d
					color = lump.color
				else:
					var h := clampf(0.5 + 0.5 * (gap - d) / melt, 0.0, 1.0)
					gap = lerpf(gap, d, h) - melt * h * (1.0 - h)
					color = color.lerp(lump.color, h)
			t -= gap * 0.85
			if gap < 0.006 or t < 0.05:
				break
		t = maxf(t, 0.05)
		if rough > 0.0:
			t += noise.get_noise_3dv((center + unit * t) * bumps) * rough
		_tint(color)
		return center + unit * t
	var b := MeshBuilder.new()
	b.cube_ball(detail, shape, Color.WHITE)
	for i in b.verts.size():
		b.colors[i] = tints[i]
	if soft.is_empty():
		take(SKIN, b, on)
		return
	var along := PackedFloat32Array()
	for p in b.verts:
		along.append(smoothstep(float(soft[2]), float(soft[2]) * 0.3, p.distance_to(soft[1])) * 0.499)
	take(SKIN, b, on)
	var layer := layers[SKIN]
	var start := layer.first.size() - along.size()
	for i in along.size():
		layer.second[start + i] = names[soft[0]]
		layer.share[start + i] = along[i] * 2.0


func _tint(color: Color) -> void: # a lambda gets a copy of a packed array
	tints.append(color)


## Weathered boulder with softened cuts, as those of the islands.
func stone(on: String, center: Vector3, size: Vector3, turn: Vector3, detail: int, number: int, color: Color) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = number
	var b := MeshBuilder.new()
	Props._stone(b, Vector3.ZERO, size, detail, rng)
	var basis := Basis.from_euler(turn)
	for i in b.verts.size():
		b.verts[i] = center + basis * b.verts[i]
		var shade := b.colors[i].r
		b.colors[i] = Color(color.r * shade, color.g * shade, color.b * shade, color.a)
	take(SKIN, b, on)


func ball(on: String, center: Vector3, size: Vector3, color: Color, eye := 0.0, metal := 0.0, rings := 8, sides := 12) -> void:
	var b := MeshBuilder.new()
	b.ball(center, size, rings, sides, color, color)
	take(SKIN, b, on, PackedFloat32Array(), eye, metal)


## A soft curve through `points`, `steps` pieces between two of them.
static func curve(points: PackedVector3Array, steps: int) -> PackedVector3Array:
	var result := PackedVector3Array()
	var last := points.size() - 1
	for i in last:
		var before := points[maxi(i - 1, 0)]
		var after := points[mini(i + 2, last)]
		for k in steps:
			result.append(points[i].cubic_interpolate(points[i + 1], before, after, float(k) / steps))
	result.append(points[last])
	return result


static func values(list: Array, steps: int) -> PackedFloat32Array:
	var result := PackedFloat32Array()
	for i in list.size() - 1:
		for k in steps:
			result.append(lerpf(list[i], list[i + 1], smoothstep(0.0, 1.0, float(k) / steps)))
	result.append(list[-1])
	return result


## A tube through `points` with one thickness for each. With several bones it bends at them.
## `flat` below 1 makes it oval (thin along `up`). The end is rounded.
func tube(chain: Array, points: PackedVector3Array, thick: Array, sides: int, from: Color, to: Color, steps := 4, lumps := 0.0, flat := 1.0, up := Vector3.UP, metal := 0.0) -> void:
	var path := curve(points, steps)
	var radii := values(thick, steps)
	var tip := radii[-1]
	if tip > 0.02: # closes the end with a half ball
		var ahead := (path[-1] - path[-2]).normalized()
		var end := path[-1]
		for k in 4:
			var angle := PI * 0.5 * (k + 1) / 4.0
			path.append(end + ahead * sin(angle) * tip)
			radii.append(maxf(tip * cos(angle), 0.002))
	var b := MeshBuilder.new()
	b.tube(path, radii, sides, from, to, 1.0, lumps)
	var total := 0.0
	var way := PackedFloat32Array([0.0])
	for i in range(1, path.size()):
		total += path[i].distance_to(path[i - 1])
		way.append(total)
	if flat != 1.0:
		for i in path.size():
			var ahead := (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
			var thin := (up - ahead * up.dot(ahead)).normalized()
			for s in sides + 1:
				var k := i * (sides + 1) + s
				var out := b.verts[k] - path[i]
				b.verts[k] -= thin * out.dot(thin) * (1.0 - flat)
	var links := []
	for name: String in chain:
		var nearest := 0
		for i in path.size():
			if path[i].distance_squared_to(at(name)) < path[nearest].distance_squared_to(at(name)):
				nearest = i
		links.append([name, way[nearest] / total if not links.is_empty() else -1.0])
	var along := PackedFloat32Array()
	for i in path.size():
		for s in sides + 1:
			along.append(way[i] / total)
	take(SKIN, b, chain[0] if chain.size() == 1 else links, along, 0.0, metal)


## Several thin tubes that wind around a path, as a limb made of roots.
func braid(chain: Array, points: PackedVector3Array, thick: Array, strands: int, thin: float, winds: float, sides: int, from: Color, to: Color, number := 1) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = number
	for n in strands:
		var path := curve(points, 3)
		var radii := values(thick, 3)
		var side := Vector3.RIGHT
		var own := PackedVector3Array()
		var girth := []
		var turn := TAU * n / strands + rng.randf_range(-0.2, 0.2)
		for i in path.size():
			var ahead := (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
			side = (side - ahead * side.dot(ahead)).normalized()
			var t := float(i) / (path.size() - 1)
			var angle := turn + winds * TAU * t
			own.append(path[i] + (side * cos(angle) + side.cross(ahead) * sin(angle)) * radii[i] * 0.62)
			girth.append(radii[i] * thin * rng.randf_range(0.85, 1.15))
		var shade := rng.randf_range(0.85, 1.12)
		tube(chain, own, girth, sides, from * Color(shade, shade, shade), to * Color(shade, shade, shade), 1, 0.06)


## Part of a ring with a glowing groove outside. `basis`.y is its axis. `wide` along the axis.
func hoop(on: String, center: Vector3, basis: Basis, radius: float, wide: float, thick: float, from: float, to: float, color: Color, glow: Color, metal := 0.0, marks := 0, segments := 0) -> void:
	# [out, along the axis, glows]; outside first, then around the inside
	var profile := [[0.35, -1.0, 0], [0.85, -0.92, 0], [1.0, -0.72, 0], [1.0, -0.30, 0], [0.72, -0.24, 1], [0.72, 0.24, 1], [1.0, 0.30, 0], [1.0, 0.72, 0],
			[0.85, 0.92, 0], [0.35, 1.0, 0], [-0.6, 0.95, 0], [-1.0, 0.5, 0], [-1.0, -0.5, 0], [-0.6, -0.95, 0]]
	var whole := to - from >= TAU - 0.001
	var count := segments if segments > 0 else maxi(int((to - from) * radius * 3.2), 6)
	var b := MeshBuilder.new()
	var row := profile.size() + 1
	var ends := 0 if whole else 2
	for i in count + 1 + ends * 2:
		var k := clampi(i - ends, 0, count)
		var shrink := 1.0
		if not whole and (i == 0 or i == count + ends * 2):
			shrink = 0.02
		elif not whole and (i == 1 or i == count + ends * 2 - 1):
			shrink = 0.86
		var angle := lerpf(from, to, float(k) / count)
		if not whole and i >= 2 and i <= count + 2 and (k == 0 or k == count):
			angle += (0.04 if k == 0 else -0.04) / radius
		var out := basis * Vector3(cos(angle), 0, sin(angle))
		for s in row:
			var p: Array = profile[s % profile.size()]
			var lit: bool = p[2] == 1 and shrink == 1.0 and (marks == 0 or posmod(k * marks / count, 2) == 0)
			b.add(center + out * (radius + float(p[0]) * thick * shrink) + basis.y * float(p[1]) * wide * shrink, out, glow if lit else Color(color.r, color.g, color.b, 0.0))
		if i > 0:
			b.join_rows((i - 1) * row, i * row, row - 1)
	take(SKIN, b, on, PackedFloat32Array(), 0.0, metal)


## A long flat blade with a bright shaft, for wings and crests. It lies in the plane of `way` and
## `side`; `bend` curves it towards `side`.
func feather(on: String, root: Vector3, way: Vector3, side: Vector3, length: float, width: float, bend: float, color: Color, glow: Color, metal := 0.4) -> void:
	way = way.normalized()
	side = (side - way * side.dot(way)).normalized()
	var up := way.cross(side)
	var b := MeshBuilder.new()
	const ROWS := 9
	for i in ROWS + 1:
		var t := float(i) / ROWS
		var middle := root + way * length * t + side * bend * t * t - up * bend * 0.25 * t * t
		var half := width * 0.5 * maxf(pow(sin(PI * clampf(0.16 + t * 0.80, 0.0, 1.0)), 0.75), 0.03)
		if i == ROWS:
			half = 0.01
		var deep := width * 0.11 * (1.0 - t * 0.7)
		var shaft := glow if t < 0.86 and t > 0.05 else color
		var dark := color.darkened(0.25 * (1.0 - t))
		dark.a = 0.0
		var ring := [[side * half, dark], [side * half * 0.28 + up * deep, dark], [side * half * 0.12 + up * deep * 0.95, shaft], [side * half * -0.12 + up * deep * 0.95, shaft], [side * half * -0.28 + up * deep, dark],
				[side * -half, dark], [up * -deep, dark]]
		for k in ring.size() + 1:
			b.add(middle + ring[k % ring.size()][0], up, ring[k % ring.size()][1])
		if i > 0:
			b.join_rows((i - 1) * (ring.size() + 1), i * (ring.size() + 1), ring.size())
	take(SKIN, b, on, PackedFloat32Array(), 0.0, metal)


## Two-pointed crystal, or one with a foot.
func gem(on: String, foot: Vector3, way: Vector3, length: float, radius: float, color: Color, number: int, two := false) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = number
	var b := MeshBuilder.new()
	var axis := way.normalized()
	if axis.abs().is_equal_approx(Vector3.BACK):
		axis = (axis + Vector3(0.01, 0, 0)).normalized()
	var glow := color.a
	if two:
		Props._crystal(b, foot - axis * length * 0.06, axis, length * 0.62, radius, color, rng)
		rng.seed = number
		Props._crystal(b, foot + axis * length * 0.06, -axis, length * 0.44, radius * 0.97, color, rng)
	else:
		Props._crystal(b, foot, axis, length, radius, color, rng)
	for i in b.colors.size():
		b.colors[i].a = glow
	take(GEM, b, on)


## A tuft of leaves that points outwards from `center`.
func tuft(on: String, center: Vector3, size: Vector3, count: int, length: float, dark: Color, light: Color, number: int, core := true) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = number
	var b := MeshBuilder.new()
	if core:
		b.ball(center, size * 0.8, 5, 8, dark.darkened(0.2), dark.darkened(0.45), 0.7)
		for i in b.uvs.size():
			b.uvs[i] = Vector2(0.25, 0.5)
	for i in count:
		var y := 1.0 - 1.75 * (i + 0.5) / count
		var flat := sqrt(maxf(1.0 - y * y, 0.0))
		var angle := i * 2.399963 + rng.randf_range(-0.3, 0.3)
		var unit := Vector3(cos(angle) * flat, y, sin(angle) * flat)
		var normal := (unit / size).normalized()
		var way := (unit + Vector3(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.7, 0.2), rng.randf_range(-0.5, 0.5))).normalized()
		var bright := clampf(y * 0.5 + 0.5 + rng.randf_range(-0.25, 0.25), 0.0, 1.0)
		b.leaf(center + unit * size * 0.85, way, normal.cross(way).cross(-way).normalized() if absf(normal.dot(way)) < 0.98 else Vector3.UP, length * rng.randf_range(0.8, 1.25), length * 0.62, dark.lerp(light, bright), (normal + Vector3.UP * 0.2).normalized(), 0.02, lerpf(0.6, 1.0, bright))
	take(LEAF, b, on)


## A flower with a glowing middle.
func flower(on: String, at_: Vector3, up: Vector3, size: float, color: Color, heart: Color) -> void:
	var b := MeshBuilder.new()
	up = up.normalized()
	var side := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	for ring in 2:
		for i in 6:
			var out := side.rotated(up, TAU * (i + ring * 0.5) / 6.0)
			var lift := 0.35 + ring * 0.6
			var way := (out + up * lift).normalized()
			b.leaf(at_ + up * 0.01, way, (up - out * lift).normalized(), size * (1.0 - ring * 0.3), size * 0.62, color.lerp(Color.WHITE, ring * 0.25), (up + out * 0.3).normalized(), 0.01, 1.0)
	b.ball(at_ + up * size * 0.12, Vector3.ONE * size * 0.17, 4, 7, heart, heart)
	take(LEAF, b, on)


# --- The mesh ---------------------------------------------------------------

## Mesh arrays for each layer that is used: [layer, arrays]. With `pose` (transforms of the bones)
## the shape is frozen in it and has no bones, as a statue.
func finish(pose: Array[Transform3D] = []) -> Array:
	var result := []
	for number in layers.size():
		var layer := layers[number]
		if layer.b.verts.is_empty():
			continue
		result.append([number, _arrays(number, layer, pose)])
	return result


func triangles() -> int:
	var count := 0
	for layer in layers:
		count += layer.b.indices.size() / 3
	return count


func _arrays(number: int, layer: Layer, pose: Array[Transform3D]) -> Array:
	var b := layer.b
	var count := b.verts.size()
	if number == SKIN and layer.first.size() == count and not layer.has_meta("smooth"):
		_smooth(b)
		layer.set_meta("smooth", true)
	var custom := PackedFloat32Array()
	custom.resize(count * 4)
	var uvs := b.uvs
	var uv2s := b.uv2s
	if number == SKIN:
		uvs = PackedVector2Array()
		uv2s = PackedVector2Array()
		for i in count:
			var p := b.verts[i]
			uvs.append(Vector2(p.x, p.y))
			uv2s.append(Vector2(p.z, b.uv2s[i].y))
			var n := b.normals[i]
			custom[i * 4] = n.x
			custom[i * 4 + 1] = n.y
			custom[i * 4 + 2] = n.z
			custom[i * 4 + 3] = b.uv2s[i].x
	else:
		for i in count:
			var p := b.verts[i]
			custom[i * 4] = p.x
			custom[i * 4 + 1] = p.y
			custom[i * 4 + 2] = p.z
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_COLOR] = b.colors
	data[Mesh.ARRAY_TEX_UV] = uvs
	data[Mesh.ARRAY_TEX_UV2] = uv2s
	data[Mesh.ARRAY_CUSTOM0] = custom
	data[Mesh.ARRAY_INDEX] = b.indices
	if pose.is_empty():
		var bones := PackedInt32Array()
		var weights := PackedFloat32Array()
		bones.resize(count * 4)
		weights.resize(count * 4)
		for i in count:
			bones[i * 4] = layer.first[i]
			bones[i * 4 + 1] = layer.second[i]
			weights[i * 4] = 1.0 - layer.share[i]
			weights[i * 4 + 1] = layer.share[i]
		data[Mesh.ARRAY_VERTEX] = b.verts
		data[Mesh.ARRAY_NORMAL] = b.normals
		data[Mesh.ARRAY_BONES] = bones
		data[Mesh.ARRAY_WEIGHTS] = weights
	else:
		var verts := PackedVector3Array()
		var normals := PackedVector3Array()
		var skins: Array[Transform3D] = []
		for i in pose.size():
			skins.append(pose[i] * Transform3D(Basis.IDENTITY, -places[i]))
		for i in count:
			var one := skins[layer.first[i]]
			var p := one * b.verts[i]
			var n := one.basis * b.normals[i]
			if layer.share[i] > 0.0:
				var two := skins[layer.second[i]]
				p = p.lerp(two * b.verts[i], layer.share[i])
				n = n.lerp(two.basis * b.normals[i], layer.share[i])
			verts.append(p)
			normals.append(n.normalized())
		data[Mesh.ARRAY_VERTEX] = verts
		data[Mesh.ARRAY_NORMAL] = normals
	return data


## Shared normals wherever vertices share a place. The number of a vertex travels in UV, as
## SurfaceTool sorts them anew.
func _smooth(b: MeshBuilder) -> void:
	var uvs := PackedVector2Array()
	for i in b.verts.size():
		uvs.append(Vector2(i, 0))
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = b.verts
	data[Mesh.ARRAY_TEX_UV] = uvs
	data[Mesh.ARRAY_INDEX] = b.indices
	var tool := SurfaceTool.new()
	tool.create_from_arrays(data)
	tool.generate_normals()
	var done := tool.commit_to_arrays()
	var numbers: PackedVector2Array = done[Mesh.ARRAY_TEX_UV]
	var normals: PackedVector3Array = done[Mesh.ARRAY_NORMAL]
	for i in numbers.size():
		b.normals[int(numbers[i].x)] = normals[i]
