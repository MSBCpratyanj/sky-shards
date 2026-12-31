extends "res://tests/pictures/shot_creatures.gd"
## A baby, a young one and a grown up one of each species side by side: <id>_family.png
## tools\run_hidden.ps1 -GodotArgs "--script res://tests/pictures/shot_family.gd -- --out=C:/folder --only=mossback,rootling"


func _run() -> void:
	out = options.get("out", "")
	main.atmosphere.time_of_day = 10.0
	main.hud.visible = false
	camera = Camera3D.new()
	camera.fov = 38.0
	camera.far = 900.0
	root.add_child(camera)
	var at := _stage()
	for id: String in kinds():
		clear()
		place(at + Vector3(0, 0.1, 9.0))
		var wide := float(Species.get_info(id)["size"][0]) + 0.5
		var side := Vector3.RIGHT.rotated(Vector3.UP, PI - 2.45)
		var list := []
		for entry: Array in [[0.02, -1.5], [0.55, 0.0], [1.0, 1.9]]:
			var c := friend(id, at + side * entry[1] * wide, entry[0])
			c.r.hue = 0.0
			c.r.shade = 1.0
			c._until = 1e9
			c._yaw = 0.35
			c.r.task = "stay"
			c.set_nest(c.global_position)
			list.append(c)
		camera.make_current()
		_aim(list[1], 3.5 + wide * 3.6, 2.45)
		await _settle(45)
		_save(id + "_family")
	quit(0)
