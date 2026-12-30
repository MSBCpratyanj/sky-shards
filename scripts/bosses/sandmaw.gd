extends "res://scripts/bosses/boss.gd"
## Sandmaw, the Dune That Hunts. It lives in the floor: a heap of slabs shows where it moves, a circle where it breaks out.
## Its body hangs on a curve (spine_rig.gd): here stands only where its head goes and where it looks.
## Weak point: the light in its throat, bare while it swallows the wind and when it lies there after a leap.

const Pieces = preload("res://scripts/bosses/pieces.gd")
const SpineRig = preload("res://scripts/bosses/spine_rig.gd")
const SAND := Color("a9763f")
const PALE := Color("e9c98c")
const FIN_DEPTH := -0.45 ## of its middle when it cuts through the floor
const TALL := 5.0 ## metres of its head above the floor when it stands

var spine: SpineRig
var goal := Vector3(0, -4, 0) ## where the head goes, in the court
var gaze := Vector3.UP
var quick := 5.0 ## how fast it gets there
var maw := 0.0 ## 0 shut, 1 wide open
var hood := 0.0
var hole := Vector2.ZERO
var mole := Vector2.ZERO ## where it is under the floor
var deep := true

var _maw := 0.0
var _hood := 0.0
var _heaps: Array[Dictionary] = [] # { node, left }
var _next_heap := 0
var _heap_at := Vector2.INF
var _mound: MeshInstance3D ## the sand around its body while it stands
var _mound_size := 0.0
var _aim := Vector2.UP
var _count := 0
var _lies := false
var _from := Vector3.ZERO
var _to := Vector3.ZERO


func prepare() -> void:
	spine = body
	court.look("glass", Pieces.shard(1.5, 0.30, Color("1f8f9a", 0.25), Color("c9fff6", 0.75), 4, true), Pieces.material(), true)
	for i in 14:
		var node := MeshInstance3D.new()
		node.mesh = Pieces.heap(SAND, PALE)
		node.visible = false
		court.add_child(node)
		_heaps.append({ "node": node, "left": 0.0, "size": 1.0 })
	for i in 7:
		zones.append({ "bone": "", "along": 0.9 + i * 1.15, "r": 1.0 - i * 0.05, "at": court.global_position, "part": "body", "weak": false, "solid": true })
	_mound = MeshInstance3D.new()
	_mound.mesh = Pieces.heap(SAND, PALE)
	_mound.visible = false
	court.add_child(_mound)
	hole = Vector2(0, -court.radius * 0.35)
	mole = hole
	spot = hole
	spine.set_down(hole)


func place_zones() -> void:
	for zone in zones:
		if zone.has("along"):
			zone["at"] = court.to_global(spine.along_body(zone["along"]))
		else:
			zone["at"] = body.point(zone["bone"], zone["off"])


# --- Where it is ------------------------------------------------------------

func lift3(at: Vector2, up: float) -> Vector3:
	return Vector3(at.x, up, at.y)


func to_player() -> Vector2:
	var way := court.here() - hole
	return way.normalized() if way.length() > 0.2 else Vector2.DOWN


func look_at_player() -> Vector3:
	return (lift3(court.here(), court.above() + 0.9) - spine.head).normalized()


## Back into the floor.
func sink() -> void:
	spine.way = "stand"
	goal = lift3(hole, -3.4)
	gaze = Vector3.UP
	quick = 5.5
	maw = 0.0
	_lies = false
	court.puff("dust", hole, 1.6)
	court.sound("boss_dig", hole)


## Up out of the floor at this place.
func rise(at: Vector2, up := TALL + 1.8) -> void:
	hole = at
	spot = at
	mole = at
	spine.way = "stand"
	spine.set_down(at)
	goal = lift3(at, up)
	gaze = Vector3.UP
	quick = 11.0
	deep = false
	buried = false
	_lies = false
	_heap(at, 2.6, 5.0)
	court.puff("dust", at, 3.0)
	court.puff("stone", at, 1.0, 1.0)
	_player.shake(0.5)


## Moves under the floor towards a place; returns whether it is there.
func dig(to: Vector2, speed: float, delta: float) -> bool:
	mole = court.inside(mole.move_toward(to, speed * delta), 1.5)
	spot = mole
	hole = mole
	spine.head = lift3(mole, -3.4)
	goal = spine.head
	if _heap_at.distance_to(mole) > 0.75:
		_heap_at = mole
		_heap(mole, 1.25, 1.1)
		if _next_heap % 3 == 0:
			court.puff("dust", mole, 0.6)
	return mole.distance_to(to) < 0.2


func _heap(at: Vector2, size: float, seconds: float) -> void:
	var one := _heaps[_next_heap % _heaps.size()]
	_next_heap += 1
	one["left"] = seconds
	one["length"] = seconds
	one["size"] = size * randf_range(0.9, 1.1)
	var node: MeshInstance3D = one["node"]
	node.position = lift3(at, 0.0)
	node.rotation.y = randf() * TAU
	node.visible = true


# --- Entrance, rest, end --------------------------------------------------------

func entrance(t: float) -> void:
	var delta := get_physics_process_delta_time()
	if t < 1.5: # circles around the one who came
		var turn := t * 3.4
		mole = Vector2.from_angle(turn - PI * 0.5) * court.radius * lerpf(0.75, 0.42, t / 1.5)
		dig(mole, 60.0, delta)
	elif deep:
		rise(Vector2(0, -court.radius * 0.35), TALL + 3.0)
		buried = true # nobody strikes it before it has shown itself
		court.sound("boss_burst", hole)
	elif t > 1.9:
		hood = 1.0
		maw = 1.0 if t > 2.0 and t < 3.3 else 0.1
		quick = 4.0
		goal = lift3(hole + to_player() * 2.6, TALL)
		gaze = look_at_player()
		if t < 1.9 + delta * 1.5:
			court.sound("boss_roar", hole)
			voice("angry", 3.0)
			_player.shake(0.8)


func roam(delta: float) -> void:
	if deep: # it does not stay down
		dig(court.here(), 5.0, delta)
		return
	var way := to_player()
	quick = 3.0
	maw = 0.12 + 0.10 * sin(_clock * 2.0)
	goal = lift3(hole + way.rotated(sin(_clock * 0.8) * 0.5) * 2.0, TALL + sin(_clock * 1.1) * 0.6)
	gaze = look_at_player()
	spot = hole
	turn_to(court.here(), 200.0)


func turned(now_: int) -> void:
	hood = 1.0
	if now_ == 3:
		say("rage")
	court.wave(hole, 9.5, power("surge", 0.6), "sand")
	court.puff("dust", hole, 5.0)


func opened() -> void:
	maw = 1.0


func closed() -> void:
	maw = 0.1
	if _lies:
		spine.way = "stand"
		hole = Vector2(spine.along_body(2.5).x, spine.along_body(2.5).z)
		_lies = false


func ending(t: float) -> void:
	var fade_ := clampf(t / float(info.get("dying", 3.0)), 0.0, 1.0)
	maw = 0.4 + 0.6 * absf(sin(t * 7.0)) * (1.0 - fade_)
	quick = 7.0
	if spine.way == "trail":
		return
	var way := to_player().rotated(sin(t * 5.0) * 0.9 * (1.0 - fade_))
	goal = lift3(hole + way * lerpf(1.5, 5.0, fade_), lerpf(TALL + 1.0, 1.1, fade_ * fade_))
	gaze = Vector3(way.x, 0.4 - fade_ * 0.4, way.y)


# --- Attacks ------------------------------------------------------------------------

func attack(id: String, _t: float) -> bool:
	var delta := get_physics_process_delta_time()
	match id:
		"burst": return _burst(delta)
		"lunge": return _lunge()
		"surge": return _surge()
		"swallow": return _swallow()
		"spit": return _spit()
		"breach": return _breach(delta)
		"fins": return _fins(delta)
	return true


## Down, after the player under the floor, and up through the circle.
func _burst(delta: float) -> bool:
	match stage:
		0:
			if then(0.0):
				_count = 0
				sink()
			if since() > 0.8:
				_go_under()
				step()
		1:
			dig(court.here(), 7.4 + phase * 0.4, delta * tempo)
			var enough: bool = mole.distance_to(court.here()) < 1.2 and since() > (1.1 if _count == 0 else 0.5)
			if enough or since() > 3.6:
				step()
		2:
			if then(0.0):
				court.circle(mole, 3.2, secs(1.25), power(), { "look": "stone", "shake": 0.6, "push": 9.0, "tall": 5.0, "sound": "boss_burst" })
				_heap(mole, 2.0, 1.3)
				_heap(mole + Vector2(0.9, 0.4), 1.5, 1.3)
			if since() > 1.25:
				rise(mole)
				maw = 0.8
				_count += 1
				step()
		3:
			if since() > 0.5 and _count < phase: # again at once
				sink()
				step(4)
			elif since() > 0.9:
				return true
		4:
			if since() > 0.6:
				_go_under()
				step(1)
	return false


func _go_under() -> void:
	deep = true
	buried = true
	mole = hole
	spine.set_down(hole)
	goal = spine.head


## Strikes along a strip and stays with its teeth in the floor for a moment.
func _lunge() -> bool:
	var warn := 1.0 - 0.1 * (phase - 1)
	match stage:
		0:
			if then(0.0):
				_count = 0
			step()
		1:
			if then(0.0):
				_aim = to_player()
				court.strip(hole + _aim * 0.6, court.inside(hole + _aim * 10.0, 0.5), 1.5, secs(warn), power(), { "look": "stone", "shake": 0.45, "push": 8.0, "sound": "boss_slam" })
				voice("idle", 2.0)
			quick = 7.0
			maw = 0.75
			goal = lift3(hole - _aim * 2.4, TALL + 0.8)
			gaze = Vector3(_aim.x, -0.35, _aim.y)
			if since() > warn - 0.14:
				quick = 24.0
				goal = lift3(hole + _aim * 8.2, 0.9)
				gaze = Vector3(_aim.x, -0.12, _aim.y)
				maw = 0.95
			if since() > warn + 0.12:
				maw = 0.0
				_count += 1
				step()
		2:
			if since() > (0.45 if _count < phase else 1.1):
				if _count < phase:
					step(1)
				else:
					return true
	return false


## Throws itself down: sand runs outwards in waves.
func _surge() -> bool:
	if then(0.0):
		_aim = to_player()
		_count = 0
		court.circle(hole, 4.4, secs(1.25), power("surge", 1.2), { "look": "stone", "shake": 0.7, "push": 9.0, "sound": "boss_slam" })
	if since() < 1.1:
		quick = 4.5
		goal = lift3(hole - _aim * 0.8, TALL + 2.6)
		gaze = Vector3(_aim.x * 0.5, 0.6, _aim.y * 0.5)
		maw = 0.4
	else:
		quick = 20.0
		goal = lift3(hole + _aim * 2.8, 1.1)
		gaze = Vector3(_aim.x, -0.2, _aim.y)
	for i in phase:
		if then(1.25 + i * 0.95):
			court.wave(hole, 10.0 + phase * 0.4, power(), "sand", { "push": 4.0 })
			_player.shake(0.3)
			if i > 0:
				court.sound("boss_slam", hole, -3.0)
		if i > 0 and since() > 0.95 + i * 0.95 and since() < 1.21 + i * 0.95: # lifts itself for the next one
			goal.y = 3.0
	return since() > 1.9 + (phase - 1) * 0.95


## Draws in the wind and whoever stands before it. Its throat is bare all the time.
func _swallow() -> bool:
	var long := 4.4
	if then(0.0):
		_aim = to_player()
		say("swallow")
		voice("angry")
	quick = 6.0
	goal = lift3(hole + _aim * 4.0, 2.1)
	gaze = Vector3(_aim.x, 0.02, _aim.y)
	maw = clampf(since() * 1.4, 0.0, 1.0)
	var mouth := hole + _aim * 6.6
	if then(0.8):
		open_weak(secs(long))
		court.sound("boss_wind", mouth)
		court.circle(mouth, 3.0, secs(long), power(), { "look": "dust", "shake": 0.6, "push": 14.0, "tall": 4.0, "sound": "boss_slam" })
		court.pull(mouth, 2.7 + phase * 0.45, secs(long - 0.1)) # one can walk against it, but only just
	if since() > 0.8 and since() < long + 0.6 and each(0.07, 0.8, long + 0.6): # dust flies into it
		var from := mouth + _aim.rotated(randf_range(-0.8, 0.8)) * randf_range(5.0, 11.0)
		if from.length() < court.radius:
			court.stream(from, mouth, 0.55)
	if phase >= 2 and each(1.3, 1.4, long): # and glass out of the walls
		var at := court.here()
		court.hurl("glass", lift3(court.inside(at + _aim.rotated(randf_range(-0.6, 0.6)) * 12.0), 4.0), at, secs(1.2), 1.5, power("spit"), { "arc": 0.6, "health": 1.0, "look": "crystal", "size": 0.8 })
	if since() > long + 0.8:
		maw = 0.0
	return since() > long + 1.05


## Throws the glass that it has made of the sand: circles around the player, and the shards can be shot.
func _spit() -> bool:
	quick = 5.0
	goal = lift3(hole - to_player() * 1.4, TALL + 1.0)
	gaze = (look_at_player() + Vector3.UP * 0.5).normalized()
	maw = 0.3 if since() < 0.55 else 0.8
	if then(0.0):
		voice("idle", 2.0)
	var beat := 0.42 - 0.06 * phase
	if each(beat, 0.6, 0.6 + beat * (3 + phase * 2)):
		court.sound("boss_spit", hole)
		var at := court.here()
		if randf() < 0.45:
			at += Vector2.from_angle(randf() * TAU) * randf_range(2.0, 4.5)
		court.hurl("glass", bone_at("head", Vector3(0, 0, -1.6)), court.inside(at, 0.8), secs(1.25), 1.8, power(), { "arc": 3.5, "health": 1.0, "look": "crystal", "shake": 0.15, "sound": "boss_shatter" })
	return since() > 2.1 + beat * (3 + phase * 2)


## Leaps out of the floor on one side and comes down where the player stood. Then it lies there for a moment.
func _breach(delta: float) -> bool:
	match stage:
		0:
			if then(0.0):
				sink()
			if since() > 0.8:
				_go_under()
				var side := (court.here() - hole).normalized() if court.here().distance_to(hole) > 1.0 else Vector2.RIGHT
				_from = lift3(court.inside(court.here() + side.rotated(randf_range(-0.9, 0.9)) * -15.0, 2.5), -3.0)
				step()
		1:
			if dig(Vector2(_from.x, _from.z), 26.0, delta) and since() > 0.5:
				step()
		2:
			if then(0.0):
				_from = lift3(mole, -3.0)
				var at := court.inside(court.here(), 5.0)
				_aim = (at - mole).normalized() if at.distance_to(mole) > 0.5 else -mole.normalized()
				_to = lift3(at, 1.15)
				var slide := court.inside(at + _aim * 5.0, 1.5)
				court.circle(at, 4.0, secs(1.9), power(), { "look": "stone", "shake": 0.9, "push": 10.0, "sound": "boss_slam", "done": func() -> void: court.wave(at, 10.0, power("surge"), "sand") })
				court.strip(at, slide, 1.8, secs(2.15), power("breach", 0.8), { "look": "dust", "push": 8.0 })
				court.circle(mole, 2.6, secs(0.9), power("breach", 0.7), { "look": "stone", "push": 7.0, "shake": 0.4, "sound": "boss_burst" })
				_heap(mole, 2.2, 1.6)
			if since() > 0.85:
				rise(mole, 1.0)
				spine.head = _from
				spine.begin_trail()
				step()
		3: # through the air
			var long := 1.05
			var u := clampf(since() / long, 0.0, 1.0)
			var at := _from.lerp(_to, u) + Vector3.UP * 4.0 * 6.2 * u * (1.0 - u)
			gaze = (at - spine.head).normalized() if at.distance_to(spine.head) > 0.02 else gaze
			spine.head = at
			goal = at
			maw = 0.9
			spot = Vector2(at.x, at.z)
			if u >= 1.0:
				step()
		4: # along the floor
			var u := clampf(since() / 0.5, 0.0, 1.0)
			var end := court.inside(Vector2(_to.x, _to.z) + _aim * 4.0, 2.0)
			spine.head = _to.lerp(lift3(end, 1.15), 1.0 - pow(1.0 - u, 2.0))
			goal = spine.head
			gaze = Vector3(_aim.x, 0.0, _aim.y)
			spot = Vector2(goal.x, goal.z)
			maw = 0.3
			if u >= 1.0:
				hole = spot
				_lies = true
				return true
	return false


## Its sail cuts through the floor, from edge to edge. Then it breaks out.
func _fins(delta: float) -> bool:
	match stage:
		0:
			if then(0.0):
				_count = 0
				sink()
				say("fins")
			if since() > 0.75:
				_go_under()
				step()
		1:
			if then(0.0):
				var here := court.here()
				var way := Vector2.from_angle(randf() * TAU) if _count == 0 else _aim.rotated(PI * 0.5 + randf_range(-0.35, 0.35))
				_aim = way
				_from = lift3(_edge(here, -way), FIN_DEPTH)
				_to = lift3(_edge(here, way), FIN_DEPTH)
				var a := Vector2(_from.x, _from.z)
				court.strip(a, Vector2(_to.x, _to.z), 1.35, secs(1.15), power(), { "look": "", "push": 8.0, "shake": 0.4 })
				mole = a
				_heap(a, 2.0, 1.5)
				spine.set_down(a)
				spine.head = _from - Vector3(way.x, 0, way.y) * 13.0
				spine.begin_trail()
				court.sound("boss_dig", a)
			if since() > 0.85:
				step()
		2: # the sail runs through in half a second
			var u := since() / 0.75
			var way3 := Vector3(_aim.x, 0, _aim.y)
			spine.head = _from.lerp(_to, u)
			goal = spine.head
			gaze = way3
			var at := Vector2(spine.head.x, spine.head.z)
			if at.length() < court.radius and _heap_at.distance_to(at) > 1.6:
				_heap_at = at
				_heap(at, 1.1, 0.9)
				court.puff("dust", at, 0.6)
			if u > 1.55:
				_count += 1
				mole = court.inside(Vector2(_to.x, _to.z), 2.0)
				hole = mole
				if _count < 3 + int(phase > 2):
					step(1)
				else:
					spine.way = "stand"
					spine.set_down(mole)
					goal = spine.head
					step()
		3:
			dig(court.here(), 8.0, delta)
			if mole.distance_to(court.here()) < 1.2 or since() > 3.0:
				step()
		4:
			if then(0.0):
				court.circle(mole, 3.2, secs(1.25), power("burst"), { "look": "stone", "shake": 0.6, "push": 9.0, "tall": 5.0, "sound": "boss_burst" })
				_heap(mole, 2.0, 1.3)
			if since() > 1.25:
				rise(mole)
				step()
		5:
			return since() > 0.8
	return false


## The end of the court from here in a direction.
func _edge(from: Vector2, way: Vector2) -> Vector2:
	var b := from.dot(way)
	return from + way * (-b + sqrt(maxf(b * b - from.length_squared() + court.radius * court.radius, 0.0)))


# --- Every frame -------------------------------------------------------------------------

func pose_more(delta: float) -> void:
	if deep and part in ["open", "stagger", "turn"]: # it must not take its pause in the floor
		rise(hole)
	if part in ["open", "stagger"] and not _lies: # hangs down to the floor, its mouth open
		quick = 5.0
		var way := Vector2(gaze.x, gaze.z).normalized() if Vector2(gaze.x, gaze.z).length() > 0.2 else to_player()
		goal = lift3(hole + way * 4.6, 1.35 + sin(_clock * 3.0) * 0.12)
		gaze = Vector3(way.x, 0.05, way.y)
		maw = 0.9 + 0.1 * sin(_clock * 5.0)
	elif part in ["open", "stagger"]:
		maw = 0.85 + 0.12 * sin(_clock * 5.0)
	elif part == "turn":
		if spine.way == "trail":
			spine.way = "stand"
			_lies = false
		quick = 5.0
		var shake := Vector2(sin(part_time * 31.0), cos(part_time * 27.0)) * 0.25
		goal = lift3(hole + shake, TALL + 2.2)
		gaze = Vector3(to_player().x, 0.35, to_player().y)
		maw = 1.0 if part_time > 0.7 else 0.0
	if spine.way == "stand" and not deep:
		spine.head = spine.head.lerp(goal, 1.0 - exp(-quick * delta))
	spine.hole = hole
	spine.facing = gaze
	spine.sway = 1.0 if part == "rest" else 0.4
	_maw = lerpf(_maw, maw, 1.0 - exp(-11.0 * delta))
	var wide := clampf(_maw, 0.0, 1.0)
	var shiver := 0.03 * sin(_clock * 23.0) * wide
	body.bend["maw_t"] = Vector3(0.72 * wide + shiver, 0, 0)
	body.bend["maw_l"] = Vector3(-0.36, 0.62, 0) * wide
	body.bend["maw_r"] = Vector3(-0.36, -0.62, 0) * wide
	# The hood lies against the body in the first phase.
	var sails := attacking == "fins" and stage == 2 # they cut through the floor
	var spread := 1.0 if sails else (0.25 + 0.75 * hood * (1.0 if phase > 1 or part == "wake" else 0.35)) * (0.0 if deep else 1.0)
	_hood = lerpf(_hood, spread, 1.0 - exp(-5.0 * delta))
	for i in 2:
		var beat := sin(_clock * 2.2 - i * 0.8) * 0.10 * _hood
		var fold := (1.0 - _hood) * 1.15
		for side: float in [-1.0, 1.0]:
			var key := "hood%d_%s_" % [i + 1, "l" if side < 0.0 else "r"]
			body.bend[key + "a"] = Vector3(0, -side * fold, side * (0.35 * _hood + beat))
			body.bend[key + "b"] = Vector3(0, -side * fold * 0.35, side * (0.2 * _hood + beat * 1.4))
	var heat: float = [0.35, 1.5, 3.2][phase - 1]
	body.light("seams", heat * (1.0 + 0.35 * sin(_clock * (2.0 + phase * 2.0))))
	body.light("membrane", [0.5, 1.3, 2.6][phase - 1])
	body.light("eyes", 1.4 if phase < 3 else 3.0)
	var stands := not deep and spine.way == "stand"
	if stands and _mound_size < 0.05: # it stays where it was made, and sinks when nothing is in it any more
		_mound.position = lift3(hole, 0.0)
		_mound.rotation.y = randf() * TAU
	var here := stands and hole.distance_to(Vector2(_mound.position.x, _mound.position.z)) < 0.6
	_mound_size = move_toward(_mound_size, 1.0 if here else 0.0, delta * (4.0 if here else 1.6))
	_mound.visible = _mound_size > 0.01
	_mound.scale = Vector3(2.15, maxf(2.0 * _mound_size, 0.02), 2.15)
	for one in _heaps:
		if one["left"] > 0.0:
			one["left"] -= delta
			var gone: float = one["length"] - one["left"]
			var tall := clampf(gone / 0.12, 0.0, 1.0) * clampf(one["left"] / minf(one["length"] * 0.7, 1.2), 0.0, 1.0)
			var node: MeshInstance3D = one["node"]
			node.scale = Vector3(one["size"], maxf(one["size"] * tall, 0.02), one["size"])
			node.visible = one["left"] > 0.0
