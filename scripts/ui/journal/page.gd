extends MarginContainer
## A page of the journal. Pages build their content in refresh(), which is called when the page is
## opened and when something has changed; tick() runs twice a second for clocks.

const Style = preload("res://scripts/ui/hud_style.gd")

var main: Node
var progress: Node
var journal: Control


func setup(game: Node, owner_page: Control) -> void:
	main = game
	progress = game.progress
	journal = owner_page


func refresh() -> void:
	pass


func tick() -> void:
	pass


## Before the page is built again. What was scrolled down stays there.
func clear() -> void:
	var down := _scrolls().map(func(node: ScrollContainer) -> int: return node.scroll_vertical)
	for child in get_children():
		remove_child(child)
		child.queue_free()
	if down.any(func(value: int) -> bool: return value > 0):
		_scroll_back(down)


func _scrolls() -> Array:
	return find_children("*", "ScrollContainer", true, false)


func _scroll_back(down: Array) -> void:
	for i in 2: # they know how long they are after a frame
		await get_tree().process_frame
		var now := _scrolls()
		for k in mini(now.size(), down.size()):
			now[k].scroll_vertical = down[k]


# --- Small parts ------------------------------------------------------------

static func text(content: String, size := Style.BODY, color := Style.TEXT, width := 0.0, weight := 500) -> Label:
	var label := Style.label(content, size, color, weight)
	if width > 0.0:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x = width
	return label


static func heading(content: String) -> Label:
	return Style.label(content, Style.SMALL, Style.ACCENT, 700)


## The name of what is chosen, over its page.
static func title(content: String, width := 0.0) -> Label:
	return text(content, 30, Style.TEXT, width, 700)


static func column(gap := 6) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", gap)
	return box


static func row(gap := 8) -> HBoxContainer:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", gap)
	return box


static func button(content: String, pressed: Callable, off := false, why := "") -> Button:
	var node := Style.button(content, pressed, 36.0)
	node.add_theme_font_size_override("font_size", 14)
	node.disabled = off
	node.tooltip_text = why if off else ""
	return node


## The one thing to do on a page.
static func main_button(content: String, pressed: Callable, off := false, why := "") -> Button:
	var node := Style.golden(content, pressed)
	node.disabled = off
	node.tooltip_text = why if off else ""
	return node


static func framed(inside: Control, pad := Vector2(12, 10), color := Style.CELL) -> PanelContainer:
	return Style.card(inside, pad, color)


## A scrolling column; returns the column.
static func scrolled(parent: Control, width := 0.0, gap := 6) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	if width > 0.0:
		scroll.custom_minimum_size.x = width
	else:
		scroll.size_flags_horizontal = SIZE_EXPAND_FILL
	parent.add_child(scroll)
	var inside := column(gap)
	inside.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(inside)
	return inside


## A line of the list at the left, with a golden edge when it is chosen and a small picture before it.
static func entry(content: String, chosen: bool, pressed: Callable, color := Style.TEXT, note := "", sign: Texture2D = null) -> Button:
	var node := Button.new()
	node.focus_mode = FOCUS_NONE
	node.custom_minimum_size.y = 40
	if sign:
		node.icon = sign
		node.add_theme_constant_override("icon_max_width", 15)
		node.add_theme_constant_override("h_separation", 10)
	node.text = content
	node.alignment = HORIZONTAL_ALIGNMENT_LEFT
	node.clip_text = true
	node.size_flags_horizontal = SIZE_EXPAND_FILL
	var plain := Style.flat(Style.CELL.lerp(Style.ACCENT, 0.17) if chosen else Color(Style.CELL, 0.55), 9, Style.ACCENT if chosen else Color(Style.RIM, 0.45), Vector2(12, 5))
	var hot := Style.flat(Style.HOT.lerp(Style.ACCENT, 0.17) if chosen else Style.HOT, 9, Style.ACCENT if chosen else Style.RIM, Vector2(12, 5))
	if chosen:
		plain.set_border_width_all(2)
		hot.set_border_width_all(2)
	for state: String in ["normal", "pressed", "focus", "hover_pressed"]:
		node.add_theme_stylebox_override(state, plain)
	node.add_theme_stylebox_override("hover", hot)
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		node.add_theme_color_override(state, color)
	node.pressed.connect(pressed)
	if note != "":
		var label := Style.label(note, Style.SMALL, Style.MUTED, 600)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		node.add_child(label)
		label.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		label.offset_right = -12.0
	return node


## A thin bar with a share from 0 to 1.
static func bar(value: float, color := Style.SECOND, width := 160.0) -> Control:
	var back := Panel.new()
	back.add_theme_stylebox_override("panel", Style.flat(Color(1, 1, 1, 0.1), 4, Color.TRANSPARENT))
	back.custom_minimum_size = Vector2(width, 8)
	back.size_flags_vertical = SIZE_SHRINK_CENTER
	back.mouse_filter = MOUSE_FILTER_IGNORE
	var front := Panel.new()
	front.add_theme_stylebox_override("panel", Style.flat(color, 4, color))
	front.mouse_filter = MOUSE_FILTER_IGNORE
	back.add_child(front)
	front.set_anchors_preset(PRESET_FULL_RECT)
	front.anchor_right = clampf(value, 0.0, 1.0)
	return back


## What something costs, with pictures; missing things are red.
static func price(cost: Dictionary, stock: Dictionary) -> HBoxContainer:
	var line := row(4)
	for thing: String in cost:
		line.add_child(Style.picture(Style.resource_icon(thing), 20.0))
		line.add_child(Style.label(str(int(cost[thing])), Style.BODY, Style.TEXT if int(stock.get(thing, 0)) >= int(cost[thing]) else Style.DANGER, 700))
	return line
