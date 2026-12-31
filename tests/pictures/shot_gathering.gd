extends "res://tests/support/expansion_test.gd"
## Pictures of the harvest tools and the fruit trees.
## tools\run_hidden.ps1 -GodotArgs "--script res://tests/pictures/shot_gathering.gd -- --out=C:/folder [--only=tools,work,trees,food,pages]"

const Crop = preload("res://scripts/gathering/fruit_crop.gd")

var b: Node3D


func _run() -> void:
	b = main.building
	main.creatures.spawning = false
	main.atmosphere.day_minutes = 0.0
	main.atmosphere.time_of_day = float(options.get("time", "10"))
	if options.has("preset"):
		main.gfx.apply_preset(options["preset"])
	main.hud._set_help(false)
	give({ "wood": 140, "stone": 90, "crystal": 45, "fiber": 20, "hide": 9, "berry": 6 })
	await frames(30)
	for part: String in String(options.get("only", "tools,work,trees,food,pages")).split(","):
		await call("_" + part)


func turn_to(goal: Vector3) -> void:
	for i in 20:
		await physics_frame
		var way: Vector3 = (goal - main.player.get_camera().global_position).normalized()
		main.player._pivot.rotation = Vector3(asin(way.y), atan2(-way.x, -way.z), 0)


func stage(title: String, away := 3.4, want := func(_n: Node3D) -> bool: return true) -> Node3D:
	for body: Node3D in get_nodes_in_group("harvestable"):
		if not body.has_meta("made") or body.get_meta("made")[1] != title or not want.call(body):
			continue
		for i in 8:
			var spot := body.global_position + Vector3(cos(i * TAU / 8.0), 0, sin(i * TAU / 8.0)) * away
			spot.y = main.world.ground_height(spot.x, spot.z) + 0.1
			main.player.global_position = spot
			main.player.velocity = Vector3.ZERO
			await turn_to(body.global_position + Vector3.UP * (1.0 if body.get_meta("resource") == "wood" else 0.4))
			if b._aim_target == body:
				return body
	print("INFO  nothing found: ", title)
	return null


func tier(number: int) -> void:
	for i in 3:
		b.inventory.erase("harvester_%d" % (i + 1))
	give({ "harvester_%d" % number: 1 })


func shot(file: String, waiting := 14) -> void:
	await frames(waiting)
	await save(file)


## Each tool in the hand, from close by.
func _tools() -> void:
	main.hud.visible = false
	main.player.global_position = Vector3(2, main.world.ground_height(2, 4) + 0.1, 4)
	b.assign(7, "harvester_1")
	for i: int in [1, 2, 3]:
		tier(i)
		b.selected = 7
		await frames(20)
		var tool: Node3D = main.player._model.tool_node()
		var side := Vector3(0.95, 0.22, -0.35).rotated(Vector3.UP, main.player._model.global_rotation.y)
		view(tool.global_position + side, tool.global_position + Vector3(0, -0.06, 0), 45.0)
		await shot("tool_%d" % i)
	view(main.player.global_position + Vector3(1.6, 1.5, -2.2).rotated(Vector3.UP, main.player._model.global_rotation.y), main.player.global_position + Vector3.UP * 0.9, 45.0)
	await shot("tool_carried")
	b.select(-1)
	main.player.get_camera().make_current()
	main.hud.visible = true


func _work() -> void:
	for row: Array in [["Bloomwood Tree", 1, "tree"], ["Skystone Boulder", 2, "rock"], ["Lumen Crystal", 3, "crystal"]]:
		tier(row[1])
		var body := await stage(row[0])
		if body == null:
			continue
		var long: float = main.gathering._data["things"][row[0]]["seconds"]
		main.gathering._data["things"][row[0]]["seconds"] = 60.0
		Input.action_press("break_block")
		await frames(50)
		main.gathering.share = 0.6
		await shot("work_%s" % row[2], 4)
		main.hud.visible = false
		var at: Vector3 = main.player.global_position
		var way: Vector3 = (body.global_position - at).normalized()
		view(at + Vector3.UP * 1.5 + way.cross(Vector3.UP) * 3.0 + way * 0.8, at + Vector3.UP * 0.9 + way * 1.5, 55.0)
		await shot("work_%s_side" % row[2], 4)
		view(at + Vector3.UP * 1.45 + way.cross(Vector3.UP) * 1.1 + way * 0.9, at + Vector3.UP * 1.05 + way * 0.35, 50.0)
		await shot("work_%s_arm" % row[2], 4)
		main.hud.visible = true
		main.player.get_camera().make_current()
		main.gathering._data["things"][row[0]]["seconds"] = long
		Input.action_release("break_block")
		await frames(6)
	var elder: Array = main.world._kinds["big_boulder"]
	var great: Node3D = main.world.make_prop(elder[0], elder[1], 8, elder[2][0], RandomNumberGenerator.new())
	great.position = Vector3(0, main.world.ground_height(0, 6), 6)
	main.world.add_child(great)
	tier(1)
	await stage("Great Skystone", 4.5, func(n: Node3D) -> bool: return n == great)
	await shot("too_weak", 30)
	great.queue_free()


## Every fruit tree from close by, from 12 and from 30 metres, and from below.
func _trees() -> void:
	main.hud.visible = false
	for fruit: Dictionary in Crop.data()["fruits"]:
		var best: Node3D = null
		for body: Node3D in get_nodes_in_group("harvestable"):
			var crop: Node = Crop.of(body) if not body.has_method("ripe") else null
			if crop and crop.fruit["id"] == fruit["id"] and (best == null or body.global_position.length() < best.global_position.length()):
				best = body
		if best == null:
			print("INFO  no tree near with ", fruit["id"])
			continue
		var foot: Vector3 = best.global_position
		var way := (Vector3(0, 0, 0) - foot) * Vector3(1, 0, 1)
		way = way.normalized() if way.length() > 1.0 else Vector3.RIGHT
		main.player.global_position = foot + way.cross(Vector3.UP) * 3.0 + Vector3.UP
		view(foot + way * 5.5 + Vector3.UP * 1.9, foot + Vector3.UP * 2.7, 55.0)
		await shot("tree_%s_near" % fruit["id"], 24)
		if fruit["id"] in ["sunplum", "emberfig"]:
			for metres: float in [12.0, 30.0]:
				var eye := foot + way * metres
				eye.y = maxf(main.world.ground_height(eye.x, eye.z), foot.y) + 3.2
				view(eye, foot + Vector3.UP * 2.6, 40.0)
				await shot("tree_%s_%d" % [fruit["id"], metres], 20)
	main.player.get_camera().make_current()
	main.hud.visible = true
	var tree := await stage("Bloomwood Tree", 3.4, func(n: Node3D) -> bool: return Crop.of(n) != null)
	if tree:
		await shot("tree_hint", 30)


func _food() -> void:
	main.hud.visible = false
	main.player.global_position = Vector3(2, main.world.ground_height(2, 4) + 0.1, 4)
	for fruit: Dictionary in Crop.data()["fruits"]:
		give({ fruit["id"]: 3 })
		b.assign(6, fruit["id"])
		b.selected = 6
		await frames(20)
		var hand: Node3D = main.player._model.tool_node()
		view(hand.global_position + Vector3(0.25, 0.12, -0.55).rotated(Vector3.UP, main.player._model.global_rotation.y), hand.global_position + Vector3(0, -0.06, 0), 35.0)
		await shot("hand_" + fruit["id"])
	b.select(-1)
	main.player.get_camera().make_current()
	main.hud.visible = true


func _pages() -> void:
	give({ "sunplum": 5, "emberfig": 3, "mistpear": 2, "duskmelon": 1 })
	tier(1)
	b.assign(7, "harvester_1")
	b.assign(6, "emberfig")
	await create_timer(5.6).timeout
	main.hud.open_inventory()
	main.hud._bag.show_group("food")
	main.hud._bag.choose("sunplum")
	await shot("bag_food", 30)
	for i: int in [1, 2, 3]:
		tier(i)
		main.hud._bag.show_group("gear")
		main.hud._bag.choose("harvester_%d" % i)
		await shot("bag_tool_%d" % i, 12)
	main.hud.close_inventory()
	tier(1)
	await create_timer(0.4).timeout
	b.bench_used.emit()
	await frames(20)
	var scroll: ScrollContainer = main.hud._craft._things
	scroll.scroll_vertical = 330
	await shot("craft", 14)
