extends "res://tests/support/creature_test.gd"
## Pictures of weapons, the end of a creature and what it leaves.
## tools\run_hidden.ps1 -GodotArgs "--script res://tests/pictures/shot_weapons.gd -- --out=C:/folder --show=hand,fight,shot,death,loot,pages [--only=species] [--time=10]"

const CELL := Vector2i(420, 420)

var out := ""
var camera: Camera3D
var at := Vector3.ZERO


func _run() -> void:
	out = options.get("out", "")
	main.atmosphere.time_of_day = float(options.get("time", "10.0"))
	main.hud._set_help(false)
	camera = Camera3D.new()
	camera.fov = 40.0
	camera.far = 900.0
	root.add_child(camera)
	at = _stage()
	for what: String in String(options.get("show", "hand,fight,shot,death,loot,pages")).split(","):
		await call("_" + what)
	quit(0)


## A place where nothing stands between the camera and what is shown.
func _stage() -> Vector3:
	var best := Vector3(0, 1, 6)
	var least := INF
	for x in range(-13, 14):
		for z in range(-13, 14):
			if Vector2(x, z).length() < 5.0:
				continue
			var hit: Dictionary = creatures._ray(Vector3(x, 25, z), Vector3(x, -5, z))
			if hit.is_empty() or hit["normal"].y < 0.97 or not creatures._room_at(hit["position"], 3.4):
				continue
			var spot: Vector3 = hit["position"]
			var bad := 0.0
			for away: float in [2.0, 4.0, 7.0]:
				var ground: Dictionary = creatures._ray(spot + Vector3(0, 14, away), spot + Vector3(0, -6, away))
				bad += 3.0 if ground.is_empty() else absf(ground["position"].y - spot.y) * 3.0
			if not creatures._ray(spot + Vector3.UP * 1.4, spot + Vector3(0, 2.5, 9)).is_empty():
				bad += 8.0
			if bad < least:
				least = bad
				best = spot
	for i in 5:
		main.world.cover_ground("photo%d" % i, Transform3D(Basis.IDENTITY, best + Vector3(0, 0, i * 1.7)), Vector2(2.2, 0.9))
	return best


## Each weapon in the hand.
func _hand() -> void:
	_put_player()
	var strip: Array[Image] = []
	for id: String in ["blade", "star_blade", "spear", "crossbow"]:
		_take(id)
		_look_from(Vector3(1.9, 1.35, -1.6))
		await _settle(40)
		strip.append(await _shot())
	_join(strip, "hand")


## One attack of each weapon on a creature, slowed down.
func _fight() -> void:
	for id: String in ["blade", "star_blade", "spear", "crossbow"]:
		clear()
		_put_player()
		_take(id)
		var c: Creature = creatures.add_wild("thornmaw", "home", at + Vector3(-0.4, 0, -2.9 if id != "crossbow" else -7.0), 1)
		c._until = 1e9
		c.set_process(false)
		look_at_point(c.middle())
		_look_from(Vector3(3.4, 1.7, 1.9) if id != "crossbow" else Vector3(2.6, 1.9, 2.9), Vector3(0, 1.0, -1.1))
		await _settle(30)
		look_at_point(c.middle())
		for turn in (2 if id == "blade" else 1):
			var strip: Array[Image] = []
			main.weapons._rest = 0.0
			Engine.time_scale = 0.12
			main.weapons.attack(id)
			for i in 8:
				await create_timer([0.05, 0.05, 0.04, 0.03, 0.03, 0.04, 0.06, 0.08][i]).timeout
				strip.append(await _shot())
			Engine.time_scale = 1.0
			await create_timer(0.6).timeout
			_join(strip, "fight_%s%s" % [id, turn if turn > 0 else ""])
	Engine.time_scale = 1.0


## As the player sees it, with the display.
func _view() -> void:
	clear()
	_put_player()
	main.hud.visible = true
	building.inventory.merge({ "bolt": 23 }, true)
	for id: String in ["blade", "crossbow"]:
		_take(id)
		var c: Creature = creatures.add_wild("ashstalker" if id == "blade" else "tempest_kite", "home", at + Vector3(0.4, 0, -2.6 if id == "blade" else -12.0), 1)
		c._until = 1e9
		if id == "crossbow":
			c.flying = true
			c.global_position.y += 3.5
		player.get_camera().make_current()
		for i in 20:
			look_at_point(c.middle())
			await process_frame
		Engine.time_scale = 0.12
		main.weapons._rest = 0.0
		main.weapons.attack(id)
		for i in 4:
			await create_timer([0.17, 0.04, 0.05, 0.05][i]).timeout
			await _save("view_%s_%d" % [id, i])
		Engine.time_scale = 1.0
		clear()
		await create_timer(0.5).timeout


## The light behind the blades, from behind as in play.
func _trail() -> void:
	clear()
	_put_player()
	for id: String in ["blade", "star_blade", "spear"]:
		_take(id)
		_look_from(Vector3(1.0, 1.9, 2.9), Vector3(0, 1.1, -1.5))
		await _settle(30)
		var strip: Array[Image] = []
		for side in 2:
			main.weapons._rest = 0.0
			Engine.time_scale = 0.05
			main.weapons.attack(id)
			var wait: float = main.weapons.rules[id]["wait"]
			for pause: float in [wait - 0.05, 0.04, 0.03, 0.05]:
				await create_timer(pause).timeout
				strip.append(await _shot())
			Engine.time_scale = 1.0
			await create_timer(0.7).timeout
		_join(strip, "trail_" + id)


func _put_player() -> void:
	main.hud.visible = false
	place(at + Vector3(0, 0.1, 0))
	player._pivot.rotation = Vector3(-0.1, 0, 0)


func _take(id: String) -> void:
	building.inventory[id] = 1
	building.inventory["bolt"] = 50
	building.inventory_changed.emit()
	building.assign(4, id)
	building.select(4)


func _look_from(from: Vector3, to := Vector3(0, 1.0, 0)) -> void:
	camera.global_position = player.global_position + from
	camera.look_at(player.global_position + to)
	camera.make_current()


func _death() -> void:
	main.hud.visible = false
	player.global_position = at + Vector3(0, 0.1, 12)
	for id: String in kinds():
		clear()
		var info := Species.get_info(id)
		var flies: bool = id in ["tempest_kite", "wyrmcoil", "petalfin"]
		var c: Creature = creatures.add_wild(id, "home", at, 2)
		c._yaw = 1.1
		c._until = 1e9
		var big := maxf(float(info["size"][1]), float(info["size"][0]) * 2.4)
		await _settle(20)
		if flies:
			c.flying = true
			c.global_position = at + Vector3.UP * 2.6
			c.aloft = 1.0
		camera.global_position = at + Vector3(0, big * 0.75 + 0.8, 2.2 + big * 2.1)
		camera.look_at(at + Vector3.UP * big * (0.42 if not flies else 0.7))
		camera.make_current()
		await _settle(8)
		var strip: Array[Image] = [await _shot()]
		creatures.loot.collect_all()
		c.r.health = 1.0 # past the weak moment
		c.hurt(10.0, at + Vector3(-1.5, 0, 1.5), player)
		for pause: float in [0.25, 0.3, 0.45, 0.75, 0.35, 0.4, 0.55]:
			await create_timer(pause).timeout
			strip.append(await _shot())
		_join(strip, "death_" + id)


## Every kind of thing that lies there, and what one creature leaves.
func _loot() -> void:
	clear()
	main.hud.visible = false
	player.global_position = at + Vector3(0, 0.1, 9)
	var ids := ["wood", "stone", "crystal", "fiber", "hide", "chitin", "meat", "honey", "seedling"]
	var spots: Array[Node3D] = []
	for i in ids.size():
		var spot := Node3D.new()
		root.add_child(spot)
		spot.global_position = at + Vector3(-2.4 + i * 0.6, 0.3, 0.7 * (i % 2))
		spots.append(spot)
		creatures.loot.drop({ ids[i]: 1 }, spot, 0.0)
	camera.global_position = at + Vector3(0, 2.3, 4.4)
	camera.look_at(at + Vector3(0, 0.4, 0))
	camera.make_current()
	await create_timer(1.4).timeout
	await _save("loot_kinds")
	creatures.loot.collect_all()
	for spot in spots:
		spot.queue_free()
	_put_player()
	main.hud.visible = true
	_take("blade")
	var c: Creature = creatures.add_wild("stormshell", "home", at + Vector3(0.9, 0, -4.6), 2)
	c._until = 1e9
	await _settle(20)
	c.hurt(1e6, player.global_position, player)
	player.get_camera().make_current()
	await create_timer(2.05).timeout
	await _save("loot_melting")
	await create_timer(1.6).timeout
	camera.global_position = player.global_position + Vector3(2.4, 2.1, 0.2)
	camera.look_at(at + Vector3(0.9, 0.2, -4.6))
	camera.make_current()
	main.hud.visible = false
	await _settle(3)
	await _save("loot_lying")


## Workbench and inventory with the new things.
func _pages() -> void:
	clear()
	_put_player()
	main.hud.visible = true
	rich()
	building.inventory.merge({ "blade": 1, "star_blade": 1, "spear": 1, "crossbow": 1, "bolt": 37 }, true)
	building.inventory_changed.emit()
	player.get_camera().make_current()
	main.hud.open_craft_menu()
	await _settle(40)
	await _save("workbench")
	for child in main.hud.find_children("*", "ScrollContainer", true, false):
		if child.is_visible_in_tree():
			child.scroll_vertical = 420
	await _settle(10)
	await _save("workbench_lower")
	main.hud.close_craft_menu()
	await create_timer(0.6).timeout
	main.hud.open_inventory()
	main.hud._bag.show_group("gear")
	main.hud._bag.choose("crossbow")
	await _settle(40)
	await _save("inventory")


## The middle of the picture as a square.
func _shot() -> Image:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var side := mini(image.get_width(), image.get_height())
	image = image.get_region(Rect2i((image.get_width() - side) / 2, (image.get_height() - side) / 2, side, side))
	image.resize(CELL.x, CELL.y, Image.INTERPOLATE_LANCZOS)
	image.convert(Image.FORMAT_RGB8)
	return image


func _join(strip: Array[Image], file: String) -> void:
	var columns := mini(strip.size(), 4)
	var whole := Image.create(columns * CELL.x, ceili(float(strip.size()) / columns) * CELL.y, false, Image.FORMAT_RGB8)
	for i in strip.size():
		whole.blit_rect(strip[i], Rect2i(Vector2i.ZERO, CELL), Vector2i(i % columns, i / columns) * CELL)
	whole.save_png(out.path_join(file + ".png"))
	print("saved ", file)


func _settle(frames: int) -> void:
	for i in frames:
		await process_frame


func _save(file: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(file + ".png"))
	print("saved ", file)
