extends SceneTree
## Loading time, fullscreen switch and saving/loading of the graphics settings.
## The player's own settings file is put back afterwards.

const Gfx = preload("res://scripts/core/gfx.gd")
var failed := 0


func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failed += 1


func _initialize() -> void:
	await process_frame
	var begin := Time.get_ticks_msec()
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await process_frame
	await process_frame
	print("INFO game built and first frames drawn in %.1f s" % ((Time.get_ticks_msec() - begin) / 1000.0))

	var had_file := FileAccess.file_exists(Gfx.SAVE_PATH)
	var old := FileAccess.get_file_as_bytes(Gfx.SAVE_PATH) if had_file else PackedByteArray()
	main.gfx.apply_preset("low")
	main.gfx.set_value("fov", 80.0)
	main.gfx.save()
	var fresh: Node = Gfx.new()
	fresh._load()
	check(fresh.preset == "low" and fresh.value("fov") == 80.0 and fresh.value("shadow_size") == 1024, "settings are saved and loaded")
	fresh.free()
	Gfx.instance = main.gfx
	if had_file:
		FileAccess.open(Gfx.SAVE_PATH, FileAccess.WRITE).store_buffer(old)
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Gfx.SAVE_PATH))

	main.gfx.set_value("fullscreen", true)
	await create_timer(0.7).timeout
	check(DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN, "fullscreen turns on")
	main.gfx.set_value("fullscreen", false)
	await create_timer(0.7).timeout
	check(DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_WINDOWED, "fullscreen turns off")
	print("Results: %d failed" % failed)
	quit(1 if failed > 0 else 0)
