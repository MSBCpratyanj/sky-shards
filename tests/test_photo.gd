extends "res://tests/support/creature_test.gd"
## Photo mode: goes in and out without changing anything, keeps its limits, and saves a picture (into a test folder).
## godot --headless --fixed-fps 60 --path . --script res://tests/test_photo.gd

const Photo = preload("res://scripts/ui/photo_mode.gd")
const Keys = preload("res://scripts/core/keys.gd")
const Gfx = preload("res://scripts/core/gfx.gd")
const Houses = preload("res://tests/support/houses.gd")

var photo: Node


func prepare() -> void:
	Photo.folder = "user://test_photo_pictures"
	for name in DirAccess.get_files_at(Photo.folder) if DirAccess.dir_exists_absolute(Photo.folder) else PackedStringArray():
		DirAccess.remove_absolute(Photo.folder.path_join(name))


func press(key: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = key
		event.keycode = key
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()
	await process_frame
	await process_frame


## Everything that must be the same afterwards.
func state() -> Dictionary:
	var model: Node3D = player.get_model()
	var skeleton: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
	var bones := []
	for i in skeleton.get_bone_count():
		bones.append(skeleton.get_bone_pose(i))
	var eye: Camera3D = player.get_camera()
	var sun: DirectionalLight3D = main.atmosphere._sun
	return { "place": player.global_position, "speed": player.velocity, "health": player.health, "stamina": player.stamina, "seen": player.visible, "asleep": player.asleep,
			"process": player.process_mode, "body": player.disable_mode, "model": model.global_transform, "bones": bones, "time": model.get("_time"), "camera": eye.global_transform, "fov": eye.fov, "current": root.get_camera_3d(),
			"hour": main.atmosphere.time_of_day, "sun": sun.global_transform, "light": sun.light_energy, "colour": sun.light_color, "night": main.atmosphere.night_shown(), "soft": main.atmosphere.environment().ambient_light_energy,
			"fog": main.atmosphere.environment().fog_light_color, "lamps": building._lights.map(func(l: Light3D) -> float: return l.light_energy), "hud": main.hud.visible, "keys": main.hud.is_processing_input(), "busy": building.busy, "mouse": Input.mouse_mode,
			"paused": paused, "hunger": main.survival.hunger, "day": main.sky.day, "forced": Controls.forced }


func differences(a: Dictionary, b: Dictionary) -> Array:
	return a.keys().filter(func(key: String) -> bool: return a[key] != b[key])


func _run() -> void:
	photo = main.photo
	check(Keys.code("photo") == KEY_F9 and Keys.NAMES.has("photo") and Keys.DEFAULTS.values().count(KEY_F9) == 1, "F9, a key of its own that can be changed")
	building.place({ "id": "lamp", "style": "wood", "building": null, "place": Vector4i.ZERO, "turn": 0, "at": Transform3D(Basis.IDENTITY, building._ground_below(Vector3(3, 2, 6)) * Vector3(0, 1, 0) + Vector3(3, 0, 6)) })
	place(open_place(4.0) + Vector3.UP * 0.1)
	main.atmosphere.day_minutes = 20.0
	main.atmosphere.time_of_day = 13.0
	main.survival.hunger = 61.0
	building.choose("wall", "wood")
	await wait(60)

	# In and out again.
	var before := state()
	await press(KEY_F9)
	check(photo.on and paused and not main.hud.visible and root.get_camera_3d() == photo.camera, "F9: the interface is away, the world stands still, another camera looks")
	check(photo.camera.global_transform.is_equal_approx(before["camera"]) or photo.camera.global_position.distance_to(before["camera"].origin) < 0.01, "from where the player looked")
	check(photo.camera.cull_mask & Gfx.AIDS == 0 and root.get_camera_3d().cull_mask & 1, "outlines, bars and signs are not in the picture")
	check(building._view._ghost.layers == Gfx.AIDS, "nor is the part in the hand")
	await wait(40)
	check(main.atmosphere.time_of_day == before["hour"] and player.global_position == before["place"], "no time passes")

	# Everything is moved.
	photo.set_hour(23.0)
	check(main.atmosphere.time_of_day == before["hour"] and main.atmosphere.night_shown() == 1.0 and main.atmosphere.night_amount() == 0.0, "another hour is only shown")
	check(main.atmosphere._sun.light_energy < 0.01 and building._lights[0].visible, "it is night in the picture, with lamps")
	main.save_game.save()
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Save.folder.path_join("home.json")))
	check(absf(data["hour"] - before["hour"]) < 0.001, "saving meanwhile keeps the real hour")
	photo.zoom = 3.0
	photo.roll = 20.0
	photo._aim()
	check(photo.camera.fov < before["fov"] * 0.45 and absf(photo.camera.global_rotation.z) > 0.2, "zoom and tilt")
	check(player.get_camera().fov == before["fov"], "the camera of the player is not touched")
	photo.set_pose("gather")
	var way: Vector3 = (photo.camera.global_position - player.get_model().global_position) * Vector3(1, 0, 1)
	check((-player.get_model().global_basis.z).dot(way.normalized()) > 0.95, "a pose turns the player to the camera")
	check(differences(before, state()).has("bones"), "and moves the body")
	photo.set_pose("was")
	var other := differences(before, state()).filter(func(k: String) -> bool: return k in ["bones", "model", "time"])
	check(other.is_empty(), "'As it was' is exactly that %s" % str(other))
	photo.set_pose("look")
	await wait(20)
	photo.set_seen(false)
	check(not player.get_model().is_visible_in_tree(), "the player can be left out")
	photo.set_seen(true)
	photo.set_seen(false)

	var grass: Node3D = main.world.find_children("Grass", "Node3D", true, false)[0]
	var cell: Vector2i = grass._at
	var from_here: Vector3 = photo.camera.global_position
	photo.camera.global_position += Vector3(14, 0, 0)
	await wait(3)
	check(grass._at != cell, "the grass follows this camera")
	Gfx.instance.set_value("grass_density", 0.7)
	await wait(3)
	check(grass._at.x < 99999, "and is laid out again when a setting changes while the world stands still")
	photo.camera.global_position = from_here

	# How far the camera gets.
	Input.action_press("jump")
	Input.action_press("sprint")
	await wait(300)
	var high: float = photo.camera.global_position.distance_to(photo._middle)
	check(high > 20.0 and high <= Photo.REACH + 0.01, "up, but not further than %.0f m (%.1f)" % [Photo.REACH, high])
	Input.action_release("jump")
	Input.action_press("descend")
	await wait(600)
	Input.action_release("descend")
	var at: Vector3 = photo.camera.global_position
	check(at.y > main.world.ground_height(at.x, at.z) - 0.05 and at.distance_to(photo._middle) <= Photo.REACH + 0.01, "down, but not into the ground (%.2f m above it)" % (at.y - main.world.ground_height(at.x, at.z)))
	var worst := 1000.0
	for turn in 8:
		photo._yaw = turn * TAU / 8.0
		Input.action_press("move_forward")
		await wait(150)
		Input.action_release("move_forward")
		at = photo.camera.global_position
		worst = minf(worst, at.y - main.world.ground_height(at.x, at.z))
		if at.y < main.world.ground_height(at.x, at.z) - 0.05:
			print("INFO below at %s, ground %.2f, turn %d, player %s" % [at, main.world.ground_height(at.x, at.z), turn, player.global_position])
		if at.distance_to(photo._middle) > Photo.REACH + 0.01:
			worst = -1000.0
	Input.action_release("sprint")
	check(worst > -0.05, "nor anywhere else (%.2f m)" % worst)
	check(player.global_position == before["place"] and player.velocity == before["speed"], "the player has not moved with those keys")

	# The picture.
	var image := Image.create(320, 180, false, Image.FORMAT_RGB8)
	image.fill(Color(0.2, 0.6, 0.9))
	photo.source = func() -> Image:
		check(not photo._panel.visible and not main.hud.visible, "the panel is not in the picture")
		return image
	var file: String = await photo.snap()
	check(file.begins_with(Photo.folder) and file.ends_with(".png") and FileAccess.file_exists(file), "a picture is saved: %s" % file)
	var read := Image.load_from_file(ProjectSettings.globalize_path(file))
	check(read != null and read.get_size() == Vector2i(320, 180) and read.get_pixel(5, 5).is_equal_approx(image.get_pixel(5, 5)), "and can be opened")
	var second: String = await photo.snap()
	check(second != "" and second != file and FileAccess.file_exists(file), "a second one in the same second does not take its place")
	check(_texts().has(second.get_file()), "a message names the file")
	await press(KEY_ENTER)
	await wait(5)
	check(photo.taken.size() == 3, "Enter takes one, too")
	photo.source = func() -> Image: return null
	check(await photo.snap() == "" and photo._panel.visible and _texts().any(func(t: String) -> bool: return "could not be saved" in t), "if there is no picture it says so")
	Photo.folder = "Q:/nowhere"
	photo.source = func() -> Image: return image
	check(await photo.snap() == "", "nor on a disk that is not there")
	Photo.folder = "user://test_photo_pictures"
	await press(KEY_TAB)
	check(not photo._panel._box.visible, "Tab hides the panel")

	# Out: all is as before.
	photo.leave()
	var after := state() # before the world goes on, which takes a moment
	after["paused"] = false
	check(not photo.on and differences(before, after).is_empty(), "out: everything is as it was %s" % str(differences(before, after)))
	await until(func() -> bool: return not paused, 2.0)
	check(not paused and not main.hud._menu_open(), "and the world goes on, without the pause menu")
	check(main.hud._toasts.get_child_count() > 0, "a message says where the pictures are")
	var hour: float = main.atmosphere.time_of_day
	await wait(60)
	check(main.atmosphere.time_of_day > hour and absf(main.atmosphere.time_of_day - before["hour"]) < 0.1 and root.get_camera_3d() == player.get_camera(), "the clock runs on from the same hour")

	# The world goes on, but the player is safe.
	await press(KEY_F9)
	await press(KEY_ESCAPE)
	await until(func() -> bool: return not photo._busy, 2.0)
	check(not photo.on and not paused and not main.hud._menu_open(), "Esc leaves, and does not open the pause menu")
	check(photo.enter(), "in again")
	photo.set_goes_on(true)
	hour = main.atmosphere.time_of_day
	var health: float = player.health
	var place_was := player.global_position
	photo.set_hour(1.0)
	Input.action_press("move_forward")
	await wait(90)
	Input.action_release("move_forward")
	check(not paused and main.atmosphere.time_of_day > hour and main.atmosphere.night_shown() == 1.0, "the world can go on, with another hour in the picture")
	check(not player.take_damage(30.0, Vector3.ZERO) and player.health == health and player.global_position == place_was, "nobody hurts or moves the player meanwhile")
	await wait(90)
	check(absf(main.survival.hunger - before["hunger"]) < 0.3, "and no one gets hungry")
	photo.reset()
	check(paused and main.atmosphere.picture_hour < 0.0 and photo.zoom == 1.0, "Reset")
	photo.set_goes_on(true)
	photo.leave()
	await until(func() -> bool: return not photo._busy, 2.0)
	check(not paused and player.can_process() and not player.asleep and player.disable_mode == before["body"], "the player can move again")
	var from := player.global_position
	Input.action_press("move_forward")
	await wait(30)
	Input.action_release("move_forward")
	check(player.global_position.distance_to(from) > 0.5, "and does")

	# When there is none.
	main.hud.open_menu()
	await wait(3)
	await press(KEY_F9)
	check(not photo.on and paused, "not in the menu")
	main.hud.close_menu()
	await until(func() -> bool: return not paused, 2.0)
	main.hud.open_inventory()
	await wait(20)
	check(not photo.enter(), "not in the inventory")
	main.hud.close_inventory()
	await wait(20)
	photo.enter()
	main.hud.open_menu()
	check(not main.hud._menu_open() and photo.on, "leaving the window does not open the menu below it")
	photo.leave()
	await until(func() -> bool: return not photo._busy, 2.0)

	# In the saddle.
	var c := friend("mossback", player.global_position + Vector3(2, 0, 0))
	saddle_up(c)
	creatures.ride(c)
	await wait(120)
	var ridden: Transform3D = player.get_model().global_transform
	check(player.mount == c and photo.enter(), "in the saddle, too")
	photo.set_pose("look")
	photo.set_goes_on(true)
	check(photo.pose == "was" and paused and photo._panel._rows["pose"]["control"].disabled and photo._panel._rows["goes_on"]["control"].disabled, "without poses, and the world stands still")
	photo.leave()
	check(player.get_model().global_transform.is_equal_approx(ridden) and building.busy, "the rider sits as before")
	await until(func() -> bool: return not photo._busy, 2.0)

	# Walls.
	creatures.dismount()
	clear()
	building.inventory = { "wood": 900, "stone": 900, "crystal": 90 }
	var plot: Transform3D = await Houses.clear_plot(building, Vector3(0, 0, 2.1), 3.0)
	await Houses.build(building, plot, "wood", Houses.cottage())
	place(plot.origin + Vector3(0, 1.0, 9))
	await wait(60)
	check(photo.enter(), "beside a house")
	var house: Vector3 = plot.origin + Vector3.UP * 1.5
	photo.camera.global_position = house + Vector3(12, 0, 0.7)
	photo._yaw = PI * 0.5
	photo._pitch = 0.0
	photo._aim()
	var eye: Vector3 = photo.camera.global_position
	var space := player.get_world_3d().direct_space_state
	var wall := space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, eye + Vector3(-12, 0, 0), 1))
	if not wall.is_empty():
		photo.camera.global_position = wall["position"] + Vector3(1.5, 0, 0)
	for i in 80:
		photo.go(Vector3(-0.1, 0, 0))
	at = photo.camera.global_position
	print("INFO wall at %s, camera at %s" % [str(wall.get("position")), at])
	check(not wall.is_empty() and building.is_ancestor_of(wall["collider"]) and at.x > wall["position"].x + 0.1 and at.x < wall["position"].x + 0.4, "the camera goes up to the wall of a house and stops there")
	photo.leave()
	await until(func() -> bool: return not photo._busy, 2.0)

	# Another key.
	Keys.change("photo", KEY_P)
	await press(KEY_F9)
	check(not photo.on, "with another key F9 does nothing")
	await press(KEY_P)
	check(photo.on, "and that one opens it")
	await press(KEY_P)
	await until(func() -> bool: return not photo._busy, 2.0)
	Keys.reset()
	check(Keys.code("photo") == KEY_F9 and not photo.on and not paused, "back to the usual")


func _texts() -> Array:
	return photo._panel.find_children("*", "Label", true, false).map(func(label: Label) -> String: return label.text)
