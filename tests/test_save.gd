extends SceneTree
## Saving and loading: builds a home, starts again, and compares. Uses its own folder.
## tools\run_hidden.ps1 -GodotArgs "--script res://tests/test_save.gd -- --out=C:/folder"

const Controls = preload("res://scripts/core/controls.gd")
const Save = preload("res://scripts/saves/save_game.gd")
const Grid = preload("res://scripts/building/building_grid.gd")
const Houses = preload("res://tests/support/houses.gd")
var failed := 0
var out := ""
var main: Node
var notes: Array[String] = []


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	create_timer(80.0).timeout.connect(quit.bind(2))
	Save.folder = "user://test_saves_%d" % OS.get_process_id() # two runs at once must not share it
	Save.forced = true
	Controls.forced = true
	await process_frame
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Save.folder))
	for file in DirAccess.get_files_at(Save.folder):
		DirAccess.remove_absolute(path(file))
	await _run()
	print("Results: %d failed" % failed)
	quit(1 if failed > 0 else 0)


func path(file: String) -> String:
	return ProjectSettings.globalize_path(Save.folder.path_join(file))


func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failed += 1


func wait(frames: int) -> void:
	for i in frames:
		await physics_frame


## Ends the running game, if any, and starts it like a new program would.
func start() -> void:
	if main != null:
		main.queue_free()
		await wait(3)
	notes.clear()
	main = load("res://main.tscn").instantiate()
	main.ready.connect(func() -> void: main.save_game.message.connect(func(text: String) -> void: notes.append(text)), CONNECT_ONE_SHOT)
	root.add_child(main)
	current_scene = main
	await wait(30)


func shot(file: String) -> void:
	await wait(10)
	await process_frame
	if out != "":
		root.get_texture().get_image().save_png(out.path_join(file))


## Everything that must be the same afterwards, in an order that does not depend on nodes.
func state() -> Dictionary:
	var data: Dictionary = { "building": main.building.save_data(), "world": main.world.save_data(main.anchor), "player": main.player.save_data() }
	data = JSON.parse_string(JSON.stringify(data))
	for house: Dictionary in data["building"]["buildings"]:
		house["parts"].sort_custom(func(a: Array, b: Array) -> bool: return str(a) < str(b))
	data["world"]["gathered"] = data["world"]["gathered"].keys()
	data["world"]["gathered"].sort()
	return data


func same(a: Variant, b: Variant) -> bool:
	if a is Dictionary and b is Dictionary:
		return a.size() == b.size() and a.keys().all(func(k: Variant) -> bool: return b.has(k) and same(a[k], b[k]))
	if a is Array and b is Array:
		return a.size() == b.size() and range(a.size()).all(func(i: int) -> bool: return same(a[i], b[i]))
	if a is float and b is float:
		return absf(a - b) < 0.03
	return a == b


func write(file: String, text: String) -> void:
	FileAccess.open(path(file), FileAccess.WRITE).store_string(text)


func aside(title: String) -> int:
	return Array(DirAccess.get_files_at(Save.folder)).filter(func(f: String) -> bool: return f.begins_with(title)).size()


## Things near the player come and go as bodies; these are always there.
func fixed_props() -> int:
	return get_nodes_in_group("harvestable").filter(func(n: Node) -> bool: return not n.has_meta("field")).size()


func _run() -> void:
	await start()
	var building: Node3D = main.building
	check(building.inventory == { "wood": 60, "stone": 40, "crystal": 12, "berry": 0, "harvester_1": 1 } and notes.is_empty(), "without a save the game starts fresh")

	# A home with everything in it.
	building.inventory = { "wood": 900, "stone": 900, "crystal": 90 }
	main.player.position = Vector3(6.0, 1.0, 9.0)
	var plot: Transform3D = await Houses.clear_plot(building, Vector3(0, 0, 2.1), 3.0)
	var house: Dictionary = await Houses.build(building, plot, "stone", Houses.tower_house())
	var home: Object = house["building"]
	building.use_door(home.bodies[Vector4i(0, 0, 0, Grid.EDGE_Z)])
	var floor_body: Node3D = home.bodies[Vector4i(0, 1, 0, Grid.FLOOR)]
	building.place({ "id": "crate", "style": "wood", "building": null, "place": Vector4i.ZERO, "turn": 0,
			"at": Transform3D(Basis(Vector3.UP, 0.7), floor_body.global_position + Vector3(-0.4, 0.02, 0.3)), "on": floor_body })
	building.place({ "id": "lamp", "style": "wood", "building": null, "place": Vector4i.ZERO, "turn": 0,
			"at": Transform3D(Basis.IDENTITY, Vector3(4.5, building._ground_below(Vector3(4.5, 1, 6.0)), 6.0)) })
	building.choose("bridge", "wood")
	building.select(-1)
	main.atmosphere.time_of_day = 21.25
	var grove: Node3D = main.world.sky_islands[0]
	var angle := -2.0
	grove.global_transform = main.anchor.dock_place(grove, angle)
	grove.dock(true)
	await wait(5)
	building.harvest(grove.get_children().filter(func(c: Node) -> bool: return c.is_in_group("harvestable"))[0])
	main.player.position = grove.position.lerp(Vector3.ZERO, 0.35) + Vector3.UP * 3.0
	var on_grove: Transform3D = await Houses.clear_plot(building, grove.global_position, 3.6)
	house = await Houses.build(building, on_grove.translated(Vector3.UP * 0.5), "wood", Houses.cottage())
	check(house["refused"].is_empty(), "a hut on the pulled island %s" % str(house["refused"]))
	main.player.position = floor_body.global_position + Vector3(0.8, 0.1, -0.8) # upstairs
	main.player._pivot.rotation = Vector3(-0.3, 2.2, 0)
	await wait(50)
	var props := fixed_props()
	var before := state()
	await shot("save_before.png")
	var begin := Time.get_ticks_usec()
	check(main.save_game.save(), "the home is saved")
	print("INFO saving takes %.1f ms, %d kB" % [(Time.get_ticks_usec() - begin) / 1000.0, FileAccess.get_file_as_bytes(path("home.json")).size() / 1024])

	await start()
	building = main.building
	var after := state()
	for key: String in ["inventory", "hotbar", "buildings", "things"]:
		check(same(before["building"][key], after["building"][key]), "%s: the same after starting again" % key)
	for key: String in before["world"]["growing"]: # berries keep growing, so the time left differs a little
		if absf(after["world"]["growing"].get(key, -99.0) - before["world"]["growing"][key]) < 3.0:
			after["world"]["growing"][key] = before["world"]["growing"][key]
	for part: String in before["world"]:
		if not same(before["world"][part], after["world"][part]):
			print("INFO %s differs: %s | %s" % [part, before["world"][part], after["world"][part]])
	check(same(before["world"], after["world"]) and main.world.sky_islands[0].docked and not main.world.sky_islands[1].docked, "the island is where it was")
	check(fixed_props() == props, "what was gathered stays gone (%d left)" % props)
	check(same(before["player"], after["player"]) and main.player.is_on_floor(), "the player stands upstairs again")
	check(absf(main.atmosphere.time_of_day - 21.25) < 0.1, "the time of day is the same")
	check(notes == ["Welcome back!"], "a greeting is shown %s" % str(notes))
	await shot("save_after.png")
	home = building.buildings[0]
	var crate: Node3D = building.get_children().filter(func(c: Node) -> bool: return c.has_meta("part") and c.get_meta("part") == "crate")[0]
	check(crate.get_meta("on") == home.bodies[Vector4i(0, 1, 0, Grid.FLOOR)], "the crate still belongs to its floor")
	check(home.dressing.size() > 8 and home.grid.loose().is_empty(), "posts are back and nothing is loose")
	var wealth: int = building.inventory["stone"]
	for z: int in [0, -1, -2]:
		building.remove(home.bodies.get(Vector4i(0, 0, z, Grid.FLOOR)))
	check(building.inventory["stone"] > wealth, "loaded parts can be taken down and are paid back")

	# In the middle of a pull: paid for, so it arrives.
	var quarry: Node3D = main.world.sky_islands[1]
	main.anchor.island = quarry
	main.anchor.goal = main.anchor.dock_place(quarry, -0.5)
	main.anchor._throw(main.anchor.make_path(quarry, main.anchor.goal))
	await wait(20)
	var goal: Transform3D = main.anchor.goal
	main.save_game.save()
	await start()
	quarry = main.world.sky_islands[1]
	check(quarry.docked and quarry.position.distance_to(goal.origin) < 0.02, "an island saved on its way has arrived")

	# Damage.
	var good := FileAccess.get_file_as_string(path("home.json"))
	main.save_game.save() # now there is a backup too
	main.save_game.enabled = false
	write("home.json", good.left(good.length() / 2))
	await start()
	check(main.building.buildings.size() > 0 and notes.size() == 1 and "older" in notes[0], "half a file: the backup is used and it says so")
	check(aside("home_unreadable") == 1, "the damaged file is kept")
	main.save_game.enabled = false
	write("home.json", "")
	write("home_backup.json", '{"version": 99}')
	await start()
	check(main.building.buildings.is_empty() and "could not be read" in str(notes), "nothing readable: a fresh start, and it says so")
	check(aside("home_unreadable") == 3, "both files are kept")
	main.save_game.enabled = false
	write("home.json", JSON.stringify({ "version": 1, "hour": "late", "player": [1], "building": { "inventory": { "wood": "many", "stone": -5 },
			"hotbar": [3, { "id": "nothing", "style": "wood" }], "things": [null, { "part": "lamp" }, { "part": "wall", "style": "wood", "at": [0, 0, 0, 0] }],
			"buildings": [7, { "at": [0, 0], "parts": [] }, { "at": [0, 3, 0, 0], "parts": [["removed_part", "wood", 0, 0, 0, 0, 0, 0], ["wall", "wood", 0, 0, 0, 1, 0, 0], ["wall", "wood", "x"]] }] },
			"world": { "gathered": 4, "docked": { "grove": "here", "atlantis": [0, 0, 0, 0] } } }))
	await start()
	check(main.building.buildings.is_empty() and main.player.is_on_floor() and main.save_game._loaded, "nonsense inside the file is skipped")

	# The menu.
	main.building.inventory["wood"] = 321
	main.hud.open_menu()
	await create_timer(0.4).timeout
	check('"wood": 321' in FileAccess.get_file_as_string(path("home.json")), "pausing saves")
	await shot("save_menu.png")
	var menu: Control = main.hud._menu
	menu._nav[menu.HOMES].pressed.emit()
	menu._homes.new_button.pressed.emit()
	await wait(3)
	check(main.save_game.home == "first", "New home asks first")
	menu._homes.find_children("Starthere", "Button", true, false)[0].pressed.emit()
	await create_timer(4.0).timeout
	main = current_scene
	check(main != null and main.building.inventory["wood"] == 60 and not paused and main.save_game.home == "home_2", "then a new home begins")
	check('"wood": 321' in FileAccess.get_file_as_string(path("home.json")), "the old one stays where it is (more in test_homes.gd)")
	Save.folder = "Q:/nowhere"
	check(not main.save_game.save(), "a failed save is noticed")
	Save.folder = "user://test_saves_%d" % OS.get_process_id() # two runs at once must not share it
	main.building.inventory["wood"] = 77
	print("Results so far: %d failed. Closing the window now." % failed)
	root.propagate_notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	await wait(5)
	check(false, "closing the window ends the game")
