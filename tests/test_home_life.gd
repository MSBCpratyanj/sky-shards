extends "res://tests/support/creature_test.gd"
## Life with tamed creatures: growing up, young ones, tasks, equipment, fights, night guests,
## saving, and saves from before the 24 species. In three parts that can run at the same time: --part=1..3

var at := Vector3.ZERO


func _run() -> void:
	at = open_place()
	rich()
	match int(options.get("part", "1")):
		1:
			await _growing()
			await _young()
			await _gear()
			await _tasks()
		2:
			await _fights()
			await _nights()
			await _mishaps()
		3:
			await _saving()
			await _old_save()


func _growing() -> void:
	clear()
	place(at + Vector3(0, 0.1, 4))
	var c := friend("mossback", at, 0.05)
	await wait(5)
	var small: float = c.r.scale()
	check(c.r.stage() == "Baby" and not c.r.adult(), "a young one is a baby")
	c.r.live(float(c.info["growth"]) * 60.0 * 0.45)
	check(c.r.stage() == "Juvenile" and c.r.scale() > small, "then a juvenile, and larger")
	c.r.live(float(c.info["growth"]) * 60.0)
	check(c.r.adult() and c.r.scale() > small * 1.5, "and in the end grown up")
	var health: float = c.r.most("health")
	c.r.points = 1
	c.r.improve("health")
	check(c.r.most("health") > health and c.r.points == 0, "a skill point makes it stronger")
	creatures.rename(c, "  Rosa  ")
	check(c.title() == "Rosa", "it can be given a name")


func _young() -> void:
	clear()
	var a := friend("mossback", at)
	var b := friend("mossback", at + Vector3(2.5, 0, 0))
	a.r.female = true
	b.r.female = true
	check(creatures.breed(a, b) == null, "two females have no young")
	b.r.female = false
	a.r.genes["speed"] = 1.15
	b.r.genes["speed"] = 1.10
	a.r.hue = 0.04
	b.r.hue = 0.06
	var honey := int(building.inventory[Species.food_of(a.info)])
	var egg: Node3D = creatures.breed(a, b)
	check(egg != null and creatures.friends().size() == 2 and creatures.family() == 3, "a pair has an egg")
	egg.left = 0.1
	await wait(40)
	var c: Creature = creatures.friends().back()
	check(creatures.friends().size() == 3 and c.tamed() and c.r.stage() == "Baby" and c.r.parents.size() == 2 and int(building.inventory[Species.food_of(a.info)]) == honey - 3, "a young one comes out, for 3 pieces of food")
	check(c.r.genes["speed"] > 1.0, "it takes after its parents (speed %.2f)" % c.r.genes["speed"])
	check(creatures.breed(a, b) == null, "then they need a rest")
	var rare := 0
	for i in 400:
		if Record.child(a.r, b.r, "t%d" % i, creatures._rng).mutation != "":
			rare += 1
	check(rare > 8 and rare < 80, "a rare one now and then (%d of 400)" % rare)


func _gear() -> void:
	clear()
	rich()
	creatures.rider = { "level": 1, "xp": 0.0 }
	check(not creatures.craft_saddle("tempest_kite") and creatures.saddle_problem("tempest_kite").begins_with("Needs rider"), "great saddles need a higher rider level")
	creatures.rider["level"] = 20
	var made := 0
	for id in Species.order():
		if creatures.craft_saddle(id):
			made += 1
	check(made == 24 and creatures.gear.size() == 24, "a saddle for each of the 24 species can be made")
	var c := friend("mossback", at)
	await wait(5)
	var mine: Dictionary = creatures.saddle_for(c)
	check(creatures.equip(c, mine["uid"]) and creatures.gear.size() == 23 and not c.r.saddle.is_empty(), "it is moved from the store to the creature")
	check(creatures.upgrade(c.r.saddle) and creatures.upgrade(c.r.saddle) and not creatures.upgrade(c.r.saddle) and c.r.saddle["tier"] == 2, "improved twice, not more")
	c.r.saddle["wear"] = 20.0
	check(creatures.repair(c.r.saddle) and c.r.saddle["wear"] == 100.0, "mended")
	var carry: float = c.r.most("carry")
	var worn := true
	for thing: String in Species.EXTRAS:
		worn = worn and creatures.wear(c, thing, true)
	check(worn and c.r.most("carry") > carry and c.rig.shows("armor") and c.rig.shows("bags") and c.rig.shows("decor"), "armor, bags and ornaments are worn and seen")
	creatures.stow(c, "wood", 30)
	check(c.r.bag.get("wood", 0) == 30 and building.inventory["wood"] <= 470, "its bag holds things")
	creatures.unload(c)
	creatures.unequip(c)
	check(creatures.gear.size() == 24 and c.r.saddle.is_empty() and not c.rig.shows("saddle") and c.r.bag.is_empty(), "taken off again, nothing lost")


func _tasks() -> void:
	clear()
	place(at + Vector3(0, 0.1, 4))
	var c := friend("mossback", at)
	c.set_task("follow")
	await wait(10)
	place(at + Vector3(9, 1.5, 6))
	await until(func() -> bool: return c.global_position.distance_to(player.global_position) < 6.0, 12.0)
	check(c.global_position.distance_to(player.global_position) < 6.0, "follows")
	c.set_task("stay")
	var stays := c.global_position
	place(at)
	await wait(240)
	check(c.global_position.distance_to(stays) < 6.5, "stays")
	c.set_task("patrol")
	var far := 0.0
	for i in 700:
		await wait(1)
		far = maxf(far, c.global_position.distance_to(stays))
	check(far > 5.0, "patrols (%.1f m)" % far)
	var berries := int(building.inventory["berry"])
	c.set_task("gather", "berry")
	await until(func() -> bool: return c.r.bag.get("berry", 0) > 0 or int(building.inventory["berry"]) > berries, 60.0)
	check(c.r.bag.get("berry", 0) > 0 or int(building.inventory["berry"]) > berries, "gathers berries %s" % c.r.bag)
	var porter := friend("skyrill", c.global_position + Vector3(2, 0.2, 0))
	porter.set_task("transport")
	c.set_task("stay")
	c.r.task = "work"
	c.r.bag = { "stone": 20 }
	var stone := int(building.inventory["stone"])
	await until(func() -> bool: return int(building.inventory["stone"]) >= stone + 20, 60.0)
	check(int(building.inventory["stone"]) >= stone + 20, "a porter brings things home")
	var plain: float = c.r.most("carry")
	c.r.task = "transport"
	check(is_equal_approx(c.r.most("carry"), plain * 1.5), "a hauler carries more")
	c.r.task = "stay"
	var guard := friend("riftclaw", at + Vector3(3, 0, 3))
	var calm: float = guard.r.most("damage")
	guard.set_task("defend")
	check(is_equal_approx(guard.r.most("damage"), calm * 1.3), "a guard hits harder")
	guard.r.happiness = 90.0
	var scout := friend("skyrill", at + Vector3(-2, 0, 0))
	scout.set_task("patrol")
	scout.work._made = 79.9
	var had: float = scout.r.load_weight()
	await until(func() -> bool: return scout.r.load_weight() > had, 8.0)
	check(scout.r.load_weight() > had, "a scout finds something %s" % scout.r.bag)
	var speed: float = c.r.most("speed")
	saddle_up(c, 2)
	check(is_equal_approx(c.r.most("speed"), speed * 1.08), "an advanced saddle makes it faster")
	porter.set_task("return")
	await until(func() -> bool: return porter.r.task == "stay", 40.0)
	check(porter.r.task == "stay" and porter.global_position.distance_to(creatures.base()) < 8.0, "goes home")


func _fights() -> void:
	clear()
	place(at + Vector3(0, 0.1, 3))
	var c := friend("mossback", at)
	c.r.level = 12
	c.r.health = c.r.most("health")
	c.set_task("defend")
	var foe: Creature = creatures.add_wild("riftclaw", "home", at + Vector3(5, 0.2, 0), 1)
	foe.angry = 20.0
	await until(func() -> bool: return not is_instance_valid(foe) or not foe.alive(), 45.0)
	if is_instance_valid(foe):
		print("INFO foe %d hp, state %d, foe %s, dazed %s | friend state %d foe %s at %.1f m" % [foe.r.health, foe.state, foe.foe, foe.dazed(), c.state, c.foe, c.global_position.distance_to(foe.global_position)])
	check(not is_instance_valid(foe) or not foe.alive() or foe.taming._gave_up, "a friend defends the player")
	check(player.health > 0.0 and c.alive(), "and both are well (%d, %d)" % [player.health, c.r.health])
	player.health = 100.0
	var meek := friend("skyrill", at + Vector3(1, 0, 0))
	meek.hurt(99999.0, at, null)
	await wait(260)
	check(meek in creatures.all and not meek.alive(), "a beaten friend is not lost")
	meek.r.dead_for = 0.5
	await wait(60)
	check(meek.alive() and meek.r.health > 0.0, "it comes back at home")
	saddle_up(meek)
	place(meek.global_position + Vector3(0, 0.1, 2))
	creatures.ride(meek)
	await wait(60)
	meek.hurt(99999.0, at, null)
	await wait(30)
	check(player.mount == null and not building.busy, "the rider of a beaten mount is on foot again")


## Situations that once went wrong.
func _mishaps() -> void:
	clear()
	rich()
	place(at + Vector3(0, 0.1, 3))
	var c := friend("mossback", at)
	c.r.hunger = 20.0
	c.hurt(1e6, at + Vector3(2, 0, 0), null)
	await wait(10)
	check(not creatures.feed(c, "berry") and c.state == Creature.Do.OUT, "a beaten friend cannot be fed")
	c.r.dead_for = 0.2
	await until(func() -> bool: return c.alive(), 4.0)
	check(c.alive() and c.visible, "it recovers")
	c.global_position = at
	c.r.hunger = 20.0
	saddle_up(c)
	place(at + Vector3(0, 0.1, 2.5))
	check(creatures.ride(c), "rides")
	await wait(60)
	check(creatures.feed(c, "berry") and c.r.hunger > 20.0, "a mount eats while it is ridden")
	creatures.dismount(true)
	await wait(20)
	creatures.release(c)
	check(c not in creatures.friends(), "one that was let go is no friend any more")
	var worm := friend("hollowjaw", at + Vector3(3, 0, 0))
	worm.set_task("follow")
	worm.buried = true
	await wait(20)
	check(not worm.buried, "a friend does not stay underground")
	var flyer := friend("petalfin", at + Vector3(-3, 0, 0))
	flyer.flying = true
	flyer.set_task("stay")
	await until(func() -> bool: return not flyer.flying and flyer.aloft < 1.0, 6.0)
	check(not flyer.flying, "a flyer lands to stay")
	var field := LineEdit.new()
	main.add_child(field)
	field.grab_focus()
	place(at + Vector3(0, 0.1, 3))
	await wait(10)
	var stood: Vector3 = player.global_position
	Input.action_press("move_forward")
	Input.action_press("jump")
	await wait(30)
	Input.action_release("move_forward")
	Input.action_release("jump")
	var moved: Vector3 = player.global_position - stood
	check(Vector2(moved.x, moved.z).length() < 0.2 and moved.y < 0.1, "typing a name does not move the player %s" % moved)
	field.free()


func _nights() -> void:
	clear()
	place(at + Vector3(0, 0.1, 3))
	main.atmosphere.time_of_day = 0.0
	creatures.spawning = true
	creatures._next_guest = 0.1
	var guests := func() -> int: return creatures.all.filter(func(c: Creature) -> bool: return c.night_guest).size()
	await until(func() -> bool: return guests.call() > 0, 20.0)
	check(guests.call() > 0, "a hostile one comes in the dark")
	main.atmosphere.time_of_day = 12.0
	await until(func() -> bool: return guests.call() == 0, 12.0)
	check(guests.call() == 0, "and leaves in the light")
	var ok: bool = creatures.places().all(func(id: String) -> bool: return id == "home" or creatures._count(id, false) == 0)
	check(ok, "nobody lives on an island before its land is there")
	for island: Node3D in main.world.sky_islands:
		island.land.finish()
	await wait(5)
	creatures.populate()
	var wild: int = creatures.all.size()
	for place_name: String in creatures.places():
		for hostile: bool in [false, true]:
			ok = ok and creatures._count(place_name, hostile) <= creatures._wanted(place_name, hostile)
	creatures.populate()
	check(ok and creatures.all.size() == wild and wild > 10, "the islands are full, and not fuller (%d)" % wild)
	# Nobody walks off an island.
	await wait(900)
	var fell: int = creatures.all.filter(func(c: Creature) -> bool:
		var home: Vector3 = Vector3.ZERO if c.get_parent() == creatures else c.get_parent().global_position
		return c.global_position.y < home.y - 12.0).size()
	check(fell == 0, "nobody falls off an island")
	creatures.spawning = false


func _saving() -> void:
	clear()
	creatures.rider = { "level": 4, "xp": 12.0 }
	place(at + Vector3(0, 0.1, 3))
	var c := friend("mossback", at)
	c.r.level = 7
	c.r.points = 2
	c.r.mutation = "Glowing" if Record.MUTATIONS.has("Glowing") else Record.MUTATIONS.keys()[1]
	saddle_up(c, 1)
	creatures.wear(c, "bags", true)
	creatures.stow(c, "wood", 12)
	c.set_task("gather", "berry")
	var young := friend("skyrill", at + Vector3(3, 0, 0), 0.3)
	creatures.craft_saddle("mossback")
	creatures.populate()
	var wild: int = creatures.all.size()
	await wait(3)
	var was: Dictionary = c.r.to_data()
	var gear: Array = creatures.gear.duplicate(true)
	check(main.save_game.save(), "saved")
	await start(false)
	creatures.spawning = false
	var back: Creature = creatures.find(was["uid"])
	check(back != null and back.tamed(), "a friend is still a friend after starting again")
	if back:
		var now: Dictionary = back.r.to_data()
		var other := []
		for key: String in was:
			if key not in ["at", "yaw", "health", "stamina", "hunger", "happiness", "home", "trust", "loyalty", "growth", "bag", "rest"] and str(was[key]) != str(now[key]):
				other.append("%s: %s / %s" % [key, was[key], now[key]])
		check(other.is_empty(), "with everything it was and had %s" % str(other))
		check(back.r.bag.has("wood") and back.r.task == "gather" and back.global_position.distance_to(at) < 12.0, "its bag, task and place too")
	check(str(gear) == str(creatures.gear) and creatures.rider["level"] == 4, "the saddle store and the rider level")
	check(creatures.all.size() == wild and creatures.friends().size() == 2, "all others are there, and nobody twice (%d)" % creatures.all.size())
	# A file that was tampered with.
	var data: Dictionary = JSON.parse_string(JSON.stringify(creatures.save_data()))
	data["all"].append(data["all"][0].duplicate(true))
	data["all"].append({ "uid": 5, "species": "dragon" })
	data["all"].append("nonsense")
	data["gear"].append(data["gear"][0].duplicate(true))
	data["gear"].append({ "species": "mossback" })
	var many: int = creatures.all.size()
	creatures.load_data(data)
	await wait(3)
	check(creatures.all.size() == many and creatures.gear.size() == gear.size(), "doubles and nonsense in the file are left out")


func _old_save() -> void:
	var data: Dictionary = main.save_game._migrate({ "version": 1, "building": { "inventory": { "wood": 5, "saddle": 1, "berry": 2 } }, "creatures": {
		"puffling home 0": { "name": "Mochi", "at": [2.0, 1.0, 5.0], "staying": true }, "rockback home 0": { "name": "Boulder", "saddled": true }, "griffin grove 0": { "name": "Zephyr", "saddled": true }, "puffling home 1": {} } })
	creatures.load_data(data["creatures"])
	await wait(20)
	var names: Array = creatures.friends().map(func(c: Creature) -> String: return "%s the %s" % [c.r.name, c.r.species])
	check(int(data["version"]) == main.save_game.VERSION and names.size() == 3 and "Mochi the skyrill" in names and "Boulder the mossback" in names and "Zephyr the petalfin" in names, "friends from an old save live on: %s" % str(names))
	check(creatures.friends().filter(func(c: Creature) -> bool: return c.r.ride_problem() == "").size() == 2, "those with a saddle can still be ridden")
	check(int(data["building"]["inventory"]["wood"]) == 11 and not data["building"]["inventory"].has("saddle"), "a spare saddle turns back into its materials")
