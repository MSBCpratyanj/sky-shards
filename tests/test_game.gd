extends SceneTree
## Moving, jumping, gathering and falling. Building is in test_build.gd.
## tools\run_hidden.ps1 -GodotArgs "--script res://tests/test_game.gd -- --out=C:/folder"

const Controls = preload("res://scripts/core/controls.gd")

var failed := 0
var out := ""


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	await _run()
	print("Results: %d failed" % failed)
	quit(1 if failed > 0 else 0)


func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failed += 1


func wait(frames: int) -> void:
	for i in frames:
		await physics_frame


func tap(action: String) -> void:
	Input.action_press(action)
	await wait(2)
	Input.action_release(action)
	await wait(4)


func shot(file: String) -> void:
	await wait(10)
	await process_frame
	if out != "":
		root.get_texture().get_image().save_png(out.path_join(file))


func _run() -> void:
	await process_frame
	Controls.forced = true
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	await wait(90)
	var player: CharacterBody3D = main.player
	var building: Node3D = main.building
	check(player.is_on_floor(), "player stands on the island (y=%.2f)" % player.position.y)
	await shot("start.png")
	print("FPS %d | draw calls %d | GPU %s" % [Engine.get_frames_per_second(),
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_video_adapter_name()])

	var start := player.position
	Input.action_press("move_forward")
	await wait(30)
	Input.action_release("move_forward")
	await wait(30)
	check(player.position.distance_to(start) > 1.5, "walking moves the player")

	var ground := player.position.y
	var apex := ground
	Input.action_press("jump")
	for i in 40:
		await physics_frame
		apex = maxf(apex, player.position.y)
	Input.action_release("jump")
	check(apex - ground > 1.0, "jump height %.2f" % (apex - ground))

	player.position = player.spawn_point
	player.velocity = Vector3.ZERO
	await wait(20)

	var props := get_nodes_in_group("harvestable")
	var before := 0
	for v in building.inventory.values():
		before += v
	check(props.size() > 0 and building.harvest(props[0]), "gathering works (%d props)" % props.size())
	var after := 0
	for v in building.inventory.values():
		after += v
	check(after > before, "gathering adds resources")

	var wood: int = building.inventory["wood"]
	player.position = Vector3(6, 3, 6) # what is lost lies in a bag at the last safe place, so not where one wakes up
	await wait(60)
	player.position = Vector3(190, 0, 0)
	await wait(150)
	check(player.position.distance_to(player.spawn_point) < 2.0, "falling returns you to the start")
	check(building.inventory["wood"] == wood - wood / 5, "and costs a fifth of the resources")
