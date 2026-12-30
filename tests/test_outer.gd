extends "res://tests/expansion_test.gd"
## The isles of the outer sky: which ones a home gets, that they stay where they are, and that one can walk on them.
## --only=plan, isle or save

const Outer = preload("res://scripts/outer.gd")


func _run() -> void:
	for part: String in ["plan", "isle", "save"]:
		if options.get("only", part) == part:
			await call("_" + part)


func _plan() -> void:
	var rules := Outer.read_rules()
	var pool: Array = rules["isles"]
	check(not pool.is_empty(), "there are isles in the pool (%d)" % pool.size())
	var one := Outer.plan(5)
	check(str(one) == str(Outer.plan(5)), "the same seed gives the same sky")
	check(str(one) != str(Outer.plan(6)), "another seed gives another sky")
	var worst := INF
	var least := INF
	for sky in 60:
		var list := Outer.plan(sky + 1)
		for i in list.size():
			var a: Array = list[i]["position"]
			least = minf(least, Vector2(a[0], a[2]).length())
			for j in i:
				var b: Array = list[j]["position"]
				worst = minf(worst, Vector2(a[0] - b[0], a[2] - b[2]).length())
	check(least >= 1250.0, "none is near the islands of home (%.0f m)" % least)
	check(worst >= 450.0 or pool.size() < 2, "no two of them touch in 60 skies (%.0f m)" % worst)
	var kept := { "isles": [{ "id": one[0]["id"], "at": [1500, 20, -300], "turn": 1.0, "dice": 7 }, { "id": "nonsense", "at": [1, 2, 3] }, "rubbish", { "id": one[0]["id"], "at": "x" }] }
	var again := Outer.plan(5, [], kept)
	check(again.size() == 1 and again[0]["position"] == [1500.0, 20.0, -300.0] and again[0]["dice"] == 7, "a saved sky stays as it is, and rubbish is left out")
	for isle: Dictionary in pool:
		check(isle.has_all(["id", "biome", "name", "about", "level", "wild", "lives"]), "%s has everything it needs" % isle["id"])


func _isle() -> void:
	check(not main.outer.isles().is_empty(), "the sky of this home has isles")
	for isle: Node3D in main.outer.isles():
		var id: String = isle.info["id"]
		check(isle.land != null and not isle.solid, "%s is there from afar" % id)
		var places: Dictionary = isle.land.meta["places"]
		check(places.has_all(["landing", "gate", "dungeon"]) and places.size() >= 5, "%s has a landing, a gate, a way down and places of its own (%d)" % [id, places.size()])
		check(isle.info.has("boss") and isle.info.has("climate"), "%s has a boss and weather of its own" % id)
		main.player.velocity = Vector3.ZERO
		main.player.global_position = isle.to_global(Vector3(0, isle.height_at(0, 0) + 60.0, 0))
		main.player.set_physics_process(false)
		for i in 900:
			await physics_frame
			if isle.solid:
				break
		check(isle.solid, "%s is completed when one comes near" % id)
		await wait(10)
		main.player.global_position = isle.to_global(Vector3(0, isle.height_at(0, 0) + 1.0, 0))
		main.player.set_physics_process(true)
		await wait(60)
		check(main.player.is_on_floor(), "one can stand on %s" % id)
		check(main.discovery.here == id and main.progress.has("visited " + id), "%s is known now" % id)
		check(main.creatures.all.any(func(c: Node3D) -> bool: return c.r.island == id), "creatures live on %s" % id)
	check(main.progress.fact("islands discovered") == 0.0, "they are not counted with the five islands of the story")


func _save() -> void:
	var before := str(main.outer.save_data())
	check(main.save_game.save(), "saved")
	await start()
	await wait(20)
	check(str(main.outer.save_data()) == before, "the same sky after loading")
