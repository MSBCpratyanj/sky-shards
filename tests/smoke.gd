extends SceneTree
## Starts the game, lets it run for a few seconds and says what is there. Run with --headless.

const Save = preload("res://scripts/saves/save_game.gd")


func _initialize() -> void:
	create_timer(50.0, true, false, true).timeout.connect(quit.bind(2))
	Save.folder = "user://test_smoke"
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	for i in 240:
		await physics_frame
	var kinds := {}
	for c: Node3D in main.creatures.all:
		var key := "%s %s" % [c.r.island, c.r.species]
		kinds[key] = kinds.get(key, 0) + 1
	print("INFO ", kinds)
	for island: Node3D in main.world.sky_islands:
		print("INFO %s at %s" % [island.info["id"], island.position])
	quit(0)
