extends "res://tests/support/expansion_test.gd"
## One long day in the outer sky, with what the tests of single systems leave out: through a gate in the saddle, small and
## large friends at a dungeon, saving while inside, a knock-out on an isle and in a hall, the way home on the mount.
## --mount=glimmerfin or another species that can be ridden

const Record = preload("res://scripts/creatures/record.gd")

var player: CharacterBody3D
var gates: Node3D
var isle: Node3D
var id := ""


func _run() -> void:
	player = main.player
	gates = main.outer.gates
	main.sky.calm = true
	main.creatures.spawning = false
	isle = main.outer.isles()[0]
	id = isle.info["id"]
	main.creatures.rider = { "level": 20, "xp": 0.0 }
	await _ride_through()
	await _knocked_out()
	await _dungeon()
	await _saved_inside()
	await _home()


func _friend(species: String, at: Vector3, task := "follow") -> Node3D:
	var record := Record.make(species, main.creatures.new_uid(), main.creatures._rng, 5)
	record.tamed = true
	record.happiness = 90.0
	record.growth = 1.0
	record.health = record.most("health")
	record.task = task
	return main.creatures._add(record, at)


func _saddle(c: Node3D) -> void:
	main.creatures.gear.append({ "uid": main.creatures.new_uid(), "species": c.r.species, "tier": 1, "wear": 100.0 })
	main.creatures.equip(c, main.creatures.gear.back()["uid"])


func _arrive() -> void:
	for i in 1500:
		await physics_frame
		if not gates.travelling:
			break
	await wait(60)


func _forward(frames_: int, done: Callable) -> bool:
	Input.action_press("move_forward")
	for i in frames_:
		await physics_frame
		if done.call():
			break
	Input.action_release("move_forward")
	return done.call()


## Through the light in the saddle: it asks where to go, and both stand on the other side.
func _ride_through() -> void:
	isle.land.finish()
	gates.raise(isle)
	gates.wake(id)
	var body: Node3D = gates.gate_of(id)
	var start: Transform3D = gates.before(body)
	var away: Vector3 = (start.origin - body.global_position) * Vector3(1, 0, 1)
	var from := body.global_position + away.normalized() * 9.0
	var local := isle.to_local(from)
	from.y = isle.global_position.y + isle.height_at(local.x, local.z) + 0.3
	player._put_back(from)
	await wait(40)
	var mount := _friend(String(options.get("mount", "mossback")), from + away.normalized().cross(Vector3.UP) * 2.0, "stay")
	_saddle(mount)
	await wait(20)
	check(main.creatures.ride(mount), "one gets into the saddle")
	await wait(60)
	var way := body.global_position - player.global_position
	player._pivot.rotation = Vector3(-0.1, atan2(-way.x, -way.z), 0)
	player.riding.yaw = atan2(-way.x, -way.z)
	var asked: bool = await _forward(600, func() -> bool: return main.hud._open_page == "Gate")
	check(asked, "riding into the light asks where to go (%.1f m from it)" % body.to_local(player.global_position).length())
	main.hud.close_page()
	await wait(5)
	gates.from_gate = body
	check(gates.travel("home"), "one goes home in the saddle")
	await _arrive()
	check(player.mount == mount and mount.ridden, "still in the saddle at home")
	check(main.outer.isle_at(player.global_position) == null and mount.global_position.distance_to(player.global_position) < 6.0, "both are there")
	var before: Vector3 = player.global_position
	await _forward(90, func() -> bool: return false)
	check(player.global_position.distance_to(before) > 1.0 and player.global_position.y > -10.0, "and it walks on (%.1f m)" % player.global_position.distance_to(before))
	check(gates.travel(id), "and back to the isle")
	await _arrive()
	check(player.mount == mount and main.outer.isle_at(player.global_position) == isle, "in the saddle too")
	main.creatures.dismount(true)
	await wait(60)
	check(player.is_on_floor() and player.mount == null, "one gets off in front of the gate")


func _knocked_out() -> void:
	give({ "wood": 20, "blade": 1 })
	var local := isle.to_local(player.global_position)
	var far: Vector3 = isle.land.open_spot(RandomNumberGenerator.new(), 25.0, 60.0, Vector2(local.x, local.z), 0.95)
	player._put_back(isle.to_global(far) + Vector3.UP * 0.5)
	await wait(60)
	player._shield = 0.0
	player.asleep = false
	player.take_damage(100000.0, player.global_position + Vector3(2, 0, 0))
	await wait(420)
	check(player.health > 0.0 and player.is_on_floor(), "one comes to after a knock-out (%.0f health)" % player.health)
	check(main.outer.isle_at(player.global_position) == isle and player.global_position.distance_to(gates.gate_of(id).global_position) < 12.0, "at the gate of the isle")
	check(main.building.stock("blade") == 1, "the weapon is still there")


func _enter() -> Node3D:
	var door: Node3D = main.dungeons.make_entrance(id)
	while not door.made:
		await process_frame
	player._put_back(main.dungeons.threshold(id))
	await wait(30)
	for one: Node3D in main.creatures.friends():
		if one.r.task == "follow":
			one.appear(player.global_position + Vector3(randf() - 0.5, 0.3, randf() - 0.5) * 3.0)
	main.dungeons.enter(id, ["song"])
	while main.dungeons.busy or not main.dungeons.inside():
		await process_frame
	await wait(60)
	return main.dungeons.run


func _dungeon() -> void:
	var small := _friend("rootling", player.global_position + Vector3(2, 1, 0))
	var large := _friend("obsidian_warden", player.global_position + Vector3(-4, 1, 0))
	await wait(20)
	await _enter()
	check(small.global_position.distance_to(player.global_position) < 15.0, "the small friend comes along")
	check(large.global_position.y < main.dungeons.ABOVE - 200.0 and large.r.task == "stay", "the large one waits outside")
	player._shield = 0.0
	player.take_damage(100000.0, player.global_position + Vector3(2, 0, 0))
	for i in 900:
		await physics_frame
		if not main.dungeons.inside() and player.health > 0.0:
			break
	await wait(90)
	check(not main.dungeons.inside() and player.health > 0.0 and player.global_position.distance_to(main.dungeons.threshold(id)) < 5.0, "a knock-out in the halls ends at the entrance")
	check(small.global_position.distance_to(player.global_position) < 25.0 and small.alive(), "the friend is outside again")
	check(large.r.task == "follow" and large.global_position.distance_to(player.global_position) < 60.0, "the large one follows again")
	check(main.world.visible and main.atmosphere.indoors.is_empty(), "the sky is back")


func _saved_inside() -> void:
	await _enter()
	main.save_game.save()
	var known: int = main.creatures.friends().size()
	await start()
	player = main.player
	gates = main.outer.gates
	isle = main.discovery.island(id)
	await wait(120)
	check(not main.dungeons.inside() and player.global_position.distance_to(main.dungeons.threshold(id)) < 6.0 and player.is_on_floor(), "who saved inside wakes at the entrance")
	check(main.creatures.friends().size() == known, "all %d friends are there (%d)" % [known, main.creatures.friends().size()])
	for one: Node3D in main.creatures.friends():
		check(one.global_position.y < main.dungeons.ABOVE - 200.0 and one.global_position.y > isle.global_position.y - 40.0, "%s is on the ground of the isle (%.0f)" % [one.r.species, one.global_position.y])
		check(one.r.task != "stay" or one.r.species == String(options.get("mount", "mossback")), "%s follows again" % one.r.species)
	check(gates.is_open(id), "the gate is still awake")


func _home() -> void:
	check(gates.travel("home"), "home again")
	await _arrive()
	check(player.is_on_floor() and main.outer.isle_at(player.global_position) == null, "on the ground of home")
	check(is_finite(player.health) and player.health > 0.0 and not main.building.busy, "alive, and free to move")
