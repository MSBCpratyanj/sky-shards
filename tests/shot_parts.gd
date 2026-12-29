extends SceneTree
## Pictures of building parts. -- --out=C:/folder [--scene=parts|houses] [--time=16.5]

const Shapes = preload("res://scripts/part_shapes.gd")
const Houses = preload("res://tests/houses.gd")
var out := ""
var camera := Camera3D.new()


func _initialize() -> void:
	var scene := "parts"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg.begins_with("--scene="):
			scene = arg.trim_prefix("--scene=")
	create_timer(45.0).timeout.connect(quit.bind(2))
	await process_frame
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	camera.fov = 60.0
	camera.far = 1000.0
	root.add_child(camera)
	camera.make_current()
	if scene == "parts":
		await _parts(main)
	else:
		await _houses(main)
	quit()


func _parts(main: Node) -> void:
	var begin := Time.get_ticks_msec()
	var data: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/parts.json"))
	var triangles := ""
	var x := 0
	for def: Dictionary in data:
		var row := 0
		for style: String in def["styles"]:
			var model := MeshInstance3D.new()
			model.mesh = Shapes.get_shape(def["shape"], style)["mesh"]
			model.position = Vector3((x % 9) * 4.6 - 18.4, 0.6, -row * 6.0 + (x / 9) * 40.0)
			model.rotation.y = 0.45
			main.add_child(model)
			var count := 0
			for s in model.mesh.get_surface_count():
				count += model.mesh.surface_get_array_index_len(s) / 3
			triangles += "%s/%s %d, " % [def["id"], style, count]
			row += 1
		x += 1
	print("shapes made in %d ms: %s" % [Time.get_ticks_msec() - begin, triangles])
	for i in 2:
		for half in 2:
			await _shot("parts_%d%d.png" % [i, half], Vector3(half * 18.4 - 9.2, 5.6, i * 40.0 + 10.5), Vector3(half * 18.4 - 9.2, 0.7, i * 40.0 - 3.0))


func _houses(main: Node) -> void:
	await _wait(30)
	var building: Node3D = main.building
	building.inventory = { "wood": 999, "stone": 999, "crystal": 999 }
	main.hud.visible = false
	main.player.position = Vector3(6.0, 1.0, 9.0)
	var plot: Transform3D = await Houses.clear_plot(building, Vector3(0, 0, 2.1), 3.0)
	print("plot at ", plot.origin)
	var cottage: Dictionary = await Houses.build(building, plot, "wood", Houses.cottage())
	print("cottage: %d parts, refused %s" % [cottage["count"], cottage["refused"]])
	await _wait(30)
	await _shot("cottage.png", Vector3(4.8, 2.6, 11.5), Vector3(-0.4, 1.5, 2.0))
	await _shot("cottage_back.png", Vector3(-7.0, 4.2, -3.6), Vector3(0.0, 1.4, 2.0))
	await _shot("cottage_inside.png", Vector3(2.4, 1.7, -0.3), Vector3(-1.8, 1.2, 4.6))
	for body: Node3D in cottage["building"].bodies.values():
		if is_instance_valid(body):
			building.remove(body)
	await _wait(80)
	var tall: Dictionary = await Houses.build(building, plot, "stone", Houses.tower_house())
	print("tower house: %d parts, refused %s" % [tall["count"], tall["refused"]])
	await _wait(30)
	for thing: Array in [["campfire", Vector3(2.6, 0, 7.6)], ["lamp", Vector3(0.6, 0, 6.6)], ["workbench", Vector3(-3.6, 0, 7.2)], ["crate", Vector3(-1.9, 0, 6.6)]]:
		thing[1].y = building._ground_below(thing[1] + Vector3.UP)
		building.place({ "id": thing[0], "style": "wood", "building": null, "place": Vector4i.ZERO, "turn": 0, "at": Transform3D(Basis.IDENTITY, thing[1]) })
	await _wait(40)
	await _shot("stone_house.png", Vector3(6.4, 3.2, 12.8), Vector3(-0.2, 2.9, 2.0))
	await _shot("corner.png", Vector3(1.4, 4.4, 0.8), Vector3(3.0, 4.2, -0.9))
	await _shot("corner_low.png", Vector3(1.9, 1.5, 0.2), Vector3(3.0, 1.3, -0.9))
	await _shot("eave.png", Vector3(1.4, 4.0, 1.0), Vector3(2.6, 5.2, -0.6))
	await _shot("stone_inside.png", Vector3(-2.2, 1.7, 0.0), Vector3(2.2, 1.6, 4.2))


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame


func _shot(file: String, from: Vector3, to: Vector3) -> void:
	camera.position = from
	camera.look_at(to)
	for i in 12:
		await process_frame
	root.get_texture().get_image().save_png(out.path_join(file))
