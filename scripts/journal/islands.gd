extends "res://scripts/journal/page.gd"
## All islands with how far each has come.

const ABOUT := { "home": "Where the spire stands.", "grove": "Plants, and all that grows.", "quarry": "Stone, and those who cut it.", "marsh": "Water, and what it heals.", "hollow": "Crystals under the ground.", "storm": "Weather, and those who fly in it." }


func refresh() -> void:
	clear()
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	add_child(grid)
	for id: String in main.discovery.places():
		grid.add_child(framed(_card(id), Vector2(14, 12)))


func _card(id: String) -> Control:
	var discovery: Node = main.discovery
	var box := column(7)
	box.custom_minimum_size = Vector2(312, 232)
	var known: bool = progress.has("discovered " + id)
	var top := row()
	box.add_child(top)
	var title := text(discovery.title(id) if known else "Unknown island", Style.LARGE, Style.TEXT if known else Style.MUTED, 0.0, 700)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(title)
	if not known:
		box.add_child(text("Look around from high ground.", Style.BODY, Style.MUTED, 300))
		return box
	if id != "home":
		top.add_child(text(discovery.STAGES[discovery.stage(id)], Style.SMALL, Style.ACCENT, 0.0, 600))
	box.add_child(text(ABOUT.get(id, ""), Style.BODY, Style.MUTED, 300))
	_line(box, "Survey", progress.fact("survey " + id) / 100.0, "%d of %d stones" % [discovery.found(id), discovery.STONES])
	if id != "home":
		var marks := row(12)
		box.add_child(marks)
		for mark: Array in [["puzzle ", "Ruin opened"], ["fragment ", "Fragment"], ["docked ", "At home"]]:
			var on: bool = progress.has(mark[0] + id)
			marks.add_child(text(mark[1], Style.SMALL, Style.SECOND if on else Color(Style.MUTED, 0.45), 0.0, 600))
		var island_health: float = main.restoration.health(id)
		_line(box, "Health", island_health, "Restored" if progress.has("restored " + id) else "%d %%" % roundi(island_health * 100.0), Style.ACCENT)
		for aspect: String in main.restoration.aspects(id):
			var rule: Dictionary = main.restoration.rules["aspects"][aspect]
			_line(box, "   " + rule["name"], main.restoration.share(id, aspect), "", Color.html(rule["color"]))
	return box


func _line(box: Control, title: String, value: float, note: String, color := Style.SECOND) -> void:
	var line := row(8)
	box.add_child(line)
	line.add_child(text(title, Style.SMALL, Style.TEXT, 96))
	line.add_child(bar(value, color, 100))
	line.add_child(text(note, Style.SMALL, Style.MUTED))
