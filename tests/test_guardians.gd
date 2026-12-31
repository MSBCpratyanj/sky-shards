extends "res://tests/support/expansion_test.gd"
## Every guardian is calmed by a simple scripted player that walks, jumps, dodges and uses things with
## the real physics. Also: being hit, fleeing, being knocked out, falling, trying again, saving in the
## middle, friends, rings in the air. --only=grove (or quarry, marsh, hollow, storm, skyheart, places,
## rules); --real plays in the ruins and not on a bare floor.

const Body = preload("res://scripts/guardians/body.gd")
const Rec = preload("res://scripts/creatures/record.gd")
const RADIUS := 8.0

var court: Node3D
var g: Node3D
var player: CharacterBody3D
var events: Array[String] = []
var shortest := 99.0 ## the shortest warning that was seen
var careful := true ## dodges
var _target := Vector2.INF
var _flee := Vector2.INF


func _run() -> void:
	main.atmosphere.time_of_day = 12.0
	main.atmosphere.day_minutes = 0.0
	main.creatures.spawning = false
	seed(5)
	_connect()
	var only: String = options.get("only", "")
	for id: String in g.FIGHTS:
		if only == "" or only == id:
			await _calm(id)
	if only == "" or only == "places":
		await _places()
	if only == "" or only == "rules":
		await _rules()


## Every guardian wakes in its own ruin at home in the sky, and at the spire: where it lies, on what.
func _places() -> void:
	for id: String in g.FIGHTS:
		var at: Transform3D = main.ruins.of(id).global_transform if id != "skyheart" else place(id)
		stand_at(at * Vector3(0, 0.4, -5.0))
		if id == "skyheart":
			stand_at(at.origin + Vector3(0, main.world.ground_height(at.origin.x, at.origin.z - 5.0) - at.origin.y + 0.4, -5.0))
		await wait(30)
		if id == "skyheart":
			g.awaken(id, at, 8.0)
		else:
			main.progress.mark("puzzle " + id)
			main.ruins.of(id).wake_guardian()
		await wait(2)
		var f: Node3D = g.fight
		check(f != null and f.id == id, "%s wakes in its real place" % id)
		if f == null:
			continue
		if id != "skyheart":
			check(f.home.length() < 9.0 and f.home != Vector3(0, 0, f.radius * 0.66), "%s gets up where the ruin lets it sleep %s" % [id, f.home])
		else:
			check(f.places.size() >= 8, "the last one finds %d places at home" % f.places.size())
			for spot: Vector2 in f.places:
				var there: Vector3 = f.to_global(f.lift(spot, 0.0))
				if absf(there.y - main.world.ground_height(there.x, there.z)) > 0.5:
					check(false, "a place is on the ground")
		var ground := 0
		for i in 24:
			ground += int(f.marks.has_ground(Vector2.from_angle(TAU * i / 24.0) * f.radius * 0.8))
		check(ground == 24, "%s has ground all around (%d of 24)" % [id, ground])
		await wait(260)
		check(g.busy() and f.step == "play" and f.here().length() < f.radius + 6.0, "%s plays there" % id)
		g._lost()
		await fight_on(8.0)
	g.tries.clear()


func _connect() -> void:
	g = main.guardians
	player = main.player
	events.clear()
	g.calmed.connect(func(id: String) -> void: events.append("calmed " + id))
	g.withdrew.connect(func(id: String) -> void: events.append("withdrew " + id))
	_floor()


## A flat court in the open sky, as the ruins have one.
func _floor() -> void:
	court = Node3D.new()
	main.add_child(court)
	court.global_transform = Transform3D(Basis(Vector3.UP, 0.6), Vector3(0, 55, 0))
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var disc := CylinderShape3D.new()
	disc.radius = RADIUS + 5.0
	disc.height = 2.0
	shape.shape = disc
	shape.position.y = -1.0
	body.add_child(shape)
	court.add_child(body)


func place(id: String) -> Transform3D:
	if id != "skyheart" and options.has("real"): # in the ruin itself
		return main.ruins.of(id).global_transform
	if id != "skyheart":
		return court.global_transform
	return Transform3D(Basis.IDENTITY, main.world.get_node("Beacon").global_position)


func enter(id: String) -> void:
	stand_at(place(id) * Vector3(0, 0.3, -RADIUS * 0.8))
	player.health = player.most_health()
	await wait(10)
	g.awaken(id, place(id), RADIUS if id != "skyheart" else 9.0)
	await wait(2)


func stand_at(at: Vector3) -> void:
	player.velocity = Vector3.ZERO
	player.global_position = at
	player._previous_position = at


func release() -> void:
	for action: String in ["move_forward", "sprint", "jump"]:
		Input.action_release(action)


# --- The scripted player ----------------------------------------------------

func go(to: Vector2, run := false) -> void:
	var f: Node3D = g.fight
	var way: Vector2 = to - f.here()
	if way.length() < 0.25:
		Input.action_release("move_forward")
		Input.action_release("sprint")
		return
	var world: Vector3 = f.global_basis * Vector3(way.x, 0, way.y)
	player._pivot.rotation.y = atan2(-world.x, -world.z)
	Input.action_press("move_forward")
	if run:
		Input.action_press("sprint")
	else:
		Input.action_release("sprint")


## One step of thinking: dodge first, then what the guardian asks for.
func think() -> void:
	var f: Node3D = g.fight
	for mark: Dictionary in f.marks.circles + f.marks.strips:
		if not mark["stays"]:
			shortest = minf(shortest, mark["length"])
	if f.id == "hollow": # its arms of light glow for this long before they burn
		shortest = f.info["warning"]
	Input.action_release("jump")
	if f.step != "play":
		Input.action_release("move_forward")
		return
	var here: Vector2 = f.here()
	if careful:
		for mark: Dictionary in f.marks.waves:
			var gap: float = here.distance_to(mark["at"]) - float(mark["reach"])
			if mark["damage"] > 0.0 and gap > 0.0 and gap < float(mark["speed"]) * 0.2 + 0.35:
				Input.action_press("jump")
		if f.id == "hollow" and _over_arm(f, here, f._arms, f._way) or f.id == "skyheart" and not f._arm.is_empty() and _over_arm(f, here, [f._arm], 1.0):
			return
		if not f.safe(here, 1.0) and not _excused(f):
			var best := here
			var least := INF
			for i in 16:
				for reach: float in [2.0, 3.5]:
					var there := here + Vector2.from_angle(TAU * i / 16.0) * reach
					if there.length() < f.radius + 1.5 and f.safe(there, 1.3):
						var worth: float = reach + (there.distance_to(_target) * 0.3 if _target.is_finite() else 0.0)
						if worth < least:
							least = worth
							best = there
			go(best, true)
			return
	call("_play_" + f.id, f, here)


## Lets a turning arm of light come and jumps over it towards the other side, or waits behind it.
## Whether there was something to do.
func _over_arm(f: Node3D, here: Vector2, arms: Array, way: float) -> bool:
	for arm: Dictionary in arms:
		var line: Vector2 = (arm["to"] - arm["from"]).normalized()
		var along: float = (here - arm["from"]).dot(line)
		var side: float = (here - arm["from"]).dot(Vector2(-line.y, line.x)) * way # above 0: it comes nearer
		if along < -0.5 or absf(side) > 1.5:
			continue
		var over := Vector2(-line.y, line.x) * -way
		if side > 0.0:
			if player.is_on_floor():
				Input.action_release("move_forward")
				if side < 0.95:
					go(here + over * 3.0)
					Input.action_press("jump")
			else:
				go(here + over * 3.0)
			return true
		if not player.is_on_floor():
			go(here + over * 3.0)
			return true
		if side > -0.9: # just passed: let it go on
			Input.action_release("move_forward")
			return true
	return false


func _excused(f: Node3D) -> bool: # a mark that one has to stand in
	if f.id == "storm":
		return f.target >= 0 and f.rods[f.target]["up"] > 0.0 or f.target >= 0 and f.here().distance_to(f.rods[f.target]["at"]) < 4.5 and f._left > 0.35 and f.marks.strips.is_empty()
	return f.id == "skyheart" and f.voice == 4


func reach(body: Node3D, at: Vector2, here: Vector2, run := false, near := 2.0) -> void:
	_target = at
	if here.distance_to(at) > near:
		go(at, run)
		return
	Input.action_release("move_forward")
	var text := use_text(body)
	if text != "" and not text.begins_with("!"):
		use(body)


func _play_grove(f: Node3D, here: Vector2) -> void:
	var best := {}
	var most := -INF
	for root: Dictionary in f.roots:
		if root["cared"] >= 3 or root["drink"] > 0.5:
			continue
		var worth: float = f.spot.distance_to(root["at"]) - here.distance_to(root["at"]) * 0.6
		if worth > most:
			most = worth
			best = root
	if best.is_empty():
		_target = -f.spot.normalized() * 5.0
		go(_target)
	else:
		reach(best["body"], best["at"], here)


func _play_quarry(f: Node3D, _here: Vector2) -> void:
	var best := {}
	var most := INF
	for pillar: Dictionary in f.pillars:
		if pillar["strength"] > 0 and f.here().distance_to(pillar["at"]) < most:
			most = f.here().distance_to(pillar["at"])
			best = pillar
	if not best.is_empty():
		_target = best["at"] + (best["at"] - f.spot).normalized() * 1.7
		go(_target)


func _play_marsh(f: Node3D, here: Vector2) -> void:
	for i in f.pools.size():
		var pool: Dictionary = f.pools[i]
		if pool["on"]:
			_target = pool["at"] * 0.55
			go(_target) if here.distance_to(pool["at"]) > 3.1 else Input.action_release("move_forward")
			return
	var best := -1
	for i in f.pools.size():
		if not f.pools[i]["clear"] and i != f._in and (best < 0 or here.distance_to(f.pools[i]["at"]) < here.distance_to(f.pools[best]["at"])):
			best = i
	if best < 0:
		Input.action_release("move_forward")
	else:
		reach(f.pools[best]["body"], f.pools[best]["at"], here, false, 2.7)


func _play_hollow(f: Node3D, here: Vector2) -> void:
	if f.showing or f._rest > 0.0:
		_target = here.normalized() * 6.0
		go(_target)
	else:
		var relay: Dictionary = f.relays[f.order[f.done]]
		reach(relay["body"], relay["at"], here)


func _play_storm(f: Node3D, here: Vector2) -> void:
	if f.landing:
		_target = here.normalized() * (float(f.info["land_reach"]) + 1.2)
		go(_target)
	elif f.target >= 0 and f.rods[f.target]["up"] <= 0.0:
		reach(f.rods[f.target]["body"], f.rods[f.target]["at"], here, true, 2.0)
	else:
		_target = Vector2(0.1, 0)
		go(_target) if f.target < 0 else Input.action_release("move_forward")


func _play_skyheart(f: Node3D, here: Vector2) -> void:
	if f._rest > 0.0 or f.voice < 0:
		Input.action_release("move_forward")
		return
	var light := {}
	if f.voice == 3:
		if not f.showing:
			light = f.lights[f.order[f._next]] if f._next < f.order.size() else {}
	else:
		for one: Dictionary in f.lights:
			if one["on"] and not one["done"] and (light.is_empty() or here.distance_to(one["at"]) < here.distance_to(light["at"])):
				light = one
	if light.is_empty():
		Input.action_release("move_forward")
		return
	_target = light["at"]
	if here.distance_to(_target) < (1.2 if f.voice != 2 else 1.6):
		Input.action_release("move_forward")
		return
	_avoid(f, here, f.voice == 4)


## Around the spire and whatever else stands in the way: sidesteps when it gets stuck.
func _avoid(f: Node3D, here: Vector2, run: bool) -> void:
	var to := _target
	if Geometry2D.get_closest_point_to_segment(Vector2.ZERO, here, to).length() < 2.6:
		var side := here.orthogonal().normalized()
		to = here.normalized() * 4.0 + side * (3.0 if side.dot(_target) > 0.0 else -3.0)
	go(to, run)
	if Engine.get_physics_frames() % 40 == 0 and Vector2(player.velocity.x, player.velocity.z).length() < 1.5:
		_dodge = 30
	if _dodge > 0:
		_dodge -= 1
		var world := here + (to - here).orthogonal().normalized() * 3.0
		go(world, true)
		Input.action_press("jump")

var _dodge := 0
var _hits := 0


## Plays until it is over; how many seconds it took.
func fight_on(limit := 240.0) -> float:
	var frames_ := 0
	while g.busy() and frames_ < limit * 60.0:
		think()
		if g.fight.hits > _hits and options.has("tell"):
			print("     hit at %s, %.1f high, %s" % [g.fight.here(), g.fight.above(), g.fight.step])
		_hits = g.fight.hits
		await physics_frame
		frames_ += 1
	release()
	return frames_ / 60.0


# --- Tests ------------------------------------------------------------------

func _calm(id: String) -> void:
	var p: Node = main.progress
	shortest = 99.0
	events.clear()
	await enter(id)
	check(g.busy() and g.fight.id == id, "%s wakes" % id)
	g.awaken("grove" if id != "grove" else "marsh", place("grove"), RADIUS)
	check(g.fight.id == id, "%s: only one at a time" % id)
	var health: float = player.health
	var begun := Time.get_ticks_msec()
	# At first it stands still and is hit.
	careful = false
	var f: Node3D = g.fight
	var before: int = main.progress.fact("guardians")
	for i in 60 * 40:
		if f.hits > 0 or f.step == "peace":
			break
		Input.action_release("move_forward")
		if id == "marsh": # it has to hear somebody
			go(Vector2.from_angle(i * 0.05) * 5.0, true)
		elif id in ["storm", "skyheart"] and i % 60 == 0:
			for mark: Dictionary in f.marks.circles:
				stand_at(f.to_global(f.lift(mark["at"], 0.1)))
		if id == "skyheart" and f.voice == 0 and f.above() < 0.1:
			pass
		await physics_frame
	release()
	check(f.hits > 0 and player.health < health and player.health > 60.0, "%s hits who does not move (%d left)" % [id, player.health])
	careful = true
	player.health = player.most_health()
	stand_at(f.to_global(f.lift(Vector2(0.0, -f.radius * 0.7), 0.3)))
	var hits: int = f.hits
	var seconds := await fight_on()
	print("     %s: %.0f s, %d more hits, shortest warning %.2f s, %d ms" % [id, seconds, _hits - hits, shortest, Time.get_ticks_msec() - begun])
	check("calmed " + id in events and not g.busy(), "%s is calmed (%s)" % [id, events])
	check(seconds > 25.0 and seconds < 200.0, "%s takes %.0f s" % [id, seconds])
	check(shortest >= 0.9, "%s warns %.2f s before" % [id, shortest])
	check(p.has("guardian " + id) and p.fact("guardians") == before + 1, "%s is a fact" % id)
	check(p.has("record guardian_1") and (id == "skyheart" or p.has("record %s_5" % id)), "%s leaves its record" % id)
	check(g.get_child_count() == 0, "%s: everything is put away" % id)
	# Once more, for fun: nothing is counted twice.
	var knowledge: int = p.knowledge
	var count: float = p.fact("guardians")
	await enter(id)
	await wait(240)
	if g.busy():
		g.fight._win()
	await fight_on(30.0)
	check(p.fact("guardians") == count and p.knowledge == knowledge and events.count("calmed " + id) == 2, "%s again gives nothing twice (%d, %d, %s)" % [id, p.fact("guardians") - count, p.knowledge - knowledge, events])


func _rules() -> void:
	# The shapes for the ruins.
	for id: String in g.FIGHTS:
		var statue: Node3D = g.sleeper(id)
		court.add_child(statue)
		statue.position = Vector3(0, 0, RADIUS)
		statue.rotation.y = 0.2
	var limit := 0
	while not g.FIGHTS.keys().all(func(id: String) -> bool: return g._statues(id)[0].get_meta("dressed")) and limit < 1200:
		await wait(1)
		limit += 1
	check(limit < 1200, "sleepers for all six (%d frames)" % limit)
	for id: String in g.FIGHTS:
		check(Body.triangles(id) < 36000, "%s has %d triangles" % [id, Body.triangles(id)])
	check(g.sleeper("nobody") is Node3D, "an unknown one is an empty node")

	# Leaving.
	events.clear()
	await enter("grove")
	var statue: Node3D = g._statues("grove")[0]
	check(not statue.visible and g.fight.home.distance_to(Vector3(0, 0, RADIUS)) < 0.1, "it gets up where it slept")
	await wait(260)
	g.fight.roots[0]["cared"] = 2
	stand_at(court.to_global(Vector3(0, 2, -RADIUS - 16)))
	for i in 420:
		if not g.busy():
			break
		player.velocity = Vector3.ZERO
		player.global_position = court.to_global(Vector3(0, 2, -RADIUS - 16))
		await physics_frame
	check(events == ["withdrew grove"] and statue.visible and g.get_child_count() == 0, "who leaves ends it (%s)" % [events])
	check(not main.progress.has("guardian grove") and g.tries.get("grove") == 1, "and it is not calm")

	# Knocked out.
	await enter("quarry")
	await wait(230)
	player._shield = 0.0
	player.take_damage(500.0, player.global_position + Vector3.FORWARD)
	await fight_on(10.0)
	check(events.back() == "withdrew quarry" and player.health > 90.0, "who is knocked out can try again")
	# Falling.
	await enter("quarry")
	await wait(230)
	stand_at(Vector3(900, -24, 0))
	for i in 200:
		await physics_frame
	check(events.count("withdrew quarry") == 2 and not g.busy(), "who falls too")
	await enter("quarry")
	check(g.fight.gentle, "after two tries it is gentler")
	await wait(230)

	# Saving in the middle.
	check(main.save_game.save(), "saves while it is awake")
	check(JSON.stringify(g.save_data()).length() < 200, "without the encounter")
	await start()
	_connect()
	main.creatures.spawning = false
	check(not g.busy() and int(g.tries.get("quarry", 0)) == 2, "after loading it sleeps, and remembers the tries")
	for nonsense: Variant in [{}, { "tries": 5 }, { "tries": { "quarry": "x", "none": 3, "marsh": -4 } }, { "tries": [1] }]:
		g.load_data(nonsense)
	check(int(g.tries.get("marsh", 0)) == 0 and not g.tries.has("none"), "odd saves do no harm")
	await enter("marsh")
	g.load_data({})
	check(not g.busy(), "loading ends an encounter")
	await wait(3)

	# Friends.
	var friend := Rec.make("rootling", main.creatures.new_uid(), main.creatures._rng, 3)
	friend.tamed = true
	friend.task = "stay"
	friend.growth = 1.0
	var helper: Node3D = main.creatures._add(friend, court.to_global(Vector3(3, 0.2, -5)))
	await enter("grove")
	var f: Node3D = g.fight
	for i in 60 * 24:
		stand_at(court.to_global(Vector3(0, 6, 0)))
		if is_instance_valid(helper):
			helper.global_position = court.to_global(Vector3(3, 0.2, -5))
		await physics_frame
	check(f.helpers("farm") == 1 and f.cared() > 0, "a friend that farms tends the roots (%d steps)" % f.cared())
	g._lost()
	await fight_on(6.0)

	# In the air: through the rings of the bird.
	await enter("storm")
	f = g.fight
	await wait(400)
	for i in 900:
		for ring: Dictionary in f.rings:
			if ring["node"].visible and f.caught < 3:
				stand_at(ring["node"].global_position + Vector3.DOWN)
				break
		await physics_frame
		if f.caught >= 3:
			break
	check(f.caught >= 3, "flying through its rings calms the bird too (%d)" % f.caught)
	g._lost()
	await fight_on(6.0)

	# Buildings on the ground around the spire stay as they are.
	give({ "wood": 200, "stone": 200, "crystal": 50 })
	var centre: Vector3 = place("skyheart").origin
	var parts := 0
	for i in 5:
		var at := centre + Vector3(cos(i * 1.2), 0, sin(i * 1.2)) * 6.0
		at.y = main.world.ground_height(at.x, at.z)
		main.building._put({ "id": "foundation", "style": main.building.definition("foundation")["styles"].keys()[0], "building": null, "place": Vector4i.ZERO, "turn": 0, "at": Transform3D(Basis.IDENTITY, at), "on": null })
	parts = main.building.placed_parts().size()
	await wait(5)
	await enter("skyheart")
	check(g.fight.places.size() >= 5, "the last one finds open ground between buildings (%d places)" % g.fight.places.size())
	await fight_on(150.0)
	check(main.building.placed_parts().size() == parts and parts >= 5, "and harms no building (%d parts)" % parts)
