extends "res://tests/support/expansion_test.gd"
## Technology locks, the new parts, energy networks, machines, saving.


func put(id: String, at: Vector3) -> Node3D:
	var def: Dictionary = main.building.definition(id)
	at.y = main.world.ground_height(at.x, at.z)
	var body: Node3D = main.building._put({ "id": id, "style": def["styles"].keys()[0], "building": null, "at": Transform3D(Basis.IDENTITY, at), "on": null })
	main.building.built.emit(id, body)
	return body


func _run() -> void:
	var b: Node = main.building
	var p: Node = main.progress
	var e: Node = main.energy
	main.atmosphere.time_of_day = 12.0
	main.atmosphere.day_minutes = 0.0
	give({ "wood": 200, "stone": 200, "crystal": 200, "fiber": 100, "chitin": 20, "berry": 50, "honey": 9 })

	# Locks.
	var spec := { "id": "generator", "style": "stone", "building": null, "at": Transform3D(Basis.IDENTITY, Vector3(8, 1, 8)), "on": null }
	check(b.problem(spec) == "Research First Sparks first", "a generator waits for its technology")
	var recipe: Dictionary = b.recipes.filter(func(r: Dictionary) -> bool: return r["id"] == "seedling")[0]
	check(b.craft_problem(recipe) == "Research Seed Keeping first" and not b.craft(recipe), "and so do seedlings")
	for def: Dictionary in b.parts:
		if def.has("tech"):
			check(p.tech(def["tech"]).get("parts", []).has(def["id"]), "%s is named by its technology" % def["id"])
	for tech: Dictionary in p.research:
		for id: String in tech.get("parts", []):
			check(b.definition(id).get("tech") == tech["id"], "%s unlocks %s" % [tech["name"], id])
		for id: String in tech.get("recipes", []):
			check(b.recipes.any(func(r: Dictionary) -> bool: return r["id"] == id and r.get("tech") == tech["id"]), "%s unlocks the recipe %s" % [tech["name"], id])
	p.unlock("sparks")
	p.unlock("seeds")
	check(b.problem(spec) != "Research First Sparks first" and b.craft(recipe), "research opens both")

	# A network.
	var generator := put("generator", Vector3(9, 0, 9))
	var lamp := put("energy_lamp", Vector3(9, 0, 14))
	var far := put("crusher", Vector3(-5, 0, 14))
	await wait(70)
	check(e.networks.size() == 2, "far devices have their own network")
	check(not e.powered(far), "without energy a crusher stands still")
	var life: Node = e._life
	var still: PackedVector4Array = life.poses(far)
	await wait(20)
	check(not life.moving(far) and life.poses(far) == still, "and its rollers do not turn")
	check(life._all[far].power == 0.0 and life._all[generator].power == 1.0, "its lights are out, those of the generator are on")
	var relay := put("relay", Vector3(2, 0, 12))
	await wait(70)
	check(e.networks.size() == 1 and e.networks[0]["nodes"].size() == 4, "a relay connects them")
	check(e.powered(far) and is_equal_approx(e.networks[0]["makes"], 3.0), "three energy are enough for the crusher by day")
	await wait(20)
	still = life.poses(far)
	await wait(20)
	check(life.moving(far) and life.poses(far) != still, "its rollers turn")
	var turning: PackedVector4Array = life.poses(relay)
	await wait(20)
	check(life.moving(relay) and life.poses(relay) != turning, "and so does the ring of the relay")
	check(e._conduits.cable_pieces() > 10 and e._conduits.lines_shown() == -2 and not e._conduits._lines.visible, "cables lie between them, without bright lines")
	b.select(0)
	await wait(40)
	check(e._conduits.lines_shown() == -1 and e._conduits._lines.visible and e._conduits._lines.multimesh.instance_count == 3, "the bright lines show while building")
	b.select(-1)
	await wait(40)
	check(not e._conduits._lines.visible, "and go away with empty hands")
	main.atmosphere.time_of_day = 0.0
	await wait(70)
	check(int(e.powered(lamp)) + int(e.powered(far)) == 1, "at night there is too little for both")
	var cell := put("battery", Vector3(12, 0, 9))
	main.atmosphere.time_of_day = 12.0
	b.remove(far)
	await wait(40)
	e.tick(20.0)
	check(e._state[cell]["charge"] > 50.0, "a cell stores what is left over (%d)" % e._state[cell]["charge"])
	far = put("crusher", Vector3(-3, 0, 14))
	main.atmosphere.time_of_day = 0.0
	e.tick(1.0)
	check(e.powered(lamp) and e.powered(far), "and gives it back at night")
	check(p.has("powered any") and p.fact("powered most") >= 2, "the journal knows")

	# Machines.
	main.atmosphere.time_of_day = 12.0
	var stone: int = b.inventory["stone"]
	for i in 61:
		e.tick(1.0)
	check(e.stored(far) == 1 and b.inventory["stone"] == stone - 4, "the crusher makes a crystal of four stone")
	check(use_text(far) == "Take 1 crystal", "it offers it: %s" % use_text(far))
	var crystal: int = b.inventory["crystal"]
	use(far)
	check(b.inventory["crystal"] == crystal + 1 and e.stored(far) == 0, "and is emptied once")
	b.inventory["stone"] = 20
	for i in 130:
		e.tick(1.0)
	check(e.stored(far) == 0 and b.inventory["stone"] == 20, "it leaves the last twenty stones alone")
	b.inventory["stone"] = 200
	b.remove(far)
	var bed := put("garden_bed", Vector3(5, 0, 9))
	for i in 1500:
		e.tick(1.0)
	check(e.stored(bed) >= 12 and e.stored(bed) <= 15, "a garden bed stops when it is full (%d)" % e.stored(bed))
	b.remove(bed)
	var harvester := put("harvester", Vector3(5, 0, 9))
	var props := get_nodes_in_group("harvestable").size()
	for i in 100:
		e.tick(1.0)
	check(e.stored(harvester) > 0 and get_nodes_in_group("harvestable").size() < props, "a harvester gathers what stands around it")

	# Levels, wind, bench, lift.
	var before: float = e.makes(generator)
	use(generator)
	check(e.level(generator) == 2 and is_equal_approx(e.makes(generator), before * 1.5), "a generator can be improved")
	put("generator", Vector3(11, 0, 12))
	var bench := put("crystal_bench", Vector3(9, 0, 6))
	var lift := put("lift", Vector3(5, 0, 5))
	b.remove(harvester)
	harvester = put("harvester", Vector3(5, 0, 9))
	main.player.global_position = bench.global_position + Vector3(0, 0.2, 1.6)
	e.tick(1.0)
	var ration: Dictionary = b.recipes.filter(func(r: Dictionary) -> bool: return r["id"] == "ration")[0]
	var thing: String = ration["price"].keys()[0]
	check(e.powered(bench) and b.craft_price(ration, thing) == ceili(int(ration["price"][thing]) * 0.75), "a crystal bench saves a quarter")
	check(e.powered(lift) and use_text(lift) == "Send the lift up", "a lift waits: %s" % use_text(lift))
	main.player.global_position = lift.global_position + Vector3(0, 0.5, 0)
	await wait(20)
	var low: float = main.player.global_position.y
	use(lift)
	await wait(260)
	check(main.player.global_position.y > low + 7.0, "and carries the player up (%.1f m)" % (main.player.global_position.y - low))
	use(lift)
	await wait(260)
	check(main.player.global_position.y < low + 0.6, "and down again")
	for i in 60:
		e.tick(1.0)

	# What one sees follows what happens.
	main.player.global_position = Vector3(5, main.world.ground_height(5, 11) + 0.2, 11)
	e._state[harvester]["store"] = {}
	e._state[harvester]["idle"] = false
	e.tick(1.0)
	await wait(100)
	check(e.works(harvester) and life.moving(harvester), "the arm of a harvester moves while it works")
	e._state[harvester]["store"] = { "wood": 40 }
	e.tick(1.0)
	await wait(100)
	check(e.powered(harvester) and not life.moving(harvester) and life._all[harvester].full == 1.0, "it stops when it is full, and its gauge says so")
	e._state[harvester]["store"] = { "wood": 9 }
	e.tick(1.0)
	await wait(100)
	check(life.moving(harvester), "and goes on when there is room")
	check(life.moving(bench) and life._all[cell].full > 0.0 and is_equal_approx(life._all[cell].full, e._state[cell]["charge"] / e.capacity(cell)), "a cell shows its charge")
	var makers: Array = e._state.keys().filter(func(d: Node3D) -> bool: return d.get_meta("part") == "generator")
	var kept: Dictionary = main.building.definition("generator")["energy"].duplicate()
	var charged: float = e._state[cell]["charge"]
	main.building.definition("generator")["energy"]["makes"] = 0
	e._state[cell]["charge"] = 0.0
	await wait(180)
	for device: Node3D in [harvester, bench, relay]:
		still = life.poses(device)
		await wait(10)
		check(not life.moving(device) and life.poses(device) == still and life._all[device].power == 0.0, "without energy the %s goes dark and stands still" % device.get_meta("part"))
	check(e._conduits._flows.values().all(func(on: bool) -> bool: return not on), "and no pulse runs through the cables")
	main.building.definition("generator")["energy"]["makes"] = kept["makes"]
	e._state[cell]["charge"] = charged
	await wait(150)
	check(life.moving(bench) and makers.size() == 2, "with energy everything goes on")
	main.player.global_position += Vector3(0, 0, 60)
	await wait(40)
	still = life.poses(bench)
	await wait(20)
	check(life.poses(bench) == still, "far from the player nothing is moved")
	main.player.global_position = lift.global_position + Vector3(0, 0.5, 0)

	# Saving.
	e.tick(30.0)
	var charge: float = e._state[cell]["charge"]
	var store: int = e.stored(harvester)
	check(main.save_game.save(), "saved")
	await start()
	e = main.energy
	await wait(20)
	var cells: Array = e._state.keys().filter(func(d: Node3D) -> bool: return d.get_meta("part") == "battery")
	var gatherers: Array = e._state.keys().filter(func(d: Node3D) -> bool: return d.get_meta("part") == "harvester")
	check(cells.size() == 1 and absf(e._state[cells[0]]["charge"] - charge) < 6.0, "the charge is kept")
	check(gatherers.size() == 1 and e.stored(gatherers[0]) == store, "and the goods in the machines")
	check(e._state.keys().any(func(d: Node3D) -> bool: return d.get_meta("part") == "generator" and e.level(d) == 2), "and the levels")
	check(main.building.locked(main.building.definition("relay")) == "", "and the technology")
