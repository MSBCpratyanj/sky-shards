extends "res://tests/support/creature_test.gd"
## Weapons, ammunition, stamina, what may be hit, the end of a creature and its loot.
## godot --headless --fixed-fps 60 --path . --script res://tests/test_weapons.gd -- --part=1

const Loot = preload("res://scripts/weapons/loot.gd")
const Shapes = preload("res://scripts/weapons/weapon_shapes.gd")
const Props = preload("res://scripts/world/world_props.gd")
const PlayerMesh = preload("res://scripts/player/player_mesh.gd")

var weapons: Node
var at := Vector3.ZERO


func _run() -> void:
	weapons = main.weapons
	at = open_place(3.4)
	match options.get("part", ""):
		"1":
			await _making()
			await _blades()
			await _harmless()
		"2":
			await _shooting()
			await _weak_moment()
			await _balance()
		"3":
			await _ends()
			await _rolls()
			await _loot()
			await _saving()
		"4":
			await _models()
			await _aiming()
			await _carrying()
			await _crystal()
			await _changing()
		_:
			for part: Callable in [_making, _blades, _harmless, _shooting, _weak_moment, _balance, _ends, _rolls, _loot, _saving, _models, _aiming, _carrying, _crystal, _changing]:
				await part.call()


func _recipe(id: String) -> Dictionary:
	for recipe: Dictionary in building.recipes:
		if recipe["id"] == id:
			return recipe
	return {}


func _have(things: Dictionary) -> void:
	for id: String in ["blade", "star_blade", "spear", "crossbow", "sunskipper", "bolt", "harvester_1"]:
		building.inventory[id] = int(things.get(id, 0))
	building.inventory_changed.emit()


## Takes a weapon in the hand, or nothing with "".
func _take(id: String) -> void:
	building.select(-1)
	if id != "":
		building.assign(4, id)
		building.select(4)
	player.stamina = 100.0
	await wait(3)


func _wild(id: String, away: Vector3) -> Creature:
	var c: Creature = creatures.add_wild(id, "home", at + away, 1)
	c.r.genes["health"] = 1.0
	c.r.health = c.r.most("health")
	c._until = 1e9
	return c


## Stands still at the place and does not move away from there: only what the weapon does is looked at.
func _hold(c: Creature, away: Vector3) -> void:
	c.global_position = at + away
	c.velocity = Vector3.ZERO
	c.foe = null
	c.cool = { "primary": 9.0, "secondary": 9.0, "special": 9.0 }


func _stand() -> void:
	place(at + Vector3(0, 0.1, 0))
	player.health = 100.0


## Clicks once and gives back how much health the creature lost.
func _click(c: Creature, away: Vector3) -> float:
	_stand()
	_hold(c, away)
	await until(func() -> bool: return weapons._rest <= 0.0, 2.0)
	_stand()
	_hold(c, away)
	look_at_point(c.middle())
	await wait(3)
	_hold(c, away)
	var before: float = c.r.health
	await tap("break_block")
	for i in 34:
		await physics_frame
		if away.length() > 5.0 and is_instance_valid(c) and c.r.health == before: # it does not walk out of the way of a bolt
			_hold(c, away)
		if is_instance_valid(c) and c.r.health != before:
			break
	return before - c.r.health if is_instance_valid(c) else before


func _making() -> void:
	rich()
	_have({})
	for id: String in ["blade", "spear", "crossbow"]:
		check(building.craft(_recipe(id)) and building.count(id) == 1, "%s can be made" % id)
		check(building.craft_problem(_recipe(id)) == "You have one", "%s is made once" % id)
	check(building.hotbar.any(func(entry: Dictionary) -> bool: return entry.get("id") == "spear") or not building.hotbar.any(func(entry: Dictionary) -> bool: return entry.is_empty()), "a new weapon takes a free place in the hotbar")
	var wood: int = building.count("wood")
	check(building.craft(_recipe("bolt")) and building.count("bolt") == 10 and building.count("wood") == wood - 2, "bolts are made in bundles of ten")
	check(building.craft(_recipe("star_blade")) and building.count("star_blade") == 1 and building.count("blade") == 0, "the Dawn Blade is made of the Crystal Blade")
	check(building.craft_problem(_recipe("star_blade")) == "You have one", "and once is enough")
	for id: String in weapons.rules:
		check(id == "fist" or building.items.has(id) and building.handy(id), "%s is a thing for the hand" % id)
		check(id == "fist" or main.Props.in_hand(id) != null if "Props" in main else load("res://scripts/world/world_props.gd").in_hand(id) != null or id == "fist", "%s has a shape" % id)


func _blades() -> void:
	clear()
	_have({ "blade": 1, "star_blade": 1, "spear": 1 })
	for row: Array in [["blade", 40.0], ["star_blade", 58.0], ["spear", 66.0]]:
		await _take(row[0])
		var c := _wild("stormshell", Vector3(0, 0, -2.6))
		check(is_equal_approx(await _click(c, Vector3(0, 0, -2.6)), row[1]), "%s does %d harm" % row)
		check(creatures._tool == row[0], "%s is seen in the hand" % row[0])
		check(player.stamina < 100.0 and player.stamina > 80.0, "%s costs a little stamina (%.0f left)" % [row[0], player.stamina])
		clear()
	# Without breath a blow is weaker, never impossible.
	await _take("spear")
	var tough := _wild("stormshell", Vector3(0, 0, -2.6))
	_stand()
	_hold(tough, Vector3(0, 0, -2.6))
	look_at_point(tough.middle())
	await until(func() -> bool: return weapons._rest <= 0.0, 2.0)
	player.stamina = 1.0
	weapons.attack("spear")
	var before: float = tough.r.health
	await until(func() -> bool: return tough.r.health < before, 0.6)
	check(is_equal_approx(before - tough.r.health, 33.0), "without stamina it does half (%.0f)" % (before - tough.r.health))
	clear()
	# Several at once with a blade, and none behind the player.
	await _take("blade")
	var group: Array[Creature] = [_wild("ashstalker", Vector3(-1.1, 0, -1.9)), _wild("ashstalker", Vector3(1.1, 0, -1.9)), _wild("ashstalker", Vector3(0, 0, 2.2))]
	_stand()
	await until(func() -> bool: return weapons._rest <= 0.0, 2.0)
	look_at_point(at + Vector3(0, 1.0, -3))
	await wait(2)
	_hold(group[0], Vector3(-1.1, 0, -1.9))
	_hold(group[1], Vector3(1.1, 0, -1.9))
	_hold(group[2], Vector3(0, 0, 2.2))
	var arc: Array = weapons.in_arc(weapons.rules["blade"])
	check(group[0] in arc and group[1] in arc and group[2] not in arc, "a blade reaches two in front, none behind")
	check(weapons.in_arc(weapons.rules["spear"]).size() <= 2, "a spear hits at most two")
	clear()
	# Into the air, and what a click must not do meanwhile.
	await _take("blade")
	await until(func() -> bool: return weapons._rest <= 0.0, 2.0)
	await tap("break_block")
	check(weapons._rest > 0.0, "a blow into the air")
	check(building.claimed, "a click with a weapon neither gathers nor takes down")
	await _gathers_nothing()
	# Bare hands: the best comes to the hand by itself.
	await _take("")
	var near := _wild("stormshell", Vector3(0, 0, -2.4))
	check(is_equal_approx(await _click(near, Vector3(0, 0, -2.4)), 58.0) and creatures._tool == "star_blade", "with empty hands the best blade is taken")
	_have({})
	await wait(3)
	check(is_equal_approx(await _click(near, Vector3(0, 0, -2.4)), 20.0) and creatures._tool == "", "without any weapon the hands do 20")
	clear()


## A click on a tree with a weapon in the hand.
func _gathers_nothing() -> void:
	var tree: Node3D = null
	for body: Node3D in get_nodes_in_group("harvestable"):
		if body.get_meta("resource", "") == "wood" and body.global_position.distance_to(at) < 60.0 and (tree == null or body.global_position.distance_to(at) < tree.global_position.distance_to(at)):
			tree = body
	if tree == null:
		return
	var way: Vector3 = ((at - tree.global_position) * Vector3(1, 0, 1)).normalized()
	place(tree.global_position + way * 2.2 + Vector3.UP * 0.6)
	await wait(20)
	look_at_point(tree.global_position + Vector3.UP * 1.0)
	await wait(4)
	var before: int = building.count("wood")
	await tap("break_block")
	await wait(30)
	check(is_instance_valid(tree) and building.count("wood") == before, "a tree is not felled with a weapon")
	_stand()


func _harmless() -> void:
	clear()
	_have({ "blade": 1, "crossbow": 1, "bolt": 20 })
	# A friend between the player and the foe.
	await _take("blade")
	var pal := friend("ashstalker", at + Vector3(0, 0, -1.7))
	var foe := _wild("stormshell", Vector3(0.3, 0, -2.8))
	var health: float = pal.r.health
	pal.global_position = at + Vector3(0, 0, -1.7)
	var lost := await _click(foe, Vector3(0.3, 0, -2.8))
	check(lost > 0.0 and pal.r.health == health, "a friend in between is not hurt by a blade")
	await _take("crossbow")
	_stand()
	pal.global_position = at + Vector3(0, 0, -3.0)
	lost = await _click(foe, Vector3(0, 0, -6.5))
	await wait(30)
	check(pal.r.health == health, "nor by a bolt")
	clear()
	# Peaceful ones only when they are meant.
	await _take("blade")
	var meek := _wild("mossback", Vector3(0, 0, -2.0))
	var full: float = meek.r.health
	_have({ "blade": 1 })
	await _take("")
	_stand()
	look_at_point(meek.middle())
	await tap("break_block")
	await wait(30)
	check(meek.r.health == full, "empty hands never strike a peaceful creature")
	await _take("blade")
	await wait(10)
	_hold(meek, Vector3(0, 0, -2.0))
	_stand()
	look_at_point(at + Vector3(-6, 1.0, -0.5))
	await wait(3)
	await tap("break_block")
	await wait(30)
	check(meek.r.health == full, "a blow beside it does nothing to it")
	check(await _click(meek, Vector3(0, 0, -2.0)) > 0.0 and meek.state == Creature.Do.FLEE, "a blow that is meant for it hurts, and it flees")
	clear()


func _shooting() -> void:
	clear()
	_have({ "crossbow": 1, "bolt": 3 })
	await _take("crossbow")
	var far := _wild("stormshell", Vector3(0, 0, -9))
	var away := Vector3(0, 0, -9)
	for turn in 12: # an open way of 9 m
		var way := Vector3(0, 0, -9).rotated(Vector3.UP, turn * TAU / 12.0)
		var ground: Dictionary = creatures._ray(at + way + Vector3.UP * 9.0, at + way + Vector3.DOWN * 9.0)
		if not ground.is_empty() and ground["position"].y > at.y - 1.5 and creatures._ray(at + Vector3.UP * 1.6, ground["position"] + Vector3.UP * 0.8).is_empty():
			away = ground["position"] - at
			break
	var lost := await _click(far, away)
	check(is_equal_approx(lost, 38.0), "a bolt does 38 harm from 9 m (%.0f)" % lost)
	check(building.count("bolt") == 2, "one bolt is used")
	check(main.weapons._count.visible and main.weapons._count._number.text == "2", "how many are left is shown")
	var kite := _wild("tempest_kite", Vector3(1, 0, -9))
	far.queue_free()
	creatures.all.erase(far)
	kite.flying = true
	lost = await _click(kite, Vector3(1, 3.4, -9))
	check(lost > 0.0, "it hits what flies")
	kite.queue_free()
	creatures.all.erase(kite)
	await until(func() -> bool: return weapons._rest <= 0.0, 2.0)
	look_at_point(at + Vector3(0, 3, -20))
	await tap("break_block")
	await wait(10)
	check(building.count("bolt") == 0 and weapons.flying() <= 1, "a shot into the air")
	await wait(80)
	check(weapons.flying() == 0, "it ends")
	notes.clear()
	await tap("break_block")
	await wait(20)
	check(building.count("bolt") == 0 and weapons.flying() == 0 and notes.any(func(text: String) -> bool: return "crystal bolts" in text), "without bolts there is a hint instead of a shot")
	# The shot goes where the crosshair points, from the hand.
	_have({ "crossbow": 1, "bolt": 50 })
	await until(func() -> bool: return weapons._rest <= 0.0, 2.0)
	_stand()
	look_at_point(at + Vector3(4, -0.4, -9))
	await wait(4)
	var aim: Dictionary = weapons.aim_point(48.0)
	weapons.attack("crossbow")
	await until(func() -> bool: return weapons.flying() > 0, 1.0)
	await until(func() -> bool: return weapons.flying() == 0, 2.0)
	var landed: Array = weapons._shots.filter(func(shot: Dictionary) -> bool: return shot["stuck"] > 0.0)
	check(landed.size() > 0 and landed.any(func(shot: Dictionary) -> bool: return shot["node"].global_position.distance_to(aim["at"]) < 0.6), "the bolt lands under the crosshair")
	clear()


## Those that have to be weakened first stay tameable with strong weapons.
func _weak_moment() -> void:
	clear()
	_have({ "star_blade": 1, "spear": 1 })
	for id: String in ["thornmaw", "wyrmcoil"]:
		await _take("spear")
		var c := _wild(id, Vector3(0, 0, -2.6))
		c.r.health = c.r.most("health") * 0.36
		c.hurt(500.0, player.global_position, player)
		check(c.alive() and c.r.health > 0.0, "%s survives the blow that weakens it" % id)
		await wait(3)
		check(c.dazed(), "%s is dazed then" % id)
		look_at_point(c.middle())
		check(weapons._meant(c) == null, "the next click does not hit it by mistake")
		weapons._time += 3.0
		check(weapons._meant(c) == c, "later it can be struck on purpose")
		c.hurt(500.0, player.global_position, player)
		check(not c.alive(), "and beaten")
		clear()


## Good hits that a creature of the night takes.
func _balance() -> void:
	for id: String in ["ashstalker", "gloomskitter"]:
		var c := _wild(id, Vector3(0, 0, -4))
		c.r.level = 2
		var most: float = c.r.most("health")
		var blade := ceili(most / float(weapons.rules["blade"]["harm"]))
		var fist := ceili(most / float(weapons.rules["fist"]["harm"]))
		check(blade >= 3 and blade <= 6 and fist >= blade * 1.7, "%s: %d blows with the blade, %d with bare hands" % [id, blade, fist])
		clear()


## Every kind falls, lies on the ground, turns into light and is gone; also out of the air.
func _ends() -> void:
	clear()
	for id: String in kinds():
		_stand()
		var c := _wild(id, Vector3(0, 0, -5))
		var flies: bool = c.can_fly() or c.hovers()
		await wait(4)
		if flies:
			c.flying = true
			c.global_position.y += 5.0
		c.hurt(1e6, player.global_position, player)
		if c.alive(): # the weak moment comes first
			c.hurt(1e6, player.global_position, player)
		var height := c.global_position.y - at.y
		await wait(90)
		var under: Vector3 = c._below() if is_instance_valid(c) else Vector3.INF
		var lies: bool = under.is_finite() and absf(c.global_position.y - under.y) < 0.1
		var pose: float = c.rig.dying if is_instance_valid(c) and c.rig else -1.0
		var gone := 0
		while is_instance_valid(c) and gone < 360:
			await physics_frame
			gone += 1
		var over := gone < 360
		check(lies and over, "%s falls%s, lies there (%.2f) and is gone" % [id, " %.0f m" % height if flies else "", pose])
		check(creatures.all.is_empty(), "%s is not kept anywhere" % id)
		clear()
	creatures.loot.collect_all()
	# A friend stays in the family.
	var pal := friend("mossback", at + Vector3(0, 0, -3))
	pal.hurt(1e6, at, null)
	await wait(260)
	check(is_instance_valid(pal) and pal in creatures.all and not pal.visible and creatures.loot.waiting() == 0, "a beaten friend leaves nothing and is not lost")
	clear()


func _rolls() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for id: String in Species.order():
		var table: Dictionary = Species.get_info(id)["drops"]
		var bad := 0
		var rare := 0
		var totals := {}
		for i in 600:
			var found: Dictionary = Loot.roll(table, rng)
			for thing: String in found:
				totals[found[thing]] = true
				if found[thing] < maxi(int(table[thing][0]), 1) or found[thing] > int(table[thing][1]):
					bad += 1
				if Loot.rare(table, thing):
					rare += 1
		var known := table.keys().all(func(thing: String) -> bool: return building.items.has(thing))
		var chance := 0.0
		for thing: String in table:
			chance += float(table[thing][2]) if table[thing].size() > 2 else 0.0
		check(bad == 0 and known and totals.size() > 1 and (chance == 0.0 or rare > 0 and rare < 600.0 * chance * 1.6), "%s: always in its range, varied, rare finds %d of 600" % [id, rare])


func _loot() -> void:
	clear()
	creatures.loot.collect_all()
	_have({})
	building.inventory["stone"] = 0
	building.inventory["hide"] = 0
	building.inventory["crystal"] = 0
	# Out of reach it lies there, near the player it comes.
	place(at + Vector3(0, 0.1, 6))
	var c := _wild("hollowjaw", Vector3(0, 0, -5))
	await wait(3)
	c.buried = false
	c.hurt(1e6, player.global_position, player)
	var left: int = creatures.loot.waiting("stone")
	check(left >= 6 and left <= 14 and building.count("stone") == 0, "%d stone lie there and are not in the inventory yet" % left)
	await wait(240)
	check(creatures.loot.waiting("stone") == left, "far from the player it stays")
	place(at + Vector3(0, 0.3, -5))
	await wait(120)
	check(creatures.loot.waiting() == 0 and building.count("stone") == left and building.count("hide") >= 2, "it flies to the player who comes near")
	# What a friend earns comes by itself; what another animal kills gives nothing.
	place(at + Vector3(0, 0.1, 9))
	var hunter := friend("ashstalker", at + Vector3(2, 0, -5))
	building.inventory["hide"] = 0
	var prey := _wild("mossback", Vector3(0, 0, -6))
	prey.hurt(1e6, hunter.global_position, hunter)
	await wait(330)
	check(creatures.loot.waiting() == 0 and building.count("hide") >= 2, "what a friend has earned comes by itself (%d hide)" % building.count("hide"))
	var wolf := _wild("ashstalker", Vector3(0, 0, -5))
	var hare := _wild("skyrill", Vector3(0, 0, -6))
	hare.hurt(1e6, wolf.global_position, wolf)
	check(creatures.loot.waiting() == 0, "prey of other animals leaves nothing")
	clear()
	# Left alone it still arrives after a while.
	place(at + Vector3(0, 0.1, 9))
	building.inventory["hide"] = 0
	var last := _wild("cloudbison", Vector3(0, 0, -7))
	last.hurt(1e6, player.global_position, player)
	await until(func() -> bool: return creatures.loot.waiting() == 0, 34.0)
	check(creatures.loot.waiting() == 0 and building.count("hide") >= 2, "after a while everything comes by itself")


# --- The approved models ----------------------------------------------------

## What is in the files: triangles, and the size along the weapon, up and across, in metres.
const MODELS := {
	"blade": [5584, Vector3(0.777, 0.232, 0.148)], "star_blade": [6960, Vector3(0.815, 0.232, 0.148)], "spear": [7724, Vector3(1.207, 0.20, 0.13)],
	"crossbow": [6160, Vector3(0.790, 0.286, 0.510)], "sunskipper": [4304, Vector3(0.564, 0.48, 0.2296)],
}
## Values that must stay as they were before the weapons got these models.
const VALUES := {
	"blade": { "harm": 40, "reach": 2.8, "arc": 130, "most": 3, "pause": 0.42, "wait": 0.16, "stamina": 4, "push": 1.2 },
	"star_blade": { "harm": 58, "reach": 3.0, "arc": 140, "most": 4, "pause": 0.42, "wait": 0.16, "stamina": 5, "push": 1.6 },
	"spear": { "harm": 66, "reach": 4.2, "arc": 40, "most": 2, "pause": 0.90, "wait": 0.24, "stamina": 9, "push": 4.0 },
	"crossbow": { "harm": 38, "reach": 48, "pause": 0.80, "wait": 0.12, "stamina": 3, "push": 1.5, "speed": 44 },
	"sunskipper": { "harm": 38, "reach": 48, "pause": 0.80, "wait": 0.12, "stamina": 3, "push": 1.5, "speed": 44 },
}


## Where its shots begin, in the world.
func _front(id: String) -> Vector3:
	return player._model._tool.global_transform * Shapes.front(id)


## Direction of the weapon in the world.
func _barrel() -> Vector3:
	return -player._model._tool.global_basis.z.normalized()


func _look_of(id: String, value: String) -> Variant:
	return Shapes.material(id).get_shader_parameter(value)


func _models() -> void:
	clear()
	for id: String in MODELS:
		var rule: Dictionary = weapons.rules[id]
		check(VALUES[id].keys().all(func(key: String) -> bool: return is_equal_approx(float(rule[key]), float(VALUES[id][key]))), "%s: harm, reach, pace, stamina and push are as before" % id)
		var mesh: ArrayMesh = Shapes.mesh(id)
		var size: float = Shapes.models()[id]["size"]
		var box := mesh.get_aabb().size / size
		check(mesh.get_surface_count() == 1 and mesh.surface_get_array_index_len(0) == int(MODELS[id][0]) * 3, "%s: all %d triangles of the file are one surface (%d)" % [id, MODELS[id][0], mesh.surface_get_array_index_len(0) / 3])
		check(absf(box.z - MODELS[id][1].x) < 0.03 and absf(box.y - MODELS[id][1].y) < 0.12 and absf(box.x - MODELS[id][1].z) < 0.12, "%s: it keeps the proportions of the file (%s)" % [id, box])
		check(mesh == Shapes.mesh(id) and mesh == Props.in_hand(id), "%s: the mesh is made only once" % id)
		var icon: Texture2D = main.hud.Style.resource_icon(id)
		check(icon != null and icon.get_width() == 512 and icon.get_height() == 512 and icon.get_image().has_mipmaps(), "%s: its icon is the picture of the model" % id)
		var picture := icon.get_image()
		if picture.is_compressed():
			picture.decompress()
		check(picture.get_pixel(2, 2).a < 0.02 and picture.get_used_rect().size.length() > 480.0, "%s: with a transparent background, filling the square" % id)
		var recipe := _recipe(id)
		check(not recipe.is_empty() and recipe["about"].contains("%d harm" % rule["harm"]) and int(recipe["most"]) == 1, "%s: the recipe says what it does" % id)
	check(_recipe("crossbow")["name"] == "Crystal Crossbow" and _recipe("sunskipper")["name"] == "Sunskipper" and _recipe("crossbow")["price"] == _recipe("sunskipper")["price"], "the crossbow and the Sunskipper are two weapons with the same price")


## Shots begin at the front of the weapon, and it points at the crosshair.
func _aiming() -> void:
	clear()
	_have({ "crossbow": 1, "sunskipper": 1, "bolt": 60, "blade": 1 })
	for id: String in ["crossbow", "sunskipper"]:
		for to: Vector3 in [Vector3(0, 1.0, -12), Vector3(5, -0.2, -9), Vector3(-6, 5, -12), Vector3(1, 0.0, -5)]:
			await _take("")
			_stand()
			await _take(id)
			await until(func() -> bool: return weapons._rest <= 0.0 and weapons.flying() == 0, 4.0)
			look_at_point(at + to)
			await wait(20)
			var had: int = building.count("bolt")
			weapons.attack(id)
			await until(func() -> bool: return weapons.flying() > 0, 1.0)
			var shot: Dictionary = weapons._shots.filter(func(one: Dictionary) -> bool: return one["on"])[0]
			var way: Vector3 = (shot["speed"] as Vector3).normalized()
			var back: Vector3 = _front(id) - shot["node"].global_position
			var beside := (back - way * back.dot(way)).length()
			check(beside < 0.06 and back.length() < 1.6 and weapons.flying() == 1 and building.count("bolt") == had - 1, "%s to %s: one bolt comes out of its front (%.0f mm beside it)" % [id, to, beside * 1000.0])
			await wait(32) # the recoil is over
			var target: Vector3 = weapons.aim_point(48.0)["at"]
			var off := rad_to_deg(_barrel().angle_to(target - _front(id)))
			check(off < 5.0, "%s to %s: it points at the crosshair (%.1f degrees off)" % [id, to, off])
	clear()


## In the hand while the player stands, walks, runs and jumps: in the palm, and not inside the body.
func _carrying() -> void:
	_have({ "blade": 1, "star_blade": 1, "spear": 1, "crossbow": 1, "sunskipper": 1, "bolt": 60, "harvester_1": 1 })
	var body: Node3D = player._model
	var tool: MeshInstance3D = body._tool
	for id: String in MODELS:
		await _take("")
		_stand()
		await _take(id)
		await wait(110)
		check(tool.mesh == Shapes.mesh(id) and body._carry > 0.95 and body._raised < 0.05, "%s: it is carried" % id)
		var palm: Vector3 = body.global_transform * (body._globals[PlayerMesh.Bone.HAND_R] * Vector3(0, -0.055, 0))
		check(tool.global_position.distance_to(palm) < 0.07, "%s: its grip lies in the palm (%.0f mm)" % [id, tool.global_position.distance_to(palm) * 1000.0])
		check(_barrel().dot(-body.global_basis.z) > 0.6, "%s: it points ahead" % id)
		var points: PackedVector3Array = tool.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var close := {}
		var ground := {}
		var watch := func(what: String) -> void:
			for limb: Array in [["chest", PlayerMesh.Bone.CHEST, PlayerMesh.Bone.NECK, 0.12], ["hip", PlayerMesh.Bone.HIPS, PlayerMesh.Bone.CHEST, 0.12], ["head", PlayerMesh.Bone.HEAD, PlayerMesh.Bone.HEAD, 0.05], ["thigh", PlayerMesh.Bone.THIGH_R, PlayerMesh.Bone.SHIN_R, 0.075], ["other thigh", PlayerMesh.Bone.THIGH_L, PlayerMesh.Bone.SHIN_L, 0.075], ["shin", PlayerMesh.Bone.SHIN_R, PlayerMesh.Bone.FOOT_R, 0.055]]:
				var a: Vector3 = body.global_transform * body._globals[limb[1]].origin
				var b: Vector3 = body.global_transform * body._globals[limb[2]].origin
				var key := "%s, %s" % [what, limb[0]]
				for i in range(0, points.size(), 7):
					var p := tool.global_transform * points[i]
					close[key] = minf(close.get(key, INF), p.distance_to(Geometry3D.get_closest_point_to_segment(p, a, b)) - float(limb[3]))
					ground[what] = minf(ground.get(what, INF), p.y - player.global_position.y)
		watch.call("standing")
		for act: Array in [["walking", ["move_forward"]], ["running", ["move_forward", "sprint"]], ["to the side", ["move_right", "sprint"]]]:
			_stand()
			for key: String in act[1]:
				Input.action_press(key)
			await wait(25)
			for i in 50:
				await wait(1)
				watch.call(act[0])
			for key: String in act[1]:
				Input.action_release(key)
		_stand()
		await wait(20)
		await tap("jump")
		for i in 40:
			await wait(1)
			watch.call("jumping")
		var least := ""
		for key: String in close:
			if least == "" or close[key] < close[least]:
				least = key
		check(close[least] > 0.0, "%s: it does not touch the body (closest: %s, %.0f mm)" % [id, least, close[least] * 1000.0])
		var low: String = ground.keys().reduce(func(a: String, b: String) -> String: return a if ground[a] < ground[b] else b)
		check(ground[low] > 0.05, "%s: nor the ground (%s, %.2f m)" % [id, low, ground[low]])
	await _take("harvester_1")
	await wait(40)
	check(tool.position.is_equal_approx(Vector3(0, -0.075, -0.01)) and is_equal_approx(tool.rotation.x, 0.25) and body._carry < 0.02, "a harvester lies in the hand as before")
	var open := true
	for bone: int in [PlayerMesh.Bone.INDEX_R, PlayerMesh.Bone.FINGERS_R, PlayerMesh.Bone.THUMB_R, PlayerMesh.Bone.FINGERS_L, PlayerMesh.Bone.THUMB_L]:
		open = open and (body._globals[body._parents[bone]].basis.inverse() * body._globals[bone].basis).get_euler().length() < 0.03
	check(open, "and the fingers are as before")
	await _take("")
	await wait(4)
	check(not tool.visible or tool.mesh == null, "it can be put away")


## The crystals are dim after a shot, full when the next one is possible and dark without ammunition.
func _crystal() -> void:
	for id: String in ["sunskipper", "crossbow"]:
		_stand()
		_have({ id: 1, "bolt": 2, "blade": 1 })
		await _take(id)
		await wait(80)
		var bow := id == "crossbow"
		check(_look_of(id, "charge") > 0.99 and (not bow or (_look_of(id, "loaded") > 0.99 and _look_of(id, "pulled") > 0.98)), "%s: ready" % id)
		look_at_point(at + Vector3(0, 1.0, -12))
		await wait(3)
		weapons.attack(id)
		await until(func() -> bool: return weapons.flying() > 0, 1.0)
		await wait(1)
		check(_look_of(id, "charge") < 0.2 and weapons._blaze.visible and _look_of(id, "flash") > 0.7, "%s: a shot empties it with a flash" % id)
		await wait(2)
		check(not bow or (_look_of(id, "loaded") < 0.05 and _look_of(id, "pulled") < 0.2), "%s: the string is released and the bolt is gone" % id)
		await until(func() -> bool: return weapons._rest <= 0.0, 2.0)
		await wait(12)
		check(_look_of(id, "charge") > 0.97 and not weapons._blaze.visible and (not bow or _look_of(id, "loaded") > 0.95), "%s: it is ready again when the next shot is possible" % id)
		weapons.attack(id)
		await wait(80)
		check(building.count("bolt") == 0 and _look_of(id, "charge") < 0.02 and (not bow or _look_of(id, "loaded") < 0.02), "%s: without bolts it stays dark and empty" % id)
		await tap("break_block")
		await wait(2)
		check(_look_of(id, "flash") > 0.03 and weapons.flying() == 0, "%s: it only flickers then" % id)
		building.inventory["bolt"] = 10
		building.inventory_changed.emit()
		await wait(80)
		check(_look_of(id, "charge") > 0.99, "%s: new bolts fill it" % id)
		await wait(190)
		check(weapons._shots.all(func(shot: Dictionary) -> bool: return not shot["node"].visible), "%s: nothing is left of the shots" % id)


## Blows flash, and nothing piles up when weapons are changed again and again.
func _changing() -> void:
	clear()
	_have({ "blade": 1, "star_blade": 1, "spear": 1, "crossbow": 1, "sunskipper": 1, "bolt": 60 })
	for id: String in ["blade", "star_blade", "spear"]:
		_stand()
		await _take(id)
		await wait(30)
		var c := _wild("mossback", Vector3(0, 0, -2.2))
		look_at_point(c.middle())
		await wait(3)
		check(_look_of(id, "flash") < 0.02, "%s: calm" % id)
		weapons.attack(id, c)
		await until(func() -> bool: return _look_of(id, "flash") > 0.5, 0.6)
		check(_look_of(id, "flash") > 0.5 and c.r.health < c.r.most("health"), "%s: its energy surges with a hit" % id)
		await wait(60)
		clear()
	main.atmosphere.time_of_day = 23.0
	await _take("star_blade")
	await wait(20)
	check(weapons._lamp.visible and not weapons._lamp.shadow_enabled, "the Dawn Blade warms the night around it")
	main.atmosphere.time_of_day = 10.0
	await wait(10)
	check(not weapons._lamp.visible, "but not the day")
	for id: String in MODELS:
		await _take(id)
	var parts := func() -> int: # creatures come and go meanwhile, so only what has to do with weapons is counted
		var sum := 0
		for node: Node in [player, weapons, main.hud, main.effects]:
			sum += node.find_children("*", "", true, false).size()
		return sum
	var nodes: int = parts.call()
	var resources := Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)
	for i in 40:
		for id: String in MODELS:
			await _take(id)
	check(parts.call() - nodes < 4 and Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT) - resources < 12, "200 changes leave nothing behind (%d nodes, %d resources more)" % [parts.call() - nodes, Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT) - resources])
	await _take("")


func _saving() -> void:
	clear()
	_have({ "blade": 1, "spear": 1, "crossbow": 1, "bolt": 17 })
	building.assign(3, "crossbow")
	place(at + Vector3(0, 0.1, 9))
	building.inventory["stone"] = 5
	building.inventory["crystal"] = 0
	var c := _wild("obsidian_warden", Vector3(0, 0, -6))
	c.r.health = 1.0
	c.hurt(10.0, player.global_position, player)
	var stone: int = creatures.loot.waiting("stone")
	var crystal: int = creatures.loot.waiting("crystal")
	check(stone >= 12 and crystal >= 4, "a large find of %d stone and %d crystal" % [stone, crystal])
	await wait(150)
	check(main.save_game.save(), "saved while it lies there") if main.save_game.has_method("save") else null
	await start(true)
	weapons = main.weapons
	check(building.count("stone") == 5 + stone and building.count("crystal") == crystal and creatures.loot.waiting() == 0, "after loading it is in the inventory (%d of %d stone)" % [building.count("stone"), 5 + stone])
	check(building.count("bolt") == 17 and building.count("spear") == 1 and building.count("crossbow") == 1 and building.hotbar[3].get("id") == "crossbow", "weapons, bolts and their places are kept")
	creatures.load_data({ "loot": { "stone": -4, "nonsense": 3, "wood": "many", "hide": 1e12 } })
	check(building.count("stone") == 5 + stone and not building.inventory.has("nonsense") and building.count("hide") <= 20000, "nonsense in a save does no harm")
