extends "res://tests/support/expansion_test.gd"
## Swimming, falling and creatures in the water. Headless; with --out= it takes pictures (needs a window).

const Record = preload("res://scripts/creatures/record.gd")


func _run() -> void:
	main.creatures.spawning = false
	var world: Node3D = main.world
	var player: CharacterBody3D = main.player
	# The deepest place of the lake at home, and a bank.
	var land: Node3D = world.land
	var deep := Vector3.ZERO
	var most := 0.0
	for x in range(-150, 151, 2):
		for z in range(-150, 151, 2):
			var level: float = land.surface_at(x, z)
			var depth: float = level - land.height_at(x, z)
			if level > -5.0 and level < 5.0 and depth > most:
				most = depth
				deep = Vector3(x, level, z)
	check(most > 2.5, "the lake at home is %.1f m deep" % most)
	check(world.water_level(Vector3(4, 1, 4)) < -100.0, "the middle of the island is dry")
	check(world.water_level(deep + Vector3.DOWN * 30.0) < -100.0, "a cave under a lake is dry")

	player.global_position = deep + Vector3.UP * 9.0
	player.velocity = Vector3.ZERO
	var before: float = player.health
	var splashes := []
	player.splashed.connect(func(_at: Vector3, strength: float) -> void: splashes.append(strength))
	await wait(200)
	check(player.swimming and absf(player.immersed - player.FLOAT_DEPTH) < 0.1, "falls into the lake and floats (%.2f m deep)" % player.immersed)
	check(player.health == before, "water breaks the fall")
	check(splashes.size() > 0 and splashes.max() > 0.5, "with a splash")
	if options.has("out"):
		await pictures(deep)
		return
	await _dives(deep)
	# Swims ashore, in every direction.
	var ashore := 0
	for turn in 8:
		player.global_position = deep + Vector3.DOWN * player.FLOAT_DEPTH
		player.velocity = Vector3.ZERO
		player._pivot.rotation.y = TAU * turn / 8.0
		Input.action_press("move_forward")
		Input.action_press("sprint")
		var fast := 0.0
		for i in 45:
			await wait(20)
			fast = maxf(fast, Vector2(player.velocity.x, player.velocity.z).length() if player.swimming else 0.0)
			if not player.swimming and player.is_on_floor():
				break
			if i > 15: # a steep bank needs a jump
				Input.action_press("jump")
				await wait(2)
				Input.action_release("jump")
		Input.action_release("move_forward")
		Input.action_release("sprint")
		ashore += int(not player.swimming)
		if turn == 0:
			check(fast > 4.0 and fast < 5.0, "swims at %.1f m/s" % fast)
	check(ashore == 8, "can leave the lake in every direction (%d of 8)" % ashore)

	# Falls.
	var flat := Vector3(4, 0, 6)
	flat.y = world.ground_height(flat.x, flat.z)
	for height: float in [3.0, 5.0, 12.0]:
		player.health = 100.0
		player._shield = 0.0
		player.velocity = Vector3.ZERO
		player.global_position = flat + Vector3.UP * height
		await wait(110)
		var harm: float = 100.0 - player.health
		check(harm == 0.0 if height < 6.0 else harm > 20.0 and harm < 60.0, "a fall of %d m costs %.0f" % [height, harm])
	var died := [0]
	player.died.connect(func() -> void: died[0] += 1)
	player.health = 100.0
	player.global_position = flat + Vector3.UP * 30.0
	await wait(160)
	check(died[0] == 1 and player.health > 50.0, "a very deep fall means starting again")

	# A friend swims, and carries its rider over the lake.
	for id: String in ["mossback", "skyrill"]:
		var friend := _friend(id, deep)
		await wait(60)
		check(friend.global_position.y > deep.y - 2.0, "a %s swims (%.1f m under the surface)" % [id, deep.y - friend.global_position.y])
		player.set_mount(friend)
		player._pivot.rotation.y = 0.0
		await wait(70)
		check(player.swimming and absf(player.global_position.y - deep.y) < 2.0, "and floats with a rider")
		var from := player.global_position
		Input.action_press("move_forward")
		await wait(90)
		Input.action_release("move_forward")
		check(player.global_position.distance_to(from) > 2.5 and player.mount == friend, "it paddles %.1f m" % player.global_position.distance_to(from))
		player.set_mount(null, deep + Vector3.DOWN)
		await wait(40)
		check(player.swimming, "whoever gets off swims too")


## Down with one key, up with another, or to where one looks; the camera comes along.
func _dives(deep: Vector3) -> void:
	var player: CharacterBody3D = main.player
	var below: Node3D = main.underwater
	var eye: Camera3D = player.get_camera()
	player._pivot.rotation = Vector3(0.9, 0.0, 0.0) # looks up, so the camera would like to be low
	await wait(60)
	check(not player.diving and eye.global_position.y > deep.y + 0.2 and not below.under and not below._screen.visible, "a swimmer's camera stays above the water, and nothing of the depth is drawn")
	check(main.hud._dive_hint.visible and not main.hud._rise_hint.visible, "the display says how to dive")
	player._pivot.rotation = Vector3(-0.25, 0.0, 0.0)
	Input.action_press("descend")
	await wait(75)
	check(player.diving and player.immersed > 2.3, "dives %.1f m deep" % player.immersed)
	check(below.under and below._screen.visible and eye.global_position.y < deep.y - 0.2, "with the camera")
	check(main.hud._rise_hint.visible and not main.hud._dive_hint.visible, "and says how to get up")
	check(below._bubbles.emitting and not main.effects._motes.visible, "bubbles instead of dust")
	await wait(200)
	Input.action_release("descend")
	var ground: float = main.world.land.height_at(player.global_position.x, player.global_position.z)
	check(player.global_position.y > ground - 0.3 and eye.global_position.y > main.world.land.height_at(eye.global_position.x, eye.global_position.z), "down to the ground, not into it")
	var life: Node3D = below._life.get(main.world.land)
	check(life != null and life.visible and life.get_child_count() == 2, "weed and fish live there")
	for crowd: MultiMeshInstance3D in life.get_children():
		var dry := 0
		for at: Vector3 in crowd.get_meta("spots"):
			var level: float = main.world.land.surface_at(at.x, at.z)
			dry += int(level < -900.0 or at.y > level - 0.5)
		check(dry == 0 and crowd.multimesh.instance_count > 20, "%d of them, all in the water" % crowd.multimesh.instance_count)
	var from := player.global_position.y
	await wait(60)
	check(player.global_position.y > from + 0.1 and player.global_position.y < from + 0.6, "rises slowly by itself")
	player._pivot.rotation = Vector3(0.7, 0.0, 0.0)
	from = player.global_position.y
	Input.action_press("move_forward")
	await wait(45)
	check(player.global_position.y > from + 0.7, "swims up when looking up")
	Input.action_release("move_forward")
	Input.action_press("jump")
	await wait(150)
	Input.action_release("jump")
	await wait(90)
	check(not player.diving and player.swimming and absf(player.immersed - player.FLOAT_DEPTH) < 0.15, "and floats again (%.2f m deep)" % player.immersed)
	check(not below.under and not life.visible and main.effects._motes.visible, "above it all is as before")
	# Close to the bank, where the camera would be in the ground.
	var land: Node3D = main.world.land
	var inside := 0
	for turn in 8:
		var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * turn / 8.0)
		var at := deep
		while land.surface_at(at.x + way.x, at.z + way.z) - land.height_at(at.x + way.x, at.z + way.z) > 2.6:
			at += way * 0.5
		player.global_position = at + Vector3.DOWN * 2.2
		player.velocity = Vector3.ZERO
		player._pivot.rotation = Vector3(-0.3, atan2(way.x, way.z), 0.0)
		player.diving = true
		Input.action_press("descend")
		await wait(40)
		var place := eye.global_position
		inside += int(place.y < land.height_at(place.x, place.z) or place.y > deep.y)
	Input.action_release("descend")
	check(inside == 0, "at the bank the camera is in the water, not in the ground (%d of 8)" % (8 - inside))


func _friend(id: String, at: Vector3) -> Node3D:
	var record := Record.make(id, main.creatures.new_uid(), main.creatures._rng, 3)
	record.tamed = true
	record.growth = 1.0
	record.health = record.most("health")
	record.task = "stay"
	return main.creatures._add(record, at)


func pictures(deep: Vector3) -> void:
	var player: CharacterBody3D = main.player
	main.hud.visible = false
	var level := deep.y
	view(Vector3(deep.x + 2.6, level + 1.1, deep.z + 2.2), Vector3(deep.x, level, deep.z), 50.0)
	await frames(60)
	await save("swim_still")
	player._pivot.rotation.y = 0.0
	Input.action_press("move_forward")
	for shot in 4:
		await wait(70 if shot == 0 else 9)
		var at: Vector3 = player.global_position + Vector3.UP * player.FLOAT_DEPTH
		view(at + Vector3(2.4, 0.9, -0.6), at, 50.0)
		await save("swim_%d" % shot)
	player._pivot.camera.make_current()
	await wait(20)
	await save("swim_play")
	Input.action_release("move_forward")
	var friend := _friend("mossback", deep + Vector3(3, 0, 0))
	await wait(40)
	player.set_mount(friend)
	Input.action_press("move_forward")
	await wait(80)
	view(player.global_position + Vector3(4.5, 3.0, -2.0), player.global_position + Vector3.UP, 50.0)
	await wait(2)
	await save("swim_ride")
	Input.action_release("move_forward")
	player.set_mount(null, deep)
	player.global_position = deep + Vector3.UP * 7.0
	await wait(55)
	view(deep + Vector3(5, 2.0, 4), deep, 50.0)
	await wait(4)
	await save("splash")
