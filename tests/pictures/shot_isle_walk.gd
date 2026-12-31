extends "res://tests/support/expansion_test.gd"
## What a player sees on an isle, with the interface: arriving, at the gate, before the dungeon, at the lookout, a chest, and
## the boss in its court. --script res://tests/pictures/shot_isle_walk.gd -- --isles=1,dunes --out=DIR [--time=10] [--boss] [--seconds=6]

var isle: Node3D


func _run() -> void:
	var id: String = String(options.get("isles", "1,dunes")).split(",")[-1]
	isle = main.discovery.island(id)
	isle.land.finish()
	main.atmosphere.day_minutes = 0.0
	main.atmosphere.time_of_day = float(options.get("time", "10"))
	main.sky.calm = true
	main.creatures.spawning = false
	give({ "blade": 1, "crystal": 40 })
	if not options.has("only_boss"):
		var landing := isle.to_global(isle.place("landing"))
		var gate := isle.to_global(isle.place("gate"))
		await _look(id + "_1landing", landing, gate)
		await _look(id + "_2gate", gate + (landing - gate).normalized() * 9.0, gate)
		var door: Node3D = main.dungeons.make_entrance(id)
		while not door.made:
			await process_frame
		await wait(60)
		await _look(id + "_3dungeon", door.to_global(Vector3(3, 0, -24)), door.global_position)
		await _look(id + "_4steps", main.dungeons.threshold(id), door.to_global(Vector3(0, 0, 6)))
		for name_: String in isle.land.meta["places"]:
			if name_ not in ["landing", "gate", "dungeon", "hidden"]:
				var at: Vector3 = isle.to_global(isle.place(name_))
				await _look(id + "_5" + name_, at, isle.to_global(Vector3.ZERO))
	if options.has("boss") or options.has("only_boss"):
		await _boss(id)


func _look(name_: String, at: Vector3, to: Vector3) -> void:
	var local := isle.to_local(at)
	at.y = maxf(at.y, isle.global_position.y + isle.height_at(local.x, local.z)) + 0.3
	main.player._put_back(at)
	var way := to - at
	main.player._pivot.rotation = Vector3(-0.10, atan2(-way.x, -way.z), 0)
	main.world.wake(at, 30.0)
	await wait(100)
	await _shot(name_)


func _shot(name_: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(String(options["out"]).path_join(name_ + ".jpg"), 0.88)


func _boss(id: String) -> void:
	main.dungeons.enter(id, ["song"])
	while main.dungeons.busy or not main.dungeons.inside():
		await process_frame
	var run: Node = main.dungeons.run
	for cell: Dictionary in run.plan["cells"]:
		while not run.is_made(cell["index"]):
			await process_frame
		if cell["kind"] == "song":
			run.rooms[cell["index"]].solve()
		if cell["kind"] == "goal":
			run.rooms[cell["index"]].gate.open(true)
	var court: Node3D = run.court()
	main.player._put_back(court.to_global(court.middle + Vector3(0, 0, -12)))
	var way: Vector3 = court.global_basis * Vector3(0, 0, 1)
	main.player._pivot.rotation = Vector3(-0.12, atan2(-way.x, -way.z), 0)
	await wait(100)
	await _shot(id + "_6entrance")
	for i in int(options.get("seconds", "6")):
		for k in 60:
			var foe: Node3D = main.bosses.fight
			if foe == null:
				return
			main.player.health = main.player.most_health()
			var to: Vector3 = foe.global_position - main.player.global_position
			main.player._pivot.rotation = Vector3(-0.15, atan2(-to.x, -to.z), 0)
			await physics_frame
		if i % 2 == 1:
			await _shot(id + "_7fight%d" % i)
