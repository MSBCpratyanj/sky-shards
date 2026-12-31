extends "res://tests/support/creature_test.gd"
## Pictures of the card at the crosshair and of the page of a friend (K).
## tools\run_hidden.ps1 -GodotArgs "--script res://tests/pictures/shot_friend_page.gd -- --out=C:/folder"
## --size=1024x576, --ui=1.4 (size of the display), --only=mossback,wyrmcoil (page with these), --show=cards,page,speed

const Gfx = preload("res://scripts/core/gfx.gd")

var out := ""


func prepare() -> void:
	if options.has("size"):
		var size: PackedStringArray = options["size"].split("x")
		root.size = Vector2i(int(size[0]), int(size[1]))


func _run() -> void:
	out = options.get("out", "")
	DirAccess.make_dir_recursive_absolute(out)
	var kind: String = only[0] if not only.is_empty() else "mossback"
	rich()
	main.atmosphere.time_of_day = 10.0
	Gfx.instance.set_value("ui_scale", float(options.get("ui", "1.0")))
	creatures.rider = { "level": 6, "xp": 70.0 }
	for id: String in Species.order().slice(0, 20):
		creatures.seen[id] = { "tamed": 1, "beaten": 0, "ridden": true }
	main.hud._set_help(false)
	var at := open_place(4.0)
	place(at + Vector3(0, 0.1, 4.2))
	var parts: String = options.get("show", "cards,page")
	if "cards" in parts:
		await _cards(at, kind)
	if "page" in parts:
		await _pages(at, kind)
	if "speed" in parts:
		await _speed(at, kind)
	quit(0)


func _cards(at: Vector3, kind: String) -> void:
	var wild: Creature = creatures.add_wild("mossback", "home", at, 3)
	wild._until = 1e9
	await _shoot(wild.middle(), "card_wild")
	wild.r.progress = 45.0
	wild.r.effect = 70.0
	wild.taming.charm = 1.0
	await _shoot(wild.middle(), "card_wild_ready")
	clear()
	var foe: Creature = creatures.add_wild("riftclaw", "home", at, 5)
	foe.afflict("stun", 60.0)
	await _shoot(foe.middle(), "card_hostile")
	foe.status.clear()
	foe.taming.open(30.0)
	foe.r.progress = 25.0
	await _shoot(foe.middle(), "card_dazed")
	clear()
	var c := friend(kind, at)
	c.r.name = "Rosa"
	c.r.points = 2
	await _shoot(c.middle(), "card_no_saddle")
	saddle_up(c, 1)
	await _shoot(c.middle(), "card_tame")
	building.select(1)
	await _shoot(c.middle(), "card_building")
	building.select(-1)
	c.r.hunger = 12.0
	await _shoot(c.middle(), "card_hungry")
	clear()
	var young := friend(kind, at, 0.2)
	young.r.name = "Pip"
	place(at + Vector3(0, 0.1, 2.4))
	await _shoot(young.middle() + Vector3(-0.35, 0, 0), "card_baby") # the camera looks over a shoulder
	clear()
	place(at + Vector3(0, 0.1, 4.2))


func _pages(at: Vector3, kind: String) -> void:
	var c := friend(kind, at)
	c.r.name = "Rosa"
	c.r.points = 2
	c.r.mutation = "golden"
	c.r.female = true
	c.r.parents = ["Fern", "Boulder"]
	c.r.xp = 70.0
	c.r.trust = 80.0
	c.r.loyalty = 65.0
	saddle_up(c, 1)
	creatures.wear(c, "bags", true)
	creatures.stow(c, "wood", 24)
	creatures.stow(c, "berry", 8)
	for i in 6:
		friend([kind, "petalfin", "riftclaw", "tempest_kite", "thornmaw", "skyrill"][i], at + Vector3(4 + i, 0, 1), 1.0 if i != 5 else 0.2)
	creatures.all[1].r.female = false
	await wait(30)
	var begin := Time.get_ticks_usec()
	main.hud.open_creature_page(c)
	print("INFO opening takes %.1f ms" % ((Time.get_ticks_usec() - begin) / 1000.0))
	var page: Control = main.hud._page
	if not "PAGES" in page:
		await _shoot(at, "page_friends")
		return
	for tab: String in page.PAGES:
		page.show_page(tab)
		await _shoot(at, "page_" + tab)
	for id in only:
		page.open(friend(id, at + Vector3(-6, 0, 0)))
		page.show_page("stats")
		await _shoot(at, "friend_" + id)
	page.open(creatures.all[6])
	await _shoot(at, "page_baby")
	for tab: String in ["saddles", "bestiary"]:
		page._tab = tab
		if tab == "saddles":
			for id: String in ["skyrill", "riftclaw", "mossback"]:
				creatures.craft_saddle(id)
		page.refresh()
		await _shoot(at, "page_" + tab)
	main.hud.close_creature_page()
	await wait(20)
	creatures.ride(c)
	await wait(60)
	await _shoot(at + Vector3(0, 1, -12), "mount")
	main.hud.open_creature_page(c)
	await _shoot(at, "page_ridden")


## What the page costs: milliseconds of a frame before, with it and after.
func _speed(at: Vector3, kind: String) -> void:
	var c := friend(kind, at)
	look_at_point(c.middle())
	await _settle(90)
	print("INFO without the page: %s" % await _frame_time())
	main.hud.open_creature_page(c)
	await _settle(40)
	print("INFO with the page: %s" % await _frame_time())
	main.hud.close_creature_page()
	await _settle(40)
	print("INFO closed again: %s" % await _frame_time())


func _frame_time() -> String:
	var begin := Time.get_ticks_usec()
	await _settle(120)
	return "%.1f ms" % ((Time.get_ticks_usec() - begin) / 120000.0)


func _settle(frames: int) -> void:
	for i in frames:
		await process_frame


func _shoot(at: Vector3, file: String) -> void:
	look_at_point(at)
	await _settle(32)
	if root.get_texture().get_image().save_png(out.path_join(file + ".png")) != OK:
		check(false, "%s cannot be saved in %s" % [file, out])
	print("saved ", file)
