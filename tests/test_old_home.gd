extends "res://tests/support/expansion_test.gd"
## A home from before the expansion (tests/data/home_v2.json: houses at home and on three docked islands)
## must come back as it was. The islands have grown since: the docked ones lie further out, and what stood on them must
## stand at the same place of the same island (see save_moves.gd). Nothing may be lost.

const HOME := "res://tests/data/home_v2.json"


func start() -> void:
	if main == null:
		var text := FileAccess.get_file_as_string(HOME)
		FileAccess.open(ProjectSettings.globalize_path(Save.folder.path_join("home.json")), FileAccess.WRITE).store_string(text)
	await super.start()


func _run() -> void:
	await wait(60)
	var old: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(HOME))
	var now: Dictionary = JSON.parse_string(JSON.stringify(main.building.save_data()))
	check(old["version"] == 2.0 and main.save_game.VERSION > 2, "the home is of an older version")
	check(now["inventory"] == old["building"]["inventory"] or _covers(now["inventory"], old["building"]["inventory"]), "the belongings are the same")
	check(_parts(now) == _parts(old["building"]) and _parts(now) > 60, "all %d parts are there (%d)" % [_parts(old["building"]), _parts(now)])
	for i in old["building"]["buildings"].size():
		var a: Array = old["building"]["buildings"][i]["at"]
		var b: Array = now["buildings"][i]["at"]
		var was: Transform3D = Save.to_place(a)
		var is_now: Transform3D = Save.to_place(b)
		var on := "home"
		for island: Node3D in main.world.sky_islands:
			var then: Variant = Save.to_place(old["world"]["docked"].get(island.info["id"]))
			if then != null and Vector2(was.origin.x - then.origin.x, was.origin.z - then.origin.z).length() < island.info["radius"] * 1.3 and Vector2(was.origin.x, was.origin.z).length() > 23.0:
				on = island.info["id"]
				was = then.affine_inverse() * was
				is_now = island.global_transform.affine_inverse() * is_now
		check(was.origin.distance_to(is_now.origin) < 0.05 and was.basis.z.distance_to(is_now.basis.z) < 0.01, "house %d stands at its place on %s (%.2f m off)" % [i, on, was.origin.distance_to(is_now.origin)])
		var below: float = main.world.ground_height(is_now.origin.x, is_now.origin.z) if on == "home" else main.discovery.island(on).height_at(is_now.origin.x, is_now.origin.z)
		check(is_now.origin.y > below - 0.6 and is_now.origin.y < below + 3.5, "and on the ground (%.2f m above it)" % (is_now.origin.y - below))
	for island: Node3D in main.world.sky_islands:
		var id: String = island.info["id"]
		var place: Variant = old["world"]["docked"].get(id)
		if place == null:
			continue
		var turn := atan2(island.position.z, island.position.x)
		check(island.docked and island.solid and absf(angle_difference(turn, main.world.berth(turn))) < 0.01, "%s is docked at a headland of the large home" % id)
		for other: Node3D in main.world.sky_islands:
			if other != island and other.docked:
				check(not main.anchor.too_close(island, island.global_transform, other), "%s does not touch %s" % [id, other.info["id"]])
	# The ruins have come to the islands from outside: not into a house and not into each other.
	var space: PhysicsDirectSpaceState3D = main.world.get_world_3d().direct_space_state
	var ball := SphereShape3D.new()
	ball.radius = 0.25
	var inside := 0
	for part: Node3D in main.building.placed_parts():
		inside += 1 if main.ruins.over(part.global_position, 0.0) != null else 0
	check(inside == 0, "no part of a house stands in a ruin (%d)" % inside)
	for one: Node3D in main.ruins.sanctums:
		for other: Node3D in main.ruins.sanctums:
			if one.get_index() < other.get_index():
				var apart := Vector2(one.global_position.x - other.global_position.x, one.global_position.z - other.global_position.z).length()
				check(apart > one.RADIUS + other.RADIUS or absf(one.global_position.y - other.global_position.y) > 12.0, "%s and %s have room (%.0f m)" % [one.id, other.id, apart])
	for one: Node3D in main.ruins.sanctums:
		var flat := Vector2(one.global_position.x, one.global_position.z).length()
		check(flat - one.RADIUS > 24.0, "the ruin of %s is beside home, not over it (%.0f m)" % [one.id, flat])
	var p: Node = main.progress
	check(p.has("docked grove") and p.has("discovered quarry") and p.has("docked any") and p.fact("built any") >= 60, "what was already done counts")
	check(main.player.is_on_floor() and main.player.health > 0.0, "the player stands on the ground")
	print("INFO quests done at once: %d, notices shown: %d" % [p.done.size(), notices.size()])
	var kept := Save.folder.path_join("home_version_2.json")
	check(FileAccess.file_exists(kept) and FileAccess.get_file_as_string(kept) == FileAccess.get_file_as_string(HOME), "the old file is kept as it was")
	# And again as a new home.
	check(main.save_game.save(), "it is saved in the new form")
	await start()
	check(_parts(JSON.parse_string(JSON.stringify(main.building.save_data()))) == _parts(old["building"]), "and is the same after that")
	check(main.progress.has("docked grove"), "with its progress")


func _parts(building: Dictionary) -> int:
	var sum: int = building["things"].size()
	for house: Dictionary in building["buildings"]:
		sum += house["parts"].size()
	return sum


## Rewards may have been added, nothing may be gone.
func _covers(now: Dictionary, old: Dictionary) -> bool:
	return old.keys().all(func(k: String) -> bool: return now.get(k, 0) >= old[k])
