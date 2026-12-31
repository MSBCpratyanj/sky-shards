extends "res://tests/support/creature_test.gd"
## Game modes: Standard is exactly the balance of before, and every number of the others does what it says.
## godot --headless --fixed-fps 60 --path . --script res://tests/test_modes.gd [-- --only=numbers|harm|hunger|loss|night]

const Modes = preload("res://scripts/saves/modes.gd")
const KEYS := ["harm", "friends_harm", "fall_harm", "hunger", "effort", "loss", "guests", "climate"]

var hurt := [] # changes of health


func _run() -> void:
	building.inventory_changed.emit()
	player.health_changed.connect(func(_value: float, change: float) -> void:
		if change != 0.0:
			hurt.append(change))
	for part: String in ["numbers", "harm", "hunger", "loss", "night"]:
		if only.is_empty() or part in only:
			await call("_" + part)


func _numbers() -> void:
	check(Modes.current == "standard", "a home without a mode is played in Standard")
	check(Modes.all().keys() == ["cozy", "standard", "hard"], "three modes, from easy to hard")
	for mode: String in Modes.all():
		var row: Dictionary = Modes.all()[mode]
		check(KEYS.all(func(key: String) -> bool: return (row.get(key) is float or row.get(key) is int) and float(row[key]) >= 0.0) and row["about"] != "" and row.size() == KEYS.size() + 2, "%s has all its numbers and a text" % row["name"])
	check(KEYS.all(func(key: String) -> bool: return float(Modes.all()["standard"][key]) == 1.0), "in Standard every number is 1")
	for odd: Variant in [null, 5, "", "nightmare", ["hard"], { "hard": 1 }]:
		check(Modes.known(odd) == "standard", "%s is no mode" % str(odd))
	Modes.use("hard")
	check(Modes.number("harm") == 1.5 and Modes.number("no_such_thing") == 1.0, "a number that is not there is 1")
	# It belongs to the home.
	main.save_game.about["mode"] = "hard"
	main.save_game.save()
	Modes.use("cozy")
	await start(false)
	check(Modes.current == "hard", "the mode is saved with the home")
	main.save_game.set_mode(main.save_game.home, "standard")
	await start()
	check(Modes.current == "standard", "and can be changed")


## The health that one blow takes.
func _blow(blow: Callable) -> float:
	player.health = 100.0
	player._shield = 0.0
	var before: float = player.health
	blow.call()
	return before - player.health


func _harm() -> void:
	player.process_mode = Node.PROCESS_MODE_ALWAYS
	player.set_physics_process(false) # nothing heals meanwhile
	for row: Array in [["standard", 1.0], ["cozy", 0.35], ["hard", 1.5]]:
		Modes.use(row[0])
		player.protection = 0.0
		var plain := _blow(player.take_damage.bind(20.0, Vector3.ZERO))
		player.protection = 0.2
		var guarded := _blow(player.take_damage.bind(20.0, Vector3.ZERO))
		player.protection = 0.0
		check(plain == 100.0 - (100.0 - 20.0 * row[1]) and is_equal_approx(guarded, 16.0 * row[1]), "%s: a blow of 20 takes %.1f, with warmth %.1f" % [row[0], plain, guarded])
		var foe: Creature = creatures.add_wild("riftclaw", "home", player.global_position + Vector3(4, 0, 0), 3)
		var claw := _blow(func() -> void: creatures.moves.harm(foe, player, 1.0))
		var usual: float = foe.r.most("damage") * creatures.moves.TO_PLAYER
		check(absf(claw - minf(usual * row[1], 100.0)) < 0.001, "%s: a creature takes %.2f, usually %.2f" % [row[0], claw, usual])
		var pal := friend("mossback", player.global_position + Vector3(-4, 0, 0))
		var full: float = pal.r.health
		creatures.moves.harm(foe, pal, 1.0)
		var share: float = Modes.number("friends_harm")
		var wanted: float = foe.r.most("damage") * creatures.moves.TO_MOUNT * share * (0.5 if pal.has("guard") else 1.0)
		check(absf(full - pal.r.health - wanted) < 0.001 and (row[0] != "standard" or share == 1.0), "%s: a friend loses %.2f" % [row[0], full - pal.r.health])
		clear()
		var told := [0]
		var count := func(_harm_done: float) -> void: told[0] += 1
		player.fell_hard.connect(count)
		var fall := _blow(player._fall_harm.bind(22.0))
		player.fell_hard.disconnect(count)
		var expected: float = (22.0 - player.HARD_LANDING) * player.FALL_HARM * Modes.number("fall_harm")
		check(absf(fall - expected) < 0.001 and (told[0] == 1) == (expected > 0.0), "%s: a hard landing takes %.1f" % [row[0], fall])
		var poison := _blow(func() -> void:
			player.afflict("poison")
			player._suffer(1.0)
			player.cure())
		check(absf(poison - 2.5 * row[1]) < 0.001, "%s: poison takes %.2f in a second" % [row[0], poison])
	player.set_physics_process(true)
	player.process_mode = Node.PROCESS_MODE_INHERIT
	Modes.use("standard")


func _hunger() -> void:
	var survival: Node3D = main.survival
	survival.set_physics_process(false)
	var rule: Dictionary = survival.rules["hunger"]
	for hurried: float in [0.0, 0.3, 1.0]:
		survival.hunger = 73.125
		survival.tick(0.25, hurried)
		var pace := lerpf(1.0, float(rule["hurried"]), hurried)
		var before := maxf(73.125 - 0.25 * pace * 1.0 * 100.0 / (float(rule["minutes"]) * 60.0), 0.0) # as it was written before there were modes
		check(survival.hunger == before, "Standard: hunger is the same to the last digit (%s)" % String.num(survival.hunger, 12))
	Modes.use("hard")
	survival.hunger = 80.0
	survival.tick(60.0)
	var hard: float = 80.0 - survival.hunger
	check(absf(hard - 1.4 * 60.0 * 100.0 / (float(rule["minutes"]) * 60.0)) < 0.001, "Hard: %.1f of hunger in a minute" % hard)
	Modes.use("cozy")
	survival.hunger = 0.0
	survival.tick(0.25)
	check(survival.hunger == 100.0 and not survival.hungry() and player.healing > 0.0, "Cozy: nobody is hungry, whatever it was before")
	check(not survival._bar.is_visible_in_tree() and main.hud._stamina.position.x + main.hud._stamina.size.x > main.hud._hotbar.position.x + main.hud._hotbar.size.x - 2.0, "Cozy: the bar for it is gone, and the others share its place")
	Modes.use("standard")
	survival.tick(0.25)
	check(survival._bar.is_visible_in_tree() and survival._bar.position.x > main.hud._stamina.position.x + main.hud._stamina.size.x, "Standard: it is there")
	# Running.
	var used := {}
	var at := open_place(4.0)
	for mode: String in ["standard", "cozy", "hard"]:
		Modes.use(mode)
		survival.tick(0.25)
		place(at + Vector3.UP * 0.1)
		await wait(20)
		player.stamina = 100.0
		player.tired = false
		Input.action_press("sprint")
		Input.action_press("move_forward")
		await wait(60)
		Input.action_release("sprint")
		Input.action_release("move_forward")
		used[mode] = 100.0 - player.stamina
		await wait(5)
	check(absf(used["standard"] - player.SPRINT_COST) < 0.5, "Standard: a second at a run takes %.2f of breath" % used["standard"])
	check(absf(used["cozy"] / used["standard"] - 0.75) < 0.04 and absf(used["hard"] / used["standard"] - 1.3) < 0.04, "Cozy %.2f, Hard %.2f" % [used["cozy"], used["hard"]])
	Modes.use("standard")
	survival.set_physics_process(true)


func _loss() -> void:
	var amounts := [1, 4, 5, 9, 10, 47, 100, 333, 999999]
	var names := ["wood", "stone", "crystal", "berry", "fiber", "hide", "meat", "chitin", "honey"]
	for mode: String in ["standard", "cozy", "hard"]:
		Modes.use(mode)
		building.inventory = { "harvester_1": 1 }
		for i in names.size():
			building.inventory[names[i]] = amounts[i]
		main.survival.bags.bags.clear()
		place(open_place(3.0) + Vector3.UP * 0.1)
		await wait(20)
		building._lose_some(false)
		var fine := true
		var lost := 0
		for i in names.size():
			var usual := floori(amounts[i] * (clampf(1.0 - building.bonus("keep"), 0.0, 1.0) / 5.0) + 0.0001) # as it was before
			var now: int = amounts[i] - building.inventory[names[i]]
			lost += now
			fine = fine and (now == usual if mode == "standard" else (now == 0 if mode == "cozy" else now >= usual and now <= ceili(amounts[i] * 0.33)))
		check(fine and building.inventory["harvester_1"] == 1, "%s: %d things lost in all" % [mode, lost])
		var bags: Array = main.survival.bags.bags
		check(bags.is_empty() if mode == "cozy" else bags.size() == 1 and bags[0]["things"].values().reduce(func(a: int, b: int) -> int: return a + b) == lost, "%s: %s" % [mode, "no bag" if bags.is_empty() else "all of it lies in one bag"])
		await wait(80) # the bag is picked up again where one stands
	# Falling off the world.
	Modes.use("cozy")
	building.inventory = { "wood": 50 }
	place(Vector3(0, -24.0, 900.0))
	await until(func() -> bool: return player.global_position.y > -10.0, 5.0)
	check(building.inventory["wood"] == 50 and player.global_position.y > -10.0, "Cozy: a fall off the island costs nothing")
	Modes.use("standard")


func _night() -> void:
	var guests := func() -> int: return creatures.all.filter(func(c: Creature) -> bool: return c.night_guest and not c.leaving).size()
	main.atmosphere.time_of_day = 23.0
	creatures.spawning = true
	place(open_place(4.0) + Vector3.UP * 0.1)
	Modes.use("standard")
	creatures._next_guest = 0.5
	check(await until(func() -> bool: return guests.call() > 0, 40.0), "Standard: something comes in the dark")
	Modes.use("cozy")
	await wait(20)
	check(guests.call() == 0, "Cozy: those that are there go away")
	creatures._next_guest = 0.5
	var seen := [0]
	for i in 100:
		await wait(60)
		seen[0] = maxi(seen[0], guests.call())
		player.health = 100.0
	check(seen[0] == 0, "Cozy: nobody comes in 100 seconds of night")
	main.discovery.here = "home"
	main.sky.day = 5.9
	check(main.sky.events.problem("threat") != "", "Cozy: no event brings them either (%s)" % main.sky.events.problem("threat"))
	Modes.use("standard")
	check(main.sky.events.problem("threat") == "", "Standard: it can")
