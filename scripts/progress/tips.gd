extends Node3D
## Short hints for the player: each is shown once in this home, at the moment when it is of use, one at a time and never in a
## fight. All of them, and the guides of the page Tips of the journal, are in data/tips.json; docs/TIPS.md lists the conditions.
##
## Other systems can use it without changing it: count a fact with progress.note(), add a number with
## `main.tips.values["boss_awake"] = func() -> float: ...`, tell that something happened with `main.tips.happened("...")`,
## or show a tip at once with `main.tips.tell(id)`.

signal shown(id: String)

const Save = preload("res://scripts/saves/save_game.gd")
const Keys = preload("res://scripts/core/keys.gd")
const Gfx = preload("res://scripts/core/gfx.gd")
const Controls = preload("res://scripts/core/controls.gd")
const Creature = preload("res://scripts/creatures/creature.gd")
const Card = preload("res://scripts/ui/hud_tip.gd")

const FILE := "res://data/tips.json"
const STEP := 0.5
const WORDS := { "break_block": "left mouse button", "place_block": "right mouse button" }

var main: Node
var rules := {}
var tips: Array = [] ## as in the file
var guides: Array = []
var seen := {} ## tip id -> true
var values := {} ## name -> Callable() -> float, for the condition "value"; more can be added
var quiet := not Controls.may_capture() ## nothing comes by itself, for tests and pictures
var card: Card

var _tip := {} # id -> tip
var _counts := {} # what nobody else counts: "eaten", "hits", "falls", "cooked"
var _minutes := 0.0 # played in this home
var _idle := 0.0 # minutes since a quest was finished
var _events := {} # event -> seconds since it happened
var _hud: Node
var _now := {} # numbers of this look; each is asked only once
var _slow := {} # numbers that take longer to find: name -> [number, seconds that it is good for]
var _wait := 0.0
var _pause := 0.0
var _hurt := 99.0 # seconds since the last blow
var _open := "" # the tip that is on the screen


func setup(game: Node) -> void:
	main = game
	var read: Variant = load_file()
	rules = read
	tips = read["tips"]
	guides = read["guides"]
	for tip: Dictionary in tips:
		_tip[tip["id"]] = tip
	_pause = float(rules["first"])
	_add_values()
	main.building.consumed.connect(func(_id: String) -> void: _count("eaten"))
	main.player.health_changed.connect(func(_value: float, change: float) -> void:
		if change < -0.5:
			_hurt = 0.0)
	main.player.fell.connect(func() -> void: _count("falls"))
	main.player.fell_hard.connect(func(_harm: float) -> void: _count("falls"))
	main.survival.cooking.done.connect(func(_id: String, _fire: Node3D) -> void: _count("cooked"))
	main.progress.quest_done.connect(func(_id: String) -> void: _idle = 0.0)


## The file, or empty lists if it cannot be read.
static func load_file() -> Dictionary:
	var read: Variant = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	if read is Dictionary and read.get("tips") is Array and read.get("guides") is Array:
		return read
	push_error("Tips: data/tips.json cannot be read")
	return { "first": 25, "pause": 75, "pause_soon": 12, "calm": 6, "stays": [7.0, 0.05], "tips": [], "guides": [] }


func join(hud: Node) -> void:
	_hud = hud
	card = Card.new()
	card.hud = hud
	hud.add_display(card)
	card.closed.connect(func() -> void:
		_open = ""
		_pause = float(rules["pause"]))


## Puts the keys that the player has chosen into a text.
static func words(text: String) -> String:
	for action: String in Keys.DEFAULTS.keys() + Keys.BUTTONS.keys():
		if "{" + action + "}" in text:
			text = text.replace("{" + action + "}", WORDS[action] if WORDS.has(action) else Keys.glyph(action))
	return text


func tip(id: String) -> Dictionary:
	return _tip.get(id, {})


func guide(id: String) -> Dictionary:
	for one: Dictionary in guides:
		if one["id"] == id:
			return one
	return {}


# --- When ---------------------------------------------------------------------

func _count(what: String) -> void:
	_counts[what] = int(_counts.get(what, 0)) + 1


## For the condition { "event": ... , "within": seconds }.
func happened(event: String) -> void:
	_events[event] = 0.0


func _physics_process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = STEP
	_minutes += STEP / 60.0
	_idle += STEP / 60.0
	_pause -= STEP
	if _hurt < 99.0:
		if _hurt == 0.0:
			_count("hits")
		_hurt += STEP
	for event: String in _events.keys():
		_events[event] += STEP
		if _events[event] > 600.0:
			_events.erase(event)
	for key: String in _slow.keys():
		_slow[key][1] -= STEP
		if _slow[key][1] <= 0.0:
			_slow.erase(key)
	if _open != "" and (in_fight() or _hud._help_open or not wanted()):
		_take_back()
	if quiet or _open != "" or not wanted() or busy():
		return
	var next := choose()
	if not next.is_empty() and _pause <= (0.0 if not next.get("soon", false) else float(rules["pause"]) - float(rules["pause_soon"])):
		tell(next["id"])


static func wanted() -> bool:
	return Gfx.instance == null or Gfx.instance.value("tips")


## The first tip of the list that is new and fits now; those that cannot wait come first.
func choose() -> Dictionary:
	_now.clear()
	var found := {}
	for one: Dictionary in tips:
		if seen.has(one["id"]) or not found.is_empty() and not one.get("soon", false):
			continue
		if fits(one):
			if one.get("soon", false):
				return one
			found = one
	return found


func fits(one: Dictionary) -> bool:
	return one["when"].all(holds) and not one.get("unless", []).any(holds)


## One condition, see docs/TIPS.md.
func holds(rule: Dictionary) -> bool:
	var number := 0.0
	if rule.has("fact"):
		number = float(main.progress.fact(rule["fact"]))
	elif rule.has("tech"):
		number = 1.0 if main.progress.knows(rule["tech"]) else 0.0
	elif rule.has("item"):
		number = float(main.building.count(rule["item"]))
	elif rule.has("seen"):
		number = 1.0 if seen.has(rule["seen"]) else 0.0
	elif rule.has("event"):
		number = 1.0 if float(_events.get(rule["event"], INF)) <= float(rule.get("within", 20.0)) else 0.0
	elif rule.has("value"):
		if not values.has(rule["value"]):
			return false # it belongs to a system that is not there
		number = value(rule["value"])
	else:
		return false
	if rule.has("most"):
		return number <= float(rule["most"]) and number >= float(rule.get("least", -INF))
	return number >= float(rule.get("least", 1.0))


func value(key: String) -> float:
	if not _now.has(key):
		_now[key] = float(values[key].call())
	return _now[key]


## Whether something else needs the eyes of the player.
func busy() -> bool:
	if _hud == null or not _hud.visible or not _hud._root.visible or _hud._covered() or _hud._help_open or _hud._notice != null or not _hud._notices.is_empty():
		return true
	if main.player.asleep or main.anchor and main.anchor.step != main.anchor.Step.IDLE or main.building.overview.on or _hud._challenge != null and _hud._challenge.visible:
		return true
	return in_fight()


func in_fight() -> bool:
	if _hurt < float(rules["calm"]) or main.guardians.fight != null:
		return true
	var at: Vector3 = main.player.global_position
	for c: Creature in main.creatures.all:
		if c.state == Creature.Do.FIGHT and c.alive() and c.global_position.distance_squared_to(at) < 900.0 and (c.foe == main.player or c.foe != null and c.foe == main.player.mount or c.tamed()):
			return true
	return false


# --- Showing it ------------------------------------------------------------------

## Shows a tip now, also when it was seen before.
func tell(id: String) -> void:
	var one := tip(id)
	if one.is_empty() or card == null:
		return
	seen[id] = true
	_open = id
	var text := words(one["text"])
	card.show_tip(guide(one["topic"]).get("name", "Tip"), words(one["title"]), text, float(rules["stays"][0]) + text.length() * float(rules["stays"][1]))
	shown.emit(id)


## A fight has begun, or the list of keys needs the place. A tip that was not read yet comes again later.
func _take_back() -> void:
	if card.share() < 0.35:
		seen.erase(_open)
	card.leave()


# --- Numbers for the conditions ------------------------------------------------------

func _add_values() -> void:
	var player: Node = main.player
	var creatures: Node = main.creatures
	values = {
		"minutes": func() -> float: return _minutes,
		"idle": func() -> float: return _idle,
		"eaten": func() -> float: return _counts.get("eaten", 0),
		"cooked": func() -> float: return _counts.get("cooked", 0),
		"hits": func() -> float: return _counts.get("hits", 0),
		"falls": func() -> float: return _counts.get("falls", 0),
		"health": func() -> float: return player.health / player.most_health(),
		"breath": func() -> float: return player.stamina / player.MAX_STAMINA,
		"fed": func() -> float: return main.survival.hunger / main.survival.FULL,
		"food": func() -> float: return 1.0 if main.survival.best_food() != "" else 0.0,
		"carried": _carried,
		"bags": func() -> float: return main.survival.bags.bags.size(),
		"charms": func() -> float: return main.building.items.keys().filter(func(id: String) -> bool: return id.begins_with("charm_") and main.building.count(id) > 0).size(),
		"air": func() -> float: return player._air_time if player.gliding <= 0.0 and player.mount == null and not player.is_on_floor() and not player.swimming else 0.0,
		"swimming": func() -> float: return 1.0 if player.swimming and player.mount == null else 0.0,
		"running": func() -> float: return 1.0 if player.hurried else 0.0,
		"hook": func() -> float: return 1.0 if main.hook.useful else 0.0,
		"edge": _edge,
		"away": func() -> float: return 1.0 if main.discovery.here != "home" and main.discovery.here != "" else 0.0,
		"ruin": func() -> float: return 1.0 if main.ruins.over(player.global_position) != null else 0.0,
		"hour": func() -> float: return fposmod(main.sky.day, 1.0) * 24.0,
		"to_night": func() -> float: return float(main.survival.rules["sleep"]["dusk"]) - value("hour"),
		"rain": func() -> float: return 1.0 if main.sky.weather_now() in ["rain", "storm"] else 0.0,
		"storm": func() -> float: return 1.0 if main.sky.weather_now() == "storm" else 0.0,
		"wind": func() -> float: return 1.0 if main.sky.weather_now() == "wind" else 0.0,
		"visitor": func() -> float: return 0.0 if main.sky.visitor().is_empty() else 1.0,
		"pod": func() -> float: return 1.0 if main.supply.state == main.supply.State.LYING else 0.0,
		"level": func() -> float: return main.levels.level,
		"can_learn": func() -> float: return 1.0 if main.progress.research.any(func(one: Dictionary) -> bool: return main.progress.tech_problem(one["id"]) == "") else 0.0,
		"friends": func() -> float: return creatures.friends().size(),
		"wild_near": func() -> float: return creatures.all.filter(func(c: Creature) -> bool: return not c.tamed() and c.alive() and not c.hostile() and c.global_position.distance_to(player.global_position) < 16.0).size(),
		"friend_food": func() -> float: return _of_friends(func(c: Creature) -> float: return c.r.hunger / 100.0, false),
		"friend_hurt": func() -> float: return _of_friends(func(c: Creature) -> float: return 1.0 if c.r.health < c.r.most("health") * 0.5 else 0.0, true),
		"friend_load": func() -> float: return _of_friends(func(c: Creature) -> float: return c.r.load_weight() / maxf(c.r.most("carry"), 1.0), true),
		"friend_points": func() -> float: return _of_friends(func(c: Creature) -> float: return c.r.points, true),
		"pairs": func() -> float: return _slowly("pairs", 5.0, func() -> float:
			for c: Creature in creatures.friends():
				var other: Creature = creatures.partner(c)
				if other != null and creatures.breed_problem(c, other) == "":
					return 1.0
			return 0.0),
		"isle": func() -> float: return 1.0 if main.outer and not _in_halls() and main.outer.isle_at(player.global_position) != null else 0.0,
		"climate": func() -> float: return 1.0 if main.outer and main.outer.climate.share > 0.6 and not main.outer.climate.rule_now().is_empty() else 0.0,
		"door": func() -> float: return 1.0 if main.dungeons and not _in_halls() and main.dungeons.entrances.keys().any(func(id: String) -> bool: return main.dungeons.threshold(id).distance_to(player.global_position) < 16.0) else 0.0,
		"halls": func() -> float: return 1.0 if _in_halls() else 0.0,
		"stone_parts": func() -> float: return _parts_of("stone"),
		"crystal_parts": func() -> float: return _parts_of("crystal"),
	}
	for id: String in main.building.items: # so that "most" can be asked of a thing, too
		values["item " + id] = func() -> float: return main.building.count(id)


## A number that is only found out every few seconds.
func _slowly(key: String, seconds: float, find: Callable) -> float:
	if not _slow.has(key):
		_slow[key] = [find.call(), seconds]
	return _slow[key][0]


func _in_halls() -> bool:
	return main.dungeons != null and main.dungeons.inside()


func _parts_of(style: String) -> float:
	return _slowly("parts " + style, 8.0, func() -> float:
		return main.building.placed_parts().filter(func(part: Node3D) -> bool: return part.get_meta("style", "") == style).size())


func _carried() -> float:
	var sum := 0.0
	for id: String in main.building.inventory:
		sum += float(main.building.inventory[id])
	return sum


## The largest or smallest number of any friend that is here.
func _of_friends(number: Callable, largest: bool) -> float:
	var best := 0.0 if largest else 1.0
	for c: Creature in main.creatures.friends():
		if c.alive():
			best = maxf(best, number.call(c)) if largest else minf(best, number.call(c))
	return best


## 1 close to the rim of home.
func _edge() -> float:
	var at: Vector3 = main.player.global_position
	var left: float = main.world.home_rim(atan2(at.z, at.x)) - Vector2(at.x, at.z).length()
	return 1.0 if main.discovery.here == "home" and left > 0.0 and left < 7.0 else 0.0


# --- Saving ---------------------------------------------------------------------------

func save_data() -> Dictionary:
	return { "seen": seen.keys(), "minutes": snappedf(_minutes, 0.1), "counts": _counts.duplicate() }


func load_data(data: Dictionary) -> void:
	seen.clear()
	_counts.clear()
	for id: Variant in Save.list(data.get("seen")):
		if id is String and _tip.has(id):
			seen[id] = true
	_minutes = clampf(Save.number(data.get("minutes"), 0.0), 0.0, 1e6)
	var counts := Save._dictionary(data.get("counts"))
	for what: String in ["eaten", "hits", "falls", "cooked"]:
		_counts[what] = clampi(int(Save.number(counts.get(what), 0.0)), 0, 1000000)
	_idle = 0.0
	_pause = float(rules["first"])
