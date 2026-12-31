extends RefCounted
## Building parts made of what grows on the isles of the outer sky (group "Far isles" in data/parts.json): called by
## part_shapes.gd. They use the materials of the isles themselves (scripts/biomes), so that each part looks like where it
## comes from. throw_colors() is the coloured light of the prism lamp, called by building.gd.

const Gfx = preload("res://scripts/core/gfx.gd")
const Props = preload("res://scripts/world/world_props.gd")
const MeshBuilder = preload("res://scripts/world/world_mesh.gd")
const PartMaterials = preload("res://scripts/building/part_materials.gd")
const Growth = preload("res://scripts/biomes/growth.gd")
const Carving = preload("res://scripts/biomes/carving.gd")
const Bones = preload("res://scripts/biomes/bones.gd")
const Coral = preload("res://scripts/biomes/coral.gd")
const Mushroom = preload("res://scripts/biomes/mushroom.gd")
const Salt = preload("res://scripts/biomes/salt.gd")

const SHAPES := ["glowcap_lantern", "ember_brazier", "prism_lamp", "silk_canopy", "pearl_fountain", "marrow_arch"]
const AMBER := Color(1.0, 0.62, 0.20)
const SUNGLASS := Color(1.0, 0.74, 0.30)
const PLAIN := Color(0.5, 0.0, 0.0, 0.0) ## for the materials of part_materials.gd, which bring their own colours
const RAINBOW := [Color(1.0, 0.16, 0.20), Color(1.0, 0.50, 0.08), Color(1.0, 0.88, 0.14), Color(0.20, 1.0, 0.36), Color(0.10, 0.80, 1.0), Color(0.24, 0.30, 1.0), Color(0.78, 0.22, 1.0)]

static var _colors: Texture2D
static var _fan: ArrayMesh


static func has(shape: String) -> bool:
	return shape in SHAPES


static func build(b: RefCounted, shape: String) -> void:
	match shape:
		"glowcap_lantern": _glowcap_lantern(b)
		"ember_brazier": _ember_brazier(b)
		"prism_lamp": _prism_lamp(b)
		"silk_canopy": _silk_canopy(b)
		"pearl_fountain": _pearl_fountain(b)
		"marrow_arch": _marrow_arch(b)


static func _rng(number: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = number
	return rng


## The stone foot that most of them stand on, as the builders made it.
static func _foot(b: RefCounted, wide: float) -> void:
	b.piece("trim", Vector3(0, 0.06, 0), Vector3(wide, 0.16, wide), "rrnrrr", 0.035)
	b.piece("trim", Vector3(0, 0.18, 0), Vector3(wide * 0.74, 0.10, wide * 0.74), "rrnrrr", 0.028)
	b.piece("bronze", Vector3(0, 0.245, 0), Vector3(wide * 0.60, 0.04, wide * 0.60), "rrnrrr", 0.012)


## A closed ring around `turn`'s y axis.
static func _hoop(m: MeshBuilder, at: Vector3, radius: float, thick: float, turn := Basis.IDENTITY, steps := 40) -> void:
	var points := PackedVector3Array()
	var radii := PackedFloat32Array()
	for i in steps + 1:
		var angle := TAU * i / steps
		points.append(at + turn * Vector3(cos(angle), 0, sin(angle)) * radius)
		radii.append(thick)
	m.tube(points, radii, 7, PLAIN, PLAIN)


static func _add_metal(made: ArrayMesh, m: MeshBuilder, look: String) -> void:
	m.add_smooth(made, PartMaterials.get_material(look), true)


# --- Glowcap lantern ------------------------------------------------------------

## A stem that bends over like a crook. The light hangs below its cap; small ones grow at its foot.
static func _glowcap_lantern(b: RefCounted) -> void:
	_foot(b, 0.62)
	var made: ArrayMesh = b.mesh()
	var m := MeshBuilder.new()
	var cyan := Mushroom.CYAN
	var violet := Mushroom.VIOLET
	var stem := Mushroom.STEM
	var line := Carving.curve([Vector3(-0.13, 0.18, 0), Vector3(-0.27, 0.75, 0.02), Vector3(-0.24, 1.35, 0), Vector3(-0.12, 1.78, 0), Vector3(0.03, 1.90, 0), Vector3(0.12, 1.80, 0), Vector3(0.12, 1.64, 0)], 36)
	m.tube(line, Growth.radii([0.12, 0.068, 0.055, 0.046, 0.036, 0.027, 0.022], 36), 14, stem.darkened(0.35), stem.lightened(0.15), 1.0, 0.05)
	# The great cap.
	var cap := Transform3D(Basis(Vector3.BACK, 0.06), Vector3(0.12, 1.52, 0))
	Growth.lathe(m, cap, [[0.05, -0.02, Growth.lit(cyan, 1.0), 1.0], [0.16, 0.015, Growth.lit(cyan, 1.0), 1.0, 0.03], [0.25, -0.05, Growth.lit(cyan, 0.9), 1.0, 0.03], [0.315, -0.14, Growth.lit(cyan.lightened(0.3), 0.9), 1.0],
			[0.33, -0.115, Growth.lit(cyan.lightened(0.45), 0.55), 1.0], [0.30, -0.02, Growth.lit(Color(0.18, 0.72, 0.74), 0.55), 1.0], [0.235, 0.075, Growth.lit(Color(0.14, 0.52, 0.64), 0.48), 1.0],
			[0.13, 0.145, Growth.lit(Color(0.13, 0.42, 0.60), 0.42), 1.0], [0.0, 0.17, Growth.lit(Color(0.13, 0.38, 0.58), 0.40), 1.0]], 36, 0.05, 3.0, 0.6)
	m.ball(cap.origin + Vector3(0, -0.06, 0), Vector3(0.085, 0.105, 0.085), 8, 14, Growth.lit(cyan.lightened(0.45), 1.0), Growth.lit(cyan.lightened(0.65), 1.0))
	for i in 5: # drops of light on threads
		var angle := TAU * i / 5.0 + 0.3
		var from := cap.origin + Vector3(cos(angle), 0, sin(angle)) * 0.20 + Vector3.UP * -0.03
		var long: float = [0.20, 0.32, 0.24, 0.36, 0.27][i]
		m.tube(PackedVector3Array([from, from + Vector3.DOWN * long]), PackedFloat32Array([0.005, 0.004]), 4, Growth.lit(cyan, 0.6), Growth.lit(cyan, 0.9))
		m.ball(from + Vector3.DOWN * (long + 0.015), Vector3(0.018, 0.026, 0.018), 5, 8, Growth.lit(cyan.lightened(0.5), 1.0), Growth.lit(cyan.lightened(0.5), 1.0))
	for young: Array in [[Vector3(0.12, 0.20, 0.09), 0.34, 0.085, violet], [Vector3(0.02, 0.20, 0.17), 0.20, 0.060, cyan], [Vector3(0.15, 0.20, -0.09), 0.24, 0.070, cyan], [Vector3(-0.17, 0.20, 0.15), 0.15, 0.050, violet], [Vector3(-0.06, 0.20, -0.16), 0.29, 0.065, violet]]:
		var at: Vector3 = young[0]
		var glow: Color = young[3]
		var r: float = young[2]
		var top := at * Vector3(1.35, 0, 1.35) + Vector3.UP * (0.20 + float(young[1]))
		Mushroom._stem(m, [at, at * Vector3(1.2, 1, 1.2) + Vector3.UP * float(young[1]) * 0.5, top], [r * 0.36, r * 0.24, r * 0.22], 1, stem.darkened(0.25), Growth.lit(stem, 0.2))
		Growth.lathe(m, Transform3D(Basis.IDENTITY, top), [[0.0, -0.15 * r, Growth.lit(glow, 1.0), 1.0], [r * 0.8, -0.24 * r, Growth.lit(glow, 1.0), 1.0], [r, 0.0, Growth.lit(glow.lightened(0.3), 0.8), 1.0], [r * 0.9, 0.45 * r, Growth.lit(glow.lightened(0.1), 0.6), 1.0], [r * 0.5, 0.85 * r, Growth.lit(glow, 0.5), 1.0], [0.0, r, Growth.lit(glow, 0.45), 1.0]], 14)
	m.add_smooth(made, Mushroom._skin())
	var rings := MeshBuilder.new()
	_hoop(rings, Vector3(-0.235, 0.62, 0.012), 0.082, 0.016, Basis.IDENTITY, 20)
	_hoop(rings, Vector3(-0.235, 1.38, 0.0), 0.062, 0.014, Basis.IDENTITY, 20)
	_add_metal(made, rings, "gold")
	b.whole = made
	b.solid(Vector3(0, 0.13, 0), Vector3(0.62, 0.28, 0.62))
	b.solid(Vector3(-0.04, 1.0, 0), Vector3(0.50, 1.66, 0.36))


# --- Ember brazier ----------------------------------------------------------------

## Three ribs carry a bowl of dark iron. The emberstones in it never burn down.
static func _ember_brazier(b: RefCounted) -> void:
	for i in 3:
		var turn := Basis(Vector3.UP, TAU * i / 3.0 + 0.4)
		b.piece("trim", turn * Vector3(0.47, 0.05, 0), Vector3(0.28, 0.16, 0.26), "rrnrrr", 0.035, turn)
	var made: ArrayMesh = b.mesh()
	var bone := MeshBuilder.new()
	for i in 3:
		var turn := Basis(Vector3.UP, TAU * i / 3.0 + 0.4)
		var line := Carving.curve([Vector3(0.47, 0.08, 0), Vector3(0.36, 0.26, 0), Vector3(0.21, 0.48, 0), Vector3(0.40, 0.74, 0), Vector3(0.56, 0.98, 0), Vector3(0.60, 1.20, 0)], 18)
		for k in line.size():
			line[k] = turn * line[k]
		Carving.loft(bone, line, Carving.sizes([Vector2(0.085, 0.075), Vector2(0.055, 0.050), Vector2(0.060, 0.050), Vector2(0.055, 0.042), Vector2(0.040, 0.032), Vector2(0.006, 0.006)], 18), turn * Vector3.BACK, 10, [Bones.OLD, Bones.IVORY])
	_add_bone(made, bone)
	var iron := MeshBuilder.new()
	var rows := []
	for step: Array in [[0.0, 0.50], [0.16, 0.51], [0.33, 0.62], [0.44, 0.80], [0.475, 0.93], [0.50, 0.965], [0.49, 0.985], [0.45, 0.975], [0.40, 0.86], [0.0, 0.80]]:
		rows.append([step[0], step[1], PLAIN, 1.0])
	Growth.lathe(iron, Transform3D.IDENTITY, rows, 32)
	_add_metal(made, iron, "metal")
	var gold := MeshBuilder.new()
	_hoop(gold, Vector3(0, 0.975, 0), 0.485, 0.022)
	_hoop(gold, Vector3(0, 0.47, 0), 0.245, 0.024, Basis.IDENTITY, 28)
	_add_metal(made, gold, "gold")
	var gems := MeshBuilder.new()
	var rng := _rng(31)
	for i in 13:
		var angle := i * 2.39996
		var far := 0.34 * sqrt(i / 13.0)
		var out := Vector3(cos(angle), 0, sin(angle))
		Props._crystal(gems, out * far + Vector3.UP * 0.82, (out * (0.35 + far * 2.2) + Vector3.UP).normalized(), rng.randf_range(0.20, 0.34), rng.randf_range(0.055, 0.085), Color(1.0, 0.22, 0.05).lerp(Color(1.0, 0.56, 0.14), rng.randf()), rng)
	var hot := Props.material("prop_crystal", "goods_ember")
	hot.set_shader_parameter("glow", 1.7)
	gems.add_raw(made, hot)
	var fire: RefCounted = b.new_like()
	for lick: Array in [[Vector3(0.02, 0.90, 0), 0.66, 0.15], [Vector3(-0.19, 0.90, 0.10), 0.42, 0.10], [Vector3(0.20, 0.90, 0.09), 0.46, 0.105], [Vector3(-0.05, 0.90, -0.21), 0.48, 0.11]]:
		fire.tube("flame_high", lick[0], lick[0] * Vector3(0.6, 1, 0.6) + Vector3.UP * float(lick[1]), lick[2], 0.012, 12)
	_join(made, fire.mesh())
	b.whole = made
	b.solid(Vector3(0, 0.50, 0), Vector3(0.90, 1.0, 0.90))


static func _add_bone(made: ArrayMesh, bone: MeshBuilder) -> void:
	bone.add_smooth(made, Carving.stone_of("bone", "goods_bone", Color(1.0, 0.94, 0.86), 0.0, 0.6, 1.05, 0.45))


static func _join(made: ArrayMesh, more: ArrayMesh) -> void:
	for i in more.get_surface_count():
		made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, more.surface_get_arrays(i))
		made.surface_set_material(made.get_surface_count() - 1, more.surface_get_material(i))


# --- Prism lamp ---------------------------------------------------------------------

## A prism of salt that floats in two rings of bronze, with sunglass around its foot.
static func _prism_lamp(b: RefCounted) -> void:
	_foot(b, 0.66)
	b.piece("trim", Vector3(0, 0.40, 0), Vector3(0.24, 0.30, 0.24), "rrnrrr", 0.03)
	b.piece("bronze", Vector3(0, 0.57, 0), Vector3(0.32, 0.05, 0.32), "rrrrrr", 0.014)
	var made: ArrayMesh = b.mesh()
	var rng := _rng(8)
	var gems := MeshBuilder.new()
	Salt._prism(gems, Vector3(0, 0.66, 0), Vector3(0.05, 1, 0.02), 0.86, 0.135, 0.4, rng, 3)
	Salt._prism(gems, Vector3(0.05, 0.62, 0.05), Vector3(0.55, 1, 0.45), 0.36, 0.055, 2.6, rng, 2)
	Salt._prism(gems, Vector3(-0.06, 0.62, 0.02), Vector3(-0.60, 1, 0.20), 0.32, 0.050, 4.4, rng, 2)
	Salt._prism(gems, Vector3(0.01, 0.62, -0.06), Vector3(0.05, 1, -0.65), 0.34, 0.052, 5.8, rng, 2)
	var clear := Props.material("prop_crystal", "goods_prism")
	clear.set_shader_parameter("glow", 1.15)
	gems.add_raw(made, clear)
	var amber := MeshBuilder.new()
	for i in 8:
		var angle := TAU * i / 8.0 + 0.2
		var out := Vector3(cos(angle), 0, sin(angle))
		Props._crystal(amber, out * 0.17 + Vector3.UP * 0.25, (out * 0.75 + Vector3.UP).normalized(), 0.13 + 0.07 * (i % 2), 0.030, SUNGLASS.lerp(Color(1.0, 0.52, 0.16), 0.5 * (i % 2)), rng)
	amber.add_raw(made, Props.material("prop_crystal"))
	var rings := MeshBuilder.new()
	var middle := Vector3(0, 1.10, 0)
	_hoop(rings, middle, 0.40, 0.017, Basis(Vector3.RIGHT, PI * 0.5))
	_hoop(rings, middle, 0.345, 0.014, Basis(Vector3.UP, 0.9) * Basis(Vector3.RIGHT, PI * 0.5 - 0.42))
	for side: float in [-1.0, 1.0]: # the arms that hold the rings
		rings.tube(Growth.along([Vector3(side * 0.14, 0.57, 0), Vector3(side * 0.34, 0.68, 0), Vector3(side * 0.43, 0.90, 0), Vector3(side * 0.41, 1.10, 0)], 10), Growth.radii([0.024, 0.020, 0.018, 0.022], 10), 7, PLAIN, PLAIN)
		rings.ball(Vector3(side * 0.41, 1.11, 0), Vector3.ONE * 0.036, 6, 10, PLAIN, PLAIN)
	rings.ball(middle + Vector3.UP * 0.42, Vector3(0.034, 0.05, 0.034), 6, 10, PLAIN, PLAIN)
	_add_metal(made, rings, "gold")
	b.whole = made
	b.solid(Vector3(0, 0.13, 0), Vector3(0.66, 0.28, 0.66))
	b.solid(Vector3(0, 0.92, 0), Vector3(0.62, 1.30, 0.40))


## The colours around a prism lamp: a fan on the floor and rays in the air, and with Vulkan the lamp itself also throws them on
## walls and all that stands there. OpenGL cannot do that, so the fan is stronger there.
static func throw_colors(light: OmniLight3D) -> void:
	if Gfx.is_forward():
		light.light_projector = _projector()
		light.shadow_enabled = true # without it the picture is not thrown; but nothing has to be drawn for the shadow
		light.shadow_caster_mask = 0
	else:
		light.set_meta("energy", float(light.get_meta("energy")) * 0.25) # white light would outshine the fan
	var fan := MeshInstance3D.new()
	fan.name = "Colors"
	fan.mesh = _rays()
	fan.position.y = -light.position.y + 0.03
	fan.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fan.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	fan.visibility_range_end = 45.0
	light.add_child(fan) # so it is only there at night, like the light
	var turning := light.create_tween().set_loops() # once around in two minutes
	turning.tween_property(light, "rotation:y", TAU, 120.0).from(0.0)


## A picture of everything around the lamp: soft bands in the colours of the rainbow.
static func _projector() -> Texture2D:
	if _colors == null:
		var image := Image.create(256, 128, false, Image.FORMAT_RGB8)
		for x in 256:
			var at := float(x) / 256.0 * 14.0 # the rainbow twice around
			var band: Color = RAINBOW[int(at) % 7].lerp(RAINBOW[(int(at) + 1) % 7], smoothstep(0.55, 1.0, fposmod(at, 1.0)))
			var gap := 0.30 + 0.70 * smoothstep(0.0, 0.22, fposmod(at, 1.0)) * smoothstep(1.0, 0.78, fposmod(at, 1.0))
			for y in 128:
				var down := float(y) / 128.0
				var white := 0.02 + 0.6 * smoothstep(0.86, 1.0, down) # right below it the colours are not parted yet
				image.set_pixel(x, y, (band * gap).lerp(Color(1.0, 0.94, 0.90), white))
		image.generate_mipmaps()
		_colors = ImageTexture.create_from_image(image)
	return _colors


## UV.x across a ray, UV.y from the lamp outwards; COLOR its colour, alpha more on the floor and 0 in the air.
static func _rays() -> ArrayMesh:
	if _fan:
		return _fan
	var m := MeshBuilder.new()
	for i in 14:
		var color: Color = RAINBOW[i % 7]
		var angle := TAU * (i + 0.5) / 14.0
		var way := Vector3(cos(angle), 0, sin(angle))
		var side := Vector3(-way.z, 0, way.x)
		var reach := 2.3 + 0.5 * sin(i * 2.4)
		_strip(m, way * 0.32, way * reach, side * 0.055, side * 0.44, Color(color, 0.35 if Gfx.is_forward() else 1.0))
		if i % 2 == 0:
			_strip(m, way * 0.06 + Vector3.UP * 1.02, way * reach * 0.86 + Vector3.UP * 0.02, side * 0.03, side * 0.30, Color(color, 0.0))
	_fan = ArrayMesh.new()
	var look := ShaderMaterial.new()
	look.shader = load("res://shaders/building/part_rays.gdshader")
	m.add_raw(_fan, look)
	return _fan


static func _strip(m: MeshBuilder, from: Vector3, to: Vector3, near: Vector3, far: Vector3, color: Color) -> void:
	var first := m.verts.size()
	var up := near.cross(to - from).normalized()
	m.add(from - near, up, color, Vector2(0, 0))
	m.add(from + near, up, color, Vector2(1, 0))
	m.add(to + far, up, color, Vector2(1, 1))
	m.add(to - far, up, color, Vector2(0, 1))
	m.indices.append_array([first, first + 1, first + 2, first, first + 2, first + 3])


# --- Silk canopy ----------------------------------------------------------------------

## Four posts and a cloth of petals that moves in the wind. It gives shade and keeps rain off, and drops of resin glow at its rim.
static func _silk_canopy(b: RefCounted) -> void:
	const OUT := 1.32 # where the posts stand
	const TOP := 2.34
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			var at := Vector3(x, 0, z) * OUT
			b.piece("trim", at + Vector3.UP * 0.07, Vector3(0.28, 0.18, 0.28), "rrnrrr", 0.03)
			b.piece("beam", at + Vector3.UP * (TOP * 0.5 + 0.04), Vector3(0.11, TOP - 0.10, 0.11), "rrnnrr", 0.024)
			b.piece("bronze", at + Vector3.UP * 0.20, Vector3(0.16, 0.07, 0.16), "rrrrrr", 0.012)
			b.piece("bronze", at + Vector3.UP * (TOP - 0.02), Vector3(0.17, 0.08, 0.17), "rrrrrr", 0.014)
			b.solid(at + Vector3.UP * (TOP * 0.5), Vector3(0.20, TOP, 0.20))
	for side: float in [-1.0, 1.0]:
		b.piece("beam", Vector3(side * OUT, TOP - 0.10, 0), Vector3(0.07, 0.08, OUT * 2.0 - 0.1), "rrrrnn", 0.016)
		b.piece("beam", Vector3(0, TOP - 0.10, side * OUT), Vector3(OUT * 2.0 - 0.1, 0.08, 0.07), "nnrrrr", 0.016)
	var made: ArrayMesh = b.mesh()
	const EDGE := 1.46
	const STEPS := 20
	var cloth := MeshBuilder.new()
	for r in STEPS + 1:
		for c in STEPS + 1:
			var p := Vector2(c, r) / STEPS * 2.0 - Vector2.ONE
			cloth.add(Vector3(p.x * EDGE, _hang(p), p.y * EDGE), Vector3.UP, Color.WHITE, p, Vector2((1.0 - p.x * p.x) * (1.0 - p.y * p.y), 0.0))
		if r > 0:
			cloth.join_rows((r - 1) * (STEPS + 1), r * (STEPS + 1), STEPS)
	for side in 4: # what hangs down at the rim, in scallops like petals
		var turn := Basis(Vector3.UP, side * PI * 0.5)
		var first := cloth.verts.size()
		for r in 4:
			for c in 57:
				var u := c / 56.0 * 2.0 - 1.0
				var long := 0.10 + 0.17 * sqrt(absf(sin((u + 1.0) * 0.5 * PI * 7.0)))
				var p := turn * Vector3(u, 0, 1.0)
				var down := r / 3.0
				cloth.add(turn * Vector3(u * EDGE, 0, EDGE + 0.012 * sin(u * 31.0) * down) + Vector3.UP * (_hang(Vector2(p.x, p.z)) - long * down), turn * Vector3.BACK, Color.WHITE, Vector2(u * 7.0, 2.0 + down), Vector2(0.0, down))
			if r > 0:
				cloth.join_rows(first + r * 57, first + (r - 1) * 57, 56)
	var silk := ShaderMaterial.new()
	silk.shader = load("res://shaders/building/part_silk.gdshader")
	cloth.add_smooth(made, silk)
	var drops := MeshBuilder.new()
	for side in 4:
		var turn := Basis(Vector3.UP, side * PI * 0.5)
		for i in 6:
			var u := (i + 1) / 7.0 * 2.0 - 1.0
			drops.ball(turn * Vector3(u * EDGE, _hang(Vector2(u, 1.0)) - 0.145, EDGE), Vector3(0.022, 0.034, 0.022), 6, 8, Growth.lit(AMBER, 0.75), Growth.lit(AMBER.lightened(0.3), 1.0))
		drops.ball(turn * Vector3(OUT, TOP + 0.10, OUT), Vector3(0.060, 0.080, 0.060), 8, 12, Growth.lit(AMBER, 0.7), Growth.lit(AMBER.lightened(0.2), 0.8))
	drops.add_smooth(made, Coral._shell())
	b.whole = made
	b.solid(Vector3(0, TOP - 0.02, 0), Vector3(EDGE * 2.0, 0.06, EDGE * 2.0))


## How high the cloth is at a place of it, -1 to 1: it sags in the middle and between the posts.
static func _hang(p: Vector2) -> float:
	return 2.37 - 0.17 * (1.0 - p.x * p.x) * (1.0 - p.y * p.y) - 0.035 * ((1.0 - p.x * p.x) * absf(p.y) + (1.0 - p.y * p.y) * absf(p.x))


# --- Pearl fountain -------------------------------------------------------------------

## A basin, a bowl like a shell from which the water falls, and an open shell with a pearl on top. The front is +z.
static func _pearl_fountain(b: RefCounted) -> void:
	var made := ArrayMesh.new()
	var stone := MeshBuilder.new()
	var rows := []
	for step: Array in [[1.10, -0.04], [1.10, 0.05], [1.06, 0.09], [0.98, 0.12], [0.95, 0.17], [0.95, 0.31], [0.99, 0.36], [1.09, 0.40], [1.11, 0.44], [1.09, 0.48], [1.02, 0.49], [0.94, 0.47], [0.91, 0.42], [0.90, 0.28], [0.0, 0.26]]:
		rows.append([step[0], step[1], Color(1, 1, 1, 0), 1.0])
	Growth.lathe(stone, Transform3D.IDENTITY, rows, 48)
	rows = []
	for step: Array in [[0.27, 0.27], [0.27, 0.43], [0.20, 0.47], [0.13, 0.56], [0.105, 0.68], [0.13, 0.78], [0.20, 0.86], [0.24, 0.90], [0.0, 0.91]]:
		rows.append([step[0], step[1], Color(1, 1, 1, 0), 1.0])
	Growth.lathe(stone, Transform3D.IDENTITY, rows, 24)
	stone.add_smooth(made, Carving.stone_of("karst", "goods_karst", Color(1.0, 0.95, 0.97), 0.0, 0.45, 1.35, 0.35))

	var shell := MeshBuilder.new()
	_shell_bowl(shell, 0.90, 0.62)
	var back := shell.verts.size()
	Coral._valve(shell, 1.5, -1.0, 3, Color(0.86, 0.52, 0.62, 0.0), Color(1.0, 0.74, 0.88, 0.0))
	for v in range(back, shell.verts.size()):
		shell.verts[v] = shell.verts[v] * 0.29 + Vector3(0, 1.17, -0.10)
	var pearl := MeshBuilder.new()
	pearl.ball(Vector3(0, 1.305, 0.04), Vector3.ONE * 0.135, 16, 24, Growth.lit(Coral.PEARL, 0.55), Growth.lit(Color(0.80, 0.72, 1.0), 0.55))
	shell.tube(Growth.along([Vector3(0, 0.90, 0), Vector3(0, 1.02, 0), Vector3(0, 1.19, 0.04)], 8), Growth.radii([0.13, 0.065, 0.115], 8), 14, Coral.CREAM, Coral.CREAM)
	for i in 12: # pearls around the basin
		var angle := TAU * (i + 0.5) / 12.0
		pearl.ball(Vector3(cos(angle), 0, sin(angle)) * 0.955 + Vector3.UP * 0.24, Vector3.ONE * 0.042, 7, 10, Growth.lit(Coral.PEARL, 0.35), Growth.lit(Color(0.84, 0.78, 1.0), 0.35))
	shell.add_smooth(made, Coral._shell())
	pearl.add_smooth(made, Growth.flesh("goods_pearl", "reefsand", 0.45, 0.05, 0.76, 0.35, 1.0))

	var rings := MeshBuilder.new()
	_hoop(rings, Vector3(0, 0.145, 0), 0.968, 0.014, Basis.IDENTITY, 48)
	_hoop(rings, Vector3(0, 0.335, 0), 0.966, 0.014, Basis.IDENTITY, 48)
	_hoop(rings, Vector3(0, 0.68, 0), 0.112, 0.020, Basis.IDENTITY, 24)
	_add_metal(made, rings, "gold")

	var water := MeshBuilder.new()
	_disc(water, 0.405, 0.915)
	_disc(water, 1.015, 0.545)
	var pool := Props.material("water", "goods")
	pool.set_shader_parameter("deep", Color(0.05, 0.32, 0.42))
	pool.set_shader_parameter("shallow", Color(0.26, 0.70, 0.74))
	pool.set_shader_parameter("glow", 0.12)
	water.add_raw(made, pool)
	var falls := MeshBuilder.new()
	for i in RIBS:
		var angle := TAU * (i + 0.5) / RIBS
		var out := Vector3(cos(angle), 0, sin(angle))
		var side := Vector3(-out.z, 0, out.x)
		var first := falls.verts.size()
		for k in 9:
			var t := k / 8.0
			var at := out * lerpf(0.545, 0.80, t) + Vector3.UP * (1.035 + 0.05 * t - 0.68 * t * t)
			var wide := lerpf(0.065, 0.048, t)
			var normal := (out + Vector3.UP * (1.0 - t)).normalized()
			falls.add(at - side * wide, normal, Color.WHITE, Vector2(0.18, t * 0.62 + 0.03))
			falls.add(at + side * wide, normal, Color.WHITE, Vector2(0.82, t * 0.62 + 0.03))
			if k > 0:
				var n := first + k * 2
				falls.indices.append_array([n - 2, n - 1, n + 1, n - 2, n + 1, n])
	falls.add_raw(made, Props.material("prop_waterfall", "goods"))
	b.whole = made
	b.solid(Vector3(0, 0.24, 0), Vector3(1.6, 0.50, 2.1))
	b.solid(Vector3(0, 0.24, 0), Vector3(2.1, 0.50, 1.6))
	b.solid(Vector3(0, 0.96, 0), Vector3(0.86, 1.0, 0.86))


const RIBS := 9


## A round bowl with ribs like a shell, and lips between them where the water runs over.
static func _shell_bowl(m: MeshBuilder, foot: float, radius: float) -> void:
	const SIDES := RIBS * 8
	for face in 2:
		var first := m.verts.size()
		for r in 9:
			var v := r / 8.0
			for s in SIDES + 1:
				var angle := TAU * (s % SIDES) / SIDES
				var rib := cos(angle * RIBS) # 1 on a rib, -1 in a lip
				var far := radius * v * (1.0 + 0.045 * rib * v)
				var high := foot + 0.17 * pow(v, 1.7) + 0.022 * rib * v * v + (0.018 if face == 1 else 0.0) * (1.0 - v)
				var color := Color(0.80, 0.46, 0.55, 0.0).lerp(Coral.CREAM, 0.25 + 0.4 * v + 0.2 * rib) if face == 0 else Growth.lit(Color(0.96, 0.76, 0.87), 0.06)
				m.add(Vector3(cos(angle) * far, high, sin(angle) * far), Vector3.DOWN if face == 0 else Vector3.UP, color, Vector2.ZERO, Vector2(1.0, 1.0))
			if r > 0:
				if face == 0:
					m.join_rows(first + (r - 1) * (SIDES + 1), first + r * (SIDES + 1), SIDES)
				else:
					m.join_rows(first + r * (SIDES + 1), first + (r - 1) * (SIDES + 1), SIDES)


static func _disc(m: MeshBuilder, high: float, radius: float) -> void:
	var first := m.verts.size()
	m.add(Vector3(0, high, 0), Vector3.UP, Color.WHITE, Vector2(0.5, 0.5))
	for i in 33:
		var way := Vector2.from_angle(TAU * i / 32.0)
		m.add(Vector3(way.x * radius, high, way.y * radius), Vector3.UP, Color.WHITE, way * 0.5 + Vector2(0.5, 0.5))
		if i > 0:
			m.indices.append_array([first, first + i, first + i + 1])


# --- Marrowstone arch -------------------------------------------------------------------

## Two pairs of ribs that meet above the way, with amber marrow in them and a drop of resin that hangs down as a lamp.
static func _marrow_arch(b: RefCounted) -> void:
	for side: float in [-1.0, 1.0]:
		b.piece("ashlar", Vector3(side * 1.22, 0.13, 0), Vector3(0.62, 0.34, 0.84), "rrnrrr", 0.05)
		b.piece("trim", Vector3(side * 1.22, 0.34, 0), Vector3(0.50, 0.12, 0.70), "rrnrrr", 0.03)
	var made: ArrayMesh = b.mesh()
	var bone := MeshBuilder.new()
	var amber := MeshBuilder.new()
	var gold := MeshBuilder.new()
	var rng := _rng(12)
	var lumps := Carving.noise(5, 1.4, 2)
	for side: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			# The great ribs cross at the top; their ends rise beyond it like horns.
			var line := Carving.curve([Vector3(side * 1.18, 0.30, z * 0.20), Vector3(side * 1.36, 0.95, z * 0.21), Vector3(side * 1.30, 1.70, z * 0.18), Vector3(side * 0.88, 2.42, z * 0.12), Vector3(side * 0.16, 2.80, z * 0.09), Vector3(-side * 0.42, 2.98, z * 0.13), Vector3(-side * 0.70, 3.28, z * 0.20)], 34)
			Carving.loft(bone, line, Carving.sizes([Vector2(0.120, 0.150), Vector2(0.085, 0.120), Vector2(0.075, 0.110), Vector2(0.070, 0.100), Vector2(0.062, 0.085), Vector2(0.044, 0.052), Vector2(0.005, 0.005)], 34), Vector3.BACK, 12, [Bones.OLD, Bones.IVORY], 0.25, lumps)
		var at := Carving.curve([Vector3(side * 1.18, 0.30, 0), Vector3(side * 1.36, 0.95, 0), Vector3(side * 1.30, 1.70, 0), Vector3(side * 0.88, 2.42, 0), Vector3(side * 0.16, 2.80, 0), Vector3(-side * 0.42, 2.98, 0), Vector3(-side * 0.70, 3.28, 0)], 100)
		for i in 7: # marrow between the two ribs of a side
			var p := at[9 + int(i * 8.5)]
			var out := (p - Vector3(0, 1.2, 0)) * Vector3(1, 1, 0)
			Props._crystal(amber, p - out.normalized() * 0.10, (out.normalized() + Vector3(0, 0.55, 0.25 * (1 if i % 2 == 0 else -1))).normalized(), 0.42 - 0.022 * i, 0.105 - 0.006 * i, Color(1.0, 0.52, 0.12).lightened(rng.randf() * 0.12), rng)
		for z: float in [-1.0, 1.0]:
			_hoop(gold, Vector3(side * 1.255, 0.55, z * 0.205), 0.165, 0.022, Basis(Vector3.BACK, side * -0.24), 24)
	# What hangs in the middle.
	gold.tube(PackedVector3Array([Vector3(0, 2.74, 0), Vector3(0, 2.52, 0)]), PackedFloat32Array([0.009, 0.009]), 6, PLAIN, PLAIN)
	_hoop(gold, Vector3(0, 2.49, 0), 0.040, 0.012, Basis.IDENTITY, 16)
	for i in 5:
		var out := Vector3(cos(TAU * i / 4.0), 0, sin(TAU * i / 4.0)) * (0.0 if i == 4 else 1.0)
		Props._crystal(amber, Vector3(0, 2.50, 0) + out * 0.03, Vector3.DOWN + out * 0.42, 0.34 if i == 4 else 0.20, 0.062 if i == 4 else 0.040, Color(1.0, 0.50, 0.10), rng)
	_add_metal(made, gold, "gold")
	_add_bone(made, bone)
	var hot := Props.material("prop_crystal", "goods_amber")
	hot.set_shader_parameter("glow", 1.9)
	amber.add_raw(made, hot)
	b.whole = made
	for side: float in [-1.0, 1.0]:
		b.solid(Vector3(side * 1.22, 0.20, 0), Vector3(0.62, 0.42, 0.84))
		b.solid(Vector3(side * 1.31, 1.20, 0), Vector3(0.28, 1.70, 0.62))
		b.solid(Vector3(side * 0.92, 2.36, 0), Vector3(0.95, 0.24, 0.46), Basis(Vector3.BACK, -side * 0.82))
	b.solid(Vector3(0, 2.86, 0), Vector3(1.0, 0.26, 0.40))
