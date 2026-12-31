extends "res://tests/support/creature_test.gd"
## What twelve creatures in front of the camera cost per frame, and which part of them. Needs a window:
## tools\run_hidden.ps1 -Limit 110 -GodotArgs "--disable-vsync --script res://tests/speed/creature_frame.gd -- --preset=medium"
## Every state is measured several times in turn, as the computer is never quite free. Milliseconds: the graphics card,
## the renderer, and the scripts of the creatures.
## --states=nobody,creatures,as_it_was,no_shadows to measure only some.

const Rig = preload("res://scripts/creatures/rig.gd")

const MEASURE := 0.9
const ROUNDS := 4

var list := []
var sums := {}


func _run() -> void:
	main.gfx.apply_preset(options.get("preset", "medium"))
	clear()
	place(open_place(5.0) + Vector3(0, 0.1, 0))
	player._pivot.rotation = Vector3(-0.2, 0, 0)
	print("INFO %s, %s" % [RenderingServer.get_current_rendering_method(), RenderingServer.get_video_adapter_name()])
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	var ids := kinds()
	for i in 12:
		var at := player.global_position + Vector3(i % 4 * 3.4 - 5.0, 1.0, -4.0 - i / 4 * 3.6)
		var c := friend(ids[i * ids.size() / 12], at)
		var ground: Vector3 = c.ground(at, 6.0, 8.0)
		if ground.is_finite():
			c.global_position = ground
		c.r.saddle = { "uid": "s%d" % i, "species": c.r.species, "tier": 2, "wear": 100.0 }
		c.dress()
		c.set_nest(c.global_position)
		c._until = 1e9 # stands still
		list.append(c)
	await create_timer(2.0).timeout
	if options.has("out"):
		await process_frame
		root.get_texture().get_image().save_png(options["out"].path_join("creature_frame%s.png" % options.get("name", "")))
	var states := {
		"as it was": [_as_it_was, _as_it_is],
		"creatures": [func() -> void: pass, func() -> void: pass],
		"nobody": [func() -> void: _seen(false), func() -> void: _seen(true)],
		"no shadows": [func() -> void: each(func(m: MeshInstance3D) -> void: m.set_meta("shadow", m.cast_shadow); m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF),
				func() -> void: each(func(m: MeshInstance3D) -> void: m.cast_shadow = m.get_meta("shadow"))],
		"lod 1.0": [func() -> void: each(func(m: MeshInstance3D) -> void: m.lod_bias = 1.0), func() -> void: each(func(m: MeshInstance3D) -> void: m.lod_bias = Rig.DETAIL)],
		"lod 0.25": [func() -> void: each(func(m: MeshInstance3D) -> void: m.lod_bias = 0.25), func() -> void: each(func(m: MeshInstance3D) -> void: m.lod_bias = Rig.DETAIL)],
		"cull back": [func() -> void: _shader("cull_disabled", "cull_back"), _own_shader],
		"fading": [func() -> void: _shader("res://shaders/creatures/creature.gdshader\"", "", "res://shaders/creatures/creature_fading.gdshader"), _own_shader],
		"no poses": [func() -> void: creatures.set_process(false), func() -> void: creatures.set_process(true)],
		"no saddles": [func() -> void: for c in list: c.rig.dress({}, {}), func() -> void: for c in list: c.dress()],
	}
	var chosen: PackedStringArray = options.get("states", ",".join(states.keys())).replace("_", " ").split(",")
	for turn in ROUNDS:
		for state in chosen:
			(states[state][0] as Callable).call()
			await measure(state)
			(states[state][1] as Callable).call()
	for state in chosen:
		var row: Array = sums[state]
		var middle := func(i: int) -> float:
			var values := row.map(func(r: Array) -> float: return r[i])
			values.sort()
			return (values[1] + values[2]) * 0.5
		print("BENCH %-12s frame %5.2f ms | gpu %5.2f | renderer %4.2f | creatures' scripts %5.2f | draws %d | tris %dk" % [state, middle.call(0), middle.call(1), middle.call(2), middle.call(3), middle.call(4), middle.call(5)])


func each(what: Callable) -> void:
	for c in list:
		for mesh: MeshInstance3D in c.rig.skeleton.find_children("*", "MeshInstance3D", true, false):
			what.call(mesh)


## Before December 2026: a pose in every frame, finer meshes, and a skin that can leave out pixels.
func _as_it_was() -> void:
	Rig.calm_step = 0.0
	each(func(m: MeshInstance3D) -> void:
		m.set_meta("bias", m.lod_bias)
		m.lod_bias = 1.0)
	_shader("fading", "", "res://shaders/creatures/creature_fading.gdshader")


func _as_it_is() -> void:
	Rig.calm_step = 1.0 / 25.0
	each(func(m: MeshInstance3D) -> void: m.lod_bias = m.get_meta("bias"))
	_own_shader()


func _seen(yes: bool) -> void:
	creatures.set_process(yes)
	for c in list:
		c.visible = yes


var _changed := {} # shader -> the changed one

func _shader(from: String, to: String, other := "") -> void:
	each(func(m: MeshInstance3D) -> void:
		var look: ShaderMaterial = m.material_override
		if not look.has_meta("own") and look.shader.resource_path == "res://shaders/creatures/creature.gdshader":
			look.set_meta("own", look.shader)
			if not _changed.has(from):
				_changed[from] = Shader.new()
				if other != "":
					_changed[from] = load(other)
				else:
					_changed[from].code = look.shader.code.replace(from, to)
			look.shader = _changed[from])


func _own_shader() -> void:
	each(func(m: MeshInstance3D) -> void:
		if m.material_override.has_meta("own"):
			m.material_override.shader = m.material_override.get_meta("own")
			m.material_override.remove_meta("own"))


func measure(state: String) -> void:
	await create_timer(0.35).timeout
	var view := root.get_viewport_rid()
	var rows := [[], [], [], []]
	var begin := Time.get_ticks_usec()
	var last := begin
	while last - begin < MEASURE * 1e6:
		await process_frame
		var now := Time.get_ticks_usec()
		rows[0].append((now - last) / 1000.0)
		last = now
		rows[1].append(RenderingServer.viewport_get_measured_render_time_gpu(view))
		rows[2].append(RenderingServer.viewport_get_measured_render_time_cpu(view) + RenderingServer.get_frame_setup_time_cpu())
	for i in 20: # the scripts by themselves
		var t := Time.get_ticks_usec()
		if creatures.is_processing():
			creatures._process(1.0 / 60.0)
		rows[3].append((Time.get_ticks_usec() - t) / 1000.0)
	var result := []
	for times: Array in rows:
		times.sort()
		result.append(times[times.size() / 2])
	result.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	result.append(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0)
	(sums.get_or_add(state, []) as Array).append(result)
