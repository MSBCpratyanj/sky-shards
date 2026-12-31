extends "res://tests/support/expansion_test.gd"
## Pictures of hunger, cooking, the bed and the bag. -- --out=C:/folder --only=display,cook,hand,bed,bag

const Houses = preload("res://tests/support/houses.gd")
const Gfx = preload("res://scripts/core/gfx.gd")

var placed: Array[Node3D] = []


func put(id: String, at: Vector3, style := "", turn := 0.0) -> Node3D:
	var def: Dictionary = main.building.definition(id)
	if at.y == 0.0:
		at.y = main.world.ground_height(at.x, at.z)
	var body: Node3D = main.building._put({ "id": id, "style": style if style != "" else def["styles"].keys()[0], "building": null, "at": Transform3D(Basis(Vector3.UP, turn), at), "on": null })
	main.building.built.emit(id, body)
	placed.append(body)
	return body


func clear() -> void:
	for body in placed:
		if is_instance_valid(body):
			main.building.remove(body)
	placed.clear()
	await wait(30)


func own_eyes() -> void:
	main.player.get_camera().make_current()


func _run() -> void:
	main.atmosphere.day_minutes = 0.0
	main.atmosphere.time_of_day = 15.0
	main.creatures.spawning = false
	give({ "wood": 80, "stone": 60, "crystal": 20, "berry": 12, "honey": 3, "meat": 6, "fiber": 12 })
	main.player.global_position = Vector3(4, main.world.ground_height(4, 6) + 0.1, 6)
	await frames(500)
	for part in String(options.get("only", "display,cook,hand,bed,bag")).split(","):
		await call("_" + part)


func _display() -> void:
	var s: Node3D = main.survival
	main.player.health = 74.0
	main.player.health_changed.emit(74.0, 0.0)
	s.hunger = 62.0
	s.effects = { "vigour": 214.0, "mending": 95.0 }
	await frames(60)
	await save("display_100")
	s.effects = { "vigour": 214.0, "mending": 95.0, "warmth": 230.0, "content": 580.0 }
	s.hunger = 16.0
	Gfx.instance.set_value("ui_scale", 1.4)
	await frames(90)
	await save("display_140")
	Gfx.instance.set_value("ui_scale", 1.0)
	s._warned = 0
	s.hunger = 19.0
	await frames(60)
	await save("display_message")
	var mount: Node3D = main.creatures.add_wild("mossback", "home", main.player.global_position + Vector3(2, 0, 0), 3)
	mount.r.tamed = true
	mount.r.growth = 1.0
	mount.r.saddle = { "uid": "s", "species": "mossback", "tier": 0, "wear": 100.0 }
	await frames(30)
	for spot: Vector3 in [Vector3(0, 0, 8), Vector3(-8, 0, 4), Vector3(10, 0, 10), Vector3(0, 0, 14), Vector3(-12, 0, 12)]:
		if not main.player.has_room_on(mount):
			mount.global_position = Vector3(spot.x, main.world.ground_height(spot.x, spot.z), spot.z)
			await frames(5)
	main.creatures.ride(mount)
	await frames(150)
	await save("display_saddle")
	main.player.set_mount(null)
	main.creatures.all.erase(mount)
	mount.queue_free()
	s.hunger = 90.0
	s.effects.clear()
	await frames(90)
	main.hud.open_build_menu()
	await frames(120)
	await save("menu_wood")
	main.hud.close_build_menu()
	await frames(30)


func _cook() -> void:
	var s: Node3D = main.survival
	var c: Node3D = s.cooking
	var at := Vector3(6, 0, 9)
	var fire := put("campfire", at)
	at = fire.global_position
	main.player.global_position = at + Vector3(0, 0.1, 2.4)
	await frames(60)
	main.hud.visible = false
	for look: String in ["fruit_skewer", "hearty_stew"]:
		for hour: float in [15.0, 22.5]:
			main.atmosphere.time_of_day = hour
			c.fires[fire] = [{ "dish": look, "left": 900.0, "used": {} }]
			c._dress(fire)
			view(at + Vector3(1.7, 1.55, 2.6), at + Vector3(0, 0.65, 0), 45.0)
			await frames(150)
			await save("fire_%s_%s" % [look, "day" if hour == 15.0 else "night"])
	main.atmosphere.time_of_day = 15.0
	main.hud.visible = true
	own_eyes()
	c.fires[fire] = [{ "dish": "hearty_stew", "left": 9.0, "used": {} }, { "dish": "roast_meat", "left": 7.0, "used": {} }]
	main.building.inventory["berry"] = 2
	c.open(fire)
	await frames(60)
	await save("cook_page")
	main.hud.close_page()
	main.building.inventory["berry"] = 12
	c.fires[fire] = []
	await clear()


func _hand() -> void:
	main.hud.visible = false
	main.building.clear_slot(0)
	for id: String in main.survival.cooking.dishes.map(func(d: Dictionary) -> String: return d["id"]):
		give({ id: 1 })
		main.building.assign(0, id)
		main.building.select(0)
		await frames(40)
		var player: Node3D = main.player
		var face := Basis(Vector3.UP, player._model.rotation.y)
		var hand: Node3D = player._model._hand
		view(hand.global_position + face * Vector3(0.45, 0.35, -1.0), hand.global_position, 38.0)
		await frames(10)
		await save("hand_" + id)
		main.building.select(-1)
	main.hud.visible = true
	own_eyes()


func _bed() -> void:
	main.hud.visible = false
	var b: Node3D = main.building
	for style: String in ["wood", "stone"]:
		var at := Vector3(10, 0, 12)
		at.y = main.world.ground_height(10, 12) + 0.7
		main.player.global_position = Vector3(18, main.world.ground_height(18, 6) + 0.2, 6)
		await wait(5)
		give({ "wood": 300, "stone": 300, "crystal": 60 })
		var plot: Transform3D = await Houses.clear_plot(b, at, 5.0)
		var made: Dictionary = await Houses.build(b, plot, style, [["foundation", 0, 0, 0, 0, 0], ["foundation", 1, 0, 0, 0, 0], ["wall", 0, 0, -1, 2, 0], ["window", 1, 0, -1, 2, 0], ["wall", -1, 0, 0, 1, 0]])
		print("refused ", made["refused"])
		placed.append_array(made["building"].bodies.values())
		at = made["building"].bodies[Vector4i(0, 0, 0, 0)].global_position
		var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 2, at + Vector3.DOWN * 3, 1)
		var top: float = main.world.get_world_3d().direct_space_state.intersect_ray(ray)["position"].y
		var bed := put("bed", Vector3(at.x, top, at.z), style)
		main.player.global_position = Vector3(at.x + 2.6, top + 0.1, at.z - 0.6)
		view(bed.global_position + Vector3(2.6, 2.1, 3.1), bed.global_position + Vector3(0, 0.45, 0), 42.0)
		await frames(120)
		await save("bed_" + style)
		main.atmosphere.time_of_day = 21.5
		put("lamp", Vector3(at.x + 1.1, top, at.z - 1.0))
		await frames(120)
		await save("bed_%s_night" % style)
		main.atmosphere.time_of_day = 15.0
		if style == "wood":
			await clear()
	own_eyes()
	main.hud.visible = true
	main.atmosphere.time_of_day = 21.5
	main.player._pivot.rotation = Vector3(-0.5, 0.5, 0)
	await frames(60)
	main.survival.bed.choose(placed.filter(func(n: Variant) -> bool: return is_instance_valid(n) and n.get_meta("part") == "bed")[0])
	main.hud.open_page("Sleep")
	await create_timer(0.7).timeout
	await save("sleep_1_dark")
	await create_timer(1.6).timeout
	await save("sleep_2_clock")
	await create_timer(3.2).timeout
	await save("sleep_3_morning")
	main.atmosphere.time_of_day = 15.0
	await clear()


func _bag() -> void:
	var at := Vector3(20, 0, 4)
	at.y = main.world.ground_height(20, 4)
	main.survival.bags.put(at, { "wood": 12 })
	main.player.global_position = at + Vector3(-3.2, 0.2, 2)
	main.hud.visible = false
	for hour: float in [12.0, 22.5]:
		main.atmosphere.time_of_day = hour
		var when := "day" if hour == 12.0 else "night"
		view(at + Vector3(1.1, 1.1, 1.9), at + Vector3(0, 0.35, 0), 45.0)
		await frames(120)
		await save("bag_near_" + when)
		var far := at + Vector3(-30, 0, 38)
		view(Vector3(far.x, main.world.ground_height(far.x, far.z) + 4.0, far.z), at + Vector3(0, 6, 0), 60.0)
		await frames(120)
		await save("bag_far_" + when)
	own_eyes()
	main.hud.visible = true
	main.atmosphere.time_of_day = 12.0
	main.player._pivot.rotation = Vector3(-0.35, -1.0, 0)
	await frames(60)
	await save("bag_play")
