extends Control
## Brackets around what the grappling hook would reach, with its key below. Only there while it is of use, see hook.gd.

const Style = preload("res://scripts/ui/hud_style.gd")
const Keys = preload("res://scripts/core/keys.gd")

const SIZE := 21.0
const ARM := 8.0

var hook: Node3D

var _shown := 0.0
var _at := Vector2.ZERO
var _cap: Control
var _key := ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	modulate.a = 0.0


func place(area: Vector2) -> void:
	position = Vector2.ZERO
	size = area


func _process(delta: float) -> void:
	var on: bool = hook.useful and hook.target.has("on")
	_shown = move_toward(_shown, 1.0 if on else 0.0, delta * (8.0 if on else 6.0))
	visible = _shown > 0.0
	if not visible:
		_at = Vector2.ZERO
		return
	modulate.a = _shown
	if Keys.glyph("hook") != _key:
		_key = Keys.glyph("hook")
		if _cap:
			_cap.queue_free()
		_cap = Style.glyph(_key, 20.0)
		add_child(_cap)
	if on:
		var camera := get_viewport().get_camera_3d()
		var place_there: Vector3 = hook.target["at"]
		if camera == null or camera.is_position_behind(place_there):
			return
		var there := get_global_transform_with_canvas().affine_inverse() * camera.unproject_position(place_there)
		_at = there if _at == Vector2.ZERO else _at.lerp(there, 1.0 - exp(-22.0 * delta))
	_cap.position = (_at + Vector2(-_cap.size.x * 0.5, SIZE + 9.0)).round()
	queue_redraw()


func _draw() -> void:
	var reach := SIZE + (1.0 - _shown) * 10.0
	for wide: Array in [[5.0, Color(0.03, 0.05, 0.12, 0.65)], [2.5, Style.ACCENT]]:
		for x: float in [-1.0, 1.0]:
			for y: float in [-1.0, 1.0]:
				var corner := _at + Vector2(x, y) * reach
				draw_polyline(PackedVector2Array([corner - Vector2(x * ARM, 0), corner, corner - Vector2(0, y * ARM)]), wide[1], wide[0], true)
