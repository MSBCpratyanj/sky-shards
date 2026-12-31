extends RefCounted
## Shapes that the biomes bones, salt and jungle share: bodies along a curve that need not be round, worn blocks, and
## the materials of world_props.gd in other colours. All functions are static.

const MeshBuilder = preload("res://scripts/world/world_mesh.gd")
const Props = preload("res://scripts/world/world_props.gd")
const Mats = preload("res://scripts/core/materials.gd")


# --- Materials --------------------------------------------------------------

## Stone in another colour. `living` = how much of the violet of the texture stays, `moss` 0 = none.
static func stone(variant: String, tint: Color, moss := 0.0, tiles := 0.4, brightness := 1.6, living := 0.12) -> ShaderMaterial:
	var result := Props.material("prop_stone", variant)
	result.set_shader_parameter("stone_tint", tint)
	result.set_shader_parameter("moss_amount", moss)
	result.set_shader_parameter("tiles", tiles)
	result.set_shader_parameter("brightness", brightness)
	result.set_shader_parameter("living_color", living)
	return result


## The same with the texture of another material, such as "bone".
static func stone_of(texture: String, variant: String, tint: Color, moss := 0.0, tiles := 0.4, brightness := 1.0, living := 1.0) -> ShaderMaterial:
	var result := stone(variant, tint, moss, tiles, brightness, living)
	for map: String in ["albedo", "normal", "orm"]:
		result.set_shader_parameter("stone_" + map, Mats.texture(texture, map))
	return result


static func bark(variant: String, tint: Color, grey := 0.8, moss := 0.0, softness := 0.006) -> ShaderMaterial:
	var result := Props.material("foliage_bark", variant)
	result.set_shader_parameter("bark_tint", tint)
	result.set_shader_parameter("grey", grey)
	result.set_shader_parameter("moss_share", moss)
	result.set_shader_parameter("softness", softness)
	return result


## The same mesh in another material.
static func dressed(mesh: ArrayMesh, material: Material) -> ArrayMesh:
	for i in mesh.get_surface_count():
		mesh.surface_set_material(i, material)
	return mesh


static func noise(rng_seed: int, frequency := 1.0, octaves := 3) -> FastNoiseLite:
	var result := FastNoiseLite.new()
	result.seed = rng_seed
	result.frequency = frequency
	result.fractal_octaves = octaves
	return result


# --- Shapes -----------------------------------------------------------------

## A closed body along `spine`. `half` has for each point the half width towards `side` and the half thickness across it.
## `square` 2 = oval, higher = more like a box. `side` may be one direction for all.
static func loft(b: MeshBuilder, spine: PackedVector3Array, half: PackedVector2Array, side: Vector3, sides: int, colors: Array, rough := 0.0, lumps: FastNoiseLite = null, square := 2.0) -> void:
	var count := spine.size()
	var previous := -1
	for i in count:
		var ahead := (spine[mini(i + 1, count - 1)] - spine[maxi(i - 1, 0)]).normalized()
		var across := (side - ahead * side.dot(ahead)).normalized()
		var other := across.cross(ahead)
		var t := float(i) / (count - 1)
		var color: Color = (colors[0] as Color).lerp(colors[1], t) if colors.size() == 2 else colors[i]
		var first := b.verts.size()
		for s in sides + 1:
			var angle := TAU * (s % sides) / sides
			var x := cos(angle)
			var y := sin(angle)
			var k := pow(pow(absf(x), square) + pow(absf(y), square), -1.0 / square) if square != 2.0 else 1.0
			var at := spine[i] + (across * x * half[i].x + other * y * half[i].y) * k
			if lumps:
				at += (at - spine[i]) * lumps.get_noise_3dv(at) * rough
			b.add(at, across * x + other * y, color, Vector2(float(s) / sides, t))
		if previous >= 0:
			b.join_rows(previous, first, sides)
		previous = first


## Points along a smooth line through a few of them (Catmull-Rom).
static func curve(points: Array, steps: int) -> PackedVector3Array:
	var result := PackedVector3Array()
	var last := points.size() - 1
	for i in steps + 1:
		var t := float(i) / steps * last
		var k := mini(int(t), last - 1)
		result.append((points[k] as Vector3).cubic_interpolate(points[k + 1], points[maxi(k - 1, 0)], points[mini(k + 2, last)], t - k))
	return result


## Sizes that fit to curve(), read between a few given ones.
static func sizes(list: Array, steps: int) -> PackedVector2Array:
	var result := PackedVector2Array()
	for i in steps + 1:
		var t := float(i) / steps * (list.size() - 1)
		var k := mini(int(t), list.size() - 2)
		result.append((list[k] as Vector2).lerp(list[k + 1], t - k))
	return result


## A lump with worn edges. `square` 2 = round, 8 = a block; `rough` = how uneven.
static func lump(b: MeshBuilder, center: Vector3, size: Vector3, basis: Basis, detail: int, color: Color, uneven: FastNoiseLite, rough := 0.18, square := 3.0) -> void:
	var shape := func(unit: Vector3) -> Vector3:
		var k := pow(pow(absf(unit.x), square) + pow(absf(unit.y), square) + pow(absf(unit.z), square), -1.0 / square)
		var p := unit * k
		p *= 1.0 + uneven.get_noise_3dv(p * 1.3 + center) * rough
		return center + basis * (p * size)
	b.cube_ball(detail, shape, color)


## The solid shape for something that was built from stones: every triangle of a simple version.
static func solid(mesh: Mesh) -> Array:
	return [[mesh.create_trimesh_shape(), Vector3.ZERO]]


static func column(radius: float, height: float, foot := 0.0) -> Array:
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	return [[shape, Vector3(0, foot + height * 0.5, 0)]]


static func finish(b: MeshBuilder, material: Material, smooth := true) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	if smooth:
		b.add_smooth(mesh, material)
	else:
		b.add_raw(mesh, material)
	return mesh
