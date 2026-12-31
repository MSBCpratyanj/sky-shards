extends "res://tests/support/expansion_test.gd"
## Pictures under water. Needs a window: tools/run_hidden.ps1, `--out=` a folder, `--time=` an hour, `--preset=`.
## `--show=` any of view,dive,up,line,night,speed,first (alone: the longest frame of the first dive). Only `view` works with versions before diving existed.

var player: CharacterBody3D
var deep := Vector3.ZERO
var camera: Camera3D


func _run() -> void:
	main.creatures.spawning = false
	player = main.player
	var land: Node3D = main.world.land
	var most := 0.0
	for x in range(-150, 151, 2):
		for z in range(-150, 151, 2):
			var level: float = land.surface_at(x, z)
			if level > -5.0 and level < 5.0 and level - land.height_at(x, z) > most:
				most = level - land.height_at(x, z)
				deep = Vector3(x, level, z)
	if options.get("show") == "first":
		await _first()
		return
	player.global_position = deep + Vector3.DOWN * 1.3
	player.velocity = Vector3.ZERO
	main.atmosphere.time_of_day = float(options.get("time", "11"))
	camera = Camera3D.new()
	camera.fov = 60.0
	camera.near = 0.06
	camera.far = 900.0
	root.add_child(camera)
	await create_timer(3.0).timeout
	main.hud._set_help(false)
	var show := String(options.get("show", "view,dive,up,line,night")).split(",")
	for what in show:
		await call("_" + what)


func look(from: Vector3, to: Vector3) -> void:
	camera.global_position = from
	camera.look_at(to)
	camera.make_current()


func own() -> void:
	player.get_camera().make_current()


func _view() -> void:
	Input.action_press("move_forward")
	await create_timer(0.8).timeout
	var at := player.global_position + Vector3.UP * 0.9
	look(at + Vector3(2.6, -0.7, 1.4), at)
	await create_timer(0.15).timeout
	await save("view_swimmer")
	Input.action_release("move_forward")
	at = deep + Vector3.DOWN * 2.2
	look(at, at + Vector3(-6, -0.8, 3))
	await create_timer(0.3).timeout
	await save("view_ground")
	look(at, at + Vector3(-6, 1.6, -5))
	await create_timer(0.3).timeout
	await save("view_far")
	look(at + Vector3.DOWN * 1.5, at + Vector3(-2, 4.5, -2.5))
	await create_timer(0.3).timeout
	await save("view_up")
	own()


func _dive() -> void:
	player.global_position = deep + Vector3.DOWN * 1.3
	player._pivot.rotation = Vector3(-0.25, 0.6, 0)
	await create_timer(0.6).timeout
	await save("dive_0")
	Input.action_press("descend")
	for i in 4:
		await create_timer(0.3).timeout
		await save("dive_%d" % (i + 1))
	Input.action_release("descend")
	Input.action_press("move_forward")
	for i in 5:
		player._pivot.rotation.y += 0.7
		await create_timer(0.7).timeout
		await save("swim_%d" % i)
	Input.action_release("move_forward")


func _up() -> void:
	_sink()
	for i in 3:
		player._pivot.rotation = Vector3([0.35, 0.8, 1.1][i], 1.4 + i, 0)
		await create_timer(0.6).timeout
		await save("up_%d" % i)


func _sink() -> void:
	player.global_position = deep + Vector3.DOWN * 3.4
	player.velocity = Vector3.ZERO
	player.diving = true
	own()


func _line() -> void:
	var at := deep
	for height: float in [0.03, 0.0, -0.03, -0.25]:
		look(at + Vector3.UP * height, at + Vector3(-6, height - 0.2, 4))
		await create_timer(0.3).timeout
		await save("line_%s" % str(height).replace(".", "_"))
	own()


func _night() -> void:
	for hour: float in [18.7, 23.5]:
		main.atmosphere.time_of_day = hour
		_sink()
		player._pivot.rotation = Vector3(0.1, 2.0, 0)
		await create_timer(1.0).timeout
		await save("hour_%d" % hour)
		player._pivot.rotation = Vector3(0.9, 0.5, 0)
		await create_timer(0.6).timeout
		await save("hour_%d_up" % hour)
	main.atmosphere.time_of_day = float(options.get("time", "11"))


## Frames per second above and below, from the same camera.
func _speed() -> void:
	main.hud.visible = false
	for below: float in [0.5, -2.0, 0.5, -2.0]:
		look(deep + Vector3.UP * below, deep + Vector3(-6, below - 0.4, 3))
		await create_timer(1.5).timeout
		var begin := Time.get_ticks_usec()
		var count := 0
		while Time.get_ticks_usec() - begin < 4000000:
			await process_frame
			count += 1
		print("SPEED %s: %.1f fps, %d draw calls" % ["above" if below > 0.0 else "below", count / 4.0, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])


## The first dive after walking up to the lake: how long the longest frame is.
func _first() -> void:
	player.set_physics_process(false)
	player.global_position = deep + Vector3(0, 1.0, 0)
	player._pivot.rotation = Vector3(-0.3, 0.6, 0)
	player._pivot.snap()
	await create_timer(4.0).timeout
	player.set_physics_process(true)
	Input.action_press("descend")
	var longest := 0.0
	var last := Time.get_ticks_usec()
	for i in 200:
		await process_frame
		longest = maxf(longest, (Time.get_ticks_usec() - last) / 1000.0)
		last = Time.get_ticks_usec()
	Input.action_release("descend")
	print("INFO first dive: longest frame %.0f ms, under water %s" % [longest, main.underwater.under])
