extends "res://scripts/ui/journal/page.gd"
## Friends and what each of them does now; expeditions; outposts on the far islets. Clicking a
## friend at the left puts it into the crew that is being chosen at the right.

const Parts = preload("res://scripts/ui/hud_creature.gd")

var _part := "trips"
var _type := "gathering"
var _crew: Array = [] ## uids that were chosen for the next trip
var _site := ""
var _camp := ""
var _friend := "" ## who goes to the outpost
var _sure := ""
var _clocks: Array = [] # { label, bar, text, share }: what tick() renews
var _joined := false


func refresh() -> void:
	clear()
	_clocks.clear()
	var c: Node = main.companions
	if not _joined:
		_joined = true
		c.changed.connect(_again)
		main.creatures.changed.connect(_again)
	_crew = _crew.filter(func(uid: String) -> bool: return main.creatures.find(uid) != null)
	if _friend != "" and main.creatures.find(_friend) == null:
		_friend = ""
	var line := row(20)
	add_child(line)
	_friends(line)
	line.add_child(Style.divider(true))
	var right := column(8)
	right.size_flags_horizontal = SIZE_EXPAND_FILL
	line.add_child(right)
	var tabs := row(8)
	right.add_child(tabs)
	for tab: Array in [["trips", "Expeditions"], ["posts", "Outposts"]]:
		var one := button(tab[1], func() -> void:
			_part = tab[0]
			refresh())
		one.toggle_mode = true
		Style.mark_chosen(one, 9)
		one.custom_minimum_size.x = 130
		one.set_pressed_no_signal(_part == tab[0])
		tabs.add_child(one)
	var note := text("%d of %d trips under way" % [c.trips.size(), c.slots()] if _part == "trips" else "%d of %d camps" % [c.outposts.size(), c.rules["outposts"]["sites"].size()], Style.SMALL, Style.MUTED)
	note.size_flags_horizontal = SIZE_EXPAND_FILL
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tabs.add_child(note)
	if _part == "trips":
		_trips(right)
	else:
		_posts(right)
	tick()


## The journal only looks at the inventory and at facts.
func _again() -> void:
	if is_visible_in_tree() and journal.visible:
		journal._dirty = true


func tick() -> void:
	for clock: Dictionary in _clocks:
		clock["label"].text = clock["text"].call()
		if clock.has("bar"):
			clock["bar"].get_child(0).anchor_right = clampf(clock["share"].call(), 0.0, 1.0)


# --- Friends ----------------------------------------------------------------

func _friends(parent: Control) -> void:
	var side := column(6)
	side.custom_minimum_size.x = 280
	parent.add_child(side)
	var family: Array = main.creatures.friends().map(func(n: Node3D) -> RefCounted: return n.r) + main.creatures.absent
	side.add_child(heading("Friends (%d)" % family.size()))
	if family.is_empty():
		side.add_child(text("Nobody yet. Look at a wild creature: the card beside it tells how to win it over.", Style.BODY, Style.MUTED, 240))
		return
	var list := scrolled(side, 256.0, 6)
	for r: RefCounted in family:
		list.add_child(_friend_row(r))


func _friend_row(r: RefCounted) -> Control:
	var c: Node = main.companions
	var here: Node3D = main.creatures.find(r.uid)
	var chosen: bool = r.uid in _crew if _part == "trips" else r.uid == _friend
	var problem: String = c.send_problem(r.uid)
	var node := entry("", chosen, func() -> void: _choose(r.uid))
	node.custom_minimum_size.y = 58
	node.disabled = problem != ""
	node.tooltip_text = problem
	node.add_theme_stylebox_override("disabled", node.get_theme_stylebox("normal"))
	var line := row(8)
	line.mouse_filter = MOUSE_FILTER_IGNORE
	node.add_child(line)
	line.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 5)
	line.offset_right = -11.0
	var face := Style.picture(Parts.portrait(r.species), 48.0)
	face.modulate.a = 1.0 if problem == "" else 0.45
	line.add_child(face)
	var texts := column(0)
	texts.mouse_filter = MOUSE_FILTER_IGNORE
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.size_flags_horizontal = SIZE_EXPAND_FILL
	line.add_child(texts)
	var top := row(6)
	top.mouse_filter = MOUSE_FILTER_IGNORE
	texts.add_child(top)
	var who := text(r.title(), 15, Style.TEXT, 0.0, 700)
	who.size_flags_horizontal = SIZE_EXPAND_FILL
	who.clip_text = true
	who.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	top.add_child(who)
	var rank := text(c.NUMERALS[r.rank], 12, Style.ACCENT, 0.0, 700)
	top.add_child(rank)
	var does := text("", 12, Style.MUTED if here != null else Style.SECOND)
	does.clip_text = true
	does.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	texts.add_child(does)
	_clocks.append({ "label": does, "text": func() -> String:
		var now: Node3D = main.creatures.find(r.uid)
		return "%s, level %d" % [main.creatures.task_text(now), r.level] if now != null else c.where(r.uid) })
	return node


func _choose(uid: String) -> void:
	if _part == "trips":
		if uid in _crew:
			_crew.erase(uid)
		elif _crew.size() < int(main.companions.rules["expeditions"]["crew"]):
			_crew.append(uid)
	else:
		_friend = "" if _friend == uid else uid
	refresh()


## Pictures of a crew, with a button that takes one out.
func _faces(uids: Array, size: float, pressed := Callable()) -> HBoxContainer:
	var line := row(5)
	for uid: String in uids:
		var r: RefCounted = main.creatures.known(uid)
		if r == null:
			continue
		var face := Style.picture(Parts.portrait(r.species), size)
		if not pressed.is_valid():
			line.add_child(face)
			continue
		var one := button("", pressed.bind(uid))
		one.custom_minimum_size = Vector2(size + 10, size + 6)
		one.tooltip_text = r.title()
		one.add_child(face)
		face.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 3)
		line.add_child(one)
	return line


func _items(items: Dictionary) -> HBoxContainer:
	var line := row(4)
	for thing: String in items:
		line.add_child(Style.picture(Style.resource_icon(thing), 20.0))
		line.add_child(text(str(items[thing]), Style.BODY, Style.TEXT, 0.0, 700))
	return line


# --- Expeditions ------------------------------------------------------------

func _trips(parent: Control) -> void:
	var c: Node = main.companions
	var list := scrolled(parent, 0.0, 8)
	for report: Dictionary in c.reports:
		var line := row(12)
		var texts := column(2)
		texts.size_flags_horizontal = SIZE_EXPAND_FILL
		line.add_child(texts)
		texts.add_child(text("%s: %s" % [c.trip_type(report["type"])["name"], "a good trip" if report["good"] else "it went badly"], Style.BODY, Style.SECOND if report["good"] else Style.ACCENT, 0.0, 700))
		texts.add_child(text("%s back. %s" % [c._and(PackedStringArray(report["names"])) + (" is" if report["names"].size() == 1 else " are"), "Open the report to see what they found." if report["good"] else "They need rest, but everyone is safe."], Style.SMALL, Style.MUTED))
		line.add_child(_items(report["items"]))
		var number: int = report["number"]
		line.add_child(button("Take the report", func() -> void: c.take(number)))
		list.add_child(framed(line, Vector2(14, 9), Color(Style.SECOND, 0.10)))
	for trip: Dictionary in c.trips:
		var line := row(12)
		line.add_child(_faces(trip["crew"], 38.0))
		var texts := column(4)
		texts.size_flags_horizontal = SIZE_EXPAND_FILL
		line.add_child(texts)
		texts.add_child(text(c.trip_type(trip["type"])["name"], Style.BODY, Style.TEXT, 0.0, 700))
		var way := bar(0.0, Style.SECOND, 250)
		texts.add_child(way)
		var left := text("", Style.SMALL, Style.MUTED, 0.0, 600)
		line.add_child(left)
		_clocks.append({ "label": left, "bar": way, "text": func() -> String: return "Back in %s" % c.time_text(trip["end"] - c.clock), "share": func() -> float: return (c.clock - trip["start"]) / maxf(trip["end"] - trip["start"], 0.001) })
		var number: int = trip["number"]
		line.add_child(button("Really? Little is found" if _sure == "trip %d" % number else "Call back", func() -> void:
			if _sure == "trip %d" % number:
				_sure = ""
				c.cancel(number)
			else:
				_sure = "trip %d" % number
				refresh()))
		list.add_child(framed(line, Vector2(14, 9)))
	list.add_child(heading("A new trip"))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	list.add_child(grid)
	for type: Dictionary in c.rules["expeditions"]["types"]:
		var id: String = type["id"]
		var card := entry("", id == _type, func() -> void:
			_type = id
			refresh())
		card.custom_minimum_size = Vector2(278, 64)
		var inside := column(1)
		inside.mouse_filter = MOUSE_FILTER_IGNORE
		card.add_child(inside)
		inside.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 7)
		inside.add_child(text(type["name"], Style.BODY, Style.TEXT, 0.0, 700))
		var about := text(type["about"], 12, Style.MUTED, 258)
		about.max_lines_visible = 2
		inside.add_child(about)
		grid.add_child(card)
	var type: Dictionary = c.trip_type(_type)
	var plan: Dictionary = c.plan(_type, _crew)
	var line := row(18)
	list.add_child(framed(line, Vector2(14, 11)))
	var who := column(5)
	who.custom_minimum_size.x = 300
	line.add_child(who)
	who.add_child(heading("Who goes (up to 3)"))
	if _crew.is_empty():
		who.add_child(text("Click on friends at the left. Good at it: %s." % _good_at(type["fit"]), Style.BODY, Style.MUTED, 290))
	else:
		who.add_child(_faces(_crew, 52.0, _choose))
		for team: String in plan["teams"]:
			who.add_child(text(team, Style.SMALL, Style.SECOND, 290, 600))
	var facts := column(6)
	facts.size_flags_horizontal = SIZE_EXPAND_FILL
	line.add_child(facts)
	var chance: float = plan["chance"]
	var top := row(8)
	facts.add_child(top)
	top.add_child(text("Chance", Style.SMALL, Style.MUTED, 62))
	top.add_child(bar(chance, Style.DANGER if chance < 0.45 else (Style.ACCENT if chance < 0.7 else Color("7fdc9a")), 130))
	top.add_child(text("%d %%" % roundi(chance * 100.0), Style.BODY, Style.TEXT, 0.0, 700))
	facts.add_child(_fact("Time", text(c.time_text(plan["days"]), Style.BODY, Style.TEXT, 0.0, 600)))
	if not plan["items"].is_empty():
		facts.add_child(_fact("Brings", _items(plan["items"])))
	var also: String = { "survey": "a new island or marker stones", "record": "an old writing", "friend": "a lost creature that trusts you" }.get(type.get("finds", ""), "")
	if also != "":
		facts.add_child(_fact("Finds", text(also, Style.SMALL, Style.TEXT)))
	var problem: String = c.trip_problem(_type, _crew)
	var go := column(4)
	go.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_child(go)
	var send := main_button("Send them", func() -> void:
		if c.send(_type, _crew):
			_crew = []
		refresh(), problem != "", problem)
	send.custom_minimum_size = Vector2(150, 48)
	go.add_child(send)
	if problem != "" and not _crew.is_empty():
		go.add_child(text(problem, 12, Style.ACCENT, 130))


func _fact(name: String, what: Control) -> Control:
	var line := row(8)
	line.add_child(text(name, Style.SMALL, Style.MUTED, 62))
	line.add_child(what)
	return line


## "scouts, porters": the jobs that count most for something.
func _good_at(fits: Dictionary) -> String:
	const NAMES := { "wood": "woodcutters", "stone": "stone breakers", "crystal": "crystal seekers", "farm": "gardeners", "heal": "healers", "make": "makers", "haul": "porters", "scout": "scouts", "guard": "guards", "hunt": "hunters" }
	var names := PackedStringArray()
	for job: String in fits:
		if float(fits[job]) >= 0.7:
			names.append(NAMES[job])
	return ", ".join(names)


# --- Outposts ---------------------------------------------------------------

func _posts(parent: Control) -> void:
	var c: Node = main.companions
	if not progress.knows("outposts"):
		parent.add_child(text("Creatures can keep a camp on a far islet and send home what they make. Research Outposts first; it needs Travellers.", 14, Style.ACCENT, 850))
	var sites := row(8)
	parent.add_child(sites)
	for site: Dictionary in c.rules["outposts"]["sites"]:
		var id: String = site["id"]
		if _site == "":
			_site = id
		var has: bool = c.outposts.has(id)
		var card := entry("", id == _site, func() -> void:
			_site = id
			_camp = ""
			_sure = ""
			refresh())
		card.custom_minimum_size = Vector2(0, 62)
		var inside := column(2)
		inside.mouse_filter = MOUSE_FILTER_IGNORE
		card.add_child(inside)
		inside.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 8)
		var open: bool = c.site_problem(id) == ""
		inside.add_child(text(site["name"], Style.BODY, Style.TEXT if open or has else Style.MUTED, 0.0, 700))
		inside.add_child(text("%s, level %d" % [c.camp(c.outposts[id]["type"])["name"], c.outposts[id]["level"]] if has else ("Free" if open else "Not yet"), 12, Style.SECOND if has else Style.MUTED))
		sites.add_child(card)
	var box := column(8)
	var frame := framed(box, Vector2(16, 12), Style.CELL.darkened(0.12))
	frame.size_flags_vertical = SIZE_EXPAND_FILL
	scrolled(parent).add_child(frame)
	var place: Dictionary = c.site(_site)
	var top := row(12)
	box.add_child(top)
	top.add_child(text(place["name"], 24, Style.TEXT, 0.0, 700))
	var about := text(place["about"] + " Best for: %s." % str(c.camp(place["good"])["name"]).to_lower(), Style.SMALL, Style.MUTED)
	about.size_flags_vertical = SIZE_SHRINK_CENTER
	top.add_child(about)
	if c.outposts.has(_site):
		_post(box, _site)
	else:
		_found(box, _site)


func _found(box: Control, id: String) -> void:
	var c: Node = main.companions
	if _camp == "":
		_camp = c.site(id)["good"]
	box.add_child(heading("What it is for"))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	box.add_child(grid)
	for type: Dictionary in c.rules["outposts"]["types"]:
		var type_id: String = type["id"]
		var card := entry("", type_id == _camp, func() -> void:
			_camp = type_id
			refresh())
		card.custom_minimum_size = Vector2(268, 70)
		var inside := column(1)
		inside.mouse_filter = MOUSE_FILTER_IGNORE
		card.add_child(inside)
		inside.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 7)
		inside.add_child(text(type["name"], Style.BODY, Style.TEXT, 0.0, 700))
		inside.add_child(text(type["about"], 12, Style.MUTED, 250))
		grid.add_child(card)
	var line := row(16)
	box.add_child(line)
	var who := column(5)
	who.custom_minimum_size.x = 330
	line.add_child(who)
	who.add_child(heading("Who goes first"))
	if _friend == "":
		who.add_child(text("Click on a friend at the left. Good at it: %s." % _good_at(c.camp(_camp)["fit"]), Style.BODY, Style.MUTED, 320))
	else:
		who.add_child(_faces([_friend], 52.0, _choose))
	var cost := column(8)
	cost.size_flags_horizontal = SIZE_EXPAND_FILL
	line.add_child(cost)
	cost.add_child(heading("Costs"))
	cost.add_child(price(c.rules["outposts"]["price"][0], main.building.inventory))
	var problem: String = c.found_problem(id, _camp, _friend)
	cost.add_child(main_button("Found the outpost", func() -> void:
		if c.found(id, _camp, _friend):
			_friend = ""
		refresh(), problem != "", problem))
	if problem != "":
		cost.add_child(text(problem, Style.SMALL, Style.ACCENT, 300))


func _post(box: Control, id: String) -> void:
	var c: Node = main.companions
	var post: Dictionary = c.outposts[id]
	var type: Dictionary = c.camp(post["type"])
	var line := row(22)
	box.add_child(line)
	var left := column(8)
	left.custom_minimum_size.x = 340
	line.add_child(left)
	left.add_child(text("%s, level %d" % [type["name"], post["level"]], Style.BODY, Style.SECOND, 0.0, 700))
	left.add_child(heading("Crew (%d of %d). Click to call home" % [post["crew"].size(), post["level"]]))
	if post["crew"].is_empty():
		left.add_child(text("Nobody is there, so nothing is made.", Style.BODY, Style.ACCENT, 330))
	else:
		left.add_child(_faces(post["crew"], 52.0, func(uid: String) -> void: c.recall(uid)))
	if post["crew"].size() < int(post["level"]):
		var problem: String = c.assign_problem(id, _friend) if _friend != "" else "Click on a friend at the left"
		left.add_child(button("Send %s there" % main.creatures.known(_friend).title() if _friend != "" else "Send somebody there", func() -> void:
			c.assign(id, _friend)
			_friend = ""
			refresh(), problem != "", problem))
	left.add_child(heading("Supplies for a day"))
	var supplies := row(10)
	left.add_child(supplies)
	supplies.add_child(price(c.rules["outposts"]["upkeep"], main.building.inventory))
	supplies.add_child(button("Sent every day" if post["supplies"] else "Not sent", func() -> void: c.set_supplies(id, not post["supplies"])))
	left.add_child(text("Without supplies it works at half speed. Nothing breaks." if not post["hungry"] else "No supplies: it works at half speed.", Style.SMALL, Style.MUTED if not post["hungry"] else Style.ACCENT, 330))
	var right := column(8)
	right.size_flags_horizontal = SIZE_EXPAND_FILL
	line.add_child(right)
	right.add_child(heading("Makes in a day"))
	var makes: Dictionary = c.output(id)
	var goods := {}
	for thing: String in makes:
		goods[thing] = "%.1f" % makes[thing]
	if goods.is_empty():
		right.add_child(text("Nothing. It helps the other camps.", Style.BODY, Style.MUTED))
	else:
		right.add_child(_goods(goods))
	right.add_child(heading("In store"))
	var full := row(10)
	right.add_child(full)
	full.add_child(bar(float(c.stored(id)) / c.room(id), Style.SECOND, 150))
	full.add_child(text("%d of %d" % [c.stored(id), c.room(id)], Style.SMALL, Style.TEXT, 0.0, 600))
	right.add_child(_goods(post["store"]) if not post["store"].is_empty() else text("Empty", Style.BODY, Style.MUTED))
	var bring := row(10)
	right.add_child(bring)
	var problem: String = c.bring_problem(id)
	bring.add_child(main_button("Bring it home", func() -> void: c.bring(id), problem != "", problem))
	if problem != "":
		bring.add_child(text(problem, Style.SMALL, Style.MUTED))
	var carrier: RefCounted = c.carrier(id)
	right.add_child(text("%s brings everything home once a day." % carrier.title() if carrier != null else "A friend that flies or hauls would bring it home every day.", Style.SMALL, Style.SECOND if carrier != null else Style.MUTED, 330))
	var last := row(12)
	box.add_child(last)
	var cost: Dictionary = c.upgrade_price(id)
	if not cost.is_empty():
		var short: String = progress.have(cost)
		last.add_child(button("Make it larger", func() -> void: c.upgrade(id), short != "", "Not enough " + short))
		last.add_child(price(cost, main.building.inventory))
		last.add_child(text("One more friend, more room, faster work", Style.SMALL, Style.MUTED))
	var gap := Control.new()
	gap.size_flags_horizontal = SIZE_EXPAND_FILL
	last.add_child(gap)
	last.add_child(button("Really give it up?" if _sure == id else "Give it up", func() -> void:
		if _sure == id:
			_sure = ""
			c.abandon(id)
			refresh()
		else:
			_sure = id
			refresh()))


## Things with pictures; knowledge and maps in words.
func _goods(goods: Dictionary) -> HBoxContainer:
	var line := row(5)
	for thing: String in goods:
		if thing in ["knowledge", "map"]:
			line.add_child(text("%s %s" % [goods[thing], "knowledge" if thing == "knowledge" else "maps"], Style.BODY, Style.TEXT, 0.0, 700))
			continue
		line.add_child(Style.picture(Style.resource_icon(thing), 22.0))
		line.add_child(text(str(goods[thing]), Style.BODY, Style.TEXT, 0.0, 700))
	return line
