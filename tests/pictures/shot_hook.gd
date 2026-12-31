extends "res://tests/support/expansion_test.gd"
## Pictures of the grappling hook, the better gliders, the charged crystals and the charms.
## --only=mark, rope, gliders, crystals, charms or light; all without it.

const Gfx = preload("res://scripts/core/gfx.gd")

var player: CharacterBody3D


func _run() -> void:
	player = main.player
	main.creatures.spawning = false
	main.atmosphere.day_minutes = 0.0
	main.atmosphere.time_of_day = 10.0
	main.hud._set_help(false)
	give({ "hook_1": 1 })
	for part: String in ["mark", "rope", "gliders", "crystals", "charms", "light"]:
		if options.get("only", part) == part:
			await call("_" + part)


func eye_off() -> void:
	var eye := root.get_node_or_null("Eye")
	if eye:
		eye.free()
	player.get_camera().make_current()


func aim(at: Vector3) -> void:
	for i in 8:
		var way: Vector3 = at - player.get_camera().global_position
		player._pivot.rotation.y = atan2(-way.x, -way.z)
		player._pivot.rotation.x = asin(way.normalized().y)
		await frames(2)


func tap(action: String) -> void:
	Input.action_press(action)
	await wait(2)
	Input.action_release(action)


## The rim of home in this direction: a place well on the land.
func rim(way: Vector3, inside: float) -> Vector3:
	var at: Vector3 = way * (main.world.home_rim(atan2(way.z, way.x)) - inside)
	return Vector3(at.x, main.world.ground_height(at.x, at.z), at.z)


func _mark() -> void:
	eye_off()
	var trees := get_nodes_in_group("harvestable").filter(func(n: Node3D) -> bool: return n.get_meta("resource") == "wood" and n.global_position.length() < 60.0 and n.global_position.length() > 12.0)
	var tree: Node3D = trees[0]
	var from := tree.global_position + (Vector3.ZERO - tree.global_position).normalized() * 9.0
	from.y = main.world.ground_height(from.x, from.z) + 0.2
	player.global_position = from
	await wait(40)
	for up: float in [3.0, 3.6, 4.4]:
		await aim(tree.global_position + Vector3.UP * up)
		await wait(15)
		print("INFO ", main.hook.target, " ", main.hook.useful)
		if main.hook.useful:
			break
	await frames(10)
	await save("mark_tree")
	await tap("hook")
	await wait(16)
	await save("pull_tree")
	await wait(80)
	await save("hang_tree")
	main.hook.let_go()


func _rope() -> void:
	for id: String in ["hook_1", "hook_2"]:
		give({ id: 1 })
		eye_off()
		main.hook.let_go()
		var way := Vector3(0.6, 0, 0.8)
		var edge := rim(way, 1.0)
		player.global_position = edge + way * 2.4 + Vector3.UP * 0.5
		player.velocity = way * 2.0
		player._pivot.rotation = Vector3(0.6, atan2(way.x, way.z), 0)
		for i in 90:
			await physics_frame
			if player.global_position.y < edge.y - 4.0:
				break
		await aim(edge)
		print("INFO below the edge by ", edge.y - player.global_position.y, " ", main.hook.seek(true))
		await save("fall_" + id)
		await tap("hook")
		var side := way.cross(Vector3.UP)
		for i in 3:
			await wait(8)
			var middle: Vector3 = player.global_position + Vector3.UP
			view(middle + side * 6.0 + way * 3.0, middle.lerp(main.hook._tip, 0.35), 60.0)
			await frames(1)
			await save("rope_%s_%d" % [id, i])
		await wait(90)
		print("INFO ends at ", player.global_position - edge, " on the floor ", player.is_on_floor())
		eye_off()


func _gliders() -> void:
	main.hud.visible = false
	main.progress.unlock("glider", true)
	for id: String in ["", "glider_2", "glider_3"]:
		if id != "":
			give({ id: 1 })
		player.global_position = Vector3(5, 60, 60)
		player.velocity = Vector3(0, 0, -6)
		player._pivot.rotation = Vector3.ZERO
		Input.action_press("jump")
		for shot: Array in [["back", Vector3(1.8, 1.9, 5.2)], ["front", Vector3(-2.2, 0.2, -4.6)]]:
			for i in 60:
				view(player.shown_at + shot[1] + Vector3.UP, player.shown_at + Vector3.UP * 1.3, 55.0)
				await process_frame
			await save("glider_%s_%s" % [id if id != "" else "glider_1", shot[0]])
		Input.action_release("jump")
		await wait(30)
	main.sky.hold("wind")
	main.sky.weather.snap()
	eye_off()
	player.global_position = Vector3(5, 60, 60)
	Input.action_press("jump")
	var wind: Vector3 = main.sky.wind_push()
	player._pivot.rotation = Vector3(-0.1, atan2(-wind.x, -wind.z), 0)
	await wait(120)
	await save("tailwind")
	Input.action_release("jump")
	main.sky.hold("clear")
	main.sky.weather.snap()
	main.hud.visible = true


func _crystals() -> void:
	eye_off()
	main.hud.visible = false
	main.sky.hold("storm")
	main.sky.weather.snap()
	main.atmosphere.time_of_day = 19.5
	stand(main.world, Vector3(8, main.world.ground_height(8, 14) + 0.2, 14))
	await wait(20)
	var at := Vector3.ZERO
	for i in 400: # a free place, so that it is seen
		at = player.global_position + Vector3(sin(i * 2.4), 0, cos(i * 2.4)) * (3.0 + i * 0.05)
		at.y = main.world.ground_height(at.x, at.z)
		if get_nodes_in_group("harvestable").all(func(n: Node3D) -> bool: return n.global_position.distance_to(at) > 4.5):
			break
	main.hook.charged.leave(at)
	view(at + Vector3(-1.6, 1.2, 2.2), at + Vector3.UP * 0.35, 55.0)
	await frames(60)
	await save("charged_near")
	main.hook.charged.strike_far()
	view(at + Vector3(-9, 4.5, 14), at + Vector3.UP, 60.0)
	await frames(30)
	await save("charged_far")
	main.sky.hold("clear")
	main.sky.weather.snap()
	main.atmosphere.time_of_day = 10.0
	view(at + Vector3(-3, 1.8, 4), at + Vector3.UP * 0.35, 55.0)
	await frames(60)
	await save("charged_day")
	main.sky.hold("crystal")
	main.sky.weather.snap()
	for c: Node3D in main.creatures.all.duplicate(): # none in front of the picture
		c.visible = false
	var shard: Node3D = main.sky.weather.drop_shard()
	if shard:
		view(shard.global_position + Vector3(-1.8, 1.2, 2.4), shard.global_position + Vector3.UP * 0.4, 55.0)
		await frames(60)
		await save("shower_crystal")
	main.sky.hold("clear")
	main.hud.visible = true


func _charms() -> void:
	eye_off()
	var things := { "hook_1": 1, "hook_2": 1, "glider_2": 1, "glider_3": 1, "charged_crystal": 3, "wood": 40, "berry": 6 }
	for charm: Dictionary in main.hook.charms.rules["list"]:
		things[charm["id"]] = 1
	give(things)
	main.hook.charms.wear("charm_ring")
	main.hook.charms.wear("charm_voice")
	main.hud.open_inventory()
	var bag: Control = main.hud._bag
	for size: float in [1.0, 0.7, 1.4]:
		Gfx.instance.set_value("ui_scale", size)
		bag.show_group("charm")
		bag.choose("charm_ring" if size == 1.0 else "charm_voice")
		await frames(20)
		await save("charms_%d" % int(size * 100))
	Gfx.instance.set_value("ui_scale", 1.0)
	bag.show_group("gear")
	bag.choose("glider_3")
	await frames(20)
	await save("gear")
	root.size = Vector2i(1024, 576)
	bag.show_group("charm")
	bag.choose("charm_needle")
	await frames(20)
	await save("charms_1024")
	main.hud.close_inventory()
	await frames(20)


func _light() -> void:
	eye_off()
	give({ "charm_seed": 1, "charm_needle": 1 })
	main.atmosphere.time_of_day = 23.5
	stand(main.world, Vector3(6, main.world.ground_height(6, 14) + 0.2, 14))
	player._pivot.rotation = Vector3(-0.15, 0.6, 0)
	await wait(90)
	await save("night_before")
	main.hook.charms.wear("charm_seed")
	main.hook.charms.wear("charm_needle")
	await wait(120)
	await save("night_light")
