extends "res://tests/support/expansion_test.gd"
## The better gliders, the grappling hook, what the weather does to beds and to the ground, and the charms. Runs in parts with
## --only= gliders, hook, shore, limits, weather, charms or save; all of them without it.

const Grid = preload("res://scripts/building/building_grid.gd")

const AT := Vector3(0, 150, -260) ## empty air for the things that are built here

var player: CharacterBody3D
var hook: Node3D


func _run() -> void:
	for part: String in ["gliders", "hook", "shore", "limits", "weather", "charms", "save"]:
		if options.get("only", part) != part:
			continue
		if part != options.get("only", "gliders"):
			await start()
		player = main.player
		hook = main.hook
		main.creatures.spawning = false
		print("--- ", part)
		await call("_" + part)


func block(at: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	body.add_child(shape)
	main.world.add_child(body)
	body.global_position = at
	return body


func aim(at: Vector3) -> void:
	for i in 6:
		var way: Vector3 = at - player.get_camera().global_position
		player._pivot.rotation.y = atan2(-way.x, -way.z)
		player._pivot.rotation.x = asin(way.normalized().y)
		await frames(3)


func tap(action: String) -> void:
	Input.action_press(action)
	await wait(2)
	Input.action_release(action)


func put_player(at: Vector3) -> void:
	hook.let_go()
	player.global_position = at
	player.velocity = Vector3.ZERO
	player.stamina = 100.0
	player.tired = false


# --- Gliders --------------------------------------------------------------------

func _glide_for(seconds: float) -> Vector3:
	put_player(Vector3(0, 95, 100))
	player._pivot.rotation = Vector3.ZERO
	await wait(20)
	Input.action_press("jump")
	await wait(90)
	var from := player.global_position
	await wait(roundi(seconds * 60))
	var gone := player.global_position - from
	Input.action_release("jump")
	await wait(20)
	return Vector3(gone.x, gone.y, gone.z) / seconds


func _gliders() -> void:
	main.progress.unlock("glider", true)
	var ways: Array[Vector3] = []
	for id: String in ["", "glider_2", "glider_3"]:
		if id != "":
			give({ id: 1 })
		ways.append(await _glide_for(1.5))
		print("INFO glider '%s': %.1f m/s, sinks %.2f, that is %.1f to 1" % [id, -ways[-1].z, -ways[-1].y, ways[-1].z / ways[-1].y])
	check(absf(ways[0].z + 9.0) < 0.5 and absf(ways[0].y + 2.2) < 0.15, "the first glider flies as before")
	check(ways[1].z < ways[0].z - 1.0 and ways[1].y > ways[0].y + 0.3, "the second is faster and flatter")
	check(ways[2].z < ways[1].z - 1.5 and ways[2].y > ways[1].y + 0.3, "the third still more")
	var glider: Node3D = player._glider
	check(glider._model.mesh == glider._meshes[3], "and it looks different")

	main.sky.hold("wind")
	await wait(3)
	var wind: Vector3 = main.sky.wind_on(Vector3(0, 95, 60), player)
	var turned: Array[float] = []
	for side: float in [1.0, -1.0]:
		put_player(Vector3(0, 95, 60))
		await wait(20)
		player._pivot.rotation = Vector3(0, atan2(-wind.x * side, -wind.z * side), 0)
		Input.action_press("jump")
		player._glide_way = wind.normalized() * side
		await wait(150)
		turned.append(Vector2(player.velocity.x, player.velocity.z).length())
		if side > 0.0:
			check(player.tailwind > 3.0 and player.velocity.y > -1.2 * 0.95, "tailwind carries it: +%.1f m/s, sinks %.2f" % [player.tailwind, -player.velocity.y])
		Input.action_release("jump")
	check(turned[0] > 12.5 + 3.0 and turned[1] > 8.0 and turned[1] < 12.5, "with the wind %.1f m/s, against it %.1f" % turned)
	main.sky.hold("clear")
	main.progress.mark("journal")
	main.sky.currents._show()
	var up: Vector3 = main.sky.currents.updrafts[0]["foot"]
	put_player(up + Vector3.UP * 12.0)
	player._pivot.rotation = Vector3.ZERO
	await wait(5)
	Input.action_press("jump")
	for i in 60:
		await physics_frame
		player.global_position.x = up.x
		player.global_position.z = up.z
	check(player.velocity.y > 8.0, "rising air lifts it half as much again: %.1f m/s" % player.velocity.y)
	Input.action_release("jump")
	give({ "glider_3": 0, "glider_2": 0 })
	check(is_equal_approx(hook.glider["sink"], 2.2), "without them it is the first one again")


# --- The hook ---------------------------------------------------------------------

func _hook() -> void:
	var floor_top := AT
	block(AT - Vector3.UP * 0.5, Vector3(16, 1, 16))
	put_player(AT + Vector3(0, 0.1, 5))
	await wait(30)
	await tap("hook")
	check(hook.state == hook.State.IDLE, "nothing happens without a hook")
	give({ "hook_1": 1 })

	# A wall with a top to stand on.
	var wall := block(AT + Vector3(0, 4, -5), Vector3(8, 8, 3))
	await aim(AT + Vector3(0, 5.0, -3.5))
	await wait(12)
	check(hook.useful and hook.target["on"] == wall, "the mark shows a wall up there")
	await tap("hook")
	check(hook.state != hook.State.IDLE and player.stamina < 90.0, "it shoots and costs breath: %.0f left" % player.stamina)
	var fastest := 0.0
	var deep := false
	for i in 150:
		await physics_frame
		fastest = maxf(fastest, player.velocity.length())
		var here: Vector3 = wall.to_local(player.global_position + Vector3.UP * 0.9)
		deep = deep or absf(here.x) < 4.0 and absf(here.y) < 4.0 and absf(here.z) < 1.5
	check(player.is_on_floor() and absf(player.global_position.y - floor_top.y - 8.0) < 0.3, "and pulls the player onto it: %.1f m up, up to %.1f m/s" % [player.global_position.y - floor_top.y, fastest])
	check(not deep and player.health >= player.most_health() and fastest < 17.0, "around the edge, not through it, and without harm")

	# Out of reach, and too tired.
	put_player(AT + Vector3(0, 0.1, 5))
	await wait(30)
	var far := block(AT + Vector3(0, 6, -20), Vector3(8, 12, 2))
	wall.global_position += Vector3(40, 0, 0)
	await wait(3)
	await aim(AT + Vector3(0, 6, -19))
	await wait(12)
	check(not hook.useful, "no mark for what is out of reach")
	await tap("hook")
	check(hook.state == hook.State.IDLE and messages.size() >= 0, "and no shot")
	give({ "hook_2": 1 })
	await wait(20)
	check(hook.useful, "the Storm Line reaches it")
	player.stamina = 5.0
	await tap("hook")
	check(hook.state == hook.State.IDLE, "too tired for it")
	give({ "hook_2": 0 })
	far.queue_free()

	# Falls beside the edge and saves itself.
	wall.queue_free()
	put_player(AT + Vector3(0, 0.1, 9.6))
	player._pivot.rotation = Vector3(0.7, 0, 0)
	for i in 200:
		await physics_frame
		if player.global_position.y < AT.y - 5.0:
			break
	var speed: float = player.velocity.y
	await aim(AT + Vector3(0, -0.6, 8.0))
	print("INFO falls with %.1f, is %.1f below, aims at %s" % [speed, AT.y - player.global_position.y, hook.seek(true)])
	await tap("hook")
	check(hook.state != hook.State.IDLE, "in the fall it finds the edge")
	await wait(150)
	check(player.is_on_floor() and player.global_position.y > AT.y - 0.2 and player.health >= player.most_health(), "and one stands on the island again: %s" % (player.global_position - AT))

	# Something that has no top: hangs, is let down, and nobody is hurt.
	var high := block(AT + Vector3(0, 14, 0), Vector3(3, 6, 3))
	block(AT + Vector3(0, 24, 0), Vector3(6, 14, 6))
	put_player(AT + Vector3(0, 0.1, 6))
	await wait(30)
	await aim(AT + Vector3(0, 12.5, 1.5))
	await tap("hook")
	await wait(110)
	check(hook.state == hook.State.HANG and absf(player.global_position.y - AT.y - 11.2) < 1.5, "hangs at a wall without an edge, %.1f m up" % (player.global_position.y - AT.y))
	var hurt := [false]
	player.fell_hard.connect(func(_harm: float) -> void: hurt[0] = true)
	await wait(60 * 8)
	check(hook.state == hook.State.IDLE and player.is_on_floor() and not hurt[0], "is let down after a while, and lands unhurt")

	# Jumping lets go and keeps the speed.
	put_player(AT + Vector3(0, 0.1, 6))
	await wait(30)
	await aim(AT + Vector3(0, 12.5, 1.5))
	await tap("hook")
	await wait(28)
	var before: Vector3 = player.velocity
	await tap("jump")
	check(hook.state == hook.State.IDLE and player.velocity.y > before.y - 1.0 and before.y > 9.0, "a jump lets go with %.1f m/s upwards" % player.velocity.y)
	await wait(100)

	# It is no brake for whoever shoots at the ground below.
	hurt[0] = false
	put_player(AT + Vector3(6, 16, 6))
	await wait(45)
	await aim(AT + Vector3(6, 0, 4))
	player.health = player.most_health()
	await tap("hook")
	await wait(90)
	check(hurt[0], "a hook in the ground does not save one from a hard landing")

	# What it holds on to can go.
	put_player(AT + Vector3(0, 0.1, 6))
	player.health = player.most_health()
	await wait(40)
	await aim(AT + Vector3(0, 12.5, 1.5))
	await tap("hook")
	await wait(25)
	high.free()
	await wait(5)
	check(hook.state == hook.State.IDLE, "lets go when the thing is gone")
	await wait(60)
	check(main.building.in_use == "" and not hook._line.visible, "and is put away")


# --- Falling off home -----------------------------------------------------------------

## All around the real shore: falls 6 m past it, looks up at the edge and shoots.
func _shore() -> void:
	give({ "hook_1": 1 })
	var saved := 0
	var hanging := 0
	for k in 16:
		var way := Vector3(cos(TAU * k / 16.0), 0, sin(TAU * k / 16.0))
		var edge: Vector3 = way * (main.world.home_rim(atan2(way.z, way.x)) - 0.3)
		edge.y = main.world.ground_height(edge.x, edge.z)
		put_player(edge + way * 1.4 + Vector3.UP * 0.3)
		player.health = player.most_health()
		player.velocity = way * 3.0
		player._pivot.rotation = Vector3(0.5, atan2(way.x, way.z), 0)
		for i in 90:
			await physics_frame
			if player.global_position.y < edge.y - 6.0:
				break
		await aim(edge)
		await tap("hook")
		for i in 50:
			await wait(6)
			if hook.state == hook.State.HANG or hook.state == hook.State.IDLE and player.is_on_floor():
				break
		var place: Vector3 = player.global_position - edge
		if place.length() < 11.0 and place.y > -1.0 and player.velocity.y > -1.0:
			saved += 1
		elif hook.state == hook.State.HANG:
			hanging += 1
			print("INFO hangs in direction %d, %s from the edge" % [k, place])
		else:
			print("INFO lost in direction %d: %s, speed %s, state %d" % [k, place, player.velocity, hook.state])
	check(saved >= 13 and saved + hanging == 16, "of 16 falls off the shore %d end on the island, %d hanging at the rock" % [saved, hanging])


# --- Where it must not work ---------------------------------------------------------

func _limits() -> void:
	block(AT - Vector3.UP * 0.5, Vector3(16, 1, 16))
	block(AT + Vector3(0, 4, -5), Vector3(8, 8, 3))
	give({ "hook_1": 1 })
	put_player(AT + Vector3(0, 0.1, 5))
	await wait(30)
	await aim(AT + Vector3(0, 5.0, -3.5))
	main.building.busy = true
	check(hook.problem() == "-", "not while the mouse is needed for something else")
	main.building.busy = false
	main.anchor.step = main.anchor.Step.PLACE
	check(hook.problem() == "-", "nor while an island is pulled")
	main.anchor.step = main.anchor.Step.IDLE
	player.asleep = true
	check(hook.problem() == "-", "nor asleep")
	player.asleep = false
	check(hook.problem() == "", "else it works")
	await tap("hook")
	await wait(12)
	check(hook.holds(), "it pulls")
	main.guardians.awaken("grove", Transform3D(Basis.IDENTITY, Vector3(0, main.world.ground_height(0, 0), 0)), 12.0)
	await wait(5)
	check(main.guardians.busy() and hook.state == hook.State.IDLE, "a guardian that wakes makes it let go")
	await tap("hook")
	check(hook.state == hook.State.IDLE, "and it does not hold while one is awake")
	main.guardians.fight.queue_free()
	main.guardians.fight = null

	var ruin: Node3D = main.ruins.of("storm")
	ruin.main.world.wake(ruin.global_position, 60.0)
	var high := block(ruin.to_global(Vector3(0, 9, 0)), Vector3(3, 3, 3))
	var low := block(ruin.to_global(Vector3(0, -1, 0)), Vector3(3, 3, 3))
	var results := []
	for body: Node3D in [high, low]:
		var from := body.global_position + Vector3(0, 0, 9)
		put_player(from - Vector3.UP * 1.2)
		await wait(2)
		var at := body.global_position + Vector3(0, 0, 1.5)
		player.global_position = from - Vector3.UP * 1.2
		var way := (at - from).normalized()
		results.append(hook._along(from, way))
	check(results[0].has("refused"), "the high parts of a ruin give no hold before it is solved")
	check(results[1].has("on"), "but its edge does, for whoever falls: %s" % str(results[1].keys()))
	main.progress.mark("puzzle storm")
	put_player(high.global_position + Vector3(0, -1.2, 9))
	await physics_frame
	player.global_position = high.global_position + Vector3(0, -1.2, 9)
	check(hook._along(high.global_position + Vector3(0, 0, 9), Vector3.FORWARD).has("on"), "afterwards they do")


# --- Weather ----------------------------------------------------------------------------

func put(id: String, at: Vector3) -> StaticBody3D:
	var b: Node = main.building
	at.y = main.world.ground_height(at.x, at.z)
	var body: StaticBody3D = b._put({ "id": id, "style": b.definition(id)["styles"].keys()[0], "building": null, "at": Transform3D(Basis.IDENTITY, at), "on": null })
	b.built.emit(id, body)
	return body


func _weather() -> void:
	var e: Node = main.energy
	var bed := put("garden_bed", Vector3(5, 0, 9))
	main.sky.hold("clear")
	await wait(80)
	check(not e.rained_on(bed), "a dry bed in fine weather")
	var grown := []
	for weather: String in ["clear", "rain"]:
		main.sky.hold(weather)
		main.sky.weather.snap()
		await wait(80)
		var before: float = e._state[bed]["time"]
		await wait(240)
		grown.append(float(e._state[bed]["time"]) - before)
	print("INFO state of a bed: ", e._state[bed])
	check(e.rained_on(bed) and is_zero_approx(e.uses(bed)), "rain waters it, and it needs no energy")
	check(grown[1] > grown[0] * 2.5, "it grows %.1f times as fast as dry" % (grown[1] / maxf(grown[0], 0.0001)))
	var roof := block(bed.global_position + Vector3.UP * 4.0, Vector3(4, 0.3, 4))
	await wait(80)
	check(not e.rained_on(bed), "not below a roof")
	roof.queue_free()

	# Lightning.
	main.sky.hold("storm")
	main.sky.weather.snap()
	stand(main.world, Vector3(8, main.world.ground_height(8, 14) + 0.2, 14))
	await wait(30)
	var charged: Node3D = hook.charged
	check(charged.lying().is_empty(), "no charged crystals before a bolt")
	var spot := Vector3(11, main.world.ground_height(11, 14), 14)
	main.sky.weather._target = spot
	main.sky.weather._strike()
	check(charged.lying().size() == 1 and charged.lying()[0].global_position.distance_to(spot) < 0.1, "a bolt leaves one")
	for i in 40:
		charged.strike_far()
	check(charged.lying().size() == 4, "not more than four in a storm: %d" % charged.lying().size())
	var near := 0
	for body: Node3D in charged.lying():
		near += int(body.global_position.distance_to(player.global_position) < 14.0)
	check(near == 1, "the others are further away")
	var one: Node3D = charged.lying()[0]
	check(use_text(one) != "", "it can be picked up: " + use_text(one))
	use(one)
	check(main.building.count("charged_crystal") == 1 and charged.lying().size() == 3, "and is in the bag")
	charged.leave(spot)
	check(charged.lying().size() == 3, "the storm has no more")
	main.sky.hold("clear")
	main.sky.day += 0.95
	await wait(40)
	check(charged.lying().is_empty(), "they are gone after a day")
	var rod := put("storm_rod", Vector3(14, 0, 14))
	main.sky.hold("storm")
	await wait(70)
	main.sky.weather._target = spot
	main.sky.weather._strike()
	check(not charged.lying().any(func(c: Node3D) -> bool: return c.global_position.distance_to(spot) < 6.0), "a storm rod keeps the bolt")
	rod.queue_free()
	for id: String in ["hook_2", "glider_3"]:
		var recipe: Dictionary = main.building.recipes.filter(func(r: Dictionary) -> bool: return r["id"] == id)[0]
		check(int(recipe["price"]["charged_crystal"]) == 2, "%s takes two of them" % recipe["name"])
	give({ "hook_1": 1, "charged_crystal": 2, "crystal": 30, "hide": 5 })
	main.building.craft(main.building.recipes.filter(func(r: Dictionary) -> bool: return r["id"] == "hook_2")[0])
	check(main.building.count("hook_2") == 1 and main.building.count("hook_1") == 0 and main.building.count("charged_crystal") == 0, "the better hook costs the old one")


# --- Charms -------------------------------------------------------------------------------

func _wear(id: String) -> void:
	hook.charms.take_off(hook.charms.worn[0])
	hook.charms.take_off(hook.charms.worn[1])
	if id != "":
		give({ id: 1 })
		hook.charms.wear(id)


func _jump_height(twice: bool) -> float:
	put_player(AT + Vector3(0, 0.05, 0))
	await wait(30)
	await tap("jump")
	var top := 0.0
	for i in 110:
		await physics_frame
		top = maxf(top, player.global_position.y - AT.y)
		if twice and i == 20:
			tap("jump")
	return top


func _charms() -> void:
	var charms: Node3D = hook.charms
	block(AT - Vector3.UP * 0.5, Vector3(30, 1, 30))
	main.progress.mark("guardian storm")
	await wait(330)
	check(main.building.count("charm_ring") == 1 and "charm_ring" in charms.worn and notices.any(func(n: String) -> bool: return n.begins_with("charm")), "a calmed guardian leaves a charm: " + str(notices))
	main.progress.mark("puzzle grove")
	main.progress.mark("puzzle quarry")
	await wait(330)
	check(main.building.count("charm_seed") == 1 and main.building.count("charm_spring") == 1 and not "" in charms.worn, "ruins too, and two are worn: " + str(charms.worn))
	check(not charms._give("charm_seed"), "each only once")
	charms.wear("charm_spring")
	check("charm_spring" in charms.worn and charms.worn.size() == 2, "a third takes the place of the first")
	give({ "charm_spring": 0 })
	check(not "charm_spring" in charms.worn, "one that is put away is not worn")

	_wear("")
	check(player.wears.is_empty(), "nothing worn, nothing changed")
	var plain := await _jump_height(true)
	check(absf(plain - 1.3) < 0.15, "a jump as before: %.2f" % plain)
	_wear("charm_ring")
	var twice := await _jump_height(true)
	check(twice > 2.1 and twice < 2.8, "a second jump in the air: %.2f" % twice)
	_wear("charm_spring")
	var high := await _jump_height(false)
	check(high > 2.2 and high < 2.7, "almost twice as high: %.2f" % high)

	_wear("charm_feather")
	put_player(AT + Vector3(0, 25, 0))
	player.health = player.most_health()
	await wait(120)
	check(absf(player.velocity.y + 6.5) < 0.5, "falls slowly: %.1f m/s" % player.velocity.y)
	await wait(200)
	check(player.is_on_floor() and player.health == player.most_health(), "and lands unhurt from 25 m")

	_wear("charm_root")
	var used := []
	for id: String in ["", "charm_root"]:
		_wear(id)
		put_player(AT + Vector3(0, 0.05, 12))
		player._pivot.rotation = Vector3.ZERO
		await wait(20)
		Input.action_press("move_forward")
		Input.action_press("sprint")
		await wait(120)
		used.append(100.0 - player.stamina)
		Input.action_release("move_forward")
		Input.action_release("sprint")
	check(used[1] < used[0] * 0.6 and used[1] > used[0] * 0.5, "running takes %.1f instead of %.1f" % [used[1], used[0]])

	_wear("charm_pearl")
	player.afflict("poison")
	check(not player.ailing(), "poison does not hold")
	_wear("charm_bell")
	put_player(AT + Vector3(0, 0.05, 0))
	await wait(20)
	player.take_damage(5.0, player.global_position + Vector3.RIGHT)
	check(player.velocity.length() < 0.5, "a blow does not push")
	_wear("charm_quiet")
	player.health = 50.0
	await wait(60 * 5)
	check(player.health > 65.0, "standing still heals even after a blow: %.0f" % player.health)

	_wear("charm_seed")
	main.atmosphere.time_of_day = 23.0
	await wait(150)
	check(charms._lamp.visible and charms._lamp.light_energy > 1.0, "a light at night")
	main.atmosphere.time_of_day = 12.0
	await wait(150)
	check(not charms._lamp.visible, "and none by day")

	_wear("charm_needle")
	stand(main.world, Vector3(0, main.world.ground_height(0, 8) + 0.2, 8))
	await wait(60)
	check(main.atlas.marks.has("unread stone"), "the needle shows a stone")
	var where: Vector3 = main.atlas.marks["unread stone"]["at"]
	var list: Array = main.discovery.stones["home"]
	check(list.any(func(s: Variant) -> bool: return s != null and s.global_position.distance_to(where) < 0.1), "one that is not read")
	_wear("")
	check(not main.atlas.marks.has("unread stone"), "and nothing without it")

	_wear("charm_voice")
	var falls := [0]
	player.fell.connect(func() -> void: falls[0] += 1)
	stand(main.world, Vector3(0, main.world.ground_height(0, 8) + 0.2, 8))
	await wait(60)
	var firm := player.global_position
	give({ "wood": 50 })
	player.global_position = Vector3(0, -10, 400)
	await wait(120)
	check(player.global_position.distance_to(firm) < 1.5 and falls[0] == 0 and main.building.count("wood") == 50, "the voice carries one back, and nothing is lost")
	await wait(20)
	player.global_position = Vector3(0, -10, 400)
	await wait(120)
	check(falls[0] == 1, "but only once a day")
	main.sky.day += 1.01
	check(charms.can_catch(), "the next day again")

	_wear("charm_rain")
	check(player.wears["swim"] > 1.5, "swims faster")

	# The inventory.
	var bag: Control = main.hud._bag
	main.hud.open_inventory()
	bag.show_group("charm")
	bag.choose("charm_ring")
	check(bag._grid.get_child_count() == charms.owned().size() and bag._worn.get_child_count() == 2 and bag._worn.visible, "the inventory shows the charms and the two places")
	var button: Button = bag._page.get_children().filter(func(n: Node) -> bool: return n is Button)[0]
	button.pressed.emit()
	check("charm_ring" in charms.worn, "and puts them on")
	bag.show_group("all")


# --- Saving ---------------------------------------------------------------------------------

func _save() -> void:
	give({ "hook_1": 1, "glider_2": 1, "charm_ring": 1, "charm_seed": 1, "charm_bell": 1 })
	hook.charms.wear("charm_bell")
	hook.charms.wear("charm_ring")
	main.sky.hold("storm")
	var spot := Vector3(11, main.world.ground_height(11, 14), 14)
	hook.charged.leave(spot)
	hook.charms.caught = main.sky.day
	main.save_game.save()
	await start()
	hook = main.hook
	player = main.player
	check(hook.charms.worn == ["charm_bell", "charm_ring"] and player.wears.has("air_jumps"), "what is worn is saved: " + str(hook.charms.worn))
	check(hook.charged.lying().size() == 1 and hook.charged.lying()[0].global_position.distance_to(spot) < 0.1, "the crystal lies where it lay")
	check(not hook._tier.is_empty() and hook.glider["id"] == "glider_2" and player._glider._model.mesh == player._glider._meshes[2], "hook and glider are there")
	hook.charms.wear("charm_voice")
	check(not hook.charms.can_catch(), "what one does not have cannot be worn")

	# A home from before all this.
	main.progress.mark("guardian grove")
	main.progress.mark("puzzle marsh")
	messages.clear()
	hook.load_data({})
	check(main.building.count("charm_root") == 1 and main.building.count("charm_rain") == 1, "an old home gets what it has earned")
	check(messages.size() == 1, "with one message: " + str(messages))
	hook.load_data({})
	check(main.building.count("charm_root") == 1 and messages.size() == 1, "and not again")

	# Nonsense.
	hook.load_data({ "charms": { "worn": [3, "charm_ring", "wood", []], "caught": "x" }, "charged": { "lying": [["home", 1e9, 0, 0, 1], "a", ["nowhere", 0, 0, 0, 1], ["home", 0, 0, 0, 9e9], [1, 2]], "storm": ["a", {}] } })
	check(hook.charms.worn == ["", "charm_ring"] and hook.charged.lying().is_empty() and hook.charms.caught == -1.0, "nonsense is left out: %s" % str(hook.charms.worn))
	hook.load_data({ "charms": 4, "charged": [] })
	check(hook.charms.worn == ["", ""], "and the wrong kind of thing too")
