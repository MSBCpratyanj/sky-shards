extends RefCounted
## Custom-drawn HUD parts. Each one redraws only while something about it changes.

const Style = preload("res://scripts/ui/hud_style.gd")


## Dot with four ticks that open, turn and take a colour depending on the aim.
class Crosshair extends Control:
	const STATES := { # spread, ticks alpha, tick angle, dot radius, colour
		"idle": [5.0, 0.0, 0.0, 2.0, Color(1, 1, 1, 0.8)],
		"place": [7.0, 0.75, 0.0, 2.0, Color(1, 1, 1, 0.95)],
		"block": [9.0, 1.0, 0.0, 2.2, Style.SECOND],
		"gather": [13.0, 1.0, 0.0, 2.6, Style.ACCENT],
		"invalid": [4.5, 1.0, PI / 4.0, 0.0, Style.DANGER],
	}
	var state := ""
	var _shown: Array = STATES["idle"].duplicate()
	var _from: Array
	var _kick := 0.0
	var hammer := true ## in the ring; otherwise a crystal that grows, for gathering
	var _share := 0.0 # of the ring, while something is being taken down or gathered
	var _tween: Tween
	var _kick_tween: Tween

	func _init() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE

	func set_state(new_state: String) -> void:
		if new_state == state:
			return
		state = new_state
		_from = _shown.duplicate()
		if _tween:
			_tween.kill()
		_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_tween.tween_method(_blend, 0.0, 1.0, 0.16)

	## Short outward bounce, for a successful action.
	func kick() -> void:
		if _kick_tween:
			_kick_tween.kill()
		_kick_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_kick_tween.tween_method(func(v: float) -> void:
			_kick = v
			queue_redraw(), 7.0, 0.0, 0.28)

	## A ring that fills. 0 hides it.
	func set_share(share: float) -> void:
		if share != _share:
			_share = share
			queue_redraw()

	func _draw_ring() -> void:
		const RING := 27.0
		var shade := Color(0.03, 0.04, 0.09, 0.62)
		draw_circle(Vector2.ZERO, RING + 5.0, shade, true, -1.0, true)
		draw_arc(Vector2.ZERO, RING, 0.0, TAU, 48, Color(1, 1, 1, 0.20), 5.0, true)
		draw_arc(Vector2.ZERO, RING, -PI * 0.5, -PI * 0.5 + TAU * _share, maxi(int(48 * _share), 3), Style.ACCENT, 5.0, true)
		if not hammer:
			var size := 6.0 + 6.0 * _share + _kick * 0.3
			var gem := PackedVector2Array([Vector2(0, -1.25), Vector2(0.7, -0.35), Vector2(0.45, 1), Vector2(-0.45, 1), Vector2(-0.7, -0.35)])
			for i in gem.size():
				gem[i] *= size
			draw_colored_polygon(gem, Style.SECOND)
			draw_colored_polygon(PackedVector2Array([gem[0], gem[1], gem[2], Vector2(0, size)]), Style.SECOND.lightened(0.45))
			return
		var swing := -0.45 + 0.5 * absf(sin(_share * 16.0)) + _kick * 0.03
		draw_set_transform(Vector2(1, 1), swing)
		draw_line(Vector2(-7, 11), Vector2(4, -4), Color(0.86, 0.68, 0.48), 3.5, true)
		draw_line(Vector2(-3, -11), Vector2(10, -1), Color.WHITE, 7.0, true)
		draw_set_transform(Vector2.ZERO)

	func _blend(t: float) -> void:
		var goal: Array = STATES[state]
		for i in goal.size():
			_shown[i] = lerp(_from[i], goal[i], t)
		queue_redraw()

	func _draw() -> void:
		if _share > 0.0:
			_draw_ring()
			return
		var color: Color = _shown[4]
		var shade := Color(0.03, 0.04, 0.09, 0.45)
		var alpha: float = _shown[1]
		if alpha > 0.01:
			for i in 4:
				var way := Vector2.RIGHT.rotated(float(_shown[2]) + i * PI / 2.0)
				var near: Vector2 = way * (float(_shown[0]) + _kick)
				var far := near + way * 6.0
				draw_line(near - way, far + way, Color(shade, shade.a * alpha), 4.0, true)
				draw_line(near, far, Color(color, color.a * alpha), 2.0, true)
		var radius: float = _shown[3]
		if radius > 0.1:
			draw_circle(Vector2.ZERO, radius + 1.2, shade, true, -1.0, true)
			draw_circle(Vector2.ZERO, radius, color, true, -1.0, true)


## Sun or moon travelling over a horizon line.
class DayDial extends Control:
	var sunrise := 6.0
	var sunset := 18.0
	var hour := -1.0
	var night := false

	func _init() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(54, 32)

	func set_hour(value: float) -> void:
		if absf(value - hour) < 0.05:
			return
		hour = value
		night = value < sunrise or value >= sunset
		queue_redraw()

	func _draw() -> void:
		var centre := Vector2(size.x * 0.5, size.y - 5.0)
		var radius := 20.0
		var length := sunset - sunrise
		var progress := (hour - sunrise) / length
		if night:
			progress = fposmod(hour - sunset, 24.0) / (24.0 - length)
		var angle := PI + PI * clampf(progress, 0.0, 1.0)
		var color := Color(0.78, 0.84, 1.0) if night else Style.ACCENT
		draw_arc(centre, radius, PI, TAU, 28, Color(1, 1, 1, 0.2), 1.6, true)
		if angle > PI + 0.05:
			draw_arc(centre, radius, PI, angle, 28, Color(color, 0.8), 1.6, true)
		draw_line(centre - Vector2(26, 0), centre + Vector2(26, 0), Color(1, 1, 1, 0.35), 1.4, true)
		var at := centre + Vector2.from_angle(angle) * radius
		if night:
			var moon := PackedVector2Array()
			for i in 13:
				moon.append(at + Vector2.from_angle(lerpf(0.35, TAU - 1.25, i / 12.0)) * 6.5)
			var tip_a := moon[12]
			var tip_b := moon[0]
			for i in range(1, 8):
				var t := i / 8.0
				moon.append(tip_a.lerp(tip_b, t) + (at - (tip_a + tip_b) * 0.5) * 0.75 * sin(t * PI))
			draw_colored_polygon(moon, color)
			moon.append(moon[0])
			draw_polyline(moon, color, 0.8, true)
		else:
			draw_circle(at, 9.0, Color(color, 0.25), true, -1.0, true)
			draw_circle(at, 5.5, color.lightened(0.25), true, -1.0, true)


## Heart and bar with the player's health. The lost part stays pale for a moment.
class HealthBar extends Control:
	const HEART := 22.0
	var most := 100.0
	var value := 100.0
	var _shown := 100.0
	var _trail := 100.0
	var _wait := 0.0
	var _beat := 0.0
	var art := "health"
	var color := Color(1.0, 0.36, 0.42)
	var low := Color(1.0, 0.22, 0.25) ## below three tenths

	func _init() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE
		size = Vector2(250, 22)

	func set_health(now: float, change: float) -> void:
		value = now
		if change != 0.0:
			_beat = 1.0
			_wait = 0.4
		set_process(true)

	func _process(delta: float) -> void:
		_shown = move_toward(_shown, value, delta * most * 2.5)
		_wait -= delta
		if _trail < _shown:
			_trail = _shown
		elif _wait <= 0.0:
			_trail = move_toward(_trail, _shown, delta * most * 0.6)
		_beat = move_toward(_beat, 0.0, delta * 3.0)
		queue_redraw()
		if _shown == value and _trail == _shown and _beat == 0.0:
			set_process(false)

	func _draw() -> void:
		var bar := Rect2(HEART + 6.0, 5.0, size.x - HEART - 6.0, 12.0)
		var box := StyleBoxFlat.new()
		box.set_corner_radius_all(6)
		box.bg_color = Color(0.04, 0.05, 0.10, 0.78)
		draw_style_box(box, bar.grow(2.0))
		var inner := func(amount: float, color: Color) -> void:
			var width := bar.size.x * clampf(amount / most, 0.0, 1.0)
			if width >= 2.0:
				box.bg_color = color
				draw_style_box(box, Rect2(bar.position, Vector2(width, bar.size.y)))
		inner.call(_trail, Color(1.0, 0.86, 0.80, 0.85))
		inner.call(_shown, color if value > most * 0.3 else low)
		var side := HEART * (1.0 + 0.35 * _beat)
		draw_texture_rect(Style.resource_icon(art), Rect2(Vector2(HEART, 22.0) * 0.5 - Vector2.ONE * side * 0.5, Vector2.ONE * side), false)


## The same for what is left of the player's breath. It turns red while there is not enough to run.
class StaminaBar extends HealthBar:
	func _init() -> void:
		super()
		art = "stamina"
		color = Color("8fd45f")

	func set_stamina(now: float, tired: bool) -> void:
		var wish := Color("ff8a5c") if tired else Color("8fd45f")
		if tired and wish != color:
			_beat = 1.0
		color = wish
		low = wish if tired else Color("e6c84f")
		value = now
		set_process(true)


## One hotbar slot. LIFT pixels at the top are kept free for the selected state.
class BlockSlot extends Control:
	const LIFT := 8.0
	var key_text := ""
	var count := 0 ## -1 shows no number
	var icon: Texture2D
	var side := 64.0
	var _on := 0.0
	var _bump := 0.0
	var _tween: Tween
	var _bump_tween: Tween
	var _box := Style.panel(Style.INK, 13)
	var _ring := Style.panel(Color.TRANSPARENT, 13, Style.ACCENT)

	func _init() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE
		_ring.draw_center = false
		_ring.set_border_width_all(2)
		_ring.shadow_color = Color(Style.ACCENT, 0.28)
		_ring.shadow_size = 7

	func set_side(value: float) -> void:
		side = value
		custom_minimum_size = Vector2(side, side + LIFT)
		queue_redraw()

	func set_count(value: int) -> void:
		if value == count:
			return
		count = value
		queue_redraw()

	func set_selected(on: bool, animate := true) -> void:
		if _tween:
			_tween.kill()
		if not animate:
			_step(1.0 if on else 0.0)
			return
		_tween = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK if on else Tween.TRANS_CUBIC)
		_tween.tween_method(_step, _on, 1.0 if on else 0.0, 0.22)

	## The icon hops when a block of this type was used.
	func bump() -> void:
		if _bump_tween:
			_bump_tween.kill()
		_bump_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_bump_tween.tween_method(func(v: float) -> void:
			_bump = v
			queue_redraw(), 1.0, 0.0, 0.25)

	func _step(value: float) -> void:
		_on = value
		queue_redraw()

	func _draw() -> void:
		var usable := count != 0
		var rect := Rect2(0.0, LIFT * (1.0 - _on), side, side)
		var mix := clampf(_on, 0.0, 1.0)
		_box.bg_color = Style.INK.lerp(Color(0.13, 0.14, 0.22, 0.86), mix)
		draw_style_box(_box, rect)
		if mix > 0.01:
			_ring.border_color = Color(Style.ACCENT, mix)
			_ring.shadow_color.a = 0.28 * mix
			draw_style_box(_ring, rect)
		if icon:
			var icon_side := side * (0.74 + 0.06 * _on - 0.12 * _bump)
			var tint := Color.WHITE if usable else Color(0.5, 0.52, 0.62, 0.45)
			draw_texture_rect(icon, Rect2(rect.get_center() - Vector2.ONE * icon_side * 0.5 - Vector2(0, side * 0.02), Vector2.ONE * icon_side), false, tint)
		var small := maxi(11, roundi(side * 0.2))
		var bold := Style.font(700)
		draw_string(bold, rect.position + Vector2(7, 6 + small * 0.8), key_text, HORIZONTAL_ALIGNMENT_LEFT, -1, small,
				Style.MUTED.lerp(Style.ACCENT, mix))
		var number_size := maxi(12, roundi(side * 0.235))
		var number_color := Style.TEXT if usable else Style.DANGER
		if count < 0:
			return
		var at := Vector2(rect.position.x, rect.end.y - 7)
		draw_string_outline(bold, at, str(count), HORIZONTAL_ALIGNMENT_RIGHT, side - 7, number_size, 5, Color(0.04, 0.05, 0.1, 0.8))
		draw_string(bold, at, str(count), HORIZONTAL_ALIGNMENT_RIGHT, side - 7, number_size, number_color)


# --- Menu controls ----------------------------------------------------------

## On/off switch.
class Toggle extends Button:
	signal picked(value: Variant)
	var _knob := 0.0
	var _tween: Tween

	func _init() -> void:
		toggle_mode = true
		custom_minimum_size = Vector2(46, 26)
		size_flags_vertical = SIZE_SHRINK_CENTER
		for state in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
			add_theme_stylebox_override(state, StyleBoxEmpty.new())
		toggled.connect(func(on: bool) -> void:
			_slide(on)
			picked.emit(on))
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)

	func show_value(value: Variant) -> void:
		if button_pressed != bool(value) or not is_inside_tree():
			set_pressed_no_signal(bool(value))
			_slide(bool(value))

	func _slide(on: bool) -> void:
		if _tween:
			_tween.kill()
		if not is_visible_in_tree():
			_knob = float(on)
			queue_redraw()
			return
		_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_tween.tween_method(func(v: float) -> void:
			_knob = v
			queue_redraw(), _knob, float(on), 0.14)

	func _draw() -> void:
		var track := StyleBoxFlat.new()
		track.set_corner_radius_all(13)
		track.bg_color = Color(1, 1, 1, 0.24 if is_hovered() else 0.17).lerp(Style.ACCENT, _knob)
		if disabled:
			track.bg_color = Color(1, 1, 1, 0.12)
		draw_style_box(track, Rect2(0, 0, 46, 26))
		draw_circle(Vector2(13.0 + 20.0 * _knob, 13.0), 9.0, Color(1.0, 0.98, 0.95, 0.5 if disabled else 1.0), true, -1.0, true)


## Picks one of a few values: click an arrow, or use left and right.
class Stepper extends Control:
	signal picked(value: Variant)
	var values: Array = []
	var names: PackedStringArray = []
	var index := -1
	var fallback := "" # shown when the value is not one of the options
	var disabled := false:
		set(on):
			disabled = on
			focus_mode = FOCUS_NONE if on else FOCUS_ALL
			queue_redraw()
	var _hover := 0 # -1 left arrow, 1 right arrow

	func _init(options: Array = []) -> void: # [[value, name], ...]
		for option in options:
			values.append(option[0])
			names.append(option[1])
		focus_mode = FOCUS_ALL
		custom_minimum_size = Vector2(216, 32)
		size_flags_vertical = SIZE_SHRINK_CENTER
		mouse_filter = MOUSE_FILTER_PASS
		mouse_exited.connect(func() -> void:
			_hover = 0
			queue_redraw())

	func show_value(value: Variant) -> void:
		var found := -1
		for i in values.size():
			if typeof(values[i]) == typeof(value) and values[i] == value or \
					(values[i] is int and value is float and is_equal_approx(values[i], value)):
				found = i
		if found == -1:
			fallback = str(value)
		index = found
		queue_redraw()

	func _move(by: int, wrap := false) -> void:
		var next := index + by
		next = posmod(next, values.size()) if wrap else clampi(next, 0, values.size() - 1)
		if next != index:
			index = next
			queue_redraw()
			picked.emit(values[index])

	func _gui_input(event: InputEvent) -> void:
		if disabled:
			return
		if event is InputEventMouseMotion:
			var side := -1 if event.position.x < 36.0 else (1 if event.position.x > size.x - 36.0 else 0)
			if side != _hover:
				_hover = side
				queue_redraw()
		elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_move(-1 if event.position.x < 36.0 else 1, event.position.x >= 36.0 and event.position.x <= size.x - 36.0)
			accept_event()
		elif event.is_action_pressed("ui_left", true):
			_move(-1)
			accept_event()
		elif event.is_action_pressed("ui_right", true):
			_move(1)
			accept_event()
		elif event.is_action_pressed("ui_accept"):
			_move(1, true)
			accept_event()

	func _draw() -> void:
		var box := StyleBoxFlat.new()
		box.set_corner_radius_all(9)
		box.bg_color = Color(1, 1, 1, 0.05 if disabled else 0.09)
		draw_style_box(box, Rect2(Vector2.ZERO, size))
		var shade := 0.4 if disabled else 1.0
		for side: int in [-1, 1]:
			var can := not disabled and (index > 0 if side < 0 else index < values.size() - 1)
			var x := 18.0 if side < 0 else size.x - 18.0
			var color := Style.ACCENT if _hover == side and can else Color(Style.TEXT, 0.85 if can else 0.2)
			draw_polyline(PackedVector2Array([Vector2(x - side * 2.5, size.y * 0.5 - 5), Vector2(x + side * 2.5, size.y * 0.5), Vector2(x - side * 2.5, size.y * 0.5 + 5)]), color, 2.0, true)
		var text := names[index] if index >= 0 else fallback
		var bold := Style.font(600)
		draw_string(bold, Vector2(32, size.y * 0.5 + 3), text, HORIZONTAL_ALIGNMENT_CENTER, size.x - 64, 14, Color(Style.TEXT, shade))
		var gap := minf(14.0, (size.x - 72.0) / values.size())
		var start := size.x * 0.5 - gap * (values.size() - 1) * 0.5
		for i in values.size():
			var on := i == index
			draw_line(Vector2(start + gap * i - gap * 0.32, size.y - 5), Vector2(start + gap * i + gap * 0.32, size.y - 5),
					Color(Style.ACCENT, shade) if on else Color(1, 1, 1, 0.2 * shade), 2.0, true)


## Slider with its value written beside it. Applies shortly after the last movement,
## because some settings are expensive to change.
class ValueSlider extends HBoxContainer:
	signal picked(value: Variant)
	var slider := HSlider.new()
	var format: Callable
	var disabled := false:
		set(on):
			disabled = on
			slider.editable = not on
			slider.focus_mode = FOCUS_NONE if on else FOCUS_ALL
	var _text := Style.label("", 14, Style.TEXT, 600)
	var _delay := Timer.new()

	func _init(low := 0.0, high := 1.0, step := 0.1, text_format := Callable(), wait := 0.2) -> void:
		format = text_format
		custom_minimum_size = Vector2(216, 32)
		size_flags_vertical = SIZE_SHRINK_CENTER
		mouse_filter = MOUSE_FILTER_PASS
		add_theme_constant_override("separation", 10)
		slider.min_value = low
		slider.max_value = high
		slider.step = step
		slider.scrollable = false
		slider.mouse_filter = MOUSE_FILTER_PASS
		slider.size_flags_horizontal = SIZE_EXPAND_FILL
		slider.size_flags_vertical = SIZE_SHRINK_CENTER
		slider.value_changed.connect(func(_v: float) -> void:
			_write()
			_delay.start())
		add_child(slider)
		_text.custom_minimum_size.x = 54
		_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_text.size_flags_vertical = SIZE_SHRINK_CENTER
		add_child(_text)
		_delay.one_shot = true
		_delay.wait_time = wait
		_delay.timeout.connect(func() -> void: picked.emit(slider.value))
		add_child(_delay)

	func show_value(value: Variant) -> void:
		if _delay.is_inside_tree() and not _delay.is_stopped():
			return # still being dragged
		slider.set_value_no_signal(float(value))
		_write()

	func _write() -> void:
		_text.text = format.call(slider.value) if format.is_valid() else str(slider.value)
