extends "res://scripts/journal/page.gd"
## All islands at the left, and how far the chosen one has come at the right.

const ABOUT := { "home": "Where the spire stands.", "grove": "Plants, and all that grows.", "quarry": "Stone, and those who cut it.", "marsh": "Water, and what it heals.", "hollow": "Crystals under the ground.", "storm": "Weather, and those who fly in it." }
const WIDE := 740.0

var _chosen := "home"


func refresh() -> void:
	clear()
	var line := row(23)
	add_child(line)
	var list := scrolled(line, 380.0, 8)
	list.get_parent().size_flags_horizontal = SIZE_FILL
	for id: String in main.discovery.places():
		list.add_child(_card(id))
	line.add_child(Style.divider(true))
	var box := column(9)
	box.size_flags_horizontal = SIZE_EXPAND_FILL
	line.add_child(box)
	_details(box, _chosen)


func _known(id: String) -> bool:
	return progress.has("discovered " + id)


func _card(id: String) -> Control:
	var known := _known(id)
	var card := entry("", id == _chosen, func() -> void:
		_chosen = id
		refresh())
	card.custom_minimum_size.y = 80
	var line := row(12)
	line.mouse_filter = MOUSE_FILTER_IGNORE
	card.add_child(line)
	line.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 8)
	var view := Style.scene(id, 64.0) if known else _unknown(64.0)
	view.custom_minimum_size.x = 124
	line.add_child(view)
	var texts := column(2)
	texts.mouse_filter = MOUSE_FILTER_IGNORE
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_child(texts)
	texts.add_child(text(main.discovery.title(id) if known else "Unknown island", Style.LARGE, Style.TEXT if known else Style.MUTED, 0.0, 700))
	texts.add_child(text(_stage(id), Style.SMALL, Style.ACCENT if known else Style.MUTED, 0.0, 600))
	return card


func _stage(id: String) -> String:
	return "Your island" if id == "home" else main.discovery.STAGES[main.discovery.stage(id)]


## A dark place instead of a picture.
func _unknown(high: float) -> Control:
	var mark := text("?", roundi(high * 0.5), Style.RIM.lightened(0.2), 0.0, 700)
	mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var box := framed(mark, Vector2.ZERO, Style.CELL.darkened(0.3))
	box.mouse_filter = MOUSE_FILTER_IGNORE
	box.custom_minimum_size.y = high
	return box


func _details(box: Control, id: String) -> void:
	var discovery: Node = main.discovery
	var known := _known(id)
	box.add_child(Style.scene(id, 206.0) if known else _unknown(206.0))
	var top := row(12)
	box.add_child(top)
	var name := title(discovery.title(id) if known else "Unknown island")
	name.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(name)
	top.add_child(text(_stage(id), Style.LARGE, Style.ACCENT if known else Style.MUTED, 0.0, 700))
	box.add_child(text(ABOUT.get(id, "") if known else "Look around from high ground.", 16, Style.TEXT.darkened(0.12), WIDE))
	if not known:
		return
	box.add_child(Style.divider())
	_line(box, "Survey", progress.fact("survey " + id) / 100.0, "%d of %d stones" % [discovery.found(id), discovery.STONES])
	if id == "home":
		return
	var island_health: float = main.restoration.health(id)
	_line(box, "Health", island_health, "Restored" if progress.has("restored " + id) else "%d %%" % roundi(island_health * 100.0), Style.ACCENT)
	for aspect: String in main.restoration.aspects(id):
		var rule: Dictionary = main.restoration.rules["aspects"][aspect]
		var share: float = main.restoration.share(id, aspect)
		_line(box, "   " + rule["name"], share, "%d %%" % roundi(share * 100.0), Color.html(rule["color"]))
	var marks := row(10)
	box.add_child(marks)
	for mark: Array in [["puzzle ", "Ruin opened", "The ruin is closed"], ["fragment ", "Fragment found", "No fragment yet"], ["docked ", "At home", "Drifts in the sky"]]:
		var on: bool = progress.has(mark[0] + id)
		var one := row(8)
		one.add_child(Style.picture(Style.diamond(on, Style.SECOND if on else Style.MUTED), 14.0))
		one.add_child(text(mark[1] if on else mark[2], Style.BODY, Style.TEXT if on else Style.MUTED, 0.0, 600))
		var frame := framed(one, Vector2(12, 8))
		frame.size_flags_horizontal = SIZE_EXPAND_FILL
		marks.add_child(frame)


func _line(box: Control, content: String, value: float, words: String, color := Style.SECOND) -> void:
	var line := row(12)
	box.add_child(line)
	line.add_child(text(content, Style.BODY, Style.TEXT, 130))
	var share := bar(value, color, 100)
	share.size_flags_horizontal = SIZE_EXPAND_FILL
	line.add_child(share)
	var end := text(words, Style.BODY, Style.MUTED, 0.0, 600)
	end.custom_minimum_size.x = 120
	end.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	line.add_child(end)
