extends "res://tests/support/expansion_test.gd"
## Hunger, meals, cooking, sleeping, the bag after a fall or a knock-out, and saving all of it. Headless.
## --only=hunger,cooking,bed,bags,saving

var said: Array[String] = []


func _run() -> void:
	var parts := String(options.get("only", "hunger,cooking,bed,bags,saving")).split(",")
	main.creatures.spawning = false
	main.atmosphere.day_minutes = 0.0
	main.atmosphere.time_of_day = 12.0
	listen()
	for part in parts:
		await stand_on_grass()
		await call(part)


func listen() -> void:
	said.clear()
	main.building.message.connect(func(text: String) -> void: said.append(text))


func stand_on_grass() -> void:
	main.player.velocity = Vector3.ZERO
	main.player.global_position = Vector3(4, main.world.ground_height(4, 6) + 0.1, 6)
	await wait(20)


func put(id: String, at: Vector3, style := "") -> Node3D:
	var def: Dictionary = main.building.definition(id)
	at.y = main.world.ground_height(at.x, at.z)
	var body: Node3D = main.building._put({ "id": id, "style": style if style != "" else def["styles"].keys()[0], "building": null, "at": Transform3D(Basis.IDENTITY, at), "on": null })
	main.building.built.emit(id, body)
	return body


## Empties the stomach and the pockets to what is given.
func state(hunger: float, health: float, things := {}) -> void:
	for id: String in main.building.items:
		main.building.inventory[id] = 0
	give(things)
	main.survival.hunger = hunger
	main.survival.effects.clear()
	main.player.health = health
	main.player.stamina = 100.0
	main.player._calm = 0.0
	main.survival.tick(0.0)


# --- Hunger -----------------------------------------------------------------

func hunger() -> void:
	var s: Node3D = main.survival
	var b: Node3D = main.building
	var player: CharacterBody3D = main.player
	check(s.hunger > 98.0 and main.hud._bars.size() == 1 and main.hud._bars[0].visible, "a new home starts with a full stomach and a third bar (%.1f)" % s.hunger)
	state(100.0, 100.0)
	var minutes := 0.0
	while s.hunger > 0.0 and minutes < 60.0:
		s.tick(6.0)
		minutes += 0.1
	check(minutes >= 25.0 and minutes <= 30.0, "it lasts %.1f minutes" % minutes)
	state(100.0, 100.0)
	s.tick(60.0)
	var slow: float = 100.0 - s.hunger
	s.hunger = 100.0
	s.tick(60.0, 1.0)
	check(100.0 - s.hunger > slow * 1.2, "running makes hungry faster")
	state(100.0, 100.0)
	Input.action_press("sprint")
	Input.action_press("move_forward")
	await wait(3)
	check(player.hurried, "the player says that it runs")
	Input.action_release("sprint")
	Input.action_release("move_forward")
	await wait(30)
	b.busy = true
	var before: float = s.hunger
	s.tick(60.0)
	check(s.hunger == before, "while a page is open nobody grows hungry")
	b.busy = false

	state(90.0, 60.0)
	check(player.recovery > 1.0 and player.healing == 1.0, "well fed one gets breath back faster")
	state(50.0, 60.0)
	check(player.recovery == 1.0 and player.healing == 1.0, "in between everything is as before")
	await wait(30)
	check(player.health > 61.0, "and wounds close (%.1f)" % player.health)
	said.clear()
	state(19.0, 60.0)
	s.tick(1.0)
	s.tick(1.0)
	await wait(30)
	check(player.recovery < 1.0 and is_equal_approx(player.health, 60.0), "hungry, breath comes slower and wounds stay (%.1f)" % player.health)
	check(said.size() == 1, "which is said once: %s" % [said])
	said.clear()
	state(0.0, 60.0)
	for i in 100:
		s.tick(6.0)
	check(player.health == 20.0 and said.size() == 1, "an empty stomach takes health down to 20 and never kills (%.1f)" % player.health)
	player.health = 12.0
	s.tick(60.0)
	check(player.health == 12.0, "and nothing from those who have less")

	# Eating.
	state(50.0, 100.0, { "berry": 5 })
	check(b.consume("berry") and is_equal_approx(s.hunger, 62.0), "a berry feeds 12 without any wound")
	state(100.0, 100.0, { "berry": 5, "roast_meat": 1 })
	check(not b.consume("berry") and b.count("berry") == 5, "full and well, a berry stays where it is")
	check(b.consume("roast_meat") and s.effects.has("warmth"), "but a dish can be eaten for what it does")
	check(b.count("roast_meat") == 0 and is_equal_approx(player.protection, 0.2), "warmth takes a fifth off a blow")
	player.health = 100.0
	player._shield = 0.0
	player.take_damage(20.0, player.global_position + Vector3.RIGHT)
	check(is_equal_approx(player.health, 84.0), "so 20 become %.0f" % (100.0 - player.health))
	give({ "roast_meat": 1 })
	player.health = 100.0
	check(not b.consume("roast_meat"), "a second one at once would be a waste")
	await wait(60)
	for case: Array in [
			[60.0, 100.0, { "berry": 9, "honey": 9, "sky_feast": 1, "tonic": 1 }, "berry", "a little hungry"],
			[20.0, 100.0, { "berry": 9, "ration": 1, "tonic": 1 }, "ration", "very hungry"],
			[20.0, 100.0, { "berry": 9, "hearty_stew": 1, "tonic": 1 }, "hearty_stew", "very hungry with a stew"],
			[100.0, 85.0, { "berry": 9, "ration": 1, "hearty_stew": 1 }, "berry", "a scratch"],
			[100.0, 40.0, { "berry": 9, "ration": 1, "sky_feast": 1 }, "ration", "a deep wound"],
			[100.0, 15.0, { "berry": 9, "tonic": 1 }, "tonic", "nearly gone"],
			[100.0, 90.0, { "tonic": 1, "sky_feast": 1 }, "", "only what is too good"],
			[100.0, 100.0, { "berry": 9 }, "", "nothing wrong"],
			[40.0, 100.0, { "meat": 9 }, "", "raw meat only"]]:
		state(case[0], case[1], case[2])
		check(s.best_food() == case[3], "%s: H takes '%s' %s" % [case[4], s.best_food(), s.why_no_food() if case[3] == "" else ""])
	state(40.0, 100.0, { "meat": 9 })
	b.eat()
	check(b.count("meat") == 9 and not b.item("meat").has("verb"), "raw meat is no food")
	# A thing that another system adds later.
	b.items["moonpear"] = { "id": "moonpear", "name": "Moonpear", "group": "food", "verb": "Eat", "feeds": 18, "about": "" }
	state(80.0, 100.0, { "moonpear": 2 })
	check(s.best_food() == "moonpear" and b.consume("moonpear") and is_equal_approx(s.hunger, 98.0), "a new fruit works from its data alone")
	b.items.erase("moonpear")
	b.inventory.erase("moonpear")

	state(50.0, 100.0)
	s.effects = { "content": 100.0, "vigour": 100.0, "mending": 100.0 }
	s.tick(60.0)
	check(is_equal_approx(50.0 - s.hunger, slow * 0.5) and player.effort < 0.7 and player.healing == 2.0, "content halves hunger, vigour saves breath, mending heals twice as fast")
	s.tick(60.0)
	check(s.effects.is_empty() and player.effort == 1.0, "and all of it ends")
	state(100.0, 100.0)


# --- Cooking ----------------------------------------------------------------

func cooking() -> void:
	var s: Node3D = main.survival
	var b: Node3D = main.building
	var c: Node3D = s.cooking
	var fire := put("campfire", Vector3(6, 0, 8))
	check(use_text(fire) == "Cook", "a campfire offers to cook")
	check(c.dishes.size() >= 6 and c.dishes.size() <= 12, "%d dishes" % c.dishes.size())
	for dish: Dictionary in c.dishes:
		var thing: Dictionary = b.item(dish["id"])
		var style: Script = load("res://scripts/ui/hud_style.gd")
		var props: Script = load("res://scripts/world/world_props.gd")
		var mesh: Mesh = props.in_hand(dish["id"])
		check(thing.has("dish") and thing["about"] != "" and float(thing["feeds"]) > 0.0 and thing["effects"].keys().all(func(k: String) -> bool: return s.rules["effects"].has(k))
				and style.more_art.has(dish["id"]) and mesh != null and mesh.get_aabb().get_longest_axis_size() < 0.4 and b.handy(dish["id"]), "%s is complete" % thing["name"])
		for what: String in dish["needs"]:
			check(what == "any fruit" or b.items.has(what), "%s needs %s, which exists" % [thing["name"], what])
	for id: String in ["sunplum", "emberfig", "mistpear", "duskmelon"]:
		check(c.is_fruit(id), "%s from the trees is fruit" % id)
	check(c.is_fruit("berry") and not c.is_fruit("honey") and not c.is_fruit("ration") and not c.is_fruit("tonic") and not c.is_fruit("roast_meat") and not c.is_fruit("meat"), "berries are fruit, prepared food is not")
	state(100.0, 100.0, { "meat": 3, "berry": 2, "honey": 1 })
	b.items["moonpear"] = { "id": "moonpear", "name": "Moonpear", "group": "food", "verb": "Eat", "feeds": 18, "about": "" }
	b.inventory["moonpear"] = 4
	var skewer: Dictionary = c.definition("fruit_skewer")
	check(c.has("any fruit") == 6 and c._ingredients(skewer) == { "moonpear": 3 } or c._ingredients(skewer) == { "moonpear": 2, "berry": 1 }, "any fruit counts them together and takes what there is most of: %s" % c._ingredients(skewer))
	b.items.erase("moonpear")
	b.inventory.erase("moonpear")
	check(c.problem(skewer, fire) == "Needs 3 any fruit", "says what is missing: %s" % c.problem(skewer, fire))
	use(fire)
	await wait(10)
	check(main.hud._open_page == "Cook" and b.busy, "the page opens")
	var roast: Dictionary = c.definition("roast_meat")
	check(c.start(roast, fire) and c.start(roast, fire) and c.start(roast, fire), "three dishes at once")
	check(b.count("meat") == 0 and c.fires[fire].size() == 3 and fire.get_node("Cooking").visible, "the meat lies over the fire, and one sees it")
	b.inventory["meat"] = 5
	check(c.problem(roast, fire) == "The fire is full" and not c.start(roast, fire), "a fourth has no room")
	await wait(120)
	check(c.fires[fire][0]["left"] < 8.5, "it cooks while the page is open (%.1f s left)" % c.fires[fire][0]["left"])
	main.hud.close_page()
	c.tick(20.0)
	check(b.count("roast_meat") == 3 and c.fires[fire].is_empty() and not fire.get_node("Cooking").visible, "the dishes go into the inventory")
	check("Roast Meat is ready" in said, "with a message")
	c.start(roast, fire)
	b.remove(fire)
	await wait(20)
	check(b.count("meat") == 5 and c.fires.is_empty(), "taking the fire down gives back what was on it (%d meat)" % b.count("meat"))


# --- Sleeping ---------------------------------------------------------------

func bed() -> void:
	var s: Node3D = main.survival
	var b: Node3D = main.building
	var player: CharacterBody3D = main.player
	var first: Vector3 = s.wake_place()
	check(first == player.spawn_point, "without a bed one wakes up in the middle of home")
	for style: String in ["wood", "stone"]:
		check(b.definition("bed")["styles"].has(style), "a bed of %s" % style)
	var bed_part := put("bed", Vector3(12, 0, 12))
	await wait(5)
	main.atmosphere.time_of_day = 12.0
	check(use_text(bed_part) == "Rest here", "by day: %s" % use_text(bed_part))
	var day: float = main.sky.day
	use(bed_part)
	check(main.sky.day == day and s.bed.chosen == bed_part and main.atlas.marks.has("bed"), "resting only chooses the bed and marks it")
	check(use_text(bed_part).begins_with("!"), "and then says so")
	var at: Vector3 = s.wake_place()
	check(at.distance_to(bed_part.global_position) < 2.2 and at.distance_to(bed_part.global_position) > 0.9, "one wakes up beside it (%.1f m)" % at.distance_to(bed_part.global_position))
	player._shield = 0.0
	player.take_damage(500.0, player.global_position + Vector3.RIGHT)
	await wait(20)
	check(player.global_position.distance_to(bed_part.global_position) < 2.4 and player.is_on_floor() and player.health == 100.0, "after a knock-out too")
	for around: Vector3 in [Vector3(1.4, 0, 0), Vector3(-1.4, 0, 0), Vector3(0, 0, 2.0), Vector3(0, 0, -2.0)]:
		put("crate", bed_part.global_position + around)
	await wait(5)
	at = s.wake_place()
	check(at.distance_to(bed_part.global_position) < 2.4 and at.is_finite(), "a crowded room still has a place (%.1f m, %.1f m up)" % [at.distance_to(bed_part.global_position), at.y - bed_part.global_position.y])

	# The night: over midnight, and after it.
	main.progress.unlock("sparks")
	var generator := put("generator", Vector3(18, 0, 12))
	var cell := put("battery", Vector3(21, 0, 12))
	await wait(70)
	var charge: float = main.energy._state[cell]["charge"]
	check(generator != null, "a generator and a cell stand near")
	main.world._gathered["test"] = 400.0
	for case: Array in [[21.0, 1.0], [2.0, 0.0]]:
		await stand_on_grass()
		main.sky.day = 4.0 + case[0] / 24.0
		state(80.0, 40.0)
		s.effects = { "content": 9000.0, "vigour": 60.0 }
		check(use_text(bed_part) == "Sleep until morning", "at %d o'clock one can sleep" % case[0])
		OS.delay_msec(300) # right after another page none opens
		use(bed_part)
		await wait(10)
		check(main.hud._open_page == "Sleep" and player.asleep, "it grows dark")
		var waited := 0
		while main.hud._open_page != "" and waited < 600:
			await wait(1)
			waited += 1
		check(waited < 400 and not player.asleep, "for %.1f seconds" % (waited / 60.0))
		check(is_equal_approx(main.atmosphere.time_of_day, 6.5), "it is half past six (%.2f)" % main.atmosphere.time_of_day)
		check(floori(main.sky.day) == 4 + int(case[1]), "of day %d" % floori(main.sky.day))
		await wait(40)
		check(floori(main.sky.day) == 4 + int(case[1]), "and the calendar counts nothing twice")
		check(player.health >= 70.0 and player.stamina == 100.0 and s.hunger < 69.0 and s.hunger > 66.0, "rested, and a little hungry (%.0f health, %.0f hunger)" % [player.health, s.hunger])
		check(s.effects.keys() == ["content"], "short meals are over: %s" % s.effects)
	check(float(main.energy._state[cell]["charge"]) > charge, "machines went on (%.0f to %.0f)" % [charge, main.energy._state[cell]["charge"]])
	check(float(main.world._gathered.get("test", 0.0)) < 100.0, "and so did what grows")
	main.world._gathered.erase("test")

	# Hungry people, wounds and wild ones.
	main.sky.day = 6.0 + 22.0 / 24.0
	state(4.0, 100.0)
	var trees := get_nodes_in_group("harvestable").filter(func(body: Node3D) -> bool: return body.has_meta("fruit"))
	trees.map(func(body: Node3D) -> void: body.get_meta("fruit").pick())
	s.bed.pass_night()
	check(not trees.is_empty() and trees.all(func(body: Node3D) -> bool: return body.get_meta("fruit").ripe()), "%d picked fruit trees bear again in the morning" % trees.size())
	check(s.hunger == 4.0 and main.sky.day > 7.0, "nobody starves in bed")
	main.sky.day = 7.0 + 22.0 / 24.0
	var wild: Node3D = main.creatures.add_wild("riftclaw", "home", player.global_position + Vector3(6, 0, 0), 2)
	await wait(5)
	said.clear()
	use(bed_part)
	check(main.hud._open_page == "" and said.size() == 1 and said[0].begins_with("Not with a"), "not beside a wild one: %s" % [said])
	wild.queue_free()
	main.creatures.all.erase(wild)
	await wait(5)
	await stand_on_grass()
	player.health = 100.0
	OS.delay_msec(300)
	use(bed_part)
	await wait(20)
	check(player.asleep, "alone one can")
	player._shield = 0.0
	player.take_damage(5.0, player.global_position + Vector3.RIGHT)
	await wait(60)
	check(main.hud._open_page == "" and not player.asleep and is_equal_approx(main.atmosphere.time_of_day, 22.0), "a blow wakes one up before any time has passed")
	main.atmosphere.time_of_day = 12.0

	said.clear()
	b.remove(bed_part)
	await wait(5)
	check(s.bed.chosen == null and s.wake_place() == player.spawn_point and not main.atlas.marks.has("bed"), "without the bed it is as before")
	check(said.size() == 1 and said[0].begins_with("Your bed is gone"), "with a message: %s" % [said])


# --- The bag ----------------------------------------------------------------

func bags() -> void:
	var s: Node3D = main.survival
	var b: Node3D = main.building
	var player: CharacterBody3D = main.player
	var all: Array = s.bags.bags
	state(100.0, 100.0, { "wood": 100, "stone": 53, "berry": 4, "blade": 1 })
	b.items["pick"] = { "id": "pick", "name": "Pick", "group": "gear", "hand": true, "about": "" }
	b.inventory["pick"] = 20
	player.global_position = Vector3(16, main.world.ground_height(16, 10) + 0.1, 10)
	await wait(20)
	var at := player.global_position
	said.clear()
	knock_out()
	await wait(40)
	check(b.count("wood") == 80 and b.count("stone") == 43 and b.count("berry") == 4 and b.count("pick") == 20 and b.count("blade") == 1, "a fifth is lost, tools never")
	check(all.size() == 1 and all[0]["at"].distance_to(at) < 0.6 and all[0]["things"] == { "wood": 20, "stone": 10 }, "it lies in a bag where it happened: %s" % [all])
	check(main.atlas.marks.has("bag_1") and said.any(func(t: String) -> bool: return "Your bag lies" in t), "marked, and said: %s" % [said])
	check(use_text(all[0]["node"]) == "Pick up your bag", "one can pick it up with the use key")
	player.global_position = at + Vector3(0, 0.1, 0)
	await wait(30)
	check(b.count("wood") == 100 and b.count("stone") == 53 and all.is_empty() and not main.atlas.marks.has("bag_1"), "or by walking there, and has everything again")

	# Over the edge.
	var turn: float = main.world.berth(0.0)
	var rim: float = main.world.home_rim(turn)
	var out := Vector3(cos(turn), 0, sin(turn))
	var edge := out * (rim - 3.0)
	edge.y = main.world.ground_height(edge.x, edge.z) + 0.1
	player.global_position = edge
	await wait(20)
	player.global_position = out * (rim + 60.0) + Vector3.DOWN * 26.0
	await wait(20)
	check(all.size() == 1 and all[0]["at"].distance_to(edge) < 1.5, "after a fall it lies at the edge (%.1f m from the last step)" % (all[0]["at"].distance_to(edge) if all.size() == 1 else -1.0))
	use(all[0]["node"])
	await wait(2)
	check(b.count("wood") == 100 and all.is_empty(), "the use key takes it")

	# On an island that drifts, and in the air above nothing.
	var drifting: Node3D = main.world.sky_islands.filter(func(i: Node3D) -> bool: return not i.docked)[0]
	player._safe = drifting.global_position + Vector3.UP
	player.global_position = drifting.global_position + Vector3.UP * 6.0
	knock_out()
	await wait(3)
	var lies: Vector3 = all[0]["at"]
	check(main.world.drifting_at(lies) == null and Vector2(lies.x, lies.z).length() < main.world.home_rim(atan2(lies.z, lies.x)) and absf(lies.y - main.world.ground_height(lies.x, lies.z)) < 1.0, "from a drifting island it comes to the shore of home")
	take_all()

	# More than three, and two at one place.
	b.inventory["wood"] = 1000
	b.inventory["stone"] = 0
	var sum := 0
	for i in 5:
		var spot := Vector3(-6.0 + i * 5.0, 0, 14)
		spot.y = main.world.ground_height(spot.x, spot.z)
		s.bags.put(spot, { "wood": 10 + i })
		sum += 10 + i
	check(all.size() == 3 and total(all) == sum, "never more than three bags, and nothing gets lost (%d of %d)" % [total(all), sum])
	check(all[2]["things"]["wood"] > 14, "the oldest go into the newest")
	s.bags.put(all[0]["at"] + Vector3(1, 0, 0), { "wood": 1 })
	check(all.size() == 3 and total(all) == sum + 1, "a bag beside another joins it")
	var lake := Vector3.INF
	for x in range(-60, 61, 4):
		for z in range(-60, 61, 4):
			var ground: float = main.world.ground_height(x, z)
			if main.world.water_level(Vector3(x, ground + 0.1, z)) > ground + 1.6:
				lake = Vector3(x, ground + 0.5, z)
	if lake.is_finite():
		var wet: Vector3 = s.bags._reachable(lake)
		check(wet.is_finite() and absf(wet.y - main.world.water_level(lake)) < 0.4, "in a lake it floats")
	take_all()
	# The ground goes: a bag on something that is taken down.
	var crate := put("crate", Vector3(9, 0, 9))
	await wait(3)
	s.bags.put(crate.global_position + Vector3.UP * 0.86, { "wood": 5 })
	await wait(110)
	check(all[0]["at"].y > crate.global_position.y + 0.7, "a bag lies on a crate")
	b.remove(crate)
	await wait(110)
	check(absf(all[0]["at"].y - main.world.ground_height(all[0]["at"].x, all[0]["at"].z)) < 0.3, "and comes down when that is gone")
	take_all()
	b.items.erase("pick")
	b.inventory.erase("pick")
	# Safe pockets and the vault.
	state(100.0, 100.0, { "wood": 100 })
	main.progress.unlock("soft_landing")
	await stand_on_grass()
	knock_out()
	check(b.count("wood") == 90, "what one has learned still halves it")
	take_all()


func knock_out() -> void:
	main.player._shield = 0.0
	main.player.take_damage(9999.0, main.player.global_position + Vector3.RIGHT)


func total(all: Array) -> int:
	return all.reduce(func(sum: int, bag: Dictionary) -> int: return sum + int(bag["things"].get("wood", 0)), 0)


func take_all() -> void:
	for bag: Dictionary in main.survival.bags.bags.duplicate():
		main.survival.bags.take(bag)


# --- Saving -----------------------------------------------------------------

func saving() -> void:
	var s: Node3D = main.survival
	var b: Node3D = main.building
	put("campfire", Vector3(6, 0, 8))
	var fire: Node3D = s.cooking.fires.keys()[-1]
	var bed_part := put("bed", Vector3(12, 0, 12), "stone")
	s.bed.choose(bed_part)
	state(63.0, 100.0, { "meat": 4, "berry": 6, "wood": 50 })
	s.effects = { "mending": 200.0 }
	s.cooking.start(s.cooking.definition("hearty_stew"), fire)
	s.bags.put(Vector3(-6, main.world.ground_height(-6, 14), 14), { "wood": 7, "crystal": 2 })
	check(main.save_game.save(), "the home is saved")
	var data: Dictionary = JSON.parse_string(JSON.stringify(s.save_data()))
	await start()
	listen()
	main.atmosphere.day_minutes = 0.0
	s = main.survival
	check(absf(s.hunger - 63.0) < 0.5 and absf(float(s.effects["mending"]) - 200.0) < 3.0 and main.player.healing == 2.0, "hunger and meals are as they were (%.1f, %s)" % [s.hunger, s.effects])
	check(s.bed.chosen != null and s.bed.chosen.get_meta("style") == "stone" and main.atlas.marks.has("bed"), "so is the bed")
	check(s.bags.bags.size() == 1 and s.bags.bags[0]["things"] == { "wood": 7, "crystal": 2 } and main.atlas.marks.has("bag_1"), "so is the bag")
	var pots: Array = s.cooking.fires.values()[0]
	check(pots.size() == 1 and pots[0]["dish"] == "hearty_stew" and float(pots[0]["left"]) < 20.0, "and the stew goes on")
	await wait(120)
	check(s.bags.bags.size() == 1, "the bag stays where it is")

	# Nonsense in a file.
	for bad: Dictionary in [{}, { "hunger": "x", "effects": [1], "bed": 7, "bags": { "a": 1 }, "cooking": "no" },
			{ "hunger": -50, "effects": { "nothing": 5, "vigour": -3, "warmth": 1e12 }, "bed": ["a", 1, 2], "bags": [3, { "at": [1, 2] }, { "at": [1, 2, 3], "things": { "wood": -4 } }], "cooking": [{ "at": [6, 0, 8], "pots": [{ "dish": "soap" }, 4] }] }]:
		s.load_data(bad)
		check(s.hunger >= 0.0 and s.hunger <= 100.0 and s.effects.keys().all(func(k: String) -> bool: return s.rules["effects"].has(k)), "takes a broken file (%.0f hunger)" % s.hunger)
	check(data.has_all(["hunger", "effects", "bed", "bags", "cooking"]), "all of it is in the file")
	s.load_data({})
	check(s.hunger == 100.0 and s.effects.is_empty(), "a home from before starts full")
