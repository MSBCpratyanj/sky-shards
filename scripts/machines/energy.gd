extends Node3D
## The crystal energy network and the machines that live on it. Parts with "energy" in
## data/parts.json join when they stand close enough to each other: { makes, uses, stores, range }.
## Networks are only worked out when a part is placed or removed; once a second each network
## compares what it makes with what it uses and fills or empties its cells.
##
## Machines ("machine" in the same file) keep what they make until it is fetched, and stop when they
## are full, so nothing piles up without end.
##
## What one sees of all this is made by machines/life.gd (lights, gauges, moving pieces) and
## machines/conduits.gd (cables, and the bright lines while building).

signal struck(at: Vector3) ## a storm rod took a bolt

const Save = preload("res://scripts/saves/save_game.gd")
const Shapes = preload("res://scripts/building/part_shapes.gd")
const Life = preload("res://scripts/machines/life.gd")
const Conduits = preload("res://scripts/machines/conduits.gd")

const TICK := 1.0
const SPIRE_REACH := 14.0
const SPIRE_USES := 5.0
const LEVELS := 3 ## generators, collectors and cells can be improved
const BETTER := 0.5 ## more per level
const HELP := 3.0 ## energy that a friend adds to a generator
const HELP_SPEED := 0.5 ## how much faster a machine runs that a friend drives
const LIFT_HEIGHT := 9.0
const LIFT_SPEED := 2.6

var networks: Array[Dictionary] = [] ## { nodes, makes, uses, stored, room, powered (of the users) }
var spire_powered := false

var _world: Node3D
var _building: Node3D
var _progress: Node
var _discovery: Node3D
var _restoration: Node3D
var _atmosphere: Node3D
var sky: Node ## sky.gd, once there is weather
var _state := {} # device -> { charge, store, time, on, net }
var _dirty := true
var _wait := 0.0
var _life := Life.new()
var _conduits := Conduits.new()
var _cables_wait := -1 # physics frames until the cables are laid: new floors can only be felt then
var _lines_wait := 0.0
var _lifts: Array[Dictionary] = [] # { device, plate, up, top }
var _waiting := {} # what the save says about devices that are not placed yet


func setup(world: Node3D, building: Node3D, progress: Node, discovery: Node3D, restoration: Node3D, atmosphere: Node3D) -> void:
	_world = world
	_building = building
	_progress = progress
	_discovery = discovery
	_restoration = restoration
	_atmosphere = atmosphere


func _ready() -> void:
	_life.player = _building.get("_player")
	add_child(_life)
	add_child(_conduits)
	_building.built.connect(func(_id: String, _body: Node3D) -> void: _dirty = true)
	_building.unbuilt.connect(func(_id: String) -> void: _dirty = true)


func energy_of(device: Node3D) -> Dictionary:
	return _building.definition(device.get_meta("part")).get("energy", {})


func machine_of(device: Node3D) -> Dictionary:
	return _building.definition(device.get_meta("part")).get("machine", {})


# --- Networks ---------------------------------------------------------------

func rebuild() -> void:
	_dirty = false
	var devices: Array[Node3D] = []
	for part: Node3D in _building.placed_parts():
		if not energy_of(part).is_empty() and not part.is_queued_for_deletion():
			devices.append(part)
			if not _state.has(part):
				_state[part] = { "charge": 0.0, "store": {}, "time": 0.0, "on": false, "level": 1, "idle": false }
				_take_back(part)
				if part.get_meta("part") == "garden_bed" or not machine_of(part).is_empty():
					_building.make_usable(part, _text.bind(part), collect.bind(part))
				elif energy_of(part).has("makes") or energy_of(part).has("stores"):
					_building.make_usable(part, _level_text.bind(part), improve.bind(part))
				_add_moving(part)
	for device: Variant in _state.keys():
		if not is_instance_valid(device) or not device in devices:
			_state.erase(device)
			_life.forget(device)
	networks.clear()
	var left := devices.duplicate()
	while not left.is_empty():
		var nodes: Array[Node3D] = [left.pop_back()]
		var i := 0
		while i < nodes.size():
			for other: Node3D in left.duplicate():
				if near(nodes[i], other):
					left.erase(other)
					nodes.append(other)
			i += 1
		networks.append({ "nodes": nodes, "makes": 0.0, "uses": 0.0, "stored": 0.0, "room": 0.0, "powered": 0 })
	_cables_wait = 2


## Tells life.gd about a new device. The platform of a lift carries the player, so it is a body of its own.
func _add_moving(part: Node3D) -> void:
	var more: Array[MeshInstance3D] = []
	if part.get_meta("part") == "lift":
		var plate := AnimatableBody3D.new()
		plate.sync_to_physics = false
		plate.position.y = 0.2
		plate.set_meta("belongs_to", part)
		var data: Dictionary = Shapes.get_shape("lift_plate", "stone")
		var model := MeshInstance3D.new()
		model.mesh = data["mesh"]
		plate.add_child(model)
		more.append(model)
		for entry: Array in data["shapes"]:
			var shape := CollisionShape3D.new()
			shape.shape = entry[0]
			shape.transform = entry[1]
			plate.add_child(shape)
		part.add_child(plate)
		_building.make_usable(plate, _lift_text.bind(part), ride.bind(part))
		_building.make_usable(part, _lift_text.bind(part), ride.bind(part))
		_lifts.append({ "device": part, "plate": plate, "up": false, "top": LIFT_HEIGHT })
	_life.add(part, more)


func _lift_text(part: Node3D) -> String:
	if not powered(part):
		return "!The lift has no energy"
	return "Send the lift down" if _lift(part)["up"] else "Send the lift up"


func _lift(part: Node3D) -> Dictionary:
	for one in _lifts:
		if one["device"] == part:
			return one
	return {}


## Sends the platform to its other end, as far as there is room above it.
func ride(part: Node3D) -> void:
	if not powered(part):
		return
	var one := _lift(part)
	one["up"] = not one["up"]
	if one["up"]:
		var from: Vector3 = part.to_global(Vector3(0, 3.0, 0))
		var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.UP * LIFT_HEIGHT, 1, [(one["plate"] as AnimatableBody3D).get_rid()]))
		one["top"] = LIFT_HEIGHT if hit.is_empty() else maxf(hit["position"].y - part.global_position.y - 2.4, 0.2)


func _process(delta: float) -> void:
	var day := 1.0
	var sun := Vector3(0.3, 0.8, 0.5)
	if _atmosphere:
		day = (1.0 - _atmosphere.night_amount()) * (1.0 - (0.45 * sky.cloud() if sky else 0.0))
		sun = (_atmosphere._sun as Node3D).global_basis.z
	_life.move(delta, wind(), sun, day)
	_lines_wait -= delta
	if _lines_wait <= 0.0:
		_lines_wait = 0.15
		_conduits.show_lines(_wanted_lines())


## The bright lines: all of them while the player builds, those of one network while he looks at a
## device of it, otherwise none (-1, its number, -2).
func _wanted_lines() -> int:
	if not _building.held().is_empty():
		return -1
	var hud: Variant = get_parent().get("hud") if get_parent() else null
	if hud is Node and is_instance_valid(hud) and hud.get("_build_open") == true:
		return -1
	var target: Variant = _building.get("_aim_target")
	if is_instance_valid(target) and _state.has(target):
		for i in networks.size():
			if target in networks[i]["nodes"]:
				return i
	return -2


## 0 = calm, 1 = storm.
func wind() -> float:
	return clampf(sky.storminess(), 0.0, 1.0) if sky and sky.has_method("storminess") else 0.0


# --- Levels -----------------------------------------------------------------

func level(device: Node3D) -> int:
	return int(_state[device]["level"]) if _state.has(device) else 1


func better(device: Node3D) -> float:
	return 1.0 + BETTER * (level(device) - 1)


static func level_price(now: int) -> Dictionary:
	return { "stone": 8 * now, "crystal": 6 * now }


func _level_text(device: Node3D) -> String:
	if not _state.has(device) or level(device) >= LEVELS:
		return ""
	var price := level_price(level(device))
	return ("" if _progress.have(price) == "" else "!") + "Improve to level %d (%s)" % [level(device) + 1, _progress.price_text(price)]


func improve(device: Node3D) -> void:
	if level(device) < LEVELS and _progress.pay(level_price(level(device))):
		_state[device]["level"] = level(device) + 1
		_building.part_placed.emit(_top(device), "crystal")


## Whether a crystal bench beside the player has energy: things cost less there.
func bench_ready() -> bool:
	for device: Variant in _state:
		if is_instance_valid(device) and device.get_meta("part") == "crystal_bench" and _state[device]["on"] and device.global_position.distance_to(_building._player.global_position) < 6.0:
			return true
	return false


## The longer reach of the two counts, so a relay also fetches distant devices.
func near(a: Node3D, b: Node3D) -> bool:
	return a.global_position.distance_to(b.global_position) <= maxf(float(energy_of(a)["range"]), float(energy_of(b)["range"]))


func _top(device: Node3D) -> Vector3:
	return device.to_global(Vector3.UP * { "relay": 1.72, "generator": 1.7, "sun_leaf": 1.2, "battery": 1.45, "energy_lamp": 1.45, "storm_rod": 2.2, "garden_bed": 0.4, "crusher": 1.5, "wind_catcher": 3.4, "crystal_bench": 1.5, "lift": 1.4, "harvester": 1.1, "purifier": 1.5 }.get(device.get_meta("part"), 1.0))


## The shortest connections that hold each network together, starting at its first source of energy.
func _lay_cables() -> void:
	var links := []
	var bodies: Array[RID] = []
	for n in networks.size():
		var nodes: Array = networks[n]["nodes"]
		var sources := nodes.filter(func(d: Node3D) -> bool: return energy_of(d).has("makes"))
		var first: Node3D = sources[0] if not sources.is_empty() else nodes[0]
		var best := {} # device -> [distance, from]
		for device: Node3D in nodes:
			best[device] = [INF, null]
		var last := first
		best.erase(first)
		while not best.is_empty():
			var next: Node3D = null
			for device: Node3D in best:
				var away := device.global_position.distance_to(last.global_position)
				if away < best[device][0] and near(last, device):
					best[device] = [away, last]
				if best[device][1] != null and (next == null or best[device][0] < best[next][0]):
					next = device
			if next == null:
				break
			links.append([best[next][1], next, n])
			best.erase(next)
			last = next
	for part: Node3D in _building.placed_parts(): # cables lie on floors and ground, not on furniture
		if part is CollisionObject3D and _building.definition(part.get_meta("part")).get("slot", "") == "free":
			bodies.append(part.get_rid())
	var player: Variant = _building.get("_player")
	if player is CollisionObject3D:
		bodies.append(player.get_rid())
	for lift in _lifts:
		if is_instance_valid(lift["plate"]):
			bodies.append(lift["plate"].get_rid())
	_conduits.rebuild(links, _top, bodies)
	for n in networks.size():
		_conduits.set_flow(n, _alive(networks[n]))


# --- What one sees ----------------------------------------------------------

## Whether there is any energy in a network.
func _alive(net: Dictionary) -> bool:
	return net["makes"] > 0.0 or net["stored"] > 0.0


## Whether a machine really works now: it has energy, room for more, and something to do.
func works(device: Node3D) -> bool:
	var info := machine_of(device)
	var state: Dictionary = _state[device]
	if info.is_empty() or not state["on"] or state["idle"] or info.has("most") and stored(device) >= int(info["most"]):
		return false
	for thing: String in info.get("takes", {}):
		if int(_building.inventory.get(thing, 0)) < int(info["takes"][thing]) + int(info["spare"]):
			return false
	return true


func _show(net: Dictionary, device: Node3D) -> void:
	var part: String = device.get_meta("part")
	var info := machine_of(device)
	var power := float(_state[device]["on"] and (_alive(net) or rained_on(device) or helped(device)))
	var full := level(device) / float(LEVELS)
	var work := power > 0.0
	match part:
		"relay":
			power = float(_alive(net))
			work = power > 0.0
		"generator", "wind_catcher":
			power = 1.0
			work = true
		"sun_leaf":
			power = clampf(makes(device) / maxf(float(energy_of(device)["makes"]) * better(device), 0.1), 0.0, 1.0)
			work = power > 0.1
		"storm_rod":
			power = 1.0 if sky and sky.thunder() else 0.5
			work = true
		"battery":
			full = _state[device]["charge"] / capacity(device)
			power = 0.75 if full > 0.0 else 0.0
			work = full > 0.0
		"energy_lamp":
			power *= 1.0 if uses(device) > 0.0 else 0.5
	if not info.is_empty():
		work = works(device)
		full = stored(device) / float(info["most"]) if info.has("most") else clampf(_state[device]["time"] / float(info["seconds"]), 0.0, 1.0)
	_life.tell(device, power, full, work)


func makes(device: Node3D) -> float:
	var info := energy_of(device)
	var amount := float(info.get("makes", 0.0))
	if info.get("when", "") == "sun":
		amount *= 1.0 - _atmosphere.night_amount() if _atmosphere else 1.0
		amount *= 1.0 - (0.6 * sky.cloud() if sky else 0.0)
	if info.has("storm") and sky and sky.thunder():
		amount = float(info["storm"])
	amount += float(info.get("wind", 0.0)) * wind()
	if helped(device) and info.has("makes"):
		amount += HELP * float(_state[device]["help"]["strength"])
	return amount * better(device) * (1.0 + _progress.bonus("energy"))


func capacity(device: Node3D) -> float:
	return float(energy_of(device).get("stores", 0.0)) * better(device)


## Lamps only use energy when it is dark.
func uses(device: Node3D) -> float:
	var amount := float(energy_of(device).get("uses", 0.0))
	if device.get_meta("part") == "energy_lamp" and _atmosphere and _atmosphere.night_amount() < 0.05:
		return 0.0
	if rained_on(device) or helped(device):
		return 0.0
	return amount


## A garden bed in the rain has all the water it needs, with or without energy.
func rained_on(device: Node3D) -> bool:
	return _state.has(device) and _state[device].get("wet", false)


func powered(device: Node3D) -> bool:
	return _state.has(device) and _state[device]["on"]


func _physics_process(delta: float) -> void:
	for one: Dictionary in _lifts.duplicate():
		if not is_instance_valid(one["device"]):
			_lifts.erase(one)
			continue
		if powered(one["device"]):
			var goal: float = one["top"] if one["up"] else 0.2
			one["plate"].position.y = move_toward(one["plate"].position.y, goal, LIFT_SPEED * delta)
	if _cables_wait >= 0:
		_cables_wait -= 1
		if _cables_wait < 0:
			_lay_cables()
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = TICK
	tick(TICK)


func tick(seconds: float) -> void:
	if _dirty or networks.any(func(net: Dictionary) -> bool: return net["nodes"].any(func(d: Variant) -> bool: return not is_instance_valid(d) or d.is_queued_for_deletion())):
		rebuild()
	var lit := false
	var most := 0
	for net in networks:
		_run_network(net, seconds)
		most = maxi(most, net["powered"])
		lit = lit or net["spire"]
	if most > 0:
		_progress.reach("powered any", 1.0)
		_progress.reach("powered most", most)
	spire_powered = lit
	if lit and _progress.has("frame"):
		_progress.mark("spire powered")


func _run_network(net: Dictionary, seconds: float) -> void:
	var supply := 0.0
	var wanted := 0.0
	var charge := 0.0
	var room := 0.0
	var cells: Array[Node3D] = []
	for device: Node3D in net["nodes"]:
		_tire(device, seconds)
		if machine_of(device).get("bonus") == "farm":
			_state[device]["wet"] = sky != null and sky.has_method("rains_on") and sky.rains_on(device.global_position + Vector3.UP * 0.9)
		supply += makes(device)
		wanted += uses(device)
		var stores := capacity(device)
		if stores > 0.0:
			cells.append(device)
			charge += _state[device]["charge"]
			room += stores
	net["makes"] = supply
	net["uses"] = wanted
	net["room"] = room
	var budget := supply + charge / seconds
	var spent := 0.0
	net["powered"] = 0
	for device: Node3D in net["nodes"]: # those that joined first are served first
		var need := uses(device)
		var on := spent + need <= budget + 0.001 and energy_of(device).has("uses")
		if on:
			spent += need
			net["powered"] += 0 if rained_on(device) else 1 # that is no energy
		_switch(device, on)
	# What the spire would take besides everything else.
	net["spire"] = supply - spent >= SPIRE_USES - 0.001 and net["nodes"].any(func(d: Node3D) -> bool: return d.global_position.distance_to(_world.get_node("Beacon").global_position) < SPIRE_REACH)
	var now := clampf(charge + (supply - spent) * seconds, 0.0, room)
	net["stored"] = now
	for cell in cells:
		_state[cell]["charge"] = now * capacity(cell) / room
	for device: Node3D in net["nodes"]:
		if not machine_of(device).is_empty():
			_run_machine(device, seconds)
		_show(net, device)
	_conduits.set_flow(networks.find(net), _alive(net))


func _switch(device: Node3D, on: bool) -> void:
	if _state[device]["on"] == on:
		return
	_state[device]["on"] = on
	if device.get_meta("part") == "energy_lamp":
		for light: Node in device.get_children():
			if light is OmniLight3D:
				light.set_meta("off", not on)
				_building._update_lights()


# --- Friends who drive machines ----------------------------------------------

## A friend gives a machine or a generator its power for the next seconds, see creatures/jobs.gd.
func help(device: Node3D, who: Node3D, strength: float) -> void:
	if _state.has(device):
		_state[device]["help"] = { "who": who, "strength": strength, "left": 3.0 }


func helped(device: Node3D) -> bool:
	return _state.has(device) and _state[device].has("help")


## Whether a lamp has energy to burn, by day too.
func burns(device: Node3D) -> bool:
	return powered(device) and networks.any(func(net: Dictionary) -> bool: return device in net["nodes"] and _alive(net))


## Beds are for farmers, and lamps, benches and lifts only take what a generator gives.
func can_be_driven(device: Node3D) -> bool:
	return energy_of(device).has("makes") or not machine_of(device).is_empty() and machine_of(device).get("bonus") != "farm"


func is_full(device: Node3D) -> bool:
	return machine_of(device).has("most") and stored(device) >= int(machine_of(device)["most"])


## 3 = a machine that stands still, 2 = one that runs, 1 = a generator, 0 = no use.
func wants_help(device: Node3D, who: Node3D) -> int:
	if not can_be_driven(device) or is_full(device) or helped(device) and _state[device]["help"]["who"] != who:
		return 0
	if energy_of(device).has("makes"):
		return 1
	if not _has_material(device) or _state[device]["idle"] and not helped(device) and not powered(device) and machine_of(device).has("gathers"):
		return 0
	return 3 if helped(device) or not powered(device) else 2


func _has_material(device: Node3D) -> bool:
	var info := machine_of(device)
	for thing: String in info.get("takes", {}):
		if int(_building.inventory.get(thing, 0)) < int(info["takes"][thing]) + int(info["spare"]):
			return false
	return true


func _tire(device: Node3D, seconds: float) -> void:
	if helped(device):
		_state[device]["help"]["left"] -= seconds
		if _state[device]["help"]["left"] <= 0.0 or not is_instance_valid(_state[device]["help"]["who"]):
			_state[device].erase("help")


# --- Machines ---------------------------------------------------------------

func stored(device: Node3D) -> int:
	var sum := 0
	for thing: String in _state[device]["store"]:
		sum += int(_state[device]["store"][thing])
	return sum


func _run_machine(device: Node3D, seconds: float) -> void:
	var info := machine_of(device)
	var state: Dictionary = _state[device]
	var speed := 1.0 if state["on"] else float(info.get("idle", 0.0))
	if speed <= 0.0 or info.has("most") and stored(device) >= int(info["most"]):
		return
	if info.get("bonus") == "farm" and sky and sky.has_method("farm_factor"):
		speed *= float(sky.farm_factor())
	if helped(device):
		speed *= 1.0 + HELP_SPEED * float(state["help"]["strength"])
	state["time"] += seconds * speed * (1.0 + (_progress.bonus(info["bonus"]) if info.has("bonus") else 0.0))
	if state["time"] < float(info["seconds"]):
		return
	state["time"] = 0.0
	if info.get("heals", false):
		state["idle"] = _restoration.help(_discovery.place_at(device.global_position), _restoration.KINDS, "The purifier") == ""
		return
	if info.has("gathers"):
		_harvest(device, float(info["gathers"]))
		return
	if info.has("takes"):
		for thing: String in info["takes"]:
			if int(_building.inventory.get(thing, 0)) < int(info["takes"][thing]) + int(info["spare"]):
				return
		_progress.pay(info["takes"])
	for thing: String in info["makes"]:
		state["store"][thing] = int(state["store"].get(thing, 0)) + int(info["makes"][thing])


## The nearest thing that is ripe goes into the store of the harvester.
func _harvest(device: Node3D, reach: float) -> void:
	var best: Node3D = null
	_world.wake(device.global_position, reach)
	for body: Node3D in get_tree().get_nodes_in_group("harvestable"):
		var away := body.global_position.distance_to(device.global_position)
		if away < reach and not (body.has_method("ripe") and not body.ripe()) and (best == null or away < best.global_position.distance_to(device.global_position)):
			best = body
	_state[device]["idle"] = best == null
	if best == null:
		return
	var got: Dictionary = _building.take(best)
	if got.is_empty():
		return
	var store: Dictionary = _state[device]["store"]
	store[got["resource"]] = int(store.get(got["resource"], 0)) + int(got["amount"])
	if int(got["fiber"]) > 0:
		store["fiber"] = int(store.get("fiber", 0)) + int(got["fiber"])
	for fruit: String in got.get("fruit", {}):
		store[fruit] = int(store.get(fruit, 0)) + int(got["fruit"][fruit])


func _text(device: Node3D) -> String:
	if not _state.has(device):
		return ""
	if stored(device) > 0:
		return "Take " + _progress.price_text(_state[device]["store"])
	if not _state[device]["on"] and not machine_of(device).has("idle"):
		return "!It has no energy"
	return ""


func collect(device: Node3D) -> void:
	var store: Dictionary = _state[device]["store"]
	for thing: String in store:
		_progress.give(thing, int(store[thing]))
		_progress.note("gathered " + thing, int(store[thing]))
	_state[device]["store"] = {}


## A thunderbolt looks for a rod; see sky.gd.
func rod_near(at: Vector3, reach: float) -> Node3D:
	for device: Variant in _state:
		if is_instance_valid(device) and device.get_meta("part") == "storm_rod" and device.global_position.distance_to(at) < reach:
			return device
	return null


func strike(rod: Node3D) -> void:
	for net in networks:
		if rod in net["nodes"]:
			for cell: Node3D in net["nodes"]:
				var most := capacity(cell)
				if most > 0.0:
					_state[cell]["charge"] = minf(_state[cell]["charge"] + 60.0, most)
	struck.emit(rod.global_position + Vector3.UP * 5.0)


# --- Saving -----------------------------------------------------------------

static func _key(device: Node3D) -> String:
	var at := device.global_position
	return "%s %d %d %d" % [device.get_meta("part"), roundi(at.x * 4.0), roundi(at.y * 4.0), roundi(at.z * 4.0)]


func save_data() -> Dictionary:
	var data := {}
	for device: Variant in _state:
		if is_instance_valid(device) and (_state[device]["charge"] > 0.0 or stored(device) > 0 or _state[device]["time"] > 0.0 or level(device) > 1):
			data[_key(device)] = { "charge": _state[device]["charge"], "store": _state[device]["store"], "time": _state[device]["time"], "level": level(device) }
	return data


func load_data(data: Dictionary) -> void:
	_waiting = data
	rebuild()
	_waiting = {}


func _take_back(device: Node3D) -> void:
	var entry: Variant = _waiting.get(_key(device))
	if not entry is Dictionary:
		return
	var state: Dictionary = _state[device]
	state["level"] = int(clampf(Save.number(entry.get("level"), 1), 1, LEVELS))
	state["charge"] = clampf(Save.number(entry.get("charge"), 0.0), 0.0, capacity(device))
	state["time"] = maxf(Save.number(entry.get("time"), 0.0), 0.0)
	if entry.get("store") is Dictionary:
		for thing: Variant in entry["store"]:
			var amount := int(clampf(Save.number(entry["store"][thing], 0), 0, 99))
			if thing is String and amount > 0:
				state["store"][thing] = amount
