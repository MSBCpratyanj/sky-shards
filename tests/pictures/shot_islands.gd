extends SceneTree
## Pictures of the large islands, docked at a headland and complete.
## godot --path . --script res://tests/pictures/shot_islands.gd -- --only=grove --out=C:/dir --time=10 --preset=medium
## Views: over (from above), front, one at the eye of a player on each road and each place, and the caves of Hollow.
## --well shows it restored. --views=a,b takes only some; --cams=name:x,y,z:x,y,z;... are own ones (on the island, metres).

const Save = preload("res://scripts/saves/save_game.gd")
var options := {}


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		var pair := arg.trim_prefix("--").split("=", true, 1)
		options[pair[0]] = pair[1] if pair.size() > 1 else ""
	create_timer(100.0).timeout.connect(quit.bind(2))
	Save.folder = "user://shot_islands"
	Save.forced = false
	await process_frame
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	if options.has("preset"):
		main.gfx.apply_preset(options["preset"])
	await _frames(20)
	main.atmosphere.day_minutes = 0.0
	main.atmosphere.time_of_day = float(options.get("time", "10"))
	main.hud.visible = false
	var id: String = options.get("only", "grove")
	var home := id == "home"
	var island: Node3D = main.world if home else main.discovery.island(id)
	var land: Node3D = main.world.land if home else island.land
	if not home and island.outer: # start it with --isles=<id>
		if not options.has("simple"): # --simple shows it as one sees it from other islands
			land.finish()
	elif not home and not options.has("drifting"):
		island.global_transform = main.anchor.dock_place(island, main.world.berths()[2])
		island.dock(true)
	if options.has("well") and not home: # restored
		main.progress.mark("restored " + id)
		main.restoration._show_health(id)
	await _frames(10)
	var camera := Camera3D.new()
	camera.fov = 70.0
	camera.far = 3000.0
	root.add_child(camera)
	camera.make_current()
	var far: float = land.radius
	var views := { "over": [Vector3(far * 0.75, far * 0.75, far * 1.05), Vector3(0, 0, -far * 0.1)],
			"front": [Vector3(-far * 0.2, 26, far * 1.1), Vector3(0, 8, 0)],
			"side": [Vector3(-far * 1.25, far * 0.05, 30), Vector3(0, -far * 0.12, 0)] }
	for kind: String in ["ways", "caves"]:
		var ways: Dictionary = land.meta.get(kind, {})
		for name_: String in ways:
			var way: Array = ways[name_]
			var a: Array = way[way.size() / 3]
			var b: Array = way[mini(way.size() / 3 + 5, way.size() - 1)]
			views[("cave_" if kind == "caves" else "way_") + name_] = [Vector3(a[0], a[2] + 2.2, a[1]), Vector3(b[0], b[2] + 1.6, b[1])]
	var places: Dictionary = land.meta.get("places", {})
	for name_: String in places:
		var at := Vector3(places[name_][0], places[name_][1], places[name_][2])
		var from := at + Vector3(16, 7, 20)
		if name_ in ["cavern", "crystals", "hidden", "gallery"]:
			from = at + Vector3(5, 2.6, 5)
		views["at_" + name_] = [from, at + Vector3.UP * 1.5]
	if options.has("cams"):
		views = {}
		for text: String in options["cams"].split(";"):
			var part := text.split(":")
			var p := part[1].split_floats(",")
			var q := part[2].split_floats(",")
			views[part[0]] = [Vector3(p[0], p[1], p[2]), Vector3(q[0], q[1], q[2])]
	var only: PackedStringArray = options["views"].split(",") if options.has("views") else PackedStringArray()
	for name_: String in views:
		if not only.is_empty() and not name_ in only:
			continue
		var from: Vector3 = views[name_][0]
		if name_.begins_with("at_") and land.dark_at(from) < 0.1: # not inside a hill
			from.y = maxf(from.y, land.height_at(from.x, from.z) + 2.0)
		camera.look_at_from_position(island.to_global(from), island.to_global(views[name_][1]))
		main.player.global_position = island.to_global(from) + Vector3.UP * 0.1
		main.player.visible = false
		main.player.process_mode = Node.PROCESS_MODE_DISABLED
		await _frames(int(options.get("frames", "28")))
		var picture := root.get_texture().get_image()
		picture.save_jpg(options["out"].path_join("%s_%s.jpg" % [id, name_]), 0.9)
		print("PICTURE %s %d draws, %dk triangles" % [name_, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000])
	quit()


func _frames(count: int) -> void:
	for i in count:
		await process_frame
