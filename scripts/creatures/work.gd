extends RefCounted
## The tasks of a tamed creature that does not follow the player: staying, patrolling, gathering,
## carrying things home, and the work that its species is good at ("work" in data/species.json).

const Species = preload("res://scripts/creatures/species.gd")

const REACH := 26.0 ## how far from its place it looks for something to gather

var _c: Node3D
var _m: Node3D
var _player: CharacterBody3D
var _target: Node3D
var _wait := 0.0
var _corner := 0
var _made := 0.0
var _tired := 0.0
var _last := 0.0


func _init(creature: Node3D, manager: Node3D, player: CharacterBody3D) -> void:
	_c = creature
	_m = manager
	_player = player


func start() -> void:
	_target = null
	_wait = 0.0
	_corner = 0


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
	if _c.r.hunger <= 0.0 and _c.r.task in ["gather", "work", "transport"]:
		_c.stroll(3.0)
		if fmod(now, 40.0) < 0.2:
			_m.message.emit("%s is too hungry to work" % _c.title())
		return
	if night > 0.85 and _c.r.task in ["stay", "work"] and _c.info["active"] == "day":
		_c.state = _c.Do.SLEEP
		_c.halt()
		return
	if _c.state == _c.Do.SLEEP:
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
	var base: Vector3 = _m.base()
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
			_c.stroll(4.0)
			return
		_target = _m.nearest_harvest(_c.nest(), _c.r.gathers, REACH, _c)
		if _target == null:
			_wait = 12.0
			if _c.r.load_weight() > 0.0:
				_deliver()
			return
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
		_c.stroll(3.0)
		return
	if _walk(_m.base(_c), 3.5 + _c.radius()):
		_unload()


func _unload() -> void:
	if _c.r.bag.is_empty():
		return
	_m.unload(_c)


func _transport() -> void:
	if _c.r.load_weight() > 0.0 and (_c.r.room() < 10 or _m.fullest(_c) == null):
		if _walk(_m.base(_c), 3.5 + _c.radius(), true):
			_unload()
		return
	var giver: Node3D = _m.fullest(_c)
	if giver == null:
		if _far(_m.base(_c)) > 8.0:
			_walk(_m.base(_c), 6.0)
		else:
			_c.stroll(3.0)
		return
	if _walk(giver.global_position, _c.radius() + giver.radius() + 1.0, true) and _wait <= 0.0:
		_wait = 1.0
		_m.hand_over(giver, _c)


## What its kind does by itself at the base.
func _work(delta: float) -> void:
	var info: Dictionary = _c.info
	_c.stroll(6.0)
	_made += delta * (1.0 if _c.r.happiness > 40.0 else 0.5) * (1.0 + 0.03 * _c.r.level) * _m.work_speed(_c)
	if info.has("makes"):
		var makes: Array = info["makes"]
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
	if "farm" in info["work"] and _wait <= 0.0:
		_wait = 6.0 / _m.work_speed(_c)
		_m.tend(_c)
	if "heal" in info["work"] and _wait <= 0.0:
		_wait = 5.0 / _m.work_speed(_c)
		_m.moves.mend_around(_c, 10.0, 0.04)
	if _c.r.load_weight() >= 12.0 and _far(_m.base(_c)) < 40.0 and _m.porter_for(_c) == null:
		if _walk(_m.base(_c), 3.5 + _c.radius()):
			_unload()
