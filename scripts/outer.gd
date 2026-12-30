extends Node3D
## The outer sky: isles far beyond the ones that drift around home. data/isles has a pool of them, all made in
## advance by tools/world; each home gets a part of the pool at places of its own. Which and where follows from one number,
## the seed of its sky, which is kept in the save. They cannot be pulled home. One flies there, or goes through a gate.
##
## plan() makes the list before the world exists; world.gd then builds them as world_sky_island.gd like the others, so
## creatures, stones, map and hook work there too. `info["outer"]` is true for them.

const Save = preload("res://scripts/save_game.gd")
const Land = preload("res://scripts/land.gd")

const PATH := "res://data/outer.json"
const FOLDER := "res://data/isles/" ## one file for each isle of the pool

static var rules: Dictionary = {}

var main: Node
var number := 0 ## the seed of this sky


static func read_rules() -> Dictionary:
	if rules.is_empty():
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if data is Dictionary:
			rules = data
		else:
			push_error("Outer: cannot read " + PATH)
			rules = {}
		rules["isles"] = []
		var files := Array(DirAccess.get_files_at(FOLDER))
		files.sort()
		for file: String in files:
			var isle: Variant = JSON.parse_string(FileAccess.get_file_as_string(FOLDER + file)) if file.ends_with(".json") else null
			if isle is Dictionary and isle.get("id") == file.get_basename():
				rules["isles"].append(isle)
			elif file.ends_with(".json"):
				push_error("Outer: cannot read " + FOLDER + file)
	return rules


## The isles of a sky with their places: those that the save knows, or new ones that follow from the seed. `only`: these and
## no others, for tests and pictures.
static func plan(sky_seed: int, only: PackedStringArray = [], saved: Dictionary = {}) -> Array[Dictionary]:
	var data := read_rules()
	var known := _saved_plan(data, saved)
	if not known.is_empty():
		return known
	var rng := RandomNumberGenerator.new()
	rng.seed = sky_seed * 7919 + 17
	var pool: Array = data["isles"].filter(func(isle: Dictionary) -> bool: return Land.exists(isle["id"]) and (only.is_empty() or only.has(isle["id"])))
	# One isle of each biome comes first, then others, so that no sky is like the next and none is dull.
	var picked: Array = []
	var later: Array = []
	var seen := {}
	while not pool.is_empty():
		var isle: Dictionary = pool.pop_at(rng.randi_range(0, pool.size() - 1))
		(later if seen.has(isle["biome"]) else picked).append(isle)
		seen[isle["biome"]] = true
	picked.append_array(later)
	picked.resize(mini(picked.size(), int(data.get("count", 8))))
	var list: Array[Dictionary] = []
	var turn := rng.randf() * TAU
	for i in picked.size():
		var info: Dictionary = (picked[i] as Dictionary).duplicate(true)
		# The easy ones lie nearer. Each has its own slice of the sky, so they never touch.
		var hard := clampf((float(info["level"][0]) - 6.0) / 14.0, 0.0, 1.0)
		var angle := turn + TAU * (i + rng.randf_range(-0.22, 0.22)) / picked.size()
		var far := lerpf(float(data["near"]), float(data["far"]), clampf(hard * 0.8 + rng.randf() * 0.35, 0.0, 1.0))
		var at: Array = [roundf(cos(angle) * far), roundf(rng.randf_range(float(data["low"]), float(data["high"]))), roundf(sin(angle) * far)]
		_place(info, at, snappedf(rng.randf() * TAU, 0.0001), rng.randi() & 0xffffff)
		list.append(info)
	return list


## `dice` is for what differs from sky to sky on this isle: rooms, boss, treasure.
static func _place(info: Dictionary, at: Array, turn: float, dice: int) -> void:
	info.merge({ "position": at, "turn": turn, "dice": dice, "outer": true }, true)
	info.merge({ "seed": hash(info["id"]) & 0xffff, "radius": 150.0, "depth": 60.0, "hills": 2.0, "price": {}, "grows": {}, "plants": 0 })


## The isles as they were when this home was saved, so that new ones in the pool never move them.
static func _saved_plan(data: Dictionary, saved: Dictionary) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	var seen := {}
	for row: Variant in Save.list(saved.get("isles")):
		if not row is Dictionary or seen.has(row.get("id")):
			continue
		for isle: Dictionary in data["isles"]:
			var at := Save.list(row.get("at"))
			if isle["id"] != row.get("id") or at.size() != 3 or not Land.exists(isle["id"]):
				continue
			var place := Vector3(Save.number(at[0], 0.0), Save.number(at[1], 0.0), Save.number(at[2], 0.0))
			if Vector2(place.x, place.z).length() < 1000.0 or place.length() > 6000.0:
				continue
			var info := isle.duplicate(true)
			_place(info, [place.x, place.y, place.z], Save.number(row.get("turn"), 0.0), int(Save.number(row.get("dice"), 1.0)))
			seen[isle["id"]] = true
			list.append(info)
	return list


## The seed for a home: from its save, or a new one. A home from before the outer sky always gets the same.
static func seed_of(data: Dictionary, home: String) -> int:
	var kept: Dictionary = data["outer"] if data.get("outer") is Dictionary else {}
	var value := int(Save.number(kept.get("seed"), 0.0))
	if value > 0:
		return value
	if data.is_empty():
		return randi_range(1, 999999)
	var player: Dictionary = data["home"] if data.get("home") is Dictionary else {}
	return 1 + absi(hash("%s %s" % [home, player.get("name", "")])) % 999998


func setup(game: Node) -> void:
	main = game


func isles() -> Array[Node3D]:
	var list: Array[Node3D] = []
	for island: Node3D in main.world.sky_islands:
		if island.outer:
			list.append(island)
	return list


# --- Saving -----------------------------------------------------------------

func save_data() -> Dictionary:
	var rows := []
	for isle in isles():
		rows.append({ "id": isle.info["id"], "at": isle.info["position"], "turn": isle.info["turn"], "dice": isle.info["dice"] })
	return { "seed": number, "isles": rows }


func load_data(_data: Dictionary) -> void:
	pass
