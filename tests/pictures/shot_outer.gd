extends "res://tests/support/expansion_test.gd"
## Pictures of the outer sky: gate, travel page, journey, map, chest, points of interest, climates, journal.
## -- --isles=7,dunes --out=C:/folder [--only=gate,field,home,travel,passage,map,chest,points,climate,journal] [--time=14] [--as=heat]

const Gfx = preload("res://scripts/core/gfx.gd")

var only := PackedStringArray()
var isle: Node3D
var gate: Node3D


func wants(what: String) -> bool:
	return only.is_empty() or what in only


func _bare(on: bool) -> void:
	main.hud._root.visible = not on
	main.hud._overlay.visible = not on
	main.player._model.visible = not on


func _run() -> void:
	if options.get("only", "") != "":
		only = options["only"].split(",")
	Gfx.instance.set_value("show_fps", false)
	main.creatures.spawning = false
	main.atmosphere.time_of_day = float(options.get("time", "14"))
	main.atmosphere.day_minutes = 0.0
	main.hud._set_help(false)
	main.wrecks.visitor_source = func() -> Dictionary: return {}
	isle = main.outer.isles()[0]
	if options.has("as"):
		isle.info["climate"] = options["as"]
	give({ "crystal": 60, "wood": 100, "stone": 100, "fiber": 40 })
	if wants("home"):
		await _home()
	if wants("before"):
		main.hud.open_page("map")
		main.atlas.page.show_all()
		await frames(120)
		await save("map_before")
		main.hud.close_page()
		await frames(30)
	isle.land.finish()
	await wait(4)
	gate = main.outer.gates.raise(isle)
	main.outer.finds.fill(isle)
	stand(gate, Vector3(1.2, 0.5, -7.0))
	main.player._pivot.rotation = Vector3(-0.1, gate.global_rotation.y + PI, 0)
	main.player._pivot.snap()
	await wait(30)
	await frames(60)
	main.player.set_physics_process(false)
	if wants("gate"):
		_bare(true)
		view(gate.to_global(Vector3(3.6, 2.4, -10.5)), gate.to_global(Vector3(0, 3.0, 0)), 55)
		await frames(50)
		await save("gate_asleep")
		main.outer.gates.wake(isle.info["id"])
		await frames(75)
		await save("gate_wakes")
		await frames(200)
		await save("gate_awake")
		view(gate.to_global(Vector3(-5.5, 1.7, 9.5)), gate.to_global(Vector3(0, 3.0, 0)), 60)
		await frames(40)
		await save("gate_back")
		view(gate.to_global(Vector3(14, 9, -34)), gate.to_global(Vector3(0, 5.0, 0)), 60)
		await frames(40)
		await save("gate_far")
		_bare(false)
	if wants("field"):
		main.outer.gates.wake(isle.info["id"])
		await frames(220)
		view(gate.to_global(Vector3(0.5, 2.2, -5.0)), gate.to_global(Vector3(0, 3.1, 0)), 62)
		await frames(40)
		await save("field")
		main.atmosphere.time_of_day = 23.0
		await frames(60)
		await save("field_night")
		main.atmosphere.time_of_day = float(options.get("time", "14"))
	if wants("travel"):
		main.outer.gates.wake(isle.info["id"])
		await frames(30)
		main.player.get_camera().make_current()
		main.outer.gates.enter(gate)
		await frames(40)
		await save("travel_page")
		var page: Control = main.hud._pages["Gate"]["page"]
		page.chosen = "?"
		if "?" in page.goals:
			page.refresh()
			await frames(10)
			await save("travel_unknown")
		main.hud.close_page()
		await frames(20)
	if wants("passage"):
		main.player.get_camera().make_current()
		main.outer.gates._passage.cover(main.outer.energy_of(isle.info), isle.title)
		await create_timer(0.62).timeout
		await save("passage_in")
		await create_timer(0.7).timeout
		await save("passage")
		main.outer.gates._passage.uncover()
		await create_timer(0.45).timeout
		await save("passage_out")
		await create_timer(1.0).timeout
	if wants("chest"):
		_bare(true)
		var chest: Node3D = main.outer.finds.chests[isle.info["id"]][0]
		view(chest.to_global(Vector3(1.3, 1.35, -2.3)), chest.to_global(Vector3(0, 0.5, 0)), 50)
		await frames(60)
		await save("chest")
		view(chest.to_global(Vector3(5, 3.4, -11)), chest.to_global(Vector3(0, 0.8, 0)), 60)
		await frames(40)
		await save("chest_far")
		main.outer.finds.open_chest(chest)
		view(chest.to_global(Vector3(1.0, 1.7, -2.2)), chest.to_global(Vector3(0, 0.6, 0)), 50)
		await frames(75)
		await save("chest_open")
		_bare(false)
	if wants("points"):
		_bare(true)
		for what: String in ["camp", "shrine", "lookout"]:
			var body: Node3D = main.outer.finds.points["%s %s" % [what, isle.info["id"]]]
			var from: Vector3 = { "camp": Vector3(4.6, 2.3, -4.2), "shrine": Vector3(3.2, 2.5, -5.2), "lookout": Vector3(2.6, 2.3, 3.8) }[what]
			view(body.to_global(from), body.to_global(Vector3(0.3, 0.9, 0)), 58)
			await frames(60)
			await save(what)
		_bare(false)
	if wants("climate"):
		main.player.set_physics_process(true)
		main.player.get_camera().make_current()
		var landing: Transform3D = main.outer.landing(isle)
		main.player.global_position = landing.origin
		main.player._pivot.rotation = Vector3(-0.08, landing.basis.get_euler().y, 0)
		main.player._pivot.snap()
		var kinds: Array = options["as"].split("/") if options.has("as") else main.outer.rules["climates"].keys()
		for kind: String in kinds:
			isle.info["climate"] = kind
			await frames(100)
			await save("climate_" + kind)
	if wants("map"):
		main.player.set_physics_process(true)
		for one: Node3D in main.outer.isles():
			main.progress.mark("discovered " + one.info["id"])
			break
		main.hud.open_page("map")
		await frames(90)
		main.atlas.page.show_all()
		await frames(90)
		await save("map_sky")
		main.atlas.page.jump(Vector2(isle.position.x, isle.position.z), 0.5)
		await frames(60)
		await save("map_isle")
		main.hud.close_page()
		await frames(30)
	if wants("card"):
		main.player.get_camera().make_current()
		var ids: Array = main.outer.isles().map(func(i: Node3D) -> String: return i.info["id"])
		for id: String in ids:
			main.progress.mark("discovered " + id)
			main.outer.gates.wake(id)
		await frames(30)
		main.hud.open_page("map")
		await frames(30)
		main.atlas.page.show_all()
		await frames(60)
		main.atlas.page.open_card("gate " + ids[-1])
		await frames(30)
		await save("map_card")
		main.hud.close_page()
		await frames(30)
	if wants("speed"):
		main.player.set_physics_process(true)
		main.player.get_camera().make_current()
		main.outer.gates.wake(isle.info["id"])
		RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
		for near: bool in [true, false]:
			_look_at_gate(near)
			await frames(200)
			for kind: String in ["none", "petals", "rain", "cold"]:
				isle.info["climate"] = kind
				await frames(60)
				var gpu := 0.0
				var cpu := 0.0
				for i in 120:
					await process_frame
					gpu += RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())
					cpu += RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid())
				print("INFO %s, %s: gpu %.2f ms, render cpu %.2f ms" % ["at the gate" if near else "looking away", kind, gpu / 120.0, cpu / 120.0])
	if wants("journal"):
		main.player.get_camera().make_current()
		main.progress.mark("discovered " + isle.info["id"])
		main.hud.open_journal("islands")
		await frames(20)
		var page: Control = main.hud._journal._pages["islands"] if main.hud._journal.get("_pages") else null
		if page:
			page._chosen = isle.info["id"]
			page.refresh()
		await frames(20)
		await save("journal_isles")
		main.hud._journal.show_page("story")
		await frames(20)
		await save("journal_story")
		main.hud.close_journal()


func _look_at_gate(yes: bool) -> void:
	var turn := gate.global_rotation.y + PI
	main.player.global_position = gate.to_global(Vector3(0, 0.6, -7.0))
	main.player._pivot.rotation = Vector3(-0.05, turn if yes else turn + PI, 0)
	main.player._pivot.snap()


func _home() -> void:
	var at: Vector3 = main.world.open_spot(RandomNumberGenerator.new())
	var body: Node3D = main.building._put({ "id": "skygate", "style": "stone", "building": null, "at": Transform3D(Basis.IDENTITY, at), "on": null })
	main.building.built.emit("skygate", body)
	stand(body, Vector3(0, 1.0, -5))
	await wait(20)
	_bare(true)
	view(body.to_global(Vector3(3.2, 2.0, -5.8)), body.to_global(Vector3(0, 1.8, 0)), 55)
	await frames(80)
	await save("gate_home")
	_bare(false)
