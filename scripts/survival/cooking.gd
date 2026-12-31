extends Node3D
## The fires where one can cook. Up to three dishes at once stand on each; when one is done it goes into the inventory.
## Nothing burns, and what lies on a fire that is taken down comes back.

const Save = preload("res://scripts/saves/save_game.gd")
const Dishes = preload("res://scripts/survival/dishes.gd")

const RECIPES := "res://data/cooking.json"
const PAGE := "Cook"
const NEAR := 40.0 ## steam rises within this distance
const PUFF := 0.8 ## seconds between two puffs

signal changed
signal done(id: String, fire: Node3D)

var dishes: Array = [] ## from cooking.json
var fires := {} ## campfire -> what cooks there: [{ dish, left, used }]
var here: Node3D ## the fire of the open page
var page_open := false ## it shows what is done, so no message has to

var _survival: Node3D
var _building: Node3D
var _any := "any fruit" # what the recipes call it
var _puff := 0.0


func setup(survival: Node3D) -> void:
	name = "Cooking"
	_survival = survival
	_building = survival.main.building
	var read: Variant = JSON.parse_string(FileAccess.get_file_as_string(RECIPES))
	dishes = read["dishes"]
	_any = read["fruit"]
	_building.built.connect(func(_id: String, body: Node3D) -> void: _enter(body))


func _enter(body: Node3D) -> void:
	if fires.has(body) or not _building.definition(body.get_meta("part")).has("cooks"):
		return
	fires[body] = []
	_building.make_usable(body, func() -> String: return "Cook", open.bind(body))


func open(fire: Node3D) -> void:
	here = fire
	_survival.main.hud.open_page(PAGE)


func definition(id: String) -> Dictionary:
	for dish: Dictionary in dishes:
		if dish["id"] == id:
			return dish
	return {}


func places(fire: Node3D) -> int:
	return int(_building.definition(fire.get_meta("part"))["cooks"])


# --- Ingredients ------------------------------------------------------------

## Whether it counts as "any fruit": food that grows. `fruit` in items.json decides where this is not clear.
func is_fruit(id: String) -> bool:
	var thing: Dictionary = _building.items.get(id, {})
	if thing.has("fruit"):
		return thing["fruit"]
	return thing.get("group") == "food" and thing.has("feeds") and not thing.has("dish") and not _building.recipes.any(func(r: Dictionary) -> bool: return r["id"] == id)


func has(what: String) -> int:
	if what != _any:
		return _building.stock(what)
	var sum := 0
	for id: String in _kinds():
		sum += _building.stock(id) if is_fruit(id) else 0
	return sum


## The part of has() that is in the inventory.
func carried(what: String) -> int:
	if what != _any:
		return _building.count(what)
	var sum := 0
	for id: String in _building.inventory:
		sum += _building.count(id) if is_fruit(id) else 0
	return sum


## Everything there is, also in crates close by.
func _kinds() -> Array:
	var ids: Array = _building.inventory.keys()
	for id: String in _building.storage.things() if _building.storage else []:
		if not id in ids:
			ids.append(id)
	return ids


## What would be taken for a dish. Of fruits always the kind there is most of.
func _ingredients(dish: Dictionary) -> Dictionary:
	var used := {}
	for what: String in dish["needs"]:
		if what != _any:
			used[what] = int(dish["needs"][what])
			continue
		for i in int(dish["needs"][what]):
			var best := ""
			for id: String in _kinds():
				if is_fruit(id) and (best == "" or _building.stock(id) - int(used.get(id, 0)) > _building.stock(best) - int(used.get(best, 0))):
					best = id
			used[best] = int(used.get(best, 0)) + 1
	return used


## Why it cannot be cooked now, "" if it can.
func problem(dish: Dictionary, fire: Variant) -> String: # the fire may be gone
	if not is_instance_valid(fire) or not fires.has(fire):
		return "The fire is gone"
	for what: String in dish["needs"]:
		if has(what) < int(dish["needs"][what]):
			return "Needs %d %s" % [int(dish["needs"][what]), what if what == _any else _building.item(what)["name"].to_lower()]
	if fires[fire].size() >= places(fire):
		return "The fire is full"
	return ""


func start(dish: Dictionary, fire: Variant) -> bool:
	if problem(dish, fire) != "":
		return false
	var used := _ingredients(dish)
	_building.pay(used)
	_building.inventory_changed.emit()
	fires[fire].append({ "dish": dish["id"], "left": float(dish["seconds"]), "used": used })
	_dress(fire)
	changed.emit()
	return true


# --- Time -------------------------------------------------------------------

func tick(seconds: float) -> void:
	_puff -= seconds
	for fire: Variant in fires.keys():
		if not is_instance_valid(fire) or fire.is_queued_for_deletion():
			_give_back(fires[fire])
			fires.erase(fire)
			continue
		var pots: Array = fires[fire]
		if pots.is_empty():
			continue
		for pot: Dictionary in pots.duplicate():
			pot["left"] = float(pot["left"]) - seconds
			if pot["left"] <= 0.0:
				pots.erase(pot)
				_done(pot["dish"], fire)
		if _puff <= 0.0:
			_steam(fire)
	if _puff <= 0.0:
		_puff = PUFF


func _done(id: String, fire: Node3D) -> void:
	_survival.main.progress.give(id, 1)
	if not page_open:
		_building.message.emit("%s is ready" % _building.item(id)["name"])
	done.emit(id, fire)
	_dress(fire)
	changed.emit()


func _give_back(pots: Array) -> void:
	if pots.is_empty():
		return
	for pot: Dictionary in pots:
		for id: String in pot["used"]:
			_building.inventory[id] = _building.count(id) + int(pot["used"][id])
	_building.inventory_changed.emit()
	_building.message.emit("You take back what was on the fire")
	changed.emit()


func _steam(fire: Node3D) -> void:
	var effects: Node = _survival.main.effects
	if effects and fire.global_position.distance_to(_survival.main.player.global_position) < NEAR:
		effects.footstep(fire.global_position + fire.global_basis.y * 1.0)


## A pot or a skewer stands over the fire while something cooks.
func _dress(fire: Node3D) -> void:
	var over: MeshInstance3D = fire.get_node_or_null("Cooking")
	if fires[fire].is_empty():
		if over:
			over.visible = false
		return
	if over == null:
		over = MeshInstance3D.new()
		over.name = "Cooking"
		over.visibility_range_end = 60.0
		fire.add_child(over)
	over.mesh = Dishes.over_fire(definition(fires[fire][-1]["dish"]).get("look", "pot"))
	over.visible = true


# --- Saving -----------------------------------------------------------------

func save_data() -> Array:
	var rows := []
	for fire: Variant in fires:
		if is_instance_valid(fire) and not fires[fire].is_empty():
			var at: Vector3 = fire.global_position
			rows.append({ "at": [at.x, at.y, at.z], "pots": fires[fire].duplicate(true) })
	return rows


func load_data(rows: Array) -> void:
	for body: Node3D in _building.placed_parts():
		_enter(body)
	for row: Variant in rows:
		var at := place_of(row.get("at") if row is Dictionary else null)
		if not at.is_finite():
			continue
		var pots := []
		for pot: Variant in Save.list(row.get("pots")):
			var dish: Dictionary = definition(str(pot.get("dish"))) if pot is Dictionary else {}
			if dish.is_empty():
				continue
			var used := {}
			if pot.get("used") is Dictionary:
				for id: String in pot["used"]:
					used[id] = clampi(int(Save.number(pot["used"][id], 0.0)), 0, 99)
			pots.append({ "dish": dish["id"], "left": clampf(Save.number(pot.get("left"), 1.0), 0.1, float(dish["seconds"])), "used": used })
		var fire: Node3D = nearest(fires.keys(), at)
		if fire == null:
			_give_back(pots)
			continue
		fires[fire] = pots.slice(0, places(fire))
		_dress(fire)


## A saved place, or INF if it is none.
static func place_of(row: Variant) -> Vector3:
	var numbers := Save.list(row)
	if numbers.size() != 3:
		return Vector3.INF
	return Vector3(Save.number(numbers[0], INF), Save.number(numbers[1], INF), Save.number(numbers[2], INF))


## The body that stands where one was saved.
static func nearest(bodies: Array, at: Vector3) -> Node3D:
	for body: Variant in bodies:
		if is_instance_valid(body) and body.global_position.distance_to(at) < 0.6:
			return body
	return null
