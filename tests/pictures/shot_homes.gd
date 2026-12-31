extends "res://tests/support/creature_test.gd"
## Pictures of the Homes page and of the display in Cozy. -- --out=C:/folder

const Homes = preload("res://scripts/saves/homes.gd")
const Modes = preload("res://scripts/saves/modes.gd")
const Gfx = preload("res://scripts/core/gfx.gd")
const Houses = preload("res://tests/support/houses.gd")

var out := ""


func prepare() -> void:
	for folder: String in [Homes.ROOMS, Homes.DELETED]:
		for name in DirAccess.get_directories_at(Save.folder.path_join(folder)) if DirAccess.dir_exists_absolute(Save.folder.path_join(folder)) else PackedStringArray():
			for file in DirAccess.get_files_at(Save.folder.path_join(folder).path_join(name)):
				DirAccess.remove_absolute(Save.folder.path_join(folder).path_join(name).path_join(file))
			DirAccess.remove_absolute(Save.folder.path_join(folder).path_join(name))


func _run() -> void:
	out = options.get("out", "")
	var saver: Node = main.save_game
	main.hud._set_help(false)
	building.inventory = { "wood": 900, "stone": 900, "crystal": 90, "berry": 12 }
	var plot: Transform3D = await Houses.clear_plot(building, Vector3(0, 0, 2.1), 3.0)
	await Houses.build(building, plot, "stone", Houses.tower_house())
	place(Vector3(6, 1, 12))
	player._pivot.rotation = Vector3(-0.1, 0.55, 0)
	# Four homes with pictures of different hours.
	var names := ["Rosewood Bay", "घर on the hill", "WWWWWWWWWWWWWWWWWWWWWWWWWWWW", "Trying things"]
	for i in names.size():
		main.atmosphere.time_of_day = [16.6, 21.5, 6.2, 12.0][i]
		player._pivot.rotation.y = 0.55 + i * 1.4
		await create_timer(0.6).timeout
		saver._picture_age = 1e9
		saver.save()
		await create_timer(0.3).timeout
		if i > 0:
			Homes.copy(Save.folder, Homes.FIRST)
			var id := "home_%d" % (i + 1)
			Homes.keep_about(Save.folder, id, { "name": names[i], "mode": ["", "cozy", "hard", "standard"][i], "day": i * i * 37 + 1, "level": 4 * i, "played": [0, 7300, 400000, 40][i] })
	DirAccess.remove_absolute(Save.folder.path_join("homes/home_4").path_join(Homes.PICTURE))
	saver.rename_home(Homes.FIRST, names[0])
	saver.about["played"] = 5400.0
	main.atmosphere.time_of_day = 16.6
	player._pivot.rotation.y = 0.55
	await create_timer(0.5).timeout
	main.hud.open_menu()
	await create_timer(0.4).timeout
	await _shoot("menu")
	var menu: Control = main.hud._menu
	menu._nav[menu.HOMES].pressed.emit()
	await _shoot("list")
	var page: Control = menu._homes
	page._toggle("home_2")
	await _shoot("options")
	page._begin("rename")
	await _shoot("rename")
	page._begin("delete")
	await _shoot("delete")
	page._start_new()
	page._new_mode = "cozy"
	await _shoot("new")
	page.open()
	for size: float in [0.7, 1.4]:
		Gfx.instance.set_value("ui_scale", size)
		await _shoot("list_%d" % roundi(size * 100))
	page._toggle(Homes.FIRST)
	page._begin("delete")
	await _shoot("delete_here_140")
	root.size = Vector2i(1024, 576)
	page.open()
	page._toggle("home_3")
	await _shoot("options_1024")
	root.size = Vector2i(1280, 720)
	Gfx.instance.set_value("ui_scale", 1.0)
	menu.back()
	menu.back()
	main.hud.close_menu()
	await create_timer(0.5).timeout
	saver.set_mode(Homes.FIRST, "cozy")
	await create_timer(0.8).timeout
	await _shoot("play_cozy")
	saver.set_mode(Homes.FIRST, "standard")
	main.survival.hunger = 60.0
	await create_timer(0.8).timeout
	await _shoot("play_standard")


func _shoot(file: String) -> void:
	await create_timer(0.35).timeout
	await process_frame
	root.get_texture().get_image().save_png(out.path_join(file + ".png"))
