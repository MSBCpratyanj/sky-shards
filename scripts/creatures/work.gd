extends RefCounted
## The tasks of a tamed creature that does not follow the player: staying, patrolling, gathering,
## carrying things home, driving machines, guarding, and the work that its species is good at ("work" in data/species.json).
## Loads go into a crate nearby, or to the player if there is none.

const Species = preload("res://scripts/creatures/species.gd")
const Jobs = preload("res://scripts/creatures/jobs.gd")

const REACH := 26.0 ## how far from its place it looks for something to gather
const PUSH := 1.4 ## seconds between two pushes at a machine
const DUSK := 0.35 ## of the night, from which on a guard walks its rounds
const ROUND := 12.0 ## metres from its post

var says := "" ## what it is doing right now, for the card; "" = nothing special
var trouble := false ## whether that is why it cannot work

var _c: Node3D
var _m: Node3D
var _player: CharacterBody3D
var _target: Node3D
var _wait := 0.0
var _corner := 0
var _made := 0.0
var _tired := 0.0
var _last := 0.0
var _crate: Node3D
var _load := {} # what it goes to fetch: { kind, loose, machine or friend }


func _init(creature: Node3D, manager: Node3D, player: CharacterBody3D) -> void:
	_c = creature
	_m = manager
	_player = player


func start() -> void:
	_target = null
	_wait = 0.0
	_corner = 0
	_crate = null
	_load = {}
	says = ""
	trouble = false


func _tell(text: String, bad := false) -> void:
	says = text
	trouble = bad


## What it can gather, from its work.
static func gathers(info: Dictionary) -> Array[String]:
	var list: Array[String] = []
	for job: String in info["work"]:
		match job:
			"wood", "stone", "crystal":
				list.append(job)
			"farm":
				list.append("berry")
	return list


func think(night: float) -> void:
	var now: float = _c._clock
	var delta := clampf(now - _last, 0.0, 1.0)
	_last = now
	_wait = maxf(_wait - delta, 0.0)
	_tell("")
	if _c.r.hunger <= 0.0 and _c.r.task in ["gather", "work", "transport", "power"]:
		_tell("Too hungry to work", true)
		_c.stroll(3.0)
		if fmod(now, 40.0) < 0.2:
			_m.message.emit("%s is too hungry to work" % _c.title())
		return
	if night > 0.85 and _c.r.task in ["stay", "work", "power"] and _c.info["active"] == "day":
		_tell("Sleeps until morning")
		_c.state = _c.Do.SLEEP
		_c.halt()
		return
	if _c.state == _c.Do.SLEEP and _c.r.task != "guard":
		_c.state = _c.Do.IDLE
	match _c.r.task:
		"stay":
			if _far(_c.nest()) > 5.0:
				_c.state = _c.Do.GO
				_c.go(_c.nest(), _c.walk_speed(), 1.0)
			else:
				_c.stroll(2.0)
		"return":
			_go_home()
		"patrol":
			_patrol()
		"gather":
			_gather()
		"transport":
			_transport()
		"work":
			_work(delta)
		"power":
			_drive(delta)
		"guard":
			_guard(night)


func _far(at: Vector3) -> float:
	return Vector2(at.x - _c.global_position.x, at.z - _c.global_position.z).length()


func _walk(to: Vector3, arrive: float, fast := false) -> bool:
	if _far(to) <= arrive:
		_c.halt()
		return true
	_c.state = _c.Do.WORK
	_c.go(to, _c.run_speed() * 0.8 if fast else _c.walk_speed() * 1.6, arrive * 0.8)
	if _c._blocked > 4.0: # it cannot get there on foot
		_c._blocked = 0.0
		var spot: Vector3 = _m.free_spot(to, _c, arrive)
		if spot.is_finite():
			if _c.can_fly():
				_c.fly_to(spot)
			else:
				_c.appear(spot)
	return false


func _go_home() -> void:
	if _c.r.load_weight() > 0.0 and _bring(true):
		return
	var base: Vector3 = _m.base(_c)
	if _walk(base, 4.0 + _c.radius(), true):
		_unload()
		_c.set_task("stay")
		_m.message.emit("%s is home" % _c.title())


func _patrol() -> void:
	if "scout" in _c.info["work"]:
		_made += 0.16
		if _made > 80.0:
			_made = 0.0
			_m.scout_finds(_c)
	_c.state = _c.Do.WORK
	var corner: Vector3 = _c.nest() + Vector3.FORWARD.rotated(Vector3.UP, _corner * TAU / 6.0) * 9.0
	if _far(corner) < 1.8 or _c._blocked > 0.8:
		_corner += 1
		_c._blocked = 0.0
		corner = _c.nest() + Vector3.FORWARD.rotated(Vector3.UP, _corner * TAU / 6.0) * 9.0
	_c.go(corner, _c.walk_speed() * 1.2, 1.2)


func _gather() -> void:
	if _c.r.room() < 3 or _c.r.load_weight() >= 30.0:
		_deliver()
		return
	if not is_instance_valid(_target) or not _target.is_in_group("harvestable") or _target.has_method("ripe") and not _target.ripe():
		_target = null
		if _wait > 0.0:
			_tell("Nothing to gather nearby", true)
			_c.stroll(4.0)
			return
		_target = _m.nearest_harvest(_c.nest(), _c.r.gathers, REACH, _c)
		if _target == null:
			_wait = 12.0
			if _c.r.load_weight() > 0.0:
				_deliver()
			return
	_tell("Gathers %s" % { "berry": "berries" }.get(_c.r.gathers, _c.r.gathers))
	if _walk(_target.global_position, _c.radius() + 1.3):
		_c.face(_target.global_position)
		if _wait > 0.0:
			return
		_wait = 1.6 / _m.work_speed(_c)
		_tired += 1.0
		if _c.rig:
			_c.rig.act(_c.info["primary"]["move"], 0.4)
		if _tired >= {"wood": 3.0, "stone": 3.0, "crystal": 3.0}.get(_c.r.gathers, 1.0):
			_tired = 0.0
			_m.creature_harvests(_c, _target)
			_target = null
	elif _far(_target.global_position) > REACH * 1.6:
		_target = null


## Brings what it carries to the base, or lets a porter have it.
func _deliver() -> void:
	if _m.porter_for(_c) != null and _c.r.room() > 3:
		_tell("Waits for its load to be fetched")
		_c.stroll(3.0)
		return
	_bring(false)


## Takes its load to the nearest crate with room; the workbench is where the player gets it. Returns false when it is there.
func _bring(fast: bool) -> bool:
	if not is_instance_valid(_crate) or not _m.jobs.storage().crates.has(_crate) or _m.jobs.storage().filled(_crate) >= _m.jobs.storage().room(_crate):
		_crate = _m.jobs.crate_for(_c)
	if _crate == null:
		_tell(_m.jobs.crate_trouble(_c) + ", brings it to you", true)
		if _walk(_m.base(_c), 3.5 + _c.radius(), fast):
			_unload()
			return false
		return true
	_tell("Brings things to a crate")
	if not _walk(_crate.global_position, _c.radius() + 1.2, fast):
		return true
	_c.face(_crate.global_position)
	if _c.rig:
		_c.rig.act(_c.info["primary"]["move"], 0.3)
	_m.unload(_c, _crate)
	_wait = 0.8
	_crate = null
	return false


func _unload() -> void:
	if _c.r.bag.is_empty():
		return
	_m.unload(_c)


## Fetches loot that lies around, what machines have made, and what others have gathered.
func _transport() -> void:
	if _wait > 0.0:
		_tell("Loads and unloads")
		return
	if _c.r.room() > 0:
		_choose_load()
	else:
		_load = {}
	if _load.is_empty() or _c.r.load_weight() > 0.0 and _c.r.room() < 10:
		if _c.r.load_weight() > 0.0:
			_bring(true)
			return
		var why: String = _m.jobs.crate_trouble(_c)
		_tell("Nothing to carry" if why == "" else why, why != "")
		if _far(_c.nest()) > 10.0:
			_walk(_c.nest(), 5.0)
		else:
			_c.stroll(4.0)
		return
	match _load["kind"]:
		"loose":
			_tell("Picks things up")
			if _walk(_load["what"]["to"], _c.radius() + 0.7, true):
				_c.face(_load["what"]["to"])
				_nod()
				_m.jobs.take_loose(_c, _load["what"])
				_wait = 0.5
				_load = {}
		"machine":
			_tell("Empties the %s" % _m.jobs.name_of(_load["what"]))
			if _walk(_load["what"].global_position, _c.radius() + 1.4, true):
				_c.face(_load["what"].global_position)
				_nod()
				_m.jobs.empty_machine(_c, _load["what"])
				_wait = 0.8
				_load = {}
		"friend":
			var giver: Node3D = _load["what"]
			_tell("Fetches from %s" % giver.title())
			if _walk(giver.global_position, _c.radius() + giver.radius() + 1.0, true):
				_wait = 1.0
				_m.hand_over(giver, _c)
				_load = {}


func _choose_load() -> void:
	_load = {}
	var thing: Dictionary = _m.jobs.loose(_c)
	if not thing.is_empty():
		_load = { "kind": "loose", "what": thing }
		return
	var machine: Node3D = _m.jobs.full_machine(_c)
	if machine != null:
		_load = { "kind": "machine", "what": machine }
		return
	var giver: Node3D = _m.fullest(_c)
	if giver != null:
		_load = { "kind": "friend", "what": giver }


func _nod() -> void:
	if _c.rig:
		_c.rig.act("bite", 0.3)


## What its kind does by itself at the base.
func _work(delta: float) -> void:
	var info: Dictionary = _c.info
	if _c.r.load_weight() >= 12.0 and _m.porter_for(_c) == null and (_far(_m.base(_c)) < 40.0 or _m.jobs.crate_for(_c) != null):
		_bring(false)
		return
	_made += delta * (1.0 if _c.r.happiness > 40.0 else 0.5) * (1.0 + 0.03 * _c.r.level) * _m.work_speed(_c)
	if info.has("makes"):
		var makes: Array = info["makes"]
		_tell("Makes %s" % makes[0])
		if _made > float(makes[2]):
			_made = 0.0
			var amount := int(makes[1]) * (2 if _m.masters(_c, "plenty") else 1)
			if _c.r.stow(makes[0], amount) == 0:
				_c.carried += amount
				_m.deed(_c, "make", amount)
				_m._gain(_c, 2.0)
				_c.cheer(1.2)
				_m.loved.emit(_c.middle())
			else:
				_m.unload(_c)
	if "heal" in info["work"]:
		_tell("Looks after the hurt")
		if _wait <= 0.0:
			_wait = 5.0 / _m.work_speed(_c)
			_m.moves.mend_around(_c, 10.0, 0.04)
	if "farm" in info["work"]:
		_farm()
	else:
		_c.stroll(6.0)


## Goes from plant to plant.
func _farm() -> void:
	if not is_instance_valid(_target) or _target.is_queued_for_deletion() or _far(_target.global_position) > Jobs.PLANT * 2.5:
		_target = _m.jobs.plant_for(_c, null)
	if _target == null:
		_tell("No garden or bushes nearby", true)
		_c.stroll(6.0)
		return
	_tell("Tends the %s" % ("garden bed" if _target.has_meta("part") else "bushes"))
	if _c._blocked > 1.5: # something stands in the way: another plant then
		_c._blocked = 0.0
		_target = _m.jobs.plant_for(_c, _target)
		return
	if _walk(_target.global_position, _c.radius() + 1.2) and _wait <= 0.0:
		_wait = 6.0 / _m.work_speed(_c)
		_c.face(_target.global_position)
		if _c.rig:
			_c.rig.act("cast", 0.4)
		_m.tend(_c, _target)
		_target = _m.jobs.plant_for(_c, _target)


## Stands at a machine or a generator and gives it its power.
func _drive(delta: float) -> void:
	var last := _target
	_target = _m.jobs.machine_for(_c, _target if is_instance_valid(_target) else null)
	if _target == null:
		_tell(_m.jobs.machine_trouble(_c), true)
		_c.stroll(4.0)
		return
	if _target != last:
		_wait = minf(_wait, 0.3)
	_tell("Goes to the %s" % _m.jobs.name_of(_target))
	if not _walk(_target.global_position, _c.radius() + 2.6):
		return
	_c.face(_target.global_position)
	_tell("Drives the %s with %s" % [_m.jobs.name_of(_target), Jobs.POWERS[_c.info["power"]][0]])
	_made += delta
	if _made > 20.0:
		_made = 0.0
		_m._gain(_c, 2.0)
	if _wait <= 0.0:
		_wait = PUSH
		_m.jobs.drive(_c, _target)


## Rests at its post by day, and goes its rounds when it gets dark. Foes are found in creature.gd.
func _guard(night: float) -> void:
	if night < DUSK:
		if _far(_c.nest()) > 6.0:
			_tell("Goes back to its post")
			_walk(_c.nest(), 3.0)
			return
		_tell("Rests until dark")
		if _c.info["active"] == "night":
			_c.state = _c.Do.SLEEP
			_c.halt()
		else:
			_c.stroll(3.0)
		return
	_tell("Goes its rounds")
	if _c.state == _c.Do.SLEEP:
		_c.state = _c.Do.IDLE
	if _wait > 0.0: # stops and listens
		_c.halt()
		return
	var corner: Vector3 = _c.nest() + Vector3.FORWARD.rotated(Vector3.UP, _corner * TAU / 7.0) * ROUND
	if _far(corner) < 1.8 or _c._blocked > 0.8:
		_corner += 1
		_c._blocked = 0.0
		_wait = 1.5
		return
	_c.state = _c.Do.WORK
	_c.go(corner, _c.walk_speed() * 1.4, 1.2)
