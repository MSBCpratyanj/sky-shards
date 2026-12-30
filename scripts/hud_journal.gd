extends Control
## The journal: one large page with tabs. Each tab is a script in scripts/journal/, made when it is
## first opened. Tabs with a fact open when that fact is known.

signal closed

const Style = preload("res://scripts/hud_style.gd")
const SIZE := Vector2(1120, 636)
const PAGES := [["story", "Story", ""], ["islands", "Islands", ""], ["resonance", "Resonance", "journal"], ["research", "Research", "journal"], ["sky", "Sky", "journal"], ["companions", "Companions", "journal"], ["energy", "Energy", "tech sparks"], ["records", "Records", ""]]

var _main: Node
var _progress: Node
var _pages := {}
var _tabs := {}
var _tab := "story"
var _body: Control
var _title: Label
var _tween: Tween
var _dirty := false
var _wait := 0.0


func setup(main: Node) -> void:
	_main = main
	_progress = main.progress


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	visible = false
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.03, 0.07, 0.5)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	shade.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			closed.emit())
	var centre := CenterContainer.new()
	centre.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(centre)
	centre.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = SIZE
	panel.add_theme_stylebox_override("panel", Style.panel(Style.INK_SOLID, 18, Style.EDGE, Vector2(20, 16)))
	centre.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	panel.add_child(column)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	column.add_child(top)
	for entry: Array in PAGES:
		var button := Button.new()
		button.text = entry[1]
		button.focus_mode = FOCUS_NONE
		button.toggle_mode = true
		button.pressed.connect(show_page.bind(entry[0]))
		top.add_child(button)
		_tabs[entry[0]] = button
	_title = Style.label("", Style.BODY, Style.MUTED)
	_title.size_flags_horizontal = SIZE_EXPAND_FILL
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top.add_child(_title)
	_body = MarginContainer.new()
	_body.size_flags_vertical = SIZE_EXPAND_FILL
	column.add_child(_body)
	_progress.changed.connect(func() -> void: _dirty = true)
	_main.building.inventory_changed.connect(func() -> void: _dirty = true)


func open(tab := "") -> void:
	show_page(tab if tab != "" else _tab)
	visible = true
	_fade(1.0)


func close() -> void:
	_fade(0.0)
	_tween.tween_callback(hide)


func _fade(to: float) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", to, 0.12)


func show_page(id: String) -> void:
	_tab = id
	for page: Array in PAGES:
		var locked: bool = page[2] != "" and not _progress.has(page[2])
		_tabs[page[0]].disabled = locked
		_tabs[page[0]].modulate.a = 0.4 if locked else 1.0
		_tabs[page[0]].tooltip_text = ("Repair the spire first" if page[2] == "journal" else "Research First Sparks first") if locked else ""
		_tabs[page[0]].set_pressed_no_signal(page[0] == id)
		if locked and page[0] == id:
			show_page("story")
			return
	if not _pages.has(id):
		var page: Control = load("res://scripts/journal/%s.gd" % id).new()
		page.setup(_main, self)
		_body.add_child(page)
		_pages[id] = page
	for other: String in _pages:
		_pages[other].visible = other == id
	refresh()


func refresh() -> void:
	_dirty = false
	_title.text = "%d knowledge" % _progress.knowledge
	if _main.get("levels"):
		_title.text = "Level %d  ·  %s" % [_main.levels.level, _title.text]
	# How many things can be unlocked now stands on the tab.
	var choice: int = _progress.within_reach().size() if _progress.has("journal") else 0
	_tabs["research"].text = "Research" + (" (%d)" % choice if choice > 0 else "")
	_pages[_tab].refresh()


func _process(delta: float) -> void:
	if not visible:
		return
	_wait -= delta
	if _dirty and _wait <= 0.0:
		_wait = 0.25
		refresh()
	elif _wait <= 0.0:
		_wait = 0.5
		_pages[_tab].tick()
