extends "res://scripts/ui/journal/page.gd"
## What the sky will bring: weather, good currents and visitors on one line of time, the booking of a
## visitor, the event that is going on, and the routes of the sky currents with their best times.

const NAMES := 96.0
const WIDE := 1136.0

var _line: Timeline
var _state := "" # what the lists showed last


func refresh() -> void:
	clear()
	_state = _signature()
	var sky: Node3D = main.sky
	var page := column(12)
	add_child(page)
	_line = Timeline.new()
	_line.sky = sky
	_line.main = main
	_line.custom_minimum_size = Vector2(WIDE, _line.height())
	page.add_child(framed(_line, Vector2(15, 12), Style.CELL.darkened(0.12)))
	var below := row(23)
	below.size_flags_vertical = SIZE_EXPAND_FILL
	page.add_child(below)
	var left := scrolled(below, 640.0, 8)
	below.add_child(Style.divider(true))
	left.add_child(heading("Visitors"))
	_visitors(left)
	var right := scrolled(below, 0.0, 8)
	if sky.events.running():
		right.add_child(heading("Now on %s" % main.discovery.title(sky.events.place)))
		var box := column(4)
		var rule: Dictionary = sky.events.rule()
		box.add_child(text(rule["name"], Style.LARGE, Color.html(rule["color"]), 0.0, 700))
		box.add_child(text(rule["text"], Style.SMALL, Style.TEXT, 390))
		box.add_child(text("Over in %d h" % ceili(sky.events.hours_left()), Style.SMALL, Style.MUTED))
		right.add_child(framed(box))
	right.add_child(heading("Sky currents"))
	_routes(right)


func tick() -> void:
	if _line:
		_line.queue_redraw()
	if _signature() != _state:
		refresh()


func _signature() -> String:
	var sky: Node3D = main.sky
	var parts := [sky.booking().get("id", ""), sky.events.id, sky.tower() != null, sky.currents.best, progress.has("journal"), sky.foresight()]
	for visit: Dictionary in sky.visits(sky.day, sky.foresight()):
		parts.append([visit["id"], floori((visit["start"] - sky.day) * 24.0), floori((visit["end"] - sky.day) * 24.0)])
	return str(parts)


func _visitors(list: Control) -> void:
	var sky: Node3D = main.sky
	var coming: Array[Dictionary] = sky.visits(sky.day, sky.foresight())
	var here: Dictionary = sky.visitor()
	if not here.is_empty() and not coming.any(func(v: Dictionary) -> bool: return v["id"] == here["id"]):
		coming.push_front(here)
	if coming.is_empty():
		list.add_child(text("Nobody is on the way.%s" % (" Research can show more days ahead." if sky.foresight() < 2.0 else ""), Style.BODY, Style.MUTED, 520))
	for visit in coming:
		var info: Dictionary = sky.rules["visitors"][visit["kind"]]
		var line := row(12)
		var words := column(2)
		words.size_flags_horizontal = SIZE_EXPAND_FILL
		line.add_child(words)
		words.add_child(text(info["name"], 17, Style.TEXT, 0.0, 700))
		words.add_child(text(info["about"], Style.SMALL, Style.MUTED, 380))
		var side := column(4)
		line.add_child(side)
		var arrived: bool = visit["start"] <= sky.day
		side.add_child(text("Leaves in %d h" % ceili((visit["end"] - sky.day) * 24.0) if arrived else "Comes in %d h" % ceili((visit["start"] - sky.day) * 24.0), Style.BODY, Style.SECOND if arrived else Style.TEXT, 0.0, 600))
		if sky.booking().get("id", "") == visit["id"]:
			if arrived:
				side.add_child(text("Held by the anchor", Style.SMALL, Style.MUTED))
			else:
				side.add_child(button("Cancel", func() -> void:
					sky.cancel_booking()
					refresh()))
		elif not arrived:
			var why: String = sky.booking_problem(visit)
			var pay := row(6)
			pay.add_child(button("Hold it longer", func() -> void:
				sky.book(visit)
				refresh(), why != "", why))
			pay.add_child(price(sky.rules["calendar"]["booking_price"], main.building.inventory))
			side.add_child(pay)
			if why != "":
				side.add_child(text(why, Style.SMALL, Style.MUTED))
		list.add_child(framed(line))


func _routes(list: Control) -> void:
	var sky: Node3D = main.sky
	if not progress.has("journal"):
		list.add_child(text("The air is still. When the old spire wakes, its currents will flow again.", Style.BODY, Style.MUTED, 400))
		return
	var box := column(5)
	for route: Dictionary in sky.currents.routes:
		var line := row(8)
		box.add_child(line)
		var known: bool = sky.currents.known(route)
		var dot := ColorRect.new()
		dot.color = route["color"] if known else Color(1, 1, 1, 0.2)
		dot.custom_minimum_size = Vector2(4, 18)
		dot.size_flags_vertical = SIZE_SHRINK_CENTER
		line.add_child(dot)
		var title := text(route["name"] if known else "One that is on no map", Style.BODY, Style.TEXT if known else Style.MUTED)
		title.size_flags_horizontal = SIZE_EXPAND_FILL
		line.add_child(title)
		if known:
			var best: float = sky.currents.best.get(route["id"], 0.0)
			line.add_child(text("%.1f s" % best if best > 0.0 else "no time yet", Style.BODY, Style.SECOND if best > 0.0 else Style.MUTED, 0.0, 600))
			line.add_child(text("of %d s" % roundi(route["time"]), Style.SMALL, Style.MUTED))
	list.add_child(framed(box))
	list.add_child(text("Fly through the first ring at the shore of home to race. A glider on foot gets more time." if progress.knows("glider") else "Fly through the first ring at the shore of home to race.", Style.SMALL, Style.MUTED, 400))


## Hours from left to right: the weather, then one row for each thing that comes and goes.
class Timeline:
	extends Control

	var sky: Node3D
	var main: Node


	func rows() -> Array[Dictionary]:
		var list: Array[Dictionary] = []
		var span: float = sky.foresight()
		var come: Array = sky.visits(sky.day, span)
		list.append({ "name": "Visitors", "color": Color("ffb35e"), "bars": come.map(func(v: Dictionary) -> Array: return [v["start"], v["end"], sky.rules["visitors"][v["kind"]]["name"]]) })
		for island: Node3D in main.world.sky_islands:
			var id: String = island.info["id"]
			if island.docked or not main.progress.has("discovered " + id):
				continue
			list.append({ "name": main.discovery.title(id), "color": Color("6fe0c8"), "bars": sky.calendar.good_currents(id, sky.day, span).map(func(c: Dictionary) -> Array: return [c["start"], c["end"], "good current"]) })
		return list


	func height() -> float:
		return 62.0 + rows().size() * 21.0


	func _x(day: float) -> float:
		return NAMES + clampf((day - sky.day) / sky.foresight(), 0.0, 1.0) * (size.x - NAMES)


	func _write(at: Vector2, words: String, color: Color, room := -1.0, font_size := 13) -> void:
		draw_string(Style.font(600), at, words, HORIZONTAL_ALIGNMENT_LEFT, room, font_size, color, TextServer.JUSTIFICATION_NONE)


	func _draw() -> void:
		var now: float = sky.day
		var span: float = sky.foresight()
		var bottom := height()
		# Hours, and the nights a little darker.
		var step := 3 if span <= 1.0 else 6 if span <= 2.0 else 12
		for hour in range(ceili(now * 24.0), floori((now + span) * 24.0) + 1):
			if hour % step == 0:
				var x := _x(hour / 24.0)
				draw_line(Vector2(x, 16), Vector2(x, bottom), Color(1, 1, 1, 0.18 if hour % 24 == 0 else 0.07), 1.0)
				if x < size.x - 26.0:
					_write(Vector2(x + 3, 11), "%d:00" % (hour % 24), Style.MUTED, -1, 11)
		_write(Vector2(0, 42), "Weather", Style.MUTED)
		for part: Dictionary in sky.calendar.forecast(now, span):
			var info: Dictionary = sky.rules["weather"]["kinds"][part["id"]]
			var box := Rect2(_x(part["start"]), 20, _x(part["end"]) - _x(part["start"]) - 2.0, 34)
			var color := Color.html(info["icon"])
			draw_rect(box, Color(color, 0.30))
			draw_rect(Rect2(box.position, Vector2(box.size.x, 3)), color)
			_fit(box, info["name"], 42.0)
		var y := 60.0
		for line in rows():
			_write(Vector2(0, y + 14), line["name"], Style.MUTED, NAMES - 8.0)
			draw_line(Vector2(NAMES, y + 9), Vector2(size.x, y + 9), Color(1, 1, 1, 0.06), 1.0)
			for bar: Array in line["bars"]:
				var box := Rect2(_x(bar[0]), y, _x(bar[1]) - _x(bar[0]), 18)
				if box.size.x < 2.0:
					continue
				draw_rect(box, Color(line["color"], 0.42))
				_fit(box, bar[2], y + 14.0)
			y += 21.0


	func _fit(box: Rect2, words: String, base: float) -> void:
		if Style.font(600).get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x < box.size.x - 10.0:
			_write(Vector2(box.position.x + 6, base), words, Style.TEXT)
