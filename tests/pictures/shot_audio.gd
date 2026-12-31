extends "res://tests/support/creature_test.gd"
## Pictures of the Audio page of the pause menu at three sizes of the window. The size of the display does
## not matter for it: pages keep their size, see _fit() in hud.gd. -- --out=C:/folder


func _run() -> void:
	var out: String = options.get("out", "")
	main.atmosphere.time_of_day = 10.0
	var menu: Control = main.hud._menu
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(960, 540), Vector2i(1920, 1080)]:
		root.size = size
		await process_frame
		main.hud.open_menu()
		menu._show_page("audio", false)
		for i in 40:
			await process_frame
		root.get_texture().get_image().save_png(out.path_join("audio_%d.png" % size.x))
		main.hud.close_menu()
		for i in 20:
			await process_frame
	quit(0)
