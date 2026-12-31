extends Control
## The frame of all pages and windows: a dark panel with the crystal emblem, what it is called and a button that closes it.
## The main pages (inventory, friends, journal, crafting) have tabs at the top instead of a title and stay the same size, so
## that one can go through them like through a book. How to add a page or a tab: docs/MENUS.md.
##
## A page extends this script, calls build_page() or build_window() in _ready() and puts its things into `body`.

signal closed
signal tab_wanted(id: String) ## another main page, see show_tab() in hud.gd

const Style = preload("res://scripts/ui/hud_style.gd")
const Keys = preload("res://scripts/core/keys.gd")
const TABS := [["inventory", "Inventory", "inventory"], ["friends", "Friends", "creature_page"], ["journal", "Journal", "journal"], ["craft", "Crafting", ""]] ## id, title, key
const PAGE := Vector2(1216, 668) ## of the main pages
const HEAD := 58.0
const PAD := Vector2(24, 18)
const EDGE := 12.0 ## what stays free around it at least

var tabs := PackedStringArray(["inventory", "friends", "journal", "craft"]) ## those that there are in this game
var any_button := false ## a click with any mouse button beside it closes it, not only with the left one
var swift := false ## appears and goes at once: another tab takes its place
var body: MarginContainer ## for the things of the page
var note: Label ## at the right in the head
var _frame: Panel
var _centre: Control
var _head: HBoxContainer
var _title: Label
var _tween: Tween


## A main page. `id` is its tab.
func build_page(id: String) -> void:
	_build(PAGE)
	for entry: Array in TABS:
		if entry[0] in tabs:
			_head.add_child(_head_tab(entry, entry[0] == id))
	_finish()


## A window of its own size with a title. `area` is the room for its things.
func build_window(title: String, area: Vector2) -> void:
	_build(area + PAD * 2.0 + Vector2(0, HEAD))
	_title = Style.label(title, 24, Style.TEXT, 700)
	_title.size_flags_vertical = SIZE_SHRINK_CENTER
	_head.add_child(_title)
	_finish()


func _build(area: Vector2) -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	visible = false
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.03, 0.07, 0.5)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	shade.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and (event.button_index == MOUSE_BUTTON_LEFT or any_button and event.button_index != MOUSE_BUTTON_WHEEL_UP and event.button_index != MOUSE_BUTTON_WHEEL_DOWN):
			closed.emit())
	_centre = Control.new()
	_centre.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_centre)
	_centre.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_frame = Panel.new()
	var look := Style.panel(Style.INK_SOLID, 16, Style.RIM.lightened(0.12))
	look.shadow_size = 18
	look.shadow_color = Color(0.0, 0.0, 0.04, 0.45)
	_frame.add_theme_stylebox_override("panel", look)
	_centre.add_child(_frame)
	var strip := Panel.new()
	strip.mouse_filter = MOUSE_FILTER_IGNORE
	var top := Style.flat(Style.HEAD, 15, Style.RIM)
	top.set_border_width_all(0)
	top.border_width_bottom = 1
	top.corner_radius_bottom_left = 0
	top.corner_radius_bottom_right = 0
	strip.add_theme_stylebox_override("panel", top)
	_frame.add_child(strip)
	strip.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
	strip.offset_left = 1
	strip.offset_top = 1
	strip.offset_right = -1
	strip.offset_bottom = HEAD
	_head = HBoxContainer.new()
	_head.add_theme_constant_override("separation", 6)
	_frame.add_child(_head)
	_head.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
	_head.offset_left = 18
	_head.offset_right = -10
	_head.offset_bottom = HEAD
	_head.add_child(Style.picture(Style.emblem(), 40.0))
	var gap := Control.new()
	gap.custom_minimum_size.x = 6
	_head.add_child(gap)
	body = MarginContainer.new()
	body.mouse_filter = MOUSE_FILTER_IGNORE
	_frame.add_child(body)
	resize(area)
	_centre.resized.connect(_fit)


func _finish() -> void:
	note = Style.label("", Style.BODY, Style.MUTED, 600)
	note.size_flags_horizontal = SIZE_EXPAND_FILL
	note.size_flags_vertical = SIZE_SHRINK_CENTER
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	note.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_head.add_child(note)
	var gap := Control.new()
	gap.custom_minimum_size.x = 4
	_head.add_child(gap)
	_head.add_child(Style.cross_button(closed.emit))


## A tab of the main pages: large letters, golden with a thick line below it while its page is open.
func _head_tab(entry: Array, here: bool) -> Button:
	var button := Button.new()
	button.name = "Tab_" + entry[0]
	button.text = entry[1]
	button.focus_mode = FOCUS_NONE
	button.size_flags_vertical = SIZE_FILL
	button.add_theme_font_size_override("font_size", 20)
	button.add_theme_font_override("font", Style.font(700))
	if entry[2] != "":
		button.tooltip_text = "Key %s" % Keys.glyph(entry[2])
	var look := Style.flat(Color.TRANSPARENT, 0, Style.ACCENT if here else Color.TRANSPARENT, Vector2(16, 6))
	look.set_border_width_all(0)
	look.border_width_bottom = 4
	var hot: StyleBoxFlat = look.duplicate()
	hot.bg_color = Color.TRANSPARENT if here else Color(1, 1, 1, 0.05)
	for state: Array in [["normal", look], ["hover", hot], ["pressed", hot]]:
		button.add_theme_stylebox_override(state[0], state[1])
	button.add_theme_color_override("font_color", Style.ACCENT if here else Style.TEXT)
	button.add_theme_color_override("font_hover_color", Style.ACCENT if here else Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Style.ACCENT)
	if not here:
		button.pressed.connect(func() -> void: tab_wanted.emit(entry[0]))
	return button


## The frame in another size, for windows whose content grows.
func resize(area: Vector2) -> void:
	_frame.size = area
	body.position = Vector2(PAD.x, HEAD + PAD.y)
	body.size = area - Vector2(PAD.x * 2.0, HEAD + PAD.y * 2.0)
	_fit()


## In the middle, and smaller where the window has less room than it needs.
func _fit() -> void:
	if _centre.size.x < 1.0:
		return
	var share := minf(1.0, minf((_centre.size.x - EDGE * 2.0) / _frame.size.x, (_centre.size.y - EDGE * 2.0) / _frame.size.y))
	_frame.scale = Vector2.ONE * share
	_frame.position = ((_centre.size - _frame.size * share) * 0.5).round()


## Takes everything out of a node.
static func clear(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()


## A place that scrolls, with a column for its things. Returns the column.
static func scrolled(parent: Node, gap := 8) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = SIZE_EXPAND_FILL
	parent.add_child(scroll)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", gap)
	scroll.add_child(column)
	return column


static func column(gap := 8) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", gap)
	return box


static func row(gap := 8) -> HBoxContainer:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", gap)
	return box


# --- Opening ----------------------------------------------------------------

func appear() -> void:
	visible = true
	_fade(1.0)


func vanish() -> void:
	_fade(0.0)


func _fade(to: float) -> void:
	if _tween:
		_tween.kill()
	if swift:
		modulate.a = to
		visible = to > 0.0
		return
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", to, 0.12)
	if to == 0.0:
		_tween.tween_callback(hide)
