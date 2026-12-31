extends "res://tests/support/expansion_test.gd"
## Pictures of every page and window of the interface.
## tools\run_hidden.ps1 -Limit 150 -GodotArgs "--script res://tests/pictures/shot_menus.gd -- --out=C:/folder"
## --only=bag,friends,journal,craft,build,windows,map,empty   --size=1600x900   --ui=1.4   --tab=story (of the journal)

const Gfx = preload("res://scripts/core/gfx.gd")
const Record = preload("res://scripts/creatures/record.gd")
const Species = preload("res://scripts/creatures/species.gd")
const PARTS := "empty,bag,friends,journal,craft,build,windows,map"

var hud: Node
var friends: Array = []


func _run() -> void:
	hud = main.hud
	if options.has("size"):
		var area: PackedStringArray = options["size"].split("x")
		root.size = Vector2i(int(area[0]), int(area[1]))
	DirAccess.make_dir_recursive_absolute(options["out"])
	Gfx.instance.set_value("ui_scale", float(options.get("ui", "1.0")))
	main.atmosphere.day_minutes = 0.0
	main.atmosphere.time_of_day = 10.0
	main.creatures.spawning = false
	hud._set_help(false)
	print("INFO renderer forward: ", Gfx.is_forward())
	await frames(400) # the pictures of the building parts
	for part in String(options.get("only", PARTS)).split(","):
		await call("_" + part)


func shot(file: String, wait_for := 22) -> void:
	hud._notices.clear()
	hud._clear_toasts()
	await frames(wait_for)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(String(options["out"]).path_join(file + ".png"))
	print("saved ", file)


func shut() -> void:
	hud.close_inventory()
	hud.close_creature_page()
	hud.close_journal()
	hud.close_craft_menu()
	hud.close_page()
	hud._craft_closed = 0
	await frames(12)


func rich() -> void:
	give({ "wood": 132, "stone": 87, "crystal": 41, "berry": 24, "fiber": 65, "hide": 32, "honey": 7, "meat": 3, "chitin": 9, "balm": 2, "repair_kit": 3, "blade": 1, "crossbow": 1, "bolt": 30, "harvester_2": 1,
		"cargo_bags": 1, "seedling": 3, "ration": 4, "tonic": 2, "sunplum": 6, "charged_crystal": 3, "hook_1": 1 })


func befriend() -> void:
	if not friends.is_empty():
		return
	main.creatures.rider = { "level": 6, "xp": 70.0 }
	for id: String in Species.order().slice(0, 12):
		main.creatures.seen[id] = { "tamed": 1, "beaten": 0, "ridden": true }
	var at := Vector3(4, 0, 8)
	var names := ["Glimmer", "", "Nib", "Stormy", "Bramble", "Moth"]
	for id: String in ["mossback", "cloudbison", "emberfox", "duskhorn", "bramblekin", "petalfin"]:
		if not id in Species.order():
			id = Species.order()[friends.size() + 5]
		var r: Record = Record.make(id, main.creatures.new_uid(), main.creatures._rng, 4 + friends.size())
		r.tamed = true
		r.name = names[friends.size()]
		r.points = 2 if friends.is_empty() else 0
		var spot := at + Vector3(friends.size() * 2.5 - 5.0, 0, 4)
		spot.y = main.world.ground_height(spot.x, spot.z) + 0.1
		friends.append(main.creatures._add(r, spot))
	await frames(20)


func _empty() -> void:
	main.building.inventory.clear()
	main.building.inventory_changed.emit()
	hud.open_inventory()
	await shot("empty_bag")
	hud.show_tab("friends")
	await shot("empty_friends")
	hud.show_tab("journal")
	for page: String in ["records", "energy"]:
		hud._journal.show_page(page)
		await shot("empty_" + page)
	await shut()


func _bag() -> void:
	rich()
	hud.open_inventory()
	hud._bag.choose("berry")
	await shot("bag")
	hud._bag.choose("crossbow")
	await shot("bag_weapon")
	for id: String in main.building.items:
		if main.building.items[id].get("group", "") == "charm":
			main.building.inventory[id] = 1
	main.building.inventory_changed.emit()
	hud._bag.show_group("charm")
	await shot("bag_charms")
	hud._bag.show_group("all")
	await shut()


func _friends() -> void:
	rich()
	await befriend()
	main.creatures.gear.append({ "uid": main.creatures.new_uid(), "species": "mossback", "tier": 1, "wear": 62.0 })
	main.creatures.gear.append({ "uid": main.creatures.new_uid(), "species": "skyrill", "tier": 0, "wear": 100.0 })
	hud.open_creature_page(friends[0])
	for id: String in hud._page.PAGES:
		hud._page.show_page(id)
		await shot("friend_" + id)
	for id: String in ["saddles", "bestiary"]:
		hud._page._tab = id
		hud._page.refresh()
		await shot("friends_" + id)
	hud._page._tab = "friends"
	await shut()


func _journal() -> void:
	rich()
	await befriend()
	var p: Node = main.progress
	for fact: String in ["visited spire", "built base", "built workbench", "tamed any", "repaired spire", "journal", "puzzle grove", "restored grove", "visited grove"]:
		p.mark(fact)
	p.note("gathered wood", 20)
	p.note("gathered stone", 20)
	for id: String in ["grove", "quarry", "storm"]:
		main.discovery._sight(id)
	for i in 3:
		main.discovery._read("home", i)
	for id: String in ["foraging", "seeds", "surveying", "kinship", "sparks", "travellers"]:
		p.unlock(id)
	p.knowledge = 80
	var gen := { "id": "sun_collector", "style": "" }
	for def: Dictionary in main.building.parts:
		if def["group"] == "Energy" and def.get("energy", {}).has("makes"):
			gen["id"] = def["id"]
	gen["style"] = main.building.definition(gen["id"])["styles"].keys()[0]
	put(gen["id"], Vector3(9, 0, 10))
	put("lamp", Vector3(10.5, 0, 11))
	await frames(40)
	hud.open_journal("story")
	for page: Array in hud._journal.PAGES:
		if options.has("tab") and options["tab"] != page[0]:
			continue
		hud._journal.show_page(page[0])
		match page[0]:
			"story":
				hud._journal._pages["story"]._chosen = "grove_3"
			"islands":
				hud._journal._pages["islands"]._chosen = "grove"
			"research":
				hud._journal._pages["research"]._chosen = "trail_food"
			"companions":
				hud._journal._pages["companions"]._crew = [friends[0].r.uid, friends[1].r.uid]
		hud._journal.refresh()
		await shot("journal_" + page[0])
		if page[0] == "companions":
			hud._journal._pages["companions"]._part = "posts"
			hud._journal.refresh()
			await shot("journal_outposts")
	await shut()


func put(id: String, at: Vector3) -> Node3D:
	at.y = main.world.ground_height(at.x, at.z)
	var body: Node3D = main.building._put({ "id": id, "style": main.building.definition(id)["styles"].keys()[0], "building": null, "at": Transform3D(Basis(Vector3.UP, 0.3), at), "on": null })
	main.building.built.emit(id, body)
	return body


func _craft() -> void:
	rich()
	await befriend()
	main.building.bench = put("workbench", Vector3(6, 0, 9))
	main.building.bench_used.emit()
	hud._craft.choose("spear")
	await shot("craft")
	hud._craft.show_page(1)
	await shot("craft_saddles")
	hud._craft.show_page(0)
	await shut()
	hud.open_inventory()
	hud.show_tab("craft")
	await shot("craft_away")
	await shut()


func _build() -> void:
	rich()
	hud.open_build_menu()
	await shot("build")
	hud._build.set_style("crystal")
	hud._build.show_part(hud._build._cards.filter(func(card: Control) -> bool: return card.def["id"] == "window")[0])
	await shot("build_crystal")
	hud._build.set_style("wood")
	hud.close_build_menu()
	await frames(12)


func _windows() -> void:
	rich()
	var fire := put("campfire", Vector3(4, 0, 9))
	main.survival.cooking.start(main.survival.cooking.dishes[0], fire)
	main.survival.cooking.open(fire)
	await shot("cook")
	await shut()
	var crate := put("crate", Vector3(7, 0, 9))
	main.storage.put(crate, "wood", 30)
	main.storage.put(crate, "berry", 5)
	main.storage.open(crate)
	await shot("crate")
	await shut()
	hud.open_page("Sleep")
	await create_timer(2.2).timeout
	await shot("sleep", 1)
	await shut()


func _map() -> void:
	main.discovery._sight("grove")
	for title: String in hud._pages:
		if hud._pages[title]["key"] == "map":
			hud.open_page(title)
	await shot("map", 60)
	await shut()
