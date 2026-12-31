extends "res://tests/support/expansion_test.gd"
## Each ruin from the air, from its gate, from its court and close to its core. --only=grove for one of them, --night,
## --solved, --views=air,court,gate,core. --kit shows the modules of scripts/ancient/kit.gd on a plate instead.

const Kit = preload("res://scripts/ancient/kit.gd")

const VIEWS := {
	"air": [Vector3(17, 13, -24), Vector3(0, 0, 0), 60.0],
	"court": [Vector3(1.0, 2.6, -11.5), Vector3(-0.5, 1.6, 6), 70.0],
	"gate": [Vector3(5.5, 2.4, -20.0), Vector3(-0.5, 2.2, 0), 65.0],
	"core": [Vector3(-3.5, 2.6, 4.2), Vector3(1.2, 2.0, 12.5), 70.0],
	"left": [Vector3(3.0, 2.8, 1.0), Vector3(-11, 1.0, 3.0), 75.0],
	"right": [Vector3(-3.0, 2.8, -1.0), Vector3(11, 1.0, 1.0), 75.0],
}


func _run() -> void:
	main.hud.visible = false
	main.atmosphere.time_of_day = 22.0 if options.has("night") else 10.0
	if options.has("kit"):
		await _kit()
		return
	var views: PackedStringArray = options.get("views", "air,gate,court,core").split(",")
	for one: Node3D in main.ruins.sanctums:
		if options.has("only") and not one.id in options["only"].split(","):
			continue
		if options.has("solved"):
			main.progress.mark("puzzle " + one.id)
			one._open = 0.99
			one.refresh()
		_count(one)
		stand(one, Vector3(2.0, 0.2, -5.0))
		for name_ in views:
			var spec: Array = VIEWS[name_]
			view(one.to_global(spec[0]), one.to_global(spec[1]), spec[2])
			await frames(45)
			await save(one.id + "_" + name_)
			print("INFO %s %s: %d draws, %d triangles in the whole picture" % [one.id, name_, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])


## Everything that a ruin is made of.
func _count(one: Node3D) -> void:
	var triangles := 0
	var draws := 0
	for node: Node in one.find_children("*", "GeometryInstance3D", true, false):
		if one._sleeper and one._sleeper.is_ancestor_of(node) or not (node as Node3D).is_visible_in_tree():
			continue
		var mesh: Mesh = node.multimesh.mesh if node is MultiMeshInstance3D else node.mesh
		var times: int = node.multimesh.instance_count if node is MultiMeshInstance3D else 1
		for i in mesh.get_surface_count():
			draws += 1
			triangles += times * (mesh.surface_get_array_index_len(i) if mesh is ArrayMesh else 300) / 3
	print("INFO %s alone, near: %d draws, %d triangles, %d solids" % [one.id, draws, triangles, one.find_children("*", "CollisionShape3D", true, false).size()])


func _kit() -> void:
	var base := Node3D.new()
	root.add_child(base)
	base.position = main.world.get_spawn_point() + Vector3(0, 150, 0)
	var b := Kit.new(5, options.get("only", "home"))
	b.split = true
	b.box(b.DARK, Vector3(0, -0.6, 0), Vector3(60, 1, 40), 0.0)
	b.tier(Vector3(-10.5, 0, 0), 2.6, 0.0, 0.7, 8, { "per": 2, "carve": b.SIGN })
	b.tier(Vector3(-10.5, 0, 0), 1.7, 0.6, 1.2, 8)
	b.wall(Vector3(-5.6, 0, 0), 4.4, 3.4, 0.0, { "door": [0.6, 1.3, 2.2], "moss": 0.05 })
	b.arch(Vector3(0.2, 0, 0), 2.6, 3.0, 0.0)
	b.pillar(Vector3(4.6, 0, 0), 4.6, 1.2, 0.0, { "side": -1 })
	b.tile(Vector3(8.2, 0.3, -0.5), 3.0, 0.3)
	b.pedestal(Vector3(11.5, 0, 0), 1.4, 1.2)
	b.socket(Vector3(11.5, 1.45, 0), 0.4)
	b.stairs(Vector3(-10.5, 0, -7.0), 0.0, 3.0, 6, 0.4, 0.2)
	b.wall(Vector3(-5.6, 0, -5.0), 5.0, 2.2, 0.0, { "ends": [1.0, 0.2] })
	b.pillar(Vector3(-1.4, 0, -5.0), 4.0, 1.0, 0.0, { "broken": 0.5 })
	b.arch(Vector3(3.6, 0, -5.0), 2.6, 2.6, 0.0, { "broken": true })
	b.obelisk(Vector3(7.6, 0, -5.0), 4.0, 1.1, 0.0)
	b.dial(Vector3(11.0, 0.2, -5.0), 1.2)
	b.halo(Vector3(0.0, 6.5, 2.0), 3.4, 1.1, 0.8, 0.2, 2.8, 5)
	b.ivy(Vector3(-7.6, 3.6, -0.7), Vector3(-5.0, 3.6, -0.7), 1.2, Vector3.FORWARD)
	b.add_models(base)
	print("INFO kit triangles ", b.triangles())
	main.player.process_mode = Node.PROCESS_MODE_DISABLED
	main.player.global_position = base.position + Vector3(1.0, 0.0, -2.6)
	view(base.position + Vector3(1.5, 5.5, -16.5), base.position + Vector3(0.6, 1.4, 0), 62.0)
	await frames(60)
	await save("kit")
	view(base.position + Vector3(2.5, 2.4, -7.0), base.position + Vector3(2.8, 2.2, 0), 60.0)
	await frames(20)
	await save("kit_close")
