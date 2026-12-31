extends "res://tests/support/expansion_test.gd"
## Pictures of the dungeons, and how long a frame takes in them:
##   --script res://tests/pictures/shot_dungeons.gd -- --out=DIR --isles=1,<isle> --biome=frost --rooms=light,water [--entrance] [--court] [--plan] [--before] [--bench] [--player]
## `--biome` gives the isle another biome for the pictures. Without `--isles` nothing of the outer sky is there.

var isle := ""
var tag := ""


func _run() -> void:
	isle = String(options.get("isles", "1,dunes")).split(",")[-1]
	tag = options.get("biome", "")
	var dungeons: Node = main.dungeons
	if tag != "":
		dungeons.island(isle).info["biome"] = tag
	else:
		tag = dungeons.island(isle).info["biome"]
	main.hud.visible = false
	main.sky.calm = true
	if options.has("entrance"):
		await _entrance()
	for kind: String in String(options.get("rooms", "")).split(",", false):
		await _room(kind)
	if options.has("court"):
		await _court()
	if options.has("plan"):
		await _plan()


func _enter(kinds: Array) -> Node:
	var dungeons: Node = main.dungeons
	dungeons._states.clear()
	dungeons.enter(isle, kinds)
	while dungeons.busy or not dungeons.inside():
		await process_frame
	while dungeons.run.made < 1.0 or not dungeons.run.is_made(dungeons.run.plan["cells"].size() - 1):
		await process_frame
	return dungeons.run


func _go(run: Node, index: int, at := Vector3(0, 0.1, 3.0)) -> Node3D:
	var room: Node3D = run.rooms[index]
	main.player._put_back(room.to_global(at))
	run.face(room)
	await wait(20)
	await frames(20)
	return room


func _shoot(room: Node3D, name_: String, from: Vector3, to: Vector3, fov := 72.0) -> void:
	view(room.to_global(from), room.to_global(to), fov)
	await frames(12)
	await save("%s_%s" % [tag, name_])


func _bench(name_: String) -> void:
	if not options.has("bench"):
		return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	await frames(40)
	var times := PackedFloat32Array()
	for i in 200:
		var begin := Time.get_ticks_usec()
		await process_frame
		times.append((Time.get_ticks_usec() - begin) / 1000.0)
	times.sort()
	print("BENCH %s %s: middle %.1f ms, 95%% %.1f ms, draws %d" % [tag, name_, times[100], times[190], RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])


func _room(kind: String) -> void:
	var extra: bool = kind in ["hall", "way", "goal", "treasure", "secret"]
	var run: Node = await _enter(["light"] if extra else [kind])
	var index := -1
	for cell: Dictionary in run.plan["cells"]:
		if cell["kind"] == kind and (index < 0 or cell["data"].size() > run.plan["cells"][index]["data"].size()):
			index = cell["index"]
		if kind == "secret" and cell.has("chamber"):
			run.rooms[cell["index"]].open_secret(true)
			index = 100 + cell["index"]
	var room := await _go(run, index)
	var w: float = room.w
	var d: float = room.d
	if options.has("player"):
		main.hud.visible = true
		main.player._pivot.camera.make_current()
		await frames(20)
		await save("%s_%s_player" % [tag, kind])
		await _bench(kind + " player")
		main.hud.visible = false
	await _shoot(room, kind + "_a", Vector3(w * 0.36, minf(3.6, room.h - 1.0), 1.0), Vector3(-w * 0.16, 1.2, d * 0.72))
	await _bench(kind + " a")
	await _shoot(room, kind + "_b", Vector3(-w * 0.38, minf(2.4, room.h - 1.0), d * 0.55), Vector3(w * 0.4, 2.0, d * 0.45))
	await _bench(kind + " b")
	await _shoot(room, kind + "_c", Vector3(-w * 0.2, minf(5.5, room.h - 0.8), d - 1.5), Vector3(w * 0.1, 0.0, d * 0.25))
	main.dungeons._out(true)
	await wait(5)


## The page of the map, with some rooms solved.
func _plan() -> void:
	var run: Node = await _enter([])
	for i in 2:
		for cell: Dictionary in run.plan["cells"]:
			if cell.get("number", -1) == i:
				await _go(run, cell["index"])
				run.rooms[cell["index"]].solve()
				await wait(20)
	main.hud.visible = true
	main.player._pivot.camera.make_current()
	main.atlas.page.open()
	await frames(40)
	await save("%s_plan" % tag)
	main.atlas.page.close()
	main.hud.visible = false
	main.dungeons._out(true)
	await wait(5)


func _court() -> void:
	var run: Node = await _enter(["light"])
	var room := await _go(run, run.court_index(), Vector3(0, 0.1, 2.0))
	await _shoot(room, "court_a", Vector3(3.0, 3.4, 5.0), Vector3(-3, 3.0, 40))
	await _bench("court a")
	await _shoot(room, "court_b", Vector3(-15.0, 2.2, 30.0), Vector3(16, 5.0, 24))
	await _bench("court b")
	main.dungeons._out(true)
	await wait(5)


func _entrance() -> void:
	var one: Node3D = main.dungeons.island(isle)
	one.land.finish()
	var door: Node3D = main.dungeons.make_entrance(isle)
	main.atmosphere.time_of_day = float(options.get("time", "15.5"))
	stand(door, Vector3(0, 0.6, -15))
	while not door.made:
		await process_frame
	await wait(60)
	stand(door, Vector3(2.5, 0.6, -12))
	main.player._pivot.rotation.y = door.global_rotation.y + PI
	await wait(30)
	if options.has("player"):
		main.player._pivot.camera.make_current()
		await frames(20)
		main.hud.visible = true
		await frames(3)
		await save("%s_entrance_player" % tag)
		main.hud.visible = false
	await _shoot(door, "entrance_a", Vector3(8, 3.2, -19), Vector3(-0.5, 4.8, 2), 60.0)
	await _bench("entrance a")
	if options.has("before"): # the same place without it
		door.visible = false
		await _shoot(door, "entrance_before", Vector3(8, 3.2, -19), Vector3(-0.5, 4.8, 2), 60.0)
		await _bench("entrance before")
		door.visible = true
	await _shoot(door, "entrance_b", Vector3(-0.6, 4.6, -6.4), Vector3(0.2, 2.4, 4), 70.0)
	await _shoot(door, "entrance_c", Vector3(-21, 9.0, -9), Vector3(0, 3.6, 2), 60.0)
