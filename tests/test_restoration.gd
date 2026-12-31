extends "res://tests/support/expansion_test.gd"
## Island health: sites, prices, creatures that help, saving.


func _run() -> void:
	var r: Node = main.restoration
	var p: Node = main.progress
	for id: String in r.rules["islands"]:
		var sum := 0.0
		for aspect: String in r.rules["islands"][id]["weights"]:
			sum += float(r.rules["islands"][id]["weights"][aspect])
		check(is_equal_approx(sum, 1.0), "%s: weights add up" % id)
		var apart := 100.0
		for a: Dictionary in r.sites[id]:
			for b: Dictionary in r.sites[id]:
				if a != b:
					apart = minf(apart, a["node"].position.distance_to(b["node"].position))
		check(apart > 1.6, "%s: %d sites stand apart (%.1f m)" % [id, r.sites[id].size(), apart])
	check(r.health("grove") == 0.0, "Grove starts withered")

	# By hand.
	give({ "wood": 0, "stone": 0, "crystal": 0, "berry": 0, "fiber": 0 })
	var plot: Dictionary = r.sites["grove"][0]
	check(use_text(plot["body"]).begins_with("!"), "without anything there is a hint: %s" % use_text(plot["body"]))
	check(not r.care("grove", plot), "and nothing happens")
	give({ "fiber": 3 })
	check(use_text(plot["body"]).contains("3 fiber"), "another price is offered: %s" % use_text(plot["body"]))
	var knowledge: int = p.knowledge
	use(plot["body"])
	await wait(5)
	check(plot["done"] and main.building.inventory["fiber"] == 0 and p.knowledge > knowledge, "planting costs it and teaches something")
	check(is_equal_approx(r.share("grove", "plants"), 1.0 / 6.0) and plot["body"] == null, "one of six; nothing left to bump into")

	# With friends.
	var grove: Node3D = main.discovery.island("grove")
	var friends := []
	for species: String in ["bramblekin", "rootling"]:
		var c: Node3D = main.creatures.add_wild(species + "_t", "grove", grove.to_global(grove.open_spot(RandomNumberGenerator.new())), 3) if false else main.creatures.guest(species, grove.to_global(Vector3(2.0 * friends.size(), grove.height_at(2.0 * friends.size(), 0) + 0.1, 0)))
		main.creatures.befriend(c)
		c.set_task("work")
		friends.append(c)
	await wait(5)
	for c: Node3D in friends:
		check(main.discovery.place_at(c.global_position) == "grove", "%s works on Grove" % c.title())
	r.look_at_creatures(1.0)
	check(is_equal_approx(r.wildlife["grove"], 1.0), "both are native: wildlife is complete")
	var done: float = r.share("grove", "plants")
	r.look_at_creatures(60.0)
	check(r.share("grove", "plants") > done, "a farming friend plants by itself (%s)" % [messages.back()])
	for i in 12:
		r.look_at_creatures(60.0)
	check(r.share("grove", "plants") == 1.0, "until everything is green")
	give({ "crystal": 20, "stone": 20, "wood": 20, "fiber": 9 })
	for site: Dictionary in r.sites["grove"]:
		if not p.has("restored grove"):
			r.care("grove", site)
	check(p.has("restored grove") and p.fact("islands restored") == 1, "Grove is restored at %.2f" % r.health("grove"))
	for site: Dictionary in r.sites["grove"]:
		r.care("grove", site)
	check(p.fact("cleansed grove") == 2, "crystals can still be cleansed afterwards, as the story asks for it")
	await wait(3)
	check(main.world.regrow_factor > 1.05, "things grow back faster (%.2f)" % main.world.regrow_factor)

	# An island in reach without any supplies is never a dead end: everything has a price that grows back.
	for aspect: String in ["plants", "crystal", "water", "damage"]:
		var fine := false
		for price: Dictionary in r.rules["aspects"][aspect]["prices"]:
			fine = fine or price.keys().all(func(thing: String) -> bool: return thing in ["wood", "stone", "crystal", "berry", "fiber"])
		check(fine, "%s can be paid with things that grow back" % aspect)

	var health: float = r.health("grove")
	var marsh: Dictionary = r.sites["marsh"][4]
	r.care("marsh", marsh)
	check(main.save_game.save(), "saved")
	await start()
	r = main.restoration
	await wait(10)
	check(is_equal_approx(r.health("grove"), health) and r.sites["marsh"][4]["done"], "health is kept (%.2f)" % r.health("grove"))
	check(main.progress.has("restored grove") and notices.is_empty(), "and not announced again")
