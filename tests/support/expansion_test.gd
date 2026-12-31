extends SceneTree
## Base of the tests and pictures of the expansion: starts the game with its own save folder.
## Options after `--`: --out=, --time=, --only=

const Controls = preload("res://scripts/core/controls.gd")
const Save = preload("res://scripts/saves/save_game.gd")
const LIMIT := 220.0

var failed := 0
var options := {}
var main: Node
var notices: Array[String] = []
var messages: Array[String] = []


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		var pair := arg.trim_prefix("--").split("=", true, 1)
		options[pair[0]] = pair[1] if pair.size() > 1 else ""
	create_timer(maxf(maxf(LIMIT, float(options.get("limit", "0"))), float(options.get("minutes", "0")) * 180.0)).timeout.connect(func() -> void:
		print("FAIL out of time")
		quit(2))
	Save.folder = "user://test_" + (get_script() as Script).resource_path.get_file().get_basename() + options.get("only", "") + options.get("ways", "").replace(",", "") + "_%d" % str(options).hash() # so that several at once do not share one
	Save.forced = not options.has("out")
	Controls.forced = true
	await process_frame
	if Save.forced:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Save.folder))
		for file in DirAccess.get_files_at(Save.folder):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.folder.path_join(file)))
	await start()
	await _run()
	print("Results: %d failed" % failed)
	quit(1 if failed > 0 else 0)


func _run() -> void:
	pass


func start() -> void:
	if main != null:
		main.queue_free()
		await wait(3)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await wait(40)
	notices.clear()
	messages.clear()
	main.progress.notice.connect(func(kind: String, title: String, _text: String) -> void: notices.append(kind + ": " + title))
	main.progress.message.connect(func(text: String) -> void: messages.append(text))


func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failed += 1


func wait(frames: int) -> void:
	for i in frames:
		await physics_frame


## What the use key would do with a thing, and doing it.
func use_text(body: Node) -> String:
	return (body.get_meta("use_text") as Callable).call()


func use(body: Node) -> void:
	(body.get_meta("use") as Callable).call()


func give(things: Dictionary) -> void:
	main.building.inventory.merge(things, true)
	main.building.inventory_changed.emit()


func stand(on: Node3D, local := Vector3.ZERO) -> void:
	main.player.velocity = Vector3.ZERO
	main.player.global_position = on.to_global(local)


# --- Pictures ---------------------------------------------------------------

func frames(count: int) -> void:
	for i in count:
		await process_frame


func view(from: Vector3, to: Vector3, fov := 65.0) -> void:
	var camera: Camera3D = root.get_node_or_null("Eye")
	if camera == null:
		camera = Camera3D.new()
		camera.name = "Eye"
		camera.far = 1200.0
		root.add_child(camera)
	camera.fov = fov
	camera.look_at_from_position(from, to)
	camera.make_current()


func save(file: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(String(options["out"]).path_join(file + ".png"))
	print("saved ", file)
