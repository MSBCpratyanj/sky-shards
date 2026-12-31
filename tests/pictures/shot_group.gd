extends "res://tests/pictures/shot_creatures.gd"
## Several species together on the home island: group.png
## tools\run_hidden.ps1 -GodotArgs "--script res://tests/pictures/shot_group.gd -- --out=C:/folder"

const PLACES := [["mossback", -4.6, 1.0], ["thornmaw", 4.2, 0.6], ["prismtail", -1.3, 2.6], ["bramblekin", 1.5, 2.9],
		["cloudbison", -2.0, -2.2], ["stormshell", 2.2, -2.8], ["honeydrift", -6.6, -2.6], ["tempest_kite", 6.6, -2.8]]


func _run() -> void:
	out = options.get("out", "")
	main.atmosphere.time_of_day = 10.0
	main.hud.visible = false
	camera = Camera3D.new()
	camera.fov = 42.0
	camera.far = 900.0
	root.add_child(camera)
	var at := _stage()
	clear()
	var front := Vector3.FORWARD.rotated(Vector3.UP, PI - 2.45)
	var side := front.cross(Vector3.UP)
	place(at - front * 14.0 + Vector3.UP)
	camera.global_position = at + front * 11.5 + Vector3.UP * 3.6
	camera.look_at(at + Vector3.UP * 0.9)
	camera.make_current()
	for entry: Array in PLACES:
		var spot: Vector3 = at + side * entry[1] + front * entry[2]
		var c := friend(entry[0], spot)
		c.r.hue = 0.0
		c.r.shade = 1.0
		c.r.task = "stay"
		c._until = 1e9
		c.set_nest(c.global_position)
		c.face(camera.global_position + side * entry[1] * 0.8)
	await _settle(60)
	_save("group")
	quit(0)
