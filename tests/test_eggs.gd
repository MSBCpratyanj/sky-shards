extends "res://tests/support/creature_test.gd"
## Eggs: laid by a pair, warmed by fires, lamps and parents, hatched, seen on a card, and saved.

var at := Vector3.ZERO


func _run() -> void:
	at = open_place(6.0)
	rich()
	await _laying()
	await _warmth()
	await _hatching()
	await _card()
	await _night()
	await _many()
	await _saving()


func pair(id: String, where := at) -> Array:
	var a := friend(id, where)
	var b := friend(id, where + Vector3(2.5, 0, 0))
	a.r.female = true
	b.r.female = false
	for c: Creature in [a, b]:
		c.r.rest = 0.0
		c.r.happiness = 90.0
		c.set_task("stay")
		building.inventory[Species.food_of(c.info)] = 50
	return [a, b]


func put(id: String, to: Vector3) -> Node3D:
	var def: Dictionary = building.definition(id)
	var ground: Dictionary = creatures._ray(to + Vector3.UP * 6.0, to + Vector3.DOWN * 6.0)
	var body: Node3D = building._put({ "id": id, "style": def["styles"].keys()[0], "building": null, "at": Transform3D(Basis.IDENTITY, ground["position"] if ground else to), "on": null })
	building.built.emit(id, body)
	return body


func forget() -> void:
	clear()
	for egg: Node3D in creatures.nests.eggs:
		egg.queue_free()
	creatures.nests.eggs.clear()


func _laying() -> void:
	place(at + Vector3(0, 0.1, 12))
	var two := pair("mossback")
	two[0].r.hue = 0.05
	two[1].r.hue = 0.05
	var egg: Node3D = creatures.breed(two[0], two[1])
	check(egg != null and creatures.nests.eggs == [egg] and creatures.friends().size() == 2, "a pair lays an egg, no young one yet")
	check(two[0]._flat(egg.global_position) < 5.0, "beside its mother (%.1f m)" % two[0]._flat(egg.global_position))
	var ground: Dictionary = creatures._ray(egg.global_position + Vector3.UP, egg.global_position + Vector3.DOWN)
	check(not ground.is_empty() and absf(ground["position"].y - egg.global_position.y) < 0.15, "on the ground")
	check(egg.record.parents == [two[0].r.name, two[1].r.name] and absf(egg.record.hue - 0.05) < 0.06, "it has the colour and the names of its parents")
	check(creatures.breed(two[0], two[1]) == null, "then they need a rest")
	var least := INF
	var most := 0.0
	for id in Species.order():
		var time: float = creatures.nests.seconds(Species.get_info(id))
		least = minf(least, time)
		most = maxf(most, time)
		if not Species.get_info(id).get("egg", {}).get("look", "") in egg.LOOKS:
			check(false, "%s has no look for its egg" % id)
	check(least >= 100.0 and most <= 480.0, "an egg needs %.1f to %.1f minutes in the cold" % [least / 60.0, most / 60.0])


func _warmth() -> void:
	var egg: Node3D = creatures.nests.eggs[0]
	await wait(40)
	check(egg.warmth > 1.3 and egg.warmth < 1.8, "a parent keeps it warm (%.1f, %s)" % [egg.warmth, egg.warmed_by])
	for c in creatures.friends():
		c.global_position += Vector3(0, 0, 12)
		c.set_nest(c.global_position)
	await wait(40)
	check(is_equal_approx(egg.warmth, 1.0) and egg.warmed_by == "", "alone it lies in the cold")
	var before: float = egg.left
	await wait(120)
	check(absf(before - egg.left - 2.0) < 0.6, "time goes on for it (%.1f s in 2 s)" % (before - egg.left))
	var fire := put("campfire", egg.global_position + Vector3(2, 0, 0))
	await wait(40)
	check(egg.warmth >= 2.4 and "campfire" in egg.warmed_by, "a fire makes it %.1f times as fast: %s" % [egg.warmth, egg.warmed_by])
	building.remove(fire)
	await wait(40)
	check(is_equal_approx(egg.warmth, 1.0), "without the fire it is cold again")
	var lamp := put("energy_lamp", egg.global_position + Vector3(2, 0, 0))
	await wait(80)
	check(is_equal_approx(egg.warmth, 1.0), "a lamp without energy does not warm it")
	var generator := put("generator", egg.global_position + Vector3(4, 0, 3))
	await wait(100)
	check(egg.warmth >= 2.4 and egg.warmed_by != "", "one with energy does: %s" % egg.warmed_by)
	building.remove(generator)
	building.remove(lamp)


func _hatching() -> void:
	var egg: Node3D = creatures.nests.eggs[0]
	var spot := egg.global_position
	var xp: float = creatures.rider["xp"] + creatures.rider["level"] * 1000.0
	var bred: float = main.progress.fact("bred any")
	egg.record.genes["health"] = 1.33
	egg.left = egg.total * 0.1
	await wait(60)
	check(creatures.nests.sign_of(egg)[1] == "It is about to hatch", "near the end one is told")
	egg.left = 0.1
	await wait(40)
	check(creatures.nests.eggs.is_empty() and egg.broken(), "the shell breaks")
	var young: Creature = creatures.friends().back()
	check(creatures.friends().size() == 3 and young.r.stage() == "Baby" and young._flat(spot) < 1.5, "and a baby is there")
	check(is_equal_approx(young.r.genes["health"], 1.33) and young.r.name != "" and young.r.task == "stay", "with the values that the egg had, and a name: %s" % young.r.name)
	check(notes.any(func(n: String) -> bool: return "has hatched" in n), "one hears of it")
	check(main.progress.fact("bred any") == bred + 1.0 and creatures.rider["xp"] + creatures.rider["level"] * 1000.0 > xp, "quests and the rider level count it")
	await wait(200)
	check(not is_instance_valid(egg), "the nest does not stay")
	young.global_position += Vector3(0, 3, 0)
	await wait(60)
	check(young.alive() and young.r.growth < 0.1, "it lives and grows")


func _card() -> void:
	forget()
	place(at + Vector3(0, 0.1, 5))
	var two := pair("skyrill", at + Vector3(0, 0, -7))
	var egg: Node3D = creatures.breed(two[0], two[1])
	egg.global_position = creatures._ray(at + Vector3.UP * 2.0, at + Vector3.DOWN * 3.0)["position"]
	place(egg.global_position + Vector3(0, 0.1, 3.0))
	await wait(5)
	look_at_point(egg.middle())
	await wait(30)
	if creatures.nests.in_view(player.get_camera(), player.global_position + Vector3.UP * 1.1) == null:
		var cam: Camera3D = player.get_camera()
		print("INFO ", cam.global_position, -cam.global_basis.z, egg.middle(), player.global_position, creatures.nests.eggs.size(), building.wants_use(), building.busy, creatures._ray(player.global_position + Vector3.UP * 1.1, egg.middle()))
	var card: Control = main.hud._card
	check(card.visible and card._name.text == "Egg" and card._level.text == "", "one looks at the egg and sees its card")
	check(card._rows.keys() == ["Hatches", "Warmth"] and ":" in card._rows["Hatches"][1].text, "with its time (%s) and warmth (%s)" % [card._rows["Hatches"][1].text, card._rows["Warmth"][1].text])
	look_at_point(egg.middle() + Vector3(0, 6, 0))
	place(egg.global_position + Vector3(0, 0.1, 9.0))
	await wait(30)
	check(not card.visible, "and looks away again")


func _night() -> void:
	forget()
	var a: Record = Record.make("riftclaw", "x1", creatures._rng, 3)
	a.mutation = "golden"
	a.tamed = true
	var egg: Node3D = creatures.nests.lay(a, at, [] as Array[String])
	main.atmosphere.time_of_day = 0.0
	await wait(60)
	check(egg._light != null, "a rare egg has a light of its own")
	check(egg.shades(a)[0] != egg.shades(Record.make("riftclaw", "x2", creatures._rng, 3))[0], "and another colour")
	main.atmosphere.time_of_day = 12.0


func _many() -> void:
	forget()
	var two := pair("reedhopper")
	for i in creatures.MOST_FRIENDS - 3:
		var r: Record = Record.make("reedhopper", "m%d" % i, creatures._rng, 1)
		r.tamed = true
		creatures.absent.append(r)
	check(creatures.breed_problem(two[0], two[1]) == "" and creatures.breed(two[0], two[1]) != null, "there is room for one more")
	for c: Creature in two:
		c.r.rest = 0.0
	check(creatures.breed_problem(two[0], two[1]) == "You have enough friends to look after", "an egg takes the place of a friend")
	creatures.absent.clear()


func _saving() -> void:
	forget()
	var two := pair("wyrmcoil")
	var egg: Node3D = creatures.breed(two[0], two[1])
	egg.record.mutation = "prismatic"
	egg.left = 100.0
	var spot := egg.global_position
	var uid: String = egg.record.uid
	var data: Dictionary = JSON.parse_string(JSON.stringify(creatures.save_data()))
	check(data["eggs"].size() == 1, "the egg is in the save")
	creatures.load_data(data)
	await wait(5)
	var eggs: Array = creatures.nests.eggs
	check(eggs.size() == 1 and eggs[0].record.uid == uid and eggs[0].record.mutation == "prismatic", "and comes back as it was")
	check(eggs[0].left > 98.0 and eggs[0].left <= 100.0 and eggs[0].global_position.distance_to(spot) < 0.2 and eggs[0].parents.size() == 2, "with its time, its place and its parents")
	var twice := data.duplicate(true)
	twice["eggs"].append(twice["eggs"][0])
	twice["eggs"].append({ "young": { "species": "nothing" }, "left": "x" })
	twice["eggs"].append(7)
	creatures.load_data(twice)
	check(creatures.nests.eggs.size() == 1, "an egg exists only once, and nonsense is left out")
	var lost := data.duplicate(true)
	lost["eggs"][0]["at"] = [4000.0, -900.0, 0.0]
	lost["eggs"][0]["left"] = -5.0
	creatures.load_data(lost)
	await wait(40)
	check(creatures.nests.eggs.is_empty() or creatures.nests.eggs[0].global_position.distance_to(creatures.base()) < 6.0, "one without ground is brought to the base")
	data.erase("eggs")
	creatures.load_data(data)
	check(creatures.nests.eggs.is_empty() and creatures.friends().size() == 2, "a save from before works")
	creatures.load_data(JSON.parse_string(JSON.stringify(creatures.save_data())))
	check(creatures.friends().size() == 2, "and can be saved again")
