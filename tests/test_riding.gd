extends "res://tests/support/creature_test.gd"
## Every species wears its saddle and is ridden: speed, seat, hands, feet, its own way to move,
## all three abilities, getting off. And nobody rides what may not be ridden.

var at := Vector3.ZERO


func _run() -> void:
	rich()
	at = open_place()
	if only.is_empty():
		await _refusals()
	for id: String in kinds():
		await _ride(id)


func _refusals() -> void:
	clear()
	place(at + Vector3(0, 0.1, 2.5))
	var wild: Creature = creatures.add_wild("mossback", "home", at, 2)
	await wait(10)
	check(not creatures.ride(wild) and player.mount == null, "a wild one cannot be ridden")
	clear()
	var bare := friend("mossback", at)
	await wait(5)
	check(not creatures.ride(bare), "nor one without a saddle (%s)" % bare.r.ride_problem())
	creatures.gear.append({ "uid": "x1", "species": "skyrill", "tier": 0, "wear": 100.0 })
	check(not creatures.equip(bare, "x1") and creatures.gear.size() == 1, "a saddle of another species does not fit")
	clear()
	var young := friend("mossback", at, 0.2)
	creatures.gear.append({ "uid": "x2", "species": "mossback", "tier": 0, "wear": 100.0 })
	check(not creatures.equip(young, "x2") and not creatures.ride(young), "nor a young one (%s)" % young.r.ride_problem())
	clear()
	var worn := friend("mossback", at)
	saddle_up(worn)
	worn.r.saddle["wear"] = 0.0
	check(not creatures.ride(worn), "nor with a broken saddle (%s)" % worn.r.ride_problem())


func _ride(id: String) -> void:
	clear()
	player.flying = false
	place(at + Vector3(0, 0.1, 3.0))
	var info := Species.get_info(id)
	var c := friend(id, at)
	await wait(12)
	var before: bool = c.rig.shows("saddle")
	saddle_up(c, 2)
	await wait(5)
	check(not before and c.rig.shows("saddle") and c.rig.shows("reinforced") and c.rig.shows("advanced"), "%s: the saddle is seen only when it is worn" % info["name"])
	var asked := false
	for i in 12: # it may walk a step meanwhile
		if player.global_position.distance_to(c.global_position) > c.radius() + 2.2:
			place(c.floor_point() + Vector3(0, 0.1, c.radius() + 1.6))
		look_at_point(c.middle())
		await wait(6)
		if rows.any(func(row: Array) -> bool: return str(row[1]).begins_with("Ride")):
			asked = true
			await tap("use")
			if player.mount == c:
				break
	if player.mount != c:
		check(false, "%s: E gets on (prompt %s, rows %s)" % [id, asked, rows])
		creatures.ride(c)
	await until(func() -> bool: return not player.riding.boarding(), 2.0)
	await wait(30)
	var fit := _fit(c)
	check(asked and player.mount == c and fit[0] < 0.12 and fit[1] < 0.2 and fit[2] < 0.25, "%s: sits (hips %.2f, hands %.2f, feet %.2f m off)" % [id, fit[0], fit[1], fit[2]])

	# Runs in a circle on the island.
	var mode: String = info["ride"]["mode"]
	var most := 0.0
	var worst := [0.0, 0.0, 0.0]
	Input.action_press("move_forward")
	Input.action_press("sprint")
	for i in 150:
		player._pivot.rotation.y = atan2(player.global_position.x, player.global_position.z) + (0.0 if player.global_position.length() > 9.0 else i * 0.02)
		await wait(1)
		most = maxf(most, Vector2(player.velocity.x, player.velocity.z).length())
		var now := _fit(c)
		for k in 3:
			worst[k] = maxf(worst[k], now[k])
	Input.action_release("move_forward")
	Input.action_release("sprint")
	var wanted: float = float(info["ride"]["speed"][1])
	check(most > wanted * 0.75 and player.mount == c, "%s: runs %.1f m/s (%.1f)" % [id, most, wanted])
	check(worst[0] < 0.15 and worst[1] < 0.35 and worst[2] < 0.4, "%s: the rider stays in place (%.2f %.2f %.2f)" % [id, worst[0], worst[1], worst[2]])
	await wait(40)
	await _own_way(c, id, mode)

	# Its abilities, on a foe in front of it.
	c.r.stamina = c.r.most("stamina")
	var used := []
	for kind: String in ["primary", "secondary", "special"]:
		await until(func() -> bool: return c.cool[kind] <= 0.0 and not c.busy(), 6.0)
		c.r.stamina = c.r.most("stamina")
		var foe: Creature = creatures.add_wild("riftclaw", "home", player.global_position - Basis(Vector3.UP, player.riding.yaw).z * (c.radius() + 1.8), 1)
		foe.afflict("root", 9.0)
		var action: String = { "primary": "break_block", "secondary": "place_block", "special": "creature_special" }[kind]
		if info[kind].get("ability", "") == "dive":
			await tap("jump", 40)
		await tap(action, 3)
		if c.cool[kind] > 0.0:
			used.append(kind)
		await wait(110)
		if c.buried:
			await until(func() -> bool: return c.cool[kind] <= 0.0, 15.0)
			await tap(action, 3)
			await wait(30)
		if is_instance_valid(foe):
			creatures.all.erase(foe)
			foe.queue_free()
		await wait(30)
	check(used.size() == 3 and player.mount == c, "%s: uses %s" % [id, str(used)])

	if player.flying:
		player.velocity = Vector3.ZERO
		Input.action_press("descend")
		await until(func() -> bool: return not player.flying, 12.0)
		Input.action_release("descend")
	await until(func() -> bool: return player.is_on_floor() and not c.busy(), 5.0)
	await tap("use")
	await wait(20)
	check(player.mount == null and not c.ridden and player.is_on_floor() and player.global_position.distance_to(c.global_position) > c.radius() * 0.6 and not building.busy, "%s: gets off beside it" % id)


## How far hips, hands and feet are from where the saddle wants them.
func _fit(c: Creature) -> Array:
	if player.mount != c or c.rig == null:
		return [9.0, 9.0, 9.0]
	var model: Node3D = player._model
	var pose: Dictionary = player.riding.pose()
	var hips: float = (model.to_global(model._globals[0].origin)).distance_to(pose["seat"].origin)
	var hands := 0.0
	var feet := 0.0
	for i in 2:
		hands = maxf(hands, model.to_global(model._globals[model.Bone.UPPER_ARM_R + i * 3 + 2].origin).distance_to(pose["hands"][i]))
		feet = maxf(feet, model.to_global(model._globals[model.Bone.THIGH_R + i * 4 + 2].origin).distance_to(pose["feet"][i]))
	return [hips, hands, feet]


func _own_way(c: Creature, id: String, mode: String) -> void:
	var from := player.global_position
	match mode:
		"fly":
			await tap("jump", 60)
			Input.action_press("move_forward")
			await wait(120)
			var fit := _fit(c)
			Input.action_release("move_forward")
			check(player.flying and player.global_position.y > from.y + 2.0 and player.mount == c and fit[0] < 0.15, "%s: flies, %.1f m up" % [id, player.global_position.y - from.y])
			await tap("use")
			check(player.mount == c, "%s: does not let go in the air at once" % id)
			await wait(100)
			place(at + Vector3.UP * 3.0)
			Input.action_press("descend")
			await until(func() -> bool: return not player.flying, 12.0)
			Input.action_release("descend")
			check(not player.flying and player.is_on_floor(), "%s: lands" % id)
		"glide":
			place(at + Vector3.UP * 9.0)
			Input.action_press("jump")
			await wait(50)
			var speed: float = -player.velocity.y
			var y: float = c.rig.glide
			Input.action_release("jump")
			check(speed > 0.5 and speed < 2.5 and y > 0.5, "%s: glides, sinking %.1f m/s" % [id, speed])
			await until(func() -> bool: return player.is_on_floor(), 5.0)
		"climb":
			var wall := StaticBody3D.new()
			wall.collision_layer = 1
			var shape := CollisionShape3D.new()
			shape.shape = BoxShape3D.new()
			shape.shape.size = Vector3(6, 7, 1)
			wall.add_child(shape)
			main.add_child(wall)
			place(at + Vector3.UP * 0.1)
			wall.global_position = at + Vector3(0, 3.5, -3.0)
			player._pivot.rotation = Vector3.ZERO
			Input.action_press("move_forward")
			var highest := 0.0
			var climbed := false
			for i in 260:
				await wait(1)
				climbed = climbed or player.riding.climbing
				highest = maxf(highest, player.global_position.y - at.y)
			Input.action_release("move_forward")
			check(climbed and highest > 5.0, "%s: climbs a wall, %.1f m" % [id, highest])
			wall.queue_free()
			await wait(2)
			place(at + Vector3.UP * 0.1)
			await wait(60)
		_:
			place(at + Vector3.UP * 0.1)
			await wait(20)
			await tap("jump")
			var top := 0.0
			for i in 80:
				await wait(1)
				top = maxf(top, player.global_position.y - at.y)
			check(top > float(Species.get_info(id)["ride"]["jump"]) * 0.8, "%s: jumps %.1f m" % [id, top])
