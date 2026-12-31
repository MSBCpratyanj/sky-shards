extends "res://scripts/ui/hud_frame.gd"
## Crafting: the recipes of data/recipes.json as cards on the left and the chosen one on the right, and a page where saddles
## are made, improved and mended. Things are only made at a workbench. Away from one the page shows the same and says so.

const Parts = preload("res://scripts/ui/hud_creature.gd")
const Species = preload("res://scripts/creatures/species.gd")
const Stock = preload("res://scripts/ui/hud_stock.gd")
const COLUMNS := 3
const CARD := Vector2(226, 68)
const WIDE := 400.0 ## of the right side

var _building: Node
var _creatures: Node
var _rows: Array[Dictionary] = [] ## of the recipes: { recipe, card, icon, state }
var _chosen := "" ## id of a recipe
var _species := "mossback"
var _page := 0 ## 0 things, 1 saddles
var _chips: Array[Button] = []
var _things: ScrollContainer
var _saddles: GridContainer
var _side: VBoxContainer
var _amounts := {} ## of the chosen recipe: resource -> Stock
var _make: Button


func setup(building: Node, creatures: Node = null) -> void:
	_building = building
	_creatures = creatures


func _ready() -> void:
	build_page("craft")
	var middle := row(23)
	body.add_child(middle)
	var left := column(14)
	left.size_flags_horizontal = SIZE_EXPAND_FILL
	middle.add_child(left)
	var chips := row(8)
	left.add_child(chips)
	for i in 2 if _creatures else 1:
		var chip := Style.chip(["Things", "Saddles"][i], show_page.bind(i))
		chips.add_child(chip)
		_chips.append(chip)
	if _creatures:
		_creatures.changed.connect(func() -> void:
			if visible:
				refresh())
	var list := scrolled(left)
	_things = list.get_parent()
	var grid := _grid(COLUMNS)
	list.add_child(grid)
	for recipe: Dictionary in _building.recipes:
		_add_card(grid, recipe)
	_saddles = _grid(6)
	left.add_child(_saddles)
	middle.add_child(Style.divider(true))
	_side = column(10)
	_side.custom_minimum_size.x = WIDE
	middle.add_child(_side)
	_chosen = _building.recipes[0]["id"] if not _building.recipes.is_empty() else ""
	show_page(0)


func _grid(columns: int) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	return grid


func show_page(index: int) -> void:
	_page = index
	_things.visible = index == 0
	_saddles.visible = index == 1
	for i in _chips.size():
		_chips[i].set_pressed_no_signal(i == index)
	refresh()


## Shows one of the recipes at the right.
func choose(id: String) -> void:
	_chosen = id
	show_page(0)


## Whether a workbench is in use: nothing can be made without one.
func at_bench() -> bool:
	return is_instance_valid(_building.bench)


func refresh() -> void:
	note.text = "No workbench in use"
	if at_bench():
		note.text = _building.definition(_building.bench.get_meta("part"))["name"]
		if _building.cheap_bench.is_valid() and _building.cheap_bench.call():
			note.text += ": everything costs a quarter less"
	clear(_side)
	_amounts.clear()
	if _page == 1:
		_fill_saddles()
	else:
		_fill_things()


# --- Things -----------------------------------------------------------------

func _add_card(parent: Node, recipe: Dictionary) -> void:
	var card := Style.button("", choose.bind(recipe["id"]))
	card.toggle_mode = true
	card.custom_minimum_size = CARD
	Style.mark_chosen(card)
	card.tooltip_text = recipe["name"]
	card.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.double_click and event.button_index == MOUSE_BUTTON_LEFT:
			_craft.call_deferred(recipe))
	parent.add_child(card)
	var line := row(10)
	line.mouse_filter = MOUSE_FILTER_IGNORE
	card.add_child(line)
	line.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 9)
	var icon := Style.picture(Style.resource_icon(recipe["id"]), 50.0)
	line.add_child(icon)
	var texts := column(2)
	texts.mouse_filter = MOUSE_FILTER_IGNORE
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.size_flags_horizontal = SIZE_EXPAND_FILL
	line.add_child(texts)
	var title := Style.label(recipe["name"], 16, Style.TEXT, 700)
	var state := Style.label("", Style.SMALL, Style.MUTED, 600)
	for label: Label in [title, state]:
		label.clip_text = true
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		texts.add_child(label)
	_rows.append({ "recipe": recipe, "card": card, "icon": icon, "state": state })


func _craft(recipe: Dictionary) -> void:
	if at_bench():
		_building.craft(recipe)


## What is there, what is needed, and what can be made.
func _fill_things() -> void:
	for entry in _rows:
		var recipe: Dictionary = entry["recipe"]
		var problem: String = _building.craft_problem(recipe)
		var made := problem == "You have one"
		entry["card"].set_pressed_no_signal(recipe["id"] == _chosen)
		entry["icon"].modulate = Color.WHITE if problem == "" or made else Color(0.72, 0.75, 0.85, 0.6)
		entry["state"].text = "Can be made" if problem == "" else ("Made" if made else problem)
		entry["state"].add_theme_color_override("font_color", Style.SECOND if problem == "" else Style.MUTED)
		if recipe["id"] == _chosen:
			_show_recipe(recipe, problem)


func _show_recipe(recipe: Dictionary, problem: String) -> void:
	_side.add_child(Style.card(Style.picture(Style.resource_icon(recipe["id"]), 150.0), Vector2(16, 12), Style.CELL.darkened(0.12)))
	_side.add_child(_big(recipe["name"]))
	_side.add_child(Style.divider())
	_side.add_child(Style.words(recipe.get("about", ""), 16, Style.TEXT.darkened(0.12), WIDE))
	_side.add_child(Parts.heading("Needs"))
	var price := _grid(2)
	_side.add_child(price)
	for resource: String in recipe["price"]:
		var amount := Stock.new(0.0, 16)
		var have: int = _building.stock(resource)
		amount.tell(have, have - _building.count(resource), _building.craft_price(recipe, resource), _building.item(resource)["name"].to_lower())
		_amounts[resource] = amount
		var pair := row(8)
		pair.add_child(Style.picture(Style.resource_icon(resource), 26.0))
		pair.add_child(amount)
		var box := Style.card(pair, Vector2(10, 5))
		box.size_flags_horizontal = SIZE_EXPAND_FILL
		price.add_child(box)
	_rest()
	_say_bench()
	_make = Style.golden("Made" if problem == "You have one" else "Craft", _craft.bind(recipe), 50.0)
	_make.disabled = problem != "" or not at_bench()
	_make.tooltip_text = problem
	if problem != "" and problem != "You have one":
		_make.text = problem
	_side.add_child(_make)


func _big(text: String) -> Label:
	var title := Style.words(text, 28, Style.TEXT, WIDE)
	title.add_theme_font_override("font", Style.font(700))
	return title


func _rest() -> void:
	var rest := Control.new()
	rest.size_flags_vertical = SIZE_EXPAND_FILL
	_side.add_child(rest)


func _say_bench() -> void:
	if at_bench():
		return
	var line := row(10)
	line.add_child(Style.picture(Style.blocked_icon(), 22.0))
	line.add_child(Style.words("Things are made at a workbench. Go to one and press %s, or build one (%s)." % [Keys.glyph("use"), Keys.glyph("build_menu")], Style.BODY, Style.TEXT))
	var box := Style.card(line, Vector2(12, 8), Style.CELL.lerp(Style.DANGER, 0.10))
	box.name = "NoBench"
	_side.add_child(box)


# --- Saddles ----------------------------------------------------------------

## All saddles on the left, and on the right the chosen one with the ones that exist of it.
func _fill_saddles() -> void:
	clear(_saddles)
	for id in Species.order():
		var card := Style.button("", func() -> void:
			_species = id
			refresh())
		card.toggle_mode = true
		card.set_pressed_no_signal(id == _species)
		card.custom_minimum_size = Vector2(112, 124)
		card.tooltip_text = Species.get_info(id)["saddle"]["name"]
		Style.mark_chosen(card)
		_saddles.add_child(card)
		var inside := column(0)
		inside.mouse_filter = MOUSE_FILTER_IGNORE
		card.add_child(inside)
		inside.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 4)
		var picture := Style.picture(Parts.portrait(id + "_saddle"), 92.0)
		picture.size_flags_horizontal = SIZE_SHRINK_CENTER
		inside.add_child(picture)
		var ready: bool = int(_creatures.rider["level"]) >= Species.saddle_level(id, 0)
		if not ready:
			picture.modulate = Color(1, 1, 1, 0.35)
		var label := Style.label(Species.get_info(id)["name"] if ready else "Rider level %d" % Species.saddle_level(id, 0), Style.SMALL, Style.TEXT if ready else Style.MUTED, 600)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		inside.add_child(label)

	var info := Species.get_info(_species)
	_side.add_child(Style.card(Style.picture(Parts.portrait(_species + "_saddle"), 128.0), Vector2(16, 6), Style.CELL.darkened(0.12)))
	_side.add_child(_big(info["saddle"]["name"]))
	_side.add_child(Style.label("Fits a grown up %s. You are rider level %d." % [info["name"], _creatures.rider["level"]], Style.BODY, Style.MUTED))
	_price(_side, Species.saddle_price(_species, 0))
	_say_bench()
	var problem: String = _creatures.saddle_problem(_species)
	var make := Style.golden("Make it" if problem == "" else problem, func() -> void:
		if at_bench():
			_creatures.craft_saddle(_species))
	make.disabled = problem != "" or not at_bench()
	_side.add_child(make)
	_side.add_child(Style.divider())
	_side.add_child(Parts.heading("Yours"))
	var mine := []
	for saddle: Dictionary in _creatures.gear:
		if saddle["species"] == _species:
			mine.append([saddle, "in the store"])
	for friend: Node3D in _creatures.friends():
		if friend.r.species == _species and not friend.r.saddle.is_empty():
			mine.append([friend.r.saddle, "worn by %s" % friend.title()])
	var list := scrolled(_side)
	if mine.is_empty():
		list.add_child(Style.label("None yet", Style.BODY, Style.MUTED))
	for entry: Array in mine:
		var saddle: Dictionary = entry[0]
		var one := column(5)
		list.add_child(Style.card(one, Vector2(12, 8)))
		one.add_child(Style.words("%s, %s, %d%%" % [Species.TIERS[saddle["tier"]], entry[1], roundi(saddle["wear"])], Style.BODY, Style.TEXT))
		if int(saddle["tier"]) < 2:
			one.add_child(Style.words("%s: %s" % [Species.TIERS[int(saddle["tier"]) + 1], Species.tier_text(int(saddle["tier"]) + 1)], Style.SMALL, Style.MUTED))
			_price(one, Species.saddle_price(_species, int(saddle["tier"]) + 1))
		var line := row(6)
		one.add_child(line)
		line.add_child(_deed("Make it %s" % ["reinforced", "advanced", "better"][saddle["tier"]], _creatures.upgrade_problem(saddle) if at_bench() else "Only at a workbench", func() -> void: _creatures.upgrade(saddle)))
		line.add_child(_deed("Mend", "" if float(saddle["wear"]) < 99.0 and _creatures.missing({ "repair_kit": 1 }) == "" else "Needs wear and a repair kit", func() -> void: _creatures.repair(saddle)))


func _deed(text: String, problem: String, pressed: Callable) -> Button:
	var button := Style.button(text if problem == "" or not problem.begins_with("Needs rider") else problem, pressed)
	button.size_flags_horizontal = SIZE_SHRINK_BEGIN
	button.disabled = problem != ""
	button.tooltip_text = problem
	return button


func _price(parent: Control, price: Dictionary) -> void:
	var line := HFlowContainer.new()
	line.add_theme_constant_override("h_separation", 12)
	parent.add_child(line)
	for resource: String in price:
		var pair := row(5) # stays together when the line is full
		line.add_child(pair)
		pair.add_child(Style.picture(Style.resource_icon(resource), 20.0))
		var amount := Stock.new(0.0, Style.SMALL)
		amount.tell(_building.stock(resource), _building.stock(resource) - _building.count(resource), int(price[resource]), Species.title(resource).to_lower())
		pair.add_child(amount)


# --- Opening ----------------------------------------------------------------

func open() -> void:
	_building.work_at(_building.bench if at_bench() else null)
	refresh()
	appear()


func close() -> void:
	_building.bench = null
	_building.work_at(null)
	vanish()
