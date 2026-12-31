extends Node3D
## The world below the surface of the lakes: haze, light and the surface from below (shaders/world/underwater.gdshader),
## bubbles, weed and fish. Nothing of it is drawn or worked out while the camera is above the water.
## The water itself is part of the islands (land.gd), diving is in player.gd.

const Gfx := preload("res://scripts/core/gfx.gd")
const MeshBuilder := preload("res://scripts/world/world_mesh.gd")
const Props := preload("res://scripts/world/world_props.gd")

const EDGE := 0.16 ## metres above the surface where the picture of the waterline begins
const LEAVES := [Color(0.10, 0.34, 0.16), Color(0.16, 0.40, 0.12), Color(0.07, 0.33, 0.27), Color(0.42, 0.20, 0.24), Color(0.38, 0.33, 0.10)]
const SHOALS := 5 ## for each lake at most
const SHOAL := 13
const WARM := 6
const NEAR := 26.0 ## metres to a lake at which it is filled with life
const STEP_USEC := 1500 ## time for that in one frame

var under := false ## whether the camera is in the water
var level := -1000.0 ## of the surface above the camera

var _main: Node
var _screen: MeshInstance3D
var _look: ShaderMaterial
var _bubbles: GPUParticles3D
var _specks: GPUParticles3D
var _bubble_look: ShaderMaterial
var _life := {} # land -> Node3D with weed and fish
var _warm := WARM # frames at the start in which all of it is drawn once, so that the first dive does not stutter
var _samples: Node3D # one weed and one fish for that
var _growing: Node3D # the land whose lakes are being filled
var _wait := 0.0


func setup(main: Node) -> void:
	_main = main


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS # a photo camera moves while everything stands still
	_look = ShaderMaterial.new()
	_look.shader = load("res://shaders/world/underwater.gdshader")
	_look.set_shader_parameter("ripples", load("res://assets/water/ripples.png"))
	_look.render_priority = -128 # before all other things that one can see through, they are close by
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	_screen = _node(quad, _look)
	_screen.custom_aabb = AABB(Vector3.ONE * -4000.0, Vector3.ONE * 8000.0) # the shader puts it over the screen
	_build_particles()
	_samples = Node3D.new()
	add_child(_samples)
	var tiny := Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.01), Vector3.ZERO)
	_samples.add_child(_crowd(_weed_mesh(), Props.material("water_weed"), [[tiny, Color.WHITE]], false))
	_samples.add_child(_crowd(_fish_mesh(), Props.material("water_fish"), [[tiny, Color.WHITE, Color(0, 0.01, 0, 0.1)]], true))


func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null or _main.world == null:
		return
	var eye := camera.global_position
	var player: CharacterBody3D = _main.player
	level = _main.world.water_level(eye)
	if level < -900.0 and player and player.diving:
		level = player.surface # at the very edge of a lake
	under = eye.y < level
	var shown := eye.y < level + EDGE
	_warm = maxi(_warm - 1, 0)
	_screen.visible = shown or _warm > 0
	for land: Node3D in _life:
		if is_instance_valid(land):
			_life[land].visible = shown
	_bubbles.visible = shown or _warm > 0
	_specks.visible = shown or _warm > 0
	_bubbles.emitting = _warm > 0 or shown and player != null and player.immersed > 1.85
	_specks.emitting = shown or _warm > 0
	if _main.effects:
		_main.effects.dry(not under)
	if _samples:
		_samples.global_position = eye - camera.global_basis.z * 2.0
		_bubbles.global_position = _samples.global_position
		_specks.global_position = _samples.global_position
		if _warm == 0:
			_samples.queue_free()
			_samples = null
	_wait -= delta
	if _wait <= 0.0 or shown:
		_wait = 0.5
		_look_for_lake(eye)
	if not shown:
		return
	_light()
	_specks.global_position = eye - camera.global_basis.z * 4.0
	if player:
		_bubbles.global_position = player.mouth()


func _light() -> void:
	var light: Dictionary = _main.atmosphere.light_in_water() if _main.atmosphere else {}
	var sun: Color = light.get("light", Color.WHITE)
	var share := clampf(sun.get_luminance(), 0.0, 1.0)
	var brightness: float = lerpf(0.07, 1.0, pow(share, 1.4)) * (1.0 - 0.75 * float(light.get("cave", 0.0)))
	_look.set_shader_parameter("level", level)
	_look.set_shader_parameter("sun_way", light.get("way", Vector3(0.3, 0.9, 0.2)))
	_look.set_shader_parameter("sun_light", Vector3(sun.r, sun.g, sun.b) * (1.0 - float(light.get("cave", 0.0))))
	for key: String in ["sky_high", "sky_low"]:
		var sky: Color = light.get(key, Color(0.4, 0.6, 0.9)).srgb_to_linear()
		_look.set_shader_parameter(key, Vector3(sky.r, sky.g, sky.b))
	_look.set_shader_parameter("brightness", brightness)
	_look.set_shader_parameter("shafts", [0, 5, 7, 10][clampi(_step(), 0, 3)])
	_bubble_look.set_shader_parameter("level", level)
	_bubble_look.set_shader_parameter("brightness", lerpf(0.25, 1.0, share))


## 0 low, 1 medium, 2 high, 3 ultra.
func _step() -> int:
	if Gfx.instance == null:
		return 1
	if float(Gfx.instance.value("render_scale")) < 0.8 or not Gfx.instance.value("shadows"):
		return 0
	return int(Gfx.instance.value("clouds"))


func _node(mesh: Mesh, look: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = look
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(node)
	return node


# --- Bubbles and specks ---------------------------------------------------------

func _build_particles() -> void:
	_bubble_look = ShaderMaterial.new()
	_bubble_look.shader = load("res://shaders/effects/fx_bubble.gdshader")
	var rise := ParticleProcessMaterial.new()
	rise.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	rise.emission_sphere_radius = 0.09
	rise.direction = Vector3.UP
	rise.spread = 40.0
	rise.initial_velocity_min = 0.2
	rise.initial_velocity_max = 0.6
	rise.gravity = Vector3(0, 0.55, 0)
	rise.turbulence_enabled = true
	rise.turbulence_noise_strength = 0.6
	rise.turbulence_noise_scale = 2.0
	rise.turbulence_influence_min = 0.03
	rise.turbulence_influence_max = 0.09
	rise.scale_min = 0.25
	rise.scale_max = 1.0
	_bubbles = _particles(26, 3.6, rise, 0.085, _bubble_look, AABB(Vector3(-4, -2, -4), Vector3(8, 9, 8)))
	_bubbles.explosiveness = 0.45

	var drift := ParticleProcessMaterial.new()
	drift.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	drift.emission_box_extents = Vector3(6, 3, 6)
	drift.direction = Vector3(1, 0.2, 0.4)
	drift.spread = 90.0
	drift.initial_velocity_min = 0.01
	drift.initial_velocity_max = 0.10
	drift.gravity = Vector3.ZERO
	drift.scale_min = 0.35
	drift.scale_max = 1.0
	drift.color = Color(0.60, 0.95, 0.90, 1.0)
	_specks = _particles(150, 7.0, drift, 0.030, Props.material("effects/fx_mote", "water"), AABB(Vector3(-9, -6, -9), Vector3(18, 12, 18)))
	_specks.preprocess = 7.0


func _particles(amount: int, lifetime: float, process: ParticleProcessMaterial, size: float, look: Material, bounds: AABB) -> GPUParticles3D:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	var emitter := GPUParticles3D.new()
	emitter.amount = amount
	emitter.lifetime = lifetime
	emitter.randomness = 1.0
	emitter.fixed_fps = 0
	emitter.local_coords = false
	emitter.process_material = process
	emitter.draw_pass_1 = quad
	emitter.material_override = look
	emitter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	emitter.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	emitter.visibility_aabb = bounds
	emitter.emitting = false
	emitter.process_mode = PROCESS_MODE_PAUSABLE
	add_child(emitter)
	return emitter


# --- Weed and fish ----------------------------------------------------------------

## Is there a lake close by that nobody has been in yet? Filling it takes a while, so it begins before one dives.
func _look_for_lake(eye: Vector3) -> void:
	if _growing != null:
		return
	for i in 9:
		var land: Node3D = _main.world.lake_at(eye + (Vector3(cos(TAU * i / 8.0), 0.0, sin(TAU * i / 8.0)) * NEAR if i < 8 else Vector3.ZERO))
		if land != null and not _life.has(land):
			_grow(land)
			return


## Fills the lakes of an island, a little in every frame.
func _grow(land: Node3D) -> void:
	_growing = land
	var life := Node3D.new()
	life.name = "WaterLife"
	life.visible = under
	land.add_child(life)
	_life[land] = life
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(land.get("id"))
	var weed := []
	var deep: Array[Vector3] = [] # on the ground, with 2 m of water above
	var until := Time.get_ticks_usec() + STEP_USEC
	for x in range(ceili(-land.half) + 1, floori(land.half) - 1):
		if Time.get_ticks_usec() > until:
			await get_tree().process_frame
			if not is_instance_valid(life) or not is_inside_tree():
				_growing = null
				return
			until = Time.get_ticks_usec() + STEP_USEC
		for z in range(ceili(-land.half) + 1, floori(land.half) - 1):
			var surface: float = land.surface_at(x, z)
			if surface < -900.0:
				continue
			var at := Vector3(x + rng.randf_range(-0.45, 0.45), 0.0, z + rng.randf_range(-0.45, 0.45))
			at.y = land.height_at(at.x, at.z)
			var depth := surface - at.y
			if depth > 2.4:
				deep.append(Vector3(at.x, at.y, at.z))
			var crowd := sin(x * 0.31 + 1.7) * cos(z * 0.27) + sin((x + z) * 0.13) # beds with free ground in between
			if depth < 1.0 or rng.randf() > 0.10 + 0.52 * smoothstep(-0.1, 0.9, crowd):
				continue
			var high := minf(rng.randf_range(0.5, 1.7) * (1.0 + 0.5 * maxf(crowd, 0.0)), depth - 0.45)
			var turn := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(lerpf(0.7, 1.15, rng.randf()) * lerpf(1.0, high, 0.35), high, lerpf(1.0, high, 0.35)))
			var color: Color = LEAVES[int(absf(sin(x * 0.09) + cos(z * 0.11)) * 2.4 + rng.randf() * 1.2) % LEAVES.size()]
			weed.append([Transform3D(turn, at + Vector3.DOWN * 0.04), color.lerp(Color.WHITE, rng.randf() * 0.08)])
	await get_tree().process_frame
	_growing = null
	if not is_instance_valid(life):
		return
	if not weed.is_empty():
		life.add_child(_crowd(_weed_mesh(), Props.material("water_weed"), weed, false))
	var fish := []
	var middles: Array[Vector3] = []
	for i in 60:
		if deep.is_empty() or middles.size() >= SHOALS:
			break
		var at: Vector3 = deep[rng.randi() % deep.size()]
		var surface: float = land.surface_at(at.x, at.z)
		if middles.any(func(other: Vector3) -> bool: return Vector2(other.x - at.x, other.z - at.z).length() < 8.0):
			continue
		var wide := 0.0 # how far they can swim without touching the ground
		var middle := Vector3(at.x, lerpf(at.y, surface, 0.5), at.z)
		while wide < 4.5 and range(12).all(func(k: int) -> bool:
				var way := Vector2.from_angle(TAU * k / 12.0) * (wide + 0.9)
				return land.surface_at(at.x + way.x, at.z + way.y) > -900.0 and land.height_at(at.x + way.x, at.z + way.y) < middle.y - 0.75):
			wide += 0.3
		if wide < 1.2:
			continue
		middles.append(middle)
		var kind: Color = [Color(1.0, 0.30, 0.10), Color(0.10, 0.45, 1.0), Color(1.0, 0.62, 0.06), Color(0.90, 0.16, 0.45)][middles.size() % 4]
		var way := 1.0 if rng.randf() < 0.5 else -1.0
		var start := rng.randf()
		for k in SHOAL:
			var radius := wide * rng.randf_range(0.55, 0.86)
			var size := rng.randf_range(0.20, 0.34)
			fish.append([Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * size), middle), kind,
				Color(start + rng.randf() * 0.30, radius, rng.randf_range(-0.42, 0.42), way * rng.randf_range(0.9, 1.1) * 0.85 / wide)])
	if not fish.is_empty():
		life.add_child(_crowd(_fish_mesh(), Props.material("water_fish"), fish, true))


func _crowd(mesh: Mesh, look: Material, rows: Array, swims: bool) -> MultiMeshInstance3D:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.use_custom_data = swims
	many.mesh = mesh
	many.instance_count = rows.size()
	var spots := PackedVector3Array()
	for i in rows.size():
		many.set_instance_transform(i, rows[i][0])
		spots.append((rows[i][0] as Transform3D).origin)
		many.set_instance_color(i, rows[i][1])
		if swims:
			many.set_instance_custom_data(i, rows[i][2])
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.set_meta("spots", spots)
	node.material_override = look
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	node.extra_cull_margin = 6.0 # they move in the shader
	return node


## A bunch of seven ribbons, one metre high. The alpha of the colour is how much the tips shine at night.
static func _weed_mesh() -> ArrayMesh:
	var b := MeshBuilder.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for k in 7:
		var turn := TAU * k / 7.0 + rng.randf() * 0.6
		var out := Vector3(cos(turn), 0, sin(turn))
		var side := Vector3(-sin(turn), 0, cos(turn)).rotated(Vector3.UP, rng.randf_range(-0.7, 0.7))
		var root := out * rng.randf_range(0.02, 0.15)
		var high := rng.randf_range(0.5, 1.0)
		var wide := rng.randf_range(0.035, 0.065)
		var first := b.verts.size()
		for i in 7:
			var t := i / 6.0
			var middle := root + Vector3.UP * high * t + out * (0.16 * t * t + 0.02 * sin(t * 9.0))
			var half := wide * (0.55 + 1.1 * t) * sqrt(maxf(1.0 - t * t * t, 0.0)) + 0.002
			for s: float in [-1.0, 1.0]:
				b.add(middle + side * half * s + out * 0.012 * absf(s), (out + Vector3.UP * 0.4).normalized(), Color(1, 1, 1, high), Vector2(s * 0.5 + 0.5, t * high), Vector2(rng.randf() * 0.02 + k * 0.23, 1.0))
			if i > 0:
				var row := first + i * 2
				b.indices.append_array([row - 2, row - 1, row, row - 1, row + 1, row])
	var mesh := ArrayMesh.new()
	b.add_raw(mesh, null)
	return mesh


## A little fish one metre long, the head at -Z: a slim body, fins like small sails, a line that shines.
static func _fish_mesh() -> ArrayMesh:
	var b := MeshBuilder.new()
	var sides := 8
	var rows := [[-0.50, 0.010, 0.010], [-0.42, 0.065, 0.085], [-0.26, 0.105, 0.165], [-0.04, 0.110, 0.190], [0.16, 0.075, 0.130], [0.32, 0.035, 0.060], [0.42, 0.018, 0.045]]
	for i in rows.size():
		for s in sides + 1:
			var angle := TAU * s / sides
			var out := Vector3(cos(angle), sin(angle), 0)
			var stripe := absf(out.y - 0.1) < 0.35 # along the side
			var shade := Color(1, 1, 1, 0.0) if out.y < 0.3 else Color(0.42, 0.44, 0.60, 0.0)
			if stripe:
				shade = Color(1.6, 1.6, 1.6, 0.9)
			b.add(Vector3(out.x * rows[i][1], out.y * rows[i][2], rows[i][0]), Vector3(out.x / 0.6, out.y, -0.25 if i < 3 else 0.2).normalized(), shade, Vector2(s / float(sides), i / 6.0))
		if i > 0:
			b.join_rows((i - 1) * (sides + 1), i * (sides + 1), sides)
	for fin: Array in [[Vector3(0, 0, 0.38), Vector3(0, 0.24, 0.66), Vector3(0, 0.02, 0.52)], [Vector3(0, 0, 0.38), Vector3(0, 0.02, 0.52), Vector3(0, -0.22, 0.64)],
			[Vector3(0, 0.17, -0.12), Vector3(0, 0.34, 0.12), Vector3(0, 0.12, 0.16)], [Vector3(0.09, -0.04, -0.20), Vector3(0.27, -0.12, 0.02), Vector3(0.10, -0.07, -0.06)],
			[Vector3(-0.09, -0.04, -0.20), Vector3(-0.27, -0.12, 0.02), Vector3(-0.10, -0.07, -0.06)]]:
		var first := b.verts.size()
		for at: Vector3 in fin:
			b.add(at, Vector3(0.8, 0.6, 0.0), Color(0.75, 0.80, 0.95, 0.25), Vector2.ZERO)
		b.indices.append_array([first, first + 1, first + 2])
	for side: float in [-1.0, 1.0]: # eyes
		b.ball(Vector3(side * 0.075, 0.035, -0.37), Vector3(0.018, 0.026, 0.026), 3, 5, Color(0.02, 0.02, 0.04, 0.0), Color(0.02, 0.02, 0.04, 0.0))
	var mesh := ArrayMesh.new()
	b.add_raw(mesh, null)
	return mesh
