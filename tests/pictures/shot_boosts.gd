extends "res://tests/support/creature_test.gd"
## Pictures of the boosts of mounts, before and while. --out=C:/folder --only=tempest_kite,coralstrider,... ; under water: --only=stormshell

var out := ""
var deep := Vector3.ZERO


func prepare() -> void:
	out = options.get("out", "")
	DirAccess.make_dir_recursive_absolute(out)


func save(file: String) -> void:
	for i in 2:
		await process_frame
	root.get_texture().get_image().save_png(out.path_join(file + ".png"))


func _run() -> void:
	main.hud._set_help(false)
	main.hud.visible = options.has("hud")
	main.atmosphere.time_of_day = 10.0
	var at := open_place(6.0)
	for id: String in (only if not only.is_empty() else PackedStringArray(["tempest_kite", "coralstrider", "shardback", "cloudbison", "reedhopper", "stormshell"])):
		clear()
		player.flying = false
		player._pivot.rotation = Vector3(-0.15, 0, 0)
		var c := friend(id, at)
		c.r.mutation = ""
		saddle_up(c, 1)
		place(at + Vector3(0, 0.2, 1.5))
		await wait(4)
		creatures.ride(c)
		await wait(60)
		var wet: bool = id == "stormshell"
		if wet:
			_find_lake()
			place(deep)
			await wait(30)
			Input.action_press("descend")
			await wait(100)
			Input.action_release("descend")
		elif c.info["ride"]["mode"] == "fly":
			player.global_position += Vector3(0, 30, 0)
			player.flying = true
			player._pivot.rotation.x = -0.3
		Input.action_press("move_forward")
		await wait(40)
		await save(id + "_before")
		await tap("empty_hands")
		await wait(12)
		await save(id + "_boost")
		await wait(14)
		await save(id + "_boost2")
		Input.action_release("move_forward")
	quit(0)


func _find_lake() -> void:
	var land: Node3D = main.world.land
	var most := 0.0
	for x in range(-150, 151, 2):
		for z in range(-150, 151, 2):
			var level: float = land.surface_at(x, z)
			var depth: float = level - land.height_at(x, z)
			if level > -5.0 and level < 5.0 and depth > most:
				most = depth
				deep = Vector3(x, level, z)
