extends "res://tests/support/expansion_test.gd"
## Pictures of the supply pods. --only=pods, light, fall or map. --before: light also without the pod


func _run() -> void:
	main.hud.visible = false
	main.creatures.spawning = false
	main.progress.mark("journal")
	main.sky.day = 3.45
	for part: String in ["pods", "light", "fall", "map"]:
		if options.get("only", part) == part:
			await call("_" + part)


func _down(id: String) -> void:
	main.supply._clear()
	main.supply.drop(id)
	await wait(2)
	main.supply.land()
	await wait(2)


func _info(what: String) -> void:
	print("INFO %s draws %d fps %.0f" % [what, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.TIME_FPS)])


func _pods() -> void:
	for id: String in ["builder", "healer", "hunter", "rare"]:
		main.atmosphere.time_of_day = 10.0 if id != "rare" else 22.5
		await _down(id)
		var pod: Node3D = main.supply._pod
		view(pod.to_global(Vector3(2.9, 1.9, 3.4)), pod.to_global(Vector3(0, 0.75, -0.6)), 50.0)
		await frames(60)
		await save("pod_" + id)
	main.supply.open()
	await frames(40)
	await save("pod_open")


func _light() -> void:
	for id: String in ["rare", "hunter"]:
		await _down(id)
		var at: Vector3 = main.supply.at()
		for hour: float in [12.0, 23.0]:
			main.atmosphere.time_of_day = hour
			main.supply.until = main.sky.day + 1.8
			view(at + Vector3(34, 9, 40), at + Vector3(0, 14, 0), 70.0)
			await frames(50)
			await save("near_%s_%02d" % [id, int(hour)])
			if options.has("before"): # the same view without it
				main.supply._pod.visible = false
				main.supply._beam.visible = false
				await frames(8)
				await save("empty_%s_%02d" % [id, int(hour)])
				main.supply._pod.visible = true
				main.supply._beam.visible = true
			view(at + Vector3(150, 50, 190), at + Vector3(0, 45, 0), 70.0)
			await frames(50)
			await save("far_%s_%02d" % [id, int(hour)])
			_info(id)


func _fall() -> void:
	main.atmosphere.time_of_day = 17.5
	main.supply._clear()
	main.supply.drop("healer")
	await frames(2)
	var at: Vector3 = main.supply.at()
	view(at + Vector3(20, 6, 26), at + Vector3(0, 16, 0), 70.0)
	main.supply._time = 7.6
	await frames(3)
	await save("fall")


func _map() -> void:
	await _down("builder")
	main.hud.visible = true
	stand(main.world, main.supply.at() + Vector3(0, 0.6, 2.6))
	await frames(60)
	await save("hud")
	main.hud.open_page("map") if main.hud.has_method("open_page") else null
	await frames(60)
	await save("map")
