extends Node3D
## What there is to find on the isles of the outer sky, wherever they lie: chests of the ancients, and one deserted camp, one
## shrine and one lookout on each isle. The places follow from the number `dice` of an isle, so they are others in every sky
## and always the same in one. What was found is kept as facts: `chest <isle> <number>`, `camp <isle>`, `lookout <isle>`.
## Numbers and contents: `treasure` and `finds` in data/outer.json.

const Save = preload("res://scripts/saves/save_game.gd")
const Models = preload("res://scripts/outer/find_models.gd")
const Weather = preload("res://scripts/sky/weather.gd")
const Gates = preload("res://scripts/outer/gates.gd")

const STAND := 130.0 ## metres from the shore at which things are put there
const NAMED := ["landing", "gate", "dungeon"] ## not a place of its own for a chest
const HEARD := 17.0 ## metres at which a closed chest is heard

var outer: Node3D
var main: Node
var chests := {} ## isle -> Array of bodies
var points := {} ## "camp isle", "shrine isle", "lookout isle" -> body

var _plans := {}
var _rests := {} # isle -> day on which its shrine helps again
var _wait := 0.0
var _hums := false


func setup(system: Node3D) -> void:
	name = "Finds"
	outer = system
	main = system.main


func join(_hud: Node) -> void:
	pass


# --- Where things are -------------------------------------------------------

## { "chests": [Transform3D], "camp", "shrine", "lookout": Transform3D } on an isle. Asks only for its shape, so it is the
## same before and after trees were felled.
func plan(isle: Node3D) -> Dictionary:
	var id: String = isle.info["id"]
	if _plans.has(id):
		return _plans[id]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s %d" % [id, int(isle.info["dice"])])
	var rule: Dictionary = outer.rules["treasure"]
	var taken: Array[Vector3] = []
	var kept: Array[Vector3] = [] # nothing is put too near to these
	for what: String in NAMED:
		kept.append(outer.spot(isle, what))
	var result := {}
	var lookout := _best(isle, rng, taken, kept, 1.6, func(at: Vector3) -> float: return at.y)
	taken.append(lookout)
	result["lookout"] = _put(lookout, atan2(lookout.x, lookout.z) + PI) # one looks away from the middle
	var landing: Vector3 = outer.spot(isle, "landing")
	var shrine := _best(isle, rng, taken, kept, 2.4, func(at: Vector3) -> float: return -absf(at.distance_to(landing) - 90.0))
	taken.append(shrine)
	result["shrine"] = _put(shrine, rng.randf() * TAU)
	var camp := _best(isle, rng, taken, kept, 2.8, func(at: Vector3) -> float: return _near_road(isle, at) - 0.05 * at.distance_to(landing))
	taken.append(camp)
	result["camp"] = _put(camp, rng.randf() * TAU)
	# The first chest is high up, the second beside a place with a name, the others wherever nobody walks.
	var own: Array = isle.land.meta["places"].keys().filter(func(what: String) -> bool: return not what in NAMED)
	own.sort()
	var places: Array[Transform3D] = []
	for i in rng.randi_range(int(rule["least"]), int(rule["most"])):
		var at := Vector3.ZERO
		if i == 0:
			at = _best(isle, rng, taken, kept, 1.2, func(spot: Vector3) -> float: return spot.y)
		elif i == 1 and not own.is_empty():
			var near: Vector3 = isle.place(own[rng.randi() % own.size()])
			at = _best(isle, rng, taken, kept, 1.2, func(spot: Vector3) -> float: return -absf(spot.distance_to(near) - 16.0))
		else:
			at = _best(isle, rng, taken, kept, 1.2, func(spot: Vector3) -> float: return -30.0 * _near_road(isle, spot) + rng.randf() * 10.0)
		taken.append(at)
		places.append(_put(at, rng.randf() * TAU))
	result["chests"] = places
	_plans[id] = result
	return result


static func _put(at: Vector3, turn: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, turn), at)


## 1 beside a road, 0 far from all.
static func _near_road(isle: Node3D, at: Vector3) -> float:
	for reach: float in [4.0, 8.0, 12.0]:
		for i in 8:
			var way := Vector2.from_angle(TAU * i / 8.0) * reach
			if isle.land.is_road(at.x + way.x, at.z + way.y):
				return 1.0 - (reach - 4.0) / 12.0
	return 0.0


## The best of many places with level ground of this radius, apart from the others.
func _best(isle: Node3D, rng: RandomNumberGenerator, taken: Array[Vector3], kept: Array[Vector3], wide: float, worth: Callable) -> Vector3:
	var land: Node3D = isle.land
	var rule: Dictionary = outer.rules["treasure"]
	var best := Vector3.INF
	var most := -INF
	var apart: float = rule["apart"]
	for attempt in 900:
		if attempt % 300 == 299 and best.is_finite():
			break
		if attempt == 600:
			apart *= 0.5
		var flat: Vector2 = Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * land.radius * 0.94
		if not land.inside(flat.x, flat.y, 7.0) or land.normal_at(flat.x, flat.y, 1.0).y < 0.95 or land.is_road(flat.x, flat.y):
			continue
		var at := Vector3(flat.x, land.height_at(flat.x, flat.y), flat.y)
		if land.water_at(at.x, at.z) > at.y - 0.4 or land.lava_at(at.x, at.z) > at.y - 0.4 or _grown(land, flat, wide):
			continue
		if taken.any(func(other: Vector3) -> bool: return other.distance_to(at) < apart) or kept.any(func(other: Vector3) -> bool: return other.distance_to(at) < float(rule["clear"])):
			continue
		var rough: float = outer.unevenness(isle, at, wide)
		if rough > 0.16 + wide * 0.13:
			continue
		var value: float = worth.call(at) - rough * 2.0
		if value > most:
			most = value
			best = at
	return best if best.is_finite() else outer.spot(isle, "landing") + Vector3(18.0 + 7.0 * taken.size(), 0, 0)


## Whether a tree or stone of the design stands there, felled or not.
static func _grown(land: Node3D, at: Vector2, wide: float) -> bool:
	for item: Dictionary in land.field.items:
		var p: Vector3 = item["at"].origin
		if absf(p.x - at.x) < 6.0 and absf(p.z - at.y) < 6.0 and at.distance_to(Vector2(p.x, p.z)) - float(item["variant"]["contact"]) * item["size"] < wide:
			return true
	return false


# --- Putting them there -----------------------------------------------------

func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 0.25
	var player: Vector3 = main.player.global_position
	for isle: Node3D in outer.isles():
		if isle.solid and not chests.has(isle.info["id"]) and Vector2(player.x - isle.position.x, player.z - isle.position.z).length() < isle.radius + STAND:
			fill(isle)
			return
	_hum(player)


func fill(isle: Node3D) -> void:
	var id: String = isle.info["id"]
	if chests.has(id):
		return
	var where := plan(isle)
	chests[id] = []
	for i in where["chests"].size():
		var chest := _add(isle, "chest", where["chests"][i], Models.chest_look(main.progress.has("chest %s %d" % [id, i])), 95.0)
		var lid := MeshInstance3D.new()
		lid.name = "Lid"
		lid.mesh = Models.get_model("lid")["mesh"]
		lid.position = Vector3(0, Models.LID, Models.HINGE)
		lid.visibility_range_end = 95.0
		chest.add_child(lid)
		chest.set_meta("chest", [id, i])
		_dress(chest)
		main.building.make_usable(chest, _chest_text.bind(chest), open_chest.bind(chest))
		chests[id].append(chest)
	for what: String in ["shrine", "lookout", "camp"]:
		var body := _add(isle, what, where[what], null if what == "camp" else Gates.Model.Looks.of("gate " + id, outer.colours(isle.info)), 190.0)
		body.set_meta("find", what)
		points["%s %s" % [what, id]] = body
		match what:
			"camp": main.building.make_usable(body, _camp_text.bind(id), search_camp.bind(id))
			"shrine":
				main.building.make_usable(body, _shrine_text.bind(id), ask_shrine.bind(id))
				var lamp := _lamp(outer.energy_of(isle.info), 6.0, 1.2)
				lamp.position.y = 1.6
				body.add_child(lamp)
			"lookout": main.building.make_usable(body, _lookout_text.bind(id), look_out.bind(id))


func _add(isle: Node3D, what: String, at: Transform3D, look: Material, end: float) -> StaticBody3D:
	var model := Models.get_model(what)
	var body := StaticBody3D.new()
	body.name = "Find_" + what
	body.transform = at
	var mesh := MeshInstance3D.new()
	mesh.name = "Model"
	mesh.mesh = model["mesh"]
	mesh.material_override = look
	mesh.visibility_range_end = end
	body.add_child(mesh)
	Gates._add_solids(body, model["solids"])
	isle.add_child(body)
	var wide: float = { "chest": 0.95, "camp": 1.7, "shrine": 2.0, "lookout": 1.8 }[what]
	main.world.cover_ground("find %s %s" % [isle.info["id"], at.origin.round()], body.global_transform, Vector2.ONE * wide)
	return body


static func _lamp(color: Color, reach: float, energy: float) -> OmniLight3D:
	var lamp := OmniLight3D.new()
	lamp.name = "Lamp"
	lamp.light_color = color
	lamp.omni_range = reach
	lamp.light_energy = energy
	lamp.light_specular = 0.2
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 28.0
	lamp.distance_fade_length = 10.0
	return lamp


## How a chest looks now.
func _dress(chest: Node3D) -> void:
	var open := _is_open(chest)
	var look := Models.chest_look(open)
	(chest.get_node("Model") as MeshInstance3D).material_override = look
	(chest.get_node("Lid") as MeshInstance3D).material_override = look
	(chest.get_node("Lid") as Node3D).rotation.x = 1.9 if open else 0.0
	if not open and not chest.has_node("Lamp"):
		var lamp := _lamp(Color(1.0, 0.74, 0.34), 4.5, 1.5)
		lamp.position = Vector3(0, 0.95, -0.35)
		chest.add_child(lamp)
		var halo := Weather.glow(2.3, Color(1.0, 0.74, 0.34, 0.20))
		halo.name = "Halo"
		halo.position = Vector3(0, 0.72, 0)
		halo.visibility_range_end = 60.0
		chest.add_child(halo)
	elif open and chest.has_node("Lamp"):
		for part: String in ["Lamp", "Halo"]:
			chest.get_node(part).queue_free()


## Whether something stands there that must stay free.
func near(at: Vector3) -> bool:
	for list: Variant in chests.values() + [points.values()]:
		for body: Node3D in list:
			if body.global_position.distance_to(at) < 3.6:
				return true
	return false


# --- Chests -----------------------------------------------------------------

func _is_open(chest: Node3D) -> bool:
	return main.progress.has("chest %s %d" % chest.get_meta("chest"))


## [found, all] on an isle.
func count(id: String) -> Array:
	var all: int = plan(main.discovery.island(id))["chests"].size()
	return [range(all).filter(func(i: int) -> bool: return main.progress.has("chest %s %d" % [id, i])).size(), all]


func _chest_text(chest: Node3D) -> String:
	return "" if _is_open(chest) else "Open the chest"


func open_chest(chest: Node3D) -> void:
	var of: Array = chest.get_meta("chest")
	if not main.progress.mark("chest %s %d" % of):
		return
	main.progress.note("isle treasures")
	main.progress.learn_once("chest %s %d" % of, int(outer.rules["treasure"]["knowledge"]), "a chest of the ancients")
	var things := loot(main.discovery.island(of[0]), of[1])
	if main.sound:
		main.sound.play("crate_open", chest.global_position)
		main.sound.play("magic", chest.global_position)
	var tween := chest.create_tween()
	tween.tween_property(chest.get_node("Lid"), "rotation:x", 1.9, 0.9).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(chest.get_node("Lamp"), "light_energy", 5.0, 0.35)
	tween.tween_property(chest.get_node("Lamp"), "light_energy", 0.0, 1.4)
	tween.tween_callback(_dress.bind(chest))
	if main.effects:
		main.effects.gather(chest.to_global(Vector3(0, 1.0, 0)), "crystal")
	await get_tree().create_timer(0.45).timeout
	for thing: String in things:
		_hand_over(thing, things[thing])
	var how := count(of[0])
	main.progress.message.emit("Chests on %s: %d of %d" % [main.discovery.title(of[0]), how[0], how[1]])


func _hand_over(thing: String, amount: int) -> void:
	main.progress.give(thing, amount)
	if main.hud:
		main.hud._on_harvested(thing, amount, Vector3.ZERO)


## What is in a chest: always the same in one sky, better on harder isles.
func loot(isle: Node3D, index: int) -> Dictionary:
	var level: float = (float(isle.info["level"][0]) + float(isle.info["level"][1])) * 0.5
	var table: Dictionary = outer.rules["treasure"]["loot"][0]
	for row: Dictionary in outer.rules["treasure"]["loot"]:
		if level >= float(row["from"]):
			table = row
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s %d %d" % [isle.info["id"], int(isle.info["dice"]), index])
	var things := {}
	for row: Array in table["always"]:
		things[row[0]] = rng.randi_range(int(row[1]), int(row[2]))
	var some: Array = table["some"].duplicate()
	for i in int(table["picks"]):
		var row: Array = some.pop_at(rng.randi_range(0, some.size() - 1))
		things[row[0]] = int(things.get(row[0], 0)) + rng.randi_range(int(row[1]), int(row[2]))
	return things


## A closed chest sings softly when one is near.
func _hum(player: Vector3) -> void:
	if main.sound == null or not main.sound.rules.has("treasure"):
		return
	var best: Node3D = null
	var least := HEARD
	if main.discovery.here in chests:
		for chest: Node3D in chests[main.discovery.here]:
			var far := chest.global_position.distance_to(player)
			if far < least and not _is_open(chest):
				least = far
				best = chest
	if best:
		main.sound.hold("treasure", smoothstep(HEARD, 3.0, least), best.global_position + Vector3.UP * 0.6, 1.5, 0.6)
	elif _hums:
		main.sound.hold("treasure", 0.0)
	_hums = best != null


# --- Camps, shrines and lookouts ---------------------------------------------

func _camp_text(id: String) -> String:
	return "!Somebody slept here once" if main.progress.has("camp " + id) else "Read the book"


## The next page of the traveller, whichever camp one finds, and what was left behind.
func search_camp(id: String) -> void:
	if not main.progress.mark("camp " + id):
		return
	main.progress.note("camps found")
	for record: String in outer.rules["finds"]["notes"]:
		if main.progress.find_record(record):
			break
	var left: Dictionary = outer.rules["finds"]["camp"]
	for thing: String in left:
		_hand_over(thing, int(left[thing]))
	if main.sound:
		main.sound.play("crate_open", points["camp " + id].global_position)


func _shrine_text(id: String) -> String:
	return "Ask for a blessing" if main.sky.day >= float(_rests.get(id, 0.0)) else "!The shrine rests until tomorrow"


func ask_shrine(id: String) -> void:
	if main.sky.day < float(_rests.get(id, 0.0)):
		return
	var rule: Dictionary = outer.rules["finds"]["shrine"]
	_rests[id] = snappedf(main.sky.day + float(rule["rests"]), 0.001)
	main.survival.effects["blessing"] = float(rule["seconds"])
	main.survival._show()
	main.player.health = main.player.most_health()
	main.player.health_changed.emit(main.player.health, 0.0)
	if main.progress.mark("shrine " + id):
		main.progress.note("shrines")
	var body: Node3D = points["shrine " + id]
	if main.sound:
		main.sound.play("magic", body.global_position)
	if main.effects:
		main.effects.gather(body.global_position + Vector3.UP * 1.4, "crystal")
		main.effects.gather(main.player.global_position + Vector3.UP, "crystal")
	main.building.message.emit("Blessed: you run further and take less harm for %d minutes" % roundi(float(rule["seconds"]) / 60.0))


func _lookout_text(id: String) -> String:
	return "!From here you have seen everything" if main.progress.has("lookout " + id) or _unseen() == "" else "Look through the ring"


## The nearest isle that is not on the map.
func _unseen() -> String:
	var best := ""
	var least := INF
	for isle: Node3D in outer.isles():
		var far: float = isle.global_position.distance_to(main.player.global_position)
		if not main.progress.has("discovered " + isle.info["id"]) and far < least:
			least = far
			best = isle.info["id"]
	return best


func look_out(id: String) -> void:
	var seen := _unseen()
	if seen == "" or not main.progress.mark("lookout " + id):
		return
	main.progress.note("lookouts")
	main.discovery._sight(seen)
	var way: Vector3 = main.discovery.island(seen).global_position - main.player.global_position
	var names := ["north", "north east", "east", "south east", "south", "south west", "west", "north west"]
	main.progress.message.emit("%s lies in the %s, %.1f km from here. It is on your map now" % [main.discovery.title(seen), names[posmod(roundi(atan2(way.x, -way.z) / (PI * 0.25)), 8)], way.length() / 1000.0])
	if main.sound:
		main.sound.play("magic")


# --- Saving -----------------------------------------------------------------

func save_data() -> Dictionary:
	return { "rests": _rests.duplicate() }


func load_data(data: Dictionary) -> void:
	_rests.clear()
	var saved: Variant = data.get("rests")
	if saved is Dictionary:
		for isle: Node3D in outer.isles():
			var day := Save.number(saved.get(isle.info["id"]), 0.0)
			if day > 0.0:
				_rests[isle.info["id"]] = minf(day, main.sky.day + 5.0)
	for list: Array in chests.values():
		for chest: Node3D in list:
			_dress(chest)
