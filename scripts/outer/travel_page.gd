extends "res://scripts/ui/hud_frame.gd"
## Where a gate can lead: home, every open gate, and for a price an isle whose gate still sleeps. The list is at the left,
## the picture and what is known of the chosen place at the right. gates.gd does the journey.

const IslePicture = preload("res://scripts/outer/isle_picture.gd")
const Page = preload("res://scripts/ui/journal/page.gd")
const AREA := Vector2(1010, 500)
const LIST := 350.0
const UNKNOWN := "?" ## the entry for an isle whose gate sleeps

var chosen := "" ## of what is on the page now
var goals: Array[String] = []

var _gates: Node3D
var _main: Node
var _line: HBoxContainer


func setup(gates: Node3D) -> void:
	_gates = gates
	_main = gates.main


func _ready() -> void:
	build_window("Gate of the ancients", AREA)
	_line = row(22)
	body.add_child(_line)


func open() -> void:
	var here: String = _gates.name_of(_gates.from_gate)
	goals = _gates.goals(here)
	if _gates.unknown() != "":
		goals.append(UNKNOWN)
	chosen = goals[0] if not goals.is_empty() else ""
	note.text = "You are at %s" % (_main.discovery.title(here) if here != "" and here != "home" else "home") if here != "" else ""
	refresh()
	appear()


func close() -> void:
	vanish()


func refresh() -> void:
	clear(_line)
	var list := scrolled(_line, 8)
	var scroll: Control = list.get_parent()
	scroll.custom_minimum_size.x = LIST
	scroll.size_flags_horizontal = SIZE_FILL
	list.add_child(Style.label("Where to?", Style.SMALL, Style.ACCENT, 700))
	for id in goals:
		list.add_child(_entry(id))
	if goals.size() == 1 and goals[0] == UNKNOWN or goals.size() == 2:
		list.add_child(Style.words("Every gate that you wake is one more place to go.", Style.SMALL, Style.MUTED, LIST - 20.0))
	_line.add_child(Style.divider(true))
	var box := column(10)
	box.size_flags_horizontal = SIZE_EXPAND_FILL
	_line.add_child(box)
	if chosen != "":
		_details(box, chosen)


func title_of(id: String) -> String:
	return "An unknown isle" if id == UNKNOWN else _main.discovery.title(id)


func _entry(id: String) -> Button:
	var far := ""
	if id == UNKNOWN:
		far = _main.progress.price_text(_gates.price())
	elif id != "home":
		far = "Level %d to %d" % [_info(id)["level"][0], _info(id)["level"][1]]
	var node := Page.entry(title_of(id), id == chosen, func() -> void:
		chosen = id
		refresh(), Style.TEXT, far, Style.resource_icon({ "home": "map_home", UNKNOWN: "map_unknown" }.get(id, "map_gate")))
	node.name = "Goal_" + ("unknown" if id == UNKNOWN else id)
	node.custom_minimum_size.y = 52
	node.add_theme_constant_override("icon_max_width", 26)
	node.add_theme_font_size_override("font_size", 17)
	return node


func _info(id: String) -> Dictionary:
	return _main.discovery.island(id).info


func _details(box: VBoxContainer, id: String) -> void:
	if id == "home":
		box.add_child(Style.scene("home", 236.0))
	elif id == UNKNOWN:
		box.add_child(IslePicture.make(_gates.outer, _info(_gates.unknown()), 236.0, false))
	else:
		box.add_child(IslePicture.make(_gates.outer, _info(id), 236.0))
	box.add_child(Style.label(title_of(id), 30, Style.TEXT, 700))
	if id == "home":
		box.add_child(Style.words("You arrive at your Sky Gate." if _gates.gate_of("home") else "You arrive in the middle of your island. A Sky Gate of your own brings you back here again.", 16))
	elif id == UNKNOWN:
		box.add_child(Style.words("The gate feels its way through the haze and sets you down on the nearest isle whose gate still sleeps. Wake that gate, and the way stays open.", 16))
	else:
		box.add_child(Style.words(_info(id)["about"], 16))
		box.add_child(_facts(id))
	var space := Control.new()
	space.size_flags_vertical = SIZE_EXPAND_FILL
	box.add_child(space)
	var line := row(12)
	box.add_child(line)
	var stock: Dictionary = _main.building.inventory
	if id == UNKNOWN:
		var price := Page.price(_gates.price(), stock)
		price.size_flags_vertical = SIZE_SHRINK_CENTER
		line.add_child(price)
	var why: String = _gates.problem()
	if why == "" and id == UNKNOWN and _main.progress.have(_gates.price()) != "":
		why = "You need %s" % _main.progress.price_text(_gates.price())
	var hint := Style.label(why, Style.BODY, Style.DANGER, 600)
	hint.size_flags_horizontal = SIZE_EXPAND_FILL
	line.add_child(hint)
	var button := Style.golden("Go through" if why == "" else "Not now", go)
	button.name = "Go"
	button.disabled = why != ""
	button.custom_minimum_size.x = 210
	line.add_child(button)


func _facts(id: String) -> Control:
	var line := HFlowContainer.new()
	line.add_theme_constant_override("h_separation", 8)
	line.add_theme_constant_override("v_separation", 8)
	var chests: Array = _gates.outer.finds.count(id)
	var rule: Dictionary = _gates.outer.rules["climates"].get(_info(id).get("climate", ""), {}).get("rule", {})
	var list := [[_main.progress.has("dungeon " + id), "Dungeon"], [_main.progress.has("boss " + String(_info(id).get("boss", ""))), "Boss"], [chests[0] >= chests[1], "%d of %d chests" % chests]]
	for one: Array in list:
		var cell := row(7)
		cell.add_child(Style.picture(Style.diamond(one[0], Style.SECOND if one[0] else Style.MUTED), 13.0))
		cell.add_child(Style.label(one[1], Style.BODY, Style.TEXT if one[0] else Style.MUTED, 600))
		line.add_child(Style.card(cell, Vector2(11, 6)))
	if not rule.is_empty():
		var cell := row(7)
		cell.add_child(Style.picture(Style.resource_icon("climate_" + String(_info(id)["climate"])), 18.0))
		cell.add_child(Style.label(rule["name"], Style.BODY, Style.TEXT, 600))
		line.add_child(Style.card(cell, Vector2(11, 6)))
	return line


func go() -> void:
	var paid := chosen == UNKNOWN
	var to: String = _gates.unknown() if paid else chosen
	closed.emit()
	_gates.travel(to, paid)
