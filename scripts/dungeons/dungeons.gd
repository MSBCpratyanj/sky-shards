extends Node3D
## The dungeons below the isles of the outer sky: their entrances, going in and coming back, what was solved in each, and
## what lies in their chests. docs/DUNGEONS.md has the rules, data/dungeons.json the numbers.
##
## The rooms (scripts/dungeons/run.gd) lie far above the isle at a place of their own and exist only while one is inside.
## Until then the world is not drawn, the sun is out and no weather reaches in.

const Save = preload("res://scripts/saves/save_game.gd")
const Plan = preload("res://scripts/dungeons/plan.gd")
const Run = preload("res://scripts/dungeons/run.gd")
const Room = preload("res://scripts/dungeons/room.gd")
const Entrance = preload("res://scripts/dungeons/entrance.gd")
const StandIn = preload("res://scripts/dungeons/stand_in.gd")
const PlanPage = preload("res://scripts/dungeons/plan_page.gd")
const Loot = preload("res://scripts/weapons/loot.gd")
const Mason = preload("res://scripts/dungeons/mason.gd")

const PATH := "res://data/dungeons.json"
const ABOVE := 900.0 ## where the rooms lie, over the isle
const NEAR := 420.0 ## metres from an isle at which its entrance is made
const FADE := 0.35

var main: Node
var rules := {}
var run: Run ## the dungeon in which the player is, or null
var isle := "" ## its isle
var busy := false ## on the way in or out
var entrances := {} ## id -> entrance.gd
var bosses: Node ## main.bosses, or the simple stand-in

var _states := {} ## id -> see _fresh()
var _curtain: ColorRect
var _wait := 0.0
var _with: Array[String] = [] ## friends that came along
var _stayed := {} ## uid -> what it did before it had to wait outside
var _page: Control
var _fighting := false
var _rest := 0.0 ## until the boss can wake again
var _knocked := false
var _rng := RandomNumberGenerator.new()


func setup(game: Node) -> void:
	main = game
	name = "Dungeons"
	_rng.randomize()
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if data is Dictionary:
		rules = data
	else:
		push_error("Dungeons: cannot read " + PATH)
	var layer := CanvasLayer.new()
	layer.layer = 90
	add_child(layer)
	_curtain = ColorRect.new()
	_curtain.color = Color(0.01, 0.01, 0.02)
	_curtain.set_anchors_preset(Control.PRESET_FULL_RECT)
	_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_curtain.modulate.a = 0.0
	_curtain.visible = false
	layer.add_child(_curtain)


func _ready() -> void:
	main.world.below = self
	main.player.died.connect(func() -> void:
		_knocked = run != null
		if run:
			run.entered = false) # else it takes him for somebody who fell out of the walls, and puts him back
	var before: Callable = main.building.forbidden
	main.building.forbidden = func(at: Vector3) -> String:
		if inside():
			return "Nothing can be built in here"
		for id: String in entrances:
			var place: Vector3 = entrances[id].global_position
			if at.distance_to(place) < Entrance.REACH:
				return "Too close to the entrance"
		return before.call(at) if before.is_valid() else ""


func inside() -> bool:
	return run != null and run.entered


# --- What was reached -------------------------------------------------------

## What is kept for an isle:
##  clears: how often it was finished · solved: numbers of rooms · secrets: ways whose wall is open · taken: chambers whose
##  chest is empty · court: its door was opened · beaten · chest: the great chest is empty · rest: the day on which it wakes
static func _fresh() -> Dictionary:
	return { "clears": 0, "solved": [], "secrets": [], "taken": [], "court": false, "beaten": false, "chest": false, "rest": 0.0 }


func state_of(id: String) -> Dictionary:
	if not _states.has(id):
		_states[id] = _fresh()
	return _states[id]


func today() -> float:
	return main.sky.day if main.get("sky") else 0.0


## Days until it can be entered again; 0 when it is open.
func rests(id: String) -> float:
	return clampf(float(state_of(id)["rest"]) - today(), 0.0, float(rules.get("again_days", 3)))


func tier(id: String) -> int:
	return mini(int(state_of(id)["clears"]), int(rules.get("tiers", 4)) - 1)


func island(id: String) -> Node3D:
	for one: Node3D in main.world.sky_islands:
		if one.info["id"] == id and one.outer:
			return one
	return null


## How strong everything in there is: between the levels of the isle, and a little more each time.
func strength(id: String) -> int:
	var info: Dictionary = island(id).info
	var span: Array = info.get("level", [8, 12])
	return clampi(roundi((float(span[0]) + float(span[1])) * 0.5) + tier(id) * 2, 1, 30)


func arrangement(id: String, only: Array = []) -> Dictionary:
	var info: Dictionary = island(id).info
	return Plan.make(int(info.get("dice", 1)), int(state_of(id)["clears"]), strength(id), rules, only)


# --- Entrances --------------------------------------------------------------

## Where the entrance stands on an isle: at its place `dungeon`, or on level ground when the isle has none.
func spot_of(one: Node3D) -> Transform3D:
	var at: Vector3 = one.place("dungeon")
	if not at.is_finite():
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(one.info["id"])
		var best := -INF
		for i in 24: # the most level of some free spots
			var spot: Vector3 = one.land.open_spot(rng, 20.0, one.land.radius * 0.6, Vector2.ZERO, 0.985)
			var worth := -_steep(one.land, spot) + minf(one.land.field.room(Vector2(spot.x, spot.z)), 14.0) * 0.25
			if worth > best:
				best = worth
				at = spot
	at.y = one.height_at(at.x, at.z)
	var to: Vector3 = one.place("landing")
	if not to.is_finite():
		to = Vector3.ZERO
	var road: Array = one.land.meta.get("ways", {}).get("dungeon", []) if one.land else []
	for i in range(road.size() - 1, -1, -1): # the steps lead down to the road that comes here
		if Vector2(road[i][0] - at.x, road[i][1] - at.z).length() > 13.0:
			to = Vector3(road[i][0], at.y, road[i][1])
			break
	var way := Vector3(to.x - at.x, 0, to.z - at.z)
	return Transform3D(Basis(Vector3.UP, atan2(-way.x, -way.z) if way.length() > 1.0 else 0.0), at)


## How much the ground around a place goes up and down.
static func _steep(land: Node3D, at: Vector3) -> float:
	var most := 0.0
	for i in 16:
		var to := Vector2(at.x, at.z) + Vector2.from_angle(TAU * i / 8.0) * (6.0 if i < 8 else 11.0)
		most = maxf(most, absf(land.height_at(to.x, to.y) - at.y))
	return most


func _look_for_isles() -> void:
	var eye: Vector3 = main.player.global_position
	for one: Node3D in main.world.sky_islands:
		var id: String = one.info["id"]
		if not one.outer or entrances.has(id):
			continue
		if Vector2(eye.x - one.global_position.x, eye.z - one.global_position.z).length() < one.radius + NEAR:
			make_entrance(id)


func make_entrance(id: String) -> Entrance:
	if entrances.has(id):
		return entrances[id]
	var one := island(id)
	var door := Entrance.new()
	door.transform = spot_of(one)
	door.setup(main, self, id, one.info.get("biome", "dunes"))
	entrances[id] = door
	one.add_child(door)
	return door


## In front of an entrance, on the ground.
func threshold(id: String) -> Vector3:
	return make_entrance(id).threshold()


# --- In and out -------------------------------------------------------------

func _process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0 and main.player:
		_wait = 0.5
		_look_for_isles()
	if _knocked:
		_knocked = false
		_out.call_deferred(false)


func _physics_process(delta: float) -> void:
	if not inside() or busy:
		return
	main.creatures._next_guest = maxf(main.creatures._next_guest, 20.0) # nobody comes from outside
	_rest = maxf(_rest - delta, 0.0)
	var court: Node3D = run.court()
	if court == null or run.here != run.court_index() or run.state["beaten"]:
		return
	if not run.state["court"]:
		run.state["court"] = true
		main.progress.mark("dungeon " + isle)
	var at: Vector3 = court.to_local(main.player.global_position) - court.middle
	if not _fighting and _rest <= 0.0 and Vector2(at.x, at.z).length() < 14.0 and not _bosses().busy():
		_fighting = true
		var one := island(isle)
		_bosses().awaken(String(one.info.get("boss", "")), court.court(), court.FREE, run.level, tier(isle))
		if _bosses().busy():
			court.fight_light(true)
		else: # there is none: nobody shall be locked in because of that
			_won()


func _bosses() -> Node:
	if bosses == null:
		bosses = main.get("bosses")
		if bosses == null:
			bosses = StandIn.new()
			bosses.setup(main)
			add_child(bosses)
		bosses.beaten.connect(func(_boss: String, _tier: int) -> void: _won())
		bosses.withdrew.connect(func(_boss: String) -> void:
			_fighting = false
			_rest = 5.0
			if run and run.court():
				run.court().fight_light(false))
	return bosses


func _won() -> void:
	_fighting = false
	if run == null or run.state["beaten"]:
		return
	run.state["beaten"] = true
	if not main.progress.has("cleared " + isle): # quests count isles, not visits
		main.progress.note("dungeons cleared")
	var court: Node3D = run.court()
	if court:
		court.fight_light(false)
	if court and court.gate:
		court.gate.open()
		court.solved = true
		create_tween().tween_method(func(value: float) -> void: court.look.set_shader_parameter("power", value), 0.42, 1.0, 2.5)
	say("The way to the treasure is open")


func _fade(to: float) -> void:
	_curtain.visible = true
	var tween := create_tween()
	tween.set_process_mode(Tween.TWEEN_PROCESS_IDLE)
	tween.tween_property(_curtain, "modulate:a", to, FADE)
	await tween.finished
	if to <= 0.0:
		_curtain.visible = false


func _hold_player(on: bool) -> void:
	main.player.set_physics_process(not on)
	main.player.velocity = Vector3.ZERO
	main.building.busy = on


## Goes down into the dungeon of an isle. `only`: these rooms, for tests and pictures.
func enter(id: String, only: Array = []) -> void:
	if busy or run != null or rests(id) > 0.0 or island(id) == null:
		return
	busy = true
	if main.player.mount:
		main.creatures.dismount(true)
	_hold_player(true)
	main.hook.let_go() if main.hook else null
	if state_of(id)["rest"] > 0.0: # it has woken up again, with other rooms
		var clears: int = state_of(id)["clears"]
		_states[id] = _fresh()
		_states[id]["clears"] = clears
	isle = id
	var plan := arrangement(id, only)
	run = Run.new()
	var one := island(id)
	run.setup(main, self, plan, one.info.get("biome", "dunes"), strength(id), state_of(id))
	run.position = Vector3(one.global_position.x, ABOVE, one.global_position.z)
	add_child(run)
	run.begin(0)
	if _bosses().has_method("prepare"):
		_bosses().prepare(String(one.info.get("boss", "")))
	await _fade(1.0)
	while run and not (run.is_made(0) and run.is_made(1)):
		await get_tree().process_frame
	if run == null:
		return
	_take_friends()
	_indoors(true)
	_place_in(0)
	run.entered = true
	busy = false
	_hold_player(false)
	_page = PlanPage.new()
	_page.setup(run, self)
	if main.get("atlas") and main.atlas.page:
		main.atlas.page.add_child(_page)
	await get_tree().physics_frame
	await _fade(0.0)
	if run and main.get("hud"):
		say(run.theme["sign"])


func _place_in(index: int) -> void:
	var room: Room = run.rooms[index]
	main.player._put_back(room.to_global(room.start()))
	run.here = -1
	run.face(room)
	_friends_to(room)


## From the stone of light to a room further on.
func ride(index: int) -> void:
	if busy or run == null:
		return
	busy = true
	_hold_player(true)
	run.sound("tower_use", main.player.global_position, 2.0, 1.2)
	await _fade(1.0)
	while run and not run.is_made(index):
		await get_tree().process_frame
	if run == null:
		return
	_place_in(index)
	_hold_player(false)
	busy = false
	await _fade(0.0)


## Back up to the isle.
func leave() -> void:
	if busy or run == null:
		return
	busy = true
	_hold_player(true)
	await _fade(1.0)
	_out(true)
	await get_tree().physics_frame
	await _fade(0.0)


## Takes the rooms away. `walk`: the player is put before the entrance; otherwise he is there already, or will be.
func _out(walk: bool) -> void:
	if run == null:
		return
	var id := isle
	var old := run
	if bosses and bosses.busy() and bosses.has_method("send_away"):
		bosses.send_away()
	_fighting = false
	if old.rooms.has(old.here):
		old.rooms[old.here].leave()
	for foe: Node3D in main.creatures.all.duplicate():
		if foe.r.island != "dungeon":
			continue
		if foe.tamed(): # a guard that became a friend comes along
			foe.r.island = "home"
			foe.show_shield(0.0)
			_with.append(foe.r.uid)
		else:
			main.creatures.gone(foe)
	main.creatures.loot.collect_all()
	old.entered = false
	run = null
	isle = ""
	if _page and is_instance_valid(_page):
		_page.queue_free()
	_page = null
	_indoors(false)
	if walk or main.player.global_position.y > ABOVE - 200.0: # never left behind where the rooms were
		main.player._put_back(threshold(id))
		var door: Node3D = entrances[id]
		main.player._pivot.rotation = Vector3(-0.1, door.global_rotation.y, 0.0)
		main.player._pivot.snap()
	_hold_player(false)
	_friends_back(id)
	busy = false
	old.queue_free()
	if walk == false:
		_curtain.visible = false
		_curtain.modulate.a = 0.0
	_finish(id)


## Whoever beat the boss and opened the great chest is done with it for some days.
func _finish(id: String) -> void:
	var state := state_of(id)
	if state["beaten"] and state["chest"] and state["rest"] <= 0.0:
		state["clears"] = int(state["clears"]) + 1
		state["rest"] = today() + float(rules.get("again_days", 3))
		main.progress.note("dungeons finished")
	if entrances.has(id):
		entrances[id].refresh()


## Sun, sky, weather and the rest of the world are gone while one is inside.
func _indoors(on: bool) -> void:
	var look := {}
	if on:
		var theme: Dictionary = run.theme
		look = { "fog": Color(theme["fog"]), "density": float(theme["density"]), "ambient": Color(theme["ambient"]), "strength": 0.9 }
	main.atmosphere.indoors = look
	main.atmosphere._apply_time()
	main.world.visible = not on
	if main.get("sky"):
		main.sky.visible = not on
	for part: String in ["building", "ruins", "spire", "wrecks", "energy", "restoration"]:
		var node: Variant = main.get(part)
		if node is Node3D:
			node.visible = not on
	main.survival.shelter = threshold(isle) if on else Vector3.INF


# --- Friends ----------------------------------------------------------------

## Three friends that are with the player come along, unless they are too large. The others wait outside.
func _take_friends() -> void:
	_with.clear()
	for one: Node3D in main.creatures.friends():
		if not one.r.task in ["follow", "defend", "passive"] or one.leaving:
			continue
		var size: Array = one.info["size"]
		var fits: bool = float(size[0]) * one.r.scale() < 1.3 and float(size[1]) * one.r.scale() < 3.5
		if fits and one.alive() and _with.size() < int(rules.get("friends", 3)) and one.global_position.distance_to(main.player.global_position) < 40.0:
			_with.append(one.r.uid)
		else:
			_stayed[one.r.uid] = one.r.task
			_tell(one, "stay")


func _friends_to(room: Room) -> void:
	for i in _with.size():
		var one: Node3D = main.creatures.find(_with[i])
		if one and one.alive():
			one.appear(room.to_global(room.start() + Vector3([-1.6, 1.6, 0.0][i % 3], 0.2, 0.4 if i < 2 else 2.2)))


func _friends_back(id: String) -> void:
	var door: Entrance = make_entrance(id)
	for i in _with.size():
		var one: Node3D = main.creatures.find(_with[i])
		if one:
			one.appear(door.threshold() + door.global_basis * Vector3([-2.0, 2.0, 0.0][i % 3], 0.3, -1.6 * (i / 3) - 1.0))
			if one.r.task == "stay": # out here, not where it was told so
				one.set_nest(one.global_position)
	_with.clear()
	for uid: String in _stayed:
		var one: Node3D = main.creatures.find(uid)
		if one and one.r.task == "stay":
			_tell(one, _stayed[uid])
	_stayed.clear()


## One that is beaten has to stay so until it recovers.
func _tell(one: Node3D, task: String) -> void:
	if one.alive():
		one.set_task(task)
	else:
		one.r.task = task


## Whether a friend waits outside while the player is in the halls.
func waits(uid: String) -> bool:
	return inside() and _stayed.has(uid)


# --- What one finds ---------------------------------------------------------

func say(text: String) -> void:
	main.building.message.emit(text)


func moved(_room: Room) -> void:
	pass


func room_solved(of: Run, _room: Room) -> void:
	main.progress.note("dungeon rooms")
	say("All signs shine. The great door can be opened" if of.all_solved() else "A sign over the great door shines")


func secret_found() -> void:
	main.progress.note("dungeon secrets")
	say("Something was hidden here")


## A roll of a list of loot, without things that this version of the game does not know.
func _roll(table: Dictionary, more := 1.0) -> Dictionary:
	var known := {}
	for thing: String in table:
		if not main.building.item(thing).is_empty():
			known[thing] = table[thing]
	var found: Dictionary = Loot.roll(known, _rng)
	for thing: String in found:
		found[thing] = maxi(roundi(int(found[thing]) * more), 1)
	return found


func give_secret(chest: Node3D) -> void:
	_drop(_roll(rules["loot"]["secret"], 1.0 + 0.25 * tier(isle)), chest)


## The great chest: something of everybody, of this biome, seeds, and often a charm that is still missing.
func chest_loot(id: String) -> Dictionary:
	var loot: Dictionary = rules["loot"]
	var much := 1.0 + 0.4 * tier(id)
	var things := _roll(loot["chest"], much)
	for table: Dictionary in [loot["biomes"].get(island(id).info.get("biome", ""), {}), loot["seeds"]]:
		var more := _roll(table, much)
		for thing: String in more:
			things[thing] = int(things.get(thing, 0)) + int(more[thing])
	for far: String in loot["far"]: # what grows on an isle that this sky does not have is found here only
		if island(far) == null:
			things[loot["far"][far]] = roundi(_rng.randi_range(int(loot["far_much"][0]), int(loot["far_much"][1])) * much)
	for i in tier(id):
		var more := _roll(loot["tier"])
		for thing: String in more:
			things[thing] = int(things.get(thing, 0)) + int(more[thing])
	var chances: Array = loot["rare_chance"]
	if _rng.randf() < float(chances[mini(tier(id), chances.size() - 1)]):
		var missing: Array = loot["rare"].filter(func(thing: String) -> bool:
			return not main.building.item(thing).is_empty() and main.building.count(thing) <= 0 and not _wears(thing))
		if not missing.is_empty():
			things[missing[_rng.randi_range(0, missing.size() - 1)]] = 1
		else:
			things["charged_crystal"] = int(things.get("charged_crystal", 0)) + 4
	return things


func _wears(thing: String) -> bool:
	var charms: Variant = main.hook.get("charms") if main.hook else null
	return charms != null and charms.get("worn") is Array and charms.worn.has(thing)


func give_chest(chest: Node3D) -> void:
	_drop(chest_loot(isle), chest)


func _drop(things: Dictionary, from: Node3D) -> void:
	main.creatures.loot.drop(things, from, 0.7, false)
	var names := PackedStringArray()
	for thing: String in things:
		names.append("%d %s" % [things[thing], String(main.building.item(thing)["name"]).to_lower()])
	say("In the chest: " + ", ".join(names))


# --- What the world asks ----------------------------------------------------

func dark_at(at: Vector3) -> float:
	return 1.0 if run != null and at.y > ABOVE - 200.0 else -1.0


func water_level(at: Vector3) -> float:
	return run.water_level(at)


# --- Saving -----------------------------------------------------------------

func save_data() -> Dictionary:
	var rows := {}
	for id: String in _states:
		if _states[id] != _fresh():
			rows[id] = _states[id].duplicate(true)
	return { "isles": rows, "inside": isle, "with": _with.duplicate(), "stayed": _stayed.duplicate() }


func load_data(data: Dictionary) -> void:
	_states.clear()
	var rows: Variant = data.get("isles")
	for id: Variant in rows if rows is Dictionary else {}:
		if not id is String or not rows[id] is Dictionary:
			continue
		var row: Dictionary = rows[id]
		var state := _fresh()
		state["clears"] = clampi(int(Save.number(row.get("clears"), 0.0)), 0, 9999)
		state["rest"] = maxf(Save.number(row.get("rest"), 0.0), 0.0)
		for key: String in ["court", "beaten", "chest"]:
			state[key] = row.get(key) is bool and row[key]
		for key: String in ["solved", "secrets", "taken"]:
			for number: Variant in Save.list(row.get(key)):
				if (number is float or number is int) and number >= 0 and number < 200 and not state[key].has(int(number)):
					state[key].append(int(number))
		_states[id] = state
		if state["beaten"] or state["clears"] > 0: # homes of before did not always note it
			main.progress.mark("cleared " + id)
	for id: String in entrances:
		entrances[id].refresh()
	var waiting: Variant = data.get("stayed")
	_stayed.clear()
	for uid: Variant in waiting if waiting is Dictionary else {}:
		if uid is String and waiting[uid] in ["follow", "defend", "passive"]:
			_stayed[uid] = waiting[uid]
	_with.clear()
	for uid: Variant in Save.list(data.get("with")):
		if uid is String:
			_with.append(uid)
	var id: Variant = data.get("inside")
	if id is String and id != "" and island(id) != null:
		_wake_before(id)
	elif not _stayed.is_empty() or not _with.is_empty():
		_with.clear()
		_stayed.clear()


## The home was left while the player was in a dungeon: he stands before its entrance.
func _wake_before(id: String) -> void:
	var one := island(id)
	_hold_player(true)
	one.land.finish()
	make_entrance(id)
	main.player.global_position = threshold(id) + Vector3.UP * 0.3
	await get_tree().physics_frame
	await get_tree().physics_frame
	main.player._put_back(threshold(id))
	_hold_player(false)
	_friends_back(id)
	_finish(id)
	say("You come to at the entrance. What you have solved stays solved")
