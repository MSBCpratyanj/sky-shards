extends SceneTree
## Pictures of the display in play, the inventory, the build menu and the pause menu.
## tools\run_hidden.ps1 -GodotArgs "--script res://tests/pictures/shot_hud.gd -- --out=C:/folder [--only=play,build]"

const Controls = preload("res://scripts/core/controls.gd")
const Gfx = preload("res://scripts/core/gfx.gd")
const THINGS := { "wood": 132, "stone": 87, "crystal": 41, "berry": 14, "hide": 12, "fiber": 26, "honey": 6, "meat": 8, "chitin": 9, "balm": 2, "repair_kit": 1,
	"cargo_bags": 1, "blade": 1, "seedling": 3, "ration": 4, "tonic": 2 }

var out := ""
var only := ""
var main: Node


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=")
	create_timer(80.0).timeout.connect(quit.bind(2))
	Controls.forced = true
	await process_frame
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	main.atmosphere.time_of_day = 10.0
	await _settle(60)
	main.hud._set_help(false)
	for id: String in THINGS:
		main.building.inventory[id] = THINGS[id]
	main.building.inventory_changed.emit()
	main.player._pivot.rotation = Vector3(-0.2, 0.5, 0)
	if main.hud.has_method("open_inventory"):
		main.player._breath = 1e9
		main.player.stamina = 58.0
		main.player.stamina_changed.emit(58.0, false)
		main.building.assign(6, "berry")
		main.building.assign(7, "blade")
	await _settle(20)
	await create_timer(5.6).timeout # until what came in is no longer shown
	await _save("play")
	if main.hud.has_method("open_inventory"):
		main.building.select(6)
		await _settle(20)
		await _save("food_in_hand")
		main.building.select(-1)
		main.building.inventory["wood"] += 3
		main.building.inventory_changed.emit()
		await _settle(20)
		await _save("picked_up")
		main.creatures.gear.append({ "uid": "a", "species": "mossback", "tier": 1, "wear": 80.0 })
		main.hud.open_inventory()
		main.hud._bag.choose("berry")
		await _settle(25)
		await _save("inventory")
		main.hud._bag.show_group("gear")
		main.hud._bag.choose("blade")
		await _settle(10)
		await _save("inventory_gear")
		main.hud._bag.show_group("all")
		main.hud._bag.choose("saddle mossback 1")
		await _settle(10)
		await _save("inventory_saddle")
		main.hud.close_inventory()
		for size: float in [0.7, 1.4]:
			Gfx.instance.set_value("ui_scale", size)
			main.building.select(0)
			await _settle(30)
			await _save("size_%d" % roundi(size * 100.0))
			if size > 1.0:
				main.hud._set_help(true)
				await _settle(20)
				await _save("help_%d" % roundi(size * 100.0))
				main.hud._set_help(false)
				await _settle(20)
		Gfx.instance.set_value("ui_scale", 1.0)
		var camera := Camera3D.new() # from the front
		root.add_child(camera)
		for id: String in ["berry", "honey", "ration", "tonic", "blade"]:
			main.building.assign(6, id)
			main.building.select(6)
			await _settle(12)
			var hand: Node3D = main.player._model._tool
			camera.look_at_from_position(hand.global_position + Vector3(0.2, 0.18, 0.55).rotated(Vector3.UP, main.player._model.global_rotation.y + PI), hand.global_position)
			camera.make_current()
			await _settle(3)
			await _save("hand_" + id)
		main.player.get_camera().make_current()
		Gfx.instance.set_value("hud_less", true)
		main.building.select(-1)
		main.player.stamina = 100.0
		main.player.stamina_changed.emit(100.0, false)
		await _settle(200)
		await _save("less")
		Gfx.instance.set_value("hud_less", false)
	main.hud.open_build_menu()
	await _settle(40)
	await _save("build")
	main.hud.close_build_menu()
	main.hud.open_menu()
	await _settle(40)
	await _save("pause")
	for page: String in ["graphics", "controls"]:
		main.hud._menu._show_page(page, false)
		await _settle(25)
		await _save(page)
	quit()


func _settle(frames: int) -> void:
	for i in frames:
		await process_frame


func _save(file: String) -> void:
	if only != "" and not file in only.split(","):
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(file + ".png"))
	print("saved ", file)
	if only != "" and file == only.split(",")[-1]:
		quit()
