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
				result.set_shader_parameter("stone_tint", Color(1.0, 0.95, 1.0))
	_materials[key] = result
	return result


# --- Trees ------------------------------------------------------------------

## look: { height, lean, spread, canopy (Color), light (Color), fruit (Color), seed }
## `detail` 1 is the close version; lower values use fewer, larger leaves. The version that
## only casts shadows has an `inset` canopy, so leaves never shadow themselves.
static func tree(look: Dictionary, detail: float, inset := 1.0) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = look["seed"]
	var mesh := ArrayMesh.new()
	var wood := MeshBuilder.new()
	var leaves := MeshBuilder.new()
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
	wood.tube(spine, radii, 10 if near else 6, Color.WHITE, Color.WHITE, 2.0, 0.09)
	var twist := rng.randf() * TAU
	for i in 5 if near else 3:
		var angle := twist + TAU * i / 5.0 + rng.randf_range(-0.25, 0.25)
		var out := Vector3(cos(angle), 0.0, sin(angle))
		var side := Vector3(-out.z, 0.0, out.x) * rng.randf_range(-0.22, 0.22)
		var reach := rng.randf_range(0.75, 1.15)
		wood.tube(PackedVector3Array([out * 0.10 + Vector3.UP * 0.42, out * 0.30 + Vector3.UP * 0.16,
				out * 0.58 * reach + side + Vector3.UP * 0.05, out * reach + side * 2.2 + Vector3.DOWN * 0.14]),
				PackedFloat32Array([0.13, 0.12, 0.085, 0.03]), 6 if near else 4, Color.WHITE, Color.WHITE, 1.0, 0.05)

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
				PackedFloat32Array([0.10, 0.085, 0.06, 0.03]), 6 if near else 4, Color.WHITE, Color.WHITE, 1.0)

	var canopy: Color = look["canopy"]
	var light: Color = look["light"]
	canopy.a = 0.0 # leaves do not glow
	light.a = 0.0
	var dark := canopy.darkened(0.34)
	for pad in pads:
		pad[1] *= inset
		_leaf_pad(leaves, pad, pads, dark, canopy, light, detail, rng)

	# Glowing fruit on thin stems below the outer pads.
	var fruit: Color = look["fruit"]
	for i in 8 if near else 5:
		var pad: Array = pads[2 + i % 4]
		var angle := rng.randf() * TAU
		var size: Vector3 = pad[1]
		var from: Vector3 = pad[0] + Vector3(cos(angle) * size.x * 0.62, -size.y * 0.55, sin(angle) * size.z * 0.62)
		var drop := rng.randf_range(0.18, 0.42)
		var r := rng.randf_range(0.065, 0.10)
		leaves.tube(PackedVector3Array([from, from + Vector3.DOWN * drop]), PackedFloat32Array([0.012, 0.008]), 3, BARK, BARK)
		fruit.a = 0.85
		leaves.ball(from + Vector3.DOWN * (drop + r), Vector3(r, r * 1.35, r), 7 if near else 4, 10 if near else 5, fruit.lightened(0.15), fruit)

	wood.add_smooth(mesh, material("foliage_bark"), true)
	leaves.add_raw(mesh, material("foliage"))
	return mesh


static func _trunk_point(t: float, height: float, lean: float) -> Vector3:
	return Vector3(lean * (sin(t * PI * 0.85) + 0.12 * sin(t * 9.0)), t * (height + 0.3) - 0.3, lean * 0.45 * sin(t * TAU * 0.7))


## A dark core covered with overlapping leaves that point outwards and droop at the edge.
static func _leaf_pad(b: MeshBuilder, pad: Array, pads: Array[Array], dark: Color, canopy: Color, light: Color, detail: float, rng: RandomNumberGenerator) -> void:
	var center: Vector3 = pad[0]
	var size: Vector3 = pad[1]
	b.ball(center, size * 0.86, 6, 10, canopy.darkened(0.25), dark.darkened(0.15), 0.68)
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
