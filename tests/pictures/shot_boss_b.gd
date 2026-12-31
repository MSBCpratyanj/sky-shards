extends "res://tests/support/expansion_test.gd"
## Photographs the fights with the Mycel Matron, Tidecrown and Facet, and measures what they cost.
## tools\run_hidden.ps1 -GodotArgs "--script res://tests/pictures/shot_boss_b.gd -- --out=C:/folder --only=facet"
## Files: <id>_<phase>_<attack>_<tenths>.png. --shots=1:open:1.0,3:waltz:2.5 takes others than the list; open, stagger, rest, wake,
## turn and end are parts of the fight, all else are attacks. --view=side|player|near, --time=16.6
## --bench: the fight goes on by itself for --seconds=20 in each phase and the frame time is told (vsync off).

const RADIUS := 20.0
const Pieces = preload("res://scripts/bosses/pieces.gd")
const MeshBuilder = preload("res://scripts/world/world_mesh.gd")
const LISTS := {
	"mycel_matron": "1:wake:2.6,1:rest:1,1:sweep:1.35,1:roots:1.75,1:spores:2.6,1:brood:1.7,1:open:1.5,2:stamp:3.0,2:stamp:3.75,2:sleep:3.6,3:waltz:1.9,3:stagger:1.5,3:end:2.6",
	"tidecrown": "1:wake:1.6,1:rest:1,1:sweep:1.2,1:pin:1.4,1:open:1.5,1:rush:1.5,1:bubbles:3.4,2:geysers:2.6,2:tide:4.0,3:spin:2.0,3:stagger:1.5,3:end:2.6",
	"facet": "1:wake:1.4,1:rest:1,1:fist:1.1,1:split:3.4,1:mirrors:3.1,1:open:1.5,2:turn:1.0,2:rest:1,2:pounce:1.4,2:copies:4.0,2:open:1.5,3:rest:1,3:rain:2.4,3:wheel:1.9,3:split:3.4,3:open:1.5,3:end:2.6",
}

var camera: Camera3D
var floor_: Node3D
var f: Node3D


func _run() -> void:
	var out: String = options.get("out", "")
	main.atmosphere.time_of_day = float(options.get("time", "16.6"))
	main.atmosphere.day_minutes = 0.0
	main.creatures.spawning = false
	main.bosses.show_entrance = false
	print("INFO %s | %s" % [RenderingServer.get_current_rendering_method(), RenderingServer.get_video_adapter_name()])
	_make_court()
	camera = Camera3D.new()
	camera.fov = 54.0
	camera.far = 900.0
	root.add_child(camera)
	for id: String in options.get("only", "mycel_matron,tidecrown,facet").split(","):
		if id == "trophies":
			await _trophies(out)
			continue
		if options.has("bench"):
			await _bench(id)
			continue
		main.hud.visible = options.get("view", "") == "player"
		main.hud._set_help(false)
		for shot: String in options.get("shots", LISTS[id]).split(","):
			var p := shot.split(":")
			await _take(id, int(p[0]), p[1], float(p[2]))
			root.get_texture().get_image().save_png(out.path_join("%s_%s_%s_%02d.png" % [id, p[0], p[1], roundi(float(p[2]) * 10)]))
	quit(0)


func _make_court() -> void:
	floor_ = Node3D.new()
	main.add_child(floor_)
	floor_.global_transform = Transform3D(Basis(Vector3.UP, 0.6), Vector3(30, 120, -40))
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var disc := CylinderShape3D.new()
	disc.radius = RADIUS + 12.0
	disc.height = 2.0
	shape.shape = disc
	shape.position.y = -1.0
	body.add_child(shape)
	floor_.add_child(body)
	# Slabs of dark stone and a ring of rocks, as in a dungeon.
	var m := MeshBuilder.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for ring in 10:
		var count := 6 + ring * 6
		for i in count:
			var a := TAU * i / count
			var b := TAU * (i + 1) / count
			var near := ring * 3.0 + 0.04
			var far := (ring + 1) * 3.0 - 0.04
			var gap := 0.03 / (ring + 1.0)
			var tone := Color(0.33, 0.32, 0.35).darkened(rng.randf() * 0.22)
			tone.a = 0.0
			var p := func(angle: float, r: float) -> Vector3: return Vector3(cos(angle) * r, 0.0, sin(angle) * r)
			Pieces._face(m, p.call(a + gap, near), p.call(b - gap, near), p.call(b - gap, far), Vector3.UP, tone)
			Pieces._face(m, p.call(a + gap, near), p.call(b - gap, far), p.call(a + gap, far), Vector3.UP, tone)
	for i in 34:
		var way := Vector3(cos(TAU * i / 34.0), 0, sin(TAU * i / 34.0))
		Pieces._stone(m, way * (RADIUS + 7.0) + Vector3.UP * rng.randf_range(4.0, 7.0), Vector3(3.4, rng.randf_range(11.0, 16.0), 2.6), Color(0.27, 0.26, 0.31, 0.0), Color(0, 0, 0, 0), rng)
	var view := MeshInstance3D.new()
	view.mesh = ArrayMesh.new()
	m.add_raw(view.mesh, Pieces.material())
	floor_.add_child(view)
	var dark := MeshInstance3D.new()
	var under := CylinderMesh.new()
	under.top_radius = RADIUS + 10.0
	under.bottom_radius = RADIUS + 10.0
	under.height = 0.5
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(0.09, 0.09, 0.11)
	paint.roughness = 1.0
	under.material = paint
	dark.mesh = under
	dark.position.y = -0.27
	floor_.add_child(dark)


func _stand(at: Vector2) -> void:
	var player: CharacterBody3D = main.player
	player.velocity = Vector3.ZERO
	player.global_position = floor_.global_transform * Vector3(at.x, 0.1, at.y)
	player._previous_position = player.global_position
	player.health = player.most_health()


func _wake(id: String, phase: int) -> void:
	main.bosses._clear()
	await _frames(3)
	_stand(Vector2(0, 7.5))
	main.bosses.awaken(id, floor_.global_transform, RADIUS, 10, 0)
	f = main.bosses.fight
	f.spot = Vector2(0, -2.0)
	f.yaw = PI
	f._snap()
	for n in range(2, phase + 1):
		f.phase = n
		f.turned(n)
	f._queue.clear()
	if phase > 1:
		f.court.clear()


func _take(id: String, phase: int, what: String, at: float) -> void:
	await _wake(id, phase)
	if options.get("view", "") == "player":
		main.player.get_camera().make_current()
	else:
		camera.make_current()
	if what != "wake":
		for i in 6000: # through the entrance
			if f.part != "wake":
				break
			f.part_time += 0.05
			await _frames(1)
		f._rest = 1e9
		await _until(func() -> bool: return f.part_time > 1.2)
	match what:
		"wake", "rest": pass
		"open": f.expose(9.0)
		"stagger": f._stagger()
		"turn":
			f.phase = phase - 1
			f._turn()
		"end":
			f.r.health = 1.0
			f.phase = 3
			f.hurt(1e6, main.player.global_position, main.player)
		_: f._start(what)
	var from: float = f.part_time
	await _until(func() -> bool: return (f._attack_time if what == f.attacking else f.part_time - (0.0 if what != "rest" else from)) >= at)


## What they leave: the trophies as building parts, and before them the things that lie there.
func _trophies(out: String) -> void:
	main.hud.visible = false
	_stand(Vector2(0, 14.0))
	var i := 0
	for id: String in ["mycel_matron", "tidecrown", "facet"]:
		var part := MeshInstance3D.new()
		part.mesh = load("res://scripts/building/part_shapes.gd").get_shape("trophy_" + id, "stone")["mesh"]
		part.position = Vector3(i * 1.8 - 1.8, 0, 0)
		floor_.add_child(part)
		var thing := MeshInstance3D.new()
		thing.mesh = load("res://scripts/weapons/weapon_models.gd").piece(main.bosses.rules["bosses"][id]["trophy"])
		thing.position = Vector3(i * 1.8 - 1.8, 0.3, 1.2)
		floor_.add_child(thing)
		i += 1
	var row := HBoxContainer.new() # their pictures in the menus
	root.add_child(row)
	for id: String in ["matron_gill", "reef_pearl", "prism_heart", "charm_gill", "charm_prism", "charm_feather"]:
		row.add_child(load("res://scripts/ui/hud_style.gd").picture(load("res://scripts/ui/hud_style.gd").resource_icon(id), 110.0))
	camera.make_current()
	camera.global_position = floor_.global_transform * Vector3(0.6, 2.3, 5.2)
	camera.look_at(floor_.global_transform * Vector3(0, 0.75, 0))
	await _frames(40)
	root.get_texture().get_image().save_png(out.path_join("trophies.png"))


func _until(ready: Callable) -> void:
	for i in 3000:
		if not is_instance_valid(f) or ready.call():
			break
		await _frames(1)


func _frames(count: int) -> void:
	for i in count:
		await process_frame
		main.player.health = main.player.most_health()
		if f != null and is_instance_valid(f) and f.is_inside_tree():
			if options.get("view", "") != "player":
				_aim()
			else:
				var to: Vector3 = f.global_position - main.player.global_position
				main.player._pivot.rotation = Vector3(0.02, atan2(-to.x, -to.z), 0)


func _aim() -> void:
	var tall: float = f.info["size"][1]
	var boss: Vector3 = f.court.place(f.spot, tall * 0.42)
	var near: bool = options.get("view", "") == "near"
	var middle: Vector3 = boss.lerp(main.player.global_position + Vector3.UP, 0.0 if near else 0.30)
	var way: Vector3 = floor_.global_basis * Vector3(0.62, 0.30, 1.0).normalized()
	camera.global_position = middle + way * (tall * (0.85 if near else 1.35) + (2.0 if near else 3.0))
	camera.look_at(middle)


## The fight by itself with a player who stands there, in the view of the player.
func _bench(id: String) -> void:
	main.gfx.apply_preset(options.get("preset", "medium"))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	main.player.get_camera().make_current()
	_stand(Vector2(0, 9.0))
	main.player._pivot.rotation = Vector3(-0.05, floor_.global_rotation.y, 0)
	main.bosses._clear()
	await create_timer(3.0).timeout
	await _measure("%s: empty court" % id, 5.0)
	for phase in [1, 2, 3]:
		await _wake(id, phase)
		await create_timer(5.0).timeout
		await _measure("%s: phase %d" % [id, phase], float(options.get("seconds", "20")))


func _measure(name_: String, seconds: float) -> void:
	var times := PackedFloat32Array()
	var gpu := 0.0
	var last := Time.get_ticks_usec()
	var start := last
	while Time.get_ticks_usec() - start < seconds * 1e6:
		await process_frame
		var here := Time.get_ticks_usec()
		times.append((here - last) / 1000.0)
		last = here
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())
		main.player.health = main.player.most_health()
		if f != null and is_instance_valid(f) and f.is_inside_tree(): # keeps it in the picture
			var to: Vector3 = f.global_position - main.player.global_position
			main.player._pivot.rotation.y = atan2(-to.x, -to.z)
	var sum := 0.0
	for t in times:
		sum += t
	times.sort()
	print("BENCH %s: %.2f ms (%.0f fps), middle %.2f ms, slowest 1 %% %.1f ms, gpu %.2f ms, draws %d, triangles %d" % [name_, sum / times.size(), 1000.0 * times.size() / sum, times[times.size() / 2], times[int(times.size() * 0.99)], gpu / times.size(), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
