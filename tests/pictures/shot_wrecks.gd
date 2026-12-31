extends "res://tests/support/expansion_test.gd"
## Pictures of the drifting wrecks: from the shore, from the air, on deck and at night, and what each
## of them costs. --only=garden, --seed=4, --views=shore,deck, --night, --solved, --high

const VIEWS := ["shore", "air", "deck", "far", "bridge", "under", "middle"]


func _run() -> void:
	main.hud.visible = false
	main.creatures.spawning = false
	for c: Node3D in main.creatures.all.duplicate(): # they like to stand in front of the camera
		c.leave()
	main.atmosphere.day_minutes = 0.0
	main.atmosphere.time_of_day = 22.0 if options.has("night") else 10.0
	var views: Array = String(options.get("views", "shore,air,deck")).split(",")
	for kind: String in main.wrecks.rules["kinds"]:
		if options.has("only") and not kind in String(options["only"]).split(","):
			continue
		await _shoot(kind, views)


func _shoot(kind: String, views: Array) -> void:
	var wrecks: Node3D = main.wrecks
	var seed_ := int(options.get("seed", "4"))
	wrecks.visitor_source = func() -> Dictionary: return {}
	wrecks._remove()
	wrecks.visitor_source = func() -> Dictionary: return { "id": kind + str(seed_), "kind": kind, "seed": seed_, "start": 1.0, "end": 1.6, "hours": 11.0, "t": 0.3 }
	var begin := Time.get_ticks_msec()
	var longest := 0
	var last := Time.get_ticks_usec()
	while wrecks.phase != wrecks.Phase.BERTHED:
		await process_frame
		longest = maxi(longest, Time.get_ticks_usec() - last)
		last = Time.get_ticks_usec()
		if Time.get_ticks_msec() - begin > 15000:
			print("FAIL never arrived")
			return
	print("INFO ", kind, " built in ", Time.get_ticks_msec() - begin, " ms, longest frame ", longest / 1000.0, " ms, own triangles ", wrecks.wreck.triangles, " picks ", wrecks.state["picks"], " room ", wrecks.state["place"].origin)
	await wait(10)
	var wreck: Node3D = wrecks.wreck
	if options.has("solved"):
		wreck.solve()
	var shore: Vector3 = wrecks.state["shore"]
	main.player.global_position = shore + Vector3(-shore.x, 0, -shore.z).normalized() * 2.0 + Vector3.UP
	await frames(170)
	var side := wreck.global_basis.x
	var r: float = wreck.radius
	for name_: String in views:
		match name_:
			"shore":
				var back := shore + Vector3(-shore.x, 0, -shore.z).normalized() * 5.0
				view(back + Vector3.UP * 2.6 + side * 1.6, wreck.to_global(Vector3(0, 1.4, 0)), 68.0)
			"air":
				view(wreck.to_global(Vector3(r * 0.95, 10.0, r * 1.5)), wreck.to_global(Vector3(0, 0.0, -0.5)), 58.0)
			"deck":
				view(wreck.to_global(Vector3(2.0, 2.4, r * 0.86)), wreck.to_global(Vector3(-1.0, 1.0, -2.0)), 78.0)
			"far":
				view(wreck.to_global(Vector3(r * 2.6, 3.0, r * 1.5)), wreck.to_global(Vector3(0, -0.5, 0)), 50.0)
			"middle": # from where the player lives
				var eye := Vector3(0, float(main.world.ground_height(0.0, 0.0)) + 3.0, 0)
				view(eye, wreck.global_position + Vector3.UP * 30.0, 65.0)
			"bridge":
				view(wreck.to_global(Vector3(5.0, 4.0, r + 13.0)), wreck.to_global(Vector3(0, 0.5, r)), 65.0)
			"under":
				view(wreck.to_global(Vector3(r * 1.5, -7.0, r * 1.6)), wreck.to_global(Vector3(0, -1.5, 0)), 60.0)
		await frames(40)
		await save(kind + "_" + name_ + ("_night" if options.has("night") else ""))
		var with := _cost()
		wreck.visible = false
		wrecks.bridge.visible = false
		await frames(6)
		var without := _cost()
		wreck.visible = true
		wrecks.bridge.visible = true
		print("INFO ", kind, " ", name_, ": draws ", with[0], " - ", without[0], " = ", with[0] - without[0], ", triangles ", with[1], " - ", without[1], " = ", with[1] - without[1])


func _cost() -> Array:
	return [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)]
