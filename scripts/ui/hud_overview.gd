extends PanelContainer
## The keys of the view from above and the floor that is looked at, at the left above the lower edge. Only there while
## building_overview.gd is on, and never over the list of all keys.

const Style = preload("res://scripts/ui/hud_style.gd")
const Keys = preload("res://scripts/core/keys.gd")
const Menu = preload("res://scripts/ui/pages/hud_menu.gd")
const EDGE := 18.0

var _overview: Node3D
var _hud: Node
var _floor: Label
var _rows: GridContainer


func setup(overview: Node3D, hud: Node) -> void:
	_overview = overview
	_hud = hud


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	visible = false
	add_theme_stylebox_override("panel", Style.panel(Style.INK, 12, Style.EDGE, Vector2(12, 9)))
	var column := VBoxContainer.new()
	column.mouse_filter = MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 6)
	add_child(column)
	_floor = Style.label("", Style.BODY, Style.ACCENT, 700)
	column.add_child(_floor)
	_rows = GridContainer.new()
	_rows.mouse_filter = MOUSE_FILTER_IGNORE
	_rows.columns = 2
	_rows.add_theme_constant_override("h_separation", 12)
	_rows.add_theme_constant_override("v_separation", 4)
	column.add_child(_rows)
	_overview.changed.connect(refresh)


func refresh() -> void:
	visible = _overview.on
	if not visible:
		return
	_floor.text = "Ground floor" if _overview.level == 0 else "Floor %d" % (_overview.level + 1)
	for child in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	for entry: Array in [[[Keys.glyph("jump"), Keys.glyph("sprint")], "Floor up, down"],
			[[Keys.glyph("move_forward"), Keys.glyph("move_left"), Keys.glyph("move_back"), Keys.glyph("move_right")], "Move, or the mouse"],
			[["Ctrl", "+", "mouse_move"], "Turn"], [["Ctrl", "+", "mouse_wheel"], "Zoom"], [[Keys.glyph("build_view")], "Back"]]:
		_rows.add_child(Menu.key_row(entry[0]))
		_rows.add_child(Style.label(entry[1], 14))
	size = Vector2.ZERO
	place(Vector2.ZERO)


func place(_area: Vector2) -> void:
	_follow.call_deferred()


func _process(_delta: float) -> void:
	if visible:
		_follow()


## In the corner, and above the bars where it reaches them.
func _follow() -> void:
	modulate.a = 0.0 if _hud._help_open else 1.0
	var need := get_combined_minimum_size()
	var bottom: float = _hud._root.size.y - EDGE + 8.0
	if EDGE + need.x > _hud._hotbar.position.x - 8.0:
		bottom = minf(bottom, _hud._health.position.y - 38.0) # what meals do stands on the bars
	var to := Vector2(EDGE, bottom - 8.0 - need.y).round()
	if position != to:
		position = to
