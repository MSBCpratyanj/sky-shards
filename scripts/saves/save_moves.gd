extends RefCounted
## Version 4 of the saves: the islands became large. Docked ones move from the shore of the small home to the headlands
## of the large one, and everything that was built on them, and everybody who stood there, moves along. In the middle of
## each island the ground is as it was, so houses still stand on it. Called with the raw data of an older save, after
## the world exists and before anything is put back.

const Save = preload("res://scripts/saves/save_game.gd")

## Radius of each island when it was small.
const OLD := { "grove": 11.0, "quarry": 9.5, "marsh": 14.0, "hollow": 14.0, "storm": 15.0 }
const HOME := 23.0 ## what is nearer to the middle belongs to home


static func move(data: Dictionary, world: Node3D, anchor: Node3D) -> void:
	var saved: Dictionary = data["world"] if data.get("world") is Dictionary else {}
	var docked: Dictionary = saved["docked"] if saved.get("docked") is Dictionary else {}
	var shifts := {} # island -> [where it was, how things on it move]
	var free: Array = world.berths().duplicate()
	var waiting := []
	for island: Node3D in world.sky_islands:
		var id: String = island.info["id"]
		var at: Variant = Save.to_place(docked.get(id))
		if at != null and island.land and OLD.has(id):
			waiting.append([island, at])
	# Each takes the free headland nearest to its old place; the best fit first.
	while not waiting.is_empty():
		var best := []
		for entry: Array in waiting:
			for berth: float in free:
				var off := absf(angle_difference(berth, atan2(entry[1].origin.z, entry[1].origin.x)))
				if best.is_empty() or off < best[0]:
					best = [off, entry, berth]
		if best.is_empty():
			break
		waiting.erase(best[1])
		free.erase(best[2])
		var island: Node3D = best[1][0]
		var place: Transform3D = anchor.dock_place(island, best[2])
		shifts[island.info["id"]] = [best[1][1], place * best[1][1].affine_inverse()]
		docked[island.info["id"]] = Save.from_place(place)

	var building: Dictionary = data["building"] if data.get("building") is Dictionary else {}
	for kind: String in ["buildings", "things"]:
		for row: Variant in Save.list(building.get(kind)):
			if row is Dictionary:
				_move(row, "at", shifts)
	if data.get("player") is Dictionary:
		_move(data["player"], "at", shifts)
	if data.get("creatures") is Dictionary and data["creatures"].get("all") is Array:
		var stay := []
		for row: Variant in data["creatures"]["all"]:
			if not row is Dictionary:
				continue
			if row.get("tamed") == true:
				_move(row, "at", shifts)
				_move(row, "home", shifts)
				stay.append(row)
			elif row.get("island", "home") == "home":
				stay.append(row)
			# Wild ones on the other islands come anew: their old places are not where they would stand now.
		data["creatures"]["all"] = stay


static func _move(row: Dictionary, key: String, shifts: Dictionary) -> void:
	var at: Variant = Save.to_place(row.get(key))
	if at == null:
		return
	var flat := Vector2(at.origin.x, at.origin.z)
	if flat.length() < HOME:
		return
	var best := ""
	var least := 1.6 # in radii of the island
	for id: String in shifts:
		var middle: Vector3 = shifts[id][0].origin
		var far := flat.distance_to(Vector2(middle.x, middle.z)) / float(OLD[id])
		if far < least:
			least = far
			best = id
	if best != "":
		row[key] = Save.from_place(shifts[best][1] * at)
