extends "res://tests/support/expansion_test.gd"
## Every island withered and restored. --out=folder --only=grove


func _run() -> void:
	main.hud.visible = false
	main.creatures.visible = false
	for id: String in main.restoration.sites:
		if options.get("only", id) != id:
			continue
		var island: Node3D = main.discovery.island(id)
		var way: Vector3 = (Vector3(0, 0, 0) - island.global_position) * Vector3(1, 0, 1)
		var from: Vector3 = island.global_position + way.normalized() * island.radius * 1.5 + Vector3.UP * (island.radius * 0.75 + 2.0)
		view(from, island.global_position + Vector3.UP * 1.0, 55.0)
		await frames(40)
		await save(id + "_withered")
		for site: Dictionary in main.restoration.sites[id]:
			main.restoration._finish(id, site)
		main.restoration.wildlife[id] = 1.0
		main.restoration._check(id)
		await frames(110)
		await save(id + "_restored")
