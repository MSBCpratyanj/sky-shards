extends PanelContainer
## The level of the player in the lower right corner: a ring that fills until the next level, and for a moment what was
## just earned. It looks like a counter of hud.gd and is only drawn again when something changes. levels.gd owns it.
##
## The corner beside the hotbar is always free: hud.gd leaves 148 points there, also when the display is enlarged.

const Style = preload("res://scripts/ui/hud_style.gd")
const Gfx = preload("res://scripts/core/gfx.gd")

const EDGE := 18.0
const CALM := 0.82 ## how strongly it is seen while nothing happens
const GAIN_SECONDS := 1.6
const PARTY_SECONDS := 5.0 ## how long a new level is shown when the display is kept small

var _area := Vector2.ZERO
var _ring: Ring
var _number: Label
var _title: Label
var _gain := 0.0
var _level := 0
var _party := false
var _gain_tween: Tween
var _party_tween: Tween


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", Style.panel(Style.INK, 12, Style.EDGE, Vector2(8, 5)))
	modulate.a = CALM
	var line := HBoxContainer.new()
	line.mouse_filter = MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation", 7)
	add_child(line)
	_ring = Ring.new()
	line.add_child(_ring)
	var texts := VBoxContainer.new()
	texts.mouse_filter = MOUSE_FILTER_IGNORE
	texts.add_theme_constant_override("separation", -4)
	texts.custom_minimum_size.x = 50
	line.add_child(texts)
	_number = Style.label("1", Style.LARGE, Style.TEXT, 700)
	texts.add_child(_number)
	_title = Style.label("Level", 12, Style.MUTED)
	texts.add_child(_title)


func _ready() -> void:
	if Gfx.instance:
		Gfx.instance.changed.connect(_show_less)
	_show_less()


func place(area: Vector2) -> void:
	_area = area
	reset_size()
	var need := get_combined_minimum_size()
	position = (area - Vector2(EDGE, EDGE) - need).round()
	pivot_offset = need


func _show_less() -> void:
	visible = _party or not (Gfx.instance and Gfx.instance.value("hud_less"))


func show_level(level: int, share: float) -> void:
	_ring.fill(share, level > _level and _level > 0)
	_level = level
	_number.text = str(level)


## "+12 XP" instead of the name for a moment. What comes in meanwhile is added.
func show_gain(amount: float) -> void:
	_gain += amount
	if roundi(_gain) < 1:
		return
	if _gain_tween:
		_gain_tween.kill()
	_write("+%d XP" % roundi(_gain), Style.SECOND, 700)
	modulate.a = 1.0
	_gain_tween = create_tween()
	_gain_tween.tween_property(_title, "modulate:a", 1.0, 0.12).from(0.4)
	_gain_tween.tween_interval(GAIN_SECONDS)
	_gain_tween.tween_property(_title, "modulate:a", 0.0, 0.15)
	_gain_tween.tween_callback(func() -> void:
		_gain = 0.0
		_write("Level", Style.MUTED, 500))
	_gain_tween.tween_property(_title, "modulate:a", 1.0, 0.15)
	_gain_tween.parallel().tween_property(self, "modulate:a", CALM, 0.4)


func _write(text: String, color: Color, weight: int) -> void:
	_title.text = text
	_title.add_theme_font_override("font", Style.font(weight))
	_title.add_theme_color_override("font_color", color)
	place(_area)


## A new level: the badge grows for a moment and light runs out of the ring.
func celebrate() -> void:
	_party = true
	_show_less()
	if _party_tween:
		_party_tween.kill()
	_party_tween = create_tween()
	_party_tween.tween_property(self, "scale", Vector2.ONE, 0.7).from(Vector2.ONE * 1.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_party_tween.parallel().tween_method(_ring.shine, 1.0, 0.0, 1.8)
	_party_tween.parallel().tween_method(func(c: Color) -> void: _number.add_theme_color_override("font_color", c), Style.ACCENT, Style.TEXT, 2.5)
	_party_tween.tween_interval(PARTY_SECONDS - 2.5)
	_party_tween.tween_callback(func() -> void:
		_party = false
		_show_less())


## A ring with a star. Also used by the Research page.
class Ring extends Control:
	var _share := 0.0
	var _light := 0.0
	var _tween: Tween

	func _init(side := 32.0) -> void:
		mouse_filter = MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(side, side)
		size_flags_vertical = SIZE_SHRINK_CENTER

	## `over` = it was full in between, so it starts again from nothing.
	func fill(share: float, over := false) -> void:
		if _tween:
			_tween.kill()
		if over:
			_share = 0.0
		if not is_inside_tree():
			_set_share(share)
		elif share != _share or over:
			_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			_tween.tween_method(_set_share, _share, share, 0.4)

	func _set_share(share: float) -> void:
		_share = share
		queue_redraw()

	func shine(amount: float) -> void:
		_light = amount
		queue_redraw()

	func _draw() -> void:
		var middle := size * 0.5
		var radius := minf(size.x, size.y) * 0.5 - 2.0
		if _light > 0.0:
			draw_circle(middle, radius, Color(Style.ACCENT, 0.45 * _light), true, -1.0, true)
			draw_arc(middle, radius + 16.0 * (1.0 - _light), 0.0, TAU, 40, Color(Style.ACCENT, _light), 2.5, true)
		draw_arc(middle, radius, 0.0, TAU, 40, Color(1, 1, 1, 0.18), 3.5, true)
		if _share > 0.004:
			draw_arc(middle, radius, -PI * 0.5, -PI * 0.5 + TAU * _share, maxi(int(40 * _share), 3), Style.SECOND, 3.5, true)
		var star := PackedVector2Array()
		var reach := radius * (0.60 + 0.25 * _light)
		for i in 10:
			star.append(middle + Vector2.UP.rotated(TAU * i / 10.0) * (reach if i % 2 == 0 else reach * 0.48))
		draw_colored_polygon(star, Style.ACCENT)
		star.append(star[0])
		draw_polyline(star, Style.ACCENT.lightened(0.35), 1.0, true)
