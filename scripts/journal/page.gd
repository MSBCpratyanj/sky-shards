extends MarginContainer
## A page of the journal. Pages build their content in refresh(), which is called when the page is
## opened and when something has changed; tick() runs twice a second for clocks.

const Style = preload("res://scripts/hud_style.gd")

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


func clear() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()


# --- Small parts ------------------------------------------------------------

static func text(content: String, size := Style.BODY, color := Style.TEXT, width := 0.0, weight := 500) -> Label:
	var label := Style.label(content, size, color, weight)
	if width > 0.0:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x = width
	return label


static func heading(content: String) -> Label:
	return Style.label(content, Style.SMALL, Style.MUTED, 600)


static func column(gap := 6) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", gap)
	return box


static func row(gap := 8) -> HBoxContainer:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", gap)
	return box


static func button(content: String, pressed: Callable, off := false, why := "") -> Button:
	var node := Button.new()
	node.text = content
	node.focus_mode = FOCUS_NONE
	node.add_theme_font_size_override("font_size", 14)
	node.pressed.connect(pressed)
	node.disabled = off
	node.modulate.a = 0.42 if off else 1.0
	node.tooltip_text = why if off else ""
	return node


static func framed(inside: Control, pad := Vector2(12, 10), color := Color(1, 1, 1, 0.045)) -> PanelContainer:
	var box := PanelContainer.new()
	var look := Style.panel(color, 12, Color(1, 1, 1, 0.08), pad)
	look.shadow_size = 0
	box.add_theme_stylebox_override("panel", look)
	box.add_child(inside)
	return box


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


## A line of the list at the left, highlighted when it is chosen.
static func entry(content: String, chosen: bool, pressed: Callable, color := Style.TEXT, note := "") -> Button:
	var node := Button.new()
	node.focus_mode = FOCUS_NONE
	node.custom_minimum_size.y = 34
	node.text = content
	node.alignment = HORIZONTAL_ALIGNMENT_LEFT
	node.clip_text = true
	node.size_flags_horizontal = SIZE_EXPAND_FILL
	node.add_theme_font_size_override("font_size", 14)
	var plain := Style.panel(Color(1, 1, 1, 0.13) if chosen else Color(1, 1, 1, 0.0), 8, Style.ACCENT if chosen else Color(1, 1, 1, 0.0), Vector2(10, 5))
	var hot := Style.panel(Color(1, 1, 1, 0.10), 8, Style.ACCENT if chosen else Color(1, 1, 1, 0.0), Vector2(10, 5))
	plain.shadow_size = 0
	hot.shadow_size = 0
	for state: String in ["normal", "pressed", "focus", "hover_pressed"]:
		node.add_theme_stylebox_override(state, plain)
	node.add_theme_stylebox_override("hover", hot)
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		node.add_theme_color_override(state, color)
	node.pressed.connect(pressed)
	if note != "":
		var label := Style.label(note, 12, Style.MUTED)
		node.add_child(label)
		label.set_anchors_and_offsets_preset(PRESET_CENTER_RIGHT, PRESET_MODE_MINSIZE, 10)
	return node


## A thin bar with a share from 0 to 1.
static func bar(value: float, color := Style.SECOND, width := 160.0) -> Control:
	var back := ColorRect.new()
	back.color = Color(1, 1, 1, 0.12)
	back.custom_minimum_size = Vector2(width, 6)
	back.size_flags_vertical = SIZE_SHRINK_CENTER
	back.mouse_filter = MOUSE_FILTER_IGNORE
	var front := ColorRect.new()
	front.color = color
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
