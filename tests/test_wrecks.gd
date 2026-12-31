extends "res://tests/support/expansion_test.gd"
## The drifting wrecks: a whole visit, the puzzle of each kind, coming home, saving, a crowded home.
## --only=visit | kinds | walk | save | odd | crowded | creature | friends | sky

const KINDS := ["station", "transport", "platform", "settlement", "garden"]

var visit := {} ## what the sky says now


func _run() -> void:
	_connect_sky()
	main.creatures.spawning = false
	main.wrecks._remove()
	main.wrecks.state = {}
	for part: String in ["visit", "kinds", "walk", "save", "odd", "crowded", "creature", "friends", "sky"]:
		if options.has("only") and options["only"] != part:
			continue
		print("--- ", part)
		await call("_" + part)


func _connect_sky() -> void:
	main.wrecks.visitor_source = func() -> Dictionary: return visit


## A visit in the form of sky.gd. `t` near 0 = it only just came.
func _comes(kind: String, seed_: int, hours := 12.0, t := 0.3, id := "") -> void:
	visit = { "id": id if id != "" else "%s_%d" % [kind, seed_], "kind": kind, "seed": seed_, "start": 3.0, "end": 3.65, "hours": hours, "t": t }


func _until(done: Callable, seconds: float) -> bool:
	for i in int(seconds * 60.0):
		if done.call():
			return true
		await physics_frame
	return done.call()


func _berthed() -> bool:
	return main.wrecks.phase == main.wrecks.Phase.BERTHED and main.wrecks._settling == 0


## Lets a wreck come that is at its berth at once.
func _lies(kind: String, seed_: int, id := "") -> Node3D:
	visit = {}
	main.wrecks._remove()
	_comes(kind, seed_, 12.0, 0.3, id)
	if not await _until(_berthed, 12.0):
		check(false, kind + " arrives")
	await wait(3)
	return main.wrecks.wreck


func _aboard(wreck: Node3D) -> void:
	stand(wreck, wreck.spots["dock"].origin + Vector3(0, 0.4, -1.2))
	await wait(45)


## On the ground of home, not beside or below it.
func _at_home(at: Vector3) -> bool:
	return Vector2(at.x, at.z).length() < main.world.home_rim(atan2(at.z, at.x)) and at.y > main.world.ground_height(at.x, at.z) - 0.6


func _have(thing: String) -> int:
	return int(main.building.inventory.get(thing, 0))


func _pack() -> Dictionary:
	return main.building.inventory.duplicate()


func _said(words: String) -> bool:
	return messages.any(func(text: String) -> bool: return words in text)


# --- A whole visit ----------------------------------------------------------

func _visit() -> void:
	var wrecks: Node3D = main.wrecks
	messages.clear()
	_comes("station", 4, 15.0, 0.0001)
	check(await _until(func() -> bool: return wrecks.wreck != null and wrecks.wreck.built() and wrecks.wreck.visible, 6.0), "a wreck is built and shows itself")
	check(_said("research station") and _said("15 hours"), "its arrival is told, with how long it stays")
	var far: float = wrecks.wreck.global_position.distance_to(main.player.global_position)
	check(far > 90.0, "it starts far away (%d m)" % far)
	check(wrecks.wreck.solid.get_parent() == null, "nothing of it is solid while it moves")
	var longest := 0.0
	var last: Vector3 = wrecks.wreck.global_position
	var closest := INF
	wrecks._berth.look_around()
	while wrecks.phase == wrecks.Phase.COMING:
		await physics_frame
		longest = maxf(longest, last.distance_to(wrecks.wreck.global_position) * 60.0)
		last = wrecks.wreck.global_position
		closest = minf(closest, wrecks._berth.room(last, wrecks.wreck.radius))
	check(longest < 14.0, "it comes gently (at most %.1f m/s)" % longest)
	check(closest > 0.0, "and touches nothing on its way (%.1f m)" % closest)
	await wait(6)
	var wreck: Node3D = wrecks.wreck
	check(wreck.global_position.distance_to(wrecks.state["place"].origin) < 0.01, "it lies still at its berth")
	check(wrecks.bridge != null and wrecks.bridge.from.distance_to(wrecks.bridge.to) < 30.0, "a bridge connects it with home (%.1f m)" % wrecks.bridge.from.distance_to(wrecks.bridge.to))
	check(main.progress.fact("visitor boarded") == 0, "nobody has been on it")
	await _aboard(wreck)
	check(main.player.is_on_floor() and wreck.holds(main.player.global_position), "one can stand on it")
	check(main.progress.fact("visitor boarded") == 1, "that counts as boarded")
	# Building.
	check(main.building.problem({ "id": main.building.parts[0]["id"], "style": "stone", "at": Transform3D(Basis.IDENTITY, wreck.global_position), "building": null }) != "" and wrecks.forbids(wreck.global_position) != "", "nothing can be built on it")
	check(wrecks.forbids(Vector3.ZERO) == "", "but at home as before")
	# The cache.
	var cache: Node = wreck.usables["cache"]
	check(use_text(cache).begins_with("!"), "the cache is locked: " + use_text(cache))
	var before := _pack()
	use(cache)
	check(_pack() == before and main.progress.fact("wrecks") == 0, "a locked cache gives nothing")
	_solve_station(wreck)
	check(wreck.state["solved"] and use_text(cache) == "Open the cache", "the mirrors open it")
	use(cache)
	check(_have("crystal") > int(before.get("crystal", 0)), "it holds rare things")
	check(main.progress.fact("wrecks") == 1, "the wreck counts")
	before = _pack()
	use(cache)
	check(_pack() == before and main.progress.fact("wrecks") == 1 and use_text(cache) == "", "and only once")
	# Warnings.
	messages.clear()
	for hours: float in [3.0, 1.9, 1.5, 0.9, 0.2, 0.1]:
		visit["hours"] = hours
		await wait(40)
	check(messages.filter(func(m: String) -> bool: return "two more hours" in m).size() == 1 and messages.filter(func(m: String) -> bool: return "in an hour" in m).size() == 1 and messages.filter(func(m: String) -> bool: return "about to leave" in m).size() == 1, "it warns three times, each once")
	# It leaves with the player on it.
	var held := _pack()
	var health: float = main.player.health
	visit = {}
	check(await _until(func() -> bool: return wrecks.phase == wrecks.Phase.EVACUATING, 2.0), "it gets ready to leave")
	var lowest := INF
	var deck: float = wreck.global_position.y
	for i in 300:
		await physics_frame
		lowest = minf(lowest, main.player.global_position.y)
	var at: Vector3 = main.player.global_position
	check(_at_home(at) and main.player.is_on_floor(), "the player stands at home again")
	check(lowest > minf(main.world.ground_height(wrecks.state["shore"].x, wrecks.state["shore"].z), deck) - 1.5 and main.player.health >= health and _pack() == held, "was never dropped and lost nothing")
	check(wrecks.phase == wrecks.Phase.LEAVING and wreck.solid.get_parent() == null and wrecks.bridge == null, "the bridge is gone and it drifts off")
	check(await _until(func() -> bool: return wrecks.wreck == null, 50.0), "and is freed when it is far away")
	await wait(3)
	check(not is_instance_valid(wreck), "nothing is left of it")


func _solve_station(wreck: Node3D) -> void:
	for i in 2:
		for n in 8:
			if int(wreck.state["puzzle"]["mirrors"][i]) != 0:
				use(wreck.usables["mirror_%d_stand" % i])


## With the visitor of the real sky instead of the stand-in.
func _sky() -> void:
	var wrecks: Node3D = main.wrecks
	if not main.sky.has_method("invite"):
		print("INFO the sky has no invite()")
		return
	visit = {}
	wrecks._remove()
	wrecks.visitor_source = Callable()
	main.sky.invite("transport")
	check(await _until(func() -> bool: return wrecks.wreck != null, 3.0) and wrecks.wreck.kind == "transport", "the sky sends a barge")
	check(await _until(_berthed, 60.0), "it comes to its berth")
	await _aboard(wrecks.wreck)
	check(main.progress.fact("visitor boarded") == 1, "and can be boarded")
	main.sky._guest = { "id": "gone", "start": 0.0, "end": 0.0 }
	if main.sky.visitor().is_empty():
		check(await _until(func() -> bool: return wrecks.wreck == null, 60.0), "it leaves when the sky says so")
	check(_at_home(main.player.global_position) and main.player.is_on_floor(), "the player is at home")


# --- Each kind --------------------------------------------------------------

func _kinds() -> void:
	give({ "crystal": 0, "wood": 0 })
	for i in 5:
		for seed_: int in [3 + i, 100 + i * 7, 5201 + i]:
			var wreck := await _lies(KINDS[i], seed_)
			var name_ := "%s %d: " % [KINDS[i], seed_]
			check(not wreck.state["solved"] and wreck.state["picks"].size() in [1, 2], name_ + "closed, with " + ", ".join(wreck.state["picks"]))
			call("_wrong_" + KINDS[i], wreck)
			check(not wreck.state["solved"], name_ + "wrong moves do not solve it")
			wreck.reset()
			if KINDS[i] != "station":
				check(wreck.state["puzzle"] == _fresh(KINDS[i]), name_ + "it can be put back")
			await wait(5)
			call("_solve_" + KINDS[i], wreck)
			check(wreck.state["solved"], name_ + "solved")
			check(_all_quiet(wreck), name_ + "nothing of the puzzle can be used any more")
			for what: String in ["cache", "box_0", "box_1", "record", "machine"]:
				if wreck.usables.has(what):
					var before := _pack()
					var knowledge: int = main.progress.knowledge
					use(wreck.usables[what])
					check(_pack() != before or main.progress.knowledge > knowledge, name_ + what + " gives something")
					before = _pack()
					knowledge = main.progress.knowledge
					use(wreck.usables[what])
					check(_pack() == before and knowledge == main.progress.knowledge and use_text(wreck.usables[what]) == "", name_ + what + " only once")
			await wait(3)
		check(main.progress.fact("record wreck_" + KINDS[i]) == 1, KINDS[i] + ": its recording was among the first things")
	check(main.progress.fact("wrecks") == 15, "fifteen visits counted")


func _fresh(kind: String) -> Dictionary:
	return { "transport": { "on": 0 }, "platform": { "on": 0 }, "settlement": { "set": [], "hand": "" }, "garden": { "given": [0, 0, 0], "jug": 0 } }[kind]


func _all_quiet(wreck: Node3D) -> bool:
	for name_: String in wreck.usables:
		if not name_ in ["cache", "box_0", "box_1", "record", "machine"] and use_text(wreck.usables[name_]) != "":
			return false
	return true


func _wrong_station(wreck: Node3D) -> void:
	use(wreck.usables["mirror_0_stand"])


func _wrong_transport(wreck: Node3D) -> void:
	use(wreck.usables["ballast_0"])


func _solve_transport(wreck: Node3D) -> void:
	for i in 3:
		if (int(wreck.state["puzzle"]["on"]) ^ wreck.goal()) & (1 << i):
			use(wreck.usables["ballast_%d" % i])


func _wrong_platform(wreck: Node3D) -> void:
	use(wreck.usables["breaker_%d" % wreck.order()[0]])
	use(wreck.usables["breaker_%d" % wreck.order()[2]])
	check(int(wreck.state["puzzle"]["on"]) == 0, "platform: a wrong breaker throws all of them out")


func _solve_platform(wreck: Node3D) -> void:
	for i: int in wreck.order():
		use(wreck.usables["breaker_%d" % i])


func _wrong_settlement(wreck: Node3D) -> void:
	use(wreck.usables["table"])
	use(wreck.usables["jug"])
	use(wreck.usables["bread"]) # the hands are full
	check(wreck.state["puzzle"]["hand"] == "jug", "settlement: one thing at a time")


func _solve_settlement(wreck: Node3D) -> void:
	for thing: String in ["candle", "bowls", "bread", "jug"]:
		use(wreck.usables[thing])
		use(wreck.usables["table"])


func _wrong_garden(wreck: Node3D) -> void:
	use(wreck.usables["root_0"])
	use(wreck.usables["spring"])
	use(wreck.usables["root_1"])


func _solve_garden(wreck: Node3D) -> void:
	for i in 3:
		for n in 3:
			if use_text(wreck.usables["root_%d" % i]) != "":
				if int(wreck.state["puzzle"]["jug"]) == 0:
					use(wreck.usables["spring"])
				use(wreck.usables["root_%d" % i])


# --- On foot ----------------------------------------------------------------

## Walks across the bridge with the keys, to the cache, and back.
func _walk() -> void:
	for i in 5:
		if options.has("kind") and options["kind"] != KINDS[i]:
			continue
		var wreck := await _lies(KINDS[i], 11 + i)
		await wait(150)
		var bridge: Node3D = main.wrecks.bridge
		main.player.velocity = Vector3.ZERO
		main.player.global_position = bridge.from + (bridge.from - bridge.to).normalized() * Vector3(2.0, 0, 2.0) + Vector3.UP * 1.0
		await wait(30)
		var inside := wreck.to_global(wreck.spots["dock"].origin + Vector3(0, 0, -2.2))
		check(await _go(bridge.to) and await _go(inside), KINDS[i] + ": one can walk there")
		check(wreck.holds(main.player.global_position) and main.player.is_on_floor(), KINDS[i] + ": and stands on deck")
		# Everything that is used can be reached: some free place to stand within 3 m of it.
		for name_: String in wreck.usables:
			check(_reachable(wreck.usables[name_]), "%s: room beside %s" % [KINDS[i], name_])
		check(await _go(bridge.to) and await _go(bridge.from), KINDS[i] + ": and back again")


func _go(to: Vector3) -> bool:
	var player: CharacterBody3D = main.player
	Input.action_press("move_forward")
	var there := await _until(func() -> bool:
		var way := to - player.global_position
		player._pivot.rotation.y = atan2(-way.x, -way.z)
		return Vector2(way.x, way.z).length() < 0.6 and absf(way.y) < 1.6, 12.0)
	Input.action_release("move_forward")
	if not there:
		print("INFO stuck at ", main.wrecks.wreck.to_local(player.global_position), " wanted ", main.wrecks.wreck.to_local(to))
	return there


func _reachable(body: Node3D) -> bool:
	var space := body.get_world_3d().direct_space_state
	var shape := CapsuleShape3D.new()
	shape.radius = 0.35
	shape.height = 1.8
	for i in 24:
		var from := body.global_position + Vector3(cos(i * TAU / 12.0), 0, sin(i * TAU / 12.0)) * (1.3 if i < 12 else 2.2) + Vector3.UP * 1.6
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 3.0, 1, [main.player.get_rid()]))
		if hit.is_empty() or hit["normal"].y < 0.75:
			continue
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = shape
		query.collision_mask = 1
		query.exclude = [main.player.get_rid()]
		query.transform.origin = hit["position"] + Vector3.UP * 1.0
		if space.intersect_shape(query, 1).is_empty():
			return true
	return false


# --- Saving -----------------------------------------------------------------

## Saves and starts the game again from the file.
func _reload(now: Dictionary) -> void:
	check(main.save_game.save(), "saved")
	await _restart(now)


func _restart(now: Dictionary) -> void:
	main.queue_free()
	await wait(3)
	visit = now
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	_connect_sky()
	main.creatures.spawning = false
	notices.clear()
	messages.clear()
	main.progress.message.connect(func(text: String) -> void: messages.append(text))
	await _until(func() -> bool: return main.save_game._loaded, 10.0)
	await wait(20)


func _save() -> void:
	var wreck := await _lies("garden", 21)
	var place: Transform3D = wreck.global_transform
	var picks: Array = wreck.state["picks"].duplicate()
	await _aboard(wreck)
	use(wreck.usables["spring"])
	use(wreck.usables["root_0"])
	var puzzle: Dictionary = wreck.state["puzzle"].duplicate(true)
	var other := ""
	for what: String in ["record", "box_0", "machine"]:
		if wreck.usables.has(what):
			other = what
	use(wreck.usables[other])
	var stood: Vector3 = main.player.global_position
	var held := _pack()
	await _reload(visit)
	wreck = main.wrecks.wreck
	check(wreck != null and _berthed(), "after loading in the middle of a visit it lies there")
	check(wreck.global_transform.is_equal_approx(place) or wreck.global_position.distance_to(place.origin) < 0.02, "at the same place")
	check(wreck.state["picks"] == picks, "with the same things")
	check(wreck.state["puzzle"]["given"].map(func(n: Variant) -> int: return int(n)) == puzzle["given"] and int(wreck.state["puzzle"]["jug"]) == int(puzzle["jug"]), "and the puzzle as it was")
	check(use_text(wreck.usables[other]) == "" and _pack() == held, "what was taken stays taken: " + other)
	check(main.player.global_position.distance_to(stood) < 1.0 and main.player.is_on_floor(), "the player stands on it where the home was saved")
	check(not _said("drifts in"), "nobody announces it again")
	_solve_garden(wreck)
	use(wreck.usables["cache"])
	held = _pack()
	await _reload(visit)
	wreck = main.wrecks.wreck
	check(use_text(wreck.usables["cache"]) == "" and wreck.state["solved"] and main.progress.fact("wrecks") == 1, "an open cache stays open and empty")
	use(wreck.usables["cache"])
	check(_pack() == held, "and pays no second time")
	# The home is loaded when it has gone.
	await _aboard(wreck)
	await _reload({})
	check(main.wrecks.wreck == null, "it has gone in the meantime")
	var at: Vector3 = main.player.global_position
	check(_at_home(at) and main.player.is_on_floor() and _said("own shore"), "the player wakes up at home")
	# The same visit again, then a new one.
	visit = {}
	_comes("garden", 21)
	await _until(_berthed, 8.0)
	check(use_text(main.wrecks.wreck.usables["cache"]) == "", "the same visit has nothing new")
	await _lies("garden", 21, "garden_later")
	check(use_text(main.wrecks.wreck.usables["cache"]) != "" and main.wrecks.save_data()["id"] == "garden_later", "a later one starts afresh and the old one is forgotten")
	# From the bridge.
	stand(main.wrecks.bridge, main.wrecks.bridge.from.lerp(main.wrecks.bridge.to, 0.6) + Vector3.UP * 0.3)
	await wait(30)
	check(main.player.is_on_floor(), "standing on the bridge")
	await _reload(visit)
	check(main.wrecks.holds(main.player.global_position) and main.player.is_on_floor(), "saved on the bridge, one starts on deck")


func _odd() -> void:
	var wrecks: Node3D = main.wrecks
	visit = {}
	var nonsense := [{}, { "id": 5 }, { "id": "x", "kind": "castle" }, { "id": "a", "kind": "station", "seed": "no", "picks": 7, "taken": { "a": 1 }, "puzzle": [], "place": [1, 2], "aboard": "here" },
			{ "id": "station_9", "kind": "station", "seed": 9.0, "picks": ["gold", "record", "record", 4], "taken": [1, "cache", "cache"], "solved": 1, "puzzle": { "mirrors": [99, "b", 3] }, "place": [1e9, 0, 0, 0], "shore": [0, 0, 0, 0], "friends": [3], "warned": -8, "here": true }]
	for data: Dictionary in nonsense:
		wrecks.load_data(data)
		await wait(2)
		check(wrecks.wreck == null, "nonsense does no harm")
	check(wrecks.state["picks"] == ["record"] and wrecks.state["taken"] == ["cache"] and not wrecks.state["solved"], "and what makes sense is kept")
	for row: Array in [["station", { "mirrors": [99, "b"] }], ["transport", { "on": 1e12 }], ["platform", { "on": "all" }], ["settlement", { "set": ["jug", "jug", 4, "sword"], "hand": 8 }], ["garden", { "given": [9, -4], "jug": 77 }]]:
		_comes(row[0], 9)
		wrecks.load_data({ "id": visit["id"], "kind": row[0], "seed": 9, "picks": ["resources", "machine", "creature"], "taken": [], "puzzle": row[1], "place": [0.0, 2.4, 42.0, PI], "shore": [0.0, 0.0, 21.0, 0.0], "here": true, "aboard": [0.0, 0.3, 5.0, 0.0], "friends": { "nobody": [0, 0, 0, 0] } })
		check(wrecks.phase == wrecks.Phase.BERTHED, row[0] + " is there at once")
		wrecks._berth.look_around()
		check(wrecks._berth.room(wrecks.wreck.global_position, wrecks.wreck.radius) > 0.0, row[0] + " is not inside a home that has grown")
		await wait(12)
		call("_solve_" + row[0], wrecks.wreck)
		check(wrecks.wreck.state["solved"], row[0] + " can still be solved")
		visit = {}
		wrecks._remove()
		await wait(2)
	check(JSON.parse_string(JSON.stringify(wrecks.save_data())) is Dictionary, "what is saved is plain data")
	# Odd things from the sky.
	for strange: Dictionary in [{ "id": "z", "kind": "palace", "hours": 4.0 }, { "hours": 3.0 }, { "id": "", "kind": "garden", "hours": 3.0 }]:
		visit = strange
		await wait(40)
		check(wrecks.wreck == null, "an unknown visitor is left alone")
	# It leaves before it has arrived.
	_comes("platform", 8, 10.0, 0.0001)
	await wait(240)
	visit = {}
	check(await _until(func() -> bool: return wrecks.wreck == null, 50.0), "one that turns around on its way is gone as well")


# --- Friends and creatures --------------------------------------------------

func _friends() -> void:
	var wreck := await _lies("settlement", 12)
	await _aboard(wreck)
	var friend: Node3D = main.creatures.add_wild("mossback", "home", wreck.ground(Vector3(-1.5, 0, 4.5)), 4)
	main.creatures.befriend(friend)
	friend.r.task = "stay"
	friend.set_nest(friend.global_position)
	await wait(30)
	check(main.wrecks.holds(friend.global_position), "a friend is on the wreck")
	var uid: String = friend.r.uid
	await _reload(visit)
	friend = main.creatures.find(uid)
	check(friend != null and main.wrecks.wreck.holds(friend.global_position), "after loading it is there again")
	visit = {}
	await wait(520)
	check(friend.alive() and _at_home(friend.global_position), "it comes home when the wreck leaves")
	check(_at_home(friend.nest()), "and lives at home from now on")
	# Riding.
	await _until(func() -> bool: return main.wrecks.wreck == null, 50.0)
	wreck = await _lies("platform", 13)
	friend.appear(wreck.ground(Vector3(0, 0, 6.0)))
	await wait(5)
	main.player.set_mount(friend)
	await wait(30)
	visit = {}
	await wait(420)
	check(main.player.mount == friend and main.player.is_on_floor() and _at_home(main.player.global_position), "a rider comes home in the saddle")
	main.player.set_mount(null, main.player.global_position)


func _creature() -> void:
	var tried := 0
	for i in 5:
		for seed_ in range(30, 80):
			visit = {}
			main.wrecks._remove()
			if not "creature" in main.wrecks._choose(KINDS[i], seed_):
				continue
			var wreck := await _lies(KINDS[i], seed_)
			var guest: Node3D = wreck.creature
			check(guest != null and guest.r.mutation != "" and wreck.holds(guest.global_position), "%s: a %s %s lives here" % [KINDS[i], guest.r.mutation, guest.r.species])
			if i == 1:
				await _aboard(wreck)
				check(guest.taming.ready(), "it takes food")
				main.creatures.befriend(guest)
				await wait(40)
				check(wreck.creature == null and "creature" in wreck.state["taken"], "a tamed one belongs to the player")
				await _reload(visit)
				check(main.wrecks.wreck.creature == null and main.creatures.friends().size() == 1, "and does not come a second time")
				visit = {}
				await wait(500)
				check(main.creatures.friends().size() == 1 and _at_home(main.creatures.friends()[0].global_position), "it comes along home")
				await _until(func() -> bool: return main.wrecks.wreck == null, 50.0)
			else:
				visit = {}
				await wait(520)
				check(not is_instance_valid(guest) or guest.leaving, "%s: a wild one vanishes with the wreck" % KINDS[i])
			tried += 1
			break
	check(tried == 5, "every kind can bring one")


# --- Many islands -----------------------------------------------------------

func _crowded() -> void:
	var wrecks: Node3D = main.wrecks
	var berths: PackedFloat32Array = PackedFloat32Array(main.world.berths())
	var next := 0
	for island: Node3D in main.world.sky_islands:
		if island.outer:
			continue
		var place: Transform3D = main.anchor.dock_place(island, berths[next % berths.size()])
		island.global_transform = place
		island.docked = true
		next += 1
		if main.get("ruins"):
			main.ruins.make_room(null, Transform3D.IDENTITY, true)
	await wait(5)
	# The islands are going to be as large as home: there must be a berth between any two of them.
	wrecks._berth.look_around()
	for a in berths:
		wrecks._berth._drums.append([Vector2.from_angle(a) * (main.world.home_rim(a) + 167.0), 174.0, -90.0, 60.0])
	for kind: String in KINDS:
		var above := 0
		var least := 99.0
		for n in 12:
			var spot: Dictionary = wrecks._berth.find(float(wrecks.rules["kinds"][kind]["radius"]), 8.0, n * 71)
			above += int(spot["high"])
			least = minf(least, wrecks._berth.room(spot["place"].origin, float(wrecks.rules["kinds"][kind]["radius"])))
		check(above == 0 and least > 0.0, "%s fits between islands of 170 m (%d above, %.1f m free)" % [kind, above, least])
	var high := 0
	for i in 5:
		var wreck := await _lies(KINDS[i], 40 + i)
		wrecks._berth.look_around()
		var room: float = wrecks._berth.room(wreck.global_position, wreck.radius)
		check(room > 0.0, "%s finds room beside five islands (%.1f m, %s)" % [KINDS[i], room, "above" if wrecks.state["high"] else "at the shore"])
		if wrecks.state["high"]:
			high += 1
	# With no room at all it lies above, and the light carries people.
	wrecks.visitor_source = func() -> Dictionary: return {}
	wrecks._remove()
	_connect_sky()
	_comes("platform", 77)
	wrecks.state = { "id": visit["id"], "kind": "platform", "seed": 77, "picks": ["resources"], "taken": [], "solved": false, "puzzle": {}, "warned": 1 }
	wrecks._berth.look_around()
	wrecks.state.merge(wrecks._berth._find_high(9.0, 8.0, 1.0))
	check(await _until(_berthed, 12.0) and wrecks.bridge.high, "without room at the shore it waits above")
	main.player.global_position = wrecks.bridge.from + Vector3(0, 1.0, 0) - wrecks.bridge.from.normalized() * Vector3(2, 0, 2)
	await wait(30)
	check(use_text(wrecks.bridge.stones[0]) == "Ride the light up", "a light leads up")
	use(wrecks.bridge.stones[0])
	await wait(380)
	check(wrecks.wreck.holds(main.player.global_position) and main.player.is_on_floor(), "it carries the player up")
	use(wrecks.bridge.stones[1])
	await wait(380)
	check(not wrecks.wreck.holds(main.player.global_position) and main.player.is_on_floor() and _at_home(main.player.global_position), "and down again")
	# An island is pulled to where a wreck lies.
	var free: Node3D = main.world.sky_islands[0]
	free.docked = false
	free.global_position = Vector3(0, 30, 200)
	await wait(5)
	await _lies("station", 78)
	var old: Vector3 = wrecks.wreck.global_position
	if not wrecks.state["high"]:
		free.global_position = old
		free.docked = true
		check(await _until(func() -> bool: return wrecks.phase == wrecks.Phase.COMING, 3.0), "it makes room for an island")
		check(await _until(_berthed, 25.0) and wrecks.wreck.global_position.distance_to(old) > 10.0, "and lies somewhere else")
	print("INFO above: ", high, " of 5")
