extends SceneTree
## Pulling islands home with real key presses and clicks.
## tools\run_hidden.ps1 -GodotArgs "--script res://tests/test_anchor.gd -- --out=C:/folder"

const Controls = preload("res://scripts/core/controls.gd")
const Grid = preload("res://scripts/building/building_grid.gd")
const Houses = preload("res://tests/support/houses.gd")
var failed := 0
var out := ""
var main: Node
var player: CharacterBody3D
var building: Node3D
var anchor: Node3D
var world: Node3D


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	create_timer(75.0).timeout.connect(quit.bind(2))
	await _run()
	print("Results: %d failed" % failed)
	quit(1 if failed > 0 else 0)


func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failed += 1


func wait(frames: int) -> void:
	for i in frames:
		await physics_frame


func tap(action: String) -> void:
	Input.action_press(action)
	await wait(2)
	Input.action_release(action)
	await wait(4)


func aim_at(point: Vector3) -> void:
	for i in 6:
		var way: Vector3 = (point - player.get_camera().global_position).normalized()
		player._pivot.rotation.y = atan2(-way.x, -way.z)
		player._pivot.rotation.x = asin(way.y)
		await wait(4)


func stand(at: Vector3) -> void:
	player.position = at
	player.velocity = Vector3.ZERO
	await wait(20)


func shot(file: String) -> void:
	await wait(14)
	await process_frame
	if out != "":
		root.get_texture().get_image().save_png(out.path_join(file))


func on_shore(angle: float, distance: float, y: float) -> Vector3:
	return Vector3(cos(angle) * distance, y, sin(angle) * distance)


## Walks from home onto a docked island. Returns how far the player is from a place 14 m behind its shore.
func walk_to(island: Node3D) -> float:
	var angle := atan2(island.position.z, island.position.x)
	var from: float = world.home_rim(angle) - 7.0
	await stand(on_shore(angle, from, world.ground_height(cos(angle) * from, sin(angle) * from) + 0.3))
	await wait(60)
	for prop: Node3D in get_nodes_in_group("harvestable"): # clear the way
		var along := prop.global_position.dot(on_shore(angle, 1.0, 0.0))
		if along > 10.0 and (prop.global_position - on_shore(angle, along, prop.global_position.y)).length() < 3.4:
			building.harvest(prop)
	player._pivot.rotation = Vector3(-0.2, atan2(-cos(angle), -sin(angle)), 0)
	var nearest := INF
	Input.action_press("move_forward")
	for i in 260:
		await physics_frame
		nearest = minf(nearest, Vector2(player.position.x, player.position.z).distance_to(Vector2(cos(angle), sin(angle)) * (from + 18.0)))
		if nearest < 1.0:
			break
	Input.action_release("move_forward")
	if nearest >= 1.0:
		print("INFO stopped at %s, touching %s" % [island.to_local(player.global_position), player.get_last_slide_collision().get_collider() if player.get_last_slide_collision() else null])
	return nearest


func _run() -> void:
	await process_frame
	Controls.forced = true
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	player = main.player
	building = main.building
	anchor = main.anchor
	world = main.world
	await wait(60)
	var grove: Node3D = world.sky_islands[0]
	var quarry: Node3D = world.sky_islands[1]

	# A tower on home.
	var spot := Vector3(-4.0, 0, -15.5)
	var plot: Transform3D = await Houses.clear_plot(building, spot, 2.0)
	building.inventory = { "wood": 200, "stone": 200, "crystal": 6 }
	var plan := [["foundation", 0, 0, 0, Grid.FLOOR, 0], ["anchor_tower", 0, 0, 0, Grid.SPACE, 0]]
	var built: Dictionary = await Houses.build(building, plot, "wood", plan)
	check(built["refused"].is_empty(), "the tower can be built %s" % str(built["refused"]))
	building.inventory["crystal"] = 2
	var tower: Node3D = built["building"].bodies[Vector4i(0, 0, 0, Grid.SPACE)]
	await stand(tower.global_position + Vector3(0.6, 0.6, 4.0))
	var on_grove: Dictionary = { "id": "foundation", "style": "wood", "building": null, "place": Vector4i.ZERO, "turn": 0, "at": Transform3D(Basis.IDENTITY, grove.to_global(Vector3(0, 3, 0))) }
	check(building.problem(on_grove) == "Pull Grove home first", "nothing can be built on a drifting island")

	await aim_at(tower.global_position + Vector3(0, 1.6, 0))
	await shot("tower.png")
	await tap("use")
	check(anchor.step == anchor.Step.ISLAND and building.busy, "E starts the anchor")
	await aim_at(Vector3(0, 40, 0) + player.position)
	check(anchor.island == null, "nothing is chosen while looking at the sky")
	await aim_at(grove.global_position)
	check(anchor.island == grove, "looking at an island chooses it")
	await shot("choose.png")
	await tap("empty_hands")
	check(anchor.step == anchor.Step.IDLE and not building.busy, "Q cancels")
	await wait(75) # the camera glides back down
	await aim_at(tower.global_position + Vector3(0, 1.6, 0))
	await tap("use")
	await aim_at(grove.global_position)
	await tap("place_block")
	check(anchor.step == anchor.Step.PLACE, "a click goes on to the place")
	await tap("place_block")
	check(anchor.step == anchor.Step.PLACE and building.inventory["crystal"] == 2, "too few crystals: nothing happens")
	building.inventory["crystal"] = 30
	await aim_at(on_shore(world.berth(-2.2), 150.0, 0.0))
	await shot("place.png")

	# A bridge where it would arrive.
	var goal: Transform3D = anchor.goal
	var lamp := { "id": "lamp", "style": "wood", "building": null, "place": Vector4i.ZERO, "turn": 0,
			"at": Transform3D(Basis.IDENTITY, goal.origin.normalized() * (goal.origin.length() - grove.rim(grove.front) + 2.0) + Vector3.UP * (goal.origin.y + 0.3)) }
	building.place(lamp)
	await wait(4)
	await tap("place_block")
	check(anchor.step == anchor.Step.PLACE, "a part in the way stops it")
	for part: Node3D in building.placed_parts():
		if part.get_meta("part") == "lamp":
			building.remove(part)
	await wait(4)
	var crystals: int = building.inventory["crystal"]
	goal = anchor.goal
	await tap("place_block")
	check(anchor.step == anchor.Step.THROW and building.inventory["crystal"] == crystals - 5, "the click throws the hook and takes the price")
	await aim_at(grove.global_position)
	while anchor.step == anchor.Step.THROW:
		await physics_frame
	var begin := Time.get_ticks_msec()
	var slowest := 0.0
	var pictures := 0
	while anchor.step == anchor.Step.PULL:
		var mark := Time.get_ticks_usec()
		await process_frame
		slowest = maxf(slowest, (Time.get_ticks_usec() - mark) / 1000.0)
		var share: float = anchor._time / anchor._length
		if share > [0.3, 0.7, 9.0][pictures]:
			await aim_at(grove.global_position)
			await shot("pull_%d.png" % pictures)
			pictures += 1
	print("INFO pulled in %.1f s" % ((Time.get_ticks_msec() - begin) / 1000.0))
	check(grove.docked and grove.global_transform.is_equal_approx(goal), "the island arrives where the hologram was")
	check(not building.busy, "building goes on afterwards")
	await shot("arrived.png")
	await wait(170)
	var reached := await walk_to(grove)
	check(reached < 1.0 and player.is_on_floor(), "you can walk over to it (%.1f m left)" % reached)
	player._pivot.rotation.y += 2.4
	await shot("on_grove.png")

	# It is a normal place now.
	await stand(grove.to_global(Vector3(5, grove.height_at(5, 4) + 0.5, 4)))
	var plot2: Transform3D = await Houses.clear_plot(building, grove.global_position, 3.6)
	var hut: Dictionary = await Houses.build(building, plot2.translated(Vector3.UP * 0.5), "wood", Houses.cottage())
	check(hut["refused"].is_empty(), "a house can be built on it %s" % str(hut["refused"]))
	var things := grove.get_children().filter(func(c: Node) -> bool: return c.is_in_group("harvestable"))
	var had: Dictionary = building.inventory.duplicate()
	check(not things.is_empty() and building.harvest(things[0]) and building.inventory != had, "its trees and crystals can be gathered")
	await shot("house_on_grove.png")

	# The second one: not onto the first.
	building.inventory["crystal"] = 30
	await stand(tower.global_position + Vector3(0.6, 0.6, 4.0))
	await aim_at(tower.global_position + Vector3(0, 1.6, 0))
	await tap("use")
	await aim_at(quarry.global_position)
	await tap("place_block")
	await aim_at(grove.global_position)
	await tap("place_block")
	check(anchor.step == anchor.Step.PLACE, "two islands cannot share a place")
	await aim_at(on_shore(world.berth(-0.5), 150.0, 0.0))
	await tap("place_block")
	check(anchor.step == anchor.Step.THROW, "next to it is fine")
	while anchor.step != anchor.Step.IDLE:
		await physics_frame
	await wait(170)
	reached = await walk_to(quarry)
	check(reached < 1.0, "you can walk to the second island (%.1f m)" % reached)
	player._pivot.rotation.y += 2.4
	await shot("on_quarry.png")
	for island: Node3D in main.world.sky_islands: # as if the others had been pulled too
		island.docked = true
	await stand(tower.global_position + Vector3(0.6, 0.6, 4.0))
	await aim_at(tower.global_position + Vector3(0, 1.6, 0))
	await tap("use")
	check(anchor.step == anchor.Step.IDLE, "no islands are left to pull")
	player.position = Vector3(0, 60, 0)
	var camera := Camera3D.new()
	camera.position = Vector3(26, 44, 34)
	camera.far = 1000.0
	root.add_child(camera)
	camera.look_at(Vector3(-2, 0, -14))
	camera.make_current()
	await shot("above.png")
