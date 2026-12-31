extends "res://tests/support/expansion_test.gd"
## The tips: the file, when they come and when not, that the card covers nothing, the page of the journal, saving, and the
## picture while a home is made. --only=file, moments, room, page, saves or loading

const Gfx = preload("res://scripts/core/gfx.gd")
const Keys = preload("res://scripts/core/keys.gd")
const Tips = preload("res://scripts/progress/tips.gd")
const Loading = preload("res://scripts/ui/loading.gd")
const Creature = preload("res://scripts/creatures/creature.gd")
const SIZES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080)]
const SCALES := [0.7, 1.0, 1.4]

var tips: Node3D


func _run() -> void:
	for part: String in ["file", "moments", "room", "page", "saves", "loading"]:
		if options.get("only", part) != part:
			continue
		if part != options.get("only", "file"):
			await start()
		tips = main.tips
		main.creatures.spawning = false
		print("--- ", part)
		await call("_" + part)


func _file() -> void:
	check(tips.tips.size() >= 45, "%d tips" % tips.tips.size())
	var wrong := PackedStringArray()
	var ids := {}
	var texts := {}
	for tip: Dictionary in tips.tips:
		var id: String = tip.get("id", "?")
		if ids.has(id) or texts.has(tip["text"]):
			wrong.append(id + " is there twice")
		ids[id] = true
		texts[tip["text"]] = true
		if tips.guide(tip["topic"]).is_empty():
			wrong.append(id + " has no guide")
		if "{" in tips.words(tip["text"] + tip["title"]) or tip["text"].length() > 170 or tip["title"].length() > 26:
			wrong.append(id + ": the text")
		if tip["when"].is_empty():
			wrong.append(id + " has no moment")
		for rule: Dictionary in tip["when"] + tip.get("unless", []):
			var fits: bool = rule.has("fact") or rule.has("event") or rule.has("tech") and not main.progress.tech(rule["tech"]).is_empty() or rule.has("item") and not main.building.item(rule["item"]).is_empty() \
					or rule.has("value") and tips.values.has(rule["value"]) or rule.has("seen") and not tips.tip(rule["seen"]).is_empty()
			if not fits:
				wrong.append("%s: %s" % [id, rule])
	check(wrong.is_empty(), "each has a theme, a short text and conditions that exist " + ", ".join(wrong))
	var odd := PackedStringArray()
	for key: String in tips.values:
		tips._now.clear()
		if not is_finite(tips.value(key)):
			odd.append(key)
	check(odd.is_empty(), "all %d numbers can be asked" % tips.values.size())
	var from := Time.get_ticks_usec()
	for i in 20:
		tips._slow.clear()
		tips.choose()
	print("INFO looking through all tips takes %.2f ms, twice a second at most" % ((Time.get_ticks_usec() - from) / 20000.0))
	for guide: Dictionary in tips.guides:
		check(ResourceLoader.exists("res://assets/pictures/%s.jpg" % guide["picture"]) and guide["text"].size() >= 3, "guide " + guide["name"])
	check(Keys.glyph("journal") in tips.words("{journal}") and tips.words("{break_block}") == "left mouse button", "texts name the keys that the player has chosen")


## Lets time pass for the tips without waiting for it.
func _pass(seconds: float) -> void:
	for i in ceili(seconds / tips.STEP):
		tips._wait = 0.0
		tips._physics_process(0.01)


func _close() -> void:
	tips.card.leave()
	for i in 60:
		await process_frame
		if tips._open == "":
			return


func _moments() -> void:
	main.creatures.spawning = false # one that comes near would be told of first
	for creature: Node3D in main.creatures.all.duplicate():
		main.creatures.gone(creature)
	main.hud._set_help(false)
	main.player._pivot.rotation.x = 0.0
	_pass(200.0)
	check(tips.seen.is_empty(), "in a test nothing comes by itself")
	tips.load_data({})
	tips.quiet = false
	_pass(20.0)
	check(tips._open == "", "not in the first seconds")
	_pass(40.0)
	check(tips._open == "gather" and tips.card.visible, "the first one: " + tips._open)
	_pass(200.0)
	check(tips.seen.size() == 1, "one at a time")
	await _close()
	check(not tips.card.visible and tips._open == "", "it goes")
	_pass(1.0)
	check(tips._open == "", "then there is a pause")
	_pass(80.0)
	check(tips._open != "" and tips._open != "gather", "the next one after it: " + tips._open)
	await _close()

	# Those that cannot wait come sooner and first.
	tips._pause = tips.rules["pause"]
	give({ "berry": 5 })
	main.player.health = 30.0
	_pass(14.0)
	check(tips._open == "hurt", "hurt, with a short pause: " + tips._open)
	main.player.health = main.player.most_health()
	await _close()

	# Never in a fight, on a page or while keys are listed.
	main.survival.hunger = 20.0
	var foe: Node3D = main.creatures.guest("ashstalker", main.player.global_position + Vector3(6, 1, 0))
	foe.foe = main.player
	foe.state = Creature.Do.FIGHT
	tips._pause = 0.0
	tips._wait = 0.0
	tips._physics_process(0.01)
	check(tips.in_fight() and tips._open == "", "not in a fight")
	tips.tell("hungry")
	tips._wait = 0.0
	tips._physics_process(0.01)
	check(not tips.seen.has("hungry"), "a fight takes the card away, and the tip comes again later")
	main.creatures.all.erase(foe)
	foe.queue_free()
	await wait(3)
	await _close()
	main.hud.open_inventory()
	tips._hurt = 99.0
	_pass(100.0)
	check(tips._open == "", "not while a page is open")
	main.hud.close_inventory()
	await wait(20)
	main.hud._set_help(true)
	_pass(100.0)
	check(tips._open == "", "not over the list of keys")
	main.hud._set_help(false)
	Gfx.instance.set_value("tips", false)
	_pass(100.0)
	check(tips._open == "", "not when they are turned off")
	Gfx.instance.set_value("tips", true)
	_pass(3.0)
	check(tips._open == "hungry", "but afterwards: " + tips._open)
	await _close()

	# Some moments of the game. Everything else counts as seen.
	tips.quiet = true # they are asked here
	var moments := {
		"tower": func() -> void: main.progress.note("built anchor_tower"),
		"glider": func() -> void:
			main.progress.unlock("glider")
			main.player._air_time = 1.5
			main.player.velocity = Vector3.UP * 3.0
			main.player.global_position += Vector3.UP * 40.0,
		"rain": func() -> void: main.sky.hold("rain"),
		"storm": func() -> void: main.sky.hold("storm"),
		"crate": func() -> void: main.progress.note("built crate"),
		"night": func() -> void: main.sky.day = 3.0 + 17.6 / 24.0,
		"pod": func() -> void:
			main.supply.drop("builder")
			main.supply.land(),
		"stone": func() -> void:
			main.progress.note("built wall", 6)
			give({ "stone": 60 }),
		"friend_full": func() -> void:
			var friend: Creature = main.creatures.add_wild("puffling" if main.creatures.Species.get_info("puffling") else "mossback", "home", main.player.global_position + Vector3(3, 0, 3), 3)
			main.creatures.befriend(friend)
			friend.r.bag = { "wood": int(friend.r.most("carry")) + 1 },
		"level": func() -> void: main.levels.level = 3,
	}
	for id: String in moments:
		for tip: Dictionary in tips.tips:
			tips.seen[tip["id"]] = tip["id"] != id
			if tip["id"] == id:
				tips.seen.erase(id)
		main.sky.hold("clear")
		tips._open = ""
		tips._pause = -1.0
		tips._now.clear()
		var before: bool = tips.fits(tips.tip(id))
		moments[id].call()
		if id in ["friend_full", "glider"]:
			await wait(3)
			main.player._air_time = 1.5 if id == "glider" else 0.0
		main.hud._notices.clear()
		if main.hud._notice:
			main.hud._notice.queue_free()
			main.hud._notice = null
		main.hud._page_open = false
		tips._now.clear()
		check(not before and tips.fits(tips.tip(id)), "the moment for: " + id)
		check(tips.choose().get("id", "") == id, "and nothing else comes: " + id)

	# What other systems can do.
	tips.values["boss_awake"] = func() -> float: return 1.0
	tips.happened("gate opened")
	check(tips.holds({ "value": "boss_awake" }) and tips.holds({ "event": "gate opened" }) and not tips.holds({ "event": "gate closed" }), "others can add numbers and events")
	check(not tips.holds({ "value": "nobody knows" }) and not tips.holds({}), "what is unknown never fits")


## Everything of the display that is seen now, apart from the card.
func _seen_parts() -> Array:
	var list := []
	for node: Control in main.hud._root.get_children() + main.hud._toasts.get_children() + [main.hud._fps_box]:
		if node == null or node == tips.card or not node.is_visible_in_tree() or node.modulate.a < 0.05 or node.size.x < 2.0 or node.size.x > main.hud._root.size.x * 0.9 and node.size.y > main.hud._root.size.y * 0.5:
			continue
		if node == main.hud._counter_row or node.get_child_count() > 1 and node.get_script() == null and node is Container:
			list.append_array(node.get_children().filter(func(one: Node) -> bool: return one is Control and one.is_visible_in_tree()))
		else:
			list.append(node)
	return list


func _room() -> void:
	main.hud._set_help(false)
	await wait(40)
	give({ "wood": 50, "stone": 60, "crystal": 70, "berry": 8, "fiber": 9, "hide": 4, "meat": 5 })
	Gfx.instance.set_value("hud_items", "always")
	var longest := ""
	for tip: Dictionary in tips.tips:
		if longest == "" or tips.words(tip["text"] + tip["title"]).length() > tips.words(tips.tip(longest)["text"] + tips.tip(longest)["title"]).length():
			longest = tip["id"]
	for area: Vector2i in SIZES:
		for scale: float in SCALES:
			root.size = area
			Gfx.instance.set_value("ui_scale", scale)
			await wait(3)
			var faults := PackedStringArray()
			for id: String in [longest, "bolts", "hook", "lost"]:
				tips.tell(id)
				await wait(4)
				await process_frame
				var card: Rect2 = tips.card.get_rect()
				var all: Rect2 = Rect2(Vector2.ZERO, main.hud._root.size)
				if not all.encloses(card):
					faults.append("%s leaves the window: %s in %s" % [id, card, all])
				if card.grow(24.0).has_point(all.size * 0.5):
					faults.append(id + " is at the crosshair")
				for node: Control in _seen_parts():
					var place := node.get_global_rect()
					if place.intersects(tips.card.get_global_rect()):
						faults.append("%s lies over %s %s" % [id, node.name, place])
				for label: Label in tips.card.find_children("*", "Label", true, false):
					if label.get_line_count() > label.get_visible_line_count() or label.size.x > card.size.x:
						faults.append(id + ": the text is cut")
			check(faults.is_empty(), "%s at %d %%: nothing is covered (the card is %s of %s)" % [area, roundi(scale * 100.0), tips.card.size, main.hud._root.size])
			for fault in faults:
				print("     ", fault)
	# A large notice at the left needs the place for a moment.
	root.size = SIZES[0]
	Gfx.instance.set_value("ui_scale", 1.4)
	await wait(3)
	tips.tell(longest)
	main.hud.show_notice("quest", "A large card with a long title", "It has a text that needs three lines at least, so that it reaches far down on a small screen, and still further.")
	await wait(20)
	var notice: Rect2 = main.hud._notice.get_global_rect()
	check(not notice.intersects(tips.card.get_global_rect()), "a tip makes room for a large notice")
	var left: float = tips.card._left
	main.hud.open_inventory()
	await wait(20)
	check(absf(tips.card._left - left) < 0.6 and not tips.card.is_visible_in_tree(), "its time stands still while a page is open")
	main.hud.close_inventory()


func _page() -> void:
	main.hud._set_help(false)
	for id: String in ["build", "turn", "crystal", "hurt"]:
		tips.tell(id)
	main.hud.open_inventory()
	main.hud.show_tab("journal")
	main.hud._journal.show_page("tips")
	await wait(3)
	check(main.hud._journal._tab == "tips", "the page Tips is open from the start")
	var page: Control = main.hud._journal._pages["tips"]
	page._chosen = "build"
	page.refresh()
	await wait(2)
	var text := _text_of(page)
	check("Stone can become crystal" in text and "A foundation starts a house" in text and "Gathering" not in text, "guide and seen tips of the theme")
	check("From above" not in text and "more tips show themselves" in text, "what was not seen is only counted")
	for guide: Dictionary in tips.guides:
		page._chosen = guide["id"]
		page.refresh()
		await wait(1)
		check(tips.words(guide["text"][0]) in _text_of(page), "guide " + guide["name"])


func _text_of(node: Node) -> String:
	var all := ""
	for label: Label in node.find_children("*", "Label", true, false):
		all += label.text + "\n"
	return all


func _saves() -> void:
	tips.tell("build")
	tips.tell("rain")
	tips._count("eaten")
	tips._minutes = 12.5
	var data: Dictionary = JSON.parse_string(JSON.stringify(tips.save_data()))
	tips.load_data({})
	check(tips.seen.is_empty() and tips._minutes == 0.0, "an old save has seen none")
	tips.load_data(data)
	check(tips.seen.keys() == ["build", "rain"] and tips._minutes == 12.5 and tips._counts["eaten"] == 1, "what was seen is kept")
	tips.load_data({ "seen": ["build", 5, null, "no such tip"], "minutes": "long", "counts": [1] })
	check(tips.seen.keys() == ["build"], "broken data is left out")
	tips.load_data(data)
	check(main.save_game.save(), "the home is saved")
	await start()
	check(main.tips.seen.has("rain") and main.tips.seen.size() == 2, "they stay seen after starting the game again")


func _loading() -> void:
	check(main.get_node_or_null("Loading") == null, "tests start without the picture")
	var plain := 1 << 30
	var with_picture := 1 << 30
	for i in 4: # the best of them, as other programs run as well
		for on: bool in [false, true]:
			Loading.forced = on
			main.queue_free()
			await wait(3)
			var from := Time.get_ticks_msec()
			main = load("res://main.tscn").instantiate()
			root.add_child(main)
			current_scene = main
			if on and i == 0:
				var picture: CanvasLayer = main.get_node_or_null("Loading")
				check(picture != null and main.hud == null, "it is there before the work begins")
				check(picture != null and "SKY SHARDS" in _text_of(picture), "with name and tip: " + _text_of(picture).replace("\n", " | "))
			while main.save_game == null or main.hud == null or main.tips == null or not main.save_game._loaded:
				await process_frame
			await wait(2) # the first steps of a new home belong to it
			if on:
				with_picture = mini(with_picture, Time.get_ticks_msec() - from)
			else:
				plain = mini(plain, Time.get_ticks_msec() - from)
	print("INFO making the home takes %d ms without the picture and %d ms with it" % [plain, with_picture])
	for i in 200:
		await process_frame
		if main.get_node_or_null("Loading") == null:
			break
	check(main.get_node_or_null("Loading") == null, "and it goes away")
	Loading.forced = false
	var began := Time.get_ticks_usec()
	var alone := Loading.new()
	root.add_child(alone)
	print("INFO the picture itself takes %.1f ms, and two frames are drawn" % ((Time.get_ticks_usec() - began) / 1000.0))
	alone.free()
	var first := Loading.pick()
	check(not first.is_empty() and Loading.pick()["id"] != first["id"], "not the same tip twice in a row")
