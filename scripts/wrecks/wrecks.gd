extends Node3D
## Wrecks and rare lands that drift past for a while. The sky says who comes (visitor()); here it is
## built, moved to a free place beside home, connected with the shore, and taken away again with
## everybody brought home first. What was done on it is saved for as long as the visit is known.
##
## The parts: wrecks/wreck.gd and one script per kind, berth.gd (where), bridge.gd (how to get there),
## kit.gd (shapes). Numbers and texts: data/wrecks.json.

signal arrived(kind: String)
signal left(kind: String)

enum Phase { NONE, COMING, BERTHED, EVACUATING, LEAVING }

const Save = preload("res://scripts/saves/save_game.gd")
const Wreck = preload("res://scripts/wrecks/wreck.gd")
const Berth = preload("res://scripts/wrecks/berth.gd")
const Kit = preload("res://scripts/wrecks/kit.gd")
const Bridge = preload("res://scripts/wrecks/bridge.gd")
const PATH := "res://data/wrecks.json"
const PICKS: Array[String] = ["resources", "record", "machine", "creature"]
const LOOK_EVERY := 0.5
const SETTLE := 3 ## physics steps until rays find what was just put there

var main: Node
var rules := {}
var phase := Phase.NONE
var wreck: Wreck
var bridge: Bridge
var state := {} ## of the last visit: { id, kind, seed, picks, taken, solved, puzzle, warned, place, shore, high }
var visitor_source: Callable ## tests put their own here; otherwise main.sky.visitor()

var _berth: Berth
var _route: Curve3D
var _time := 0.0 # since it set out on its route
var _length := 1.0
var _turn := 0.0 # how far it still turns on the way
var _from_yaw := 0.0
var _look := 0.0
var _settling := 0
var _glide := {} # the player on the way home or up: { from, to, time, length, high }
var _waited := 0.0
var _hours := 0.0
var _silent := false # nobody needs to hear that it came
var _guarded := false
var _back := {} # friends that were on it when the home was saved: uid -> place


func setup(game: Node) -> void:
	main = game
	rules = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	_berth = Berth.new(game)
	process_physics_priority = 20 # after the player has moved


## What drifts by now, {} for nothing.
func visitor() -> Dictionary:
	return visitor_source.call() if visitor_source.is_valid() else main.sky.visitor()


## Everything that takes long the first time is done while the game starts.
func _ready() -> void:
	for kind: String in rules["kinds"]:
		load("res://scripts/wrecks/%s.gd" % rules["kinds"][kind]["script"])
	if DisplayServer.get_name() == "headless":
		return
	var samples := Node3D.new()
	samples.position = Vector3.DOWN * 3.0 # inside the ground of home
	add_child(samples)
	var data := Kit.sample()
	for material: String in data:
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data[material])
		mesh.surface_set_material(0, Kit.look(material))
		var node := MeshInstance3D.new()
		node.mesh = mesh
		samples.add_child(node)
	samples.add_child(Wreck.ray(Bridge.COLOR))
	for node: MeshInstance3D in samples.get_children():
		node.custom_aabb = AABB(Vector3.ONE * -400.0, Vector3.ONE * 800.0) # always in view
	get_tree().create_timer(1.0).timeout.connect(samples.queue_free)


# --- For others -------------------------------------------------------------

## Whether somebody or something is on the wreck or on the way there.
func holds(at: Vector3) -> bool:
	return wreck != null and phase in [Phase.BERTHED, Phase.EVACUATING] and (wreck.holds(at) or _on_bridge(at))


## Where the bridge to the wreck begins, INF if none lies here. For maps and signs.
func landing() -> Vector3:
	return state["shore"] if wreck != null and phase == Phase.BERTHED else Vector3.INF


## Whether an island (with its ruin, see ruins.gd circles()) would touch the wreck. For anchor.gd.
func blocks(circles: Array) -> bool:
	if wreck == null or not phase in [Phase.BERTHED, Phase.COMING] or state.get("high", false):
		return false
	var at: Vector3 = state["place"].origin
	for circle: Array in circles:
		if Vector2(at.x, at.z).distance_to(circle[0]) < circle[1] + wreck.radius:
			return true
	return false


## Why nothing can be built at a place, or "".
func forbids(at: Vector3) -> String:
	if wreck == null or not phase in [Phase.BERTHED, Phase.EVACUATING]:
		return ""
	if wreck.holds(at, 2.0):
		return rules["texts"]["no_building"]
	return rules["texts"]["no_building_bridge"] if bridge and bridge.distance(at) < 2.4 else ""


func _on_bridge(at: Vector3) -> bool:
	if bridge == null or bridge.high:
		return false
	var from_home := (at - bridge.from).dot((bridge.to - bridge.from).normalized())
	return bridge.distance(at) < 2.2 and from_home > 1.6


# --- Every frame ------------------------------------------------------------

func _process(delta: float) -> void:
	if not _guarded and main.building and main.building.is_inside_tree():
		_guarded = true
		var others: Callable = main.building.forbidden # ruins.gd has its own say
		main.building.forbidden = func(at: Vector3) -> String:
			var why: String = others.call(at) if others.is_valid() else ""
			return why if why != "" else forbids(at)
	var ready_ := _berth.prepare()
	_look -= delta
	if _look <= 0.0:
		_look = LOOK_EVERY
		_watch()
	if wreck == null or not wreck.built() or not ready_ and not state.has("place"): # the shore is still looked over
		return
	if phase in [Phase.COMING, Phase.LEAVING]:
		_time += delta
		_move()


func _physics_process(delta: float) -> void:
	if _settling > 0:
		_settling -= 1
		if _settling == 0:
			_settle()
	if not _glide.is_empty():
		_float(delta)
	if phase == Phase.EVACUATING:
		_waited += delta
		if _glide.is_empty() and (_waited > 9.0 or not _anyone_left()):
			_cast_off()


## Twice per second: who is here, warnings, who stands on it.
func _watch() -> void:
	var save_game: Node = main.save_game
	if save_game and save_game.enabled and not save_game._loaded:
		return
	var visit := visitor()
	var id := String(visit.get("id", ""))
	_hours = float(visit.get("hours", 0.0))
	if id != "" and _hours > 0.0 and rules["kinds"].has(visit.get("kind")):
		if wreck == null:
			_begin(visit)
		elif state["id"] != id:
			if phase == Phase.LEAVING: # the old one is far away by now
				_remove()
				_begin(visit)
			elif phase != Phase.EVACUATING:
				leave()
		elif phase == Phase.BERTHED:
			_warn()
	elif wreck != null and phase in [Phase.COMING, Phase.BERTHED]:
		leave()
	if wreck == null or not wreck.built():
		return
	wreck.shine(main.atmosphere.night_amount() if main.atmosphere else 0.0)
	if phase == Phase.BERTHED and _settling == 0:
		wreck.watch_creature()
		if main.player.is_on_floor() and wreck.holds(main.player.global_position) and _stands_on_it():
			main.progress.reach("visitor boarded", 1)
		_make_way()


func _stands_on_it() -> bool:
	var from: Vector3 = main.player.global_position + Vector3.UP * 0.6
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 1.6, 1, [main.player.get_rid()]))
	return not hit.is_empty() and wreck.is_ancestor_of(hit["collider"])


func _name() -> String:
	return rules["kinds"][state["kind"]]["name"]


func _say(text: String) -> void:
	if main.sky and main.sky.out_of_sight():
		return
	main.progress.message.emit(text)


## Only the latest of the warnings that fit, each once.
func _warn() -> void:
	var due := 0
	for i in rules["warnings"].size():
		if _hours <= float(rules["warnings"][i]["hours"]):
			due = i + 1
	if due > int(state["warned"]):
		state["warned"] = due
		_say(rules["warnings"][due - 1]["text"] % _name())


# --- Coming -----------------------------------------------------------------

func _begin(visit: Dictionary, at_once := false) -> void:
	var kind: String = visit["kind"]
	if state.get("id", "") != String(visit["id"]): # the old visit is forgotten here
		state = { "id": String(visit["id"]), "kind": kind, "seed": int(visit["seed"]), "picks": _choose(kind, int(visit["seed"])), "taken": [], "solved": false, "puzzle": {}, "warned": 0 }
	var info: Dictionary = rules["kinds"][kind]
	wreck = load("res://scripts/wrecks/%s.gd" % info["script"]).new()
	wreck.setup(main, kind, int(state["seed"]), info, state)
	wreck.visible = false
	add_child(wreck)
	wreck.begin()
	phase = Phase.COMING
	_length = float(rules["arrival_seconds"])
	# Real seconds since it came. After sleeping or loading it is here already.
	var minutes: float = main.atmosphere.day_minutes if main.atmosphere else 0.0
	var day := minutes * 60.0 if minutes > 0.0 else 1200.0
	_time = maxf(float(visit.get("end", 0.0)) - float(visit.get("start", 0.0)), 0.0) * float(visit.get("t", 0.0)) * day
	_route = null
	_silent = at_once or int(state["warned"]) > 0


## One or two things besides the cache. A recording that is still unknown is always among them.
func _choose(kind: String, seed_: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_ ^ 0x5bd1
	var rest: Array = PICKS.duplicate()
	var picks := []
	if main.progress.fact("record wreck_" + kind) == 0:
		picks.append("record")
	rest.erase("record")
	for i in 2 - picks.size() if rng.randf() < 0.7 or picks.is_empty() else 0:
		var pick: String = rest[rng.randi() % rest.size()]
		rest.erase(pick)
		picks.append(pick)
	return picks


func _dock() -> float:
	return wreck.spots["dock"].origin.z


func _find_berth() -> void:
	_berth.look_around()
	var spot := _berth.find(wreck.radius, _dock(), int(state["seed"]))
	state.merge(spot, true)
	if _silent:
		return
	var text: String = rules["kinds"][state["kind"]]["arrives"]
	text += rules["texts"]["where"] % rules["texts"]["shores"][posmod(roundi(atan2(state["shore"].x, -state["shore"].z) / (TAU / 8.0)), 8)]
	if _hours >= 2.0:
		text += rules["texts"]["stay"] % roundi(_hours)
	_say(text)


func _move() -> void:
	if phase == Phase.COMING and not state.has("place"):
		_find_berth()
	if _route == null:
		_berth.look_around()
		_route = _berth.route(state["place"], wreck.radius, int(state["seed"]) + (7 if phase == Phase.LEAVING else 0))
		_turn = 1.1 if int(state["seed"]) % 2 == 0 else -1.1
	var t := clampf(_time / _length, 0.0, 1.0)
	var eased := 1.0 - pow(1.0 - t, 2.2) if phase == Phase.COMING else 1.0 - t * t * (1.6 - 0.6 * t) # slow at the shore
	var rest := 1.0 - eased
	var place: Transform3D = state["place"]
	wreck.position = _route.sample_baked(_route.get_baked_length() * eased, true)
	wreck.basis = place.basis * Basis.from_euler(Vector3(sin(_time * 0.5) * 0.02 * minf(rest * 6.0, 1.0), _turn * rest, 0.0))
	wreck.visible = true
	if t >= 1.0:
		if phase == Phase.COMING:
			_berth_it()
		else:
			var kind: String = state["kind"]
			_remove()
			left.emit(kind)


func _berth_it() -> void:
	phase = Phase.BERTHED
	wreck.transform = state["place"]
	wreck.visible = true
	wreck.arrive()
	_settling = SETTLE
	arrived.emit(state["kind"])
	if state["high"]:
		_say(rules["texts"]["high"].strip_edges())


## The physics engine knows the deck now.
func _settle() -> void:
	if phase != Phase.BERTHED:
		return
	wreck.welcome()
	bridge = Bridge.new()
	add_child(bridge)
	bridge.lay(state["shore"], wreck.ground(Vector3(0, 0, _dock() - 1.6), 3.0, 4.0) if state["high"] else _edge(), state["high"], _foot(), not _back.is_empty())
	bridge.ride_wanted.connect(func(to: Vector3) -> void: _start_glide(to + (main.world.global_position - to).normalized() * Vector3(1.9, 0, 1.9) * (-1.0 if to == bridge.to else 1.0) + Vector3.UP * 0.35, 5.0))
	for uid: String in _back:
		var friend: Node3D = main.creatures.find(uid)
		if friend and friend.tamed():
			var at := wreck.ground(_back[uid])
			friend.appear(at)
			friend.set_nest(at)
	_back = {}


## Where the bridge meets the ground of home. It begins a little above it, so there is a short ramp.
func _foot() -> Vector3:
	var foot := _berth.foot(state["shore"])
	return foot if foot.is_finite() else state["shore"]


## Where the bridge touches the deck: the outermost point from which one walks on without a step.
func _edge() -> Vector3:
	var floor_ := PackedVector3Array()
	for i in 34:
		floor_.append(wreck.floor_at(Vector3(0, 0, _dock() + 1.2 - i * 0.1), 1.6, 2.0))
	for i in floor_.size() - 13:
		var even := floor_[i].is_finite()
		for n in range(i + 1, i + 13):
			even = even and floor_[n].is_finite() and absf(floor_[n].y - floor_[n - 1].y) < 0.07
		if even:
			return floor_[i] + Vector3.UP * 0.01
	return wreck.ground(wreck.spots["dock"].origin)


# --- Leaving ----------------------------------------------------------------

## Everybody is brought home first, then it drifts off.
func leave() -> void:
	if wreck == null or phase in [Phase.EVACUATING, Phase.LEAVING]:
		return
	if phase == Phase.COMING:
		if not wreck.built() or _route == null:
			_remove()
			return
		phase = Phase.LEAVING # it turns around
		_length = float(rules["leaving_seconds"])
		_time = 0.0
		state["place"] = wreck.transform
		_route = null
		return
	_say(rules["texts"]["carried" if _carry_all() else "gone"] % _name())
	phase = Phase.EVACUATING
	_waited = 0.0


## Starts bringing everybody ashore. Returns whether the player is among them.
func _carry_all() -> bool:
	var shore: Vector3 = state["shore"]
	var creatures: Node = main.creatures
	for c: Node3D in creatures.all.duplicate():
		if not is_instance_valid(c) or c.is_queued_for_deletion() or c == main.player.mount:
			continue
		var here := holds(c.global_position)
		if c.tamed():
			var home := _shore_spot(shore, creatures.all.find(c))
			if holds(c.nest()):
				c.set_nest(home)
			if here:
				if c.alive():
					c.fly_to(home)
				else:
					c.global_position = home
		elif here or c == wreck.creature:
			c.leave()
	if main.player.mount and holds(main.player.mount.nest()):
		main.player.mount.set_nest(_shore_spot(shore, 3))
	if holds(main.player.global_position) and not main.player.flying:
		_start_glide(_shore_spot(shore, 0), float(rules["carry_seconds"]))
		return true
	return false


## Places on the ground of home behind the landing.
func _shore_spot(shore: Vector3, number: int) -> Vector3:
	var inwards := Vector3(-shore.x, 0, -shore.z).normalized()
	shore = _berth.foot(shore) if _berth.foot(shore).is_finite() else shore
	for i in 12:
		var n := number + i
		var at := shore + inwards * (1.6 + (n % 3) * 1.5) + inwards.cross(Vector3.UP) * (((n + 1) / 2 % 4) * 1.5 * (1 if n % 2 == 0 else -1))
		var from := Vector3(at.x, shore.y + 5.0, at.z)
		var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 8.0, 1, [main.player.get_rid()]))
		if not hit.is_empty() and hit["normal"].y > 0.75 and absf(hit["position"].y - shore.y) < 2.0 and not hit["collider"].is_in_group("harvestable"):
			return hit["position"] + Vector3.UP * 0.05
	return shore + inwards + Vector3.UP * 0.1


func _anyone_left() -> bool:
	if holds(main.player.global_position) and not main.player.flying:
		_start_glide(_shore_spot(state["shore"], 0), float(rules["carry_seconds"]))
		return true
	for c: Node3D in main.creatures.friends():
		if c != main.player.mount and holds(c.global_position):
			return true
	return false


func _cast_off() -> void:
	for c: Node3D in main.creatures.friends(): # whoever could not fly for some reason
		if c != main.player.mount and holds(c.global_position):
			c.appear(_shore_spot(state["shore"], 2))
	_unmoor()
	phase = Phase.LEAVING
	_length = float(rules["leaving_seconds"])
	_time = 0.0
	_route = null


func _unmoor() -> void:
	_settling = 0
	wreck.depart()
	if bridge:
		bridge.queue_free()
		bridge = null


func _remove() -> void:
	if bridge:
		bridge.queue_free()
		bridge = null
	if wreck:
		wreck.queue_free()
		wreck = null
	phase = Phase.NONE
	_route = null


## An island is being pulled to where it lies, or drifts there: it looks for another place.
func _make_way() -> void:
	var anchor: Node = main.anchor
	for island: Node3D in main.world.sky_islands:
		var coming: bool = anchor != null and anchor.is_pulling(island)
		if not coming and not island.docked:
			continue
		var place: Transform3D = anchor.goal if coming else island.global_transform
		if not blocks(main.ruins.circles(island, place) if main.get("ruins") else [[Vector2(place.origin.x, place.origin.z), island.radius]]):
			continue
		_say(rules["texts"]["moves"] % _name())
		_carry_all()
		if wreck.creature and is_instance_valid(wreck.creature):
			wreck.creature.leave()
			wreck.creature = null
		_unmoor()
		_berth.look_around(island if coming else null, place)
		var old: Transform3D = state["place"]
		state.merge(_berth.find(wreck.radius, _dock(), int(state["seed"]) + 1), true)
		_route = Curve3D.new()
		_route.bake_interval = 1.0
		var to: Transform3D = state["place"]
		var out := (old.origin + to.origin) * Vector3(1, 0, 1)
		_route.add_point(old.origin, Vector3.ZERO, Vector3.UP * 26.0)
		_route.add_point(to.origin, out.normalized() * 20.0 + Vector3.UP * 26.0, Vector3.ZERO)
		_turn = angle_difference(to.basis.get_euler().y, old.basis.get_euler().y)
		phase = Phase.COMING
		_length = 16.0
		_time = 0.0
		return


# --- The light that carries people ------------------------------------------

func _start_glide(to: Vector3, seconds: float) -> void:
	if not _glide.is_empty():
		return
	var from: Vector3 = main.player.global_position
	_glide = { "from": from, "to": to, "time": 0.0, "length": maxf(seconds, 0.1), "high": 2.5 + from.distance_to(to) * 0.12 }


## Moves the player in a bow, together with the mount.
func _float(delta: float) -> void:
	_glide["time"] += delta
	var t: float = clampf(_glide["time"] / _glide["length"], 0.0, 1.0)
	var eased := t * t * (3.0 - 2.0 * t)
	var player: CharacterBody3D = main.player
	player.velocity = Vector3.ZERO
	player.global_position = _glide["from"].lerp(_glide["to"], eased) + Vector3.UP * 4.0 * eased * (1.0 - eased) * _glide["high"]
	if t >= 1.0:
		_glide = {}


# --- Saving -----------------------------------------------------------------

func save_data() -> Dictionary:
	if state.is_empty():
		return {}
	var data := state.duplicate(true)
	if data.has("place"):
		data["place"] = Save.from_place(state["place"])
		data["shore"] = Save.from_place(Transform3D(Basis.IDENTITY, state["shore"]))
	data["here"] = phase == Phase.BERTHED
	if phase == Phase.BERTHED:
		var at: Vector3 = main.player.safe_place()
		if holds(at):
			data["aboard"] = Save.from_place(Transform3D(Basis.IDENTITY, wreck.to_local(at if wreck.holds(at) else wreck.to_global(wreck.spots["dock"].origin - Vector3(0, 0, 1.0)))))
		var friends := {}
		for c: Node3D in main.creatures.friends():
			if c != main.player.mount and wreck.holds(c.global_position):
				friends[c.r.uid] = Save.from_place(Transform3D(Basis.IDENTITY, wreck.to_local(c.global_position)))
		data["friends"] = friends
	return data


## The home was loaded: the wreck of the save lies there again at once, if its visit still goes on.
func load_data(data: Dictionary) -> void:
	_remove()
	_glide = {}
	_back = {}
	state = _checked(data)
	if state.is_empty():
		return
	var aboard: Variant = Save.to_place(data.get("aboard"))
	var visit := visitor()
	_hours = float(visit.get("hours", 0.0))
	if String(visit.get("id", "")) == state["id"] and _hours > 0.0 and _yes(data.get("here")):
		_begin(visit, true)
		wreck.finish_now()
		if not state.has("place"):
			_find_berth()
		if data.get("friends") is Dictionary:
			for uid: Variant in data["friends"]:
				var place: Variant = Save.to_place(data["friends"][uid])
				if place != null and place.origin.length() < 20.0:
					_back[str(uid)] = place.origin
		_berth_it()
		if aboard != null and aboard.origin.length() < 20.0:
			_put_player(wreck.to_global(aboard.origin) + Vector3.UP * 0.25)
	elif aboard != null: # it has gone without the player
		if state.has("shore"):
			_put_player(_shore_spot(state["shore"], 0))
		_say(rules["texts"]["moved_on"])


func _put_player(at: Vector3) -> void:
	main.player.velocity = Vector3.ZERO
	main.player.global_position = at


func _yes(value: Variant) -> bool:
	return value is bool and value


## The state of a save, without what makes no sense. {} if it is no visit at all.
func _checked(data: Dictionary) -> Dictionary:
	if not (data.get("id") is String and data["id"] != "" and data.get("kind") is String and rules["kinds"].has(data["kind"])):
		return {}
	var result := { "id": data["id"], "kind": data["kind"], "seed": int(Save.number(data.get("seed"), 1)), "solved": _yes(data.get("solved")),
			"puzzle": data["puzzle"] if data.get("puzzle") is Dictionary else {}, "warned": clampi(int(Save.number(data.get("warned"), 0)), 0, 3), "picks": [], "taken": [] }
	for pick: Variant in Save.list(data.get("picks")):
		if pick is String and pick in PICKS and not pick in result["picks"]:
			result["picks"].append(pick)
	for what: Variant in Save.list(data.get("taken")):
		if what is String and not what in result["taken"]:
			result["taken"].append(what)
	var place: Variant = Save.to_place(data.get("place"))
	var shore: Variant = Save.to_place(data.get("shore"))
	# Home may have grown since: then it looks for a new place.
	if place != null and shore != null and Vector2(place.origin.x, place.origin.z).length() > float(main.world.home_rim(atan2(place.origin.z, place.origin.x))) and place.origin.length() < 600.0 and shore.origin.length() < 400.0:
		result.merge({ "place": place, "shore": shore.origin, "high": _yes(data.get("high")) })
	return result
