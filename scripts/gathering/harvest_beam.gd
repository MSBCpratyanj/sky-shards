extends Node3D
## What one sees of the harvest tool at work: the beam from its tip to the thing, sparks where it arrives, and light.
## There is one of these for the player; gathering.gd says where it goes.

const Gfx = preload("res://scripts/core/gfx.gd")

const STEPS := 24

var power := 0.0 ## fades in and out by itself
var _wanted := false
var _fading := 0.0
var _strip: MeshInstance3D
var _look: ShaderMaterial
var _sparks: GPUParticles3D
var _flight: ParticleProcessMaterial
var _light: OmniLight3D


func _ready() -> void:
	_look = ShaderMaterial.new()
	_look.shader = load("res://shaders/effects/harvest_beam.gdshader")
	_strip = MeshInstance3D.new()
	_strip.mesh = _ribbon()
	_strip.material_override = _look
	_strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_strip.custom_aabb = AABB(Vector3(-1, -1, -1.2), Vector3(2, 2, 1.4))
	add_child(_strip)

	_flight = ParticleProcessMaterial.new()
	_flight.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	_flight.emission_sphere_radius = 0.10
	_flight.direction = Vector3(0, 0, 1) # back towards the player
	_flight.spread = 70.0
	_flight.initial_velocity_min = 0.8
	_flight.initial_velocity_max = 3.2
	_flight.gravity = Vector3(0, -4.0, 0)
	_flight.damping_min = 1.5
	_flight.damping_max = 3.0
	_flight.scale_min = 0.4
	_flight.scale_max = 1.15
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	_flight.color_ramp = ramp
	_sparks = GPUParticles3D.new()
	_sparks.amount = 34
	_sparks.lifetime = 0.55
	_sparks.randomness = 0.6
	_sparks.fixed_fps = 0
	_sparks.local_coords = false
	_sparks.process_material = _flight
	var dot := QuadMesh.new()
	dot.size = Vector2(0.13, 0.13)
	_sparks.draw_pass_1 = dot
	var glow := ShaderMaterial.new()
	glow.shader = load("res://shaders/effects/fx_glow.gdshader")
	_sparks.material_override = glow
	_sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sparks.visibility_aabb = AABB(Vector3.ONE * -3.0, Vector3.ONE * 6.0)
	_sparks.emitting = false
	add_child(_sparks)

	if Gfx.is_forward(): # the fallback renderer has a small per-mesh light limit
		_light = OmniLight3D.new()
		_light.omni_range = 3.2
		_light.light_specular = 0.2
		add_child(_light)
	visible = false


func set_color(color: Color) -> void:
	_look.set_shader_parameter("color", color)
	_flight.color = color
	if _light:
		_light.light_color = color


## Shows the beam between two places in the world. Call every frame as long as it lasts.
func shine(from: Vector3, to: Vector3) -> void:
	_wanted = true
	var way := to - from
	if way.length() < 0.05:
		return
	var up := Vector3.UP if absf(way.normalized().y) < 0.98 else Vector3.RIGHT
	var turn := Basis.looking_at(way, up)
	_strip.global_transform = Transform3D(turn.scaled_local(Vector3(1, 1, way.length())), from)
	_sparks.global_transform = Transform3D(turn, to)
	if _light:
		_light.global_position = to - way.normalized() * 0.35


func _process(delta: float) -> void:
	power = move_toward(power, 1.0 if _wanted else 0.0, delta * (9.0 if _wanted else 7.0))
	_sparks.emitting = _wanted
	_strip.visible = power > 0.01
	visible = power > 0.01 or _fading > 0.0
	_fading = 0.7 if _wanted else _fading - delta # until the last spark is out
	_look.set_shader_parameter("power", power)
	if _light:
		_light.light_energy = power * randf_range(1.1, 1.5)
	_wanted = false


func _ribbon() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in STEPS + 1:
		for side in 2:
			st.set_uv(Vector2(side, float(i) / STEPS))
			st.add_vertex(Vector3(side - 0.5, 0, -float(i) / STEPS))
	for i in STEPS:
		for index: int in [0, 1, 2, 1, 3, 2]:
			st.add_index(i * 2 + index)
	return st.commit()
