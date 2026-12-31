extends "res://scripts/ui/hud_frame.gd"
## The inventory: everything the player carries on the left, the chosen thing on the right, and the
## hotbar below. Food and tools get into a slot by dragging, by clicking the slot, or with its number.
## What a thing is stands in data/items.json; building.gd keeps the amounts and the hotbar.

const Parts = preload("res://scripts/ui/hud_creature.gd")
const Species = preload("res://scripts/creatures/species.gd")
const GROUPS := [["all", "All"], ["material", "Materials"], ["food", "Food"], ["gear", "Gear"], ["charm", "Charms"]]
const EMPTY := { "all": "You carry nothing yet.", "material": "Nothing yet. Trees, rocks and crystals give materials.", "food": "No food. Glowberry bushes grow on most islands.",
	"gear": "No gear yet. A workbench makes it.", "charm": "No charms yet. Every guardian that is calmed and every ruin that is opened leaves one, and a workbench makes some from what grows on far isles." }
const COLUMNS := 7
const CELL := Vector2(102, 94)
const WIDE := 340.0 ## of the chosen thing at the right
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
var _charms: Node ## sky/charms.gd; null when only some parts are created
var _worn: HBoxContainer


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
	build_page("inventory")
	var middle := row(23)
	body.add_child(middle)
	var left := column(14)
	left.size_flags_horizontal = SIZE_EXPAND_FILL
	middle.add_child(left)
	var chips := row(8)
	left.add_child(chips)
	for entry: Array in GROUPS:
		var tab := Style.chip(entry[1], show_group.bind(entry[0]))
		chips.add_child(tab)
		_tabs[entry[0]] = tab
	var things := scrolled(left)
	_grid = GridContainer.new()
	_grid.columns = COLUMNS
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 8)
	things.add_child(_grid)
	_nothing = Style.label("", Style.BODY, Style.MUTED)
	things.add_child(_nothing)

	left.add_child(Style.divider())
	var below := row(8)
	left.add_child(below)
	_bar = row(8)
	_bar.size_flags_horizontal = SIZE_EXPAND_FILL
	below.add_child(_bar)
	_worn = row(8)
	below.add_child(_worn)
	_hint = Style.label("", Style.SMALL, Style.MUTED)
	_hint.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	left.add_child(_hint)

	middle.add_child(Style.divider(true))
	_page = column(10)
	_page.custom_minimum_size.x = WIDE
	middle.add_child(_page)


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
	var rows := _things().filter(func(one: Array) -> bool: return _group == "all" or one[2] == _group)
	if not rows.any(func(one: Array) -> bool: return one[0] == _chosen):
		_chosen = rows[0][0] if not rows.is_empty() else ""
	clear(_grid)
	for one: Array in rows:
		_grid.add_child(_cell(one))
	_grid.visible = not rows.is_empty()
	_nothing.visible = rows.is_empty()
	_nothing.text = EMPTY[_group]
	_fill_page(rows)
	_fill_bar()
	_fill_worn()


func _cell(thing: Array) -> Button:
	var id: String = thing[0]
	var button := Button.new()
	button.toggle_mode = true
	button.focus_mode = FOCUS_NONE
	button.set_pressed_no_signal(id == _chosen)
	button.custom_minimum_size = CELL
	button.tooltip_text = thing[1]
	Style.mark_chosen(button)
	button.pressed.connect(choose.bind(id))
	button.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.double_click and event.button_index == MOUSE_BUTTON_LEFT:
			if _is_charm(id):
				_toggle.call_deferred(id)
			else:
				_building.consume.call_deferred(id))
	if _building.handy(id):
		_make_source(button, { "id": id, "style": "item" }, thing[4])
	var picture := Style.picture(thing[4], 64.0)
	button.add_child(picture)
	picture.position = Vector2((CELL.x - 64.0) * 0.5, 7)
	picture.size = Vector2(64, 64)
	var worn: bool = _is_charm(id) and id in _charms.worn
	var amount := Style.outline(Style.label(("Worn" if worn else "") if thing[2] == "charm" else str(thing[3]), 15 if worn else 17, VIOLET if worn else Style.TEXT, 700), 5)
	amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	button.add_child(amount)
	amount.position = Vector2(8, CELL.y - 27.0)
	amount.size = Vector2(CELL.x - 16.0, 22)
	return button


# --- The chosen thing ---------------------------------------------------------

func _fill_page(rows: Array) -> void:
	clear(_page)
	var found := rows.filter(func(one: Array) -> bool: return one[0] == _chosen)
	if found.is_empty():
		return
	var thing: Array = found[0]
	var id: String = thing[0]
	var info: Dictionary = _building.item(id)
	var rule := _weapon(id)
	var picture := Style.picture(Parts.portrait(id.get_slice(" ", 1) + "_saddle") if id.begins_with("saddle ") else thing[4], 164.0)
	picture.size_flags_horizontal = SIZE_EXPAND | SIZE_SHRINK_CENTER
	var top := row(8)
	top.add_child(picture)
	if not rule.is_empty(): # its values stand beside it
		top.add_child(_values(rule))
	_page.add_child(Style.card(top, Vector2(16, 14), Style.CELL.darkened(0.12)))
	var name := Style.words(thing[1], 28, Style.TEXT, WIDE)
	name.add_theme_font_override("font", Style.font(700))
	_page.add_child(name)
	var group: String = { "material": "Material", "food": "Food", "gear": "Gear", "charm": "Charm" }.get(thing[2], "Material")
	_page.add_child(Style.label(group if thing[2] == "charm" else "%s, you carry %d" % [group, thing[3]], Style.SMALL, Style.ACCENT, 600))
	_page.add_child(Style.divider())
	var about: String = _charms.about(id) if _is_charm(id) else info["about"]
	if id.begins_with("saddle "):
		about = "%s. Fits a grown up %s. Put it on in the creature page (%s)." % [Species.TIERS[int(id.get_slice(" ", 2))], Species.get_info(id.get_slice(" ", 1))["name"], Keys.glyph("creature_page")]
	_page.add_child(Style.words(about, 16, Style.TEXT.darkened(0.12), WIDE))
	var line := row(6)
	for gain: Array in [["feeds", "hunger"], ["heals", "health"], ["stamina", "stamina"]]:
		if info.has(gain[0]):
			line.add_child(Style.picture(Style.resource_icon(gain[1]), 24.0))
			var amount := int(info[gain[0]])
			line.add_child(Style.label("All  " if amount >= 100 else "+%d  " % amount, 17, Style.TEXT, 700))
	if line.get_child_count() > 0:
		_page.add_child(line)
	else:
		line.free()
	if not rule.is_empty():
		_page.add_child(_price(id))
	var rest := Control.new() # what one can do stands at the bottom
	rest.size_flags_vertical = SIZE_EXPAND_FILL
	_page.add_child(rest)
	if info.has("verb"):
		_page.add_child(Style.golden("%s it" % info["verb"], func() -> void: _building.consume(id)))
	elif _is_charm(id):
		_page.add_child(_note("You can wear two charms at a time."))
		_page.add_child(Style.golden("Take it off" if id in _charms.worn else "Wear it", _toggle.bind(id)))
	elif info.get("hand", false):
		_page.add_child(_note(info.get("hint", "Comes into the hand by itself when danger is near.")))


## The entry of data/weapons.json, or an empty one for everything that is no weapon.
func _weapon(id: String) -> Dictionary:
	return _creatures.weapons.rules.get(id, {}) if _creatures and _creatures.weapons else {}


## What a weapon does, one line for each value.
func _values(rule: Dictionary) -> Control:
	var lines := [["Harm", str(int(rule["harm"]))], ["Attacks", "%.1f / s" % (1.0 / float(rule["pause"]))], ["Stamina", str(int(rule["stamina"]))], ["Reach", "%s m" % str(snappedf(float(rule["reach"]), 0.1)).trim_suffix(".0")]]
	if rule.has("uses"):
		lines.append(["Bolts", str(_building.count(rule["uses"]))])
	var list := VBoxContainer.new()
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	list.size_flags_vertical = SIZE_SHRINK_CENTER
	list.add_theme_constant_override("separation", 5)
	for line: Array in lines:
		var pair := row(6)
		var what := Style.label(line[0], Style.BODY, Style.MUTED)
		what.size_flags_horizontal = SIZE_EXPAND_FILL
		pair.add_child(what)
		pair.add_child(Style.label(line[1], 17, Style.TEXT, 700))
		list.add_child(pair)
	return list


## What it is made of at the workbench.
func _price(id: String) -> Control:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 4)
	line.add_child(Style.label("Made of ", Style.SMALL, Style.MUTED))
	for recipe: Dictionary in _building.recipes:
		if recipe["id"] == id:
			for part: String in recipe["price"]:
				var icon := Style.picture(Style.resource_icon(part), 20.0)
				line.add_child(icon)
				line.add_child(Style.label("%d " % int(recipe["price"][part]), Style.BODY, Style.TEXT, 700))
	return line


func _note(text: String) -> Label:
	return Style.words(text, Style.SMALL, Style.SECOND, WIDE)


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
	clear(_worn)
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
	clear(_bar)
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
	appear()


func close() -> void:
	vanish()
