extends Control
## The page of a campfire: what is on the fire, and what can be cooked. One row for each dish of data/cooking.json.

signal closed

const Style = preload("res://scripts/hud_style.gd")

var _survival: Node3D
var _cooking: Node3D
var _building: Node3D
var _rows: Array[Dictionary] = []
var _places: Array[Dictionary] = []
var _tween: Tween
var _scroll: ScrollContainer
var _done := "" # the dish that was ready last
var _done_for := 0.0 # seconds that this is still shown


func setup(survival: Node3D) -> void:
	_survival = survival
	_cooking = survival.cooking
	_building = survival.main.building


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
	panel.add_theme_stylebox_override("panel", Style.panel(Style.INK_SOLID, 18, Style.EDGE, Vector2(20, 16)))
	centre.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	panel.add_child(column)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	column.add_child(top)
	var title := Style.label("Campfire", Style.TITLE, Style.TEXT, 700)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(title)
	for i in 3:
		top.add_child(_place())
	var scroll := ScrollContainer.new()
	_scroll = scroll
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	scroll.add_child(list)
	for dish: Dictionary in _cooking.dishes:
		_add_row(list, dish)
	_cooking.changed.connect(_when_seen)
	_cooking.done.connect(func(id: String, fire: Node3D) -> void:
		if visible and fire == _cooking.here:
			_done = id
			_done_for = 3.0)
	_building.inventory_changed.connect(_when_seen)


func _when_seen() -> void:
	if visible:
		refresh()


## One of the places over the fire: the dish, and how far it is.
func _place() -> Control:
	var box := PanelContainer.new()
	var back := Style.panel(Color(1, 1, 1, 0.05), 12, Style.EDGE, Vector2(9, 5))
	back.shadow_size = 0
	box.add_theme_stylebox_override("panel", back)
	box.custom_minimum_size = Vector2(134, 46)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 8)
	box.add_child(line)
	var icon := Style.picture(Style.resource_icon("warmth"), 34.0)
	line.add_child(icon)
	var texts := VBoxContainer.new()
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.size_flags_horizontal = SIZE_EXPAND_FILL
	texts.add_theme_constant_override("separation", 3)
	line.add_child(texts)
	var text := Style.label("Free", Style.SMALL, Style.MUTED, 600)
	texts.add_child(text)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(70, 7)
	bar.max_value = 1.0
	bar.step = 0.0
	for part: Array in [["background", Color(0.04, 0.05, 0.10, 0.8)], ["fill", Style.ACCENT]]:
		var look := StyleBoxFlat.new()
		look.bg_color = part[1]
		look.set_corner_radius_all(3)
		bar.add_theme_stylebox_override(part[0], look)
	texts.add_child(bar)
	_places.append({ "icon": icon, "text": text, "bar": bar })
	return box


func _add_row(parent: Node, dish: Dictionary) -> void:
	var thing: Dictionary = _building.item(dish["id"])
	var box := PanelContainer.new()
	var back := Style.panel(Color(1, 1, 1, 0.05), 12, Style.EDGE, Vector2(12, 7))
	back.shadow_size = 0
	box.add_theme_stylebox_override("panel", back)
	parent.add_child(box)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 14)
	box.add_child(line)
	line.add_child(Style.picture(Style.resource_icon(dish["id"]), 54.0))
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = SIZE_EXPAND_FILL
	texts.add_theme_constant_override("separation", 3)
	line.add_child(texts)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 5)
	texts.add_child(head)
	var title := Style.label(thing["name"], Style.LARGE, Style.TEXT, 700)
	title.custom_minimum_size.x = 190
	head.add_child(title)
	for gain: Array in [["feeds", "hunger"], ["heals", "health"], ["stamina", "stamina"]]:
		if thing.has(gain[0]):
			head.add_child(Style.picture(Style.resource_icon(gain[1]), 17.0))
			var amount := Style.label("+%d" % int(thing[gain[0]]), Style.SMALL, Style.TEXT, 700)
			amount.custom_minimum_size.x = 36
			head.add_child(amount)
	var gives: Dictionary = thing.get("effects", {})
	for kind: String in gives:
		head.add_child(Style.picture(Style.resource_icon(kind), 17.0))
		head.add_child(Style.label("%d min " % roundi(float(gives[kind]) / 60.0), Style.SMALL, Style.TEXT, 700))
	var about := Style.label(thing.get("about", ""), Style.SMALL, Style.MUTED)
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	texts.add_child(about)
	var price := HBoxContainer.new()
	price.add_theme_constant_override("separation", 5)
	texts.add_child(price)
	var amounts := {}
	for what: String in dish["needs"]:
		price.add_child(Style.picture(Style.resource_icon(what if _building.items.has(what) else "berry"), 20.0))
		var amount := Style.label("", Style.SMALL, Style.TEXT, 600)
		amount.custom_minimum_size.x = 104
		price.add_child(amount)
		amounts[what] = amount
	var button := Button.new()
	button.custom_minimum_size = Vector2(112, 42)
	button.size_flags_vertical = SIZE_SHRINK_CENTER
	button.focus_mode = FOCUS_NONE
	button.pressed.connect(func() -> void: _cooking.start(dish, _cooking.here))
	line.add_child(button)
	_rows.append({ "dish": dish, "amounts": amounts, "button": button })


## What there is, what is needed, and what can be cooked.
func refresh() -> void:
	for row in _rows:
		var dish: Dictionary = row["dish"]
		for what: String in row["amounts"]:
			var have: int = _cooking.has(what)
			var need := int(dish["needs"][what])
			var label: Label = row["amounts"][what]
			label.text = "%d / %d %s" % [have, need, _building.item(what)["name"].to_lower()]
			label.add_theme_color_override("font_color", Style.TEXT if have >= need else Style.DANGER)
		var problem: String = _cooking.problem(dish, _cooking.here)
		row["button"].disabled = problem != ""
		row["button"].text = "Fire is full" if problem == "The fire is full" else "Cook  %d s" % int(dish["seconds"])
		row["button"].tooltip_text = problem
		row["button"].modulate.a = 1.0 if problem == "" else 0.45
	_show_fire()


func _show_fire() -> void:
	var pots: Array = _cooking.fires.get(_cooking.here, []) if is_instance_valid(_cooking.here) else []
	for i in _places.size():
		var place := _places[i]
		var busy := i < pots.size()
		var ready := i == pots.size() and _done_for > 0.0
		place["bar"].visible = busy
		place["icon"].modulate.a = 1.0 if busy or ready else 0.3
		place["icon"].texture = Style.resource_icon(pots[i]["dish"] if busy else (_done if ready else "warmth"))
		place["text"].text = "%d s" % ceili(pots[i]["left"]) if busy else ("Ready" if ready else "Free")
		if busy:
			place["bar"].value = 1.0 - float(pots[i]["left"]) / float(_cooking.definition(pots[i]["dish"])["seconds"])


func _process(delta: float) -> void:
	_done_for -= delta
	if not visible:
		return
	if not is_instance_valid(_cooking.here):
		closed.emit()
		return
	_show_fire()


func open() -> void:
	_done_for = 0.0
	_cooking.page_open = true
	refresh()
	_scroll.custom_minimum_size = Vector2(minf(760.0, size.x - 70.0), minf(558.0, size.y - 130.0))
	_scroll.scroll_vertical = 0
	visible = true
	_fade(1.0)


func close() -> void:
	_cooking.page_open = false
	_fade(0.0)
	_tween.tween_callback(hide)


func _fade(to: float) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", to, 0.12)
