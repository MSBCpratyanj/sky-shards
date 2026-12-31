extends "res://tests/support/expansion_test.gd"
## Mastery, expeditions and outposts, as a player meets them. Groups for --only=:
## mastery, abilities, trips, posts, save, odd, storm, page

const Species = preload("res://scripts/creatures/species.gd")
const Record = preload("res://scripts/creatures/record.gd")

var c: Node
var cr: Node3D
var p: Node
var b: Node3D


func _run() -> void:
	_take()
	give({ "wood": 400, "stone": 400, "crystal": 200, "berry": 200, "fiber": 200, "honey": 50, "hide": 50, "meat": 50, "cargo_bags": 2 })
	var only: String = options.get("only", "")
	for group: String in ["mastery", "abilities", "trips", "posts", "save", "odd", "storm", "page"]:
		if only == "" or group in only.split(","):
			print("--- ", group)
			_empty()
			await call("_" + group)


func _take() -> void:
	c = main.companions
	cr = main.creatures
	p = main.progress
	b = main.building
	main.atmosphere.day_minutes = 0.0
	main.atmosphere.time_of_day = 12.0
	cr.spawning = false


func _empty() -> void:
	for creature: Node3D in cr.all.duplicate():
		creature.queue_free()
	cr.all.clear()
	cr.absent.clear()
	c.trips.clear()
	c.reports.clear()
	c.outposts.clear()
	c.mastery.clear()


func friend(id: String, at := Vector3(3, 0.2, 5), level := 3) -> Node3D:
	var r: RefCounted = Record.make(id, cr.new_uid(), cr._rng, level)
	r.tamed = true
	r.mutation = ""
	r.name = "%s %d" % [id.capitalize(), cr.friends().size() + 1]
	r.happiness = 90.0
	r.hunger = 90.0
	r.health = r.most("health")
	r.task = "stay"
	var one: Node3D = cr._add(r, at)
	one.global_position = one.ground(at + Vector3.UP * 3.0, 4.0, 10.0) if one.ground(at + Vector3.UP * 3.0, 4.0, 10.0).is_finite() else at
	return one


func things(what: String) -> int:
	return int(b.inventory.get(what, 0))


## A friend is at exactly one place.
func once(uid: String) -> bool:
	var places := 0
	places += cr.all.filter(func(n: Node3D) -> bool: return n.r.uid == uid).size()
	places += cr.absent.filter(func(r: RefCounted) -> bool: return r.uid == uid).size()
	var posts := 0
	for trip: Dictionary in c.trips:
		posts += trip["crew"].count(uid)
	for post: Dictionary in c.outposts.values():
		posts += post["crew"].count(uid)
	return places == 1 and posts == (0 if cr.away(uid) == null else 1)


# --- Mastery ----------------------------------------------------------------

func _mastery() -> void:
	var table: Dictionary = c.rules["mastery"]["species"]
	var fine := table.size() == Species.order().size()
	for id in Species.order():
		var craft: Dictionary = table.get(id, {})
		fine = fine and craft.get("ranks", []).size() == 3 and craft["ranks"][0] < craft["ranks"][1] and craft["ranks"][1] < craft["ranks"][2] and not craft["counts"].is_empty() and c.rules["mastery"]["extras"].has(craft["extra"]) and c.rules["mastery"]["focus"].has(craft["focus"])
	check(fine, "all %d species have a craft with three ranks and an ability" % table.size())

	# A woodcutter fells a tree at work.
	var bramble := friend("bramblekin")
	await wait(5)
	var tree: Node3D = null
	for body: Node3D in get_nodes_in_group("harvestable"):
		if body.get_meta("resource", "") == "wood" and not body.has_method("ripe"):
			tree = body
	cr.creature_harvests(bramble, tree)
	check(is_equal_approx(c.deeds(bramble.r.uid), 1.0), "a felled tree is a deed of a woodcutter")
	var stone: Node3D = get_nodes_in_group("harvestable").filter(func(n: Node3D) -> bool: return n.get_meta("resource", "") == "stone")[0]
	cr.creature_harvests(bramble, stone)
	check(is_equal_approx(c.deeds(bramble.r.uid), 1.0), "a stone is none")
	var carried: float = bramble.r.load_weight()
	cr.unload(bramble)
	check(c.deeds(bramble.r.uid) > 1.0, "bringing home what it gathered is one (%d things)" % carried)
	var now: float = c.deeds(bramble.r.uid)
	cr.stow(bramble, "wood", 100)
	cr.unload(bramble)
	check(is_equal_approx(c.deeds(bramble.r.uid), now), "but not what the player put into its bag")

	# Ranks.
	var before: float = p.fact("mastery")
	var damage: float = bramble.r.most("damage")
	c.deed(bramble.r, "harvest wood", 12.0)
	check(bramble.r.rank == 1 and p.fact("mastery") == before + 1, "twelve deeds make it skilled: %s" % c.rank_title(bramble.r))
	check(cr.work_speed(bramble) > 1.1 and bramble.r.most("damage") > damage and c.stamina_factor(bramble.r) < 1.0, "it works faster, hits harder and tires less")
	await frames(20)
	check(bramble.rig != null and bramble.rig._charm != null and bramble.rig._charm.visible, "a crystal floats over its head")
	check(cr.card_of(bramble)["hint"].contains("Skilled woodcutter"), "the card says so")
	c.deed(bramble.r, "harvest wood", 200.0)
	check(bramble.r.rank == 3 and p.fact("mastery") == before + 3 and p.fact("masters") >= 1, "many more make it a master, each rank counts once")
	check(p.bonus("gather") > 0.0 and is_equal_approx(p.bonus("gather"), c.bonus("gather")), "a master helps everyone a little (gather +%.2f)" % p.bonus("gather"))
	c.deed(bramble.r, "harvest wood", 500.0)
	check(p.fact("mastery") == before + 3, "and then it ends")

	# Bonus of the technology.
	var slow := friend("mossback", Vector3(6, 0, 6))
	c.deed(slow.r, "harvest berry", 4.0)
	p.unlock("training")
	var quick := friend("mossback", Vector3(-6, 0, 6))
	c.deed(quick.r, "harvest berry", 4.0)
	check(is_equal_approx(c.deeds(quick.r.uid), c.deeds(slow.r.uid) * 1.25), "Patient Training speeds it up by a quarter")
	var xp: float = quick.r.xp
	cr._gain(quick, 4.0)
	check(is_equal_approx(quick.r.xp - xp, 5.0), "and levels too")

	# Mending sites with a friend beside it.
	var site: Dictionary = main.restoration.sites["grove"].filter(func(s: Dictionary) -> bool: return s["kind"] == "plants")[0]
	var root_ := friend("rootling")
	root_.global_position = site["node"].global_position + Vector3(1, 0, 1)
	give({ "seedling": 5 })
	main.restoration.care("grove", site)
	check(c.deeds(root_.r.uid) >= 5.0, "a rootling learns when a site is mended beside it")

	# In the saddle.
	var rill := friend("petalfin", Vector3(2, 0, 6))
	rill.r.saddle = { "uid": "s1", "species": "petalfin", "tier": 0, "wear": 100.0 }
	main.player.global_position = rill.global_position + Vector3(1.5, 0.1, 0)
	await wait(5)
	check(cr.ride(rill), "rides a petalfin")
	check(c.send_problem(rill.r.uid) != "" and not cr.send_off(rill), "a ridden one cannot be sent: %s" % c.send_problem(rill.r.uid))
	await wait(60)
	main.player.flying = true
	for i in 80:
		main.player.flying = true
		main.player.velocity = Vector3(0, 2.0 if i < 30 else 0.0, -14)
		await physics_frame
	check(c.deeds(rill.r.uid) > 0.0, "flying counts (%.3f)" % c.deeds(rill.r.uid))
	var flown: float = c.deeds(rill.r.uid)
	main.player.global_position += Vector3(0, 30, 0)
	await wait(1)
	c._watch_ride()
	c._watch_ride()
	check(c.deeds(rill.r.uid) - flown < 0.1, "a jump through space does not")
	cr.dismount(true)
	main.player.flying = false
	main.player.global_position = Vector3(0, 1, 5)

	# Guards.
	var claw := friend("thornmaw", Vector3(1, 0, 5))
	claw.set_task("follow")
	var foe: Node3D = cr.add_wild("gloomskitter", "home", claw.global_position + Vector3(3, 0, 0), 1)
	foe.hurt(1e6, claw.global_position, claw)
	check(is_equal_approx(c.deeds(claw.r.uid), 5.0 * 1.25), "a guard learns from a calmed foe")
	var gone: String = claw.r.uid
	cr.release(claw)
	await wait(90)
	check(not c.mastery.has(gone), "one that was let go is forgotten")


func _abilities() -> void:
	# All abilities are carried out by somebody.
	var hop := friend("skyrill")
	c.deed(hop.r, "expedition", 100.0)
	main.player.global_position = Vector3(0, 1, 5)
	await wait(20)
	check(c.command_text(hop.r) == "Look around", "a master of scouting looks around")
	c.command(hop)
	check(cr.moves._marks[0].visible and c.stones_here().size() > 0, "and shows %d marker stones" % c.stones_here().size())
	var ox := friend("cloudbison", Vector3(-4, 0, 6))
	c.deed(ox.r, "haul", 1000.0)
	cr.stow(ox, "wood", 20)
	ox.global_position = main.discovery.island("storm").global_position + Vector3(0, 8, 0)
	var wood := things("wood")
	c.command(ox)
	check(things("wood") == wood + 20 and ox.r.bag.is_empty(), "a master porter sends its bag home from anywhere")
	ox.global_position = Vector3(-4, 1, 6)
	var claw := friend("riftclaw", Vector3(4, 0, 6))
	c.deed(claw.r, "calm", 100.0)
	check(not c.watched(claw.global_position + Vector3(10, 0, 0)), "nobody watches yet")
	c.command(claw)
	check(c.watched(claw.global_position + Vector3(10, 0, 0)) and not c.watched(Vector3(500, 0, 0)), "a master guard keeps the night quiet around it")
	var moth := friend("lanternmoth", Vector3(2, 0, 8))
	c.deed(moth.r, "light", 1000.0)
	moth.set_task("follow")
	main.atmosphere.time_of_day = 0.0
	await wait(80)
	check(moth.lantern and cr._lantern_shines(moth.global_position + Vector3(12, 0, 0)), "the everlight goes on by itself, and reaches far")
	main.atmosphere.time_of_day = 12.0
	await wait(80)
	check(not moth.lantern, "and out by day")
	var bell := friend("dewbell", Vector3(1, 0, 6))
	c.deed(bell.r, "heal", 1000.0)
	bell.r.stamina = bell.r.most("stamina")
	hop.global_position = bell.global_position + Vector3(2, 0, 0)
	hop.r.health = hop.r.most("health") * 0.3
	hop.foe = null
	var weak: float = hop.r.health
	c._abilities(4.0)
	check(hop.r.health > weak + 1.0, "morning dew heals (%d to %d)" % [weak, hop.r.health])
	var root_ := friend("rootling")
	c.deed(root_.r, "mend plants", 100.0)
	root_.global_position = main.discovery.island("grove").global_position + Vector3(0, 4, 0)
	var health: float = main.restoration.health("grove")
	var seeds := things("seedling")
	c._abilities(40.0)
	check(main.restoration.health("grove") > health and things("seedling") == seeds, "green hands mend a site for nothing")
	health = main.restoration.health("grove")
	c._abilities(100.0)
	check(main.restoration.health("grove") == health, "but not all of them at once")
	var moss := friend("mossback", Vector3(0, 0, 7))
	c.deed(moss.r, "mend plants", 100.0)
	var bush: Node3D = get_nodes_in_group("harvestable").filter(func(n: Node3D) -> bool: return n.has_method("ripe"))[0]
	moss.global_position = bush.global_position + Vector3(1, 0, 0)
	bush.pick(60.0)
	c._abilities(10.0)
	check(bush.left <= 50.1, "evergreen lets berries ripen")
	var worm := friend("wyrmcoil", Vector3(0, 0, 9))
	c.deed(worm.r, "storm", 1e5)
	cr.storm = 0.9
	check(c.stamina_factor(worm.r) == 0.0, "a storm rider never tires in a storm")
	cr.storm = 0.0
	check(c.stamina_factor(worm.r) > 0.0, "otherwise it does")


# --- Expeditions ------------------------------------------------------------

func _trips() -> void:
	var kite := friend("bramblekin")
	var ox := friend("cloudbison", Vector3(-3, 0, 6))
	var lost := friend("petalfin", Vector3(0, 0, 8))
	var u: String = kite.r.uid
	var v: String = ox.r.uid
	var w: String = lost.r.uid
	await wait(5)
	var alone: Dictionary = c.plan("gathering", [u])
	var two: Dictionary = c.plan("gathering", [u, ox.r.uid])
	check(alone["chance"] > 0.6 and two["chance"] > alone["chance"] and two["items"]["wood"] > alone["items"]["wood"], "a good crew: %d %%, two: %d %%, %s" % [alone["chance"] * 100, two["chance"] * 100, two["items"]])
	check(c.plan("rescue", [u])["chance"] < alone["chance"], "a rescue is harder (%d %%)" % (c.plan("rescue", [u])["chance"] * 100))
	check(not c.plan("rescue", [lost.r.uid, ox.r.uid])["teams"].is_empty(), "a scout and a porter make a team")
	kite.r.health *= 0.5
	check(c.plan("gathering", [u])["chance"] < alone["chance"], "a hurt one does worse")
	kite.r.health = kite.r.most("health")
	check(c.trip_problem("gathering", []) != "" and c.trip_problem("gathering", [u, u]) != "", "nobody or twice the same: no")
	kite.r.growth = 0.3
	check(c.trip_problem("gathering", [u]) != "", "no young ones: %s" % c.trip_problem("gathering", [u]))
	kite.r.growth = 1.0
	cr.stow(kite, "stone", 10)
	var stone := things("stone")
	check(c.send("gathering", [u, ox.r.uid]), "two leave")
	check(things("stone") == stone + 10, "what they carried stays at home")
	await wait(3)
	check(cr.find(u) == null and cr.away(u) != null and once(u) and once(v), "they have no body in the world and are at one place")
	check(c.where(u).begins_with("Gathering trip"), "it says where: %s" % c.where(u))
	check(c.send_problem(u) != "" and not c.send("minerals", [u]) and not c.send("minerals", [w]), "nobody is sent twice, and there is one trip at a time")
	p.unlock("travellers")
	check(c.slots() == 2 and c.send("minerals", [w]), "Travellers allows a second one")
	check(cr.friends().is_empty() and cr.family() == 3, "nobody is at home, three belong to it")
	c.pass_time(0.05)
	var wood := things("wood")
	check(c.cancel(c.trips[1]["number"]), "one is called back")
	await wait(3)
	check(cr.find(w) != null and once(w) and c.trips.size() == 1 and p.fact("expeditions") == 0, "and is home at once, that does not count")
	c.trips[0]["chance"] = 1.0
	var due: Dictionary = c.trips[0]["items"].duplicate()
	main.progress._quiet = false
	c.pass_time(1.0)
	await wait(3)
	check(c.trips.is_empty() and c.reports.size() == 1 and once(u) and once(v) and cr.find(u) != null, "after the time they are back, with a report")
	check(cr.find(u).alive() and cr.find(u).global_position.distance_to(cr.base()) < 8.0, "beside the workbench")
	check(things("wood") == wood, "nothing is given before the report is taken")
	var number: int = c.reports[0]["number"]
	c.take(number)
	check(things("wood") == wood + due["wood"] and p.fact("expeditions") == 1, "then it is (%s)" % due)
	c.take(number)
	check(things("wood") == wood + due["wood"] and p.fact("expeditions") == 1, "once")
	check(c.deeds(u) >= 0.0 and cr.find(u).r.hunger < 80.0, "they are hungry now")

	# A bad one.
	var a: Node3D = cr.find(u)
	a.r.hunger = 90.0
	c.send("minerals", [u])
	c.trips[0]["chance"] = 0.0
	c.pass_time(1.0)
	a = cr.find(u)
	check(a != null and a.alive() and a.r.health < a.r.most("health") * 0.7 and not c.reports[0]["good"], "a bad trip costs health (%d of %d), but nobody is lost" % [a.r.health, a.r.most("health")])
	c.take(c.reports[0]["number"])
	a.r.health = a.r.most("health")

	# What the others find.
	for type: String in ["scouting", "relics", "rescue", "plants"]:
		a = cr.find(u)
		a.r.hunger = 90.0
		a.r.health = a.r.most("health")
		var surveys: int = main.discovery.places().map(main.discovery.found).reduce(func(x: int, y: int) -> int: return x + y)
		var known: float = p.fact("islands discovered")
		var records: float = p.fact("records")
		var wild: int = cr.all.size()
		check(c.send(type, [u]), "sent: " + type)
		c.trips[0]["chance"] = 1.0
		c.pass_time(1.0)
		var lines: PackedStringArray = c.take(c.reports[0]["number"])
		match type:
			"scouting":
				var after: int = main.discovery.places().map(main.discovery.found).reduce(func(x: int, y: int) -> int: return x + y)
				check(p.fact("islands discovered") + after == known + surveys + 2, "scouts find islands or stones: %s" % "; ".join(lines))
			"relics":
				check(p.fact("records") == records + 1, "a relic trip finds a writing: %s" % "; ".join(lines))
			"rescue":
				var new: Node3D = cr.all.back()
				check(cr.all.size() == wild + 1 and not new.tamed() and new.r.trust > 80.0, "a rescue brings somebody home: %s" % "; ".join(lines))
				await wait(5)
				main.player.global_position = new.global_position + Vector3(1.5, 0.3, 0)
				for i in 4:
					if is_instance_valid(new) and not new.tamed():
						new.full = 0.0
						new.taming.charm = 1.0
						cr.feed(new, Species.food_of(new.info))
						await wait(220)
				check(new.tamed(), "who becomes a friend after a good meal")
				new.queue_free()
				cr.all.erase(new)
			"plants":
				check(lines.size() == 2, "rare plants: %s" % "; ".join(lines))
	check(not p.has("record wreck_station") and not p.has("record grove_5") and not p.has("record guardian_1") and not p.has("record outpost_1"), "records of others stay where they are")
	for i in 30:
		c._relic()
	check(not p.has("record grove_5") and not p.has("record grove_3") and p.has("record grove_4"), "also when all others are found")
	p.unlock("scouts")
	check(is_equal_approx(c.plan("gathering", [u])["days"], 0.25 * 0.75), "Pathfinders return a quarter sooner")
	# The clock of the game drives it.
	a = cr.find(u)
	a.r.hunger = 90.0
	a.r.health = a.r.most("health")
	c.send("gathering", [u])
	for hour in [14.0, 16.0, 18.0]:
		main.atmosphere.time_of_day = hour
		await wait(64)
	check(c.trips.is_empty() and c.reports.size() == 1, "the clock of the game brings them home")
	main.atmosphere.time_of_day = 12.0


# --- Outposts ---------------------------------------------------------------

func _posts() -> void:
	var back := friend("shardback")
	var ox := friend("cloudbison", Vector3(-3, 0, 6))
	var kite := friend("petalfin", Vector3(0, 0, 8))
	var u: String = back.r.uid
	var k: String = kite.r.uid
	await wait(3)
	check(c.found_problem("cinder_rock", "mining", u).contains("Research"), "it needs the technology")
	p.unlock("outposts")
	check(c.site_problem("high_perch") != "", "far sites wait: %s" % c.site_problem("high_perch"))
	var stone := things("stone")
	check(c.found("cinder_rock", "mining", u) and things("stone") == stone - 15, "founded, and paid")
	check(p.fact("outposts") == 1 and p.has("record outpost_1"), "the journal knows")
	await wait(3)
	check(cr.find(u) == null and once(u) and c.where(u) == "Mine at Cinder Rock", c.where(u))
	check(not c.found("cinder_rock", "mining", ox.r.uid) and not c.assign("cinder_rock", ox.r.uid), "a small camp holds one")
	var berry := things("berry")
	c.outposts["cinder_rock"]["wait"] = 0.0
	stone = things("stone")
	c.pass_time(1.5)
	var makes: Dictionary = c.output("cinder_rock")
	var store: Dictionary = c.outposts["cinder_rock"]["store"]
	check(absf(int(store["stone"]) - makes["stone"] * 1.5) < 2.0 and store["crystal"] > 1, "a day and a half: %s" % store)
	check(things("berry") == berry - 3 and things("stone") == stone, "supplies are used, the goods wait there")
	var there := int(store["stone"])
	check(c.bring("cinder_rock") and things("stone") == stone + there and c.outposts["cinder_rock"]["store"].is_empty(), "brought home")
	c.pass_time(0.1)
	check(not c.bring("cinder_rock") and things("stone") == stone + there, "not again at once: %s" % c.bring_problem("cinder_rock"))
	c.pass_time(12.0)
	check(c.stored("cinder_rock") == c.room("cinder_rock"), "it stops when it is full (%d)" % c.stored("cinder_rock"))
	# No supplies.
	c.outposts["cinder_rock"]["store"] = {}
	b.inventory["berry"] = 0
	c.pass_time(1.2)
	check(c.outposts["cinder_rock"]["hungry"] and is_equal_approx(c.output("cinder_rock")["stone"] * 2.0, makes["stone"]), "without supplies half as much")
	b.inventory["berry"] = 200
	c.pass_time(0.1)
	check(not c.outposts["cinder_rock"]["hungry"], "and then well again")
	# Larger, with a porter who brings things.
	check(c.upgrade("cinder_rock") and c.assign("cinder_rock", kite.r.uid) and c.room("cinder_rock") == 90, "a larger camp holds two")
	c.outposts["cinder_rock"]["store"] = {}
	stone = things("stone")
	c.pass_time(2.2)
	check(things("stone") > stone + 20, "a flying friend brings home by itself (%d)" % (things("stone") - stone))
	# Knowledge is limited.
	main.progress.note("islands discovered", 5)
	check(c.found("violet_rest", "research", ox.r.uid), "a study camp")
	var learned: int = p.knowledge
	for i in 150:
		c.pass_time(1.0)
		c.outposts["violet_rest"]["wait"] = 0.0
		c.bring("violet_rest")
		b.inventory["berry"] = 200
	check(p.knowledge - learned == 60, "it gives 60 knowledge and no more (%d)" % (p.knowledge - learned))
	# Home again.
	check(c.recall(u) and cr.find(u) != null and once(u), "called home")
	check(c.abandon("cinder_rock") and cr.find(k) != null and once(k), "given up, everyone is home")
	back = cr.find(u)
	back.r.hunger = 90.0
	b.inventory["wood"] = 400
	check(c.found("cinder_rock", "storage", u) and p.fact("outposts") == 2, "founding the same place again does not count again")
	check(c.room("violet_rest") == 72, "a storehouse gives room to all")
	main.atmosphere.time_of_day = 0.0
	await wait(70)
	check(c._lights["cinder_rock"].visible and not c._lights["fernhold"].visible, "at night its light is on")
	var islets: Dictionary = c._islets
	check(islets.size() == 5 and c._lights["cinder_rock"].position.distance_to(islets["cinder_rock"].position) < 8.0 and islets.values().all(func(n: Node3D) -> bool: return islets.values().count(n) == 1), "and stands on its own islet, wherever that was moved")
	main.atmosphere.time_of_day = 12.0


# --- Saving -----------------------------------------------------------------

func _save() -> void:
	p.unlock("outposts")
	p.unlock("travellers")
	var one := friend("bramblekin")
	var two := friend("shardback", Vector3(-3, 0, 6))
	var three := friend("mossback", Vector3(0, 0, 8))
	var uids := [one.r.uid, two.r.uid, three.r.uid]
	one.r.saddle = { "uid": "s77", "species": "bramblekin", "tier": 1, "wear": 80.0 }
	c.deed(one.r, "harvest wood", 50.0)
	c.deed(three.r, "harvest berry", 150.0)
	await wait(5)
	c.send("gathering", [one.r.uid])
	c.found("cinder_rock", "mining", two.r.uid)
	c.pass_time(0.1)
	var stored: Dictionary = c.outposts["cinder_rock"]["store"].duplicate()
	var left: float = c.trips[0]["end"] - c.clock
	var facts := [p.fact("mastery"), p.fact("masters"), p.fact("outposts"), p.fact("expeditions"), p.knowledge]
	check(main.save_game.save(), "saved")
	var file: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Save.folder.path_join(Save.FILE)))
	check(uids.all(func(uid: String) -> bool: return file["creatures"]["all"].filter(func(r: Dictionary) -> bool: return r["uid"] == uid).size() == 1), "each friend is in the file once")
	await start()
	_take()
	await wait(30)
	check(uids.all(once), "after starting again everyone is at one place")
	check(c.trips.size() == 1 and absf(c.trips[0]["end"] - c.clock - left) < 0.01 and c.outposts["cinder_rock"]["store"] == stored, "the trip goes on, the store is as it was")
	check(cr.away(uids[0]).rank == 2 and cr.away(uids[0]).saddle["uid"] == "s77" and cr.find(uids[2]).r.rank == 3 and c.bonus("regrow") > 0.0, "mastery, saddle and the help of masters too")
	check(facts == [p.fact("mastery"), p.fact("masters"), p.fact("outposts"), p.fact("expeditions"), p.knowledge], "nothing was counted again")
	c.trips[0]["chance"] = 1.0
	c.pass_time(1.0)
	var number: int = c.reports[0]["number"]
	main.save_game.save()
	await start()
	_take()
	await wait(30)
	check(c.reports.size() == 1 and once(uids[0]), "a report waits")
	var wood := things("wood")
	c.take(number)
	var got := things("wood") - wood
	main.save_game.save()
	await start()
	_take()
	await wait(30)
	c.take(number)
	check(got > 0 and c.reports.is_empty() and things("wood") == wood + got, "and is given once, also over a save (%d wood)" % got)


func _odd() -> void:
	var a := friend("bramblekin")
	var d := friend("shardback", Vector3(-3, 0, 6))
	var e := friend("petalfin", Vector3(0, 0, 8))
	var uids := [a.r.uid, d.r.uid, e.r.uid]
	await wait(3)
	p.unlock("outposts")
	c.send("gathering", [a.r.uid])
	c.found("cinder_rock", "mining", d.r.uid)
	var animals: Dictionary = JSON.parse_string(JSON.stringify(cr.save_data()))
	var data: Dictionary = JSON.parse_string(JSON.stringify(c.save_data()))
	# The file of the companions is lost: everybody comes home.
	cr.load_data(animals)
	c.load_data({})
	await wait(5)
	check(uids.all(func(uid: String) -> bool: return cr.find(uid) != null and once(uid)), "without the list everyone is at home")
	# The same friend twice, strangers, and one that is at home.
	var bad := data.duplicate(true)
	bad["outposts"]["cinder_rock"]["crew"] = [uids[0], uids[1], "nobody", 7]
	bad["outposts"]["cinder_rock"]["level"] = 3
	bad["outposts"]["fernhold"] = { "type": "farming", "crew": [uids[2]], "store": { "berry": -5, "wood": 1e12 }, "part": 4 }
	bad["outposts"]["moon"] = { "type": "farming" }
	bad["outposts"]["amber_shelf"] = "yes"
	bad["trips"].append(bad["trips"][0].duplicate(true))
	bad["trips"].append({ "type": "relics", "crew": [uids[2]], "end": INF, "chance": "no" })
	bad["trips"].append(12)
	bad["reports"] = [{ "type": "gathering", "items": { "wood": 1e9, "stone": "x" }, "names": 3 }, null]
	bad["mastery"] = { uids[0]: { "deeds": -4, "rank": 99 }, "ghost": { "rank": 3 }, uids[1]: [] }
	bad["watching"] = [uids[1], 4]
	cr.load_data(animals)
	c.load_data(bad)
	await wait(70)
	check(uids.all(once), "nonsense in the file: everyone is still at one place")
	check(c.trips.size() == 1 and c.outposts["cinder_rock"]["crew"] == [uids[1]] and c.outposts["fernhold"]["crew"].is_empty() and not c.outposts.has("moon"), "doubles and strangers are left out")
	check(c.reports.size() == 1 and c.reports[0]["items"]["wood"] <= 200 and not c.mastery.has("ghost") and c.watching.is_empty(), "amounts are limited")
	for value: Variant in [{ "trips": 5, "outposts": [], "mastery": "a", "clock": "x" }, { "clock": NAN, "trips": [{}], "reports": [[]] }]:
		cr.load_data(animals)
		c.load_data(value)
		await wait(3)
	check(uids.all(func(uid: String) -> bool: return cr.find(uid) != null and once(uid)), "worse nonsense brings everyone home")
	# An old home: no creature was away, nothing is known.
	animals["all"] = animals["all"].map(func(r: Dictionary) -> Dictionary:
		r.erase("away")
		return r)
	cr.load_data(animals)
	c.load_data({})
	check(uids.all(func(uid: String) -> bool: return cr.find(uid) != null) and c.clock == 0.0, "an older home loads as it was")


# --- Weather ----------------------------------------------------------------

func _storm() -> void:
	main.player.global_position = Vector3(0, 1, 5)
	var calm: Array[Node3D] = []
	for i in 3:
		calm.append(cr.add_wild(["mossback", "reedhopper", "bramblekin"][i], "home", main.world.open_spot(cr._rng), 2))
	var lively: Node3D = cr.add_wild("cloudbison", "storm", main.discovery.island("storm").to_global(main.discovery.island("storm").open_spot(cr._rng)), 3)
	await wait(120)
	check(calm.all(func(n: Node3D) -> bool: return not n.asleep()), "by day they walk about")
	c.set_physics_process(false)
	cr.storm = 0.9
	await wait(1500)
	var rests := calm.filter(func(n: Node3D) -> bool: return n.asleep()).size()
	check(rests >= 2, "in a storm calm ones lie down (%d of 3)" % rests)
	check(not lively.asleep(), "those of the storm do not")
	cr.storm = 0.0
	await wait(90)
	check(calm.all(func(n: Node3D) -> bool: return not n.asleep()), "after it they get up")
	c.set_physics_process(true)


# --- Pages ------------------------------------------------------------------

func _page() -> void:
	p.mark("journal")
	p.unlock("outposts")
	p.unlock("travellers")
	var a := friend("bramblekin")
	var d := friend("shardback", Vector3(-3, 0, 6))
	var e := friend("petalfin", Vector3(0, 0, 8))
	await wait(3)
	main.hud.open_journal("companions")
	await frames(5)
	var page: Control = main.hud._journal._pages["companions"]
	page._choose(a.r.uid)
	page._choose(d.r.uid)
	check(_button(page, "Send them") != null and not _button(page, "Send them").disabled, "the page lets a crew be sent")
	_button(page, "Send them").pressed.emit()
	await frames(5)
	check(c.trips.size() == 1 and _button(page, "Call back") != null, "and shows the trip")
	page.tick()
	page._part = "posts"
	page._choose(e.r.uid)
	_button(page, "Found the outpost").pressed.emit()
	await frames(5)
	check(c.outposts.has("cinder_rock") and _button(page, "Bring it home") != null, "an outpost is founded there")
	c.pass_time(1.0)
	await frames(40)
	page._part = "trips"
	page.refresh()
	_button(page, "Take the report").pressed.emit()
	await frames(5)
	check(c.reports.is_empty() and p.fact("expeditions") >= 1, "a report is taken there")
	main.hud.close_journal()
	await frames(20)
	main.hud.open_creature_page()
	await frames(5)
	main.hud._page.away = cr.absent[0].uid
	main.hud._page.refresh()
	await frames(5)
	check(main.hud._page._live.has("where"), "the creature page shows a friend that is away")
	main.hud.close_creature_page()
	var begin := Time.get_ticks_usec()
	for i in 10:
		page.refresh()
	print("INFO refresh takes %.1f ms" % ((Time.get_ticks_usec() - begin) / 10000.0))


func _button(from: Control, text: String) -> Button:
	for node: Button in from.find_children("*", "Button", true, false):
		if node.text == text:
			return node
	return null
