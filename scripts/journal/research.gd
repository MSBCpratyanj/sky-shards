extends "res://scripts/journal/page.gd"
## The technology tree. Columns are steps that build on each other, rows are the categories.

const Ring = preload("res://scripts/hud_level.gd").Ring

const CARD := Vector2(196, 46)
const STEP := Vector2(222, 54)

var _chosen := ""
var _category := ""
var _search := ""
var _places := {} # id -> Vector2
var _tree: Control
var _side: VBoxContainer
var _cards := {}
var _list: ScrollContainer # what can be unlocked now
var _seen_xp := -1.0


func refresh() -> void:
	if _tree == null:
		_build()
	_paint()


func _build() -> void:
	var all := column(10)
	add_child(all)
	var filters := row(5)
	all.add_child(filters)
	var search := LineEdit.new()
	search.placeholder_text = "Search"
	search.custom_minimum_size.x = 150
	search.text_changed.connect(func(content: String) -> void:
		_search = content.to_lower().strip_edges()
		_paint())
	filters.add_child(search)
	for entry_: Dictionary in [{ "id": "", "name": "All" }] + progress.categories:
		var tab := button(entry_["name"], func() -> void:
			_category = entry_["id"]
			_paint())
		tab.add_theme_font_size_override("font_size", 12)
		for state: String in ["normal", "hover", "pressed", "hover_pressed"]:
			var look: StyleBox = Style.theme().get_stylebox(state, "Button").duplicate()
			look.content_margin_left = 8
			look.content_margin_right = 8
			tab.add_theme_stylebox_override(state, look)
		tab.toggle_mode = true
		tab.set_meta("category", entry_["id"])
		filters.add_child(tab)
	var line := row(14)
	line.size_flags_vertical = SIZE_EXPAND_FILL
	all.add_child(line)
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	line.add_child(scroll)
	_place()
	_tree = Tree_.new()
	_tree.page = self
	scroll.add_child(_tree)
	var most := Vector2.ZERO
	for id: String in _places:
		most = most.max(_places[id] + CARD)
		var card := Card.new()
		card.page = self
		card.tech = progress.tech(id)
		card.position = _places[id]
		card.pressed.connect(_choose.bind(id))
		_tree.add_child(card)
		_cards[id] = card
	_tree.custom_minimum_size = most + Vector2(8, 8)
	_side = column(8)
	_side.custom_minimum_size.x = 268
	line.add_child(_side)


## Column = the longest way from a beginning, row = the next free one in the category.
func _place() -> void:
	var y := 0
	for category: Dictionary in progress.categories:
		var used := {} # column -> rows
		for tech: Dictionary in progress.research:
			if tech["category"] != category["id"]:
				continue
			var x := _depth(tech)
			_places[tech["id"]] = Vector2(x * STEP.x, (y + int(used.get(x, 0))) * STEP.y)
			used[x] = int(used.get(x, 0)) + 1
		y += used.values().max() if not used.is_empty() else 0


func _depth(tech: Dictionary) -> int:
	var most := 0
	for need: String in tech["needs"]:
		most = maxi(most, _depth(progress.tech(need)) + 1)
	return most


func color_of(tech: Dictionary) -> Color:
	for category: Dictionary in progress.categories:
		if category["id"] == tech["category"]:
			return Color.html(category["color"])
	return Style.SECOND


func fits(tech: Dictionary) -> bool:
	if _category != "" and tech["category"] != _category:
		return false
	return _search == "" or _search in String(tech["name"]).to_lower() or _search in String(tech["about"]).to_lower()


func _paint() -> void:
	for tab: Node in _tree.get_parent().get_parent().get_parent().get_child(0).get_children():
		if tab is Button:
			tab.set_pressed_no_signal(tab.get_meta("category") == _category)
	_tree.queue_redraw()
	for id: String in _cards:
		_cards[id].queue_redraw()
	_paint_side()


## At the right: the level, what can be unlocked now, and what is chosen.
func _paint_side() -> void:
	_seen_xp = main.levels.xp
	var down: int = _list.scroll_vertical if is_instance_valid(_list) else 0
	for child in _side.get_children():
		_side.remove_child(child)
		child.queue_free()
	_side.add_child(_level())
	var reach: Array[Dictionary] = progress.within_reach()
	_side.add_child(text("Nothing to unlock right now" if reach.is_empty() else "You can unlock %s now" % ("this" if reach.size() == 1 else "one of these %d" % reach.size()), Style.BODY, Style.TEXT if not reach.is_empty() else Style.MUTED, 0.0, 700))
	if reach.is_empty():
		var next: Dictionary = progress.nearly_within_reach()
		if not next.is_empty():
			_side.add_child(text("%d more knowledge for %s" % [int(next["cost"]) - progress.knowledge, next["name"]], Style.SMALL, Style.SECOND, 260))
	else:
		_list = ScrollContainer.new()
		_list.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		_list.size_flags_vertical = SIZE_EXPAND_FILL
		_list.size_flags_stretch_ratio = 1000.0 # only what is left over goes below the chosen one
		_side.add_child(_list)
		var rows := column(3)
		rows.size_flags_horizontal = SIZE_EXPAND_FILL
		_list.add_child(rows)
		for tech: Dictionary in reach:
			var line := entry(tech["name"], tech["id"] == _chosen, _choose.bind(tech["id"], true), color_of(tech))
			rows.add_child(line)
			var cost := text(str(int(tech["cost"])), Style.BODY, Style.SECOND, 0.0, 700)
			cost.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			cost.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			line.add_child(cost)
			cost.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
			cost.offset_right = -14.0
		_list.set_deferred("scroll_vertical", down)
	_side.add_child(HSeparator.new())
	if _chosen == "":
		_side.add_child(text("Choose here or in the tree. Knowledge comes from new levels, quests, recordings, exploring and restored islands.", Style.SMALL, Style.MUTED, 260))
		return
	var tech: Dictionary = progress.tech(_chosen)
	_side.add_child(text(tech["name"], Style.LARGE, color_of(tech), 260, 700))
	_side.add_child(text(tech["about"], Style.BODY, Style.TEXT, 260))
	for list: Array in [["parts", "Building parts", func(i: String) -> String: return main.building.definition(i).get("name", i)], ["recipes", "Workbench", _recipe_name]]:
		if tech.has(list[0]):
			_side.add_child(text("%s: %s" % [list[1], ", ".join(PackedStringArray(tech[list[0]].map(list[2])))], Style.SMALL, Style.ACCENT, 260))
	if progress.techs.has(_chosen):
		_side.add_child(text("Already known", Style.SMALL, Style.MUTED, 260))
		return
	_side.add_child(text("Costs %d of your %d knowledge" % [int(tech["cost"]), progress.knowledge] if progress.knowledge >= int(tech["cost"]) else "Costs %d knowledge" % int(tech["cost"]), Style.BODY, Style.TEXT if progress.knowledge >= int(tech["cost"]) else Style.DANGER, 0.0, 600))
	if tech.has("price"):
		_side.add_child(price(tech["price"], main.building.inventory))
	var problem: String = progress.tech_problem(_chosen)
	if problem != "":
		_side.add_child(text(problem, Style.SMALL, Style.MUTED, 260))
	var unlock := button("Unlock", func() -> void: progress.buy(_chosen), problem != "", problem)
	if problem == "":
		for state: String in ["normal", "hover"]:
			var look: StyleBoxFlat = Style.theme().get_stylebox("pressed", "Button").duplicate()
			look.bg_color = Style.ACCENT if state == "normal" else Style.ACCENT.lightened(0.18)
			unlock.add_theme_stylebox_override(state, look)
		for state: String in ["font_color", "font_hover_color"]:
			unlock.add_theme_color_override(state, Color(0.1, 0.07, 0.05))
	_side.add_child(unlock)


func _level() -> Control:
	var levels: Node = main.levels
	var line := row(10)
	var ring := Ring.new(46.0)
	ring.fill(levels.share())
	line.add_child(ring)
	var texts := column(0)
	texts.size_flags_horizontal = SIZE_EXPAND_FILL
	line.add_child(texts)
	var top := row(8)
	texts.add_child(top)
	var title := text("Level %d" % levels.level, Style.LARGE, Style.TEXT, 0.0, 700)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(title)
	top.add_child(text("%d knowledge" % progress.knowledge, Style.LARGE, Style.SECOND, 0.0, 700))
	if levels.level >= levels.most():
		texts.add_child(text("The highest level", Style.SMALL, Style.MUTED))
	else:
		texts.add_child(text("%d of %d XP, then +%d knowledge" % [floori(levels.xp - levels.total(levels.level)), roundi(levels.needed(levels.level)), levels.knowledge_for(levels.level + 1)], Style.SMALL, Style.MUTED))
	line.tooltip_text = "Experience (XP) comes from gathering, crafting, building, exploring, friends, fights and quests.\nWhat is new gives the most, repeats give less and less."
	return line


func _choose(id: String, show := false) -> void:
	_chosen = id
	if show and _cards.has(id):
		(_tree.get_parent() as ScrollContainer).ensure_control_visible(_cards[id])
	_paint()


## Experience can come in while the page is open.
func tick() -> void:
	if _side and main.levels.xp != _seen_xp:
		_paint_side()


func _recipe_name(id: String) -> String:
	for recipe: Dictionary in main.building.recipes:
		if recipe["id"] == id:
			return recipe["name"]
	return id


class Tree_ extends Control:
	var page: Control

	func _draw() -> void:
		for tech: Dictionary in page.progress.research:
			for need: String in tech["needs"]:
				var from: Vector2 = page._places[need] + Vector2(CARD.x, CARD.y * 0.5)
				var to: Vector2 = page._places[tech["id"]] + Vector2(0, CARD.y * 0.5)
				var known: bool = page.progress.techs.has(need)
				var color := Color(Style.SECOND, 0.7) if known else Color(1, 1, 1, 0.14)
				if not page.fits(tech):
					color.a *= 0.35
				var bend := from.x + 8.0
				draw_polyline(PackedVector2Array([from, Vector2(bend, from.y), Vector2(bend, to.y), to]), color, 2.0, true)


class Card extends Button:
	var page: Control
	var tech: Dictionary

	func _init() -> void:
		size = CARD
		custom_minimum_size = CARD
		focus_mode = FOCUS_NONE
		for state in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
			add_theme_stylebox_override(state, StyleBoxEmpty.new())
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)

	func _draw() -> void:
		var known: bool = page.progress.techs.has(tech["id"])
		var ready_: bool = not known and page.progress.tech_problem(tech["id"]) == ""
		var color: Color = page.color_of(tech)
		var fill := Color(color, 0.30) if known else Color(0.13, 0.15, 0.24, 1.0)
		var edge := color if known or ready_ else Color(1, 1, 1, 0.16)
		if ready_:
			fill = fill.lerp(color, 0.14)
		if page._chosen == tech["id"]:
			edge = Style.TEXT
		elif is_hovered():
			fill = fill.lightened(0.12)
		var look := Style.panel(fill, 9, edge)
		look.shadow_size = 0
		if ready_: # what can be unlocked now shines
			look.set_border_width_all(2)
			look.shadow_color = Color(color, 0.30)
			look.shadow_size = 5
		draw_style_box(look, Rect2(Vector2.ZERO, size))
		if known:
			draw_polyline(PackedVector2Array([Vector2(size.x - 23, 23), Vector2(size.x - 18, 28), Vector2(size.x - 9, 17)]), color, 2.5, true)
		draw_string(Style.font(600), Vector2(11, 20), tech["name"], HORIZONTAL_ALIGNMENT_LEFT, size.x - 18, 14, Style.TEXT if known or ready_ else Style.MUTED)
		var note := "Known" if known else "%d knowledge" % int(tech["cost"])
		if not known and tech.has("quest") and not page.progress.done.has(tech["quest"]):
			note += " · story"
		if ready_:
			note += " · can be unlocked"
		draw_string(Style.font(500), Vector2(11, 37), note, HORIZONTAL_ALIGNMENT_LEFT, size.x - 18, 12, color if known or ready_ else Color(Style.MUTED, 0.7))
		modulate.a = 1.0 if page.fits(tech) else 0.18
