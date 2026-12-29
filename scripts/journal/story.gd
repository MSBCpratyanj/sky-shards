extends "res://scripts/journal/page.gd"
## Quests: a list by kind at the left, the chosen one with its goals at the right.

const GROUPS := [["main", "Story"], ["tutorial", "Learning"], ["side", "Side quests"], ["discovery", "Exploring"], ["collection", "Collecting"], ["creature", "Creatures"], ["building", "Building"], ["restoration", "Restoring"], ["technology", "Technology"], ["event", "Events"]]

var _chosen := ""
var _old := false # shows what is finished


func refresh() -> void:
	clear()
	if _chosen == "" or progress.done.has(_chosen) != _old:
		_chosen = progress.shown().get("id", "") if not _old else ""
	var line := row(18)
	add_child(line)
	var left := column(8)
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
	var list := scrolled(left, 0.0, 2)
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
			list.add_child(entry(quest["title"], quest["id"] == _chosen, func() -> void:
				_chosen = quest["id"]
				refresh(), Style.ACCENT if quest["id"] == progress.shown().get("id") else Style.TEXT, "" if _old else "%d / %d" % [met, quest["goals"].size()]))
	if _chosen != "":
		_details(line, progress.quest(_chosen))
	else:
		line.add_child(text("Nothing here yet.", Style.BODY, Style.MUTED))


func _details(parent: Control, quest: Dictionary) -> void:
	var box := column(10)
	box.size_flags_horizontal = SIZE_EXPAND_FILL
	parent.add_child(box)
	if quest.has("chapter"):
		box.add_child(heading("Chapter %d" % int(quest["chapter"])))
	box.add_child(text(quest["title"], Style.TITLE, Style.TEXT, 600, 700))
	if quest["about"] != "":
		box.add_child(text(quest["about"], 16, Style.MUTED, 600))
	for goal: Dictionary in quest["goals"]:
		box.add_child(goal_row(progress, goal, 560.0))
	var reward: String = progress.reward_text(quest)
	if reward != "":
		box.add_child(text("Reward: " + reward, Style.BODY, Style.SECOND))
	if not progress.done.has(quest["id"]):
		var on: bool = progress.shown().get("id") == quest["id"]
		var line := row()
		box.add_child(line)
		line.add_child(button("Shown beside the picture" if on else "Show beside the picture", func() -> void:
			progress.track(quest["id"])
			refresh(), on))
	elif quest.has("after"):
		box.add_child(text(quest["after"], Style.BODY, Style.TEXT, 600))


## Also used by the tracker in hud.gd.
static func goal_row(source: Node, goal: Dictionary, width: float, size := Style.BODY) -> Control:
	var met: bool = source.goal_met(goal)
	var need := int(goal.get("need", 1))
	var line := row(8)
	line.mouse_filter = MOUSE_FILTER_IGNORE
	var tick := Tick.new()
	tick.on = met
	line.add_child(tick)
	var content: String = goal["text"] + (" (if you like)" if goal.get("optional", false) else "")
	if need > 1 and not met:
		content += "  %d / %d" % [mini(int(source.fact(goal["fact"])), need), need]
	line.add_child(text(content, size, Style.MUTED if met else Style.TEXT, width))
	return line


class Tick extends Control:
	var on := false

	func _init() -> void:
		custom_minimum_size = Vector2(14, 14)
		size_flags_vertical = SIZE_SHRINK_BEGIN
		mouse_filter = MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var middle := Vector2(7, 10)
		var points := PackedVector2Array([middle + Vector2(0, -5.5), middle + Vector2(5.5, 0), middle + Vector2(0, 5.5), middle + Vector2(-5.5, 0)])
		if on:
			draw_colored_polygon(points, Style.SECOND)
		points.append(points[0])
		draw_polyline(points, Style.SECOND if on else Style.MUTED, 1.5, true)
