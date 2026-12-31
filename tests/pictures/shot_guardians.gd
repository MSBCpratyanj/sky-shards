extends "res://tests/support/expansion_test.gd"
## Pictures of the guardians. --out=folder --only=grove,marsh: asleep, attacking and calmed in
## a court, or the last one over the spire at home. With --poses=sleep,idle,walk,wind,strike,calm: only
## the models, on a plain floor.

const Body = preload("res://scripts/guardians/body.gd")

const RADIUS := 8.0
const USUAL := { "out": ".", "only": "grove", "time": "10", "turn": "35", "name": "" }


func start() -> void:
	options.merge(USUAL)
	if not options.has("poses"):
		await super()


func _run() -> void:
	if options.has("poses"):
		await _models()
		Body.wait_for_all()
		return
	root.size = Vector2i(1280, 720)
	main.atmosphere.time_of_day = float(options["time"])
	main.atmosphere.day_minutes = 0.0
	main.creatures.spawning = false
	if main.hud and options.get("hud", "") == "":
		main.hud.visible = false
	for id: String in options["only"].split(","):
		await _scenes(id)


func _scenes(id: String) -> void:
	var g: Node3D = main.guardians
	var court: Node3D = main.ruins.of(id) if id != "skyheart" else main.world.get_node("Beacon")
	var at := court.global_transform if id != "skyheart" else Transform3D(Basis.IDENTITY, court.global_position)
	var far := 15.5 if id != "skyheart" else 19.0
	var up := 7.0 if id != "skyheart" else 9.0
	var player: CharacterBody3D = main.player
	var spot := at * Vector3(-3.6, 0.3, -5.0)
	if id == "skyheart":
		spot.y = main.world.ground_height(spot.x, spot.z) + 0.3
	player.global_position = spot
	view(at * Vector3(-5.0, 4.0, -far * 0.72), at * Vector3(0, 1.6, 3.0), 50.0)
	await frames(90)
	await save("%s%s_asleep" % [id, options["name"]])
	if id == "skyheart":
		main.progress.mark("frame")
		main.get_node("Spire").load_data({}) if main.has_node("Spire") else print("no spire node")
		g.awaken(id, at, RADIUS)
	else:
		main.progress.mark("puzzle " + id)
		court.wake_guardian()
	var f: Node3D = g.fight
	view(at * Vector3(-far * 0.62, up, -far * 0.78), at * Vector3(0, 1.6 if id != "storm" else 4.5, 0.5), 55.0 if id != "storm" else 72.0)
	var taken := 0
	var last := 0
	for i in 60 * 60:
		player.health = 100.0
		if i % 30 == 0 and f.here().length() > 6.5:
			player.global_position = spot
			player.velocity = Vector3.ZERO
		if id == "marsh":
			f.noise = 0.9
		if id == "skyheart" and f.voice >= 0 and f._rest <= 0.0 and f._stuck > 6.0 and f.voice < 4:
			for light: Dictionary in f.lights: # on to the next voice
				light["done"] = true
		await physics_frame
		var busy: bool = f.step == "play" and pose_ready(f)
		if id == "skyheart":
			busy = f.step == "play" and f.voice == taken and f._stuck > (2.6 if f.voice != 1 else 4.6)
		if busy and i - last > 150:
			last = i
			taken += 1
			await save("%s%s_attack_%d" % [id, options["name"], taken])
			if taken >= (3 if id != "skyheart" else 5):
				break
	if id == "grove":
		for root_: Dictionary in f.roots:
			root_["cared"] = 3
			root_["size"] = 1.0
	if id == "marsh":
		for pool: Dictionary in f.pools:
			pool["clear"] = true
			pool["node"].mesh = load("res://scripts/ruins/ruin_props.gd").basin(1.62, true)
	f._win()
	for i in 600:
		await physics_frame
		if f.step == "peace" and f.time > 2.6:
			break
	view(at * Vector3(-5.5, 4.6 if id != "skyheart" else 5.0, -far * 0.8), at * Vector3(0, 2.0 if id != "skyheart" else 5.0, 1.0), 50.0)
	await frames(3)
	await save("%s%s_calmed" % [id, options["name"]])
	var all := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	f.visible = false
	await frames(3)
	print("INFO %s: %d draw calls for the guardian and its court, of %d" % [id, all - RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), all])
	f.visible = true
	if DisplayServer.get_name() != "headless":
		var port := root.get_viewport_rid()
		RenderingServer.viewport_set_measure_render_time(port, true)
		for on: bool in [true, false]:
			f.visible = on
			await frames(20)
			var gpu := 0.0
			for i in 20:
				await process_frame
				gpu += RenderingServer.viewport_get_measured_render_time_gpu(port) / 20.0
			print("INFO %s: picture card %.1f ms %s it" % [id, gpu, "with" if on else "without"])
		f.visible = true
	while g.busy():
		await physics_frame


## Something is about to happen: a mark is more than half full.
func pose_ready(f: Node3D) -> bool:
	for mark: Dictionary in f.marks.circles + f.marks.strips:
		if not mark["stays"] and mark["left"] / mark["length"] < 0.35:
			return true
	return f.id == "hollow" and f._warm >= 1.0


func _models() -> void:
	root.size = Vector2i(1280, 720)
	root.add_child(load("res://scripts/core/gfx.gd").new())
	var sky: Node = load("res://scripts/sky/atmosphere.gd").new()
	sky.time_of_day = float(options["time"])
	sky.day_minutes = 0.0
	root.add_child(sky)
	var floor := MeshInstance3D.new()
	floor.mesh = PlaneMesh.new()
	floor.mesh.size = Vector2(300, 300)
	var ground := StandardMaterial3D.new()
	ground.albedo_color = Color(0.42, 0.40, 0.46)
	floor.material_override = ground
	root.add_child(floor)
	var camera := Camera3D.new()
	camera.fov = 34
	root.add_child(camera)
	camera.make_current()
	var poses: PackedStringArray = options["poses"].split(",")
	for id: String in options["only"].split(","):
		var begun := Time.get_ticks_msec()
		var bodies := []
		for i in poses.size():
			var statue := poses[i] in ["statue", "calmed"]
			var body := Body.new()
			root.add_child(body)
			body.setup(id, statue)
			if i == 0:
				var count := Body.triangles(id)
				print(id, " made in ", Time.get_ticks_msec() - begun, " ms, triangles ", count)
			body.position.x = (i - (poses.size() - 1) * 0.5) * 6.6
			body.rotation_degrees.y = 180.0 + float(options["turn"])
			if statue:
				body.dress()
				body.light_eyes(poses[i] == "calmed")
				continue
			body.pose.time = 1.0
			body.pose.sleep = 1.0 if poses[i] == "sleep" else 0.0
			match poses[i]:
				"walk":
					body.pose.walk = 1.0
					body.pose.phase = 0.2
				"wind":
					body.pose.wind = 1.0
				"strike":
					body.pose.strike = 1.0
				"calm":
					body.pose.calm = 1.0
					body.pose.extra["rest"] = 1.0
				"stagger":
					body.pose.stagger = 1.0
			for pair in options.get("extra", "").split(";", false):
				body.pose.extra[pair.get_slice(":", 0)] = float(pair.get_slice(":", 1))
			body.animate()
			bodies.append(body)
		var wide := poses.size() * 6.6
		camera.position = Vector3(0, 2.2 + wide * float(options.get("above", "0.10")), wide * 0.90)
		camera.look_at(Vector3(0, float(options.get("height", "2.3")), 0))
		for i in 14:
			await process_frame
		root.get_texture().get_image().save_png("%s/guardian_%s%s.png" % [options["out"], id, options["name"]])
		print("saved ", id)
		for child in root.get_children():
			if child is Body:
				child.queue_free()
		await process_frame
