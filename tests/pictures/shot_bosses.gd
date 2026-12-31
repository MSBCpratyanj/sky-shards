extends "res://tests/test_bosses.gd"
## Pictures of the bosses on a court of stone, always from the same places.
## tools\run_hidden.ps1 -GodotArgs "--fixed-fps 30 --script res://tests/pictures/shot_bosses.gd -- --only=sandmaw --out=C:/folder --show=wake,phases,attacks,open,end,hud,things"
## --show=speed measures the time of a picture in the fight instead: with --disable-vsync, without --fixed-fps, nothing else running.
## --attacks=burst,lunge only these; --every=0.4 seconds between the pictures of a sheet; --hour=22

const Pieces = preload("res://scripts/bosses/pieces.gd")
const MeshBuilder = preload("res://scripts/world/world_mesh.gd")

var out := ""
var eye: Camera3D
var id := ""
var _built := 0


func _run() -> void:
	out = options.get("out", "user://")
	DirAccess.make_dir_recursive_absolute(out)
	seed(4)
	_connect()
	main.atmosphere.time_of_day = float(options.get("hour", "10"))
	main.hud._set_help(false)
	_hall()
	eye = Camera3D.new()
	eye.far = 900.0
	root.add_child(eye)
	bosses.rules["all"]["harm_per_level"] = 0.0
	for one: String in String(options.get("only", "sandmaw,rimehorn,cinderjaw")).split(","):
		id = one
		for what: String in String(options.get("show", "phases,attacks")).split(","):
			await call("_show_" + what)
			bosses.send_away()
			await wait(90)


## A round floor of slabs with a wall and pillars, about as a dungeon would have it.
func _hall() -> void:
	var m := MeshBuilder.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for ring in 9:
		var count := 6 + ring * 6
		for i in count:
			var a := TAU * i / count
			var b := TAU * (i + 1) / count
			var near := ring * 3.0 + 0.04
			var far := (ring + 1) * 3.0 - 0.04
			var tone := Color(0.36, 0.35, 0.37).darkened(rng.randf() * 0.22)
			tone.a = 0.0
			var p := func(angle: float, r: float) -> Vector3: return Vector3(cos(angle) * r, 0.0, sin(angle) * r)
			var gap := 0.03 / (ring + 1.0)
			Pieces._face(m, p.call(a + gap, near), p.call(b - gap, near), p.call(b - gap, far), Vector3.UP, tone)
			Pieces._face(m, p.call(a + gap, near), p.call(b - gap, far), p.call(a + gap, far), Vector3.UP, tone)
	for i in 24:
		var out_ := Vector3(cos(TAU * i / 24.0), 0, sin(TAU * i / 24.0))
		Pieces._stone(m, out_ * (RADIUS + 5.0) + Vector3.UP * rng.randf_range(2.0, 4.0), Vector3(3.2, rng.randf_range(6.0, 9.0), 2.0), Color(0.30, 0.29, 0.33, 0.0), Color(0, 0, 0, 0), rng)
	var view := MeshInstance3D.new()
	view.mesh = ArrayMesh.new()
	m.add_raw(view.mesh, Pieces.material())
	floor_.add_child(view)
	var dark := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = RADIUS + 8.0
	disc.bottom_radius = RADIUS + 8.0
	disc.height = 0.5
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(0.10, 0.10, 0.12)
	paint.roughness = 1.0
	disc.material = paint
	dark.mesh = disc
	dark.position.y = -0.27
	floor_.add_child(dark)


## Ready to fight in this phase, but it waits.
func _begin(phase := 1) -> Node3D:
	still = true
	await enter(id, int(bosses.rules["bosses"][id]["level"]), 0)
	main.hud.visible = false
	var f: Node3D = bosses.fight
	while f.part == "wake":
		await wait(1)
	for i in phase - 1:
		f.hurt(99999.0, player.global_position, player)
		while f.part == "turn":
			await _hold(f)
	f._rest = 9999.0
	for i in 40:
		await _hold(f)
	return f


## Nobody dies for a picture.
func _hold(f: Node3D) -> void:
	player.health = player.most_health()
	if is_instance_valid(f) and f.part == "rest":
		f._rest = 9999.0
	await wait(1)


func shoot(name_: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_viewport().get_texture().get_image()
	image.save_png(out.path_join("%s_%s.png" % [id, name_]))


func look(f: Node3D, from: Vector3, to_height := 1.9, fov := 50.0) -> void:
	var middle: Vector3 = f.court.global_transform * Vector3(f.spot.x, 0, f.spot.y)
	var turn: Basis = f.court.global_basis * Basis(Vector3.UP, f.yaw)
	eye.fov = fov
	eye.global_position = middle + turn * from
	eye.look_at(middle + Vector3.UP * to_height)
	eye.make_current()


func _show_phases() -> void:
	for phase in [1, 2, 3]:
		var f: Node3D = await _begin(phase)
		for view: Array in [["front", Vector3(3.5, 2.2, -10.5)], ["side", Vector3(-11.5, 3.2, -2.0)], ["back", Vector3(5.5, 5.0, 9.5)]]:
			look(f, view[1])
			for i in 8:
				await _hold(f)
			await shoot("phase%d_%s" % [phase, view[0]])
		bosses.send_away()
		await wait(90)


func _show_wake() -> void:
	bosses.show_entrance = true
	still = true
	await enter(id, int(bosses.rules["bosses"][id]["level"]), 0)
	await _sheet("wake", 0.35, func() -> bool: return bosses.fight.part == "wake", false)
	bosses.show_entrance = false


## Each attack as a sheet, seen by the player.
func _show_attacks() -> void:
	var info: Dictionary = bosses.rules["bosses"][id]
	var wanted: PackedStringArray = String(options.get("attacks", ",".join(info["attacks"].keys()))).split(",")
	for phase in [1, 3]:
		var f: Node3D = await _begin(phase)
		for attack: String in wanted:
			var phases: Array = info["attacks"][attack].get("phases", [1, 2, 3])
			if (3 if 3 in phases and not 1 in phases else 1) != phase:
				continue
			stand_at(f.court.global_transform * (Vector3(f.spot.x, 0.1, f.spot.y) + Vector3(-f.spot.x, 0, -f.spot.y).normalized() * 8.5 if f.spot.length() > 3.0 else Vector3(0, 0.1, 9)))
			for i in 25:
				await _hold(f)
			f._start(attack)
			await _sheet("attack_" + attack, float(options.get("every", "0.4")), func() -> bool: return is_instance_valid(f) and f.part == "attack")
			while f.part != "rest":
				await _hold(f)
			f.close_weak()
		bosses.send_away()
		await wait(90)


func _show_open() -> void:
	var f: Node3D = await _begin(1)
	f.expose(6.0)
	for i in 30:
		await _hold(f)
	look(f, Vector3(3.5, 2.2, -10.5))
	await wait(3)
	await shoot("open_front")
	f._stagger()
	for i in 40:
		await _hold(f)
	look(f, Vector3(-8.5, 3.0, -7.0))
	await wait(3)
	await shoot("stagger")


func _show_end() -> void:
	var f: Node3D = await _begin(3)
	f.hurt(999999.0, player.global_position, player)
	look(f, Vector3(6.0, 3.6, -13.0))
	await _sheet("end", 0.5, func() -> bool: return bosses.fight != null and bosses.fight.part == "end", false)
	await wait(200)


## The trophies as building parts, and what the bosses leave (five times as large) behind them.
func _show_things() -> void:
	var shapes := preload("res://scripts/building/part_shapes.gd")
	var models := preload("res://scripts/weapons/weapon_models.gd")
	var made: Array[Node3D] = []
	var all := ["sandmaw", "rimehorn", "cinderjaw"]
	for i in all.size():
		var one := MeshInstance3D.new()
		one.mesh = shapes.get_shape("trophy_" + all[i], "stone")["mesh"]
		one.position = Vector3(i * 2.2 - 2.2, 0, 8)
		one.rotation.y = 0.4
		var small := MeshInstance3D.new()
		small.mesh = models.piece(bosses.rules["bosses"][all[i]]["trophy"])
		small.position = Vector3(i * 2.2 - 2.2, 3.4, 7)
		small.scale = Vector3.ONE * 4.0
		made.append_array([one, small])
	for one in made:
		floor_.add_child(one)
	main.hud.visible = false
	eye.fov = 45.0
	eye.global_position = floor_.global_transform * Vector3(0, 2.6, 15.0)
	eye.look_at(floor_.global_transform * Vector3(0, 2.0, 8))
	eye.make_current()
	await wait(30)
	await shoot("things")
	for one in made:
		one.free()


func _show_hud() -> void:
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080)]:
		root.size = size
		var f: Node3D = await _begin(2)
		main.hud.visible = true
		f.r.health = f.r.full * 0.52
		f.stagger = 0.55
		f.expose(6.0)
		player.get_camera().make_current()
		for i in 30:
			_face(f.middle())
			await _hold(f)
		await shoot("hud_%d" % size.x)
		bosses.send_away()
		await wait(90)
	root.size = Vector2i(1280, 720)


## Pictures in a row while `going` is true, twelve at most, seen by the player unless `own` is false.
func _sheet(name_: String, every: float, going: Callable, own := true) -> void:
	var small := Vector2i(640, 360)
	var pics: Array[Image] = []
	var frames := maxi(roundi(every * 60.0), 1)
	var f: Node3D = bosses.fight
	var again := 0
	while going.call() and again < 1500:
		player.health = player.most_health()
		if own and is_instance_valid(f):
			player.get_camera().make_current()
			_face(f.middle())
		if again % frames == 0:
			await RenderingServer.frame_post_draw
			var image := root.get_viewport().get_texture().get_image()
			image.resize(small.x, small.y, Image.INTERPOLATE_BILINEAR)
			image.convert(Image.FORMAT_RGB8)
			pics.append(image)
		again += 1
		await wait(1)
	var most := 12
	var step := maxi(ceili(pics.size() / float(most)), 1)
	var shown: Array[Image] = []
	for i in range(0, pics.size(), step):
		shown.append(pics[i])
	if shown.is_empty():
		return
	var rows := ceili(shown.size() / 3.0)
	var sheet := Image.create(small.x * 3, small.y * rows, false, Image.FORMAT_RGB8)
	for i in shown.size():
		sheet.blit_rect(shown[i], Rect2i(Vector2i.ZERO, small), Vector2i(i % 3 * small.x, i / 3 * small.y))
	sheet.save_png(out.path_join("%s_%s.png" % [id, name_]))
	print("INFO %s %s: %.1f s, %d pictures, every %.2f s" % [id, name_, again / 60.0, shown.size(), every * step])


## The time of a picture while the player fights, and without the boss on the same court.
func _show_speed() -> void:
	still = true
	stand_at(floor_.global_transform * Vector3(0, 0.2, RADIUS * 0.6))
	player.get_camera().make_current()
	_face(floor_.global_position + Vector3.UP * 2.0)
	await create_timer(3.0).timeout
	print("BENCH %s court alone %s" % [id, await _measure(6.0, null)])
	await enter(id, int(bosses.rules["bosses"][id]["level"]), 0)
	main.hud.visible = true
	var f: Node3D = bosses.fight
	for phase in [1, 2, 3]:
		await create_timer(3.5).timeout
		print("BENCH %s phase %d %s" % [id, phase, await _measure(22.0, f)])
		if phase < 3:
			f.hurt(99999.0, player.global_position, player)


## What costs the graphics card its time while the boss stands there: everything in turns, so that other programs disturb all alike.
func _show_cost() -> void:
	var f: Node3D = await _begin(int(options.get("phase", "1")))
	player.get_camera().make_current()
	var view := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(view, true)
	var all := {
		"all": func(_on: bool) -> void: main.hud.visible = true,
		"no display": func(on: bool) -> void: main.hud.visible = on,
		"no boss": func(on: bool) -> void: f.body.visible = on,
		"no shadow of it": func(on: bool) -> void:
			for mesh: MeshInstance3D in f.body._body_meshes:
				mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
		"no court": func(on: bool) -> void: f.court.visible = on,
	}
	var sums := {}
	for round_ in 14:
		for what: String in all:
			all[what].call(false)
			for i in 24:
				player.health = player.most_health()
				_face(f.middle())
				await process_frame
				if i >= 8:
					sums.get_or_add(what, []).append(RenderingServer.viewport_get_measured_render_time_gpu(view))
			all[what].call(true)
	for what: String in sums:
		sums[what].sort()
		print("BENCH %s %s: graphics card %.2f ms (middle), %.2f (a quarter is under)" % [id, what, sums[what][sums[what].size() / 2], sums[what][sums[what].size() / 4]])


func _measure(seconds: float, f: Node3D) -> String:
	var times: Array[float] = []
	var from := Time.get_ticks_usec()
	var last := from
	var view := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(view, true)
	var parts := { "gpu": 0.0, "draw": 0.0, "process": 0.0, "physics": 0.0 }
	var worst := {} # attack -> [sum, count]
	while Time.get_ticks_usec() - from < seconds * 1e6:
		if f and is_instance_valid(f):
			player.health = player.most_health()
			_face(f.middle())
		await process_frame
		var t := Time.get_ticks_usec()
		times.append((t - last) / 1000.0)
		last = t
		parts["gpu"] += RenderingServer.viewport_get_measured_render_time_gpu(view)
		parts["draw"] += RenderingServer.viewport_get_measured_render_time_cpu(view) + RenderingServer.get_frame_setup_time_cpu()
		parts["process"] += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		parts["physics"] += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
		var built := 0
		for kind in [Performance.PIPELINE_COMPILATIONS_CANVAS, Performance.PIPELINE_COMPILATIONS_MESH, Performance.PIPELINE_COMPILATIONS_SURFACE, Performance.PIPELINE_COMPILATIONS_DRAW, Performance.PIPELINE_COMPILATIONS_SPECIALIZATION]:
			built += int(Performance.get_monitor(kind))
		if times[-1] > 60.0 and f and is_instance_valid(f):
			print("BENCH    stopped for %.0f ms in %s after %.2f s, %d new pipelines" % [times[-1], f.attacking if f.attacking != "" else f.part, f.since() if f.attacking != "" else f.part_time, built - _built])
		_built = built
		if f and is_instance_valid(f):
			var what: String = f.attacking if f.attacking != "" else f.part
			var one: Array = worst.get_or_add(what, [0.0, 0, 0.0])
			one[0] += times[-1]
			one[1] += 1
			one[2] += RenderingServer.viewport_get_measured_render_time_gpu(view)
	for what: String in worst:
		print("BENCH    %s: %.1f ms, graphics card %.1f, %d pictures" % [what, worst[what][0] / worst[what][1], worst[what][2] / worst[what][1], worst[what][1]])
	print("BENCH    graphics card %.2f ms, drawing %.2f, process %.2f, physics %.2f" % [parts["gpu"] / times.size(), parts["draw"] / times.size(), parts["process"] / times.size(), parts["physics"] / times.size()])
	times.sort()
	var sum := 0.0
	for t in times:
		sum += t
	return "mean %.2f ms, middle %.2f, 95 %% under %.2f, 99 %% under %.2f, longest %.1f, %d draw calls" % [sum / times.size(), times[times.size() / 2], times[int(times.size() * 0.95)], times[int(times.size() * 0.99)], times[-1], RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)]
