extends "res://tests/support/expansion_test.gd"
## Crates, paying from them, rebuilding in stone, and the view from above. Headless.
## --only=crates,paying,upgrade,above,saving

const Grid = preload("res://scripts/building/building_grid.gd")
const Houses = preload("res://tests/support/houses.gd")

var said: Array[String] = []
var b: Node3D
var s: Node3D
var player: CharacterBody3D


func _run() -> void:
	main.creatures.spawning = false
	main.atmosphere.day_minutes = 0.0
	main.atmosphere.time_of_day = 12.0
	for part in String(options.get("only", "crates,paying,upgrade,above,saving")).split(","):
		listen()
		await call(part)


func listen() -> void:
	b = main.building
	s = main.storage
	player = main.player
	said.clear()
	if not b.message.is_connected(hear):
		b.message.connect(hear)


func hear(text: String) -> void:
	said.append(text)


func put(id: String, at: Vector3, style := "", on: Node3D = null) -> Node3D:
	var def: Dictionary = b.definition(id)
	if on == null:
		at.y = main.world.ground_height(at.x, at.z)
	var body: Node3D = b._put({ "id": id, "style": style if style != "" else def["styles"].keys()[0], "building": null, "at": Transform3D(Basis.IDENTITY, at), "on": on })
	b.built.emit(id, body)
	return body


func own(things: Dictionary) -> void:
	for id: String in b.inventory.keys():
		b.inventory[id] = 0
	give(things)


func tap(action: String, frames := 2) -> void:
	Input.action_press(action)
	await wait(frames)
	Input.action_release(action)
	await wait(4)


func press(code: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = down
		Input.parse_input_event(event)
		await wait(2)


func aim_at(point: Vector3) -> void:
	for i in 6:
		var way: Vector3 = (point - player.get_camera().global_position).normalized()
		player._pivot.rotation.y = atan2(-way.x, -way.z)
		player._pivot.rotation.x = asin(way.y)
		await wait(4)


func stand_at(at: Vector3) -> void:
	player.global_position = at
	player.velocity = Vector3.ZERO
	await wait(12)


# --- Crates -----------------------------------------------------------------

func crates() -> void:
	await stand_at(Vector3(4, main.world.ground_height(4, 6) + 0.1, 6))
	own({ "wood": 700, "stone": 45, "berry": 7, "blade": 1 })
	var crate := put("crate", Vector3(6, 0, 8))
	var hud: Node = main.hud
	check(s.crates.has(crate) and use_text(crate) == "Open the empty crate", "a new crate is an empty store: %s" % use_text(crate))
	use(crate)
	await wait(20)
	check(hud._open_page == "Crate" and b.busy, "E opens its page")
	var page: Control = hud._pages["Crate"]["page"]
	check(page._things(false).size() == 4 and page._things(true).is_empty(), "with what the player carries, without the harvester")
	page.move("stone", false, 1)
	page.move("stone", false, 10)
	check(s.count(crate, "stone") == 11 and b.count("stone") == 34, "one and ten can be moved")
	page.move("stone", true, 1)
	check(s.count(crate, "stone") == 10 and b.count("stone") == 35, "and back")
	check(s.put_alike(crate) == 35 and b.count("stone") == 0 and b.count("wood") == 700, "what is in there already is put away with one button")
	page.move("wood", false, s.MOST)
	check(s.filled(crate) == 500 and b.count("wood") == 245, "more than 500 things do not fit (%d)" % s.filled(crate))
	said.clear()
	page.move("berry", false, 1)
	check(s.count(crate, "berry") == 0 and b.count("berry") == 7 and "The crate is full" in said, "which is said")
	check(not s.may_store("harvester_1") and s.put(crate, main.gathering.tool()["id"], 1) == 0, "the harvester stays with the player")
	check(crate.get_node("Rope").visible, "a full crate is tied up")
	page.move("wood", true, 100)
	page.move("blade", false, 1)
	check(b.count("blade") == 0 and s.count(crate, "blade") == 1, "weapons can be kept")
	await press(KEY_E)
	await wait(20)
	check(hud._open_page == "" and not b.busy, "E closes it")
	# A knock-out.
	var before: Dictionary = s.crates[crate].duplicate()
	own({ "wood": 100 })
	b._lose_some(false)
	check(b.count("wood") == 80 and s.crates[crate] == before, "a knock-out takes nothing out of a crate")
	# Taking down.
	said.clear()
	await wait(20) # until the bag is picked up
	var mine: int = b.count("wood")
	b.remove(crate)
	await wait(4)
	check(b.count("wood") == mine + before["wood"] + 1 and b.count("stone") == 45 and b.count("blade") == 1 and s.crates.is_empty(), "taking it down gives back what was in it (%d wood)" % b.count("wood"))
	check(said.any(func(text: String) -> bool: return text.begins_with("The crate held")), "and says so: %s" % [said])
	# With the floor under it.
	own({ "wood": 200, "stone": 200, "crystal": 9 })
	var plot: Transform3D = await Houses.clear_plot(b, Vector3(0, 0, 2.1), 3.0)
	var house: Dictionary = await Houses.build(b, plot, "wood", [["foundation", 0, 0, 0, Grid.FLOOR, 0]])
	var base: Node3D = house["building"].bodies.values()[0]
	var lower := put("crate", base.global_position + Vector3(0, 0, 0), "", base)
	var upper := put("crate", base.global_position + Vector3(0, 0.86, 0), "", lower)
	own({ "honey": 20, "meat": 20 })
	s.put(lower, "honey", 20)
	s.put(upper, "meat", 20)
	check(b.count("honey") == 0 and b.count("meat") == 0, "two crates on a floor, one on the other")
	b.remove(base)
	await wait(4)
	check(b.count("honey") == 20 and b.count("meat") == 20 and s.crates.is_empty() and b.stock("honey") == 20, "come down with the floor, and nothing is lost")


# --- Paying -----------------------------------------------------------------

func paying() -> void:
	var at := Vector3(4, main.world.ground_height(4, 6) + 0.1, 6)
	await stand_at(at)
	own({ "wood": 700, "stone": 5 })
	var near := put("crate", Vector3(6, 0, 8))
	var second := put("crate", Vector3(4, 0, 14))
	var far := put("crate", Vector3(4, 0, 30))
	s.put(near, "wood", 10)
	s.put(second, "wood", 20)
	s.put(far, "wood", 300)
	own({ "wood": 4, "stone": 5 })
	s.look()
	check(b.stock("wood") == 34 and b.count("wood") == 4, "those within 20 m count, others do not (%d)" % b.stock("wood"))
	check(b.affordable("wall", "wood") == 17 and main.hud._stock(1) == 17 and main.hud._slots[1].count == 17, "the hotbar shows how many walls that makes (%d)" % main.hud._slots[1].count)
	check(b.pay({ "wood": 9, "stone": 2 }), "a price is paid")
	check(b.count("wood") == 0 and s.count(near, "wood") == 5 and s.count(second, "wood") == 20 and b.count("stone") == 3, "from the inventory first, then from the nearest crate")
	check(b.pay({ "wood": 8 }) and s.count(near, "wood") == 0 and s.count(second, "wood") == 17 and not near.get_node("Rope").visible, "then from the next one")
	check(not b.pay({ "wood": 18, "stone": 1 }) and b.count("stone") == 3 and s.count(second, "wood") == 17, "what is not all there takes nothing")
	check(b.missing({ "wood": 18 }) == "wood" and b.missing({ "wood": 17, "stone": 3 }) == "", "and is named")
	# A bench far from the player.
	var bench := put("workbench", Vector3(4, 0, 34))
	b.bench = bench
	b.bench_used.emit()
	await wait(10)
	check(b.workplace == bench and b.stock("wood") == 300, "at a bench the crates around the bench count (%d)" % b.stock("wood"))
	var bolt: Dictionary = b.recipes.filter(func(r: Dictionary) -> bool: return r["id"] == "bolt")[0]
	b.inventory["crystal"] = 1
	b.inventory["wood"] = 1
	main.hud._craft.choose("bolt")
	var row := { "amounts": main.hud._craft._amounts, "button": main.hud._craft._make }
	check(row["amounts"]["wood"]._amount.text == "301 / 2 wood" and row["amounts"]["wood"]._stored.text == "300" and not row["amounts"]["crystal"]._stored.visible and not row["button"].disabled, "its page shows how much of it lies in crates: %s, %s" % [row["amounts"]["wood"]._amount.text, row["amounts"]["wood"]._stored.text])
	check(b.craft(bolt) and b.count("bolt") == 10 and b.count("wood") == 0 and s.count(far, "wood") == 299, "and makes things with it")
	var blade: Dictionary = b.recipes.filter(func(r: Dictionary) -> bool: return r["id"] == "blade")[0]
	b.inventory["blade"] = 1
	s.put(far, "blade", 1)
	give({ "wood": 9, "stone": 9, "crystal": 9 })
	check(b.craft_problem(blade) == "You have one", "a tool in a crate counts as one's own")
	main.hud.close_craft_menu()
	await wait(4)
	check(b.workplace == null and b.stock("bolt") == 10 and b.stock("wood") == 26, "afterwards those around the player count again")
	# Cooking.
	own({ "meat": 1, "berry": 2, "sunplum": 3 })
	var fire := put("campfire", Vector3(7, 0, 5))
	s.put(near, "berry", 2)
	s.put(near, "sunplum", 3)
	var c: Node3D = main.survival.cooking
	check(c.has("any fruit") == 5 and c.carried("any fruit") == 0, "a fire counts the fruit in crates")
	check(c.start(c.definition("fruit_skewer"), fire) and s.filled(near) == 2, "and cooks with it (%s left)" % [s.crates[near]])
	b.remove(fire)
	await wait(20)
	check(b.count("sunplum") + b.count("berry") == 3, "what comes back from a fire goes into the inventory")
	# Saddles.
	var price: Dictionary = load("res://scripts/creatures/species.gd").saddle_price("mossback", 0)
	own(price)
	for id: String in price:
		s.put(near, id, 999)
	main.creatures.rider["level"] = 30
	check(main.creatures.saddle_problem("mossback") == "" and main.creatures.craft_saddle("mossback") == null or main.creatures.gear.size() > 0, "saddles are made from crates too")
	check(price.keys().all(func(id: String) -> bool: return s.count(near, id) == 0 or id in ["berry", "sunplum"]), "and take their price from there")
	# Machines go on using the inventory alone.
	own({ "stone": 60 })
	s.put(near, "stone", 60)
	check(b.stock("stone") == 60 and int(b.inventory["stone"]) == 0, "machines and quests look at the inventory, which has none of it")
	for crate: Node3D in [near, second, far, bench]:
		b.remove(crate)
	var time := Time.get_ticks_usec()
	for i in 1000:
		b.affordable("window", "stone")
	print("INFO affordable() takes %.2f us" % ((Time.get_ticks_usec() - time) / 1000.0))
	await wait(30)


## The house of stone becomes one of crystal.
func crystal(home: Object, bodies: Array, door: Node3D, garden: Node3D) -> void:
	var up: Node = b.upgrade
	var shapes: Script = load("res://scripts/building/part_shapes.gd")
	var three: Array = b.parts.filter(func(def: Dictionary) -> bool: return def["styles"].has("crystal")).map(func(def: Dictionary) -> String: return def["id"])
	check(three.size() == 13, "13 parts can be of crystal: %s" % ", ".join(three))
	for id: String in three:
		var shape: String = b.definition(id)["shape"]
		var stone: Array = shapes.get_shape(shape, "stone")["solids"]
		var clear: Array = shapes.get_shape(shape, "crystal")["solids"]
		check(stone == clear, "%s has the same solids in crystal" % id)
		check(shapes.get_shape(shape, "crystal")["mesh"].get_surface_count() <= 2, "and is one or two draw calls")
	check(not up.possible(garden), "a garden stays of stone")
	own({ "wood": 0, "stone": 0, "crystal": 60, "fiber": 0 })
	check(up.price(door) == { "pays": { "crystal": 3 }, "back": { "stone": 1, "wood": 1 } }, "a doorway of crystal: %s" % up.price(door))
	var pays := 0
	for body: Node3D in bodies:
		pays += int(up.price(body)["pays"].get("crystal", 0))
	check(player.comfort == 1.0 and not up.glows(door.global_position), "stone does nothing for the player")
	for body: Node3D in bodies:
		up.improve(body)
	await wait(70)
	check(bodies.all(func(body: Node3D) -> bool: return body.get_meta("style") == "crystal") and b.count("crystal") == 60 - pays, "the whole house is of crystal for %d crystals" % pays)
	check(home.dressing.values().all(func(entry: Dictionary) -> bool: return entry["look"][1] == "crystal"), "with posts and gables")
	var leaf: MeshInstance3D = door.get_node("Door").get_children().filter(func(n: Node) -> bool: return n is MeshInstance3D)[0]
	check(leaf.mesh == shapes.get_shape("door", "crystal")["mesh"] and door.get_meta("open"), "and a door of crystal, still open")
	check(not up.possible(door), "there is nothing better")
	check(up.glows(door.global_position), "night creatures keep away from it")
	await stand_at(door.global_position + Vector3(0, 0.2, -1.5))
	await wait(70)
	check(is_equal_approx(player.comfort, 2.0), "one recovers twice as fast in it (%.2f)" % player.comfort)
	check(b.save_data()["buildings"][0]["parts"].all(func(row: Array) -> bool: return row[1] == "crystal"), "it is saved as crystal")


# --- Rebuilding in stone ----------------------------------------------------

func upgrade() -> void:
	own({ "wood": 400, "stone": 400, "crystal": 40, "fiber": 40 })
	var plot: Transform3D = await Houses.clear_plot(b, Vector3(0, 0, 2.1), 4.0)
	var plan := Houses.cottage()
	var built: Dictionary = await Houses.build(b, plot, "wood", plan)
	check(built["refused"].is_empty(), "a cottage of wood %s" % str(built["refused"]))
	var home: Object = built["building"]
	var two: Array = b.parts.filter(func(def: Dictionary) -> bool: return def["styles"].has("wood") and def["styles"].has("stone")).map(func(def: Dictionary) -> String: return def["id"])
	print("INFO in both materials: %s" % ", ".join(two))
	var shapes: Script = load("res://scripts/building/part_shapes.gd")
	for id: String in two:
		var shape: String = b.definition(id)["shape"]
		var wood: Array = shapes.get_shape(shape, "wood")["solids"]
		var stone: Array = shapes.get_shape(shape, "stone")["solids"]
		var most := 0.0
		for i in mini(wood.size(), stone.size()):
			if wood[i].has("size"):
				most = maxf(most, (wood[i]["size"] - stone[i]["size"]).length() + (wood[i]["centre"] - stone[i]["centre"]).length())
		check(wood.size() == stone.size() and most < 0.12, "%s is as large in stone (%.2f m)" % [id, most])
	# What stands in it, an open door, a garden and a bed.
	var floor_part: Node3D = home.bodies[Vector4i(0, 0, 0, Grid.FLOOR)]
	var top := floor_part.global_position
	var crate := put("crate", top + Vector3(0.9, 0, 0.9), "", floor_part)
	give({ "honey": 9 })
	s.put(crate, "honey", 9)
	main.progress.unlock("greenhouse", true)
	var garden := put("garden_bed", Vector3(9, 0, 9), "wood")
	await wait(80)
	main.energy._state[garden]["store"] = { "berry": 5 }
	var bed := put("bed", Vector3(12, 0, 5), "wood")
	main.survival.bed.choose(bed)
	var door: Node3D = home.bodies[Vector4i(0, 0, 0, Grid.EDGE_Z)]
	b.use_door(door)
	await wait(40)
	var angle: float = door.get_node("Door").rotation.y
	var grid: Dictionary = home.grid.parts.duplicate(true)
	var dressing: int = home.dressing.size()
	var before: Dictionary = b.inventory.duplicate()
	var facts: Dictionary = main.progress.facts.duplicate()
	var up: Node = b.upgrade
	check(up.price(door) == { "pays": { "stone": 2 }, "back": { "wood": 2 } }, "a doorway: 2 stone, and 2 of the 3 wood come back: %s" % up.price(door))
	var bodies: Array = home.bodies.values()
	for body: Node3D in bodies + [garden, bed]:
		check(up.improve(body), "%s is of stone now" % body.get_meta("part")) if not body.get_meta("part") in ["window", "wall", "roof", "foundation"] else up.improve(body)
	await wait(30)
	check(home.bodies.values() == bodies and home.grid.parts == grid and home.dressing.size() == dressing, "every part stays the same body in its place")
	check(bodies.all(func(body: Node3D) -> bool: return body.get_meta("style") == "stone" and body.get_children().filter(func(n: Node) -> bool: return n is CollisionShape3D).size() > 0), "all of them are of stone")
	check(home.dressing.values().all(func(entry: Dictionary) -> bool: return entry["look"][1] == "stone"), "posts and gables too")
	check(door.get_meta("open") and is_equal_approx(door.get_node("Door").rotation.y, angle), "the door is still open")
	check(crate.get_meta("on") == floor_part and s.count(crate, "honey") == 9, "the crate still stands on its floor, with what is in it")
	check(main.energy._state.has(garden) and main.energy._state[garden]["store"] == { "berry": 5 }, "the garden keeps its berries")
	check(main.survival.bed.chosen == bed and bed.has_meta("use"), "and the bed is still the place to wake up")
	check(main.progress.fact("built any") == facts.get("built any", 0) and main.progress.fact("built wall") == facts.get("built wall", 0), "nothing counts as built twice")
	check(not up.possible(door, "wood") and not up.improve(door, "wood"), "stone does not become wood again")
	var wood := 0
	var stone := 0
	for body: Node3D in bodies + [garden, bed]:
		var id: String = body.get_meta("part")
		wood += int(b.cost(id, "wood").get("wood", 0)) - int(b.cost(id, "stone").get("wood", 0))
		stone += int(b.cost(id, "stone").get("stone", 0)) - int(b.cost(id, "wood").get("stone", 0))
	check(b.count("wood") == before["wood"] + wood and b.count("stone") == before["stone"] - stone, "it cost %d stone and gave back %d wood, as taking down and building again would" % [stone, wood])
	var saved: Dictionary = b.save_data()
	check(saved["buildings"][0]["parts"].all(func(row: Array) -> bool: return row[1] == "stone" and row.size() == 8), "it is saved as stone")
	await crystal(home, bodies, door, garden)
	for body: Node3D in bodies.duplicate():
		if is_instance_valid(body):
			b.remove(body)
	await wait(80)

	# With the key: a row of half walls.
	own({ "wood": 60, "stone": 5 })
	plan = [["foundation", 0, 0, 0, Grid.FLOOR, 0], ["foundation", 1, 0, 0, Grid.FLOOR, 0], ["wall", 0, 0, -1, Grid.EDGE_Z, 0], ["wall", 1, 0, -1, Grid.EDGE_Z, 0]]
	home = (await Houses.build(b, plot, "wood", plan))["building"]
	var node: Node3D = home.node
	await stand_at(node.global_transform * Vector3(1.5, 0.1, 0.9))
	var left: Node3D = home.bodies[Vector4i(0, 0, -1, Grid.EDGE_Z)]
	var right: Node3D = home.bodies[Vector4i(1, 0, -1, Grid.EDGE_Z)]
	b.select(-1)
	await aim_at(left.global_transform * Vector3(0, 1.2, 0))
	await tap("switch_material", 60)
	check(left.get_meta("style") == "wood", "with empty hands nothing is rebuilt")
	b.choose("wall", "wood")
	await wait(4)
	check(main.hud._more_rows.get("upgrade", []).size() == 1 and "2 stone" in main.hud._more_rows["upgrade"][0][1], "the hint: %s" % [main.hud._more_rows.get("upgrade")])
	await tap("switch_material")
	check(b.held()["style"] == "stone" and left.get_meta("style") == "wood", "a short press still changes what is in the hands")
	await tap("switch_material")
	check(b.held()["style"] == "crystal", "crystal comes after stone")
	give({ "crystal": 9 })
	await wait(4)
	check(b.upgrade.price(left, "crystal") == { "pays": { "crystal": 2, "stone": 1 }, "back": { "wood": 2 } }, "from wood to crystal at once: %s" % b.upgrade.price(left, "crystal"))
	check("in crystal (2 crystal" in main.hud._more_rows["upgrade"][0][1], "with crystal in the hands the hint says so: %s" % [main.hud._more_rows["upgrade"]])
	await tap("switch_material")
	Input.action_press("switch_material")
	await wait(45)
	check(left.get_meta("style") == "stone" and right.get_meta("style") == "wood", "holding it rebuilds the wall in view")
	await aim_at(right.global_transform * Vector3(0, 1.2, 0))
	check(right.get_meta("style") == "stone", "and the next one that comes into view")
	said.clear()
	await aim_at(node.global_transform * Vector3(0, 0, -0.2))
	check(home.bodies[Vector4i(0, 0, 0, Grid.FLOOR)].get_meta("style") == "wood" and "Not enough stone" in said, "until the stone is used up: %s" % [said])
	Input.action_release("switch_material")
	await wait(6)
	check(b.held()["style"] == "wood" and b.count("stone") == 1, "the part in the hands is as before")
	b.select(-1)
	for body: Node3D in home.bodies.values().duplicate():
		if is_instance_valid(body):
			b.remove(body)
	await wait(80)


# --- From above -------------------------------------------------------------

## Moves the view until the crosshair is on a place.
func over(point: Vector3) -> void:
	await wait(25) # until it hangs still
	for i in 40:
		var ray: Dictionary = b.overview.cast_ray()
		var way: Vector3 = ray["way"]
		var at: Vector3 = ray["from"] + way * ((point.y - ray["from"].y) / way.y)
		var off := (point - at) * Vector3(1, 0, 1)
		if off.length() < 0.05:
			break
		b.overview._goal += off
		await wait(4)


func above() -> void:
	own({ "wood": 500, "stone": 500, "crystal": 60 })
	var o: Node3D = b.overview
	var plot: Transform3D = await Houses.clear_plot(b, Vector3(0, 0, 2.1), 4.0)
	await stand_at(plot.origin + Vector3(1.5, 0.1, 7.0))
	player._pivot.rotation = Vector3(-0.25, 0, 0)
	b.select(-1)
	await tap("build_view")
	check(not o.on and said.size() == 1, "with empty hands: %s" % [said])
	b.choose("foundation", "wood")
	await tap("build_view")
	await wait(40)
	var camera: Camera3D = player.get_camera()
	check(o.on and camera.global_position.y > player.global_position.y + 9.0 and camera.global_basis.z.y > 0.8, "N looks from above (%.1f m up)" % (camera.global_position.y - player.global_position.y))
	check(main.hud._root.get_children().any(func(n: Node) -> bool: return n is Control and n.has_method("refresh") and n.get("_overview") == o and n.visible), "the keys are shown")
	# The hook and the second jump of a charm do nothing there: Space means a floor up.
	own({ "wood": 500, "stone": 500, "crystal": 60, "hook_1": 1, "charm_ring": 1 })
	main.hook.charms.wear("charm_ring")
	var height := player.global_position.y
	var floor_before: int = o.level
	await tap("hook")
	await tap("jump")
	await tap("jump")
	await wait(20)
	check(main.hook.problem() == "-" and main.hook.state == main.hook.State.IDLE and absf(player.global_position.y - height) < 0.05, "no hook and no jump from above")
	while o.level > floor_before:
		await tap("sprint")
	check(o.level == floor_before, "Space went up instead, Shift goes down again")
	own({ "wood": 500, "stone": 500, "crystal": 60 })
	await wait(20)
	# Placing, raising, rotating.
	await over(plot.origin)
	var level: float = b._view._ghost_goal.origin.y
	await tap("raise_part")
	check(absf(b._view._ghost_goal.origin.y - level - 0.5) < 0.02, "F raises a foundation there too")
	var yaw: float = b._view._ghost_goal.basis.get_euler().y
	await tap("rotate_part")
	check(absf(angle_difference(yaw, b._view._ghost_goal.basis.get_euler().y)) > 0.2, "R turns it")
	for i in 23:
		await tap("rotate_part")
	var place_before := player.global_position
	await tap("place_block")
	check(b.buildings.size() == 1, "the right button places it: %s" % [said])
	if b.buildings.is_empty():
		return
	var home: Object = b.buildings[0]
	var node: Node3D = home.node
	await over(node.global_transform * Vector3(3, 0, 0))
	await tap("place_block")
	check(home.bodies.has(Vector4i(1, 0, 0, Grid.FLOOR)), "the next one snaps to it")
	b.choose("wall", "wood")
	for edge: Array in [[0, -1, Grid.EDGE_Z], [1, -1, Grid.EDGE_Z], [-1, 0, Grid.EDGE_X], [0, 0, Grid.EDGE_Z]]:
		var place := Vector4i(edge[0], 0, edge[1], edge[2])
		await over(node.global_transform * Grid.transform_of(place, 0).origin)
		await tap("place_block")
		check(home.bodies.has(place), "a wall at the edge under the crosshair")
	# One floor up.
	check(o.level == 0 and o.top() == 1, "one looks at the ground floor")
	b.choose("floor", "wood")
	await tap("jump")
	check(o.level == 1 and player.global_position.distance_to(place_before) < 0.05, "Space goes a floor up, and nobody jumps")
	await over(node.global_transform * Vector3(0, 2.5, 0))
	await tap("place_block")
	var upper := Vector4i(0, 1, 0, Grid.FLOOR)
	check(home.bodies.has(upper), "a floor lies on the walls")
	b.choose("lamp", "wood")
	await wait(6)
	await over(node.global_transform * Vector3(0.4, 2.5, 0.2))
	await tap("place_block")
	var lamps: Array = b.get_children().filter(func(n: Node) -> bool: return n.has_meta("part") and n.get_meta("part") == "lamp")
	check(lamps.size() == 1 and lamps[0].get_meta("on") == home.bodies.get(upper), "a lamp stands on it")
	await tap("sprint")
	await wait(4)
	check(o.level == 0 and not home.bodies[upper].visible and not lamps[0].visible and home.bodies[Vector4i(0, 0, -1, Grid.EDGE_Z)].visible, "a floor down, it and the lamp are not in the way")
	await over(node.global_transform * Vector3(-0.3, 0, -0.7))
	var hit: Dictionary = o.cast_ray()["hit"]
	check(not hit.is_empty() and b._part_of(hit["collider"]) == home.bodies[Vector4i(0, 0, 0, Grid.FLOOR)], "the crosshair reaches the ground floor through it")
	# A place that a hidden part needs stays taken.
	b.choose("stairs", "wood")
	await wait(6)
	await over(node.global_transform * Vector3(0, 0, 0.1))
	said.clear()
	await tap("place_block")
	check(not home.bodies.has(Vector4i(0, 0, 0, Grid.SPACE)), "stairs need the space above, seen or not: %s" % [said])
	# Taking down and rebuilding.
	b.choose("wall", "wood")
	await over(node.global_transform * (Grid.transform_of(Vector4i(1, 0, -1, Grid.EDGE_Z), 0).origin + Vector3(0, 2.5, 0)))
	Input.action_press("switch_material")
	await wait(45)
	Input.action_release("switch_material")
	await wait(4)
	check(home.bodies[Vector4i(1, 0, -1, Grid.EDGE_Z)].get_meta("style") == "stone", "holding T rebuilds from above")
	Input.action_press("break_block")
	await wait(190)
	Input.action_release("break_block")
	await wait(4)
	check(not home.bodies.has(Vector4i(1, 0, -1, Grid.EDGE_Z)), "three seconds take a wall down")
	# Moving about.
	for action: String in ["move_forward", "move_right"]:
		Input.action_press(action)
	await wait(240)
	for action: String in ["move_forward", "move_right"]:
		Input.action_release(action)
	var away: Vector3 = (o._goal - player.global_position) * Vector3(1, 0, 1)
	check(away.length() < o.REACH and away.length() > o.REACH - 3.0 and player.global_position.distance_to(place_before) < 0.05, "the view goes %.0f m far, the player stays" % away.length())
	var turn: float = o._turn
	var tilt: float = o._tilt
	var motion := InputEventMouseMotion.new()
	motion.screen_relative = Vector2(80, -60)
	motion.ctrl_pressed = true
	o._input(motion)
	check(o._turn != turn and o._tilt < tilt, "Ctrl and the mouse turn it")
	motion.ctrl_pressed = false
	var goal: Vector3 = o._goal
	motion.screen_relative = Vector2(-200, 100)
	o._input(motion)
	check(o._goal.distance_to(goal) > 1.0 and o._turn != turn, "the mouse alone moves it")
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.ctrl_pressed = true
	wheel.pressed = true
	for i in 20:
		o._input(wheel)
	check(o._far_goal == o.FAR.x, "Ctrl and the wheel zoom")
	o._far_goal = 15.0
	# The hotbar without food and tools.
	b.assign(3, "berry")
	b.select(2)
	wheel.ctrl_pressed = false
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	b._unhandled_input(wheel)
	check(b.selected == 4, "the wheel goes past food")
	# The ways back.
	await tap("build_view")
	await wait(40)
	check(not o.on and not b.held().is_empty() and not player.asleep and not b.busy, "N comes back, with the part still in the hands")
	check(home.bodies[upper].visible and lamps[0].visible, "and everything is seen again")
	check(player.get_camera().global_position.distance_to(player.global_position) < 6.0, "the camera is behind the player")
	await tap("build_view")
	await wait(10)
	await tap("descend")
	check(not o.on and b.held().is_empty(), "C stops building and comes back")
	b.choose("wall", "wood")
	await tap("build_view")
	await wait(10)
	player._shield = 0.0
	player.take_damage(5.0, player.global_position + Vector3.RIGHT)
	await wait(4)
	check(not o.on and not player.asleep, "a blow comes back at once")
	player.health = 100.0
	await wait(60)
	b.choose("wall", "wood")
	await tap("build_view")
	await wait(4)
	await press(KEY_I)
	check(o.on and main.hud._bag_open, "the inventory can be opened from there")
	await press(KEY_I)
	await wait(4)
	check(o.on and b.busy, "and one is still above afterwards")
	b.assign(0, "berry")
	b.select(0)
	await wait(4)
	check(not o.on, "food in the hands comes back too")
	for body: Node3D in home.bodies.values().duplicate():
		if is_instance_valid(body):
			b.remove(body)
	await wait(30)


# --- Saving -----------------------------------------------------------------

func saving() -> void:
	# An island that was pulled home, with a crate on it.
	var grove: Node3D = main.world.sky_islands[0]
	grove.global_transform = main.anchor.dock_place(grove, 0.4)
	grove.dock(true)
	await wait(4)
	var ground: Vector3 = grove.global_position + Vector3(0, 60, 0)
	var ray := PhysicsRayQueryParameters3D.create(ground, ground + Vector3.DOWN * 120.0, 1)
	var hit: Dictionary = grove.get_world_3d().direct_space_state.intersect_ray(ray)
	check(not hit.is_empty(), "there is ground on the pulled island")
	var away: Node3D = b._put({ "id": "crate", "style": "wood", "building": null, "at": Transform3D(Basis.IDENTITY, hit["position"]), "on": null })
	b.built.emit("crate", away)
	give({ "fiber": 8 })
	s.put(away, "fiber", 8)
	await stand_at(Vector3(4, main.world.ground_height(4, 6) + 0.1, 6))
	own({ "wood": 300, "stone": 77, "honey": 5 })
	var one := put("crate", Vector3(6, 0, 8))
	var close := put("crate", Vector3(6.87, 0, 8))
	var third := put("crate", Vector3(9, 0, 8))
	s.put(one, "wood", 120)
	s.put(close, "stone", 77)
	s.put(third, "honey", 5)
	var at := close.global_position
	var before: Dictionary = b.inventory.duplicate()
	check(main.save_game.save(), "the home is saved")
	var data: Dictionary = main.save_game._parse(Save.folder.path_join("home.json"))
	check(data["storage"]["crates"].size() == 4, "with four filled crates")
	await start()
	await wait(30)
	listen()
	check(s.crates.size() == 4, "after a new start they stand there")
	check(s.crates.values().any(func(things: Dictionary) -> bool: return things == { "fiber": 8 }), "also the one on the pulled island")
	var found: Array = s.crates.keys().filter(func(crate: Node3D) -> bool: return crate.global_position.distance_to(at) < 0.1)
	check(found.size() == 1 and s.crates[found[0]] == { "stone": 77 } and found[0].get_node("Rope").visible, "each with what was in it")
	check(b.count("wood") == int(before["wood"]) and b.stock("wood") == int(before["wood"]) + 120, "nothing is there twice")
	# Damaged and strange data.
	for crate: Node3D in s.crates.keys():
		s.crates[crate] = {}
	b.inventory["honey"] = 0
	s.load_data({ "crates": [null, 5, { "at": "x", "things": { "honey": 3 } }, { "at": [1, 2], "things": 7 }, { "at": [at.x, at.y, at.z], "things": { "wood": -4, "stone": "many", "meat": 6, "berry": INF } },
			{ "at": [500, 0, 0], "things": { "honey": 4 } }] })
	check(int(s.crates[found[0]].get("meat", 0)) == 6 and not s.crates[found[0]].has("wood"), "a damaged save is read as far as it goes: %s" % s.crates[found[0]])
	check(b.count("honey") == 7, "what lay in a crate that is gone goes to the player (%d)" % b.count("honey"))
	s.load_data({})
	check(s.crates.size() == 4, "crates of an older home are simply empty")
