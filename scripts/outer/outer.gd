extends Node3D
## The outer sky: isles far beyond the ones that drift around home. data/isles has a pool of them, all made in
## advance by tools/world; each home gets a part of the pool at places of its own. Which and where follows from one number,
## the seed of its sky, which is kept in the save. They cannot be pulled home. One flies there, or goes through a gate.
##
## plan() makes the list before the world exists; world.gd then builds them as world_sky_island.gd like the others, so
## creatures, stones, map and hook work there too. `info["outer"]` is true for them.
##
## What makes them an adventure is in scripts/outer: gates.gd (the gates and the journey through them), climate.gd (the air of
## each isle), finds.gd (chests, camps, shrines and lookouts). Numbers for all of it: data/outer.json.

const Save = preload("res://scripts/saves/save_game.gd")
const Land = preload("res://scripts/world/land.gd")
const Gates = preload("res://scripts/outer/gates.gd")
const Climate = preload("res://scripts/outer/climate.gd")
const Finds = preload("res://scripts/outer/finds.gd")

const PATH := "res://data/outer.json"
const FOLDER := "res://data/isles/" ## one file for each isle of the pool
const BEYOND := 600.0 ## metres behind the furthest isle where the sky ends
const CHAPTER := "grove_3" ## the quest that opens the chapter of the outer sky
const FIRST := "far_1" ## its first quest
const COUNTED := ["isles discovered", "isles visited", "isles surveyed", "gates opened", "dungeons cleared"] ## facts of which there are only as many as isles

static var rules: Dictionary = {}

var main: Node
var number := 0 ## the seed of this sky
var gates: Gates
var climate: Climate
var finds: Finds

var _spots := {} # "isle place" -> Vector3
var _saved_at := Vector3.INF # where the player was when this home was saved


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
	read_rules()
	var furthest := 0.0
	for isle in isles():
		furthest = maxf(furthest, Vector2(isle.position.x, isle.position.z).length() + isle.radius)
	if furthest > 0.0:
		main.player.world_edge = maxf(main.player.WORLD_EDGE, furthest + BEYOND)
	gates = Gates.new()
	climate = Climate.new()
	finds = Finds.new()
	for part: Node3D in [gates, climate, finds]:
		part.setup(self)
		add_child(part)
	main.progress.noted.connect(_count)
	# A smaller sky must not leave a quest that nobody can finish.
	for quest: Dictionary in main.progress.quests:
		for goal: Dictionary in quest["goals"]:
			if goal["fact"] in COUNTED:
				goal["need"] = mini(int(goal["need"]), maxi(isles().size(), 1))
			elif goal["fact"] in ["isle treasures", "camps found", "shrines"]:
				goal["need"] = mini(int(goal["need"]), maxi(isles().size(), 1) * (int(rules["treasure"]["least"]) if goal["fact"] == "isle treasures" else 1))
	main.progress.quest_done.connect(func(id: String) -> void:
		if id == CHAPTER and not main.progress.quiet():
			main.progress.message.emit("A new chapter waits in your journal: %s" % main.progress.quest(FIRST)["title"]))


## Counts what quests ask for: isles that one has stood on, those that are surveyed, courts that one has reached,
## and which dungeon was cleared.
func _count(key: String, _amount: float) -> void:
	var id := key.get_slice(" ", 1)
	if key == "dungeon " + id:
		main.progress.note("courts reached")
	elif key == "dungeons cleared":
		var below: String = main.dungeons.isle if main.dungeons else "" # its halls reach out beyond the rim of the isle
		var isle: Node3D = main.discovery.island(below) if below != "" else isle_at(main.player.global_position)
		if isle:
			main.progress.mark("cleared " + isle.info["id"])
	if not (key.begins_with("visited ") or key.begins_with("survey ")) or not main.discovery.places().has(id) or id == "home" or not main.discovery.island(id).outer:
		return
	if key.begins_with("visited "):
		main.progress.note("isles visited")
	elif main.progress.fact(key) >= 100.0 and main.progress.claim("surveyed " + id):
		main.progress.note("isles surveyed")


## The interface is there now.
func join(hud: Node) -> void:
	gates.join(hud)
	finds.join(hud)


func isles() -> Array[Node3D]:
	var list: Array[Node3D] = []
	for island: Node3D in main.world.sky_islands:
		if island.outer:
			list.append(island)
	return list


## The isle under or over which a place of the world lies, null for none. Rooms of a dungeon hang high above theirs.
func isle_at(at: Vector3) -> Node3D:
	for isle in isles():
		var local: Vector3 = isle.to_local(at)
		if Vector2(local.x, local.z).length() < isle.rim(atan2(local.z, local.x)) + 6.0:
			return isle
	return null


# --- Places on an isle ------------------------------------------------------

## Where something stands on an isle, measured on it: "landing", "gate" or "dungeon". A design that lacks one gets a level
## place that always comes out the same.
func spot(isle: Node3D, what: String) -> Vector3:
	var key := "%s %s" % [isle.info["id"], what]
	if not _spots.has(key):
		var at: Vector3 = isle.place(what)
		if not at.is_finite():
			match what:
				"landing":
					at = _level_spot(isle, key, Vector2(0, isle.radius * 0.5), 0.0, isle.radius * 0.32, 8.0)
				"gate":
					var near := spot(isle, "landing")
					at = _level_spot(isle, key, Vector2(near.x, near.z), 26.0, 60.0, 5.0)
				_:
					at = _level_spot(isle, key, Vector2(0, -isle.radius * 0.5), 0.0, isle.radius * 0.35, 8.0)
		_spots[key] = at
	return _spots[key]


## The most level of a few open places.
func _level_spot(isle: Node3D, key: String, around: Vector2, from: float, to: float, wide: float) -> Vector3:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	var best := Vector3.ZERO
	var least := INF
	for i in 24:
		var at: Vector3 = isle.land.open_spot(rng, from, to, around, 0.95)
		var rough := unevenness(isle, at, wide)
		if rough < least:
			least = rough
			best = at
	return best


## How much higher or lower the ground is around a place, in metres.
static func unevenness(isle: Node3D, at: Vector3, wide: float) -> float:
	var most := 0.0
	for i in 12:
		var way := Vector2.from_angle(TAU * i / 12.0) * wide * (1.0 if i % 2 == 0 else 0.6)
		most = maxf(most, absf(isle.height_at(at.x + way.x, at.z + way.y) - at.y))
	return most


## Where one arrives on an isle whose gate still sleeps, looking at the gate.
func landing(isle: Node3D) -> Transform3D:
	var at := spot(isle, "landing")
	var way := spot(isle, "gate") - at
	var turn := Basis(Vector3.UP, atan2(-way.x, -way.z))
	for i in 24:
		var try := isle.to_global(at + Vector3(0, 0.1, 0) + (Vector3(1.4 * sqrt(i), 0, 0)).rotated(Vector3.UP, i * 2.4))
		var foot: Vector3 = main.survival.bed._stand(try, 3.0)
		if foot.is_finite():
			return Transform3D(isle.global_basis.orthonormalized() * turn, foot)
	return Transform3D(isle.global_basis.orthonormalized() * turn, isle.to_global(at + Vector3.UP * 1.5))


## Where one comes to after a fall or a knock-out on an isle: at its open gate, else where one lands. INF = this did not
## happen on an isle, or one has a bed there.
func wake_place() -> Vector3:
	var isle := isle_at(main.player.safe_place())
	if isle == null or not isle.solid:
		return Vector3.INF
	var bed: Node3D = main.survival.bed.chosen
	if bed != null and is_instance_valid(bed) and isle_at(bed.global_position) == isle:
		return Vector3.INF
	var id: String = isle.info["id"]
	return (gates.before(gates.raise(isle)) if gates.is_open(id) else landing(isle)).origin


## Where a goal of the story leads, for the map and the compass: [isle, place on it], [] if nobody can say. It only names isles
## that the player has seen.
func goal(fact: String) -> Array:
	var what := { "isles visited": "landing", "gates opened": "gate", "courts reached": "dungeon", "dungeons cleared": "dungeon", "bosses beaten": "dungeon" }.get(fact, "") as String
	if what == "":
		return []
	var best: Node3D = null
	for isle in isles():
		var id: String = isle.info["id"]
		var done: bool = main.progress.has({ "landing": "visited ", "gate": "gate ", "dungeon": "dungeon " if fact == "courts reached" else "cleared " }[what] + id)
		if not done and main.progress.has("discovered " + id) and (best == null or _way(isle) < _way(best)):
			best = isle
	return [best, spot(best, what)] if best else []


func _way(isle: Node3D) -> float:
	return isle.global_position.distance_to(main.player.global_position)


# --- Looks ------------------------------------------------------------------

## The colour of the light of the ancients on an isle: it follows the climate.
func energy_of(info: Dictionary) -> Color:
	return Color(rules.get("climates", {}).get(info.get("climate", ""), {}).get("energy", "4ff0ff"))


## A line for ancient/looks.gd: the stones have something of the rock around them.
func colours(info: Dictionary) -> Array:
	var rock := Color(info.get("stone", "a8a4b4")).srgb_to_linear()
	var light := maxf(rock.get_luminance(), 0.02)
	var tint := Color(rock.r / light, rock.g / light, rock.b / light)
	tint = Color.WHITE.lerp(tint, 0.30) * Color(1.02, 1.08, 1.05) # the stones of the ancients are a little red by themselves
	var rule: Dictionary = rules.get("climates", {}).get(info.get("climate", ""), {})
	return [tint, energy_of(info), Color(rule.get("moss", "6b782a")), float(rule.get("mossy", 0.5))]


# --- Saving -----------------------------------------------------------------

func save_data() -> Dictionary:
	var rows := []
	for isle in isles():
		rows.append({ "id": isle.info["id"], "at": isle.info["position"], "turn": isle.info["turn"], "dice": isle.info["dice"] })
	return { "seed": number, "isles": rows, "finds": finds.save_data() }


## Before anything of a saved home is put back: whoever or whatever stands on an isle needs its ground at once.
func prepare(data: Dictionary) -> void:
	var places: Array[Vector3] = []
	var player: Variant = Save.to_place(data["player"].get("at")) if data.get("player") is Dictionary else null
	if player != null:
		_saved_at = player.origin
		places.append(player.origin)
	if data.get("building") is Dictionary:
		for row: Variant in Save.list(data["building"].get("buildings")) + Save.list(data["building"].get("things")):
			var at: Variant = Save.to_place(row.get("at")) if row is Dictionary else null
			if at != null:
				places.append(at.origin)
	if data.get("creatures") is Dictionary:
		for row: Variant in Save.list(data["creatures"].get("all")):
			if row is Dictionary and row.get("tamed") == true:
				var at := Save.list(row.get("at"))
				if at.size() >= 3:
					places.append(Vector3(Save.number(at[0], 0.0), Save.number(at[1], 0.0), Save.number(at[2], 0.0)))
		for row: Variant in Save.list(data["creatures"].get("eggs")):
			var at := Save.list(row.get("at")) if row is Dictionary else []
			if at.size() >= 3:
				places.append(Vector3(Save.number(at[0], 0.0), Save.number(at[1], 0.0), Save.number(at[2], 0.0)))
	for at in places:
		var isle := isle_at(at)
		if isle and not isle.solid:
			isle.land.finish()
	for isle in isles():
		if isle.solid:
			gates.raise(isle) # so that nobody is put into the stones, and one can stand on the steps


## The last of all systems.
func load_data(data: Dictionary) -> void:
	finds.load_data(data.get("finds") if data.get("finds") is Dictionary else {})
	gates.find_all()
	# Who was in a dungeon when this home was saved wakes up outside, as its rooms are gone.
	var isle := isle_at(_saved_at) if _saved_at.is_finite() else null
	var player: CharacterBody3D = main.player
	if isle and isle.solid and isle_at(player.global_position) != isle:
		player.global_position = landing(isle).origin if not gates.is_open(isle.info["id"]) else gates.before(gates.raise(isle)).origin
		player.velocity = Vector3.ZERO
		player._previous_position = player.global_position
		player._pivot.snap()
	_saved_at = Vector3.INF
