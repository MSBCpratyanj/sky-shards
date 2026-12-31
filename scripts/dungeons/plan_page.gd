extends Control
## The map page while one is in a dungeon: a plan of the halls that one has seen, instead of the islands.

const Style = preload("res://scripts/ui/hud_style.gd")
const Plan = preload("res://scripts/dungeons/plan.gd")

const NAMES := { "hall": "Entrance", "light": "Hall of light", "weights": "Hall of weights", "water": "Flooded hall", "leaps": "Chasm", "song": "Hall of chimes", "guards": "Hall of guards", "goal": "Great door", "court": "Court", "treasure": "Treasure", "secret": "Hidden chamber" }

const LARGEST := 9.0 ## pixels for a metre

var _run: Node
var _system: Node
var _known := {}
var _clock := 0.0


func setup(run: Node, system: Node) -> void:
	_run = run
	_system = system
	name = "DungeonPlan"
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP


func _process(delta: float) -> void:
	if is_instance_valid(_run) and _run.here >= 0:
		_known[_run.here] = true
	if is_visible_in_tree():
		_clock += delta
		queue_redraw()


## Cells that are drawn: where one was, and everything up to the last room that is solved.
func known() -> Dictionary:
	var list := _known.duplicate()
	var last := 0
	for cell: Dictionary in _run.plan["cells"]:
		if cell.has("number") and _run.is_solved(cell["number"]) or _known.has(cell["index"]):
			last = maxi(last, cell["index"])
	for i in last + 1:
		list[i] = true
	return list


func _draw() -> void:
	if not is_instance_valid(_run):
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.035, 0.045, 0.085))
	var cells: Array = _run.plan["cells"]
	var shown := known()
	var all: Rect2 = Plan.rect_of(cells[0])
	for cell: Dictionary in cells:
		if shown.has(cell["index"]): # as large as what is known allows
			all = all.merge(Plan.rect_of(cell))
	var room := Rect2(Vector2(60, 120), size - Vector2(120, 210))
	var scale_ := minf(minf(room.size.x / all.size.x, room.size.y / all.size.y), LARGEST)
	var middle := room.get_center()
	var put := func(p: Vector2) -> Vector2: return middle + (p - all.get_center()) * scale_
	var step := 10.0 * scale_
	for i in ceili(size.x / step): # squares of ten metres
		draw_line(Vector2(fmod(middle.x, step) + i * step, 0), Vector2(fmod(middle.x, step) + i * step, size.y), Color(Style.RIM, 0.13))
	for i in ceili(size.y / step):
		draw_line(Vector2(0, fmod(middle.y, step) + i * step), Vector2(size.x, fmod(middle.y, step) + i * step), Color(Style.RIM, 0.13))
	for cell: Dictionary in cells:
		_draw_cell(cell, shown, put, scale_)
		if cell.has("chamber") and _run.state["secrets"].has(cell["index"]):
			_draw_cell(cell["chamber"], { cell["chamber"]["index"]: true }, put, scale_)
	for cell: Dictionary in cells:
		if shown.has(cell["index"]) and NAMES.has(cell["kind"]):
			var at: Vector2 = put.call(Plan.rect_of(cell).get_center())
			var done: bool = cell.has("number") and _run.is_solved(cell["number"])
			at.y -= minf(26.0, Plan.rect_of(cell).size.y * scale_ * 0.25) # the player stands in the middle more often
			_words(at + Vector2(0, -4), NAMES[cell["kind"]], 15, Style.TEXT)
			if cell.has("number"):
				_words(at + Vector2(0, 15), "solved" if done else "not solved", 13, Style.SECOND if done else Style.MUTED)
	var player: Node3D = _run.main.player
	var spot := _run.to_local(player.global_position) as Vector3
	var here: Vector2 = put.call(Vector2(spot.x, spot.z))
	var facing: Vector3 = -player._model.global_basis.z
	draw_circle(here, 15.0, Color(Style.ACCENT, 0.2 + 0.08 * sin(_clock * 3.2)), true, -1.0, true)
	draw_set_transform(here, atan2(facing.x, -facing.z))
	draw_texture_rect(Style.resource_icon("map_player"), Rect2(-12, -13, 24, 24), false)
	draw_set_transform(Vector2.ZERO)
	_words(Vector2(size.x * 0.5, 58), _run.theme["sign"], 26, Style.TEXT)
	_words(Vector2(size.x * 0.5, 84), "Below %s · %d of %d halls solved" % [_system.main.discovery.title(_system.isle), int(_run.plan["rooms"]) - _run.left(), int(_run.plan["rooms"])], 15, Style.MUTED)


func _draw_cell(cell: Dictionary, shown: Dictionary, put: Callable, scale_: float) -> void:
	if not shown.has(cell["index"]):
		return
	var rect: Rect2 = Plan.rect_of(cell).grow(-0.6)
	var from: Vector2 = put.call(rect.position)
	var box := Rect2(from, rect.size * scale_)
	var done: bool = cell.has("number") and _run.is_solved(cell["number"])
	var fill := Color(0.13, 0.17, 0.27) if not done else Color(0.12, 0.25, 0.29)
	if cell["kind"] == "court":
		draw_circle(box.get_center(), box.size.x * 0.5, fill, true, -1.0, true)
		draw_arc(box.get_center(), box.size.x * 0.5, 0, TAU, 72, Style.RIM.lightened(0.2), 2.0, true)
		draw_arc(box.get_center(), box.size.x * 0.37, 0, TAU, 64, Color(Style.RIM, 0.7), 1.5, true)
	else:
		draw_rect(box, fill)
		draw_rect(box, Style.SECOND if done else Style.RIM.lightened(0.2), false, 2.0)
	if cell.has("number"): # its door
		var frame := Plan.frame_of(cell)
		var way: Vector3 = frame * Vector3(0, 0, cell["d"] + 1.0)
		var at: Vector2 = put.call(Vector2(way.x, way.z))
		draw_circle(at, 5.0, Style.SECOND if done else Style.DANGER, true, -1.0, true)


func _words(at: Vector2, text: String, big: int, color: Color) -> void:
	var font := Style.font(600)
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x
	draw_string_outline(font, at - Vector2(wide * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, big, 5, Color(0.02, 0.03, 0.07, 0.8))
	draw_string(font, at - Vector2(wide * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, big, color)
