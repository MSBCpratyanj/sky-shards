extends "res://scripts/ui/journal/page.gd"
## Quests: a list by kind at the left, the chosen one with its goals at the right.

const GROUPS := [["main", "Story"], ["tutorial", "Learning"], ["side", "Side quests"], ["discovery", "Exploring"], ["collection", "Collecting"], ["creature", "Creatures"], ["building", "Building"], ["restoration", "Restoring"], ["technology", "Technology"], ["event", "Events"]]

const ISLANDS := ["grove", "quarry", "marsh", "hollow", "storm"]
const WIDE := 740.0 ## of the right side

var _chosen := ""
var _old := false # shows what is finished


func refresh() -> void:
	clear()
	if _chosen == "" or progress.done.has(_chosen) != _old:
		_chosen = progress.shown().get("id", "") if not _old else ""
	var line := row(23)
	add_child(line)
	var left := column(10)
	left.custom_minimum_size.x = 380
	line.add_child(left)
	var switch := row(6)
	left.add_child(switch)
	for state: bool in [false, true]:
		var tab := button("Finished (%d)" % progress.done.size() if state else "Open (%d)" % progress.active().size(), func() -> void:
			_old = state
			refresh())
		tab.toggle_mode = true
		tab.set_pressed_no_signal(state == _old)
		switch.add_child(tab)
		tab.size_flags_horizontal = SIZE_EXPAND_FILL
		Style.mark_chosen(tab, 9)
	var list := scrolled(left, 0.0, 6)
	for group: Array in GROUPS:
		var quests: Array = progress.quests.filter(func(q: Dictionary) -> bool: return q["kind"] == group[0] and (progress.done.has(q["id"]) if _old else progress.open(q["id"])))
		if quests.is_empty():
			continue
		list.add_child(heading(group[1]))
		for quest: Dictionary in quests:
			if _chosen == "":
				_chosen = quest["id"]
			var met := 0
			for goal: Dictionary in quest["goals"]:
				met += int(progress.goal_met(goal))
			var tracked: bool = quest["id"] == progress.shown().get("id")
			list.add_child(entry(quest["title"], quest["id"] == _chosen, func() -> void:
				_chosen = quest["id"]
				refresh(), Style.ACCENT if tracked else Style.TEXT, "" if _old else "%d / %d" % [met, quest["goals"].size()], Style.diamond(_old or tracked, Style.SECOND if _old else Style.ACCENT)))
	line.add_child(Style.divider(true))
	if _chosen != "":
		_details(line, progress.quest(_chosen))
	else:
		line.add_child(text("Nothing here yet.", Style.BODY, Style.MUTED))


func _details(parent: Control, quest: Dictionary) -> void:
	var box := column(8)
	box.size_flags_horizontal = SIZE_EXPAND_FILL
	parent.add_child(box)
	box.add_child(Style.scene(_picture(quest), 184.0))
	if quest.has("chapter"):
		box.add_child(heading("Chapter %d" % int(quest["chapter"])))
	box.add_child(title(quest["title"], WIDE))
	var words := scrolled(box, 0.0, 9)
	if quest["about"] != "":
		words.add_child(text(quest["about"], 16, Style.TEXT.darkened(0.12), WIDE - 12.0))
	words.add_child(Style.divider())
	for goal: Dictionary in quest["goals"]:
		words.add_child(goal_row(progress, goal, WIDE - 60.0, 16))
	var done: bool = progress.done.has(quest["id"])
	if done and quest.has("after"):
		words.add_child(Style.divider())
		words.add_child(text(quest["after"], 16, Style.TEXT, WIDE - 12.0))
	var reward: String = progress.reward_text(quest)
	box.add_child(Style.divider())
	var line := row(12)
	line.custom_minimum_size.y = 46
	box.add_child(line)
	if reward != "":
		line.add_child(Style.picture(Style.emblem(), 40.0))
	var gives := column(0)
	gives.alignment = BoxContainer.ALIGNMENT_CENTER
	gives.size_flags_horizontal = SIZE_EXPAND_FILL
	line.add_child(gives)
	if reward != "":
		gives.add_child(heading("Reward"))
		gives.add_child(text(reward, 17, Style.TEXT, 0.0, 700))
	if not done:
		var on: bool = progress.shown().get("id") == quest["id"]
		var track := main_button("Tracked" if on else "Track quest", func() -> void:
			progress.track(quest["id"])
			refresh(), on, "It is shown at the right while you play")
		track.custom_minimum_size.x = 190
		line.add_child(track)


## A picture for a quest: the island or ruin that its goals name, else what it is about. Nothing that is still unknown.
func _picture(quest: Dictionary) -> String:
	for goal: Dictionary in quest["goals"]:
		var words := String(goal["fact"]).split(" ")
		if words[0] == "wrecks":
			return "wreck"
		if words.size() > 1 and words[1] in ISLANDS:
			if not progress.has("discovered " + words[1]):
				return "sky"
			return "ruin_" + words[1] if progress.has("puzzle " + words[1]) and words[0] != "survey" else words[1]
		if words[0] in ["tamed", "rode", "species", "bred", "mastery", "masters", "expeditions", "outposts"]:
			return "friends"
		if words[0] in ["isles", "isle", "gates", "gate", "courts", "dungeon", "dungeons", "boss", "bosses", "camps", "shrines"] or goal["fact"] == "built skygate":
			return "sky"
		if words[0] in ["built", "powered"]:
			return "house"
		if words[0] in ["islands", "rings", "races", "events", "docked", "visitor", "fragments", "resonance", "guardians"]:
			return "sky"
	return "home"


## Also used by the tracker in hud.gd.
static func goal_row(source: Node, goal: Dictionary, width: float, size := Style.BODY) -> Control:
	var met: bool = source.goal_met(goal)
	var need := int(goal.get("need", 1))
	var line := row(8)
	line.mouse_filter = MOUSE_FILTER_IGNORE
	var tick := Tick.new()
	tick.on = met
	tick.large = size > Style.BODY
	line.add_child(tick)
	var content: String = goal["text"] + (" (if you like)" if goal.get("optional", false) else "")
	if need > 1 and not met:
		content += "  %d / %d" % [mini(int(source.fact(goal["fact"])), need), need]
	line.add_child(text(content, size, Style.MUTED if met else Style.TEXT, width))
	return line


class Tick extends Control:
	var on := false
	var large := false

	func _init() -> void:
		custom_minimum_size = Vector2(14, 14)
		size_flags_vertical = SIZE_SHRINK_BEGIN
		mouse_filter = MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var middle := Vector2(7, 11 if large else 10)
		var far := 6.5 if large else 5.5
		var points := PackedVector2Array([middle + Vector2(0, -far), middle + Vector2(far, 0), middle + Vector2(0, far), middle + Vector2(-far, 0)])
		if on:
			draw_colored_polygon(points, Style.SECOND)
		points.append(points[0])
		draw_polyline(points, Style.SECOND if on else Style.ACCENT, 1.8, true)
