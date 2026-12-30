extends "res://tests/test_dungeons.gd"
## Mishaps in and around dungeons that once went wrong: a friend that was beaten before one goes in, a guard that is tamed,
## orders given inside, a picture during the fade, leaving the game while the boss falls or in the treasure chamber.
## Each needs a dungeon: -- --isles=1,frost [--only=beaten]

const Record = preload("res://scripts/creatures/record.gd")
const MISHAPS := ["beaten", "tamed", "stays", "whistle", "photo", "images", "finished", "dying"]


func _run() -> void:
	dungeons = main.dungeons
	player = main.player
	isle = String(options.get("isles", "")).split(",")[-1]
	physics_frame.connect(func() -> void:
		if keep_alive and is_instance_valid(player):
			player.health = 100.0)
	for what: String in MISHAPS:
		if options.get("only", what) != what:
			continue
		if what != MISHAPS[0]:
			await start()
		dungeons = main.dungeons
		player = main.player
		keep_alive = false
		main.creatures.spawning = false
		main.bosses.show_entrance = false
		if what != "images":
			await _to_door()
		await call("_" + what)


var keep_alive := false


func friend(id: String, task := "follow") -> Node3D:
	var record: Record = Record.make(id, main.creatures.new_uid(), main.creatures._rng, 5)
	record.tamed = true
	record.task = task
	record.growth = 1.0
	return main.creatures._add(record, player.global_position + Vector3(1.5, 0.5, -2))


func out() -> void:
	run.leave()
	await wait(2)
	while dungeons.busy:
		await process_frame
	await wait(20)


func arena(id: String) -> Node3D:
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var disc := CylinderShape3D.new()
	disc.radius = 34.0
	disc.height = 2.0
	shape.shape = disc
	shape.position.y = -1.0
	ground.add_child(shape)
	main.add_child(ground)
	ground.global_position = Vector3(30, 220, -40)
	player._put_back(ground.global_position + Vector3(0, 0.2, 12))
	await wait(10)
	main.bosses.awaken(id, ground.global_transform, 20.0, 12, 0)
	while main.bosses.fight.part != "rest":
		await physics_frame
	return main.bosses.fight


func _beaten() -> void: # a beaten friend
	var c := friend("skyrill")
	var d := friend("skyrill")
	await wait(20)
	c.hurt(99999.0, player.global_position, null)
	d.hurt(99999.0, player.global_position, null)
	await wait(300)
	d.r.task = "stay" # the control: one that waits somewhere
	await enter(["leaps"])
	await out()
	await wait(60 * 60)
	check(c.alive() and c.visible and c.r.dead_for <= 0.0, "the beaten friend recovers although one was in a dungeon")
	check(d.alive() and d.visible, "the control recovers")


func _tamed() -> void: # a guard tamed
	keep_alive = true
	await enter(["guards"])
	var room := await the("guards")
	player._put_back(room.to_global(Vector3(0, 0.3, 6)))
	for i in 900:
		await physics_frame
		if not room.foes.is_empty():
			break
	var foe: Node3D = room.foes[0]
	foe.hurt(foe.r.most("health") * 0.9 / maxf(1.0 - foe.shield, 0.05), player.global_position, player)
	await wait(120)
	main.creatures.befriend(foe)
	await wait(30)
	await out()
	await wait(900)
	check(foe.shield == 0.0 and foe.r.island == "home", "it left its shield behind")
	check(foe.visible, "a guard that was tamed is seen outside")


func _stays() -> void: # told to stay inside
	var c := friend("skyrill")
	await wait(20)
	await enter(["leaps"])
	c.set_task("stay")
	await wait(30)
	await out()
	await wait(1200)
	check(c.global_position.distance_to(dungeons.threshold(isle)) < 25.0, "a friend told to stay inside is near the entrance afterwards")


func _whistle() -> void: # the whistle
	var c := friend("obsidian_warden")
	await wait(20)
	main.creatures.last_mount = c.r.uid
	await enter(["leaps"])
	main.creatures.call_friends()
	await wait(30)
	check(c.global_position.y < 800.0, "what is too large stays outside")
	await out()
	await wait(300)


func _photo() -> void: # photo mode in the fade
	dungeons.enter(isle, ["leaps"])
	await wait(8)
	if main.photo.enter():
		main.photo.set_goes_on(true)
		await wait(200)
		main.photo.leave()
		await wait(30)
	while dungeons.busy or not dungeons.inside():
		await process_frame
	run = dungeons.run
	await wait(60)
	check(not main.building.busy, "one can act after a picture during the fade")
	await out()
	check(not main.building.busy, "and after leaving")


func _images() -> void: # Facet changes its phase while its images stand there
	keep_alive = true
	var f := await arena("facet")
	f.phase = 2
	f.body.change(1)
	f.r.health = f.r.full * f.PHASES[2] + 5.0
	f._start("copies")
	while f.buried or f._attack_time < 2.6:
		await physics_frame
	await create_timer(0.05, false, true).timeout # as weapons.gd waits
	f.hurt(20.0, player.global_position, player)
	await wait(90)
	check(f.copies.is_empty(), "the images are forgotten")
	while f.part == "turn":
		await physics_frame
	f._start("copies")
	while f.attacking == "copies":
		await physics_frame
	await wait(60)
	var left: Array = f.court.targets.filter(func(one: Variant) -> bool: return is_instance_valid(one))
	check(left.is_empty(), "no image is left")


func _finished() -> void: # saved after the chest
	await enter(["leaps"])
	var state: Dictionary = dungeons.state_of(isle)
	state["solved"].append(0)
	state["beaten"] = true
	state["court"] = true
	state["chest"] = true
	main.save_game.save()
	await start()
	dungeons = main.dungeons
	player = main.player
	main.creatures.spawning = false
	await wait(90)
	state = dungeons.state_of(isle)
	check(int(state["clears"]) == 1 and dungeons.rests(isle) > 0.0, "a dungeon that was finished counts, also if one leaves the game in the treasure chamber")


func _dying() -> void: # the game is left while the boss falls
	keep_alive = true
	await _to_court()
	var f: Node3D = main.bosses.fight
	while f.part == "wake":
		await physics_frame
	f.phase = 3
	f.r.health = 10.0
	f.buried = false
	f.hurt(9999.0, player.global_position, player)
	await wait(30)
	main.save_game.save()
	await start()
	dungeons = main.dungeons
	player = main.player
	await wait(90)
	check(dungeons.state_of(isle)["beaten"], "the victory is kept")
	var boss: String = dungeons.island(isle).info["boss"]
	check(main.progress.fact("boss " + boss) == 1.0 and main.progress.has("cleared " + isle), "the journal knows of it")
	check(int(main.building.inventory.get(main.bosses.rules["bosses"][boss]["trophy"], 0)) == 1, "and the trophy is in the bag")
