extends "res://tests/support/expansion_test.gd"
## Experience, levels and their knowledge, the badge, the Research page, saving, and homes from before. Headless.
## --only=rules,play,display,page,saving

const Gfx = preload("res://scripts/core/gfx.gd")
const Levels = preload("res://scripts/progress/levels.gd")

var l: Node
var p: Node
var b: Node3D


func _run() -> void:
	main.creatures.spawning = false
	take_over()
	for part: String in ["rules", "play", "display", "page", "saving"]:
		if options.get("only", "") == "" or part in String(options["only"]).split(","):
			await call(part)


func take_over() -> void:
	l = main.levels
	p = main.progress
	b = main.building


func put(id: String, at: Vector3) -> Node3D:
	at.y = main.world.ground_height(at.x, at.z)
	var body: Node3D = b._put({ "id": id, "style": b.definition(id)["styles"].keys()[0], "building": null, "at": Transform3D(Basis.IDENTITY, at), "on": null })
	b.built.emit(id, body)
	return body


## The experience that something gives.
func gain(what: Callable) -> float:
	var before: float = l.xp
	what.call()
	return l.xp - before


# --- The numbers ------------------------------------------------------------

func rules() -> void:
	# A creature that happens to be in view at once has already given its 5.
	check(l.level == 1 and l.xp <= 10.0, "a new home begins with level 1 (%.1f XP)" % l.xp)
	var sum := 0.0
	for i in range(1, l.most()):
		sum += l.needed(i)
	check(is_equal_approx(sum, l.total(l.most())) and l.total(1) == 0.0, "the way to level %d is %d XP" % [l.most(), sum])
	var gives := 0
	for i in range(2, l.most() + 1):
		gives += l.knowledge_for(i)
	var costs := 0
	for tech: Dictionary in p.research:
		costs += int(tech["cost"])
	var quests := 0
	for quest: Dictionary in p.quests:
		quests += int(quest["reward"].get("knowledge", 0))
	print("INFO levels give %d knowledge, quests %d, all technologies cost %d" % [gives, quests, costs])
	check(gives < costs / 2 and gives < quests / 2, "quests stay the main source of knowledge")
	check(l.knowledge_for(2) >= int(p.research.map(func(t: Dictionary) -> int: return int(t["cost"])).min()), "the first new level already pays for a technology")
	for kind: String in l._data["rules"]:
		var by: Dictionary = l._data["rules"][kind]
		if by.has("fresh") and (float(by["fresh"]) <= 0.0 or not by.has("least")):
			check(false, "the rule %s is complete" % kind)
	check(l.rule("docked grove") == l.rule("docked *") and l.rule("docked any").is_empty() and l.rule("visited spire")["each"] == 5.0, "a rule with a star fits every island, but no sum")
	check(is_equal_approx(Levels.value({ "each": 2.0, "first": 5.0 }, 0, 3), 11.0) and is_equal_approx(Levels.value({ "each": 2.0, "first": 5.0 }, 1, 3), 6.0), "the first one gives more")
	var by := { "each": 1.0, "fresh": 10.0, "least": 0.1 }
	var one_by_one := 0.0
	for i in 40:
		one_by_one += Levels.value(by, i, 1)
	check(is_equal_approx(one_by_one, Levels.value(by, 0, 40)) and one_by_one < 25.0, "40 at once are worth as much as one by one (%.1f)" % one_by_one)


# --- What gives experience --------------------------------------------------

func play() -> void:
	var tree: Node = get_nodes_in_group("harvestable").filter(func(n: Node) -> bool: return n.get_meta("resource") == "wood" and not n.has_meta("fruit"))[0]
	var first := gain(func() -> void: b.harvest(tree))
	check(first > 3.0 and first < 8.0, "the first tree gives %.1f XP" % first)
	b.inventory["wood"] = 400
	b.inventory["stone"] = 400
	b.inventory["crystal"] = 400
	# Machines and creatures.
	check(gain(func() -> void:
		p.note("gathered stone", 50)
		p.note("gathered any", 50)) == 0.0, "what machines bring gives nothing")
	var rock: Node3D = get_nodes_in_group("harvestable").filter(func(n: Node) -> bool: return n.get_meta("resource") == "stone")[0]
	var worker: Node3D = main.creatures.add_wild("mossback", "home", Vector3(6, main.world.ground_height(6, 6), 6), 2)
	worker.r.tamed = true
	check(gain(func() -> void: main.creatures.creature_harvests(worker, rock)) == 0.0 and worker.r.bag.has("stone"), "nor what a creature gathers by itself")
	# Building.
	var built: Array[float] = []
	for i in 6:
		built.append(gain(func() -> void: put("crate", Vector3(9, 0, 9))))
		b.remove(b.placed_parts().filter(func(n: Node) -> bool: return n.get_meta("part") == "crate" and not n.is_queued_for_deletion())[0])
	check(built[0] >= 6.0 and built.slice(1).all(func(x: float) -> bool: return x == 0.0), "putting up the same crate again gives nothing %s" % [built])
	put("crate", Vector3(9, 0, 9))
	var second := gain(func() -> void: put("crate", Vector3(11, 0, 9)))
	check(second > 0.0 and second < 1.0, "a second one a little (%.2f)" % second)
	var large := gain(func() -> void: put("generator", Vector3(12, 0, 14)))
	check(large > 15.0, "a generator more, by what it costs (%.1f)" % large)
	# Crafting.
	var bolt: Dictionary = b.recipes.filter(func(r: Dictionary) -> bool: return r["id"] == "bolt")[0]
	var one := gain(func() -> void: b.craft(bolt))
	var many := gain(func() -> void:
		for i in 100:
			b.craft(bolt))
	check(one > 8.0 and many < 45.0 and many > 5.0, "the first bolts give %.1f, a hundred more bundles %.1f" % [one, many])
	# Creatures.
	main.creatures._note("riftclaw", "beaten")
	var foe := gain(func() -> void: main.creatures._note("riftclaw", "beaten"))
	check(foe > 4.0 and gain(func() -> void: main.creatures._note("mossback", "beaten")) == 0.0, "a hostile one gives %.1f, a peaceful one nothing" % foe)
	var friend := gain(func() -> void: main.creatures._note("skyrill", "tamed"))
	var again := gain(func() -> void: main.creatures._note("skyrill", "tamed"))
	check(friend > 25.0 and again < 7.0, "a new kind of friend %.1f, another one %.1f" % [friend, again])
	# Exploring, once.
	p.facts.erase("discovered marsh")
	check(gain(func() -> void: p.mark("discovered marsh")) == 12.0 and gain(func() -> void: p.mark("discovered marsh")) == 0.0, "an island counts once")
	check(gain(func() -> void: p.find_record("home_2")) == 8.0, "a record gives 8")
	check(is_equal_approx(gain(func() -> void: p.reach("survey marsh", 50)), 15.0), "half a survey 15")
	# For others.
	check(gain(func() -> void: l.earn("hook", 3.0)) == 3.0 and gain(func() -> void: l.earn("hook", -3.0)) == 0.0 and gain(func() -> void: l.earn("hook", NAN)) == 0.0, "other systems can give some")
	l._data["rules"]["hook"] = { "each": 2.0, "first": 5.0, "fresh": 1.0, "least": 0.0 }
	check(is_equal_approx(gain(func() -> void: l.earn("hook")), 5.0 + 2.0 * log(2.0)) and gain(func() -> void: l.earn("hook")) < 1.0, "with a rule of their own")
	# New levels.
	await wait(4)
	notices.clear()
	var level: int = l.level
	var had: int = p.knowledge
	l.earn("test", l.total(level + 1) - l.xp - 0.5)
	await wait(2)
	check(l.level == level and p.knowledge == had, "nearly there is not there")
	l.earn("test", 0.6)
	await wait(2)
	check(l.level == level + 1 and p.knowledge == had + l.knowledge_for(level + 1) and notices == ["level: Level %d" % l.level], "a new level gives knowledge and one card %s" % [notices])
	notices.clear()
	had = p.knowledge
	l.earn("test", l.total(level + 5) - l.xp)
	await wait(2)
	var sum := 0
	for i in range(level + 2, level + 6):
		sum += l.knowledge_for(i)
	check(l.level == level + 5 and p.knowledge == had + sum and notices.size() == 1, "several at once pay all, with one card")
	l.earn("test", 1e9)
	had = p.knowledge
	check(l.level == l.most() and l.xp == l.total(l.most()) and l.share() == 1.0, "it ends at level %d" % l.level)
	l.earn("test", 1e9)
	check(p.knowledge == had, "after that there is no more")
	await wait(3)


# --- The badge --------------------------------------------------------------

func display() -> void:
	var hud: Node = main.hud
	var badge: Control = l.badge
	l.load_data({ "level": 12, "xp": 1300.0, "counts": {} })
	await wait(2)
	check(badge._number.text == "12" and badge.visible, "it shows the level")
	badge._gain = 0.0
	l.earn("test", 2.0)
	l.earn("test", 3.0)
	check(badge._title.text == "+5 XP", "and what came in, added up (%s)" % badge._title.text)
	await wait(150)
	check(badge._title.text == "Level", "for a moment")
	var card := { "name": "Mossback", "kind": "Mossback", "level": 3, "stage": "Baby", "tamed": false, "rarity": "common", "hostile": false, "hint": "Walk up slowly. Do not run", "charm": 0.4,
			"bars": [["Health", 1.0, "health"], ["Hunger", 0.4, "food"], ["Trust", 0.0, "trust"], ["Taming", 0.5, "effect"], ["Gentle hand", 1.0, "trust"]] }
	var mount := { "name": "Rosa", "species": "mossback", "level": 3, "health": 1.0, "stamina": 1.0, "wear": 1.0, "moves": [["primary", "Bash", 0.0, true], ["secondary", "Stomp", 0.0, true], ["special", "Bloom", 0.0, true]],
			"climbing": false, "buried": false, "mode": "fly", "air": true }
	hud._base.set_anchors_preset(Control.PRESET_TOP_LEFT)
	for window: Vector2 in [Vector2(1280, 720), Vector2(1249, 702)]: # the second is what a window of 1024 x 576 has
		hud._base.size = window
		for size: float in [0.7, 1.0, 1.4]:
			Gfx.instance.set_value("ui_scale", size)
			for state: String in ["plain", "card", "help", "riding"]:
				hud._set_help(state == "help")
				hud._creature_rows = [["E", "Ride Rosa", 0, "", false], ["T", "Ask Rosa to come along", 0, "", false], ["F", "Give Rosa honey", 0, "", false]] if state == "card" else []
				hud._refresh_prompt()
				b.select(1 if state == "plain" else -1)
				await wait(2)
				hud._card.show_card(card if state == "card" else {})
				hud._on_mount(mount if state == "riding" else {})
				hud._place_prompt()
				badge._gain = 0.0
				l.earn("test", 120.0 if size == 1.4 else 7.0)
				await wait(2)
				var spot := Rect2(badge.position, badge.size)
				var wrong := [] if Rect2(Vector2.ZERO, hud._root.size).encloses(spot) else ["outside"]
				for part: Array in [["card", hud._card], ["prompts", hud._prompt], ["quest", hud._tracker], ["keys", hud._help if state == "help" else hud._hotbar], ["health", hud._health], ["stamina", hud._stamina], ["hotbar", hud._hotbar],
						["clock", hud._dial_box], ["mount", hud._mount], ["stop", hud._stop_hint], ["counters", hud._counter_row], ["hunger", hud._bars[0]]]:
					if part[1].visible and spot.intersects(part[1].get_rect().grow(2.0)):
						wrong.append(part[0])
				check(wrong.is_empty(), "%d %% of %d x %d, %s: the badge is free %s" % [roundi(size * 100.0), window.x, window.y, state, wrong])
	hud._on_mount({})
	hud._card.show_card({})
	hud._creature_rows = []
	hud._refresh_prompt()
	Gfx.instance.set_value("ui_scale", 1.0)
	hud._base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await wait(400) # until the last new level is no longer shown
	Gfx.instance.set_value("hud_less", true)
	l.earn("test", 1.0)
	check(not badge.visible, "with a small display it is hidden")
	p.claimed.erase("level %d" % (l.level + 1)) # an earlier part may have reached it already
	l.earn("test", l.total(l.level + 1) - l.xp)
	await wait(3)
	check(badge.visible, "except for a new level")
	await wait(400)
	check(not badge.visible and badge.scale == Vector2.ONE, "for a moment")
	Gfx.instance.set_value("hud_less", false)
	check(badge.visible, "and back")


# --- The Research page ------------------------------------------------------

func page() -> void:
	var hud: Node = main.hud
	l.load_data({ "level": 4, "xp": 200.0, "counts": {} })
	p.mark("journal")
	p.knowledge = 0
	hud.open_journal("research")
	await wait(3)
	var page_: Control = hud._journal._pages["research"]
	check(p.within_reach().is_empty() and texts(page_).any(func(t: String) -> bool: return t == "Nothing to unlock right now"), "without knowledge it says so")
	check(texts(page_).any(func(t: String) -> bool: return t.begins_with("10 more knowledge for ")), "and what is next")
	check(texts(page_).has("Level 4") and texts(page_).has("35 of 85 XP, then +20 knowledge"), "it shows the level and the way to the next")
	check(hud._journal._tabs["research"].text == "Research", "the tab has no number")
	p.knowledge = 20
	hud._journal.refresh()
	await wait(2)
	var reach: Array = p.within_reach()
	check(reach.size() >= 4 and reach.all(func(t: Dictionary) -> bool: return int(t["cost"]) <= 20 and p.tech_problem(t["id"]) == ""), "20 knowledge open a choice of %d" % reach.size())
	check(hud._journal._tabs["research"].text == "Research (%d)" % reach.size(), "the tab says how many")
	var rows: Array = page_._list.get_child(0).get_children()
	check(rows.size() == reach.size(), "all are in the list")
	var id: String = reach[-1]["id"]
	rows[-1].pressed.emit()
	await wait(2)
	check(page_._chosen == id, "a click chooses one")
	var unlock: Button = page_._side.get_children().filter(func(n: Node) -> bool: return n is Button)[0]
	check(unlock.text == "Unlock" and not unlock.disabled, "with a button for it")
	unlock.pressed.emit()
	await wait(30)
	check(p.knows(id) and p.within_reach().size() != reach.size(), "it is unlocked, and there is a new choice")
	check(texts(page_).has("Already known"), "the page knows")
	l.earn("test", 3.0)
	await wait(40)
	check(page_._seen_xp == l.xp, "experience that comes in meanwhile is shown")
	hud.close_journal()
	await wait(20)


func texts(node: Node) -> Array:
	return node.find_children("*", "Label", true, false).map(func(n: Node) -> String: return n.text)


# --- Saving and older homes -------------------------------------------------

func saving() -> void:
	await wait(10)
	put("campfire", Vector3(9, 0, 6))
	put("campfire", Vector3(9, 0, 12))
	p.mark("visited spire")
	p.note("gathered wood", 60)
	p.note("tamed any")
	p.note("species tamed")
	for id: String in ["grove", "quarry", "marsh"]:
		for word: String in ["discovered", "visited", "docked"]:
			p.mark("%s %s" % [word, id])
	l.earn("test", 33.0)
	var level: int = l.level
	var xp: float = l.xp
	var had: int = p.knowledge
	var counts: Dictionary = l._counts.duplicate()
	check(main.save_game.save(), "the home is saved")
	await again()
	check(l.level == level and absf(l.xp - xp) < 0.02 and p.knowledge == had and l._counts.size() == counts.size(), "level %d, experience and knowledge come back" % level)
	check(notices.is_empty() and not messages.any(func(t: String) -> bool: return t.contains("levels")), "without a word")
	var fire: Array = b.placed_parts().filter(func(n: Node) -> bool: return n.get_meta("part") == "campfire")
	b.remove(fire[0])
	check(gain(func() -> void: put("campfire", Vector3(9, 0, 6))) == 0.0, "and nobody is paid twice for a fire")

	# A home of the last version: the same, without levels and what they paid.
	rewrite(func(data: Dictionary) -> void:
		data.erase("levels")
		data["progress"]["claimed"] = data["progress"]["claimed"].filter(func(k: String) -> bool: return not k.begins_with("level "))
		data["progress"]["knowledge"] = 50.0)
	await again()
	var pays := 0
	for i in range(2, l.level + 1):
		pays += l.knowledge_for(i)
	check(l.level >= 4 and p.knowledge == 50 + pays, "a home from before starts at level %d, with %d knowledge for it" % [l.level, pays])
	var said := messages.filter(func(t: String) -> bool: return t.contains("levels"))
	check(said.size() == 1 and notices.is_empty(), "and one message says so %s" % [said])
	level = l.level
	check(main.save_game.save(), "it is saved")
	await again()
	check(l.level == level and p.knowledge == 50 + pays, "and does not get it again")
	rewrite(func(data: Dictionary) -> void: data.erase("levels"))
	await again()
	check(l.level == level and p.knowledge == 50 + pays, "not even when its level is lost")
	# Nonsense.
	rewrite(func(data: Dictionary) -> void: data["levels"] = { "level": "x", "xp": 1e300, "counts": { "built wall": -4, "gathered wood": "many", "cooked x": 2 } })
	await again()
	check(l.level == l.most() and l.xp == l.total(l.most()) and l._counts == { "cooked x": 2.0 }, "nonsense in a file is kept within limits")
	l.load_data({ "level": 7, "xp": 5, "counts": [] })
	check(l.level == 7 and l.xp == l.total(7), "a level that was reached is never lost")


func again() -> void:
	main.save_game.enabled = false
	main.queue_free()
	await wait(3)
	main = null
	notices.clear()
	messages.clear()
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	main.creatures.spawning = false
	main.progress.notice.connect(func(kind: String, title: String, _text: String) -> void: notices.append(kind + ": " + title))
	main.progress.message.connect(func(text: String) -> void: messages.append(text))
	await wait(50)
	take_over()


func rewrite(change: Callable) -> void:
	main.save_game.enabled = false
	var path := Save.folder.path_join("home.json")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	change.call(data)
	FileAccess.open(path, FileAccess.WRITE).store_string(JSON.stringify(data))
