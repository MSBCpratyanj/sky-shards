extends PanelContainer
## The card of a tip in the lower left corner, beside the hotbar and its bars: a small lantern, the theme, a title and two or
## three lines. It never takes the mouse. While a page is open its time stands still. tips.gd owns it.

signal closed

const Style = preload("res://scripts/ui/hud_style.gd")

const EDGE := 18.0
const WIDE := 288.0
const NARROW := 208.0 ## in a small window, so that it stays away from the crosshair
const LANTERN := '<path d="M22 20 Q32 4 42 20" fill="none" stroke="#e8c27a" stroke-width="4" stroke-linecap="round"/><path d="M20 20 H44 L48 28 V50 L42 58 H22 L16 50 V28Z" fill="#24305c" stroke="#e8c27a" stroke-width="4" stroke-linejoin="round"/><path d="M32 25 L41 39 L32 54 L23 39Z" fill="#ffd98a"/><path d="M32 25 L41 39 L32 41Z" fill="#fff3d0"/><path d="M32 54 L23 39 L32 41Z" fill="#f0a840"/>'

var hud: Node ## hud.gd; tests can show a card without it
var _area := Vector2(1280, 720)
var _spot := Vector2.ZERO
var _head: Label
var _title: Label
var _text: Label
var _bar: ColorRect
var _left := 0.0
var _whole := 1.0
var _tween: Tween


func _init() -> void:
	name = "Tip"
	mouse_filter = MOUSE_FILTER_IGNORE
	visible = false
	Style.more_art["tip"] = LANTERN
	var look := Style.panel(Color(Style.INK, 0.86), 12, Color(Style.ACCENT, 0.42), Vector2(12, 10))
	add_theme_stylebox_override("panel", look)
	var all := VBoxContainer.new()
	all.add_theme_constant_override("separation", 4)
	add_child(all)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 7)
	all.add_child(line)
	line.add_child(Style.picture(Style.resource_icon("tip"), 20.0))
	_head = Style.label("", 12, Style.ACCENT, 700)
	_head.size_flags_vertical = SIZE_SHRINK_CENTER
	line.add_child(_head)
	_title = Style.label("", 16, Style.TEXT, 700)
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	all.add_child(_title)
	_text = Style.label("", 14, Style.TEXT.darkened(0.08), 500)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	all.add_child(_text)
	var track := Control.new()
	track.custom_minimum_size.y = 3
	all.add_child(track)
	_bar = ColorRect.new() # how long it stays
	_bar.color = Color(Style.ACCENT, 0.55)
	track.add_child(_bar)
	_bar.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for node: Control in find_children("*", "Control", true, false):
		node.mouse_filter = MOUSE_FILTER_IGNORE
	set_process(false)


## hud.gd calls this when the window or the size of the display changes.
func place(area: Vector2) -> void:
	_area = area
	var wide := WIDE if area.x >= 1200.0 else NARROW
	# The bars above the hotbar begin where it does; in a small window it reaches almost to the corner.
	_title.custom_minimum_size.x = wide
	_text.custom_minimum_size.x = wide
	reset_size()
	var need := get_combined_minimum_size()
	_spot = Vector2(EDGE, area.y - _free_below(need.x) - need.y).round()
	position = _spot


func _free_below(wide: float) -> float:
	var below := EDGE
	if hud != null:
		if EDGE + wide + 10.0 > minf(hud._hotbar.position.x, hud._health.position.x - 30.0):
			below = _area.y - hud._health.position.y + 14.0
	return below


func show_tip(theme_name: String, title: String, text: String, seconds: float) -> void:
	_head.text = theme_name
	_title.text = title
	_text.text = text
	_left = seconds
	_whole = seconds
	visible = true
	place(_area)
	place.call_deferred(_area) # wrapped text knows its height a moment later
	if _tween:
		_tween.kill()
	modulate.a = 0.0
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 1.0, 0.35)
	set_process(true)


## How much of its time has passed, 0 to 1.
func share() -> float:
	return 1.0 - _left / _whole


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return # a page covers it
	var notice: Control = hud._notice if hud != null else null
	if notice != null and notice.get_global_rect().intersects(get_parent().get_global_transform() * Rect2(_spot, size)):
		position.x = -size.x - 20.0 # it makes room and comes back
		return
	position = _spot
	_left -= delta
	_bar.anchor_right = clampf(_left / _whole, 0.0, 1.0)
	if _left <= 0.0:
		leave()


func leave() -> void:
	if not is_processing():
		return
	set_process(false)
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 0.0, 0.4)
	_tween.tween_callback(func() -> void:
		visible = false
		closed.emit())
