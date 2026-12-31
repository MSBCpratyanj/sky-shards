extends CanvasLayer
## The panel of the photo mode, see photo_mode.gd. Beside it one turns the camera with the mouse.

const Gfx = preload("res://scripts/core/gfx.gd")
const Style = preload("res://scripts/ui/hud_style.gd")
const Widgets = preload("res://scripts/ui/hud_widgets.gd")
const Keys = preload("res://scripts/core/keys.gd")

const EDGE := 16.0
const WIDTH := 330.0
const POSE_NAMES := [["was", "As it was"], ["look", "Looks at you"], ["gather", "Reaches out"], ["place", "Shows something"], ["slash", "Swings"]]

var _photo: Node
var _catcher: Control # all of the window: mouse for the camera
var _base: Control # in the size of the display that the player has chosen
var _box: PanelContainer
var _keys: PanelContainer
var _toasts: VBoxContainer
var _white: ColorRect
var _list: VBoxContainer
var _rows := {} # name -> { control, heading, line }


func setup(photo: Node) -> void:
	_photo = photo


func _ready() -> void:
	layer = 11
	process_mode = Node.PROCESS_MODE_ALWAYS
	_catcher = Control.new()
	_catcher.theme = Style.theme()
	_catcher.gui_input.connect(_on_mouse)
	add_child(_catcher)
	_catcher.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_base = Control.new()
	_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_catcher.add_child(_base)
	_build_panel()
	_build_keys()
	_toasts = VBoxContainer.new()
	_toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_base.add_child(_toasts)
	_white = ColorRect.new()
	_white.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_white.modulate.a = 0.0
	_catcher.add_child(_white)
	_white.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_catcher.resized.connect(_layout)
	refresh()
	_layout()
	_layout.call_deferred() # the heights of the texts are known now


# --- Building it ------------------------------------------------------------

func _build_panel() -> void:
	_box = PanelContainer.new()
	_box.add_theme_stylebox_override("panel", Style.panel(Color(Style.INK, 0.86), 14, Style.EDGE, Vector2(16, 12)))
	_base.add_child(_box)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 2)
	_box.add_child(_list)
	_list.add_child(Style.label("Photo mode", 20, Style.TEXT, 700))

	_slider("zoom", "Zoom", _photo.ZOOM.x, _photo.ZOOM.y, 0.1, func(v: float) -> String: return "%.1fx" % v, func(v: float) -> void: _photo.zoom = v)
	_slider("roll", "Tilt", -45.0, 45.0, 1.0, func(v: float) -> String: return "%d°" % roundi(v), func(v: float) -> void: _photo.roll = v)
	_slider("hour", "Time of day", 0.0, 23.9, 0.1, _clock, func(v: float) -> void: _photo.set_hour(v))
	if _photo.has_blur():
		_slider("blur", "Soft focus", 0.0, 1.0, 0.05, func(v: float) -> String: return "%d%%" % roundi(v * 100.0) if v > 0.0 else "Off", func(v: float) -> void:
			_photo.blur = v
			_dim())
		_add("sharp", "Sharp is", _stepper([["me", "The player"], ["middle", "The middle"]], func(v: Variant) -> void: _photo.sharp = v))
	_add("pose", "Pose", _stepper(POSE_NAMES, func(v: Variant) -> void: _photo.set_pose(v)))
	_add("seen", "Show the player", _toggle(func(v: Variant) -> void: _photo.set_seen(v)))
	_add("goes_on", "The world goes on", _toggle(func(v: Variant) -> void: _photo.set_goes_on(v)))

	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 8)
	var gap := Control.new()
	gap.custom_minimum_size.y = 4
	_list.add_child(gap)
	_list.add_child(line)
	for entry: Array in [["Take picture", func() -> void: _photo.snap()], ["Reset", _reset], ["Leave", func() -> void: _photo.leave()]]:
		var button := Button.new()
		button.text = entry[0]
		button.focus_mode = Control.FOCUS_NONE # Space moves the camera up
		button.pressed.connect(entry[1])
		if entry[0] == "Take picture":
			button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var look := Style.panel(Color(Style.ACCENT, 0.95), 9, Style.ACCENT, Vector2(12, 8))
			look.shadow_size = 0
			button.add_theme_stylebox_override("normal", look)
			var over: StyleBoxFlat = look.duplicate()
			over.bg_color = Style.ACCENT.lightened(0.2)
			button.add_theme_stylebox_override("hover", over)
			for state: String in ["font_color", "font_hover_color", "font_focus_color"]:
				button.add_theme_color_override(state, Color(0.1, 0.07, 0.05))
		line.add_child(button)


func _build_keys() -> void:
	_keys = PanelContainer.new()
	_keys.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_keys.add_theme_stylebox_override("panel", Style.panel(Style.INK, 12, Style.EDGE, Vector2(12, 7)))
	_base.add_child(_keys)
	var flow := HFlowContainer.new()
	flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flow.add_theme_constant_override("h_separation", 16)
	flow.add_theme_constant_override("v_separation", 5)
	_keys.add_child(flow)
	var g := Keys.glyph
	for entry: Array in [[[g.call("move_forward"), g.call("move_left"), g.call("move_back"), g.call("move_right")], "Move"], [[g.call("jump"), g.call("descend")], "Up, down"], [[g.call("sprint")], "Faster"],
			[["mouse_left"], "Hold to look"], [["mouse_wheel"], "Zoom"], [["Enter"], "Take picture"], [["Tab"], "Hide this"], [["Esc"], "Leave"]]:
		var line := HBoxContainer.new()
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.add_theme_constant_override("separation", 4)
		for key: String in entry[0]:
			line.add_child(Style.glyph(key))
		line.add_child(Style.label(entry[1], 14))
		flow.add_child(line)


func _add(key: String, title: String, control: Control) -> void:
	var line := HBoxContainer.new()
	line.custom_minimum_size.y = 32
	line.add_theme_constant_override("separation", 8)
	var heading := Style.label(title, 14)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(heading)
	line.add_child(control)
	_list.add_child(line)
	_rows[key] = { "control": control, "heading": heading }


## Unlike in the menu, everything follows while it is dragged.
func _slider(key: String, title: String, low: float, high: float, step: float, format: Callable, set_value: Callable) -> void:
	var control := Widgets.ValueSlider.new(low, high, step, format)
	control.custom_minimum_size.x = 196
	control.slider.value_changed.connect(set_value)
	_add(key, title, control)


func _stepper(options: Array, picked: Callable) -> Control:
	var control := Widgets.Stepper.new(options)
	control.custom_minimum_size.x = 196
	control.picked.connect(picked)
	return control


func _toggle(picked: Callable) -> Control:
	var control := Widgets.Toggle.new()
	control.picked.connect(picked)
	return control


static func _clock(hour: float) -> String:
	var minutes := roundi(hour * 60.0)
	return "%02d:%02d" % [minutes / 60 % 24, minutes % 60]


# --- Showing ----------------------------------------------------------------

func refresh() -> void:
	var atmosphere: Node = _photo.main.atmosphere
	_rows["zoom"]["control"].show_value(_photo.zoom)
	_rows["roll"]["control"].show_value(_photo.roll)
	_rows["hour"]["control"].show_value(minf(atmosphere.picture_hour if atmosphere.picture_hour >= 0.0 else atmosphere.time_of_day, 23.9))
	if _rows.has("blur"):
		_rows["blur"]["control"].show_value(_photo.blur)
		_rows["sharp"]["control"].show_value(_photo.sharp)
	_rows["pose"]["control"].show_value(_photo.pose)
	_rows["seen"]["control"].show_value(_photo.main.player.visible)
	_rows["goes_on"]["control"].show_value(_photo.goes_on)
	for entry: Array in [["pose", _photo.pose_problem()], ["goes_on", _photo.goes_on_problem()]]:
		_rows[entry[0]]["control"].disabled = entry[1] != ""
		_rows[entry[0]]["heading"].modulate.a = 0.5 if entry[1] != "" else 1.0
		_rows[entry[0]]["heading"].tooltip_text = entry[1]
	_dim()


func _dim() -> void:
	if _rows.has("sharp"):
		_rows["sharp"]["control"].disabled = _photo.blur <= 0.0
		_rows["sharp"]["heading"].modulate.a = 0.5 if _photo.blur <= 0.0 else 1.0


func _reset() -> void:
	_photo.reset()
	refresh()


## Whether keys belong to a text field; there is none so far.
func typing() -> bool:
	return get_viewport().gui_get_focus_owner() is LineEdit


## Leaves only the picture, or brings the panel back.
func fold() -> void:
	_box.visible = not _box.visible
	_keys.visible = _box.visible


func _layout() -> void:
	var area := _catcher.size
	var share := clampf(float(Gfx.instance.value("ui_scale")) if Gfx.instance else 1.0, 0.5, 2.0)
	_box.size = Vector2(WIDTH, 0)
	share = minf(share, area.y / (_box.get_combined_minimum_size().y + EDGE * 2.0))
	_base.scale = Vector2.ONE * share
	_base.size = area / share
	var room := _base.size
	_box.position = Vector2(room.x - _box.size.x - EDGE, EDGE)
	var wide := 0.0
	var flow: HFlowContainer = _keys.get_child(0)
	for line: Control in flow.get_children():
		wide += line.get_combined_minimum_size().x + 16.0
	_keys.size = Vector2(minf(wide + 12.0, room.x - EDGE * 2.0 - (WIDTH + EDGE if room.y < _box.size.y + 90.0 else 0.0)), 0)
	_keys.position = Vector2(EDGE, room.y - EDGE - _keys.size.y)
	_toasts.size = Vector2(minf(460.0, room.x - WIDTH - EDGE * 4.0), 0)
	_toasts.position = Vector2((room.x - WIDTH - EDGE - _toasts.size.x) * 0.5, EDGE + 10.0)


func _on_mouse(event: InputEvent) -> void:
	if not event is InputEventMouseButton or not event.pressed:
		return
	match event.button_index:
		MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT:
			_photo.grab()
		MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
			_photo.zoom = clampf(_photo.zoom * (1.1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.1), _photo.ZOOM.x, _photo.ZOOM.y)
			_rows["zoom"]["control"].show_value(_photo.zoom)


## The name of the file that was saved.
func tell(title: String, text: String, bad := false) -> void:
	for old in _toasts.get_children():
		_toasts.remove_child(old)
		old.queue_free()
	var box := PanelContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_theme_stylebox_override("panel", Style.panel(Color(Style.INK, 0.88), 12, Style.DANGER if bad else Style.EDGE, Vector2(18, 8)))
	var lines := VBoxContainer.new()
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lines.add_theme_constant_override("separation", 0)
	box.add_child(lines)
	for row: Array in [[title, 16, Style.TEXT, 600], [text, Style.SMALL, Style.MUTED, 500]]:
		var label := Style.label(row[0], row[1], row[2], row[3])
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lines.add_child(label)
	_toasts.add_child(box)
	var tween := box.create_tween()
	tween.tween_property(box, "modulate:a", 0.0, 0.5).set_delay(3.5)
	tween.tween_callback(box.queue_free)


func flash() -> void:
	_white.modulate.a = 0.6
	_white.create_tween().tween_property(_white, "modulate:a", 0.0, 0.35)
