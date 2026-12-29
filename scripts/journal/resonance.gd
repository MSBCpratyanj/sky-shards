extends "res://scripts/journal/page.gd"
## Which islands fit together, what each pair gives, and what is still missing.

const NAMES := { "farm": "garden beds", "regrow": "regrowth", "gather": "gathering", "work": "work of friends", "energy": "energy", "restore": "healing islands", "keep": "kept in a fall", "wind_guard": "shelter from wind" }


func refresh() -> void:
	clear()
	var line := row(20)
	add_child(line)
	var list := scrolled(line, 640.0, 9)
	for pair: Dictionary in main.resonance.pairs:
		list.add_child(framed(_pair(pair)))
	var side := column(10)
	side.size_flags_horizontal = SIZE_EXPAND_FILL
	line.add_child(side)
	side.add_child(heading("How it works"))
	side.add_child(text("Some islands belong together. When both are docked at home, restored, and their ruins are open, their cores answer each other.", Style.BODY, Style.TEXT, 380))
	side.add_child(text("Strength now: %d %%" % roundi(main.resonance.strength() * 100.0), Style.LARGE, Style.SECOND, 0.0, 700))
	side.add_child(text("Attunement and the Skyheart make every resonance stronger.", Style.BODY, Style.MUTED, 380))
	side.add_child(heading("Anchor"))
	for tech: Array in [["anchor_reach", "Longer Chains"], ["anchor_winch", "Strong Winch"], ["attunement", "Attunement"]]:
		var known: bool = progress.knows(tech[0])
		side.add_child(text("%s: %s" % [tech[1], "known" if known else "not researched"], Style.BODY, Style.TEXT if known else Style.MUTED))


func _pair(pair: Dictionary) -> Control:
	var box := column(5)
	box.custom_minimum_size.x = 600
	var on: bool = main.resonance.awake(pair)
	var top := row(10)
	box.add_child(top)
	var names := PackedStringArray()
	for id: String in pair["islands"]:
		names.append(main.discovery.title(id) if progress.has("discovered " + id) else "Unknown island")
	var title := text("%s:  %s" % [pair["name"], " + ".join(names)], Style.LARGE, Color.html(pair["color"]) if on else Style.TEXT, 0.0, 700)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(title)
	top.add_child(text("Awake" if on else "Asleep", Style.SMALL, Style.SECOND if on else Style.MUTED, 0.0, 600))
	var gives := PackedStringArray()
	for key: String in pair["gives"]:
		gives.append("+%d %% %s" % [roundi(float(pair["gives"][key]) * main.resonance.strength() * 100.0), NAMES[key]])
	box.add_child(text(", ".join(gives), Style.BODY, Style.TEXT if on else Style.MUTED))
	if not on:
		var lacks := PackedStringArray()
		for i in 2:
			var why: String = main.resonance.missing(pair["islands"][i])
			if why != "":
				lacks.append("%s is %s" % [names[i], why] if not why.begins_with("its") else "The ruin of %s is closed" % names[i])
		box.add_child(text(". ".join(lacks), Style.SMALL, Style.ACCENT))
	return box
