extends SceneTree
## Pictures of building parts. -- --out=C:/folder [--scene=studio|parts|houses|yard] [--only=wall,roof] [--crystal]
## --crystal: the studio shows stone above crystal, the yard and the houses are of crystal.
## studio: wood above stone in front of a plain wall, no game needed; it also checks the meshes and lists triangles.
## yard: every joint between parts, wood next to stone. parts: all of them on the island. houses: a wooden and a stone house, built like a player does it.

const Shapes = preload("res://scripts/building/part_shapes.gd")
const Houses = preload("res://tests/support/houses.gd")
var out := ""
var camera := Camera3D.new()


func _initialize() -> void:
	var scene := "parts"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg.begins_with("--scene="):
			scene = arg.trim_prefix("--scene=")
	create_timer(55.0).timeout.connect(quit.bind(2))
	await process_frame
	if scene == "studio":
		await _studio()
		quit()
		return
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	camera.fov = 60.0
	camera.far = 1000.0
	root.add_child(camera)
	camera.make_current()
	if scene == "parts":
		await _parts(main)
	elif scene == "yard":
		await _yard(main)
	else:
		await _houses(main)
	quit()


func _studio() -> void:
	const SHAPES := ["foundation", "floor", "wall", "window", "doorway", "door", "half_wall", "railing", "arch", "post", "roof", "roof_corner", "ridge", "gable_right", "gable_full",
			"stairs", "ramp", "bridge", "leg", "short_post", "lamp", "campfire", "crate", "planter", "pillar"]
	var ONE_STYLE := { "lamp": "wood", "campfire": "wood", "crate": "wood", "pillar": "stone" }
	var wanted := SHAPES
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			wanted = Array(arg.trim_prefix("--only=").split(","))
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color(0.42, 0.46, 0.43)
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color(0.75, 0.80, 1.0)
	world.environment.ambient_light_energy = 0.5
	world.environment.ssao_enabled = true
	world.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	root.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48.0, -30.0, 0.0)
	sun.light_energy = 1.5
	sun.light_color = Color(1.0, 0.95, 0.86)
	sun.shadow_enabled = true
	root.add_child(sun)
	root.msaa_3d = Viewport.MSAA_4X
	camera.fov = 30.0
	root.add_child(camera)
	camera.make_current()
	var begin := Time.get_ticks_msec()
	var pair := ["stone", "crystal"] if "--crystal" in OS.get_cmdline_user_args() else ["wood", "stone"]
	for shape: String in wanted:
		for style: String in pair:
			Shapes.get_shape(shape, style)
	print("shapes made in %d ms" % (Time.get_ticks_msec() - begin))
	var page := 0
	while page * 3 < wanted.size():
		var models := []
		for i in mini(3, wanted.size() - page * 3):
			for row in 2:
				var shape: String = wanted[page * 3 + i]
				var style: String = pair[row]
				if ONE_STYLE.has(shape) and ONE_STYLE[shape] != style:
					continue
				var model := MeshInstance3D.new()
				model.mesh = Shapes.get_shape(shape, style)["mesh"]
				var bounds := model.mesh.get_aabb()
				model.position = Vector3(i * 4.6 - 4.6, 2.35 - row * 4.7, 0) - Vector3(0, bounds.get_center().y, 0)
				model.rotation.y = 0.5
				root.add_child(model)
				models.append(model)
				print("%-20s %s" % [shape + "/" + style, _describe(model.mesh)])
		await _shot("studio_%d.png" % page, Vector3(0, 6.6, 18.6), Vector3(0, -0.05, 0))
		for model: Node3D in models:
			model.free()
		page += 1


## Triangles near and far, surfaces, and what is wrong with the mesh.
func _describe(mesh: ArrayMesh) -> String:
	var near := 0
	var points := 0
	var wrong := 0
	for s in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(s)
		var at: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		near += indices.size() / 3
		points += at.size()
		for i in range(0, indices.size(), 3):
			var a := at[indices[i]]
			var way := (at[indices[i + 2]] - a).cross(at[indices[i + 1]] - a)
			if not way.is_finite() or way.dot(normals[indices[i]] + normals[indices[i + 1]] + normals[indices[i + 2]]) < 0.0:
				wrong += 1
	var lods := []
	for lod: Dictionary in RenderingServer.mesh_get_surface(mesh.get_rid(), 0).get("lods", []):
		lods.append("%d from %.3f" % [lod["index_data"].size() / (2 if RenderingServer.mesh_get_surface(mesh.get_rid(), 0)["vertex_count"] < 65536 else 4) / 3, lod["edge_length"]])
	var bounds := mesh.get_aabb()
	return "%5d triangles %5d points %d surfaces | far %s | %.2v to %.2v%s" % [near, points, mesh.get_surface_count(), ", ".join(lods), bounds.position, bounds.end, " | WRONG %d" % wrong if wrong > 0 else ""]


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
	var crystal := "--crystal" in OS.get_cmdline_user_args()
	var cottage: Dictionary = await Houses.build(building, plot, "crystal" if crystal else "wood", Houses.cottage())
	print("cottage: %d parts, refused %s" % [cottage["count"], cottage["refused"]])
	await _wait(30)
	await _shot("cottage.png", Vector3(4.8, 2.6, 11.5), Vector3(-0.4, 1.5, 2.0))
	await _shot("cottage_back.png", Vector3(-7.0, 4.2, -3.6), Vector3(0.0, 1.4, 2.0))
	await _shot("cottage_inside.png", Vector3(2.4, 1.7, -0.3), Vector3(-1.8, 1.2, 4.6))
	for body: Node3D in cottage["building"].bodies.values():
		if is_instance_valid(body):
			building.remove(body)
	await _wait(80)
	var tall: Dictionary = await Houses.build(building, plot, "crystal" if crystal else "stone", Houses.tower_house())
	print("tower house: %d parts, refused %s" % [tall["count"], tall["refused"]])
	await _wait(30)
	for thing: Array in [["campfire", Vector3(2.6, 0, 7.6)], ["lamp", Vector3(0.6, 0, 6.6)], ["workbench", Vector3(-3.6, 0, 7.2)], ["crate", Vector3(-1.9, 0, 6.6)]]:
		thing[1].y = building._ground_below(thing[1] + Vector3.UP)
		building.place({ "id": thing[0], "style": "wood", "building": null, "place": Vector4i.ZERO, "turn": 0, "at": Transform3D(Basis.IDENTITY, thing[1]) })
	await _wait(40)
	await _shot("stone_house.png", Vector3(4.2, 3.4, 11.6), Vector3(-0.4, 2.7, 2.0))
	await _shot("corner.png", Vector3(1.4, 4.4, 0.8), Vector3(3.0, 4.2, -0.9))
	await _shot("corner_low.png", Vector3(1.9, 1.5, 0.2), Vector3(3.0, 1.3, -0.9))
	await _shot("eave.png", Vector3(1.4, 4.0, 1.0), Vector3(2.6, 5.2, -0.6))
	await _shot("stone_inside.png", Vector3(-2.2, 1.7, 0.0), Vector3(2.2, 1.6, 4.2))


## A wooden and a stone building with every kind of joint: two storeys, mixed styles, gables, hips and a hall with arches,
## a terrace, ways up and a bridge.
func _yard(main: Node) -> void:
	const Grid := Houses.Grid
	const F := Grid.FLOOR
	const X := Grid.EDGE_X
	const Z := Grid.EDGE_Z
	const S := Grid.SPACE
	await _wait(30)
	var building: Node3D = main.building
	building.inventory = { "wood": 9999, "stone": 9999, "crystal": 9999, "fiber": 999 }
	building.progress = null # nothing has to be researched
	main.hud.visible = false
	main.player.position = Vector3(-14.0, 1.0, 20.0)
	var plan := []
	for x in 4:
		for z in 2:
			plan.append(["foundation", x, 0, -z, F, 0])
	plan.append_array([["doorway", 0, 0, 0, Z, 0], ["window", 1, 0, 0, Z, 0], ["wall", 0, 0, -2, Z, 1], ["window", 1, 0, -2, Z, 1], ["window", -1, 0, 0, X, 1], ["wall", -1, 0, -1, X, 1],
			["arch", 1, 0, 0, X, 0], ["wall", 1, 0, -1, X, 0], ["arch", 2, 0, 0, Z, 0], ["arch", 2, 0, -2, Z, 1], ["arch", 2, 0, -1, X, 0], ["arch", 2, 0, 0, X, 0],
			["half_wall", 3, 0, 0, Z, 0], ["railing", 3, 0, 0, X, 0], ["railing", 3, 0, -1, X, 0],
			["floor", 0, 1, 0, F, 0], ["floor", 0, 1, -1, F, 1], ["wall", 0, 1, 0, Z, 0], ["window", -1, 1, 0, X, 1], ["wall", -1, 1, -1, X, 1], ["window", 0, 1, -2, Z, 1], ["wall", 0, 1, 0, X, 0], ["window", 0, 1, -1, X, 0],
			["roof", 0, 2, 0, S, 0], ["roof", 0, 2, -1, S, 2], ["roof", 1, 1, 0, S, 0], ["roof", 1, 1, -1, S, 2], ["roof_corner", 2, 1, 0, S, 0], ["roof_corner", 2, 1, -1, S, 1],
			["stairs", 3, 0, -1, S, 0], ["bridge", 3, 0, 1, F, 0], ["bridge", 3, 0, 2, F, 0]])
	var spots := { "wood": Vector3(-3.0, 0, -1.0), "stone": Vector3(-3.0, 0, 14.0) }
	if "--crystal" in OS.get_cmdline_user_args():
		spots = { "crystal": spots["wood"] }
	for style: String in spots:
		var middle: Vector3 = spots[style] + Vector3(4.5, 0, 0)
		await Houses.clear_plot(building, middle, 7.5)
		var highest := -INF
		for x in 14:
			for z in 11:
				highest = maxf(highest, main.world.ground_height(spots[style].x - 1.8 + x, spots[style].z - 4.8 + z * 1.2))
		var plot := Transform3D(Basis.IDENTITY, Vector3(spots[style].x, highest + 0.25, spots[style].z))
		var made: Dictionary = await Houses.build(building, plot, style, plan)
		print("%s: %d parts, refused %s" % [style, made["count"], made["refused"]])
		await _wait(110) # until the dust has settled
		var from := plot.origin
		await _shot("yard_%s.png" % style, from + Vector3(9.5, 4.6, 10.5), from + Vector3(3.4, 1.6, -1.0))
		await _shot("yard_%s_left.png" % style, from + Vector3(-6.5, 2.4, 8.5), from + Vector3(1.6, 2.2, -1.0))
		await _shot("yard_%s_top.png" % style, from + Vector3(8.0, 8.5, 6.5), from + Vector3(2.4, 2.4, -1.5))
		await _shot("yard_%s_back.png" % style, from + Vector3(12.0, 3.6, -9.0), from + Vector3(4.0, 1.7, -1.5))
		await _shot("yard_%s_hall.png" % style, from + Vector3(6.9, 1.7, 0.9), from + Vector3(3.8, 1.5, -2.8))
		await _shot("yard_%s_seam.png" % style, from + Vector3(3.6, 3.9, 3.4), from + Vector3(1.4, 2.7, 0.6))


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame


func _shot(file: String, from: Vector3, to: Vector3) -> void:
	camera.position = from
	camera.look_at(to)
	for i in 12:
		await process_frame
	root.get_texture().get_image().save_png(out.path_join(file))
