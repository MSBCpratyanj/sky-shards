extends Node3D
## Particle effects: gathering, placing, breaking, footsteps, landing, floating dust, fireflies.
##
## Every effect has a small pool of one-shot emitters that are reused in turn, so calls are
## cheap, never allocate and are safe at any rate. gfx "particles" scales the amounts.

const Gfx = preload("res://scripts/core/gfx.gd")
const Mats = preload("res://scripts/core/materials.gd")
const Fruit = preload("res://scripts/gathering/fruit_crop.gd")

const DUST_COLORS := { "wood": Color(0.80, 0.66, 0.50), "stone": Color(0.74, 0.70, 0.82), "crystal": Color(0.60, 0.92, 0.92), "shadow": Color(0.20, 0.12, 0.34) }
const WATER := Color(0.86, 0.96, 0.98)
const GROUND_DUST := Color(0.70, 0.74, 0.76)
const LEAF_COLORS: Array[Color] = [Color(1.0, 0.42, 0.66), Color(1.0, 0.62, 0.30), Color(0.72, 0.50, 0.98)]
const LANDING_SPEED := 3.0 # slower landings raise no dust

var _dry := true ## the camera is not under water
var _pools := {} # effect name -> Array of GPUParticles3D
var _next := {} # effect name -> index of the emitter to use next
const GLOW := Color(0.45, 1.0, 0.95) ## of the short lights

var _lights: Array[OmniLight3D] = []
var _light_tweens: Array[Tween] = []
var _next_light := 0
var _motes: GPUParticles3D
var _fireflies: GPUParticles3D
var _amount := 1.0
var _sprites := {}


func _ready() -> void:
	_build_pools()
	_build_lights()
	_build_ambient()
	if Gfx.instance != null:
		Gfx.instance.changed.connect(_on_gfx_changed)
	_on_gfx_changed()
	_prewarm()


# --- Effects ----------------------------------------------------------------

func gather(at: Vector3, resource: String) -> void:
	match "berry" if Fruit.is_fruit(resource) else resource:
		"wood":
			_emit("chips", at)
			_emit("leaves", at + Vector3.UP * 1.3)
			_emit("dust_wood", at)
		"berry":
			_emit("bush", at)
			_emit("juice", at)
		"crystal", "marrowstone", "prism_salt", "pearl":
			_emit("gems", at)
			_emit("sparks", at)
			_emit("dust_crystal", at)
			_flash(at, 1.3)
		"glowcap", "silkpetal":
			_emit("leaves", at)
			_emit("sparks", at)
		"sunglass", "rime", "emberstone":
			_emit("gems", at)
			_emit("sparks", at)
			_emit("dust_stone", at)
			_flash(at, 1.3)
		_:
			_emit("shards", at)
			_emit("dust_stone", at)


## `kind` is wood, stone or crystal.
func part_placed(at: Vector3, kind: String) -> void:
	_emit("ring_" + kind, at)
	_emit("dust_" + kind, at)
	if kind == "crystal":
		_emit("glints", at)


func part_loosened(at: Vector3, kind: String) -> void:
	_emit("dust_" + kind, at)
	_emit("chips" if kind == "wood" else ("sparks" if kind == "crystal" else "shards"), at, 0.4)


func part_removed(at: Vector3, kind: String) -> void:
	match kind:
		"wood":
			_emit("chips", at)
		"crystal":
			_emit("gems", at)
			_emit("sparks", at)
			_flash(at, 1.1)
		_:
			_emit("shards", at)
	_emit("dust_" + kind, at)


## An island has arrived: dust and stones along the line where it touches.
func docked(seam: PackedVector3Array) -> void:
	for i in seam.size():
		_emit("dust_stone" if i % 2 == 0 else "ring_stone", seam[i])
		if i % 2 == 0:
			_emit("shards", seam[i])
	_emit("glints", seam[seam.size() / 2] + Vector3.UP)


## Earth that falls off an island on the move.
func crumble(at: Vector3) -> void:
	_emit("shards", at)
	_emit("dust_stone", at)


## A shadow creature comes or goes.
func smoke(at: Vector3) -> void:
	_emit("dust_shadow", at)
	_emit("embers", at)


## A blow has landed.
func struck(at: Vector3) -> void:
	_emit("embers", at)
	_flash(at, 0.8)


## A bolt leaves a weapon, or a weapon hits something: "zap" is cyan, "blaze" golden, "thrust" flies on along `way`.
func zap(at: Vector3, strength: float, light: float, kind := "zap", way := Vector3.ZERO) -> void:
	if kind == "thrust" and way.length_squared() > 0.5:
		for emitter: GPUParticles3D in _pools["thrust"]:
			emitter.global_basis = Basis.looking_at(way, Vector3.UP if absf(way.y) < 0.98 else Vector3.RIGHT)
	_emit(kind, at, strength)
	if light > 0.0:
		_flash(at, light, Color(1.0, 0.66, 0.30) if kind == "blaze" else GLOW)


## Something green has been touched by a creature's ability.
func leaves(at: Vector3) -> void:
	_emit("bush", at)
	_emit("glints", at)


func hearts(at: Vector3) -> void:
	_emit("hearts", at)


## Under a creature: a little when it hops or digs, much when it appears.
func creature_dust(at: Vector3, much: bool) -> void:
	if much:
		_emit("dust_crystal", at)
		_emit("glints", at)
	else:
		_emit("step", at + Vector3.UP * 0.04)


func footstep(at: Vector3) -> void:
	_emit("step", at + Vector3.UP * 0.04)


## Somebody falls into water or moves through it; 1 is a fall from high up.
func splash(at: Vector3, strength: float) -> void:
	_emit("ripple", at + Vector3.UP * 0.05)
	_emit("drops", at + Vector3.UP * 0.05, clampf(strength, 0.1, 1.0))
	if strength > 0.3:
		_emit("spray", at + Vector3.UP * 0.1, strength)


func landed(at: Vector3, speed: float) -> void:
	if absf(speed) < LANDING_SPEED:
		return
	var strength := clampf(absf(speed) / 10.0, 0.4, 1.0)
	_emit("land", at + Vector3.UP * 0.05, strength)


# --- Pools ------------------------------------------------------------------

func _emit(effect: String, at: Vector3, strength := 1.0) -> void:
	if _amount <= 0.0 or not _pools.has(effect) or not at.is_finite():
		return
	var pool: Array = _pools[effect]
	var emitter: GPUParticles3D = pool[_next[effect]]
	_next[effect] = (_next[effect] + 1) % pool.size()
	emitter.global_position = at
	emitter.amount_ratio = clampf(_amount * strength, 0.05, 1.0)
	emitter.restart()
	emitter.emitting = true


func _build_pools() -> void:
	var chip := _chip_mesh()
	var chips := _burst(0.95, 0.34, Vector2(1.6, 4.0), 55.0, -11.0)
	chips.angular_velocity_min = -500.0
	chips.angular_velocity_max = 500.0
	_vary_scale(chips, 0.55, 1.3, _shrink_late())
	chips.color_initial_ramp = _colors([Color(1.0, 0.82, 0.60), Color(0.80, 0.56, 0.38), Color(1.0, 0.92, 0.76)])
	_add_pool("chips", 4, 26, 0.95, chips, chip, _solid("wood_planks", 0.85))

	var leaves := _burst(2.4, 0.75, Vector2(0.4, 1.7), 180.0, -1.5)
	leaves.damping_min = 0.6
	leaves.damping_max = 1.4
	leaves.turbulence_enabled = true
	leaves.turbulence_noise_strength = 1.6
	leaves.turbulence_noise_scale = 2.2
	leaves.turbulence_influence_min = 0.05
	leaves.turbulence_influence_max = 0.14
	leaves.angular_velocity_min = -220.0
	leaves.angular_velocity_max = 220.0
	_vary_scale(leaves, 0.6, 1.25, _shrink_late())
	leaves.color_initial_ramp = _colors(LEAF_COLORS)
	_add_pool("leaves", 3, 20, 2.4, leaves, _leaf_mesh(), _solid("leaves", 0.7, 0.25))

	var shards := _burst(0.9, 0.34, Vector2(1.6, 4.2), 60.0, -13.0)
	shards.angular_velocity_min = -420.0
	shards.angular_velocity_max = 420.0
	_vary_scale(shards, 0.4, 1.35, _shrink_late())
	shards.color_initial_ramp = _colors([Color(0.88, 0.84, 1.0), Color(0.62, 0.58, 0.76), Color(1.0, 0.96, 1.0)])
	_add_pool("shards", 4, 22, 0.9, shards, _pebble_mesh(), _solid("stone_block", 0.9))

	var gems := _burst(0.95, 0.32, Vector2(1.6, 3.8), 65.0, -9.0)
	gems.angular_velocity_min = -400.0
	gems.angular_velocity_max = 400.0
	_vary_scale(gems, 0.45, 1.2, _shrink_late())
	gems.color_initial_ramp = _colors([Color(0.08, 0.80, 0.74), Color(0.20, 0.55, 0.95), Color(0.80, 0.22, 0.80)])
	_add_pool("gems", 4, 16, 0.95, gems, _gem_mesh(), _solid("crystal", 0.2, 0.3))

	var sparks := _burst(0.85, 0.25, Vector2(1.2, 4.6), 180.0, -2.5)
	sparks.damping_min = 3.0
	sparks.damping_max = 6.0
	_vary_scale(sparks, 0.35, 1.0, _shrink_late())
	sparks.color_initial_ramp = _colors([Color(0.15, 0.95, 0.88), Color(0.35, 0.65, 1.0), Color(0.95, 0.35, 0.95)])
	sparks.color_ramp = _fade([Vector2(0, 1), Vector2(0.5, 0.9), Vector2(1, 0)])
	_add_pool("sparks", 4, 30, 0.85, sparks, _quad(0.11), _sprite("fx_glow"))

	var zap := sparks.duplicate() as ParticleProcessMaterial
	zap.color_initial_ramp = _colors([Color(0.20, 0.88, 1.0), Color(0.45, 1.0, 0.95), Color(0.75, 1.0, 1.0)])
	_add_pool("zap", 5, 14, 0.42, zap, _quad(0.085), _sprite("fx_glow"))
	var blaze := sparks.duplicate() as ParticleProcessMaterial
	blaze.color_initial_ramp = _colors([Color(1.0, 0.52, 0.10), Color(1.0, 0.76, 0.24), Color(1.0, 0.30, 0.10)])
	blaze.gravity = Vector3(0, 0.8, 0) # embers rise
	_add_pool("blaze", 4, 24, 0.75, blaze, _quad(0.10), _sprite("fx_glow"))
	var thrust := zap.duplicate() as ParticleProcessMaterial
	thrust.direction = Vector3.FORWARD
	thrust.spread = 24.0
	thrust.initial_velocity_min = 3.0
	thrust.initial_velocity_max = 8.5
	_add_pool("thrust", 3, 20, 0.45, thrust, _quad(0.095), _sprite("fx_glow"))

	var glints := _burst(0.7, 0.55, Vector2(0.3, 1.2), 180.0, 0.6)
	_vary_scale(glints, 0.3, 0.85, _curve([Vector2(0, 0), Vector2(0.25, 1), Vector2(1, 0)]))
	glints.color_initial_ramp = sparks.color_initial_ramp
	_add_pool("glints", 3, 12, 0.7, glints, _quad(0.11), _sprite("fx_glow"))

	var love := _burst(1.5, 0.22, Vector2(0.5, 1.0), 30.0, 0.35)
	love.damping_min = 0.4
	love.damping_max = 0.8
	love.angle_min = -18.0
	love.angle_max = 18.0
	_vary_scale(love, 0.6, 1.15, _curve([Vector2(0, 0), Vector2(0.15, 1.1), Vector2(0.7, 0.9), Vector2(1, 0)]))
	love.color_initial_ramp = _colors([Color(1.0, 0.42, 0.52), Color(1.0, 0.60, 0.62), Color(1.0, 0.36, 0.60)])
	_add_pool("hearts", 3, 6, 1.5, love, _quad(0.20), _sprite("fx_heart"))

	var embers := sparks.duplicate() as ParticleProcessMaterial
	embers.color_initial_ramp = _colors([Color(1.0, 0.24, 0.50), Color(1.0, 0.45, 0.35), Color(0.65, 0.25, 1.0)])
	_add_pool("embers", 4, 18, 0.85, embers, _quad(0.10), _sprite("fx_glow"))

	var rustle := leaves.duplicate() as ParticleProcessMaterial
	rustle.color_initial_ramp = _colors([Color(0.20, 0.52, 0.46), Color(0.42, 0.78, 0.52), Color(0.12, 0.38, 0.42)])
	_add_pool("bush", 2, 12, 1.6, rustle, _leaf_mesh(), _solid("leaves", 0.7, 0.05))

	var juice := glints.duplicate() as ParticleProcessMaterial
	juice.color_initial_ramp = _colors([Color(1.0, 0.45, 0.42), Color(1.0, 0.72, 0.35)])
	_add_pool("juice", 2, 10, 0.7, juice, _quad(0.11), _sprite("fx_glow"))

	for kind: String in DUST_COLORS:
		var color: Color = DUST_COLORS[kind]
		var cloud := _burst(1.1, 0.36, Vector2(0.3, 1.2), 180.0, 0.35)
		_make_puff(cloud, color, 0.27 if kind != "crystal" else 0.15)
		_vary_scale(cloud, 0.6, 1.15, _grow())
		_add_pool("dust_" + kind, 3, 16, 1.2, cloud, _quad(0.95), _sprite("fx_puff"))

		var ring := _ring(0.52, 0.45, Vector2(0.7, 1.4))
		_make_puff(ring, color, 0.34 if kind != "crystal" else 0.26)
		_vary_scale(ring, 0.55, 1.0, _grow())
		_add_pool("ring_" + kind, 3, 44, 0.9, ring, _quad(0.62), _sprite("fx_puff"))

	var step := _burst(0.6, 0.07, Vector2(0.15, 0.5), 70.0, 0.25)
	_make_puff(step, GROUND_DUST, 0.26)
	_vary_scale(step, 0.55, 1.0, _grow())
	_add_pool("step", 10, 7, 0.65, step, _quad(0.42), _sprite("fx_puff"))

	var land := _ring(0.25, 0.12, Vector2(1.2, 2.6))
	_make_puff(land, GROUND_DUST, 0.32)
	_vary_scale(land, 0.6, 1.2, _grow())
	_add_pool("land", 3, 48, 0.9, land, _quad(0.70), _sprite("fx_puff"))

	var ripple := _burst(1.5, 0.0, Vector2.ZERO, 0.0, 0.0)
	_vary_scale(ripple, 0.9, 1.1, _curve([Vector2(0, 0.15), Vector2(0.4, 0.65), Vector2(1, 1)]))
	ripple.color_initial_ramp = _colors([WATER])
	ripple.color_ramp = _fade([Vector2(0, 0.75), Vector2(0.4, 0.4), Vector2(1, 0)])
	var flat := PlaneMesh.new()
	flat.size = Vector2(2.9, 2.9)
	_add_pool("ripple", 8, 1, 1.5, ripple, flat, _sprite("fx_ripple"))
	var drops := _burst(0.7, 0.30, Vector2(1.6, 4.4), 38.0, -12.0)
	_vary_scale(drops, 0.4, 1.1, _shrink_late())
	drops.color_initial_ramp = _colors([WATER, Color.WHITE, WATER.darkened(0.1)])
	drops.color_ramp = _fade([Vector2(0, 1), Vector2(0.6, 0.9), Vector2(1, 0)])
	_add_pool("drops", 5, 44, 0.7, drops, _quad(0.13), _sprite("fx_puff"))
	var spray := _burst(0.9, 0.45, Vector2(0.8, 2.6), 40.0, -3.0)
	_make_puff(spray, WATER, 0.5)
	_vary_scale(spray, 0.6, 1.2, _grow())
	_add_pool("spray", 2, 22, 0.9, spray, _quad(0.85), _sprite("fx_puff"))


func _add_pool(effect: String, count: int, amount: int, lifetime: float,
		process: ParticleProcessMaterial, mesh: Mesh, material: Material) -> void:
	var pool := []
	for i in count:
		var emitter := GPUParticles3D.new()
		emitter.amount = amount
		emitter.lifetime = lifetime
		emitter.one_shot = true
		emitter.explosiveness = 0.97
		emitter.randomness = 0.3
		emitter.fixed_fps = 0
		emitter.local_coords = false
		emitter.process_material = process
		emitter.draw_pass_1 = mesh
		emitter.material_override = material
		emitter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		emitter.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		emitter.visibility_aabb = AABB(Vector3(-4, -4, -4), Vector3(8, 8, 8))
		emitter.emitting = false
		add_child(emitter)
		pool.append(emitter)
	_pools[effect] = pool
	_next[effect] = 0


## Runs every effect once deep below the island. The large bounds make it count as on
## screen, so the shaders are compiled now instead of at the first hit.
func _prewarm() -> void:
	var usual := AABB(Vector3(-4, -4, -4), Vector3(8, 8, 8))
	for effect: String in _pools:
		for emitter: GPUParticles3D in _pools[effect]:
			emitter.visibility_aabb = AABB(Vector3.ONE * -500.0, Vector3.ONE * 1000.0)
			emitter.position = Vector3(0, -80, 0)
			emitter.emitting = true
	for i in 6:
		await get_tree().process_frame
	for effect: String in _pools:
		for emitter: GPUParticles3D in _pools[effect]:
			emitter.visibility_aabb = usual


func _on_gfx_changed() -> void:
	_amount = float(Gfx.instance.value("particles")) if Gfx.instance != null else 1.0
	for ambient: GPUParticles3D in [_motes, _fireflies]:
		ambient.amount_ratio = clampf(_amount, 0.0, 1.0)
		ambient.emitting = _amount > 0.0
		ambient.visible = _amount > 0.0 and _dry


# --- Light flashes ----------------------------------------------------------

func _build_lights() -> void:
	for i in 3:
		var light := OmniLight3D.new()
		light.light_color = GLOW
		light.omni_range = 5.0
		light.light_specular = 0.3
		light.light_energy = 0.0
		light.visible = false
		add_child(light)
		_lights.append(light)
		_light_tweens.append(null)


func _flash(at: Vector3, energy: float, color := GLOW) -> void:
	var i := _next_light
	_next_light = (_next_light + 1) % _lights.size()
	if _light_tweens[i] != null:
		_light_tweens[i].kill()
	var light := _lights[i]
	light.global_position = at
	light.light_color = color
	light.light_energy = energy
	light.visible = true
	_light_tweens[i] = light.create_tween()
	_light_tweens[i].tween_property(light, "light_energy", 0.0, 0.55).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	_light_tweens[i].tween_callback(light.hide)


# --- Ambient ----------------------------------------------------------------

func _build_ambient() -> void:
	var drift := ParticleProcessMaterial.new()
	drift.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	drift.emission_box_extents = Vector3(9, 3.5, 9)
	drift.direction = Vector3(0.8, 0.15, 0.5)
	drift.spread = 60.0
	drift.initial_velocity_min = 0.05
	drift.initial_velocity_max = 0.35
	drift.gravity = Vector3.ZERO
	drift.turbulence_enabled = true
	drift.turbulence_noise_strength = 0.5
	drift.turbulence_noise_scale = 3.0
	drift.turbulence_influence_min = 0.01
	drift.turbulence_influence_max = 0.04
	drift.scale_min = 0.4
	drift.scale_max = 1.0
	drift.color_initial_ramp = _colors([Color(1.0, 0.93, 0.75), Color(1.0, 0.80, 0.86), Color(0.80, 1.0, 0.95)])
	_motes = _ambient(260, 11.0, drift, _quad(0.055), "fx_mote", AABB(Vector3(-14, -8, -14), Vector3(28, 16, 28)))

	var wander := drift.duplicate() as ParticleProcessMaterial
	wander.emission_box_extents = Vector3(10, 1.3, 10)
	wander.initial_velocity_max = 0.5
	wander.turbulence_noise_strength = 1.2
	wander.turbulence_influence_max = 0.09
	wander.color_initial_ramp = _colors([Color(0.75, 1.0, 0.45), Color(1.0, 0.90, 0.45), Color(0.50, 1.0, 0.85)])
	_fireflies = _ambient(110, 8.0, wander, _quad(0.34), "fx_firefly", AABB(Vector3(-16, -5, -16), Vector3(32, 10, 32)))


func _ambient(amount: int, lifetime: float, process: ParticleProcessMaterial, mesh: Mesh,
		shader: String, bounds: AABB) -> GPUParticles3D:
	var emitter := GPUParticles3D.new()
	emitter.amount = amount
	emitter.lifetime = lifetime
	emitter.preprocess = lifetime
	emitter.randomness = 1.0
	emitter.fixed_fps = 0
	emitter.local_coords = false
	emitter.process_material = process
	emitter.draw_pass_1 = mesh
	emitter.material_override = _sprite(shader)
	emitter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	emitter.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	emitter.visibility_aabb = bounds
	add_child(emitter)
	return emitter


## Dust and fireflies are not in the water. Called by underwater.gd.
func dry(yes: bool) -> void:
	if yes != _dry:
		_dry = yes
		for ambient: GPUParticles3D in [_motes, _fireflies]:
			ambient.visible = _amount > 0.0 and _dry


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	# Slightly ahead of the camera, where they are seen.
	var ahead := -camera.global_basis.z
	ahead.y = 0.0
	var centre := camera.global_position + ahead * 5.0
	_motes.global_position = centre
	_fireflies.global_position = centre + Vector3.DOWN * 0.8


# --- Particle materials -----------------------------------------------------

func _burst(lifetime: float, radius: float, speed: Vector2, spread: float,
		gravity: float) -> ParticleProcessMaterial:
	var material := ParticleProcessMaterial.new()
	material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	material.emission_sphere_radius = radius
	material.direction = Vector3.UP
	material.spread = spread
	material.initial_velocity_min = speed.x
	material.initial_velocity_max = speed.y
	material.gravity = Vector3(0, gravity, 0)
	material.lifetime_randomness = 0.35 if lifetime > 0.7 else 0.25
	material.angle_min = -180.0
	material.angle_max = 180.0
	return material


## A flat ring that spreads outwards.
func _ring(radius: float, inner: float, speed: Vector2) -> ParticleProcessMaterial:
	var material := _burst(0.8, 0.0, Vector2.ZERO, 0.0, 0.3)
	material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	material.emission_ring_axis = Vector3.UP
	material.emission_ring_height = 0.03
	material.emission_ring_radius = radius
	material.emission_ring_inner_radius = inner
	material.radial_velocity_min = speed.x
	material.radial_velocity_max = speed.y
	material.damping_min = speed.x * 1.6
	material.damping_max = speed.y * 1.8
	return material


func _make_puff(material: ParticleProcessMaterial, color: Color, alpha: float) -> void:
	if material.damping_max == 0.0:
		material.damping_min = 0.6
		material.damping_max = 1.4
	material.angular_velocity_min = -40.0
	material.angular_velocity_max = 40.0
	material.color_initial_ramp = _colors([color, color.lightened(0.25), color.darkened(0.12)])
	material.color_ramp = _fade([Vector2(0, 0), Vector2(0.08, alpha), Vector2(0.4, alpha * 0.55), Vector2(1, 0)])


func _vary_scale(material: ParticleProcessMaterial, smallest: float, largest: float, curve: CurveTexture) -> void:
	material.scale_min = smallest
	material.scale_max = largest
	material.scale_curve = curve


func _shrink_late() -> CurveTexture:
	return _curve([Vector2(0, 1), Vector2(0.55, 0.95), Vector2(1, 0)])


func _grow() -> CurveTexture:
	return _curve([Vector2(0, 0.35), Vector2(0.3, 0.8), Vector2(1, 1)])


func _curve(points: Array[Vector2]) -> CurveTexture:
	var curve := Curve.new()
	for p in points:
		curve.add_point(p)
	var texture := CurveTexture.new()
	texture.curve = curve
	return texture


func _fade(points: Array[Vector2]) -> GradientTexture1D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array(points.map(func(p: Vector2) -> float: return p.x))
	gradient.colors = PackedColorArray(points.map(func(p: Vector2) -> Color: return Color(1, 1, 1, p.y)))
	var texture := GradientTexture1D.new()
	texture.gradient = gradient
	return texture


## Every particle takes one of these colours.
func _colors(colors: Array[Color]) -> GradientTexture1D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array(range(colors.size()).map(func(i: int) -> float: return float(i) / colors.size()))
	gradient.colors = PackedColorArray(colors)
	gradient.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	var texture := GradientTexture1D.new()
	texture.gradient = gradient
	return texture


func _sprite(shader: String) -> ShaderMaterial:
	if not _sprites.has(shader):
		var material := ShaderMaterial.new()
		material.shader = load("res://shaders/effects/%s.gdshader" % shader)
		_sprites[shader] = material
	return _sprites[shader]


func _solid(surface: String, roughness: float, glow := 0.0) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/effects/fx_solid.gdshader")
	material.set_shader_parameter("albedo_tex", Mats.texture(surface, "albedo"))
	material.set_shader_parameter("roughness", roughness)
	material.set_shader_parameter("glow", glow)
	return material


# --- Particle meshes --------------------------------------------------------

func _quad(size: float) -> QuadMesh:
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	return quad


## A thin splinter, thicker in the middle and slightly bent.
func _chip_mesh() -> ArrayMesh:
	var rings: Array[PackedVector3Array] = []
	for i in 5:
		var t := i / 4.0
		var width := 0.017 * sin(PI * lerpf(0.12, 0.80, t)) + 0.004
		var bend := 0.018 * sin(PI * t)
		rings.append(PackedVector3Array([
			Vector3(-width, bend, 0), Vector3(0, bend + 0.006, 0), Vector3(width, bend, 0), Vector3(0, bend - 0.006, 0)]))
		for k in 4:
			rings[i][k].z = (t - 0.5) * 0.19
	return _skin(rings)


## An irregular little stone.
func _pebble_mesh() -> ArrayMesh:
	var random := RandomNumberGenerator.new()
	random.seed = 4
	var rings: Array[PackedVector3Array] = []
	for i in 5:
		var angle := PI * i / 4.0
		var ring := PackedVector3Array()
		for k in 6:
			var around := TAU * k / 6.0
			var radius := random.randf_range(0.028, 0.068)
			ring.append(Vector3(cos(around) * sin(angle) * radius, sin(around) * sin(angle) * radius * 0.75,
					cos(angle) * 0.062))
		rings.append(ring)
	return _skin(rings, true)


## A six sided crystal splinter with flat facets.
func _gem_mesh() -> ArrayMesh:
	var rings: Array[PackedVector3Array] = []
	for level: Vector2 in [Vector2(-0.10, 0.0), Vector2(-0.045, 0.030), Vector2(0.03, 0.026), Vector2(0.095, 0.0)]:
		var ring := PackedVector3Array()
		for k in 5:
			ring.append(Vector3(cos(TAU * k / 5.0) * level.y, sin(TAU * k / 5.0) * level.y, level.x))
		rings.append(ring)
	return _skin(rings, true)


## A pointed leaf, folded along the middle and curling at the tip.
func _leaf_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const PARTS := 6
	for i in PARTS + 1:
		var t := float(i) / PARTS
		var width := 0.050 * pow(sin(PI * pow(t, 0.8)), 0.8)
		var curl := 0.05 * t * t
		for side: float in [-1.0, 0.0, 1.0]:
			st.set_uv(Vector2(side * 0.5 + 0.5, t))
			st.add_vertex(Vector3(side * width, curl + absf(side) * width * 0.35, (t - 0.5) * 0.17))
	for i in PARTS:
		for k in 2:
			var a := i * 3 + k
			for index: int in [a, a + 1, a + 4, a, a + 4, a + 3]:
				st.add_index(index)
	st.generate_normals()
	return st.commit()


## Joins rings of points into a closed surface.
func _skin(rings: Array[PackedVector3Array], flat := false) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1 if flat else 0)
	var count := rings[0].size()
	for i in rings.size() - 1:
		for k in count:
			var next := (k + 1) % count
			var corners := [rings[i][k], rings[i][next], rings[i + 1][next], rings[i + 1][k]]
			for index: int in [0, 2, 1, 0, 3, 2]:
				var p: Vector3 = corners[index]
				st.set_uv(Vector2(p.z, (p.x + p.y) * 0.4) * 5.0 + Vector2(0.0, 0.2))
				st.add_vertex(p)
	st.generate_normals()
	st.index()
	return st.commit()
