extends "res://scripts/ui/journal/page.gd"
## Which islands fit together, what each pair gives, and what is still missing: the pairs at the left, the chosen one at the
## right.

const NAMES := { "farm": "garden beds", "regrow": "regrowth", "gather": "gathering", "work": "work of friends", "energy": "energy", "restore": "healing islands", "keep": "kept in a fall", "wind_guard": "shelter from wind" }
const WIDE := 740.0

var _chosen := 0


func refresh() -> void:
	clear()
	var line := row(23)
	add_child(line)
	var left := column(10)
	left.custom_minimum_size.x = 380
	line.add_child(left)
	var list := scrolled(left, 0.0, 8)
	for i: int in main.resonance.pairs.size():
		list.add_child(_card(i, main.resonance.pairs[i]))
	left.add_child(Style.divider())
	left.add_child(heading("Anchor"))
	for tech: Array in [["anchor_reach", "Longer Chains"], ["anchor_winch", "Strong Winch"], ["attunement", "Attunement"]]:
		var known: bool = progress.knows(tech[0])
		var one := row(8)
		left.add_child(one)
		one.add_child(Style.picture(Style.diamond(known, Style.SECOND if known else Style.MUTED), 12.0))
		one.add_child(text("%s: %s" % [tech[1], "known" if known else "not researched"], Style.BODY, Style.TEXT if known else Style.MUTED))
	line.add_child(Style.divider(true))
	var box := column(9)
	box.size_flags_horizontal = SIZE_EXPAND_FILL
	line.add_child(box)
	_details(box, main.resonance.pairs[_chosen])


func _names(pair: Dictionary) -> PackedStringArray:
	var names := PackedStringArray()
	for id: String in pair["islands"]:
		names.append(main.discovery.title(id) if progress.has("discovered " + id) else "Unknown island")
	return names


func _card(number: int, pair: Dictionary) -> Control:
	var on: bool = main.resonance.awake(pair)
	var card := entry("", number == _chosen, func() -> void:
		_chosen = number
		refresh())
	card.custom_minimum_size.y = 62
	var texts := column(2)
	texts.mouse_filter = MOUSE_FILTER_IGNORE
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(texts)
	texts.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 8)
	texts.offset_left = 14
	texts.offset_right = -14
	var top := row(8)
	top.mouse_filter = MOUSE_FILTER_IGNORE
	texts.add_child(top)
	var name := text(pair["name"], 17, Color.html(pair["color"]) if on else Style.TEXT, 0.0, 700)
	name.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(name)
	top.add_child(text("Awake" if on else "Asleep", Style.SMALL, Style.SECOND if on else Style.MUTED, 0.0, 600))
	texts.add_child(text(" and ".join(_names(pair)), Style.SMALL, Style.MUTED))
	return card


func _details(box: Control, pair: Dictionary) -> void:
	var on: bool = main.resonance.awake(pair)
	var names := _names(pair)
	var views := row(12)
	box.add_child(views)
	for i in 2:
		var id: String = pair["islands"][i]
		var part := column(4)
		part.size_flags_horizontal = SIZE_EXPAND_FILL
		views.add_child(part)
		if progress.has("discovered " + id):
			part.add_child(Style.scene(id, 150.0))
		else:
			var mark := text("?", 60, Style.RIM.lightened(0.2), 0.0, 700)
			mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			var dark := framed(mark, Vector2.ZERO, Style.CELL.darkened(0.3))
			dark.custom_minimum_size.y = 150
			part.add_child(dark)
		var why: String = main.resonance.missing(id)
		var words: String = "%s is ready" % names[i]
		if why != "":
			words = "%s is %s" % [names[i], why] if not why.begins_with("its") else "The ruin of %s is closed" % names[i]
		var state := row(8)
		part.add_child(state)
		state.add_child(Style.picture(Style.diamond(why == "", Style.SECOND if why == "" else Style.ACCENT), 13.0))
		state.add_child(text(words, Style.BODY, Style.TEXT if why == "" else Style.ACCENT, 320, 600))
	var top := row(12)
	box.add_child(top)
	var name := title(pair["name"])
	name.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(name)
	top.add_child(text("Awake" if on else "Asleep", Style.LARGE, Style.SECOND if on else Style.MUTED, 0.0, 700))
	box.add_child(text(pair.get("about", ""), 16, Style.TEXT.darkened(0.12), WIDE))
	var gives := row(10)
	box.add_child(gives)
	for key: String in pair["gives"]:
		var one := column(0)
		one.add_child(text("+%d %%" % roundi(float(pair["gives"][key]) * main.resonance.strength() * 100.0), 24, Color.html(pair["color"]) if on else Style.TEXT, 0.0, 700))
		one.add_child(text(NAMES[key], Style.BODY, Style.MUTED))
		var frame := framed(one, Vector2(16, 6))
		frame.size_flags_horizontal = SIZE_EXPAND_FILL
		gives.add_child(frame)
	box.add_child(Style.divider())
	box.add_child(text("Some islands belong together. When both are docked at home, restored, and their ruins are open, their cores answer each other.", Style.BODY, Style.MUTED, WIDE))
	box.add_child(text("Strength now: %d %%. Attunement and the Skyheart make every resonance stronger." % roundi(main.resonance.strength() * 100.0), Style.BODY, Style.SECOND, WIDE, 600))
