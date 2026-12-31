extends "res://scripts/ui/hud_frame.gd"
## The build menu: every part with its picture and price, and at the right more about the one under the mouse. A click takes
## it into the hands.

signal chosen(id: String, style: String)

const Stock = preload("res://scripts/ui/hud_stock.gd")
const CARD := Vector2(88, 96)
const WIDE := 236.0 ## of the right side
const GROUPS_PER_ROW := [["Base", "Walls", "Roof"], ["Movement", "Home"], ["Energy", "Sky"], ["Machines", "Decoration"]]
const STYLE_NAMES := { "wood": "Wood", "stone": "Stone", "crystal": "Crystal" }

const STYLE_ABOUT := { "crystal": "Glows at night, and night creatures keep away from it. Near 12 crystal parts health and stamina come back twice as fast." }

var icons := {} ## "id/style" -> Texture2D, filled while the game starts
var _building: Node
var _resource_icon: Callable
var _style := "wood"
var _cards: Array[Card] = []
var _tabs := {}
var _side: VBoxContainer
var _shown: Card ## the one that the right side is about


func setup(building: Node, resource_icon: Callable) -> void:
	_building = building
	_resource_icon = resource_icon


func _ready() -> void:
	any_button = true
	build_window("Build", Vector2(1168, 544))
	var middle := row(20)
	body.add_child(middle)
	var left := column(12)
	left.size_flags_horizontal = SIZE_EXPAND_FILL
	middle.add_child(left)
	var chips := row(8)
	left.add_child(chips)
	for style: String in STYLE_NAMES:
		var chip := Style.chip(STYLE_NAMES[style], set_style.bind(style))
		chip.custom_minimum_size.x = 92
		chips.add_child(chip)
		_tabs[style] = chip
	var list := scrolled(left, 8)
	for groups: Array in GROUPS_PER_ROW:
		var line := row(18)
		list.add_child(line)
		for group: String in groups:
			_add_group(line, group)
	for def: Dictionary in _building.parts: # a group of the player's own
		if not _cards.any(func(card: Card) -> bool: return card.def == def):
			_add_group(list, def["group"])
	middle.add_child(Style.divider(true))
	_side = column(9)
	_side.custom_minimum_size.x = WIDE
	middle.add_child(_side)
	set_style(_building.style)
	show_part(_cards[0])


## What the right side tells about a part.
func show_part(card: Card) -> void:
	_shown = card
	clear(_side)
	var def := card.def
	_side.add_child(Style.card(Style.picture(icons.get(def["id"] + "/" + card.style), 146.0), Vector2(10, 8), Style.CELL.darkened(0.12)))
	var title := Style.words(def["name"], 24, Style.TEXT, WIDE)
	title.add_theme_font_override("font", Style.font(700))
	_side.add_child(title)
	_side.add_child(Style.divider())
	_side.add_child(Style.words(def.get("about", ""), Style.BODY, Style.TEXT.darkened(0.12), WIDE))
	if STYLE_ABOUT.has(card.style):
		_side.add_child(Style.words(STYLE_ABOUT[card.style], Style.SMALL, Style.SECOND, WIDE))
	if card.locked != "":
		_side.add_child(Style.words("Research %s in the journal first." % card.locked, Style.BODY, Style.ACCENT, WIDE))
	var price: Dictionary = def["styles"][card.style]
	for resource: String in price:
		var line := row(8)
		line.add_child(Style.picture(Style.resource_icon(resource), 24.0))
		var amount := Stock.new(0.0, Style.BODY)
		var have: int = _building.stock(resource)
		amount.tell(have, have - _building.count(resource), int(price[resource]), _building.item(resource)["name"].to_lower())
		line.add_child(amount)
		_side.add_child(line)
	if card.stored:
		_side.add_child(Style.words("Paid with what lies in crates close by.", Style.SMALL, Style.SECOND, WIDE))
	var rest := Control.new()
	rest.size_flags_vertical = SIZE_EXPAND_FILL
	_side.add_child(rest)
	_side.add_child(Style.words("Pick a part, then place it with the right mouse button.", Style.SMALL, Style.MUTED, WIDE))


func _add_group(parent: Node, group: String) -> void:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	parent.add_child(box)
	box.add_child(Style.label(group, Style.SMALL, Style.MUTED, 600))
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 8)
	box.add_child(line)
	for def: Dictionary in _building.parts:
		if def["group"] != group:
			continue
		var card := Card.new()
		card.def = def
		card.menu = self
		card.pressed.connect(func() -> void:
			if card.locked == "":
				chosen.emit(def["id"], card.style))
		card.mouse_entered.connect(show_part.bind(card))
		line.add_child(card)
		_cards.append(card)


func set_style(style: String) -> void:
	_style = style
	_building.style = style
	for key: String in _tabs:
		_tabs[key].set_pressed_no_signal(key == style)
	refresh()


func open() -> void:
	set_style(_building.style)
	show_part(_shown)
	appear()


func close() -> void:
	vanish()


## Prices and what can be paid for.
func refresh() -> void:
	for card in _cards:
		var styles: Dictionary = card.def["styles"]
		card.style = _style if styles.has(_style) else styles.keys()[0]
		card.locked = _building.locked(card.def)
		card.usable = card.locked == "" and _building.affordable(card.def["id"], card.style) > 0
		card.stored = card.usable and not _building.has_all(card.def["styles"][card.style])
		card.queue_redraw()
	if _shown and visible:
		show_part(_shown)


class Card extends Button:
	var def: Dictionary
	var style := "wood"
	var usable := true
	var stored := false ## only crates close by have enough
	var locked := "" ## the technology that it waits for
	var menu: Control
	var _box := Style.flat(Style.CELL, 10)
	var _hot := Style.flat(Style.HOT, 10, Style.ACCENT)

	func _init() -> void:
		_hot.set_border_width_all(2)
		custom_minimum_size = CARD
		focus_mode = FOCUS_NONE
		for state in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
			add_theme_stylebox_override(state, StyleBoxEmpty.new())
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)

	func _draw() -> void:
		var hot := is_hovered()
		draw_style_box(_hot if hot else _box, Rect2(Vector2.ZERO, size))
		var icon: Texture2D = menu.icons.get(def["id"] + "/" + style)
		if icon:
			var side := 62.0 if hot else 58.0
			draw_texture_rect(icon, Rect2(Vector2((size.x - side) * 0.5, 31.0 - side * 0.5), Vector2.ONE * side), false,
					Color.WHITE if usable else Color(0.62, 0.62, 0.7, 0.6))
		var bold := Style.font(600)
		draw_string(bold, Vector2(2, 71), String(def["name"]).trim_prefix("Trophy: ").trim_prefix("The "), HORIZONTAL_ALIGNMENT_CENTER, size.x - 4, 12, Style.TEXT if usable else Style.MUTED)
		if locked != "":
			draw_string(bold, Vector2(2, 89), locked, HORIZONTAL_ALIGNMENT_CENTER, size.x - 4, 11, Color(Style.ACCENT, 0.8))
			return
		if stored:
			draw_texture_rect(menu._resource_icon.call("crate"), Rect2(size.x - 25, 6, 19, 19), false)
		var price: Dictionary = def["styles"][style]
		var x := (size.x - price.size() * 29.0) * 0.5
		for resource: String in price:
			var enough: bool = menu._building.stock(resource) >= int(price[resource])
			draw_texture_rect(menu._resource_icon.call(resource), Rect2(x, 76, 16, 16), false)
			draw_string(bold, Vector2(x + 17, 89), str(int(price[resource])), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Style.TEXT if enough else Style.DANGER)
			x += 29.0
