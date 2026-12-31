extends Node
## What the player has achieved: facts, quests, knowledge, technologies and one-time rewards.
##
## A fact is a counter with a name, such as "built workbench" or "docked grove". Every system
## reports with note() what happened; nothing here asks the game anything per frame. Quests and
## surveys only compare facts with numbers, so they may be finished in any order, and what an
## older save already contains counts from the start (see recognise()).
##
## Data: data/quests.json, data/research.json, data/records.json. docs/STORY_AND_PROGRESSION.md
## lists all facts.

signal message(text: String)
signal notice(kind: String, title: String, text: String) ## a large card: quest, fragment, technology
signal noted(key: String, amount: float) ## a fact has grown
signal changed ## anything that the journal shows
signal quest_done(id: String)
signal learned(tech: String)

const Save = preload("res://scripts/saves/save_game.gd")

const QUESTS_PATH := "res://data/quests.json"
const RESEARCH_PATH := "res://data/research.json"
const RECORDS_PATH := "res://data/records.json"
const ISLANDS: Array[String] = ["grove", "quarry", "marsh", "hollow", "storm"]
const KINDS := ["main", "tutorial", "side", "discovery", "collection", "creature", "building", "restoration", "technology", "event"]

var quests: Array[Dictionary] = []
var research: Array[Dictionary] = []
var records: Array[Dictionary] = []
var categories: Array = []

var facts := {} ## name -> number
var done := {} ## quest id -> true
var techs := {} ## technology id -> true
var claimed := {} ## one-time rewards that were given out
var knowledge := 0
var tracked := "" ## the quest that the tracker shows; "" = the main one

var _quest := {} # id -> definition
var _tech := {}
var _record := {}
var _listeners := {} # fact -> ids of the quests that need it
var _building: Node
var _sources := {} # name -> Callable(key) -> float, see bonus()
var _bonus_cache := {}
var _dirty := false
var _quiet := false # while a save is read


func setup(building: Node) -> void:
	_building = building


func _init() -> void:
	quests = _read(QUESTS_PATH)
	records = _read(RECORDS_PATH)
	var tree: Variant = JSON.parse_string(FileAccess.get_file_as_string(RESEARCH_PATH))
	if tree is Dictionary:
		categories = tree.get("categories", [])
		research.assign(tree.get("techs", []))
	else:
		push_error("Progress: cannot read " + RESEARCH_PATH)
	for quest in quests:
		_quest[quest["id"]] = quest
	for tech in research:
		_tech[tech["id"]] = tech
	for record in records:
		_record[record["id"]] = record
	for quest in quests:
		for goal: Dictionary in quest["goals"]:
			_listeners.get_or_add(goal["fact"], []).append(quest["id"])
	for problem in problems():
		push_error("Progress: " + problem)


static func _read(path: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if data is Array:
		result.assign(data)
	else:
		push_error("Progress: cannot read " + path)
	return result


## Mistakes in the data files, as sentences.
func problems() -> PackedStringArray:
	var list := PackedStringArray()
	for quest in quests:
		if not quest.get("kind", "") in KINDS:
			list.append("quest %s has an unknown kind" % quest["id"])
		if quest.get("goals", []).is_empty():
			list.append("quest %s has no goals" % quest["id"])
		for need: String in quest.get("needs", []):
			if not _quest.has(need):
				list.append("quest %s needs %s, which does not exist" % [quest["id"], need])
		if quest.get("reward", {}).has("record") and not _record.has(quest["reward"]["record"]):
			list.append("quest %s gives an unknown record" % quest["id"])
	for tech in research:
		for need: String in tech.get("needs", []):
			if not _tech.has(need):
				list.append("technology %s needs %s, which does not exist" % [tech["id"], need])
		if tech.has("quest") and not _quest.has(tech["quest"]):
			list.append("technology %s waits for an unknown quest" % tech["id"])
		if not categories.any(func(c: Dictionary) -> bool: return c["id"] == tech["category"]):
			list.append("technology %s has an unknown category" % tech["id"])
		var seen := {}
		if _circular(tech["id"], seen):
			list.append("technology %s needs itself" % tech["id"])
	return list


func _circular(id: String, seen: Dictionary) -> bool:
	if seen.has(id):
		return true
	seen[id] = true
	for need: String in _tech.get(id, {}).get("needs", []):
		if _circular(need, seen):
			return true
	seen.erase(id)
	return false


func _process(_delta: float) -> void:
	if _dirty:
		_dirty = false
		changed.emit()


# --- Facts ------------------------------------------------------------------

## Something happened. `most` limits the counter, so facts that can only be true are 1.
func note(key: String, amount := 1.0, most := 1e9) -> void:
	var before := fact(key)
	var after := minf(before + amount, most)
	if after <= before:
		return
	facts[key] = after
	noted.emit(key, after - before)
	_dirty = true
	if _listeners.has(key) and not _quiet:
		_check()


## Something is true from now on. Returns whether it is new.
func mark(key: String) -> bool:
	if fact(key) >= 1.0:
		return false
	note(key, 1.0, 1.0)
	return true


## For numbers that are measured and not counted, such as a survey in percent. Never goes down.
func reach(key: String, value: float) -> void:
	if value > fact(key):
		note(key, value - fact(key))


## Whether a save is being read, so that nothing of what is noted happens now.
func quiet() -> bool:
	return _quiet


func fact(key: String) -> float:
	return float(facts.get(key, 0.0))


func has(key: String) -> bool:
	return fact(key) >= 1.0


## Gives something only once, whatever happens to the save or the place it comes from.
func claim(key: String) -> bool:
	if claimed.has(key):
		return false
	claimed[key] = true
	_dirty = true
	return true


func fragments() -> int:
	return ISLANDS.filter(func(id: String) -> bool: return has("fragment " + id)).size()


func learn(amount: int, why := "") -> void:
	if amount <= 0:
		return
	knowledge += amount
	note("knowledge", amount)
	if why != "" and not _quiet:
		message.emit("+%d knowledge: %s" % [amount, why])
	_dirty = true


## Knowledge that a thing gives the first time only.
func learn_once(key: String, amount: int, why := "") -> void:
	if claim("knowledge " + key):
		learn(amount, why)


# --- Quests -----------------------------------------------------------------

func quest(id: String) -> Dictionary:
	return _quest.get(id, {})


func open(id: String) -> bool:
	return not done.has(id) and _quest[id].get("needs", []).all(func(need: String) -> bool: return done.has(need))


func active() -> Array[Dictionary]:
	return quests.filter(func(q: Dictionary) -> bool: return open(q["id"]))


## The quest beside the picture: the chosen one, or the next step of the story.
func shown() -> Dictionary:
	if tracked != "" and _quest.has(tracked) and open(tracked):
		return _quest[tracked]
	for quest in quests:
		if quest["kind"] == "main" and open(quest["id"]):
			return quest
	return {}


func goal_met(goal: Dictionary) -> bool:
	return fact(goal["fact"]) >= float(goal.get("need", 1))


func quest_met(id: String) -> bool:
	return _quest[id]["goals"].all(func(goal: Dictionary) -> bool: return goal.get("optional", false) or goal_met(goal))


## Finishes everything that is complete. One quest can open the next, which may be complete too.
func _check() -> void:
	var again := true
	while again:
		again = false
		for quest in quests:
			if open(quest["id"]) and quest_met(quest["id"]):
				_finish(quest)
				again = true


func _finish(quest: Dictionary) -> void:
	var id: String = quest["id"]
	done[id] = true
	if tracked == id:
		tracked = ""
	_dirty = true
	if claim("quest " + id):
		var reward: Dictionary = quest.get("reward", {})
		learn(int(reward.get("knowledge", 0)))
		for thing: String in reward.get("items", {}):
			give(thing, int(reward["items"][thing]))
		if reward.has("tech"):
			unlock(reward["tech"], true)
		if reward.has("record"):
			find_record(reward["record"])
		if reward.has("fact"):
			mark(reward["fact"])
	quest_done.emit(id)
	if not _quiet:
		notice.emit("quest", quest["title"], quest.get("after", reward_text(quest)))


static func reward_text(quest: Dictionary) -> String:
	var parts := PackedStringArray()
	var reward: Dictionary = quest.get("reward", {})
	if reward.has("knowledge"):
		parts.append("%d knowledge" % int(reward["knowledge"]))
	for thing: String in reward.get("items", {}):
		parts.append("%d %s" % [int(reward["items"][thing]), thing.replace("_", " ")])
	return ", ".join(parts)


func track(id: String) -> void:
	tracked = "" if tracked == id else id
	_dirty = true


## Puts something into the inventory.
func give(thing: String, amount: int) -> void:
	if _building and amount > 0:
		_building.inventory[thing] = int(_building.inventory.get(thing, 0)) + amount
		_building.inventory_changed.emit()


func have(price: Dictionary) -> String:
	for thing: String in price:
		if int(_building.inventory.get(thing, 0)) < int(price[thing]):
			return thing
	return ""


func pay(price: Dictionary) -> bool:
	if have(price) != "":
		return false
	for thing: String in price:
		_building.inventory[thing] -= int(price[thing])
	_building.inventory_changed.emit()
	return true


static func price_text(price: Dictionary) -> String:
	var texts := PackedStringArray()
	for thing: String in price:
		texts.append("%d %s" % [int(price[thing]), thing.replace("_", " ")])
	return ", ".join(texts)


# --- Records ----------------------------------------------------------------

func record(id: String) -> Dictionary:
	return _record.get(id, {})


## A recording, journal or crystal memory is found. Finding it again does nothing.
func find_record(id: String) -> bool:
	if not _record.has(id) or not mark("record " + id):
		return false
	note("records")
	learn_once("record " + id, int(_record[id].get("knowledge", 4)))
	if not _quiet:
		notice.emit("record", _record[id]["title"], _record[id]["text"])
	return true


# --- Technologies -----------------------------------------------------------

func tech(id: String) -> Dictionary:
	return _tech.get(id, {})


func knows(id: String) -> bool:
	return id == "" or techs.has(id)


## Why a technology cannot be researched now, or "".
func tech_problem(id: String) -> String:
	if techs.has(id):
		return "Already known"
	var tech: Dictionary = _tech.get(id, {})
	if tech.is_empty():
		return "Unknown"
	for need: String in tech.get("needs", []):
		if not techs.has(need):
			return "Needs %s first" % _tech[need]["name"]
	if tech.has("quest") and not done.has(tech["quest"]):
		return "Story: finish \"%s\"" % _quest[tech["quest"]]["title"]
	if knowledge < int(tech["cost"]):
		return "Needs %d knowledge, you have %d" % [int(tech["cost"]), knowledge]
	var short := have(tech.get("price", {}))
	if short != "":
		return "Not enough " + short
	return ""


## What can be unlocked at this moment, the cheapest first.
func within_reach() -> Array[Dictionary]:
	var list: Array[Dictionary] = research.filter(func(tech: Dictionary) -> bool: return tech_problem(tech["id"]) == "")
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["cost"]) < int(b["cost"]))
	return list


## The cheapest technology for which only knowledge is missing, or {}.
func nearly_within_reach() -> Dictionary:
	var best := {}
	for tech in research:
		if tech_problem(tech["id"]).begins_with("Needs %d knowledge" % int(tech["cost"])) and (best.is_empty() or int(tech["cost"]) < int(best["cost"])):
			best = tech
	return best


func buy(id: String) -> bool:
	if tech_problem(id) != "":
		return false
	pay(_tech[id].get("price", {}))
	knowledge -= int(_tech[id]["cost"])
	return unlock(id)


func unlock(id: String, quietly := false) -> bool:
	if techs.has(id) or not _tech.has(id):
		return false
	techs[id] = true
	_bonus_cache.clear()
	_dirty = true
	learned.emit(id)
	note("techs")
	mark("tech " + id)
	if not _quiet and not quietly:
		notice.emit("tech", _tech[id]["name"], _tech[id]["about"])
	return true


# --- Bonuses ----------------------------------------------------------------

## The sum of what technologies, resonance and other sources add to a value, as a share: 0.2 = a
## fifth more. Kept until something changes, so it can be asked often. Keys are in the docs.
func bonus(key: String) -> float:
	if not _bonus_cache.has(key):
		var sum := 0.0
		for id: String in techs:
			sum += float(_tech.get(id, {}).get("gives", {}).get(key, 0.0))
		for name: String in _sources:
			sum += float(_sources[name].call(key))
		_bonus_cache[key] = sum
	return _bonus_cache[key]


func add_source(name: String, source: Callable) -> void:
	_sources[name] = source


func forget_bonuses() -> void:
	_bonus_cache.clear()


# --- Saving -----------------------------------------------------------------

func save_data() -> Dictionary:
	return { "facts": facts, "done": done.keys(), "techs": techs.keys(), "claimed": claimed.keys(), "knowledge": knowledge, "tracked": tracked }


func load_data(data: Dictionary) -> void:
	_quiet = true
	facts = {}
	if data.get("facts") is Dictionary:
		for key: Variant in data["facts"]:
			var value := Save.number(data["facts"][key], 0.0)
			if key is String and value > 0.0:
				facts[key] = minf(value, 1e9)
	for entry: Array in [["done", done, _quest], ["techs", techs, _tech], ["claimed", claimed, null]]:
		entry[1].clear()
		for id: Variant in Save.list(data.get(entry[0])):
			if id is String and (entry[2] == null or entry[2].has(id)):
				entry[1][id] = true
	knowledge = clampi(int(Save.number(data.get("knowledge"), 0)), 0, 1 << 30)
	tracked = data["tracked"] if data.get("tracked") is String else ""
	_bonus_cache.clear()
	_check()
	_quiet = false
	_dirty = true


## What a home from before the expansion already shows: its islands, buildings and friends count.
func recognise(world: Node, building: Node, creatures: Node) -> int:
	_quiet = true
	var before := done.size()
	mark("discovered home")
	for island: Node3D in world.sky_islands:
		if island.docked:
			for word: String in ["discovered", "docked", "connected"]:
				mark("%s %s" % [word, island.info["id"]])
			note("docked any")
	for part: Node3D in building.placed_parts():
		note("built " + part.get_meta("part"))
		note("built any")
		if building.definition(part.get_meta("part"))["slot"] == "base":
			note("built base")
	for species: String in creatures.seen:
		mark("seen " + species)
		note("species seen")
		if int(creatures.seen[species]["tamed"]) > 0:
			note("tamed " + species, int(creatures.seen[species]["tamed"]))
			note("tamed any", int(creatures.seen[species]["tamed"]))
			note("species tamed")
		if creatures.seen[species]["ridden"]:
			mark("rode " + species)
			note("species ridden")
	for friend: Node3D in creatures.friends():
		if not has("tamed " + friend.r.species):
			note("tamed " + friend.r.species)
			note("tamed any")
			note("species tamed")
	for thing: String in building.inventory:
		if int(building.inventory[thing]) > 0:
			note("gathered " + thing, int(building.inventory[thing]))
			note("gathered any", int(building.inventory[thing]))
	_check()
	_quiet = false
	_dirty = true
	return done.size() - before
