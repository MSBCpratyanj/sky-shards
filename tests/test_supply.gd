extends "res://tests/support/expansion_test.gd"
## Supply pods: where they fall, what is in them, the light and the mark, the guard at night, the end and the save.
## --only=falls, opens, guard, calendar or saves

const Houses = preload("res://tests/support/houses.gd")
const Species = preload("res://scripts/creatures/species.gd")
const Modes = preload("res://scripts/saves/modes.gd")

var supply: Node3D


func _run() -> void:
	for part: String in ["falls", "opens", "guard", "calendar", "saves"]:
		if options.get("only", part) != part:
			continue
		if part != options.get("only", "falls"):
			await start()
		supply = main.supply
		main.creatures.spawning = false
		main.sky.day = 3.45
		print("--- ", part)
		await call("_" + part)


## Lets one fall and be down at once.
func _drop(id: String) -> void:
	supply._clear()
	supply.drop(id)
	await wait(2)
	supply.land()
	await wait(3)


func _falls() -> void:
	check(supply.state == supply.State.NONE and not supply._beam.visible, "no pod in a new home")
	var parts: Array[Node3D] = main.building.placed_parts()
	var spots := []
	var bad := ""
	var slowest := 0
	for i in 24:
		supply._clear()
		var started := Time.get_ticks_usec()
		if not supply.drop("builder"):
			bad += " no room"
			continue
		slowest = maxi(slowest, Time.get_ticks_usec() - started)
		var at: Vector3 = supply.at()
		spots.append(at)
		if main.world.water_level(at) > at.y:
			bad += " water"
		if absf(main.world.ground_height(at.x, at.z) - at.y) > 0.3:
			bad += " not on the ground"
		if parts.any(func(part: Node3D) -> bool: return part.global_position.distance_to(at) < 20.0):
			bad += " beside a building"
		if at.distance_to(main.player.global_position) < 17.0:
			bad += " on the player"
	check(spots.size() == 24 and bad == "", "24 pods came down on open, dry ground away from buildings" + bad)
	print("INFO longest search for a place %.1f ms" % (slowest / 1000.0))
	var kinds := {}
	for i in 60:
		kinds[supply._any_kind()["id"]] = true
	check(kinds.size() == 4, "all four kinds come by chance")

	# Houses in many places: never on or beside one.
	give({ "wood": 9000, "stone": 9000 })
	var built := 0
	for i in 5:
		var spot: Vector3 = main.world.land.open_spot(supply._rng, 40.0, 110.0)
		stand(main.world, spot + Vector3(0, 1, 9))
		var plot: Transform3D = await Houses.clear_plot(main.building, spot, 4.0)
		built += (await Houses.build(main.building, plot, "stone", Houses.cottage()))["count"]
	parts = main.building.placed_parts()
	var near := INF
	var fell := 0
	for i in 20:
		supply._clear()
		fell += int(supply.drop("builder"))
		var at: Vector3 = supply.at()
		for part in parts:
			near = minf(near, Vector2(part.global_position.x - at.x, part.global_position.z - at.z).length())
	check(built > 30 and fell == 20 and near >= 24.0, "with %d house parts around, the nearest pod was %.0f m from one" % [built, near])
	await _drop("healer")
	check(supply.state == supply.State.LYING and supply._pod.collision_layer == 1 and supply._sail.visible, "it lies on the ground")
	check(main.atlas.marks.has("supply") and main.atlas.find("mark supply")["icon"] == "map_supply", "the map and the compass know it")
	check(not supply.drop("rare"), "never two at once")

	# The fall itself, from the notice to the ground.
	supply._clear()
	notices.clear()
	supply.drop("hunter")
	check(notices.any(func(text: String) -> bool: return "falls from the sky" in text), "a notice says so")
	await wait(30)
	var high: float = supply._pod.global_position.y - supply.at().y
	check(supply.state == supply.State.FALLING and high > 60.0 and supply._flare.visible, "it comes from high above: %.0f m" % high)
	supply._time = float(supply.rules["fall_seconds"]) - 0.1
	await wait(20)
	check(supply.state == supply.State.LYING and supply._pod.global_position.distance_to(supply.at()) < 0.2, "and lands where the light stands")
	check(supply._beam.visible and supply._look.get_shader_parameter("strength") == 1.0, "the light is on")


func _opens() -> void:
	give({})
	for id: String in ["builder", "healer", "hunter", "rare"]:
		await _drop(id)
		var kind: Dictionary = supply.kind
		stand(main.world, supply.at() + Vector3(0, 0.5, 2.4))
		await wait(20)
		check(kind["name"].to_lower() in use_text(supply._pod), "%s: the hint names it" % id)
		var had: Dictionary = main.building.inventory.duplicate()
		var things: Dictionary = supply.open()
		await wait(3)
		check(use_text(supply._pod) == "" and supply.open().is_empty(), "%s: it opens once" % id)
		main.creatures.loot.collect_all()
		var right := not things.is_empty()
		for thing: String in things:
			right = right and int(main.building.inventory.get(thing, 0)) - int(had.get(thing, 0)) == int(things[thing]) and not main.building.item(thing).is_empty()
			var row: Array = kind["loot"][thing]
			right = right and int(things[thing]) >= int(row[0]) and int(things[thing]) <= int(row[1])
		check(right, "%s: everything arrives: %s" % [id, things])
	check(int(main.progress.fact("supplies")) == 4, "progress counts them")
	check(not main.atlas.marks.has("supply"), "the mark is gone")
	supply._time = supply.FADE + 1.0
	await wait(40)
	check(supply.state == supply.State.NONE and not supply._pod.visible and not supply._beam.visible, "an open pod goes away")
	check(supply.next_day > main.sky.day + 0.7, "the next one takes its time")

	# With the key: only when it is held long enough.
	await _drop("builder")
	stand(main.world, supply.at() + Vector3(0, 0.5, 2.4))
	await wait(10)
	await aim_at(supply.at() + Vector3(0, 0.9, 0))
	Input.action_press("use")
	await wait(20)
	Input.action_release("use")
	await wait(5)
	check(supply.state == supply.State.LYING, "letting go too early opens nothing")
	Input.action_press("use")
	for i in 120:
		await physics_frame
		if supply.state == supply.State.OPEN:
			break
	Input.action_release("use")
	check(supply.state == supply.State.OPEN, "holding the key opens it")


func aim_at(point: Vector3) -> void:
	for i in 6: # the camera moves with it
		var way: Vector3 = (point - main.player.get_camera().global_position).normalized()
		main.player._pivot.rotation.y = atan2(-way.x, -way.z)
		main.player._pivot.rotation.x = asin(way.y)
		await wait(4)


func _guests() -> int:
	return main.creatures.all.filter(func(c: Node) -> bool: return c.night_guest).size()


func _guard() -> void:
	await _drop("rare")
	supply.guarded = true
	stand(main.world, supply.at() + Vector3(0, 1.0, 12.0))
	await wait(40)
	check(_guests() == 0 and supply.guarded, "nothing waits there by day")
	main.sky.day = 3.95
	supply.until = 4.5
	await wait(50)
	check(_guests() == 2 and not supply.guarded, "at night something does: %d" % _guests())
	check(main.creatures.all.all(func(c: Node) -> bool: return not c.night_guest or Species.hostile(c.info)), "and it is hostile")
	for guest: Node in main.creatures.all.filter(func(c: Node) -> bool: return c.night_guest):
		main.creatures.all.erase(guest)
		guest.queue_free()
	await wait(3)
	Modes.use("cozy")
	await _drop("rare")
	supply.guarded = true
	supply.until = main.sky.day + 0.8
	stand(main.world, supply.at() + Vector3(0, 1.0, 12.0))
	await wait(50)
	check(supply.state == supply.State.LYING and supply.guarded, "in Cozy pods come as well, and nothing guards them")
	Modes.use("standard")


func _calendar() -> void:
	# In the game the sky is not calm; here only this system may think so.
	main.sky.day = 1.1
	supply._choose()
	check(supply.next_day == -1.0, "a calm sky sends nothing")
	main.progress.mark("journal")
	main.sky.calm = false
	supply._choose()
	check(supply.next_day >= 1.3 and supply.next_day < 3.0, "the first one is planned for day %.2f" % supply.next_day)
	main.sky.day = supply.next_day + 0.01
	for i in 30: # each time it only looks at a few places
		if supply.state == supply.State.NONE:
			supply._choose()
	main.sky.calm = true
	check(supply.state == supply.State.FALLING, "and comes")
	supply.land()
	main.sky.day = supply.until + 0.01
	await wait(40)
	check(supply.state == supply.State.NONE and not main.atlas.marks.has("supply"), "nobody came: it is gone")
	check(supply.next_day > main.sky.day, "another one will come")


func _saves() -> void:
	await _drop("rare")
	var at: Vector3 = supply.at()
	var data: Dictionary = JSON.parse_string(JSON.stringify(supply.save_data()))
	supply.load_data({})
	check(supply.state == supply.State.NONE, "an old save has no pod")
	supply.load_data(data)
	check(supply.state == supply.State.LYING and supply.at().distance_to(at) < 0.05 and supply.kind["id"] == "rare", "a pod is there again after loading")
	check(main.atlas.marks.has("supply"), "with its mark")
	for wrong: Variant in [{ "pod": 5 }, { "pod": { "kind": "gold", "place": "home", "at": [0, 0, 0], "until": 4 } }, { "pod": { "kind": "rare", "place": "nowhere", "at": [0, 0, 0], "until": 4 } },
			{ "pod": { "kind": "rare", "place": "home", "at": ["a", null, 0], "until": 4 } }, { "pod": { "kind": "rare", "place": "home", "at": [0, 0, 0], "until": 4000 } }, { "next": "soon", "last": 7 }]:
		supply.load_data(wrong)
		check(supply.state == supply.State.NONE, "broken data is left out: " + str(wrong).left(60))
	supply.load_data(data)
	check(main.save_game.save(), "the home is saved")
	await start()
	check(main.supply.state == main.supply.State.LYING and main.supply.at().distance_to(at) < 0.1 and main.atlas.marks.has("supply"), "the pod lies there after starting the game again")
