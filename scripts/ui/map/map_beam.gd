extends Node3D
## The light over the place that the player follows, and its symbol above it. Seen from very far away: both grow with the
## distance. Close by they fade away. One mesh and one picture, moved by atlas.gd.

const Gfx = preload("res://scripts/core/gfx.gd")
const Icons = preload("res://scripts/ui/map/map_icons.gd")

const HEIGHT := 90.0
const CLOSE := 9.0 ## metres at which nothing is left of it
const CLEAR := 26.0 ## from here on it is seen completely

var color := Color.WHITE

var _light: MeshInstance3D
var _look: ShaderMaterial
var _symbol: Sprite3D
var _paint: StandardMaterial3D


func _ready() -> void:
	visible = false
	var pillar := CylinderMesh.new()
	pillar.top_radius = 1.0
	pillar.bottom_radius = 1.0
	pillar.height = HEIGHT
	pillar.radial_segments = 20
	pillar.rings = 0
	pillar.cap_top = false
	pillar.cap_bottom = false
	_look = ShaderMaterial.new()
	_look.shader = preload("res://shaders/ui/map_beam.gdshader")
	pillar.material = _look
	_light = MeshInstance3D.new()
	_light.mesh = pillar
	_light.position.y = HEIGHT * 0.5 - 1.0
	_light.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_light.layers = Gfx.AIDS
	add_child(_light)
	_symbol = Sprite3D.new()
	_paint = StandardMaterial3D.new()
	_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_paint.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_paint.vertex_color_use_as_albedo = true
	_paint.no_depth_test = true
	_paint.fixed_size = true
	_paint.disable_fog = true # or it would be grey from afar
	_paint.render_priority = 4
	_symbol.material_override = _paint
	_symbol.layers = Gfx.AIDS
	add_child(_symbol)


func begin(place: Dictionary) -> void:
	color = place["color"]
	_look.set_shader_parameter("color", color)
	_symbol.texture = Icons.of(place)
	_paint.albedo_texture = _symbol.texture
	_symbol.pixel_size = 0.070 / maxf(_symbol.texture.get_height(), 1.0)
	visible = true


func stop() -> void:
	visible = false


## Every frame while something is followed.
func show_at(at: Vector3, camera: Camera3D) -> void:
	global_position = at
	if camera == null:
		return
	var far := Vector2(camera.global_position.x - at.x, camera.global_position.z - at.z).length()
	var share := smoothstep(CLOSE, CLEAR, far)
	var wide := clampf(far * 0.009, 0.6, 7.0)
	_light.scale = Vector3(wide, 1.0, wide)
	_look.set_shader_parameter("strength", share)
	_light.visible = share > 0.01
	_symbol.position.y = 3.2 + far * 0.022
	_symbol.modulate = Color(0.9, 0.9, 0.9, smoothstep(4.0, 12.0, far))
