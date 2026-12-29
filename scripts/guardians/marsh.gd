extends "res://scripts/guardians/encounter.gd"
## The Pool Keeper. Four pools of violet water; it dives from one to the next. Clearing a pool takes a
## moment beside it. The keeper hears: whoever runs is spat at, whoever walks softly or waits is lost
## to it. In clear water it slows down, and when all is clear it wants to be left in peace for a while.

var pools: Array[Dictionary] = [] ## at, clear, work (0..1), node, body, mark
var _in := -1 ## the pool that it is in
var _next := 0
var _state := "dive" ## dive, rise, up
var _left := 0.0
var _under := 0.0
var _spit := 0.0
var _splashed := false
var _begun := false


func prepare() -> void:
	for i in 4:
		var angle := PI * 0.25 + PI * 0.5 * i
		var at := Vector2(cos(angle), sin(angle)) * radius * 0.68
		var pool := { "at": at, "clear": false, "work": 0.0, "on": false, "mark": null, "node": null, "body": null }
		pool["body"] = device(at, 1.62, 0.34, _text.bind(pool), _use.bind(pool))
		pool["node"] = add_mesh(Ruin.basin(1.62, false), pool["body"])
		pool["node"].position.y = 0.12
		pools.append(pool)


func begin() -> void:
	say("begin")
	_state = "dive"
	_left = 1.2
	_next = _choose()


func all_clear() -> bool:
	return pools.all(func(pool: Dictionary) -> bool: return pool["clear"])


func _text(pool: Dictionary) -> String:
	if step != "play" or pool["clear"]:
		return ""
	if _in >= 0 and pools[_in] == pool:
		return "!The keeper is in this pool. Wait until it dives."
	return "" if pool["on"] else "Clear the violet water"


func _use(pool: Dictionary) -> void:
	if step != "play" or pool["clear"] or pool["on"] or _in >= 0 and pools[_in] == pool:
		return
	pool["on"] = true
	pool["mark"] = marks.spot(pool["at"], info["near"], Color(0.35, 1.0, 0.9))
	main.player.play_action("gather")
	puff("splash", pool["at"], 0.4)
	say("work")


func play(delta: float) -> void:
	_clear(delta)
	pose.extra["listen"] = lerpf(pose.more("listen"), noise, delta * 5.0)
	pose.strike = move_toward(pose.strike, 0.0, delta * 2.0)
	_left -= delta
	var quiet := noise < 0.62
	if all_clear():
		title("stay quiet" if noise < 0.5 else "it hears you")
	else:
		title("it does not hear you" if noise < 0.35 else ("it listens" if quiet else "it hears you"))
	match _state:
		"dive":
			_under = move_toward(_under, 1.0, delta * 1.5)
			pose.wind = move_toward(pose.wind, 0.0, delta * 3.0)
			if _left <= 0.0 and _under >= 1.0:
				_state = "rise"
				_in = _next
				var pool: Dictionary = pools[_in]
				_stop_work(pool)
				_left = float(info["warning"]) * (1.35 if gentle else 1.0)
				spot = pool["at"]
				high = 0.24
				yaw = yaw_to(here())
				_splashed = false
				marks.circle(spot, info["rise_reach"], _left, Color(0.72, 0.40, 1.0) if not pool["clear"] else Color(0.35, 0.9, 1.0))
		"rise":
			if fmod(time, 0.2) < delta:
				puff("splash", spot + Vector2.from_angle(randf() * TAU) * randf_range(0.2, 1.0), 0.3)
			if _left <= 0.0:
				_state = "up"
				_left = float(info["stay"]) * (1.6 if pools[_in]["clear"] else 1.0)
				_spit = 0.9
				main.player.shake(0.25)
				puff("splash", spot, 0.8)
				strike(spot, info["rise_reach"], info["rise_damage"])
		"up":
			_under = move_toward(_under, 0.0, delta * 2.4)
			var clear: bool = pools[_in]["clear"]
			turn_to(here() if noise > 0.3 or clear else spot + Vector2.from_angle(time * 0.7), 1.0 if clear else 2.2, delta)
			pose.look = lerpf(pose.look, sin(time * 1.1) * 0.5 if noise < 0.35 else 0.0, delta * 3.0)
			if all_clear():
				_listen(delta)
				return
			_fight(delta, clear)
			if _left <= 0.0:
				_next = _choose()
				_state = "dive"
				_left = 1.1 if not clear else 1.8
				_in = -1
				puff("splash", spot, 0.5)


## The next pool: violet ones, best one that nobody works at.
func _choose() -> int:
	var best := 0
	var most := -INF
	for i in pools.size():
		var worth := randf() + (1.5 if not pools[i]["clear"] else 0.0) - (4.0 if i == _in else 0.0) - (1.2 if pools[i]["on"] else 0.0)
		if worth > most:
			most = worth
			best = i
	return best


func _clear(delta: float) -> void:
	var done := 0
	for pool in pools:
		if pool["on"]:
			var near: bool = here().distance_to(pool["at"]) < float(info["near"])
			if near:
				pool["work"] += delta / float(info["work_seconds"]) * (1.6 if helpers("farm") + helpers("heal") > 0 else 1.0) * (1.4 if gentle else 1.0)
				if fmod(time, 0.5) < delta:
					puff("splash", pool["at"] + Vector2.from_angle(randf() * TAU) * 0.8, 0.3)
			else:
				pool["work"] = maxf(pool["work"] - delta * 0.1, 0.0)
			pool["mark"]["reach"] = lerpf(float(info["near"]), 1.7, clampf(pool["work"], 0.0, 1.0))
			if pool["work"] >= 1.0:
				_stop_work(pool)
				pool["clear"] = true
				pool["node"].mesh = Ruin.basin(1.62, true)
				puff("glints", pool["at"], 0.4)
				marks.wave(pool["at"], 4.0, 5.0, Color(0.4, 1.0, 0.95))
				say("cleared")
		if pool["clear"]:
			done += 1
		calm = maxf(calm, 0.17 * done)


func _stop_work(pool: Dictionary) -> void:
	if pool["mark"] != null:
		marks.forget(pool["mark"])
	pool["mark"] = null
	pool["on"] = false


func _fight(delta: float, clear: bool) -> void:
	_spit -= delta * (0.55 if clear else 1.0) * (0.7 if gentle else 1.0)
	pose.kind = "spit"
	pose.wind = clampf(1.0 - _spit / 0.8, 0.0, 1.0) if _spit < 0.8 else move_toward(pose.wind, 0.0, delta * 3.0)
	if _spit > 0.0:
		return
	_spit = info["pause"]
	pose.strike = 1.0
	pose.wind = 0.0
	var heard := noise > 0.35
	if noise > 0.75 and not _splashed: # both hands on the water
		_splashed = true
		marks.wave(spot, info["wave_speed"], radius * 1.9, Color(0.70, 0.45, 1.0), info["wave_damage"])
		say("loud")
	var mouth := to_local(body.place("jaw", Vector3(0, 0.05, -0.8)))
	for i in 2 if clear else 3:
		var at := here() + Vector2.from_angle(randf() * TAU) * 1.1 * i
		if not heard: # it only guesses
			at = Vector2.from_angle(randf() * TAU) * radius * randf_range(0.2, 0.95)
			if at.distance_to(here()) < 3.0:
				at = -at
		throw_at("orb", mouth, at, info["spit_reach"], float(info["warning"]) * (1.3 if gentle else 1.0) + 0.1 + i * 0.3, info["spit_damage"], Color(0.72, 0.35, 1.0))


## All pools are clear: it only wants some quiet.
func _listen(delta: float) -> void:
	pose.wind = move_toward(pose.wind, 0.0, delta * 2.0)
	_left = 1.0
	if not _begun:
		_begun = true
		say("quiet")
	if noise < 0.5:
		calm += delta * (1.0 - 0.68) / float(info["quiet_seconds"]) * (1.5 if gentle or helpers("heal") > 0 else 1.0)
	else:
		calm = maxf(calm - delta * 0.03, 0.68)
	calm = minf(calm, 1.0)


func pose_more(_delta: float) -> void:
	pose.extra["under"] = _under


func end() -> void:
	for pool in pools:
		_stop_work(pool)


func _go_home(delta: float) -> bool:
	# It dives once more and comes up where it sleeps.
	var to := Vector2(home.x, home.z)
	pose.extra["rest"] = 0.0
	if spot.distance_to(to) > 0.1:
		_under = move_toward(_under, 1.0, delta * 1.4)
		if _under >= 1.0:
			spot = to
			high = home.y - marks.ground(to)
			yaw = home_yaw
			puff("splash", spot, 0.4)
		return false
	_under = move_toward(_under, 0.0, delta * 1.6)
	return _under <= 0.0
