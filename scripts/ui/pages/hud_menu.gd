extends Control
## Pause menu: a list on the left, and the Graphics, Audio or Controls page beside it. The right
## side of the screen stays clear on the Graphics page, so changes can be seen at once.

signal resumed

const Gfx = preload("res://scripts/core/gfx.gd")
const Style = preload("res://scripts/ui/hud_style.gd")
const Widgets = preload("res://scripts/ui/hud_widgets.gd")
const Keys = preload("res://scripts/core/keys.gd")
const HomesPage = preload("res://scripts/ui/pages/hud_homes.gd")

const RendererChoice = preload("res://scripts/core/renderer_choice.gd")
const NEEDS_FORWARD := "Full (Vulkan) renderer only"
const ALSO_FORWARD: Array[String] = ["dof", "clouds"] # atmosphere.gd skips these elsewhere
const PAGE_WIDTH := 590.0
const RAIL_WIDTH := 208.0
const MARGIN := 28.0
enum { RESUME, HOMES, GRAPHICS, AUDIO, CONTROLS, QUIT } ## the list on the left
const NAV := { "homes": HOMES, "graphics": GRAPHICS, "audio": AUDIO, "controls": CONTROLS } ## page -> its place there
const OWN_KEYS := [KEY_F1, KEY_F2, KEY_F3, KEY_F11] ## of hud.gd

var controls: Array = [] # [[keys], text], filled by hud.gd
var saving := true # tests turn this off
var saver: Node # save_game.gd

var _backdrop: ColorRect
var _rail: VBoxContainer
var _nav: Array[Button] = []
var _pages: Dictionary = {} # name -> PanelContainer
var _page := ""
var _homes: HomesPage
var _rows: Array[Dictionary] = [] # { key, control, target, heading, needs, locked, show }
var _audio_from := 0 # the first row of the Audio page
var _presets: Dictionary = {} # name -> Button
var _preset_note: Label
var _custom_tag: Label
var _fps: Label
var _confirm: PanelContainer
var _confirm_cancel: Button
var _renderer: Control
var _renderer_choice := ""
var _save_timer := Timer.new()
var _fade: Tween
var _status: Label
var _key_buttons := {} # action -> Button
var _waiting := "" # the action that gets the next key
var _armed: Button # asks for a second press
var _disarm_timer := Timer.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	visible = false
	_save_timer.one_shot = true
	_save_timer.wait_time = 0.6
	_save_timer.timeout.connect(_save_now)
	add_child(_save_timer)
	_disarm_timer.one_shot = true
	_disarm_timer.wait_time = 4.0
	_disarm_timer.timeout.connect(_disarm)
	add_child(_disarm_timer)

	_backdrop = ColorRect.new()
	_backdrop.mouse_filter = MOUSE_FILTER_STOP
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/ui/ui_backdrop.gdshader")
	_backdrop.material = material
	add_child(_backdrop)
	_backdrop.set_anchors_and_offsets_preset(PRESET_FULL_RECT)

	_build_rail()
	_pages["homes"] = _build_homes()
	_pages["graphics"] = _build_graphics()
	_pages["audio"] = _build_audio()
	_pages["controls"] = _build_controls()
	for page: Control in _pages.values():
		page.visible = false
		add_child(page)
	resized.connect(_layout)
	_layout()
	if Gfx.instance:
		Gfx.instance.changed.connect(_refresh)
	_refresh()


# --- Opening, closing, pages ------------------------------------------------

func open() -> void:
	_disarm()
	_show_page("", false)
	save_home()
	visible = true
	_set_blur(1.0)
	_tween_to(1.0)
	_nav[0].grab_focus(true)


func close() -> void:
	_waiting = ""
	_show_keys()
	if _save_timer.time_left > 0.0:
		_save_now()
	var focused := get_viewport().gui_get_focus_owner()
	if focused:
		focused.release_focus()
	_tween_to(0.0)


## Esc: leaves the open page first, then the menu.
func back() -> void:
	if _confirm.visible:
		_cancel_renderer()
	elif _page == "homes" and _homes.step_back():
		pass
	elif _page != "":
		var from: int = NAV[_page]
		_show_page("")
		_nav[from].grab_focus(true)
	else:
		resumed.emit()


## The frame rate, in the corner of the Graphics page. Empty hides it.
func show_fps(text: String) -> void:
	_fps.text = text


func queue_save() -> void:
	if saving:
		_save_timer.start()


func _save_now() -> void:
	_save_timer.stop()
	if saving and Gfx.instance:
		Gfx.instance.save()


func _tween_to(alpha: float) -> void:
	if _fade:
		_fade.kill()
	else:
		modulate.a = 0.0
	_fade = create_tween()
	_fade.tween_property(self, "modulate:a", alpha, 0.16)
	if alpha == 0.0:
		_fade.tween_callback(hide)


func _show_page(page: String, animate := true) -> void:
	_page = page
	_waiting = ""
	_show_keys()
	for key: String in _pages:
		_pages[key].visible = key == page
	_layout.call_deferred() # page heights settle once they are visible
	for i in _nav.size():
		_nav[i].set_pressed_no_signal(NAV.get(page, -1) == i)
	if page != "" and animate:
		_pages[page].modulate.a = 0.0
		create_tween().tween_property(_pages[page], "modulate:a", 1.0, 0.15)
	if animate:
		var now: float = _backdrop.material.get_shader_parameter("blur")
		create_tween().tween_method(_set_blur, now, 0.0 if page == "graphics" else 1.0, 0.2)


func _set_blur(amount: float) -> void:
	_backdrop.material.set_shader_parameter("blur", amount)


func _layout() -> void:
	var narrow := size.x < MARGIN * 2.0 + RAIL_WIDTH + PAGE_WIDTH + 24.0
	var margin := 20.0 if narrow else MARGIN
	var short := size.y < 560.0
	_rail.position = Vector2(margin, 20.0 if short else 44.0)
	_rail.size = Vector2(RAIL_WIDTH, 0)
	var left := margin + RAIL_WIDTH + (12.0 if narrow else 28.0)
	for page: Control in _pages.values():
		page.position = Vector2(left, 16.0 if short else 36.0)
		page.size = Vector2(minf(PAGE_WIDTH, size.x - left - margin), size.y - page.position.y * 2.0)


# --- Left list --------------------------------------------------------------

func _build_rail() -> void:
	_rail = VBoxContainer.new()
	_rail.add_theme_constant_override("separation", 4)
	add_child(_rail)
	var inset := StyleBoxEmpty.new() # lines the title up with the button texts
	inset.content_margin_left = 14
	_status = Style.label("Paused", 14, Style.SECOND)
	for heading: Label in [Style.label("Sky Shards", 34, Style.TEXT, 700), _status]:
		heading.add_theme_stylebox_override("normal", inset)
		_rail.add_child(heading)
	var gap := Control.new()
	gap.custom_minimum_size.y = 18
	gap.mouse_filter = MOUSE_FILTER_IGNORE
	_rail.add_child(gap)

	var idle := StyleBoxFlat.new()
	idle.draw_center = false
	idle.set_corner_radius_all(8)
	idle.content_margin_left = 14
	idle.content_margin_top = 9
	idle.content_margin_bottom = 9
	var hover: StyleBoxFlat = idle.duplicate()
	hover.draw_center = true
	hover.bg_color = Color(1, 1, 1, 0.1)
	var current: StyleBoxFlat = hover.duplicate()
	current.bg_color = Color(Style.ACCENT, 0.2)
	var focus: StyleBoxFlat = idle.duplicate()
	focus.set_border_width_all(2)
	focus.border_color = Style.ACCENT
	var actions := [["Resume", func() -> void: resumed.emit()], ["Homes", _toggle_page.bind("homes")], ["Graphics", _toggle_page.bind("graphics")],
			["Audio", _toggle_page.bind("audio")], ["Controls", _toggle_page.bind("controls")], ["Save and quit", _quit]]
	for i in actions.size():
		var button := Button.new()
		button.text = actions[i][0]
		button.set_meta("title", actions[i][0])
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.toggle_mode = i in NAV.values()
		button.add_theme_font_size_override("font_size", 20)
		for entry in [["normal", idle], ["hover", hover], ["pressed", current], ["hover_pressed", current], ["focus", focus]]:
			button.add_theme_stylebox_override(entry[0], entry[1])
		for state in ["font_pressed_color", "font_hover_pressed_color"]:
			button.add_theme_color_override(state, Style.ACCENT.lightened(0.25))
		button.pressed.connect(actions[i][1])
		_rail.add_child(button)
		_nav.append(button)
	# Up and down wrap inside the list; right enters the open page by position.
	_nav[0].focus_neighbor_top = _nav[0].get_path_to(_nav[-1])
	_nav[-1].focus_neighbor_bottom = _nav[-1].get_path_to(_nav[0])


func _toggle_page(page: String) -> void:
	_disarm()
	_show_page("" if _page == page else page)
	if _page == "homes":
		_homes.open()
	if _page == "graphics" and Gfx.instance:
		_link_focus()
		_current_preset_button().grab_focus(true)
	elif _page == "audio":
		(_rows[_audio_from]["target"] as Control).grab_focus(true)


func _current_preset_button() -> Button:
	return _presets.get(Gfx.instance.preset, _presets["medium"])


## Up and down follow the rows, left goes back to the list. By position alone, Godot
## would jump from the preset buttons to the list, because the controls are far right.
func _link_focus() -> void:
	var chain: Array[Control] = [_current_preset_button()]
	for row in _rows.slice(0, _audio_from):
		if not row["control"].disabled:
			chain.append(row["target"])
			if row["control"] == _renderer and _confirm.visible:
				chain.append(_confirm_cancel)
	for i in chain.size():
		var target := chain[i]
		target.focus_neighbor_top = target.get_path_to(chain[maxi(i - 1, 0)])
		target.focus_neighbor_bottom = target.get_path_to(chain[mini(i + 1, chain.size() - 1)])
		if i > 0 and target != _confirm_cancel:
			target.focus_neighbor_left = target.get_path_to(_nav[GRAPHICS])
	for button: Button in _presets.values():
		button.focus_neighbor_bottom = button.get_path_to(chain[1])
	_presets["low"].focus_neighbor_left = _presets["low"].get_path_to(_nav[GRAPHICS])
	_nav[GRAPHICS].focus_neighbor_right = _nav[GRAPHICS].get_path_to(chain[0])


## Saves the home and says so below the title.
func save_home() -> bool:
	var fine: bool = saver == null or saver.save()
	_status.text = "Paused. Your home is saved." if fine else "Your home could not be saved!"
	_status.add_theme_color_override("font_color", Style.SECOND if fine else Style.DANGER)
	return fine


func _quit() -> void:
	if save_home() or _armed == _nav[QUIT]:
		_save_now()
		get_tree().quit()
	else:
		_arm(_nav[QUIT], "Quit without saving?")


func _arm(button: Button, question: String) -> void:
	_disarm()
	_armed = button
	button.text = question
	for state in ["font_color", "font_hover_color", "font_focus_color"]:
		button.add_theme_color_override(state, Style.DANGER)
	_disarm_timer.start()


func _disarm() -> void:
	if _armed == null:
		return
	_armed.text = _armed.get_meta("title")
	for state in ["font_color", "font_hover_color", "font_focus_color"]:
		_armed.remove_theme_color_override(state)
	_armed = null


# --- Pages ------------------------------------------------------------------

func _page_panel(title: String) -> Array: # [panel, column, header]
	var page := PanelContainer.new()
	page.add_theme_stylebox_override("panel", Style.panel(Style.INK_SOLID, 16, Style.EDGE, Vector2(22, 18)))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	page.add_child(column)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	header.add_child(Style.label(title, Style.TITLE, Style.TEXT, 700))
	column.add_child(header)
	return [page, column, header]


func _build_homes() -> Control:
	var parts := _page_panel("Homes")
	_homes = HomesPage.new()
	_homes.setup(saver)
	parts[1].add_child(_homes)
	parts[2].add_child(_homes.new_button)
	return parts[0]


func _build_controls() -> Control:
	var parts := _page_panel("Controls")
	var scroll := _scroll(parts[1])
	var list: VBoxContainer = scroll.get_child(0)
	list.add_child(Style.label("Click a key to change it", Style.SMALL, Style.MUTED))
	for action: String in Keys.NAMES:
		var row := _row_box()
		var line := HBoxContainer.new()
		row.add_child(line)
		var text := Style.label(Keys.NAMES[action], Style.BODY)
		text.size_flags_horizontal = SIZE_EXPAND_FILL
		text.size_flags_vertical = SIZE_SHRINK_CENTER
		line.add_child(text)
		var button := Button.new()
		button.custom_minimum_size = Vector2(130, 30)
		button.pressed.connect(_wait_for_key.bind(action))
		line.add_child(button)
		_key_buttons[action] = button
		list.add_child(row)
	var reset := Button.new()
	reset.text = "Back to the usual keys"
	reset.pressed.connect(func() -> void:
		Keys.reset()
		_show_keys())
	list.add_child(reset)
	_show_keys()
	list.add_child(Style.label("Everything else", Style.SMALL, Style.ACCENT, 700))
	for entry: Array in controls.filter(func(e: Array) -> bool: return e[0].any(func(k: String) -> bool: return k.begins_with("mouse") or k in ["F1", "F2", "F3", "F11", "Esc", "1"])):
		var row := _row_box()
		var line := HBoxContainer.new()
		row.add_child(line)
		var text := Style.label(entry[1], Style.BODY)
		text.size_flags_horizontal = SIZE_EXPAND_FILL
		text.size_flags_vertical = SIZE_SHRINK_CENTER
		line.add_child(text)
		line.add_child(key_row(entry[0]))
		list.add_child(row)
	return parts[0]


func waits_for_key() -> bool:
	return _waiting != ""


func _wait_for_key(action: String) -> void:
	_waiting = action
	_show_keys()


func _show_keys() -> void:
	for action: String in _key_buttons:
		_key_buttons[action].text = "Press a key" if action == _waiting else Keys.glyph(action)


func _input(event: InputEvent) -> void:
	if _waiting == "" or not event is InputEventKey or not event.pressed or event.echo:
		return
	var key: int = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
	if key != KEY_ESCAPE and not key in OWN_KEYS and not (key >= KEY_0 and key <= KEY_9):
		Keys.change(_waiting, key)
	_waiting = ""
	_show_keys()
	get_viewport().set_input_as_handled()


static func key_row(keys: Array) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 4)
	for key: String in keys:
		if key == "to" or key == "or":
			row.add_child(Style.label(key, Style.SMALL, Style.MUTED))
		else:
			row.add_child(Style.glyph(key))
	return row


func _build_graphics() -> Control:
	var parts := _page_panel("Graphics")
	var column: VBoxContainer = parts[1]
	_custom_tag = Style.label("Custom", Style.SMALL, Style.SECOND, 600)
	_custom_tag.size_flags_vertical = SIZE_SHRINK_CENTER
	_custom_tag.size_flags_horizontal = SIZE_EXPAND_FILL
	parts[2].add_child(_custom_tag)
	_fps = Style.label("", Style.SMALL, Style.MUTED, 600)
	_fps.size_flags_horizontal = SIZE_EXPAND | SIZE_SHRINK_END
	_fps.size_flags_vertical = SIZE_SHRINK_CENTER
	parts[2].add_child(_fps)

	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 8)
	column.add_child(bar)
	for preset: String in Gfx.PRESET_NAMES:
		var button := Button.new()
		button.text = preset.capitalize()
		button.toggle_mode = true
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		button.pressed.connect(func() -> void:
			Gfx.instance.apply_preset(preset)
			_refresh()
			queue_save())
		bar.add_child(button)
		_presets[preset] = button
	_preset_note = Style.label("", Style.SMALL, Style.MUTED)
	_preset_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_preset_note.custom_minimum_size.x = 300 # or it wraps to one word per line while hidden
	column.add_child(_preset_note)

	var list: VBoxContainer = _scroll(column).get_child(0)
	var percent := func(v: float) -> String: return "%d%%" % roundi(v * 100.0)
	var metres := func(v: float) -> String: return "%d m" % roundi(v)

	_section(list, "Display")
	_renderer = Widgets.Stepper.new([["forward_plus", "Full (Vulkan)"], ["gl_compatibility", "Light (OpenGL)"]])
	_renderer.picked.connect(_ask_renderer)
	_add_row(list, "Renderer", _renderer, "", "Light is for older graphics cards")
	_confirm = _build_confirm()
	list.add_child(_confirm)
	_slider(list, "render_scale", "Render resolution", 0.5, 1.0, 0.05, percent)
	_toggle(list, "fullscreen", "Fullscreen")
	_toggle(list, "vsync", "V-Sync")
	_stepper(list, "fps_limit", "Frame rate limit", [[30, "30"], [45, "45"], [60, "60"], [90, "90"], [120, "120"], [144, "144"], [0, "No limit"]])
	_toggle(list, "show_fps", "Show FPS")

	_section(list, "Interface")
	_slider(list, "ui_scale", "Size of the display", 0.7, 1.4, 0.05, percent)
	_stepper(list, "hud_items", "Counters of things", [["recent", "When they change"], ["always", "Always"], ["never", "Never"]])
	_toggle(list, "hud_less", "Show less", "", "Hides the clock, the quest, and bars and slots that are not needed")
	_toggle(list, "tips", "Tips", "", "Short hints while you play. The journal keeps them")

	_section(list, "View")
	_slider(list, "fov", "Field of view", 55.0, 100.0, 1.0, func(v: float) -> String: return "%d°" % roundi(v), 0.05)
	_slider(list, "mouse_sensitivity", "Mouse sensitivity", 0.2, 3.0, 0.1, func(v: float) -> String: return "%.1fx" % v)

	_section(list, "Image")
	if Gfx.is_forward():
		_stepper(list, "aa", "Anti-aliasing", [["off", "Off"], ["fxaa", "FXAA (fast)"], ["msaa", "MSAA 2x"], ["taa", "TAA (smoothest)"]])
	else: # this renderer uses MSAA for every mode except off
		var aa := _stepper(list, "aa", "Anti-aliasing", [["off", "Off"], ["msaa", "MSAA 2x"]])
		_rows[-1]["show"] = func() -> void: aa.show_value("off" if Gfx.instance.value("aa") == "off" else "msaa")
	_toggle(list, "glow", "Bloom")
	_toggle(list, "dof", "Depth of field")

	_section(list, "Light and shadow")
	var shadows := Widgets.Stepper.new([["off", "Off"], ["low", "Low"], ["medium", "Medium"], ["high", "High"], ["ultra", "Ultra"]])
	shadows.picked.connect(_set_shadows)
	_add_row(list, "Shadows", shadows)
	_rows[-1]["show"] = func() -> void: shadows.show_value(_shadow_level())
	_slider(list, "shadow_distance", "Shadow distance", 15.0, 120.0, 5.0, metres, 0.2, "shadows")
	_toggle(list, "ssao", "Ambient occlusion")
	_toggle(list, "contact_shadows", "Contact shadows", "ssao")
	_toggle(list, "ssil", "Indirect light")
	_toggle(list, "ssr", "Reflections")
	_toggle(list, "sdfgi", "Global illumination", "", "The heaviest effect here")

	_section(list, "World")
	_toggle(list, "volumetric_fog", "Volumetric fog")
	_stepper(list, "clouds", "Clouds", [[1, "Painted"], [2, "Volumetric"], [3, "Volumetric, fine"]])
	_slider(list, "grass_density", "Grass density", 0.0, 2.0, 0.1, percent)
	_slider(list, "grass_distance", "Grass distance", 10.0, 90.0, 1.0, metres)
	_slider(list, "particles", "Particles", 0.0, 1.0, 0.1, percent)
	var end := Control.new()
	end.custom_minimum_size.y = 4
	list.add_child(end)
	return parts[0]


func _build_audio() -> Control:
	var parts := _page_panel("Audio")
	var list: VBoxContainer = _scroll(parts[1]).get_child(0)
	var percent := func(v: float) -> String: return "%d%%" % roundi(v * 100.0) if v > 0.0 else "Off"
	_audio_from = _rows.size()
	_section(list, "Volume")
	for entry: Array in [["master", "Everything"], ["music", "Music"], ["effects", "Effects"], ["ambience", "Wind, water and weather"], ["interface", "Menus and messages"]]:
		_slider(list, "volume_" + entry[0], entry[1], 0.0, 1.0, 0.05, percent, 0.04)
	_section(list, "Window")
	_toggle(list, "mute_background", "Silent in the background", "", "No sound while another window is in front")
	for i in range(_audio_from, _rows.size()): # see _link_focus()
		var target: Control = _rows[i]["target"]
		target.focus_neighbor_top = target.get_path_to(_rows[maxi(i - 1, _audio_from)]["target"])
		target.focus_neighbor_bottom = target.get_path_to(_rows[mini(i + 1, _rows.size() - 1)]["target"])
	return parts[0]


# --- Rows -------------------------------------------------------------------

func _scroll(column: VBoxContainer) -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	column.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 2)
	scroll.add_child(list)
	return scroll


func _section(list: VBoxContainer, title: String) -> void:
	var text := Style.label(title, Style.BODY, Style.SECOND, 600)
	text.custom_minimum_size.y = 34 if list.get_child_count() > 0 else 22
	text.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	list.add_child(text)


func _row_box() -> PanelContainer:
	var row := PanelContainer.new()
	row.mouse_filter = MOUSE_FILTER_PASS
	row.custom_minimum_size.y = 42
	var box := StyleBoxFlat.new()
	box.bg_color = Color(1, 1, 1, 0.0)
	box.set_corner_radius_all(9)
	box.content_margin_left = 10
	box.content_margin_right = 14
	box.content_margin_top = 3
	box.content_margin_bottom = 3
	row.add_theme_stylebox_override("panel", box)
	var light := func(alpha: float) -> void: box.bg_color.a = alpha
	row.mouse_entered.connect(light.bind(0.05))
	row.mouse_exited.connect(light.bind(0.0))
	return row


func _add_row(list: VBoxContainer, title: String, control: Control, key := "", note := "", needs := "") -> void:
	var row := _row_box()
	var line := HBoxContainer.new()
	line.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_child(line)
	var texts := VBoxContainer.new()
	texts.mouse_filter = MOUSE_FILTER_IGNORE
	texts.add_theme_constant_override("separation", -2)
	texts.size_flags_horizontal = SIZE_EXPAND_FILL
	texts.size_flags_vertical = SIZE_SHRINK_CENTER
	line.add_child(texts)
	var heading := Style.label(title)
	texts.add_child(heading)
	var locked := (key in Gfx.FORWARD_ONLY or key in ALSO_FORWARD) and not Gfx.is_forward()
	if locked:
		note = NEEDS_FORWARD
	if note != "":
		texts.add_child(Style.label(note, 12, Style.MUTED))
	line.add_child(control)
	list.add_child(row)

	# The focused row is framed, whichever kind of control it holds.
	var target: Control = control.slider if control is Widgets.ValueSlider else control
	var box: StyleBoxFlat = row.get_theme_stylebox("panel")
	box.border_color = Style.ACCENT
	target.focus_entered.connect(func() -> void:
		box.set_border_width_all(2 if target.has_focus(true) else 0)
		(list.get_parent() as ScrollContainer).ensure_control_visible.call_deferred(row))
	target.focus_exited.connect(func() -> void: box.set_border_width_all(0))
	_rows.append({ "key": key, "control": control, "target": target, "heading": heading, "needs": needs, "locked": locked,
			"show": func() -> void:
				if key != "":
					control.show_value(Gfx.instance.value(key)) })


func _toggle(list: VBoxContainer, key: String, title: String, needs := "", note := "") -> void:
	var control := Widgets.Toggle.new()
	control.picked.connect(_set_value.bind(key))
	_add_row(list, title, control, key, note, needs)


func _slider(list: VBoxContainer, key: String, title: String, low: float, high: float, step: float,
		format: Callable, wait := 0.2, needs := "") -> void:
	var control := Widgets.ValueSlider.new(low, high, step, format, wait)
	control.picked.connect(_set_value.bind(key))
	_add_row(list, title, control, key, "", needs)


func _stepper(list: VBoxContainer, key: String, title: String, options: Array) -> Control:
	var control := Widgets.Stepper.new(options)
	control.picked.connect(_set_value.bind(key))
	_add_row(list, title, control, key)
	return control


# --- Values -----------------------------------------------------------------

func _set_value(value: Variant, key: String) -> void:
	if Gfx.instance and Gfx.instance.value(key) != value:
		Gfx.instance.set_value(key, value)
	queue_save()


## One "Shadows" choice covers on/off, map size, filter and the number of cascades.
func _set_shadows(level: String) -> void:
	if level != "off":
		for key in ["shadow_size", "shadow_filter", "shadow_splits"]:
			var wanted: Variant = Gfx.PRESETS[level][key]
			if Gfx.instance.value(key) != wanted:
				Gfx.instance.set_value(key, wanted)
	_set_value(level != "off", "shadows")


func _shadow_level() -> String:
	if not Gfx.instance.value("shadows"):
		return "off"
	for level: String in Gfx.PRESETS:
		var same := true
		for key in ["shadow_size", "shadow_filter", "shadow_splits"]:
			same = same and Gfx.PRESETS[level][key] == Gfx.instance.value(key)
		if same:
			return level
	return "Custom"


func _refresh() -> void:
	if Gfx.instance == null:
		return
	var preset: String = Gfx.instance.preset
	for key: String in _presets:
		_presets[key].set_pressed_no_signal(key == preset)
	_custom_tag.visible = not _presets.has(preset)
	for row in _rows:
		row["show"].call()
		var off: bool = row["locked"] or (row["needs"] != "" and not Gfx.instance.value(row["needs"]))
		if row["control"].disabled != off:
			row["control"].disabled = off
		row["heading"].modulate.a = 0.5 if off else 1.0
	if not _confirm.visible:
		_renderer.show_value(_current_renderer())
	_refresh_note(preset)
	if _page == "graphics":
		_link_focus()


func _refresh_note(preset: String) -> void:
	var card := RenderingServer.get_video_adapter_name()
	var weak := RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU
	var named := preset in ["high", "ultra"]
	var heavy: bool = weak and (named or Gfx.instance.value("sdfgi") or Gfx.instance.value("volumetric_fog"))
	if heavy:
		_preset_note.text = "%s may run slowly on built-in graphics (%s). If it stutters, try Medium." % [preset.capitalize() if named else "These settings", card]
	else:
		_preset_note.text = "Suggested for %s: %s." % [card, String(Gfx._detect_preset()).capitalize()]
	_preset_note.add_theme_color_override("font_color", Style.ACCENT.lightened(0.2) if heavy else Style.MUTED)


# --- Renderer switch --------------------------------------------------------

func _current_renderer() -> String:
	return "forward_plus" if Gfx.is_forward() else "gl_compatibility"


func _build_confirm() -> PanelContainer:
	var box := PanelContainer.new()
	box.visible = false
	var look := Style.panel(Color(Style.ACCENT, 0.13), 10, Color(Style.ACCENT, 0.5), Vector2(14, 10))
	look.shadow_size = 0
	box.add_theme_stylebox_override("panel", look)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 8)
	box.add_child(line)
	var text := Style.label("The game saves your home and restarts. It remembers this choice.", Style.SMALL)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size.x = 250
	text.size_flags_horizontal = SIZE_EXPAND_FILL
	text.size_flags_vertical = SIZE_SHRINK_CENTER
	line.add_child(text)
	for entry in [["Cancel", _cancel_renderer], ["Restart", _restart]]:
		var button := Button.new()
		button.text = entry[0]
		button.size_flags_vertical = SIZE_SHRINK_CENTER
		button.pressed.connect(entry[1])
		line.add_child(button)
	_confirm_cancel = line.get_child(1)
	return box


func _ask_renderer(method: String) -> void:
	_renderer_choice = method
	_confirm.visible = method != _current_renderer()
	_link_focus()


func _cancel_renderer() -> void:
	_confirm.visible = false
	_link_focus()
	_renderer.show_value(_current_renderer())
	_renderer.grab_focus(true)


func _restart() -> void:
	if not save_home():
		return
	_save_now()
	OS.set_restart_on_exit(true, restart_arguments(_renderer_choice))
	get_tree().quit()


## The current command line with another renderer.
static func restart_arguments(method: String) -> PackedStringArray:
	var result := PackedStringArray()
	if OS.has_feature("editor"): # run from the Godot binary, which needs to know the project
		result.append_array(["--path", ProjectSettings.globalize_path("res://")])
	var skip := false
	for arg in OS.get_cmdline_args():
		if skip:
			skip = false
		elif arg in ["--rendering-method", "--rendering-driver", "--path"]:
			skip = true
		else:
			result.append(arg)
	result.append_array(["--rendering-method", method])
	var user := OS.get_cmdline_user_args()
	if not RendererChoice.TRIAL in user:
		user.append(RendererChoice.TRIAL)
	result.append("--")
	result.append_array(user)
	return result
