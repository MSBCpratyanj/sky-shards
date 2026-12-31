extends Control
## A picture of an isle of the outer sky for pages: the one in assets/pictures if there is one, else it is drawn here from
## the colours of the isle, its climate and its own number, so that each looks different.

const Style = preload("res://scripts/ui/hud_style.gd")

var _info := {}
var _known := true
var _glow := Color.WHITE
var _air := Color.WHITE
var _soft: Texture2D


## `known` = false hides it in haze.
static func make(outer: Node3D, info: Dictionary, high: float, known := true) -> Control:
	if known and ResourceLoader.exists("res://assets/pictures/%s.jpg" % info["id"]):
		return Style.scene(info["id"], high)
	var frame := PanelContainer.new() # rounds the corners of what is in it
	frame.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_theme_stylebox_override("panel", Style.flat(Style.CELL, 11, Style.CELL, Vector2.ZERO))
	frame.custom_minimum_size.y = high
	var picture: Control = load("res://scripts/outer/isle_picture.gd").new()
	picture._info = info
	picture._known = known
	picture._glow = outer.energy_of(info)
	picture._air = Color(outer.rules.get("climates", {}).get(info.get("climate", ""), {}).get("air", "d8e4f4"))
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.clip_contents = true
	frame.add_child(picture)
	return frame


func _init() -> void:
	resized.connect(queue_redraw)
	var ramp := GradientTexture2D.new()
	ramp.width = 128
	ramp.height = 128
	ramp.fill = GradientTexture2D.FILL_RADIAL
	ramp.fill_from = Vector2(0.5, 0.5)
	ramp.fill_to = Vector2(1.0, 0.5)
	var colors := Gradient.new()
	colors.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	colors.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.45), Color(1, 1, 1, 0.0)])
	ramp.gradient = colors
	_soft = ramp


func _puff(at: Vector2, wide: Vector2, color: Color) -> void:
	draw_texture_rect(_soft, Rect2(at - wide * 0.5, wide), false, color)


func _draw() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(_info["id"])
	var s := size
	var high := Color(0.20, 0.36, 0.66).lerp(_air.darkened(0.45), 0.35)
	var low := Color(0.86, 0.84, 0.88).lerp(_air, 0.75)
	if not _known:
		high = Color(0.13, 0.17, 0.30)
		low = Color(0.30, 0.37, 0.54)
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(s.x, 0), s, Vector2(0, s.y)]), PackedColorArray([high, high, low, low]))
	_puff(Vector2(s.x * rng.randf_range(0.15, 0.30), s.y * 0.22), Vector2.ONE * s.y * 1.1, Color(1.0, 0.96, 0.86, 0.55 if _known else 0.12))
	for i in 7:
		_puff(Vector2(s.x * rng.randf(), s.y * rng.randf_range(0.35, 0.95)), Vector2(s.y * rng.randf_range(0.8, 1.6), s.y * rng.randf_range(0.18, 0.32)), Color(1, 1, 1, 0.30 if _known else 0.09))
	var tone := Color(_info.get("tone", "86a86a"))
	var stone := Color(_info.get("stone", "8a8494"))
	if not _known:
		tone = Color(0.22, 0.28, 0.44)
		stone = Color(0.17, 0.22, 0.36)
	var middle := Vector2(s.x * 0.52, s.y * 0.56)
	var wide := minf(s.x * 0.40, s.y * 1.25)
	# The far side with its hills, then the ground, then the rock below.
	var steps := 48
	var bumps := FastNoiseLite.new()
	bumps.seed = int(hash(_info["id"]) & 0xffff)
	bumps.frequency = 0.08
	for layer in 3:
		var hill := PackedVector2Array()
		var tall: float = s.y * [0.40, 0.27, 0.13][layer]
		for i in steps + 1:
			var x := lerpf(-1.0, 1.0, float(i) / steps)
			var up := maxf(bumps.get_noise_2d(i * 1.7, layer * 40.0) * 0.9 + 0.52, 0.06) * pow(1.0 - x * x, 0.55)
			hill.append(middle + Vector2(x * wide * (0.86 + 0.07 * layer), -up * tall))
		hill.append(middle + Vector2(wide * (0.86 + 0.07 * layer), 0))
		hill.append(middle + Vector2(-wide * (0.86 + 0.07 * layer), 0))
		var far := tone.lerp(low, [0.52, 0.28, 0.05][layer]).darkened(0.10 - 0.05 * layer)
		if layer == 0:
			far = stone.lerp(low, 0.45)
		_fill(hill, far.lightened(0.10), far.darkened(0.12))
	var under := PackedVector2Array()
	var shape: Array[Vector2] = []
	for i in 15:
		var x := lerpf(-1.0, 1.0, i / 14.0)
		var down := pow(1.0 - absf(x), 0.72) * (0.86 + 0.30 * bumps.get_noise_2d(i * 7.0, 90.0)) + (0.10 if i % 2 == 1 and i > 0 and i < 14 else 0.0)
		shape.append(middle + Vector2(x * wide * lerpf(1.0, 0.90, clampf(down, 0.0, 1.0)), down * s.y * 0.40))
	for i in 14: # facets of the rock, darker at the right
		var top_a := middle + Vector2(lerpf(-1.0, 1.0, i / 14.0) * wide, -1.0)
		var top_b := middle + Vector2(lerpf(-1.0, 1.0, (i + 1.0) / 14.0) * wide, -1.0)
		var shade := 0.10 + 0.34 * i / 14.0 + 0.10 * (i % 2)
		draw_polygon(PackedVector2Array([top_a, top_b, shape[i + 1], shape[i]]), PackedColorArray([stone.darkened(shade * 0.7), stone.darkened(shade * 0.7), stone.darkened(shade + 0.18), stone.darkened(shade + 0.18)]))
	var ground := PackedVector2Array()
	for i in steps:
		var a := TAU * i / steps
		ground.append(middle + Vector2(cos(a) * wide * (1.0 + 0.02 * sin(i * 2.3)), sin(a) * s.y * 0.055))
	_fill(ground, tone.lightened(0.16), tone.darkened(0.10))
	if _known: # the gate
		var at := middle + Vector2(wide * rng.randf_range(-0.35, 0.35), -s.y * 0.055)
		var big := s.y * 0.062
		_puff(at, Vector2.ONE * big * 6.5, Color(_glow, 0.55))
		draw_circle(at, big * 0.84, _glow.lerp(Color.WHITE, 0.35), true, -1.0, true)
		_puff(at, Vector2.ONE * big * 1.6, Color(0.05, 0.08, 0.22, 0.75))
		draw_arc(at, big, 0.0, TAU, 32, stone.lerp(Color(0.86, 0.80, 0.78), 0.55), big * 0.30, true)
		draw_line(at + Vector2(-big * 1.35, big * 1.12), at + Vector2(big * 1.35, big * 1.12), stone.lerp(Color(0.86, 0.80, 0.78), 0.35), big * 0.30, true)
	else:
		for i in 9:
			_puff(middle + Vector2(wide * rng.randf_range(-1.0, 1.0), s.y * rng.randf_range(-0.22, 0.22)), Vector2(s.y * 1.1, s.y * 0.42), Color(0.44, 0.54, 0.76, 0.34))
	for i in 5: # clouds before it
		_puff(Vector2(s.x * rng.randf(), s.y * rng.randf_range(0.82, 1.05)), Vector2(s.y * rng.randf_range(1.0, 1.9), s.y * rng.randf_range(0.22, 0.40)), Color(1, 1, 1, 0.42) if _known else Color(0.5, 0.6, 0.85, 0.20))


## A shape that is lighter at its top.
func _fill(points: PackedVector2Array, top: Color, foot: Color) -> void:
	var least := INF
	var most := -INF
	for p in points:
		least = minf(least, p.y)
		most = maxf(most, p.y)
	var colors := PackedColorArray()
	for p in points:
		colors.append(top.lerp(foot, (p.y - least) / maxf(most - least, 1.0)))
	draw_polygon(points, colors)
