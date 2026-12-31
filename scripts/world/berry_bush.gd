extends StaticBody3D
## A bush with glowing berries. Picking takes only the berries, and they grow back.

const Props = preload("res://scripts/world/world_props.gd")
const REGROW := 240.0 ## seconds

var left := 0.0 ## until the berries are ripe again, 0 = ripe

var _berries: MeshInstance3D


func setup(berries: Mesh, size: Vector3) -> void:
	_berries = MeshInstance3D.new()
	_berries.mesh = berries
	_berries.scale = size
	_berries.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_berries)
	set_process(false)


func ripe() -> bool:
	return left <= 0.0


func pick(seconds := REGROW) -> void:
	left = clampf(seconds, 0.0, REGROW)
	set_process(left > 0.0)
	_show()


func _process(delta: float) -> void:
	left = maxf(left - delta, 0.0)
	_show()
	if ripe():
		set_process(false)


## The berries appear in the last third of the time and swell.
func _show() -> void:
	var grown := clampf(1.0 - left / (REGROW * 0.33), 0.0, 1.0)
	_berries.visible = grown > 0.02
	# The shader shrinks each berry where it hangs.
	_berries.material_override = Props.growing_berries() if grown < 1.0 else null
	if grown < 1.0:
		_berries.set_instance_shader_parameter("ripe", grown)
