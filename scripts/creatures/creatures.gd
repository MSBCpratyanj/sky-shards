extends Node3D
## All creatures, wild and tamed: fills the islands with them, lets the player tame, equip, ride
## and command them, and keeps them in the save. The species are described in data/species.json,
## one animal is creatures/creature.gd, what it does to others is creatures/moves.gd.

signal message(text: String)
signal prompt_changed(rows: Array) ## lines beside the crosshair, see hud.gd
signal card_changed(card: Dictionary) ## about the creature that the player looks at; {} = none
signal mount_changed(info: Dictionary) ## about the one that is ridden; {} = none
signal page_wanted(creature: Node3D) ## opens the creature screen
signal bonded(creature: Node3D)
signal noted(species: String, what: String) ## seen, tamed, beaten, ridden, born: for progress.gd
signal changed ## friends, saddles or the bestiary
signal loved(at: Vector3) ## hearts
signal dust(at: Vector3, much: bool)
signal smoke(at: Vector3)
signal struck(at: Vector3)
signal leaves(at: Vector3)
signal crumbled(at: Vector3)
signal hatched(at: Vector3) ## a young one breaks its shell
signal powered(at: Vector3, warm: bool) ## a friend drives a machine

const Gfx = preload("res://scripts/core/gfx.gd")
const Controls = preload("res://scripts/core/controls.gd")
const Modes = preload("res://scripts/saves/modes.gd")
const Keys = preload("res://scripts/core/keys.gd")
const Save = preload("res://scripts/saves/save_game.gd")
const Creature = preload("res://scripts/creatures/creature.gd")
const Record = preload("res://scripts/creatures/record.gd")
const Rig = preload("res://scripts/creatures/rig.gd")
const Species = preload("res://scripts/creatures/species.gd")
const Moves = preload("res://scripts/creatures/moves.gd")
const Work = preload("res://scripts/creatures/work.gd")
const Jobs = preload("res://scripts/creatures/jobs.gd")
const Boosts = preload("res://scripts/creatures/boosts.gd")
const Nests = preload("res://scripts/creatures/nests.gd")
const Passing = preload("res://scripts/creatures/passing.gd")
const Loot = preload("res://scripts/weapons/loot.gd")
const Props = preload("res://scripts/world/world_props.gd")
const Style = preload("res://scripts/ui/hud_style.gd")

const REACH := 5.0
const PRESSED := 6 ## the grass shader bends away from this many creatures
const HOME_WILD := 6 ## friendly ones on the home island
const HOME_LEVEL := [1, 3]
const DARK := 0.75 ## of the night, before hostile ones come to the home island
const GUESTS := 2 ## at the same time
const RESPAWN := 100.0 ## seconds until an empty place is filled again
const MOST_FRIENDS := 40
const YOUNG_PRICE := 3 ## of its favourite food
const YOUNG_PAUSE := 600.0
const HUNGRY := 30.0 ## a friend with less food than this asks for some

var all: Array[Creature] = []
var absent: Array[Record] = [] ## friends that are on an expedition or at an outpost; they have no body here
var companions: Node ## companions.gd: mastery and who is away; null in small tests
var weapons: Node ## weapons.gd: what the player fights with; null in small tests
var storm := 0.0 ## 0..1, how bad the weather is
var gear: Array[Dictionary] = [] ## saddles that nobody wears: { uid, species, tier, wear }
var seen := {} ## the bestiary: species -> { tamed, beaten, ridden }
var rider := { "level": 1, "xp": 0.0 }
var target: Creature ## the one the player looks at
var guarded := 0.0 ## seconds that the player takes half the harm
var moves: Moves
var passing: Passing ## what a beaten creature turns into
var loot: Loot ## what it leaves
var jobs := Jobs.new(self) ## crates, machines and plants for friends with a job
var nests: Nests ## the eggs
var boosts: Boosts ## what a mount does at the press of a key
var last_mount := ""
var spawning := true ## tests turn this off

var _player: CharacterBody3D
var _world: Node3D
var _building: Node3D
var _atmosphere: Node
var _rows: Array = []
var _ride_time := 0.0
var _rng := RandomNumberGenerator.new()
var _numbers := 0
var _rigs := {} # species -> models that wait to be used again
var _filled := {} # place -> seconds until a new one may come
var _next_guest := 14.0
var _show_again := 0.0
var _card := {}
var _tool := "" # what the player shows in the hand
var _warned := false
var _jump_off := 0.0
var _riding := false
var _harvests: Array[Node] = [] # looked up now and then
var _harvest_age := 99.0


## Of the lake at this place, see world.gd.
func water_level(at: Vector3) -> float:
	return _world.water_level(at)


func lava_level(at: Vector3) -> float:
	return _world.lava_level(at)


func setup(player: CharacterBody3D, world: Node3D, building: Node3D, atmosphere: Node) -> void:
	_player = player
	_world = world
	_building = building
	_atmosphere = atmosphere


func _ready() -> void:
	_rng.randomize()
	moves = Moves.new()
	moves.setup(self, _player, _building, _world)
	add_child(moves)
	moves.struck.connect(struck.emit)
	passing = Passing.new()
	add_child(passing)
	loot = Loot.new()
	loot.setup(_player, _building)
	add_child(loot)
	nests = Nests.new()
	nests.setup(self)
	add_child(nests)
	boosts = Boosts.new()
	boosts.setup(self, _player)
	add_child(boosts)
	_building.harvested.connect(_on_harvested)
	_player.died.connect(func() -> void:
		thrown_off()
		_next_guest = 40.0
		for creature in all:
			if creature.night_guest:
				creature.leave()
			elif creature.hostile():
				creature.calm_down())
	_player.fell.connect(thrown_off)
	for island: Node3D in _world.sky_islands:
		island.settled.connect(_on_settled.bind(island))
	populate()


## A large island can be walked on from now on, see world_sky_island.gd.
func _on_settled(island: Node3D) -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	for creature in all:
		if creature.get_parent() == island:
			creature.process_mode = Node.PROCESS_MODE_INHERIT
	populate()


# --- Filling the islands ----------------------------------------------------

func places() -> Array[String]:
	var list: Array[String] = ["home"]
	for island: Node3D in _world.sky_islands:
		list.append(island.info["id"])
	return list


func _island(place: String) -> Node3D:
	for island: Node3D in _world.sky_islands:
		if island.info["id"] == place:
			return island
	return null


func _wanted(place: String, hostile: bool) -> int:
	if place == "home":
		return 0 if hostile else HOME_WILD # hostile ones come by night, see _guests()
	if not _island(place).solid:
		return 0
	return int(_island(place).info.get("wild", [2, 1])[1 if hostile else 0])


func populate() -> void:
	for place in places():
		for hostile: bool in [false, true]:
			while _count(place, hostile) < _wanted(place, hostile):
				if spawn_wild(place, hostile) == null:
					break


func _count(place: String, hostile: bool) -> int:
	return all.filter(func(c: Creature) -> bool: return not c.tamed() and not c.night_guest and not c.apart and c.alive() and c.r.island == place and Species.hostile(c.info) == hostile).size()


## One more of a kind that lives there and is not there in full number yet. Kinds that the player
## has not tamed are more likely, so that all of them turn up in time.
func spawn_wild(place: String, hostile: bool) -> Creature:
	var kinds := {}
	var sum := 0.0
	var also: Dictionary = _island(place).info.get("lives", {}) if place != "home" else {} # the isles of the outer sky say it themselves
	for id in Species.order():
		var info := Species.get_info(id)
		var most := int(info["lives"].get(place, also.get(id, 0)))
		if most == 0 or Species.hostile(info) != hostile or not Species.has_model(id):
			continue
		var here := all.filter(func(c: Creature) -> bool: return c.r.species == id and not c.tamed() and c.r.island == place).size()
		if here >= most:
			continue
		kinds[id] = float(most) * (1.0 if seen.get(id, {}).get("tamed", 0) > 0 else 1.8) / (1.0 + here * 2.0)
		sum += kinds[id]
	var pick := _rng.randf() * sum
	for id: String in kinds:
		pick -= kinds[id]
		if pick <= 0.0:
			var island := _island(place)
			var spot := Vector3.ZERO
			for attempt in 6: # not next to another one, nor in front of the player
				spot = island.to_global(island.open_spot(_rng)) if island else _world.open_spot(_rng)
				if around(spot, 4.0).is_empty() and (_player.global_position.distance_to(spot) > 20.0 or born_now()):
					break
			var span: Array = island.info.get("level", [2, 5]) if island else HOME_LEVEL
			return add_wild(id, place, spot, _rng.randi_range(int(span[0]), int(span[1])))
	return null


func born_now() -> bool:
	return Engine.get_physics_frames() < 200


func add_wild(id: String, place: String, at: Vector3, level: int) -> Creature:
	var record: Record = Record.make(id, new_uid(), _rng, level)
	record.island = place
	record.yaw = _rng.randf() * TAU
	return _add(record, at)


func new_uid() -> String:
	_numbers += 1
	return "%d-%x" % [_numbers, _rng.randi()]


func _add(record: Record, at: Vector3) -> Creature:
	var creature := Creature.new()
	creature.setup(self, _player, record)
	var island := _island(record.island) if not record.tamed else null
	(island if island else self).add_child(creature)
	if island and not island.solid: # it would fall
		creature.process_mode = Node.PROCESS_MODE_DISABLED
	creature.global_position = at
	if not record.home.is_finite():
		creature.set_nest(at)
	all.append(creature)
	return creature


func find(uid: String) -> Creature:
	for creature in all:
		if creature.r.uid == uid:
			return creature
	return null


func friends() -> Array[Creature]:
	return all.filter(func(c: Creature) -> bool: return c.tamed() and not c.leaving)


## Friends here and elsewhere, and those who are still in their egg.
func family() -> int:
	return friends().size() + absent.size() + nests.eggs.size()


func away(uid: String) -> Record:
	for record in absent:
		if record.uid == uid:
			return record
	return null


## Who a friend is, wherever it is; null for strangers.
func known(uid: String) -> Record:
	var here := find(uid)
	return here.r if here != null and here.tamed() and not here.leaving else away(uid)


## Why a friend cannot leave now, or "".
func leave_problem(c: Creature) -> String:
	if c == null or not c.tamed() or c.leaving:
		return "It is not here"
	if not c.r.adult():
		return "%s is still too young" % c.title()
	if c.ridden or _player.mount == c:
		return "Get off %s first" % c.title()
	if not c.alive():
		return "%s has to recover first" % c.title()
	if c.eating():
		return "%s is eating" % c.title()
	return ""


## It leaves the world: only its record is kept until come_home(). The things in its bag stay here.
func send_off(c: Creature) -> bool:
	if leave_problem(c) != "":
		return false
	unload(c)
	c.calm_down()
	c.r.task = "stay"
	c.r.place = Vector3.INF
	c.r.home = Vector3.INF
	all.erase(c)
	absent.append(c.r)
	if target == c:
		target = null
		card_changed.emit({})
	dust.emit(c.middle(), true)
	c.queue_free()
	changed.emit()
	return true


## Back beside the workbench. Null if it was not away.
func come_home(uid: String) -> Creature:
	var record := away(uid)
	if record == null:
		return null
	absent.erase(record)
	var here := find(uid)
	if here != null: # never twice
		return here
	var creature := _add(record, base())
	var spot := creature.ground(base() + Vector3(_rng.randf_range(-3, 3), 0, _rng.randf_range(-3, 3)), 4.0, 8.0)
	creature.global_position = spot if spot.is_finite() else base()
	creature.set_nest(creature.global_position)
	creature.cheer(3.0)
	changed.emit()
	return creature


## What technologies and masters add, see progress.gd.
func bonus(key: String) -> float:
	return _building.bonus(key)


func deed(c: Creature, what: String, amount := 1.0) -> void:
	if companions and c != null and c.tamed():
		companions.deed(c.r, what, amount)


## Whether it is a master with this ability, see data/companions.json.
func masters(c: Creature, ability: String) -> bool:
	return companions != null and c.r.rank >= 3 and c.r.tamed and companions.extra(c.r.species) == ability


## How fast it works: 1 = as fast as any.
func work_speed(c: Creature) -> float:
	return (1.0 + bonus("work")) * (1.0 + (companions.gain(c.r, "work") if companions else 0.0))


func has_glow() -> bool:
	return Gfx.is_forward() # the fallback renderer has a small light limit


func night() -> float:
	return _atmosphere.night_amount() if _atmosphere else 0.0


# --- Models are used again --------------------------------------------------

func take_rig(species: String) -> Rig:
	if not _rigs.get(species, []).is_empty():
		return _rigs[species].pop_back()
	var rig := Rig.new()
	rig.setup(Species.get_info(species))
	return rig


func keep_rig(rig: Rig) -> void:
	var waiting: Array = _rigs.get_or_add(rig.id, [])
	if waiting.size() >= 2:
		rig.queue_free()
		return
	for key: String in ["flight", "buried", "climb", "kneel", "sleep", "eat", "dazed", "dying", "falling", "joy", "alert"]:
		rig.set(key, 0.0)
	waiting.append(rig)


## Creatures on the islands give their models back after this node has left the tree, so what is left is freed at the end.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for species: String in _rigs:
			for rig: Variant in _rigs[species]:
				if is_instance_valid(rig):
					rig.free()


func _exit_tree() -> void:
	if is_queued_for_deletion() or not is_inside_tree() or get_tree().current_scene == null:
		for species: String in _rigs:
			for rig: Rig in _rigs[species]:
				rig.free()
		_rigs.clear()


# --- Every step -------------------------------------------------------------

func _physics_process(delta: float) -> void:
	var dark := night()
	guarded = maxf(guarded - delta, 0.0)
	_harvest_age += delta
	for creature in all.duplicate():
		creature.think(delta, dark)
	_recover(delta)
	if spawning:
		_until_refill -= delta
		if _until_refill <= 0.0:
			_until_refill = 1.0
			_refill(1.0)
		_guests(delta, dark)
	_discover()
	_jump_off -= delta
	if _player.mount == null:
		_aim()
		_make_room()
	else:
		_building.claimed = false
		_in_the_saddle(delta)
	_show(delta)


func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var dark := night()
	var close: Array[Creature] = []
	var danger := false
	for creature in all.duplicate():
		creature.move(delta, camera.global_position, dark)
		if creature.alive():
			var distance: float = creature.global_position.distance_to(camera.global_position)
			if distance < 18.0 and close.size() < PRESSED and creature.aloft < 0.5:
				close.append(creature)
			danger = danger or creature.dangerous() and distance < 16.0
	_player.draw_rider(delta)
	var spots := PackedVector4Array()
	for creature in close:
		var at := creature.global_position
		spots.append(Vector4(at.x, at.y, at.z, 0.35 + creature.radius() * 0.9))
	_world.press_grass(spots)
	var tool: String = (_building.in_use if _building.in_use != "" else _building.held_item()) if _player.mount == null else ""
	if weapons and _player.mount == null and _building.in_use == "" and weapons.held() == "" and (tool == "" or weapons.in_hand(false) != ""):
		tool = weapons.in_hand(danger)
	if _building.count(tool) < 1:
		tool = ""
	if tool != _tool:
		_tool = tool
		_player.hold(Props.in_hand(tool))


var _until_refill := 0.0


func _refill(delta: float) -> void:
	for place in places():
		for hostile: bool in [false, true]:
			var key := "%s %s" % [place, hostile]
			if _count(place, hostile) >= _wanted(place, hostile):
				_filled[key] = RESPAWN
				continue
			_filled[key] = float(_filled.get(key, RESPAWN)) - delta
			if _filled[key] <= 0.0:
				_filled[key] = RESPAWN
				spawn_wild(place, hostile)


## Hostile ones that come to the home island in the dark.
func _guests(delta: float, dark: float) -> void:
	if Modes.number("guests") <= 0.0: # those that are there go away, too
		for creature in all:
			if creature.night_guest and not creature.tamed():
				creature.leave()
		return
	if dark < DARK:
		return
	_next_guest -= delta
	if _next_guest > 0.0:
		return
	_next_guest = _rng.randf_range(30.0, 45.0) * (0.7 if storm > 0.6 else 1.0) / Modes.number("guests")
	if all.filter(func(c: Creature) -> bool: return c.night_guest).size() >= GUESTS or _player.flying:
		return
	var at := _dark_place()
	if not at.is_finite():
		_next_guest = 3.0
		return
	var kinds := Species.order().filter(func(id: String) -> bool:
		var info := Species.get_info(id)
		return Species.hostile(info) and info["lives"].has("home") and Species.has_model(id))
	var weights := PackedFloat32Array()
	for id: String in kinds:
		weights.append(float(Species.get_info(id)["lives"]["home"]))
	if kinds.is_empty():
		return
	guest(kinds[_rng.rand_weighted(weights)], at)


func guest(id: String, at: Vector3) -> Creature:
	var level := _rng.randi_range(1, 2 + int(rider["level"]) / 2)
	var record: Record = Record.make(id, new_uid(), _rng, level)
	record.hunger = 30.0
	var creature := _add(record, at)
	creature.night_guest = true
	smoke.emit(at + Vector3.UP * 0.6)
	if not _warned:
		_warned = true
		message.emit("Something moves in the dark. Lamps and fires keep it away")
	return creature


## Open ground in the dark, some way from the player. INF if none was found.
func _dark_place() -> Vector3:
	for attempt in 12:
		var way := Vector3.FORWARD.rotated(Vector3.UP, _rng.randf() * TAU) * _rng.randf_range(13.0, 20.0)
		var above := _player.global_position + way + Vector3.UP * 9.0
		var hit := _ray(above, above + Vector3.DOWN * 18.0)
		if hit.is_empty() or hit["normal"].y < 0.8 or hit["collider"].is_in_group("harvestable") or hit["collider"].has_meta("part") or hit["collider"].has_meta("belongs_to"):
			continue
		var at: Vector3 = hit["position"]
		if not lit(at) and _world.drifting_at(at) == null and not (companions and companions.watched(at)):
			return at
	return Vector3.INF


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1, [_player.get_rid()]))


## Friends that were beaten come back to the base after a rest.
func _recover(delta: float) -> void:
	for creature in all:
		if creature.r.dead_for > 0.0 and creature.state == Creature.Do.OUT:
			creature.r.dead_for -= delta
			if creature.r.dead_for <= 0.0:
				var at := base() + Vector3(_rng.randf_range(-3, 3), 0, _rng.randf_range(-3, 3))
				var ground := creature.ground(at, 4.0, 8.0)
				creature.wake_up(ground if ground.is_finite() else base())
				message.emit("%s has recovered, and waits at home" % creature.title())
				changed.emit()


func _discover() -> void:
	if Engine.get_physics_frames() % 20 != 0:
		return
	for creature in all:
		if creature.alive() and not creature.apart and not seen.has(creature.r.species) and creature.global_position.distance_to(_player.global_position) < 14.0:
			seen[creature.r.species] = { "tamed": 0, "beaten": 0, "ridden": false }
			noted.emit(creature.r.species, "seen")
			message.emit("New in the bestiary: %s" % creature.info["name"])
			_rider_learns(15.0)
			changed.emit()


## Large creatures are not walked through.
func _make_room() -> void:
	for creature in all:
		if not creature.alive() or creature.apart or creature.radius() < 0.3 or creature.buried:
			continue
		var way := _player.global_position - creature.global_position
		var gap := creature.radius() * 0.75 + 0.35
		if way.y > -1.6 and way.y < float(creature.info["size"][1]) * 0.8 and Vector2(way.x, way.z).length() < gap:
			var flat := Vector3(way.x, 0, way.z)
			flat = flat.normalized() if flat.length() > 0.01 else Vector3.BACK
			_player.nudge(flat * minf(gap - Vector2(way.x, way.z).length(), 0.10))


# --- Questions that creatures ask -------------------------------------------

func around(at: Vector3, reach: float) -> Array[Node3D]:
	var list: Array[Node3D] = []
	for creature in all:
		if creature.global_position.distance_squared_to(at) < (reach + 1.0) * (reach + 1.0):
			list.append(creature)
	return list


func can_be_hurt(who: Node3D) -> bool:
	if who == _player:
		return _player.health > 0.0
	return who.alive() and (not who.buried or who.ridden)


func radius_of(who: Node3D) -> float:
	return 0.35 if who == _player else who.radius()


func lit(at: Vector3) -> bool:
	return (_building.light_near(at) != null or _building.upgrade.glows(at)) and night() > 0.05 or _lantern_shines(at)


func _lantern_shines(at: Vector3) -> bool:
	for creature in all:
		if creature.lantern and creature.alive() and creature.global_position.distance_to(at) < (16.0 if masters(creature, "everlight") else 8.0):
			return true
	return false


func lantern_near(at: Vector3, except: Creature) -> bool:
	return all.any(func(c: Creature) -> bool: return c != except and c.lantern and c.global_position.distance_to(at) < 10.0)


## A hostile creature close to a place that is after somebody.
func threat_near(at: Vector3, reach: float) -> Creature:
	var best: Creature = null
	for creature in all:
		if creature.dangerous() and creature.foe != null and not creature.buried and creature.r.progress <= 0.0:
			var distance := creature.global_position.distance_to(at)
			if distance < reach:
				reach = distance
				best = creature
	return best


func _harvestables() -> Array[Node]:
	if _harvest_age > 2.0:
		_harvest_age = 0.0
		_harvests = get_tree().get_nodes_in_group("harvestable")
	return _harvests


func harvests_near(at: Vector3, reach: float) -> Array:
	return _harvestables().filter(func(b: Variant) -> bool:
		return is_instance_valid(b) and b.is_in_group("harvestable") and Vector2(b.global_position.x - at.x, b.global_position.z - at.z).length() < reach + 0.5 and absf(b.global_position.y - at.y) < 5.0)


func bushes_near(at: Vector3, reach: float) -> Array:
	return harvests_near(at, reach).filter(func(b: Node3D) -> bool: return b.has_method("ripe"))


func tree_near(at: Vector3, reach: float) -> bool:
	return harvests_near(at, reach).any(func(b: Node3D) -> bool: return b.get_meta("resource", "") == "wood" and not b.has_method("ripe"))


## The nearest tree that a wild one can hide under, INF if there is none.
func shelter(c: Creature) -> Vector3:
	var best := Vector3.INF
	for body: Node3D in harvests_near(c.global_position, 16.0):
		if body.get_meta("resource", "") == "wood" and not body.has_method("ripe") and body.global_position.distance_to(c.nest()) < 20.0:
			if not best.is_finite() or body.global_position.distance_to(c.global_position) < best.distance_to(c.global_position):
				best = body.global_position
	return best


func nearest_harvest(at: Vector3, resource: String, reach: float, who: Creature) -> Node3D:
	_world.wake(at, reach) # far from the player nothing can be gathered otherwise
	_harvest_age = 9.0
	var best: Node3D = null
	for body: Node3D in harvests_near(at, reach):
		if body.get_meta("resource", "") != resource or body.has_method("ripe") != (resource == "berry") or resource == "berry" and not body.ripe():
			continue
		var other: String = body.get_meta("wanted", "")
		if other != "" and other != who.r.uid and find(other) != null and find(other).r.task == "gather":
			continue
		if best == null or body.global_position.distance_to(who.global_position) < best.global_position.distance_to(who.global_position):
			best = body
	if best:
		best.set_meta("wanted", who.r.uid)
	return best


## Where friends bring things: a workbench, or the beacon in the middle of the home island. For `who` works far away, on an
## isle of the outer sky, it is the workbench there, or else the place where it was told to stay.
func base(who: Creature = null) -> Vector3:
	var best := Vector3(3.0, 0.1, 3.0)
	var least := INF
	for part: Node3D in _building.placed_parts():
		if part.get_meta("part") == "workbench":
			var gap := part.global_position.distance_to(who.global_position) if who else 0.0
			if gap < least:
				least = gap
				best = part.global_position + part.global_basis.z * 1.6
			if who == null:
				return best
	if who and best.distance_to(who.global_position) > 600.0:
		return who.nest()
	return best


func free_spot(at: Vector3, who: Creature, reach: float) -> Vector3:
	for length: float in [reach, reach + 1.2]:
		for i in 8:
			var spot := who.ground(at + Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 8.0) * length, 3.0, 4.0)
			if spot.is_finite() and _room_at(spot, who.radius()):
				return spot
	return Vector3.INF


func _room_at(at: Vector3, radius: float) -> bool:
	var ball := SphereShape3D.new()
	ball.radius = maxf(radius * 0.8, 0.3)
	var room := PhysicsShapeQueryParameters3D.new()
	room.shape = ball
	room.transform.origin = at + Vector3.UP * (ball.radius + 0.35)
	room.collision_mask = 1
	room.exclude = [_player.get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(room, 1).is_empty()


## Friends walk behind and beside the player, each in its own place.
func place_beside_player(creature: Creature) -> Vector3:
	var group := friends().filter(func(c: Creature) -> bool: return c.r.task in ["follow", "defend", "passive"] and not c.ridden and c.alive())
	var index := group.find(creature)
	var angle := PI * 0.5 + (index % 2 * 2 - 1) * (0.5 + 0.45 * (index / 2 % 3))
	var facing: float = _player.get_camera().global_rotation.y if _player.get_camera() else 0.0
	var away := 1.7 + creature.radius() * 1.3 + 1.5 * (index / 2) + (radius_of(_player.mount) if _player.mount else 0.0)
	return _player.global_position + _player.velocity * 0.25 + Vector3(cos(angle), 0, sin(angle)).rotated(Vector3.UP, facing) * away


## Free ground close to the player, preferably behind the camera. INF if there is none.
func spot_near_player(creature: Creature) -> Vector3:
	var facing: float = _player.get_camera().global_rotation.y if _player.get_camera() else 0.0
	for length: float in [2.6 + creature.radius(), 2.0 + creature.radius(), 4.4 + creature.radius()]:
		for angle: float in [0.0, 0.6, -0.6, 1.2, -1.2, 2.0, -2.0, PI]:
			var at := creature.ground(_player.global_position + Vector3.BACK.rotated(Vector3.UP, facing + angle) * length, 1.6, 2.6)
			if at.is_finite() and _room_at(at, creature.radius()) and _ray(_player.global_position + Vector3.UP * 1.2, at + Vector3.UP * 1.2).is_empty():
				return at
	return Vector3.INF


# --- The player and them ----------------------------------------------------

func _aim() -> void:
	var before := target
	target = null
	var rows := []
	var strike_at: Creature = null
	var weapon: String = weapons.held() if weapons else ""
	if Controls.active() and not _building.busy:
		if not _building.wants_use():
			target = _in_view()
		if weapons:
			strike_at = _in_front(weapons.reach(weapons.ready_one()))
	_building.claimed = strike_at != null or weapon != ""
	if target != null:
		rows = _choices(target)
		if Input.is_action_just_pressed("use"):
			use(target)
		elif target.tamed() and _building.held().is_empty() and Input.is_action_just_pressed("switch_material"):
			_order(target)
		elif not _building.raises() and Input.is_action_just_pressed("raise_part") and (target.tamed() or target.dazed()):
			feed(target)
	elif before != null:
		card_changed.emit({})
	if weapons and Controls.active() and not _building.busy:
		var victim := strike_at if strike_at else (target if weapon != "" and target and not target.tamed() and target.alive() and weapons.reaches(weapon, target) else null)
		if victim and not weapons.ranged(weapon) and (victim.hostile() or weapon != ""):
			rows.append([Keys.glyph("break_block"), _strike_text(victim.info), 0, "", false])
		weapons.step(strike_at, target)
	if Controls.active() and not _building.busy:
		if Input.is_action_just_pressed("call_creatures"):
			call_friends()
		if Input.is_action_just_pressed("creature_attack"):
			command_attack(strike_at if strike_at else _far_foe())
		if Input.is_action_just_pressed("creature_page"):
			page_wanted.emit(target)
	_say(rows)


func _say(rows: Array) -> void:
	if rows != _rows:
		_rows = rows
		prompt_changed.emit(rows)


## What can be done with a creature, as prompt lines. For a friend: the one thing that matters now, and its page. The keys
## to ride, feed and wait work all the time.
func _choices(c: Creature) -> Array:
	var rows := []
	var use_key := Keys.glyph("use")
	if c.tamed():
		var food := best_food(c)
		if c.r.hunger < HUNGRY and food != "" and not _building.raises():
			rows.append([Keys.glyph("raise_part"), "Feed %s" % _building.item(food)["name"].to_lower(), 0, "", false])
		elif c.r.ride_problem() == "":
			rows.append([use_key, "Ride", 0, "", false])
		elif c.r.adult() and c.r.saddle.is_empty() and saddle_for(c) != {}:
			rows.append([use_key, "Put the saddle on", 0, "", false])
		elif _building.held().is_empty():
			rows.append([Keys.glyph("switch_material"), "Stay here" if c.r.task == "follow" else "Come along", 0, "", false])
		rows.append([Keys.glyph("creature_page"), "Look after %s" % c.title(), 0, "", false])
		return rows
	if not c.alive():
		return rows
	var food := best_food(c)
	if c.taming.ready():
		if food != "":
			rows.append([use_key, "Offer %s" % food, 0, "", false])
		else:
			rows.append(["", "It would like %s" % Species.food_of(c.info), 0, Species.food_of(c.info), true])
	elif not c.taming.gift().is_empty():
		var short := missing(c.taming.gift())
		rows.append([use_key, "Give %s" % _list(c.taming.gift()), 0, "", false] if short == "" else ["", "Not enough %s" % _building.item(short)["name"].to_lower(), 0, short, true])
	elif c.hostile() and c.info["tame"]["way"] == "bait" and not c.eating():
		rows.append([use_key, "Throw it some meat", 0, "", false] if int(_building.inventory.get("meat", 0)) > 0 else ["", "Needs some meat as bait", 0, "meat", true])
	return rows


static func _list(price: Dictionary) -> String:
	var texts := PackedStringArray()
	for thing: String in price:
		texts.append("%d %s" % [int(price[thing]), Species.title(thing).to_lower()])
	return ", ".join(texts)


## The first thing of a price that there is not enough of, or "".
func missing(price: Dictionary) -> String:
	return _building.missing(price)


func pay(price: Dictionary) -> bool:
	if not _building.pay(price):
		return false
	_building.inventory_changed.emit()
	return true


## The food in the inventory that it likes best. The balm is kept for hostile ones.
func best_food(c: Creature) -> String:
	var best := ""
	for food: String in c.info["food"]:
		if food == "balm" and not c.dazed() or food in ["crystal", "stone", "wood"] and c.tamed() and c.r.hunger > 60.0:
			continue
		if int(_building.inventory.get(food, 0)) > 0 and (best == "" or c.info["food"][food] > c.info["food"][best]):
			best = food
	return best


## The creature nearest to the middle of the screen, if it can be reached and seen.
func _in_view() -> Creature:
	var camera: Camera3D = _player.get_camera()
	if camera == null:
		return null
	var chest := _player.global_position + Vector3.UP * 1.1
	var way := -camera.global_basis.z
	var best: Creature = null
	var least := 1.0
	for creature in all:
		var middle := creature.middle()
		if not creature.alive() or creature.buried or creature.apart or chest.distance_to(middle) > REACH + creature.radius() + (4.0 if creature.hostile() else 1.5):
			continue
		var along := (middle - camera.global_position).dot(way)
		var off := (camera.global_position + way * along).distance_to(middle) / maxf(0.62, creature.radius() * 1.5)
		if along < 0.0 or off > least:
			continue
		if _ray(chest, middle).is_empty():
			least = off
			best = creature
	return best


func use(c: Creature) -> void:
	if c.tamed():
		if c.r.ride_problem() == "":
			ride(c)
		elif c.r.adult() and c.r.saddle.is_empty() and saddle_for(c) != {}:
			equip(c, saddle_for(c)["uid"])
		else:
			_order(c)
	elif c.taming.ready():
		feed(c)
	elif not c.taming.gift().is_empty():
		if pay(c.taming.gift()):
			_player.play_action("place")
			c.taming.give()
			loved.emit(c.middle())
	elif c.hostile() and c.info["tame"]["way"] == "bait":
		throw_bait(c)


func _order(c: Creature) -> void:
	c.set_task("stay" if c.r.task == "follow" else "follow")
	loved.emit(c.middle())
	message.emit("%s stays here" % c.title() if c.r.task == "stay" else "%s comes along" % c.title())
	changed.emit()


## Gives it food, if it takes it now. Returns whether it did.
func feed(c: Creature, food := "") -> bool:
	if food == "":
		food = best_food(c)
	if food == "" or int(_building.inventory.get(food, 0)) < 1 or c.eating() or not c.info["food"].has(food):
		return false
	if not c.alive():
		return false
	if c.tamed() and c.r.hunger >= 97.0:
		message.emit("%s is not hungry" % c.title())
		return false
	if not c.tamed() and not c.taming.ready():
		return false
	_building.inventory[food] -= 1
	_building.inventory_changed.emit()
	_player.play_action("place")
	if c.ridden: # straight into its mouth
		_eaten(c, food)
	else:
		_throw_food(c, food, func() -> void: _eaten(c, food))
	return true


func _throw_food(c: Creature, food: String, done: Callable) -> void:
	var from := _player.global_position + Vector3.UP * 1.2
	var way := ((from - c.global_position) * Vector3(1, 0, 1)).normalized()
	var to := c.ground(c.floor_point() + way * (c.radius() + 0.7), 1.5, 2.0)
	if not to.is_finite():
		to = c.floor_point()
	var piece := MeshInstance3D.new()
	piece.mesh = Props.berry()
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	piece.scale = Vector3.ONE * 1.5
	if food != "berry":
		var look := StandardMaterial3D.new()
		look.albedo_color = { "honey": Color("ffb52e"), "meat": Color("d0505a"), "fiber": Color("9fd08a"), "crystal": Color("54d6e2"), "stone": Color("a9a2c4"), "wood": Color("9a6a44"), "balm": Color("8dffb0") }.get(food, Color.WHITE)
		look.emission_enabled = true
		look.emission = look.albedo_color * 0.4
		piece.material_override = look
	add_child(piece)
	piece.global_position = from
	var tween := piece.create_tween()
	tween.tween_method(func(t: float) -> void:
		piece.global_position = from.lerp(to + Vector3.UP * 0.1, t) + Vector3.UP * 1.6 * t * (1.0 - t), 0.0, 1.0, 0.4)
	c.offer(piece, to, done)


func throw_bait(c: Creature) -> void:
	if c.eating() or not pay({ "meat": 1 }):
		return
	_player.play_action("place")
	c.calm_down()
	_throw_food(c, "meat", func() -> void:
		if c.alive() and not c.tamed():
			c.taming.open(12.0))


func _eaten(c: Creature, food: String) -> void:
	loved.emit(c.middle())
	if c.tamed():
		var value := float(c.info["food"][food])
		var closer := 1.0 + bonus("trust")
		c.r.hunger = minf(c.r.hunger + 16.0 + 14.0 * value, 100.0)
		c.r.happiness = minf(c.r.happiness + 5.0 * value, 100.0)
		c.r.loyalty = minf(c.r.loyalty + 1.5 * value * closer, 100.0)
		c.r.trust = minf(c.r.trust + 2.0 * value * closer, 100.0)
		c.r.health = minf(c.r.health + c.r.most("health") * 0.08 * value, c.r.most("health"))
		_gain(c, 3.0 * value)
		changed.emit()
		return
	if c.taming.eaten(food):
		befriend(c)
	else:
		_rider_learns(2.0)


## From now on it belongs to the player.
func befriend(c: Creature) -> void:
	if family() >= MOST_FRIENDS:
		message.emit("You have enough friends to look after")
		return
	if Species.hostile(c.info):
		_calmed(c)
	c.r.tamed = true
	c.r.progress = 100.0
	c.r.name = _free_name(c.info["names"])
	c.r.task = "follow"
	c.r.loyalty = clampf(c.r.effect * 0.55, 10.0, 60.0)
	c.r.trust = maxf(c.r.trust, 50.0)
	# A gentle hand is rewarded: up to three levels more.
	var extra := floori(c.r.effect / 34.0)
	c.r.level = mini(c.r.level + extra, Record.MOST_LEVEL)
	c.r.points += c.r.level - 1
	c.r.health = c.r.most("health")
	c.r.parents = []
	c.night_guest = false
	c.calm_down()
	c.state = Creature.Do.IDLE
	c.reparent(self)
	c.set_nest(c.global_position)
	c.cheer(3.5)
	_note(c.r.species, "tamed")
	_rider_learns(25.0 * (Species.rank(c.info) + 1))
	message.emit("%s is your friend now, and comes along!" % c.title())
	bonded.emit(c)
	changed.emit()


## Friends at the player's side had a part in it.
func _calmed(c: Creature) -> void:
	for friend in friends():
		if friend != c and friend.alive() and friend.global_position.distance_to(c.global_position) < 20.0 and (friend.ridden or friend.r.task in ["follow", "defend", "patrol"]):
			deed(friend, "calm")


func _free_name(names: Array) -> String:
	var taken := all.map(func(c: Creature) -> String: return c.r.name) + absent.map(func(r: Record) -> String: return r.name)
	var free := names.filter(func(n: String) -> bool: return not n in taken)
	return free[_rng.randi() % free.size()] if not free.is_empty() else "%s %d" % [names[_rng.randi() % names.size()], friends().size() + 1]


func rename(c: Creature, to: String) -> void:
	to = to.strip_edges().left(24)
	if to != "" and c.tamed():
		c.r.name = to
		changed.emit()


## Lets a friend go. It becomes wild again, what it carried goes to the player.
func release(c: Creature) -> void:
	if not c.tamed() or c.ridden:
		return
	unload(c)
	unequip(c)
	for thing: String in c.r.worn:
		wear(c, thing, false)
	message.emit("%s goes its own way" % c.title())
	c.leave()
	changed.emit()


func opened(c: Creature) -> void:
	loved.emit(c.middle())
	message.emit("The %s is dazed. Offer it food now!" % c.info["name"])
	if weapons:
		weapons.spare(c)


func _on_harvested(resource: String, amount: int, at: Vector3) -> void:
	_harvest_age = 99.0
	if _player.mount != null and resource != "":
		var c: Creature = _player.mount
		deed(c, "harvest " + resource)
		if _luck(c):
			_store(resource, amount)
	for creature in all:
		if not creature.tamed():
			if resource == "berry":
				creature.taming.picked(at)
			elif resource == "wood":
				creature.taming.felled(at)


# --- Fighting ---------------------------------------------------------------

## The nearest dangerous one before the player, at the distance that the weapon reaches.
func _in_front(reach: float) -> Creature:
	if _player.mount != null:
		return null
	var camera: Camera3D = _player.get_camera()
	var way := (-camera.global_basis.z * Vector3(1, 0, 1)).normalized()
	var best: Creature = null
	var nearest := minf(reach, 4.2) + 1.2 # shown a little before it can be reached
	for creature in all:
		if not creature.dangerous() or creature.buried:
			continue
		var to := (creature.global_position if not creature.apart else creature.near_part(_player.global_position + Vector3.UP)) - _player.global_position
		var gap := to.length() - (creature.radius() if not creature.apart else 0.8)
		if gap < nearest and (to * Vector3(1, 0, 1)).normalized().dot(way) > 0.35:
			nearest = gap
			best = creature
	return best


func _far_foe() -> Creature:
	var camera: Camera3D = _player.get_camera()
	var way := -camera.global_basis.z
	var best: Creature = null
	var least := 0.94
	for creature in all:
		var to := creature.middle() - camera.global_position
		if creature.hostile() and creature.alive() and to.length() < 40.0 and to.normalized().dot(way) > least:
			least = to.normalized().dot(way)
			best = creature
	return best


## Friends that come along attack this one.
func command_attack(c: Creature) -> void:
	var group := friends().filter(func(f: Creature) -> bool: return f.r.task in ["follow", "defend"] and f.alive() and not f.ridden and f.r.adult())
	if c == null:
		message.emit("Look at a hostile creature first")
	elif group.is_empty():
		message.emit("No friend is with you")
	else:
		for friend: Creature in group:
			friend.r.passive = false
			friend.order = c
		message.emit("Attack!")


func beaten(c: Creature, by: Node3D) -> void:
	if c.tamed():
		c.r.dead_for = 45.0
		c.r.happiness = maxf(c.r.happiness - 25.0, 0.0)
		message.emit("%s was beaten. It will recover at home" % c.title())
		changed.emit()
		return
	var helped: bool = by != null and is_instance_valid(by) and (by == _player or by.tamed())
	if not helped:
		if by != null and is_instance_valid(by) and by != _player:
			by.r.hunger = 100.0 # it has eaten
		return
	var noses := friends().any(func(f: Creature) -> bool: return masters(f, "tracker") and f.alive() and f.global_position.distance_to(c.global_position) < 20.0)
	var things := Loot.roll(c.info["drops"], _rng)
	for thing: String in things:
		if by != _player and "hunt" in by.info["work"] and not Loot.rare(c.info["drops"], thing):
			things[thing] += 1
		if noses:
			things[thing] *= 2
		message.emit("The %s left %d %s%s" % [c.info["name"], things[thing], _building.item(thing)["name"].to_lower(), ", a rare find" if Loot.rare(c.info["drops"], thing) else ""])
	loot.drop(things, c, Creature.MELT_AT + 0.25, by != _player or _player.mount != null)
	_note(c.r.species, "beaten")
	if Species.hostile(c.info):
		_calmed(c)
	var gain := 10.0 * (Species.rank(c.info) + 1) * (1.0 + 0.1 * c.r.level)
	_rider_learns(gain * 0.6)
	for friend in friends():
		if friend.alive() and friend.global_position.distance_to(c.global_position) < 20.0 and friend.r.task in ["follow", "defend", "patrol", "guard"]:
			_gain(friend, gain if friend == by or friend.ridden else gain * 0.4)


## It has faded away.
func gone(c: Creature) -> void:
	if c.tamed() and not c.leaving:
		c.visible = false
		return # comes back, see _recover()
	all.erase(c)
	if target == c:
		target = null
		card_changed.emit({})
	c.queue_free()


func _gain(c: Creature, amount: float) -> void:
	if c.r.learn(amount * (1.0 + bonus("creature_xp"))) > 0:
		message.emit("%s reached level %d" % [c.title(), c.r.level])
		c.cheer(2.0)
		loved.emit(c.middle())
		changed.emit()


func _note(species: String, what: String) -> void:
	var entry: Dictionary = seen.get_or_add(species, { "tamed": 0, "beaten": 0, "ridden": false })
	entry[what] = true if what == "ridden" else int(entry[what]) + 1
	noted.emit(species, what)


func rider_needs() -> float:
	return 30.0 + 25.0 * int(rider["level"])


func _rider_learns(amount: float) -> void:
	rider["xp"] = float(rider["xp"]) + amount
	while rider["xp"] >= rider_needs():
		rider["xp"] -= rider_needs()
		rider["level"] = int(rider["level"]) + 1
		message.emit("Rider level %d: new saddles can be made" % rider["level"])
		changed.emit()


# --- Work for the player ----------------------------------------------------

## Masters of gathering get twice as much from every third thing.
func _luck(c: Creature) -> bool:
	if not masters(c, "bounty"):
		return false
	c.picked = (c.picked + 1) % 3
	return c.picked == 0


## A working creature takes something into its bag.
func creature_harvests(c: Creature, body: Node3D) -> void:
	var got: Dictionary = _building.take(body)
	if got.is_empty():
		return
	var amount := ceili(int(got["amount"]) * (1.0 + 0.02 * c.r.level)) * (2 if _luck(c) else 1)
	var over := c.r.stow(got["resource"], amount)
	c.carried += amount - over
	if got["resource"] != "":
		deed(c, "harvest " + str(got["resource"]))
	if over > 0:
		_store(got["resource"], over)
	if int(got["fiber"]) > 0 and c.r.stow("fiber", int(got["fiber"])) > 0:
		_store("fiber", 1)
	for fruit: String in got.get("fruit", {}):
		_store(fruit, int(got["fruit"][fruit]))
	_harvest_age = 99.0
	c.r.stamina = maxf(c.r.stamina - 6.0, 0.0)
	_gain(c, 4.0)
	dust.emit(got["at"], false)


## A scout on patrol brought something back.
func scout_finds(c: Creature) -> void:
	var what: String = ["fiber", "crystal", "wood", "berry"][_rng.randi() % 4]
	var amount := 1 if what == "crystal" else 3
	if c.r.stow(what, amount) == 0:
		c.carried += amount
		deed(c, "scout")
		message.emit("%s found %d %s" % [c.title(), amount, what])
		_gain(c, 3.0)
	else:
		unload(c)


## The ridden one breaks what is in front of it.
func mount_harvests(c: Creature, reach: float) -> void:
	for body: Node3D in harvests_near(c.global_position + c.ahead() * (c.radius() + reach * 0.4), 1.5):
		if body.has_method("ripe") and not body.ripe():
			continue
		_building.harvest(body, Vector3.INF, 1.5 if body.get_meta("resource", "") == c.info["primary"]["gathers"] else 1.0)
		_gain(c, 2.0)
		return


func _store(resource: String, amount: int) -> void:
	_building.inventory[resource] = int(_building.inventory.get(resource, 0)) + amount
	_building.inventory_changed.emit()


## Its load goes into a crate, or to the player if there is none.
func unload(c: Creature, crate: Node3D = null) -> void:
	if c.r.bag.is_empty():
		return
	if crate != null:
		var before: float = c.r.load_weight()
		c.r.bag = jobs.storage().stow(crate, c.r.bag)
		deed(c, "haul", minf(c.carried, before - c.r.load_weight()) / 10.0)
		c.carried = mini(c.carried, int(c.r.load_weight()))
		changed.emit()
		return
	message.emit("%s brought %s" % [c.title(), _list(c.r.bag)])
	# Only what it was given by its work counts, not what the player put in.
	deed(c, "haul", minf(c.carried, c.r.load_weight()) / 10.0)
	c.carried = 0
	for resource: String in c.r.bag:
		_store(resource, c.r.bag[resource])
	c.r.bag = {}
	changed.emit()


## Puts things into its bag, or with a negative amount takes them out.
func stow(c: Creature, resource: String, amount: int) -> void:
	if amount > 0:
		amount = mini(amount, int(_building.inventory.get(resource, 0)))
		amount -= c.r.stow(resource, amount)
		if amount > 0:
			_store(resource, -amount)
	else:
		amount = mini(-amount, int(c.r.bag.get(resource, 0)))
		if amount > 0:
			c.r.bag[resource] -= amount
			if c.r.bag[resource] <= 0:
				c.r.bag.erase(resource)
			_store(resource, amount)
	changed.emit()


func porter_for(c: Creature) -> Creature:
	for friend in friends():
		if friend != c and friend.r.task == "transport" and friend.alive() and friend.global_position.distance_to(c.global_position) < 60.0:
			return friend
	return null


func fullest(porter: Creature) -> Creature:
	var best: Creature = null
	for friend in friends():
		if friend != porter and friend.alive() and friend.r.task in ["gather", "work"] and friend.r.load_weight() >= 8.0 and friend.global_position.distance_to(porter.global_position) < 60.0:
			if best == null or friend.r.load_weight() > best.r.load_weight():
				best = friend
	return best


func hand_over(from: Creature, to: Creature) -> void:
	var before := to.r.load_weight()
	for resource: String in from.r.bag.keys():
		var over := to.r.stow(resource, from.r.bag[resource])
		if over > 0:
			from.r.bag[resource] = over
		else:
			from.r.bag.erase(resource)
	to.carried += int(to.r.load_weight() - before)
	from.carried = 0
	from.cheer(0.8)
	_gain(to, 2.0)


## A farmer lets the bushes around it ripen sooner, and picks ripe ones. It looks after garden beds too.
func tend(c: Creature, plant: Node3D = null) -> void:
	if companions:
		companions.tend_beds(c)
	if plant and plant.has_method("ripe") and plant.ripe():
		creature_harvests(c, plant)
		return
	for bush in bushes_near(c.nest(), 14.0):
		if bush.ripe():
			creature_harvests(c, bush)
			return
	for bush in bushes_near(c.nest(), 14.0):
		bush.pick(maxf(bush.left - 12.0, 0.01))
	leaves.emit(c.middle() if plant == null else plant.global_position + Vector3.UP * 0.6)


# --- Young ones -------------------------------------------------------------

## Why two creatures cannot have young, or "".
func breed_problem(a: Creature, b: Creature) -> String:
	if a == b or a.r.species != b.r.species:
		return "It needs a partner of its own kind"
	for c: Creature in [a, b]:
		if not c.tamed() or not c.alive():
			return "Both have to be your friends"
		if not c.r.adult():
			return "%s is not grown up yet" % c.title()
	if a.r.female == b.r.female:
		return "They are both %s" % ("female" if a.r.female else "male")
	for c: Creature in [a, b]:
		if c.r.rest > 0.0:
			return "%s needs a rest (%d min)" % [c.title(), ceili(c.r.rest / 60.0)]
		if c.r.happiness < 55.0:
			return "%s is not happy enough" % c.title()
	if a.global_position.distance_to(b.global_position) > 15.0:
		return "They are too far from each other"
	if family() >= MOST_FRIENDS:
		return "You have enough friends to look after"
	var food := Species.food_of(a.info)
	if int(_building.inventory.get(food, 0)) < YOUNG_PRICE:
		return "Needs %d %s" % [YOUNG_PRICE, food]
	return ""


## The best partner for a creature, or null.
func partner(c: Creature) -> Creature:
	var best: Creature = null
	for other in friends():
		if other != c and other.r.species == c.r.species and other.r.female != c.r.female and other.r.adult() and other.alive():
			if best == null or other.r.rest < best.r.rest:
				best = other
	return best


## They lay an egg, see creatures/nests.gd. Returns it, or null.
func breed(a: Creature, b: Creature) -> Nests.Egg:
	var problem := breed_problem(a, b)
	if problem != "":
		message.emit(problem)
		return null
	pay({ Species.food_of(a.info): YOUNG_PRICE })
	var mother := a if a.r.female else b
	var record: Record = Record.child(mother.r, (b if a.r.female else a).r, new_uid(), _rng)
	var at := mother.ground(mother.floor_point() + mother.global_basis.x * (mother.radius() + 0.9), 1.5, 2.0)
	if at.is_finite() and not mother.afloat:
		record.place = at
	else:
		record.place = free_spot(mother.floor_point(), mother, mother.radius() + 1.2)
		if not record.place.is_finite():
			record.place = mother.floor_point()
	var egg := nests.lay(record, record.place, [a.r.uid, b.r.uid])
	for c: Creature in [a, b]:
		c.r.rest = YOUNG_PAUSE
		c.cheer(4.0)
		loved.emit(c.middle())
	message.emit("%s has laid an egg. It hatches sooner beside a fire or a lamp" % mother.title())
	changed.emit()
	return egg


## The young one comes out.
func hatch(egg: Nests.Egg) -> void:
	var record := egg.record
	record.name = _free_name(record.info["names"])
	record.hunger = 60.0
	record.happiness = 80.0
	record.task = "stay"
	var young := _add(record, egg.global_position)
	young._scale = 0.1 # it unfolds
	young.face(_player.global_position)
	young.cheer(4.0)
	loved.emit(egg.middle())
	leaves.emit(egg.middle())
	hatched.emit(egg.middle())
	for uid in egg.parents:
		var parent := find(uid)
		if parent and parent.alive() and parent.global_position.distance_to(egg.global_position) < 15.0:
			parent.cheer(3.0)
	_rider_learns(20.0)
	var kind: String = Record.MUTATIONS[record.mutation]["name"]
	noted.emit(record.species, "born")
	message.emit("%s has hatched%s" % [young.title(), ", a rare %s one!" % kind.to_lower() if kind != "" else ""])
	changed.emit()


func grown_up(c: Creature) -> void:
	loved.emit(c.middle())
	if c.tamed():
		message.emit("%s is %s now" % [c.title(), "grown up" if c.r.adult() else "a juvenile"])
		changed.emit()


# --- Saddles ----------------------------------------------------------------

func saddle_problem(species: String) -> String:
	if int(rider["level"]) < Species.saddle_level(species, 0):
		return "Needs rider level %d" % Species.saddle_level(species, 0)
	var short := missing(Species.saddle_price(species, 0))
	return "Not enough " + short if short != "" else ""


func craft_saddle(species: String) -> bool:
	if saddle_problem(species) != "" or not pay(Species.saddle_price(species, 0)):
		return false
	gear.append({ "uid": new_uid(), "species": species, "tier": 0, "wear": 100.0 })
	_rider_learns(10.0)
	message.emit("%s made" % Species.get_info(species)["saddle"]["name"])
	changed.emit()
	return true


func upgrade_problem(saddle: Dictionary) -> String:
	if saddle.is_empty():
		return "No saddle"
	var tier := int(saddle["tier"]) + 1
	if tier > 2:
		return "It is as good as it can be"
	if int(rider["level"]) < Species.saddle_level(saddle["species"], tier):
		return "Needs rider level %d" % Species.saddle_level(saddle["species"], tier)
	var short := missing(Species.saddle_price(saddle["species"], tier))
	return "Not enough " + short if short != "" else ""


func upgrade(saddle: Dictionary) -> bool:
	if upgrade_problem(saddle) != "" or not pay(Species.saddle_price(saddle["species"], int(saddle["tier"]) + 1)):
		return false
	saddle["tier"] = int(saddle["tier"]) + 1
	saddle["wear"] = 100.0
	message.emit("The saddle is %s now" % Species.TIERS[saddle["tier"]].to_lower())
	_redress()
	return true


func repair(saddle: Dictionary) -> bool:
	if saddle.is_empty() or float(saddle["wear"]) >= 99.0 or not pay({ "repair_kit": 1 }):
		return false
	saddle["wear"] = 100.0
	message.emit("The saddle is mended")
	changed.emit()
	return true


func _redress() -> void:
	for creature in friends():
		creature.dress()
	changed.emit()


## The best saddle in the store that fits, or {}.
func saddle_for(c: Creature) -> Dictionary:
	var best := {}
	for saddle in gear:
		if saddle["species"] == c.r.species and (best.is_empty() or saddle["tier"] > best["tier"]):
			best = saddle
	return best


func equip(c: Creature, uid: String) -> bool:
	if not c.tamed() or c.ridden:
		return false
	for saddle in gear:
		if saddle["uid"] != uid:
			continue
		if saddle["species"] != c.r.species:
			message.emit("This saddle does not fit %s" % c.title())
			return false
		if not c.r.adult():
			message.emit("%s is too young for a saddle" % c.title())
			return false
		gear.erase(saddle)
		if not c.r.saddle.is_empty():
			gear.append(c.r.saddle)
		c.r.saddle = saddle
		c.dress()
		c.cheer(1.2)
		loved.emit(c.middle())
		_player.play_action("place")
		message.emit("%s can be ridden now" % c.title())
		changed.emit()
		return true
	return false


func unequip(c: Creature) -> void:
	if c.r.saddle.is_empty() or c.ridden:
		return
	gear.append(c.r.saddle)
	c.r.saddle = {}
	c.dress()
	changed.emit()


## Armor, bags and ornaments: puts them on from the inventory, or takes them off.
func wear(c: Creature, thing: String, on: bool) -> bool:
	if not c.tamed() or c.r.worn[thing] == on:
		return false
	var item: String = Species.EXTRAS[thing]
	if on:
		if not c.r.adult():
			message.emit("%s is too young for this" % c.title())
			return false
		if not pay({ item: 1 }):
			message.emit("You have no %s. A workbench makes them" % Species.title(item).to_lower())
			return false
	c.r.worn[thing] = on
	if not on:
		_store(item, 1)
		while c.r.load_weight() > c.r.most("carry") and not c.r.bag.is_empty():
			var resource: String = c.r.bag.keys()[0]
			stow(c, resource, -5)
	c.dress()
	changed.emit()
	return true


func saddle_broke(c: Creature) -> void:
	message.emit("The saddle has come apart! Mend it with a repair kit")
	if c.ridden:
		dismount(true)


# --- Riding -----------------------------------------------------------------

func ride(c: Creature) -> bool:
	var problem := c.r.ride_problem()
	if problem != "" or _player.mount != null or _building.busy or not c.alive():
		if problem != "":
			message.emit(problem)
		return false
	if not _player.has_room_on(c):
		message.emit("There is not enough room here. Lead %s into the open" % c.title())
		return false
	_building.busy = true
	target = null
	card_changed.emit({})
	_ride_time = 0.0
	c.calm_down()
	c.flying = false
	c._flight = {}
	c.glad = 0.0
	if c.r.task != "defend":
		c.r.task = "follow"
	c.r.passive = false
	last_mount = c.r.uid
	_riding = true
	_player.set_mount(c)
	dust.emit(c.global_position + Vector3.UP * 0.1, false)
	if not seen.get(c.r.species, {}).get("ridden", false):
		_note(c.r.species, "ridden")
		_rider_learns(20.0)
	changed.emit()
	return true


## Back on one's own feet, beside the creature. `at_once` also in the air.
func dismount(at_once := false) -> bool:
	var c: Creature = _player.mount
	if c == null:
		return false
	if not at_once and _player.riding.airborne():
		if _jump_off <= 0.0:
			_jump_off = 1.6
			message.emit("Press %s again to jump off" % Keys.glyph("use"))
			return false
		at_once = true
	if c.buried:
		c.buried = false
	if not at_once:
		for angle: float in [PI * 0.5, -PI * 0.5, PI, 0.0]:
			var way := (-c.global_basis.z).rotated(Vector3.UP, angle)
			var spot := c.ground(_player.global_position + way * (c.radius() + 0.75), 1.4, 1.8)
			var hip := _player.global_position + Vector3.UP * 0.9
			if spot.is_finite() and _room_at(spot, 0.4) and _clear(hip, spot + Vector3.UP * 0.9):
				_player.set_mount(null, spot + Vector3.UP * 0.05)
				_dismounted(c)
				return true
	_player.set_mount(null)
	_dismounted(c)
	return true


## Whether no wall is between two points.
func _clear(from: Vector3, to: Vector3) -> bool:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1, [_player.get_rid()])).is_empty()


func _dismounted(c: Creature) -> void:
	_riding = false
	_building.busy = false
	c.set_nest(c.global_position)
	c.state = Creature.Do.IDLE
	c.velocity = Vector3.ZERO
	c.flying = c.can_fly() and not _player.is_on_floor()
	mount_changed.emit({})
	changed.emit()


## The player was knocked out or fell, or the mount was beaten: the saddle is empty.
func thrown_off() -> void:
	if _player.mount != null:
		_player.set_mount(null)
	if _riding:
		_riding = false
		_building.busy = false
		mount_changed.emit({})


func _in_the_saddle(delta: float) -> void:
	_ride_time += delta
	var c: Creature = _player.mount
	if Controls.active() and not _player.riding.boarding():
		var at: Vector3 = _player.riding.aim_point()
		for entry: Array in [["break_block", "primary"], ["place_block", "secondary"], ["creature_special", "special"]]:
			if Input.is_action_pressed(entry[0]) if entry[1] == "primary" else Input.is_action_just_pressed(entry[0]):
				_player.riding.attack(entry[1], at)
		if Input.is_action_just_pressed(Boosts.KEY):
			boosts.go(c)
		if Input.is_action_just_pressed("creature_attack"):
			command_attack(_far_foe())
		if Input.is_action_just_pressed("creature_page"):
			page_wanted.emit(c)
		if Input.is_action_just_pressed("use") and _ride_time > 0.7:
			dismount()


## Food from the inventory for the mount, also while riding.
func _show(delta: float) -> void:
	_show_again -= delta
	if _show_again > 0.0:
		return
	_show_again = 0.12
	if _player.mount != null:
		var c: Creature = _player.mount
		var info := { "name": c.title(), "species": c.r.species, "level": c.r.level, "health": c.r.health / c.r.most("health"), "stamina": c.r.stamina / c.r.most("stamina"),
				"wear": float(c.r.saddle.get("wear", 0.0)) / 100.0, "mode": c.info["ride"]["mode"], "air": _player.riding.airborne(), "climbing": _player.riding.climbing, "buried": c.buried, "time": _ride_time, "moves": [], "boost": boosts.shown(c) }
		for kind: String in ["primary", "secondary", "special"]:
			var move: Dictionary = c.info[kind]
			info["moves"].append([kind, move["name"], clampf(c.cool[kind] / float(move["pause"]), 0.0, 1.0), c.r.stamina >= float(move.get("cost", 0.0))])
		mount_changed.emit(info)
		_say([])
	elif target != null and is_instance_valid(target):
		_card = card_of(target)
		card_changed.emit(_card)
	elif _egg_in_view() != null:
		_card = nests.card_of(_egg_in_view())
		card_changed.emit(_card)
	elif not _card.is_empty():
		_card = {}
		card_changed.emit(_card)


func _egg_in_view() -> Nests.Egg:
	if nests.eggs.is_empty() or not Controls.active() or _building.busy or _building.wants_use():
		return null
	return nests.in_view(_player.get_camera(), _player.global_position + Vector3.UP * 1.1)


## What the card beside the crosshair says. "bars": [title, share, colour, number]; "sign": see sign_of().
func card_of(c: Creature) -> Dictionary:
	var card := { "name": c.title(), "kind": c.r.full_name(), "level": c.r.level, "rarity": c.r.rarity(), "stage": c.r.stage(), "tamed": c.tamed(), "hostile": c.hostile(),
			"bars": [["Health", c.r.health / c.r.most("health"), "health", "%d / %d" % [mini(ceili(c.r.health), c.r.whole("health")), c.r.whole("health")]]], "hint": "" }
	if c.tamed():
		card["bars"].append(["Food", c.r.hunger / 100.0, "food", "%d / 100" % ceili(c.r.hunger)])
		card["hint"] = task_text(c)
		card["sign"] = sign_of(c)
		card["points"] = c.r.points
		if companions and c.r.rank > 0:
			card["craft"] = companions.rank_title(c.r)
			card["hint"] += "\n" + card["craft"]
	else:
		if c.r.progress > 0.0 or c.taming.ready():
			card["bars"].append(["Taming", c.r.progress / 100.0, "progress"])
		if c.r.effect < 90.0: # all food counts for less
			card["bars"].append(["Gentle hand", c.r.effect / 100.0, "effect"])
		card["hint"] = c.taming.hint()
		if not c.hostile() and c.taming.charm > 0.0 and c.taming.charm < 1.0:
			card["charm"] = c.taming.charm
		if c.dazed():
			card["charm"] = clampf(c.daze_left() / 14.0, 0.0, 1.0)
	return card


## The one sign that matters for a friend, [icon, text, colour]: what it needs, else what it does.
static func sign_of(c: Creature) -> Array:
	var r := c.r
	if c.state == Creature.Do.OUT:
		return ["sleep", "Recovers at home", Style.DANGER]
	if r.health < r.most("health") * 0.35:
		return ["health", "Is hurt. Food helps", Style.DANGER]
	if r.hunger < HUNGRY:
		return ["hunger", "Is hungry", Style.ACCENT]
	if not r.saddle.is_empty() and float(r.saddle["wear"]) <= 0.0:
		return ["repair_kit", "Its saddle is broken", Style.ACCENT]
	if c.work.trouble and c.foe == null:
		return ["danger", c.work.says, Style.ACCENT]
	return [task_icon(r), task_text(c), Style.SECOND]


static func task_icon(r: Record) -> String:
	return { "follow": "follow", "stay": "stay", "patrol": "patrol", "defend": "guard", "passive": "peace", "gather": r.gathers, "transport": "cargo_bags", "work": "work", "return": "home", "power": "power", "guard": "watch" }.get(r.task, "follow")


static func task_text(c: Creature) -> String:
	if c.state == Creature.Do.OUT:
		return "Recovers at home"
	if c.state == Creature.Do.FIGHT and c.foe != null:
		return "Fights"
	if c.work.says != "": # what exactly it is doing, or why it cannot
		return c.work.says
	return { "follow": "Comes along", "stay": "Stays here", "patrol": "Patrols", "defend": "Defends you", "passive": "Comes along, does not fight", "gather": "Gathers %s" % c.r.gathers,
			"transport": "Carries things home", "work": "Works at the base", "return": "Goes home", "power": "Drives machines", "guard": "Guards the base" }.get(c.r.task, "")


## Calls everyone who comes along, the last mount first, wherever it is.
func call_friends() -> void:
	var called := 0
	for friend in friends():
		if not friend.alive() or friend.ridden or _world.below and _world.below.waits(friend.r.uid):
			continue
		if friend.r.uid == last_mount and friend.r.task != "follow":
			friend.set_task("follow")
		if friend.r.task in ["follow", "defend", "passive"]:
			called += 1
			friend.calm_down()
			if friend.global_position.distance_to(_player.global_position) > 7.0 and _player.is_on_floor():
				friend._catch_up()
			friend.cheer(0.8)
	message.emit("You whistle for your friends" if called > 0 else "Nobody can hear you. Tame a creature first")


func recall(c: Creature) -> void:
	if _world.below and _world.below.waits(c.r.uid):
		message.emit("%s waits at the entrance" % c.title())
		return
	c.set_task("follow")
	if c.alive() and _player.is_on_floor():
		c._catch_up()
	changed.emit()


# --- Saving -----------------------------------------------------------------

func save_data() -> Dictionary:
	var rows := []
	for creature in all:
		if creature.night_guest or creature.apart or creature.leaving or creature.state == Creature.Do.OUT and not creature.tamed():
			continue
		var island := creature.get_parent() as Node3D
		creature.r.place = creature.floor_point() if creature.tamed() else island.to_local(creature.floor_point())
		if creature.ridden or creature.flying and creature.tamed():
			creature.r.place = _player.safe_place()
		creature.r.yaw = creature.rotation.y
		rows.append(creature.r.to_data())
	for record in absent: # among the others, so that a friend can never be missing or be there twice
		var row := record.to_data()
		row["away"] = true
		rows.append(row)
	return { "all": rows, "gear": gear, "seen": seen, "rider": rider, "last_mount": last_mount, "numbers": _numbers, "loot": loot.save_data(), "eggs": nests.save_data() }


## Takes back what save_data() gave. Every creature and saddle exists only once, whatever the file says.
func load_data(data: Dictionary) -> void:
	loot.load_data(data.get("loot"))
	_numbers = clampi(int(Save.number(data.get("numbers"), 0)), 0, 1 << 30)
	if data.get("rider") is Dictionary:
		rider = { "level": clampi(int(Save.number(data["rider"].get("level"), 1)), 1, 99), "xp": clampf(Save.number(data["rider"].get("xp"), 0), 0, 1e6) }
	if data.get("seen") is Dictionary:
		seen = {}
		for id: Variant in data["seen"]:
			if id is String and not Species.get_info(id).is_empty() and data["seen"][id] is Dictionary:
				var entry: Dictionary = data["seen"][id]
				seen[id] = { "tamed": int(Save.number(entry.get("tamed"), 0)), "beaten": int(Save.number(entry.get("beaten"), 0)), "ridden": entry.get("ridden") == true }
	last_mount = data["last_mount"] if data.get("last_mount") is String else ""
	if not data.has("all"):
		return
	for creature in all.duplicate():
		creature.queue_free()
	all.clear()
	absent.clear()
	var taken := {}
	for row: Variant in Save.list(data["all"]):
		var record: Record = Record.from_data(row)
		if record == null or taken.has(record.uid) or record.tamed and family() >= MOST_FRIENDS:
			continue
		taken[record.uid] = true
		if not record.saddle.is_empty():
			if taken.has(record.saddle["uid"]):
				record.saddle = {}
			else:
				taken[record.saddle["uid"]] = true
		if record.tamed and row.get("away") == true: # companions.gd knows where it is, or sends it home
			absent.append(record)
			continue
		var island := _island(record.island) if not record.tamed else null
		if not record.tamed and island == null and record.island != "home":
			continue
		var at := record.place if record.place.is_finite() else Vector3.ZERO
		if island:
			at = island.to_global(at)
		var creature := _add(record, at)
		if (island == null or island.solid) and not creature.ground(at + Vector3.UP * 0.3, 1.4, 6.0).is_finite(): # its floor is gone
			var free: Vector3 = island.to_global(island.open_spot(_rng)) if island else _world.open_spot(_rng)
			creature.global_position = free
			creature.set_nest(free)
		if record.dead_for > 0.0:
			creature.state = Creature.Do.OUT
			creature.visible = false
			creature._fallen = 9.0
	gear.clear()
	for row: Variant in Save.list(data.get("gear")):
		var saddle: Dictionary = Record.check_saddle(row)
		if not saddle.is_empty() and not taken.has(saddle["uid"]):
			taken[saddle["uid"]] = true
			gear.append(saddle)
	nests.load_data(data.get("eggs"), taken)
	populate()
	changed.emit()


## "Strike the Shardback", but "Strike Sandmaw": who has a title has a name of its own.
static func _strike_text(info: Dictionary) -> String:
	var name_: String = info["name"]
	var article := "" if info.has("title") and not name_.begins_with("The ") else "the "
	return info.get("prompt", "Strike " + article + name_.trim_prefix("The "))
