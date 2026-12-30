extends "res://scripts/bosses/boss.gd"
## The Mycel Matron: a walking queen of fungus. Her heart glows under her gown of shelves, and she bares it when she lifts
## the gown after a large attack.
## sweep: her arms, one after the other. roots: lines burst out of the ground. spores: caps that leave clouds behind.
## brood: sporelings walk to her and heal her unless they are beaten. stamp (2): the whole floor, only a bouncing cap
## carries one over it. sleep (2): the picture dims, she and a double rise, only her own lights shine. waltz (3): she
## dances through the court with her gown spread.

const Things = preload("res://scripts/bosses/things.gd")
const Double = preload("res://scripts/bosses/double.gd")
const Target = preload("res://scripts/bosses/target.gd")

const SPORE := Color("c07ad8")
const HEAL := 0.018 ## of her health for each sporeling that reaches her
const WALK := 1.75 ## m/s of a sporeling
const CAP := 1.35 ## how near to the middle of a cap one is thrown up
const THROW := 15.2 ## m/s upwards, about 5 m
const DEEP := 8.5 ## how far she sinks to be gone

var caps: Array[Dictionary] = [] ## { at, node, left, dent }
var brood: Array[Dictionary] = [] ## { target, node, at, step }
var double: Node3D

var _gown := 0.0 # of the gown, 0..1
var _flare := 0.0 # of the gown and its net when she dances
var _crouch := 0.0
var _axes := {} # bone -> axis that lifts it outwards
var _roots: Array[Dictionary] = [] # { node, time, size, wait }
var _clouds: Array[GPUParticles3D] = []
var _dream := 0.0
var _veil: ColorRect
var _felt := 0.0 # harm taken while everybody sleeps
var _healed := 0
var _from := Vector2.ZERO
var _to := Vector2.ZERO
var _mine := Vector2.ZERO # places of her and of the double
var _hers := Vector2.ZERO


func prepare() -> void:
	court.look("puffcap", Things.mesh("cap"), Things.look(), true)
	Court.ring_look("spore", Color("6d3a86"), Color("ffcf94"), 1.1)
	for i in 8:
		var node := Things.cloud(Color(0.74, 0.47, 0.86), 2.5)
		court.add_child(node)
		_clouds.append(node)
	for i in 44: # enough for two volleys at once
		var node := Things.node("root", i % 2 == 0)
		node.visible = false
		court.add_child(node)
		_roots.append({ "node": node, "time": 99.0, "size": 1.0, "wait": 0.0 })
	var layer := CanvasLayer.new()
	layer.layer = 0
	court.add_child(layer)
	_veil = Things.veil(Color(0.09, 0.03, 0.15))
	layer.add_child(_veil)
	for i in range(1, 9):
		for name_: String in ["petal%d" % i, "lap%d" % i, "tent%d_1" % i, "tent%d_2" % i]:
			if body.has_bone(name_):
				var at := body.skeleton.get_bone_global_rest(body.skeleton.find_bone(name_)).origin
				_axes[name_] = Vector3(at.x, 0, at.z).normalized().cross(Vector3.UP)
	high = -DEEP


# --- Coming and going ---------------------------------------------------------

func entrance(t: float) -> void:
	high = lerpf(-DEEP, 0.0, smoothstep(0.25, 2.3, t))
	if t < 0.05 and _roots[0]["time"] > 90.0:
		_ring_of_roots(spot, 2.6, 8, 0.9)
		court.sound("boss_roar", spot, -2.0, 1.15)
	if part_time > 2.4 and _flare < 0.4 and t < 3.0:
		pose("roar", 0.6)
	_flare = sin(clampf((t - 2.3) / 1.2, 0.0, 1.0) * PI) * 0.8


func turned(at: int) -> void:
	_ring_of_roots(spot, 4.2, 9, 1.0)
	court.circle(spot, 2.8, secs(0.9), 0.0, { "look": "", "done": func() -> void: court.wave(spot, 6.0, power("sweep", 0.7), "spore") })
	queue("stamp" if at == 2 else "waltz")


func opened() -> void:
	_calm_down()


func ending(t: float) -> void:
	_gown = move_toward(_gown, 0.0, get_physics_process_delta_time())
	_crouch = minf(t * 0.5, 1.5)


# --- Attacks --------------------------------------------------------------------

func attack(id: String, t: float) -> bool:
	match id:
		"sweep": return _sweep(t)
		"roots": return _lines(t)
		"spores": return _spores(t)
		"brood": return _call_brood(t)
		"stamp": return _stamp(t)
		"sleep": return _sleep(t)
		"waltz": return _waltz(t)
	return true


func _sweep(t: float) -> bool:
	var times := 2 if phase < 3 else 3
	for i in times:
		var at := 1.35 * i
		if t >= at and t < at + 0.55:
			turn_to(court.here(), 160.0)
		if now(at):
			pose("left" if i % 2 == 0 else "right", 0.7)
		if now(at + 0.3):
			court.fan(spot, court.here() - spot, 62.0, 7.2, secs(1.0), power(), { "look": "", "push": 7.0, "shake": 0.3 })
		if now(at + 1.12):
			pose("left_hit" if i % 2 == 0 else "right_hit", 0.18, "strike")
			court.sound("swing", spot, 3.0, 0.7)
	return t > 1.35 * times + 0.35


## Her hands go into the ground and roots burst out along lines.
func _lines(t: float) -> bool:
	var volleys := phase
	if t < 0.5:
		turn_to(court.here(), 200.0)
	if now(0.0):
		pose("dig", 0.7, "strike")
	for i in volleys:
		if now(0.55 + 1.25 * i):
			var way := (court.here() - spot).normalized()
			var count := 3 if phase < 3 else 5
			for k in count:
				_root_line(spot, spot + way.rotated((k - (count - 1) * 0.5) * 0.48) * court.radius * 1.3, 1.0)
			court.puff("dust", spot + ahead2() * 2.0, 1.5)
	return t > 0.55 + 1.25 * volleys + 0.55


func _root_line(from: Vector2, to: Vector2, half: float, seconds := 1.1) -> void:
	var way := (to - from).normalized()
	from += way * 2.2
	to = _edge(from, to)
	court.strip(from, to, half, secs(seconds), power(), { "look": "", "does": "root", "shake": 0.35, "done": func() -> void:
		var count := clampi(int(from.distance_to(to) / 2.3), 2, 7 if phase < 3 else 4)
		for i in count:
			_root(from.lerp(to, (i + 0.5) / count), randf_range(0.62, 0.95), 0.03 * i)
		court.puff("dust", to.lerp(from, 0.5), 1.0)
		court.sound("boss_break", from.lerp(to, 0.4), -4.0, 0.8) })


## As far towards `to` as the court goes.
func _edge(from: Vector2, to: Vector2) -> Vector2:
	var way := (to - from).normalized()
	var b := from.dot(way)
	return from + way * minf(from.distance_to(to), -b + sqrt(maxf(b * b - from.length_squared() + court.radius * court.radius, 0.0)))


func _root(at: Vector2, size: float, wait := 0.0) -> void:
	for one in _roots:
		if one["time"] > 1.3:
			one.merge({ "time": -wait, "size": size }, true)
			one["node"].position = court.lift(at, -4.0)
			one["node"].rotation.y = randf() * TAU
			return


func _ring_of_roots(at: Vector2, reach: float, count: int, size: float) -> void:
	for i in count:
		_root(at + Vector2.from_angle(TAU * i / count) * reach, size * randf_range(0.8, 1.1), 0.04 * i)


func _spores(t: float) -> bool:
	var count: int = [6, 8, 10][phase - 1]
	turn_to(court.here(), 60.0)
	if now(0.0):
		pose("call", 0.6)
	_flare = maxf(_flare, 0.5 * sin(clampf(t / 2.4, 0.0, 1.0) * PI))
	if each(0.2, 0.5, 0.5 + 0.2 * count - 0.05):
		var mine := _attack_time < 0.65 or randf() < 0.3
		var at := court.inside(court.here() + (Vector2.ZERO if mine else Vector2.from_angle(randf() * TAU) * randf_range(2.5, 7.5)), 1.5)
		court.hurl("puffcap", bone_at("top", Vector3(0, -0.6, 0)), at, secs(1.35), 1.9, power(), { "size": 0.42, "arc": 4.5, "look": "", "spin": 0.6, "done": _cloud.bind(at, 7.0) })
	return t > 0.5 + 0.2 * count + 1.0


func _cloud(at: Vector2, seconds: float) -> void:
	court.pool(at, 2.5, seconds, power("spores", 0.32), SPORE)
	court.puff("smoke", at, 1.0)
	for node in _clouds:
		if not node.emitting:
			node.position = court.lift(at, 0.75)
			node.emitting = true
			court.later(seconds - 1.6, func() -> void: node.emitting = false)
			return


func _call_brood(t: float) -> bool:
	if now(0.0):
		pose("call", 0.6)
		voice("idle", 3.0)
		say("brood")
	if now(0.7):
		_healed = 0
		var count := 2 + phase
		var turn := randf() * TAU
		for i in count:
			_sprout(court.inside(spot + Vector2.from_angle(turn + TAU * i / count) * randf_range(10.0, 13.0), 2.0))
	return t > 1.7


func _sprout(at: Vector2) -> void:
	var node := Things.node("sporeling")
	node.position.y = -0.6
	var target := court.target_at(court.lift(at, 0.6), 0.62, 34.0 * power("sweep") / float(info["attacks"]["sweep"]["harm"]), node)
	var one := { "target": target, "node": node, "at": at, "step": randf() * TAU, "age": 0.0 }
	brood.append(one)
	court.puff("dust", at, 0.6)
	target.broken.connect(func(_by_player: bool) -> void:
		brood.erase(one)
		court.puff("leaves", one["at"], 0.6, 0.8)
		court.puff("smoke", one["at"], 0.6, 0.5)
		court.sound("boss_break", one["at"], -3.0, 1.5)
		court.remove(target)
		if brood.is_empty() and _healed == 0 and part in ["rest", "attack"]: # she mourns for them
			stagger = minf(stagger + 0.3, 0.98)
			say("mourns")
			changed.emit())


func _walk_brood(delta: float) -> void:
	for one: Dictionary in brood.duplicate():
		if not is_instance_valid(one["target"]) or not one["target"] in court.targets:
			brood.erase(one)
			continue
		var target: Target = one["target"]
		one["age"] += delta
		one["step"] += delta * 9.0
		var way: Vector2 = spot - one["at"]
		var node: Node3D = one["node"]
		node.scale = Vector3.ONE * smoothstep(0.0, 0.5, one["age"]) * Vector3(1.0 + 0.07 * sin(one["step"] * 2.0), 1.0 - 0.09 * sin(one["step"] * 2.0), 1.0 + 0.07 * sin(one["step"] * 2.0))
		node.rotation = Vector3(-0.12, yaw_to(way), sin(one["step"]) * 0.13)
		if one["age"] < 0.6 or buried:
			continue
		one["at"] += way.normalized() * WALK * delta * (1.0 if tempo >= 1.0 else 0.85)
		target.place(court.lift(one["at"], 0.6 + absf(sin(one["step"])) * 0.13))
		if way.length() < 2.6:
			_healed += 1
			brood.erase(one)
			court.remove(target)
			if part not in ["end", "away", "gone"]:
				r.health = minf(r.health + r.full * HEAL, r.full * PHASES[phase - 1])
				court.puff("spark", one["at"], 1.0, 1.0)
				court.main.effects.hearts(court.place(one["at"], 1.2))
				say("healed")
				changed.emit()


## The whole floor will burst. Caps grow, and who steps on one is thrown up high enough.
func _stamp(t: float) -> bool:
	if now(0.0):
		pose("call", 0.8)
		say("caps")
		var turn := randf() * TAU
		_grow_cap(court.inside(court.here() + Vector2.from_angle(turn) * 4.5, 3.0))
		for i in 4:
			_grow_cap(Vector2.from_angle(turn + 0.7 + TAU * i / 4.0) * court.radius * randf_range(0.42, 0.66))
	if now(1.1):
		pose("rear", 1.6)
		court.circle(Vector2.ZERO, court.radius + 1.0, secs(2.6), power(), { "tall": 1.45, "look": "", "shake": 0.9, "push": 4.0, "does": "root", "done": func() -> void:
			for i in 22:
				_root(court.anywhere(1.0), randf_range(0.6, 1.0), 0.012 * i)
			court.puff("dust", spot, 5.0)
			court.sound("boss_stagger", spot, 3.0, 0.8) })
	if now(3.5):
		pose("stamp", 0.2, "strike")
	return t > 4.3


func _grow_cap(at: Vector2) -> void:
	if at.distance_to(spot) < 4.2:
		at = court.inside(spot + (at - spot).normalized() * 4.6 if at.distance_to(spot) > 0.1 else spot + Vector2.RIGHT * 4.6, 2.0)
	for one in caps:
		if one["at"].distance_to(at) < 2.8:
			one["left"] = 15.0
			return
	var node := Things.node("cap")
	node.scale = Vector3.ONE * 0.01
	node.position = court.lift(at)
	node.rotation.y = randf() * TAU
	court.add_child(node)
	court.puff("dust", at, 1.0)
	caps.append({ "at": at, "node": node, "left": 15.0, "age": 0.0, "dent": 0.0 })


func _step_caps(delta: float) -> void:
	for one: Dictionary in caps.duplicate():
		one["left"] -= delta
		one["age"] += delta
		one["dent"] = move_toward(one["dent"], 0.0, delta * 2.4)
		var node: Node3D = one["node"]
		if one["left"] <= 0.0:
			caps.erase(one)
			node.queue_free()
			continue
		var size: float = smoothstep(0.0, 0.55, one["age"]) * smoothstep(0.0, 0.6, one["left"])
		var dent: float = one["dent"] * cos((1.0 - one["dent"]) * 16.0) * 0.45
		node.scale = Vector3(1.0 + dent * 0.4, 1.0 - dent, 1.0 + dent * 0.4) * maxf(size, 0.01)
		if size > 0.9 and one["dent"] < 0.6 and _player.mount == null and _player.velocity.y <= 0.5 and court.above() < 1.5 and court.above() > -0.5 and court.here().distance_to(one["at"]) < CAP:
			one["dent"] = 1.0
			_player.velocity.y = THROW
			_player.global_position.y = maxf(_player.global_position.y, court.place(one["at"], 0.9).y)
			court.sound("boss_weak", one["at"], 0.0, 1.5)
			court.puff("glints", one["at"], 0.8, 1.2)


# --- The dream --------------------------------------------------------------------

func _sleep(t: float) -> bool:
	if now(0.0):
		pose("call", 1.0)
		voice("idle", 4.0, 0.8)
		say("sleep")
		_felt = 0.0
	if now(1.1):
		_ring_of_roots(spot, 2.4, 6, 0.8)
		court.sound("boss_phase", spot, -4.0, 0.8)
		buried = true
	if t > 1.1 and t < 1.9:
		high = -DEEP * smoothstep(1.1, 1.8, t)
	if now(1.9):
		_choose_places()
		double = Double.add(court, self, maxf(r.full * 0.02, 60.0))
		double.high = -DEEP
		double.before_draw = _draw_double
		double.body.light("weak", 0.06)
		double.body.glow = 0.12
		double.broken.connect(func(_by_player: bool) -> void: _burst_double(true))
		_put_both()
	if t > 1.9 and t < 2.7:
		_rise(smoothstep(1.95, 2.6, t))
	if now(2.7):
		buried = false
		say("dream")
	if now(2.8):
		_both("dig")
	if t > 4.5 and t < 5.0:
		buried = true
		_rise(1.0 - smoothstep(4.5, 5.0, t))
	if now(5.0): # they change places, or they do not
		if phase == 3 or randf() < 0.6:
			var kept := _mine
			_mine = _hers
			_hers = kept
		else:
			_choose_places()
		_put_both()
	if t > 5.0 and t < 5.7:
		_rise(smoothstep(5.0, 5.6, t))
	if now(5.7):
		buried = false
		_both("dig")
	if now(7.4):
		_both("call")
	if t > 8.2:
		_burst_double(false)
		high = 0.0
		return true
	return false


func _choose_places() -> void:
	var here := court.here()
	var turn := randf() * TAU
	var gap := randf_range(1.5, 2.2)
	for i in 12: # both have to stand inside of the court
		_mine = here + Vector2.from_angle(turn) * 8.0
		_hers = here + Vector2.from_angle(turn + gap) * 8.0
		if _mine.length() < court.radius - 2.5 and _hers.length() < court.radius - 2.5:
			break
		turn += TAU / 12.0
	_mine = court.inside(_mine, 2.5)
	_hers = court.inside(_hers, 2.5)


func _put_both() -> void:
	yaw = yaw_to(court.here() - _mine)
	jump_to(_mine)
	if _has_double():
		double.stands = _hers
		double.yaw = yaw_to(court.here() - _hers)
	for at: Vector2 in [_mine, _hers]:
		court.puff("dust", at, 2.5)
	_ring_of_roots(_mine, 2.4, 5, 0.7)
	_ring_of_roots(_hers, 2.4, 5, 0.7)


func _rise(t: float) -> void:
	high = -DEEP * (1.0 - t)
	if _has_double():
		double.high = high
		double.buried = buried


func _both(what: String) -> void:
	pose(what, 0.5, "strike")
	if _has_double():
		double.body.pose(what, secs(0.5), "strike")
	if what == "dig":
		var ways := [0.0] if phase == 2 else [-0.3, 0.3]
		for at: Vector2 in [_mine, _hers] if _has_double() else [_mine]:
			for turn: float in ways:
				_root_line(at, at + (court.here() - at).rotated(turn).normalized() * 30.0, 1.05, 1.35)


func _draw_double(who: Node3D, _delta: float) -> void:
	who.body.shift["body"] = body.shift.get("body", Vector3.ZERO)
	for bone: String in _axes:
		who.body.bend[bone] = body.bend.get(bone, Vector3.ZERO)


func _has_double() -> bool:
	return double != null and is_instance_valid(double) and double in court.targets


func _burst_double(angry: bool) -> void:
	if not _has_double():
		return
	var at: Vector2 = double.stands
	for i in 3:
		court.puff("smoke", at + Vector2.from_angle(TAU * i / 3.0) * 0.8, 1.0, 1.0 + 1.5 * i)
	court.puff("leaves", at, 2.0, 2.5)
	court.sound("boss_break", at, 0.0, 0.7)
	court.remove(double)
	double = null
	if angry:
		court.circle(at, 3.6, secs(0.95), power("spores", 1.3), { "look": "smoke", "done": _cloud.bind(at, 5.0) })


## Who finds the one whose lights shine ends the dream.
func blow_felt(_zone: Dictionary, amount: float) -> void:
	if attacking != "sleep" or buried:
		return
	_felt += amount
	if _felt > r.full * 0.012:
		_burst_double(false)
		voice("hurt", 3.0)
		say("found")
		_player.shake(0.3)
		court.marks.clear()
		expose(5.6)


# --- The waltz ----------------------------------------------------------------------

func _waltz(t: float) -> bool:
	var steps := 4
	if now(0.0):
		pose("call", 0.7)
		say("waltz")
	_flare = maxf(_flare, smoothstep(0.0, 0.8, t))
	yaw += get_physics_process_delta_time() * tempo * 7.5 * smoothstep(0.1, 1.2, t) * (1.0 - smoothstep(steps * 2.0 + 0.5, steps * 2.0 + 1.0, t))
	for i in steps:
		var at := 0.5 + 2.0 * i
		if now(at):
			_from = spot
			_to = court.inside(court.here() + (court.here() - spot).normalized() * 3.5, 3.0)
			court.strip(_from, _to, 3.0, secs(1.05), 0.0, { "look": "" })
		if t >= at + 1.05 and t <= at + 1.6:
			spot = _from.lerp(_to, smoothstep(at + 1.05, at + 1.55, t))
			court.strike_circle(spot, 3.0, power(), 3.4, "", 8.0)
		if now(at + 1.55):
			if i == 1: # one ring in the middle
				court.wave(spot, 6.2, power("", 0.7), "spore")
			court.puff("dust", spot, 3.0)
			court.sound("swing", spot, 4.0, 0.6)
	return t > 0.5 + 2.0 * steps + 0.5


# --- Every step ------------------------------------------------------------------------

func think(delta: float, night: float) -> void:
	super(delta, night)
	if court == null or not is_inside_tree():
		return
	_walk_brood(delta)
	_step_caps(delta)
	for one in _roots:
		if one["time"] > 1.3:
			continue
		one["time"] += delta
		var t: float = one["time"]
		var node: MeshInstance3D = one["node"]
		node.visible = t > 0.0 and t < 1.3
		var up := (1.0 - pow(1.0 - clampf(t / 0.16, 0.0, 1.0), 3.0)) * (1.0 - smoothstep(0.8, 1.25, t))
		node.scale = Vector3(one["size"], one["size"] * (0.6 + 0.4 * up), one["size"])
		node.position.y = -3.6 * float(one["size"]) * (1.0 - up)
	var dreams := attacking == "sleep" and part == "attack"
	if not dreams:
		if _has_double():
			_burst_double(false)
		if high < 0.0 and part not in ["wake", "end"]:
			high = minf(high + delta * 14.0, 0.0)
		if part == "stagger" or part == "open" or part == "turn":
			buried = false
	_dream = move_toward(_dream, 1.0 if dreams else 0.0, delta * (0.8 if dreams else 1.6))
	_veil.visible = _dream > 0.01
	if _veil.visible:
		(_veil.material as ShaderMaterial).set_shader_parameter("amount", _dream)
	if attacking not in ["spores", "waltz"] and part != "wake":
		_flare = move_toward(_flare, 0.0, delta * 1.2)


func _calm_down() -> void:
	for mark in court.marks.strips.duplicate():
		court.marks.forget(mark)


func pose_more(delta: float) -> void:
	var bare := weak_open and part != "end"
	_gown = lerpf(_gown, 1.0 if bare else 0.0, 1.0 - exp(-(7.0 if bare else 4.0) * delta))
	if part != "end":
		_crouch = lerpf(_crouch, (1.25 if part == "stagger" else 0.95) if bare else 0.0, 1.0 - exp(-5.0 * delta))
	var beat := 0.04 * sin(_clock * 6.0) * _gown
	body.shift["body"] = Vector3(0, -_crouch, 0)
	for bone: String in _axes:
		var much := 0.0
		if bone.begins_with("petal"):
			much = _gown * 0.88 + _flare * 0.55 + beat
		elif bone.begins_with("lap"):
			much = _gown * 0.55 + _flare * 0.35 + beat
		elif bone.ends_with("_1"):
			much = _gown * 0.9 + _flare * 0.85
		else:
			much = _gown * 0.35 + _flare * 0.30
		body.bend[bone] = Quaternion(_axes[bone], much).get_euler()
