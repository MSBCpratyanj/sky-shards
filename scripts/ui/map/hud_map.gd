extends Control
## The map: the whole sky with its islands, and with the wheel down to the single tree. North is up, and north is -z.
## atlas.gd knows the places, pins and what has been seen; map_picture.gd paints each island. This page only moves the
## view, draws the marks above the islands and has the cards for places and pins.
##
## The view is _focus (the place of the world in the middle) and _spread (metres for each point of the screen). Both glide
## to their goals; because they do it at the same pace, the place under the mouse stays under it while zooming.

signal closed

const Style = preload("res://scripts/ui/hud_style.gd")
const Widgets = preload("res://scripts/ui/hud_widgets.gd")
const Keys = preload("res://scripts/core/keys.gd")
const Props = preload("res://scripts/world/world_props.gd")
const Picture = preload("res://scripts/ui/map/map_picture.gd")
const Icons = preload("res://scripts/ui/map/map_icons.gd")

const CLOSEST := 0.16 ## metres for each point
const REACH := 1020.0 ## metres around home that are on the map
const FAR := 3.0 ## metres for each point from which on only the outer sky has names
const BELOW := 110.0 ## points that the buttons and names need
const CROWD := 27.0 ## points between two marks, nearer ones hide each other
const ROUTE := 690.0 ## where the islands drift, see data/islands.json
const STEP := 1.22 ## of the wheel
const GLIDE := 13.0
const DRAG := 6.0 ## points that the mouse may move during a click
const NEAR := 18.0 ## points around a mark in which it is touched
const CARD := Vector2(286, 0)
const LEGEND := { "place": "map_spire", "quest": "map_quest", "tower": "map_tower", "building": "map_bench", "friend": "paw", "bag": "map_bag", "pin": "map_pin_flag" }

var _atlas: Node
var _sky: ColorRect
var _world: Node2D ## in metres
var _plots: Node2D ## what the player has built
var _above: Control ## marks and names, in points
var _pictures := {} ## island -> Picture
var _focus := Vector2.ZERO
var _spread := 1.0
var _to_focus := Vector2.ZERO
var _to_spread := 1.0
var _crowded := {} ## keys of marks that have no room now
var _placed := false ## it was open before and keeps its zoom
var _marks: Array[Dictionary] = []
var _hover := {} ## the place under the mouse
var _pressed := Vector2.INF
var _dragged := false
var _mouse := Vector2.INF ## where it is, if it is above the map and not above a card or a button
var _wait := 0.0
var _parts := -1
var _far := false ## with the outer sky
var _time := 0.0
var _tween: Tween
var _title: Label
var _news: Label
var _counts := {} ## kind -> Label
var _switches := {} ## kind -> Toggle
var _tip: PanelContainer
var _tip_title: Label
var _tip_text: Label
var _card: PanelContainer
var _card_key := ""
var _edit: LineEdit
var _symbol := 0 ## of the next pin
var _still: LineEdit ## has the focus while no name is typed, see _stand_still()


func setup(atlas: Node) -> void:
	_atlas = atlas


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	visible = false
	clip_contents = true
	mouse_filter = MOUSE_FILTER_STOP
	_sky = ColorRect.new()
	_sky.mouse_filter = MOUSE_FILTER_IGNORE
	var air := ShaderMaterial.new()
	air.shader = preload("res://shaders/ui/map_sky.gdshader")
	air.set_shader_parameter("noise_map", Props.macro_texture())
	_sky.material = air
	add_child(_sky)
	_sky.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_world = Node2D.new()
	add_child(_world)
	for id: String in _atlas.main.discovery.places():
		var picture := Picture.new()
		picture.setup(_atlas, id)
		_world.add_child(picture)
		_pictures[id] = picture
	_plots = Node2D.new()
	_plots.draw.connect(_draw_plots)
	_world.add_child(_plots)
	_above = Control.new()
	_above.mouse_filter = MOUSE_FILTER_IGNORE
	_above.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_above.draw.connect(_draw_above)
	add_child(_above)
	_above.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_still = LineEdit.new()
	_still.editable = false
	_still.modulate.a = 0.0
	_still.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_still)
	Picture.warm()
	_warm_up()
	_build_panels()
	_build_tip()
	resized.connect(_keep_inside)
	mouse_exited.connect(func() -> void: _mouse = Vector2.INF)


## Draws each shader once in a tiny picture while the game loads: OpenGL would otherwise prepare them at the first opening,
## which took more than half a second.
func _warm_up() -> void:
	var port := SubViewport.new()
	port.size = Vector2i(8, 8)
	port.disable_3d = true
	port.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(port)
	for shader: Shader in [_sky.material.shader] + Picture.SHADERS.values():
		var spot := ColorRect.new()
		spot.size = Vector2(8, 8)
		spot.material = ShaderMaterial.new()
		spot.material.shader = shader
		port.add_child(spot)
	get_tree().create_timer(5.0).timeout.connect(port.queue_free)


# --- Panels -----------------------------------------------------------------

func _build_panels() -> void:
	var head := _panel(Vector2(18, 12))
	head.mouse_filter = MOUSE_FILTER_IGNORE
	head.position = Vector2(18, 18)
	var top := HBoxContainer.new()
	top.mouse_filter = MOUSE_FILTER_IGNORE
	top.add_theme_constant_override("separation", 12)
	head.add_child(top)
	top.add_child(Style.picture(Style.emblem(), 44.0))
	var texts := _column(top, 1)
	_title = Style.label("", Style.TITLE, Style.TEXT, 700)
	texts.add_child(_title)
	_news = Style.label("", Style.BODY, Style.MUTED)
	texts.add_child(_news)

	var side := _panel(Vector2(14, 11))
	var rows := _column(side, 5)
	var first := HBoxContainer.new()
	rows.add_child(first)
	var show := Style.label("Show", Style.BODY, Style.ACCENT, 700)
	show.size_flags_horizontal = SIZE_EXPAND_FILL
	first.add_child(show)
	first.add_child(Style.cross_button(closed.emit))
	for kind: String in _atlas.KINDS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 9)
		rows.add_child(row)
		row.add_child(Style.picture(Style.resource_icon(LEGEND[kind]), 22.0))
		var label := Style.label(_atlas.KINDS[kind], Style.BODY)
		label.size_flags_horizontal = SIZE_EXPAND_FILL
		label.custom_minimum_size.x = 112
		row.add_child(label)
		var count := Style.label("", Style.SMALL, Style.MUTED, 600)
		row.add_child(count)
		_counts[kind] = count
		var switch := Widgets.Toggle.new()
		switch.focus_mode = FOCUS_NONE
		switch.picked.connect(func(on: bool) -> void:
			_atlas.show_kind(kind, on)
			_look())
		row.add_child(switch)
		_switches[kind] = switch
	side.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT, PRESET_MODE_MINSIZE, 18)
	side.grow_horizontal = GROW_DIRECTION_BEGIN

	var tools := HBoxContainer.new()
	tools.add_theme_constant_override("separation", 8)
	add_child(tools)
	for entry: Array in [["map_all", "Whole sky", show_all], ["map_centre", "To me", centre], ["", "-", zoom.bind(1.0 / STEP / STEP)], ["", "+", zoom.bind(STEP * STEP)]]:
		var button := Button.new()
		button.focus_mode = FOCUS_NONE
		button.text = entry[1]
		button.custom_minimum_size = Vector2(42, 40)
		var back := Style.panel(Style.INK_SOLID, 10, Style.EDGE, Vector2(12, 6))
		button.add_theme_stylebox_override("normal", back)
		var bright: StyleBoxFlat = back.duplicate()
		bright.bg_color = Style.HOT
		button.add_theme_stylebox_override("hover", bright)
		if entry[0] != "":
			button.icon = Style.resource_icon(entry[0])
			button.add_theme_constant_override("icon_max_width", 20)
			button.add_theme_constant_override("h_separation", 8)
		button.pressed.connect(entry[2])
		tools.add_child(button)
	tools.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT, PRESET_MODE_MINSIZE, 18)
	tools.grow_horizontal = GROW_DIRECTION_BEGIN
	tools.grow_vertical = GROW_DIRECTION_BEGIN

	var hints := _panel(Vector2(12, 6))
	hints.mouse_filter = MOUSE_FILTER_IGNORE
	hints.name = "Hints"
	hints.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM, PRESET_MODE_MINSIZE, 18)
	hints.grow_horizontal = GROW_DIRECTION_BOTH
	hints.grow_vertical = GROW_DIRECTION_BEGIN


func _fill_hints() -> void:
	var hints: Control = get_node("Hints")
	_empty(hints)
	var line := HBoxContainer.new()
	line.mouse_filter = MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation", 7)
	hints.add_child(line)
	for entry: Array in [["mouse_left", "Set a pin, drag"], ["mouse_wheel", "Zoom"], ["Space", "To me"], [Keys.glyph("map"), "Close"]]:
		if line.get_child_count() > 0:
			var gap := Control.new()
			gap.custom_minimum_size.x = 5
			line.add_child(gap)
		line.add_child(Style.glyph(entry[0], 20.0))
		line.add_child(Style.label(entry[1], 14))


## The outer sky is only on the map once the player knows that it is there.
func _reach() -> float:
	if not _far:
		return REACH
	var most := REACH
	for isle: Node3D in _atlas.main.outer.isles():
		most = maxf(most, Vector2(isle.position.x, isle.position.z).length() + isle.radius * 1.4)
	return most


func _is_far(id: String) -> bool:
	return id != "home" and _atlas.island(id).outer


## The islands that are on the map now.
func _shown_islands() -> Array:
	return _pictures.keys().filter(func(id: String) -> bool: return _far or not _is_far(id))


func _panel(pad: Vector2) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Style.panel(Color(Style.INK_SOLID, 0.86), 14, Style.EDGE, pad))
	add_child(panel)
	return panel


func _column(parent: Control, gap: int) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.mouse_filter = MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", gap)
	parent.add_child(column)
	return column


func _empty(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()


# --- Opening ----------------------------------------------------------------

func open() -> void:
	_far = _atlas.far_sky()
	_fill_hints()
	for kind: String in _switches:
		_switches[kind].show_value(not kind in _atlas.hidden)
	var here := _player()
	if not _placed:
		_placed = true
		var spot: Array = _atlas.on_island(_atlas.main.player.global_position)
		_spread = (_atlas.land(spot[0]).radius if spot[0] != "" else 180.0) * 2.35 / maxf(size.y, 100.0)
		_to_spread = _spread
	_to_focus = here
	_focus = here
	_keep_inside()
	_focus = _to_focus
	for id: String in _shown_islands():
		_pictures[id].start()
	_parts = -1
	_look()
	_refresh_pictures(true)
	visible = true
	_fade(1.0)
	_tween.tween_callback(_rest.bind(true))
	_move_view()


func close() -> void:
	close_card()
	_still.release_focus()
	_hover = {}
	_mouse = Vector2.INF
	_dragged = false
	_tip.visible = false
	_pressed = Vector2.INF
	_rest(false)
	_fade(0.0)
	_tween.tween_callback(hide)


## Nothing of the world is seen behind the open map, so it need not be drawn.
func _rest(on: bool) -> void:
	get_viewport().disable_3d = on


func _exit_tree() -> void:
	_rest(false)


func _fade(to: float) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", to, 0.12)


func _refresh_pictures(all := false) -> void:
	var loose := {}
	for body: Node3D in get_tree().get_nodes_in_group("harvestable") if all else []:
		if not body.has_meta("field"):
			var spot: Array = _atlas.on_island(body.global_position)
			if not loose.has(spot[0]):
				loose[spot[0]] = []
			loose[spot[0]].append([body.get_meta("display_name"), spot[1]])
	for id: String in _pictures:
		if loose.has(id):
			_pictures[id].set_meta("loose", loose[id])
		_pictures[id].refresh(_pictures[id].get_meta("loose", []))


## What there is to show, twice per second.
func _look() -> void:
	_marks = _atlas.places()
	var counts := {}
	for mark in _marks:
		if mark["icon"] != "":
			counts[mark["kind"]] = int(counts.get(mark["kind"], 0)) + 1
	for kind: String in _counts:
		_counts[kind].text = str(counts[kind]) if counts.has(kind) else ""
	_marks = _marks.filter(func(mark: Dictionary) -> bool: return not mark["kind"] in _atlas.hidden or mark["key"] == _atlas.followed)
	var parts: int = _atlas.main.building.placed_parts().size()
	if parts != _parts:
		_parts = parts
		_plots.queue_redraw()
	_plots.visible = not "building" in _atlas.hidden
	_write_head()


## The island in the middle of the view, or how much of the sky is known.
func _write_head() -> void:
	var spot: Array = _atlas.on_island(Vector3(_focus.x, 0.0, _focus.y))
	var id: String = spot[0]
	if _far and _spread > FAR:
		var isles := _pictures.keys().filter(_is_far)
		_title.text = "The outer sky"
		_news.text = "%d of %d isles discovered, %d of %d gates awake" % [isles.filter(func(one: String) -> bool: return _atlas.discovered(one)).size(), isles.size(), isles.filter(func(one: String) -> bool: return _atlas.main.outer.gates.is_open(one)).size(), isles.size()]
	elif _spread > 0.95:
		var near := _pictures.keys().filter(func(one: String) -> bool: return not _is_far(one))
		var found: int = near.filter(func(one: String) -> bool: return _atlas.discovered(one)).size()
		_title.text = "The sky"
		_news.text = "%d of %d islands discovered" % [found, near.size()]
	elif id == "":
		_title.text = "Open sky"
		_news.text = "Between the islands"
	elif not _atlas.discovered(id):
		_title.text = "Unknown island"
		_news.text = "Look at it from high ground to discover it"
	else:
		var discovery: Node = _atlas.main.discovery
		_title.text = discovery.title(id)
		_news.text = "%d %% seen, %d of %d marker stones read" % [roundi(_atlas.explored(id) * 100.0), discovery.found(id), discovery.STONES]


func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	for id: String in _pictures: # one in each frame, as soon as its thread is ready
		var picture: Picture = _pictures[id]
		if not picture.done and picture.ready_to_finish():
			picture.finish()
			picture.refresh(picture.get_meta("loose", []))
			picture.modulate.a = 0.0
			picture.create_tween().tween_property(picture, "modulate:a", 1.0, 0.25)
			break
	_wait -= delta
	if _wait <= 0.0:
		_wait = 0.5
		_look()
		_refresh_pictures()
	elif _atlas.main.anchor and _atlas.main.anchor.island: # one is on its way
		var moving: Picture = _pictures[_atlas.main.anchor.island.info["id"]]
		moving.refresh(moving.get_meta("loose", []))
	var share := 1.0 - exp(-GLIDE * delta)
	_focus = _focus.lerp(_to_focus, share)
	_spread = lerpf(_spread, _to_spread, share)
	_move_view()
	_touch()
	_stand_still()


## The map hides the world, so nobody should walk or fly on behind it. player.gd and riding.gd hold still while a text
## field has the focus, so a hidden one gets it: on the ground and on a mount, but not to someone who falls or glides.
func _stand_still() -> void:
	var player: CharacterBody3D = _atlas.main.player
	var owner_ := get_viewport().gui_get_focus_owner()
	if owner_ == null and (player.is_on_floor() or player.mount != null):
		_still.grab_focus()


# --- The view ---------------------------------------------------------------

func _player() -> Vector2:
	var at: Vector3 = _atlas.main.player.global_position
	return Vector2(at.x, at.z)


func to_screen(at: Vector3) -> Vector2:
	return (Vector2(at.x, at.z) - _focus) / _spread + size * 0.5


## The place of the world (x, z) under a point of the page.
func to_world(point: Vector2) -> Vector2:
	return _focus + (point - size * 0.5) * _spread


func _widest() -> float:
	return _reach() * 2.0 / maxf(minf(size.x, size.y - BELOW), 100.0)


func _keep_inside() -> void:
	_to_spread = clampf(_to_spread, CLOSEST, _widest())
	_to_focus = _to_focus.limit_length(_reach())


func _move_view() -> void:
	_world.position = size * 0.5 - _focus / _spread
	_world.scale = Vector2.ONE / _spread
	_plots.modulate.a = smoothstep(0.75, 0.45, _spread)
	_sky.material.set_shader_parameter("area", size)
	_sky.material.set_shader_parameter("focus", _focus)
	_sky.material.set_shader_parameter("zoom", 1.0 / _spread)
	for id: String in _pictures:
		_pictures[id].set_pixel(_spread)
	_above.queue_redraw()


## Closer (more than 1) or further away, around a point of the page.
func zoom(factor: float, around := Vector2.INF) -> void:
	var point := around - size * 0.5 if around.is_finite() else Vector2.ZERO
	var under := _to_focus + point * _to_spread
	_to_spread = clampf(_to_spread / factor, CLOSEST, _widest())
	_to_focus = under - point * _to_spread
	_keep_inside()


## The player in the middle, near enough to see what is around.
func centre() -> void:
	_to_focus = _player()
	_to_spread = minf(_to_spread, 0.5)
	_keep_inside()


func show_all() -> void:
	_to_focus = Vector2(0.0, 24.0 * _widest()) # the hints are below
	_to_spread = _widest()


## Moves at once.
func jump(to: Vector2, spread: float) -> void:
	_to_focus = to
	_to_spread = spread
	_keep_inside()
	_focus = _to_focus
	_spread = _to_spread
	_move_view()


# --- Mouse and keys ---------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouse:
		_mouse = event.position
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			zoom(STEP, event.position)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			zoom(1.0 / STEP, event.position)
		elif event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			_pressed = event.position
			_dragged = false
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if _pressed.is_finite() and not _dragged:
				_click(event.position)
			_pressed = Vector2.INF
			_dragged = false
			mouse_default_cursor_shape = CURSOR_ARROW
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			close_card()
		accept_event()
	elif event is InputEventMouseMotion and _pressed.is_finite():
		if event.position.distance_to(_pressed) > DRAG:
			if not _dragged:
				_dragged = true
				event.relative = event.position - _pressed
				mouse_default_cursor_shape = CURSOR_DRAG
		if _dragged:
			close_card()
			_to_focus -= event.relative * _spread
			_keep_inside()
			_focus = _to_focus
			_move_view()


## Keys of this page. hud.gd has those that close it, but Esc and Enter close a card first.
func _input(event: InputEvent) -> void:
	if not visible or not event is InputEventKey or not event.pressed or event.echo:
		return
	var code: int = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
	if _card and code in [KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER]:
		close_card()
	elif _edit and _edit.has_focus():
		return
	elif code == KEY_SPACE:
		centre()
	elif code in [Keys.code("map"), Keys.code("use")]:
		_atlas.main.hud.close_page()
	else:
		return
	get_viewport().set_input_as_handled()


## What is under the mouse.
func _touch() -> void:
	var mouse := _mouse
	var before: String = _hover.get("key", "")
	_hover = {}
	if not _dragged and mouse.is_finite():
		_hover = mark_at(mouse)
	_tip.visible = not _hover.is_empty() and _hover["key"] != _card_key
	if not _tip.visible:
		return
	if _hover["key"] != before:
		_tip_title.text = _hover["title"]
	_tip_text.text = _about(_hover)
	_tip.reset_size()
	var at := mouse + Vector2(18, 16)
	if at.x + _tip.size.x > size.x - 8.0:
		at.x = mouse.x - _tip.size.x - 14.0
	if at.y + _tip.size.y > size.y - 8.0:
		at.y = mouse.y - _tip.size.y - 12.0
	_tip.position = at.round()


func _about(mark: Dictionary) -> String:
	var way: Vector3 = _atlas.where(mark) - _atlas.main.player.global_position
	var text := "%d m away" % roundi(way.length())
	if absf(way.y) > 8.0:
		text += ", %d m %s" % [roundi(absf(way.y)), "higher" if way.y > 0.0 else "lower"]
	return text if mark["about"] == "" else "%s\n%s" % [mark["about"], text]


## The place at a point of the page, {} for none.
func mark_at(point: Vector2) -> Dictionary:
	var best := {}
	var least := NEAR
	for mark in _marks:
		if _strength(mark) < 0.4 or _crowded.has(mark["key"]):
			continue
		var at := to_screen(_atlas.where(mark))
		if mark["kind"] == "pin":
			at.y -= 15.0 # its middle, not its tip
		var far := at.distance_to(point) - (3.0 if mark["kind"] == "pin" else 0.0)
		if far < least:
			least = far
			best = mark
	return best


func _click(point: Vector2) -> void:
	if _card:
		close_card()
		return
	var mark := mark_at(point)
	if not mark.is_empty():
		open_card(mark["key"])
		return
	var at := to_world(point)
	var number: int = _atlas.add_pin(Vector3(at.x, 0.0, at.y), _symbol)
	if number < 0:
		_atlas.main.building.message.emit("There is room for %d pins. Remove one first" % _atlas.MOST_PINS)
		return
	_look()
	open_card("pin %d" % number)
	_edit.grab_focus()


# --- Cards ------------------------------------------------------------------

func _build_tip() -> void:
	_tip = _panel(Vector2(12, 7))
	_tip.mouse_filter = MOUSE_FILTER_IGNORE
	var texts := _column(_tip, 0)
	_tip_title = Style.label("", 16, Style.TEXT, 700)
	texts.add_child(_tip_title)
	_tip_text = Style.label("", Style.SMALL, Style.MUTED)
	texts.add_child(_tip_text)
	_tip.visible = false


func open_card(key: String) -> void:
	close_card()
	var mark: Dictionary = _atlas.find(key)
	if mark.is_empty():
		return
	_card_key = key
	_card = _panel(Vector2(16, 13))
	_card.custom_minimum_size = CARD
	var column := _column(_card, 9)
	if mark["kind"] == "pin":
		_fill_pin(column, int(key.get_slice(" ", 1)))
	else:
		column.add_child(Style.label(mark["title"], Style.LARGE, Style.TEXT, 700))
		column.add_child(Style.label(_about(mark), Style.BODY, Style.MUTED))
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 8)
	column.add_child(line)
	var on: bool = _atlas.followed == key
	var go := _button("Stop following" if on else "Follow", not on)
	go.name = "Follow"
	go.size_flags_horizontal = SIZE_EXPAND_FILL
	go.pressed.connect(func() -> void:
		_atlas.follow("" if on else key)
		close_card()
		_look())
	line.add_child(go)
	var goal := "home" if key == "mark skygate" else key.trim_prefix("gate ")
	if goal != key and _atlas.main.outer.gates.is_open(goal):
		_add_travel(line, goal)
	if mark["kind"] == "pin":
		var away := _button("Remove", false)
		away.name = "Remove"
		away.pressed.connect(func() -> void:
			_atlas.remove_pin(int(key.get_slice(" ", 1)))
			close_card()
			_look())
		line.add_child(away)
	_card.reset_size()
	_place_card()


## Who stands at a gate that is awake can go to another one from the map.
func _add_travel(line: Control, id: String) -> void:
	var gates: Node3D = _atlas.main.outer.gates
	var from: Node3D = gates.near(_atlas.main.player.global_position)
	if from == null or gates.name_of(from) == id:
		return
	var away := _button("Go there", true)
	away.name = "Travel"
	away.pressed.connect(func() -> void:
		gates.from_gate = from
		closed.emit()
		gates.travel(id))
	line.add_child(away)


func _fill_pin(column: Control, number: int) -> void:
	var pin: Dictionary = _atlas.pin(number)
	_edit = LineEdit.new()
	_edit.text = pin["name"]
	_edit.placeholder_text = "Name of this pin"
	_edit.max_length = _atlas.LONGEST
	_edit.custom_minimum_size.y = 38
	var box := Style.panel(Color(1, 1, 1, 0.08), 9, Color(1, 1, 1, 0.16), Vector2(11, 6))
	box.shadow_size = 0
	var focus: StyleBoxFlat = box.duplicate()
	focus.border_color = Style.ACCENT
	_edit.add_theme_stylebox_override("normal", box)
	_edit.add_theme_stylebox_override("focus", focus)
	_edit.add_theme_font_override("font", Style.font(600))
	_edit.add_theme_font_size_override("font_size", 16)
	_edit.add_theme_color_override("font_color", Style.TEXT)
	_edit.text_changed.connect(func(text: String) -> void:
		_atlas.change_pin(number, pin["symbol"], text)
		_look())
	column.add_child(_edit)
	var line := HBoxContainer.new()
	line.name = "Symbols"
	line.add_theme_constant_override("separation", 4)
	column.add_child(line)
	var group := ButtonGroup.new()
	for i in Icons.PINS.size():
		var button := Button.new()
		button.toggle_mode = true
		button.button_group = group
		button.focus_mode = FOCUS_NONE
		button.custom_minimum_size = Vector2(39, 44)
		button.tooltip_text = Icons.PINS[i][1]
		var back := Style.panel(Color(1, 1, 1, 0.06), 9, Color(1, 1, 1, 0.10), Vector2(4, 4))
		back.shadow_size = 0
		var chosen: StyleBoxFlat = back.duplicate()
		chosen.bg_color = Color(Icons.PINS[i][2], 0.26)
		chosen.border_color = Icons.PINS[i][2]
		chosen.set_border_width_all(2)
		button.add_theme_stylebox_override("normal", back)
		button.add_theme_stylebox_override("pressed", chosen)
		button.add_theme_stylebox_override("hover_pressed", chosen)
		button.icon = Style.resource_icon(Icons.PINS[i][0])
		button.expand_icon = true
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.set_pressed_no_signal(i == pin["symbol"])
		button.pressed.connect(func() -> void:
			_symbol = i
			_atlas.change_pin(number, i, pin["name"])
			_look())
		line.add_child(button)


func _button(text: String, strong: bool) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = FOCUS_NONE
	button.custom_minimum_size.y = 38
	if strong:
		var back := Style.panel(Style.ACCENT, 9, Style.ACCENT, Vector2(16, 8))
		back.shadow_size = 0
		var bright: StyleBoxFlat = back.duplicate()
		bright.bg_color = Style.ACCENT.lightened(0.2)
		for state: Array in [["normal", back], ["hover", bright], ["pressed", bright]]:
			button.add_theme_stylebox_override(state[0], state[1])
		for state: String in ["font_color", "font_hover_color", "font_pressed_color"]:
			button.add_theme_color_override(state, Color(0.1, 0.07, 0.05))
	return button


func _place_card() -> void:
	var mark: Dictionary = _atlas.find(_card_key)
	if mark.is_empty():
		close_card()
		return
	var at := to_screen(_atlas.where(mark))
	var need := _card.get_combined_minimum_size()
	_card.size = need
	var where := at + Vector2(26, -need.y * 0.5 - 12.0)
	if where.x + need.x > size.x - 12.0:
		where.x = at.x - need.x - 26.0
	_card.position = where.clamp(Vector2(12, 12), (size - need - Vector2(12, 74)).max(Vector2(12, 12))).round()


func close_card() -> void:
	if _card:
		_card.queue_free()
		remove_child(_card)
	_card = null
	_edit = null
	_card_key = ""


# --- Drawing ----------------------------------------------------------------

## Foundations, floors and roofs from above, in metres.
func _draw_plots() -> void:
	var parts: Array[Node3D] = _atlas.main.building.placed_parts().filter(func(part: Node3D) -> bool:
		return _atlas.main.building.definition(part.get_meta("part")).get("slot", "") in ["base", "floor", "roof"])
	parts.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.global_position.y < b.global_position.y)
	for under: bool in [true, false]:
		for part in parts:
			var slot: String = _atlas.main.building.definition(part.get_meta("part"))["slot"]
			var stone: bool = part.get_meta("style", "wood") != "wood"
			var color := Color(0.80, 0.60, 0.40)
			if slot == "roof":
				color = Color(0.90, 0.46, 0.30) if not stone else Color(0.52, 0.56, 0.72)
			elif stone:
				color = Color(0.76, 0.75, 0.83)
			_plots.draw_set_transform(Vector2(part.global_position.x, part.global_position.z), -part.global_basis.get_euler().y)
			if under:
				_plots.draw_rect(Rect2(-2.0, -2.0, 4.0, 4.0), Color(0.12, 0.10, 0.20, 0.85))
			else:
				_plots.draw_rect(Rect2(-1.52, -1.52, 3.04, 3.04), color)
				_plots.draw_line(Vector2(-1.5, 0.0), Vector2(1.5, 0.0), color.darkened(0.16), 0.25)
	_plots.draw_set_transform(Vector2.ZERO)


## How clearly a mark is shown: small things only from close by.
func _strength(mark: Dictionary) -> float:
	if mark["key"] == _atlas.followed or mark["kind"] in ["pin", "quest", "bag"]:
		return 1.0
	if mark["icon"] == "":
		return smoothstep(0.80, 0.55, _spread)
	if mark["kind"] in ["friend", "building"]:
		return smoothstep(1.15, 0.85, _spread)
	return 1.0


func _draw_above() -> void:
	var middle := to_screen(Vector3.ZERO)
	var line := Color(0.75, 0.85, 1.0, 0.13)
	var ring := ROUTE / _spread
	if ring < size.length() * 1.2: # the way on which the islands drift
		var dashes := 90
		for i in dashes:
			_above.draw_arc(middle, ring, TAU * i / dashes, TAU * (i + 0.5) / dashes, 4, line, 1.5, true)
	if _far and _spread > 1.2: # beyond it the isles of the outer sky
		var pale := Color(line, line.a * 0.7 * smoothstep(1.2, 2.4, _spread))
		for far: float in [float(_atlas.main.outer.rules["near"]) - 230.0, _reach() - 40.0]:
			_above.draw_arc(middle, far / _spread, 0.0, TAU, 160, pale, 1.5, true)
	for id: String in _pictures:
		_draw_name(id)
	_draw_way()
	_make_room()
	for pin: bool in [false, true]:
		for mark in _marks:
			if (mark["kind"] == "pin") == pin and not _crowded.has(mark["key"]):
				_draw_mark(mark)
	_draw_player()
	if not _hover.is_empty():
		_draw_mark(_hover)
	_draw_rose(Vector2(66.0, size.y - 70.0))
	_draw_scale(Vector2(132.0, size.y - 32.0))
	if _card:
		_place_card()


## Where marks would hide each other only the most important stays. Pins and bags always do, except from far away.
func _make_room() -> void:
	_crowded.clear()
	var close := _spread < 0.9
	var taken: Array[Vector2] = []
	var order := _marks.duplicate()
	order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _rank(a) < _rank(b))
	for mark: Dictionary in order:
		if mark["icon"] == "" or _strength(mark) < 0.4:
			continue
		var at := to_screen(_atlas.where(mark))
		if close and mark["kind"] == "pin":
			continue
		if mark["key"] != _atlas.followed and not (close and mark["kind"] == "quest") and taken.any(func(other: Vector2) -> bool: return other.distance_to(at) < CROWD):
			_crowded[mark["key"]] = true
		else:
			taken.append(at)


func _rank(mark: Dictionary) -> int:
	if mark["key"] == _atlas.followed:
		return 0
	return 1 if mark["key"] == "home" else ["bag", "quest", "pin", "place", "tower", "building", "friend"].find(mark["kind"]) + 2


func _draw_name(id: String) -> void:
	var clear := smoothstep(0.55, 0.85, _spread)
	var far := _is_far(id)
	if far and not _far:
		return
	if not far and id != "home":
		clear *= smoothstep(FAR * 1.5, FAR, _spread)
	if clear <= 0.0:
		return
	var land: Node3D = _atlas.land(id)
	var middle: Vector3 = _atlas.island(id).global_position
	var at := to_screen(Vector3(middle.x, 0.0, middle.z))
	var known: bool = _atlas.discovered(id)
	if not known:
		_text(at + Vector2(0, 16), "?", 46 if not far else 30, Color(Style.TEXT, 0.85 * clear), 700)
		return
	var island: Node3D = _atlas.island(id)
	var low := (float(land.radius) + clampf(float(land.depth) * 0.42, 18.0, 46.0) * 0.9) / _spread
	if id != "home" and island.docked and middle.z < -60.0: # its name would lie on home
		low = -float(land.radius) / _spread - 44.0
	_text(at + Vector2(0, low + 16.0), _atlas.main.discovery.title(id), 19, Color(Style.TEXT, clear), 700)
	var note := "%d %% seen" % roundi(_seen(id) * 100.0)
	if far:
		note = "Level %d to %d, %s" % [island.info["level"][0], island.info["level"][1], note]
	elif id != "home":
		note = ("Docked, " if island.docked else ("On its way, " if _atlas.main.anchor and _atlas.main.anchor.is_pulling(island) else "Drifting, ")) + note
	_text(at + Vector2(0, low + 33.0), note, 13, Color(Style.MUTED, clear), 600)


var _shares := {} # island -> [version, how much of it has been seen]

func _seen(id: String) -> float:
	if not _shares.has(id) or _shares[id][0] != _atlas.version(id):
		_shares[id] = [_atlas.version(id), _atlas.explored(id)]
	return _shares[id][1]


## Centred on a point, with a dark edge.
func _text(at: Vector2, text: String, tall: int, color: Color, weight := 600) -> void:
	var font := Style.font(weight)
	var from := (at - Vector2(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, tall).x * 0.5, 0.0)).round()
	_above.draw_string_outline(font, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, tall, 7, Color(0.035, 0.05, 0.12, 0.80 * color.a))
	_above.draw_string(font, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, tall, color)


func _draw_mark(mark: Dictionary) -> void:
	var clear := _strength(mark)
	if clear <= 0.02:
		return
	var at := to_screen(_atlas.where(mark))
	if at.x < -40.0 or at.y < -40.0 or at.x > size.x + 40.0 or at.y > size.y + 50.0:
		return
	var followed: bool = mark["key"] == _atlas.followed
	var on: bool = mark["key"] == _hover.get("key", "") or mark["key"] == _card_key
	var large := 1.18 if on else 1.0
	var tint := Color(1, 1, 1, clear)
	if followed:
		_above.draw_circle(at, 25.0, Color(mark["color"], 0.24), true, -1.0, true)
		_above.draw_arc(at, 25.0, 0.0, TAU, 48, Color(0.04, 0.05, 0.12, 0.65), 4.5, true)
		_above.draw_arc(at, 25.0, 0.0, TAU, 48, mark["color"], 2.2, true)
		var beat := fposmod(_time * 0.8, 1.0)
		_above.draw_arc(at, 25.0 + 16.0 * beat, 0.0, TAU, 40, Color(mark["color"], 0.8 * (1.0 - beat)), 2.5, true)
	if mark["icon"] == "": # only a name on the ground
		_above.draw_circle(at, 3.0 * large, Color(0.05, 0.07, 0.16, 0.7 * clear), true, -1.0, true)
		_above.draw_circle(at, 1.8 * large, Color(Style.TEXT, clear), true, -1.0, true)
		var beside := _marks.any(func(other: Dictionary) -> bool: return other["kind"] == "pin" and absf(to_screen(_atlas.where(other)).x - at.x) < 44.0 and absf(to_screen(_atlas.where(other)).y - 12.0 - at.y) < 26.0)
		_text(at + Vector2(0, -46 if beside else -8), mark["title"], 14 if not on else 15, Color(Style.TEXT if not on else Style.ACCENT.lightened(0.3), 0.92 * clear), 600)
		return
	var icon := Icons.of(mark)
	if mark["kind"] == "pin":
		var tall := 36.0 * large * lerpf(1.0, 0.80, smoothstep(0.8, 1.6, _spread))
		_above.draw_texture_rect(icon, Rect2(at - Vector2(tall * 0.5, tall * Icons.TIP), Vector2(tall, tall)), false, tint)
		if mark["title"] != "" and _spread < 0.8 and _atlas.pins.any(func(pin: Dictionary) -> bool: return pin["name"] == mark["title"]):
			_text(at + Vector2(0, 15), mark["title"], 13, Style.TEXT, 600)
		return
	var wide := (30.0 if mark["kind"] in ["place", "quest", "bag"] else 25.0) * large * lerpf(1.0, 0.74, smoothstep(0.8, 1.6, _spread))
	if mark["kind"] == "quest":
		at.y -= 20.0 + 2.5 * sin(_time * 3.0) # above what it is about
		_above.draw_texture_rect(icon, Rect2(at - Vector2.ONE * wide * 0.5, Vector2.ONE * wide), false, tint)
		return
	_above.draw_circle(at + Vector2(1.0, 2.5), wide * 0.64, Color(0.02, 0.03, 0.08, 0.40 * clear), true, -1.0, true)
	_above.draw_circle(at, wide * 0.62, Color(0.085, 0.11, 0.20, 0.95 * clear), true, -1.0, true)
	_above.draw_arc(at, wide * 0.62, 0.0, TAU, 40, Color(mark["color"], clear), 2.0, true)
	var inner := wide * (0.92 if mark["face"] else 0.78)
	_above.draw_texture_rect(icon, Rect2(at - Vector2.ONE * inner * 0.5, Vector2.ONE * inner), false, tint)


## A dotted line from the player to what is followed.
func _draw_way() -> void:
	var mark: Dictionary = _atlas.target
	if mark.is_empty():
		return
	var from := to_screen(_atlas.main.player.global_position)
	var to := to_screen(_atlas.where(mark))
	var length := from.distance_to(to)
	if length < 40.0:
		return
	var way := (to - from) / length
	var s := 26.0 + fposmod(_time * 14.0, 13.0)
	while s < length - 14.0:
		var at := from + way * s
		if get_rect().grow(20.0).has_point(at):
			_above.draw_circle(at, 4.0, Color(0.04, 0.05, 0.12, 0.75), true, -1.0, true)
			_above.draw_circle(at, 2.6, Color(mark["color"], 1.0), true, -1.0, true)
		s += 13.0


## Where the player is, looks and faces.
func _draw_player() -> void:
	var player: Node3D = _atlas.main.player
	var at := to_screen(player.global_position)
	var camera: Camera3D = player.get_camera()
	var look := -camera.global_basis.z
	var turn := atan2(look.x, -look.z)
	var cone := PackedVector2Array([at])
	var colors := PackedColorArray([Color(Style.ACCENT.lightened(0.35), 0.42)])
	for i in 13:
		cone.append(at + Vector2.UP.rotated(turn + (i - 6) * 0.095) * 62.0)
		colors.append(Color(Style.ACCENT, 0.0))
	_above.draw_polygon(cone, colors)
	var body: Node3D = player.mount if player.mount else player._model
	var facing := -body.global_basis.z
	_above.draw_circle(at, 17.0, Color(Style.ACCENT, 0.20 + 0.08 * sin(_time * 3.2)), true, -1.0, true)
	_above.draw_set_transform(at, atan2(facing.x, -facing.z))
	_above.draw_texture_rect(Style.resource_icon("map_player"), Rect2(-13.0, -14.0, 26.0, 26.0), false)
	_above.draw_set_transform(Vector2.ZERO)


func _draw_rose(at: Vector2) -> void:
	_above.draw_circle(at, 36.0, Color(Style.INK_SOLID, 0.62), true, -1.0, true)
	_above.draw_arc(at, 36.0, 0.0, TAU, 60, Color(1, 1, 1, 0.16), 1.2, true)
	_above.draw_arc(at, 21.0, 0.0, TAU, 48, Color(1, 1, 1, 0.12), 1.0, true)
	for i in 8:
		var way := Vector2.UP.rotated(i * PI / 4.0)
		var long := 24.0 if i % 2 == 0 else 13.0
		var side := way.orthogonal() * (4.2 if i % 2 == 0 else 2.8)
		var foot := at + way * 4.5
		var color := Style.ACCENT if i == 0 else Color(0.88, 0.88, 0.94)
		_above.draw_colored_polygon(PackedVector2Array([at, foot + side, at + way * long]), color)
		_above.draw_colored_polygon(PackedVector2Array([at, foot - side, at + way * long]), color.darkened(0.42))
	for i in 4:
		_text(at + Vector2.UP.rotated(i * PI / 2.0) * 30.0 + Vector2(0, 4.5), ["N", "E", "S", "W"][i], 12, Style.ACCENT if i == 0 else Style.TEXT, 700)


## A line of a round number of metres.
func _draw_scale(at: Vector2) -> void:
	var metres := 1.0
	for step: float in [2.0, 5.0, 10.0, 20.0, 50.0, 100.0, 200.0, 500.0, 1000.0, 2000.0]:
		if step / _spread < 120.0:
			metres = step
	var wide := metres / _spread
	for look: Array in [[Color(0.04, 0.05, 0.12, 0.7), 5.0], [Color(Style.TEXT, 0.9), 2.0]]:
		_above.draw_polyline(PackedVector2Array([at + Vector2(0, -6), at, at + Vector2(wide, 0), at + Vector2(wide, -6)]), look[0], look[1])
	_text(at + Vector2(wide * 0.5, -9.0), "%d m" % roundi(metres), 13, Style.TEXT, 600)
