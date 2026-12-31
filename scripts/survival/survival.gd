extends Node3D
## Hunger, cooking, sleeping, and what happens to belongings after a knock-out.
##
## This file has hunger and what meals do for a while. survival/cooking.gd are the fires, survival/bed.gd is the place to
## wake up, survival/bags.gd are the things that were lost. Numbers: data/survival.json, dishes: data/cooking.json, what
## each food gives: data/items.json (`feeds`, `heals`, `stamina`, `effects`, `worth`).
##
## Hunger is there to give meals a meaning: a full stomach lasts longer than a day, and an empty one never kills.

const Save = preload("res://scripts/saves/save_game.gd")
const Modes = preload("res://scripts/saves/modes.gd")
const Cooking = preload("res://scripts/survival/cooking.gd")
const Bed = preload("res://scripts/survival/bed.gd")
const Bags = preload("res://scripts/survival/bags.gd")
const Dishes = preload("res://scripts/survival/dishes.gd")
const Display = preload("res://scripts/survival/hud_meals.gd")
const CookPage = preload("res://scripts/survival/hud_cook.gd")
const SleepPage = preload("res://scripts/survival/hud_sleep.gd")

const RULES := "res://data/survival.json"
const FULL := 100.0
const STEP := 0.25
const ENOUGH := 95.0 ## above this one cannot eat only because of hunger
const PECKISH := 8.0 ## the eat key does not open anything for less than this

var main: Node
var rules := {}
var shelter := Vector3.INF ## while one is in a dungeon: where one comes to after a knock-out
var hunger := FULL ## 100 = full, 0 = nothing left
var effects := {} ## what meals do -> seconds left
var cooking: Cooking
var bed: Bed
var bags: Bags

var _wait := 0.0
var _hurried := 0.0 # the part of this step that the player ran
var _warned := 0 # 1 = was told of hunger, 2 = of an empty stomach
var _display: Display
var _bar: Display.HungerBar
var _hud: Node


func setup(game: Node) -> void:
	main = game
	var read: Variant = JSON.parse_string(FileAccess.get_file_as_string(RULES))
	rules = read
	Dishes.enter()
	cooking = Cooking.new()
	bed = Bed.new()
	bags = Bags.new()
	for part: Node in [cooking, bed, bags]:
		part.setup(self)
		add_child(part)
	main.player.survival = self


## The interface is there now, and everything can be added to it: see add_page(), add_bar(), add_display(), set_rows()
## in hud.gd.
func join(hud: Node) -> void:
	_hud = hud
	_bar = Display.HungerBar.new()
	hud.add_bar(_bar)
	_display = Display.new()
	_display.setup(self, hud)
	hud.add_display(_display)
	var page := CookPage.new()
	page.setup(self)
	hud.add_page(Cooking.PAGE, page)
	var night := SleepPage.new()
	night.setup(self)
	hud.add_page(Bed.PAGE, night)
	_show()


func _physics_process(delta: float) -> void:
	if main.player.hurried:
		_hurried += delta
	_wait += delta
	if _wait < STEP:
		return
	tick(_wait, _hurried / _wait)
	_wait = 0.0
	_hurried = 0.0


## Some time passes; `hurried` is the share of it that the player ran. While a page is open only the fires go on.
func tick(seconds: float, hurried := 0.0) -> void:
	cooking.tick(seconds)
	bags.tick(seconds)
	var player: Node3D = main.player
	if player.asleep or main.building.busy and player.mount == null:
		return
	for kind: String in effects.keys():
		effects[kind] = float(effects[kind]) - seconds
		if effects[kind] <= 0.0:
			effects.erase(kind)
	var rule: Dictionary = rules["hunger"]
	var pace := lerpf(1.0, float(rule["hurried"]), hurried) if player.mount == null else float(rule["riding"])
	hunger = maxf(hunger - seconds * pace * _factor("hunger") * Modes.number("hunger") * FULL / (float(rule["minutes"]) * 60.0), 0.0) if Modes.number("hunger") > 0.0 else FULL
	if hunger <= 0.0 and player.health > float(rule["fades_to"]):
		player.health = maxf(player.health - float(rule["fades"]) * seconds, float(rule["fades_to"]))
		player.health_changed.emit(player.health, 0.0)
	_tell()
	_show()


## Says it once, and again only after one has eaten.
func _tell() -> void:
	var low: float = rules["hunger"]["low"]
	if hunger > low + 10.0:
		_warned = 0
	elif hunger <= 0.0 and _warned < 2:
		_warned = 2
		main.building.message.emit("Your stomach is empty. You slowly grow weaker")
	elif hunger < low and _warned < 1:
		_warned = 1
		main.building.message.emit("You are hungry. Wounds stay open until you eat")


## The product of what all meals do to one number, 1 without any.
func _factor(key: String) -> float:
	var result := 1.0
	for kind: String in effects:
		result *= float(rules["effects"][kind].get(key, 1.0))
	if main.get("outer"):
		result *= main.outer.climate.factor(key) # the air of an isle
	return result


## Tells the player and the display how things are.
func _show() -> void:
	var rule: Dictionary = rules["hunger"]
	var player: Node3D = main.player
	var low := hunger < float(rule["low"])
	player.healing = 0.0 if low else _factor("healing")
	player.recovery = float(rule["low_recovery"]) if low else (float(rule["well_recovery"]) if hunger > float(rule["well"]) else 1.0)
	player.recovery *= _factor("recovery")
	player.effort = _factor("effort") * Modes.number("effort")
	player.tide = _factor("swim")
	player.protection = 0.0
	for kind: String in effects:
		player.protection = maxf(player.protection, float(rules["effects"][kind].get("protection", 0.0)))
	if _bar:
		_hud.leave_out(_bar, Modes.number("hunger") <= 0.0)
		_bar.set_hunger(hunger)
		_bar.modulate.a = 0.0 if hunger > float(rule["well"]) and _hud._setting("hud_less", false) else 1.0 # like the full bars beside it
		_display.refresh()


## Whether to warn of hunger where the bar is not seen, as in the saddle.
func hungry() -> bool:
	return hunger < float(rules["hunger"]["low"])


# --- Eating -----------------------------------------------------------------

## Whether this food is of use for hunger, or for what it does for a while.
func wants(thing: Dictionary) -> bool:
	if float(thing.get("feeds", 0.0)) > 0.0 and hunger < ENOUGH:
		return true
	var gives: Dictionary = thing.get("effects", {})
	return gives.keys().any(func(kind: String) -> bool: return float(effects.get(kind, 0.0)) < float(gives[kind]) * 0.5)


## Called by building.gd when something was eaten.
func eaten(thing: Dictionary) -> void:
	hunger = minf(hunger + float(thing.get("feeds", 0.0)), FULL)
	var gives: Dictionary = thing.get("effects", {})
	for kind: String in gives:
		if rules["effects"].has(kind):
			effects[kind] = maxf(float(effects.get(kind, 0.0)), float(gives[kind]))
	if _bar and float(thing.get("feeds", 0.0)) > 0.0:
		_bar.beat()
	_show()


## The food that fits best to hunger and wounds now, "" for none. What would be wasted counts against a food, and so does
## its `worth`: rare things are kept for when they are needed, or for when the player chooses them.
func best_food() -> String:
	var best := ""
	var most := 0.0
	for id: String in main.building.items:
		if main.building.count(id) > 0 and main.building.items[id].has("verb"):
			var value := _value(main.building.items[id])
			if value > most:
				most = value
				best = id
	return best


func _value(thing: Dictionary) -> float:
	var player: Node3D = main.player
	var wound: float = player.most_health() - player.health
	var hole := FULL - hunger
	var sick: bool = thing.has("cures") and player.ailing()
	if wound < 1.0 and hole < PECKISH and not sick:
		return 0.0
	var heals := minf(float(thing.get("heals", 0.0)), player.most_health())
	var feeds := float(thing.get("feeds", 0.0))
	var good := 1.3 * minf(wound, heals) + minf(hole, feeds) + (30.0 if sick else 0.0)
	return good - 0.2 * maxf(heals - wound, 0.0) - 0.5 * maxf(feeds - hole, 0.0) - float(thing.get("worth", 0.0))


## Why best_food() found nothing.
func why_no_food() -> String:
	var player: Node3D = main.player
	if player.health > player.most_health() - 1.0 and FULL - hunger < PECKISH and not player.ailing():
		return "You are neither hurt nor hungry"
	for id: String in main.building.items:
		if main.building.count(id) > 0 and main.building.items[id].has("verb"):
			return "What you have is too good for this. You can still eat it from the inventory"
	return "You have nothing to eat"


# --- After a fall or a knock-out --------------------------------------------

## Where the player comes to. Nobody has to start again with an empty stomach.
func wake_place() -> Vector3:
	hunger = maxf(hunger, float(rules["hunger"]["wakes_with"]))
	if shelter.is_finite(): # knocked out in a dungeon: at its entrance
		return shelter
	var far: Vector3 = main.outer.wake_place() if main.get("outer") else Vector3.INF # on the isle where it happened
	return far if far.is_finite() else bed.wake_place()


# --- Saving -----------------------------------------------------------------

func save_data() -> Dictionary:
	return { "hunger": snappedf(hunger, 0.1), "effects": effects.duplicate(), "bed": bed.save_data(), "bags": bags.save_data(), "cooking": cooking.save_data() }


## Called with {} for a home that has nothing of this yet.
func load_data(data: Dictionary) -> void:
	hunger = clampf(Save.number(data.get("hunger"), FULL), 0.0, FULL)
	effects.clear()
	var saved: Variant = data.get("effects")
	if saved is Dictionary:
		for kind: Variant in saved:
			var left := Save.number(saved[kind], 0.0)
			if rules["effects"].has(kind) and left > 0.0:
				effects[kind] = minf(left, 3600.0)
	cooking.load_data(Save.list(data.get("cooking")))
	bed.load_data(data.get("bed"))
	bags.load_data(Save.list(data.get("bags")))
	_warned = 2 if hunger <= 0.0 else (1 if hungry() else 0)
	_show()
