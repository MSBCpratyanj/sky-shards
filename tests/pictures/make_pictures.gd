extends "res://tests/support/expansion_test.gd"
## Takes the wide pictures of islands, ruins and life in the sky for the pages of the journal and saves them in
## assets/pictures. Run it again when the world has changed, then import.
## tools\run_hidden.ps1 -Limit 200 -GodotArgs "--script res://tests/pictures/make_pictures.gd -- [--only=grove,ruin_grove] [--out=C:/folder]"
## An isle of the outer sky: -- --isles=1,dunes --only=dunes (one at a time)

const Houses = preload("res://tests/support/houses.gd")
const Grid = preload("res://scripts/building/building_grid.gd")
const Record = preload("res://scripts/creatures/record.gd")
const FOLDER := "res://assets/pictures"
const SIZE := Vector2i(1500, 500) # three times as wide as high
const LAND := { # from and to on the island in metres, and the angle
	"home": [Vector3(-9.5, 6.4, 15.0), Vector3(4.8, 5.6, -11.0), 26.0], "grove": [Vector3(-14, 17, 34), Vector3(-60, 6, -32), 36.0],
	"quarry": [Vector3(46, 30, 62), Vector3(-30, 14, -60), 36.0], "marsh": [Vector3(30, 20, 84), Vector3(8, 0, -20), 36.0],
	"hollow": [Vector3(92, 17, 84), Vector3(40, 0, 6), 38.0], "storm": [Vector3(52, 30, 30), Vector3(0, 22, -100), 38.0],
}

const FAR := { # isles of the outer sky, the same; the picture "far" is blossom_gate0 of --try
	"dunes": [Vector3(-16.6, 17.0, -96.5), Vector3(8.0, 12.0, -120.0), 40.0],
	"frost": [Vector3(8.5, 11.0, 63.6), Vector3(-4.0, 6.0, 32.0), 40.0],
	"ember": [Vector3(-22.4, 30.0, -27.4), Vector3(1.0, 25.0, -52.0), 40.0],
	"bones": [Vector3(-12.7, 14.2, -68.7), Vector3(2.0, 9.0, -38.0), 40.0],
	"salt": [Vector3(67.5, 15.4, 138.5), Vector3(42.0, 10.4, 116.0), 40.0],
	"jungle": [Vector3(-23.0, -3.6, -55.9), Vector3(0.0, -8.6, -81.0), 40.0],
	"mushroom": [Vector3(139.6, 26.0, -33.9), Vector3(112.0, 21.0, -14.0), 40.0],
	"coral": [Vector3(93.3, 13.2, 25.7), Vector3(104.0, 8.2, 58.0), 40.0],
	"blossom": [Vector3(-107.9, 9.6, -31.6), Vector3(-74.0, -0.2, -34.0), 40.0],
}

var _wanted := PackedStringArray()


func _run() -> void:
	root.size = SIZE
	options["out"] = options.get("out", ProjectSettings.globalize_path(FOLDER))
	DirAccess.make_dir_recursive_absolute(options["out"])
	if options.has("only"):
		_wanted = options["only"].split(",")
	main.hud.visible = false
	main.gfx.apply_preset("high")
	main.creatures.spawning = false
	for c: Node3D in main.creatures.all.duplicate():
		c.leave()
	main.atmosphere.day_minutes = 0.0
	main.atmosphere.time_of_day = 9.5
	main.sky.hold("clear")
	main.player.process_mode = Node.PROCESS_MODE_DISABLED
	main.player.visible = false
	for one: String in ["sky", "friends", "wreck"]:
		if _any([one]):
			await call("_" + one)
	for id: String in LAND:
		if not _any([id, "ruin_" + id]):
			continue
		var land: Node3D = main.world
		if id != "home":
			land = main.discovery.island(id)
			land.global_transform = main.anchor.dock_place(land, main.world.berths()[2])
			land.dock(true)
			main.progress.mark("restored " + id)
			main.restoration._show_health(id)
		else:
			for fact: String in ["visited spire", "repaired spire", "spire powered"]:
				main.progress.mark(fact)
			await frames(200)
		var spec: Array = LAND[id]
		if _any([id]):
			await _take(id, land.to_global(spec[0]), land.to_global(spec[1]), spec[2])
		if id != "home" and _any(["ruin_" + id]):
			main.progress.mark("puzzle " + id)
			var ruin: Node3D = main.ruins.of(id)
			ruin._open = 0.99
			ruin.refresh()
			await _take("ruin_" + id, ruin.to_global(Vector3(7.5, 5.2, -21.0)), ruin.to_global(Vector3(-0.5, 2.6, 1.0)), 38.0)
		if id != "home": # out of the way of the next one
			land.global_position += Vector3(0, -900, 0)
	for isle: Node3D in main.outer.isles(): # these need --isles=1,<isle>, one at a time
		await _isle(isle)
	if _any(["house"]): # it stands before the spire
		await _house()


## An isle of the outer sky, from the places in FAR; with --try from all its places, to choose one.
func _isle(isle: Node3D) -> void:
	var id: String = isle.info["id"]
	if not _any([id]):
		return
	isle.land.finish()
	if options.has("try"):
		for name_: String in isle.land.meta["places"]:
			var at: Vector3 = isle.place(name_)
			for turn in 2:
				var out := Vector3(at.x, 0, at.z).normalized().rotated(Vector3.UP, 0.5 if turn == 0 else 2.4)
				var from: Vector3 = at + out * 34.0
				from.y = maxf(isle.height_at(from.x, from.z), at.y) + 9.0
				print("INFO %s_%s%d from %s to %s" % [id, name_, turn, from, at])
				await _take("%s_%s%d" % [id, name_, turn], isle.to_global(from), isle.to_global(at + Vector3.UP * 4.0), 40.0)
	elif FAR.has(id):
		await _take(id, isle.to_global(FAR[id][0]), isle.to_global(FAR[id][1]), FAR[id][2])


func _any(names: Array) -> bool:
	return _wanted.is_empty() or names.any(func(n: String) -> bool: return n in _wanted)


func _take(file: String, from: Vector3, to: Vector3, fov: float) -> void:
	main.player.global_position = from.lerp(to, 0.35)
	view(from, to, fov)
	await frames(70)
	var air: Environment = main.atmosphere._env # less haze than in the game: everything is small in these pictures
	var haze := air.fog_density
	air.fog_density *= 0.22
	main.atmosphere.process_mode = Node.PROCESS_MODE_DISABLED
	await frames(8)
	await RenderingServer.frame_post_draw
	air.fog_density = haze
	main.atmosphere.process_mode = Node.PROCESS_MODE_INHERIT
	var picture := root.get_texture().get_image()
	picture.convert(Image.FORMAT_RGB8)
	picture.adjust_bcs(0.96, 1.16, 1.28) # clear also when they are small
	picture.save_jpg(String(options["out"]).path_join(file + ".jpg"), 0.88)
	print("saved ", file, " ", picture.get_size())


## An island that drifts, from the shore of home.
func _sky() -> void:
	await _take("sky", Vector3(-8, 46, -120), Vector3(0, 8, -690), 36.0)


func _friends() -> void:
	var best := Vector3(0, 1, 12)
	var least := INF
	for x in range(-60, 61, 4): # the flattest open ground
		for z in range(16, 90, 4):
			var tall := []
			for way: Vector2 in [Vector2.ZERO, Vector2(7, 0), Vector2(-7, 0), Vector2(4, 4), Vector2(-4, 4), Vector2(0, 8), Vector2(0, 13), Vector2(4, 0), Vector2(-4, 0)]:
				tall.append(float(main.world.ground_height(x + way.x, z + way.y)))
			var at := Vector3(x, tall[0], z)
			if tall.max() - tall.min() < least and main.creatures._room_at(at, 5.0) and main.creatures._room_at(at + Vector3(0, 0, 7), 4.0):
				least = tall.max() - tall.min()
				best = at
	print("INFO friends stand at ", best, " rough ", least)
	var i := 0
	for id: String in ["cloudbison", "bramblekin", "mossback", "prismtail", "skyrill"]:
		var spot := best + Vector3((i - 2) * 3.6, 0, [0.4, 1.8, -0.2, 2.2, 0.6][i])
		spot.y = main.world.ground_height(spot.x, spot.z) + 0.1
		var record: Record = Record.make(id, main.creatures.new_uid(), main.creatures._rng, 5)
		record.tamed = true
		record.task = "stay"
		var c: Node3D = main.creatures._add(record, spot)
		c.rotation.y = PI + [0.5, 0.3, 0.0, -0.3, -0.5][i]
		i += 1
	await frames(30)
	var from := best + Vector3(0.5, 0, 13.0)
	from.y = main.world.ground_height(from.x, from.z) + 2.4
	await _take("friends", from, best + Vector3(0, 1.3, 0), 30.0)


func _wreck() -> void:
	var wrecks: Node3D = main.wrecks
	wrecks.visitor_source = func() -> Dictionary: return {}
	wrecks._remove()
	wrecks.visitor_source = func() -> Dictionary: return { "id": "garden4", "kind": "garden", "seed": 4, "start": 1.0, "end": 1.6, "hours": 11.0, "t": 0.3 }
	for i in 900:
		await process_frame
		if wrecks.phase == wrecks.Phase.BERTHED:
			break
	var wreck: Node3D = wrecks.wreck
	main.player.global_position = wrecks.state["shore"]
	await frames(170)
	var r: float = wreck.radius
	await _take("wreck", wreck.to_global(Vector3(r * 1.7, 6.0, r * 1.5)), wreck.to_global(Vector3(0, 1.0, 0)), 34.0)


func _house() -> void:
	var building: Node3D = main.building
	give({ "wood": 999, "stone": 999, "crystal": 999, "fiber": 99, "hide": 99 })
	var plot: Transform3D = await Houses.clear_plot(building, Vector3(0, 0, 2.1), 3.0)
	await Houses.build(building, plot, "stone", Houses.tower_house())
	await frames(60)
	await _take("house", Vector3(-7.0, plot.origin.y + 4.2, 17.0), Vector3(1.5, plot.origin.y + 3.0, 0.5), 32.0)
