extends Control
## The compass at the top: a strip that slides with the camera, with what is near and with the way to the followed place.
## atlas.gd says twice per second what is on it; where that lies is looked up in every frame, but it is only drawn again
## when something moved by half a point. North is -z, as on the map.
##
## It keeps out of the way: narrower between the counters and the clock, under the bar of a challenge, and gone while a
## message is where it would be.

const Style = preload("res://scripts/ui/hud_style.gd")
const Icons = preload("res://scripts/ui/map/map_icons.gd")
const Gfx = preload("res://scripts/core/gfx.gd")

const TOP := 12.0
const HIGH := 28.0 ## of the strip
const WIDE := Vector2(116.0, 215.0) ## half of its width, at least and at most
const VIEW := deg_to_rad(95.0) ## what one half of it shows
const GAP := 14.0 ## to its neighbours
const LEVEL := 6.0 ## metres of difference in height that are worth an arrow
const NAMES := ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]

var _atlas: Node
var _hud: Node
var _area := Vector2.ZERO
var _half := WIDE.y
var _middle := 0.0
var _bearing := 0.0
var _rows: Array[Dictionary] = [] ## { turn, place, far, rise } as they are drawn
var _drawn := PackedInt32Array()
var _wait := 0.0
var _low := false ## under the bar of a challenge


func setup(atlas: Node, hud: Node) -> void:
	_atlas = atlas
	_hud = hud


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func place(area: Vector2) -> void:
	_area = area
	_make_room()


## 0 = north, a quarter turn = east.
static func bearing(way: Vector3) -> float:
	return atan2(way.x, -way.z)


## Whether it is wanted now.
func wanted() -> bool:
	return not _hud._covered() and not (_atlas.main.bosses and _atlas.main.bosses.busy()) and (_atlas.followed != "" or not Gfx.instance.value("hud_less"))


# --- Its place --------------------------------------------------------------

func _make_room() -> void:
	var left := 0.0
	for box: Control in _hud._counter_row.get_children() if _hud._counter_row else []:
		if box.visible:
			left = maxf(left, _hud._counter_row.position.x + box.position.x + box.size.x)
	var right := _area.x
	if _hud._dial_box and _hud._dial_box.visible:
		right = _hud._dial_box.position.x
	left += GAP
	right -= GAP
	_middle = _area.x * 0.5
	_half = clampf(minf(_middle - left, right - _middle), WIDE.x, WIDE.y)
	# Too narrow: it moves aside, as far as it must.
	if _middle - _half < left:
		_middle = left + _half
	if _middle + _half > right:
		_middle = maxf(right - _half, _half)
	var bar: Control = _hud._challenge
	_low = bar != null and bar.visible
	position = Vector2(roundf(_middle - _half), roundf(bar.position.y + bar.size.y + 4.0) if _low else TOP)
	size = Vector2(_half * 2.0, HIGH + 24.0)


func _process(delta: float) -> void:
	var on := wanted()
	if on != visible:
		visible = on
	if not on:
		return
	_wait -= delta
	if _wait <= 0.0:
		_wait = 0.2
		_make_room()
	var in_the_way: bool = _low and _hud._toasts.get_child_count() > 0
	modulate.a = move_toward(modulate.a, 0.0 if in_the_way else 1.0, delta * 6.0)
	var camera: Camera3D = _atlas.main.player.get_camera()
	_bearing = bearing(-camera.global_basis.z)
	_rows.clear()
	var from: Vector3 = _atlas.main.player.global_position
	var state := PackedInt32Array([roundi(_bearing / VIEW * _half * 2.0), roundi(_half), int(_low)])
	for one: Dictionary in _atlas.near():
		var way: Vector3 = _atlas.where(one) - from
		var row := { "turn": angle_difference(_bearing, bearing(way)), "place": one, "far": way.length(), "rise": way.y }
		_rows.append(row)
		var followed: bool = one["key"] == _atlas.followed
		state.append(roundi(row["turn"] / VIEW * _half * 2.0) if absf(row["turn"]) < VIEW or followed else 99999)
		state.append(hash(one["title"]) ^ hash(one["icon"]))
		state.append(_steps(row["far"]) if followed else 0)
		state.append(_slope(row) if followed else 0)
	if state != _drawn:
		_drawn = state
		queue_redraw()


## Metres as they are shown.
static func _steps(far: float) -> int:
	return roundi(far) if far < 100.0 else roundi(far / 5.0) * 5


static func _slope(row: Dictionary) -> int:
	return 0 if absf(row["rise"]) < LEVEL else int(signf(row["rise"]))


# --- Drawing ----------------------------------------------------------------

func _x(turn: float) -> float:
	return _half + turn / VIEW * _half


## Everything melts away towards both ends.
func _clear(x: float) -> float:
	return smoothstep(1.0, 0.72, absf(x - _half) / _half)


func _draw() -> void:
	var ink := Color(Style.INK, 0.66)
	var none := Color(ink, 0.0)
	for piece: Array in [[0.0, 0.32, none, ink], [0.32, 1.68, ink, ink], [1.68, 2.0, ink, none]]:
		var a: float = piece[0] * _half
		var b: float = piece[1] * _half
		draw_polygon(PackedVector2Array([Vector2(a, 0), Vector2(b, 0), Vector2(b, HIGH), Vector2(a, HIGH)]), PackedColorArray([piece[2], piece[3], piece[3], piece[2]]))
		var line := Color(1, 1, 1, 0.20)
		var edge := PackedColorArray([Color(line, line.a * piece[2].a / ink.a), Color(line, line.a * piece[3].a / ink.a)])
		draw_polyline_colors(PackedVector2Array([Vector2(a, HIGH), Vector2(b, HIGH)]), edge, 1.0)
	for step in 24:
		var turn := angle_difference(_bearing, step * PI / 12.0)
		if absf(turn) > VIEW:
			continue
		var x := _x(turn)
		var alpha := _clear(x)
		if step % 3 == 0:
			if _covered(x):
				continue
			var main_one := step % 6 == 0
			var font := Style.font(700 if main_one else 600)
			var text: String = NAMES[step / 3]
			var tall := 17 if main_one else 13
			var color := Style.ACCENT if step == 0 else (Style.TEXT if main_one else Style.MUTED)
			draw_string(font, Vector2(x - font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, tall).x * 0.5, HIGH * 0.5 + tall * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, tall, Color(color, alpha))
		else:
			draw_line(Vector2(x, HIGH - 9.0), Vector2(x, HIGH - 3.0), Color(1, 1, 1, 0.42 * alpha), 1.5)
	draw_colored_polygon(PackedVector2Array([Vector2(_half - 5.0, -1.0), Vector2(_half + 5.0, -1.0), Vector2(_half, 5.0)]), Style.ACCENT)
	for row in _rows:
		_draw_mark(row)


## A letter gives way to a mark.
func _covered(x: float) -> bool:
	return _rows.any(func(row: Dictionary) -> bool: return absf(row["turn"]) < VIEW and absf(_x(row["turn"]) - x) < 19.0)


func _draw_mark(row: Dictionary) -> void:
	var one: Dictionary = row["place"]
	var followed: bool = one["key"] == _atlas.followed
	var turn: float = row["turn"]
	if absf(turn) > VIEW and not followed:
		return
	var x := clampf(_x(turn), 14.0, _half * 2.0 - 14.0)
	var alpha := 1.0 if followed else _clear(x)
	var large := 26.0 if followed else 20.0
	var at := Vector2(x, HIGH * 0.5)
	if followed:
		draw_circle(at, large * 0.60, Color(Style.INK_SOLID, 0.94), true, -1.0, true)
		draw_arc(at, large * 0.60, 0.0, TAU, 32, one["color"], 1.8, true)
		large = 20.0
	draw_texture_rect(Icons.of(one), Rect2(at - Vector2.ONE * large * 0.5, Vector2.ONE * large), false, Color(1, 1, 1, alpha))
	if not followed:
		return
	if absf(turn) > VIEW * 0.94: # it lies further round
		var side := signf(turn)
		var tip := at + Vector2(side * 21.0, 0.0)
		draw_colored_polygon(PackedVector2Array([tip, tip - Vector2(side * 6.0, 5.0), tip - Vector2(side * 6.0, -5.0)]), one["color"])
	if _low:
		return # no room below
	var font := Style.font(700)
	var text := "%d m" % _steps(row["far"])
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	var slope := _slope(row)
	var from := clampf(x - (wide + (13.0 if slope != 0 else 0.0)) * 0.5, 0.0, _half * 2.0 - wide - 13.0)
	var base := HIGH + 17.0
	draw_string_outline(font, Vector2(from, base), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 6, Color(0.04, 0.05, 0.1, 0.8))
	draw_string(font, Vector2(from, base), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Style.TEXT)
	if slope != 0:
		var tip := Vector2(from + wide + 9.0, base - 5.0 - slope * 4.5)
		var arrow := PackedVector2Array([tip, tip + Vector2(5.0, slope * 8.0), tip + Vector2(-5.0, slope * 8.0)])
		draw_polyline(PackedVector2Array([arrow[0], arrow[1], arrow[2], arrow[0]]), Color(0.04, 0.05, 0.1, 0.8), 4.0, true)
		draw_colored_polygon(arrow, one["color"])
