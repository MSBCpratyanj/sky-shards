extends Control
## The page of a crate: what lies in it on the left, what the player carries on the right, and between them what to do
## with the chosen thing. Moving things is done by storage.gd.

signal closed

const Style = preload("res://scripts/hud_style.gd")
const Parts = preload("res://scripts/hud_creature.gd")
const CELL := 84.0
const GAP := 7.0
const MIDDLE := 196.0

var _storage: Node3D
var _building: Node3D
var _chosen := "" # a thing, and on which side it was chosen
var _in_crate := false
var _grids := {} # whether it is the crate -> { scroll, grid, empty }
var _page: VBoxContainer
var _amount: Label
var _bar: Parts.Bar
var _alike: Button
var _tween: Tween


func setup(storage: Node3D) -> void:
	_storage = storage
	_building = storage.main.building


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
	centre.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(centre)
	centre.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Style.panel(Style.INK_SOLID, 18, Style.EDGE, Vector2(22, 18)))
	centre.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	panel.add_child(column)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 14)
	column.add_child(top)
	top.add_child(Style.picture(Style.resource_icon("crate"), 34.0))
	top.add_child(Style.label("Crate", Style.TITLE, Style.TEXT, 700))
	_bar = Parts.Bar.new(Style.ACCENT, 150.0)
	_bar.size_flags_horizontal = SIZE_SHRINK_BEGIN
	top.add_child(_bar)
	_amount = Style.label("", Style.BODY, Style.MUTED, 600)
	_amount.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(_amount)
	_alike = Button.new()
	_alike.text = "Put away what is in here already"
	_alike.focus_mode = FOCUS_NONE
	_alike.pressed.connect(func() -> void: _storage.put_alike(_storage.here))
	top.add_child(_alike)

	var middle := HBoxContainer.new()
	middle.add_theme_constant_override("separation", 18)
	column.add_child(middle)
	middle.add_child(_side(true, "In the crate"))
	_page = VBoxContainer.new()
	_page.custom_minimum_size.x = MIDDLE
	_page.alignment = BoxContainer.ALIGNMENT_CENTER
	_page.add_theme_constant_override("separation", 8)
	middle.add_child(_page)
	middle.add_child(_side(false, "With you"))
	var hint := Style.label("A double click or dragging moves all of it, a right click one. Benches, fires and builders within %d m use what is in here. After a knock-out it is still all there." % int(_storage.REACH), Style.SMALL, Style.MUTED)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(hint)
	_building.inventory_changed.connect(func() -> void:
		if visible:
			refresh())


func _side(crate: bool, title: String) -> Control:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	column.add_child(Style.label(title, Style.BODY, Style.ACCENT, 700))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	var inside := VBoxContainer.new()
	inside.size_flags_horizontal = SIZE_EXPAND_FILL
	inside.size_flags_vertical = SIZE_EXPAND_FILL
	inside.mouse_filter = MOUSE_FILTER_PASS
	scroll.add_child(inside)
	var grid := GridContainer.new()
	grid.add_theme_constant_override("h_separation", int(GAP))
	grid.add_theme_constant_override("v_separation", int(GAP))
	grid.mouse_filter = MOUSE_FILTER_PASS
	inside.add_child(grid)
	var empty := Style.label("Nothing yet." if crate else "You carry nothing.", Style.BODY, Style.MUTED)
	inside.add_child(empty)
	_grids[crate] = { "scroll": scroll, "grid": grid, "empty": empty }
	_make_target(scroll, crate)
	return column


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
	_alike.modulate.a = 0.45 if _alike.disabled else 1.0
	_choose_near()
	for crate: bool in _grids:
		var grid: GridContainer = _grids[crate]["grid"]
		_clear(grid)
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


func _clear(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()


func _cell(id: String, amount: int, crate: bool) -> Button:
	var button := Button.new()
	button.toggle_mode = true
	button.focus_mode = FOCUS_NONE
	button.set_pressed_no_signal(id == _chosen and crate == _in_crate)
	button.custom_minimum_size = Vector2(CELL, CELL)
	button.tooltip_text = _building.item(id)["name"]
	var on := Style.panel(Color(Style.ACCENT, 0.18), 10, Style.ACCENT, Vector2(4, 4))
	on.set_border_width_all(2)
	on.shadow_size = 0
	button.add_theme_stylebox_override("pressed", on)
	button.add_theme_stylebox_override("hover_pressed", on)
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
	_clear(_page)
	if _chosen == "":
		return
	var picture := Style.picture(Style.resource_icon(_chosen), 88.0)
	picture.size_flags_horizontal = SIZE_SHRINK_CENTER
	_page.add_child(picture)
	var title := Style.label(_building.item(_chosen)["name"], Style.LARGE, Style.TEXT, 700)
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
		var button := Button.new()
		button.text = step[0]
		button.focus_mode = FOCUS_NONE
		button.custom_minimum_size = Vector2(56, 40)
		button.disabled = fits < 1
		button.modulate.a = 0.45 if button.disabled else 1.0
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
	var wide := minf(size.x - 40.0, 1180.0) - 44.0 - MIDDLE - 36.0
	var columns := clampi(floori((wide * 0.5 - 8.0 + GAP) / (CELL + GAP)), 2, 4)
	for crate: bool in _grids:
		_grids[crate]["grid"].columns = columns
		_grids[crate]["scroll"].custom_minimum_size = Vector2(columns * (CELL + GAP) + 8.0, minf(4.5 * (CELL + GAP), size.y - 230.0))
		_grids[crate]["scroll"].scroll_vertical = 0
	_in_crate = false
	_chosen = ""
	var rows := _things(false)
	if not rows.is_empty():
		_chosen = rows[0][0]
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
