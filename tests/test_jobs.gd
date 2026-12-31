extends "res://tests/support/creature_test.gd"
## Jobs of tamed creatures at home: hauling into crates, driving machines, gardens, and guarding in the dark.
## --only=haul,crates,power,garden,guard,save

const Page = preload("res://scripts/ui/pages/hud_friend.gd")

var at := Vector3.ZERO


func _run() -> void:
	at = open_place(6.0)
	place(at + Vector3(0, 0.1, 16.0))
	for part: String in ["haul", "crates", "power", "garden", "guard", "save"]:
		if only.is_empty() or part in only:
			print("-- " + part)
			clear()
			for body: Node3D in building.placed_parts():
				building.remove(body)
			main.atmosphere.time_of_day = 12.0
			await wait(80)
			await call("_" + part)


func put(id: String, to: Vector3) -> Node3D:
	var def: Dictionary = building.definition(id)
	var ground: Dictionary = creatures._ray(to + Vector3.UP * 6.0, to + Vector3.DOWN * 6.0)
	var body: Node3D = building._put({ "id": id, "style": def["styles"].keys()[0], "building": null, "at": Transform3D(Basis.IDENTITY, ground["position"] if ground else to), "on": null })
	building.built.emit(id, body)
	return body


func worker(id: String, task: String, to := at) -> Creature:
	var c := friend(id, to)
	c.r.hunger = 100.0
	c.r.happiness = 90.0
	c.r.mutation = ""
	c.set_task(task)
	return c


func drop(things: Dictionary, to: Vector3) -> void:
	var from := Node3D.new()
	creatures.add_child(from)
	from.global_position = to + Vector3.UP * 0.3
	creatures.loot.drop(things, from, 0.0)
	await wait(4)
	from.queue_free()


# --- Hauling ------------------------------------------------------------------

func _haul() -> void:
	var crate := put("crate", at + Vector3(5, 0, 0))
	await wait(10)
	var c := worker("coralstrider", "transport")
	var stone: int = building.inventory["stone"]
	await drop({ "stone": 9, "hide": 3 }, at + Vector3(-6, 0, -2))
	var nearest := INF
	var seen := {}
	for i in 60 * 40:
		await physics_frame
		nearest = minf(nearest, c._flat(at + Vector3(-6, 0, -2)))
		seen[c.work.says] = true
		if main.storage.count(crate, "stone") + main.storage.count(crate, "hide") >= 12:
			break
	check(main.storage.count(crate, "stone") == 9 and main.storage.count(crate, "hide") == 3, "loot that lies around goes into the crate %s" % main.storage.crates[crate])
	check(building.inventory["stone"] == stone and creatures.loot.waiting() == 0, "and nothing of it to the player")
	check(nearest < 3.0, "it really went there (%.1f m)" % nearest)
	check(seen.has("Picks things up") and seen.has("Brings things to a crate"), "and says so: %s" % [seen.keys()])
	await until(func() -> bool: return c.work.says == "Nothing to carry", 5.0)
	check(creatures.card_of(c)["hint"].begins_with("Nothing to carry") and not c.work.trouble, "then it has nothing to carry, which is no trouble")
	# What another has gathered.
	var other := worker("shardback", "stay", at + Vector3(-5, 0, 4))
	other.r.task = "gather"
	other.r.gathers = "crystal"
	other.set_physics_process(false)
	other.r.bag = { "crystal": 20 }
	check(await until(func() -> bool: return main.storage.count(crate, "crystal") >= 20, 40.0), "what others gathered goes into the crate too")
	# The store of a machine.
	clear()
	c = worker("coralstrider", "transport")
	var machine := put("harvester", at + Vector3(-5, 0, 0))
	await wait(70)
	main.energy._state[machine]["store"] = { "wood": 15 }
	check(await until(func() -> bool: return main.storage.count(crate, "wood") >= 15, 40.0) and main.energy.stored(machine) == 0, "and what a machine has made")


func _crates() -> void:
	var c := worker("coralstrider", "transport")
	await until(func() -> bool: return c.work.says != "", 2.0) # it decides for the first time within a second
	check(c.work.says == "No crate nearby" and c.work.trouble, "without a crate it says so: %s" % c.work.says)
	var sign: Array = creatures.sign_of(c)
	check(sign[0] == "danger" and sign[1] == "No crate nearby", "and the card shows it as trouble %s" % [sign])
	var wood: int = building.inventory["wood"]
	c.r.bag = { "wood": 12 }
	await wait(20)
	check("brings it to you" in c.work.says, "with a load: %s" % c.work.says)
	check(await until(func() -> bool: return building.inventory["wood"] >= wood + 12, 60.0), "then its load goes to the player, as before")
	var crate := put("crate", at + Vector3(4, 0, 0))
	await wait(10)
	main.storage.crates[crate] = { "stone": 495 }
	c.r.bag = { "wood": 12 }
	check(await until(func() -> bool: return main.storage.filled(crate) == 500, 40.0), "a crate that is nearly full takes what fits")
	check(main.storage.count(crate, "wood") == 5 and int(c.r.bag.get("wood", 0)) == 7, "and the rest stays in the bag %s" % c.r.bag)
	wood = building.inventory["wood"]
	await wait(80)
	check(c.work.says.begins_with("All crates are full"), "now all are full: %s" % c.work.says)
	check(await until(func() -> bool: return building.inventory["wood"] >= wood + 7, 60.0), "and the player gets it")
	var g := worker("bramblekin", "gather", at)
	g.r.gathers = "wood"
	main.storage.crates[crate] = {}
	c.queue_free()
	creatures.all.erase(c)
	g.r.bag = { "wood": 32 }
	check(await until(func() -> bool: return main.storage.count(crate, "wood") >= 32, 60.0), "one who gathers brings it to the crate itself")
	g.r.bag = { "wood": 6 }
	var before: int = main.storage.count(crate, "wood")
	g.set_task("return")
	check(await until(func() -> bool: return g.r.task == "stay", 60.0) and main.storage.count(crate, "wood") == before + 6, "and so does one who goes home")


# --- Machines -----------------------------------------------------------------

func _power() -> void:
	var c := worker("stormshell", "power")
	await wait(80)
	check(c.work.says == "No machine nearby" and c.work.trouble, "without a machine: %s" % c.work.says)
	var machine := put("crusher", at + Vector3(6, 0, 0))
	building.inventory["stone"] = 500
	await wait(80)
	var energy: Node3D = main.energy
	check(await until(func() -> bool: return energy.powered(machine), 30.0), "a storm creature gives a machine without energy its power")
	check(c._flat(machine.global_position) < c.radius() + 3.2, "and stands beside it (%.1f m)" % c._flat(machine.global_position))
	check(energy.works(machine) and "Drives the" in c.work.says and "lightning" in c.work.says, "it works: %s" % c.work.says)
	energy._state[machine]["time"] = 0.0
	await wait(60 * 10)
	var with: float = energy._state[machine]["time"]
	check(with > 13.0 and with < 18.0, "half as fast again as with energy (%.0f s in 10)" % with)
	c.set_task("stay")
	await wait(60 * 5)
	check(not energy.powered(machine) and not energy.helped(machine), "it stops when nobody drives it")
	var generator := put("generator", at + Vector3(6, 0, 4))
	await wait(80)
	var plain: float = energy.makes(generator)
	c.set_task("power")
	check(await until(func() -> bool: return energy.helped(machine) or energy.helped(generator), 30.0), "it goes back to work")
	await wait(120)
	check(energy.helped(machine) != energy.helped(generator), "one creature drives one thing")
	building.remove(machine)
	await wait(30)
	check(await until(func() -> bool: return energy.helped(generator), 30.0) and energy.makes(generator) >= plain + 2.9, "a generator makes more (%.1f, else %.1f)" % [energy.makes(generator), plain])
	var second := worker("wyrmcoil", "power", at + Vector3(-3, 0, 0))
	await wait(120)
	check(second.work.says == "The machines have enough help", "a second one is not needed: %s" % second.work.says)
	c.r.hunger = 0.0
	await wait(60 * 5)
	check(c.work.says == "Too hungry to work" and c.work.trouble, "a hungry one does not work")
	check(not creatures.friends()[0].info.has("power") or Species.get_info("mossback").get("power", "") == "", "only some kinds can do it")


func _garden() -> void:
	var c := worker("rootling", "work")
	var found: bool = not creatures.bushes_near(at, 14.0).is_empty()
	await wait(40)
	if not found:
		check(c.work.says == "No garden or bushes nearby" and c.work.trouble, "without plants: %s" % c.work.says)
	var beds := [put("garden_bed", at + Vector3(5, 0, 0)), put("garden_bed", at + Vector3(-5, 0, 2))]
	var crate := put("crate", at + Vector3(0, 0, 5))
	await wait(80)
	var close := [INF, INF]
	var says := {}
	for i in 60 * 60:
		await physics_frame
		says[c.work.says] = true
		for k in 2:
			close[k] = minf(close[k], c._flat(beds[k].global_position))
	check(close[0] < 2.6 and close[1] < 2.6, "it walks from bed to bed %s" % [close])
	check(says.has("Tends the garden bed") and not says.has("No crate nearby, brings it to you"), "and says so: %s" % [says.keys()])
	main.storage.crates[crate] = {}
	main.energy._state[beds[0]]["store"] = { "berry": 12, "fiber": 6 }
	check(await until(func() -> bool: return main.storage.count(crate, "berry") >= 12, 60.0), "the harvest goes into the crate %s" % main.storage.crates[crate])


# --- Guarding -----------------------------------------------------------------

func _guard() -> void:
	var c := worker("riftclaw", "guard")
	await wait(60)
	check(c.work.says == "Rests until dark" and c.asleep(), "by day it rests: %s" % c.work.says)
	main.atmosphere.time_of_day = 0.0
	await wait(60)
	var way := 0.0
	var last := c.global_position
	for i in 60 * 12:
		await physics_frame
		way += c.global_position.distance_to(last)
		last = c.global_position
	check(way > 8.0 and c.work.says == "Goes its rounds", "at night it goes its rounds (%.0f m)" % way)
	c.r.level = 12
	c.r.health = c.r.most("health")
	var foe: Creature = creatures.add_wild("gloomskitter", "home", at + Vector3(-10, 0.3, -6), 1)
	foe.foe = null
	check(await until(func() -> bool: return c.foe == foe, 6.0), "it sees a foe that is after nobody")
	check(creatures.task_text(c) == "Fights", "the card: %s" % creatures.task_text(c))
	for i in 45:
		await wait(60)
		if not is_instance_valid(foe) or not foe.alive() or foe.dazed():
			break
		if options.has("talk"):
			print("INFO foe %.0f health, state %d, %.1f m from the post, %.1f m from the guard; guard %d, foe %s, health %.0f, blocked %.1f" % [foe.r.health, foe.state, foe._flat(c.nest()), foe._flat(c.global_position), c.state, c.foe != null, c.r.health, c._blocked])
	check(not is_instance_valid(foe) or not foe.alive() or foe.dazed(), "and beats it")
	check(await until(func() -> bool: return c._flat(c.nest()) < 16.0 and c.foe == null, 20.0), "then it goes back to its post")
	var post := worker("stormshell", "guard", at)
	check(post.r.most("damage") > float(post.info["damage"]) * post.r.genes["damage"], "guards strike harder at this")


func _save() -> void:
	var c := worker("stormshell", "power")
	var g := worker("riftclaw", "guard", at + Vector3(4, 0, 0))
	for r: Record in [c.r, g.r]:
		var back := Record.from_data(JSON.parse_string(JSON.stringify(r.to_data())))
		check(back.task == r.task, "the job %s is saved" % r.task)
	var hud: Node = main.hud
	hud._craft_closed = -1000
	hud.open_creature_page(c)
	hud._page.show_page("orders")
	await wait(5)
	var names: Array = hud._page.find_children("Order_*", "Button", true, false).map(func(b: Button) -> String: return b.name)
	check("Order_power" in names and "Order_guard" in names and "Order_transport" in names, "the orders are on its page %s" % [names])
	await wait(40)
	var doing: Node = hud._page._friend._side.get_node("Doing")
	await until(func() -> bool: return doing.get_child(1).text == creatures.sign_of(c)[1], 2.0) # it is renewed every 0.4 s
	check(doing.get_child(1).text == creatures.sign_of(c)[1], "with what it does now: %s" % doing.get_child(1).text)
	hud.close_creature_page()
	await wait(30)
