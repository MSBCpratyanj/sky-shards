extends "res://tests/support/expansion_test.gd"
## The isles of the outer sky: which ones a home gets, that they stay where they are, and that one can walk on them.
## Then the adventure: gates and the journey, what one finds, the climate, building, coming to, map, journal and story.
## --only=plan, files, isle, ground (lava and ice: --isles=ember), caves (--isles=1,frost), egg, save, gates, travel, wake, base, finds, climate, story or pages

const Outer = preload("res://scripts/outer/outer.gd")
const Biomes = preload("res://scripts/biomes/biomes.gd")
const Modes = preload("res://scripts/saves/modes.gd")
const Record = preload("res://scripts/creatures/record.gd")
const PARTS := ["plan", "files", "isle", "ground", "caves", "egg", "save", "gates", "travel", "wake", "base", "finds", "climate", "story", "pages"]


func _run() -> void:
	for part: String in PARTS:
		if options.get("only", part) == part:
			await call("_" + part)


func _plan() -> void:
	var rules := Outer.read_rules()
	var pool: Array = rules["isles"]
	check(not pool.is_empty(), "there are isles in the pool (%d)" % pool.size())
	var one := Outer.plan(5)
	check(str(one) == str(Outer.plan(5)), "the same seed gives the same sky")
	check(str(one) != str(Outer.plan(6)), "another seed gives another sky")
	var worst := INF
	var least := INF
	for sky in 60:
		var list := Outer.plan(sky + 1)
		for i in list.size():
			var a: Array = list[i]["position"]
			least = minf(least, Vector2(a[0], a[2]).length())
			for j in i:
				var b: Array = list[j]["position"]
				worst = minf(worst, Vector2(a[0] - b[0], a[2] - b[2]).length())
	check(least >= 1250.0, "none is near the islands of home (%.0f m)" % least)
	check(worst >= 450.0 or pool.size() < 2, "no two of them touch in 60 skies (%.0f m)" % worst)
	var kept := { "isles": [{ "id": one[0]["id"], "at": [1500, 20, -300], "turn": 1.0, "dice": 7 }, { "id": "nonsense", "at": [1, 2, 3] }, "rubbish", { "id": one[0]["id"], "at": "x" }] }
	var again := Outer.plan(5, [], kept)
	check(again.size() == 1 and again[0]["position"] == [1500.0, 20.0, -300.0] and again[0]["dice"] == 7, "a saved sky stays as it is, and rubbish is left out")
	for isle: Dictionary in pool:
		check(isle.has_all(["id", "biome", "name", "about", "level", "wild", "lives"]), "%s has everything it needs" % isle["id"])


## What the files of all isles hold, without building them: places, slopes of the ways, and that everything on them exists.
func _files() -> void:
	var taken := {}
	for isle: Dictionary in Outer.read_rules()["isles"]:
		var id: String = isle["id"]
		var path := "res://assets/world/%s.land" % id
		var file := FileAccess.open(path, FileAccess.READ)
		if file == null:
			check(false, "%s has a landscape" % id)
			continue
		check(file.get_length() < 9 * 1024 * 1024, "%s is a small file (%.1f MB)" % [id, file.get_length() / 1048576.0])
		file.seek(4)
		var meta: Dictionary = JSON.parse_string(file.get_buffer(file.get_32()).get_string_from_utf8())
		check(meta["places"].has_all(["landing", "gate", "dungeon"]) and meta["ways"].has_all(["gate", "dungeon"]), "%s has all places and ways" % id)
		var steepest := 0.0
		for name_: String in meta["ways"]:
			var way: Array = meta["ways"][name_]
			for i in way.size() - 1:
				var long := Vector2(way[i + 1][0] - way[i][0], way[i + 1][1] - way[i][1]).length()
				if long > 1.0:
					steepest = maxf(steepest, absf(way[i + 1][2] - way[i][2]) / long)
		check(steepest < tan(deg_to_rad(25.0)), "its ways are not steep (%.0f degrees)" % rad_to_deg(atan(steepest)))
		var kinds: Dictionary = Biomes.kinds(isle["biome"], main.world)
		var plants: Dictionary = Biomes.plants(isle["biome"])
		var unknown: Array = meta["things"].keys().filter(func(kind: String) -> bool: return not kinds.has(kind) and not main.world._kinds.has(kind))
		check(unknown.is_empty(), "all things on it are known %s" % str(unknown))
		var strange := []
		for kind: String in kinds:
			if taken.has(kind) and taken[kind] != isle["biome"]:
				strange.append(kind)
			taken[kind] = isle["biome"]
			var gives: String = kinds[kind][0]
			if gives != "" and not main.building.items.has(gives):
				strange.append(gives)
		check(strange.is_empty() and not plants.is_empty(), "its names are its own, and what it gives is in items.json %s" % str(strange))


func _isle() -> void:
	check(not main.outer.isles().is_empty(), "the sky of this home has isles")
	for isle: Node3D in main.outer.isles():
		var id: String = isle.info["id"]
		check(isle.land != null and not isle.solid, "%s is there from afar" % id)
		var places: Dictionary = isle.land.meta["places"]
		check(places.has_all(["landing", "gate", "dungeon"]) and places.size() >= 5, "%s has a landing, a gate, a way down and places of its own (%d)" % [id, places.size()])
		check(isle.info.has("boss") and isle.info.has("climate"), "%s has a boss and weather of its own" % id)
		main.player.velocity = Vector3.ZERO
		main.player.global_position = isle.to_global(Vector3(0, isle.height_at(0, 0) + 60.0, 0))
		main.player.set_physics_process(false)
		for i in 900:
			await physics_frame
			if isle.solid:
				break
		check(isle.solid, "%s is completed when one comes near" % id)
		await wait(10)
		main.player.global_position = isle.to_global(Vector3(0, isle.height_at(0, 0) + 1.0, 0))
		main.player.set_physics_process(true)
		await wait(60)
		check(main.player.is_on_floor(), "one can stand on %s" % id)
		check(main.discovery.here == id and main.progress.has("visited " + id), "%s is known now" % id)
		check(main.creatures.all.any(func(c: Node3D) -> bool: return c.r.island == id), "creatures live on %s" % id)
	check(main.progress.fact("islands discovered") == 0.0, "they are not counted with the five islands of the story")


## Lava hurts, throws one out and is no water. Frozen lakes carry.
func _ground() -> void:
	for isle: Node3D in main.outer.isles():
		var lakes: Array = isle.land.meta.get("crusts", [])
		if lakes.is_empty():
			continue
		var id: String = isle.info["id"]
		var player: CharacterBody3D = main.player
		player.velocity = Vector3.ZERO
		player.set_physics_process(false)
		player.global_position = isle.to_global(isle.place("landing") + Vector3.UP * 40.0)
		for i in 1500:
			if isle.solid:
				break
			await physics_frame
		for lake: Dictionary in lakes:
			var at: Vector3 = isle.place("crater" if lake["look"] == "lava" else "lake")
			var spot: Vector3 = isle.to_global(at)
			check(main.world.water_level(spot) < -500.0, "the %s of %s is no water" % [lake["look"], id])
			player.velocity = Vector3.ZERO
			player.health = player.most_health()
			player.global_position = spot + Vector3.UP * 1.5
			player.set_physics_process(true)
			if lake["look"] == "ice":
				await wait(60)
				check(player.is_on_floor() and absf(player.global_position.y - spot.y) < 0.25, "one can walk on the ice (%.2f m)" % (player.global_position.y - spot.y))
				continue
			check(absf(main.world.lava_level(spot) - spot.y) < 0.2, "the world knows how high the lava is")
			var creature: Node3D = main.creatures.all.filter(func(c: Node3D) -> bool: return not c.info.get("flies", false))[0]
			check(creature.ground(spot + Vector3.UP * 2.0) == Vector3.INF, "creatures do not go there")
			for i in 900:
				await physics_frame
				player.health = maxf(player.health, 40.0)
				var here: Vector3 = isle.to_local(player.global_position)
				if player.is_on_floor() and isle.land.lava_at(here.x, here.z) < -900.0:
					break
			var end: Vector3 = isle.to_local(player.global_position)
			check(player.health < player.most_health(), "lava hurts")
			check(isle.land.lava_at(end.x, end.z) < -900.0 and isle.land.inside(end.x, end.z, 0.0), "it throws one back to the shore, at %s" % end)


## A cave of an isle is dark for the whole world, not only the one of the Hollow.
func _caves() -> void:
	var seen := 0
	for isle: Node3D in main.outer.isles():
		if not isle.land.meta.has("dark"):
			continue
		var most := 0.0
		var there := Vector3.ZERO
		for x in range(-70, 71, 3):
			for z in range(-140, 60, 3):
				for y in range(-16, 24, 4):
					if isle.land.dark_at(Vector3(x, y, z)) > most:
						most = isle.land.dark_at(Vector3(x, y, z))
						there = Vector3(x, y, z)
		seen += 1
		check(most > 0.3 and is_equal_approx(main.world.dark_at(isle.to_global(there)), most), "%s is dark inside (%.2f at %s)" % [isle.info["id"], most, there])
	check(seen > 0, "there is a cave")


## An egg that was left on an isle lies there after loading, also when the player is at home.
func _egg() -> void:
	var isle: Node3D = _first()
	var id: String = isle.info["id"]
	await _go_to(isle)
	var spot: Vector3 = isle.to_global(isle.land.open_spot(RandomNumberGenerator.new(), 5.0, 60.0))
	var record := Record.make("mossback", main.creatures.new_uid(), main.creatures._rng, 1)
	record.tamed = true
	main.creatures.nests.lay(record, spot, [] as Array[String])
	await wait(40)
	main.player._put_back(main.world.get_spawn_point() + Vector3.UP * 0.3)
	await wait(60)
	main.save_game.save()
	await start()
	await wait(90)
	check(main.discovery.island(id).solid, "the isle of the egg is complete")
	check(main.creatures.nests.eggs.size() == 1 and main.creatures.nests.eggs[0].global_position.distance_to(spot) < 2.0, "the egg lies where it was")


func _save() -> void:
	var before := str(main.outer.save_data())
	check(main.save_game.save(), "saved")
	await start()
	await wait(20)
	check(str(main.outer.save_data()) == before, "the same sky after loading")


# --- Helpers ----------------------------------------------------------------

func _first() -> Node3D:
	return main.outer.isles()[0]


## Puts the player on an isle that is complete.
func _go_to(isle: Node3D) -> void:
	isle.land.finish()
	main.outer.gates.raise(isle)
	main.outer.finds.fill(isle)
	main.player.velocity = Vector3.ZERO
	main.player.global_position = main.outer.landing(isle).origin
	main.player._safe = main.player.global_position
	await wait(40)


func _arrive() -> void:
	for i in 1500:
		await physics_frame
		if not main.outer.gates.travelling:
			break
	await wait(50)


func _friend(at: Vector3, task: String) -> Node3D:
	var record := Record.make("mossback", main.creatures.new_uid(), main.creatures._rng, 3)
	record.tamed = true
	record.happiness = 90.0
	record.health = record.most("health")
	record.task = task
	return main.creatures._add(record, at)


func _put(id: String, at: Transform3D) -> Node3D:
	var body: Node3D = main.building._put({ "id": id, "style": main.building.definition(id)["styles"].keys()[0], "building": null, "at": at, "on": null })
	main.building.built.emit(id, body)
	return body


# --- Gates ------------------------------------------------------------------

func _gates() -> void:
	var gates: Node3D = main.outer.gates
	for isle: Node3D in main.outer.isles():
		var id: String = isle.info["id"]
		var gate: Vector3 = main.outer.spot(isle, "gate")
		var landing: Vector3 = main.outer.spot(isle, "landing")
		check(gate.distance_to(landing) > 12.0 and isle.land.inside(gate.x, gate.z, 5.0) and isle.land.inside(landing.x, landing.z, 3.0), "%s has a gate and a place to land (%.0f m apart)" % [id, gate.distance_to(landing)])
	var isle := _first()
	var id: String = isle.info["id"]
	await _go_to(isle)
	var body: Node3D = gates.gate_of(id)
	check(use_text(body) == "Wake the gate" and not gates.is_open(id), "the gate sleeps at first")
	check(not gates.travel(id), "nobody can go to a gate that sleeps")
	var knew: int = main.progress.knowledge
	use(body)
	check(gates.is_open(id) and main.progress.fact("gates opened") == 1.0, "a hand on it wakes it")
	check(main.progress.knowledge > knew, "that gives knowledge (%d)" % (main.progress.knowledge - knew))
	knew = main.progress.knowledge
	gates.wake(id)
	check(main.progress.knowledge == knew and main.progress.fact("gates opened") == 1.0, "only once")
	check(use_text(body) == "Go through the gate", "now one can go through it")
	use(body)
	await wait(5)
	check(main.hud._open_page == "Gate", "it asks where to go")
	var page: Control = main.hud._pages["Gate"]["page"]
	check("home" in page.goals and not id in page.goals, "home is a goal, the place where one stands is not")
	main.hud.close_page()
	check(main.building.forbidden.call(body.global_position + Vector3(2, 0, 0)) != "", "nothing is built into an old gate")
	check(main.building.locked(main.building.definition("skygate")) != "", "the gate for home needs a technology")


func _travel() -> void:
	var gates: Node3D = main.outer.gates
	var isle := _first()
	var id: String = gates.unknown()
	var goal: Node3D = main.discovery.island(id)
	check(not goal.solid, "%s is not complete yet" % id)
	give({ "crystal": 0 })
	check(not gates.travel(id, true) and not gates.travelling, "without crystals the way to an unknown isle is closed")
	give({ "crystal": 100 })
	var price: int = int(gates.price()["crystal"])
	check(gates.travel(id, true), "with crystals it opens")
	await _arrive()
	check(main.building.stock("crystal") == 100 - price, "it costs %d crystals" % price)
	check(goal.solid and main.outer.isle_at(main.player.global_position) == goal, "one arrives there, and the land is complete")
	check(main.player.is_on_floor(), "on solid ground")
	check(main.progress.has("visited " + id) and not gates.is_open(id), "the isle is known, its gate still sleeps")
	gates.wake(id)
	# A friend comes along.
	var friend := _friend(main.player.global_position + Vector3(2, 1, 0), "follow")
	await wait(20)
	check(gates.travel("home"), "from there one goes home")
	await _arrive()
	check(main.outer.isle_at(main.player.global_position) == null and main.player.is_on_floor(), "home has solid ground")
	check(friend.global_position.distance_to(main.player.global_position) < 30.0, "the friend came along (%.0f m)" % friend.global_position.distance_to(main.player.global_position))
	# A gate of one's own.
	var place: Vector3 = main.world.open_spot(RandomNumberGenerator.new())
	var own := _put("skygate", Transform3D(Basis.IDENTITY, place))
	await wait(5)
	check(gates.gate_of("home") == own and use_text(own) == "Go through the gate", "a built gate is awake at once")
	check(main.progress.has("built skygate"), "the story knows of it")
	check(gates.travel(id), "it leads to every open gate")
	await _arrive()
	check(main.player.global_position.distance_to(gates.gate_of(id).global_position) < 8.0 and main.player.is_on_floor(), "one stands before that gate")
	check(gates.travel("home"), "and back")
	await _arrive()
	check(main.player.global_position.distance_to(own.global_position) < 8.0 and main.player.is_on_floor(), "to the one at home")
	main.building.remove(own)
	await wait(40)
	check(gates.gate_of("home") == null, "a gate that was taken down is no goal any more")
	check(gates.travel("home") and isle != null, "home is still one")
	await _arrive()
	check(main.player.is_on_floor(), "in the middle of the island")


func _wake() -> void:
	var isle := _first()
	var id: String = isle.info["id"]
	await _go_to(isle)
	check(main.player.is_on_floor(), "somebody stands on the isle")
	give({ "wood": 20 })
	var landing: Vector3 = main.outer.spot(isle, "landing")
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	main.player.global_position = isle.to_global(isle.land.open_spot(rng, 25.0, 45.0, Vector2(landing.x, landing.z), 0.95)) + Vector3.UP * 0.5
	await wait(40)
	main.player._safe = main.player.global_position
	main.player.global_position = isle.to_global(Vector3(isle.radius * 1.5, -20, 0))
	main.player.global_position.y = main.player.FALL_LIMIT - 5.0
	await wait(60)
	check(main.outer.isle_at(main.player.global_position) == isle, "who falls from an isle comes to on it")
	check(main.player.global_position.distance_to(main.outer.landing(isle).origin) < 12.0, "where one lands, as the gate sleeps")
	check(not main.survival.bags.bags.is_empty(), "a bag was left behind")
	for bag: Dictionary in main.survival.bags.bags:
		check(main.outer.isle_at(bag["at"]) == isle, "the bag lies on the isle too")
	main.outer.gates.wake(id)
	main.player._safe = main.player.global_position
	main.player._start_again()
	await wait(40)
	check(main.player.global_position.distance_to(main.outer.gates.gate_of(id).global_position) < 9.0 and main.player.is_on_floor(), "at the gate once it is awake")


# --- Living there -----------------------------------------------------------

func _base() -> void:
	var isle := _first()
	var id: String = isle.info["id"]
	await _go_to(isle)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	give({ "wood": 200, "stone": 200, "fiber": 100 })
	var spot := Vector3.INF
	for i in 200:
		var at: Vector3 = isle.land.open_spot(rng, 20.0, isle.radius * 0.6, Vector2.ZERO, 0.97)
		if Outer.unevenness(isle, at, 3.0) < 0.35 and main.building.forbidden.call(isle.to_global(at)) == "":
			main.player.global_position = isle.to_global(at) + Vector3(0, 1.5, 6)
			main.world.wake(isle.to_global(at), 20.0)
			await wait(4)
			if main.building._ground_problem(Transform3D(Basis.IDENTITY, isle.to_global(at) + Vector3.UP * 0.4)) == "": # no stone in the way
				spot = isle.to_global(at)
				break
	check(spot.is_finite(), "there is level ground to build on")
	main.player.global_position = spot + Vector3(0, 1.5, 6)
	await wait(30)
	var spec := { "id": "foundation", "style": "wood", "building": null, "place": Vector4i.ZERO, "turn": 0, "at": Transform3D(Basis.IDENTITY, spot + Vector3.UP * 0.4) }
	check(main.building.problem(spec) == "", "one can build there: \"%s\"" % main.building.problem(spec))
	check(main.building.place(spec), "a foundation stands on the isle")
	var crate := _put("crate", Transform3D(Basis.IDENTITY, spot + Vector3(3, 0.05, 0)))
	_friend(spot + Vector3(0, 1, -5), "stay")
	await wait(10)
	var was: Vector3 = crate.global_position
	main.player.global_position = spot + Vector3(0, 1.0, 5)
	await wait(30)
	var stood: Vector3 = main.player.global_position
	main.outer.finds._rests[id] = main.sky.day + 1.0
	main.progress.mark("chest %s 0" % id)
	check(main.save_game.save(), "saved on the isle")
	await start()
	await wait(40)
	isle = _first()
	check(isle.solid, "the isle is complete again when the game is loaded")
	check(main.player.global_position.distance_to(stood) < 1.5 and main.player.is_on_floor(), "the player stands where he stood (%.1f m)" % main.player.global_position.distance_to(stood))
	check(main.building.placed_parts().any(func(b: Node3D) -> bool: return b.get_meta("part") == "crate" and b.global_position.distance_to(was) < 0.1), "the crate is back")
	check(main.building.placed_parts().any(func(b: Node3D) -> bool: return b.get_meta("part") == "foundation"), "the foundation is back")
	var back: Array = main.creatures.friends()
	check(back.size() == 1, "the friend is back")
	if back.size() == 1:
		var foot: Vector3 = isle.to_local(back[0].global_position)
		check(absf(foot.y - isle.height_at(foot.x, foot.z)) < 1.0, "it stands on the ground")
	main.outer.finds.fill(isle)
	check(use_text(main.outer.finds.points["shrine " + id]).begins_with("!"), "the shrine still rests")
	check(use_text(main.outer.finds.chests[id][0]) == "", "the opened chest is still open")


# --- Treasure ---------------------------------------------------------------

func _finds() -> void:
	var finds: Node3D = main.outer.finds
	var rule: Dictionary = main.outer.rules["treasure"]
	for isle: Node3D in main.outer.isles():
		var id: String = isle.info["id"]
		var plan: Dictionary = finds.plan(isle)
		var chests: Array = plan["chests"]
		check(chests.size() >= int(rule["least"]) and chests.size() <= int(rule["most"]), "%s hides %d chests" % [id, chests.size()])
		var all: Array = chests + [plan["camp"], plan["shrine"], plan["lookout"]]
		var fine := true
		for at: Transform3D in all:
			fine = fine and isle.land.inside(at.origin.x, at.origin.z, 5.0) and not isle.land.is_road(at.origin.x, at.origin.z) and absf(isle.height_at(at.origin.x, at.origin.z) - at.origin.y) < 0.1 and isle.land.water_at(at.origin.x, at.origin.z) < at.origin.y and isle.land.lava_at(at.origin.x, at.origin.z) < at.origin.y
			for other: Transform3D in all:
				fine = fine and (at == other or at.origin.distance_to(other.origin) > 8.0)
		check(fine, "all on dry ground, beside the roads and apart from each other")
		finds._plans.erase(id)
		check(str(finds.plan(isle)) == str(plan), "the same places every time")
		if not isle.land._hot.is_empty(): # other homes have other places
			var dice: int = isle.info["dice"]
			var wet := 0
			for turn in 40:
				isle.info["dice"] = dice + 1 + turn
				finds._plans.erase(id)
				var other: Dictionary = finds.plan(isle)
				for at: Transform3D in other["chests"] + [other["camp"], other["shrine"], other["lookout"]]:
					wet += int(isle.land.lava_at(at.origin.x, at.origin.z) > at.origin.y)
			check(wet == 0, "in 40 homes nothing of %s stands in the lava (%d)" % [id, wet])
			isle.info["dice"] = dice
			finds._plans.erase(id)
	var isle := _first()
	var id: String = isle.info["id"]
	await _go_to(isle)
	var chest: Node3D = finds.chests[id][0]
	var inside: Dictionary = finds.loot(isle, 0)
	check(not inside.is_empty() and str(inside) == str(finds.loot(isle, 0)), "what is in it is fixed: %s" % str(inside))
	for thing: String in inside:
		check(not main.building.item(thing).is_empty(), "%s is a thing of the game" % thing)
	var before := {}
	for thing: String in inside:
		before[thing] = main.building.stock(thing)
	check(use_text(chest) == "Open the chest", "it can be opened")
	use(chest)
	await create_timer(1.0).timeout
	check(inside.keys().all(func(thing: String) -> bool: return main.building.stock(thing) == int(before[thing]) + int(inside[thing])), "everything in it is ours")
	use(chest)
	await create_timer(1.0).timeout
	check(main.progress.fact("isle treasures") == 1.0 and finds.count(id)[0] == 1, "only once")
	use(finds.points["camp " + id])
	check(main.progress.fact("camps found") == 1.0 and use_text(finds.points["camp " + id]).begins_with("!"), "the camp is found once")
	check(main.progress.has("record " + main.outer.rules["finds"]["notes"][0]), "its page is in the journal")
	use(finds.points["shrine " + id])
	check(float(main.survival.effects.get("blessing", 0.0)) > 60.0, "the shrine blesses")
	check(use_text(finds.points["shrine " + id]).begins_with("!"), "then it rests")
	if main.outer.isles().size() > 1:
		var seen: String = finds._unseen()
		use(finds.points["lookout " + id])
		check(main.progress.has("discovered " + seen), "the lookout shows another isle")


# --- Climate ----------------------------------------------------------------

func _climate() -> void:
	var climate: Node3D = main.outer.climate
	var isle := _first()
	await _go_to(isle)
	main.atmosphere.time_of_day = 13.0
	main.atmosphere.day_minutes = 0.0
	# In the open, so that shade does not help.
	var rng := RandomNumberGenerator.new()
	for i in 60:
		var at: Vector3 = isle.land.open_spot(rng, 5.0, isle.radius * 0.7, Vector2.ZERO, 0.95)
		main.player.global_position = isle.to_global(at + Vector3.UP * 0.5)
		await wait(3)
		isle.info["climate"] = "heat"
		climate._process(1.0)
		if climate.cured == "":
			break
	var keys := { "heat": "hunger", "cold": "recovery", "ash": "healing", "spores": "effort" }
	for kind: String in main.outer.rules["climates"]:
		isle.info["climate"] = kind
		climate._process(1.0)
		await wait(2)
		check(climate.here == kind and climate.share > 0.9 and main.atmosphere.air_share > 0.9, "%s is in the air" % kind)
		if keys.has(kind):
			var by: float = climate.factor(keys[kind])
			check(by != 1.0 and climate.sign_now().size() == 3 and climate.sign_now()[2], "%s does something (%s x %.2f)" % [kind, keys[kind], by])
			check(climate.factor("nothing") == 1.0, "and nothing else")
		else:
			check(climate.rule_now().is_empty(), "%s is only to be seen" % kind)
	isle.info["climate"] = "cold"
	climate._process(1.0)
	Modes.use("cozy")
	check(climate.factor("recovery") == 1.0 and climate.sign_now().is_empty(), "in Cozy it does nothing")
	Modes.use("hard")
	var hard: float = climate.factor("recovery")
	Modes.use("standard")
	check(hard < climate.factor("recovery"), "in Hard it does more")
	var fire := _put("campfire", Transform3D(Basis.IDENTITY, main.player.global_position + Vector3(2, 0, 0)))
	await wait(5)
	climate._process(1.0)
	check(climate.cured != "" and climate.factor("recovery") == 1.0, "a fire helps against the cold: %s" % climate.cured)
	main.building.remove(fire)
	main.player.global_position = main.player.spawn_point + Vector3.UP
	await wait(20)
	climate._process(1.0)
	check(climate.here == "" and main.atmosphere.air_share == 0.0, "at home the air is as before")


# --- Story, map and journal -------------------------------------------------

func _story() -> void:
	var progress: Node = main.progress
	var many: int = main.outer.isles().size()
	for quest: Dictionary in progress.quests:
		for goal: Dictionary in quest["goals"]:
			if goal["fact"] in Outer.COUNTED:
				check(int(goal["need"]) <= many, "%s asks for no more than there is" % quest["id"])
	check(not progress.done.has("far_1") and progress.quest("far_1")["needs"] == [Outer.CHAPTER], "the chapter waits for the first fragments")
	var before: Array = [Outer.CHAPTER]
	while not before.is_empty():
		var id: String = before.pop_back()
		before.append_array(progress.quest(id)["needs"])
		progress.done[id] = true
	progress.note("built skygate")
	await wait(5)
	check(progress.done.has("far_1"), "a gate at home ends the first quest")
	var isle := _first()
	var id: String = isle.info["id"]
	await _go_to(isle)
	await wait(40)
	main.outer.gates.wake(id)
	await wait(5)
	check(progress.done.has("far_2"), "the first isle and its gate end the second")
	progress.mark("dungeon " + id)
	await wait(5)
	check(progress.done.has("far_3"), "the last hall ends the third")
	progress.note("bosses beaten")
	progress.note("dungeons cleared")
	await wait(5)
	check(progress.done.has("far_4") and progress.has("cleared " + id), "the ruler ends the fourth")
	for other: Node3D in main.outer.isles():
		var name_: String = other.info["id"]
		if not progress.has("discovered " + name_):
			main.discovery._sight(name_)
		main.outer.gates.wake(name_)
	await wait(5)
	check(progress.done.has("far_5"), "all gates end the fifth")
	for i in many - 1:
		progress.note("dungeons cleared")
	await wait(5)
	check(progress.done.has("far_6"), "all dungeons end the last")


func _pages() -> void:
	var isle := _first()
	var id: String = isle.info["id"]
	check(not main.atlas.far_sky(), "the map does not tell of the outer sky at first")
	main.hud.open_page("map")
	await frames(5)
	var small: float = main.atlas.page._widest()
	main.hud.close_page()
	await _go_to(isle)
	main.progress.mark("discovered " + id)
	main.outer.gates.wake(id)
	check(main.atlas.far_sky(), "it does once one is there")
	main.hud.open_page("map")
	await frames(10)
	check(main.atlas.page._widest() > small * 1.3, "the map reaches further (%.1f to %.1f m for each point)" % [small, main.atlas.page._widest()])
	main.atlas.page.show_all()
	await frames(30)
	check(main.atlas.places().any(func(p: Dictionary) -> bool: return p["key"] == "gate " + id), "the open gate is on it")
	if main.outer.isles().size() > 1:
		var other: String = main.outer.isles()[1].info["id"]
		main.outer.gates.wake(other)
		main.atlas.page.open_card("gate " + other)
		check(main.atlas.page.find_child("Travel", true, false) == null, "from the open field one cannot go there")
		main.hud.close_page()
		stand(main.outer.gates.gate_of(id), Vector3(0, 0.8, -4))
		await wait(20)
		main.hud.open_page("map")
		await frames(5)
		main.atlas.page.open_card("gate " + other)
		var go: Button = main.atlas.page.find_child("Travel", true, false)
		check(go != null, "at a gate the map offers it")
		if go:
			go.pressed.emit()
			await _arrive()
			check(main.outer.isle_at(main.player.global_position) == main.outer.isles()[1] and main.player.is_on_floor(), "and one goes there from the map")
	main.hud.close_page()
	await wait(5)
	main.hud.open_journal("islands")
	await frames(5)
	var page: Control = main.hud._journal._pages["islands"]
	for one: String in main.discovery.places():
		page._chosen = one
		page.refresh()
		await frames(1)
	check(page._chosen == main.discovery.places().back() and page.get_child_count() > 0, "the journal shows every isle")
	main.hud._journal.show_page("story")
	main.hud._journal.show_page("records")
	main.hud.close_journal()
	for species: String in isle.info["lives"]:
		var info: Dictionary = main.creatures.Species.get_info(species)
		check(isle.title in main.hud._page._homes(info), "%s is said to live on %s" % [species, isle.title])
		break
