extends "res://tests/expansion_test.gd"
## The isles of the outer sky: which ones a home gets, that they stay where they are, and that one can walk on them.
## --only=plan, files, isle or save

const Outer = preload("res://scripts/outer.gd")
const Biomes = preload("res://scripts/biomes.gd")


func _run() -> void:
	for part: String in ["plan", "files", "isle", "save"]:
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


## What the files of all isles hold, without building them: places, slopes of the ways, and that everything on them exists.
func _files() -> void:
	var taken := {}
	for isle: Dictionary in Outer.read_rules()["isles"]:
		var id: String = isle["id"]
		var path := "res://assets/world/%s.land" % id
		var file := FileAccess.open(path, FileAccess.READ)
		if file == null:
			check(false, "%s has a landscape" % id)
			continue
		check(file.get_length() < 9 * 1024 * 1024, "%s is a small file (%.1f MB)" % [id, file.get_length() / 1048576.0])
		file.seek(4)
		var meta: Dictionary = JSON.parse_string(file.get_buffer(file.get_32()).get_string_from_utf8())
		check(meta["places"].has_all(["landing", "gate", "dungeon"]) and meta["ways"].has_all(["gate", "dungeon"]), "%s has all places and ways" % id)
		var steepest := 0.0
		for name_: String in meta["ways"]:
			var way: Array = meta["ways"][name_]
			for i in way.size() - 1:
				var long := Vector2(way[i + 1][0] - way[i][0], way[i + 1][1] - way[i][1]).length()
				if long > 1.0:
					steepest = maxf(steepest, absf(way[i + 1][2] - way[i][2]) / long)
		check(steepest < tan(deg_to_rad(25.0)), "its ways are not steep (%.0f degrees)" % rad_to_deg(atan(steepest)))
		var kinds: Dictionary = Biomes.kinds(isle["biome"], main.world)
		var plants: Dictionary = Biomes.plants(isle["biome"])
		var unknown: Array = meta["things"].keys().filter(func(kind: String) -> bool: return not kinds.has(kind) and not main.world._kinds.has(kind))
		check(unknown.is_empty(), "all things on it are known %s" % str(unknown))
		var strange := []
		for kind: String in kinds:
			if taken.has(kind) and taken[kind] != isle["biome"]:
				strange.append(kind)
			taken[kind] = isle["biome"]
			var gives: String = kinds[kind][0]
			if gives != "" and not main.building.items.has(gives):
				strange.append(gives)
		check(strange.is_empty() and not plants.is_empty(), "its names are its own, and what it gives is in items.json %s" % str(strange))


func _isle() -> void:
	check(not main.outer.isles().is_empty(), "the sky of this home has isles")
	for isle: Node3D in main.outer.isles():
		var id: String = isle.info["id"]
		check(isle.land != null and not isle.solid, "%s is there from afar" % id)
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
