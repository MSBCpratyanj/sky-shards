extends SceneTree
## What each part of the large island costs: hides one after the other and compares the time of the graphics card.
## tools\run_hidden.ps1 -GodotArgs "--disable-vsync --script res://tests/speed/land_cost.gd -- --at=4,40,0"

const FRAMES := 45


func _initialize() -> void:
	var at := Vector3(4, 40, 0)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--at="):
			var n := arg.trim_prefix("--at=").split_floats(",")
			at = Vector3(n[0], n[1], n[2])
	create_timer(58.0).timeout.connect(quit.bind(2))
	await process_frame
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	main.creatures.spawning = false
	main.gfx.apply_preset("medium")
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	var land: Node3D = main.world.land
	for kind: String in main.world._kinds:
		var variant: Dictionary = main.world._kinds[kind][2][0]
		print("INFO %-12s near %d, far %d, distant %d" % [kind, _count(variant["near"]), _count(variant.get("far", variant["near"])), _count(variant.get("distant", variant.get("far", variant["near"])))])
	main.player.global_position = Vector3(at.x, land.height_at(at.x, at.y) + 0.3, at.y)
	main.player._pivot.rotation = Vector3(-0.1, at.z, 0)
	await create_timer(4.0).timeout
	var groups := { "small plants": [land.flora], "grass": [land.grass], "trees and rocks far away": land.field.get_children().filter(func(n: Node) -> bool: return n is MultiMeshInstance3D),
			"trees and rocks nearby": land.field.get_children().filter(func(n: Node) -> bool: return n is StaticBody3D), "ground": land.get_children().filter(func(n: Node) -> bool: return n is MeshInstance3D),
			"middle of home": main.world.get_children().filter(func(n: Node) -> bool: return n.is_in_group("harvestable")), "other islands": main.world.sky_islands, "far scenery": main.world.scenery.map(func(e: Array) -> Node: return e[0]),
			"creatures": [main.creatures], "ruins": [main.ruins], "hud": [main.hud] }
	for label: String in groups:
		var with_it := await _time()
		var before := [Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)]
		for node: Variant in groups[label]:
			if node and is_instance_valid(node):
				node.visible = false
		var without := await _time()
		print("COST %-26s %5.2f ms of %5.2f | draws %4d | tris %5dk" % [label, with_it - without, with_it, before[0] - Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), (before[1] - Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)) / 1000])
		for node: Variant in groups[label]:
			if node and is_instance_valid(node):
				node.visible = true
	quit()


func _count(mesh: Mesh) -> int:
	return mesh.get_faces().size() / 3


## The middle one of many frames.
func _time() -> float:
	var times: Array[float] = []
	for i in FRAMES + 6:
		await process_frame
		if i >= 6:
			times.append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
	times.sort()
	return times[times.size() / 2]
