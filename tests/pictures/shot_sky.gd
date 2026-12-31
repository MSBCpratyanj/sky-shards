extends "res://tests/support/expansion_test.gd"
## Pictures of the sky: every weather by day and night, the currents, the glider, the events and the
## journal page. --only=weather, storm, currents, glider, events or page. --preset=low for that quality.


func _run() -> void:
	main.hud.visible = false
	main.creatures.spawning = false
	if options.has("preset"):
		load("res://scripts/core/gfx.gd").instance.apply_preset(options["preset"])
	main.progress.mark("journal")
	stand(main.world, Vector3(0, 0.6, 3))
	for part: String in ["weather", "storm", "currents", "glider", "events", "page"]:
		if options.get("only", part) == part:
			await call("_" + part)


func _info(what: String) -> void:
	print("INFO %s draws %d fps %.0f" % [what, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.TIME_FPS)])


func _weather() -> void:
	var hours := [float(options.get("time", "11"))]
	for hour: float in hours:
		main.atmosphere.time_of_day = hour
		for id: String in String(options.get("kinds", "clear,rain,fog,wind,crystal,storm,celestial")).split(","):
			main.sky.hold(id)
			view(Vector3(-1, 3.2, 11), Vector3(-4, 3.4, -12), 75.0)
			await frames(70)
			_info(id)
			await save("%s_%02d" % [id, int(hour)])


func _storm() -> void:
	main.atmosphere.time_of_day = 20.5
	main.sky.hold("storm")
	view(Vector3(-1, 3.2, 11), Vector3(-8, 7.0, -12), 75.0)
	await frames(60)
	main.sky.weather.light_up(Vector3(-60, -30, -170), 150.0, 0.8)
	await frames(14)
	await save("flash")
	await frames(90)
	for i in 30:
		if main.sky.weather.threaten():
			break
	view(main.player.global_position + Vector3(4, 4, 6), main.player.global_position + Vector3(0, 0.5, -1), 65.0)
	await frames(60)
	await save("warning")


func _currents() -> void:
	main.atmosphere.time_of_day = float(options.get("time", "10"))
	main.sky.currents._show()
	view(Vector3(40, 95, 230), Vector3(-10, 10, 0), 75.0)
	await frames(50)
	_info("currents")
	await save("routes")
	for id: String in ["grove", "storm"]:
		var route: Dictionary = main.sky.currents.route(id)
		var ring: Transform3D = route["rings"][0]
		view(ring.origin + ring.basis.z * 11.0 + Vector3(0, 1.5, 0), ring.origin - ring.basis.z * 8.0, 70.0)
		await frames(30)
		await save("ring_" + id)
	var foot: Vector3 = main.sky.currents.updrafts[0]["foot"]
	var way := (foot * Vector3(1, 0, 1)).normalized()
	var shore: Vector3 = way * (main.world.home_rim(atan2(way.z, way.x)) - 22.0)
	view(Vector3(shore.x, main.world.ground_height(shore.x, shore.z) + 6.0, shore.z), foot + Vector3.UP * 24.0, 70.0)
	await frames(30)
	await save("updraft")
	var inland: Vector3 = main.sky.currents.updrafts[-1]["foot"]
	view(inland + Vector3(14, 9, 16), inland + Vector3.UP * 9.0, 70.0)
	await frames(40)
	await save("inland")


func _glider() -> void:
	main.atmosphere.time_of_day = float(options.get("time", "10"))
	main.progress.unlock("glider", true)
	var player: Node = main.player
	player.global_position = Vector3(5, 38, 60)
	player.velocity = Vector3(0, 0, -6)
	Input.action_press("jump")
	for shot: Array in [["glider_back", Vector3(1.5, 1.6, 4.2)], ["glider_side", Vector3(3.6, 0.8, -1.2)], ["glider_front", Vector3(-1.4, -0.2, -3.6)]]:
		for i in 45:
			view(player.global_position + shot[1] + Vector3.UP, player.global_position + Vector3.UP * 1.1, 55.0)
			await process_frame
		await save(shot[0])
	root.get_node("Eye").queue_free()
	player._pivot.find_children("*", "Camera3D", true, false)[0].make_current()
	await frames(20)
	await save("glider_game")
	Input.action_release("jump")


func _events() -> void:
	main.atmosphere.time_of_day = float(options.get("time", "10"))
	give({ "berry": 9 })
	var e: Node3D = main.sky.events
	for id: String in ["bloom", "find", "migration", "curious", "wisp"]:
		stand(main.world, Vector3(0, 0.6, 3))
		await wait(10)
		e.start(id)
		await frames(30)
		var at: Vector3 = e._target()
		var from: Vector3 = at + ((at - main.player.global_position) * Vector3(1, 0, 1)).normalized().rotated(Vector3.UP, 0.3) * -(6.0 if id == "migration" else 3.2) + Vector3.UP * 2.0
		view(from, at + Vector3.UP * 0.5, 60.0)
		await frames(20)
		await save("event_" + id)
		e._end(false)
		await frames(5)


func _page() -> void:
	main.hud.visible = true
	give({ "crystal": 12, "wood": 20, "stone": 30, "berry": 9 })
	for island: Node3D in main.world.sky_islands:
		main.progress.mark("discovered " + island.info["id"])
	main.sky.calendar.seed_number = 4711
	main.sky.calendar.forget()
	main.sky.calm = false
	main.sky.day = 5.55
	main.sky.currents.best["grove"] = 9.73
	main.sky.events.start("bloom")
	await frames(20)
	await save("hud")
	main.hud.open_journal("sky")
	main.hud._journal.show_page("sky")
	await frames(20)
	await save("page")
