extends VBoxContainer
## The Homes page of the pause menu: all homes with a small picture, and what one can do with them. What is on the disk comes
## from homes.gd, everything that changes something goes through save_game.gd.

const Style = preload("res://scripts/ui/hud_style.gd")
const Homes = preload("res://scripts/saves/homes.gd")
const Modes = preload("res://scripts/saves/modes.gd")

const PICTURE := Vector2(144, 81)
const NO_PICTURE := '''<circle cx="46" cy="15" r="6" fill="#ffd479"/><path d="M7 38 Q32 29 57 38 Q50 54 32 60 Q13 54 7 38Z" fill="#7a6c9c"/><path d="M7 38 Q32 29 57 38 Q32 46 7 38Z" fill="#6fcf97"/>
<path d="M20 37 V25 L31 16 L42 25 V37 Q31 41 20 37Z" fill="#e9b872"/><path d="M16 27 L31 14 L46 27" stroke="#a65a30" stroke-width="4" fill="none" stroke-linecap="round" stroke-linejoin="round"/><path d="M28 39 V30 H35 V39Z" fill="#6b3d1b"/>'''
const MODE_COLORS := { "cozy": Color(0.55, 0.90, 0.62), "standard": Color(0.38, 0.89, 0.91), "hard": Color(1.0, 0.55, 0.42) }

var saver: Node ## save_game.gd, null in small tests
var new_button := Button.new() ## for the head of the page

var _list: VBoxContainer
var _note: Label
var _chosen := "" # the home whose options are open
var _doing := "" # "" | "rename" | "delete" for that one, or "new"
var _new_mode := Modes.STANDARD
var _new_name := ""
var _pictures := {} # id -> [time of the file, texture]
var _leaving := false # the world is being built again


func setup(save_game: Node) -> void:
	saver = save_game


func _ready() -> void:
	size_flags_vertical = SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 8)
	new_button.text = "New home"
	new_button.size_flags_horizontal = SIZE_EXPAND | SIZE_SHRINK_END
	new_button.pressed.connect(_start_new)
	_note = Style.label("", Style.SMALL, Style.MUTED)
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.custom_minimum_size.x = 300
	add_child(_note)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 8)
	scroll.add_child(_list)


## Shows the list anew, with everything closed.
func open() -> void:
	_chosen = ""
	_doing = ""
	say("")
	refresh()


## Esc: closes what is open in the page. False if nothing was.
func step_back() -> bool:
	if _doing == "" and _chosen == "":
		return false
	if _doing == "":
		_chosen = ""
	_doing = ""
	refresh()
	return true


## A line under the title: what the page is, or what went wrong.
func say(trouble: String) -> void:
	_note.text = trouble if trouble != "" else "Each home has its own islands, friends and things. The one you leave is saved first."
	_note.add_theme_color_override("font_color", Style.DANGER if trouble != "" else Style.MUTED)


# --- The list ---------------------------------------------------------------

func refresh() -> void:
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	if saver == null or not saver.enabled:
		new_button.disabled = true
		return
	var full := Homes.problem(saver.folder)
	new_button.disabled = full != "" or _doing == "new"
	new_button.tooltip_text = full
	if _doing == "new":
		var fresh := _new_card()
		_list.add_child(fresh)
		_bring_up(fresh)
	var ids := Homes.ids(saver.folder)
	ids.sort_custom(func(a: String, b: String) -> bool:
		if a == saver.home or b == saver.home:
			return a == saver.home and b != saver.home
		return Homes.saved_at(saver.folder, a) > Homes.saved_at(saver.folder, b))
	for id in ids:
		var card := _card(id)
		_list.add_child(card)
		if id == _chosen:
			_bring_up(card)


## Scrolls to the card that was opened, once the heights are known.
func _bring_up(card: Control) -> void:
	for i in 2:
		await get_tree().process_frame
	if is_instance_valid(card) and card.is_inside_tree():
		(_list.get_parent() as ScrollContainer).ensure_control_visible(card)


func _again() -> void:
	refresh.call_deferred() # not while a button of the list is still being pressed


func _box(tint: Color, edge: Color) -> PanelContainer:
	var card := PanelContainer.new()
	var look := Style.panel(tint, 12, edge, Vector2(10, 10))
	look.shadow_size = 0
	card.add_theme_stylebox_override("panel", look)
	return card


func _card(id: String) -> Control:
	var here: bool = id == saver.home
	var about: Dictionary = saver.about if here else Homes.about(saver.folder, id)
	var open := id == _chosen
	var card := _box(Color(Style.SECOND, 0.10) if here else Color(1, 1, 1, 0.05), Color(Style.SECOND, 0.45) if here else (Color(1, 1, 1, 0.28) if open else Style.EDGE))
	card.set_meta("home", id)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	card.add_child(column)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 12)
	column.add_child(line)
	line.add_child(_picture(id))
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = SIZE_EXPAND_FILL
	texts.size_flags_vertical = SIZE_SHRINK_CENTER
	texts.add_theme_constant_override("separation", 1)
	line.add_child(texts)
	if open and _doing == "rename":
		texts.add_child(_rename_row(id, about["name"]))
	else:
		var title := Style.label(about["name"], Style.LARGE, Style.TEXT, 700)
		title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		title.tooltip_text = about["name"]
		texts.add_child(title)
	var saved := Homes.saved_at(saver.folder, id)
	var facts := HBoxContainer.new()
	facts.add_theme_constant_override("separation", 8)
	facts.add_child(Style.label(Modes.title(about["mode"]), 14, MODE_COLORS.get(about["mode"], Style.TEXT), 700))
	facts.add_child(Style.label("Day %d  ·  Level %d" % [about["day"], about["level"]] if saved > 0 else "Nobody has been here yet", 14))
	texts.add_child(facts)
	texts.add_child(Style.label(_times(about["played"], saved, here), Style.SMALL, Style.MUTED))

	var side := VBoxContainer.new()
	side.size_flags_vertical = SIZE_SHRINK_CENTER
	side.add_theme_constant_override("separation", 6)
	line.add_child(side)
	if here:
		var tag := Style.label("You are here", Style.SMALL, Style.SECOND, 700)
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		side.add_child(tag)
	else:
		side.add_child(_button("Play", _play.bind(id), true))
	side.add_child(_button("Close" if open else "Options", _toggle.bind(id)))
	for button: Node in side.get_children():
		if button is Button:
			button.custom_minimum_size.x = 88
	if open:
		column.add_child(_delete_row(id, about["name"]) if _doing == "delete" else _options(id, about))
	return card


func _button(text: String, pressed: Callable, strong := false) -> Button:
	var button := Button.new()
	button.text = text
	button.name = text.replace(" ", "")
	button.disabled = _leaving
	button.pressed.connect(pressed)
	if strong:
		var look := Style.panel(Color(Style.ACCENT, 0.95), 9, Style.ACCENT, Vector2(14, 7))
		look.shadow_size = 0
		var over: StyleBoxFlat = look.duplicate()
		over.bg_color = Style.ACCENT.lightened(0.2)
		button.add_theme_stylebox_override("normal", look)
		button.add_theme_stylebox_override("hover", over)
		for state: String in ["font_color", "font_hover_color", "font_focus_color"]:
			button.add_theme_color_override(state, Color(0.1, 0.07, 0.05))
	return button


## The small picture with round corners, or a drawn house.
func _picture(id: String) -> Control:
	var frame := Panel.new()
	var look := StyleBoxFlat.new()
	look.bg_color = Color(0.16, 0.20, 0.36)
	look.set_corner_radius_all(8)
	frame.add_theme_stylebox_override("panel", look)
	frame.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	frame.custom_minimum_size = PICTURE
	frame.size_flags_vertical = SIZE_SHRINK_CENTER
	frame.mouse_filter = MOUSE_FILTER_IGNORE
	var texture := _texture(id)
	Style.more_art["home"] = NO_PICTURE
	var shown := Style.picture(texture if texture else Style.resource_icon("home"), 52.0)
	shown.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED if texture else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	frame.add_child(shown)
	shown.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	return frame


func _texture(id: String) -> Texture2D:
	var file := Homes.path(saver.folder, id).path_join(Homes.PICTURE)
	var when := FileAccess.get_modified_time(file) if FileAccess.file_exists(file) else 0
	if not _pictures.has(id) or _pictures[id][0] != when:
		var image := Homes.picture(saver.folder, id)
		_pictures[id] = [when, ImageTexture.create_from_image(image) if image else null]
	return _pictures[id][1]


static func _times(played: float, saved: int, here: bool) -> String:
	var minutes := floori(played / 60.0)
	var text := "Played %d h %02d min" % [minutes / 60, minutes % 60] if minutes >= 60 else ("Played %d min" % minutes if minutes > 0 else "Just begun")
	if here or saved <= 0:
		return text
	return text + "  ·  Saved " + when_saved(saved)


## "today, 14:05", "yesterday, 9:30", "28 Dec 2026".
static func when_saved(saved: int) -> String:
	var bias := int(Time.get_time_zone_from_system()["bias"]) * 60
	var then := Time.get_datetime_dict_from_unix_time(saved + bias)
	var days := floori((Time.get_unix_time_from_system() + bias) / 86400.0) - floori((saved + bias) / 86400.0)
	if days in [0, 1]:
		return "%s, %d:%02d" % ["today" if days == 0 else "yesterday", then["hour"], then["minute"]]
	return "%d %s %d" % [then["day"], ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"][then["month"] - 1], then["year"]]


# --- What can be done with one ----------------------------------------------

func _options(id: String, about: Dictionary) -> Control:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 8)
	column.add_child(line)
	for entry: Array in [["Rename", _begin.bind("rename")], ["Copy", _copy.bind(id)], ["Delete", _begin.bind("delete")]]:
		var button := _button(entry[0], entry[1])
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		if entry[0] == "Copy" and Homes.problem(saver.folder) != "":
			button.disabled = true
			button.tooltip_text = Homes.problem(saver.folder)
		line.add_child(button)
	column.add_child(Style.label("Game mode", 14, Style.SECOND, 600))
	column.add_child(_modes(about["mode"], func(mode: String) -> void:
		say(saver.set_mode(id, mode))
		_again()))
	column.add_child(_quiet("You can change this at any time. It counts from now on; what you own and have built stays."))
	return column


## The three modes beside each other, and what the chosen one means.
func _modes(chosen: String, picked: Callable) -> Control:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 8)
	column.add_child(line)
	for mode: String in Modes.all():
		var button := _button(Modes.title(mode), picked.bind(mode))
		button.toggle_mode = true
		button.set_pressed_no_signal(mode == chosen)
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		line.add_child(button)
	column.add_child(_quiet(Modes.all()[chosen]["about"], Style.TEXT))
	return column


func _quiet(text: String, color := Style.MUTED) -> Label:
	var label := Style.label(text, Style.SMALL, color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 260
	return label


func _toggle(id: String) -> void:
	_chosen = "" if _chosen == id else id
	_doing = ""
	say("")
	_again()


func _begin(what: String) -> void:
	_doing = what
	say("")
	_again()


func _field(text: String, hint: String) -> LineEdit:
	var field := LineEdit.new()
	field.text = text
	field.placeholder_text = hint
	field.max_length = Homes.LONGEST
	field.select_all_on_focus = true
	field.size_flags_horizontal = SIZE_EXPAND_FILL
	field.add_theme_font_size_override("font_size", 17)
	for state: String in ["normal", "focus"]:
		var back := Style.panel(Color(1, 1, 1, 0.08), 8, Style.ACCENT if state == "focus" else Style.EDGE, Vector2(10, 6))
		back.shadow_size = 0
		field.add_theme_stylebox_override(state, back)
	field.ready.connect(_focus.call_deferred.bind(field))
	return field


func _focus(control: Variant) -> void:
	if is_instance_valid(control) and control.is_inside_tree():
		control.grab_focus()


func _rename_row(id: String, title: String) -> Control:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 6)
	var field := _field(title, title)
	var done := func(_text := "") -> void:
		if Homes.clean_name(field.text) != "": # an empty one means: as it was
			say(saver.rename_home(id, field.text))
		_doing = ""
		_again()
	field.text_submitted.connect(done)
	line.add_child(field)
	line.add_child(_button("Save", done))
	return line


func _copy(id: String) -> void:
	say(saver.copy_home(id))
	_again()


func _delete_row(id: String, title: String) -> Control:
	var box := _box(Color(Style.DANGER, 0.12), Color(Style.DANGER, 0.55))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	box.add_child(column)
	column.add_child(Style.label("Delete this home?", Style.BODY, Style.TEXT, 700))
	var text := "“%s” leaves this list. Its files are not destroyed: they move into the folder “deleted” beside your saves." % title
	if id == saver.home:
		var next := Homes.latest(saver.folder, id)
		text += " You are in it now, so the game goes on in " + ("“%s”." % Homes.about(saver.folder, next)["name"] if next != "" else "a new home.")
	column.add_child(_quiet(text, Style.TEXT))
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 8)
	line.alignment = BoxContainer.ALIGNMENT_END
	column.add_child(line)
	var keep := _button("Keep it", _begin.bind(""))
	keep.ready.connect(_focus.call_deferred.bind(keep))
	line.add_child(keep)
	var gone := _button("Delete", _delete.bind(id))
	for state: String in ["font_color", "font_hover_color", "font_focus_color"]:
		gone.add_theme_color_override(state, Style.DANGER)
	line.add_child(gone)
	return box


func _delete(id: String) -> void:
	if id == saver.home:
		_go(saver.delete_home.bind(id))
		return
	var trouble: String = saver.delete_home(id)
	_doing = ""
	_chosen = ""
	say(trouble)
	_again()


func _play(id: String) -> void:
	_go(saver.open_home.bind(id))


## Something after which the world is built again. That takes a moment, so the page says so first.
func _go(how: Callable) -> void:
	if _leaving:
		return
	_leaving = true
	_note.text = "One moment..."
	_note.add_theme_color_override("font_color", Style.ACCENT)
	for i in 2:
		await get_tree().process_frame
	var trouble: String = how.call()
	if trouble != "":
		_leaving = false
		_doing = ""
		say(trouble)
		refresh()


# --- A new one --------------------------------------------------------------

func _start_new() -> void:
	_doing = "new"
	_chosen = ""
	_new_mode = Modes.STANDARD
	_new_name = ""
	say("")
	_again()


func _new_card() -> Control:
	var card := _box(Color(Style.ACCENT, 0.10), Color(Style.ACCENT, 0.5))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	card.add_child(column)
	column.add_child(Style.label("A new home", Style.LARGE, Style.TEXT, 700))
	var usual := Homes.free_name(saver.folder, "New home")
	var field := _field(_new_name, usual)
	field.text_changed.connect(func(text: String) -> void: _new_name = text)
	column.add_child(field)
	column.add_child(_modes(_new_mode, func(mode: String) -> void:
		_new_mode = mode
		_again()))
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 8)
	line.alignment = BoxContainer.ALIGNMENT_END
	column.add_child(line)
	line.add_child(_button("Cancel", _begin.bind("")))
	var begin := func(_text := "") -> void:
		_go(saver.new_home.bind(_new_name if Homes.clean_name(_new_name) != "" else usual, _new_mode))
	field.text_submitted.connect(begin)
	line.add_child(_button("Start here", begin, true))
	return card
