extends "res://tests/support/expansion_test.gd"
## Pictures of the map and the compass. -- --out=C:/folder [--only=start,sky,home,...] [--wide]

const Gfx = preload("res://scripts/core/gfx.gd")
const Grid = preload("res://scripts/building/building_grid.gd")
const Houses = preload("res://tests/support/houses.gd")
const Record = preload("res://scripts/creatures/record.gd")

var atlas: Node3D
var map: Control
var only := PackedStringArray()


func wants(what: String) -> bool:
	return only.is_empty() or what in only


func _run() -> void:
	atlas = main.atlas
	map = atlas.page
	if options.get("only", "") != "":
		only = options["only"].split(",")
	Gfx.instance.set_value("show_fps", false)
	main.creatures.spawning = false
	main.atmosphere.time_of_day = float(options.get("time", "10"))
	main.hud._set_help(false)
	main.wrecks.visitor_source = func() -> Dictionary: return {}
	if options.has("wide"):
		root.size = Vector2i(1920, 1080)
	await frames(60)
	if wants("before"):
		atlas.compass.set_process(false)
		atlas.compass.visible = false
		await play_view("before", Vector3(-0.12, 0.5, 0))
		atlas.compass.set_process(true)
	if wants("start"):
		await wait(float(options.get("rest", "3")))
		var normal := 0.0
		for i in 40:
			var from := Time.get_ticks_usec()
			await process_frame
			normal = maxf(normal, (Time.get_ticks_usec() - from) / 1000.0)
		print("INFO longest of 40 frames before opening %.1f ms" % normal)
		var begin := Time.get_ticks_usec()
		main.hud.open_page("map")
		print("INFO opening took %.1f ms" % ((Time.get_ticks_usec() - begin) / 1000.0))
		var worst := 0.0
		for i in 40:
			var from := Time.get_ticks_usec()
			await process_frame
			var took := (Time.get_ticks_usec() - from) / 1000.0
			if took > 40.0:
				print("INFO frame %d after opening: %.1f ms" % [i, took])
			worst = maxf(worst, took)
		print("INFO longest of the next 40 frames %.1f ms" % worst)
		await frames(40)
		await save("start")
		map.show_all()
		await frames(70)
		await save("start_sky")
		main.hud.close_page()
		var slow := 0.0
		for i in 30:
			var from := Time.get_ticks_usec()
			await process_frame
			slow = maxf(slow, (Time.get_ticks_usec() - from) / 1000.0)
		print("INFO longest of 30 frames after closing %.1f ms" % slow)
		await save("closed")
	await world()
	if wants("play"):
		await play()
	if wants("sky") or wants("islands") or wants("cards") or wants("tour"):
		await pages()


func play_view(file: String, look: Vector3) -> void:
	main.player._pivot.rotation = look
	await frames(12)
	await save(file)


func house(at: Vector3) -> void:
	var plan := []
	for x in 3:
		for z in 2:
			plan.append(["foundation", x, 0, z, Grid.FLOOR, 0])
	for x in 3:
		plan.append(["wall", x, 0, 1, Grid.EDGE_Z, 0])
		plan.append(["wall", x, 0, -1, Grid.EDGE_Z, 0])
	for x in 2:
		for z in 2:
			plan.append(["roof", x, 1, z, Grid.SPACE, z * 2])
	give({ "wood": 900, "stone": 900, "crystal": 200 })
	var plot: Transform3D = await Houses.clear_plot(main.building, at, 6.0)
	await Houses.build(main.building, plot, "wood", plan)
	for entry: Array in [["workbench", Vector3(7, 0, 7)], ["campfire", Vector3(-4, 0, 8)]]:
		var p: Vector3 = plot * entry[1]
		main.building.place({ "id": entry[0], "style": "wood", "building": null, "place": Vector4i.ZERO, "turn": 0, "at": Transform3D(Basis.IDENTITY, Vector3(p.x, main.world.ground_height(p.x, p.z), p.z)) })
	var tower: Transform3D = await Houses.clear_plot(main.building, at + Vector3(-16, 0, 6), 3.0)
	await Houses.build(main.building, tower, "stone", [["foundation", 0, 0, 0, Grid.FLOOR, 0], ["anchor_tower", 0, 0, 0, Grid.SPACE, 0]])


func friend(id: String, at: Vector3, name: String, task := "stay") -> Node3D:
	var r: RefCounted = Record.make(id, main.creatures.new_uid(), main.creatures._rng, 4)
	r.tamed = true
	r.name = name
	r.happiness = 90.0
	r.trust = 80.0
	r.task = task
	at.y = main.world.ground_height(at.x, at.z) + 0.4
	return main.creatures._add(r, at)


## Two islands at home, a house, friends, pins; everything is known.
func world() -> void:
	main.progress.mark("visited spire")
	for id: String in ["grove", "marsh", "hollow"]:
		main.discovery._sight(id)
	var anchor: Node3D = main.anchor
	for entry: Array in [[main.world.sky_islands[0], main.world.berths()[0]], [main.world.sky_islands[2], main.world.berths()[3]]]:
		var island: Node3D = entry[0]
		island.global_transform = anchor.dock_place(island, entry[1])
		island.dock(true)
		await wait(4)
	main.ruins.make_room(null, Transform3D.IDENTITY, true)
	await house(Vector3(-12, 0, 26))
	main.player.global_position = Vector3(6, main.world.ground_height(6, 8) + 0.2, 8)
	friend("mossback", Vector3(-22, 0, 14), "Moss")
	friend("petalfin", Vector3(30, 0, 30), "Fern", "gather")
	friend("lanternmoth", Vector3(-46, 0, -30), "Lumi")
	var w: Node3D = main.world
	for p: Vector2 in [Vector2(0, 0), Vector2(-60, 60), Vector2(-90, 20), Vector2(40, 60), Vector2(80, 0), Vector2(60, 40), Vector2(20, -50), Vector2(-40, -40), Vector2(-20, 90), Vector2(80, -60)]:
		atlas.reveal(Vector3(p.x, 0, p.y), 44.0)
	for spot: Vector3 in [Vector3(0, 0, 120), Vector3(20, 0, 70), Vector3(0, 0, 20), Vector3(-50, 0, -20), Vector3(0, 0, -60), Vector3(0, 0, -115), Vector3(70, 0, 60)]:
		atlas.reveal(w.sky_islands[0].to_global(spot), 46.0)
	atlas.add_pin(Vector3(84, 0, 24), 4, "Crystal cave")
	atlas.add_pin(Vector3(-70, 0, 70), 3, "Berry field")
	atlas.add_pin(w.sky_islands[0].to_global(Vector3(60, 0, 40)), 1, "Good timber")
	atlas.add_pin(Vector3(-300, 0, 420), 5, "")
	atlas.mark("bag", Vector3(44, w.ground_height(44, -30), -30), "bag", "Your bag")
	atlas.mark("bed", Vector3(-9, w.ground_height(-9, 28), 28), "bed", "Your bed")
	await wait(9)


func toggle_page() -> void:
	main.hud._craft_closed = -1000
	main.hud.open_page("map")
	for i in 200:
		await process_frame
		if map._pictures.values().all(func(p: Node2D) -> bool: return p.done):
			break
	await frames(25)


func pages() -> void:
	await toggle_page()
	if wants("sky"):
		map.show_all()
		await frames(80)
		await save("sky_known")
		for island: Node3D in main.world.sky_islands:
			main.discovery._sight(island.info["id"])
		main.hud._notices.clear()
		map._look()
		map._refresh_pictures()
		await frames(10)
		await save("sky_all")
	if wants("cards") or wants("sky"):
		map.jump(Vector2.ZERO, 0.5)
		for entry: Array in [["marks and names of the map, every frame", map._look], ["pictures of the map, twice per second", map._refresh_pictures]]:
			var from := Time.get_ticks_usec()
			for i in 20:
				entry[1].call()
			print("INFO %s: %.3f ms" % [entry[0].replace("every frame", "twice per second"), (Time.get_ticks_usec() - from) / 20000.0])
		var frames_ := 0
		var begin := Time.get_ticks_usec()
		while Time.get_ticks_usec() - begin < 2000000:
			await process_frame
			frames_ += 1
		print("INFO map open: %.1f frames per second" % (frames_ / 2.0))
	if wants("cards"):
		map.jump(Vector2(0, 0), 0.5)
		await frames(6)
		await save("home_mid")
		map.jump(Vector2(-6, 22), 0.17)
		await frames(6)
		await save("home_close")
		map.jump(Vector2(20, 10), 0.34)
		map._click(map.to_screen(Vector3(84, 0, 24)) + Vector2(0, -14))
		await frames(8)
		await save("card_pin")
		map.close_card()
		atlas.follow("pin 2")
		map._look()
		map.jump(Vector2(-20, 30), 0.42)
		await frames(20)
		await save("following")
		var spire: Dictionary = atlas.find("spire")
		map._tip_title.text = spire["title"]
		map._hover = spire
		map.open_card("spire")
		await frames(6)
		await save("card_place")
		map.close_card()
		var move := InputEventMouseMotion.new()
		move.position = map.get_global_transform_with_canvas() * map.to_screen(atlas.where(spire))
		move.global_position = move.position
		root.push_input(move, true)
		await frames(6)
		await save("hover")
		atlas.show_kind("friend", false)
		atlas.show_kind("building", false)
		map._switches["friend"].show_value(false)
		map._switches["building"].show_value(false)
		map._look()
		await frames(20)
		await save("legend_less")
		atlas.show_kind("friend", true)
		atlas.show_kind("building", true)
		atlas.follow("")
	if wants("islands"):
		for id: String in main.discovery.places():
			if id != "home":
				main.discovery._sight(id)
			atlas._known[id].fill(255)
			atlas._versions[id] += 1
		main.hud._notices.clear()
		map._look()
		map._refresh_pictures()
		for id: String in main.discovery.places():
			var at: Vector3 = atlas.island(id).global_position
			map.jump(Vector2(at.x, at.z), 0.56)
			map._look()
			await frames(8)
			await save("island_" + id)
	main.hud.close_page()
	await frames(20)


func play() -> void:
	var hud: Node = main.hud
	for toast in hud._toasts.get_children():
		toast.queue_free()
	hud._notices.clear()
	for counter: Dictionary in hud._counters.values():
		counter["until"] = 0
	main.progress.reach("x", 1.0)
	await frames(40)
	await play_view("compass", Vector3(-0.12, 0.5, 0))
	atlas.follow("pin 1")
	await frames(40)
	var to: Vector3 = atlas.where(atlas.find("pin 1")) - main.player.global_position
	var yaw := atan2(-to.x, -to.z)
	await play_view("follow_near", Vector3(-0.05, yaw + 0.2, 0))
	for entry: Array in [["compass, every frame", func() -> void: atlas.compass._process(0.016)], ["looking around, twice per second", atlas._look_around]]:
		var from := Time.get_ticks_usec()
		for i in 100:
			entry[1].call()
		print("INFO %s: %.3f ms" % [entry[0], (Time.get_ticks_usec() - from) / 100000.0])
	for size: float in [0.7, 1.4]:
		Gfx.instance.set_value("ui_scale", size)
		await frames(20)
		await save("compass_%d" % roundi(size * 100))
	hud.show_toast("A short message about something")
	await frames(20)
	await save("toast_140")
	Gfx.instance.set_value("ui_scale", 1.0)
	hud.show_toast("A short message about something")
	await frames(20)
	await save("toast")
	hud.show_challenge("Ring race: 4 of 12", 0.6)
	for toast in hud._toasts.get_children():
		toast.queue_free()
	await frames(30)
	await save("challenge")
	hud.show_challenge("")
	Gfx.instance.set_value("hud_items", "always")
	give({ "berry": 3, "hide": 4, "fiber": 9, "honey": 2, "meat": 3 })
	await frames(40)
	await save("counters")
	Gfx.instance.set_value("hud_items", "recent")
	atlas.follow("pin 3")
	await frames(40)
	to = atlas.where(atlas.find("pin 3")) - main.player.global_position
	await play_view("follow_far", Vector3(-0.02, atan2(-to.x, -to.z), 0))
	main.player.global_position = Vector3(20, 60, 60)
	main.player.velocity = Vector3.ZERO
	main.player.set_physics_process(false)
	await frames(10)
	await play_view("follow_far_high", Vector3(-0.2, atan2(-to.x, -to.z), 0))
	main.player.set_physics_process(true)
	main.player.global_position = Vector3(6, main.world.ground_height(6, 8) + 0.2, 8)
	await frames(30)
	main.player.global_position = Vector3(-62, main.world.ground_height(-62, 66) + 0.2, 66)
	await frames(10)
	var beast: Node3D = main.creatures.friends()[0]
	beast.r.saddle = { "uid": "s", "species": beast.r.species, "tier": 0, "wear": 100.0 }
	beast.global_position = main.player.global_position + Vector3(3, 0.5, 0)
	main.creatures.ride(beast)
	await frames(60)
	await play_view("riding", Vector3(-0.15, 1.2, 0))
	main.creatures.dismount(true)
	atlas.follow("")
