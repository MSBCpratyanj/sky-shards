extends "res://tests/support/expansion_test.gd"
## Plays the game by itself: walks to things, creatures, water, islands and isles, and presses all keys a player has,
## also at the wrong moment. It looks for script errors (read the log), falling through the ground, places without a
## way out, values that are no numbers, and things that pile up. Options: --seed=1 --minutes=6 (of game time)
## --rich=1 (with resources, tools, weapons and all knowledge) --at=<isle or island>
## --mount=<species> sits on one at first, --dungeon=1 begins in the dungeon of the isle of --at, with all doors open
## godot --headless --fixed-fps 60 --path . --script res://tests/play_bot.gd -- --seed=3 --minutes=8 --rich=1

const Record := preload("res://scripts/creatures/record.gd")
const Keys := preload("res://scripts/core/keys.gd")
const PAGES := ["build_menu", "inventory", "map", "journal", "creature_page"]
const NOW_AND_THEN := ["jump", "jump", "jump", "use", "use", "use", "eat", "rotate_part", "raise_part", "switch_material", "empty_hands", "creature_special", "creature_attack", "call_creatures", "hook", "hook", "build_view", "photo", "descend",
	"slot_1", "slot_2", "slot_3", "slot_4", "slot_5", "slot_6", "slot_7", "slot_8"]

var rng := RandomNumberGenerator.new()
var player: CharacterBody3D
var goal := Vector3.INF
var goal_name := ""
var since := 0.0
var still := 0.0
var worst_still := 0.0
var stood := 0 ## how often it stood still without a menu
var trapped := 0 ## how often no direction led away
var before := Vector3.ZERO
var buried := 0
var home_trips := 0
var visited := {}
var seconds := 0.0


func _run() -> void:
	rng.seed = int(options.get("seed", "1"))
	seed(rng.seed)
	player = main.player
	if options.has("rich"):
		_enrich()
	if options.has("at"):
		await _go_to(String(options["at"]))
	if options.has("mount"):
		await _get_on(String(options["mount"]))
	if options.has("dungeon"): # of the isle of --at
		await _go_in(String(options["at"]))
	var minutes := float(options.get("minutes", "5"))
	var nodes := 0
	var second := 0
	while seconds < minutes * 60.0:
		_steer()
		if rng.randf() < 0.045:
			await _press(NOW_AND_THEN[rng.randi() % NOW_AND_THEN.size()], rng.randi_range(1, 25))
		if rng.randf() < 0.0012:
			await _page()
		if rng.randf() < 0.02:
			await _click(MOUSE_BUTTON_LEFT if rng.randf() < 0.75 else MOUSE_BUTTON_RIGHT, rng.randi_range(1, 50))
		await physics_frame
		seconds += 1.0 / 60.0
		if (still >= 6.0 and paused) or still >= 12.0:
			if paused: # a menu that it opened itself
				_release()
				await _press_key(KEY_ESCAPE, 2)
				await wait(10)
				still = 0.0
			elif still >= 12.0 and not player.asleep and player.mount == null:
				await _try_all_ways()
				still = 0.0
		if int(seconds) != second:
			second = int(seconds)
			_look_after()
			if second >= 60 and nodes == 0:
				nodes = Performance.get_monitor(Performance.OBJECT_NODE_COUNT) as int
			if second % 60 == 0:
				print("INFO minute %d at %s, health %.0f, %d nodes, %d creatures, %d parts, near %s" % [second / 60, str(player.global_position.round()), player.health, Performance.get_monitor(Performance.OBJECT_NODE_COUNT), main.creatures.all.size(), main.building.placed_parts().size(), goal_name])
	_release()
	for i in 3: # out of whatever page or mode is open
		await _press_key(KEY_ESCAPE, 2)
	check(buried == 0, "never below the ground (%d)" % buried)
	check(trapped == 0, "it can walk away from every place (stood still %d times, trapped %d times)" % [stood, trapped])
	check(worst_still < 45.0, "always finds a way on (stood %.0f s)" % worst_still)
	var now := Performance.get_monitor(Performance.OBJECT_NODE_COUNT) as int
	check(minutes < 2.0 or now < nodes * 1.5 + 2000, "things do not pile up: %d nodes after a minute, %d at the end" % [nodes, now])
	check(player.global_position.is_finite() and is_finite(player.health), "all values are numbers")
	print("INFO been to %s, %d times back at the start" % [", ".join(visited.keys()), home_trips])
	await _again()


func _enrich() -> void:
	var things := {}
	for id: String in main.building.items:
		things[id] = 60
	give(things)
	for tech: Dictionary in main.progress.research:
		main.progress.unlock(tech["id"], true)
	main.building.inventory_changed.emit()


## Saved and opened again: the same place in life.
func _again() -> void:
	var saver: Node = main.save_game
	paused = false
	saver.save()
	var parts: int = main.building.placed_parts().size()
	var bag: Dictionary = main.building.inventory.duplicate()
	var level: Variant = main.progress.knowledge
	await start()
	player = main.player
	await wait(60)
	check(main.building.placed_parts().size() == parts, "all %d parts are there after loading (%d)" % [parts, main.building.placed_parts().size()])
	var lost := []
	for id: String in bag:
		if int(main.building.inventory.get(id, 0)) != int(bag[id]):
			lost.append(id)
	check(lost.is_empty(), "the same things in the bag %s" % str(lost))
	check(main.progress.knowledge >= level, "no knowledge is lost (%d, before %d)" % [main.progress.knowledge, level])
	await wait(240)
	check(player.global_position.y > -26.0 and _depth() < 1.5, "stands on firm ground at %s" % str(player.global_position.round()))


# --- Moving -------------------------------------------------------------------

func _steer() -> void:
	since += 1.0 / 60.0
	var flat := goal - player.global_position
	flat.y = 0.0
	if goal == Vector3.INF or flat.length() < 1.8 or since > 25.0:
		_choose_goal()
		return
	var way := atan2(-flat.x, -flat.z)
	player._pivot.rotation.y = lerp_angle(player._pivot.rotation.y, way + sin(since * 0.7) * 0.25, 0.12)
	player._pivot.rotation.x = clampf(player._pivot.rotation.x + rng.randf_range(-0.01, 0.01), -0.7, 0.3)
	_hold(KEY_W, true)
	_hold(KEY_SHIFT, fmod(since, 9.0) > 4.0)
	_hold(KEY_A, still > 1.5 and fmod(since, 4.0) < 1.5)
	_hold(KEY_D, still > 1.5 and fmod(since, 4.0) > 2.5)


func _choose_goal() -> void:
	since = 0.0
	var at := player.global_position
	var choices := []
	for creature: Node3D in main.creatures.all:
		if is_instance_valid(creature) and creature.global_position.distance_to(at) < 70.0:
			choices.append([creature.global_position, "creature"])
	for body: Node3D in get_nodes_in_group("harvestable"):
		if body.global_position.distance_to(at) < 40.0:
			choices.append([body.global_position, "something to gather"])
	for island: Node3D in main.world.sky_islands:
		if island.solid and island.land != null and island.global_position.distance_to(at) < 260.0:
			for place: String in island.land.meta["places"]:
				choices.append([island.to_global(island.place(place)), String(island.info["id"]) + " " + place])
	if main.dungeons and main.dungeons.inside():
		var run: Node3D = main.dungeons.run
		for number: int in [run.here - 1, run.here, run.here + 1, run.here + 1]:
			if not run.rooms.has(number):
				continue
			var room: Node3D = run.rooms[number]
			choices.append([room.to_global(room.start()), "%s %d" % [room.spec["kind"], number]])
			if number == run.here:
				var next: Node3D = run.rooms.get(number + 1)
				if next: # its door is the way on
					choices.append([next.to_global(next.start()), "the way on from %d" % number])
				for body: Node in room.find_children("*", "CollisionObject3D", true, false):
					if body.has_meta("use"):
						choices.append([body.global_position, "something to use"])
	for i in 4:
		var way := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(8.0, 60.0)
		choices.append([at + Vector3(way.x, 0, way.y), "a walk"])
	var chosen: Array = choices[rng.randi() % choices.size()]
	goal = chosen[0]
	goal_name = chosen[1]


func _get_on(species: String) -> void:
	var record := Record.make(species, main.creatures.new_uid(), main.creatures._rng, 8)
	record.tamed = true
	record.happiness = 90.0
	record.growth = 1.0
	record.health = record.most("health")
	record.task = "follow"
	main.creatures.rider = { "level": 20, "xp": 0.0 }
	var c: Node3D = main.creatures._add(record, player.global_position + Vector3(2, 1, 0))
	main.creatures.gear.append({ "uid": main.creatures.new_uid(), "species": species, "tier": 1, "wear": 100.0 })
	main.creatures.equip(c, main.creatures.gear.back()["uid"])
	await wait(20)
	check(main.creatures.ride(c), "sits on a %s" % species)
	await wait(40)


## Into the dungeon, with every room open, so that the bot sees all of it.
func _go_in(id: String) -> void:
	main.dungeons.make_entrance(id)
	await wait(120)
	main.dungeons.enter(id)
	for i in 3000:
		await process_frame
		if main.dungeons.inside() and not main.dungeons.busy:
			break
	check(main.dungeons.inside(), "in the dungeon of " + id)
	for cell: Dictionary in main.dungeons.run.plan["cells"]:
		while not main.dungeons.run.is_made(cell["index"]):
			await process_frame
		var room: Node3D = main.dungeons.run.rooms[cell["index"]]
		if "gate" in room and room.gate and cell["kind"] != "court":
			room.gate.open(true)


func _go_to(id: String) -> void:
	for island: Node3D in main.world.sky_islands:
		if island.info["id"] == id:
			if not island.solid and island.has_method("complete"):
				island.complete()
			var spot: Vector3 = island.place("landing") if island.land != null and island.land.meta["places"].has("landing") else Vector3.ZERO
			player.velocity = Vector3.ZERO
			for i in 600:
				player.global_position = island.to_global(spot) + Vector3.UP * 1.5
				player.velocity = Vector3.ZERO
				await physics_frame
				if island.solid and i > 60:
					break
			check(island.solid, "%s is there" % id)
			return
	check(false, "no island " + id)


## How far below the ground the player is.
func _depth() -> float:
	var at := player.global_position
	for island: Node3D in [null] + main.world.sky_islands:
		var land: Node3D = main.world.land if island == null else island.land
		if land == null or (island != null and not island.solid):
			continue
		var here: Vector3 = land.global_transform.affine_inverse() * at
		if Vector2(here.x, here.z).length() < land.radius * 0.8 and land.dark_at(here) < 0.05:
			var high: float = land.height_at(here.x, here.z)
			if here.y < high - 0.01 and here.y > high - 14.0 and here.y > -12.0:
				return high - here.y
	return 0.0


func _look_after() -> void:
	var at := player.global_position
	if at.y < -20.0:
		home_trips += 1
	if _depth() > 1.6 and not player.is_on_floor():
		buried += 1
		print("INFO %.1f m below the ground at %s, on the way to %s" % [_depth(), str(at.round()), goal_name])
	still = still + 1.0 if at.distance_to(before) < 0.6 else 0.0
	before = at
	if still > worst_still:
		worst_still = still
	for island: Node3D in main.world.sky_islands:
		if island.solid and island.global_position.distance_to(at) < 160.0:
			visited[island.info["id"]] = true


## Where it stands still, a player would turn round: is there a direction in which one gets away, walking or jumping?
func _try_all_ways() -> void:
	stood += 1
	_release()
	await wait(20)
	var from := player.global_position
	var best := 0.0
	for turn in 16:
		var way := atan2(player.global_position.x - goal.x, player.global_position.z - goal.z) + PI + TAU * (turn % 8) / 8.0
		player._pivot.rotation.y = way
		_hold(KEY_W, true)
		_hold(KEY_SPACE, turn >= 8)
		await wait(40)
		_hold(KEY_SPACE, false)
		best = maxf(best, Vector2(player.global_position.x - from.x, player.global_position.z - from.z).length())
		if best > 1.5 or paused:
			break
	_release()
	goal = Vector3.INF
	if best <= 1.5 and not paused:
		trapped += 1
		var isle: Node3D = main.outer.isle_at(from)
		print("INFO trapped at %s, %s of %s, floor %s, speed %s, busy %s, best %.2f m" % [from, isle.to_local(from).snappedf(0.1) if isle else from, isle.info["id"] if isle else "home", player.is_on_floor(), player.velocity.snappedf(0.1), main.building.busy, best])


# --- Keys and mouse, as they come from Windows -----------------------------------

var _held := {}


func _hold(key: int, down: bool) -> void:
	if _held.get(key, false) == down and Input.is_physical_key_pressed(key as Key) == down:
		return
	_held[key] = down
	var event := InputEventKey.new()
	event.physical_keycode = key as Key
	event.keycode = key as Key
	event.pressed = down
	Input.parse_input_event(event)


func _release() -> void:
	for key: int in _held.duplicate():
		_hold(key, false)


func _press_key(key: int, frames_: int) -> void:
	_hold(key, true)
	await _pass(frames_)
	_hold(key, false)
	await _pass(1)


func _press(action: String, frames_: int) -> void:
	await _press_key(Keys.code(action), frames_)


func _click(button: int, frames_: int, at := Vector2.INF) -> void:
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = button as MouseButton
		event.position = root.get_visible_rect().size * 0.5 if at == Vector2.INF else at
		event.global_position = event.position
		event.pressed = down
		Input.parse_input_event(event)
		await _pass(frames_ if down else 1)


## Opens a page, clicks here and there on it, closes it again.
func _page() -> void:
	_release()
	await _press(PAGES[rng.randi() % PAGES.size()], 2)
	await _pass(12)
	var size := root.get_visible_rect().size
	for i in rng.randi_range(2, 9):
		await _click(MOUSE_BUTTON_LEFT, 2, Vector2(rng.randf_range(0.08, 0.92), rng.randf_range(0.08, 0.92)) * size)
		await _pass(5)
	await _press_key(KEY_ESCAPE, 2)
	await _pass(10)


func _pass(count: int) -> void:
	for i in count:
		await process_frame
	seconds += count / 60.0
