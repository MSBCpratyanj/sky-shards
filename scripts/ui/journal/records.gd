extends "res://scripts/ui/journal/page.gd"
## Recordings, journals, reliefs and crystal memories that were found.

const PLACES := [["home", "Home"], ["grove", "Grove"], ["quarry", "Quarry"], ["marsh", "Marsh"], ["hollow", "Hollow"], ["storm", "Storm"], ["wreck", "Drifting wrecks"], ["far", "Far islands"], ["ruins", "Guardians"]]
const PICTURES := { "far": "sky", "ruins": "ruin_storm" } ## of places that have another name than their picture
const KINDS := { "recording": "Holographic recording", "journal": "Written journal", "relief": "Carved relief", "crystal": "Crystal memory", "relic": "Relic" }

var _chosen := ""


func refresh() -> void:
	clear()
	var line := row(23)
	add_child(line)
	var list := scrolled(line, 380.0, 6)
	list.get_parent().size_flags_horizontal = SIZE_FILL
	for place: Array in PLACES:
		var here: Array = progress.records.filter(func(r: Dictionary) -> bool: return r["place"] == place[0])
		var known: Array = here.filter(func(r: Dictionary) -> bool: return progress.has("record " + r["id"]))
		list.add_child(heading("%s  %d / %d" % [place[1], known.size(), here.size()]))
		for record: Dictionary in known:
			if _chosen == "":
				_chosen = record["id"]
			list.add_child(entry(record["title"], record["id"] == _chosen, func() -> void:
				_chosen = record["id"]
				refresh(), Style.TEXT, "", Style.diamond(true, Style.SECOND)))
	line.add_child(Style.divider(true))
	var box := column(8)
	box.size_flags_horizontal = SIZE_EXPAND_FILL
	line.add_child(box)
	if _chosen == "":
		box.add_child(Style.scene("home", 206.0))
		box.add_child(title("No voices yet"))
		box.add_child(text("The builders left their voices in ruins, stones and crystals.", 16, Style.MUTED, 740))
		return
	var record: Dictionary = progress.record(_chosen)
	box.add_child(Style.scene(PICTURES.get(record["place"], record["place"]), 184.0))
	box.add_child(heading(KINDS[record["kind"]]))
	box.add_child(title(record["title"], 740))
	box.add_child(Style.divider())
	scrolled(box).add_child(text(record["text"], 18, Style.TEXT, 724))
