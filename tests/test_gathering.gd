extends "res://tests/support/expansion_test.gd"
## The harvest tool and the fruit trees: holding the button takes time, letting go starts again, better tools are faster
## and stronger, bushes and fruit are picked by hand, and all of it is kept. Headless.
## --only= tool, limits, fruit, reach, leaves or save

const Crop = preload("res://scripts/gathering/fruit_crop.gd")

var g: Node
var b: Node3D
var said: Array[String] = []


func _run() -> void:
	main.creatures.spawning = false
	g = main.gathering
	b = main.building
	b.message.connect(func(text: String) -> void: said.append(text))
	for part: String in ["tool", "limits", "fruit", "reach", "leaves", "save"]:
		if options.get("only", part) == part:
			b.select(-1)
			for i: int in [1, 2, 3]: # each part begins with the first tool
				b.inventory.erase("harvester_%d" % i)
			g.tidy()
			await call("_" + part)


## Leaves around the camera are open, also while the tree sinks into the ground after it was gathered.
func _leaves() -> void:
	var player: CharacterBody3D = main.player
	player.set_physics_process(false)
	player.set_process(false)
	var camera: Camera3D = player.get_camera()
	var trees: Array = get_nodes_in_group("harvestable").filter(func(t: Node3D) -> bool:
		return t.has_meta("made") and t.get_meta("resource") == "wood" and t.get_child(0) is MeshInstance3D and t.get_child(0).mesh.get_surface_count() == 2).slice(0, 6)
	var shut := 0
	var sunk := 0
	for tree: Node3D in trees:
		var leaves: MeshInstance3D = tree.get_child(0)
		var points: PackedVector3Array = leaves.mesh.surface_get_arrays(1)[Mesh.ARRAY_VERTEX]
		for n in 4:
			camera.global_position = leaves.global_transform * points[(n * 977 + 13) % points.size()]
			player.global_position = camera.global_position + Vector3(3, -2, 1)
			main.world._open_leaves()
			shut += int(leaves.get_surface_override_material(1) == null)
		b.harvest(tree)
		main.world._open_leaves()
		sunk += int(leaves.get_surface_override_material(1) == null)
	check(trees.size() == 6 and shut == 0, "leaves around the camera open (%d stayed shut)" % shut)
	check(sunk == 0, "and stay open while the tree sinks away (%d fell shut)" % sunk)
	player.set_physics_process(true)
	player.set_process(true)
	player.global_position = Vector3(4, main.world.ground_height(4, 6) + 0.1, 6)
	await wait(60)


# --- Helpers ----------------------------------------------------------------

func hold(on: bool) -> void:
	if on:
		Input.action_press("break_block")
	else:
		Input.action_release("break_block")


## A thing by its title that nothing hides, with the player in front of it and the crosshair on it.
func face(title: String, extra := func(_body: Node3D) -> bool: return true) -> Node3D:
	for body: Node3D in get_nodes_in_group("harvestable"):
		if body.is_queued_for_deletion() or not body.has_meta("made") or body.get_meta("made")[1] != title or not extra.call(body):
			continue
		for i in 8:
			if await look_at_from(body, TAU * i / 8.0):
				return body
	return null


func look_at_from(body: Node3D, angle: float) -> bool:
	var spot := body.global_position + Vector3(cos(angle), 0, sin(angle)) * 3.6
	spot.y = body.global_position.y + 1.2
	var player: CharacterBody3D = main.player
	player.global_position = spot
	player.velocity = Vector3.ZERO
	var goal := body.global_position + Vector3.UP * (0.9 if body.get_meta("resource") == "wood" else 0.35)
	for i in 40:
		await wait(1)
		player.velocity = Vector3(0, player.velocity.y, 0)
		var camera: Camera3D = player.get_camera()
		var way := (goal - camera.global_position).normalized()
		player._pivot.rotation = Vector3(asin(way.y), atan2(-way.x, -way.z), 0)
	return b._aim_target == body


## Holds the button until the thing is gathered; the seconds it took, or INF.
func gather(body: Node3D, most := 8.0) -> float:
	var got := [false]
	var note := func(_resource: String, _amount: int, _at: Vector3) -> void: got[0] = true
	b.harvested.connect(note)
	hold(true)
	var frames_held := 0
	while not got[0] and frames_held < most * 60.0:
		await wait(1)
		frames_held += 1
	hold(false)
	b.harvested.disconnect(note)
	await wait(3)
	return frames_held / 60.0 if got[0] else INF


func tree_with_fruit() -> Node3D:
	var body: Node3D = await face("Bloomwood Tree", func(t: Node3D) -> bool: return Crop.of(t) != null and Crop.of(t).ripe())
	return body if body else await face("Broadleaf Tree", func(t: Node3D) -> bool: return Crop.of(t) != null and Crop.of(t).ripe())


func plain(body: Node3D) -> bool:
	return Crop.of(body) == null


# --- Parts of the test ------------------------------------------------------

func _tool() -> void:
	check(b.count("harvester_1") == 1 and g.level() == 1, "a new home has the first harvester")
	var tree := await face("Bloomwood Tree", plain)
	check(tree != null and b._aim_info["verb"] == "Hold to fell", "a tree is in view: %s" % [b._aim_info])
	await wait(5)
	check(b.in_use == "harvester_1" and main.creatures._tool == "harvester_1", "the tool comes to the empty hand")
	var wood: int = b.count("wood")
	hold(true)
	await wait(2)
	hold(false)
	await wait(100)
	check(is_instance_valid(tree) and b.count("wood") == wood, "a click does not gather it")
	var shares := []
	b.taking_down.connect(func(share: float) -> void: shares.append(share))
	hold(true)
	await wait(45)
	check(shares.size() > 30 and shares[-1] > 0.5 and shares[-1] < 0.75 and g._beam.power > 0.9 and g._shaken[0].rotation != Vector3.ZERO, "the ring fills (%.2f), the beam shines, it trembles" % shares[-1])
	check(main.player._model._point > 0.9, "the tool points at it")
	hold(false)
	await wait(2)
	check(shares[-1] == 0.0 and tree.get_child(0).rotation == Vector3.ZERO, "letting go starts again")
	hold(true)
	await wait(45)
	var turned: Vector3 = main.player._pivot.rotation
	main.player._pivot.rotation.x = 1.0
	await wait(4)
	check(shares[-1] == 0.0 and g._body == null, "so does looking away")
	main.player._pivot.rotation = turned
	hold(false)
	await wait(3)
	var seconds := await gather(tree)
	check(seconds > 1.1 and seconds < 1.4 and b.count("wood") > wood, "felled after %.2f s, %d wood" % [seconds, b.count("wood") - wood])

	var stone := await face("Skystone Boulder")
	seconds = await gather(stone)
	check(seconds > 1.1 and seconds < 1.4, "a rock takes %.2f s" % seconds)
	var crystal := await face("Lumen Crystal")
	seconds = await gather(crystal)
	check(seconds > 1.2 and seconds < 1.6, "a crystal %.2f s" % seconds)
	await wait(90)
	b.select(-1)
	main.player._pivot.rotation.x = 1.0
	await wait(90)
	check(b.in_use == "" and main.creatures._tool == "", "with nothing to gather it is put away")

	var berries: int = b.count("berry")
	var bush := await face("Glowberry Bush", func(t: Node3D) -> bool: return t.ripe())
	check(bush != null and b._aim_info["verb"] == "Pick", "a bush is picked: %s" % [b._aim_info])
	hold(true)
	await wait(3)
	hold(false)
	await wait(24)
	check(b.count("berry") > berries and not bush.ripe() and b.in_use == "", "one click is enough, by hand")
	await wait(2)
	check(b._aim_info["note"].contains("growing back"), "then its berries grow back")

	# With something else in the hands.
	b.select(1)
	tree = await face("Bloomwood Tree", plain)
	await wait(30)
	check(b.in_use == "" and b._aim_info["kind"] == "harvestable", "a wall stays in the hand")
	seconds = await gather(tree)
	check(seconds < 1.4, "but one can gather with it (%.2f s)" % seconds)
	b.inventory["blade"] = 1
	b.assign(7, "blade")
	b.select(7)
	tree = await face("Skypine", plain)
	if tree == null:
		tree = await face("Bloomwood Tree", plain)
	check(b._aim_target == tree and b._aim_info["kind"] == "ground", "with a weapon in the hands the button is for the weapon")
	check(await gather(tree, 2.0) == INF, "so nothing is gathered")
	check(main.hud._more_rows.get("gathering", []).size() == 1, "and a hint says why: %s" % [main.hud._more_rows.get("gathering")])
	b.assign(7, "harvester_1")
	b.select(7)
	await wait(6)
	check(main.creatures._tool == "harvester_1" and b._aim_info["kind"] == "harvestable" and await gather(tree) < 1.5, "the harvester can also lie in the hotbar")


func _limits() -> void:
	give({ "wood": 200, "stone": 200, "crystal": 200, "fiber": 50, "hide": 20 })
	b.assign(6, "harvester_1")
	var second: Dictionary = b.recipes.filter(func(r: Dictionary) -> bool: return r["id"] == "harvester_2")[0]
	var third: Dictionary = b.recipes.filter(func(r: Dictionary) -> bool: return r["id"] == "harvester_3")[0]
	check(not b.craft(third), "the third needs the second")

	var world: Node3D = main.world
	var rng := RandomNumberGenerator.new()
	var made := {}
	for row: Array in [["big_boulder", Vector3(0, 0, 7)], ["storm_crystal", Vector3(7, 0, 3)]]:
		var kind: Array = world._kinds[row[0]]
		var prop: Node3D = world.make_prop(kind[0], kind[1], 8, kind[2][0], rng)
		prop.position = row[1] + Vector3.UP * world.ground_height(row[1].x, row[1].z)
		world.add_child(prop)
		made[row[0]] = prop
	await wait(3)
	check(await look_at_from(made["big_boulder"], 0.4), "a great stone is in view")
	check(b._aim_info["note"].begins_with("Needs a better harvester: Brass Harvester"), "it says: " + b._aim_info["note"])
	check(await gather(made["big_boulder"], 5.0) == INF and said[-1].begins_with("Needs a better"), "the first tool is too weak")
	building_harvest_is_free(made["big_boulder"])

	b.select(6)
	check(b.craft(second), "the second is made: %s" % b.craft_problem(second))
	check(b.count("harvester_1") == 0 and b.count("harvester_2") == 1 and b.hotbar[6]["id"] == "harvester_2" and b.held_item() == "harvester_2", "it takes the place of the first, in the hotbar too")
	check(b.craft_problem(second) != "", "and is not made twice")
	await wait(5)
	var kind: Array = world._kinds["big_boulder"]
	var again: Node3D = world.make_prop(kind[0], kind[1], 8, kind[2][0], rng)
	again.position = Vector3(0, world.ground_height(0, 7), 7)
	world.add_child(again)
	await wait(3)
	await look_at_from(again, 0.4)
	var stone: int = b.count("stone")
	var seconds := await gather(again)
	check(seconds > 1.8 and seconds < 2.3 and b.count("stone") - stone == 9, "it breaks a great stone in %.2f s, %d stone instead of 8" % [seconds, b.count("stone") - stone])
	var tree := await face("Bloomwood Tree", plain)
	seconds = await gather(tree)
	check(seconds < 0.85, "and is faster: %.2f s for a tree" % seconds)
	check(await look_at_from(made["storm_crystal"], 0.4) and b._aim_info["note"].contains("Prism Harvester"), "a storm crystal needs the third")
	check(b.craft(third) and g.level() == 3 and b.hotbar[6]["id"] == "harvester_3", "which is made from the second")
	await wait(3)
	seconds = await gather(made["storm_crystal"])
	check(seconds < 2.0, "and gets it in %.2f s" % seconds)


## Creatures, machines and tests are not bound to the tool.
func building_harvest_is_free(body: Node3D) -> void:
	check(b.harvest(body), "harvest() itself asks for no tool")


func _fruit() -> void:
	var count := {}
	for body: Node3D in get_nodes_in_group("harvestable"):
		if not body.has_method("ripe") and Crop.of(body):
			var id: String = Crop.of(body).fruit["id"]
			count[id] = int(count.get(id, 0)) + 1
	print("INFO  fruit trees that are real now: ", count)
	var tree := await tree_with_fruit()
	check(tree != null, "a fruit tree is in view: %s" % [b._aim_info])
	if tree == null:
		return
	var crop: Node = Crop.of(tree)
	var id: String = crop.fruit["id"]
	var wood: int = b.count("wood")
	check(b._aim_info["verb"] == "Pick" and b._aim_info["resource"] == id and int(b._aim_info["amount"]) == crop.amount, "its fruit is offered first")
	hold(true)
	await wait(120)
	check(b.count(id) == crop.amount and not crop.ripe() and b.count("wood") == wood and is_instance_valid(tree), "%d %s picked, the tree stays although the button is still held" % [crop.amount, id])
	hold(false)
	await wait(3)
	check(b._aim_info["verb"] == "Hold to fell" and not crop.visible, "now it can be felled")
	crop.left = 0.05
	await wait(10)
	check(crop.ripe() and crop.visible, "the fruit grows back")
	b.select(1)
	await wait(3)
	check(b._aim_info["verb"] == "Hold to fell", "who builds wants the place")
	await gather(tree)
	check(b.count("wood") > wood and b.count(id) == crop.amount * 2, "a felled tree gives its fruit as well")
	b.select(-1)
	for fruit: Dictionary in Crop.data()["fruits"]:
		var thing: Dictionary = b.item(fruit["id"])
		check(thing["group"] == "food" and thing["feeds"] >= 10 and b.handy(fruit["id"]) and load("res://scripts/world/world_props.gd").in_hand(fruit["id"]) != null, "%s is food with a model" % thing["name"])
	main.player.afflict("poison")
	give({ "mistpear": 1 })
	check(b.consume("mistpear") and not main.player.ailing(), "a mistpear cures")


## Everything can be reached: which things there are, that the tools know them all, and what bears fruit where.
func _reach() -> void:
	var known: Dictionary = g._data["things"]
	var titles := {}
	for kind: String in main.world._kinds:
		var row: Array = main.world._kinds[kind]
		if row[0] != "" and row[0] != "berry":
			titles[row[1]] = true
			check(known.has(row[1]), "%s is in harvesters.json" % row[1])
	for isle: Dictionary in load("res://scripts/outer/outer.gd").read_rules()["isles"]:
		var there: Dictionary = load("res://scripts/biomes/biomes.gd").kinds(isle["biome"], main.world)
		for kind: String in there:
			if there[kind][0] != "":
				titles[there[kind][1]] = true
				check(known.has(there[kind][1]), "%s is in harvesters.json" % there[kind][1])
	for title: String in known:
		check(titles.has(title), "%s exists" % title)
	var easy := {}
	var fruit := {}
	for land: Node3D in main.world.lands():
		var island: String = land.field.key_of(0).get_slice(" ", 0) if not land.field.items.is_empty() else "?"
		for i: int in land.field.items.size():
			var item: Dictionary = land.field.items[i]
			var title: String = item["kind"][1]
			if known.has(title) and int(known[title].get("tier", 1)) == 1:
				easy[item["kind"][0]] = int(easy.get(item["kind"][0], 0)) + 1
			var one := Crop.choose(title, land.field.key_of(i))
			if not one.is_empty():
				if not fruit.has(island):
					fruit[island] = {}
				fruit[island][one["id"]] = int(fruit[island].get(one["id"], 0)) + 1
	print("INFO  tier 1 is enough for ", easy)
	print("INFO  fruit trees ", fruit)
	check(easy.get("wood", 0) > 50 and easy.get("stone", 0) > 30 and easy.get("crystal", 0) > 15, "the first tool gets enough of everything")
	check(fruit.has("home") and fruit["home"].size() == 4, "all fruits grow at home")
	var price: Dictionary = b.recipes.filter(func(r: Dictionary) -> bool: return r["id"] == "harvester_2")[0]["price"]
	check(price.keys().all(func(id: String) -> bool: return id in ["harvester_1", "wood", "stone", "crystal", "fiber"]), "the second tool needs only what the first one gets")


func _save() -> void:
	var tree := await tree_with_fruit()
	var id: String = Crop.of(tree).fruit["id"]
	await gather(tree)
	var core: Node3D = null
	for body: Node in main.world.get_children():
		if body.is_in_group("harvestable") and not body.has_method("ripe") and Crop.of(body) and Crop.of(body).ripe():
			core = body
	if core:
		b.harvest(core, Vector3.INF, 1.0, true)
	give({ "wood": 99, "stone": 99, "crystal": 99, "fiber": 20 })
	b.assign(5, "harvester_1")
	b.craft(b.recipes.filter(func(r: Dictionary) -> bool: return r["id"] == "harvester_2")[0])
	var key: String = main.world.prop_key(tree)
	var core_key: String = main.world.prop_key(core) if core else ""
	var fruits: int = b.count(id)
	check(main.save_game.save(), "saved")
	await start()
	b = main.building
	g = main.gathering
	await wait(30)
	check(b.count("harvester_2") == 1 and b.count("harvester_1") == 0 and b.hotbar[5].get("id") == "harvester_2" and b.count(id) == fruits, "the better tool and the fruit are still there")
	var growing: Dictionary = main.world.save_data(main.anchor)["growing"]
	check(growing.has(key) and float(growing[key]) > 60.0, "the picked tree is still without fruit (%s)" % growing.get(key))
	check(core == null or growing.has(core_key), "also in the middle of home")

	# A home from before: no tool at all, and nonsense in the save.
	b.inventory.erase("harvester_2")
	b.hotbar[5] = { "id": "wall", "style": "wood" }
	g.load_data({ "x": 4 })
	check(b.count("harvester_1") == 1, "an old home gets the first tool")
	b.inventory["harvester_3"] = 2
	g.load_data({})
	check(b.count("harvester_1") == 0 and b.count("harvester_3") == 1, "never a weaker one beside a better one, never two")
