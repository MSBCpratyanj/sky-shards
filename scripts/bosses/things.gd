extends RefCounted
## Things in the fights of the Mycel Matron, Tidecrown and Facet: the meshes of assets/creatures/court_things/court_things.glb (made by
## tools/creatures/species/court_things.py), which share one material, and clouds, a dark veil and beams of light.

const Rig = preload("res://scripts/creatures/rig.gd")

static var _meshes := {}
static var _look: ShaderMaterial


## sporeling, cap, root, mirror or spike. They stand on y = 0 and look to -z; a spike hangs with its point at 0.
static func mesh(id: String) -> Mesh:
	if _meshes.is_empty():
		var scene: Node = Rig._scene("court_things").instantiate()
		for node: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			_meshes[String(node.name).to_lower()] = node.mesh
		scene.free()
	return _meshes[id]


static func look() -> ShaderMaterial:
	if _look == null:
		_look = Rig._material("court_things")
		_look.set_shader_parameter("glow", 1.4)
	return _look


static func node(id: String, shadow := true) -> MeshInstance3D:
	var one := MeshInstance3D.new()
	one.mesh = mesh(id)
	one.material_override = look()
	one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return one


## A cloud that hangs over the floor; it starts with `emitting`.
static func cloud(color: Color, reach: float, puffs := 12) -> GPUParticles3D:
	var one := GPUParticles3D.new()
	one.amount = puffs
	one.lifetime = 2.6
	one.emitting = false
	var way := ParticleProcessMaterial.new()
	way.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	way.emission_box_extents = Vector3(reach * 0.62, 0.35, reach * 0.62)
	way.gravity = Vector3(0, 0.12, 0)
	way.initial_velocity_max = 0.35
	way.spread = 180.0
	way.angle_max = 360.0
	way.scale_min = 0.75
	way.scale_max = 1.35
	way.color = color
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.25, 0.7, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0.42), Color(1, 1, 1, 0)])
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	way.color_ramp = ramp
	one.process_material = way
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * reach * 0.95
	one.draw_pass_1 = quad
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/effects/fx_puff.gdshader")
	one.material_override = material
	one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	one.visibility_aabb = AABB(Vector3(-reach * 1.6, -1, -reach * 1.6), Vector3(reach * 3.2, 4.0, reach * 3.2))
	return one


## A veil over the picture, under the displays. set_shader_parameter("amount", 0..1) of its `material`.
static func veil(color: Color) -> ColorRect:
	var one := ColorRect.new()
	one.set_anchors_preset(Control.PRESET_FULL_RECT)
	one.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/bosses/boss_dream.gdshader")
	material.set_shader_parameter("color", color)
	material.set_shader_parameter("amount", 0.0)
	one.material = material
	one.visible = false
	return one


static var _beam_mesh: ArrayMesh


## A beam of light along -z, 1 m long and as wide as 1 m: three crossed ribbons. Place it with lay().
static func beam(color: Color) -> MeshInstance3D:
	if _beam_mesh == null:
		var points := PackedVector3Array()
		var uvs := PackedVector2Array()
		for i in 3:
			var side := Vector3.RIGHT.rotated(Vector3.BACK, PI * i / 3.0) * 0.5
			for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
				points.append(side * (corner.y * 2.0 - 1.0) + Vector3.FORWARD * corner.x)
				uvs.append(corner)
		var data := []
		data.resize(Mesh.ARRAY_MAX)
		data[Mesh.ARRAY_VERTEX] = points
		data[Mesh.ARRAY_TEX_UV] = uvs
		_beam_mesh = ArrayMesh.new()
		_beam_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	var one := MeshInstance3D.new()
	one.mesh = _beam_mesh
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/effects/fx_beam.gdshader")
	material.set_shader_parameter("color", color)
	one.material_override = material
	one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	one.visible = false
	return one


## Lays a beam from one place to another (both as its parent sees them).
static func lay(one: MeshInstance3D, from: Vector3, to: Vector3, wide: float, strength := 1.0) -> void:
	var way := to - from
	one.visible = strength > 0.01 and way.length() > 0.05
	if not one.visible:
		return
	var up := Vector3.UP if absf(way.normalized().y) < 0.98 else Vector3.RIGHT
	one.transform = Transform3D(Basis.looking_at(way, up) * Basis.from_scale(Vector3(wide, wide, way.length())), from)
	(one.material_override as ShaderMaterial).set_shader_parameter("strength", strength)
