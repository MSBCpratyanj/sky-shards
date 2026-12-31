extends "res://tests/support/expansion_test.gd"
## Calendar, weather, island events, sky currents and the glider. Runs in parts with --only=
## calendar, weather, events, currents, glider or save; all of them without it.

const Calendar = preload("res://scripts/sky/calendar.gd")
const Houses = preload("res://tests/support/houses.gd")
const Grid = preload("res://scripts/building/building_grid.gd")
const Page = preload("res://scripts/ui/journal/sky.gd")

var sky: Node3D
var p: Node


func _run() -> void:
	for part: String in ["calendar", "weather", "events", "currents", "glider", "save"]:
		if options.get("only", part) != part:
			continue
		if part != options.get("only", "calendar"):
			await start()
		_take()
		print("--- ", part)
		await call("_" + part)


func _take() -> void:
	sky = main.sky
	p = main.progress
	main.creatures.spawning = false


# --- Calendar ---------------------------------------------------------------

func _calendar() -> void:
	check(sky.calm and sky.weather_now() == "clear" and sky.headline() == "", "a test has calm weather")
	var a := Calendar.new()
	var b := Calendar.new()
	for one: Calendar in [a, b]:
		one.rules = sky.rules
		one.seed_number = 4711
	var early := a.visits(0.0, 60.0)
	b.visits(40.0, 10.0)
	check(str(b.visits(0.0, 60.0)) == str(early), "visits do not depend on what was asked before")
	check(early.size() >= 26 and early.size() <= 32, "one about every second day: %d in 60" % early.size())
	var length := 0.0
	var ids := {}
	var clash := false
	var twice := false
	for i in early.size():
		length += early[i]["end"] - early[i]["start"]
		ids[early[i]["id"]] = true
		if i > 0:
			clash = clash or early[i]["start"] < early[i - 1]["end"]
			twice = twice or early[i]["kind"] == early[i - 1]["kind"]
	check(ids.size() == early.size() and not clash and not twice, "each has its own name, no two at a time, never the same twice")
	check(absf(length / early.size() - 0.7) < 0.12, "they stay about 0.7 days: %.2f" % (length / early.size()))
	b.seed_number = 5
	b.forget()
	check(str(b.visits(0.0, 60.0)) != str(early), "another seed, another sky")
	a.rich.append([20.0, 1.0])
	a.forget()
	var more := a.visits(0.0, 60.0)
	check(str(more.filter(func(v: Dictionary) -> bool: return v["end"] < 20.0)) == str(early.filter(func(v: Dictionary) -> bool: return v["end"] < 20.0)), "the bonus does not change the past")
	var from := more.filter(func(v: Dictionary) -> bool: return v["start"] >= 22.0).size()
	var was := early.filter(func(v: Dictionary) -> bool: return v["start"] >= 22.0).size()
	check(from > was * 1.6, "the bonus brings about twice as many: %d instead of %d" % [from, was])

	# The day.
	var clock: Node = main.atmosphere
	clock.time_of_day = 23.9
	await wait(2)
	var before: float = sky.day
	clock.time_of_day = 0.1
	await wait(2)
	check(absf(sky.day - before - 0.2 / 24.0) < 0.01, "midnight begins a new day")
	clock.time_of_day = 9.0
	await wait(2)
	clock.time_of_day = 7.5
	await wait(2)
	check(floori(sky.day) == floori(before) + 1, "a small step back is the same day")

	# Visitors as the game sees them.
	var list: Array[Dictionary] = sky.visits(1.0, 10.0)
	sky.day = (list[0]["start"] + list[0]["end"]) * 0.5
	sky.look()
	var now: Dictionary = sky.visitor()
	check(now["id"] == list[0]["id"] and absf(now["t"] - 0.5) < 0.05 and now["hours"] > 5.0, "the visitor that was foretold is here: %s" % str(now))
	sky.invite("garden")
	check(sky.visitor()["kind"] == "garden", "a test can ask for one")
	sky.invite("")

	# Good currents.
	var hours := 0
	for i in 24 * 30:
		sky.day = i / 24.0
		hours += 1 if sky.pull_discount("grove") > 0.0 else 0
	check(hours > 24 and hours < 24 * 12, "a good current now and then: %d of 720 hours" % hours)
	var good: Dictionary = sky.calendar.good_currents("grove", 2.0, 9.0)[0]
	sky.day = (good["start"] + good["end"]) * 0.5
	check(is_equal_approx(snappedf(sky.pull_discount("grove"), 0.01), 0.33), "it saves a third")

	# Booking.
	give({ "crystal": 10 })
	sky.day = list[0]["end"] + 0.05
	var coming: Dictionary = sky.visits(sky.day, 5.0).filter(func(v: Dictionary) -> bool: return v["start"] > sky.day)[0]
	check(sky.booking_problem(coming) == "Needs an anchor tower", "booking needs a tower: %s" % sky.booking_problem(coming))
	await _build_tower()
	check(sky.tower() != null, "there is a tower")
	check(sky.book(coming) and int(main.building.inventory["crystal"]) == 7, "booking costs three crystals")
	var held: Dictionary = sky.booking()
	check(held["id"] == coming["id"] and absf((held["end"] - held["start"]) / (coming["end"] - coming["start"]) - 1.5) < 0.02, "it stays half as long again")
	var later: Dictionary = sky.visits(sky.day, 8.0).filter(func(v: Dictionary) -> bool: return v["start"] > held["end"])[0]
	check(not sky.book(later) and int(main.building.inventory["crystal"]) == 7, "only one at a time")
	check(sky.cancel_booking() and int(main.building.inventory["crystal"]) == 10 and sky.booking().is_empty(), "calling it off gives them back")
	check(not sky.cancel_booking() and int(main.building.inventory["crystal"]) == 10, "only once")
	sky.book(coming)
	sky.day = coming["start"] + 0.01
	check(not sky.cancel_booking() and not sky.booking().is_empty(), "too late when it has arrived")
	sky.day = held["end"] + 0.1
	check(sky.booking().is_empty(), "and it is free again afterwards")

	# The page.
	p.mark("journal")
	var page: Control = Page.new()
	page.setup(main, null)
	root.add_child(page)
	page.refresh()
	await wait(3)
	page.tick()
	check(page.get_child_count() == 1, "the sky page opens")
	page.queue_free()


func _build_tower() -> void:
	var stock: Dictionary = main.building.inventory.duplicate()
	give({ "wood": 200, "stone": 200, "crystal": 20, "fiber": 60 })
	var plot: Transform3D = await Houses.clear_plot(main.building, Vector3(-4.0, 0, -15.5), 2.0)
	var built: Dictionary = await Houses.build(main.building, plot, "wood", [["foundation", 0, 0, 0, Grid.FLOOR, 0], ["anchor_tower", 0, 0, 0, Grid.SPACE, 0]])
	check(built["refused"].is_empty(), "a tower stands %s" % str(built["refused"]))
	main.building.inventory = stock
	await wait(3)


# --- Weather ----------------------------------------------------------------

func _weather() -> void:
	check(sky.cloud() == 0.0 and sky.wind_push() == Vector3.ZERO and sky.storminess() == 0.0 and sky.regrow_factor() == 1.0 and sky.visibility() == 1.0 and sky.farm_factor() == 1.0, "calm weather changes nothing")
	check(sky.effort(false) == 1.0, "flying costs as always")
	var count := {}
	var blocks := int(200.0 / sky.calendar.block_days())
	var storm_first := INF
	for seed_number in 12:
		var c := Calendar.new()
		c.rules = sky.rules
		c.seed_number = seed_number * 977 + 3
		for i in blocks:
			var id: String = c.weather(i)
			count[id] = int(count.get(id, 0)) + 1
			if id == "storm":
				storm_first = minf(storm_first, i * c.block_days())
	var total := 12.0 * blocks
	print("INFO weather shares: ", count)
	check(count.size() == 7, "all seven kinds happen")
	check(count["clear"] / total > 0.4 and count["storm"] / total < 0.12 and count["celestial"] / total < 0.06, "mostly clear, few storms, rare lights")
	check(storm_first >= 2.0, "no thunderstorm in the first two days: %.1f" % storm_first)
	for id: String in ["rain", "fog", "wind", "crystal", "storm", "celestial"]:
		sky.hold(id)
		await wait(4)
		print("INFO %s: cloud %.2f push %.1f regrow %.2f farm %.2f sight %.2f stormy %.2f '%s'" % [id, sky.cloud(), sky.wind_push().length(), sky.regrow_factor(), sky.farm_factor(), sky.visibility(), sky.storminess(), sky.headline()])
		check(sky.weather_now() == id and sky.headline() != "", "%s can be asked for" % id)
	sky.hold("thunder")
	check(sky.thunder() and sky.cloud() > 0.7 , "thunder has another name")
	check(sky.effort(false) > 1.4, "flying in a storm is hard")

	# The slow change.
	sky.hold("", false)
	await wait(60)
	check(sky.cloud() > 0.5 and not sky.thunder(), "the sky clears slowly")
	await wait(int(sky.rules["weather"]["seconds"]) * 60)
	check(sky.cloud() == 0.0 and sky.wind_push() == Vector3.ZERO, "and then all is as before")

	# A bolt: shown first, never deadly, not under a roof.
	sky.hold("storm")
	var player: Node = main.player
	stand(main.world, Vector3(3, main.world.ground_height(3, -7) + 0.1, -7))
	await wait(30)
	player.health = player.most_health()
	var found := false
	for i in 20:
		found = found or sky.weather.threaten()
	check(found and sky.weather._warned.visible, "a circle shows where the bolt will come down")
	sky.weather._target = player.global_position
	await wait(90)
	check(player.health == player.most_health(), "there is time to walk away")
	await wait(45)
	var lost: float = player.most_health() - player.health
	check(lost > 4.0 and lost <= 12.0 and sky.weather.strikes == 1, "a hit costs %.1f" % lost)
	var roof := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(12, 0.3, 12)
	roof.add_child(shape)
	main.add_child(roof)
	roof.global_position = player.global_position + Vector3.UP * 4.0
	await wait(3)
	found = false
	for i in 20:
		found = found or sky.weather.threaten()
	check(not found, "nobody is hit under a roof")
	roof.queue_free()

	# A storm rod takes the bolt.
	var b: Node3D = main.building
	var place := Vector3(9, main.world.ground_height(9, -2), -2)
	var body: Node3D = b._put({ "id": "storm_rod", "style": b.definition("storm_rod")["styles"].keys()[0], "building": null, "at": Transform3D(Basis.IDENTITY, place), "on": null })
	b.built.emit("storm_rod", body)
	await wait(70)
	var rod: Node3D = main.energy.rod_near(player.global_position, 20.0)
	check(rod != null, "a storm rod stands near")
	var hits := []
	main.energy.struck.connect(func(at: Vector3) -> void: hits.append(at))
	player.health = player.most_health()
	sky.weather._target = player.global_position
	sky.weather._strike()
	check(hits.size() == 1 and player.health == player.most_health(), "it takes the bolt, and nobody is hurt")

	# As in the real game: the calendar decides.
	sky.hold("")
	sky.calm = false
	for i in 400:
		if sky.calendar.weather(i) == "rain":
			sky.day = (i + 0.5) * sky.calendar.block_days()
			break
	await wait(int(sky.rules["weather"]["seconds"]) * 60 + 60)
	check(sky.weather_now() == "rain" and sky.cloud() > 0.7, "without a test the calendar brings the rain")
	sky.calm = true

	# Crystal shower.
	sky.hold("crystal")
	give({ "crystal": 0 })
	var out: Vector3 = main.world.land.open_spot(RandomNumberGenerator.new(), 0.0, 25.0, Vector2(-60, 70))
	stand(main.world, out + Vector3.UP)
	await wait(60 * 100)
	var lying: Array = sky.weather._shards.filter(func(s: Node3D) -> bool: return s.get_meta("amount_here") > 0)
	check(lying.size() >= 2 and lying.size() <= 5, "some crystals have fallen: %d" % lying.size())
	check(lying.all(func(s: Node3D) -> bool: return s.global_position.distance_to(out) < 40.0), "near the player")
	for i in 40:
		sky.weather.drop_shard()
	for shard: Node3D in sky.weather._shards:
		use(shard)
		use(shard)
	var got := int(main.building.inventory["crystal"])
	check(got >= 5 and got <= 10, "each is picked up once: %d" % got)


# --- Events -----------------------------------------------------------------

func _events() -> void:
	var e: Node3D = sky.events
	p.mark("journal")
	give({ "wood": 200, "stone": 200, "crystal": 50, "fiber": 60, "berry": 20 })
	stand(main.world, Vector3(0, 0.5, -5))
	main.atmosphere.time_of_day = 9.0
	await wait(30)
	check(not e.running(), "nothing starts by itself in a test")
	var wins := []
	sky.event_ended.connect(func(id: String, won: bool) -> void: wins.append([id, won]))

	check(e.start("bloom") and not e.start("find"), "never two at a time")
	check(e.spots.size() == 5 and sky.headline() == "Crystal bloom", "five flowers open")
	check(e.spots.all(func(at: Vector3) -> bool: return at.distance_to(main.player.global_position) < 42.0), "all of them near the player")
	await wait(20)
	check(e._stage.visible, "a light shows where")
	var knew: int = p.knowledge
	for i in 5:
		use(e._points[i])
		if i < 4:
			use(e._points[i])
	check(wins == [["bloom", true]] and p.fact("events") == 1 and p.knowledge > knew, "picking all of them wins once")
	use(e._points[4])
	check(p.fact("events") == 1, "not twice")
	check(e._last == "bloom", "it is not the next one again")

	check(e.start("find"), "a chest")
	await wait(10)
	for i in 8:
		use(e._points[0])
	check(p.fact("events") == 2 and not e.running(), "four digs open it")

	check(e.problem("anchor") != "" and not e.start("anchor"), "no tower, nothing to steady")
	await _build_tower()
	check(e.start("anchor") and e.spots.size() == 3, "three lights around the tower")
	await wait(10)
	for i in 3:
		use(e._points[i])
	check(p.fact("events") == 3, "steady again")

	var berries := int(main.building.inventory["berry"])
	check(e.start("migration") and e.cast.size() == 4, "a herd passes")
	await wait(20)
	use(e._points[0])
	check(p.fact("events") == 4 and int(main.building.inventory["berry"]) == berries - 3, "berries please them")
	await wait(200)
	check(e.start("migration"), "another herd")
	for i in 40:
		if not e.running():
			break
		if is_instance_valid(e.cast[0]):
			stand(main.world, main.world.to_local(e.cast[0].global_position) + Vector3(4, 1.0, 0))
		await wait(60)
	check(p.fact("events") == 5, "or just watching")
	await wait(200)

	check(e.start("curious"), "a curious one")
	for i in 40:
		if not e.running():
			break
		if i % 6 == 0 and is_instance_valid(e.cast[0]):
			stand(main.world, main.world.to_local(e.cast[0].global_position) + Vector3(3, 0.6, 0))
		await wait(60)
	check(p.fact("events") == 6, "it comes to whoever stands still")

	main.atmosphere.time_of_day = 22.0
	await wait(5)
	check(e.start("threat") and e.cast.size() == 3, "shadows")
	await wait(20)
	for c: Node3D in e.cast.duplicate():
		main.player.health = main.player.most_health()
		c.leaving = true
	await wait(30)
	check(p.fact("events") == 7, "all driven off")

	check(e.start("wisp"), "a light that leads")
	for i in 5:
		check(e._points[i].visible, "light %d" % (i + 1)) if i < 5 and e.running() else null
		stand(main.world, e.spots[i] + Vector3.UP * 0.5)
		await wait(20)
	check(p.fact("events") == 8, "followed to the end")

	var lost := wins.size()
	check(e.start("bloom"), "one that nobody wins")
	sky.day = sky.day + 0.4
	await wait(30)
	check(wins.size() == lost + 1 and wins[-1] == ["bloom", false] and p.fact("events") == 8, "ends without a reward")

	# Far out on the hills it happens there, on dry ground.
	var out: Vector3 = main.world.land.open_spot(RandomNumberGenerator.new(), 0.0, 25.0, Vector2(70, 60))
	stand(main.world, out + Vector3.UP)
	await wait(40)
	for id: String in ["wisp", "migration", "find"]:
		check(e.start(id), "%s, far from the middle" % id)
		check(e.spots.all(func(at: Vector3) -> bool: return main.world.land.inside(at.x, at.z, 3.0) and at.distance_to(out) < (160.0 if id == "wisp" else 45.0) and main.world.land.water_at(at.x, at.z) < -100.0), "%s stays near and dry" % id)
		await wait(10)
		e._end(false)

	# By itself, in the real game.
	sky.calm = false
	sky.day = 3.4
	e._next = 3.39
	stand(main.world, Vector3(0, 0.5, -5))
	await wait(90)
	check(e.running() and e.id != "find", "the next one comes by itself: %s" % e.id)


# --- Currents ----------------------------------------------------------------

func _currents() -> void:
	var c: Node3D = sky.currents
	check(c.flow(c.routes[0]["rings"][3].origin) == Vector3.ZERO and not c.routes[0]["node"].visible, "the air is still before the spire wakes")
	p.mark("journal")
	c._show()
	check(c.routes[0]["node"].visible and not c.routes[5]["node"].visible, "five routes, and one nobody knows")
	await _routes_free("while the islands drift")
	for island: Node3D in main.world.sky_islands:
		if island.outer:
			continue
		var turn: float = main.world.berths()[main.world.sky_islands.find(island)]
		island.global_transform = main.anchor.dock_place(island, turn)
		island.dock(true)
	await wait(5)
	await _routes_free("with all islands at home")
	for route: Dictionary in c.routes:
		print("INFO %s: %.0f m, %d rings, time %.0f" % [route["id"], route["length"], route["rings"].size(), route["time"]])

	# Through the rings as a flyer.
	var route: Dictionary = c.route("grove")
	var races: float = p.fact("races")
	await _fly(route, 60.0)
	check(p.fact("rings") == route["rings"].size(), "every ring counts: %d" % p.fact("rings"))
	check(p.fact("races") == races and c.best.is_empty(), "too slow is no race won")
	await wait(16 * 60)
	await _fly(route, route["time"] * 0.8)
	check(p.fact("races") == races + 1 and c.best.has("grove"), "in time: %.1f" % c.best.get("grove", 0.0))
	await wait(60)
	var crystals := int(main.building.inventory.get("crystal", 0))
	await _fly(route, route["time"] * 0.7)
	check(p.fact("races") == races + 1 and int(main.building.inventory.get("crystal", 0)) == crystals and c.best["grove"] < route["time"] * 0.75, "again: a better time, no second reward")

	# The hidden one.
	var high: Dictionary = c.route("high")
	main.player.global_position = high["rings"][0].origin + Vector3(6, 0, 0)
	c._show()
	check(p.has("current high") and high["node"].visible, "coming close shows the hidden one")

	# Updraft.
	var foot: Vector3 = c.updrafts[0]["foot"]
	check(c.flow(foot + Vector3(0, 12, 0)).y > 5.0 and c.flow(foot + Vector3(5, 12, 0)).y < 0.1, "an updraft lifts, beside it nothing does")
	var inland: Array = c.updrafts.filter(func(u: Dictionary) -> bool: return main.world.land.inside(u["foot"].x, u["foot"].z, 15.0))
	check(inland.size() == 4 and inland.all(func(u: Dictionary) -> bool: return absf(u["foot"].y + 1.0 - main.world.ground_height(u["foot"].x, u["foot"].z)) < 0.1), "four more stand on the hills of home")
	check(inland.all(func(u: Dictionary) -> bool: return main.world.land.field.room(Vector2(u["foot"].x, u["foot"].z)) > 3.6), "and no tree stands in them")


func _routes_free(label: String) -> void:
	await wait(3)
	var space: PhysicsDirectSpaceState3D = main.world.get_world_3d().direct_space_state
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = SphereShape3D.new()
	query.shape.radius = 3.0
	query.collision_mask = 1
	query.exclude = [main.player.get_rid()]
	var hits := []
	for route: Dictionary in sky.currents.routes:
		var curve: Curve3D = route["curve"]
		for i in int(route["length"] / 2.0):
			query.transform = Transform3D(Basis.IDENTITY, curve.sample_baked(i * 2.0))
			if i % 8 == 0: # what stands far from the player is no body otherwise
				main.world.wake(curve.sample_baked(i * 2.0), 24.0)
				await wait(3)
			for hit in space.intersect_shape(query, 1):
				hits.append("%s at %.0f: %s" % [route["id"], i * 2.0, hit["collider"].name])
	check(hits.is_empty(), "nothing stands in the way %s %s" % [label, str(hits.slice(0, 4))])


## Moves the player along the route in this many seconds, as if it flew.
func _fly(route: Dictionary, seconds: float) -> void:
	var player: Node = main.player
	var curve: Curve3D = route["curve"]
	var steps := int(seconds * 60.0)
	var first: Vector3 = curve.sample_baked(0.0) - (curve.sample_baked(1.0) - curve.sample_baked(0.0)) * 2.0
	player.flying = true
	player.set_physics_process(false)
	player.global_position = first - Vector3.UP * 1.1
	await wait(2)
	for i in steps + 1:
		player.flying = true
		player.global_position = curve.sample_baked(route["length"] * i / steps) - Vector3.UP * 1.1
		await physics_frame
	player.flying = false
	player.set_physics_process(true)


# --- Glider -------------------------------------------------------------------

func _glider() -> void:
	var player: Node = main.player
	var foot := Vector3(0, 90, 60)
	player.global_position = foot
	player.velocity = Vector3.ZERO
	await wait(20) # it may no longer jump from where it stood
	Input.action_press("jump")
	await wait(30)
	check(player.gliding == 0.0 and player.velocity.y < -8.0, "without the technology one falls: %.1f %s %s" % [player.velocity.y, player.global_position, player.gliding])
	p.unlock("glider", true)
	player.global_position = foot
	player.velocity = Vector3.ZERO
	player._pivot.rotation = Vector3.ZERO
	await wait(60)
	check(player.gliding > 0.9 and absf(player.velocity.y + 2.2) < 0.4, "holding jump opens the glider: sinks %.1f" % player.velocity.y)
	var speed: float = Vector2(player.velocity.x, player.velocity.z).length()
	check(absf(speed - 9.0) < 0.8 and player.global_position.z < foot.z - 4.0, "it goes where one looks, %.1f m/s" % speed)
	player._pivot.rotation.x = -1.2
	await wait(60)
	check(player.velocity.y < -5.0 and Vector2(player.velocity.x, player.velocity.z).length() > 11.0, "looking down dives")
	player._pivot.rotation.x = 0.0
	Input.action_release("jump")
	await wait(30)
	check(player.gliding == 0.0 and not player._glider.visible or player.gliding < 0.05, "letting go closes it")

	# On land: an ordinary jump stays one, and landing closes it.
	stand(main.world, Vector3(0, 0.3, -5))
	player.velocity = Vector3.ZERO
	await wait(40)
	Input.action_press("jump")
	var opened := false
	for i in 50:
		await physics_frame
		opened = opened or player.gliding > 0.0
	Input.action_release("jump")
	check(not opened, "a jump on the ground does not open it")
	player.global_position = Vector3(0, 6, 17)
	player.velocity = Vector3.ZERO
	Input.action_press("jump")
	await wait(60 * 6)
	Input.action_release("jump")
	await wait(20)
	check(player.is_on_floor() and player.gliding == 0.0 and player.health == player.most_health(), "it lands softly")

	# Updraft and current.
	p.mark("journal")
	sky.currents._show()
	var up: Vector3 = sky.currents.updrafts[0]["foot"]
	player.global_position = up + Vector3(0, 16, 0)
	player.velocity = Vector3.ZERO
	player._pivot.rotation = Vector3(0, 0, 0)
	Input.action_press("jump")
	var top := 0.0
	for i in 60 * 6:
		await physics_frame
		# keeps turning to stay inside
		player.global_position.x = up.x
		player.global_position.z = up.z
		top = maxf(top, player.global_position.y)
	check(top > up.y + 32.0, "an updraft carries it from %.0f up to %.0f m" % [up.y + 16.0, top])
	var route: Dictionary = sky.currents.route("grove")
	var ring: Transform3D = route["rings"][2]
	player.global_position = ring.origin - Vector3.UP
	player._pivot.rotation = Vector3(0, atan2(ring.basis.z.x, ring.basis.z.z), 0)
	player.velocity = -ring.basis.z * 9.0
	await wait(60)
	var along := Vector2(player.velocity.x, player.velocity.z).length()
	var way: Vector3 = sky.currents.flow(player.global_position)
	check(along > 11.0 and way != Vector3.ZERO and rad_to_deg(player.velocity.angle_to(way)) < 20.0, "a current takes it along, %.1f m/s, up and down with it" % along)
	Input.action_release("jump")
	check(is_equal_approx(sky.effort(true), 0.35), "flying in a current takes a third of the stamina")
	stand(main.world, Vector3(0, 0.5, -5))
	await wait(10)

	# Wind pushes, but not at the ground.
	sky.hold("wind")
	var high: Vector3 = sky.wind_on(Vector3(0, 90, 200), player)
	var low: Vector3 = sky.wind_on(Vector3(0, main.world.ground_height(0, -5) + 1.0, -5), player)
	check(high.length() > 1.0 and high.length() < 8.0 and low.length() < high.length() * 0.6, "wind pushes %.1f in the air, %.1f at the ground" % [high.length(), low.length()])


# --- Saving --------------------------------------------------------------------

func _save() -> void:
	p.mark("journal")
	give({ "crystal": 20, "berry": 9 })
	stand(main.world, Vector3(0, 0.5, -5))
	main.atmosphere.time_of_day = 9.0
	await wait(20)
	sky.day = 6.4
	sky.currents.best["marsh"] = 14.5
	sky.events.start("bloom")
	use(sky.events._points[0])
	use(sky.events._points[1])
	await _build_tower()
	var list: Array = sky.visits(sky.day, 6.0).filter(func(v: Dictionary) -> bool: return v["start"] > sky.day)
	sky.book(list[0])
	var spots: Array = sky.events.spots.duplicate()
	var text := JSON.stringify(sky.save_data())
	var data: Dictionary = JSON.parse_string(text)
	var visits_before := str(sky.visits(0.0, 20.0))
	sky.calendar.seed_number = 99
	sky.load_data({})
	check(sky.booking().is_empty() and not sky.events.running() and sky.currents.best.is_empty(), "an empty save is a new sky")
	main.atmosphere.time_of_day = 9.6
	sky.load_data(data)
	check(absf(sky.day - 6.4) < 0.01 and str(sky.visits(0.0, 20.0)) == visits_before, "the same day and the same visits")
	check(sky.booking().get("id", "") == list[0]["id"] and sky.currents.best == { "marsh": 14.5 }, "booking and best time are back")
	check(sky.events.id == "bloom" and sky.events.done.size() == 2 and sky.events.spots[3].distance_to(spots[3]) < 0.01, "so is the event with two flowers picked")
	var events: float = p.fact("events")
	for i in 5:
		use(sky.events._points[i])
	check(p.fact("events") == events + 1 and not sky.events.running(), "three more finish it")
	check(JSON.stringify(sky.save_data()).length() < 2000, "the save is small")
	var bad: Array[Dictionary] = [{ "seed": "x", "day": -4, "booked": "no", "rich": [1, [2]], "weather": 3, "currents": { "best": [1] }, "events": { "id": "bloom", "ends": 0.3, "spots": [1, "a", [1, 2]] } },
			{ "seed": 1e30, "day": INF, "booked": [NAN, -5, {}, 1e20], "rich": [["a", "b"], [1, 1e9]], "weather": { "shower": [1, "z"] }, "currents": { "best": { "grove": -3, "x": 5 } }, "events": { "id": 7, "next": "soon", "last": 4, "place": 3 } },
			{ "events": { "id": "wisp", "ends": 0.5, "spots": [[0, 0, 0]], "done": [1, 1, 99] }, "day": 0.4 }]
	for one in bad:
		sky.load_data(one)
		await wait(20)
		sky.headline()
	check(sky.day >= 0.0 and sky.day < 1e6 and not sky.events.running(), "nonsense in a save does no harm")
