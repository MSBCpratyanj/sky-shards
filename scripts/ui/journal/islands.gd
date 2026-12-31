extends "res://scripts/ui/journal/page.gd"
## All islands at the left, and how far the chosen one has come at the right.

const ABOUT := { "home": "Where the spire stands.", "grove": "Plants, and all that grows.", "quarry": "Stone, and those who cut it.", "marsh": "Water, and what it heals.", "hollow": "Crystals under the ground.", "storm": "Weather, and those who fly in it." }
const WIDE := 740.0
const Species = preload("res://scripts/creatures/species.gd")
const IslePicture = preload("res://scripts/outer/isle_picture.gd")

var _chosen := "home"


func refresh() -> void:
	clear()
	var line := row(23)
	add_child(line)
	var list := scrolled(line, 380.0, 8)
	list.get_parent().size_flags_horizontal = SIZE_FILL
	for id: String in main.discovery.places():
		if not _far(id):
			list.add_child(_card(id))
	if main.atlas and main.atlas.far_sky():
		var isles: Array = main.outer.isles().map(func(isle: Node3D) -> String: return isle.info["id"])
		isles.sort_custom(func(a: String, b: String) -> bool: return _order(a) < _order(b))
		list.add_child(heading("The outer sky  %d / %d" % [isles.filter(_known).size(), isles.size()]))
		for id: String in isles:
			list.add_child(_card(id))
	line.add_child(Style.divider(true))
	var box := column(9)
	box.size_flags_horizontal = SIZE_EXPAND_FILL
	line.add_child(box)
	_details(box, _chosen)


func _far(id: String) -> bool:
	return id != "home" and main.discovery.island(id).outer


## Known isles first, then by how hard they are.
func _order(id: String) -> float:
	return float(main.discovery.island(id).info["level"][0]) + (0.0 if _known(id) else 100.0)


func _view(id: String, high: float) -> Control:
	return IslePicture.make(main.outer, main.discovery.island(id).info, high) if _far(id) else Style.scene(id, high)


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
	var view := _view(id, 64.0) if known else _unknown(64.0)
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
	if _far(id):
		if not _known(id):
			return "Somewhere in the haze"
		if main.progress.has("cleared " + id):
			return "Dungeon cleared"
		if main.outer.gates.is_open(id):
			return "Gate awake"
		return "Visited" if main.progress.has("visited " + id) else "Seen from afar"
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
	box.add_child(_view(id, 206.0) if known else _unknown(206.0))
	var top := row(12)
	box.add_child(top)
	var name := title(discovery.title(id) if known else "Unknown island")
	name.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(name)
	top.add_child(text(_stage(id), Style.LARGE, Style.ACCENT if known else Style.MUTED, 0.0, 700))
	var about: String = main.discovery.island(id).info["about"] if _far(id) else ABOUT.get(id, "")
	box.add_child(text(about if known else ("Fly further out, look through a lookout ring, or let a gate find it." if _far(id) else "Look around from high ground."), 16, Style.TEXT.darkened(0.12), WIDE))
	if not known:
		return
	box.add_child(Style.divider())
	_line(box, "Survey", progress.fact("survey " + id) / 100.0, "%d of %d stones" % [discovery.found(id), discovery.STONES])
	if id == "home":
		return
	if _far(id):
		_isle(box, id)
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
		_mark(marks, progress.has(mark[0] + id), mark[1], mark[2])


## What there is on an isle of the outer sky.
func _isle(box: Control, id: String) -> void:
	var info: Dictionary = main.discovery.island(id).info
	var chests: Array = main.outer.finds.count(id)
	_line(box, "Chests", float(chests[0]) / maxf(chests[1], 1.0), "%d of %d found" % chests, Style.ACCENT)
	var marks := row(10)
	box.add_child(marks)
	_mark(marks, main.outer.gates.is_open(id), "Gate awake", "The gate sleeps")
	_mark(marks, progress.has("cleared " + id), "Dungeon cleared", "Last hall reached" if progress.has("dungeon " + id) else "Dungeon not explored")
	_mark(marks, progress.has("camp " + id), "Camp found", "No camp found")
	box.add_child(Style.divider())
	var facts := row(26)
	box.add_child(facts)
	_fact(facts, "Level", "%d to %d" % [info["level"][0], info["level"][1]])
	var boss: String = info.get("boss", "")
	var bosses: Node = main.get("bosses")
	if boss != "":
		_fact(facts, "Ruler", (bosses.title(boss) if bosses and bosses.has_method("title") else boss.capitalize()) + (", beaten" if progress.has("cleared " + id) else "") if progress.has("boss " + boss) or progress.has("dungeon " + id) else "Nobody has seen it")
	var air: Dictionary = main.outer.rules["climates"].get(info.get("climate", ""), {})
	_fact(facts, "Air", air.get("rule", {}).get("name", String(info.get("climate", "clear")).capitalize()))
	var lives: Array = info["lives"].keys().filter(func(species: String) -> bool: return main.creatures.seen.has(species))
	var names := PackedStringArray(lives.map(func(species: String) -> String: return Species.get_info(species)["name"]))
	var unseen: int = info["lives"].size() - lives.size()
	if unseen > 0:
		names.append("%d you have not met" % unseen if not names.is_empty() else "Nobody you have met")
	box.add_child(text("Lives there: %s" % ", ".join(names), Style.BODY, Style.MUTED, WIDE))


func _fact(line: Control, what: String, value: String) -> void:
	var pair := row(8)
	line.add_child(pair)
	pair.add_child(text(what, Style.BODY, Style.MUTED))
	pair.add_child(text(value, Style.BODY, Style.TEXT, 0.0, 600))


## A diamond with words for something that is done or not.
func _mark(marks: Control, on: bool, yes: String, no: String) -> void:
	var one := row(8)
	one.add_child(Style.picture(Style.diamond(on, Style.SECOND if on else Style.MUTED), 14.0))
	one.add_child(text(yes if on else no, Style.BODY, Style.TEXT if on else Style.MUTED, 0.0, 600))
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
