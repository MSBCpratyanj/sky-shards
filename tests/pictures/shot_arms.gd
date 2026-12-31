extends "res://tests/support/creature_test.gd"
## Pictures of the weapons in the hand of the player, always from the same places, so that before and after can be compared.
## tools\run_hidden.ps1 -GodotArgs "--script res://tests/pictures/shot_arms.gd -- --out=C:/folder --weapon=blade,crossbow --show=equipped,body,close,moves,fight,night,empty,pages"
## --show=speed measures the time of a picture instead: with --disable-vsync and nothing else running.

const ARMS := ["blade", "spear", "star_blade", "crossbow"]

var out := ""
var id := "" ## the weapon that is shown

var camera: Camera3D
var at := Vector3.ZERO


func _run() -> void:
	out = options.get("out", "")
	main.atmosphere.day_minutes = 0.0
	main.atmosphere.time_of_day = 10.0
	main.hud._set_help(false)
	creatures.spawning = false
	clear()
	camera = Camera3D.new()
	camera.fov = 40.0
	camera.near = 0.02
	camera.far = 900.0
	root.add_child(camera)
	at = _open()
	for i in 6:
		main.world.cover_ground("photo%d" % i, Transform3D(Basis.IDENTITY, at + Vector3(0, 0, 3.0 - i * 1.7)), Vector2(2.2, 0.9))
	for one: String in String(options.get("weapon", ",".join(ARMS))).split(","):
		id = one
		building.inventory.merge({ "blade": 1, "star_blade": 1, "spear": 1, "crossbow": 1, "bolt": 37 }, true)
		building.inventory[id] = 1
		building.inventory_changed.emit()
		building.assign(1, "stone" if id != "blade" else "")
		building.assign(2, id)
		for what: String in String(options.get("show", "equipped,body,close,moves,fight,night,empty,pages")).split(","):
			Engine.time_scale = 1.0
			main.atmosphere.time_of_day = float(options.get("time", "10.0"))
			_put()
			building.select(-1)
			building.select(2)
			await settle(50)
			await call("_" + what)
			Engine.time_scale = 1.0


## Level ground with a free view all around.
func _open() -> Vector3:
	var best := Vector3(0, 1, 6)
	var least := INF
	for x in range(-24, 25, 2):
		for z in range(-24, 25, 2):
			var hit: Dictionary = creatures._ray(Vector3(x, 40, z), Vector3(x, -5, z))
			if hit.is_empty() or hit["normal"].y < 0.97 or not creatures._room_at(hit["position"], 3.4):
				continue
			var spot: Vector3 = hit["position"]
			var bad := 0.0
			for i in 12:
				var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 12.0)
				var ground: Dictionary = creatures._ray(spot + way * 4.0 + Vector3.UP * 14, spot + way * 4.0 - Vector3.UP * 6)
				bad += 4.0 if ground.is_empty() else absf(ground["position"].y - spot.y)
				bad += 0.0 if creatures._ray(spot + Vector3.UP * 1.2, spot + way * 9.0 + Vector3.UP * 1.6).is_empty() else 2.0
			if bad < least:
				least = bad
				best = spot
	return best


func _put() -> void:
	main.hud.visible = false
	place(at + Vector3(0, 0.1, 0))
	player._pivot.rotation = Vector3(-0.08, 0, 0)
	player._model.rotation.y = 0.0


func settle(count: int) -> void:
	for i in count:
		await process_frame


## The camera, seen from the player: x to the right, z behind.
func look(from: Vector3, to: Vector3, fov := 40.0) -> void:
	camera.fov = fov
	camera.global_position = player.global_position + from
	camera.look_at(player.global_position + to)
	camera.make_current()


## The same around the middle of the weapon.
func look_near(from: Vector3, ahead := 0.12, fov := 40.0) -> void:
	var tool: Node3D = player._model.tool_node()
	var middle := tool.global_position + Vector3(0, 0.03, -ahead)
	camera.fov = fov
	camera.global_position = middle + from
	camera.look_at(middle)
	camera.make_current()


func save(file: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join("%s_%s.png" % [id, file]))
	print("saved %s_%s" % [id, file])


## Stands as in the moment of a shot, and time stands still.
func _aim() -> void:
	if not main.weapons.ranged(id):
		return
	player._model.play_action("shoot")
	await create_timer(0.27).timeout
	Engine.time_scale = 0.0001


func _equipped() -> void:
	player.get_camera().make_current()
	main.hud.visible = true
	await settle(40)
	await save("equipped")
	await _aim()
	await save("equipped_aim")


func _body() -> void:
	look(Vector3(1.7, 1.45, -2.3), Vector3(0, 0.95, 0))
	await settle(20)
	await save("body_front")
	look(Vector3(2.7, 1.3, 0.6), Vector3(0, 0.95, 0))
	await save("body_side")
	look(Vector3(1.5, 1.6, 2.4), Vector3(0, 0.95, 0))
	await save("body_back")
	look_near(Vector3(0.55, 0.30, -0.65), 0.05)
	await save("hand_carry")
	await _aim()
	look(Vector3(1.7, 1.45, -2.3), Vector3(0, 1.05, -0.2))
	await save("aim_front")
	look(Vector3(2.7, 1.3, 0.3), Vector3(0, 1.05, -0.2))
	await save("aim_side")


## The whole weapon, seen along its own axes: x to the right of it, y above, z behind; `ahead` metres in front of the handle.
func look_along(from: Vector3, ahead: float, fov := 40.0) -> void:
	var tool: Node3D = player._model.tool_node()
	var axes := tool.global_basis.orthonormalized()
	var middle := tool.global_position - axes.z * ahead
	camera.fov = fov
	camera.global_position = middle + axes * from
	camera.look_at(middle, Vector3.UP)
	camera.make_current()


func _close() -> void:
	await _aim()
	if main.weapons.ranged(id):
		look_near(Vector3(-0.95, 0.12, -0.35))
		await save("close_left")
		look_near(Vector3(1.05, 0.12, -0.10))
		await save("close_right")
		look_near(Vector3(0.30, 0.10, -0.95))
		await save("close_front")
		look_near(Vector3(0.10, 0.45, 0.80))
		await save("close_back")
		look_near(Vector3(0.55, -0.35, -0.35), 0.02)
		await save("close_grip")
		look_near(Vector3(0.05, 1.0, -0.20), 0.15)
		await save("close_top")
		return
	var far := 1.35 if id != "spear" else 2.6
	look_along(Vector3(far, 0.0, 0.0), 0.30 if id != "spear" else 0.1)
	await save("close_right")
	look_along(Vector3(-far, 0.15, -0.2), 0.30 if id != "spear" else 0.1)
	await save("close_left")
	look_along(Vector3(0.5, 0.35, -far * 0.8), 0.35)
	await save("close_front")
	look_along(Vector3(0.45, 0.10, -0.25), 0.03)
	await save("close_grip")
	look_along(Vector3(-0.40, 0.05, -0.25), 0.03)
	await save("close_grip_left")
	look_along(Vector3(0.62, 0.05, 0.0), 0.75)
	await save("close_tip")


func _moves() -> void:
	for act: Array in [["walk", "move_forward", ""], ["run", "move_forward", "sprint"], ["jump", "move_forward", "jump"], ["turn", "move_right", ""]]:
		_put()
		await settle(10)
		for key: String in act.slice(1):
			if key != "":
				Input.action_press(key)
		await create_timer(0.30 if act[0] == "jump" else 0.65).timeout
		for i in 3:
			look(Vector3(2.6, 1.3, -1.2), Vector3(0, 0.9, 0))
			await save("%s_%d" % [act[0], i])
			look(Vector3(0.7, 1.1, -2.6), Vector3(0, 0.8, 0))
			await save("%s_front_%d" % [act[0], i])
			await create_timer(0.09).timeout
		player.get_camera().make_current()
		await settle(3)
		await save("%s_view" % act[0])
		for key: String in act.slice(1):
			if key != "":
				Input.action_release(key)
		await create_timer(0.8).timeout
	for pitch: float in [-1.0, 0.7]: # looks down and up
		_put()
		player._pivot.rotation.x = pitch
		player.get_camera().make_current()
		await settle(30)
		await _aim()
		await save("pitch_%s" % ("down" if pitch < 0.0 else "up"))
		look(Vector3(2.7, 1.3, 0.3), Vector3(0, 1.05, -0.2))
		await save("pitch_%s_side" % ("down" if pitch < 0.0 else "up"))
		Engine.time_scale = 1.0
		await create_timer(0.8).timeout


## One attack, slowed down.
func _fight() -> void:
	if main.weapons.ranged(id):
		await _shoot()
		await _hit()
		return
	for from: String in ["side", "front", "view"]:
		clear()
		_put()
		var c: Creature = creatures.add_wild("thornmaw", "home", at + Vector3(-0.3, 0, -2.9), 1)
		c._until = 1e9
		c.set_process(false)
		await settle(10)
		look_at_point(c.middle())
		if from == "view":
			player.get_camera().make_current()
			main.hud.visible = true
		else:
			look(Vector3(3.1, 1.6, 0.9) if from == "side" else Vector3(2.3, 1.7, -2.6), Vector3(0, 1.0, -0.8))
		await settle(25)
		for turn in (1 if id == "spear" else 2):
			var time: float = player._model.ACTION_TIME[main.weapons.rules[id]["pose"]]
			main.weapons._rest = 0.0
			Engine.time_scale = 0.1
			main.weapons.attack(id)
			for i in 8:
				await create_timer(time * [0.12, 0.12, 0.10, 0.08, 0.08, 0.10, 0.14, 0.18][i]).timeout
				await save("fight_%s_%d_%d" % [from, turn, i])
			Engine.time_scale = 1.0
			await create_timer(0.25).timeout
	clear()


func _shoot() -> void:
	for place_of: Array in [["side", Vector3(2.3, 1.45, -1.5), Vector3(0, 1.1, -0.6)], ["view", Vector3.ZERO, Vector3.ZERO]]:
		_put()
		if place_of[0] == "view":
			player.get_camera().make_current()
			main.hud.visible = true
			player._pivot.rotation.x = -0.22
		else:
			look(place_of[1], place_of[2])
		await settle(30)
		main.weapons._rest = 0.0
		Engine.time_scale = 0.06
		main.weapons.attack(id)
		await create_timer(0.118).timeout
		for i in 9:
			await save("shot_%s_%d" % [place_of[0], i])
			await create_timer([0.012, 0.014, 0.02, 0.03, 0.05, 0.08, 0.12, 0.2, 0.1][i]).timeout
		Engine.time_scale = 1.0
		await create_timer(1.0).timeout


## What happens where it hits: a creature and the ground.
func _hit() -> void:
	for what: String in ["creature", "ground"]:
		_put()
		var target := player.global_position + Vector3(0.2, 0.0, -4.5)
		if what == "creature":
			var c: Creature = creatures.add_wild("thornmaw", "home", target, 1)
			c._until = 1e9
			c.set_process(false)
			await settle(10)
			target = c.middle()
		look(Vector3(3.6, 1.7, 0.2), Vector3(0, 0.8, -2.4))
		await settle(20)
		look_at_point(target)
		await settle(5)
		main.weapons._rest = 0.0
		Engine.time_scale = 0.06
		main.weapons.attack(id)
		await until(func() -> bool: return main.weapons.flying() > 0, 1.0)
		for i in 6:
			await save("hit_%s_%d" % [what, i])
			await create_timer([0.05, 0.03, 0.03, 0.05, 0.08, 0.1][i]).timeout
		Engine.time_scale = 1.0
		await create_timer(0.6).timeout
		clear()


func _night() -> void:
	main.atmosphere.time_of_day = 23.0
	await settle(40)
	look(Vector3(1.4, 1.35, -1.8), Vector3(0, 0.95, 0))
	await save("night_body")
	look_near(Vector3(0.60, 0.25, -0.60), 0.08)
	await save("night_close")
	player.get_camera().make_current()
	main.hud.visible = true
	await settle(20)
	await save("night_view")
	main.hud.visible = false
	if not main.weapons.ranged(id):
		look_along(Vector3(1.5 if id != "spear" else 2.6, 0.0, 0.0), 0.30)
		await save("night_side")
		return
	look(Vector3(2.3, 1.45, -1.5), Vector3(0, 1.1, -0.6))
	await settle(5)
	main.weapons._rest = 0.0
	Engine.time_scale = 0.06
	main.weapons.attack(id)
	await create_timer(0.128).timeout
	for i in 3:
		await save("night_shot_%d" % i)
		await create_timer(0.02).timeout


## Without ammunition, and with it again.
func _empty() -> void:
	if not main.weapons.ranged(id):
		return
	building.inventory["bolt"] = 0
	building.inventory_changed.emit()
	await create_timer(1.2).timeout
	look_near(Vector3(0.62, 0.22, -0.55), 0.08)
	await save("empty_none")
	building.inventory["bolt"] = 37
	building.inventory_changed.emit()
	await create_timer(1.2).timeout
	look_near(Vector3(0.62, 0.22, -0.55), 0.08)
	await save("empty_full")


func _pages() -> void:
	rich()
	building.inventory.merge({ "blade": 1, "spear": 1, "bolt": 37, id: 1 }, true)
	building.inventory_changed.emit()
	main.hud.visible = true
	player.get_camera().make_current()
	await settle(30)
	await save("hotbar")
	main.hud.open_inventory()
	main.hud._bag.show_group("gear")
	main.hud._bag.choose(id)
	await settle(40)
	await save("inventory")
	main.hud.close_inventory()
	await create_timer(0.6).timeout
	building.inventory[id] = 0
	building.inventory_changed.emit()
	main.hud.open_craft_menu()
	await settle(40)
	var row: Control = null
	for label: Label in main.hud.find_children("*", "Label", true, false):
		if label.is_visible_in_tree() and label.text == String(building.item(id)["name"]):
			row = label
	for scroll: ScrollContainer in main.hud.find_children("*", "ScrollContainer", true, false):
		if row and scroll.is_visible_in_tree() and scroll.is_ancestor_of(row):
			scroll.scroll_vertical = int(row.global_position.y - scroll.global_position.y) - 90
	await settle(10)
	await save("workbench")
	if options.has("scales"): # the same pages with small and large letters
		var gfx: Node = load("res://scripts/core/gfx.gd").instance
		for percent: int in [70, 140]:
			gfx.set_value("ui_scale", percent / 100.0)
			await settle(20)
			await save("workbench_%d" % percent)
			main.hud.close_craft_menu()
			building.inventory[id] = 1
			building.inventory_changed.emit()
			main.hud.open_inventory()
			main.hud._bag.show_group("gear")
			main.hud._bag.choose(id)
			await settle(40)
			await save("inventory_%d" % percent)
			main.hud.close_inventory()
			await create_timer(0.6).timeout
			building.inventory[id] = 0
			building.inventory_changed.emit()
			main.hud.open_craft_menu()
			await settle(40)
		gfx.set_value("ui_scale", 1.0)
	main.hud.close_craft_menu()
	building.inventory[id] = 1
	building.inventory_changed.emit()


## Milliseconds of a picture: with empty hands, with the weapon in the hand, and while it is used all the time.
func _speed() -> void:
	player.get_camera().make_current()
	main.hud.visible = true
	for what: String in ["empty hand", "held", "used"]:
		building.inventory["bolt"] = 9999
		building.select(-1)
		if what != "empty hand":
			building.select(2)
		await create_timer(1.0).timeout
		var times: Array[float] = []
		var from := Time.get_ticks_usec()
		var end := from + 6_000_000
		while from < end:
			if what == "used" and main.weapons._rest <= 0.0:
				player.stamina = 100.0
				main.weapons.attack(id)
			await process_frame
			var now := Time.get_ticks_usec()
			times.append((now - from) / 1000.0)
			from = now
		times.sort()
		var sum := 0.0
		for t in times:
			sum += t
		print("INFO %s %s: %.2f ms (%.1f fps), middle %.2f ms, slowest hundredth %.2f ms, %d draw calls" % [id, what, sum / times.size(), 1000.0 * times.size() / sum, times[times.size() / 2], times[int(times.size() * 0.99)],
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])


## In deep water, and in rain, storm and at sunset.
func _wet() -> void:
	if building.selected != 2:
		building.select(2)
	var lake := Vector3.INF
	var most := 2.0
	var land: Node3D = main.world.land
	for x in range(-150, 151, 3):
		for z in range(-150, 151, 3):
			var level: float = land.surface_at(x, z)
			if level > -5.0 and level < 5.0 and level - land.height_at(x, z) > most:
				most = level - land.height_at(x, z)
				lake = Vector3(x, level, z)
	if lake != Vector3.INF:
		player.global_position = lake + Vector3.UP * 0.3
		player.velocity = Vector3.ZERO
		await create_timer(1.5).timeout
		Input.action_press("move_forward")
		await create_timer(1.0).timeout
		look(Vector3(2.4, 1.2, -0.4), Vector3(0, 0.9, -0.2))
		await settle(3)
		await save("swim_side")
		look(Vector3(1.0, 1.6, -2.4), Vector3(0, 0.9, 0))
		await settle(3)
		await save("swim_front")
		for i in 8:
			await create_timer(0.17).timeout
			look(Vector3(1.9, 1.7, -1.9), Vector3(0, 1.0, -0.3))
			await settle(1)
			await save("stroke_%d" % i)
		Input.action_press("descend")
		await create_timer(1.2).timeout
		Input.action_release("descend")
		look(Vector3(2.0, 1.0, -1.6), Vector3(0, 0.9, -0.2))
		await settle(3)
		await save("dive_side")
		player.get_camera().make_current()
		player.play_action("stab")
		await create_timer(0.25).timeout
		await save("dive_play")
		Input.action_release("move_forward")
	_put()
	building.select(2)


func _skies() -> void:
	for what: Array in [["sunset", 18.6, ""], ["rain", 13.0, "rain"], ["storm", 13.0, "storm"], ["fog", 8.0, "fog"]]:
		main.atmosphere.time_of_day = what[1]
		if what[2] != "" and main.sky:
			main.sky.hold(what[2])
		await create_timer(2.0).timeout
		look(Vector3(1.4, 1.35, -1.8), Vector3(0, 0.95, 0))
		await save("sky_" + what[0])
