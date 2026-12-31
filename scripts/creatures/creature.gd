extends Node3D
## One creature in the world, wild or tamed. record.gd is who it is, rig.gd draws it, taming.gd is
## how it is won over, work.gd does the tasks that a tamed one was given. creatures.gd owns it.
##
## It is a state machine: think() chooses what to do a few times a second, move() carries that out
## every frame. Every step is checked for ground first, so it cannot walk off an island.

const Gfx = preload("res://scripts/core/gfx.gd")
const Record = preload("res://scripts/creatures/record.gd")
const Rig = preload("res://scripts/creatures/rig.gd")
const Taming = preload("res://scripts/creatures/taming.gd")
const Work = preload("res://scripts/creatures/work.gd")
const Egg = preload("res://scripts/creatures/egg.gd")

enum Do { IDLE, WANDER, SLEEP, FLEE, EAT, FOLLOW, GO, HUNT, FIGHT, DAZED, WORK, RIDDEN, OUT }

const CLIMB := 1.1 ## highest step
const DROP := 1.7
const TERRITORY := 15.0 ## a wild one does not go further from its nest than this
const SEEN := 80.0 ## its model exists within this distance of the camera
const MELT_AT := 1.6 ## seconds on the ground before a beaten wild one turns into light
const MELT_TIME := 1.3
const HARM := { "poison": 0.04, "burn": 0.05, "bleed": 0.035, "acid": 0.05, "shock": 0.02 } ## of its health per second

var r: Record
var info: Dictionary
var rig: Rig ## null while it is far away
var taming: Taming
var work: Work
var state := Do.IDLE
var foe: Node3D ## who it fights: the player or another creature
var ridden := false
var aloft := 0.0 ## metres above the ground
var afloat := false ## whether the last place that ground() gave is on deep water
var _in_water := false
var _under := 0.0 # how far below the surface it swims
var flying := false
var buried := false
var status := {} ## poison, stun, root... -> seconds left
var cool := { "primary": 0.0, "secondary": 0.0, "special": 0.0, "boost": 0.0 }
var velocity := Vector3.ZERO
var lantern := false
var glad := 0.0 ## jumps for joy this long
var leaving := false ## fades away and is gone
var apart := false ## a boss or a part of its fight: not a wild creature, see scripts/bosses/foe.gd
var struck_at := Vector3.INF ## where the blow landed that hurt() is told about next, only for those apart
var night_guest := false ## one that comes with the dark and leaves at dawn
var angry := 0.0
var order: Node3D ## told to attack this one
var full := 0.0 ## seconds until it wants to eat again
var born := 0.0
var carried := 0 ## what it earned of the things in its bag
var picked := 0

var _m: Node3D # creatures.gd
var _player: CharacterBody3D
var _goal := Vector3.INF
var _pace := 0.0
var _arrive := 0.5
var _heading := Vector3.ZERO
var _look_again := 0.0
var _blocked := 0.0
var _yaw := 0.0
var _turned := 0.0
var _clock := randf() * 10.0
var _next := randf() # next decision
var _until := 0.0
var _slope := Vector3.UP
var _tilt := Vector2.ZERO
var _dash := Vector3.ZERO
var _dash_left := 0.0
var _dash_hit := []
var _dash_move := {}
var _lift := 0.0 # speed upwards when thrown or leaping
var _fallen := 0.0 # seconds since it lies on the ground
var _drop := 0.0 # speed with which it falls out of the air
var _out := 0.0 # seconds since it was beaten
var _motes := false # it has begun to turn into light
var _fade := 0.0
var _light: OmniLight3D
var _bar: MeshInstance3D
var _food: Node3D
var _food_done := Callable()
var _eating := 0.0
var _far := 0.0 # time saved up while far away
var _warn := 0.0
var _side := 1.0 if randf() < 0.5 else -1.0
var _flight := {} # a long way through the air: { from, to, time, length }
var _was_island := Vector3.INF
var _look := Vector2.ZERO
var _head_goal := Vector2.ZERO
var _scale := 1.0


func setup(manager: Node3D, player: CharacterBody3D, record: Record) -> void:
	_m = manager
	_player = player
	r = record
	info = r.info
	taming = Taming.new(self, manager, player)
	work = Work.new(self, manager, player)
	name = "%s_%s" % [r.species, r.uid]
	_yaw = r.yaw
	rotation.y = _yaw
	_scale = r.scale()


# --- Facts ------------------------------------------------------------------

func title() -> String:
	return r.title()


func tamed() -> bool:
	return r.tamed


func alive() -> bool:
	return state != Do.OUT and not leaving


func hostile() -> bool:
	return info.get("hostile", false) and not r.tamed


## Attacks people and friends now, or would.
func dangerous() -> bool:
	return hostile() and alive() and state != Do.DAZED


func dazed() -> bool:
	return state == Do.DAZED


func radius() -> float:
	return float(info["size"][0]) * _scale


func middle() -> Vector3:
	return global_position + Vector3.UP * float(info["size"][2]) * _scale


## Bosses have several places where they can be hit, see scripts/bosses/foe.gd. These three are only asked when it is `apart`.
func near_part(_to: Vector3) -> Vector3:
	return middle()


func hit_place(_from: Vector3, _reach: float) -> Vector3:
	return middle()


func met(_a: Vector3, _b: Vector3, _extra := 0.0) -> float:
	return 2.0


func mouth() -> Vector3:
	return rig.socket("mouth").origin if rig else middle()


func ahead() -> Vector3:
	return -global_basis.z


func hovers() -> bool:
	return info.get("hover", false)


func can_fly() -> bool:
	return info["ride"]["mode"] == "fly" and r.growth >= Record.BABY


## The nest of a wild one, the last place where a tame one was told to stay.
func nest() -> Vector3:
	var parent := get_parent() as Node3D
	return parent.to_global(r.home) if r.home.is_finite() else global_position


func set_nest(at: Vector3) -> void:
	r.home = (get_parent() as Node3D).to_local(at)


func has(what: String) -> bool:
	return status.get(what, 0.0) > 0.0


func busy() -> bool:
	return _dash_left > 0.0 or (rig != null and rig.acting()) or has("stun") or not _flight.is_empty()


func asleep() -> bool:
	return state == Do.SLEEP


func eating() -> bool:
	return _food != null or _eating > 0.0


# --- What others tell it ----------------------------------------------------

func go(to: Vector3, pace: float, arrive := 0.6) -> void:
	_goal = to
	_pace = pace
	_arrive = arrive


func halt() -> void:
	_goal = Vector3.INF
	_pace = 0.0


func walk_speed() -> float:
	return float(info["speed"][0]) * r.most("speed")


func run_speed() -> float:
	return float(info["speed"][1]) * r.most("speed")


func face(at: Vector3) -> void:
	var way := at - global_position
	if Vector2(way.x, way.z).length() > 0.1:
		_head_goal = Vector2(atan2(-way.x, -way.z), 1.0)


func cheer(seconds: float) -> void:
	glad = maxf(glad, seconds)


## Takes a task from the list in record.gd.
func set_task(task: String, what := "") -> void:
	r.task = task
	r.passive = task == "passive"
	r.gathers = what if task == "gather" else ""
	order = null
	foe = null
	state = Do.IDLE
	halt()
	_flight = {}
	work.start()
	if task in ["stay", "patrol", "work", "gather", "transport", "power", "guard"] and get_parent() is Node3D:
		set_nest(global_position)
	cheer(1.0)


func calm_down() -> void:
	foe = null
	order = null
	angry = 0.0
	if state in [Do.HUNT, Do.FIGHT, Do.FLEE]:
		state = Do.IDLE
	halt()


## Lies still and lets itself be fed, see taming.gd.
func daze(seconds: float) -> void:
	if not alive() or r.tamed:
		return
	state = Do.DAZED
	_until = _clock + seconds
	foe = null
	buried = false
	_dash_left = 0.0
	halt()


func daze_left() -> float:
	return maxf(_until - _clock, 0.0) if state == Do.DAZED else 0.0


func more_daze(seconds: float) -> void:
	if state == Do.DAZED:
		_until += seconds


func wake() -> void:
	if state == Do.SLEEP:
		state = Do.IDLE
		_next = 0.4


## Food lies in front of it. `done` is called when it is eaten.
func offer(food: Node3D, at: Vector3, done: Callable) -> void:
	if _food and is_instance_valid(_food):
		_food.queue_free()
	_food = food
	_food_done = done
	_eating = 0.0
	if state != Do.DAZED and not ridden:
		state = Do.EAT
		go(at, walk_speed(), radius() + 0.45)
	face(at)
	_until = maxf(_until, _clock + 6.0) if state == Do.DAZED else _clock + 6.0


func appear(at: Vector3) -> void:
	_m.dust.emit(middle(), true)
	global_position = at
	aloft = 0.0
	flying = false
	_flight = {}
	velocity = Vector3.ZERO
	halt()
	_m.dust.emit(middle(), true)


## Up and over to another place.
func fly_to(at: Vector3) -> void:
	_flight = { "from": global_position, "to": at, "time": 0.0, "length": 0.9 + global_position.distance_to(at) / (float(info["ride"].get("air", [11.0])[0]) * 0.9) }
	halt()


## Shoots forwards, hitting whoever is in the way. Used by moves.gd.
func dash(way: Vector3, speed: float, length: float, move: Dictionary) -> void:
	_dash = way.normalized() * speed
	_dash_left = length / speed
	_dash_move = move
	_dash_hit = []


func dashing() -> bool:
	return _dash_left > 0.0


func throw(push: Vector3) -> void:
	if ridden or _heavy():
		push *= 0.35
	velocity += push * Vector3(1, 0, 1)
	_lift = maxf(_lift, push.y)


func _heavy() -> bool:
	return float(info["health"]) > 400.0


func afflict(what: String, seconds: float) -> void:
	if what == "stun" and _heavy():
		seconds *= 0.5
	status[what] = maxf(status.get(what, 0.0), seconds)


## `by`: the player or a creature. Returns whether it did any harm.
func hurt(amount: float, from: Vector3, by: Node3D, does := "") -> bool:
	if not alive() or amount <= 0.0 or buried and not ridden:
		return false
	if has("guard"):
		amount *= 0.5
	if r.worn["armor"]:
		amount *= 0.75
	if not r.saddle.is_empty():
		r.saddle["wear"] = maxf(float(r.saddle["wear"]) - amount * 0.03, 0.0)
		if r.saddle["wear"] <= 0.0 and ridden:
			_m.saddle_broke(self)
	if hostile() and info["tame"]["way"] == "weaken" and r.health >= r.most("health") * 0.35 and r.health <= amount:
		r.health = amount + r.most("health") * 0.1 # one strong blow never skips the weak moment in which it can be tamed
	r.health -= amount
	if rig:
		rig.flinch(clampf(amount / r.most("health") * 6.0, 0.3, 1.0))
	if does != "":
		match does:
			"knock":
				throw((global_position - from).normalized() * 5.0 + Vector3.UP * 3.0)
			"stun":
				afflict("stun", 1.6)
			"root":
				afflict("root", 3.0)
			"shock":
				afflict("shock", 1.5)
				afflict("stun", 0.5)
			_:
				afflict(does, 4.0)
	if not r.tamed:
		r.effect = maxf(r.effect - amount / r.most("health") * (12.0 if info["tame"]["way"] == "weaken" else 45.0), 10.0)
		taming.hurt()
		angry = 20.0
	if r.health <= 0.0:
		_fall(by)
		return true
	wake()
	if by and is_instance_valid(by) and state != Do.DAZED and not ridden and not r.passive:
		if info.get("hostile", false) or r.tamed:
			if foe == null and order == null:
				foe = by
		elif state != Do.FLEE:
			_flee(from, 4.0)
	return true


## Harm without a blow, such as poison. It weakens but never kills a creature that is being tamed.
func _suffer(delta: float) -> void:
	for what: String in status.keys():
		status[what] -= delta
		if HARM.has(what):
			r.health = maxf(r.health - r.most("health") * HARM[what] * delta, 1.0)
		if status[what] <= 0.0:
			status.erase(what)


func _fall(by: Node3D) -> void:
	r.health = 0.0
	state = Do.OUT
	buried = false
	_drop_food()
	halt()
	_fallen = 0.0
	_drop = 0.0
	_out = 0.0
	_motes = false
	flying = false
	aloft = 0.0
	_flight = {}
	velocity = Vector3.ZERO
	status.clear()
	if rig and by and is_instance_valid(by): # away from the blow
		rig.fall_side = 1.0 if global_basis.x.dot(by.global_position - global_position) >= 0.0 else -1.0
	if ridden:
		_m.thrown_off()
	_m.beaten(self, by)


func _flee(from: Vector3, seconds: float) -> void:
	state = Do.FLEE
	foe = null
	_until = _clock + seconds
	_goal = Vector3.INF
	_heading = ((global_position - from) * Vector3(1, 0, 1)).normalized()
	_next = 0.0


# --- Deciding ---------------------------------------------------------------

## Once per physics step.
func think(delta: float, night: float) -> void:
	_clock += delta
	born += delta
	var island := get_parent()
	if island != _m: # it is carried along while its island is pulled
		if _was_island.is_finite() and _was_island.distance_to(island.global_position) > 0.002:
			_was_island = island.global_position
			_floor = INF
			halt()
			return
		_was_island = island.global_position
	for kind: String in cool:
		cool[kind] = maxf(cool[kind] - delta, 0.0)
	full = maxf(full - delta, 0.0)
	angry = maxf(angry - delta, 0.0)
	_suffer(delta)
	if state == Do.OUT or leaving:
		return
	if r.live(delta):
		_grown()
	r.stamina = minf(r.stamina + delta * (0.0 if ridden else 9.0), r.most("stamina"))
	if angry <= 0.0 and state not in [Do.HUNT, Do.FIGHT]:
		r.health = minf(r.health + r.most("health") * (0.006 if r.hunger > 0.0 else 0.002) * delta, r.most("health"))
	if ridden:
		state = Do.RIDDEN
		if _food != null and _eating <= 0.0: # it was still on its way to this
			_eating = 1.0
		_eat(delta)
		return
	if state == Do.RIDDEN:
		state = Do.IDLE
	if buried and state != Do.FIGHT:
		buried = false
	var near := global_position.distance_to(_player.global_position)
	if near < 30.0:
		taming.step(delta, near)
	_eat(delta)
	_next -= delta * (1.0 if near < 45.0 else 0.35)
	if _next > 0.0 or has("stun") or not _flight.is_empty() or _dash_left > 0.0:
		return
	_next = 0.16
	if _food != null or _eating > 0.0:
		return
	if state == Do.DAZED:
		if _clock > _until:
			state = Do.IDLE
			taming.recovered()
		return
	if r.tamed:
		_think_tame(night, near)
	else:
		_think_wild(night, near)


func _think_wild(night: float, near: float) -> void:
	if foe and (not is_instance_valid(foe) or not _m.can_be_hurt(foe) or _flat(foe.global_position) > 26.0):
		foe = null
	if state == Do.FLEE:
		if _clock > _until:
			state = Do.IDLE
			halt()
			return
		_run_away()
		return
	if night_guest and night < 0.4 and state != Do.FIGHT and taming.progress_now() <= 0.0:
		leave()
		return
	var active: bool = { "day": night < 0.6, "night": night > 0.35, "both": true }[info["active"]]
	if hostile():
		if foe == null and active or angry > 0.0:
			foe = _prey(near) if foe == null else foe
		if foe:
			_fight()
			return
	elif foe:
		foe = null
	if taming.leads(): # it comes closer, waits or plays, see taming.gd
		return
	if not hostile():
		var rushed := Vector2(_player.velocity.x, _player.velocity.z).length() > 6.5 and near < 6.5 and _player.mount == null
		if rushed and r.trust < 60.0:
			taming.scared()
			_flee(_player.global_position, 2.2)
			return
	if _m.storm > 0.6 and not hostile() and near > 5.0:
		if _in_the_storm():
			return
	if not active and not hovers():
		if state != Do.SLEEP:
			if _flat(nest()) > 3.0 and state != Do.GO:
				state = Do.GO
				go(nest(), walk_speed(), 1.5)
				return
			if state == Do.GO and _goal.is_finite() and _blocked < 1.0:
				return
			state = Do.SLEEP
			halt()
		if not (near < 3.5 and _player.velocity.length() > 6.0):
			return
	elif state == Do.SLEEP:
		state = Do.IDLE
	_stroll(TERRITORY * 0.6)


## Calm ones lie down under a tree until it is over. Those of the storm island enjoy it. Returns
## whether that decides what it does now.
func _in_the_storm() -> bool:
	if info["lives"].has("storm"):
		if state == Do.SLEEP:
			state = Do.IDLE
		if randf() < 0.02:
			cheer(2.5)
		if state == Do.IDLE:
			_until = minf(_until, _clock + 1.0)
		return false
	if state == Do.SLEEP:
		return true
	if state != Do.GO or _blocked > 1.0:
		var tree: Vector3 = _m.shelter(self)
		if _blocked <= 1.0 and tree.is_finite() and _flat(tree) > 2.6 + radius():
			state = Do.GO
			go(tree, run_speed() * 0.7, 2.0 + radius())
			return true
	elif _goal.is_finite():
		return true
	state = Do.SLEEP
	_blocked = 0.0
	halt()
	return true


## Whom a hostile one attacks: whoever comes into its territory.
func _prey(near: float) -> Node3D:
	var sight := 8.5 if not night_guest else 24.0
	if has("blind"):
		sight = 2.0
	var best: Node3D = null
	if near < sight + radius() and _player.shown_at.distance_to(nest()) < TERRITORY + 6.0 and _m.can_be_hurt(_player) and taming.notices():
		best = _player.mount if _player.mount else _player
	for other: Node3D in _m.around(global_position, sight * 0.8):
		if other == self or not other.alive() or other.r.species == r.species:
			continue
		var food: bool = other.r.species in info.get("prey", []) and not other.r.tamed and r.hunger < 45.0
		if food or other.r.tamed and other.order == self:
			if best == null or other.global_position.distance_to(global_position) < best.global_position.distance_to(global_position):
				best = other
	return best


func _think_tame(night: float, near: float) -> void:
	if foe and (not is_instance_valid(foe) or not _m.can_be_hurt(foe) or foe.get("r") != null and foe.r.tamed):
		foe = null
	if order and (not is_instance_valid(order) or not order.alive() or order.dazed()):
		order = null
	if r.passive:
		foe = null
		order = null
	elif order:
		foe = order
	elif foe == null and r.task in ["follow", "defend", "patrol"]:
		foe = _m.threat_near(_player.global_position if r.task != "patrol" else nest(), 13.0 if r.task != "follow" else 8.0)
	elif foe == null and r.task == "guard":
		foe = _m.jobs.intruder(nest())
	if foe and foe.has_method("dazed") and foe.dazed():
		foe = null # it is being tamed
	if foe and not r.passive:
		if r.task in ["follow", "defend"] and near > 24.0:
			foe = null
			order = null
		elif r.task == "guard" and foe.global_position.distance_to(nest()) > Work.Jobs.LEASH:
			foe = null
			order = null
		else:
			_fight()
			return
	elif state in [Do.HUNT, Do.FIGHT]:
		state = Do.IDLE
		halt()
	match r.task:
		"follow", "defend", "passive":
			_follow(near)
		_:
			flying = false
			work.think(night)


## Walks about, looks around, eats a little.
func _stroll(reach: float) -> void:
	if state == Do.WANDER and _goal.is_finite() and _clock < _until and _blocked < 0.8:
		return
	if state == Do.WANDER or state != Do.IDLE:
		state = Do.IDLE
		halt()
		_until = _clock + randf_range(2.0, 7.0)
		return
	if _clock < _until:
		if randf() < 0.05:
			_head_goal = Vector2(_yaw + randf_range(-0.9, 0.9), 0.5)
		return
	state = Do.WANDER
	_until = _clock + 8.0
	var to := nest() + Vector3(randf_range(-reach, reach), 0, randf_range(-reach, reach))
	go(to, walk_speed(), 0.8)


func stroll(reach: float) -> void:
	_stroll(reach)


## Friends keep their place beside the player, in the air as well if they can fly.
func _follow(near: float) -> void:
	state = Do.FOLLOW
	var up: bool = _player.flying or not _player.is_on_floor() and _player.global_position.y - global_position.y > 3.0
	var place: Vector3 = _m.place_beside_player(self)
	if can_fly() and (up or flying and near > 6.0):
		if not flying and (not up or near < 5.0 and _player.is_on_floor()):
			pass
		else:
			flying = true
			go(place + Vector3.UP * 0.4, clampf(near * 1.6, 5.0, 26.0), 0.8)
			if near > 90.0:
				_catch_up()
			return
	if flying and _player.is_on_floor():
		flying = false
	if (near > 24.0 or _blocked > 2.5 and near > 6.0) and _player.is_on_floor():
		_catch_up()
		return
	var away := _flat(place)
	if near < 3.4 + radius() and _player.velocity.length() < 1.0 or away < 0.9:
		halt()
		if randf() < 0.1:
			face(_player.global_position)
		return
	go(place, clampf(remap(near, 3.0, 9.0, walk_speed() * 1.4, run_speed() * 1.35), walk_speed(), 15.0), 0.7)


func _catch_up() -> void:
	var spot: Vector3 = _m.spot_near_player(self)
	if not spot.is_finite():
		return
	if can_fly() and global_position.distance_to(spot) < 150.0:
		fly_to(spot)
	else:
		appear(spot)
	_blocked = 0.0


func _run_away() -> void:
	if not _goal.is_finite() or _flat(_goal) < 1.0 or _blocked > 0.4:
		var way := _heading if _heading.length() > 0.5 else -ahead()
		var to := nest() - global_position
		if to.length() > TERRITORY:
			way = (way + to.normalized() * 1.4).normalized()
		go(global_position + way.rotated(Vector3.UP, randf_range(-0.5, 0.5)) * 6.0, run_speed(), 0.5)
		_blocked = 0.0


## Goes after its foe and attacks when near enough. Wild ones show first what they are up to.
func _fight() -> void:
	state = Do.FIGHT
	var at := foe.global_position
	var distance := _flat(at)
	var gap: float = distance - radius() - _m.radius_of(foe)
	if hostile() and (at.distance_to(nest()) > TERRITORY + 8.0 and not night_guest or not taming.notices()):
		foe = null
		state = Do.IDLE
		halt()
		return
	face(at)
	if rig and rig.acting() or _warn > 0.0:
		return
	var high := at.y - global_position.y
	if absf(high) > 3.5 and can_fly():
		flying = true
	var choice := _choose_move(gap)
	if choice != "":
		halt()
		if buried:
			buried = false
			_m.dust.emit(global_position + Vector3.UP * 0.3, false)
		_warn = (0.45 if hostile() else 0.1) + (0.35 if choice == "special" and hostile() else 0.0)
		if rig:
			rig.alert = 1.0
		_m.moves.begin(self, choice, foe, _warn)
		cool[choice] *= 2.2 if hostile() else 1.5
		return
	if info["gait"] == "worm" and distance > 5.0:
		buried = true
	# Around its foe rather than in a straight line, so there is time to react.
	var way := ((at - global_position) * Vector3(1, 0, 1)).normalized()
	var circle := 0.5 * _side if hostile() and gap > 4.0 else 0.0
	if _m.lit(at) and hostile() and not taming.drawn_to_light() and foe == _player:
		if gap < 6.0:
			go(global_position - way * 4.0, walk_speed() * 1.5, 0.5)
		else:
			halt()
		if _blocked > 0.5:
			_side = -_side
		return
	var stop := maxf(float(info["primary"]["reach"]) * 0.55, 0.5)
	if gap > stop:
		var hurry := run_speed() * (0.85 if hostile() else 1.1)
		go(global_position + way.rotated(Vector3.UP, circle) * minf(distance - stop, 6.0), hurry, 0.3)
	else:
		halt()
	if _blocked > 1.2:
		_side = -_side
		_blocked = 0.0


func _choose_move(gap: float) -> String:
	if angry <= 0.0 and hostile() and not night_guest and randf() < 0.2:
		return ""
	for kind: String in ["special", "secondary", "primary"]:
		var move: Dictionary = info[kind]
		if cool[kind] > 0.0 or r.stamina < float(move.get("cost", 0)):
			continue
		if kind == "special" and (not _m.moves.fights(move) or r.level < 3 and randf() < 0.7 or randf() < 0.5 and info["tame"]["way"] not in ["crash", "drain"]):
			continue
		var reach := float(move.get("reach", 2.0))
		if move.get("shape", "") in ["hit", "area"] or move.get("ability", "") in ["roots", "quake", "cloud", "discharge"]:
			reach *= 0.8
		if gap < reach and (gap > 2.0 or move.get("shape", "") not in ["spit", "bolt", "dash"]):
			return kind
	return ""


func _eat(delta: float) -> void:
	if _food == null and _eating <= 0.0:
		return
	if _food != null and not is_instance_valid(_food):
		_food = null
		return
	if _eating <= 0.0:
		if state == Do.DAZED or not _goal.is_finite() or _flat(_food.global_position) < radius() + 0.9 or _clock > _until - 2.5:
			_eating = 1.3 if hostile() or state == Do.DAZED else 1.9
			halt()
			face(_food.global_position)
		return
	_eating -= delta
	if _eating <= 0.0:
		_eating = 0.0
		_food.queue_free()
		_food = null
		if state == Do.EAT:
			state = Do.IDLE
			_until = _clock + 1.0
		var done := _food_done
		_food_done = Callable()
		if done.is_valid():
			done.call()


func _drop_food() -> void:
	if _food != null and is_instance_valid(_food):
		_food.queue_free()
	_food = null
	_food_done = Callable()
	_eating = 0.0


func _grown() -> void:
	r.health = maxf(r.health, r.most("health") * 0.6)
	cheer(2.0)
	_m.grown_up(self)


## Vanishes for good, in smoke.
func leave() -> void:
	if leaving:
		return
	leaving = true
	_drop_food()
	halt()
	_m.smoke.emit(middle())


# --- Moving -----------------------------------------------------------------

func _flat(to: Vector3) -> float:
	return Vector2(to.x - global_position.x, to.z - global_position.z).length()


func ground(at: Vector3, up := CLIMB, down := DROP) -> Vector3:
	var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * up, at + Vector3.DOWN * down, 1, [_player.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	var surface: float = _m.water_level(at)
	afloat = false
	if surface > at.y - down and surface < at.y + up + 1.0 + _under: # it swims where the water is too deep to stand
		var swims := surface - draft() - _under
		if hit.is_empty() or hit["position"].y < swims:
			afloat = true
			_slope = Vector3.UP
			return Vector3(at.x, swims, at.z)
	if hit.is_empty() or hit["normal"].y < 0.68 or hit["collider"].is_in_group("harvestable"):
		return Vector3.INF
	if hit["position"].y < _m.lava_level(at):
		return Vector3.INF
	_slope = hit["normal"]
	return hit["position"]


## How deep it lies in the water. Those that hover stay above it.
func draft() -> float:
	return 0.0 if hovers() or flying else 0.52 * float(info["size"][1]) * _scale


func floor_point() -> Vector3:
	return global_position - Vector3.UP * aloft


## Whether it can go this way for some metres.
func _free(way: Vector3, length: float) -> bool:
	var feet := floor_point()
	var far := ground(feet + way * (length + radius() * 0.5), CLIMB + length * 0.3, DROP + length * 0.35)
	if afloat and not r.tamed and not _in_water: # wild ones do not go for a swim by themselves
		return false
	if not far.is_finite() or hostile() and not taming.drawn_to_light() and _m.lit(far) and not _m.lit(feet):
		return false
	var lift := Vector3.UP * minf(0.55 * _scale + 0.2, 0.7)
	var ray := PhysicsRayQueryParameters3D.create(feet + lift, far + lift, 1, [_player.get_rid()])
	var space := get_world_3d().direct_space_state
	if not space.intersect_ray(ray).is_empty():
		return false
	if radius() > 0.45:
		var side := way.cross(Vector3.UP) * radius() * 0.7
		for s: float in [-1.0, 1.0]:
			ray.from = feet + lift + side * s
			ray.to = far + lift + side * s
			if not space.intersect_ray(ray).is_empty():
				return false
	return true


## Direction towards the goal, around whatever is in the way.
func _steer(delta: float) -> Vector3:
	if not _goal.is_finite() or _pace <= 0.0 or has("root") or has("stun"):
		return Vector3.ZERO
	var way := _goal - global_position
	if flying:
		return Vector3.ZERO if way.length() < _arrive else way.normalized() * minf(_pace, way.length() * 2.0)
	way.y = 0.0
	var distance := way.length()
	if distance < _arrive:
		_goal = Vector3.INF
		return Vector3.ZERO
	way /= distance
	_look_again -= delta
	if _look_again <= 0.0 or _heading == Vector3.ZERO:
		_look_again = 0.14
		var length := minf(maxf(1.0, _pace * 0.35) + radius() * 0.6, distance + 0.3)
		_heading = Vector3.ZERO
		for angle: float in [0.0, 0.45, -0.45, 0.9, -0.9, 1.4, -1.4, 2.1, -2.1]:
			var turned := way.rotated(Vector3.UP, angle * _side)
			if buried or _free(turned, length):
				_heading = turned
				if angle < 0.0:
					_side = -_side
				break
		if _heading == Vector3.ZERO:
			_blocked += 0.14
	return _heading * _pace


## Every frame.
func move(delta: float, eye: Vector3, night: float) -> void:
	var distance := eye.distance_to(global_position)
	_have_body(distance)
	if not ridden and distance > 50.0: # far away: larger steps, less often
		_far += delta
		if _far < 0.12:
			return
		delta = _far
	_far = 0.0
	delta = minf(delta, 0.15)
	var before := global_position
	if ridden:
		_carry()
	elif state == Do.OUT:
		_lie(delta)
	elif leaving:
		_fade += delta * 2.5
		if _fade >= 1.0:
			_m.gone(self)
			return
	elif not _flight.is_empty():
		_fly(delta)
	else:
		_step(delta)
	_warn = maxf(_warn - delta, 0.0)
	var shown := (global_position - before) / maxf(delta, 0.0001)
	if shown.length() > 60.0:
		shown = Vector3.ZERO
	if rig:
		_draw(delta, distance, night, shown)


func _step(delta: float) -> void:
	var wish := _steer(delta)
	if _dash_left > 0.0:
		_dash_left -= delta
		wish = _dash
		velocity = _dash
		_dash_along(delta)
	else:
		var rate := 26.0 if not flying else 16.0
		velocity = velocity.move_toward(wish, rate * delta)
	var speed := Vector2(velocity.x, velocity.z).length()
	# The way it looks.
	var before := _yaw
	var fast := lerpf(7.0, 3.6, clampf(radius() - 0.4, 0.0, 1.0))
	if speed > 0.4 and state != Do.DAZED and (foe == null or speed > 1.5 or _dash_left > 0.0):
		_yaw = lerp_angle(_yaw, atan2(-velocity.x, -velocity.z), 1.0 - exp(-fast * 1.3 * delta))
	elif _head_goal.y > 0.0 and state not in [Do.SLEEP, Do.DAZED]:
		_yaw = lerp_angle(_yaw, _head_goal.x, 1.0 - exp(-fast * _head_goal.y * delta))
		if absf(angle_difference(_yaw, _head_goal.x)) < 0.03:
			_head_goal.y = 0.0
	_turned = wrapf(_yaw - before, -PI, PI) / delta
	rotation.y = _yaw
	if flying:
		var to := global_position + velocity * delta
		var under := ground(to, 1.5, 3.0)
		if under.is_finite() and to.y < under.y + 0.5:
			to.y = under.y + 0.5
		global_position = to
		aloft = 1.0
		return
	# On the ground, or hovering just above it.
	var wanted := 0.0
	if hovers() and state not in [Do.SLEEP, Do.DAZED, Do.EAT]:
		wanted = lerpf(0.15, 0.7, clampf(speed / 3.0, 0.0, 1.0)) + 0.1
	_lift -= 20.0 * delta
	aloft += maxf(_lift, -14.0) * delta
	if aloft <= wanted:
		aloft = move_toward(aloft, wanted, delta * 1.5) if aloft > wanted - 1.0 else wanted
		_lift = maxf(_lift, 0.0) if _lift > 0.1 else 0.0
	var feet := floor_point()
	feet.y = global_position.y - aloft
	var step := velocity * Vector3(1, 0, 1) * delta
	_sink(delta)
	if step.length() < 0.0005 and _under <= 0.0 and _clock > 1.0 and fmod(_clock, 0.5) > delta:
		global_position.y = move_toward(global_position.y, (feet.y if _floor == INF else _floor) + aloft, delta * 6.0)
		return
	var next := ground(feet + step, CLIMB, DROP)
	if not next.is_finite() and step.length() > 0.0005: # the edge, or a wall
		if _dash_left > 0.0:
			_dash_left = 0.0
			taming.crashed()
		velocity = Vector3.ZERO
		_heading = Vector3.ZERO
		_blocked += delta * 4.0
		next = ground(feet, CLIMB, DROP)
	elif step.length() > 0.0005:
		_blocked = maxf(_blocked - delta * 0.5, 0.0)
	if not next.is_finite():
		next = ground(feet, 2.5, 30.0)
		if not next.is_finite():
			_lost()
			return
	_floor = next.y
	_in_water = afloat
	global_position = Vector3(next.x, lerpf(feet.y, next.y, 1.0 - exp(-14.0 * delta)) + aloft, next.z)


var _floor := INF


## Follows a player who dives, if it is at home in the water, and comes up again afterwards.
func _sink(delta: float) -> void:
	var goal := 0.0
	if r.tamed and _player.diving and state == Do.FOLLOW and float(info["ride"].get("swim", 0.0)) >= 1.0:
		goal = clampf(_player.surface - _player.global_position.y - draft() - 0.4, 0.0, 30.0)
	_under = move_toward(_under, goal, delta * 3.0) if goal > 0.0 or _in_water else 0.0


## The ground under it is gone.
func _lost() -> void:
	var back: Vector3 = _m.spot_near_player(self) if r.tamed and r.task in ["follow", "defend", "passive"] else nest()
	if back.is_finite() and back.distance_to(global_position) > 0.5:
		appear(back)
	elif r.tamed and _player.is_on_floor():
		appear(_m.base())
		set_nest(global_position) # its old place is no longer there


func _dash_along(_delta: float) -> void:
	if not ridden:
		var way := _dash.normalized()
		var ray := PhysicsRayQueryParameters3D.create(floor_point() + Vector3.UP * 0.6, floor_point() + Vector3.UP * 0.6 + way * (radius() + 0.7), 1, [_player.get_rid()])
		var hit := get_world_3d().direct_space_state.intersect_ray(ray)
		if not hit.is_empty():
			_dash_left = 0.0
			velocity = -way * 2.0
			_m.dust.emit(hit["position"], false)
			taming.crashed()
			_dash_move = {}
			return
	_m.moves.dash_hits(self, _dash_move, _dash_hit)
	if _dash_left <= 0.0:
		if _dash_hit.is_empty():
			taming.missed()
		_dash_move = {}


func ridden_dash(delta: float) -> Vector3:
	if _dash_left <= 0.0:
		return Vector3.ZERO
	_dash_left -= delta
	_m.moves.dash_hits(self, _dash_move, _dash_hit)
	return _dash


func _fly(delta: float) -> void:
	_flight["time"] += delta
	var t: float = minf(_flight["time"] / _flight["length"], 1.0)
	var e := smoothstep(0.0, 1.0, t)
	var from: Vector3 = _flight["from"]
	var to: Vector3 = _flight["to"]
	var at := from.lerp(to, e)
	at.y = lerpf(from.y, to.y, e) + 4.0 * e * (1.0 - e) * (3.0 + from.distance_to(to) * 0.10)
	velocity = (at - global_position) / maxf(delta, 0.001)
	if Vector2(velocity.x, velocity.z).length() > 0.5:
		_yaw = lerp_angle(_yaw, atan2(-velocity.x, -velocity.z), 1.0 - exp(-4.0 * delta))
	rotation.y = _yaw
	global_position = at
	if t >= 1.0:
		_flight = {}
		velocity = Vector3.ZERO
		aloft = 0.0
		_m.dust.emit(at, false)


## In the saddle the player moves it.
func _carry() -> void:
	var before := _yaw
	global_position = _player.shown_at
	_yaw = _player.riding.yaw
	velocity = _player.velocity
	_turned = wrapf(_yaw - before, -PI, PI) / maxf(get_process_delta_time(), 0.001)
	rotation.y = _yaw
	aloft = 0.0
	_in_water = _player.swimming
	_under = maxf(_player.surface - draft() - global_position.y, 0.0) if _player.diving else 0.0


## What it falls on: any ground, however steep, or water.
func _below() -> Vector3:
	var ray := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.8, global_position + Vector3.DOWN * 40.0, 1, [_player.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	var surface: float = _m.water_level(global_position) - 0.25 * float(info["size"][1]) * _scale
	if surface > global_position.y - 40.0 and surface < global_position.y + 1.5 and (hit.is_empty() or hit["position"].y < surface):
		return Vector3(global_position.x, surface, global_position.z)
	return hit["position"] if not hit.is_empty() else Vector3.INF


## Beaten: drops to the ground first if it was in the air, falls over, lies for a moment. A wild one then turns into
## light of its own colours, a friend fades and rests at home.
func _lie(delta: float) -> void:
	_out += delta
	if _fallen < 9.0: # else it was loaded like this
		var under := _below() if _fallen < 2.0 else Vector3.INF
		if under.is_finite() and global_position.y > under.y + 0.06 and _out < 4.0:
			_drop = minf(_drop + 17.0 * delta, 19.0)
			global_position.y = maxf(global_position.y - _drop * delta, under.y)
			if global_position.y > under.y + 0.06:
				return
			if _drop > 4.0:
				_m.dust.emit(under, false)
				_m.dust.emit(under + global_basis.z * radius() * 0.8, false)
		elif under.is_finite():
			global_position.y = under.y
		elif _fallen < 2.0 and _out < 1.4: # nothing below: it sinks through the air and dissolves there
			_drop = minf(_drop + 6.0 * delta, 5.0)
			global_position.y -= _drop * delta
	_fallen += delta
	if r.tamed:
		if _fallen > 2.4:
			if not _motes:
				_motes = true
				_m.dust.emit(floor_point() + Vector3.UP * 0.5, true)
			_fade = clampf((_fallen - 2.4) / 1.2, 0.0, 1.0)
		if _fallen > 3.7:
			_m.gone(self)
	elif _fallen > MELT_AT:
		if not _motes:
			_motes = true
			_m.passing.turn_to_light(self)
		if rig:
			rig.dissolve(clampf((_fallen - MELT_AT) / MELT_TIME, 0.0, 1.0), _m.passing.color_of(self))
		if _fallen > MELT_AT + MELT_TIME + 0.05:
			_m.gone(self)


# --- Drawing ----------------------------------------------------------------

func _have_body(distance: float) -> void:
	if rig == null and distance < SEEN - 8.0:
		rig = _m.take_rig(r.species)
		add_child(rig)
		rig.set_look(r.hue + Record.MUTATIONS[r.mutation].get("shift", Vector3(0, 1, 1)).x, Record.MUTATIONS[r.mutation].get("shift", Vector3(0, 1, 1)).y, r.shade * Record.MUTATIONS[r.mutation].get("shift", Vector3(0, 1, 1)).z)
		rig.set_aura(Egg.LIGHTS.get(r.mutation, Color.BLACK))
		rig.fade(0.0)
		dress()
		show_rank()
		_light_up()
	elif rig != null and distance > SEEN + 8.0 and not ridden:
		_give_body_back()


func _give_body_back() -> void:
	if rig:
		remove_child(rig)
		_m.keep_rig(rig)
		rig = null


func _exit_tree() -> void:
	if rig and is_queued_for_deletion():
		_give_body_back()


## Shows what it wears.
func dress() -> void:
	if rig:
		rig.dress(r.saddle, r.worn)


func show_rank() -> void:
	if rig:
		rig.set_rank(r.rank)


## A light of its own for those who glow at night.
func _light_up() -> void:
	if _light or not _m.has_glow():
		return
	if r.species == "lanternmoth" or info.get("glows", "") != "" or night_guest or r.mutation != "":
		_light = OmniLight3D.new()
		_light.light_color = Color.html({ "lanternmoth": "ffc070" }.get(r.species, info["secondary"].get("color", info["special"].get("color", "b08cff"))))
		_light.omni_range = 5.0 if r.species == "lanternmoth" else 3.2
		if r.mutation != "" and r.species != "lanternmoth":
			_light.light_color = Egg.LIGHTS[r.mutation]
		_light.light_specular = 0.1
		_light.visible = false
		add_child(_light)


func _draw(delta: float, distance: float, night: float, shown: Vector3) -> void:
	var near := global_position.distance_to(_player.global_position)
	_scale = lerpf(_scale, r.scale(), 1.0 - exp(-3.0 * delta))
	var grow := minf(born * 2.2, 1.0) if night_guest else 1.0
	rig.scale = Vector3.ONE * _scale * maxf(grow, 0.05)
	rig.growth = r.growth
	rig.speed = global_basis.inverse() * (shown if not ridden else velocity) / maxf(_scale, 0.2)
	rig.turning = _turned
	var air: bool = flying or not _flight.is_empty() or hovers() and aloft > 0.2 or ridden and _player.riding.airborne()
	rig.ridden = ridden
	rig.flight = move_toward(rig.flight, 1.0 if air else 0.0, delta * 3.2)
	rig.glide = move_toward(rig.glide, _player.riding.gliding() if ridden else (0.75 if hovers() else 0.0), delta * 2.0)
	rig.climb = move_toward(rig.climb, 1.0 if ridden and _player.riding.climbing else 0.0, delta * 4.0)
	rig.buried = move_toward(rig.buried, 1.0 if buried else 0.0, delta * 2.6)
	rig.kneel = move_toward(rig.kneel, 1.0 if ridden and _player.riding.boarding() else 0.0, delta * 3.5)
	rig.sleep = move_toward(rig.sleep, 1.0 if state == Do.SLEEP else 0.0, delta * 1.3)
	rig.eat = move_toward(rig.eat, 1.0 if _eating > 0.0 or (state == Do.IDLE and foe == null and near > 6.0 and sin(_clock * 0.35 + _side) > 0.6 and not hovers()) else 0.0, delta * 3.0)
	rig.dazed = move_toward(rig.dazed, 1.0 if state == Do.DAZED or has("stun") else 0.0, delta * 3.0)
	rig.alert = move_toward(rig.alert, 1.0 if state in [Do.FIGHT, Do.HUNT, Do.FLEE] or ridden and _player.riding.fighting > 0.0 else 0.0, delta * 3.0)
	glad -= delta
	rig.joy = move_toward(rig.joy, 1.0 if glad > 0.0 and velocity.length() < 0.5 else 0.0, delta * 5.0)
	rig.dying = clampf(_fallen / 1.15, 0.0, 1.0) if state == Do.OUT else 0.0
	rig.falling = move_toward(rig.falling, 1.0 if state == Do.OUT and _drop > 1.5 and _fallen <= 0.0 else 0.0, delta * 6.0)
	rig.glow = (1.0 + (1.8 if lantern else 0.0) + 0.2 * r.rank) * (0.5 if has("blind") else 1.0)
	if _fade > 0.0:
		rig.fade(minf(_fade, 1.0))
	# Looks at the player, or at its foe.
	var look := Vector2.ZERO
	var at: Vector3 = foe.global_position + Vector3.UP if foe and is_instance_valid(foe) else _player.global_position + Vector3.UP * 1.5
	if ridden:
		look = Vector2(clampf(wrapf(_player.riding.aim_yaw - _yaw, -PI, PI) * 0.6, -0.7, 0.7), 0.0)
	elif near < 8.0 or foe:
		var local := global_transform.affine_inverse() * at
		if local.z < 0.4:
			look = Vector2(atan2(-local.x, -local.z), clampf(atan2(local.y - float(info["size"][2]) * _scale, Vector2(local.x, local.z).length()), -0.5, 0.5))
	_look = _look.lerp(look.clampf(-0.85, 0.85), 1.0 - exp(-6.0 * delta))
	rig.look = _look
	# Leans with the ground, and into curves in the air.
	var lean := Vector2.ZERO
	if air:
		var front := -shown.dot(global_basis.z)
		lean = Vector2(clampf(shown.y * 0.05, -0.55, 0.5) * clampf(front / 5.0, 0.3, 1.0), clampf(_turned * 0.30, -0.65, 0.65))
	elif _under > 0.1:
		lean = Vector2(clampf(shown.y * 0.12, -0.6, 0.5), clampf(_turned * 0.2, -0.4, 0.4))
	elif not hovers():
		var up: Vector3 = _player.get_floor_normal() if ridden and _player.is_on_floor() else (_slope if not ridden else Vector3.UP)
		lean = Vector2(asin(clampf(-up.dot(-global_basis.z), -0.6, 0.6)), -asin(clampf(up.dot(global_basis.x), -0.6, 0.6)) * -1.0)
		lean.y += clampf(_turned * Vector2(shown.x, shown.z).length() * 0.008, -0.16, 0.16)
	_tilt = _tilt.lerp(lean, 1.0 - exp(-6.0 * delta))
	rig.tilt = _tilt
	rig.animate(delta, 2 if distance < 22.0 or ridden else (1 if distance < 42.0 else 0))
	rig.visible = not (buried and rig.buried >= 0.99)
	if _light:
		var strength := maxf(night, 0.0 if r.species != "lanternmoth" else 0.15)
		_light.visible = strength > 0.05 and distance < 40.0 and state != Do.OUT
		_light.position = Vector3(0, float(info["size"][2]) * _scale, -radius() * 0.8)
		_light.omni_range = 16.0 if lantern else 5.0
		_light.light_energy = strength * (2.6 if lantern else 0.8)
	_show_bar()


## Its health, above its head, when it is hurt.
func _show_bar() -> void:
	var shown := alive() and not ridden and r.health < r.most("health") * 0.97 and (hostile() or foe != null)
	if not shown:
		if _bar:
			_bar.visible = false
		return
	if _bar == null:
		_bar = MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(1.0, 0.11)
		_bar.mesh = quad
		_bar.material_override = ShaderMaterial.new()
		_bar.material_override.shader = load("res://shaders/effects/fx_bar.gdshader")
		_bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_bar.layers = Gfx.AIDS
		add_child(_bar)
	_bar.visible = true
	_bar.position.y = float(info["size"][1]) * _scale + 0.35
	_bar.material_override.set_shader_parameter("value", clampf(r.health / r.most("health"), 0.0, 1.0))


## Back after a defeat.
func wake_up(at: Vector3) -> void:
	r.health = r.most("health") * 0.5
	r.dead_for = 0.0
	r.task = "stay"
	state = Do.IDLE
	_fallen = 0.0
	_fade = 0.0
	_motes = false
	visible = true
	global_position = at
	set_nest(at)
	if rig:
		rig.fade(0.0)
		dress()
	_m.dust.emit(middle(), true)
