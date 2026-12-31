extends "res://tests/support/expansion_test.gd"
## An older home is opened by this version, travels to an isle of the outer sky, is saved and opened again.
## It only reads the given file and works with a copy in the folder of the test:
## -- --isles=1,dunes [--home=C:/folder/home.json]
## Without --home it is home_8fce8b2.json, made with the version that was in play/ before the outer sky.


func _run() -> void:
	var text := FileAccess.get_file_as_string(options.get("home", "res://tests/data/home_8fce8b2.json"))
	var old: Dictionary = JSON.parse_string(text) if text != "" else {}
	check(not old.is_empty(), "there is an older home, version %s" % str(old.get("version", "?")))
	if old.is_empty():
		return
	main.queue_free()
	main = null
	await wait(3)
	for file in DirAccess.get_files_at(Save.folder):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.folder.path_join(file)))
	var copy := FileAccess.open(Save.folder.path_join("home.json"), FileAccess.WRITE)
	copy.store_string(text)
	copy.close()
	await start()
	main.creatures.spawning = false
	await wait(200)
	_same(old, "after opening")
	check(main.player.health > 0.0 and main.player.global_position.y > -26.0, "the player stands at %s" % str(main.player.global_position.round()))
	if int(old["version"]) < Save.VERSION:
		check(FileAccess.file_exists(Save.folder.path_join("home_version_%d.json" % int(old["version"]))), "the old file is kept")
	check(not main.outer.isles().is_empty(), "it has isles of the outer sky now")
	var isle: Node3D = main.outer.isles()[0]
	var id: String = isle.info["id"]
	main.outer.gates.wake(id)
	check(main.outer.gates.travel(id), "a gate leads to %s" % id)
	for i in 1500:
		await physics_frame
		if not main.outer.gates.travelling:
			break
	await wait(120)
	check(main.outer.isle_at(main.player.global_position) == isle, "the player is there")
	_same(old, "on the isle")
	check(main.save_game.save(), "it is saved")
	await start()
	main.creatures.spawning = false
	await wait(200)
	check(main.outer.isle_at(main.player.global_position) != null and main.outer.gates.is_open(id), "opened again: still there, the gate is awake")
	_same(old, "after opening again")
	var kept: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Save.folder.path_join("home.json")))
	check(int(kept["version"]) == Save.VERSION, "the file has version %d" % int(kept["version"]))


func _same(old: Dictionary, moment: String) -> void:
	var lost := []
	for thing: String in old["building"]["inventory"]:
		if int(main.building.inventory.get(thing, 0)) < int(old["building"]["inventory"][thing]):
			lost.append("%s %d of %d" % [thing, int(main.building.inventory.get(thing, 0)), int(old["building"]["inventory"][thing])])
	var friends := 0
	for one: Dictionary in old["creatures"]["all"]:
		if one.get("tamed", false):
			friends += 1
			if not main.creatures.all.any(func(c: Node3D) -> bool: return c.r.tamed and str(c.r.uid) == str(one["uid"])):
				lost.append("friend %s" % one.get("species", "?"))
	var houses: int = old["building"].get("buildings", []).size()
	if main.building.buildings.size() < houses:
		lost.append("%d of %d buildings" % [main.building.buildings.size(), houses])
	for id: String in old["world"].get("docked", {}):
		if not main.discovery.island(id).docked:
			lost.append("the anchored island " + id)
	if main.progress.knowledge < int(old.get("progress", {}).get("knowledge", 0)):
		lost.append("knowledge")
	check(lost.is_empty(), "%s: %d kinds of things, %d friends, %d buildings and %d anchored islands are there %s" % [moment, old["building"]["inventory"].size(), friends, houses, old["world"].get("docked", {}).size(), str(lost)])
