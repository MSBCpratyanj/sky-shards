extends SceneTree
## Every kind of tree in its versions for the distance, side by side: near, far, distant, mass. They should look alike.
## godot --path . --script res://tests/pictures/shot_trees.gd -- --out=C:/dir --preset=high

const Save = preload("res://scripts/saves/save_game.gd")
const KINDS := ["tree", "green", "pine", "giant", "willow"]
const LEVELS := ["near", "far", "distant", "mass"]


func _initialize() -> void:
	var options := {}
	for arg in OS.get_cmdline_user_args():
		var pair := arg.trim_prefix("--").split("=", true, 1)
		options[pair[0]] = pair[1] if pair.size() > 1 else ""
	create_timer(80.0).timeout.connect(quit.bind(2))
	Save.folder = "user://shot_trees"
	Save.forced = false
	await process_frame
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	main.gfx.apply_preset(options.get("preset", "medium"))
	await _frames(20)
	main.atmosphere.day_minutes = 0.0
	main.atmosphere.time_of_day = 10.0
	main.hud.visible = false
	main.player.visible = false
	main.player.process_mode = Node.PROCESS_MODE_DISABLED
	var camera := Camera3D.new()
	camera.fov = 30.0
	camera.far = 3000.0
	root.add_child(camera)
	camera.make_current()
	for k in KINDS.size():
		var stand := Node3D.new()
		root.add_child(stand)
		stand.position = Vector3(0, 90, 60)
		var size: float = { "giant": 17.0, "pine": 9.0, "willow": 6.5 }.get(KINDS[k], 5.5)
		for row in 2:
			var variants: Array = main.world._kinds[KINDS[k]][2]
			var variant: Dictionary = variants[row % variants.size()]
			for i in LEVELS.size():
				var node := MeshInstance3D.new()
				node.mesh = variant.get(LEVELS[i], variant["near"])
				node.position = Vector3((i - 1.5) * size, (0.5 - row) * size * 1.08 - size * 0.4, 0)
				stand.add_child(node)
		camera.look_at_from_position(stand.position + Vector3(0, 0, size * 4.3), stand.position)
		await _frames(14)
		root.get_texture().get_image().save_jpg(options["out"].path_join("trees_%s.jpg" % KINDS[k]), 0.92)
		print("PICTURE " + KINDS[k])
		stand.queue_free()
	quit()


func _frames(count: int) -> void:
	for i in count:
		await process_frame
