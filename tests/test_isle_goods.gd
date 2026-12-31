extends "res://tests/support/expansion_test.gd"
## What is made from the materials of the outer isles: four charms, three dishes and six building parts (docs/ISLE_GOODS.md).
## godot --headless --fixed-fps 60 --path . --script res://tests/test_isle_goods.gd -- --only=data,charms,climate,dishes,parts,saved [--isles=1]
## `climate` needs an isle, so the list above works only with --isles=1.

const Goods = preload("res://scripts/outer/goods.gd")
const Shapes = preload("res://scripts/building/part_shapes.gd")
const Style = preload("res://scripts/ui/hud_style.gd")
const Gfx = preload("res://scripts/core/gfx.gd")
const Modes = preload("res://scripts/saves/modes.gd")
const MATERIALS := ["marrowstone", "prism_salt", "resin", "sunglass", "rime", "emberstone", "glowcap", "pearl", "silkpetal"]
const CHARMS := ["charm_rime", "charm_hearth", "charm_mask", "charm_sail"]
const DISHES := ["glowcap_soup", "amber_tea", "tide_broth"]
const AT := Vector3(0, 70, 100) ## in the free air beside the home island

var player: CharacterBody3D
var charms: Node3D


func _run() -> void:
	player = main.player
	charms = main.hook.charms
	main.creatures.spawning = false
	main.atmosphere.day_minutes = 0.0
	Modes.use("standard")
	for part in String(options.get("only", "data,charms,climate,dishes,parts,saved")).split(","):
		await call("_" + part)


func recipe(id: String) -> Dictionary:
	for one: Dictionary in main.building.recipes:
		if one["id"] == id:
			return one
	return {}


func wear(id: String) -> void:
	charms.take_off(charms.worn[0])
	charms.take_off(charms.worn[1])
	if id != "":
		give({ id: 1 })
		charms.wear(id)


func put(id: String, at: Vector3) -> Node3D:
	var body: Node3D = main.building._put({ "id": id, "style": main.building.definition(id)["styles"].keys()[0], "building": null, "at": Transform3D(Basis.IDENTITY, at), "on": null })
	main.building.built.emit(id, body)
	return body


func ground() -> void:
	if main.has_node("Ground"):
		return
	var body := StaticBody3D.new()
	body.name = "Ground"
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(40, 1, 40)
	body.add_child(shape)
	main.add_child(body)
	body.global_position = AT - Vector3.UP * 0.5


# --- Prices -----------------------------------------------------------------

func _data() -> void:
	var uses := {}
	var prices := {}
	for id: String in CHARMS:
		prices[id] = recipe(id).get("price", {})
	for id: String in DISHES:
		prices[id] = main.survival.cooking.definition(id).get("needs", {})
	for def: Dictionary in main.building.parts:
		if def["group"] == "Far isles":
			prices[def["id"]] = def["styles"].values()[0]
	check(prices.size() == 13 and prices.values().all(func(price: Dictionary) -> bool: return not price.is_empty()), "%d things with a price" % prices.size())
	for id: String in prices:
		var isles := 0
		for what: String in prices[id]:
			if what in MATERIALS:
				uses[what] = int(uses.get(what, 0)) + 1
				isles += 1
			check(what == "any fruit" or main.building.items.has(what), "%s needs %s, which exists" % [id, what])
		check(isles >= 1 and (not id in CHARMS or isles >= 2), "%s needs %d of the isles" % [id, isles])
	check(MATERIALS.all(func(what: String) -> bool: return int(uses.get(what, 0)) >= 2), "each material has two uses or more: %s" % uses)


# --- Charms -----------------------------------------------------------------

func _charms() -> void:
	for id: String in CHARMS:
		var thing: Dictionary = main.building.item(id)
		check(thing["group"] == "charm" and thing["name"] != "" and String(thing["about"]).length() > 20 and Style.more_art.has(id) and not charms.charm(id).is_empty(), "%s is complete" % id)
	main.building.inventory.clear()
	give(recipe("charm_rime")["price"])
	check(main.building.craft(recipe("charm_rime")), "a workbench makes a charm")
	await wait(3)
	check("charm_rime" in charms.worn and main.building.count("rime") == 0, "it is paid for, and worn at once: %s" % [charms.worn])
	give(recipe("charm_rime")["price"])
	check(main.building.craft_problem(recipe("charm_rime")) == "You have one" and not main.building.craft(recipe("charm_rime")), "one is enough")
	give({ "charm_mask": 1 })
	charms.wear("charm_mask")
	give(recipe("charm_hearth")["price"])
	main.building.craft(recipe("charm_hearth"))
	check(not "charm_hearth" in charms.worn and main.building.count("charm_hearth") == 1, "with two worn, a new one goes into the bag")

	for pair: Array in [["charm_rime", "burn", "poison"], ["charm_mask", "poison", "burn"]]:
		wear(pair[0])
		player._harm.clear()
		player.afflict(pair[1])
		var kept: bool = not player._harm.has(pair[1])
		player.afflict(pair[2])
		check(kept and player._harm.has(pair[2]), "%s keeps off %s, but not %s" % pair)
	player._harm.clear()

	ground()
	var back := []
	for id: String in ["", "charm_hearth"]:
		wear(id)
		player.global_position = AT + Vector3.UP * 0.1
		player.velocity = Vector3.ZERO
		await wait(60)
		player.stamina = 10.0
		await wait(90)
		back.append(player.stamina - 10.0)
	check(back[1] > back[0] * 1.15 and back[1] < back[0] * 1.35, "breath comes back faster: %.1f and %.1f" % back)

	main.progress.unlock("glider", true)
	var ways := []
	for id: String in ["", "charm_sail"]:
		wear(id)
		player.global_position = Vector3(0, 95, 100)
		player.velocity = Vector3.ZERO
		player.stamina = 100.0
		player._pivot.rotation = Vector3.ZERO
		await wait(20)
		Input.action_press("jump")
		await wait(90)
		var from := player.global_position
		await wait(90)
		ways.append((player.global_position - from) / 1.5)
		Input.action_release("jump")
		await wait(20)
	print("INFO glider without %.1f m/s, sinks %.2f; with %.1f m/s, sinks %.2f" % [-ways[0].z, -ways[0].y, -ways[1].z, -ways[1].y])
	check(ways[1].z < ways[0].z * 1.06 and absf(ways[1].y / ways[0].y - 0.67) < 0.06, "the sail glides further")
	wear("")


# --- Climates ---------------------------------------------------------------

func _climate() -> void:
	if main.outer.isles().is_empty():
		print("INFO no isle, start with --isles=1")
		return
	var climate: Node3D = main.outer.climate
	var isle: Node3D = main.outer.isles()[0]
	isle.land.finish()
	player.global_position = main.outer.landing(isle).origin
	await wait(40)
	main.atmosphere.time_of_day = 13.0
	var rng := RandomNumberGenerator.new()
	wear("")
	for i in 60: # in the open, so that shade does not help
		player.global_position = isle.to_global(isle.land.open_spot(rng, 5.0, isle.radius * 0.7, Vector2.ZERO, 0.95) + Vector3.UP * 0.5)
		await wait(3)
		isle.info["climate"] = "heat"
		climate._process(1.0)
		if climate.cured == "":
			break
	var helps := { "heat": ["charm_rime", "pearl_fountain"], "cold": ["charm_hearth", "ember_brazier"], "ash": ["charm_mask", "pearl_fountain"], "spores": ["charm_mask", "ember_brazier"] }
	for kind: String in helps:
		isle.info["climate"] = kind
		wear("")
		climate._process(1.0)
		check(climate.cured == "", "%s is felt" % kind)
		for id: String in CHARMS:
			wear(id)
			climate._process(1.0)
			check((climate.cured != "") == (id == helps[kind][0]) and (climate.cured == "" or climate.cured == main.building.item(id)["name"]), "%s in %s: '%s'" % [id, kind, climate.cured])
		wear("")
		for id: String in ["pearl_fountain", "ember_brazier"]:
			var part := put(id, player.global_position + Vector3(4, 0, 0))
			await wait(2)
			climate._process(1.0)
			check((climate.cured != "") == (id == helps[kind][1]), "%s in %s: '%s'" % [id, kind, climate.cured])
			main.building.remove(part)
			await wait(2)
		main.survival.effects["fresh"] = 30.0
		climate._process(1.0)
		check(climate.cured == "Fresh breath", "amber tea helps against %s" % kind)
		main.survival.effects.clear()


# --- Dishes -----------------------------------------------------------------

func _dishes() -> void:
	ground()
	var survival: Node3D = main.survival
	player.global_position = AT + Vector3.UP * 0.1
	player.velocity = Vector3.ZERO
	await wait(10)
	var fire := put("campfire", AT + Vector3(3, 0, 0))
	await wait(3)
	give({ "glowcap": 2, "fiber": 1, "berry": 2, "resin": 1, "silkpetal": 1, "honey": 1, "prism_salt": 1, "meat": 1 })
	for id: String in DISHES:
		var had: int = main.building.count(id)
		check(survival.cooking.start(survival.cooking.definition(id), fire), "%s goes into the pot %s" % [id, survival.cooking.problem(survival.cooking.definition(id), fire)])
		survival.cooking.tick(60.0)
		check(main.building.count(id) == had + 1, "and is done")
	survival.effects.clear()
	survival.hunger = 40.0
	main.building.inventory["glowcap_soup"] = 1
	main.building.inventory["tide_broth"] = 1
	main.building.inventory["amber_tea"] = 1

	main.atmosphere.time_of_day = 23.0
	await wait(30)
	charms._look_for_dark()
	check(charms._dark == 0.0, "no light before the soup")
	check(main.building.consume("glowcap_soup") and survival.effects.has("glow"), "the soup is eaten")
	await wait(40)
	check(charms._dark > 0.9 and charms._lamp.visible, "and a light goes along in the night")
	main.atmosphere.time_of_day = 12.0
	await wait(10)
	charms._look_for_dark()
	check(charms._dark < 0.1, "but not by day")

	check(player.tide == 1.0, "one swims as always")
	main.building.consume("tide_broth")
	check(is_equal_approx(player.tide, 1.5), "after the broth half as fast again")
	main.building.consume("amber_tea")
	check(survival.effects.has("fresh"), "the tea is drunk")
	survival.tick(700.0)
	check(player.tide == 1.0 and survival.effects.is_empty(), "all of it ends")
	main.building.remove(fire)


# --- Building parts -----------------------------------------------------------

func _parts() -> void:
	ground()
	var ids := []
	for def: Dictionary in main.building.parts:
		if def["group"] == "Far isles":
			ids.append(def["id"])
	check(ids.size() == Goods.SHAPES.size(), "%d parts" % ids.size())
	main.atmosphere.time_of_day = 23.0
	for i in ids.size():
		var id: String = ids[i]
		var def: Dictionary = main.building.definition(id)
		var style: String = def["styles"].keys()[0]
		var mesh: Mesh = Shapes.get_shape(def["shape"], style)["mesh"]
		var triangles := 0
		for s in mesh.get_surface_count():
			var arrays := mesh.surface_get_arrays(s)
			triangles += (arrays[Mesh.ARRAY_INDEX].size() if arrays[Mesh.ARRAY_INDEX] != null else arrays[Mesh.ARRAY_VERTEX].size()) / 3
			check(mesh.surface_get_material(s) != null, "%s: surface %d has a material" % [id, s])
		var box := mesh.get_aabb()
		print("INFO %s: %d triangles, %d surfaces, %s m" % [id, triangles, mesh.get_surface_count(), box.size])
		check(triangles < 16000 and mesh.get_surface_count() <= 8 and box.position.y > -0.12 and box.position.y < 0.02 and box.size.x < 3.3, "%s is not too much" % id)
		give(def["styles"][style])
		var at := AT + Vector3(-12 + (i % 3) * 7, 0, -4 + (i / 3) * 8)
		player.global_position = at + Vector3(3.2, 0.1, 3.2)
		await wait(3)
		var spec := { "id": id, "style": style, "building": null, "place": Vector4i.ZERO, "turn": 0, "at": Transform3D(Basis.IDENTITY, at), "on": null }
		check(main.building.place(spec), "%s is built: '%s'" % [id, main.building.problem(spec)])
		await wait(3)
		var body: Node3D = main.building.placed_parts()[-1]
		check(body.get_meta("part") == id and main.building.definition(id)["light"].has("color"), "and stands there")
		var space := main.world.get_world_3d().direct_space_state as PhysicsDirectSpaceState3D
		var from := at + Vector3(0, 6, 0)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, at + Vector3(0, 0.1, 0)))
		check(not hit.is_empty() and hit["position"].y > AT.y + 0.5, "%s is solid, %.1f m high" % [id, hit.get("position", AT).y - AT.y])
		if id == "silk_canopy" or id == "marrow_arch":
			player.global_position = at + Vector3(0, 0.1, 1.9)
			player.velocity = Vector3.ZERO
			player._pivot.rotation = Vector3.ZERO
			Input.action_press("move_forward")
			await wait(60)
			Input.action_release("move_forward")
			check(player.global_position.z < at.z - 0.7, "one can walk through %s" % id)
		if id == "silk_canopy":
			check(not main.sky.open_above(at + Vector3.UP * 1.9), "and there is a roof above one")
		if id == "prism_lamp":
			var light: OmniLight3D = body.find_children("*", "OmniLight3D", true, false)[0]
			check(light.has_node("Colors") and (light.light_projector != null) == Gfx.is_forward(), "it throws colours")
		if def.has("eases"):
			player.global_position = at + Vector3(3.2, 0.1, 3.2)
			await wait(20)
			check(main.sound.surroundings._built(def["eases"]).has(body), "%s is heard" % id)
	await wait(40)


# --- Saving -------------------------------------------------------------------

func _saved() -> void:
	ground()
	wear("")
	give({ "charm_mask": 1, "charm_sail": 1, "amber_tea": 2 })
	charms.wear("charm_mask")
	charms.wear("charm_sail")
	main.survival.effects["tide"] = 100.0
	var fountain := put("pearl_fountain", AT + Vector3(8, 0, 8))
	await wait(3)
	var parts: int = main.building.placed_parts().size()
	var kept: Dictionary = JSON.parse_string(JSON.stringify({ "building": main.building.save_data(), "charms": charms.save_data(), "survival": main.survival.save_data() }))
	main.building.remove(fountain)
	wear("")
	main.building.load_belongings(kept["building"])
	main.building.load_data(kept["building"])
	charms.load_data(kept["charms"])
	main.survival.load_data(kept["survival"])
	await wait(5)
	check("charm_mask" in charms.worn and "charm_sail" in charms.worn and player.wears.has("no_spores"), "charms are worn after loading: %s" % [charms.worn])
	check(main.building.count("amber_tea") == 2 and float(main.survival.effects.get("tide", 0.0)) > 90.0 and player.tide == 1.5, "food and what it does are there")
	check(main.building.placed_parts().size() >= parts and main.building.placed_parts().any(func(part: Node3D) -> bool: return part.get_meta("part") == "pearl_fountain"), "the fountain stands")
