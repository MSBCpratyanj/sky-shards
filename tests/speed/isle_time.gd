extends SceneTree
## How long a picture takes on an isle of the outer sky, as the player sees it, on the medium preset. Needs a window:
## tools\run_hidden.ps1 -GodotArgs "--disable-vsync --script res://tests/speed/isle_time.gd -- --isles=bones --cams=a:4,13,140:4,16,0"
## `cams` as in shot_islands.gd; one whose name begins with "home" stands on the home island, to compare. One line per
## place: quickest tenth, middle and slowest tenth of 150 frames, and the graphics card alone. Other programs that draw
## at the same time falsify it.

const Save = preload("res://scripts/saves/save_game.gd")


func _initialize() -> void:
	var options := {}
	for arg in OS.get_cmdline_user_args():
		var pair := arg.trim_prefix("--").split("=", true, 1)
		options[pair[0]] = pair[1] if pair.size() > 1 else ""
	create_timer(100.0).timeout.connect(quit.bind(2))
	Save.folder = "user://isle_time"
	Save.forced = false
	await process_frame
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	main.gfx.apply_preset(options.get("preset", "medium"))
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	for i in 20:
		await process_frame
	main.atmosphere.day_minutes = 0.0
	main.atmosphere.time_of_day = float(options.get("time", "10"))
	var id: String = options["isles"]
	var isle: Node3D = main.discovery.island(id)
	var begin := Time.get_ticks_msec()
	isle.land.finish()
	print("INFO %s finished in %d ms at once" % [id, Time.get_ticks_msec() - begin])
	var camera := Camera3D.new()
	camera.fov = 70.0
	camera.far = 3000.0
	root.add_child(camera)
	camera.make_current()
	main.player.process_mode = Node.PROCESS_MODE_DISABLED
	for text: String in options["cams"].split(";"):
		var part := text.split(":")
		var island: Node3D = main.world if part[0].begins_with("home") else isle
		var p := part[1].split_floats(",")
		var q := part[2].split_floats(",")
		var from := island.to_global(Vector3(p[0], p[1], p[2]))
		camera.look_at_from_position(from, island.to_global(Vector3(q[0], q[1], q[2])))
		main.player.global_position = from + Vector3.DOWN * 1.6
		for i in 70:
			await process_frame
		var whole: Array[float] = []
		var card: Array[float] = []
		var last := Time.get_ticks_usec()
		for i in 150:
			await process_frame
			var now := Time.get_ticks_usec()
			whole.append((now - last) / 1000.0)
			last = now
			card.append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
		whole.sort()
		card.sort()
		print("TIME %-8s %-10s frame %5.1f / %5.1f / %5.1f ms, card %5.1f / %5.1f ms, %d draws, %dk triangles" % [id, part[0], whole[15], whole[75], whole[135], card[15], card[75], RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000])
	quit()
