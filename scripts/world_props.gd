extends RefCounted
## Meshes and materials for everything that stands on the islands. All functions are static
## and deterministic for a given generator, so world.gd builds a few variants and reuses them.

const MeshBuilder = preload("res://scripts/world_mesh.gd")
const Mats = preload("res://scripts/materials.gd")

const BARK := Color(0.45, 0.30, 0.45, 0.0) ## alpha is glow in foliage.gdshader, so plants use 0

static var _materials := {} ## and meshes that exist only once
static var _macro: ImageTexture


# --- Materials --------------------------------------------------------------

## Soft seamless noise for large-scale colour drift, shared by all world shaders.
static func macro_texture() -> ImageTexture:
	if _macro == null:
		var noise := FastNoiseLite.new()
		noise.seed = 7
		noise.frequency = 0.016
		noise.fractal_octaves = 4
		var image := noise.get_seamless_image(256, 256)
		image.generate_mipmaps()
		_macro = ImageTexture.create_from_image(image)
	return _macro


## Shared ShaderMaterial; `variant` separates materials that use the same shader.
## The leaves of a tree that the camera is in. Others do without, as discarding costs time.
static func open_leaves() -> ShaderMaterial:
	if not _materials.has("open leaves"):
		var result: ShaderMaterial = material("foliage").duplicate()
		var shader := Shader.new()
		shader.code = result.shader.code.replace("shader_type spatial;", "shader_type spatial;\n#define NEAR_CAMERA")
		result.shader = shader
		_materials["open leaves"] = result
	return _materials["open leaves"]


## The same mesh with materials that are only seen between two distances and melt into the next version there. Also
## `base` for the mesh it was made from.
static func melting(mesh: ArrayMesh, from: float, to: float) -> ArrayMesh:
	var key := [mesh, from, to]
	if _materials.has(key):
		return _materials[key]
	var result := ArrayMesh.new()
	for i in mesh.get_surface_count():
		var plain: ShaderMaterial = mesh.surface_get_material(i)
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, mesh.surface_get_arrays(i))
		if not plain.shader.code.contains("SEEN_RANGE"): # crystals: they have only one version
			result.surface_set_material(i, plain)
			continue
		var name := [plain, from, to]
		if not _materials.has(name):
			var soft: ShaderMaterial = plain.duplicate()
			if not _materials.has(plain.shader):
				var shader := Shader.new()
				shader.code = plain.shader.code.replace("shader_type spatial;", "shader_type spatial;\n#define SEEN_RANGE")
				_materials[plain.shader] = shader
			soft.shader = _materials[plain.shader]
			soft.set_shader_parameter("seen_between", Vector2(from if from > 0.0 else -1000.0, to))
			soft.set_shader_parameter("seen_blend", minf(maxf(from, to if to < 1000.0 else 0.0) * 0.16, 14.0))
			soft.set_meta("leaves", plain == _materials.get("foliage"))
			_materials[name] = soft
		result.surface_set_material(i, _materials[name])
	result.set_meta("base", mesh)
	_materials[key] = result
	return result


static func is_leaves(what: Material) -> bool:
	return what == _materials.get("foliage") or what != null and what.get_meta("leaves", false)


## The box around the leaves of a tree, without its trunk and roots.
static func leaf_box(mesh: Mesh) -> AABB:
	if not mesh.has_meta("leaf_box"):
		var points: PackedVector3Array = mesh.surface_get_arrays(1)[Mesh.ARRAY_VERTEX]
		var box := AABB(points[0], Vector3.ZERO)
		for point in points:
			box = box.expand(point)
		mesh.set_meta("leaf_box", box)
	return mesh.get_meta("leaf_box")


static func material(shader: String, variant := "") -> ShaderMaterial:
	var key := shader + variant
	if _materials.has(key):
		return _materials[key]
	var result := ShaderMaterial.new()
	result.shader = load("res://shaders/%s.gdshader" % shader)
	result.set_shader_parameter("macro_noise", macro_texture())
	match shader:
		"terrain":
			for layer in ["grass", "moss", "dirt", "rock"]:
				for map in ["albedo", "normal", "orm"]:
					result.set_shader_parameter("%s_%s" % [layer, map], Mats.texture(layer, map))
		"land", "land_deep":
			for layer in ["grass_albedo", "grass_normal", "moss_albedo", "dirt_albedo", "dirt_normal", "rock_albedo", "rock_normal"]:
				result.set_shader_parameter(layer, Mats.texture(layer.get_slice("_", 0), layer.get_slice("_", 1)))
		"grass":
			result.set_shader_parameter("grass_albedo", Mats.texture("grass", "albedo"))
			result.set_shader_parameter("moss_albedo", Mats.texture("moss", "albedo"))
		"foliage":
			if variant == "small":
				result.set_shader_parameter("fade_out", Vector2(20.0, 28.0))
			result.set_shader_parameter("leaf_albedo", Mats.texture("leaves", "albedo"))
		"foliage_bark":
			for map in ["albedo", "normal", "orm"]:
				result.set_shader_parameter("bark_" + map, Mats.texture("bark", map))
			result.set_shader_parameter("moss_albedo", Mats.texture("moss", "albedo"))
		"prop_crystal":
			result.set_shader_parameter("crystal_albedo", Mats.texture("crystal", "albedo"))
		"prop_stone":
			var carved := variant == "carved"
			for map in ["albedo", "normal", "orm"]:
				result.set_shader_parameter("stone_" + map, Mats.texture("stone_block" if carved else "rock", map))
			result.set_shader_parameter("moss_albedo", Mats.texture("moss", "albedo"))
			result.set_shader_parameter("grass_albedo", Mats.texture("grass", "albedo"))
			if carved:
				result.set_shader_parameter("moss_amount", 0.38)
				result.set_shader_parameter("tiles", 0.5)
				result.set_shader_parameter("brightness", 1.25)
				result.set_shader_parameter("stone_tint", Color(1.0, 0.96, 0.98))
			else:
				result.set_shader_parameter("stone_tint", Color(1.0, 0.95, 0.98))
				result.set_shader_parameter("living_color", 0.45)
	_materials[key] = result
	return result


# --- Trees ------------------------------------------------------------------

## look: { height, lean, spread, canopy (Color), light (Color), fruit (Color), seed }
## `detail` 1 is the close version; lower values use fewer, larger leaves. The version that
## only casts shadows has an `inset` canopy, so leaves never shadow themselves.
## Every version has to draw the same random numbers up to the crown, or a tree would change its shape with the distance.
## `outline` gets the crown as [middle, half size] pairs, for mass().
static func tree(look: Dictionary, detail: float, inset := 1.0, outline: Array = []) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = look["seed"]
	var mesh := ArrayMesh.new()
	var leaves := MeshBuilder.new()
	var wood := MeshBuilder.new() if detail > 0.2 else leaves # from afar all is one surface, which is drawn faster
	var bark := Color.WHITE if detail > 0.2 else BARK
	var height: float = look["height"]
	var lean: float = look["lean"]
	var spread: float = look["spread"]
	var near := detail > 0.6

	# Trunk: an S-curve that flares into the ground.
	var spine := PackedVector3Array()
	var radii := PackedFloat32Array()
	var steps := 10 if near else 5
	for i in steps + 1:
		var t := float(i) / steps
		spine.append(_trunk_point(t, height, lean))
		radii.append(lerpf(0.27, 0.12, pow(t, 0.8)) + 0.20 * exp(-t * 10.0))
	wood.tube(spine, radii, 10 if near else 6, bark, bark, 2.0, 0.09)
	var twist := rng.randf() * TAU
	for i in 5:
		var angle := twist + TAU * i / 5.0 + rng.randf_range(-0.25, 0.25)
		var out := Vector3(cos(angle), 0.0, sin(angle))
		var side := Vector3(-out.z, 0.0, out.x) * rng.randf_range(-0.22, 0.22)
		var reach := rng.randf_range(0.75, 1.15)
		if detail < 0.2:
			continue
		wood.tube(PackedVector3Array([out * 0.10 + Vector3.UP * 0.42, out * 0.30 + Vector3.UP * 0.16,
				out * 0.58 * reach + side + Vector3.UP * 0.05, out * reach + side * 2.2 + Vector3.DOWN * 0.14]),
				PackedFloat32Array([0.13, 0.12, 0.085, 0.03]), 6 if near else 4, bark, bark, 1.0, 0.05)

	# Canopy pads: one crown and several lower ones, each held by a branch.
	var top := _trunk_point(1.0, height, lean)
	var pads: Array[Array] = [
		[top + Vector3(0.0, 0.28, 0.0), Vector3(1.15, 0.58, 1.15) * spread],
		[top + Vector3(rng.randf_range(-0.2, 0.2), 0.78, rng.randf_range(-0.2, 0.2)) * spread, Vector3(0.74, 0.44, 0.74) * spread],
	]
	for i in 4:
		var angle := twist + TAU * i / 4.0 + rng.randf_range(-0.35, 0.35)
		var start := _trunk_point(rng.randf_range(0.55, 0.8), height, lean)
		var out := Vector3(cos(angle), 0.0, sin(angle))
		var end := top + out * rng.randf_range(0.85, 1.2) * spread + Vector3.DOWN * rng.randf_range(-0.05, 0.6) * spread
		var size := rng.randf_range(0.6, 0.85) * spread
		pads.append([end + Vector3.UP * 0.1, Vector3(size, size * 0.56, size)])
		var middle := start.lerp(end, 0.55) + Vector3.DOWN * 0.12 + out * 0.1
		wood.tube(PackedVector3Array([start, start.lerp(middle, 0.5) + out * 0.05, middle, end]),
				PackedFloat32Array([0.10, 0.085, 0.06, 0.03]), 6 if near else 4, bark, bark, 1.0)

	var canopy: Color = look["canopy"]
	var light: Color = look["light"]
	canopy.a = 0.0 # leaves do not glow
	light.a = 0.0
	var dark := canopy.darkened(0.34)
	outline.append_array(pads.duplicate(true))
	for pad in pads:
		pad[1] *= inset
		_leaf_pad(leaves, pad, pads, dark, canopy, light, detail, rng)

	# Glowing fruit on thin stems below the outer pads.
	var fruit: Color = look["fruit"]
	rng.seed = look["seed"] + 5000 # the leaves have used different amounts of numbers
	for i in 8 if detail > 0.2 else 0:
		var pad: Array = pads[2 + i % 4]
		var angle := rng.randf() * TAU
		var size: Vector3 = pad[1]
		var from: Vector3 = pad[0] + Vector3(cos(angle) * size.x * 0.62, -size.y * 0.55, sin(angle) * size.z * 0.62)
		var drop := rng.randf_range(0.18, 0.42)
		var r := rng.randf_range(0.065, 0.10)
		leaves.tube(PackedVector3Array([from, from + Vector3.DOWN * drop]), PackedFloat32Array([0.012, 0.008]), 3, BARK, BARK)
		fruit.a = 0.85
		leaves.ball(from + Vector3.DOWN * (drop + r), Vector3(r, r * 1.35, r), 7 if near else 4, 10 if near else 5, fruit.lightened(0.15), fruit)

	if wood != leaves:
		wood.add_smooth(mesh, material("foliage_bark"), true)
	leaves.add_raw(mesh, material("foliage"))
	return mesh


## A slender conifer: rings of drooping boughs that get shorter towards the tip.
static func pine(height: float, rng_seed: int, detail: float, inset := 1.0) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var mesh := ArrayMesh.new()
	var wood := MeshBuilder.new()
	var leaves := MeshBuilder.new()
	var bend := rng.randf_range(-0.25, 0.25)
	wood.tube(PackedVector3Array([Vector3(0, -0.3, 0), Vector3(0, 0.3, 0), Vector3(bend, height * 0.5, 0), Vector3(bend * 0.6, height * 0.96, 0)]),
			PackedFloat32Array([0.38, 0.24, 0.15, 0.03]), 8 if detail > 0.6 else 5, Color.WHITE, Color.WHITE, 2.0, 0.05)
	var rings := int(lerpf(6.0, 13.0, sqrt(detail)))
	var dark := Color(0.05, 0.22, 0.20, 0.0)
	var light := Color(0.20, 0.52, 0.38, 0.0)
	for ring in rings:
		var t := (ring + 0.2) / rings
		var y := lerpf(height * 0.17, height * 0.97, t)
		var wide := lerpf(height * 0.25, 0.22, pow(t, 0.85)) * inset
		var count := int(lerpf(9.0, 5.0, t) * lerpf(0.75, 1.7, detail))
		var turn := rng.randf() * TAU
		for i in count:
			var angle := turn + TAU * i / count + rng.randf_range(-0.2, 0.2)
			var out := Vector3(cos(angle), 0, sin(angle))
			var droop := rng.randf_range(0.30, 0.52) * (1.15 - t * 0.6)
			var along := (out + Vector3.DOWN * droop).normalized()
			var up := (Vector3.UP + out * droop).normalized()
			var long := wide * rng.randf_range(0.85, 1.12)
			var from := Vector3(lerpf(0.0, bend, minf(t * 2.0, 1.0)), y, 0) + out * 0.05
			var tone := dark.lerp(light, clampf(t * 0.55 + rng.randf_range(0.05, 0.4), 0.0, 1.0))
			var width := long * (0.42 if detail > 0.6 else 0.60 if detail > 0.2 else 0.85)
			leaves.leaf(from, along, up, long, width, tone, (up + out * 0.8).normalized(), 0.010, lerpf(0.6, 1.0, t))
			if detail > 0.6: # smaller sprays on both sides
				for side: float in [-1.0, 1.0]:
					var way := (along + out.cross(Vector3.UP) * side * 0.75).normalized()
					leaves.leaf(from + along * long * 0.40, way, up, long * 0.5, width * 0.6, tone.lightened(0.06), (up + way * 0.5).normalized(), 0.012, lerpf(0.65, 1.0, t))
	leaves.leaf(Vector3(bend * 0.6, height * 0.9, 0), Vector3.UP, Vector3.BACK, height * 0.14, 0.2, light, Vector3.UP, 0.01, 1.0)
	wood.add_smooth(mesh, material("foliage_bark"), true)
	leaves.add_raw(mesh, material("foliage"))
	return mesh


## Layered rock for the steps of cliffs, about 6 m wide and 4.5 m high: flat, angular slabs that lie on each other. It
## looks towards +z.
static func cliff(rng_seed: int, detail: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var b := MeshBuilder.new()
	var y := -1.6
	var back := 0.0
	for layer in 4:
		var tall := rng.randf_range(0.65, 1.0)
		var wide := rng.randf_range(2.5, 3.4) * (1.0 - layer * 0.07)
		_slab(b, Vector3(rng.randf_range(-0.6, 0.6), y + tall, back + rng.randf_range(-0.3, 0.3)), Vector3(wide, tall, rng.randf_range(1.5, 2.0)), rng.randf_range(-0.12, 0.12), detail, rng)
		y += tall * rng.randf_range(1.45, 1.7)
		back -= rng.randf_range(0.15, 0.45)
	for i in 2: # broken off
		_slab(b, Vector3(rng.randf_range(-2.6, 2.6), -0.3, rng.randf_range(1.4, 2.4)), Vector3(rng.randf_range(0.5, 0.9), rng.randf_range(0.35, 0.6), rng.randf_range(0.5, 0.8)), rng.randf() * TAU, maxi(detail / 2, 3), rng)
	var mesh := ArrayMesh.new()
	b.add_smooth(mesh, material("prop_stone"))
	return mesh


## A block with worn edges whose sides are cut in different directions.
static func _slab(b: MeshBuilder, center: Vector3, size: Vector3, turn: float, detail: int, rng: RandomNumberGenerator) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = rng.randi()
	noise.frequency = 0.9
	noise.fractal_octaves = 3
	var cuts: Array[Plane] = []
	for i in 6:
		var angle := rng.randf() * TAU
		cuts.append(Plane(Vector3(cos(angle), rng.randf_range(-0.15, 0.3), sin(angle)).normalized(), rng.randf_range(0.78, 1.0)))
	var basis := Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, rng.randf_range(-0.07, 0.07))
	var shape := func(unit: Vector3) -> Vector3:
		var box := unit / maxf(absf(unit.x), maxf(absf(unit.y), absf(unit.z)))
		var p := box.lerp(unit * 1.15, 0.24)
		for cut in cuts:
			var over := p.dot(cut.normal) - cut.d
			if over > 0.0:
				p -= cut.normal * over * 0.92
		p *= 1.0 + noise.get_noise_3dv(unit * 2.2) * 0.16 + noise.get_noise_3dv(unit * 6.0 + Vector3.ONE * 7.0) * 0.05
		return center + basis * (p * size)
	var shade := rng.randf_range(0.86, 1.10)
	b.cube_ball(detail, shape, Color(shade, shade * rng.randf_range(0.96, 1.0), shade, 0.0))


## The outline of a tree for the far distance: a stem and its crown in simple shapes. `pads` are [middle, half size]; with
## `cone` they stand on their widest place. The colours are those that all leaves together have from afar.
static func mass(top: Vector3, pads: Array, canopy: Color, light: Color, stem := 0.3, cone := false) -> ArrayMesh:
	const SIDES := 6
	var b := MeshBuilder.new()
	b.tube(PackedVector3Array([Vector3.ZERO, top]), PackedFloat32Array([stem, stem * 0.5]), 3, BARK, BARK)
	canopy.a = 0.0
	light.a = 0.0
	for pad: Array in pads:
		var middle: Vector3 = pad[0]
		var size: Vector3 = pad[1] * (Vector3.ONE if cone else Vector3(1.10, 1.30, 1.10))
		var first := b.verts.size()
		b.add(middle + Vector3.UP * size.y, Vector3.UP, canopy.lerp(light, 0.20), Vector2(0.25, 0.7))
		b.add(middle + Vector3.DOWN * size.y * (0.12 if cone else 0.8), Vector3.DOWN, canopy.darkened(0.55), Vector2(0.25, 0.4), Vector2(0.0, 0.7))
		for ring in 1 if cone else 2: # the rim, and above it a smaller ring that rounds the top
			for i in SIDES:
				var angle := TAU * (i + ring * 0.5) / SIDES
				var out := Vector3(cos(angle), 0, sin(angle))
				var at := middle + out * size * (0.98 if ring == 0 else 0.68) + Vector3.UP * size.y * (0.0 if ring == 0 else 0.70)
				b.add(at, (out + Vector3.UP * (0.45 if ring == 0 else 1.6)).normalized(), canopy.darkened(0.42) if ring == 0 else canopy.darkened(0.08), Vector2(0.25, 0.6), Vector2(0.0, 0.92))
		for i in SIDES:
			var j := (i + 1) % SIDES
			b.indices.append_array([first + 1, first + 2 + j, first + 2 + i])
			if cone:
				b.indices.append_array([first + 2 + i, first + 2 + j, first])
			else:
				b.indices.append_array([first + 2 + i, first + 2 + j, first + 8 + i, first + 2 + j, first + 8 + j, first + 8 + i, first + 8 + i, first + 8 + j, first])
	var mesh := ArrayMesh.new()
	b.add_raw(mesh, material("foliage"))
	return mesh


## A very old tree: a stem with roots like walls and a wide, layered crown. About 17 m high.
static func giant(rng_seed: int, detail: float, inset := 1.0, outline: Array = []) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var near := detail > 0.6
	var mesh := ArrayMesh.new()
	var wood := MeshBuilder.new()
	var leaves := MeshBuilder.new()
	var bend := Vector3(rng.randf_range(-1.0, 1.0), 0, rng.randf_range(-1.0, 1.0))
	var spine := PackedVector3Array()
	var radii := PackedFloat32Array()
	for i in 9 if near else 5:
		var t := i / (8.0 if near else 4.0)
		spine.append(bend * sin(t * 2.6) + Vector3.UP * (t * 12.0 - 0.6))
		radii.append(lerpf(1.25, 0.45, pow(t, 0.7)) + 0.9 * exp(-t * 9.0))
	wood.tube(spine, radii, 14 if near else 7, Color.WHITE, Color.WHITE, 3.0, 0.12)
	var twist := rng.randf() * TAU
	for i in 7:
		var angle := twist + TAU * i / 7.0 + rng.randf_range(-0.25, 0.25)
		var out := Vector3(cos(angle), 0, sin(angle))
		var side := out.cross(Vector3.UP) * rng.randf_range(-1.2, 1.2)
		var long := rng.randf_range(3.0, 5.2)
		wood.tube(PackedVector3Array([out * 0.5 + Vector3.UP * 2.8, out * 1.5 + Vector3.UP * 1.1 + side * 0.2, out * long * 0.65 + Vector3.UP * 0.30 + side * 0.7, out * long + Vector3.DOWN * 0.5 + side]),
				PackedFloat32Array([0.5, 0.46, 0.30, 0.12]), 7 if near else 4, Color.WHITE, Color.WHITE, 2.0, 0.08)
	var pads: Array[Array] = []
	var top := spine[-1]
	pads.append([top + Vector3.UP * 2.2, Vector3(3.4, 1.5, 3.4) * inset])
	for i in 7:
		var angle := twist + TAU * i / 7.0 + rng.randf_range(-0.3, 0.3)
		var out := Vector3(cos(angle), 0, sin(angle))
		var from := spine[-1].lerp(spine[-3 if near else -2], rng.randf_range(0.2, 0.9))
		var to := from + out * rng.randf_range(3.2, 5.4) + Vector3.UP * rng.randf_range(0.6, 2.4)
		wood.tube(PackedVector3Array([from, from.lerp(to, 0.5) + Vector3.DOWN * 0.2, to]), PackedFloat32Array([0.36, 0.24, 0.10]), 6 if near else 3, Color.WHITE, Color.WHITE, 2.0, 0.05)
		var size := rng.randf_range(2.0, 2.9) * inset
		pads.append([to + Vector3.UP * 0.4, Vector3(size, size * 0.48, size)])
	var tints := giant_colors(rng_seed)
	outline.append_array(pads.duplicate(true))
	for pad in pads:
		_leaf_pad(leaves, pad, pads, (tints[0] as Color).darkened(0.4), tints[0], tints[1], detail * 0.4, rng)
	wood.add_smooth(mesh, material("foliage_bark"), true)
	leaves.add_raw(mesh, material("foliage"))
	return mesh


static func giant_colors(rng_seed: int) -> Array:
	return [[Color(0.10, 0.36, 0.30), Color(0.38, 0.74, 0.50)], [Color(0.16, 0.42, 0.22), Color(0.62, 0.82, 0.40)], [Color(0.50, 0.26, 0.56), Color(0.92, 0.62, 0.86)]][rng_seed % 3]


## A root that rises from the ground in an arch, high enough to walk below. It lies along x.
static func root(rng_seed: int, detail: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var wood := MeshBuilder.new()
	for strand in 3:
		var spine := PackedVector3Array()
		var radii := PackedFloat32Array()
		var wide := rng.randf_range(4.6, 6.0)
		var high := rng.randf_range(3.2, 4.4) - strand * 0.6
		var off := (strand - 1) * 0.9
		for i in detail + 1:
			var t := float(i) / detail
			spine.append(Vector3(lerpf(-wide, wide, t), sin(t * PI) * high - 0.7, off * cos(t * 5.0 + strand) + sin(t * 7.0 + strand * 2.0) * 0.5))
			radii.append((0.62 - strand * 0.14) * (0.65 + 0.35 * cos((t - 0.35) * 3.0)))
		wood.tube(spine, radii, 9 if detail > 8 else 5, Color.WHITE, Color.WHITE, 2.0, 0.10)
	var mesh := ArrayMesh.new()
	wood.add_smooth(mesh, material("foliage_bark"), true)
	return mesh


## A tree of the wetlands whose long shoots hang down to the water.
static func willow(rng_seed: int, detail: float, inset := 1.0, outline: Array = []) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var near := detail > 0.6
	var mesh := ArrayMesh.new()
	var wood := MeshBuilder.new()
	var leaves := MeshBuilder.new()
	var lean := rng.randf_range(-0.9, 0.9)
	wood.tube(PackedVector3Array([Vector3(0, -0.4, 0), Vector3(lean * 0.3, 1.2, 0.1), Vector3(lean, 2.9, 0), Vector3(lean * 0.8, 4.2, 0)]), PackedFloat32Array([0.62, 0.36, 0.28, 0.12]), 9 if near else 5, Color.WHITE, Color.WHITE, 2.0, 0.08)
	var dark: Color = willow_colors(rng_seed)[0]
	var light: Color = willow_colors(rng_seed)[1]
	var top := Vector3(lean * 0.8, 4.1, 0)
	outline.append([top + Vector3.UP * 0.35, Vector3(2.0, 0.55, 2.0)])
	const BOUGHS := 9
	for i in BOUGHS:
		rng.seed = rng_seed * 100 + i # the same boughs, however many shoots hang from them
		var angle := TAU * i / BOUGHS + rng.randf_range(-0.25, 0.25)
		var out := Vector3(cos(angle), 0, sin(angle))
		var reach := rng.randf_range(1.6, 2.6) * inset
		var tip := top + out * reach + Vector3.UP * rng.randf_range(0.2, 0.7)
		if i % 2 == 0:
			outline.append([top.lerp(tip, 0.78) + Vector3.DOWN * 0.75, Vector3(0.75, 1.15, 0.75)])
		if near:
			wood.tube(PackedVector3Array([top + Vector3.DOWN * 0.7, top.lerp(tip, 0.6) + Vector3.UP * 0.3, tip]), PackedFloat32Array([0.13, 0.08, 0.03]), 5, Color.WHITE, Color.WHITE, 2.0, 0.0)
		var shoots := int(lerpf(4.5, 11.0, detail))
		for k in shoots:
			var t := rng.randf_range(0.25, 1.05)
			var foot := top.lerp(tip, t) + Vector3(rng.randf_range(-0.5, 0.5), rng.randf_range(0.1, 0.4), rng.randf_range(-0.5, 0.5))
			var long := rng.randf_range(1.5, 3.1) * lerpf(0.75, 1.0, t)
			var way := (Vector3.DOWN + out * rng.randf_range(0.05, 0.3)).normalized()
			leaves.leaf(foot, way, out, long, long * lerpf(0.42, 0.20, detail), dark.lerp(light, rng.randf_range(0.15, 0.95)), (out + Vector3.UP * 0.7).normalized(), 0.05, rng.randf_range(0.65, 1.0))
		var cap := int(lerpf(4.0, 12.0, detail))
		for k in cap:
			var turn := rng.randf() * TAU
			var way := Vector3(cos(turn), rng.randf_range(-0.3, 0.3), sin(turn)).normalized()
			leaves.leaf(top.lerp(tip, rng.randf()) + Vector3.UP * rng.randf_range(0.2, 0.7), way, Vector3.UP, 1.0, lerpf(0.9, 0.5, detail), dark.lerp(light, rng.randf_range(0.4, 1.0)), Vector3.UP, 0.02, 1.0)
	wood.add_smooth(mesh, material("foliage_bark"), true)
	leaves.add_raw(mesh, material("foliage"))
	return mesh


static func willow_colors(rng_seed: int) -> Array[Color]:
	return [Color(0.14, 0.34, 0.26, 0.0), Color(0.58, 0.80, 0.52, 0.0) if rng_seed % 2 == 0 else Color(0.66, 0.62, 0.92, 0.0)]


## A sharp rock that leans with the wind, with smaller ones at its foot. About 11 m high.
static func needle(rng_seed: int, detail: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var b := MeshBuilder.new()
	for i in 4:
		var tall: float = [11.0, 7.0, 4.6, 3.2][i] * rng.randf_range(0.85, 1.1)
		var wide := tall * rng.randf_range(0.13, 0.17)
		var angle := rng.randf() * TAU
		var foot := Vector3.ZERO if i == 0 else Vector3(cos(angle), 0, sin(angle)) * rng.randf_range(1.0, 2.3)
		var noise := FastNoiseLite.new()
		noise.seed = rng.randi()
		noise.frequency = 0.8
		var cuts: Array[Plane] = []
		for k in 5:
			var turn := rng.randf() * TAU
			cuts.append(Plane(Vector3(cos(turn), rng.randf_range(0.0, 0.2), sin(turn)).normalized(), rng.randf_range(0.62, 0.9)))
		var shape := func(unit: Vector3) -> Vector3:
			var up := unit.y * 0.5 + 0.5
			var p := unit * Vector3(1.0, 1.0, 1.0)
			for cut in cuts:
				var over := p.dot(cut.normal) - cut.d
				if over > 0.0:
					p -= cut.normal * over * 0.95
			p *= 1.0 + noise.get_noise_3dv(unit * 2.4) * 0.22
			var slim := lerpf(1.35, 0.10, pow(clampf(up, 0.0, 1.0), 0.9))
			return foot + Vector3(p.x * wide * slim + up * up * tall * 0.30, up * tall - 1.4, p.z * wide * slim)
		var shade := rng.randf_range(0.85, 1.05)
		b.cube_ball(maxi(detail - i, 3), shape, Color(shade, shade, shade, 0.0))
	var mesh := ArrayMesh.new()
	b.add_smooth(mesh, material("prop_stone"))
	return mesh


## An old footbridge of planks between stone ends, 10 m long. It lies along z, its deck at y = 0.
static func footbridge(rng_seed: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var b: RefCounted = load("res://scripts/part_builder.gd").new(rng_seed)
	for side: float in [-1.0, 1.0]:
		b.box("beam", Vector3(side * 1.0, -0.14, 0), Vector3(0.24, 0.30, 9.6), 0.03)
		for i in 4:
			var z := -4.2 + i * 2.8
			b.box("beam", Vector3(side * 1.18, 0.36, z), Vector3(0.18, 1.15, 0.18), 0.03)
		b.box("beam", Vector3(side * 1.18, 0.86, 0), Vector3(0.12, 0.12, 9.0), 0.02)
		for end: float in [-1.0, 1.0]:
			b.box("ashlar", Vector3(side * 1.2, 0.05, end * 4.95), Vector3(0.62, 1.3, 0.7), 0.06, Basis(Vector3.UP, rng.randf_range(-0.1, 0.1)))
	for i in 27:
		var z := -4.68 + i * 0.36
		b.box("plank", Vector3(rng.randf_range(-0.05, 0.05), 0.0 + rng.randf_range(-0.012, 0.012), z), Vector3(2.35 + rng.randf_range(-0.1, 0.12), 0.09, 0.335), 0.015, Basis(Vector3.UP, rng.randf_range(-0.02, 0.02)))
	return b.mesh()


## Tall stalks with brown heads, for the edge of the water.
static func reed() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var b := MeshBuilder.new()
	for i in 9:
		var angle := i * 2.4
		var foot := Vector3(cos(angle), 0, sin(angle)) * rng.randf_range(0.02, 0.26)
		var out := foot.normalized()
		var tall := rng.randf_range(0.8, 1.5)
		var green := Color(0.20, 0.42, 0.26, 0.0).lerp(Color(0.52, 0.68, 0.34, 0.0), rng.randf())
		b.leaf(foot, (Vector3.UP + out * rng.randf_range(0.05, 0.35)).normalized(), out, tall, 0.09, green, (Vector3.UP + out).normalized(), 0.03, 0.9)
		if i % 3 == 0:
			var head := foot + (Vector3.UP + out * 0.08) * tall * 1.02
			b.tube(PackedVector3Array([foot, head]), PackedFloat32Array([0.012, 0.012]), 3, green, green)
			b.tube(PackedVector3Array([head, head + Vector3.UP * 0.24]), PackedFloat32Array([0.035, 0.028]), 5, Color(0.40, 0.24, 0.16, 0.0), Color(0.30, 0.17, 0.12, 0.0))
	return _plant(b)


## Round leaves that lie on the water, with a flower that glows a little.
static func lily() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 78
	var b := MeshBuilder.new()
	for i in 3:
		var angle := i * 2.2
		var middle := Vector3(cos(angle), 0, sin(angle)) * 0.24 * i
		var size := rng.randf_range(0.20, 0.30)
		var green := Color(0.14, 0.44, 0.34, 0.0).lerp(Color(0.30, 0.60, 0.36, 0.0), rng.randf())
		var first := b.verts.size()
		b.add(middle + Vector3.UP * 0.005, Vector3.UP, green.darkened(0.25), Vector2(0.5, 0.0))
		for k in 10: # with a notch
			var turn := angle + 0.25 + (TAU - 0.5) * k / 9.0
			b.add(middle + Vector3(cos(turn) * size, 0.012, sin(turn) * size), Vector3.UP, green, Vector2(0.5, 0.0))
			if k > 0:
				b.indices.append_array([first, first + k, first + k + 1])
	for k in 7:
		var turn := TAU * k / 7.0
		var out := Vector3(cos(turn), 0, sin(turn))
		b.leaf(Vector3(0, 0.03, 0) + out * 0.02, (out + Vector3.UP * 0.9).normalized(), Vector3.UP, 0.15, 0.07, Color(0.92, 0.74, 1.0, 0.35), (out + Vector3.UP).normalized(), 0.0, 1.0)
	return _plant(b)


static func _trunk_point(t: float, height: float, lean: float) -> Vector3:
	return Vector3(lean * (sin(t * PI * 0.85) + 0.12 * sin(t * 9.0)), t * (height + 0.3) - 0.3, lean * 0.45 * sin(t * TAU * 0.7))


## A dark core covered with overlapping leaves that point outwards and droop at the edge.
static func _leaf_pad(b: MeshBuilder, pad: Array, pads: Array[Array], dark: Color, canopy: Color, light: Color, detail: float, rng: RandomNumberGenerator) -> void:
	var center: Vector3 = pad[0]
	var size: Vector3 = pad[1]
	b.ball(center, size * 0.86, 6 if detail > 0.13 else 4, 10 if detail > 0.13 else 7, canopy.darkened(0.25), dark.darkened(0.15), 0.68)
	var leaf_scale := 1.0 / sqrt(detail)
	var count := int(size.x * size.x * 240.0 * detail)
	var turn := rng.randf() * TAU
	for i in count:
		var y := 1.0 - 2.0 * (i + 0.5) / count
		var flat := sqrt(1.0 - y * y)
		var angle := turn + i * 2.399963 + rng.randf_range(-0.2, 0.2)
		var unit := Vector3(cos(angle) * flat, y, sin(angle) * flat)
		if y < -0.45 and i % 2 == 0:
			continue # sparse underneath
		var at := center + unit * size * rng.randf_range(0.80, 0.97)
		var hidden := false
		for other in pads:
			if other != pad and ((at - other[0]) / other[1]).length_squared() < 0.72:
				hidden = true
				break
		if hidden:
			continue
		var normal := (unit / size).normalized()
		var spin := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.6, 0.2), rng.randf_range(-1, 1))
		var along := Vector3(unit.x, -0.35 - 0.25 * flat, unit.z) + spin * 0.55
		along = (along - normal * along.dot(normal)).normalized()
		var lift := rng.randf_range(0.18, 0.62)
		var direction := (along + normal * lift).normalized()
		var up := (normal - along * lift).normalized()
		var bright := clampf(y * 0.5 + 0.5 + rng.randf_range(-0.22, 0.22), 0.0, 1.0)
		var color := dark.lerp(canopy, smoothstep(0.0, 0.6, bright)).lerp(light, smoothstep(0.6, 1.0, bright) * 0.8)
		var shade := (normal * 0.75 + up * 0.35 + Vector3.UP * 0.15).normalized()
		b.leaf(at, direction, up, rng.randf_range(0.20, 0.31) * leaf_scale, rng.randf_range(0.14, 0.20) * leaf_scale,
				color, shade, 0.012, lerpf(0.6, 1.0, bright))


# --- Stone ------------------------------------------------------------------

## Weathered boulder: a noisy ball with a few softened cut planes, plus smaller companions.
static func boulder(size: float, rng_seed: int, detail := 8, companions := 2) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var b := MeshBuilder.new()
	_stone(b, Vector3(0.0, 0.42, 0.0) * size, Vector3(0.95, 0.80, 0.86) * size, detail, rng)
	var angle := rng.randf() * TAU
	for i in companions:
		angle += rng.randf_range(1.4, 2.6)
		var small := rng.randf_range(0.28, 0.48) * size
		_stone(b, Vector3(cos(angle) * 0.92 * size, small * 0.38, sin(angle) * 0.85 * size),
				Vector3(small * 1.15, small * 0.85, small), maxi(detail - 4, 4), rng)
	var mesh := ArrayMesh.new()
	b.add_smooth(mesh, material("prop_stone"))
	return mesh


## A round room of leaning stones with a roof, `room` metres from its middle to the wall. It is open
## towards +z. `ground` gives the height of the ground at x, z.
static func cave(room: float, rng_seed: int, ground: Callable) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var b := MeshBuilder.new()
	const WALLS := 11
	for i in WALLS:
		var angle := PI * 0.5 + 0.62 + (TAU - 1.24) * i / (WALLS - 1) # leaves the door free
		var out := Vector3(cos(angle), 0, sin(angle))
		var at := out * (room + 1.15)
		var tall := room * rng.randf_range(0.98, 1.10)
		at.y = ground.call(at.x, at.z) + tall * 0.42
		_stone(b, at, Vector3(1.9, tall, 1.9), 8, rng)
	var top: float = ground.call(0.0, 0.0) + room * 1.18
	for i in 6: # the roof: flat stones that lean on the walls and on each other
		var angle := i * TAU / 6.0 + 0.3
		_stone(b, Vector3(cos(angle) * room * 0.74, top + rng.randf_range(-0.1, 0.25), sin(angle) * room * 0.74), Vector3(room * 0.78, 1.0, room * 0.78), 8, rng)
	_stone(b, Vector3(0, top + 0.75, 0), Vector3(room * 0.7, 1.0, room * 0.7), 8, rng)
	var mesh := ArrayMesh.new()
	b.add_smooth(mesh, material("prop_stone"))
	return mesh


static func _stone(b: MeshBuilder, center: Vector3, size: Vector3, detail: int, rng: RandomNumberGenerator) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = rng.randi()
	noise.frequency = 0.75
	noise.fractal_octaves = 3
	noise.fractal_gain = 0.42
	var cuts: Array[Plane] = []
	for i in 7:
		var normal := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.35, 1.0), rng.randf_range(-1, 1)).normalized()
		cuts.append(Plane(normal, rng.randf_range(0.62, 0.86)))
	var shape := func(unit: Vector3) -> Vector3:
		var r := 1.0 + noise.get_noise_3dv(unit * 1.6) * 0.42
		for cut in cuts:
			var reach := unit.dot(cut.normal)
			if reach > 0.05:
				# Smooth minimum of the ball and the plane keeps the edges rounded.
				var limit := cut.d / reach
				var h := clampf(0.5 + 0.5 * (r - limit) / 0.16, 0.0, 1.0)
				r = lerpf(r, limit, h) - 0.16 * h * (1.0 - h)
		r += noise.get_noise_3dv(unit * 5.0 + Vector3.ONE * 9.0) * 0.06
		return center + unit * r * size
	var shade := rng.randf_range(0.9, 1.08)
	b.cube_ball(detail, shape, Color(shade, shade, shade, 0.0))


static func pebbles(rng_seed: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var b := MeshBuilder.new()
	for i in 3:
		var r := rng.randf_range(0.05, 0.14)
		var angle := rng.randf() * TAU
		var away := rng.randf_range(0.05, 0.35)
		_stone(b, Vector3(cos(angle) * away, r * 0.3, sin(angle) * away), Vector3(r * 1.25, r * 0.75, r), 2, rng)
	var mesh := ArrayMesh.new()
	b.add_smooth(mesh, material("prop_stone"))
	return mesh


# --- Crystal ----------------------------------------------------------------

## Cluster of six-sided crystals with cut tips, growing out of a small rock.
static func crystals(size: float, color: Color, rng_seed: int, with_rock := true) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var b := MeshBuilder.new()
	var turn := rng.randf() * TAU
	_crystal(b, Vector3(0, -0.1, 0), Vector3(rng.randf_range(-0.1, 0.1), 1.0, rng.randf_range(-0.1, 0.1)), 1.75 * size, 0.27 * size, color, rng)
	for i in 5:
		var angle := turn + TAU * i / 5.0 + rng.randf_range(-0.35, 0.35)
		var out := Vector3(cos(angle), 0.0, sin(angle))
		var tall := rng.randf_range(0.65, 1.2) * size
		_crystal(b, out * rng.randf_range(0.22, 0.34) * size + Vector3.DOWN * 0.1, out * rng.randf_range(0.3, 0.7) + Vector3.UP, tall, tall * rng.randf_range(0.15, 0.2), color, rng)
	for i in 6:
		var angle := rng.randf() * TAU
		var out := Vector3(cos(angle), 0.0, sin(angle))
		var tall := rng.randf_range(0.22, 0.45) * size
		_crystal(b, out * rng.randf_range(0.45, 0.72) * size + Vector3.DOWN * 0.05, out * rng.randf_range(0.4, 1.0) + Vector3.UP, tall, tall * 0.2, color.lightened(0.1), rng)
	var mesh := ArrayMesh.new()
	b.add_raw(mesh, material("prop_crystal"))
	if with_rock:
		var rock := MeshBuilder.new()
		_stone(rock, Vector3(0.0, -0.02, 0.0), Vector3(0.68, 0.24, 0.62) * size, 6, rng)
		_stone(rock, Vector3(cos(turn), 0.0, sin(turn)) * 0.55 * size, Vector3(0.32, 0.2, 0.28) * size, 4, rng)
		rock.add_smooth(mesh, material("prop_stone"))
	return mesh


static func _crystal(b: MeshBuilder, foot: Vector3, direction: Vector3, length: float, radius: float, color: Color, rng: RandomNumberGenerator) -> void:
	const SIDES := 6
	var axis := direction.normalized()
	var side := axis.cross(Vector3.FORWARD).normalized()
	var other := axis.cross(side)
	var turn := rng.randf() * TAU
	var low := PackedVector3Array()
	var high := PackedVector3Array()
	var shoulder := PackedFloat32Array()
	for i in SIDES:
		var angle := turn + TAU * (i + rng.randf_range(-0.16, 0.16)) / SIDES
		var out := side * cos(angle) + other * sin(angle)
		var top := rng.randf_range(0.66, 0.86)
		shoulder.append(top)
		low.append(foot + out * radius * 0.78)
		high.append(foot + axis * length * top + out * radius * rng.randf_range(0.94, 1.08))
	var tip := foot + axis * length + (side * rng.randf_range(-0.35, 0.35) + other * rng.randf_range(-0.35, 0.35)) * radius
	color.a = 1.0
	for i in SIDES:
		var j := (i + 1) % SIDES
		var out := (low[i] + low[j]) * 0.5 - foot
		b.facet(low[i], low[j], high[j], out, color, Vector2(0, 0), Vector2(1, 0), Vector2(1, shoulder[j]))
		b.facet(low[i], high[j], high[i], out, color, Vector2(0, 0), Vector2(1, shoulder[j]), Vector2(0, shoulder[i]))
		b.facet(high[i], high[j], tip, out + axis * radius, color, Vector2(0, shoulder[i]), Vector2(1, shoulder[j]), Vector2(0.5, 1.0))


# --- Beacon -----------------------------------------------------------------

## Carved eight-sided tower with bevels, chipped edges, rune bands and a broken crown.
static func beacon(rng_seed: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var noise := FastNoiseLite.new()
	noise.seed = rng_seed
	noise.frequency = 1.0
	noise.fractal_octaves = 3
	var b := MeshBuilder.new()
	# Each profile row: [y, radius, rune mask, band coordinate 0..1]
	_carve(b, [[-0.5, 2.12, 0, 0], [0.02, 2.10, 0, 0], [0.08, 2.05, 0, 0], [0.12, 1.98, 0, 0], [0.13, 1.88, 0, 0],
			[0.16, 1.82, 0, 0], [0.30, 1.80, 0, 0], [0.35, 1.75, 0, 0], [0.37, 1.66, 0, 0], [0.37, 0.9, 0, 0]], noise, 8, 0.0, 0.10)
	_carve(b, [[0.30, 1.34, 0, 0], [0.50, 1.32, 0, 0], [0.56, 1.26, 0, 0], [0.62, 1.12, 0, 0], [0.90, 1.09, 0, 0], [1.25, 1.07, 0, 0],
			[1.60, 1.05, 0, 0], [1.72, 1.09, 0, 0], [1.80, 1.12, 0, 0], [1.86, 1.10, 0, 0], [1.88, 1.00, 0, 0],
			[1.90, 0.965, 1, 0], [2.32, 0.955, 1, 1], [2.34, 0.99, 0, 0], [2.36, 1.07, 0, 0], [2.43, 1.08, 0, 0], [2.50, 1.02, 0, 0],
			[2.80, 0.98, 0, 0], [3.02, 0.965, 0, 0], [3.04, 0.90, 0, 0], [3.05, 0.885, 1, 0], [3.27, 0.88, 1, 1], [3.29, 0.91, 0, 0], [3.32, 0.95, 0, 0],
			[3.6, 0.90, 0, 0], [3.9, 0.86, 0, 0], [4.2, 0.82, 0, 0], [4.25, 0.76, 0, 0], [4.0, 0.52, 0, 0], [3.5, 0.3, 0, 0], [3.4, 0.0, 0, 0]],
			noise, 8, 1.0, 0.07)
	# Fallen blocks around the foot.
	for chunk in [[Vector3(2.55, 0.22, 0.8), 0.52], [Vector3(-2.25, 0.2, 1.7), 0.46], [Vector3(1.45, 0.14, 2.55), 0.36],
			[Vector3(-1.1, 0.10, 2.65), 0.24], [Vector3(2.9, 0.08, -0.5), 0.22]]:
		_block(b, chunk[0], chunk[1], noise, rng)
	var mesh := ArrayMesh.new()
	b.add_smooth(mesh, material("prop_stone", "carved"))
	return mesh


static func _carve(b: MeshBuilder, profile: Array, noise: FastNoiseLite, corners: int, broken: float, chips: float) -> void:
	const SIDES := 64
	var wedge := TAU / corners
	var previous := -1
	for row in profile:
		var first := b.verts.size()
		for s in SIDES + 1:
			var angle := TAU * (s % SIDES) / SIDES
			var from_face := absf(fposmod(angle, wedge) - wedge * 0.5) # 0 mid-face, wedge/2 at a corner
			var polygon := cos(wedge * 0.5) / cos(from_face)
			var r: float = row[1] * minf(polygon, 0.975)
			var y: float = row[0]
			var out := Vector3(cos(angle), 0.0, sin(angle))
			if row[2] == 0:
				# Shallow panel in each face, and chips knocked out of corners and rims.
				r -= 0.035 * smoothstep(0.24, 0.17, from_face) * minf(1.0, row[1])
				var chip := noise.get_noise_3dv(out * row[1] * 1.7 + Vector3.UP * y * 1.9)
				r -= smoothstep(0.02, 0.35, chip) * chips * (0.6 + 1.6 * smoothstep(0.2, 0.39, from_face)) * minf(1.0, row[1] * 2.0)
			if broken > 0.0 and y > 3.32:
				# The crown snapped off along a slanted, jagged line.
				var jag := 0.42 + 0.34 * cos(angle - 2.3) + noise.get_noise_2d(cos(angle) * 1.3 + 5.0, sin(angle) * 1.3) * 0.9
				y = 3.32 + (y - 3.32) * clampf(jag, 0.12, 1.5) * 1.25
			b.add(out * r + Vector3.UP * y, out, Color(1, 1, 1, row[2]), Vector2(20.0 * s / SIDES + roundf(y) * 20.0, row[3]))
		if previous >= 0:
			b.join_rows(previous, first, SIDES)
		previous = first


## Rounded cut block lying at an angle.
static func _block(b: MeshBuilder, at: Vector3, size: float, noise: FastNoiseLite, rng: RandomNumberGenerator) -> void:
	var turn := Basis.from_euler(Vector3(rng.randf_range(-0.5, 0.5), rng.randf() * TAU, rng.randf_range(-0.5, 0.5)))
	var extent := Vector3(1.0, 0.62, 0.8) * size
	var shape := func(unit: Vector3) -> Vector3:
		var power := pow(pow(absf(unit.x), 7.0) + pow(absf(unit.y), 7.0) + pow(absf(unit.z), 7.0), -1.0 / 7.0)
		var p := unit * power
		p *= 1.0 - maxf(noise.get_noise_3dv(p * 1.3 + at), 0.0) * 0.45
		return at + turn * (p * extent)
	b.cube_ball(7, shape, Color(1, 1, 1, 0))


## Pieces of the crown that still float above the tower.
static func beacon_fragments(rng_seed: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var noise := FastNoiseLite.new()
	noise.seed = rng_seed
	noise.frequency = 1.0
	var b := MeshBuilder.new()
	for i in 7:
		var angle := TAU * i / 7.0 + rng.randf_range(-0.3, 0.3)
		_block(b, Vector3(cos(angle) * rng.randf_range(0.7, 1.15), rng.randf_range(-0.7, 0.5), sin(angle) * rng.randf_range(0.7, 1.15)),
				rng.randf_range(0.09, 0.2), noise, rng)
	var mesh := ArrayMesh.new()
	b.add_smooth(mesh, material("prop_stone", "carved"))
	return mesh


static func beacon_shard() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var b := MeshBuilder.new()
	var color := Color(0.35, 1.0, 0.95)
	_crystal(b, Vector3(0, -0.12, 0), Vector3.UP, 1.05, 0.36, color, rng)
	_crystal(b, Vector3(0, 0.12, 0), Vector3.DOWN, 0.85, 0.34, color, rng)
	var mesh := ArrayMesh.new()
	b.add_raw(mesh, material("prop_crystal"))
	return mesh


# --- Small plants (used through MultiMesh) ----------------------------------

## Glowing bulbs on curved stalks: the signature plant of the island.
static func sprout() -> ArrayMesh:
	var b := MeshBuilder.new()
	var stem := Color(0.22, 0.42, 0.55, 0.0)
	var tips: Array[Vector3] = [Vector3(0.05, 0.58, 0.02), Vector3(0.24, 0.38, 0.1), Vector3(-0.18, 0.30, -0.2)]
	for i in tips.size():
		var glow := Color(1.0, 0.70, 0.22, 0.8) if i == 0 else Color(0.20, 0.86, 0.72, 0.8)
		var tip := tips[i]
		var foot := Vector3(tip.x * 0.15, -0.05, tip.z * 0.15)
		b.tube(PackedVector3Array([foot, foot + Vector3(tip.x * 0.1, tip.y * 0.55, tip.z * 0.1), tip]),
				PackedFloat32Array([0.022, 0.016, 0.012]), 4, stem.darkened(0.3), stem)
		b.ball(tip + Vector3.UP * 0.04, Vector3(0.05, 0.072, 0.05), 4, 6, glow.lightened(0.12), glow)
		for k in 4: # little collar under the bulb
			var out := Vector3(cos(k * PI * 0.5), 0.0, sin(k * PI * 0.5))
			b.blade(tip, (out + Vector3.UP * 0.25).normalized(), Vector3.UP, 0.10, 0.05, Color(0.25, 0.62, 0.55, 0.0), Vector3.UP, 0.0, 0.9)
	for k in 5:
		var out := Vector3(cos(k * 1.26), 0.0, sin(k * 1.26))
		b.leaf(out * 0.02, (out + Vector3.UP * 0.6).normalized(), (Vector3.UP - out * 0.6).normalized(), 0.24, 0.08, Color(0.18, 0.55, 0.50, 0.0), Vector3.UP, 0.004, 0.85)
	return _plant(b)


static func flower(petal: Color, heart: Color, petals: int, size: float) -> ArrayMesh:
	var b := MeshBuilder.new()
	var spots: Array[Vector3] = [Vector3(0.02, 0.36, 0.0), Vector3(0.19, 0.25, 0.12), Vector3(-0.17, 0.29, 0.10), Vector3(-0.03, 0.2, -0.2)]
	for spot in spots:
		var face := (Vector3.UP + Vector3(spot.x, 0.0, spot.z) * 1.8).normalized()
		var side := face.cross(Vector3.FORWARD).normalized()
		var other := face.cross(side)
		b.tube(PackedVector3Array([Vector3(spot.x * 0.3, -0.04, spot.z * 0.3), Vector3(spot.x * 0.6, spot.y * 0.6, spot.z * 0.6), spot]),
				PackedFloat32Array([0.012, 0.01, 0.008]), 3, Color(0.12, 0.36, 0.34, 0.0), Color(0.25, 0.58, 0.5, 0.0))
		for i in petals:
			var angle := TAU * i / petals + spot.x * 9.0
			var out := side * cos(angle) + other * sin(angle)
			b.blade(spot, (out + face * 0.35).normalized(), (face - out * 0.35).normalized(), size, size * 0.62, petal, face, 0.002, 1.0)
		b.ball(spot + face * size * 0.12, Vector3.ONE * size * 0.2, 2, 4, heart, heart)
	for k in 4:
		var out := Vector3(cos(k * 1.57 + 0.5), 0.0, sin(k * 1.57 + 0.5))
		b.leaf(Vector3.ZERO, (out + Vector3.UP * 0.4).normalized(), (Vector3.UP - out * 0.4).normalized(), 0.2, 0.09, Color(0.14, 0.50, 0.44, 0.0), Vector3.UP, 0.003, 0.8)
	return _plant(b)


static func fern(tint: Color, tip_tint: Color) -> ArrayMesh:
	var b := MeshBuilder.new()
	const FRONDS := 7
	const PAIRS := 6
	for f in FRONDS:
		var angle := TAU * f / FRONDS + sin(f * 5.1) * 0.25
		var out := Vector3(cos(angle), 0.0, sin(angle))
		var side := Vector3(-out.z, 0.0, out.x)
		var reach := 0.48 + 0.12 * sin(f * 2.7)
		for i in PAIRS:
			var t := (i + 0.6) / PAIRS
			var at := out * reach * t + Vector3.UP * (0.62 * sin(t * 2.2) * reach + 0.02)
			var forward := (out + Vector3.UP * cos(t * 2.2) * 0.9).normalized()
			var up := forward.cross(side).normalized()
			if up.y < 0.0:
				up = -up
			var length := 0.19 * sin(PI * clampf(t * 0.8 + 0.18, 0.0, 1.0)) + 0.03
			var color := tint.lerp(tip_tint, t)
			var normal := (Vector3.UP + out * 0.4).normalized()
			b.blade(at, (side + forward * 0.55).normalized(), up, length, 0.075, color, normal, 0.006 * t, lerpf(0.5, 1.0, t))
			b.blade(at, (-side + forward * 0.55).normalized(), up, length, 0.075, color, normal, 0.006 * t, lerpf(0.5, 1.0, t))
	return _plant(b)


static func mushrooms(cap: Color, glow: Color) -> ArrayMesh:
	var b := MeshBuilder.new()
	for spot in [[Vector3(0, 0.30, 0), 0.15], [Vector3(0.17, 0.17, 0.08), 0.10], [Vector3(-0.12, 0.13, 0.13), 0.08]]:
		var top: Vector3 = spot[0]
		var r: float = spot[1]
		b.tube(PackedVector3Array([Vector3(top.x * 0.7, -0.05, top.z * 0.7), Vector3(top.x * 0.8, top.y * 0.6, top.z * 0.8), top]),
				PackedFloat32Array([r * 0.3, r * 0.2, r * 0.22]), 5, Color(0.55, 0.48, 0.62, 0.0), Color(0.92, 0.86, 0.95, 0.0))
		# Cap: dome, rolled edge, glowing gills underneath.
		var sides := 8
		var first := b.verts.size()
		var rows := [[0.18, 0.02, glow, 0.8], [0.88, -0.10, glow, 0.5], [1.0, -0.02, cap.lightened(0.35), 0.0], [0.90, 0.22, cap, 0.0], [0.58, 0.48, cap, 0.0], [0.0, 0.62, cap.lightened(0.15), 0.0]]
		for i in rows.size():
			var color: Color = rows[i][2]
			color.a = rows[i][3]
			for s in sides + 1:
				var angle := TAU * (s % sides) / sides
				var out := Vector3(cos(angle), 0.0, sin(angle))
				b.add(top + out * r * rows[i][0] + Vector3.UP * r * rows[i][1], (out * float(rows[i][0]) + Vector3.UP * (float(i) * 0.5 - 0.9)).normalized(), color, Vector2(0.25, 0.9))
			if i > 0:
				b.join_rows(first + (i - 1) * (sides + 1), first + i * (sides + 1), sides)
	return _plant(b)


## A low bush of broad leaves. Its berries are a mesh of their own: { near, berries }.
static func berry_bush(rng_seed: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var b := MeshBuilder.new()
	var fruit := MeshBuilder.new()
	for i in 5: # stems
		var angle := TAU * i / 5.0 + rng.randf() * 0.6
		var out := Vector3(cos(angle), 0.0, sin(angle))
		b.tube(PackedVector3Array([Vector3.DOWN * 0.1, out * 0.16 + Vector3.UP * 0.22, out * 0.34 + Vector3.UP * 0.46]),
				PackedFloat32Array([0.035, 0.026, 0.012]), 5, BARK.darkened(0.25), BARK)
	const LEAVES := 150
	for i in LEAVES:
		var t := (i + 0.5) / LEAVES
		var angle := i * 2.39996
		var up := lerpf(-0.12, 1.0, t)
		var flat := sqrt(maxf(1.0 - up * up, 0.0))
		var out := Vector3(cos(angle) * flat, up, sin(angle) * flat)
		var bulge := 1.0 + 0.16 * sin(angle * 3.0 + rng_seed) + rng.randf_range(-0.10, 0.06)
		var at := Vector3(out.x * 0.44, out.y * 0.36, out.z * 0.44) * bulge + Vector3.UP * 0.36
		var along := (out + Vector3(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.7, 0.1), rng.randf_range(-0.5, 0.5))).normalized()
		var over := (out + Vector3.UP * 0.6).normalized()
		over = (over - along * over.dot(along)).normalized()
		var color := Color(0.09, 0.34, 0.40, 0.0).lerp(Color(0.42, 0.78, 0.52, 0.0), clampf(t * 0.75 + rng.randf_range(-0.1, 0.25), 0.0, 1.0))
		b.leaf(at - along * 0.05, along, over, rng.randf_range(0.17, 0.25), rng.randf_range(0.10, 0.14), color, (out + Vector3.UP * 0.3).normalized(), 0.008, lerpf(0.45, 1.0, clampf(t * 1.6, 0.0, 1.0)))
	for i in 20:
		var angle := i * 2.39996 + 0.7
		var up := lerpf(0.02, 0.86, (i + 0.5) / 20.0)
		var flat := sqrt(1.0 - up * up)
		var at := Vector3(cos(angle) * flat * 0.55, up * 0.47 + 0.36, sin(angle) * flat * 0.55) * rng.randf_range(0.95, 1.06)
		_berry(fruit, at, rng.randf_range(0.040, 0.054))
	var bush := ArrayMesh.new()
	b.add_raw(bush, material("foliage"))
	var berries := ArrayMesh.new()
	fruit.add_raw(berries, material("berries"))
	return { "near": bush, "berries": berries }


static func _berry(b: MeshBuilder, at: Vector3, size: float) -> void:
	var first := b.verts.size()
	b.ball(at, Vector3(size, size * 1.08, size), 7, 10, Color(1.0, 0.36, 0.42, 0.75), Color(1.0, 0.72, 0.30, 0.75))
	for i in range(first, b.verts.size()): # berries.gdshader lets it swell around its middle
		b.uvs[i] = Vector2(at.y, 0.0)
		b.uv2s[i] = Vector2(at.x, at.z)


## A single berry, for throwing.
static func berry() -> ArrayMesh:
	var b := MeshBuilder.new()
	_berry(b, Vector3.ZERO, 0.065)
	var mesh := ArrayMesh.new()
	b.add_raw(mesh, material("berries", "one"))
	return mesh


## The Crystal Blade: handle at the origin, tip along -z.
static func blade() -> ArrayMesh:
	if _materials.has("blade mesh"):
		return _materials["blade mesh"]
	var mesh := ArrayMesh.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var edge := MeshBuilder.new()
	_crystal(edge, Vector3(0, 0, -0.10), Vector3(0, 0.02, -1.0), 0.62, 0.050, Color(0.30, 0.92, 1.0), rng)
	edge.add_raw(mesh, material("prop_crystal"))
	var grip := MeshBuilder.new()
	grip.tube(PackedVector3Array([Vector3(0, 0, 0.13), Vector3.ZERO, Vector3(0, 0, -0.12)]), PackedFloat32Array([0.022, 0.018, 0.026]), 8, Color(0.42, 0.22, 0.14, 0.0), Color(0.62, 0.36, 0.20, 0.0))
	grip.tube(PackedVector3Array([Vector3(-0.09, 0, -0.10), Vector3(0, 0, -0.125), Vector3(0.09, 0, -0.10)]), PackedFloat32Array([0.012, 0.024, 0.012]), 7, Color(0.85, 0.68, 0.36, 0.0), Color(0.85, 0.68, 0.36, 0.0))
	grip.add_raw(mesh, material("feather"))
	_materials["blade mesh"] = mesh
	return mesh


## Systems add the models of their tools here: id -> function that returns a (kept) mesh. Handle at the origin, tip along -z.
static var hand_models := {}


## What the player shows in the hand for a thing of the inventory; null for nothing.
static func in_hand(id: String) -> Mesh:
	if hand_models.has(id):
		return hand_models[id].call()
	if id == "blade":
		return blade()
	if not id in ["berry", "honey", "ration", "tonic"]:
		return null
	if _materials.has("held " + id):
		return _materials["held " + id]
	var b := MeshBuilder.new()
	var at := Vector3(0, -0.075, -0.075) # in the palm; up is up the arm
	# A round body from a profile of [height, radius].
	var turned := func(profile: Array, low: Color, high: Color) -> void:
		var points := PackedVector3Array()
		var radii := PackedFloat32Array()
		for step: Array in profile:
			points.append(at + Vector3.UP * float(step[0]))
			radii.append(step[1])
		b.tube(points, radii, 14, low, high)
	var cork := Color(0.73, 0.48, 0.29, 0.0)
	match id:
		"berry":
			for spot: Vector3 in [Vector3(-0.035, 0, 0), Vector3(0.035, 0.008, 0.01), Vector3(0, 0.006, -0.045), Vector3(0, 0.05, -0.015)]:
				b.ball(at + spot, Vector3.ONE * 0.039, 6, 10, Color(1.0, 0.36, 0.40, 0.0), Color(0.72, 0.13, 0.30, 0.0))
			b.blade(at + Vector3(0, 0.08, -0.015), Vector3(0.6, 0.5, 0.2).normalized(), Vector3.UP, 0.10, 0.055, Color(0.36, 0.78, 0.50, 0.0), Vector3.UP, 0.0, 1.0)
		"honey":
			turned.call([[-0.055, 0.0], [-0.054, 0.045], [-0.035, 0.060], [0.030, 0.060], [0.048, 0.046]], Color(0.93, 0.46, 0.05, 0.0), Color(1.0, 0.72, 0.22, 0.0))
			turned.call([[0.046, 0.050], [0.050, 0.055], [0.070, 0.055], [0.074, 0.048], [0.075, 0.0]], cork, cork.lightened(0.2))
		"ration":
			turned.call([[-0.045, 0.0], [-0.044, 0.050], [0.012, 0.072], [0.020, 0.066], [0.012, 0.0]], Color(0.66, 0.42, 0.22, 0.0), Color(0.93, 0.74, 0.46, 0.0))
			for spot: Vector3 in [Vector3(-0.03, 0.022, 0.01), Vector3(0.028, 0.024, 0.018), Vector3(0.004, 0.026, -0.034)]:
				b.ball(at + spot, Vector3.ONE * 0.027, 5, 9, Color(1.0, 0.45, 0.40, 0.0), Color(0.80, 0.20, 0.32, 0.0))
		"tonic":
			turned.call([[-0.060, 0.0], [-0.059, 0.042], [-0.040, 0.058], [-0.005, 0.054], [0.028, 0.022], [0.062, 0.019]], Color(0.12, 0.66, 0.62, 0.0), Color(0.72, 0.97, 0.94, 0.0))
			turned.call([[0.058, 0.021], [0.064, 0.024], [0.084, 0.024], [0.086, 0.0]], cork, cork.lightened(0.2))
	var mesh := ArrayMesh.new()
	b.add_raw(mesh, material("feather"))
	_materials["held " + id] = mesh
	return mesh


static func _plant(b: MeshBuilder) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	b.add_raw(mesh, material("foliage", "small"))
	return mesh


# --- Distant trees ----------------------------------------------------------

## Cheap round tree for far islands, added to a shared builder.
static func far_tree(b: MeshBuilder, foot: Vector3, height: float, canopy: Color, rng: RandomNumberGenerator) -> void:
	canopy.a = 0.0
	var top := foot + Vector3(rng.randf_range(-0.4, 0.4), height, rng.randf_range(-0.4, 0.4))
	b.tube(PackedVector3Array([foot + Vector3.DOWN * 0.4, foot.lerp(top, 0.5) + Vector3(0.2, 0, 0.1), top]),
			PackedFloat32Array([0.34, 0.2, 0.14]), 5, BARK.darkened(0.3), BARK)
	for i in 5:
		var angle := TAU * i / 4.0 + rng.randf()
		var away := 0.0 if i == 4 else height * 0.32
		var r := height * rng.randf_range(0.26, 0.36)
		b.ball(top + Vector3(cos(angle) * away, 0.45 * r + (0.4 * r if i == 4 else rng.randf_range(-0.3, 0.1) * r), sin(angle) * away),
				Vector3(r, r * 0.6, r), 4, 7, canopy.lightened(0.18), canopy.darkened(0.4))


## Ribbon of water falling from `lip`, spreading a little on the way down.
static func waterfall(lip: Vector3, out: Vector3, width: float, length: float) -> ArrayMesh:
	var b := MeshBuilder.new()
	var side := Vector3(-out.z, 0.0, out.x)
	const ROWS := 12
	for row in ROWS + 1:
		var t := float(row) / ROWS
		var at := lip + out * (0.4 + 1.6 * sqrt(t)) + Vector3.DOWN * length * t * t * 0.6 + Vector3.DOWN * length * t * 0.4
		var w := width * (0.5 + 0.35 * t)
		for i in 5:
			var u := i / 4.0
			b.add(at + side * w * (u * 2.0 - 1.0) + out * 0.35 * sin(u * PI), out, Color.WHITE, Vector2(u, t))
		if row > 0:
			b.join_rows(row * 5, (row - 1) * 5, 4)
	var mesh := ArrayMesh.new()
	b.add_raw(mesh, material("prop_waterfall"))
	return mesh
