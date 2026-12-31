extends RefCounted
## Shapes and materials that the dunes, the frost and the ember isle share. Not a biome itself.

const MeshBuilder = preload("res://scripts/world/world_mesh.gd")
const Props = preload("res://scripts/world/world_props.gd")
const Mats = preload("res://scripts/core/materials.gd")

const PLAIN := Color(1, 1, 1, 0)


# --- Materials --------------------------------------------------------------

## Stone of an isle: `look` has any of { albedo, tint, living, moss, cover, cover_tint, tiles, brightness }.
static func stone(isle: String, look: Dictionary) -> ShaderMaterial:
	var result := Props.material("prop_stone", isle)
	var name: String = look.get("albedo", "rock")
	result.set_shader_parameter("stone_albedo", Mats.texture(name, "albedo"))
	result.set_shader_parameter("stone_normal", Mats.texture(name, "normal"))
	result.set_shader_parameter("stone_tint", look["tint"])
	result.set_shader_parameter("living_color", look.get("living", 0.45))
	result.set_shader_parameter("moss_amount", look.get("moss", 0.5))
	result.set_shader_parameter("brightness", look.get("brightness", 1.35))
	result.set_shader_parameter("tiles", look.get("tiles", 0.55))
	if look.has("cover"): # sand, snow or ash lies on it instead of moss
		result.set_shader_parameter("moss_albedo", Mats.texture(look["cover"], "albedo"))
		result.set_shader_parameter("grass_albedo", Mats.texture(look["cover"], "albedo"))
		result.set_shader_parameter("cover_tint", look["cover_tint"])
	return result


static func ice(variant := "", snow := 0.55, deep := Color(0.07, 0.36, 0.62), pale := Color(0.66, 0.90, 0.99)) -> ShaderMaterial:
	var result := Props.material("prop_ice", variant)
	result.set_shader_parameter("ice_albedo", Mats.texture("ice", "albedo"))
	result.set_shader_parameter("ice_normal", Mats.texture("ice", "normal"))
	result.set_shader_parameter("snow_albedo", Mats.texture("snow", "albedo"))
	result.set_shader_parameter("snow", snow)
	result.set_shader_parameter("deep", deep)
	result.set_shader_parameter("pale", pale)
	return result


## Gives a mesh from world_props.gd another stone.
static func clad(mesh: ArrayMesh, material: Material) -> ArrayMesh:
	for i in mesh.get_surface_count():
		if mesh.surface_get_material(i) == Props.material("prop_stone"):
			mesh.surface_set_material(i, material)
	return mesh


static func smooth(b: MeshBuilder, material: Material, mesh: ArrayMesh = null) -> ArrayMesh:
	if mesh == null:
		mesh = ArrayMesh.new()
	b.add_smooth(mesh, material)
	return mesh


## For facets that have their own corners: their normals stay flat.
static func flat(b: MeshBuilder, material: Material) -> ArrayMesh:
	return raw(b, material)


static func bark(isle: String, tint: Color, grey: float) -> ShaderMaterial:
	var result := Props.material("foliage_bark", isle)
	result.set_shader_parameter("grey", grey)
	result.set_shader_parameter("bark_tint", tint)
	result.set_shader_parameter("moss_share", 0.0)
	return result


static func raw(b: MeshBuilder, material: Material, mesh: ArrayMesh = null) -> ArrayMesh:
	if mesh == null:
		mesh = ArrayMesh.new()
	b.add_raw(mesh, material)
	return mesh


static func plant(b: MeshBuilder) -> ArrayMesh:
	return raw(b, Props.material("foliage", "small"))


# --- Shapes -----------------------------------------------------------------

## A body turned around the y axis: `spot(turn, t)` gives the point for t from 0 (foot) to 1, `tone(t)` its colour.
static func lathe(b: MeshBuilder, sides: int, rows: int, spot: Callable, tone: Callable) -> void:
	var first := b.verts.size()
	for row in rows + 1:
		var t := float(row) / rows
		for i in sides:
			var turn := TAU * i / sides
			b.add(spot.call(turn, t), Vector3(cos(turn), 0, sin(turn)), tone.call(t), Vector2(float(i) / sides, t))
		if row > 0:
			b.join_loops(first + (row - 1) * sides, first + row * sides, sides)


## Like lathe, with flat faces and hard edges.
static func cut(b: MeshBuilder, sides: int, rows: int, spot: Callable, tone: Callable) -> void:
	for row in rows:
		var low := float(row) / rows
		var high := (row + 1.0) / rows
		for i in sides:
			var a := TAU * i / sides
			var c := TAU * ((i + 1) % sides) / sides
			var out := Vector3(cos(a + PI / sides), 0.2, sin(a + PI / sides))
			var p: Vector3 = spot.call(a, low)
			var q: Vector3 = spot.call(c, low)
			var r: Vector3 = spot.call(c, high)
			var s: Vector3 = spot.call(a, high)
			b.facet(p, q, r, out, tone.call(low), Vector2(0, low), Vector2(1, low), Vector2(1, high))
			b.facet(p, r, s, out, tone.call(low), Vector2(0, low), Vector2(1, high), Vector2(0, high))


## Flat blades of glass that stand in a fan.
static func fan(size: float, color: Color, rng_seed: int, count := 7) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var b := MeshBuilder.new()
	color.a = 1.0
	for i in count:
		var share := (i + 0.5) / count * 2.0 - 1.0
		var tall := size * (1.75 - absf(share) * 0.75) * rng.randf_range(0.82, 1.12)
		var wide := tall * rng.randf_range(0.13, 0.19)
		var thin := wide * 0.30
		var turn := Basis(Vector3.UP, rng.randf_range(-0.45, 0.45)) * Basis(Vector3.BACK, -share * 0.85 + rng.randf_range(-0.08, 0.08))
		var foot := Vector3(share * size * 0.35, -0.12, rng.randf_range(-0.22, 0.22) * size)
		var slant := rng.randf_range(-0.5, 0.5)
		var ring := [Vector2(-1, 0), Vector2(-0.55, 1), Vector2(0.55, 1), Vector2(1, 0), Vector2(0.55, -1), Vector2(-0.55, -1)]
		for k in 6:
			var p: Vector2 = ring[k]
			var q: Vector2 = ring[(k + 1) % 6]
			var top := func(v: Vector2) -> Vector3: return foot + turn * Vector3(v.x * wide * 0.94, tall * (0.80 + slant * v.x * 0.18), v.y * thin)
			var low := func(v: Vector2) -> Vector3: return foot + turn * Vector3(v.x * wide * 0.62, 0, v.y * thin * 0.8)
			var out := turn * Vector3(p.x + q.x, 0, (p.y + q.y) * 3.0)
			var tone := color.lightened(0.16) if k % 3 == 1 else color
			b.facet(low.call(p), low.call(q), top.call(q), out, tone, Vector2(0, 0), Vector2(1, 0), Vector2(1, 0.8))
			b.facet(low.call(p), top.call(q), top.call(p), out, tone, Vector2(0, 0), Vector2(1, 0.8), Vector2(0, 0.8))
			b.facet(top.call(p), top.call(q), foot + turn * Vector3(slant * wide * 0.5, tall, 0), out + turn * Vector3.UP, tone, Vector2(0, 0.8), Vector2(1, 0.8), Vector2(0.5, 1))
	return raw(b, Props.material("prop_crystal"))


## A stem that divides again and again. `tips` gets [place, direction] of each end.
static func branches(b: MeshBuilder, at: Vector3, way: Vector3, long: float, thick: float, levels: int, rng: RandomNumberGenerator, sides: int, tips: Array, spread := 0.75, color := Color.WHITE, lift := 0.25) -> void:
	var bend := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)) * 0.16
	var middle := at + way * long * 0.5 + bend * long
	var end := at + (way + Vector3.UP * lift * 0.4).normalized() * long
	b.tube(PackedVector3Array([at, middle, end]), PackedFloat32Array([thick, thick * 0.80, thick * (0.60 if levels > 0 else 0.15)]), sides, color, color, 1.0, 0.06)
	if levels <= 0:
		tips.append([end, (end - middle).normalized()])
		return
	var count := rng.randi_range(2, 3)
	var turn := rng.randf() * TAU
	for i in count:
		var angle := turn + TAU * i / count + rng.randf_range(-0.4, 0.4)
		var out := (way.cross(Vector3.RIGHT if absf(way.x) < 0.8 else Vector3.BACK).normalized()).rotated(way, angle)
		var next := (way + out * spread * rng.randf_range(0.7, 1.25) + Vector3.UP * lift).normalized()
		branches(b, end.lerp(middle, rng.randf_range(0.0, 0.35)), next, long * rng.randf_range(0.58, 0.82), thick * 0.60, levels - 1, rng, maxi(sides - 1, 3), tips, spread, color, lift)


static func post(radius: float, height: float) -> Array:
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	return [shape, Vector3(0, height * 0.5, 0)]


## near, far and distant versions of something that `make(detail)` builds; its body is the convex hull of the middle one.
static func versions(make: Callable, details: Array, contact: float, more := {}) -> Dictionary:
	var result := { "near": make.call(details[0]), "contact": contact }
	if details.size() > 1:
		result["far"] = make.call(details[1])
		result["shadow"] = result["far"]
	if details.size() > 2:
		result["distant"] = make.call(details[2])
	result.merge(more, true)
	if not result.has("shapes"):
		result["shapes"] = [[result.get("far", result["near"]).create_convex_shape(), Vector3.ZERO]]
	return result


## Rows of a tuft: narrow leaves that lean outwards.
static func tuft(count: int, tall: float, wide: float, low: Color, high: Color, lean: float, rng_seed: int) -> MeshBuilder:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var b := MeshBuilder.new()
	for i in count:
		var angle := i * 2.4 + rng.randf_range(-0.3, 0.3)
		var out := Vector3(cos(angle), 0, sin(angle))
		var way := (Vector3.UP + out * rng.randf_range(0.15, 1.0) * lean).normalized()
		b.leaf(out * rng.randf_range(0.01, 0.07), way, out, tall * rng.randf_range(0.6, 1.0), wide, low.lerp(high, rng.randf()), (Vector3.UP + out * 0.5).normalized(), 0.02, 0.9)
	return b
