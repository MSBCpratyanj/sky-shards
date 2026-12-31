extends "res://scripts/ui/hud_frame.gd"
## The page of a crate: what lies in it on the left, what the player carries on the right, and between them what to do
## with the chosen thing. Moving things is done by storage.gd.

const Parts = preload("res://scripts/ui/hud_creature.gd")
const CELL := 88.0
const GAP := 7.0
const MIDDLE := 220.0
const COLUMNS := 4

var _storage: Node3D
var _building: Node3D
var _chosen := "" # a thing, and on which side it was chosen
var _in_crate := false
var _grids := {} # whether it is the crate -> { scroll, grid, empty }
var _page: VBoxContainer
var _amount: Label
var _bar: Parts.Bar
var _alike: Button


func setup(storage: Node3D) -> void:
	_storage = storage
	_building = storage.main.building


func _ready() -> void:
	build_window("Crate", Vector2(1056, 520))
	_bar = Parts.Bar.new(Style.ACCENT, 170.0, 9.0)
	_bar.size_flags_horizontal = SIZE_SHRINK_BEGIN
	_amount = Style.label("", Style.BODY, Style.MUTED, 600)
	_amount.size_flags_vertical = SIZE_SHRINK_CENTER
	_alike = Style.button("Put away what is in here already", func() -> void: _storage.put_alike(_storage.here))
	_alike.size_flags_vertical = SIZE_SHRINK_CENTER
	var at := note.get_index()
	for part: Control in [_alike, _amount, _bar]: # in the head: the filling at the left, the button at the right
		_head.add_child(part)
		_head.move_child(part, at if part != _alike else at + 1)
	var gap := Control.new()
	gap.custom_minimum_size.x = 14
	_head.add_child(gap)
	_head.move_child(gap, at)

	var all := column(12)
	body.add_child(all)
	var middle := row(20)
	middle.size_flags_vertical = SIZE_EXPAND_FILL
	all.add_child(middle)
	middle.add_child(_side(true, "In the crate"))
	middle.add_child(Style.divider(true))
	_page = column(10)
	_page.custom_minimum_size.x = MIDDLE
	_page.alignment = BoxContainer.ALIGNMENT_CENTER
	middle.add_child(_page)
	middle.add_child(Style.divider(true))
	middle.add_child(_side(false, "With you"))
	all.add_child(Style.words("A double click or dragging moves all of it, a right click one. Benches, fires and builders within %d m use what is in here. After a knock-out it is still all there." % int(_storage.REACH), Style.SMALL, Style.MUTED))
	_building.inventory_changed.connect(func() -> void:
		if visible:
			refresh())


func _side(crate: bool, title: String) -> Control:
	var box := column(8)
	box.size_flags_horizontal = SIZE_EXPAND_FILL
	box.add_child(Style.label(title, Style.BODY, Style.ACCENT, 700))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	box.add_child(scroll)
	var inside := VBoxContainer.new()
	inside.size_flags_horizontal = SIZE_EXPAND_FILL
	inside.size_flags_vertical = SIZE_EXPAND_FILL
	inside.mouse_filter = MOUSE_FILTER_PASS
	scroll.add_child(inside)
	var grid := GridContainer.new()
	grid.columns = COLUMNS
	grid.add_theme_constant_override("h_separation", int(GAP))
	grid.add_theme_constant_override("v_separation", int(GAP))
	grid.mouse_filter = MOUSE_FILTER_PASS
	inside.add_child(grid)
	var empty := Style.label("Nothing yet." if crate else "You carry nothing.", Style.BODY, Style.MUTED)
	inside.add_child(empty)
	_grids[crate] = { "scroll": scroll, "grid": grid, "empty": empty }
	_make_target(scroll, crate)
	return box


# --- What is there ----------------------------------------------------------

## [id, amount] in the order of data/items.json.
func _things(crate: bool) -> Array:
	var stock: Dictionary = _storage.crates.get(_storage.here, {}) if crate else _building.inventory
	var ids: Array = _building.items.keys()
	for id: String in stock:
		if not id in ids:
			ids.append(id)
	var rows := []
	for id: String in ids:
		if int(stock.get(id, 0)) > 0 and (crate or _storage.may_store(id)):
			rows.append([id, int(stock[id])])
	return rows


func refresh() -> void:
	if not is_instance_valid(_storage.here) or not _storage.crates.has(_storage.here):
		return
	var room: int = _storage.room(_storage.here)
	var filled: int = _storage.filled(_storage.here)
	_amount.text = "%d of %d" % [filled, room]
	_bar.color = Style.ACCENT if filled < room else Style.DANGER
	_bar.set_value(filled / float(room))
	_alike.disabled = filled >= room or not _storage.crates[_storage.here].keys().any(func(id: String) -> bool: return _building.count(id) > 0 and _storage.may_store(id))
	_choose_near()
	for crate: bool in _grids:
		var grid: GridContainer = _grids[crate]["grid"]
		clear(grid)
		var rows := _things(crate)
		for row: Array in rows:
			grid.add_child(_cell(row[0], row[1], crate))
		grid.visible = not rows.is_empty()
		_grids[crate]["empty"].visible = rows.is_empty()
	_fill_page()


## When the chosen thing is used up on its side, the next one there is chosen, so that one can go on.
func _choose_near() -> void:
	var rows := _things(_in_crate).map(func(row: Array) -> String: return row[0])
	if _chosen in rows:
		return
	if rows.is_empty():
		_in_crate = not _in_crate
		rows = _things(_in_crate).map(func(row: Array) -> String: return row[0])
	var order: Array = _building.items.keys()
	var after := rows.filter(func(id: String) -> bool: return order.find(id) > order.find(_chosen))
	_chosen = after[0] if not after.is_empty() else (rows[-1] if not rows.is_empty() else "")


func choose(id: String, crate: bool) -> void:
	_chosen = id
	_in_crate = crate
	refresh()


## Moves some of a thing to the other side.
func move(id: String, crate: bool, amount: int) -> void:
	if crate:
		_storage.fetch(_storage.here, id, amount)
	elif _storage.put(_storage.here, id, amount) == 0:
		_building.message.emit("The crate is full")


func _cell(id: String, amount: int, crate: bool) -> Button:
	var button := Button.new()
	button.toggle_mode = true
	button.focus_mode = FOCUS_NONE
	button.set_pressed_no_signal(id == _chosen and crate == _in_crate)
	button.custom_minimum_size = Vector2(CELL, CELL)
	button.tooltip_text = _building.item(id)["name"]
	Style.mark_chosen(button)
	button.pressed.connect(choose.bind(id, crate))
	button.gui_input.connect(func(event: InputEvent) -> void:
		if not event is InputEventMouseButton or not event.pressed:
			return
		if event.button_index == MOUSE_BUTTON_LEFT and event.double_click:
			move.call_deferred(id, crate, _storage.MOST)
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			move.call_deferred(id, crate, 1))
	var side := CELL - 32.0
	var picture := Style.picture(Style.resource_icon(id), side)
	button.add_child(picture)
	picture.position = Vector2(16, 8)
	picture.size = Vector2(side, side)
	var label := Style.outline(Style.label(str(amount), 16, Style.TEXT, 700), 5)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	button.add_child(label)
	label.position = Vector2(6, CELL - 26.0)
	label.size = Vector2(CELL - 13.0, 20)
	_make_target(button, crate, id)
	return button


# --- The chosen thing -------------------------------------------------------

func _fill_page() -> void:
	clear(_page)
	if _chosen == "":
		return
	var picture := Style.picture(Style.resource_icon(_chosen), 120.0)
	picture.size_flags_horizontal = SIZE_SHRINK_CENTER
	_page.add_child(picture)
	var title := Style.label(_building.item(_chosen)["name"], 24, Style.TEXT, 700)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_page.add_child(title)
	var there: int = _storage.count(_storage.here, _chosen) if _in_crate else _building.count(_chosen)
	var fits: int = there if _in_crate else mini(there, _storage.room(_storage.here) - _storage.filled(_storage.here))
	_page.add_child(_small("Take out" if _in_crate else ("Put in" if fits > 0 else "The crate is full")))
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 6)
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	_page.add_child(line)
	for step: Array in [["1", 1], ["10", 10], ["All", _storage.MOST]]:
		var button := Style.button(step[0])
		button.custom_minimum_size = Vector2(62, 44)
		if step[0] == "All" and fits > 0:
			Style.gild(button)
		button.disabled = fits < 1
		button.pressed.connect(move.bind(_chosen, _in_crate, step[1]))
		line.add_child(button)


func _small(text: String) -> Label:
	var label := Style.label(text, Style.SMALL, Style.SECOND, 600)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label


# --- Dragging ---------------------------------------------------------------

## A thing can be dragged from here, if there is one, and those of the other side can be dropped here.
func _make_target(node: Control, crate: bool, id := "") -> void:
	node.set_drag_forwarding(func(_place: Vector2) -> Variant:
			if id == "":
				return null
			var holder := Control.new() # so that the picture is under the pointer
			var picture := Style.picture(Style.resource_icon(id), 54.0)
			picture.position = Vector2(-27, -27)
			picture.size = Vector2(54, 54)
			holder.add_child(picture)
			node.set_drag_preview(holder)
			return { "stored": id, "crate": crate },
		func(_place: Vector2, data: Variant) -> bool: return data is Dictionary and data.has("stored") and data["crate"] != crate,
		func(_place: Vector2, data: Variant) -> void: move.call_deferred(data["stored"], data["crate"], _storage.MOST))


# --- Opening ----------------------------------------------------------------

func _process(_delta: float) -> void:
	if visible and not is_instance_valid(_storage.here):
		closed.emit()


func open() -> void:
	for crate: bool in _grids:
		_grids[crate]["scroll"].scroll_vertical = 0
	_in_crate = false
	_chosen = ""
	var rows := _things(false)
	if not rows.is_empty():
		_chosen = rows[0][0]
	refresh()
	appear()


func close() -> void:
	vanish()
