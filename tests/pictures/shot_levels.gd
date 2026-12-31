extends "res://tests/support/expansion_test.gd"
## Pictures of the level: badge, gain, a new level, the Research page, the craft page. -- --out=C:/folder [--only=play|page]

const Gfx = preload("res://scripts/core/gfx.gd")


func _run() -> void:
	var l: Node = main.levels
	var p: Node = main.progress
	var only: String = options.get("only", "")
	main.creatures.spawning = false
	main.atmosphere.time_of_day = 10.0
	main.hud._set_help(false)
	main.player._pivot.rotation = Vector3(-0.2, 0.5, 0)
	l.load_data({ "level": 4, "xp": 215.0, "counts": {} })
	if only != "page":
		await create_timer(5.5).timeout
		await save("badge")
		main.building.harvested.emit("wood", 4, Vector3.ZERO)
		main.building.harvested.emit("fiber", 1, Vector3.ZERO)
		await frames(14)
		await save("gain")
		p.mark("journal")
		p.knowledge = 20
		l.earn("test", 30.0)
		await create_timer(0.45).timeout
		await save("new_level")
		for size: float in [0.7, 1.4]:
			Gfx.instance.set_value("ui_scale", size)
			main.building.select(1)
			l.earn("test", 65.0 if size < 1.0 else 140.0)
			await create_timer(0.7).timeout
			await save("size_%d" % roundi(size * 100.0))
		main.building.select(-1)
		Gfx.instance.set_value("ui_scale", 1.0)
		Gfx.instance.set_value("hud_less", true)
		await create_timer(6.0).timeout
		await save("less")
		Gfx.instance.set_value("hud_less", false)
	if only != "play":
		main.hud._notices.clear()
		p.mark("journal")
		p.knowledge = 0
		l.load_data({ "level": 6, "xp": 400.0, "counts": {} })
		main.hud.open_journal("research")
		await frames(25)
		await save("page_poor")
		for id: String in ["foraging", "seeds", "kinship", "sparks"]:
			p.unlock(id)
		p.knowledge = 45
		await frames(25)
		await save("page_choice")
		main.hud._journal._pages["research"]._choose("cells", true)
		await frames(10)
		await save("page_chosen")
		p.knowledge = 300
		for quest: Dictionary in p.quests:
			p.done[quest["id"]] = true
		main.hud._journal._pages["research"]._choose("glider", true)
		await frames(25)
		await save("page_rich")
		main.hud.close_journal()
		await frames(20)
		main.building.inventory.merge({ "wood": 50, "stone": 50 }, true)
		main.hud._craft_closed = 0
		main.hud.open_craft_menu()
		main.hud._craft.show_page(1)
		await frames(25)
		await save("craft_saddles")
