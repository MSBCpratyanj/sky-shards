extends "res://tests/support/expansion_test.gd"
## The dungeons: every arrangement can be solved, each room can really be played, and nothing gets lost.
##   test_dungeons.gd -- --only=plan | light | weights | water | leaps | song | guards | rules | save | play --dice=1 [--isles=1,<isle>]
## All but `plan` need an isle: `--isles=1,<isle>`. In `play` a player walks, swims and jumps from the entrance to the treasure.

const Plan = preload("res://scripts/dungeons/plan.gd")
const Light = preload("res://scripts/dungeons/rooms/light.gd")
const Weights = preload("res://scripts/dungeons/rooms/weights.gd")
const Water = preload("res://scripts/dungeons/rooms/water.gd")
const Leaps = preload("res://scripts/dungeons/rooms/leaps.gd")
const Song = preload("res://scripts/dungeons/rooms/song.gd")
const Species = preload("res://scripts/creatures/species.gd")
const Looks = preload("res://scripts/ancient/looks.gd")
const KEYS := ["move_forward", "move_back", "jump", "sprint", "descend"]

var isle := ""
var dungeons: Node
var run: Node
var player: CharacterBody3D
var immortal := false
var lowest := INF
var _shape := CapsuleShape3D.new()


func _run() -> void:
	dungeons = main.dungeons
	player = main.player
	isle = String(options.get("isles", "")).split(",")[-1]
	_shape.radius = 0.42
	_shape.height = 1.6
	physics_frame.connect(func() -> void:
		if immortal and is_instance_valid(player) and player.health < 60.0:
			player.health = player.most_health()
		if is_instance_valid(dungeons) and dungeons.inside():
			lowest = minf(lowest, player.global_position.y))
	var only: String = options.get("only", "plan")
	if only != "plan" and dungeons.island(isle) == null:
		check(false, "the isle \"%s\" is there" % isle)
		return
	await call("_" + only)


# --- Arrangements -----------------------------------------------------------

func _plan() -> void:
	var rules: Dictionary = dungeons.rules
	for biome: String in rules["biomes"]:
		var one: Dictionary = rules["biomes"][biome]
		check(Looks.PLACES.has(biome) and one.has_all(["sign", "about", "fire", "flame", "water", "fog", "density", "ambient", "air", "drift", "petal", "jet", "foes", "boss"]), "%s has a look and everything it needs" % biome)
		var strange := []
		for wave: Array in one["foes"]:
			for foe: String in wave:
				if Species.get_info(foe).is_empty():
					strange.append(foe)
		check(strange.is_empty() and one["foes"].size() >= 3, "the guards of %s are known %s" % [biome, strange])
	for kind: String in Plan.PUZZLES:
		check(rules["words"].has(kind), "there are words on the wall for %s" % kind)
	var bad := []
	var kinds := {}
	var sizes := {}
	var hidden := 0
	var most := 0
	var longest := 0
	for dice in 300:
		for clears: int in [0, 2]:
			var began := Time.get_ticks_msec()
			var plan := Plan.make(dice, clears, 6 + dice % 15, rules)
			longest = maxi(longest, Time.get_ticks_msec() - began)
			var why := _problem(plan)
			if why != "":
				bad.append("%d/%d: %s" % [dice, clears, why])
				continue
			most = maxi(most, plan["attempt"])
			sizes[plan["rooms"]] = int(sizes.get(plan["rooms"], 0)) + 1
			for kind: String in plan["kinds"]:
				kinds[kind] = int(kinds.get(kind, 0)) + 1
			hidden += plan["cells"].filter(func(cell: Dictionary) -> bool: return cell.has("chamber")).size()
	check(bad.is_empty(), "all 600 arrangements are whole and can be solved %s" % [bad.slice(0, 5)])
	check(kinds.size() == Plan.PUZZLES.size(), "all kinds of rooms appear %s" % kinds)
	check(sizes.keys().all(func(n: int) -> bool: return n >= 3 and n <= 5), "three to five rooms %s" % sizes)
	check(hidden >= 600, "each has a hidden chamber (%d)" % hidden)
	check(most < 59, "none needed the way without turns (at most %d attempts)" % most)
	check(longest < 60, "planning takes no time (at most %d ms)" % longest)
	check(str(Plan.make(4, 1, 9, rules)) == str(Plan.make(4, 1, 9, rules)), "the same dice give the same rooms")
	check(str(Plan.make(4, 0, 9, rules)) != str(Plan.make(4, 1, 9, rules)), "after a victory they are others")
	for thing: String in _things(rules["loot"]):
		if main.building.item(thing).is_empty():
			print("INFO this version of the game does not know ", thing)


func _things(loot: Dictionary) -> Array:
	var list: Array = loot["rare"].duplicate()
	for part: String in ["chest", "secret", "tier", "seeds"]:
		list.append_array(loot[part].keys())
	for biome: String in loot["biomes"]:
		list.append_array(loot["biomes"][biome].keys())
	return list


## Why an arrangement could not be played, or "".
func _problem(plan: Dictionary) -> String:
	if plan.is_empty():
		return "no way without a collision"
	var cells: Array = plan["cells"]
	var order := cells.map(func(cell: Dictionary) -> String: return cell["kind"])
	if order[0] != "hall" or order.slice(-3) != ["goal", "court", "treasure"]:
		return "wrong order"
	var all := []
	for cell: Dictionary in cells:
		all.append(cell)
		if cell.has("chamber"):
			all.append(cell["chamber"])
	for i in all.size():
		for k in i:
			if Plan.rect_of(all[i]).grow(-0.06).intersects(Plan.rect_of(all[k])):
				return "%s runs into %s" % [all[i]["kind"], all[k]["kind"]]
	for i in range(1, cells.size()): # each begins where the one before ends
		var before: Dictionary = cells[i - 1]
		var door := Plan.frame_of(before) * _door(before)
		if door.distance_to(Plan.frame_of(cells[i]) * Vector3(0, 0, -1)) > 0.05:
			return "a gap before %s" % cells[i]["kind"]
	for cell: Dictionary in cells:
		var data: Dictionary = cell["data"]
		if cell.has("number") and data.is_empty():
			return "an empty room"
		match cell["kind"]:
			"light":
				var way := Light.solve_it(data)
				if way.is_empty() or not Light.done(data, way[0], way[1]):
					return "light"
				if Light.done(data, data["mirrors"].map(func(m: Dictionary) -> int: return m["face"]), data["mirrors"].map(func(m: Dictionary) -> int: return m["at"])):
					return "light is solved already"
			"weights":
				if Weights.solve_it(data).is_empty():
					return "weights"
			"water":
				if Water.solve_it(data).is_empty():
					return "water"
			"leaps":
				if Leaps.schedule(data, data["pace"]).is_empty() or Leaps.schedule(data, float(data["pace"]) * 1.45).is_empty():
					return "leaps"
				var from := Vector3(0, 0, Leaps.FROM)
				for one: Dictionary in data["stones"]:
					var gap: float = Vector2(one["at"].x - from.x, one["at"].z - from.z).length() - Leaps.SIZE if from.z > Leaps.FROM else one["at"].z - from.z - Leaps.SIZE * 0.5
					if gap > 2.7:
						return "a leap of %.1f m" % gap
					from = one["at"]
				if Leaps.far(cell["d"]) - from.z - Leaps.SIZE * 0.5 > 2.7:
					return "the last leap"
			"song":
				var song: Array = data["song"]
				if song.size() < 4 or song.any(func(note: int) -> bool: return note < 0 or note >= data["count"]):
					return "song"
	return ""


func _door(cell: Dictionary) -> Vector3:
	var exit: Array = cell["exit"]
	return { "back": Vector3(exit[1], exit[2], cell["d"] + 1.0), "left": Vector3(-cell["w"] * 0.5 - 1.0, exit[2], exit[1]), "right": Vector3(cell["w"] * 0.5 + 1.0, exit[2], exit[1]) }[exit[0]]


# --- A player ---------------------------------------------------------------

func enter(kinds: Array = []) -> void:
	dungeons.enter(isle, kinds)
	while dungeons.busy or not dungeons.inside():
		await process_frame
	run = dungeons.run
	await wait(2)


func ready_room(index: int) -> Node3D:
	while not run.is_made(index):
		await process_frame
	return run.rooms[index]


func the(kind: String) -> Node3D:
	for cell: Dictionary in run.plan["cells"]:
		if cell["kind"] == kind:
			return await ready_room(cell["index"])
	return null


func press(action: String, on := true) -> void:
	if on:
		Input.action_press(action)
	else:
		Input.action_release(action)


func still() -> void:
	for key: String in KEYS:
		press(key, false)


func at(room: Node3D) -> Vector3:
	return room.to_local(player.global_position)


func look_to(room: Node3D, to: Vector3, pitch := -0.2) -> void:
	var way := room.to_global(to) - player.global_position
	player._pivot.rotation = Vector3(pitch, atan2(-way.x, -way.z), 0)


## Straight to a place.
func walk(room: Node3D, to: Vector3, near := 0.4, limit := 12.0, fast := false) -> bool:
	press("move_forward")
	press("sprint", fast)
	for i in int(limit * 60.0):
		if not is_instance_valid(room):
			break
		var gap := (to - at(room)) * Vector3(1, 0, 1)
		if gap.length() < near:
			still()
			return true
		look_to(room, to)
		await physics_frame
	if is_instance_valid(room) and OS.get_cmdline_user_args().has("--map"):
		print("INFO stuck at %s on the way to %s, tired %s, slow %s" % [at(room), to, player.tired, player.velocity])
		for i in player.get_slide_collision_count():
			var hit := player.get_slide_collision(i)
			print("INFO   against %s at %s, normal %s" % [hit.get_collider(), room.to_local(hit.get_position()), hit.get_normal()])
	still()
	return false


func _free(room: Node3D, spot: Vector3) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _shape
	query.collision_mask = 1
	query.exclude = [player.get_rid()]
	query.transform = Transform3D(Basis.IDENTITY, room.to_global(spot + Vector3.UP * 1.0))
	return player.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


## Around whatever stands in the way, on level floor.
func go(room: Node3D, to: Vector3, near := 0.6) -> bool:
	var size := 0.5
	var here := at(room)
	var base := here.y
	var cell_of := func(p: Vector3) -> Vector2i: return Vector2i(roundi(p.x / size), roundi(p.z / size))
	var first: Vector2i = cell_of.call(here)
	var from := { first: first }
	var open: Array[Vector2i] = [first]
	var found := Vector2i(9999, 0)
	while not open.is_empty() and from.size() < 6000:
		var now: Vector2i = open.pop_front()
		if Vector2(now.x * size - to.x, now.y * size - to.z).length() <= near:
			found = now
			break
		for way: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var next := now + way
			if from.has(next) or not room.holds(Vector3(next.x * size, base, next.y * size), -0.3) or not _free(room, Vector3(next.x * size, base, next.y * size)):
				continue
			from[next] = now
			open.append(next)
	if found.x == 9999:
		if OS.get_cmdline_user_args().has("--map"): # what is in the way
			for z in range(int(room.d / size), -1, -1):
				var line := ""
				for x in range(int(room.w * 0.5 / size), -int(room.w * 0.5 / size) - 1, -1):
					line += "@" if Vector2i(x, z) == first else ("." if from.has(Vector2i(x, z)) else "#")
				print("INFO ", line)
		return false
	var path: Array[Vector2i] = [found]
	while path[0] != first:
		path.push_front(from[path[0]])
	for i in path.size():
		if i == 0 and path.size() > 1: # he stands there, and its middle may be in a wall
			continue
		if i > 0 and i < path.size() - 1 and path[i] - path[i - 1] == path[i + 1] - path[i]:
			continue
		if not await walk(room, Vector3(path[i].x * size, base, path[i].y * size), 0.2, 6.0):
			return false
	return true


## All things that can be used in a room now, the nearest to `spot` first, whose text begins with `word`.
func things(room: Node3D, word: String, spot := Vector3.INF) -> Array:
	var list := []
	for body: Node in room.find_children("*", "CollisionObject3D", true, false):
		if body.has_meta("use") and use_text(body).begins_with(word):
			list.append(body)
	if spot.is_finite():
		list.sort_custom(func(a: Node3D, b: Node3D) -> bool: return room.to_local(a.global_position).distance_to(spot) < room.to_local(b.global_position).distance_to(spot))
	return list


## Walks to a thing, looks whether a player could aim at it, and uses it.
func act(room: Node3D, word: String, spot := Vector3.INF, walk_there := true) -> bool:
	var list := things(room, word, spot if spot.is_finite() else at(room))
	if list.is_empty():
		print("INFO nothing here says \"%s\"" % word)
		return false
	var body: Node3D = list[0]
	var place := room.to_local(body.global_position)
	if walk_there and not await go(room, place, 2.4) and not await go(room, place, 3.0):
		print("INFO no way to \"%s\" at %s from %s" % [word, place, at(room)])
		return false
	var spots: Array[Vector3] = []
	if walk_there: # it may be seen from the other side only
		for i in 8:
			spots.append(place + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 8.0) * 1.5)
		spots.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_to(at(room)) < b.distance_to(at(room)))
	while not await _sees(room, body, place):
		var next: Variant = spots.pop_front() if not spots.is_empty() else null
		if next == null:
			print("INFO \"%s\" is hidden from everywhere" % word)
			return false
		if _free(room, Vector3(next.x, at(room).y, next.z)):
			await go(room, next, 0.4)
	use(body)
	await wait(3)
	return true


func _sees(room: Node3D, body: Node3D, place: Vector3) -> bool:
	look_to(room, place)
	await wait(4)
	var middle := body.global_position
	for shape: Node in body.get_children():
		if shape is CollisionShape3D and not shape.disabled:
			middle = shape.global_transform * shape.shape.get_debug_mesh().get_aabb().get_center()
	var eye := player.global_position + Vector3.UP * 1.5
	var query := PhysicsRayQueryParameters3D.create(eye, eye + (middle - eye) * 1.2, 1, [player.get_rid()])
	var hit := player.get_world_3d().direct_space_state.intersect_ray(query)
	return not hit.is_empty() and hit["collider"] == body


## The first jump of a leap: runs to the edge and jumps to `to`.
func jump_to(room: Node3D, to: Vector3) -> bool:
	press("move_forward")
	var start := at(room)
	var jumped := false
	for i in 150:
		look_to(room, to)
		var here := at(room)
		var gone := Vector2(here.x - start.x, here.z - start.z).length()
		var gap := Vector2(to.x - here.x, to.z - here.z).length()
		if not jumped and (gone > 0.62 or gap < 2.9):
			press("jump")
			jumped = true
		elif jumped and player.is_on_floor() and here.distance_to(to) < 1.7:
			still()
			player.velocity *= Vector3(0.2, 1, 0.2)
			return true
		if jumped and gap < 0.35:
			press("move_forward", false)
		if here.y < -3.5:
			break
		await physics_frame
	still()
	return false


# --- Each room ---------------------------------------------------------------

## A room alone, solved by the player as it is meant.
func _alone(kind: String) -> void:
	for dice in int(options.get("times", "2")):
		dungeons._states.clear()
		dungeons.island(isle).info["dice"] = 11 + dice * 7 + int(options.get("dice", "0"))
		dungeons._states[isle] = dungeons._fresh()
		dungeons._states[isle]["clears"] = dice * 2
		await enter([kind])
		var room := await the(kind)
		player._put_back(room.to_global(room.start()))
		await wait(20)
		check(not room.solved and not room.gate.is_open, "%s %d: the way on is closed" % [kind, dice])
		var began := Time.get_ticks_msec()
		check(await call("play_" + kind, room), "%s %d can be solved" % [kind, dice])
		check(room.solved and room.gate.is_open and dungeons.state_of(isle)["solved"] == [0], "%s %d: solved, and the gate opens (%d s)" % [kind, dice, room.tried])
		await wait(150)
		check(await leave_room(room), "%s %d: one can go on" % [kind, dice])
		dungeons._out(true)
		await wait(10)


func _light() -> void:
	await _alone("light")


func _weights() -> void:
	await _alone("weights")


func _water() -> void:
	await _alone("water")


func _leaps() -> void:
	await _alone("leaps")


func _song() -> void:
	await _alone("song")


func _guards() -> void:
	await _alone("guards")


## Out by the door of a room into the next cell.
func leave_room(room: Node3D) -> bool:
	var index: int = room.spec["index"]
	await ready_room(index + 1)
	var door := _door(room.spec)
	var before := door + (Vector3(0, 0, -2.6) if room.spec["exit"][0] == "back" else Vector3(-signf(door.x) * 2.6, 0, 0))
	if absf(at(room).y - door.y) < 0.6:
		await go(room, before, 0.7)
	await walk(room, before, 0.5)
	if not await walk(room, door + (door - before) * 0.9, 0.5):
		return false
	await wait(3)
	return run.here == index + 1


func play_light(room: Node3D) -> bool:
	var want := Light.solve_it(room.data)
	for i in room.faces.size():
		var turns := posmod(want[0][i] - room.faces[i], 4)
		while room.slots[i] != want[1][i]:
			var by := signi(want[1][i] - room.slots[i])
			var rail: Array = room.data["mirrors"][i]["rail"]
			var along := (Light.spot(rail[1]) - Light.spot(rail[0])).normalized()
			if not await act(room, "Push the mirror", room._feet[i].position - along * by * 1.02):
				return false
			await wait(50)
		for k in turns:
			if room.solved: # by another way than the one looked up
				return true
			if not await act(room, "Turn the mirror", room._feet[i].position):
				return false
			await wait(60)
	await wait(150)
	return room.solved


func play_weights(room: Node3D) -> bool:
	var way := Weights.solve_it(room.data)
	for step: Array in way["free"]:
		if not await _carry(room, step[1], room._plate_at(step[0])):
			return false
		await wait(110)
		if not way["pan"].has(step[2]) and not way["free"].any(func(other: Array) -> bool: return other[1] == step[2]):
			continue
		if not await _carry(room, step[2], Weights.PAN): # away from the bars, for this plate may be empty again soon
			print("INFO the stone behind the bars is out of reach")
			return false
	while room._on_pan().any(func(i: int) -> bool: return not way["pan"].has(i)): # what is too much goes back
		if not await act(room, "Take", Weights.PAN):
			return false
		if not await act(room, "Put", room._stands[room.carried]):
			return false
	for i: int in way["pan"]:
		if room.where[i] != Weights.ON_PAN and not await _carry(room, i, Weights.PAN):
			return false
	if room.weight() != int(room.data["aim"]):
		print("INFO %d on the pan, wanted %d" % [room.weight(), room.data["aim"]])
		return false
	await go(room, Vector3(0, 0, Weights.LIFT.z - 2.6), 0.6)
	await walk(room, Weights.LIFT + Vector3(0.4, 0, 0), 0.4)
	if not await act(room, "Pull the lever", Vector3.INF, false):
		return false
	await wait(230)
	await walk(room, Vector3(0, 0, Weights.EDGE + 1.6), 0.5)
	return room.solved


func _carry(room: Node3D, i: int, to: Vector3) -> bool:
	if not await act(room, "Take", room._nodes[i].position):
		return false
	if room.carried != i:
		print("INFO took %d instead of %d; stones %s, where %s, way %s, plates %s" % [room.carried, i, room.data, room.where, room.solve_it(room.data), room._plates.map(func(p: Dictionary) -> Array: return [p["stone"], p["down"], p["open"]])])
		return false
	return await act(room, "Lay", to)


func play_water(room: Node3D) -> bool:
	var way := Water.solve_it(room.data)
	for i: int in way[0]:
		if not await _wheel(room, i):
			return false
	var y: float = Water.height(room.data["mark"])
	await wait(60)
	# Down from the bank into the water, and through the passage.
	await go(room, Vector3(4.0, 0, 3.2), 0.6)
	await walk(room, Vector3(3.6, 0, 6.2), 0.5)
	await wait(80)
	if not await swim(room, Vector3(3.4, Water.FLOOR + 0.6, Water.PASS_Z), 0.5) or not await swim(room, Vector3(8.4, Water.FLOOR + 0.6, Water.PASS_Z), 0.6):
		print("INFO did not get through the passage: %s" % at(room))
		return false
	if not await _climb(room, Vector3(8.4, y + 0.28, 15.0)):
		print("INFO could not climb onto the ledge: %s" % at(room))
		return false
	if not await act(room, "Pull the lever", Vector3.INF, false):
		return false
	# Back, up the steps, and the water to the top.
	if not await swim(room, Vector3(8.4, Water.FLOOR + 0.6, Water.PASS_Z), 0.7) or not await swim(room, Vector3(2.0, Water.FLOOR + 0.6, Water.PASS_Z), 0.6):
		print("INFO did not get back: %s" % at(room))
		return false
	press("jump")
	await wait(120)
	still()
	await walk(room, Vector3(-9.6, 0, 19.0), 0.7, 25.0)
	if not await walk(room, Vector3(-9.6, 0, 4.0), 0.6, 25.0):
		print("INFO did not get up the steps: %s" % at(room))
		return false
	await wait(20)
	for i: int in way[1]:
		if not await _wheel(room, i):
			return false
	await wait(60)
	await go(room, Vector3(0, 0, 2.6), 0.5)
	await walk(room, Vector3(0, 0, 8.0), 0.6)
	await walk(room, Vector3(0, 0, 22.6), 0.6, 20.0)
	return await _climb(room, Vector3(0, 0, 26.0)) and room.solved


func _wheel(room: Node3D, i: int) -> bool:
	await go(room, room._wheel_at(i) - Vector3(0, 0, 1.5), 0.4)
	if not await act(room, "Turn the wheel", room._wheel_at(i)):
		return false
	await wait(int(absf(room.data["wheels"][i]) / 0.9 * 60.0) + 20)
	return true


## Under water: in every direction.
func swim(room: Node3D, to: Vector3, near := 0.5) -> bool:
	for i in 900:
		var gap := to - at(room)
		if gap.length() < near:
			still()
			return true
		look_to(room, to)
		press("move_forward", Vector2(gap.x, gap.z).length() > 0.25)
		press("descend", gap.y < -0.25)
		press("jump", gap.y > 0.35)
		await physics_frame
	still()
	return false


func _climb(room: Node3D, to: Vector3) -> bool:
	for i in 900:
		var gap := to - at(room)
		look_to(room, to)
		press("move_forward")
		press("jump", i % 24 < 3 if player.immersed < 1.8 else true)
		await physics_frame
		if player.is_on_floor() and absf(gap.y) < 0.3 and Vector2(gap.x, gap.z).length() < 1.0:
			still()
			await wait(10)
			return true
	still()
	return false


func play_leaps(room: Node3D) -> bool:
	var stones: Array = room.data["stones"]
	var pace: float = room.data["pace"]
	if options.has("slow"):
		await act(room, "Slow")
	for attempt in 6:
		await walk(room, Vector3(0, 0, Leaps.FROM - 1.1), 0.3)
		var fine := true
		for i in stones.size() + 1:
			var last := i == stones.size()
			var to: Vector3 = stones[i]["at"] if not last else Vector3(clampf(at(room).x, -2.5, 2.5), 0, Leaps.far(room.d) + 1.0)
			for k in 600:
				if last:
					break
				var rate := 1.0 / 1.45 if room.slow else 1.0
				var land: float = room.beat_time() + 0.8 * rate
				if Leaps.is_there(stones[i]["beat"], land - 0.25, pace) and Leaps.stays(stones[i]["beat"], land, pace) > 0.9 and Leaps.is_there(stones[i]["beat"], land, pace):
					break
				if i > 0 and stones[i - 1]["beat"] >= 0 and Leaps.stays(stones[i - 1]["beat"], room.beat_time(), pace) < 0.25:
					break
				await physics_frame
			if not await jump_to(room, to):
				fine = false
				break
		if fine:
			await wait(5)
			await walk(room, Vector3(0, 0, Leaps.far(room.d) + 2.5), 0.6)
			return room.solved
		await wait(90)
		print("INFO fell, again from %s with %d health" % [at(room), player.health])
		if at(room).z > Leaps.FROM:
			return false
	return false


func play_song(room: Node3D) -> bool:
	if not await act(room, "Wake the song"):
		return false
	var song: Array = room.data["song"]
	while not room.solved:
		for k in 900:
			if room.playing < 0.0 and room._wait <= 0.0:
				break
			await physics_frame
		var count: int = room.length
		for i in count:
			if not await act(room, "Strike the chime", room._place(song[i])):
				return false
		if room.length == count and not room.solved:
			return false
		await wait(5)
	return true


func play_guards(room: Node3D) -> bool:
	await walk(room, Vector3(0, 0, 6.0), 0.5)
	await wait(5)
	if room.wave != 0 or room._front.is_open or room.gate.is_open:
		print("INFO the doors do not shut")
		return false
	immortal = true
	var most := 0
	for k in 60 * 90:
		if room.solved:
			break
		if k % 40 == 0:
			for i in room._bowls.size():
				if not room._bowls[i]["lit"]:
					room.ignite(i)
			for one: Dictionary in room._totems:
				if one["left"] > 0:
					room.crack(room._totems.find(one))
			most = maxi(most, room.foes.size())
			for foe: Node3D in room.foes:
				if is_instance_valid(foe) and foe.alive():
					foe.hurt(foe.r.most("health") * 0.2, player.global_position, player)
		await physics_frame
	immortal = false
	check(most >= 2, "several guards at once (%d)" % most)
	return room.solved and room.foes.is_empty()


# --- The whole way ----------------------------------------------------------

func play_way(way: Node3D) -> bool:
	var trap: String = way.data.get("trap", "")
	var target := _door(way.spec)
	if way.data.has("corner"):
		await walk(way, Vector3(0, 0, 3.0), 0.5)
	elif trap == "jets":
		for i in 3:
			await walk(way, Vector3(0, 0, way._jet_z(i) - 1.3), 0.25)
			while way.beat(way.clock, way._jets[i]["phase"]) < way.WARN + way.BLOW or way.beat(way.clock, way._jets[i]["phase"]) > way.WARN + way.BLOW + 0.5:
				await physics_frame
			await walk(way, Vector3(0, 0, way._jet_z(i) + 1.3), 0.25)
	elif trap == "blocks":
		for i in 3:
			var block: Dictionary = way._blocks[i]
			await walk(way, Vector3(0, 0, way._jet_z(i) - 1.45), 0.2)
			for k in 800:
				var t := fposmod(way.clock + float(block["phase"]), 6.4)
				if t < 0.3 or t > 3.25 and t < 3.5:
					break
				await physics_frame
			var side := -signf(block["body"].position.x)
			await walk(way, Vector3(side * 1.75, 0, way._jet_z(i) - 1.3), 0.25)
			await walk(way, Vector3(side * 1.75, 0, way._jet_z(i) + 1.3), 0.3)
	var before := target - (Vector3(0, 0, 1.6) if way.spec["exit"][0] == "back" else Vector3(signf(target.x) * 1.6, 0, 0))
	await walk(way, before, 0.45)
	return await walk(way, target + (target - before) * 0.9, 0.5)


func _secret(way: Node3D) -> bool:
	var chamber := await ready_room(100 + int(way.spec["index"]))
	var side := -1.0 if way.data["secret"] == "left" else 1.0
	await walk(way, Vector3(0, 0, way.d * 0.5), 0.4)
	if int(way.data["sign"]) == 1:
		await walk(way, Vector3(0, 0, way.d * 0.5 - 2.3), 0.3)
	for i in 3:
		if not way.secret_open and not await act(way, "Push the loose stone" if int(way.data["sign"]) == 1 else "Strike the cracked wall", Vector3.INF, false):
			return false
	await wait(200)
	await walk(way, Vector3(0, 0, way.d * 0.5), 0.3)
	await walk(way, Vector3(side * (way.w * 0.5 + 2.0), 0, way.d * 0.5), 0.5)
	await walk(chamber, Vector3(0, 0, 2.6), 0.4)
	var ok: bool = run.here == int(chamber.spec["index"]) and await act(chamber, "Open", Vector3.INF, false)
	await wait(60)
	await walk(chamber, Vector3(0, 0, 1.0), 0.4)
	await walk(way, Vector3(0, 0, way.d * 0.5), 0.5)
	return ok


func _play() -> void:
	var dice := int(options.get("dice", "1"))
	dungeons.island(isle).info["dice"] = dice
	dungeons._states.clear()
	await _to_door()
	var door: Node3D = dungeons.entrances[isle]
	check(await walk(door, Vector3(0, 0, -3.0), 0.4), "one can walk up the steps of the entrance")
	check(absf(at(door).y - 2.4) < 0.3, "one stands on the platform (%.2f)" % at(door).y)
	await walk(door, Vector3(0, 0, 0.6), 0.4)
	var list := things(door, "Go down")
	check(list.size() == 1, "the way down can be used")
	use(list[0])
	while dungeons.busy or not dungeons.inside():
		await process_frame
	run = dungeons.run
	await wait(40)
	lowest = INF
	print("INFO dice %d: %s" % [dice, run.plan["cells"].map(func(cell: Dictionary) -> String: return cell["kind"])])
	var found := 0
	var clock := 0
	for cell: Dictionary in run.plan["cells"]:
		var index: int = cell["index"]
		var room := await ready_room(index)
		for i in 60:
			if run.here == index:
				break
			await physics_frame
		if run.here != index:
			check(false, "in %s %d at %s" % [cell["kind"], index, at(room)])
			return
		var ok := true
		match cell["kind"]:
			"hall":
				ok = await walk(room, Vector3(0, 0, room.d - 1.0), 0.5) and await walk(room, _door(cell) + Vector3(0, 0, 1.2), 0.5)
			"way":
				if cell.has("chamber"):
					check(await _secret(room), "the hidden chamber is found, with a chest")
					found += 1
				ok = await play_way(room)
				check(ok, "way %d %s" % [index, cell["data"]])
			"goal":
				check(run.all_solved(), "all signs shine")
				await walk(room, Vector3(0, 0, room.d - 2.6), 0.4)
				check(await act(room, "Open the great door", Vector3.INF, false), "the great door opens")
				await wait(260)
				ok = await walk(room, Vector3(0, 0, room.d + 2.4), 0.5)
			"court":
				ok = await _fight(room)
			"treasure":
				await walk(room, Vector3(0, 0, 3.2), 0.4)
				var before: Dictionary = main.building.inventory.duplicate()
				check(await act(room, "Open", Vector3.INF, false), "the great chest opens")
				await wait(300)
				main.creatures.loot.collect_all() # some of it rolled away
				var got := {}
				for thing: String in main.building.inventory:
					var more: int = int(main.building.inventory[thing]) - int(before.get(thing, 0))
					if more > 0:
						got[thing] = more
				check(got.size() >= 4, "there is something in it %s" % got)
				await go(room, room.to_local(things(room, "Rise", at(room))[0].global_position), 2.0)
				check(await act(room, "Rise", Vector3.INF, false), "a light brings one back up")
			_:
				await walk(room, Vector3(0, 0, 1.6), 0.4)
				ok = await call("play_" + String(cell["kind"]), room)
				check(ok, "%s is solved (%d s)" % [cell["kind"], room.tried])
				await wait(150)
				ok = await leave_room(room)
		if not ok:
			check(false, "through %s %d, at %s" % [cell["kind"], index, at(room)])
			return
	await wait(120)
	check(not dungeons.inside() and dungeons.run == null and not dungeons.busy, "outside again")
	check(at(door).distance_to(Vector3(0, 2.4, -2.6)) < 1.0 and player.is_on_floor(), "in front of the entrance")
	check(lowest > dungeons.ABOVE - 25.0, "never out of the dungeon (lowest %.1f)" % (lowest - dungeons.ABOVE))
	check(int(dungeons.state_of(isle)["clears"]) == 1 and dungeons.rests(isle) > 2.0, "it rests for some days")
	check(use_text(things(door, "!")[0]).contains("sleeps"), "the entrance says so")
	check(main.progress.has("dungeon " + isle) and main.progress.fact("dungeons cleared") >= 1.0, "the facts for quests are there")
	check(main.world.visible and main.atmosphere.indoors.is_empty(), "sky and world are back")
	main.sky.day += 3.1
	check(dungeons.rests(isle) <= 0.0, "after three days it wakes")
	await enter()
	check(run.level > dungeons.strength(isle) - 1 and dungeons.tier(isle) == 1 and dungeons.state_of(isle)["solved"].is_empty(), "with new rooms, and stronger")
	dungeons._out(true)
	await wait(5)


func _fight(court: Node3D) -> bool:
	immortal = true
	await walk(court, court.middle + Vector3(0, 0, -11.0), 0.6)
	await wait(30)
	var bosses: Node = dungeons._bosses()
	check(bosses.busy(), "the boss of the court wakes")
	for i in 60 * 60:
		if dungeons.state_of(isle)["beaten"]:
			break
		if i % 30 == 0:
			for foe: Node3D in main.creatures.all.duplicate():
				if foe.global_position.distance_to(player.global_position) < 60.0 and not foe.tamed():
					foe.hurt(foe.r.most("health") * 0.2, player.global_position, player)
		await physics_frame
	immortal = false
	check(dungeons.state_of(isle)["beaten"] and court.gate.is_open, "it is beaten, and the way to the treasure opens")
	await wait(200)
	await go(court, court.middle + Vector3(0, 0, 16), 0.8)
	return await leave_room(court)


## The real boss of the isle in the real court: it knocks out who stands still, it can be tried again, and its fall opens
## the treasure. How it is fought: tests/test_bosses.gd.
func _boss() -> void:
	await _to_door()
	var id: String = dungeons.island(isle).info["boss"]
	check(main.bosses != null and main.bosses.all().has(id), "%s is the boss of %s" % [id, isle])
	await _to_court()
	check(dungeons._bosses() == main.bosses and main.bosses.busy(), "%s wakes" % main.bosses.title(id))
	var foe: Node3D = main.bosses.fight
	check(foe != null and foe.global_position.y > dungeons.ABOVE - 50.0 and foe.r.level >= dungeons.strength(isle), "it stands in the court, level %d" % (foe.r.level if foe else 0))
	for i in 60 * 90: # whoever stands still
		if not dungeons.inside():
			break
		await physics_frame
	check(not dungeons.inside() and not main.bosses.busy() and not dungeons.state_of(isle)["beaten"], "who stands still is knocked out")
	await wait(60)
	check(player.health > 0.0 and at(dungeons.entrances[isle]).distance_to(Vector3(0, 2.4, -2.6)) < 1.5, "and comes to at the entrance")
	check(int(main.bosses.tries.get(id, 0)) == 1, "the boss remembers it")
	await _to_court()
	var court := await the("court")
	check(await _fight(court), "one can go on to the treasure")
	check(main.progress.fact("boss " + id) == 1.0 and main.progress.fact("bosses beaten") == 1.0 and main.progress.fact("dungeons cleared") == 1.0, "the facts for quests are there")
	check(main.progress.has("cleared " + isle), "the journal knows which isle it was")
	var trophy: String = main.bosses.rules["bosses"][id]["trophy"]
	check(int(main.building.inventory.get(trophy, 0)) == 1 or main.creatures.loot.find_children("*", "", true, false).size() > 0, "it leaves its trophy")
	check(main.bosses.owns(id), "and its gift")


func _to_court() -> void:
	await enter(["song"])
	for kind: String in ["song", "goal"]:
		var room := await the(kind)
		if kind == "song" and not room.solved:
			room.solve()
		room.gate.open(true)
	var court := await the("court")
	player._put_back(court.to_global(court.middle + Vector3(0, 0, -12)))
	await wait(60)


# --- Rules ------------------------------------------------------------------

func _to_door() -> void:
	var one: Node3D = dungeons.island(isle)
	one.land.finish()
	var door: Node3D = dungeons.make_entrance(isle)
	while not door.made:
		await process_frame
	var ground := Vector3(0, 0.4, -11)
	var spot := door.to_global(ground)
	spot.y = one.height_at(one.to_local(spot).x, one.to_local(spot).z) + one.global_position.y + 0.3
	player._put_back(spot)
	await wait(40)


func _rules() -> void:
	await _to_door()
	var creatures: Node3D = main.creatures
	var friends: Array[Node3D] = []
	for i in 5:
		var record: RefCounted = load("res://scripts/creatures/record.gd").make("puffling" if not Species.get_info("puffling").is_empty() else "mossback", creatures.new_uid(), creatures._rng, 3)
		record.task = "follow"
		creatures._add(record, player.global_position + Vector3(i - 2, 0.5, -2))
		friends.append(creatures.all[-1])
	await wait(30)
	var tamed := friends.all(func(c: Node3D) -> bool: return c.tamed())
	await enter(["leaps"])
	check(not main.world.visible and main.world.dark_at(player.global_position) == 1.0, "the world is dark and not drawn")
	check(not main.atmosphere._sun.visible and not main.atmosphere._moon.visible, "neither sun nor moon shine in there")
	main.atmosphere.time_of_day = 12.0
	await wait(5)
	check(not main.atmosphere._sun.visible and main.atmosphere._env.fog_sun_scatter == 0.0, "not even at noon")
	var near := friends.filter(func(c: Node3D) -> bool: return c.global_position.y > dungeons.ABOVE - 50.0)
	if tamed:
		check(near.size() == 3, "three friends come along (%d)" % near.size())
	check(main.building.forbidden.call(player.global_position) != "", "nothing can be built in there")
	await wait(120)
	check(friends.all(func(c: Node3D) -> bool: return c.alive()), "all friends are well")
	# Falling.
	var room := await the("leaps")
	player._put_back(room.to_global(room.start()))
	await wait(20)
	var health: float = player.health
	player.global_position = room.to_global(Vector3(5, 1, 9))
	await wait(150)
	check(at(room).distance_to(room.start()) < 1.5 and player.is_on_floor(), "a fall ends at the start of the room")
	check(player.health < health and player.health > health - 15.0, "with a little harm (%.0f)" % (health - player.health))
	player.global_position = room.to_global(Vector3(200, 40, 9))
	await wait(120)
	check(at(room).distance_to(room.start()) < 1.5, "whoever gets out of the walls is put back")
	check(run.rooms.values().all(func(r: Node3D) -> bool: return r.visible == run._seen.has(int(r.spec["index"]))) and run._seen.size() < run.rooms.size(), "only the near rooms are drawn (%d of %d)" % [run._seen.size(), run.rooms.size()])
	# The page of the map.
	main.atlas.page.visible = true
	await frames(3)
	check(dungeons._page.is_visible_in_tree() and dungeons._page.known().size() >= 1, "the map shows the plan of the rooms")
	main.atlas.page.visible = false
	# Knocked out.
	give({ "wood": 30 })
	room.solve()
	await wait(5)
	player._shield = 0.0
	player.take_damage(9999.0, player.global_position + Vector3.RIGHT)
	await wait(20)
	var door: Node3D = dungeons.entrances[isle]
	check(dungeons.run == null and at(door).distance_to(Vector3(0, 2.4, -2.6)) < 1.2, "after a knock-out one comes to at the entrance %s" % at(door))
	check(dungeons.state_of(isle)["solved"] == [0], "what was solved stays solved")
	check(main.world.visible and main.atmosphere.indoors.is_empty() and not main.survival.shelter.is_finite(), "the world is there again")
	check(main.survival.bags.bags.all(func(bag: Dictionary) -> bool: return bag["at"].distance_to(door.global_position) < 12.0), "what one lost lies at the entrance")
	if tamed:
		check(friends.all(func(c: Node3D) -> bool: return c.global_position.y < dungeons.ABOVE - 50.0 and c.r.task == "follow"), "the friends are back and follow")
	await enter(["leaps"])
	check(run.ride_text() != "", "one can ride to where one left off")
	run.ride()
	await wait(5)
	while dungeons.busy:
		await process_frame
	await wait(30)
	check(run.plan["cells"][run.here]["kind"] == "goal", "and is at the great door")
	# Fleeing from the boss.
	var goal := await the("goal")
	goal.gate.open(true)
	var court := await the("court")
	player._put_back(court.to_global(court.middle + Vector3(0, 0, -12)))
	await wait(40)
	check(dungeons._bosses().busy() and dungeons.state_of(isle)["court"], "the boss wakes")
	run.leave()
	await wait(90)
	check(not dungeons._bosses().busy() and not dungeons.inside() and not dungeons.state_of(isle)["beaten"], "who leaves can try again")
	check(creatures.all.all(func(c: Node3D) -> bool: return c.r.island != "dungeon"), "no guard is left behind")
	for i in 3:
		await enter(["song"])
		dungeons._out(true)
		await wait(4)
	check(dungeons.get_children().filter(func(n: Node) -> bool: return n is Node3D and n.name.begins_with("Halls")).is_empty(), "nothing of it stays")


func _save() -> void:
	await _to_door()
	await enter(["song"])
	var room := await the("song")
	player._put_back(room.to_global(room.start()))
	await wait(5)
	room.solve()
	run.state["secrets"].append(3)
	await wait(5)
	var data: Dictionary = JSON.parse_string(JSON.stringify(dungeons.save_data()))
	check(data["inside"] == isle and data["isles"][isle]["solved"].size() == 1, "it is saved where one is and what is solved")
	main.save_game.save()
	dungeons._out(true)
	await start()
	dungeons = main.dungeons
	player = main.player
	if dungeons.island(isle) == null:
		check(false, "the isle is there after loading")
		return
	await wait(60)
	var door: Node3D = dungeons.entrances.get(isle)
	check(door != null and at(door).distance_to(Vector3(0, 2.4, -2.6)) < 1.5, "after loading one stands at the entrance %s" % [at(door) if door else null])
	check(dungeons.state_of(isle)["solved"] == [0] and dungeons.state_of(isle)["secrets"] == [3], "the solved rooms are known")
	check(player.is_physics_processing() and not main.building.busy, "and one can move")
	dungeons.load_data({})
	check(dungeons.save_data()["isles"].is_empty(), "a home without dungeons loads")
	dungeons.load_data({ "isles": { isle: { "clears": "x", "solved": [1, 1, "a", -4, 2.0], "rest": -3, "chest": 5 }, "nowhere": 7 }, "inside": 12, "with": "x", "stayed": [1] })
	var state: Dictionary = dungeons.state_of(isle)
	check(state["solved"] == [1, 2] and state["clears"] == 0 and state["rest"] == 0.0 and not state["chest"], "rubbish in a save is left out")
