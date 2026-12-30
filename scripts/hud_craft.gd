extends Control
## The crafting menu of a workbench: one row for each entry of data/recipes.json, and a page where
## saddles are made, improved and mended.

signal closed

const Style = preload("res://scripts/hud_style.gd")
const Parts = preload("res://scripts/hud_creature.gd")
const Species = preload("res://scripts/creatures/species.gd")

var _building: Node
var _rows: Array[Dictionary] = []
var _tween: Tween
var _creatures: Node
var _things: Control
var _saddles: HBoxContainer
var _tabs: Array[Button] = []
var _species := "mossback"


func setup(building: Node, creatures: Node = null) -> void:
	_building = building
	_creatures = creatures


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
	top.add_theme_constant_override("separation", 8)
	column.add_child(top)
	var title := Style.label("Workbench", Style.TITLE, Style.TEXT, 700)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(title)
	if _creatures:
		for i in 2:
			var tab := Button.new()
			tab.text = ["Things", "Saddles"][i]
			tab.toggle_mode = true
			tab.focus_mode = FOCUS_NONE
			tab.pressed.connect(show_page.bind(i))
			top.add_child(tab)
			_tabs.append(tab)
		_creatures.changed.connect(func() -> void:
			if visible:
				refresh())
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(690, 500)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)
	_things = scroll
	for recipe: Dictionary in _building.recipes:
		_add_row(list, recipe)
	_saddles = HBoxContainer.new()
	_saddles.custom_minimum_size = Vector2(980, 500)
	_saddles.add_theme_constant_override("separation", 18)
	column.add_child(_saddles)
	show_page(0)


func show_page(index: int) -> void:
	_things.visible = index == 0
	_saddles.visible = index == 1
	for i in _tabs.size():
		_tabs[i].set_pressed_no_signal(i == index)
	refresh()


## All saddles on the left, and on the right the chosen one with the ones that exist of it.
func _fill_saddles() -> void:
	for child in _saddles.get_children():
		_saddles.remove_child(child)
		child.queue_free()
	var grid := GridContainer.new()
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	_saddles.add_child(grid)
	for id in Species.order():
		var button := Button.new()
		button.toggle_mode = true
		button.focus_mode = FOCUS_NONE
		button.set_pressed_no_signal(id == _species)
		button.custom_minimum_size = Vector2(92, 118)
		button.tooltip_text = Species.get_info(id)["saddle"]["name"]
		var chosen := Style.panel(Color(Style.ACCENT, 0.2), 9, Style.ACCENT, Vector2(4, 4))
		chosen.shadow_size = 0
		button.add_theme_stylebox_override("pressed", chosen)
		button.add_theme_stylebox_override("hover_pressed", chosen)
		button.pressed.connect(func() -> void:
			_species = id
			_fill_saddles())
		grid.add_child(button)
		var inside := VBoxContainer.new()
		inside.mouse_filter = MOUSE_FILTER_IGNORE
		button.add_child(inside)
		inside.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 4)
		var picture := Style.picture(Parts.portrait(id + "_saddle"), 78.0)
		picture.size_flags_horizontal = SIZE_SHRINK_CENTER
		inside.add_child(picture)
		var ready: bool = int(_creatures.rider["level"]) >= Species.saddle_level(id, 0)
		if not ready:
			picture.modulate = Color(1, 1, 1, 0.35)
		var label := Style.label(Species.get_info(id)["name"] if ready else "Rider level %d" % Species.saddle_level(id, 0), 12, Style.TEXT if ready else Style.MUTED, 600)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		inside.add_child(label)

	var page := VBoxContainer.new()
	page.custom_minimum_size.x = 360
	page.add_theme_constant_override("separation", 8)
	_saddles.add_child(page)
	var info := Species.get_info(_species)
	page.add_child(Style.label("Rider level %d" % _creatures.rider["level"], Style.SMALL, Style.ACCENT, 700))
	var name := Style.label(info["saddle"]["name"], Style.TITLE, Style.TEXT, 700)
	name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(name)
	page.add_child(Style.label("Fits a grown up %s" % info["name"], Style.BODY, Style.MUTED))
	_price(page, Species.saddle_price(_species, 0))
	var problem: String = _creatures.saddle_problem(_species)
	page.add_child(_deed("Make it", problem, func() -> void: _creatures.craft_saddle(_species)))
	page.add_child(Style.label("Yours", Style.SMALL, Style.ACCENT, 700))
	var mine := []
	for saddle: Dictionary in _creatures.gear:
		if saddle["species"] == _species:
			mine.append([saddle, "in the store"])
	for friend: Node3D in _creatures.friends():
		if friend.r.species == _species and not friend.r.saddle.is_empty():
			mine.append([friend.r.saddle, "worn by %s" % friend.title()])
	if mine.is_empty():
		page.add_child(Style.label("None yet", Style.BODY, Style.MUTED))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)
	for entry: Array in mine:
		var saddle: Dictionary = entry[0]
		list.add_child(Style.label("%s, %s, %d%%" % [Species.TIERS[saddle["tier"]], entry[1], roundi(saddle["wear"])], Style.BODY, Style.TEXT, 600))
		if int(saddle["tier"]) < 2:
			list.add_child(Style.label("%s: %s" % [Species.TIERS[int(saddle["tier"]) + 1], Species.tier_text(int(saddle["tier"]) + 1)], Style.SMALL, Style.MUTED))
			_price(list, Species.saddle_price(_species, int(saddle["tier"]) + 1))
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 6)
		list.add_child(line)
		line.add_child(_deed("Make it %s" % ["reinforced", "advanced", "better"][saddle["tier"]], _creatures.upgrade_problem(saddle), func() -> void: _creatures.upgrade(saddle)))
		line.add_child(_deed("Mend", "" if float(saddle["wear"]) < 99.0 and _creatures.missing({ "repair_kit": 1 }) == "" else "Needs wear and a repair kit", func() -> void: _creatures.repair(saddle)))


func _deed(text: String, problem: String, pressed: Callable) -> Button:
	var button := Button.new()
	button.text = text if problem == "" or not problem.begins_with("Needs rider") else problem
	button.focus_mode = FOCUS_NONE
	button.size_flags_horizontal = SIZE_SHRINK_BEGIN
	button.disabled = problem != ""
	button.modulate.a = 1.0 if problem == "" else 0.45
	button.tooltip_text = problem
	button.pressed.connect(pressed)
	return button


func _price(parent: Control, price: Dictionary) -> void:
	var line := HFlowContainer.new()
	line.add_theme_constant_override("h_separation", 6)
	parent.add_child(line)
	for resource: String in price:
		var have := int(_building.inventory.get(resource, 0))
		line.add_child(Style.picture(Style.resource_icon(resource), 20.0))
		line.add_child(Style.label("%d / %d %s " % [have, int(price[resource]), Species.title(resource).to_lower()], Style.SMALL, Style.TEXT if have >= int(price[resource]) else Style.DANGER, 600))


func _add_row(parent: Node, recipe: Dictionary) -> void:
	var box := PanelContainer.new()
	var back := Style.panel(Color(1, 1, 1, 0.05), 12, Style.EDGE, Vector2(14, 8))
	back.shadow_size = 0
	box.add_theme_stylebox_override("panel", back)
	parent.add_child(box)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 16)
	box.add_child(line)
	line.add_child(Style.picture(Style.resource_icon(recipe["id"]), 52.0))
	var texts := VBoxContainer.new()
	texts.custom_minimum_size.x = 400
	texts.add_theme_constant_override("separation", 4)
	line.add_child(texts)
	texts.add_child(Style.label(recipe["name"], Style.LARGE, Style.TEXT, 700))
	var about := Style.label(recipe.get("about", ""), Style.BODY, Style.MUTED)
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	texts.add_child(about)
	var price := HFlowContainer.new()
	price.add_theme_constant_override("separation", 6)
	texts.add_child(price)
	var amounts := {}
	for resource: String in recipe["price"]:
		var pair := HBoxContainer.new() # stays together when the line is full
		pair.add_theme_constant_override("separation", 6)
		price.add_child(pair)
		pair.add_child(Style.picture(Style.resource_icon(resource), 22.0))
		var amount := Style.label("", Style.BODY, Style.TEXT, 600)
		amount.custom_minimum_size.x = 100
		pair.add_child(amount)
		amounts[resource] = amount
	var button := Button.new()
	button.custom_minimum_size = Vector2(120, 44)
	button.size_flags_vertical = SIZE_SHRINK_CENTER
	button.focus_mode = FOCUS_NONE
	button.pressed.connect(func() -> void: _building.craft(recipe))
	line.add_child(button)
	_rows.append({ "recipe": recipe, "amounts": amounts, "button": button })


## What is there, what is needed, and what can be made.
func refresh() -> void:
	if _saddles and _saddles.visible:
		_fill_saddles()
		return
	for row in _rows:
		var recipe: Dictionary = row["recipe"]
		for resource: String in row["amounts"]:
			var have := int(_building.inventory.get(resource, 0))
			var need: int = _building.craft_price(recipe, resource)
			var label: Label = row["amounts"][resource]
			label.text = "%d / %d %s" % [have, need, _building.item(resource)["name"].to_lower()]
			label.add_theme_color_override("font_color", Style.TEXT if have >= need else Style.DANGER)
		var problem: String = _building.craft_problem(recipe)
		row["button"].disabled = problem != ""
		row["button"].text = "Made" if problem == "You have one" else "Craft"
		row["button"].modulate.a = 1.0 if problem == "" else 0.45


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
