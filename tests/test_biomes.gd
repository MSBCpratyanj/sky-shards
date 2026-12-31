extends "res://tests/support/expansion_test.gd"
## What is special about the isles mushroom, coral and blossom: caps that throw one up, lagoons to dive in, and the three
## things to gather there. Needs --isles=mushroom,coral,blossom; one of them alone: --only=coral


func _run() -> void:
	for id: String in ["mushroom", "coral", "blossom"]:
		if options.get("only", id) != id:
			continue
		var isle: Node3D = main.discovery.island(id)
		check(isle != null and isle.outer, "%s is in the sky" % id)
		main.player.set_physics_process(false)
		main.player.global_position = isle.to_global(isle.place("landing") + Vector3.UP * 30.0)
		var frames := 0
		while not isle.solid and frames < 3000:
			await physics_frame
			frames += 1
		main.player.set_physics_process(true)
		for creature: Node3D in main.creatures.all.duplicate():
			if creature.r.island == id:
				main.creatures.all.erase(creature)
				creature.queue_free()
		await call("_" + id, isle)


## Places of all things with one title on an isle.
func _places(isle: Node3D, title: String) -> Array[Vector3]:
	var result: Array[Vector3] = []
	for item: Dictionary in isle.land.field.items:
		if item["kind"][1] == title:
			result.append((item["at"] as Transform3D).origin)
	return result


func _drop(isle: Node3D, at: Vector3) -> void:
	main.player.velocity = Vector3.ZERO
	main.player.global_position = isle.to_global(at)
	main.world.wake(main.player.global_position, 30.0)
	await wait(4)


func _mushroom(isle: Node3D) -> void:
	var caps := _places(isle, "mushroom_bouncer")
	check(caps.size() >= 3, "there are springy caps (%d)" % caps.size())
	var health: float = main.player.health
	await _drop(isle, caps[0] + Vector3.UP * 14.0)
	var low := INF
	var high := -INF
	for i in 260:
		await physics_frame
		var y: float = isle.to_local(main.player.global_position).y - caps[0].y
		low = minf(low, y)
		if low < 2.5:
			high = maxf(high, y)
	check(low < 2.5 and high > 4.5, "a cap throws one up (%.1f m)" % (high - low))
	check(main.player.health >= health, "and a fall onto it does not hurt")
	await _drop(isle, caps[0] + Vector3.UP * 3.0)
	Input.action_press("jump")
	low = INF
	high = -INF
	for i in 160:
		await physics_frame
		var y: float = isle.to_local(main.player.global_position).y - caps[0].y
		low = minf(low, y)
		if low < 2.5:
			high = maxf(high, y)
	Input.action_release("jump")
	check(high - low > 8.0, "higher with the jump key held (%.1f m)" % (high - low))
	await _gather(isle, "Glowcap", "glowcap")


func _coral(isle: Node3D) -> void:
	for name_: String in ["lagoon", "blue_hole"]:
		var middle: Vector3 = isle.place(name_)
		var deep: float = main.world.water_level(isle.to_global(middle)) - isle.to_global(Vector3(middle.x, isle.height_at(middle.x, middle.z), middle.z)).y
		check(deep > 5.0, "%s is deep enough to dive in (%.1f m)" % [name_, deep])
		await _drop(isle, middle + Vector3(3, 0.2, 3))
		await wait(60)
		check(main.player.swimming, "one swims in it")
		Input.action_press("descend")
		await wait(100)
		Input.action_release("descend")
		check(main.player.diving, "and dives (%.1f m under water)" % main.player.immersed)
	await _gather(isle, "Pearl Shell", "pearl")


func _blossom(isle: Node3D) -> void:
	var pools := 0
	for one: Dictionary in isle.land.meta["waters"]:
		pools += 1 if float(one["level"]) > 0.0 else 0
	check(pools >= 4, "pools lie above each other (%d)" % pools)
	await _gather(isle, "Silkpetal", "silkpetal")


func _gather(isle: Node3D, title: String, resource: String) -> void:
	var building: Node3D = main.building
	building.inventory = {}
	await _drop(isle, _places(isle, title)[0] + Vector3(1.5, 1.5, 0))
	await wait(20)
	var near: Node3D = null
	for body: Node3D in get_nodes_in_group("harvestable"):
		if body.get_meta("resource", "") == resource and (near == null or body.global_position.distance_to(main.player.global_position) < near.global_position.distance_to(main.player.global_position)):
			near = body
	check(near != null, "%s can be gathered" % resource)
	if near:
		building.harvest(near)
		await wait(10)
		check(building.count(resource) >= 1, "and lies in the bag (%d)" % building.count(resource))
		check(building.item(resource).get("name", "") != "", "it has a name")
