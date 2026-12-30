extends "res://tests/expansion_test.gd"
## The large islands: docked at every headland without touching each other, all their roads can be walked, houses can be
## built in their middle, and their ruins stand free. One island per run: -- --only=grove (or --only=room), in parts
## with --ways=dock,ruin (the names are in "ways" and "caves" of the island's file).
## An isle of the outer sky: -- --isles=coral --only=coral (--isles puts it into the sky). It stays where it is.

const Houses := preload("res://tests/houses.gd")


func _run() -> void:
	await wait(30)
	var only := "room"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=")
	if only == "room":
		_room()
		return
	var island: Node3D = main.discovery.island(only)
	if island.outer:
		await _outer(island)
		return
	check(not island.solid and island.land != null, "%s waits as a simple version" % only)
	check(main.creatures.all.filter(func(c: Node) -> bool: return c.get_parent() == island).is_empty(), "nobody lives there yet")
	var angle: float = main.world.berths()[2]
	island.global_transform = main.anchor.dock_place(island, angle)
	var begin := Time.get_ticks_msec()
	island.dock()
	var frames := 0
	var slowest := 0
	while not island.solid and frames < 3000:
		var mark := Time.get_ticks_usec()
		await process_frame
		slowest = maxi(slowest, Time.get_ticks_usec() - mark)
		frames += 1
	print("INFO %s completed in %d ms and %d frames, slowest %.1f ms" % [only, Time.get_ticks_msec() - begin, frames, slowest / 1000.0])
	check(island.solid, "it is completed step by step")
	await wait(20)
	check(main.creatures.all.filter(func(c: Node) -> bool: return c.get_parent() == island).size() >= 3, "then creatures live there")

	for creature: Node3D in main.creatures.all.duplicate(): # they would only get in the way of the walker
		if creature.get_parent() == island:
			main.creatures.all.erase(creature)
			creature.queue_free()

	# Walking all roads, as a player would: only forward and steering.
	var ways: Dictionary = island.land.meta["ways"]
	for name_: String in ways:
		if not options.has("ways") or name_ in options["ways"].split(","):
			await _walk(island, name_, ways[name_])
	var ruin: Node3D = main.ruins.of(only)
	check(ruin.inland and ruin.global_position.distance_to(island.to_global(island.place("ruin"))) < 0.2, "the ruin stands on its ground")
	var blocked := 0
	for i in 32:
		var at: Vector3 = ruin.to_global(Vector3(cos(TAU * i / 32.0), 0, sin(TAU * i / 32.0)) * 7.4) + Vector3.UP * 1.2
		var ray := PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * 2.4, 1)
		var hit := root.get_world_3d().direct_space_state.intersect_ray(ray)
		if hit.is_empty() or absf(hit["position"].y - ruin.global_position.y) > 0.6:
			blocked += 1
	check(blocked == 0, "its court is level and free (%d)" % blocked)
	if only == "hollow":
		await _caves(island)
	var free := Vector2(12, 18) if only in ["hollow", "quarry"] else Vector2.ZERO # their old middle is a cave and a hill
	var middle: Vector3 = island.to_global(Vector3(free.x, island.height_at(free.x, free.y) + 0.5, free.y))
	main.player.global_position = middle
	await wait(20)
	var plot: Transform3D = await Houses.clear_plot(main.building, middle, 3.6)
	main.building.inventory = { "wood": 400, "stone": 200, "crystal": 6 }
	main.player.global_position = plot.origin + Vector3(0, 3.0, 9.0) # out of the way
	await wait(4)
	var hut: Dictionary = await Houses.build(main.building, plot.translated(Vector3.UP * 0.5), "wood", Houses.cottage())
	check(hut["refused"].is_empty(), "a house can be built in its middle %s" % str(hut["refused"]))


## An isle of the outer sky: completed when one comes near, its roads can be walked, what every isle must have is
## level and free, and there is room for a house.
func _outer(isle: Node3D) -> void:
	var land: Node3D = isle.land
	check(land != null and not isle.solid, "%s waits as a simple version" % isle.title)
	main.player.set_physics_process(false)
	main.player.global_position = isle.to_global(isle.place("landing") + Vector3.UP * 30.0)
	var frames := 0
	while not isle.solid and frames < 3000:
		await physics_frame
		frames += 1
	check(isle.solid, "it is completed step by step (%d frames)" % frames)
	await wait(20)
	for creature: Node3D in main.creatures.all.duplicate(): # they would only get in the way of the walker
		if creature.r.island == isle.info["id"]:
			main.creatures.all.erase(creature)
			creature.queue_free()
	var space := root.get_world_3d().direct_space_state
	for spot: Array in [["landing", 14.0], ["gate", 8.0], ["dungeon", 15.0]]:
		check(land.meta["places"].has(spot[0]), "it has the place '%s'" % spot[0])
		var middle: Vector3 = isle.place(spot[0])
		main.world.wake(isle.to_global(middle), 40.0)
		await wait(6)
		var steep := 0.0
		var blocked := 0
		for i in 48:
			var out := Vector3(cos(i * 2.4), 0, sin(i * 2.4)) * float(spot[1]) * sqrt((i + 1) / 48.0)
			steep = maxf(steep, absf(isle.height_at(middle.x + out.x, middle.z + out.z) - middle.y))
			var from := isle.to_global(Vector3(middle.x + out.x, middle.y + 3.0, middle.z + out.z))
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 6.0, 1))
			if hit.is_empty() or absf(isle.to_local(hit["position"]).y - middle.y) > 0.8:
				blocked += 1
				print("INFO in the way at %s: %s" % [out.round(), [hit.get("collider"), (isle.to_local(hit["position"]) - middle).round(), hit["collider"].get_meta_list()] if hit else "nothing"])
		check(steep < 0.8 and blocked == 0, "%s is level and free (%.2f m, %d in the way)" % [spot[0], steep, blocked])
	main.player.set_physics_process(true)
	var ways: Dictionary = land.meta["ways"]
	for name_: String in ways:
		if not options.has("ways") or name_ in options["ways"].split(","):
			await _walk(isle, name_, ways[name_])
	var level := 0 # one day somebody may want to build here
	for ix in range(-150, 151, 3):
		for iz in range(-150, 151, 3):
			if land.inside(ix, iz, 8.0) and land.normal_at(ix, iz, 3.0).y > 0.993 and main.world.water_level(isle.to_global(Vector3(ix, isle.height_at(ix, iz), iz))) < -900.0:
				level += 9
	check(level > 5000, "there is level ground to build on (%d m2)" % level)


func _walk(island: Node3D, name_: String, points: Array) -> void:
	var player: CharacterBody3D = main.player
	var from := Vector3(points[0][0], points[0][2] + 0.6, points[0][1])
	var top: float = island.height_at(from.x, from.z)
	if top > from.y and top - from.y < 2.5: # not into the ground; a cave is deeper below it
		from.y = top + 0.4
	player.global_position = island.to_global(from)
	player.velocity = Vector3.ZERO
	main.world.wake(player.global_position, 20.0)
	await wait(20)
	var next := 1
	var stuck := 0.0
	var sideways := 0
	var since := 0.0
	var time := 0.0
	var last := player.global_position
	Input.action_press("move_forward")
	Input.action_press("sprint")
	while next < points.size() and stuck < 5.5 and since < 12.0:
		var goal: Vector3 = island.to_global(Vector3(points[next][0], points[next][2], points[next][1]))
		if name_ == "dock" and next > points.size() - 2:
			break
		var way := goal - player.global_position
		if Vector2(way.x, way.z).length() < 1.3:
			next += 1
			stuck = 0.0
			since = 0.0
			continue
		player._pivot.rotation.y = atan2(-way.x, -way.z)
		await physics_frame
		time += 1.0 / 60.0
		since += 1.0 / 60.0
		if player.global_position.distance_to(last) > 0.4:
			last = player.global_position
			stuck = 0.0
		stuck += 1.0 / 60.0
		if player.health < player.most_health():
			player.health = player.most_health()
		if stuck > 0.7: # around whatever is in the way, to one side and then to the other
			Input.action_release("move_left")
			Input.action_release("move_right")
			Input.action_press("move_right" if fmod(stuck, 2.6) < 1.3 else "move_left")
			sideways = 40
		elif sideways > 0:
			sideways -= 1
			if sideways == 0:
				Input.action_release("move_left")
				Input.action_release("move_right")
	Input.action_release("move_forward")
	for key: String in ["sprint", "move_left", "move_right"]:
		Input.action_release(key)
	var there := next >= points.size() - 1
	check(there, "%s: the way '%s' can be walked (%.0f s)%s" % [island.title, name_, time, "" if there else ", stopped at %s, wanted %s, touching %s" % [island.to_local(player.global_position), str(points[mini(next, points.size() - 1)]),
			player.get_last_slide_collision().get_collider() if player.get_last_slide_collision() else null]])


func _caves(island: Node3D) -> void:
	var ways: Dictionary = island.land.meta["caves"]
	for name_: String in ways:
		if not options.has("ways") or name_ in options["ways"].split(","):
			await _walk(island, name_, ways[name_])
	check(island.land.dark_at(island.place("hidden") + Vector3.UP * 2.0) > 0.5 and island.land.dark_at(Vector3(0, 4, 20)) == 0.0, "it is dark in the depths and light outside")


func _room() -> void:
	var anchor: Node3D = main.anchor
	var berths: Array = main.world.berths()
	var islands: Array = main.world.sky_islands
	var bad := []
	for a: Node3D in islands:
		for b: Node3D in islands:
			if a == b:
				continue
			for i in berths.size():
				b.global_transform = anchor.dock_place(b, berths[(i + 1) % 5])
				if anchor.too_close(a, anchor.dock_place(a, berths[i]), b):
					bad.append([a.title, b.title, i])
	check(bad.is_empty(), "every two islands fit side by side %s" % str(bad))
	var into := []
	for a: Node3D in islands:
		for i in berths.size():
			var place: Transform3D = anchor.dock_place(a, berths[i])
			for k in 90:
				var turn := TAU * k / 90.0
				var p: Vector3 = place * (Vector3(cos(turn), 0, sin(turn)) * a.rim(turn))
				var inside: float = main.world.home_rim(atan2(p.z, p.x)) - Vector2(p.x, p.z).length()
				if inside > 7.0:
					into.append([a.title, i, k, snappedf(inside, 0.1)])
	check(into.is_empty(), "none reaches into home %s" % str(into.slice(0, 6)))
