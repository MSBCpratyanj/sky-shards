extends "res://tests/expansion_test.gd"
## Stamina, food, the hotbar with food and tools, the inventory page, and what the display shows. Headless.

const Gfx = preload("res://scripts/gfx.gd")


func _run() -> void:
	main.creatures.spawning = false
	await stamina()
	await food()
	await hotbar()
	await page()
	await display()
	saving()


func press(code: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = down
		Input.parse_input_event(event)
		await wait(2)


func stamina() -> void:
	var player: CharacterBody3D = main.player
	player.global_position = Vector3(4, main.world.ground_height(4, 6) + 0.1, 6)
	player.velocity = Vector3.ZERO
	await wait(20)
	var turn := 0.0
	var way := func() -> void: # in circles, so that nothing is in the way for long
		turn += 0.02
		player._pivot.rotation.y = turn
	Input.action_press("sprint")
	await wait(60)
	check(player.stamina == 100.0, "standing with the key held costs nothing")
	Input.action_press("move_forward")
	var fast := 0.0
	var ran := 0
	while not player.tired and ran < 1200:
		way.call()
		await wait(1)
		ran += 1
		fast = maxf(fast, Vector2(player.velocity.x, player.velocity.z).length())
	check(fast > 7.5, "runs at %.1f m/s" % fast)
	check(ran > 660 and ran < 840, "is out of breath after %.1f s" % (ran / 60.0))
	await wait(40)
	fast = 0.0
	var walked := 0
	while player.tired and walked < 600:
		way.call()
		await wait(1)
		walked += 1
		fast = maxf(fast, Vector2(player.velocity.x, player.velocity.z).length() if player.tired else 0.0)
	check(fast < 5.5 and not player.tired, "then walks (%.1f m/s) until there is some again" % fast)
	Input.action_release("sprint")
	Input.action_release("move_forward")
	await wait(330)
	check(player.stamina == 100.0, "it comes back")
	player.stamina = 40.0
	player.set_physics_process(true)
	main.building.inventory["honey"] = 1
	check(main.building.consume("honey") and player.stamina == 100.0, "honey gives new breath")
	check(main.building.count("honey") == 0, "and is gone")


func food() -> void:
	var b: Node3D = main.building
	var player: CharacterBody3D = main.player
	var said := []
	b.message.connect(func(text: String) -> void: said.append(text))
	b.inventory.merge({ "berry": 3, "ration": 1, "tonic": 1 }, true)
	player.health = 100.0
	player.stamina = 100.0
	check(not b.consume("berry") and b.count("berry") == 3 and said.size() == 1, "nothing is eaten without need: %s" % [said])
	player.health = 80.0
	b.eat()
	check(player.health == 100.0 and b.count("berry") == 2, "H eats a berry for a scratch")
	player.health = 50.0
	b.eat()
	check(player.health == 100.0 and b.count("ration") == 0, "a ration for more")
	player.health = 20.0
	player.afflict("poison")
	b.eat()
	check(player.health == 100.0 and b.count("tonic") == 0 and not player.ailing(), "and the tonic in need, which also cures")
	check(not b.consume("tonic") and not b.consume("wood"), "what is not there, or is no food, cannot be eaten")


func hotbar() -> void:
	var b: Node3D = main.building
	var parts: int = b.hotbar.size()
	b.inventory.merge({ "berry": 2, "blade": 1 }, true)
	b.assign(6, "berry")
	b.assign(7, "blade")
	check(b.hotbar[6] == { "id": "berry", "style": "item" } and b.hotbar.size() == parts, "food goes into a slot")
	b.assign(6, "wood")
	b.assign(5, "nothing")
	check(b.hotbar[6]["id"] == "berry" and b.hotbar[5]["id"] == "roof", "materials and unknown things do not")
	b.assign(5, "berry")
	check(b.hotbar[5]["id"] == "berry" and b.hotbar[6]["id"] == "roof", "in another slot the two change places")
	b.select(5)
	await wait(6)
	check(b.held().is_empty() and b.held_item() == "berry", "with food in the hands nothing is built")
	check(main.creatures._tool == "berry", "and it is seen in the hand")
	main.player.health = 60.0
	Input.action_press("place_block")
	await wait(3)
	Input.action_release("place_block")
	check(main.player.health > 84.0 and b.count("berry") == 1, "the right button eats it (%.0f health)" % main.player.health)
	b.select(7)
	await wait(6)
	check(main.creatures._tool == "blade" and main.hud._stock(7) == -1, "the blade is held, without a number")
	b.choose("campfire", "wood")
	check(b.hotbar[7]["id"] == "blade" and b.hotbar[5]["id"] == "berry" and b.held().get("id") == "campfire", "a part from the menu leaves food and tools where they are")
	b.clear_slot(2)
	check(b.hotbar[2].is_empty() and b.selected == -1, "a slot can be emptied")
	b.select(1)
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed = true
	b._unhandled_input(wheel)
	check(b.selected == 3, "the wheel goes past it")
	b.select(2)
	check(b.selected == -1, "and its number empties the hands")
	b.choose("wall", "stone")
	check(b.hotbar[2] == { "id": "wall", "style": "stone" }, "the next part goes there")
	b.select(-1)


func page() -> void:
	var b: Node3D = main.building
	var hud: Node = main.hud
	b.inventory.merge({ "berry": 5, "hide": 0, "meat": 2 }, true)
	main.creatures.gear.append({ "uid": "x", "species": "mossback", "tier": 0, "wear": 100.0 })
	await press(KEY_I)
	check(hud._bag_open and hud._bag.visible and b.busy, "I opens the inventory")
	var ids: Array = hud._bag._things().map(func(row: Array) -> String: return row[0])
	check("meat" in ids and not "hide" in ids and "saddle mossback 0" in ids, "it shows what there is, saddles too")
	check(hud._bag._grid.get_child_count() == ids.size(), "one field for each")
	hud._bag.show_group("food")
	check(hud._bag._grid.get_child_count() == 1 and hud._bag._chosen == "berry", "only food")
	await press(KEY_1)
	check(b.hotbar[0].get("id") == "berry" and b.selected == -1, "a number puts it into the hotbar")
	var slot: Button = hud._bag._bar.get_child(4)
	slot.pressed.emit()
	await wait(2)
	check(b.hotbar[4].get("id") == "berry" and b.hotbar[0].get("id") == "floor", "so does a click on a slot")
	main.player.health = 50.0
	hud._bag._page.get_children().filter(func(c: Node) -> bool: return c is Button)[0].pressed.emit()
	check(main.player.health >= 75.0 and b.count("berry") == 4, "and it can be eaten here")
	hud.open_journal()
	hud.open_craft_menu()
	hud.open_creature_page()
	check(not hud._journal_open and not hud._craft_open and not hud._page_open, "no other page opens over it")
	await press(KEY_TAB)
	check(not hud._bag_open and not b.busy, "Tab closes it")
	await press(KEY_TAB)
	check(hud._bag_open, "and opens it")
	main.player._shield = 0.0
	main.player.take_damage(5.0, Vector3.ZERO)
	check(not hud._bag_open, "a blow closes it")
	await wait(20)


func display() -> void:
	var hud: Node = main.hud
	var b: Node3D = main.building
	for counter: Dictionary in hud._counters.values():
		counter["until"] = 0
	hud._refresh_counters()
	check(not hud._counters.values().any(func(c: Dictionary) -> bool: return c["on"]), "no counters while nothing changes")
	b.inventory["stone"] += 2
	b.inventory_changed.emit()
	check(hud._counters["stone"]["on"] and not hud._counters["wood"]["on"], "what came in is shown")
	b.select(1)
	check(hud._counters["wood"]["on"], "and what the part in the hands needs")
	b.select(-1)
	check(not hud._counters["wood"]["on"], "and no longer")
	var gfx: Node = Gfx.instance
	gfx.set_value("hud_items", "always")
	check(hud._counters["wood"]["on"] and hud._counters["crystal"]["on"], "always, if one likes that")
	gfx.set_value("hud_items", "never")
	check(not hud._counters["stone"]["on"], "or never")
	gfx.set_value("hud_items", "recent")
	var wide: float = hud._root.size.x * hud._root.scale.x
	for size: float in [0.7, 1.4]:
		gfx.set_value("ui_scale", size)
		await wait(2)
		var chip := Rect2(hud._help_chip.position, hud._help_chip.size)
		check(is_equal_approx(hud._root.scale.x, size) and absf(hud._root.size.x * size - wide) < 1.0, "the display at %d %%" % roundi(size * 100.0))
		check(not chip.intersects(Rect2(hud._hotbar.position, hud._hotbar.size)) and hud._hotbar.position.x > 0.0, "nothing overlaps there")
	gfx.set_value("ui_scale", 1.0)
	main.player.health = 100.0
	main.player.health_changed.emit(100.0, 0.0)
	main.player.refresh(100.0)
	gfx.set_value("hud_less", true)
	check(not hud._hotbar.visible and not hud._health.visible and not hud._stamina.visible and not hud._tracker.visible, "showing less hides what is not needed")
	b.select(1)
	main.player.refresh(-30.0)
	hud._show_less()
	check(hud._hotbar.visible and hud._stamina.visible and not hud._health.visible, "and shows it when it is")
	gfx.set_value("hud_less", false)
	b.select(-1)
	check(hud._tracker.visible == not main.progress.shown().is_empty() and hud._hotbar.visible, "all is back")
	await no_overlap()
	await wait(110)
	b.inventory["stone"] += 3
	b.inventory_changed.emit()
	b.inventory["stone"] += 4
	b.inventory_changed.emit()
	var title: Label = hud._counters["stone"]["title"]
	check(title.text == "+7", "gains are added up in the counter (%s)" % title.text)
	await wait(110)
	check(title.text == b.item("stone")["name"], "then its name is back")
	for i in 2:
		b.harvested.emit("wood", 4, Vector3.ZERO)
		b.harvested.emit("fiber", 1, Vector3.ZERO)
	await wait(2)
	var lines: Array = hud._gains.get_children()
	check(lines.size() == 2 and lines[0].get_child(1).text == "+8" and not lines[0].get_rect().intersects(lines[1].get_rect()), "one line for each resource above the crosshair")
	await wait(100)
	check(hud._gains.get_child_count() == 0, "and they go")
	b.harvested.emit("wood", 1, Vector3.ZERO)
	check(hud._gains.get_child(0).get_child(1).text == "+1", "the next one starts anew")


## A creature in front of the player: its card, the prompts, the quest and the list of keys keep clear of each other.
func no_overlap() -> void:
	var hud: Node = main.hud
	var wild := { "name": "Mossback", "kind": "Mossback", "level": 3, "stage": "Baby", "tamed": false, "rarity": "common", "hostile": false, "hint": "Walk up slowly. Do not run", "charm": 0.4,
			"bars": [["Health", 1.0, "health"], ["Hunger", 0.4, "food"], ["Trust", 0.0, "trust"], ["Taming", 0.5, "effect"], ["Gentle hand", 1.0, "trust"]] }
	var tame := { "name": "Rosa", "kind": "Mossback", "level": 3, "stage": "Adult", "tamed": true, "rarity": "common", "hostile": false, "hint": "Stays here",
			"bars": [["Health", 1.0, "health"], ["Food", 0.4, "food"], ["Mood", 0.5, "mood"], ["Loyalty", 0.5, "effect"]] }
	var rows := [["E", "Ride Rosa", 0, "", false], ["T", "Ask Rosa to come along", 0, "", false], ["F", "Give Rosa honey", 0, "", false], ["K", "Look after Rosa", 0, "", false]]
	hud._base.set_anchors_preset(Control.PRESET_TOP_LEFT)
	hud._base.size = Vector2(1280, 720)
	for size: float in [0.7, 1.0, 1.4]:
		Gfx.instance.set_value("ui_scale", size)
		for card: Dictionary in [wild, tame]:
			for help: bool in [false, true]:
				hud._set_help(help)
				hud._creature_rows = rows if card["tamed"] else rows.slice(2, 3)
				hud._refresh_prompt()
				await wait(2)
				hud._card.show_card(card)
				hud._place_prompt()
				var spots := {}
				for part: Array in [["card", hud._card], ["prompts", hud._prompt], ["quest", hud._tracker], ["keys", hud._help], ["health", hud._health], ["stamina", hud._stamina], ["bar", hud._hotbar], ["clock", hud._dial_box]]:
					var shown: bool = part[1].visible and (help if part[0] == "keys" else true) and (part[1].modulate.a > 0.5 or part[0] in ["prompts", "keys"])
					if shown:
						spots[part[0]] = part[1].get_rect()
				var wrong := []
				for a: String in spots:
					if not Rect2(Vector2.ZERO, hud._root.size).encloses(spots[a]):
						wrong.append("%s outside %s" % [a, spots[a]])
					for b: String in spots:
						if a < b and spots[a].intersects(spots[b]) and not (a == "bar" and b in ["health", "stamina"] or a == "clock" and b == "keys"): # they stand on it
							wrong.append("%s on %s" % [a, b])
				check(wrong.is_empty() and spots.has("card") == spots.has("prompts") and (help or spots.has("card")), "%d %%, %s, %s: everything has its place %s" % [roundi(size * 100.0), "tamed" if card["tamed"] else "wild", "keys open" if help else "keys closed", wrong])
	hud._set_help(true)
	hud._help_auto = true
	hud._place_prompt()
	check(not hud._help_open and hud._card.modulate.a == 1.0, "the list that opened by itself goes for a creature")
	hud._card.show_card({})
	hud._creature_rows = []
	hud._refresh_prompt()
	Gfx.instance.set_value("ui_scale", 1.0)
	hud._base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await wait(2)


func saving() -> void:
	var b: Node3D = main.building
	b.assign(4, "berry")
	b.clear_slot(3)
	main.player.stamina = 37.0
	var kept: Dictionary = JSON.parse_string(JSON.stringify({ "building": b.save_data(), "player": main.player.save_data() }))
	b.assign(4, "blade")
	b.assign(3, "tonic")
	main.player.stamina = 100.0
	b.load_belongings(kept["building"])
	main.player.load_data(kept["player"])
	check(b.hotbar[4] == { "id": "berry", "style": "item" } and b.hotbar[3].is_empty(), "the hotbar is kept")
	check(absf(main.player.stamina - 37.0) < 0.01, "and the stamina")
	b.load_belongings({ "hotbar": [{ "id": "wood", "style": "item" }, { "id": "berry" }, { "id": 4, "style": "item" }, null, { "id": "wall", "style": "stone" }] })
	check(b.hotbar[4] == { "id": "wall", "style": "stone" } and b.hotbar[0].get("id") != "wood", "nonsense in a file is left out")
	main.player.load_data({ "health": 50.0 })
	check(main.player.stamina == 100.0, "an older home starts rested")
