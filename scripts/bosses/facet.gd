extends "res://scripts/bosses/boss.gd"
## Facet: a colossus of floating prisms around a core of light. In each phase it takes another shape: a guardian, a spider,
## a ring. Its core opens after it has spent its light in a beam.
## fist (1): two blows and a ring of light. split: a beam through a prism becomes several, which turn. mirrors: whoever
## stands behind a mirror sends the beam back; those that still stand at the end shine themselves. rain: crystals.
## copies (2): images of itself; the real one throws a shadow and glows. pounce (2): the spider leaps. wheel (3): the ring rolls.

const Things = preload("res://scripts/bosses/things.gd")
const Double = preload("res://scripts/bosses/double.gd")
const Target = preload("res://scripts/bosses/target.gd")
const Marks = preload("res://scripts/bosses/marks.gd")

const WHITE := Color("f4fbff")
const RAINBOW: Array[Color] = [Color("ff5a6e"), Color("ffb03a"), Color("fff06a"), Color("5cf08c"), Color("4fc8ff"), Color("8a6bff"), Color("ff6ae0")]
const PANE := 1.0 ## half as wide as a mirror

var mirrors: Array[Dictionary] = [] ## { at, target, pillar, node, age }
var copies: Array[Node3D] = []
var turning_beams := {} ## while a split beam turns: { at, count, angle, turn }

var _beams: Array[Dictionary] = [] # { node, left, length, wide }
var _aim := Vector2.ZERO
var _prism: Target
var _crystal: MeshInstance3D
var _from := Vector2.ZERO
var _to := Vector2.ZERO
var _run_time := 0.5
var _felt := 0.0
var _places: Array[Vector2] = []
var _angle := 0.0
var _rays: Array[Dictionary] = [] # announced: { from, to, left, who }
var _ground: Node3D # what glows on the floor under the core


func prepare() -> void:
	court.look("spike", Things.mesh("spike"), Things.look(), true)
	Court.ring_look("light", Color("6a7bff"), Color("ffffff"), 1.8)
	for i in 12:
		var node := Things.beam(WHITE)
		court.add_child(node)
		_beams.append({ "node": node, "left": 0.0, "length": 0.3, "wide": 1.0 })
	high = 0.0
	body.fade(1.0)
	pose("gather", 0.01)


# --- Coming and changing ---------------------------------------------------------

func entrance(t: float) -> void:
	body.fade(1.0 - smoothstep(0.5, 1.9, t))
	if t < 0.05 and _beams[0]["left"] <= 0.0:
		for i in 7: # light falls from above and becomes a body
			var at := spot + Vector2.from_angle(TAU * i / 7.0) * 2.2
			_shine(court.lift(at, 24.0), court.lift(at, 0.0), 1.1, 1.9, RAINBOW[i])
		court.puff("crystal", spot, 4.0)
		court.sound("boss_phase", spot, 0.0, 1.5)
	if t > 2.2 and t < 2.3:
		pose("roar", 0.5)


func turned(at: int) -> void:
	body.change(at - 1)
	body.ring_speed = 0.5
	court.puff("crystal", spot, 4.0, 3.0)
	court.circle(spot, 2.8, secs(0.9), 0.0, { "look": "", "done": func() -> void: court.wave(spot, 6.0, power("rain", 0.8), "light") })
	info["keep"] = [5.0, 8.5] if at == 2 else [5.5, 9.0]
	queue("copies" if at == 2 else "wheel")


func ending(t: float) -> void:
	body.ring_speed = 0.5 + t * 2.5


func place_zones() -> void:
	for zone in zones:
		zone["at"] = body.prism(zone["bone"]) if zone["bone"] != "body" else body.point("body")


# --- Light ------------------------------------------------------------------------

func _shine(from: Vector3, to: Vector3, wide: float, seconds: float, color := WHITE) -> void:
	var one := _beams[0]
	for other in _beams:
		if other["left"] <= 0.0:
			one = other
			break
	one.merge({ "left": seconds, "length": seconds, "wide": wide, "from": from, "to": to }, true)
	(one["node"].material_override as ShaderMaterial).set_shader_parameter("color", color)
	Things.lay(one["node"], from, to, wide, 1.0)


func _fade_beams(delta: float) -> void:
	for one in _beams:
		if one["left"] <= 0.0:
			continue
		one["left"] -= delta
		if one["left"] <= 0.0:
			one["node"].visible = false
			continue
		var t: float = one["left"] / one["length"]
		Things.lay(one["node"], one["from"], one["to"], float(one["wide"]) * (0.55 + 0.45 * t + 0.08 * sin(_clock * 60.0)), minf(t * 2.5, 1.0))


func _core_at() -> Vector3:
	return bone_at("body", Vector3(0, 0, -0.9))


## Announces a ray from a place to the end of the court through `aim`, and sends it. `who` = null: from itself.
func _ray(from: Vector2, aim: Vector2, seconds: float, share := 1.0, who: Node3D = null, color := WHITE) -> void:
	var way := (aim - from).normalized()
	var to := _far_edge(from, way, -1.0)
	court.strip(from + way * 1.0, to, 0.95, secs(seconds), 0.0, { "look": "", "done": _send.bind(from, to, power("", share), who, color) })


func _send(from: Vector2, to: Vector2, harm: float, who: Variant, color: Color) -> void:
	if typeof(who) == TYPE_OBJECT and not is_instance_valid(who): # a copy that broke while its line was shown
		return
	if who != null and not who in court.targets:
		return
	var start := court.lift(from, 2.0)
	if who == null and attacking != "":
		start = _core_at()
	elif who is Double:
		start = court.to_local(who.body.point("body", Vector3(0, 0, -0.9)))
	court.sound("boss_weak_hit", from, 3.0, 0.7)
	var mirror := _mirror_between(from, to) if who == null else {}
	if not mirror.is_empty(): # it comes back and hits its own core
		var at := court.lift(mirror["at"], 1.9)
		_shine(start, at, 1.5, 0.45)
		_shine(at, _core_at(), 1.7, 0.6, RAINBOW[2])
		court.strike_strip(from, mirror["at"] - (mirror["at"] - from).normalized() * 1.0, 0.85, harm)
		_break_mirror(mirror)
		court.puff("spark", spot, 2.0, 4.0)
		_player.shake(0.5)
		voice("hurt", 3.0)
		say("back")
		stagger = minf(stagger + 0.35, 0.98)
		if attacking == "mirrors":
			expose(5.2)
		return
	_shine(start, court.lift(to, 0.3), 1.5, 0.4, color)
	court.strike_strip(from, to, 0.95, harm, 3.4, "", 5.0)
	_player.shake(0.15)
	for i in 3:
		court.puff("spark", from.lerp(to, 0.3 + 0.25 * i), 0.5, 0.2)


func _far_edge(from: Vector2, way: Vector2, gap: float) -> Vector2:
	var r_ := court.radius - gap
	var b := from.dot(way)
	return from + way * maxf(-b + sqrt(maxf(b * b - from.length_squared() + r_ * r_, 0.0)), 1.0)


# --- Attacks -------------------------------------------------------------------------

func attack(id: String, t: float) -> bool:
	match id:
		"fist": return _fist(t)
		"split": return _split(t)
		"mirrors": return _mirrors(t)
		"rain": return _rain(t)
		"copies": return _copies(t)
		"pounce": return _pounce(t)
		"wheel": return _wheel(t)
	return true


func _fist(t: float) -> bool:
	for i in 2:
		var at := 1.45 * i
		var side := "r" if i == 0 else "l"
		if t >= at and t < at + 0.35:
			turn_to(court.here(), 220.0)
		if now(at):
			pose("raise_" + side, 0.7)
		if now(at + 0.35):
			_aim = court.here()
			walk(court.inside(_aim - (_aim - spot).normalized() * 4.4, 2.0), 6.5)
			court.circle(_aim, 3.0, secs(1.0), power(), { "look": "crystal", "shake": 0.6, "push": 7.0, "sound": "boss_break", "tall": 4.0, "done": func() -> void:
				if i == 1:
					court.wave(_aim, 6.5, power("", 0.6), "light") })
		if t > at + 0.35 and t < at + 1.2:
			turn_to(_aim, 220.0)
		if now(at + 1.18):
			pose("slam_" + side, 0.17, "strike")
	return t > 3.3


## A beam goes into a floating prism and leaves it as several, which turn slowly. Walk along between them, or break the prism.
func _split(t: float) -> bool:
	var count := 2 + phase
	var long := 3.4
	if now(0.0):
		if phase == 3:
			turn_to(court.here(), 9999.0)
		pose("aim" if phase < 3 else "flat", 0.8)
		say("split")
		_aim = court.inside(spot + (court.here() - spot).normalized() * clampf(court.here().distance_to(spot) * 0.55, 4.5, 7.0), 4.0)
		_angle = (court.here() - _aim).angle() + PI / count # he stands in the middle between two of them
		_crystal = Things.node("spike")
		_crystal.scale = Vector3.ONE * 0.1
		_prism = court.target_at(court.lift(_aim, 2.0), 0.85, 62.0 * power("fist") / float(info["attacks"]["fist"]["harm"]), _crystal)
		_prism.broken.connect(func(_by_player: bool) -> void: _break_prism())
		court.puff("spark", _aim, 1.0, 2.0)
	if t < 0.9:
		turn_to(_aim, 200.0)
	if _prism != null and is_instance_valid(_prism):
		_crystal.scale = Vector3.ONE * 1.25 * smoothstep(0.0, 0.5, t)
		_crystal.position.y = -1.2
		_crystal.rotation.y += 0.05
	elif t < 1.9 + long:
		stagger = minf(stagger + 0.2, 0.98)
		return true
	if now(0.4):
		for i in count:
			var way := Vector2.from_angle(_angle + TAU * i / count)
			court.strip(_aim + way * 0.6, _far_edge(_aim, way, -1.0), 0.8, secs(1.5), 0.0, { "look": "", "color": RAINBOW[i * 2 % 7] })
	if now(1.9):
		turning_beams = { "at": _aim, "count": count, "angle": _angle, "turn": (0.40 + 0.05 * phase) * (1.0 if randf() < 0.5 else -1.0) }
		court.sound("boss_weak", _aim, 4.0, 0.6)
	if not turning_beams.is_empty():
		_turn_beams()
	if t > 1.9 + long:
		_break_prism()
		return true
	return false


func _turn_beams() -> void:
	var delta := get_physics_process_delta_time()
	turning_beams["angle"] += float(turning_beams["turn"]) * delta * tempo * smoothstep(1.9, 2.4, _attack_time)
	var at: Vector2 = turning_beams["at"]
	var count: int = turning_beams["count"]
	var ends: Array[Vector2] = []
	var flicker := 0.9 + 0.1 * sin(_clock * 50.0)
	Things.lay(_beams[0]["node"], _core_at(), court.lift(at, 2.0), 1.3 * flicker, 1.0)
	_beams[0]["left"] = 0.0
	(_beams[0]["node"].material_override as ShaderMaterial).set_shader_parameter("color", WHITE)
	for i in count:
		var end := _far_edge(at, Vector2.from_angle(float(turning_beams["angle"]) + TAU * i / count), -1.0)
		ends.append(end)
		var one := _beams[i + 1]
		one["left"] = 0.0
		(one["node"].material_override as ShaderMaterial).set_shader_parameter("color", RAINBOW[i * 2 % 7])
		Things.lay(one["node"], court.lift(at, 1.9), court.lift(end, 0.25), 1.15 * flicker, 1.0)
	if each(0.25, 1.9, 9.0):
		court.puff("spark", at.lerp(ends[randi() % count], randf_range(0.3, 0.9)), 0.5, 0.2)
	court.strike(at, func(p: Vector2) -> bool: return ends.any(func(end: Vector2) -> bool: return Court.beside(p, at, end) < 0.62), power(), 3.4, "", 3.0)


func _break_prism() -> void:
	if not turning_beams.is_empty():
		for i in int(turning_beams["count"]) + 1:
			_beams[i]["node"].visible = false
	turning_beams = {}
	if _prism != null and is_instance_valid(_prism) and _prism in court.targets:
		court.puff("crystal", _aim, 1.0, 2.0)
		court.sound("boss_break", _aim, 0.0, 1.5)
		court.remove(_prism)
	_prism = null


# --- Mirrors

func _mirrors(t: float) -> bool:
	var rays := 3
	if now(0.0):
		pose("gather", 0.7)
		say("mirrors")
		var count := 3 if phase < 3 else 4
		var turn := randf() * TAU
		for i in count:
			_raise_mirror(court.inside(court.here() + Vector2.from_angle(turn + TAU * i / count) * randf_range(3.8, 5.5), 2.5))
	for i in rays:
		var at := 1.5 + 2.1 * i
		if t >= at - 0.4 and t < at + 0.55:
			turn_to(court.here(), 160.0)
		if now(at):
			pose("aim", 0.4)
		if now(at + 0.45):
			_ray(spot, court.here(), 1.25)
	var last := 1.5 + 2.1 * rays
	if now(last) and not mirrors.is_empty():
		pose("gather", 0.5)
		say("own")
		for i in mirrors.size():
			var from: Vector2 = mirrors[i]["at"]
			if from.distance_to(court.here()) > 1.2:
				_ray(from, court.here(), 1.3 + 0.35 * i, 0.8, mirrors[i]["target"], RAINBOW[i * 2 % 7])
	if t > last + 1.4 + 0.35 * mirrors.size():
		for mirror: Dictionary in mirrors.duplicate():
			_break_mirror(mirror)
		return true
	return false


func _raise_mirror(at: Vector2) -> void:
	if at.distance_to(spot) < 4.0:
		at = court.inside(spot + (at - spot).normalized() * 4.4, 2.0)
	for other in mirrors:
		if other["at"].distance_to(at) < 2.6:
			return
	var node := Things.node("mirror")
	node.rotation.y = yaw_to(spot - at)
	node.position.y = -3.6
	var pillar := court.pillar(at, 0.75, 3.2, node)
	var target := court.target_at(court.lift(at, 1.7), 1.05, 70.0 * power("fist") / float(info["attacks"]["fist"]["harm"]))
	var one := { "at": at, "target": target, "pillar": pillar, "node": node, "age": 0.0 }
	target.broken.connect(func(_by_player: bool) -> void:
		stagger = minf(stagger + 0.10, 0.98)
		_break_mirror(one))
	mirrors.append(one)
	court.puff("crystal", at, 1.0)


func _step_mirrors(delta: float) -> void:
	for one: Dictionary in mirrors.duplicate():
		if not is_instance_valid(one["target"]) or not one["target"] in court.targets or part not in ["attack", "rest"] or attacking != "mirrors":
			_break_mirror(one)
			continue
		one["age"] += delta
		var node: Node3D = one["node"]
		node.position.y = lerpf(-3.6, 0.0, 1.0 - pow(1.0 - clampf(one["age"] / 0.6, 0.0, 1.0), 3.0))
		node.rotation.y = lerp_angle(node.rotation.y, yaw_to(spot - (one["at"] as Vector2)), 1.0 - exp(-5.0 * delta))


func _break_mirror(one: Dictionary) -> void:
	if not one in mirrors:
		return
	mirrors.erase(one)
	court.fell(one["pillar"], "crystal")
	if is_instance_valid(one["target"]):
		court.remove(one["target"])


func _mirror_between(from: Vector2, to: Vector2) -> Dictionary:
	var best := {}
	var least := INF
	for one in mirrors:
		var at: Vector2 = one["at"]
		if one["age"] > 0.5 and Court.beside(at, from, to) < PANE + 0.35 and at.distance_to(from) < least and at.distance_to(from) > 1.5:
			least = at.distance_to(from)
			best = one
	return best


func _rain(t: float) -> bool:
	var count := 12 + 5 * phase
	var beat := 0.19
	if now(0.0):
		pose("gather" if phase < 3 else "flat", 0.8)
		court.sound("boss_weak", spot, 0.0, 1.6)
	turn_to(court.here(), 30.0)
	if each(beat, 0.5, 0.5 + beat * count):
		var mine := int(_attack_time / beat) % 3 == 0
		var at := court.inside(court.here() + (Vector2.ZERO if mine else Vector2.from_angle(randf() * TAU) * randf_range(2.6, 8.0)), 0.8)
		court.fall("spike", at, secs(1.15), 1.55, power(), { "look": "crystal", "size": 1.15, "spin": 0.0, "shake": 0.12 })
	return t > 0.5 + beat * count + 1.2


# --- Copies

func _copies(t: float) -> bool:
	var count := 3
	if now(0.0):
		pose("gather", 0.8)
		say("copies")
		_felt = 0.0
	if now(0.9):
		buried = true
		for i in count - 1:
			var one := Double.add(court, self, maxf(r.full * 0.016, 60.0), false)
			one.body.change(body.shape, true)
			one.body.be_image()
			one.body.glow = 0.12
			one.body.light("weak", 0.10)
			one.stands = spot
			one.yaw = yaw
			one.buried = true
			one.broken.connect(func(_by_player: bool) -> void: _shatter(one, true))
			copies.append(one)
		_deal(true)
		court.sound("boss_phase", spot, 0.0, 1.6)
		court.puff("spark", spot, 3.0, 3.0)
	if t > 0.9 and t < 2.3:
		_glide(smoothstep(0.9, 1.7, t))
	if now(2.3):
		buried = false
		for one in copies:
			one.buried = false
	for i in 2:
		var at := 2.5 + 2.9 * i
		if t > at and t < at + 1.0:
			_glide(1.0)
		if now(at):
			_all_pose("aim", 0.6)
			var all: Array = [null]
			all.append_array(copies)
			all.shuffle()
			for k in all.size():
				var image: WeakRef = weakref(all[k]) if all[k] else null # it may be broken before its turn comes
				court.later(secs(0.35 * k + 0.1), func() -> void:
					var who: Node3D = image.get_ref() if image else null
					if attacking == "copies" and (image == null or who != null and who in court.targets):
						_ray(spot if who == null else who.stands, court.here(), 1.25, 1.0, who, WHITE if who == null else RAINBOW[4]))
	if now(8.4):
		_all_pose("gather", 0.4)
	if t > 8.9:
		_drop_copies(false)
		return true
	return false


## Places for all of them around the player.
func _deal(first: bool) -> void:
	var middle := court.here() * 0.5
	var turn := randf() * TAU
	_places.clear()
	for i in copies.size() + 1:
		_places.append(court.inside(middle + Vector2.from_angle(turn + TAU * i / (copies.size() + 1)) * 9.0, 3.0))
	if first:
		_from = spot


func _glide(t: float) -> void:
	spot = _from.lerp(_places[0], t)
	turn_to(court.here(), 300.0)
	for i in copies.size():
		copies[i].stands = _from.lerp(_places[i + 1], t)
		copies[i].yaw = rotate_toward(copies[i].yaw, yaw_to(court.here() - copies[i].stands), 5.0 * get_physics_process_delta_time())


func _all_pose(key: String, seconds: float) -> void:
	pose(key, seconds)
	for one in copies:
		one.body.pose(key, secs(seconds))


func _shatter(one: Node3D, angry: bool) -> void:
	if not one in copies:
		return
	copies.erase(one)
	var at: Vector2 = one.stands
	for i in 3:
		court.puff("crystal", at + Vector2.from_angle(TAU * i / 3.0), 1.0, 1.0 + 1.8 * i)
	court.sound("boss_break", at, 2.0, 1.4)
	court.remove(one)
	if angry:
		court.circle(at, 3.4, secs(1.0), power("rain"), { "look": "crystal" })


func _drop_copies(angry: bool) -> void:
	for one: Variant in copies.duplicate():
		if is_instance_valid(one): # the court may have been cleared between two phases
			_shatter(one, angry)
	copies.clear()


func blow_felt(_zone: Dictionary, amount: float) -> void:
	if attacking != "copies" or buried:
		return
	_felt += amount
	if _felt > r.full * 0.012:
		_drop_copies(false)
		voice("hurt", 3.0)
		say("found")
		court.marks.clear()
		expose(5.6)


# --- The spider leaps, the ring rolls

func _pounce(t: float) -> bool:
	var times := 3
	for i in times:
		var at := 2.15 * i
		if t >= at and t < at + 0.5:
			turn_to(court.here(), 240.0)
		if now(at):
			pose("low", 0.5)
		if now(at + 0.45):
			_from = spot
			_to = court.inside(court.here(), 3.0)
			court.circle(_to, 4.1, secs(1.25), power(), { "look": "stone", "shake": 0.7, "push": 9.0, "tall": 3.6, "sound": "boss_break", "done": func() -> void: court.wave(_to, 6.2, power("", 0.6), "light") })
		if now(at + 0.95):
			pose("roar", 0.2)
			court.sound("swing", spot, 4.0, 0.6)
		if t > at + 0.95 and t < at + 1.75:
			var way := clampf((t - at - 0.95) / 0.75, 0.0, 1.0)
			spot = _from.lerp(_to, way)
			high = sin(way * PI) * 6.0
			body.flight = sin(way * PI)
		if now(at + 1.7):
			spot = _to
			high = 0.0
			body.flight = 0.0
			pose("low", 0.12, "heavy")
	return t > 2.15 * times


func _wheel(t: float) -> bool:
	var times := 4
	if now(0.0):
		pose("wheel", 0.8)
		say("wheel")
	for i in times:
		var at := 0.6 + 2.0 * i
		if now(at):
			_from = spot
			_to = _far_edge(spot, (court.here() - spot).normalized(), 3.6)
			_run_time = clampf(_from.distance_to(_to) / 18.0, 0.35, 0.95)
			court.strip(_from, _to + (_to - _from).normalized() * 2.5, 1.9, secs(1.0), 0.0, { "look": "" })
		if t >= at and t < at + 1.0:
			yaw = rotate_toward(yaw, yaw_to(_to - _from), 7.0 * get_physics_process_delta_time())
			body.roll += get_physics_process_delta_time() * 9.0 * smoothstep(at + 0.2, at + 1.0, t) # it spins up on the spot
		if t >= at + 1.0 and t < at + 1.0 + _run_time + 0.03:
			var before := spot
			spot = _from.lerp(_to, clampf((t - at - 1.0) / _run_time, 0.0, 1.0))
			body.roll += spot.distance_to(before) / 3.6
			court.strike_circle(spot, 2.1, power(), 5.0, "", 12.0)
			if each(0.1, at + 1.0, at + 1.0 + _run_time):
				court.puff("spark", spot, 1.0, 0.2)
		if now(at + 1.0 + _run_time):
			court.puff("crystal", spot, 2.5)
			court.sound("boss_break", spot, 1.0, 0.8)
			_player.shake(0.35)
			for k in 3: # splinters fly off
				court.hurl("spike", court.lift(spot, 3.0), court.inside(court.here() + Vector2.from_angle(TAU * k / 3.0) * randf_range(0.5, 3.0), 1.0), secs(1.1), 1.5, power("rain"), { "look": "crystal", "arc": 5.0 })
	return t > 0.6 + 2.0 * times + 0.2


# --- Every step ---------------------------------------------------------------------------

func think(delta: float, night: float) -> void:
	super(delta, night)
	if court == null or not is_inside_tree():
		return
	_fade_beams(delta)
	_step_mirrors(delta)
	if attacking != "split" and (_prism != null or not turning_beams.is_empty()):
		_break_prism()
	if attacking != "copies" and not copies.is_empty():
		_drop_copies(false)
	if attacking != "copies" and part in ["open", "stagger", "turn", "rest"]:
		buried = false
	if attacking != "pounce":
		high = move_toward(high, 0.0, delta * 16.0)
		body.flight = 0.0
	if attacking != "wheel":
		body.roll = lerp_angle(body.roll, 0.0, 1.0 - exp(-3.0 * delta))


func pose_more(_delta: float) -> void:
	pass
