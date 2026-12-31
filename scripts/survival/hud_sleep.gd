extends Control
## The night in the bed: the picture goes dark, the clock runs to the morning, and it is day. Closing it, or being hurt,
## before the clock has run wakes the player without any time having passed.

signal closed

const Style = preload("res://scripts/ui/hud_style.gd")
const Controls = preload("res://scripts/core/controls.gd")

const DARK := 1.1 ## seconds until it is dark, then until the clock has run, then until one sees again
const NIGHT := 1.9
const MORNING := 1.2

var _survival: Node3D
var _box: VBoxContainer
var _clock: Label
var _tween: Tween
var _over := false # the night has passed


func setup(survival: Node3D) -> void:
	_survival = survival


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	visible = false
	var dark := ColorRect.new()
	dark.color = Color(0.015, 0.02, 0.055)
	add_child(dark)
	dark.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var centre := CenterContainer.new()
	add_child(centre)
	centre.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 6)
	centre.add_child(_box)
	var moon := Style.picture(Style.resource_icon("asleep"), 72.0)
	moon.size_flags_horizontal = SIZE_SHRINK_CENTER
	_box.add_child(moon)
	_clock = Style.label("", Style.DISPLAY, Style.TEXT, 700)
	_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_box.add_child(_clock)
	var line := ColorRect.new()
	line.color = Style.ACCENT
	line.custom_minimum_size = Vector2(72, 4)
	line.size_flags_horizontal = SIZE_SHRINK_CENTER
	_box.add_child(line)
	var text := Style.label("Sleep well", Style.LARGE, Style.MUTED, 500)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_box.add_child(text)


func open() -> void:
	_over = false
	visible = true
	modulate.a = 0.0
	_box.modulate.a = 0.0
	if Controls.may_capture():
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	_survival.main.player.asleep = true
	var hour: float = _survival.main.atmosphere.time_of_day
	var wake: float = _survival.rules["sleep"]["wake"]
	_show_hour(hour)
	_restart()
	_tween.tween_property(self, "modulate:a", 1.0, DARK)
	_tween.tween_property(_box, "modulate:a", 1.0, 0.3)
	_tween.tween_method(_show_hour, hour, wake + (24.0 if hour > 12.0 else 0.0), NIGHT).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_callback(func() -> void:
		_over = true
		_survival.bed.pass_night())
	_tween.tween_interval(0.35)
	_tween.tween_callback(closed.emit)


func close() -> void:
	_survival.main.player.asleep = false
	_restart()
	_tween.tween_property(self, "modulate:a", 0.0, MORNING if _over else 0.25)
	_tween.tween_callback(hide)
	if _over:
		_survival.main.building.message.emit("Good morning")


func _restart() -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()


func _show_hour(hour: float) -> void:
	var minutes := floori(fposmod(hour, 24.0) * 60.0)
	_clock.text = "%02d:%02d" % [minutes / 60, minutes % 60]
