extends SceneTree
## Clean pictures without the interface for docs/showcase: a house, and the islands before and
## after pulling from the same camera. -- --out=C:/folder [--scene=save]
## --scene=save shows a home after starting again, without and with a saved game.

const Grid = preload("res://scripts/building/building_grid.gd")
const Houses = preload("res://tests/support/houses.gd")
const Save = preload("res://scripts/saves/save_game.gd")
var out := ""
var camera := Camera3D.new()


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	create_timer(70.0).timeout.connect(quit.bind(2))
	await process_frame
	if "--scene=save" in OS.get_cmdline_user_args():
		await _saved_home()
		quit()
		return
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	main.gfx.apply_preset("high")
	main.hud.visible = false
	camera.fov = 65.0
	camera.far = 1000.0
	root.add_child(camera)
	camera.make_current()
	var building: Node3D = main.building
	building.inventory = { "wood": 999, "stone": 999, "crystal": 999 }
	main.player.position = Vector3(4.6, 1.0, 6.4)
	await _wait(60)

	var plot: Transform3D = await Houses.clear_plot(building, Vector3(0, 0, 2.1), 3.0)
	var house: Dictionary = await Houses.build(building, plot, "stone", Houses.tower_house())
	print("house refused: ", house["refused"])
	await _wait(80)
	await _shot("parts_after.png", Vector3(-1.2, 2.4, 12.2), Vector3(0.6, 2.3, 1.0))

	var tower_plot: Transform3D = await Houses.clear_plot(building, Vector3(3.0, 0, -17.0), 2.0)
	var built: Dictionary = await Houses.build(building, tower_plot, "wood",
			[["foundation", 0, 0, 0, Grid.FLOOR, 0], ["anchor_tower", 0, 0, 0, Grid.SPACE, 0]])
	print("tower refused: ", built["refused"])
	await _wait(80)
	var from := Vector3(9.0, 23.0, 14.0)
	var to := Vector3(5.0, 0.0, -27.0)
	await _shot("islands_before.png", from, to)
	main.anchor._tower = built["building"].bodies[Vector4i(0, 0, 0, Grid.SPACE)]
	for i in 2: # the real pull, one after the other, faster than in the game
		var island: Node3D = main.world.sky_islands[i]
		var place: Transform3D = main.anchor.dock_place(island, [-1.95, -0.75][i])
		var path: Dictionary = main.anchor.make_path(island, place)
		print("%s: '%s'" % [island.title, main.anchor.problem(island, place, path)])
		main.anchor.island = island
		main.anchor._throw(path)
		while main.anchor.step == main.anchor.Step.THROW:
			await process_frame
		main.anchor._length = 4.0
		if i == 0:
			while main.anchor._time < 2.3:
				await process_frame
			await _shot("islands_pulling.png", from, to)
		while main.anchor.step != main.anchor.Step.IDLE:
			await process_frame
	await _wait(220)
	await _shot("islands_after.png", from, to)
	quit()


func _saved_home() -> void:
	Save.folder = "user://showcase"
	Save.forced = true
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://showcase/home.json"))
	camera.fov = 65.0
	camera.far = 1000.0
	root.add_child(camera)
	for i in 2:
		var main: Node = load("res://main.tscn").instantiate()
		root.add_child(main)
		main.gfx.apply_preset("high")
		main.hud.visible = false
		camera.make_current()
		await _wait(80)
		await _shot("save_before.png" if i == 0 else "save_after.png", Vector3(9.0, 23.0, 14.0), Vector3(5.0, 0.0, -27.0))
		if i == 0:
			var building: Node3D = main.building
			building.inventory = { "wood": 999, "stone": 999, "crystal": 99 }
			for k in 2:
				var island: Node3D = main.world.sky_islands[k]
				island.global_transform = main.anchor.dock_place(island, [-1.95, -0.75][k])
				island.dock(true)
			await _wait(4)
			for spot: Array in [[Vector3(0, 0, 2.1), "stone", true], [Vector3(11, 0, -3.0), "wood", false], [Vector3(-9, 0, -4.0), "wood", true]]:
				var plot: Transform3D = await Houses.clear_plot(building, spot[0], 3.0)
				await Houses.build(building, plot.translated(Vector3.UP * 0.4), spot[1], Houses.tower_house() if spot[2] else Houses.cottage())
			main.save_game.save()
			main.queue_free()
			await _wait(3)


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame


func _shot(file: String, from: Vector3, to: Vector3) -> void:
	camera.position = from
	camera.look_at(to)
	for i in 3 if file.contains("pulling") else 20:
		await process_frame
	root.get_texture().get_image().save_png(out.path_join(file))
