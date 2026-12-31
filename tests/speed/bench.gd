extends SceneTree
## Benchmark: several settings in one launch, about 5.5 s each, vsync off.
## godot --path . --disable-vsync --script res://tests/speed/bench.gd -- --bench
##     "--runs=medium;medium,render_scale=0.85;high;medium" --out=C:/folder
## Each run is a preset, then optional key=value changes. Repeat the first run at the
## end to see how much the computer itself drifted. --out saves one picture per run.
## --creatures measures each run without and then with every creature in front of the camera.
## --islands docks every island first. --village puts five houses in front of the camera first.

const Species = preload("res://scripts/creatures/species.gd")
const Record = preload("res://scripts/creatures/record.gd")
const Houses = preload("res://tests/support/houses.gd")

const WARMUP := 1.5
const MEASURE := 4.0


func _initialize() -> void:
	var out := ""
	var runs := PackedStringArray(["medium"])
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg.begins_with("--runs="):
			runs = arg.trim_prefix("--runs=").split(";")
	await process_frame
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	print("%s | %s" % [RenderingServer.get_current_rendering_method(), RenderingServer.get_video_adapter_name()])
	await create_timer(2.0).timeout
	if "--islands" in OS.get_cmdline_user_args():
		for i in main.world.sky_islands.size():
			var island: Node3D = main.world.sky_islands[i]
			island.global_transform = main.anchor.dock_place(island, -PI * 0.5 + (i - 0.5) * 1.1)
			island.dock(true)
		main.player.position = Vector3(0, 3, -14) # both in view, with their grass
		main.player._pivot.rotation = Vector3(-0.15, 0, 0)
		await create_timer(4.0).timeout
	if "--village" in OS.get_cmdline_user_args():
		await _build_village(main)

	if "--places" in OS.get_cmdline_user_args(): # the large home from different sides
		main.gfx.apply_preset(runs[0])
		main.creatures.spawning = false
		for place: Array in [["start", 0, 6, 0.0], ["meadow, looking north", 4, 40, 0.0], ["forest", -78, -40, 0.6], ["lake", 48, 8, -1.6], ["ridge, looking south", 0, -78, PI], ["shore", 60, 120, 0.6]]:
			main.player.global_position = Vector3(place[1], main.world.ground_height(place[1], place[2]) + 0.3, place[2])
			main.player._pivot.rotation = Vector3(-0.1, place[3], 0)
			await create_timer(2.5).timeout
			await _measure("%s: %s" % [runs[0], place[0]])
			if out != "":
				root.get_texture().get_image().save_png(out.path_join("place_%s.png" % String(place[0]).get_slice(",", 0)))
		quit()
		return
	for i in runs.size():
		var parts := runs[i].split(",")
		main.gfx.apply_preset(parts[0])
		for change in parts.slice(1):
			var pair := change.split("=")
			var parsed: Variant = str_to_var(pair[1])
			main.gfx.set_value(pair[0], pair[1] if parsed == null else parsed) # plain text such as aa=off
		await create_timer(WARMUP).timeout
		if "--creatures" in OS.get_cmdline_user_args():
			await _with_creatures(main, runs[i])
			continue
		await _measure(runs[i])
		if out != "":
			root.get_texture().get_image().save_png(out.path_join("%d_%s.png" % [i, parts[0]]))
	quit()


## Without creatures, then with twelve grown up ones with saddles close by, then without again.
func _with_creatures(main: Node, label: String) -> void:
	var group: Node3D = main.creatures
	group.spawning = false
	main.player._pivot.rotation = Vector3(-0.2, 0, 0)
	for creature: Node3D in group.all:
		creature.queue_free()
	group.all.clear()
	await _measure("%s without" % label)
	var ids := Species.order().filter(func(id: String) -> bool: return Species.has_model(id))
	for i in 12:
		var record: Record = Record.make(ids[i * ids.size() / 12], "b%d" % i, group._rng, 3)
		record.tamed = true
		record.task = "stay"
		record.saddle = { "uid": "s%d" % i, "species": record.species, "tier": 2, "wear": 100.0 }
		var at: Vector3 = main.player.global_position + Vector3(i % 4 * 3.4 - 5.0, 1.0, -4.0 - i / 4 * 3.6)
		var creature: Node3D = group._add(record, at)
		var ground: Vector3 = creature.ground(at, 6.0, 8.0)
		if ground.is_finite():
			creature.global_position = ground
	await create_timer(1.0).timeout
	await _measure("%s with 12 creatures" % label)
	for creature: Node3D in group.all:
		creature.queue_free()
	group.all.clear()
	await create_timer(0.5).timeout
	await _measure("%s without" % label)


func _build_village(main: Node) -> void:
	var building: Node3D = main.building
	building.inventory = { "wood": 9999, "stone": 9999, "crystal": 9999 }
	var count := 0
	for spot: Array in [[Vector3(-7, 0, -8), "stone", true], [Vector3(1, 0, -9), "wood", false], [Vector3(9, 0, -7), "stone", true], [Vector3(-12, 0, 0), "wood", true], [Vector3(10, 0, 1.5), "wood", false]]:
		var plot: Transform3D = await Houses.clear_plot(building, spot[0], 3.0)
		plot.origin.y += 0.6
		var house: Dictionary = await Houses.build(building, plot, spot[1], Houses.tower_house() if spot[2] else Houses.cottage())
		count += house["count"]
	main.player._pivot.rotation = Vector3(-0.12, 0, 0)
	var longest := 0
	for i in 20: # what one more part costs with a whole village standing
		var begin := Time.get_ticks_usec()
		building._dress(building.buildings[0])
		building.find_spec("wall", "wood", building._cast_ray())
		longest = maxi(longest, Time.get_ticks_usec() - begin)
	print("village: %d parts | snapping and dressing take at most %.2f ms" % [count, longest / 1000.0])


func _measure(label: String) -> void:
	var times: Array[float] = []
	var begin := Time.get_ticks_usec()
	var last := begin
	while last - begin < MEASURE * 1e6:
		await process_frame
		var now := Time.get_ticks_usec()
		times.append((now - last) / 1000.0)
		last = now
	times.sort()
	var total := 0.0
	for t in times:
		total += t
	print("BENCH %-52s avg %5.1f fps | 1%% low %5.1f | 3D scale %.2f | draws %d | tris %dk | vram %d MB" % [label,
			1000.0 * times.size() / total, 1000.0 / times[int(times.size() * 0.99)], root.scaling_3d_scale,
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000,
			Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576])
