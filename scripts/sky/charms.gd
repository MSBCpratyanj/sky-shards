extends Node3D
## The charms: what each calmed guardian and each opened ruin leaves, once, and what a workbench makes from the materials of
## the outer isles. The player wears two at a time, chosen in the inventory (hud_inventory.gd). Which there are and what they do stands in data/sky_gear.json, names in data/items.json.
##
## A charm is a thing of the inventory like any other. What the worn ones do together is in `player.wears`: name -> number.

signal changed ## another one is worn

const Save = preload("res://scripts/saves/save_game.gd")

const WAIT := 0.5
const LATER := 5.0 ## seconds after a guardian or ruin is done, so that its own words are read first
const MARK := "unread stone"

var rules := {}
var worn: Array[String] = [] ## as many as there are slots, "" for an empty one
var caught := -1.0 ## the day on which a charm last saved the player from a fall, -1 = never

var _main: Node
var _from := {} # fact -> charm
var _due := {} # charm -> seconds until it comes
var _wait := 0.0
var _lamp: OmniLight3D
var _shine := 0.0
var _dark := 0.0 # how much it is needed
var _firm := Vector3.INF # a place with ground all around, for whoever is caught
var _marked := Vector3.INF


func setup(game: Node, data: Dictionary) -> void:
	_main = game
	rules = data
	for i in int(rules["slots"]):
		worn.append("")
	for charm: Dictionary in rules["list"]:
		if charm.has("from"): # the others are made
			_from[charm["from"]] = charm["id"]
	_main.progress.noted.connect(func(fact: String, _amount: float) -> void:
		if _from.has(fact):
			_due[_from[fact]] = LATER)
	_main.building.inventory_changed.connect(_check)
	_main.building.crafted.connect(func(id: String) -> void:
		if not charm(id).is_empty() and "" in worn:
			wear(id))


func _ready() -> void:
	_lamp = OmniLight3D.new()
	_lamp.light_color = Color.html(rules["light"]["color"])
	_lamp.omni_range = float(rules["light"]["range"])
	_lamp.omni_attenuation = 1.1
	_lamp.light_specular = 0.2
	_lamp.visible = false
	add_child(_lamp)


# --- Which ones --------------------------------------------------------------

func charm(id: String) -> Dictionary:
	for one: Dictionary in rules["list"]:
		if one["id"] == id:
			return one
	return {}


## The worn charm that gives this, "" if none does.
func giver(what: String) -> String:
	for id in worn:
		if charm(id).get("gives", {}).has(what):
			return id
	return ""


func owned() -> Array[String]:
	var list: Array[String] = []
	for one: Dictionary in rules["list"]:
		if _main.building.count(one["id"]) > 0:
			list.append(one["id"])
	return list


## Puts a charm on, into this slot or a free one, or else in place of the one that is worn the longest. "" empties the slot.
func wear(id: String, slot := -1) -> void:
	if id != "" and (charm(id).is_empty() or _main.building.count(id) < 1):
		return
	if slot < 0 and id in worn:
		return
	if slot < 0:
		slot = worn.find("")
	if slot < 0: # what is worn the longest makes room
		worn.pop_front()
		worn.append("")
		slot = worn.size() - 1
	if slot >= worn.size():
		return
	var before := worn.find(id) if id != "" else -1
	if before >= 0: # the two change places
		worn[before] = worn[slot]
	worn[slot] = id
	_apply()


func take_off(id: String) -> void:
	if id != "" and id in worn:
		wear("", worn.find(id))


## A charm that lies in a crate now is not worn any more.
func _check() -> void:
	for i in worn.size():
		if worn[i] != "" and _main.building.count(worn[i]) < 1:
			worn[i] = ""
			_apply()


func _apply() -> void:
	var sum := {}
	for id in worn:
		sum.merge(charm(id).get("gives", {}))
	_main.player.wears = sum
	_point()
	changed.emit()


# --- Where they come from ----------------------------------------------------

## Gives a charm once in the life of a home. Returns whether it did.
func _give(id: String) -> bool:
	if not _main.progress.claim("charm " + id):
		return false
	if _main.building.count(id) < 1:
		_main.progress.give(id, 1)
	if "" in worn:
		wear(id)
	return true


func _physics_process(delta: float) -> void:
	for id: String in _due.keys():
		_due[id] -= delta
		if _due[id] <= 0.0:
			_due.erase(id)
			if _give(id):
				var thing: Dictionary = _main.building.item(id)
				_main.progress.notice.emit("charm", thing["name"], about(id) + (" You wear it now." if id in worn else " You can wear two charms: choose them in the inventory."))
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = WAIT
	var wears: Dictionary = _main.player.wears
	_look_for_dark()
	if wears.has("needle"):
		_point()
	if wears.has("catch"):
		_remember_ground()


func about(id: String) -> String:
	return String(_main.building.item(id)["about"]).replace("%s", _main.Keys.glyph("descend"))


# --- The light ----------------------------------------------------------------

func _process(delta: float) -> void:
	_shine = move_toward(_shine, _dark, delta * 1.2)
	_lamp.visible = _shine > 0.01
	if _lamp.visible:
		_lamp.global_position = _main.player.shown_at + Vector3.UP * 2.1 - _main.player.get_camera().global_basis.x * 0.4
		_lamp.light_energy = float(rules["light"]["energy"]) * _shine


func _look_for_dark() -> void:
	_dark = 0.0
	if _main.player.wears.has("light") or (_main.survival and _main.survival.effects.has("glow")): # a meal can do it too
		var night: float = _main.atmosphere.night_amount() if _main.atmosphere else 0.0
		_dark = maxf(smoothstep(0.15, 0.6, night), _main.world.dark_at(_main.player.global_position + Vector3.UP))


# --- The needle -----------------------------------------------------------------

## Marks the nearest stone that was not read, first of all on the island under the player.
func _point() -> void:
	if _main.atlas == null or _main.discovery == null:
		return
	var best := Vector3.INF
	if _main.player.wears.has("needle"):
		var here: String = _main.discovery.here
		best = _nearest(here) if here != "" else Vector3.INF
		if not best.is_finite():
			for id: String in _main.discovery.stones:
				if id == "home" or _main.discovery.island(id).docked:
					var one := _nearest(id)
					if one.is_finite() and (not best.is_finite() or _far(one) < _far(best)):
						best = one
	if best.is_finite() and _marked.is_finite() and best.distance_to(_marked) < 1.0:
		return
	if best.is_finite():
		_main.atlas.mark(MARK, best, "stone", "Unread stone")
	elif _marked.is_finite():
		_main.atlas.unmark(MARK)
	_marked = best


func _far(at: Vector3) -> float:
	return at.distance_to(_main.player.global_position)


func _nearest(id: String) -> Vector3:
	var best := Vector3.INF
	for stone: Variant in _main.discovery.stones.get(id, []):
		if stone != null and is_instance_valid(stone) and (not best.is_finite() or _far(stone.global_position) < _far(best)):
			best = stone.global_position
	return best


# --- The voice ------------------------------------------------------------------

func _remember_ground() -> void:
	var player: CharacterBody3D = _main.player
	if not player.is_on_floor() or player.mount != null:
		return
	for side: Vector3 in [Vector3(0.9, 0, 0), Vector3(-0.9, 0, 0), Vector3(0, 0, 0.9), Vector3(0, 0, -0.9)]:
		if not _ground(player.global_position + side):
			return
	_firm = player.global_position


func _ground(at: Vector3) -> bool:
	return not get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.8, at + Vector3.DOWN * 1.2, 1, [_main.player.get_rid()])).is_empty()


func can_catch() -> bool:
	var today: float = _main.sky.day if _main.sky else 0.0
	return _main.player.wears.has("catch") and (caught < 0.0 or today - caught >= 1.0 or today < caught)


## Called by player.gd at the end of a fall. Returns where to put the player, INF if nothing helps.
func catch_fall() -> Vector3:
	if not can_catch():
		return Vector3.INF
	var place := _firm if _firm.is_finite() and _ground(_firm) else Vector3.INF
	if not place.is_finite(): # what one stood on has drifted away
		place = _main.player.spawn_point
	caught = _main.sky.day if _main.sky else 0.0
	_main.building.message.emit("The Fifth Voice carries you back. It needs a day of rest now")
	if _main.effects:
		_main.effects.gather(place + Vector3.UP, "crystal")
	return place


# --- Saving -----------------------------------------------------------------

func save_data() -> Dictionary:
	return { "worn": worn.duplicate(), "caught": caught }


## What was calmed or opened before there were charms is made up for here, with one message for all.
func load_data(data: Dictionary) -> void:
	_due.clear()
	caught = Save.number(data.get("caught"), -1.0)
	var saved := Save.list(data.get("worn"))
	for i in worn.size():
		worn[i] = ""
	for i in mini(saved.size(), worn.size()):
		if saved[i] is String and not saved[i] in worn and not charm(saved[i]).is_empty() and _main.building.count(saved[i]) > 0:
			worn[i] = saved[i]
	var late := PackedStringArray()
	for fact: String in _from:
		if _main.progress.has(fact) and _give(_from[fact]):
			late.append(_main.building.item(_from[fact])["name"])
	_apply()
	if late.size() == 1:
		_main.progress.message.emit("What you calmed and opened has left you a charm: %s. See the inventory (%s)" % [late[0], _main.Keys.glyph("inventory")])
	elif late.size() > 1:
		_main.progress.message.emit("Guardians and ruins have left you %d charms. Choose two in the inventory (%s)" % [late.size(), _main.Keys.glyph("inventory")])
