extends Control
## The inventory: everything the player carries on the left, the chosen thing on the right, and the
## hotbar below. Food and tools get into a slot by dragging, by clicking the slot, or with its number.
## What a thing is stands in data/items.json; building.gd keeps the amounts and the hotbar.

signal closed

const Style = preload("res://scripts/hud_style.gd")
const Keys = preload("res://scripts/keys.gd")
const Parts = preload("res://scripts/hud_creature.gd")
const Species = preload("res://scripts/creatures/species.gd")
const GROUPS := [["all", "All"], ["material", "Materials"], ["food", "Food"], ["gear", "Gear"], ["charm", "Charms"]]
const EMPTY := { "all": "You carry nothing yet.", "material": "Nothing yet. Trees, rocks and crystals give materials.", "food": "No food. Glowberry bushes grow on most islands.",
	"gear": "No gear yet. A workbench makes it.", "charm": "No charms yet. Every guardian that is calmed and every ruin that is opened leaves one." }
const COLUMNS := 6
const CELL := 98.0
const SLOT := 66.0
const VIOLET := Color(0.76, 0.66, 1.0) ## of what is worn

var _building: Node
var _creatures: Node
var _icons: Dictionary ## of the building parts, filled by hud.gd
var _group := "all"
var _chosen := ""
var _tabs := {}
var _grid: GridContainer
var _nothing: Label
var _page: VBoxContainer
var _bar: HBoxContainer
var _hint: Label
var _tween: Tween
var _charms: Node ## sky/charms.gd; null when only some parts are created
var _worn: HBoxContainer
var _centre: CenterContainer


func setup(building: Node, creatures: Node, icons: Dictionary) -> void:
	_building = building
	_creatures = creatures
	_icons = icons


## Called by hook.gd when the interface is there.
func wear_with(charms: Node) -> void:
	_charms = charms
	charms.changed.connect(func() -> void:
		if visible:
			refresh())


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	visible = false
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.03, 0.07, 0.42)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	shade.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			closed.emit())
	var centre := CenterContainer.new()
	_centre = centre
	centre.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(centre)
	centre.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Style.panel(Style.INK_SOLID, 18, Style.EDGE, Vector2(22, 18)))
	centre.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	panel.add_child(column)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	column.add_child(top)
	var title := Style.label("Inventory", Style.TITLE, Style.TEXT, 700)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(title)
	for entry: Array in GROUPS:
		var tab := Button.new()
		tab.text = entry[1]
		tab.toggle_mode = true
		tab.focus_mode = FOCUS_NONE
		tab.pressed.connect(show_group.bind(entry[0]))
		top.add_child(tab)
		_tabs[entry[0]] = tab

	var middle := HBoxContainer.new()
	middle.add_theme_constant_override("separation", 20)
	column.add_child(middle)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(COLUMNS * (CELL + 8.0) + 6.0, 396)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	middle.add_child(scroll)
	var things := VBoxContainer.new()
	things.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(things)
	_grid = GridContainer.new()
	_grid.columns = COLUMNS
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 8)
	things.add_child(_grid)
	_nothing = Style.label("", Style.BODY, Style.MUTED)
	things.add_child(_nothing)
	_page = VBoxContainer.new()
	_page.custom_minimum_size.x = 300
	_page.add_theme_constant_override("separation", 8)
	middle.add_child(_page)

	var below := HBoxContainer.new()
	below.add_theme_constant_override("separation", 20)
	column.add_child(below)
	_bar = HBoxContainer.new()
	_bar.add_theme_constant_override("separation", 8)
	below.add_child(_bar)
	_hint = Style.label("", Style.SMALL, Style.MUTED)
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.custom_minimum_size.x = 150
	_hint.size_flags_horizontal = SIZE_EXPAND_FILL
	_hint.size_flags_vertical = SIZE_SHRINK_CENTER
	below.add_child(_hint)
	_worn = HBoxContainer.new()
	_worn.add_theme_constant_override("separation", 8)
	below.add_child(_worn)


func show_group(group: String) -> void:
	_group = group
	refresh()


func choose(id: String) -> void:
	_chosen = id
	refresh()


## Number keys put the chosen thing into that slot. hud.gd handles the keys that close the page.
func _input(event: InputEvent) -> void:
	if not visible or not event is InputEventKey or not event.pressed or event.echo:
		return
	var code: int = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
	for i in _building.hotbar.size():
		if code == Keys.code("slot_%d" % (i + 1)):
			_building.assign(i, _chosen)
			get_viewport().set_input_as_handled()


# --- What is there ------------------------------------------------------------

## All that is carried, as [id, name, group, amount, picture]. Saddles are kept by creatures.gd.
func _things() -> Array:
	var rows := []
	var ids: Array = _building.items.keys()
	for id: String in _building.inventory:
		if not id in ids:
			ids.append(id)
	for id: String in ids:
		if _building.count(id) > 0:
			var info: Dictionary = _building.item(id)
			rows.append([id, info["name"], info["group"], _building.count(id), Style.resource_icon(id)])
	var saddles := {}
	for saddle: Dictionary in _creatures.gear if _creatures else []:
		var key := "saddle %s %d" % [saddle["species"], int(saddle["tier"])]
		saddles[key] = int(saddles.get(key, 0)) + 1
	for key: String in saddles:
		var species := key.get_slice(" ", 1)
		rows.append([key, Species.get_info(species)["saddle"]["name"], "gear", saddles[key], Style.resource_icon("saddle")])
	return rows


func refresh() -> void:
	for group: String in _tabs:
		_tabs[group].set_pressed_no_signal(group == _group)
	var rows := _things().filter(func(row: Array) -> bool: return _group == "all" or row[2] == _group)
	if not rows.any(func(row: Array) -> bool: return row[0] == _chosen):
		_chosen = rows[0][0] if not rows.is_empty() else ""
	_clear(_grid)
	for row: Array in rows:
		_grid.add_child(_cell(row))
	_grid.visible = not rows.is_empty()
	_nothing.visible = rows.is_empty()
	_nothing.text = EMPTY[_group]
	_fill_page(rows)
	_fill_bar()
	_fill_worn()
	# Texts are very tall until they know their width, and the window must not stay where it was put for that.
	if is_inside_tree() and not get_tree().process_frame.is_connected(_centre.queue_sort):
		get_tree().process_frame.connect(_centre.queue_sort, CONNECT_ONE_SHOT)


func _clear(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()


func _cell(row: Array) -> Button:
	var id: String = row[0]
	var button := Button.new()
	button.toggle_mode = true
	button.focus_mode = FOCUS_NONE
	button.set_pressed_no_signal(id == _chosen)
	button.custom_minimum_size = Vector2(CELL, CELL)
	button.tooltip_text = row[1]
	_mark(button)
	button.pressed.connect(choose.bind(id))
	button.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.double_click and event.button_index == MOUSE_BUTTON_LEFT:
			if _is_charm(id):
				_toggle.call_deferred(id)
			else:
				_building.consume.call_deferred(id))
	if _building.handy(id):
		_make_source(button, { "id": id, "style": "item" }, row[4])
	var picture := Style.picture(row[4], 60.0)
	button.add_child(picture)
	picture.position = Vector2((CELL - 60.0) * 0.5, 12)
	picture.size = Vector2(60, 60)
	var worn: bool = _is_charm(id) and id in _charms.worn
	var amount := Style.outline(Style.label(("Worn" if worn else "") if row[2] == "charm" else str(row[3]), 15 if worn else 17, VIOLET if worn else Style.TEXT, 700), 5)
	amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	button.add_child(amount)
	amount.position = Vector2(8, CELL - 28.0)
	amount.size = Vector2(CELL - 16.0, 22)
	return button


func _mark(button: Button) -> void:
	var on := Style.panel(Color(Style.ACCENT, 0.18), 10, Style.ACCENT, Vector2(4, 4))
	on.set_border_width_all(2)
	on.shadow_size = 0
	button.add_theme_stylebox_override("pressed", on)
	button.add_theme_stylebox_override("hover_pressed", on)


# --- The chosen thing ---------------------------------------------------------

func _fill_page(rows: Array) -> void:
	_clear(_page)
	var found := rows.filter(func(row: Array) -> bool: return row[0] == _chosen)
	if found.is_empty():
		return
	var row: Array = found[0]
	var picture := Style.picture(Parts.portrait(_chosen.get_slice(" ", 1) + "_saddle") if _chosen.begins_with("saddle ") else row[4], 132.0)
	picture.size_flags_horizontal = SIZE_SHRINK_CENTER
	_page.add_child(picture)
	var name := Style.label(row[1], 24, Style.TEXT, 700)
	name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name.custom_minimum_size.x = _page.custom_minimum_size.x
	_page.add_child(name)
	var id: String = row[0]
	var info: Dictionary = _building.item(id)
	var about: String = _charms.about(id) if _is_charm(id) else info["about"]
	if id.begins_with("saddle "):
		about = "%s. Fits a grown up %s. Put it on in the creature page (%s)." % [Species.TIERS[int(id.get_slice(" ", 2))], Species.get_info(id.get_slice(" ", 1))["name"], Keys.glyph("creature_page")]
	var text := Style.label(about, Style.BODY, Style.MUTED)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size.x = _page.custom_minimum_size.x
	_page.add_child(text)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 6)
	_page.add_child(line)
	for gain: Array in [["feeds", "hunger"], ["heals", "health"], ["stamina", "stamina"]]:
		if info.has(gain[0]):
			line.add_child(Style.picture(Style.resource_icon(gain[1]), 20.0))
			var amount := int(info[gain[0]])
			line.add_child(Style.label("All " if amount >= 100 else "+%d " % amount, Style.BODY, Style.TEXT, 700))
	if info.has("verb"):
		_page.add_child(_action("%s it" % info["verb"], func() -> void: _building.consume(id)))
	elif _is_charm(id):
		_page.add_child(_action("Take it off" if id in _charms.worn else "Wear it", _toggle.bind(id)))
		_page.add_child(_note("You can wear two charms at a time."))
	elif info.get("hand", false):
		_page.add_child(_note(info.get("hint", "Comes into the hand by itself when danger is near.")))


func _action(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = FOCUS_NONE
	button.custom_minimum_size.y = 42
	var main := Style.panel(Style.ACCENT, 9, Style.ACCENT, Vector2(16, 8))
	main.shadow_size = 0
	var bright: StyleBoxFlat = main.duplicate()
	bright.bg_color = Style.ACCENT.lightened(0.2)
	for state: Array in [["normal", main], ["hover", bright], ["pressed", bright]]:
		button.add_theme_stylebox_override(state[0], state[1])
	for state: String in ["font_color", "font_hover_color", "font_pressed_color"]:
		button.add_theme_color_override(state, Color(0.1, 0.07, 0.05))
	button.pressed.connect(action)
	return button


func _note(text: String) -> Label:
	var label := Style.label(text, Style.SMALL, Style.SECOND)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = _page.custom_minimum_size.x
	return label


# --- Charms -------------------------------------------------------------------

func _is_charm(id: String) -> bool:
	return _charms != null and _building.item(id)["group"] == "charm"


func _toggle(id: String) -> void:
	if id in _charms.worn:
		_charms.take_off(id)
	else:
		_charms.wear(id)


## The two places for charms, beside the hotbar. Only there once one has a charm.
func _fill_worn() -> void:
	_clear(_worn)
	_worn.visible = _charms != null and not _charms.owned().is_empty()
	if not _worn.visible:
		return
	for i: int in _charms.worn.size():
		var id: String = _charms.worn[i]
		var button := Button.new()
		button.focus_mode = FOCUS_NONE
		button.custom_minimum_size = Vector2(SLOT, SLOT)
		var frame := Style.panel(Color(VIOLET, 0.10 if id == "" else 0.20), 33, Color(VIOLET, 0.45 if id == "" else 0.95), Vector2(4, 4))
		frame.set_border_width_all(2)
		frame.shadow_size = 0
		for state: String in ["normal", "hover", "pressed"]:
			button.add_theme_stylebox_override(state, frame)
		button.tooltip_text = "Room for a charm" if id == "" else String(_building.item(id)["name"])
		if id != "":
			var picture := Style.picture(Style.resource_icon(id), 50.0)
			button.add_child(picture)
			picture.position = Vector2.ONE * (SLOT - 50.0) * 0.5
			picture.size = Vector2(50, 50)
		button.pressed.connect(func() -> void:
			if _is_charm(_chosen) and not _chosen in _charms.worn:
				_charms.wear(_chosen, i)
			elif id != "":
				choose(id))
		button.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
				_charms.wear.call_deferred("", i))
		_worn.add_child(button)


# --- The hotbar ---------------------------------------------------------------

func _fill_bar() -> void:
	_clear(_bar)
	var handy: bool = _building.handy(_chosen)
	for i in _building.hotbar.size():
		_bar.add_child(_slot(i, _building.hotbar[i]))
	_hint.text = ("Click a slot, press its number or drag %s there." % _building.item(_chosen)["name"] if handy else "Food and tools can go into the hotbar.") + " A right click empties a slot."


func _slot(index: int, entry: Dictionary) -> Button:
	var button := Button.new()
	button.focus_mode = FOCUS_NONE
	button.custom_minimum_size = Vector2(SLOT, SLOT)
	var icon: Texture2D = null
	if not entry.is_empty():
		var item: bool = entry["style"] == "item"
		icon = Style.resource_icon(entry["id"]) if item else _icons.get(entry["id"] + "/" + entry["style"])
		button.tooltip_text = _building.item(entry["id"])["name"] if item else _building.definition(entry["id"])["name"]
		var picture := Style.picture(icon, 48.0)
		button.add_child(picture)
		picture.position = Vector2.ONE * (SLOT - 48.0) * 0.5
		picture.size = Vector2(48, 48)
		if item and _building.count(entry["id"]) < 1:
			picture.modulate = Color(0.5, 0.52, 0.62, 0.45)
		_make_source(button, entry, icon)
	button.add_child(_at(Style.label(str(index + 1), 12, Style.MUTED, 700), Vector2(7, 3)))
	button.pressed.connect(func() -> void: _building.assign(index, _chosen))
	button.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
			_building.clear_slot.call_deferred(index))
	button.set_meta("slot", index)
	_make_target(button, entry, icon)
	return button


func _at(node: Control, place: Vector2) -> Control:
	node.position = place
	return node


# --- Dragging -------------------------------------------------------------------

func _drag(entry: Dictionary, icon: Texture2D, button: Control) -> Variant:
	if entry.is_empty():
		return null
	var holder := Control.new() # so that the picture is under the pointer
	var picture := Style.picture(icon, 54.0)
	picture.position = Vector2(-27, -27)
	picture.size = Vector2(54, 54)
	holder.add_child(picture)
	button.set_drag_preview(holder)
	return entry.duplicate()


func _make_source(button: Control, entry: Dictionary, icon: Texture2D) -> void:
	button.set_drag_forwarding(func(_place: Vector2) -> Variant: return _drag(entry, icon, button), Callable(), Callable())


func _make_target(button: Control, entry: Dictionary, icon: Texture2D) -> void:
	var index: int = button.get_meta("slot")
	button.set_drag_forwarding(func(_place: Vector2) -> Variant: return _drag(entry, icon, button),
		func(_place: Vector2, data: Variant) -> bool: return data is Dictionary and data.has("id") and data.has("style"),
		func(_place: Vector2, data: Variant) -> void: _building.assign.call_deferred(index, data["id"], data["style"]))


# --- Opening ----------------------------------------------------------------------

func open() -> void:
	refresh()
	visible = true
	_fade(1.0)


func close() -> void:
	_fade(0.0)
	_tween.tween_callback(hide)


func _fade(to: float) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", to, 0.12)
