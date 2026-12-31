extends SceneTree
## Quick screenshots of the game or some parts of it, from any camera. Takes a few seconds.
##
## godot --path . --script res://tests/pictures/shot.gd -- --out=C:/dir/a.png --parts=atmosphere,world
##     --cam=0,3,8 --look=0,1,0 --time=17 --preset=medium
## Several views in one run: --views=name:camx,camy,camz:lookx,looky,lookz;name2:...
## (--out is then a folder). Without --cam or --views the player's own camera is used.
## Parts not listed are not created. A white ground box is added when "world" is missing.


func _initialize() -> void:
	var options := {}
	for arg in OS.get_cmdline_user_args():
		var pair := arg.trim_prefix("--").split("=", true, 1)
		options[pair[0]] = pair[1] if pair.size() > 1 else ""
	create_timer(40.0).timeout.connect(quit.bind(2)) # never hang
	await process_frame

	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	if options.has("clean") and main.hud:
		main.hud.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if main.world == null:
		_add_ground(main)

	var out: String = options.get("out", "")
	var views: PackedStringArray = []
	if options.has("views"):
		views = options["views"].split(";")
	elif options.has("cam"):
		views = ["%s:%s:%s" % ["", options["cam"], options.get("look", "0,1,0")]]

	if views.is_empty():
		await _settle(50)
		_save(out)
	else:
		var camera := Camera3D.new()
		camera.fov = 70.0
		camera.far = 1000.0
		root.add_child(camera)
		camera.make_current()
		for i in views.size():
			var part := views[i].split(":")
			camera.global_position = _vector(part[1])
			camera.look_at(_vector(part[2]))
			await _settle(50 if i == 0 else 25)
			_save(out if part[0] == "" else out.path_join(part[0] + ".png"))
	quit()


func _settle(frames: int) -> void:
	for i in frames:
		await process_frame


func _save(path: String) -> void:
	root.get_texture().get_image().save_png(path)
	print("saved ", path)


func _vector(text: String) -> Vector3:
	var n := text.split_floats(",")
	return Vector3(n[0], n[1], n[2])


func _add_ground(main: Node) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(40, 1, 40)
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	mesh.mesh.size = Vector3(40, 1, 40)
	body.position.y = -0.5
	body.add_child(shape)
	body.add_child(mesh)
	main.add_child(body)
	if main.atmosphere == null:
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-45, 40, 0)
		sun.shadow_enabled = true
		main.add_child(sun)
		var env := WorldEnvironment.new()
		env.environment = Environment.new()
		env.environment.background_mode = Environment.BG_COLOR
		env.environment.background_color = Color(0.55, 0.6, 0.8)
		env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.environment.ambient_light_color = Color(0.7, 0.7, 0.9)
		env.environment.ambient_light_energy = 0.6
		env.environment.tonemap_mode = Environment.TONE_MAPPER_ACES
		main.add_child(env)
