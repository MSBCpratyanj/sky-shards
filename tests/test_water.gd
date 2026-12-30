extends "res://tests/expansion_test.gd"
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
