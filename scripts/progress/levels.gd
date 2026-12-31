extends Node3D
## The level of the player: experience for what one does, and knowledge for each new level.
##
## Knowledge is the one of progress.gd, which is spent on the Research page of the journal; there is no second kind of
## points. All numbers are in data/levels.json. A rule gives `each` experience for one thing, and `first` more for the
## first one of its kind. With `fresh` a repeat gives less and less (half of it after that many), down to the share
## `least`. So doing the same thing over and over is never the best way, and new things always are.
##
## What happens is heard from others: facts of progress.gd (a rule "docked *" fits "docked grove", but not "docked any"),
## harvests, parts, dishes and beaten creatures. Other systems can call earn(). What creatures and machines gather by
## themselves gives nothing. The rider level of creatures.gd is something else: it only decides which saddles can be made.

signal earned(amount: float)
signal raised(level: int)

const Save = preload("res://scripts/saves/save_game.gd")
const Keys = preload("res://scripts/core/keys.gd")
const Species = preload("res://scripts/creatures/species.gd")
const Badge = preload("res://scripts/ui/hud_level.gd")

const PATH := "res://data/levels.json"
const IN_THE_SADDLE := 0.5 ## what a mount breaks for its rider counts half

var main: Node
var level := 1
var xp := 0.0 ## all that was ever earned, up to what the highest level needs
var badge: Badge

var _data := {}
var _counts := {} # what progress.gd does not count: "gathered wood", "built wall" (the most that ever stood), "cooked ..."
var _standing := {} # part -> how many there are now
var _news := 0 # knowledge that has not been announced yet


func setup(game: Node) -> void:
	main = game
	var read: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if read is Dictionary:
		_data = read
	else:
		push_error("Levels: cannot read " + PATH)
		_data = { "most": 1, "need": { "first": 40, "more": 15 }, "knowledge": { "each": 0, "every": 5, "extra": 0 }, "worth": {}, "rules": {} }
	main.progress.noted.connect(_on_fact)
	main.progress.quest_done.connect(func(id: String) -> void:
		if not main.progress.quiet():
			_add(_quest(id)))
	main.building.harvested.connect(_on_harvested)
	main.building.built.connect(_on_built)
	main.building.unbuilt.connect(func(id: String) -> void: _standing[id] = maxi(int(_standing.get(id, 0)) - 1, 0))
	main.creatures.noted.connect(_on_creature)
	main.survival.cooking.done.connect(func(id: String, _fire: Node3D) -> void: _add(_again("cooked " + id, rule("cooked"), 1.0)))


## The interface is there now, and everything can be added to it: see add_page(), add_bar(), add_display(), set_rows()
## in hud.gd.
func join(hud: Node) -> void:
	badge = Badge.new()
	hud.add_display(badge)
	badge.show_level(level, share())


# --- Levels -----------------------------------------------------------------

func most() -> int:
	return int(_data["most"])


## Experience from this level to the next one.
func needed(from: int) -> float:
	return float(_data["need"]["first"]) + float(_data["need"]["more"]) * (from - 1)


## Experience from the very beginning until this level.
func total(until: int) -> float:
	var steps := until - 1
	return float(_data["need"]["first"]) * steps + float(_data["need"]["more"]) * steps * (steps - 1) * 0.5


## Knowledge for reaching a level.
func knowledge_for(reached: int) -> int:
	var gives: Dictionary = _data["knowledge"]
	return int(gives["each"]) + (int(gives["extra"]) if reached % int(gives["every"]) == 0 else 0)


## How far the way to the next level has been gone, from 0 to 1.
func share() -> float:
	return 1.0 if level >= most() else clampf((xp - total(level)) / needed(level), 0.0, 1.0)


## For other systems: experience by a rule of data/levels.json. A kind without a rule gives `amount` as it is.
func earn(kind: String, amount := 1.0) -> void:
	if amount > 0.0 and is_finite(amount):
		var by := rule(kind)
		_add(amount if by.is_empty() else _again(kind, by, amount))


func _add(amount: float) -> void:
	if amount <= 0.0 or level >= most():
		return
	xp = minf(xp + amount, total(most()))
	var before := level
	_climb()
	earned.emit(amount)
	if badge:
		badge.show_gain(amount)
		badge.show_level(level, share())
	if level > before:
		raised.emit(level)


## Raises the level to what the experience is worth. Each level pays once, whatever happens to the save.
func _climb() -> int:
	var paid := 0
	while level < most() and xp + 0.001 >= total(level + 1): # sums of fractions can lack a hair
		level += 1
		if main.progress.claim("level %d" % level):
			paid += knowledge_for(level)
	if paid > 0:
		main.progress.learn(paid)
		if _news == 0:
			_announce.call_deferred() # after the quest that brought it, and once for several levels
		_news += paid
	return paid


func _announce() -> void:
	if _news == 0:
		return
	var text := "+%d knowledge. " % _news
	_news = 0
	var choice: int = main.progress.within_reach().size()
	if not main.progress.has("journal"):
		text += "Repair the spire, then choose in the journal what to unlock"
	elif choice > 0:
		text += "You can unlock %s now: journal (%s), page Research" % ["one thing" if choice == 1 else "one of %d things" % choice, Keys.glyph("journal")]
	else:
		text += "Spend it in the journal (%s), page Research" % Keys.glyph("journal")
	if level >= most():
		text += ". This is the highest level"
	main.progress.notice.emit("level", "Level %d" % level, text)
	if badge:
		badge.celebrate()
	if main.effects:
		main.effects.gather(main.player.global_position + Vector3.UP * 1.3, "crystal")


# --- What gives experience --------------------------------------------------

## The rule for a name, or {}.
func rule(kind: String) -> Dictionary:
	var rules: Dictionary = _data["rules"]
	if rules.has(kind):
		return rules[kind]
	var word := kind.get_slice(" ", 0)
	return rules.get(word + " *", {}) if word != kind and not kind.ends_with(" any") else {}


## Experience for `amount` more of something, when there were `before` already. `worth` is how much one of it is worth.
static func value(by: Dictionary, before: float, amount: float, worth := 1.0) -> float:
	if by.is_empty() or amount <= 0.0:
		return 0.0
	var counted := amount
	if by.has("fresh"):
		var fresh: float = by["fresh"]
		var least: float = by["least"]
		counted = least * amount + (1.0 - least) * fresh * log((fresh + before + amount) / (fresh + before))
	return float(by["each"]) * worth * counted + (float(by.get("first", 0.0)) if before <= 0.0 else 0.0)


## The same for what is counted here.
func _again(key: String, by: Dictionary, amount: float, worth := 1.0) -> float:
	var before: float = _counts.get(key, 0.0)
	_counts[key] = before + amount
	return value(by, before, amount, worth)


## What things are worth together. Tools in a price were paid for before.
func worth(price: Dictionary) -> float:
	var sum := 0.0
	for thing: String in price:
		if main.building.item(thing).get("group", "") != "gear":
			sum += float(price[thing]) * float(_data["worth"].get(thing, 1.0))
	return sum


func _on_fact(key: String, amount: float) -> void:
	if not main.progress.quiet():
		_add(_fact(key, main.progress.fact(key) - amount, amount))


func _fact(key: String, before: float, amount: float) -> float:
	if key.begins_with("crafted "):
		for recipe: Dictionary in main.building.recipes:
			if recipe["id"] == key.trim_prefix("crafted "):
				return value(rule("crafted"), before, amount, worth(recipe["price"]))
		return 0.0
	return value(rule(key), before, amount)


func _quest(id: String) -> float:
	return value(rule("quest main" if main.progress.quest(id).get("kind") == "main" else "quest"), 0.0, 1.0)


func _on_harvested(resource: String, amount: int, _at: Vector3) -> void:
	if resource != "":
		_add(_again("gathered " + resource, rule("gathered"), amount, worth({ resource: 1 }) * (1.0 if main.player.mount == null else IN_THE_SADDLE)))


## Taking down gives everything back, so only what stands beyond the most that ever stood is new.
func _on_built(id: String, body: Node3D) -> void:
	_standing[id] = int(_standing.get(id, 0)) + 1
	if _standing[id] > float(_counts.get("built " + id, 0.0)):
		_add(_again("built " + id, rule("built"), 1.0, worth(main.building.cost(id, body.get_meta("style")))))


func _on_creature(species: String, what: String) -> void:
	if what == "beaten":
		var times := int(main.creatures.seen.get(species, {}).get("beaten", 1))
		_add(_beaten(species, times - 1, 1))


func _beaten(species: String, before: int, amount: int) -> float:
	var info := Species.get_info(species)
	return value(rule("beaten"), before, amount, Species.rank(info) + 1) if Species.hostile(info) else 0.0


# --- Saving -----------------------------------------------------------------

func save_data() -> Dictionary:
	return { "level": level, "xp": snappedf(xp, 0.01), "counts": _counts }


## Called with {} for a home that has nothing of this yet.
func load_data(data: Dictionary) -> void:
	level = 1
	xp = 0.0
	_news = 0
	_counts = {}
	_standing = {}
	for part: Node3D in main.building.placed_parts():
		_standing[part.get_meta("part")] = int(_standing.get(part.get_meta("part"), 0)) + 1
	if Save.number(data.get("xp"), -1.0) < 0.0:
		_begin.call_deferred() # after progress.recognise() has seen what an even older home shows
		return
	level = clampi(int(Save.number(data.get("level"), 1)), 1, most())
	xp = clampf(Save.number(data.get("xp"), 0.0), total(level), total(most())) # a level is never lost, also when the numbers change
	if data.get("counts") is Dictionary:
		for key: Variant in data["counts"]:
			var count := Save.number(data["counts"][key], 0.0)
			if key is String and count > 0.0:
				_counts[key] = minf(count, 1e9)
	_climb()
	if badge:
		badge.show_level(level, share())


## A home from before there were levels: what has been done in it counts as if it happened now.
func _begin() -> void:
	xp = minf(xp + _past(), total(most()))
	var paid := _climb()
	_news = 0 # one message says it
	if badge:
		badge.show_level(level, share())
	if paid > 0:
		main.progress.message.emit("New: levels. For all you have done you start at level %d, with %d more knowledge for the Research page" % [level, paid])


func _past() -> float:
	var sum := 0.0
	var p: Node = main.progress
	for key: String in p.facts:
		if key.begins_with("gathered ") and key != "gathered any":
			sum += _again(key, rule("gathered"), p.fact(key), worth({ key.trim_prefix("gathered "): 1 }))
		else:
			sum += _fact(key, 0.0, p.fact(key))
	for id: String in p.done:
		sum += _quest(id)
	for part: Node3D in main.building.placed_parts():
		var id: String = part.get_meta("part")
		sum += _again("built " + id, rule("built"), 1.0, worth(main.building.cost(id, part.get_meta("style"))))
	for species: String in main.creatures.seen:
		sum += _beaten(species, 0, int(main.creatures.seen[species].get("beaten", 0)))
	return sum
