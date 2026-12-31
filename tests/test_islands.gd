extends "res://tests/support/expansion_test.gd"
## The large islands: docked at every headland without touching each other, all their roads can be walked, houses can be
## built in their middle, and their ruins stand free. One island per run: -- --only=grove (or --only=room), in parts
## with --ways=dock,ruin (the names are in "ways" and "caves" of the island's file).
## An isle of the outer sky: -- --isles=bones --only=bones. There it looks at the places that every isle needs.
## With --near it is completed step by step as one comes near, and all its roads are walked.

const Houses := preload("res://tests/support/houses.gd")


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
		if options.has("near"):
			await _outer(island)
		else:
			await _isle(island, only)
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
	var apart := 0 # levels of detail whose middles differ: from some places none of them would be seen
	for chunk: Dictionary in island.land.meta["chunks"]:
		for node: MeshInstance3D in chunk["nodes"]:
			apart += int(node.custom_aabb != chunk["nodes"][0].custom_aabb or not node.custom_aabb.grow(0.01).encloses(node.mesh.get_aabb()))
	check(apart == 0, "no gap between the levels of detail (%d)" % apart)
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
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 6.0, 1, _built(isle)))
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


## An isle of the outer sky does not dock: it is completed where it is. Its landing, gate and dungeon are level and free.
func _isle(island: Node3D, id: String) -> void:
	var begin := Time.get_ticks_msec()
	island.land.finish()
	print("INFO %s completed in %d ms" % [id, Time.get_ticks_msec() - begin])
	await wait(20)
	main.creatures.spawning = false
	for creature: Node3D in main.creatures.all.duplicate():
		main.creatures.all.erase(creature)
		creature.queue_free()
	await wait(3)
	var places: Dictionary = island.land.meta["places"]
	check(places.has_all(["landing", "gate", "dungeon"]) and places.size() >= 5, "%s has a landing, a gate, a dungeon and more to see %s" % [id, str(places.keys())])
	if not options.has("ways"):
		var landing: Vector3 = island.place("landing")
		var gate: Vector3 = island.place("gate")
		var apart := Vector2(landing.x - gate.x, landing.z - gate.z).length()
		check(apart >= 30.0 and apart <= 60.0 and landing.z > 60.0 and island.place("dungeon").z < -60.0, "the gate is near the landing (%.0f m), the dungeon far in the north" % apart)
		for entry: Array in [["landing", 14.0], ["gate", 8.0], ["dungeon", 15.0]]:
			await _level(island, entry[0], entry[1])
		var trees: Array = island.land.field.items.filter(func(item: Dictionary) -> bool:
			var at: Vector3 = item["at"].origin
			return Vector2(at.x - landing.x, at.z - landing.z).length() < 14.0 and not item["variant"].get("shapes", []).is_empty())
		check(trees.is_empty(), "nothing stands within 14 m of the landing (%d) %s" % [trees.size(), trees.map(func(item: Dictionary) -> Array: return [item.get("kind", item.get("name", "")), item["at"].origin.snappedf(0.1), Vector2(item["at"].origin.x - landing.x, item["at"].origin.z - landing.z).length()])])
		var middle: Vector3 = island.to_global(landing + Vector3(-8.5, 0.5, 2)) # not on the road
		main.player.global_position = middle
		await wait(20)
		var plot: Transform3D = await Houses.clear_plot(main.building, middle, 3.6)
		main.building.inventory = { "wood": 400, "stone": 200, "crystal": 6 }
		main.player.global_position = plot.origin + Vector3(0, 3.0, 9.0)
		await wait(4)
		var hut: Dictionary = await Houses.build(main.building, plot.translated(Vector3.UP * 0.5), "wood", Houses.cottage())
		check(hut["refused"].is_empty(), "a house can be built there %s" % str(hut["refused"]))
	var ways: Dictionary = island.land.meta["ways"].duplicate()
	ways.merge(island.land.meta.get("caves", {}))
	for name_: String in ways:
		if not options.has("ways") or name_ in options["ways"].split(","):
			if options.has("ways") or name_ in ["gate", "dungeon"]:
				await _walk(island, name_, ways[name_])
	if id == "jungle" and "stairs" in str(options.get("ways", "")).split(","): # up to the gate of the temple
		var foot: Vector3 = island.place("temple")
		await _walk(island, "stairs", [[foot.x, foot.z + 26.0, foot.y], [foot.x, foot.z + 20.0, foot.y], [foot.x, foot.z + 13.0, foot.y + 7.0], [foot.x, foot.z + 5.0, foot.y + 13.0], [foot.x, foot.z, foot.y + 13.0], [foot.x, foot.z - 2.0, foot.y + 13.0]])
		check(main.player.global_position.y > island.to_global(foot).y + 11.0, "one stands on top of the temple")


func _level(island: Node3D, name_: String, wide: float) -> void:
	var middle: Vector3 = island.to_global(island.place(name_))
	main.player.global_position = middle + Vector3.UP * 1.0
	main.player.velocity = Vector3.ZERO
	main.world.wake(middle, 30.0)
	await wait(20)
	var built := _built(island)
	var bad := []
	for ring in 3:
		for i in 24:
			var at := middle + Vector3(cos(TAU * i / 24.0), 0, sin(TAU * i / 24.0)) * wide * (ring + 1) / 3.0 * 0.98
			var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 2.6, at + Vector3.DOWN * 2.0, 1)
			ray.exclude = built
			var hit := root.get_world_3d().direct_space_state.intersect_ray(ray)
			if hit.is_empty() or absf(hit["position"].y - middle.y) > 0.6:
				bad.append([island.to_local(at if hit.is_empty() else hit["position"]).snappedf(0.1), _who(hit.get("collider"))])
	check(bad.is_empty(), "the %s is level and free for %.0f m %s" % [name_, wide, str(bad.slice(0, 4))])


## So that one knows what is in the way.
func _who(body: Variant) -> String:
	if not body is Node:
		return "nothing"
	var script: Script = body.get_parent().get_script() if body.get_parent() else null
	return "%s below %s (%s), %s" % [body.name, body.get_parent().name, script.resource_path.get_file() if script else "", str(body.get_meta_list().map(func(key: StringName) -> String: return "%s=%s" % [key, str(body.get_meta(key)).left(40)]))]


## What was put there later: the gate, and the way down.
func _built(island: Node3D) -> Array[RID]:
	var list: Array[RID] = [main.player.get_rid()]
	for body: Node in root.find_children("*", "StaticBody3D", true, false):
		if body.name == "Gate" or main.dungeons.entrances.has(island.info["id"]) and main.dungeons.entrances[island.info["id"]].is_ancestor_of(body):
			list.append(body.get_rid())
	return list


func _walk(island: Node3D, name_: String, points: Array) -> void:
	var player: CharacterBody3D = main.player
	if island.outer:
		var last: Vector3 = Vector3(points[-1][0], points[-1][2], points[-1][1])
		var goal := ""
		for one: String in ["gate", "dungeon"]:
			if last.distance_to(island.place(one)) < (16.0 if one == "dungeon" else 8.0):
				goal = one
		if goal != "": # as far as the thing that stands there, and up the steps of a dungeon
			points = points.filter(func(p: Array) -> bool: return Vector2(p[0] - island.place(goal).x, p[1] - island.place(goal).z).length() > (12.5 if goal == "dungeon" else 7.0))
		var gate: Vector3 = island.place("gate")
		while points.size() > 2 and Vector2(points[0][0] - gate.x, points[0][1] - gate.z).length() < 7.0:
			points = points.slice(1)
		if goal == "dungeon":
			var door: Node3D = main.dungeons.make_entrance(island.info["id"])
			for at: Vector3 in [Vector3(0, 0, -11.8), Vector3(0, 0, -8.0), Vector3(0, 0, -2.6)]:
				var p := island.to_local(door.to_global(at))
				points.append([p.x, p.z, p.y])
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
	if there and name_ == "dungeon" and island.outer:
		await wait(10)
		there = player.global_position.distance_to(main.dungeons.threshold(island.info["id"])) < 1.8
		if not there:
			var door: Node3D = main.dungeons.entrances[island.info["id"]]
			print("INFO the entrance: made %s, at %s, turned %.2f, the player is at %s of it" % [door.made, door.position, door.rotation.y, door.to_local(player.global_position)])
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
	var islands: Array = main.world.sky_islands.filter(func(i: Node3D) -> bool: return not i.outer) # those never dock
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
