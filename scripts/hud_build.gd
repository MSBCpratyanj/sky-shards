extends Control
## The build menu: every part with its picture and price. Click one to take it into the hands.

signal chosen(id: String, style: String)
signal closed

const Style = preload("res://scripts/hud_style.gd")
const CARD := Vector2(104, 98)
const GROUPS_PER_ROW := [["Base", "Walls", "Roof"], ["Movement", "Sky", "Home"], ["Decoration", "Energy"], ["Machines"]]
const STYLE_NAMES := { "wood": "Wood", "stone": "Stone" }

var icons := {} ## "id/style" -> Texture2D, filled while the game starts
var _building: Node
var _resource_icon: Callable
var _style := "wood"
var _cards: Array[Card] = []
var _tabs := {}
var _name: Label
var _about: Label
var _tween: Tween


func setup(building: Node, resource_icon: Callable) -> void:
	_building = building
	_resource_icon = resource_icon


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	visible = false
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.03, 0.07, 0.42)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	shade.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index != MOUSE_BUTTON_WHEEL_UP and event.button_index != MOUSE_BUTTON_WHEEL_DOWN:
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
	var title := Style.label("Build", Style.TITLE, Style.TEXT, 700)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(title)
	for style: String in STYLE_NAMES:
		var tab := Button.new()
		tab.text = STYLE_NAMES[style]
		tab.toggle_mode = true
		tab.focus_mode = FOCUS_NONE
		tab.custom_minimum_size = Vector2(84, 34)
		tab.pressed.connect(set_style.bind(style))
		top.add_child(tab)
		_tabs[style] = tab

	for row: Array in GROUPS_PER_ROW:
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 24)
		column.add_child(line)
		for group: String in row:
			_add_group(line, group)
	for def: Dictionary in _building.parts: # a group of the player's own
		if not _cards.any(func(card: Card) -> bool: return card.def == def):
			_add_group(column, def["group"])

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 12)
	column.add_child(foot)
	_name = Style.label("", Style.BODY, Style.ACCENT, 700)
	foot.add_child(_name)
	_about = Style.label("Pick a part, then place it with the right mouse button.", Style.BODY, Style.MUTED)
	foot.add_child(_about)
	set_style(_building.style)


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
		card.mouse_entered.connect(func() -> void:
			_name.text = def["name"]
			_about.text = def.get("about", "") if card.locked == "" else "Research %s in the journal first." % card.locked
			if card.stored:
				_about.text += " Paid with what lies in crates close by.")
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
	visible = true
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 1.0, 0.12).from(0.0)


func close() -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 0.0, 0.10)
	_tween.tween_callback(hide)


## Prices and what can be paid for.
func refresh() -> void:
	for card in _cards:
		var styles: Dictionary = card.def["styles"]
		card.style = _style if styles.has(_style) else styles.keys()[0]
		card.locked = _building.locked(card.def)
		card.usable = card.locked == "" and _building.affordable(card.def["id"], card.style) > 0
		card.stored = card.usable and not _building.has_all(card.def["styles"][card.style])
		card.queue_redraw()


class Card extends Button:
	var def: Dictionary
	var style := "wood"
	var usable := true
	var stored := false ## only crates close by have enough
	var locked := "" ## the technology that it waits for
	var menu: Control
	var _box := Style.panel(Color(1, 1, 1, 0.05), 12)
	var _hot := Style.panel(Color(1, 1, 1, 0.13), 12, Style.ACCENT)

	func _init() -> void:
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
		draw_string(bold, Vector2(2, 71), def["name"], HORIZONTAL_ALIGNMENT_CENTER, size.x - 4, 13, Style.TEXT if usable else Style.MUTED)
		if locked != "":
			draw_string(bold, Vector2(2, 89), locked, HORIZONTAL_ALIGNMENT_CENTER, size.x - 4, 11, Color(Style.ACCENT, 0.8))
			return
		if stored:
			draw_texture_rect(menu._resource_icon.call("crate"), Rect2(size.x - 25, 6, 19, 19), false)
		var price: Dictionary = def["styles"][style]
		var x := (size.x - price.size() * 34.0) * 0.5
		for resource: String in price:
			var enough: bool = menu._building.stock(resource) >= int(price[resource])
			draw_texture_rect(menu._resource_icon.call(resource), Rect2(x, 76, 18, 18), false)
			draw_string(bold, Vector2(x + 20, 90), str(int(price[resource])), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Style.TEXT if enough else Style.DANGER)
			x += 34.0
