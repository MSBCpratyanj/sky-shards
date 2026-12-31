extends SceneTree
## Frames per second (best and worst of four rounds) on isles of the outer sky (and, to compare, on the islands around home), medium preset, vsync off.
## tools\run_hidden.ps1 -GodotArgs "--disable-vsync --script res://tests/speed/bench_isles.gd -- --isles=coral --only=coral"
## Looks from the landing along the first road, then from the places in --cams=name:x,y,z:x,y,z;... (on the isle, metres),
## or without it from every place towards the middle. --with=grove also measures an island of home, --without=grass,flora,
## blossom_tree the first look without these. Creatures and the interface are there, as in play.

const Save = preload("res://scripts/saves/save_game.gd")
var options := {}


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		var pair := arg.trim_prefix("--").split("=", true, 1)
		options[pair[0]] = pair[1] if pair.size() > 1 else ""
	create_timer(172.0).timeout.connect(quit.bind(2))
	Save.folder = "user://bench_isles"
	Save.forced = false
	await process_frame
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	main.gfx.apply_preset(options.get("preset", "medium"))
	main.atmosphere.day_minutes = 0.0
	main.atmosphere.time_of_day = float(options.get("time", "10"))
	print("INFO %s | %s" % [RenderingServer.get_current_rendering_method(), RenderingServer.get_video_adapter_name()])
	await create_timer(1.0).timeout
	var isle: Node3D = main.discovery.island(options["only"])
	isle.land.finish()
	main.player.process_mode = Node.PROCESS_MODE_DISABLED
	main.player.visible = false
	var camera := Camera3D.new()
	camera.fov = 72.0
	camera.far = 3000.0
	root.add_child(camera)
	camera.make_current()
	var views := {}
	if options.has("cams"):
		for text: String in options["cams"].split(";"):
			var part := text.split(":")
			var p := part[1].split_floats(",")
			var q := part[2].split_floats(",")
			views[part[0]] = [Vector3(p[0], p[1], p[2]), Vector3(q[0], q[1], q[2])]
	else:
		for name_: String in isle.land.meta["places"]:
			var at: Vector3 = isle.place(name_)
			at.y = maxf(at.y, isle.height_at(at.x, at.z)) + 2.4
			views[name_] = [at, Vector3(0, at.y, 0) if Vector2(at.x, at.z).length() > 20.0 else Vector3(0, at.y, -60)]
	if options.has("with"): # the same minute on another island, to compare: other programs may be running
		var other: Node3D = main.discovery.island(options["with"])
		other.land.finish()
		for name_: String in ["glade", "mere", "pool", "landing"]:
			if other.land.meta["places"].has(name_):
				var at: Vector3 = other.place(name_)
				at.y = maxf(at.y, other.height_at(at.x, at.z)) + 2.4
				views[options["with"] + " " + name_] = [isle.to_local(other.to_global(at)), isle.to_local(other.to_global(Vector3(0, at.y, 0)))]
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	var results := {}
	for round_ in 5: # again and again, because other programs may disturb; the first round is slower: shaders are made
		for name_: String in views:
			camera.look_at_from_position(isle.to_global(views[name_][0]), isle.to_global(views[name_][1]))
			main.player.global_position = isle.to_global(views[name_][0])
			await create_timer(2.0 if round_ == 0 else 0.8).timeout
			var times: Array[float] = []
			var last := Time.get_ticks_usec()
			var begin := last
			var chip := 0.0
			while last - begin < 1800000:
				await process_frame
				var now := Time.get_ticks_usec()
				times.append((now - last) / 1000.0)
				last = now
				chip += RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())
			times.sort()
			var total := 0.0
			for t in times:
				total += t
			if round_ > 0:
				results.get_or_add(name_, []).append([1000.0 * times.size() / total, 1000.0 / times[int(times.size() * 0.99)], chip / times.size(),
						Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000])
	for name_: String in results:
		var rounds: Array = results[name_]
		rounds.sort_custom(func(one: Array, two: Array) -> bool: return one[0] > two[0])
		print("BENCH %-14s best %5.1f fps, 1%% low %5.1f, gpu %5.2f ms | worst %5.1f fps | draws %d | tris %dk" % [name_, rounds[0][0], rounds[0][1], rounds[0][2], rounds[-1][0], rounds[0][3], rounds[0][4]])
	if options.has("without"): # what each kind of thing costs: the first look again without it
		var first: String = views.keys()[0]
		camera.look_at_from_position(isle.to_global(views[first][0]), isle.to_global(views[first][1]))
		main.player.global_position = isle.to_global(views[first][0])
		await create_timer(1.5).timeout
		var kinds: Dictionary = load("res://scripts/biomes/biomes.gd").kinds(isle.info["biome"], main.world)
		for part: String in ("nothing," + options["without"] + ",nothing").split(","):
			var hidden: Array[Node3D] = []
			if part == "grass":
				hidden.append(isle.land.grass)
			elif part == "flora":
				hidden.append(isle.land.flora)
			elif kinds.has(part):
				var meshes := []
				for variant: Dictionary in kinds[part][2]:
					for version: String in ["near", "far", "distant", "mass"]:
						meshes.append(variant.get(version))
				for node: MultiMeshInstance3D in isle.land.field.find_children("*", "MultiMeshInstance3D", true, false):
					if node.multimesh.mesh in meshes and node.visible:
						hidden.append(node)
			for node in hidden:
				node.visible = false
			await create_timer(0.6).timeout
			var chip := 0.0
			for i in 90:
				await process_frame
				chip += RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()) / 90.0
			print("BENCH without %-18s gpu %5.2f ms | draws %d | tris %dk" % [part, chip, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000])
			for node in hidden:
				node.visible = true
	quit()
