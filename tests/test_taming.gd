extends "res://tests/support/creature_test.gd"
## Every species is won over in its own way, and not without it.

var at := Vector3.ZERO


func _run() -> void:
	rich()
	at = open_place()
	for id: String in kinds():
		await _tame(id)
	clear()


func _stand(c: Creature, gap: float) -> void:
	var way := (player.global_position - c.global_position) * Vector3(1, 0, 1)
	way = way.normalized() if way.length() > 0.2 else Vector3.BACK
	for i in 12:
		var spot := c.ground(c.floor_point() + way.rotated(Vector3.UP, i * 0.5) * (gap + c.radius()), 3.0, 4.0)
		if spot.is_finite():
			place(spot + Vector3.UP * 0.05)
			return


func _lamp(near: Vector3) -> void:
	main.atmosphere.time_of_day = 23.0
	building.place({ "id": "lamp", "style": "wood", "building": null, "place": Vector4i.ZERO, "turn": 0, "at": Transform3D(Basis.IDENTITY, near) })
	await wait(5)


func _tame(id: String) -> void:
	clear()
	for body in building.get_children(): # not in the light of a lamp that an earlier one needed
		if body.get_meta("part", "") == "lamp":
			building.remove(body)
	var info := Species.get_info(id)
	var way: String = info["tame"]["way"]
	main.atmosphere.time_of_day = 23.0 if info["active"] == "night" else 12.0
	player.health = 100.0
	var spot := at if way != "chase" else open_place(6.0) # room to run
	if way == "grove" or way == "bush":
		for body: Node3D in get_nodes_in_group("harvestable"):
			if body.has_method("ripe") == (way == "bush") and (way == "bush" or body.get_meta("resource") == "wood") and body.get_parent() == main.world and (way == "grove" or body.ripe()):
				spot = body.global_position + Vector3(2.4, 0, 0)
				break
	place(spot + Vector3(0, 0.1, 5.0))
	await wait(5)
	var c: Creature = creatures.add_wild(id, "home", spot, 2)
	c.r.hunger = 50.0
	await wait(20)
	creatures.feed(c)
	await wait(5)
	var early: bool = c.eating() or c.r.progress > 0.0
	if Species.hostile(info):
		await _hostile(c, way)
	else:
		await _friendly(c, way)
	# Feed it until it is a friend.
	var seconds := 0
	while c.alive() and not c.tamed() and seconds < 90:
		if c.taming.ready():
			_stand(c, 1.6)
			player.health = 100.0
			creatures.feed(c)
		elif Species.hostile(info) and not c.dazed() and not c.eating():
			await _hostile(c, way)
		elif not Species.hostile(info) and not c.eating() and c.full <= 0.0:
			await _friendly(c, way)
		await wait(30)
		seconds += 1
	check(not early and c.tamed() and c.r.name != "" and creatures.friends().has(c), "%s: %s, tamed by '%s' in %d s (gentle hand %d)%s" % [info["name"], c.title(), way, seconds, c.r.effect, " EARLY" if early else ""])


func _friendly(c: Creature, way: String) -> void:
	_stand(c, 3.0)
	match way:
		"gift":
			creatures.use(c)
			await until(func() -> bool: return c.taming.ready(), 5.0)
		"bush":
			for body: Node3D in creatures.bushes_near(c.global_position, 13.0):
				body.left = 0.0
				if body.ripe():
					building.harvest(body)
					break
			await wait(5)
		"jump":
			for i in 3:
				_stand(c, 3.0)
				await wait(8)
				await tap("jump")
				await until(func() -> bool: return player.is_on_floor(), 3.0)
		"lamp":
			await _lamp(c.floor_point() + Vector3(1.5, 0, 0))
			await until(func() -> bool: return c.taming.ready(), 8.0)
		"chase":
			for i in 1500:
				if c.taming.ready():
					break
				look_at_point(c.global_position + c.velocity * 0.4)
				Input.action_press("move_forward")
				Input.action_press("sprint")
				await wait(1)
				if player.global_position.distance_to(c.global_position) > 9.0 or i % 60 == 59 and player.velocity.length() < 1.0:
					_stand(c, 4.0)
			Input.action_release("move_forward")
			Input.action_release("sprint")
		_:
			for i in 60:
				if c.taming.ready():
					break
				if player.global_position.distance_to(c.global_position) > 5.0:
					_stand(c, 3.0)
				await wait(20)


func _hostile(c: Creature, way: String) -> void:
	match way:
		"weaken":
			while c.alive() and not c.dazed() and c.r.health > c.r.most("health") * 0.3:
				c.hurt(FIST, player.global_position, player)
				player.health = 100.0
				await wait(12)
			await wait(10)
		"light":
			await _lamp(c.floor_point() + Vector3(1.0, 0, 0))
			await until(func() -> bool: return c.dazed(), 25.0)
		"still":
			_stand(c, 6.0)
			await until(func() -> bool: return c.dazed(), 25.0)
		"bait":
			_stand(c, 3.0)
			creatures.use(c)
			await until(func() -> bool: return c.dazed(), 12.0)
		_: # its attacks have to miss, hit a wall, or use up its thunder
			for i in 2400:
				if c.dazed() or not c.alive():
					break
				player.health = 100.0
				if i % 90 == 0 and not c.dashing():
					_stand(c, 4.0)
				if way == "crash" and c.dashing():
					player.global_position.y += 0.0
				elif c.dashing():
					place(player.global_position + c.global_basis.x * 0.4)
				if i % 90 == 45 and player.global_position.distance_to(c.global_position) > 14.0:
					_stand(c, 5.0)
				await wait(1)


const FIST := 20.0
