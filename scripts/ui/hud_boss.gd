extends Control
## The boss that is awake: its name large in the middle while it appears, then a bar at the top with its health, the
## borders of the three phases, how near it is to falling (thin line) and a sign that lights up while its weak point is
## bare. The compass makes room for it (hud_compass.gd). It is there and costs time only during a fight.

const Style = preload("res://scripts/ui/hud_style.gd")

const TOP := 12.0
const WIDE := Vector2(116.0, 290.0) ## half of its width, at least and at most
const BAR := 11.0
const GAP := 14.0
const PHASES := [0.33, 0.66]
const SIGN := 26.0

var fight: Node3D

var _area := Vector2.ZERO
var _half := WIDE.y
var _health := 1.0 # as it is drawn
var _trail := 1.0 # what was just lost, white
var _stagger := 0.0
var _open := 0.0
var _name_time := -1.0
var _gone := 0.0
var _wait := 0.0
var _time := 0.0
var _won := false
var _title := "" # kept for the last seconds
var _sub := ""
var _color := Style.DANGER
var _shade := Style.panel(Color(Style.INK, 0.62))


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	visible = false


func place(area: Vector2) -> void:
	_area = area
	position = Vector2.ZERO
	size = area
	_make_room()


func begin(boss: Node3D) -> void:
	fight = boss
	_title = boss.info["name"]
	_sub = boss.info.get("title", "")
	_color = Color.html(boss.info.get("bar", "ff7364"))
	_health = 0.0
	_trail = 0.0
	_stagger = 0.0
	_open = 0.0
	_name_time = 0.0
	_gone = 0.0
	_won = false
	visible = true
	modulate.a = 1.0
	_make_room()


## The fight is over: the bar empties and fades away.
func finish(won: bool) -> void:
	_won = won
	_gone = 0.001
	if won:
		_health = 0.0
	fight = null
	queue_redraw()


## Between the counters on the left and the clock on the right.
func _make_room() -> void:
	var hud: Node = get_tree().current_scene.get("hud") if is_inside_tree() and get_tree().current_scene else null
	var left := 0.0
	var right := _area.x
	if hud:
		for box: Control in hud._counter_row.get_children() if hud._counter_row else []:
			if box.visible:
				left = maxf(left, hud._counter_row.position.x + box.position.x + box.size.x)
		if hud._dial_box and hud._dial_box.visible:
			right = hud._dial_box.position.x
	var middle := _area.x * 0.5
	_half = clampf(minf(middle - left, right - middle) - GAP, WIDE.x, WIDE.y)


## What it takes at the top, for tests: name, bar and sign.
func box() -> Rect2:
	return Rect2(_area.x * 0.5 - _half, TOP, _half * 2.0, 24.0 + BAR + 8.0)


func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	_wait -= delta
	if _wait <= 0.0:
		_wait = 0.3
		_make_room()
	if _gone > 0.0:
		_gone += delta
		modulate.a = clampf(2.2 - _gone, 0.0, 1.0)
		if _gone > 2.2:
			visible = false
			return
	if _name_time >= 0.0:
		_name_time += delta
		if _name_time > 4.6:
			_name_time = -1.0
	if fight != null and is_instance_valid(fight):
		var share: float = fight.r.health / fight.r.full
		if fight.part == "wake":
			share = smoothstep(1.2, float(fight.info.get("wake", 3.6)), fight.part_time)
			_trail = share
		_health = move_toward(_health, share, delta * (1.2 if fight.part != "wake" else 9.0))
		_trail = maxf(_health, move_toward(_trail, _health, delta * 0.16))
		_stagger = move_toward(_stagger, clampf(fight.stagger, 0.0, 1.0), delta * 1.5)
		_open = move_toward(_open, 1.0 if fight.weak_open else 0.0, delta * 6.0)
	else:
		_trail = move_toward(_trail, 0.0, delta * 0.8)
		_open = move_toward(_open, 0.0, delta * 6.0)
	queue_redraw()


func _draw() -> void:
	var hud: Node = get_tree().current_scene.get("hud") if get_tree().current_scene else null
	if hud and hud._covered():
		return
	_draw_bar()
	if _name_time >= 0.0:
		_draw_name()


func _draw_bar() -> void:
	var font := Style.font(700)
	var middle := _area.x * 0.5
	var left := middle - _half
	var wide := _half * 2.0
	# Name, on a soft shade so that it can be read on bright sand too.
	draw_style_box(_shade, Rect2(left - 12, TOP - 6, wide + 24, 24 + BAR + 14))
	var size_ := Style.LARGE
	var text := _title
	var full := _title + ("  ·  " + _sub if _sub != "" else "")
	if font.get_string_size(full, HORIZONTAL_ALIGNMENT_LEFT, -1, Style.BODY).x < wide - SIGN * 2.6:
		draw_string(font, Vector2(left, TOP + 15), _title, HORIZONTAL_ALIGNMENT_LEFT, -1, size_, Style.TEXT)
		var after := font.get_string_size(_title, HORIZONTAL_ALIGNMENT_LEFT, -1, size_).x
		draw_string(Style.font(500), Vector2(left + after + 10, TOP + 15), _sub, HORIZONTAL_ALIGNMENT_LEFT, wide - after - 10 - SIGN * 1.6, Style.SMALL, Style.MUTED)
	else:
		draw_string(font, Vector2(left, TOP + 15), text, HORIZONTAL_ALIGNMENT_LEFT, wide - SIGN * 1.6, Style.BODY, Style.TEXT)
	# The bar: a long lozenge with cut ends, and a notch where a phase ends.
	var y := TOP + 22.0
	_lozenge(left, y, wide, BAR, Color(0.02, 0.03, 0.07, 0.86))
	if _trail > 0.004:
		_lozenge(left, y, wide * _trail, BAR, Color(1.0, 0.95, 0.86, 0.85))
	if _health > 0.004:
		_lozenge(left, y, wide * _health, BAR, _color)
		_lozenge(left + 2, y + 1.5, maxf(wide * _health - 4, 1), BAR * 0.36, _color.lightened(0.45))
	for share: float in PHASES:
		var x := left + wide * share
		var passed := _health <= share + 0.001
		draw_colored_polygon(PackedVector2Array([Vector2(x, y - 4), Vector2(x + 4.5, y + BAR * 0.5), Vector2(x, y + BAR + 4), Vector2(x - 4.5, y + BAR * 0.5)]), Color(0.02, 0.03, 0.07, 0.95))
		draw_colored_polygon(PackedVector2Array([Vector2(x, y - 1), Vector2(x + 2.6, y + BAR * 0.5), Vector2(x, y + BAR + 1), Vector2(x - 2.6, y + BAR * 0.5)]), Style.MUTED if passed else Style.TEXT)
	# How near it is to falling.
	if _stagger > 0.01:
		draw_rect(Rect2(left + 6, y + BAR + 4, wide - 12, 3), Color(0.02, 0.03, 0.07, 0.8))
		draw_rect(Rect2(left + 6, y + BAR + 4, (wide - 12) * _stagger, 3), Style.SECOND)
	_draw_sign(Vector2(left + wide - SIGN * 0.42, TOP + 8))


## A ring with four hooks around a core: dim while the weak point is covered, bright and beating while it is bare.
func _draw_sign(at: Vector2) -> void:
	var beat := 0.5 + 0.5 * sin(_time * 9.0)
	var color := Color(Style.MUTED, 0.55).lerp(Style.SECOND, _open)
	var r := SIGN * (0.36 + 0.06 * beat * _open)
	if _open > 0.05:
		draw_circle(at, r * 1.7, Color(Style.SECOND, 0.18 * _open + 0.10 * beat * _open))
		var font := Style.font(700)
		var words := "Hit it now"
		var wide := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, Style.SMALL).x
		if _half > 170.0:
			draw_string_outline(font, at + Vector2(-r - 10 - wide, 5), words, HORIZONTAL_ALIGNMENT_LEFT, -1, Style.SMALL, 5, Color(0, 0, 0, 0.6 * _open))
			draw_string(font, at + Vector2(-r - 10 - wide, 5), words, HORIZONTAL_ALIGNMENT_LEFT, -1, Style.SMALL, Color(Style.SECOND, _open))
	for i in 4:
		var turn := TAU * i / 4.0 + _time * 0.9 * _open + PI * 0.25
		draw_arc(at, r, turn - 0.5, turn + 0.5, 8, color, 2.0, true)
		var way := Vector2.from_angle(turn)
		draw_line(at + way * r * 1.25, at + way * r * 0.72, color, 2.0, true)
	var core := r * 0.34
	draw_colored_polygon(PackedVector2Array([at + Vector2(0, -core), at + Vector2(core, 0), at + Vector2(0, core), at + Vector2(-core, 0)]), color)


func _lozenge(x: float, y: float, wide: float, high: float, color: Color) -> void:
	var cut := minf(high * 0.5, wide * 0.5)
	draw_colored_polygon(PackedVector2Array([Vector2(x, y + high * 0.5), Vector2(x + cut, y), Vector2(x + maxf(wide - cut, cut + 0.01), y), Vector2(x + maxf(wide, cut * 2 + 0.02), y + high * 0.5), Vector2(x + maxf(wide - cut, cut + 0.01), y + high), Vector2(x + cut, y + high)]), color)


## Large in the lower middle while the boss rises.
func _draw_name() -> void:
	var t := smoothstep(0.7, 1.5, _name_time) * (1.0 - smoothstep(3.6, 4.4, _name_time))
	if t <= 0.0:
		return
	var font := Style.font(700)
	var words := _title.to_upper()
	var large := 60 if _area.x > 1000.0 else 44
	var spread := 6.0 + 5.0 * smoothstep(0.7, 4.4, _name_time)
	var wide := 0.0
	for letter in words:
		wide += font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, large).x + spread
	wide -= spread
	var at := Vector2((_area.x - wide) * 0.5, _area.y * 0.70)
	var line := (wide * 0.5 + 60.0) * smoothstep(0.7, 1.9, _name_time)
	for side: float in [-1.0, 1.0]:
		var y := at.y + 16.0
		draw_polyline_colors(PackedVector2Array([Vector2(_area.x * 0.5, y), Vector2(_area.x * 0.5 + side * line, y)]), PackedColorArray([Color(_color, t), Color(_color, 0.0)]), 2.0, true)
	var x := at.x
	for letter in words:
		draw_string_outline(font, Vector2(x, at.y), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, large, 12, Color(0.02, 0.03, 0.07, 0.55 * t))
		draw_string(font, Vector2(x, at.y), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, large, Color(Style.TEXT, t))
		x += font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, large).x + spread
	var light := Style.font(500)
	var below := light.get_string_size(_sub, HORIZONTAL_ALIGNMENT_LEFT, -1, Style.TITLE).x
	draw_string_outline(light, Vector2((_area.x - below) * 0.5, at.y + 48), _sub, HORIZONTAL_ALIGNMENT_LEFT, -1, Style.TITLE, 8, Color(0.02, 0.03, 0.07, 0.55 * t))
	draw_string(light, Vector2((_area.x - below) * 0.5, at.y + 48), _sub, HORIZONTAL_ALIGNMENT_LEFT, -1, Style.TITLE, Color(_color.lightened(0.45), t))
