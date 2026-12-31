extends "res://scripts/ui/hud_frame.gd"
## The journal: one of the main pages, with a chip for each of its parts. Each part is a script in scripts/ui/journal/, made
## when it is first opened. Those with a fact open when that fact is known.

const PAGES := [["story", "Story", ""], ["islands", "Islands", ""], ["resonance", "Resonance", "journal"], ["research", "Research", "journal"], ["sky", "Sky", "journal"], ["companions", "Companions", "journal"], ["energy", "Energy", "tech sparks"], ["records", "Records", ""], ["tips", "Tips", ""]]

var _main: Node
var _progress: Node
var _pages := {}
var _tabs := {}
var _tab := "story"
var _body: Control
var _dirty := false
var _wait := 0.0


func setup(main: Node) -> void:
	_main = main
	_progress = main.progress


func _ready() -> void:
	build_page("journal")
	var all := column(14)
	body.add_child(all)
	var chips := row(8)
	all.add_child(chips)
	for entry: Array in PAGES:
		var chip := Style.chip(entry[1], show_page.bind(entry[0]))
		chips.add_child(chip)
		_tabs[entry[0]] = chip
	_body = MarginContainer.new()
	_body.size_flags_vertical = SIZE_EXPAND_FILL
	all.add_child(_body)
	_progress.changed.connect(func() -> void: _dirty = true)
	_main.building.inventory_changed.connect(func() -> void: _dirty = true)


func open(tab := "") -> void:
	show_page(tab if tab != "" else _tab)
	appear()


func close() -> void:
	vanish()


func show_page(id: String) -> void:
	_tab = id
	for page: Array in PAGES:
		var locked: bool = page[2] != "" and not _progress.has(page[2])
		_tabs[page[0]].disabled = locked
		_tabs[page[0]].tooltip_text = ("Repair the spire first" if page[2] == "journal" else "Research First Sparks first") if locked else ""
		_tabs[page[0]].set_pressed_no_signal(page[0] == id)
		if locked and page[0] == id:
			show_page("story")
			return
	if not _pages.has(id):
		var page: Control = load("res://scripts/ui/journal/%s.gd" % id).new()
		page.setup(_main, self)
		_body.add_child(page)
		_pages[id] = page
	for other: String in _pages:
		_pages[other].visible = other == id
	refresh()


func refresh() -> void:
	_dirty = false
	note.text = "%d knowledge" % _progress.knowledge
	if _main.get("levels"):
		note.text = "Level %d  ·  %s" % [_main.levels.level, note.text]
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
