extends CanvasLayer
## The way through a gate: light runs in from the edge until it fills the picture, turns for as long as the land at the
## other side needs, and opens again from the middle.

const Style = preload("res://scripts/ui/hud_style.gd")

const SHUT := 0.85 ## seconds
const LEAST := 0.9 ## that it stays full
const OPEN := 1.1

var _light := ColorRect.new()
var _look := ShaderMaterial.new()
var _box: VBoxContainer
var _title: Label
var _tween: Tween


func _ready() -> void:
	layer = 90
	visible = false
	_look.shader = preload("res://shaders/outer/gate_passage.gdshader")
	_light.material = _look
	add_child(_light)
	_light.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var centre := CenterContainer.new()
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(centre)
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 8)
	centre.add_child(_box)
	_title = Style.outline(Style.label("", Style.DISPLAY, Color.WHITE, 700), 10)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_box.add_child(_title)
	var line := ColorRect.new()
	line.color = Style.ACCENT
	line.custom_minimum_size = Vector2(72, 4)
	line.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_box.add_child(line)


func cover(color: Color, title: String) -> void:
	_title.text = title
	_look.set_shader_parameter("color", color)
	_look.set_shader_parameter("leaving", 0.0)
	_show(0.0)
	visible = true
	_box.modulate.a = 0.0
	_restart()
	_tween.tween_method(_show, 0.0, 1.0, SHUT).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_tween.parallel().tween_property(_box, "modulate:a", 1.0, 0.35).set_delay(SHUT - 0.25)
	_tween.tween_interval(LEAST)
	await _tween.finished


func uncover() -> void:
	_look.set_shader_parameter("leaving", 1.0)
	_restart()
	_tween.tween_method(_show, 1.0, 0.0, OPEN).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(_box, "modulate:a", 0.0, 0.3)
	await _tween.finished
	visible = false


func _show(full: float) -> void:
	_look.set_shader_parameter("full", full)


func _restart() -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()
