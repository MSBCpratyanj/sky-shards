extends RefCounted
## Shapes and materials that the biomes mushroom, coral and blossom share: things turned on a lathe, firm flesh that shines
## at night, stone of another kind, and the versions of a thing for each distance. All functions are static.
##
## `detail` is 3 near, 2 for up to 62 m, 1 for up to 170 m and 0 for the outline beyond, see land_field.gd.

const Props = preload("res://scripts/world/world_props.gd")
const Mats = preload("res://scripts/core/materials.gd")
const MeshBuilder = preload("res://scripts/world/world_mesh.gd")


# --- Materials --------------------------------------------------------------

## Mushrooms, coral, shells. `detail` is a texture of which only light and dark count, `middle` how light it is on average.
static func flesh(variant: String, detail: String, tiles: float, amount: float, middle := 0.5, soft := 0.45, gloss := 0.25) -> ShaderMaterial:
	var result := Props.material("growth", variant)
	result.set_shader_parameter("detail_map", Mats.texture(detail, "albedo"))
	result.set_shader_parameter("detail_tiles", tiles)
	result.set_shader_parameter("detail_amount", amount)
	result.set_shader_parameter("detail_middle", middle)
	result.set_shader_parameter("softness", soft)
	result.set_shader_parameter("gloss", gloss)
	return result


## Rock of another texture than that of home. `moss` 0 keeps it bare.
static func stone(variant: String, texture: String, tint: Color, tiles: float, moss: float, brightness := 1.2) -> ShaderMaterial:
	var result := Props.material("prop_stone", variant)
	for map: String in ["albedo", "normal", "orm"]:
		result.set_shader_parameter("stone_" + map, Mats.texture(texture, map))
	result.set_shader_parameter("stone_tint", tint)
	result.set_shader_parameter("tiles", tiles)
	result.set_shader_parameter("moss_amount", moss)
	result.set_shader_parameter("brightness", brightness)
	return result


## The same mesh with another material on all of it.
static func in_stone(mesh: ArrayMesh, look: Material) -> ArrayMesh:
	for i in mesh.get_surface_count():
		mesh.surface_set_material(i, look)
	return mesh


# --- Shapes -----------------------------------------------------------------

## A round thing around `at`. Rows run from the middle below over the rim to the middle above: [radius, height, colour,
## light 0..1, gills]. `gills` in metres folds every second point of a row up and makes it darker. `wave` bends the rim.
static func lathe(b: MeshBuilder, at: Transform3D, rows: Array, sides: int, wave := 0.0, lobes := 3.0, phase := 0.0) -> void:
	var first := b.verts.size()
	for r in rows.size():
		var row: Array = rows[r]
		var fold: float = row[4] if row.size() > 4 else 0.0
		for s in sides + 1:
			var k := s % sides
			var angle := TAU * k / sides
			var out := Vector3(cos(angle), 0.0, sin(angle))
			var bend: float = wave * float(row[0]) * (sin(angle * lobes + phase) + 0.5 * sin(angle * (lobes * 2.0 + 1.0) + phase * 2.3))
			var color: Color = row[2]
			var y: float = row[1] + bend
			if fold != 0.0 and k % 2 == 1:
				y += fold
				color = Color(color.r * 0.45, color.g * 0.45, color.b * 0.55, color.a * 0.35)
			var spread := 1.0 + bend * 0.35 / maxf(float(row[0]), 0.1)
			var normal := out if r > 0 else Vector3.DOWN
			b.add(at * (out * float(row[0]) * spread + Vector3.UP * y), at.basis * normal, color, Vector2(float(s) / sides, float(r) / rows.size()), Vector2(1.0, row[3]))
		if r > 0:
			b.join_rows(first + (r - 1) * (sides + 1), first + r * (sides + 1), sides)


## A curve through points, for stems and branches.
static func along(points: Array, count: int) -> PackedVector3Array:
	var curve := Curve3D.new()
	for i in points.size():
		var way: Vector3 = (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]) / 6.0
		curve.add_point(points[i], -way, way)
	var result := PackedVector3Array()
	for i in count + 1:
		result.append(curve.sample_baked(curve.get_baked_length() * i / count))
	return result


## Radii between a few given ones, as many as `count` + 1.
static func radii(from: Array, count: int) -> PackedFloat32Array:
	var result := PackedFloat32Array()
	for i in count + 1:
		var t := float(i) / count * (from.size() - 1)
		var k := mini(int(t), from.size() - 2)
		result.append(lerpf(from[k], from[k + 1], smoothstep(0.0, 1.0, t - k)))
	return result


## The colour with another amount of its own light.
static func lit(color: Color, glow: float) -> Color:
	return Color(color.r, color.g, color.b, glow)


static func finish(b: MeshBuilder, look: Material) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	b.add_smooth(mesh, look)
	return mesh


# --- Versions ---------------------------------------------------------------

## A variant for world.gd from a function that makes the mesh for each detail. `gathered`: it is a body with a near model,
## otherwise it only stands there and is drawn with its group.
static func versions(make: Callable, contact: float, shapes: Array, gathered: bool, more := {}) -> Dictionary:
	var result := { "near": make.call(3), "distant": make.call(1), "mass": make.call(0), "contact": contact, "shapes": shapes }
	if gathered:
		result["far"] = make.call(2)
	result["shadow"] = result.get("far", result["distant"])
	result.merge(more, true)
	return result


## Layered rock of another stone, see Props.cliff().
static func cliffs(from_seed: int, look: Material) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for i in 3:
		var mesh := in_stone(Props.cliff(from_seed + i, 4), look)
		result.append({ "near": mesh, "distant": _far_cliff(from_seed + i, look), "shapes": [[mesh.create_convex_shape(), Vector3.ZERO]], "contact": 1.8 })
	return result


## The four big layers of Props.cliff() with the same dice, without what has broken off.
static func _far_cliff(from_seed: int, look: Material) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = from_seed
	var b := MeshBuilder.new()
	var y := -1.6
	var back := 0.0
	for layer in 4:
		var tall := rng.randf_range(0.65, 1.0)
		var wide := rng.randf_range(2.5, 3.4) * (1.0 - layer * 0.07)
		Props._slab(b, Vector3(rng.randf_range(-0.6, 0.6), y + tall, back + rng.randf_range(-0.3, 0.3)), Vector3(wide, tall, rng.randf_range(1.5, 2.0)), rng.randf_range(-0.12, 0.12), 2, rng)
		y += tall * rng.randf_range(1.45, 1.7)
		back -= rng.randf_range(0.15, 0.45)
	var mesh := ArrayMesh.new()
	b.add_smooth(mesh, look)
	return mesh


static func pillar_shape(radius: float, height: float) -> CylinderShape3D:
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	return shape
