extends RefCounted
## What friends with a job find at home: crates with room, machines that they can drive, things that lie around, plants to
## look after, and foes in the dark. work.gd walks them there; this file only knows the places. creatures.gd owns it.

const CRATE := 32.0 ## metres from its place, or from the workbench, to a crate
const MACHINE := 18.0 ## to a machine that it drives
const LOOSE := 28.0 ## to things that lie around
const PLANT := 14.0 ## to beds and bushes
const WATCH := 24.0 ## a guard sees foes so far from its post
const LEASH := 34.0 ## and goes after them so far
const FULL := 4 ## things in a machine before somebody comes for them
const HOLD := 60.0 ## seconds that things wait for the one who carries them
## "power" in data/species.json -> what they give, and the colour of it
const POWERS := {
	"storm": ["its lightning", Color(0.44, 0.96, 1.0)], "crystal": ["its crystals", Color(0.78, 0.55, 1.0)],
	"fire": ["its fire", Color(1.0, 0.55, 0.22)], "light": ["its light", Color(1.0, 0.84, 0.48)],
}

var _m: Node3D # creatures.gd


func _init(manager: Node3D) -> void:
	_m = manager


## energy.gd and progress.gd are only known to the whole game, not to small tests.
func _game() -> Node:
	return _m.companions.main if _m.companions else null


func energy() -> Node3D:
	return _game().energy if _game() else null


func storage() -> Node3D:
	return _m._building.storage


# --- Crates -----------------------------------------------------------------

func _crates(c: Node3D) -> Array:
	if storage() == null:
		return []
	var home: Vector3 = _m.base(c)
	return storage().crates.keys().filter(func(crate: Variant) -> bool:
		return is_instance_valid(crate) and minf(crate.global_position.distance_to(c.nest()), crate.global_position.distance_to(home)) < CRATE)


## The nearest crate that something fits into, or null.
func crate_for(c: Node3D) -> Node3D:
	var best: Node3D = null
	for crate: Node3D in _crates(c):
		if storage().filled(crate) < storage().room(crate) and (best == null or crate.global_position.distance_to(c.global_position) < best.global_position.distance_to(c.global_position)):
			best = crate
	return best


## Why its load goes to the player, or "".
func crate_trouble(c: Node3D) -> String:
	if crate_for(c) != null:
		return ""
	return "No crate nearby" if _crates(c).is_empty() else "All crates are full"


# --- Things to carry --------------------------------------------------------

## The nearest thing that lies around: a row of loot.gd, or {}. All of them wait for a while for the one who carries.
func loose(c: Node3D) -> Dictionary:
	var best := {}
	for thing: Dictionary in _m.loot.lying(c.nest(), LOOSE):
		if float(thing.get("held", 0.0)) > HOLD:
			continue
		var other: Variant = thing.get("wanted")
		if is_instance_valid(other) and other != c and other.r.task == "transport" and other.alive():
			continue
		thing["held"] = float(thing.get("held", 0.0)) + 0.16
		thing["time"] = maxf(thing["time"], 1.5)
		if best.is_empty() or c._flat(thing["to"]) < c._flat(best["to"]):
			best = thing
	if not best.is_empty():
		best["wanted"] = c
	return best


func take_loose(c: Node3D, thing: Dictionary) -> void:
	var left: int = c.r.stow(thing["id"], int(thing["amount"]))
	c.carried += int(thing["amount"]) - left
	_m.loot.taken(thing, left)


## The machine nearby that holds the most and should be emptied, or null.
func full_machine(c: Node3D) -> Node3D:
	var best: Node3D = null
	for device in _devices(c.nest(), LOOSE):
		if energy().stored(device) >= FULL and (best == null or energy().stored(device) > energy().stored(best)):
			best = device
	return best


func empty_machine(c: Node3D, device: Node3D) -> void:
	var store: Dictionary = energy()._state[device]["store"]
	for thing: String in store.keys():
		var left: int = c.r.stow(thing, int(store[thing]))
		var got := int(store[thing]) - left
		if got > 0:
			c.carried += got
			_game().progress.note("gathered " + thing, got)
		if left > 0:
			store[thing] = left
		else:
			store.erase(thing)


# --- Machines ---------------------------------------------------------------

func _devices(at: Vector3, reach: float) -> Array[Node3D]:
	var list: Array[Node3D] = []
	if energy() == null:
		return list
	for device: Variant in energy()._state:
		if is_instance_valid(device) and not device.is_queued_for_deletion() and device.global_position.distance_to(at) < reach:
			list.append(device)
	return list


## What it should drive: a machine without energy before one that runs, and that before a generator. null = nothing.
func machine_for(c: Node3D, now: Node3D) -> Node3D:
	var best: Node3D = null
	var most := 0.0
	for device in _devices(c.nest(), MACHINE):
		var worth := float(energy().wants_help(device, c)) * 100.0
		if worth <= 0.0:
			continue
		worth += (40.0 if device == now else 0.0) - device.global_position.distance_to(c.nest())
		if worth > most:
			most = worth
			best = device
	return best


## Why it has nothing to drive.
func machine_trouble(c: Node3D) -> String:
	var list := _devices(c.nest(), MACHINE).filter(func(d: Node3D) -> bool: return energy().can_be_driven(d))
	if list.is_empty():
		return "No machine nearby"
	if list.any(func(d: Node3D) -> bool: return energy().is_full(d)):
		return "The machines are full"
	return "The machines have enough help" if list.any(func(d: Node3D) -> bool: return energy().helped(d)) else "The machines lack material"


func name_of(part: Node3D) -> String:
	return _m._building.definition(part.get_meta("part"))["name"].to_lower()


## One push: a beam in the colour of its power, and sparks.
func drive(c: Node3D, device: Node3D) -> void:
	energy().help(device, c, 1.0 + 0.01 * c.r.level)
	var top: Vector3 = energy()._top(device)
	if c.rig:
		c.rig.act("cast", 0.5)
	if c.global_position.distance_to(_m._player.global_position) < 40.0:
		_m.moves.beam(c.mouth(), top, POWERS[c.info["power"]][1])
		_m.powered.emit(top, c.info["power"] in ["fire", "light"])


# --- Plants -----------------------------------------------------------------

## Where a farmer goes next: to what is ripe, else to the plant after the last one. null = there is nothing to look after.
func plant_for(c: Node3D, last: Node3D) -> Node3D:
	var plants: Array = _m.bushes_near(c.nest(), PLANT)
	for bush: Node3D in plants:
		if bush.ripe():
			return bush
	for device in _devices(c.nest(), PLANT):
		if device.get_meta("part") == "garden_bed":
			if energy().stored(device) >= FULL * 2:
				return device
			plants.append(device)
	if plants.is_empty():
		return null
	return plants[(plants.find(last) + 1) % plants.size()]


# --- Foes -------------------------------------------------------------------

## The nearest dangerous creature around a post, whether it is after somebody or not.
func intruder(at: Vector3, reach := WATCH) -> Node3D:
	var best: Node3D = null
	for creature: Node3D in _m.all:
		if creature.dangerous() and creature.alive() and not creature.buried and not creature.dazed() and creature.r.progress <= 0.0:
			var distance: float = creature.global_position.distance_to(at)
			if distance < reach:
				reach = distance
				best = creature
	return best
