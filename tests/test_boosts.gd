extends "res://tests/support/creature_test.gd"
## The boost of every mount, on land, in the air and in the water, and mounts and friends in deep water.
## --part=1 boosts on land and in the air, --part=2 water, --only=mossback,petalfin

const Boosts = preload("res://scripts/creatures/boosts.gd")

var deep := Vector3.ZERO


func _run() -> void:
	match options.get("part", "1"):
		"1":
			_data()
			await _boosts()
			await _panel()
		"2":
			_find_lake()
			await _surges()
			await _diving()
			await _friends()
			await _burrower()


func _data() -> void:
	var names := {}
	for id in Species.order():
		var boost: Dictionary = Species.get_info(id)["ride"].get("boost", {})
		names[boost.get("name", "")] = true
		if not Boosts.ABOUT.has(boost.get("kind", "")) or float(boost.get("cost", 0)) < 5.0 or float(boost.get("pause", 0)) < 1.0:
			check(false, "%s has no proper boost" % id)
	check(names.size() == 24, "each of the 24 species has a boost of its own name")


func mount(id: String, at: Vector3) -> Creature:
	clear()
	player.flying = false
	player._pivot.rotation = Vector3.ZERO
	var c := friend(id, at)
	c.r.mutation = ""
	saddle_up(c, 1)
	place(at + Vector3(0, 0.2, 1.5))
	await wait(4)
	creatures.ride(c)
	await wait(60)
	return c


func _boosts() -> void:
	var at := open_place(6.0)
	for id: String in kinds():
		var c: Creature = await mount(id, at)
		var boost: Dictionary = c.info["ride"]["boost"]
		var flies: bool = c.info["ride"]["mode"] == "fly"
		if flies:
			Input.action_press("jump")
			await wait(50)
			Input.action_release("jump")
			await wait(20)
		Input.action_press("move_forward")
		await wait(40)
		var before := Vector2(player.velocity.x, player.velocity.z).length()
		var stamina: float = c.r.stamina
		await tap("empty_hands")
		var spent: float = stamina - c.r.stamina
		var fastest := 0.0
		var highest := 0.0
		var foot := player.global_position.y
		for i in 45:
			await wait(1)
			fastest = maxf(fastest, Vector2(player.velocity.x, player.velocity.z).length())
			highest = maxf(highest, player.global_position.y - foot)
		Input.action_release("move_forward")
		var ok: bool = c.cool["boost"] > 0.0 and spent > float(boost["cost"]) * 0.7
		if boost["kind"] in ["leap", "spring"]:
			ok = ok and highest > float(boost["height"]) * 0.7
		else:
			ok = ok and fastest > before * 1.25
		check(ok, "%s, %s: %.1f -> %.1f m/s, %.1f m up, %.0f stamina" % [id, boost["name"], before, fastest, highest, spent])
		var rests: float = c.cool["boost"]
		await tap("empty_hands")
		if c.cool["boost"] > rests:
			check(false, "%s does not rest" % id)
		c.r.stamina = 1.0
		c.cool["boost"] = 0.0
		if creatures.boosts.go(c):
			check(false, "%s does it without strength" % id)
	if only.is_empty() or "tempest_kite" in only: # down is faster
		var speeds := []
		for pitch: float in [0.0, -0.9]:
			var c: Creature = await mount("tempest_kite", at)
			player.global_position += Vector3(0, 60, 0)
			player.flying = true
			player._pivot.rotation = Vector3(pitch, 0, 0)
			await wait(5)
			creatures.boosts.go(c)
			var fastest := 0.0
			for i in 60:
				await wait(1)
				fastest = maxf(fastest, player.velocity.length())
			speeds.append(fastest)
		check(speeds[1] > speeds[0] * 1.3, "a dive is faster than level flight (%.0f and %.0f m/s)" % [speeds[1], speeds[0]])


func _panel() -> void:
	var c: Creature = await mount("coralstrider", open_place(6.0))
	await wait(20)
	var box: Control = main.hud._mount_panel._boost if main.hud.get("_mount_panel") else main.hud.find_children("*", "PanelContainer", true, false).filter(func(p: Node) -> bool: return p.get("_boost") != null)[0]._boost
	check(box.is_visible_in_tree() and box.title == "Wind sprint" and box.wait == 0.0 and box.paid, "the panel shows it: %s, %s" % [box.title, box.note])
	creatures.boosts.go(c)
	await wait(20)
	check(box.wait > 0.5 and creatures.boosts._lines.emitting, "how long it rests, and lines of air rush past")
	await wait(260)
	check(not creatures.boosts._lines.emitting, "for a moment")


# --- Water --------------------------------------------------------------------

func _find_lake() -> void:
	var land: Node3D = main.world.land
	var most := 0.0
	for x in range(-150, 151, 2):
		for z in range(-150, 151, 2):
			var level: float = land.surface_at(x, z)
			var depth: float = level - land.height_at(x, z)
			if level > -5.0 and level < 5.0 and depth > most:
				most = depth
				deep = Vector3(x, level, z)
	print("INFO the lake is %.1f m deep at %s" % [most, deep])


func in_water(id: String) -> Creature:
	clear()
	player._pivot.rotation = Vector3.ZERO
	player.global_position = deep + Vector3.UP * 0.5
	var c := friend(id, deep)
	c.r.mutation = ""
	saddle_up(c, 1)
	await wait(30)
	player.set_mount(c)
	await wait(60)
	return c


## Every mount gets over the lake and out of it, and has a surge.
func _surges() -> void:
	for id: String in kinds():
		var c: Creature = await in_water(id)
		if not check(player.swimming, "%s swims" % id):
			continue
		Input.action_press("move_forward")
		await wait(30)
		var before := Vector2(player.velocity.x, player.velocity.z).length()
		await tap("empty_hands")
		var fastest := 0.0
		for i in 50:
			await wait(1)
			fastest = maxf(fastest, Vector2(player.velocity.x, player.velocity.z).length())
		var out := false
		for i in 60 * 60: # straight on, with a jump now and then
			await wait(1)
			if i % 60 == 0 and player.swimming:
				Input.action_press("jump")
			elif i % 60 == 8:
				Input.action_release("jump")
			if not player.swimming and (player.is_on_floor() or player.flying) and i % 60 > 20 and player.global_position.y > deep.y - 0.6:
				out = true
				break
		for action: String in ["move_forward", "jump"]:
			Input.action_release(action)
		check(out and fastest > before * 1.3, "%s: %.1f -> %.1f m/s in the water, and it gets out" % [id, before, fastest])


func _diving() -> void:
	for id: String in ["stormshell", "mossback"]:
		var c: Creature = await in_water(id)
		Input.action_press("descend")
		await wait(90)
		Input.action_release("descend")
		var under: float = deep.y - player.global_position.y
		if id == "mossback":
			check(not player.diving, "a %s stays at the surface" % id)
			continue
		check(player.diving and under > 2.0, "a %s dives with its rider (%.1f m)" % [id, under])
		creatures.dismount(true)
		await wait(10)
		check(c._under > 0.5, "after getting off it is still down there (%.1f m)" % c._under)
		c.set_task("stay")
		await wait(60 * 6)
		check(c._under == 0.0 and absf(c.global_position.y - (deep.y - c.draft())) < 0.4, "and comes up by itself")


## Friends follow through the lake, some below its surface, and nobody is left behind.
func _friends() -> void:
	clear()
	player.global_position = deep + Vector3.UP * 0.3
	var list := []
	for id: String in ["mossback", "stormshell", "thornmaw", "skyrill", "wyrmcoil", "hollowjaw"]:
		var c := friend(id, deep + Vector3(randf_range(-3, 3), -0.5, randf_range(-3, 3)))
		c.set_task("follow")
		list.append(c)
	await wait(60)
	Input.action_press("descend")
	await wait(80)
	Input.action_release("descend")
	var lowest := {}
	for i in 60 * 5:
		await wait(1)
		player.velocity.y = 0.0
		for c: Creature in list:
			lowest[c.r.species] = maxf(lowest.get(c.r.species, 0.0), c._under)
	check(player.diving and lowest["stormshell"] > 0.6 and lowest["mossback"] == 0.0, "those at home in the water dive after the player: %s" % [lowest])
	place(open_place(4.0))
	await wait(60 * 12)
	var far := list.filter(func(c: Creature) -> bool: return c.global_position.distance_to(player.global_position) > 14.0 or c._under > 0.0)
	check(far.is_empty(), "and all of them are with the player on land again %s" % [far.map(func(c: Creature) -> String: return "%s %.0f m" % [c.r.species, c.global_position.distance_to(player.global_position)])])
	check(list.all(func(c: Creature) -> bool: return c.alive() and c.r.health > c.r.most("health") * 0.9), "unharmed")


func _burrower() -> void:
	var c: Creature = await in_water("hollowjaw")
	await tap("creature_special")
	await wait(10)
	check(not c.buried, "there is no way into the ground while it swims")
