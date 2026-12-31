extends "res://tests/support/creature_test.gd"
## Pictures of everything the interface shows about creatures. -- --out=C:/folder

var out := ""


func _run() -> void:
	out = options.get("out", "")
	rich()
	main.atmosphere.time_of_day = 10.0
	creatures.rider = { "level": 6, "xp": 70.0 }
	for id: String in Species.order().slice(0, 20):
		creatures.seen[id] = { "tamed": 1, "beaten": 0, "ridden": true }
	var at := open_place(4.0)
	place(at + Vector3(0, 0.1, 4.2))
	var wild: Creature = creatures.add_wild("mossback", "home", at, 3)
	wild._until = 1e9
	wild.r.progress = 45.0
	await _shoot(wild.middle(), "card_wild")
	clear()
	var foe: Creature = creatures.add_wild("riftclaw", "home", at, 3)
	foe.taming.open(30.0)
	foe.r.progress = 25.0
	await _shoot(foe.middle(), "card_dazed")
	clear()
	var c := friend("mossback", at)
	c.r.name = "Rosa"
	c.r.points = 2
	saddle_up(c, 1)
	creatures.wear(c, "bags", true)
	creatures.stow(c, "wood", 24)
	for i in 6:
		friend(["skyrill", "petalfin", "riftclaw", "tempest_kite", "thornmaw", "skyrill"][i], at + Vector3(4 + i, 0, 1), 1.0 if i != 5 else 0.2)
	await _shoot(c.middle(), "card_tame")
	main.hud.open_creature_page(c)
	await _shoot(c.middle(), "page_friends")
	for tab: String in ["saddles", "bestiary"]:
		main.hud._page._tab = tab
		if tab == "saddles":
			for id: String in ["skyrill", "riftclaw", "mossback"]:
				creatures.craft_saddle(id)
		main.hud._page.refresh()
		await _shoot(c.middle(), "page_" + tab)
	main.hud.close_creature_page()
	await wait(30)
	main.hud.open_craft_menu()
	await _shoot(c.middle(), "craft_things")
	main.hud._craft.show_page(1)
	await _shoot(c.middle(), "craft_saddles")
	main.hud.close_craft_menu()
	await wait(20)
	creatures.ride(c)
	await wait(60)
	await _shoot(at + Vector3(0, 1, -12), "mount")
	main.hud.open_menu()
	main.hud._menu._show_page("controls", false)
	await _shoot(at, "keys")
	quit(0)


func _shoot(at: Vector3, file: String) -> void:
	look_at_point(at)
	for i in 28:
		await process_frame
	root.get_texture().get_image().save_png(out.path_join(file + ".png"))
