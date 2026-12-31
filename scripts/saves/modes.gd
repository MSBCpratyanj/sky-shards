extends RefCounted
## The game mode of the home that is played: how hard it is. The numbers are in data/modes.json, and whoever needs one asks
## number() at the moment it counts, so a mode can be changed during play. In "standard" every number is 1, which leaves
## the balance of the game as it is. save_game.gd says which mode counts; homes.gd keeps it for each home.
##
##   harm          blows to the player: creatures, guardians, lightning, poison
##   friends_harm  blows of wild creatures to friends and mounts
##   fall_harm     hard landings
##   hunger        how fast one gets hungry; 0 = never
##   effort        stamina for running and swimming
##   loss          what a fall or a knock-out puts into the bag; 0 = nothing
##   guests        hostile creatures that come home at night; 0 = none, 2 = twice as often

const FILE := "res://data/modes.json"
const STANDARD := "standard"

static var current := STANDARD

static var _all := {}


## id -> { name, about, and the numbers }, from easy to hard.
static func all() -> Dictionary:
	if _all.is_empty():
		var read: Variant = JSON.parse_string(FileAccess.get_file_as_string(FILE))
		if read is Dictionary and read.has(STANDARD):
			_all = read
		else:
			push_error("Modes: data/modes.json cannot be read")
			_all = { STANDARD: { "name": "Standard", "about": "" } }
	return _all


static func use(id: String) -> void:
	current = known(id)


## The id, or "standard" for anything that is no mode.
static func known(id: Variant) -> String:
	return id if id is String and all().has(id) else STANDARD


static func number(key: String) -> float:
	return float(all()[current].get(key, 1.0))


static func title(id: String) -> String:
	return all()[known(id)]["name"]
