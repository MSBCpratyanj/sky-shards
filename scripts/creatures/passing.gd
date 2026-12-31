extends Node3D
## The end of a beaten wild creature: glowing motes and petals in its own colours ("colors" in data/species.json) rise
## from where it lies, while rig.gd lets the body dissolve. The emitters come from a pool.

const Gfx = preload("res://scripts/core/gfx.gd")
const MeshBuilder = preload("res://scripts/world/world_mesh.gd")
const Props = preload("res://scripts/world/world_props.gd")

const POOL := 4 ## that end at the same time
const LIFE := 2.2

var _pool: Array[Dictionary] = [] # { motes, petals }
var _next := 0


func _ready() -> void:
	var spark := QuadMesh.new()
	spark.size = Vector2(0.30, 0.30)
	var look := ShaderMaterial.new()
	look.shader = load("res://shaders/effects/fx_lightdust.gdshader")
	var petal := ArrayMesh.new()
	var b := MeshBuilder.new()
	b.leaf(Vector3(0, 0, 0.06), Vector3(0, 0, -1), Vector3.UP, 0.17, 0.10, Color(1, 1, 1, 0.45), Vector3.UP, 0.0, 1.0)
	b.add_raw(petal, Props.material("feather"))
	for i in POOL:
		_pool.append({ "motes": _emitter(90, spark, look, Vector2(0.45, 1.25), 0.75), "petals": _emitter(26, petal, null, Vector2(0.25, 0.8), 0.35) })


func _emitter(amount: int, mesh: Mesh, look: Material, speed: Vector2, lift: float) -> GPUParticles3D:
	var node := GPUParticles3D.new()
	node.amount = amount
	node.lifetime = LIFE
	node.one_shot = true
	node.explosiveness = 0.25
	node.emitting = false
	node.top_level = true
	node.local_coords = false
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	var way := ParticleProcessMaterial.new()
	way.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	way.direction = Vector3.UP
	way.spread = 60.0
	way.initial_velocity_min = speed.x
	way.initial_velocity_max = speed.y
	way.gravity = Vector3(0, lift, 0)
	way.damping_min = 0.3
	way.damping_max = 0.8
	way.lifetime_randomness = 0.45
	way.angle_min = -180.0
	way.angle_max = 180.0
	way.turbulence_enabled = true
	way.turbulence_noise_strength = 1.1
	way.turbulence_noise_scale = 2.6
	way.turbulence_influence_min = 0.04
	way.turbulence_influence_max = 0.12
	if look == null: # petals turn while they fly
		way.particle_flag_rotate_y = false
		way.angular_velocity_min = -160.0
		way.angular_velocity_max = 160.0
	way.scale_min = 0.45
	way.scale_max = 1.25
	var curve := Curve.new()
	for point: Vector2 in [Vector2(0, 0), Vector2(0.12, 1), Vector2(0.6, 0.8), Vector2(1, 0)]:
		curve.add_point(point)
	var size := CurveTexture.new()
	size.curve = curve
	way.scale_curve = size
	var ramp := GradientTexture1D.new()
	ramp.gradient = Gradient.new()
	way.color_initial_ramp = ramp
	node.process_material = way
	node.draw_pass_1 = mesh
	node.material_override = look
	add_child(node)
	return node


## Its colours, turned like those of the individual.
func colors_of(c: Node3D) -> Array[Color]:
	var list: Array[Color] = []
	for text: String in c.info.get("colors", ["ffd9a0", "9df0ff"]):
		var color := Color.html(text)
		color.h = fposmod(color.h + c.r.hue + c.r.MUTATIONS[c.r.mutation].get("shift", Vector3.ZERO).x, 1.0)
		if c.r.mutation == "albino":
			color.s *= 0.25
		list.append(color)
	return list


func color_of(c: Node3D) -> Color:
	return colors_of(c)[0]


## `c` lies there and begins to dissolve.
func turn_to_light(c: Node3D) -> void:
	var amount := float(Gfx.instance.value("particles")) if Gfx.instance != null else 1.0
	if amount <= 0.0:
		return
	var colors := colors_of(c)
	var entry := _pool[_next]
	_next = (_next + 1) % POOL
	var wide: float = c.radius()
	var box := Vector3(wide * 0.8, minf(wide * 0.55, 0.9), wide * 1.5)
	for key: String in entry:
		var node: GPUParticles3D = entry[key]
		var way: ParticleProcessMaterial = node.process_material
		way.emission_box_extents = box
		var gradient: Gradient = (way.color_initial_ramp as GradientTexture1D).gradient
		gradient.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
		gradient.colors = PackedColorArray([_shine(colors[0]), _shine(colors[-1]), _shine(colors[0].lerp(Color.WHITE, 0.3))])
		node.global_transform = Transform3D(Basis(Vector3.UP, c.rotation.y), c.global_position + Vector3.UP * (box.y + 0.1))
		node.visibility_aabb = AABB(Vector3(-4, -2, -4), Vector3(8, 8, 8))
		node.amount_ratio = clampf(amount * clampf(0.45 + wide * 0.6, 0.5, 1.0), 0.05, 1.0)
		node.restart()
		node.emitting = true


static func _shine(color: Color) -> Color:
	color.s = minf(color.s * 1.35, 1.0)
	color.a = 0.9
	return color
