extends "res://tests/support/expansion_test.gd"
## All five ruins: puzzles from start to end, resets, friends as another way, fragments, relics,
## the island pulled home with its ruin, resonance, and saving.


func _run() -> void:
	var r: Node = main.ruins
	var p: Node = main.progress
	give({ "wood": 400, "stone": 400, "crystal": 200, "fiber": 100, "chitin": 20, "berry": 50 })
	for one: Node3D in r.sanctums:
		var out: Vector3 = one.global_position
		check(Vector2(out.x, out.z).length() > Vector2(one.island.position.x, one.island.position.z).length() + 15.0, "%s: the ruin lies in its far part" % one.id)
		check(not one.solved() and one._core_text().begins_with("!"), "%s: closed at first" % one.id)

	await _walk("grove")
	await _walk("storm")

	# Grove.
	var grove: Node3D = r.of("grove")
	var start: Array = grove.state.duplicate()
	grove.turn_lens(0)
	grove.reset()
	check(grove.state == start, "a puzzle can be started over")
	for i in 3:
		for k in 8:
			if grove.state[i] == grove.RIGHT[i]:
				break
			use(_device(grove, "Turn the lens", i))
	check(grove.solved(), "light reaches the bloom")
	check(grove._core_text().begins_with("!The core still sleeps"), "the core wants clean ground: %s" % grove._core_text())
	_cleanse("grove")
	check(grove._core_text() == "Take the fragment", "then it gives the fragment")
	use(grove.get_node("Core"))
	use(grove.get_node("Core"))
	check(p.fact("fragments") == 1 and p.fragments() == 1, "one fragment, once")
	for i in 3:
		grove.plant(i)
	check(grove.relic_open and int(main.building.inventory["fiber"]) == 91, "three planters open the niche")
	var knew: int = p.knowledge
	grove.take_relic()
	grove.take_relic()
	check(p.has("record relic_grove") and p.knowledge == knew + 10, "a relic, once")

	# Quarry.
	var quarry: Node3D = r.of("quarry")
	check(_press_all(quarry, func(i: int) -> void: quarry.tune(i), 4), "three resonators sound alike")
	quarry.load_plate()
	check(quarry.relic_open and quarry._relic_text() == "Take the relic", "weight opens the niche")

	# Marsh.
	var marsh: Node3D = r.of("marsh")
	marsh.open_gate(2)
	check(marsh.state[0] == 0, "a wrong sluice does nothing")
	marsh.open_gate(0)
	marsh.open_gate(2)
	check(marsh.state[0] == 0, "and turns the water back")
	for i: int in marsh.ORDER:
		marsh.open_gate(i)
	check(marsh.solved(), "eye, leaf, eye, stone")
	marsh.tick(0.2)
	check(not marsh._secrets[0].visible, "hidden crystals are hidden")
	for i in 3:
		stand(marsh, marsh.HIDDEN[i] + Vector3.UP * 0.6)
		marsh.tick(0.2)
		check(marsh._secrets[i].visible, "until somebody comes close")
		use(marsh._secrets[i])
	check(marsh.relic_open, "three of them open the niche")

	# Hollow, with a friend for one of the relays.
	var hollow: Node3D = r.of("hollow")
	check(_press_all(hollow, func(i: int) -> void: hollow.touch(i), 2), "five relays")
	hollow.take_relic()
	check(p.has("record relic_hollow"), "a relic under the edge")

	# Storm: too slow, then quick.
	var storm: Node3D = r.of("storm")
	storm.charge_up(0)
	for i in 100:
		storm.tick(0.25)
	storm.charge_up(1)
	check(not storm.solved() and storm.tries == 1, "a charge does not last")
	storm.charge_up(0)
	storm.charge_up(2)
	check(storm.solved(), "three at once")
	check(p.fact("guardians") == 0, "guardians still sleep")

	await _help()
	await _home()


func _device(ruin: Node3D, text: String, index: int) -> Node:
	var found := []
	for node in ruin.get_children():
		if node.has_meta("use_text") and use_text(node) == text:
			found.append(node)
	return found[index]


## Tries every combination of presses, as a patient player would.
func _press_all(ruin: Node3D, press: Callable, notes: int) -> bool:
	var count: int = ruin.state.size()
	for code in int(pow(notes, count)):
		ruin.reset()
		var rest := code
		for i in count:
			for k in rest % notes:
				press.call(i)
				if ruin.solved():
					print("INFO %s: %d presses at most" % [ruin.id, count * (notes - 1)])
					return true
			rest /= notes
	return false


func _cleanse(id: String) -> void:
	for site: Dictionary in main.restoration.sites[id]:
		if site["kind"] == "crystal":
			main.restoration.care(id, site)


## Whether one gets from the island over the bridge to the court on foot.
func _walk(id: String) -> void:
	var ruin: Node3D = main.ruins.of(id)
	var player: CharacterBody3D = main.player
	stand(ruin, Vector3(0, 0.6, -13.2))
	await wait(40)
	check(ruin.to_local(player.global_position).y > -0.6, "%s: the edge carries (%.2f)" % [id, ruin.to_local(player.global_position).y])
	stand(ruin, Vector3(0, 1.0, -17.5))
	await wait(40)
	var on: Vector3 = ruin.to_local(player.global_position)
	check(on.y > -2.4 and player.is_on_floor(), "%s: the bridge carries (%.2f)" % [id, on.y])
	stand(ruin, Vector3(0, 0.3, 0))
	await wait(30)
	check(absf(ruin.to_local(player.global_position).y) < 0.1 and main.discovery.place_at(player.global_position) == id, "%s: the court is flat and belongs to the island" % id)
	var trouble: String = main.building.problem({ "id": "campfire", "style": "wood", "building": null, "at": Transform3D(Basis.IDENTITY, player.global_position), "on": null })
	check(trouble.begins_with("The ruins"), "%s: nothing is built there: %s" % [id, trouble])


func _help() -> void:
	var hollow: Node3D = main.ruins.of("hollow")
	main.progress.facts.erase("puzzle hollow")
	hollow.reset()
	stand(hollow, Vector3(0, 0.3, 3))
	var c: Node3D = main.creatures.guest("lanternmoth", hollow.to_global(Vector3(1, 0.5, 4)))
	main.creatures.befriend(c)
	await wait(5)
	c.global_position = hollow.to_global(Vector3(0, 0.5, 6))
	var before: Array = hollow.state.duplicate()
	hollow.touch(0)
	check(hollow.state[0] != before[0] and hollow.state[1] == before[1] and hollow.state[4] == before[4], "a Lanternmoth makes the relays easier")


# --- Docking, resonance, saving ---------------------------------------------

func _home() -> void:
	var a: Node = main.anchor
	var p: Node = main.progress
	var angle := { "hollow": deg_to_rad(18), "storm": deg_to_rad(90), "grove": deg_to_rad(-126), "quarry": deg_to_rad(-54), "marsh": deg_to_rad(162) } # the headlands of home
	var tower := Node3D.new()
	main.add_child(tower)
	tower.global_position = main.world.get_spawn_point()
	a._tower = tower
	for id: String in ["storm", "hollow", "quarry", "grove", "marsh"]:
		var island: Node3D = main.discovery.island(id)
		var goal: Transform3D = a.dock_place(island, angle[id])
		var path: Dictionary = a.make_path(island, goal)
		check(a.problem(island, goal, path) == "", "%s can come home: %s" % [id, a.problem(island, goal, path)])
		a.island = island
		a._throw(path)
		for i in 2600:
			if island.docked:
				break
			await physics_frame
		check(island.docked, "%s is home" % id)
		var ruin: Node3D = main.ruins.of(id)
		check(Vector2(ruin.global_position.x, ruin.global_position.z).length() > 24.0 + island.radius * 2.0 + 8.0, "with its ruin on the far side")
	var least := INF
	for one: Node3D in main.ruins.sanctums:
		for other: Node3D in main.world.sky_islands:
			if other != one.island:
				least = minf(least, _room(one, other))
	check(least > -1.0, "no ruin runs into another island (%.1f m)" % least)

	check(main.resonance.bonus("energy") == 0.0 and not p.has("resonance any"), "no resonance before the islands are restored")
	main.resonance.check()
	p.mark("restored hollow")
	p.mark("restored storm")
	p.mark("puzzle hollow")
	await wait(5)
	check(is_equal_approx(main.resonance.bonus("energy"), 0.4) and p.fact("resonance any") == 1, "Hollow and Storm resonate")
	p.mark("restored quarry")
	await wait(5)
	check(p.fact("resonance any") == 3 and is_equal_approx(p.bonus("gather"), 0.15), "Quarry joins with two more")
	p.unlock("attunement")
	await wait(3)
	check(is_equal_approx(main.resonance.bonus("energy"), 0.6), "attunement makes it stronger")

	check(main.save_game.save(), "saved")
	var places := {}
	for one: Node3D in main.ruins.sanctums:
		places[one.id] = one.global_position
	var knew: int = p.knowledge
	await start()
	p = main.progress
	await wait(20)
	for one: Node3D in main.ruins.sanctums:
		check(one.global_position.distance_to(places[one.id]) < 0.3, "%s: the ruin stands where it was (%.2f)" % [one.id, one.global_position.distance_to(places[one.id])])
	check(main.ruins.of("grove").solved() and main.ruins.of("grove")._core_text() == "" and p.fact("fragments") == 1, "open ruins stay open, the fragment is not there twice")
	check(main.ruins.of("quarry").relic_open and not p.has("record relic_quarry"), "a relic that was left waits")
	check(p.fact("resonance any") == 3 and p.knowledge == knew and main.resonance._arcs[2].visible, "resonance is still awake and pays only once")
	main.ruins.load_data({ "grove": 5, "quarry": { "state": [9, "x"], "relic": "?" }, "marsh": { "state": [77] } })
	check(main.ruins.of("quarry").state == [0, 3, 1] and main.ruins.of("marsh").state[0] <= 4, "nonsense in a save does no harm")


## Metres between the edge of a ruin and the shore of an island.
func _room(one: Node3D, other: Node3D) -> float:
	var local: Vector3 = other.to_local(one.global_position)
	return Vector2(local.x, local.z).length() - other.rim(atan2(local.z, local.x)) - 15.5
