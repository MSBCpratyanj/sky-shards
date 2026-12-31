extends "res://scripts/ui/journal/page.gd"
## Guides for the main systems, and all tips that were seen, to read again. Both come from data/tips.json.

const WIDE := 724.0

var _chosen := "start"


func refresh() -> void:
	clear()
	var tips: Node = main.tips
	var line := row(23)
	add_child(line)
	var list := scrolled(line, 380.0, 6)
	list.get_parent().size_flags_horizontal = SIZE_FILL
	list.add_child(heading("Guides, and tips you have seen"))
	for guide: Dictionary in tips.guides:
		var id: String = guide["id"]
		var here := _of(id)
		list.add_child(entry(guide["name"], id == _chosen, func() -> void:
			_chosen = id
			refresh(), Style.TEXT, "%d / %d" % [here.filter(_seen).size(), here.size()], Style.diamond(true, Style.SECOND)))
	line.add_child(Style.divider(true))
	var box := column(8)
	box.size_flags_horizontal = SIZE_EXPAND_FILL
	line.add_child(box)
	var guide: Dictionary = tips.guide(_chosen)
	if guide.is_empty():
		return
	box.add_child(Style.scene(guide["picture"], 150.0))
	box.add_child(title(guide["name"], 740))
	box.add_child(Style.divider())
	var inside := scrolled(box, 0.0, 9)
	for part: String in guide["text"]:
		inside.add_child(text(tips.words(part), 16, Style.TEXT, WIDE))
	var known := _of(_chosen).filter(_seen)
	var left := _of(_chosen).size() - known.size()
	if not known.is_empty():
		inside.add_child(heading("Tips you have seen"))
	for tip: Dictionary in known:
		var card := column(2)
		card.add_child(text(tips.words(tip["title"]), 15, Style.ACCENT, WIDE - 26.0, 700))
		card.add_child(text(tips.words(tip["text"]), 15, Style.TEXT, WIDE - 26.0))
		inside.add_child(framed(card))
	if left > 0:
		inside.add_child(text("%d more %s when the moment comes." % [left, "tip shows itself" if left == 1 else "tips show themselves"] if tips.wanted() else "Tips are off: Esc, Graphics, Interface.", Style.BODY, Style.MUTED, WIDE))


func _of(topic: String) -> Array:
	return main.tips.tips.filter(func(tip: Dictionary) -> bool: return tip["topic"] == topic)


func _seen(tip: Dictionary) -> bool:
	return main.tips.seen.has(tip["id"])
