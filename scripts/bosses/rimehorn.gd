extends "res://scripts/bosses/boss.gd"
## Rimehorn, Warden of the Long Winter. Pillars of ice stand in its court: it runs its antlers into them when one steps
## aside, and they give shelter from its breath. Weak point: the amber heart behind the ice of its chest.
## From the second phase on it calls a shield of frost: three crystals on the floor feed it until they are broken.

const Pieces = preload("res://scripts/bosses/pieces.gd")
const ICE := Color("4f9fd8", 0.10)
const SNOW := Color("effbff", 0.35)
const PILLARS := 5

var shield := 0.0 ## what is left of the frost shield
var _shield_full := 1.0
var _shards: Array[MeshInstance3D] = [] # that circle around it
var _feeds: Array[Node3D] = [] # crystals of the shield
var _feed_beat := 0.0
var _aim := Vector2.UP
var _end := Vector2.ZERO
var _wall: Dictionary = {}
var _runs := 0
var _struck := false
var _risen: Array[Dictionary] = [] # ice that comes up and goes: { node, left, length, size }
var _row_lines: Array[PackedVector2Array] = []


func prepare() -> void:
	court.look("icicle", Pieces.shard(2.6, 0.34, SNOW, ICE, 0, true), Pieces.material(), true)
	court.look("spike", Pieces.shard(2.2, 0.30, ICE, SNOW, 3), Pieces.material(), true)
	for i in 8:
		var node := MeshInstance3D.new()
		node.mesh = Pieces.shard(1.7, 0.30, ICE, SNOW, 0, true)
		node.visible = false
		add_child(node)
		_shards.append(node)
	body.show_part("stump", false)
	body.show_part("cracks2", false)
	body.show_part("cracks3", false)
	spot = Vector2(0, -court.radius * 0.5)


# --- The court ---------------------------------------------------------------------

func _new_pillars(count: int, seconds: float) -> void:
	var turn := randf() * TAU
	for i in PILLARS:
		if court.pillars.size() >= count:
			return
		var at := Vector2.from_angle(turn + TAU * i / PILLARS) * court.radius * 0.58
		if at.distance_to(spot) < 4.5 or court.pillars.any(func(one: Dictionary) -> bool: return one["at"].distance_to(at) < 5.0):
			continue
		if seconds > 0.0:
			court.circle(at, 1.9, seconds, power("spikes"), { "look": "ice", "push": 6.0, "sound": "boss_ice", "done": func() -> void: _pillar(at) })
		else:
			_pillar(at)


func _pillar(at: Vector2) -> void:
	var node := MeshInstance3D.new()
	node.mesh = Pieces.shard(6.2, 1.25, ICE, SNOW, 5)
	node.rotation.y = randf() * TAU
	court.pillar(at, 1.25, 4.6, node)
	node.position.y = -5.5
	var tween := node.create_tween()
	tween.tween_property(node, "position:y", -0.3, 0.35).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	court.puff("ice", at, 2.0)


## A row of ice that bursts out of the floor.
func _ice_row(from: Vector2, to: Vector2) -> void:
	var long := from.distance_to(to)
	var count := int(long / 1.25)
	for i in count:
		var at := from.lerp(to, (i + 0.5) / count) + Vector2.from_angle(randf() * TAU) * 0.2
		if at.length() > court.radius:
			break
		var node: MeshInstance3D = court.take("spike")
		node.position = court.lift(at, -2.4)
		node.basis = Basis.from_euler(Vector3(randf_range(-0.25, 0.25), randf() * TAU, randf_range(-0.25, 0.25)))
		node.visible = true
		_risen.append({ "node": node, "left": 1.5, "length": 1.5, "size": randf_range(0.8, 1.25), "at": at })
	court.puff("ice", from.lerp(to, 0.35), 1.0)
	court.puff("ice", from.lerp(to, 0.75), 1.0)


# --- Entrance, phases --------------------------------------------------------------------

func entrance(t: float) -> void:
	var delta := get_physics_process_delta_time()
	if part_time < delta * 1.5:
		spot = Vector2(0, -court.radius + 2.0)
		_snap()
		pose("low", 0.1)
		court.sound("boss_wind", spot)
	turn_to(court.here(), 90.0)
	if t < 1.4:
		walk(Vector2(0, -court.radius * 0.45), 6.5)
	elif t < 1.4 + delta:
		stand()
		pose("rear", 0.7)
	elif t > 2.2 and t < 2.2 + delta:
		pose("stomp", 0.14, "strike")
	elif t > 2.34 and t < 2.34 + delta:
		_player.shake(0.8)
		court.sound("boss_slam", spot)
		court.wave(spot, 14.0, 0.0, "ice", { "tall": -9.0 })
		court.puff("ice", spot + ahead2() * 2.5, 3.0)
		_new_pillars(PILLARS, 0.0)
	elif t > 2.7 and t < 2.7 + delta:
		pose("roar", 0.4)
		court.sound("boss_roar", spot)
		voice("angry", 3.0)
	elif t > 3.7 and t < 3.7 + delta:
		pose("", 0.4)


func turned(now_: int) -> void:
	court.wave(spot, 9.5, power("stomp", 0.7), "ice")
	court.puff("ice", spot, 3.0)
	if now_ == 2:
		body.show_part("cracks2", true)
		queue("shield")
	else:
		body.show_part("cracks3", true)
		body.show_part("horn", false)
		body.show_part("stump", true)
		var at := bone_at("head", Vector3(2.4, 2.6, 0.4))
		for i in 5:
			court.puff("ice", Vector2(at.x, at.z) + Vector2.from_angle(i * 1.3) * 0.8, 1.0, at.y - 0.5 * i)
		court.sound("boss_shatter", spot, 4.0)
		_drop_shield(false)
		queue("winter")


func opened() -> void:
	body.show_part("shield", false)
	var at := bone_at("chest", Vector3(0, -0.7, -1.7))
	court.puff("ice", Vector2(at.x, at.z), 0.8, at.y)


func closed() -> void:
	body.show_part("shield", true)


func roam(delta: float) -> void:
	super(delta)
	if _clock > 12.0 and court.pillars.size() < 2 and part_time < delta * 1.5:
		queue("winter")


func ending(t: float) -> void:
	if t > 0.1 and t < 0.2:
		for one: Dictionary in court.pillars.duplicate():
			court.fell(one, "ice")


# --- The frost shield --------------------------------------------------------------------------

func _raise_shield() -> void:
	_shield_full = r.full * 0.075
	shield = _shield_full
	say("shield")
	court.sound("boss_shield", spot)
	var turn := randf() * TAU
	for i in 3:
		var at := court.inside(Vector2.from_angle(turn + TAU * i / 3.0) * court.radius * 0.72, 2.0)
		var node := MeshInstance3D.new()
		node.mesh = Pieces.shard(2.0, 0.42, Color("ff9a3c", 0.7), Color("ffe0a0", 0.9), 4)
		node.position.y = -0.9
		var feed: Node3D = court.target_at(court.lift(at, 0.9), 0.95, 55.0 + 9.0 * r.level, node)
		feed.broken.connect(func(_by: bool) -> void: _feed_broken(feed))
		_feeds.append(feed)
		court.puff("ice", at, 1.0)


func _feed_broken(feed: Node3D) -> void:
	if not feed in _feeds:
		return
	_feeds.erase(feed)
	var at := Vector2(feed.spot.x, feed.spot.z)
	court.puff("spark", at, 1.0, 1.0)
	court.sound("boss_break", at)
	court.remove(feed)
	if _feeds.is_empty() and shield > 0.0:
		_drop_shield(true)


## `falls`: it was broken, and now it stands there without breath.
func _drop_shield(falls: bool) -> void:
	for feed in _feeds.duplicate():
		court.remove(feed)
	_feeds.clear()
	if shield <= 0.0:
		return
	shield = 0.0
	court.sound("boss_shatter", spot, 3.0)
	for i in 6:
		court.puff("ice", spot + Vector2.from_angle(i) * 2.6, 0.6, 1.0 + i * 0.5)
	if falls and part in ["rest", "attack"]:
		court.marks.clear()
		say("broken", true)
		voice("hurt", 2.0)
		expose(4.6)


func soften(_zone: Dictionary, amount: float, mine: bool) -> float:
	if shield <= 0.0:
		return amount
	shield -= amount * (1.0 if mine else 0.3)
	court.sound("boss_shield_hit", spot, -4.0)
	if shield <= 0.0:
		shield = 0.01
		_drop_shield(true)
	return amount * 0.15


func give_up() -> void:
	_feeds.clear()
	super()


# --- Attacks ------------------------------------------------------------------------------------

func attack(id: String, t: float) -> bool:
	match id:
		"charge": return _charge()
		"stomp": return _stomp()
		"spikes": return _spikes(t)
		"breath": return _breath(t)
		"icicles": return _icicles(t)
		"shield": return _call_shield(t)
		"winter": return _winter(t)
	return true


func _charge() -> bool:
	var delta := get_physics_process_delta_time() * tempo
	match stage:
		0: # turns to the player
			if then(0.0):
				_runs = 0
				pose("low", 0.6)
				court.sound("boss_snort", spot)
				voice("idle", 2.0)
			if turn_to(court.here(), 260.0) and since() > 0.35 or since() > 1.4:
				step()
		1:
			if then(0.0):
				_aim = ahead2()
				_wall = {}
				var far := _to_edge(spot, _aim) - 2.4
				for one: Dictionary in court.pillars:
					var way: Vector2 = one["at"] - spot
					var along := way.dot(_aim)
					if along > 0.0 and absf(way.cross(_aim)) < 2.2 and along - 2.6 < far:
						far = along - 2.6
						_wall = one
				far = maxf(far, 2.0)
				_end = spot + _aim * far
				_struck = false
				var run := far / (16.0 + phase)
				court.strip(spot, _end + _aim * 2.4, 2.0, secs(1.2 + run), 0.0, { "look": "", "harmless": true })
				if _runs == 0:
					say("charge")
			if each(0.4, 0.1, 1.0): # paws the ground
				court.puff("dust", spot + ahead2() * 1.4, 0.8)
				court.sound("boss_step", spot)
			body.shift["body"] = Vector3(0, 0, 0.5 * clampf(since(), 0.0, 1.0))
			if since() > 1.2:
				body.shift.erase("body")
				pose("run", 0.15)
				court.sound("boss_roar", spot, -4.0)
				step()
		2:
			spot = spot.move_toward(_end, (16.0 + phase) * delta)
			if each(0.14, 0.0, 9.0):
				court.puff("ice" if randf() < 0.4 else "dust", spot, 0.6)
				_player.shake(0.16)
			if not _struck and court.strike_strip(spot, spot + _aim * 2.6, 1.7, power(), 3.4, "", 15.0):
				_struck = true
			if spot.distance_to(_end) < 0.05:
				_runs += 1
				_player.shake(0.8)
				if not _wall.is_empty() and _wall in court.pillars:
					court.fell(_wall, "ice")
					court.sound("boss_shatter", spot, 3.0)
					say("crash")
					_crash(5.2)
					return false
				if _struck or _runs < phase and _runs < 2:
					if _runs < phase and not _struck:
						pose("low", 0.4)
						step(3)
					else:
						return true
				else: # into the wall of the court
					court.puff("stone", spot + _aim * 2.4, 1.5, 1.5)
					court.sound("boss_slam", spot, 2.0)
					_crash(3.4)
					return false
		3:
			if turn_to(court.here(), 230.0) or since() > 1.3:
				step(1)
	return false


## It ran into something: dazed, its heart bare.
func _crash(seconds: float) -> void:
	expose(seconds)
	pose("stagger", 0.3, "heavy")
	voice("hurt", 2.0)


func _to_edge(from: Vector2, way: Vector2) -> float:
	var b := from.dot(way)
	return -b + sqrt(maxf(b * b - from.length_squared() + court.radius * court.radius, 0.0))


func _stomp() -> bool:
	turn_to(court.here(), 70.0 if since() < 0.5 else 0.0)
	if then(0.0):
		pose("rear", 1.05)
		voice("idle", 2.0)
	if then(0.45):
		court.circle(spot + ahead2() * 2.2, 4.8, secs(0.95), power("stomp", 1.15), { "look": "ice", "shake": 0.8, "push": 9.0, "sound": "boss_slam" })
	if then(1.26):
		pose("stomp", 0.14, "strike")
	for i in phase:
		var at := 1.4 + i * 0.9
		if then(at):
			court.wave(spot + ahead2() * 2.0, 10.4, power(), "ice", { "does": "root" })
			if i > 0:
				court.sound("boss_slam", spot, -2.0)
				_player.shake(0.4)
		if i < phase - 1 and then(at + 0.3):
			pose("rear", 0.4)
		if i < phase - 1 and then(at + 0.76):
			pose("stomp", 0.14, "strike")
	return since() > 2.0 + (phase - 1) * 0.9


## Rows of ice run from its antlers over the floor.
func _spikes(t: float) -> bool:
	if t < 0.5:
		turn_to(court.here(), 200.0)
	if now(0.0):
		pose("low", 0.5)
		_row_lines.clear()
	if now(0.55):
		var count := 1 + phase * 2
		_aim = ahead2()
		for i in count:
			var way := _aim.rotated((i - (count - 1) * 0.5) * deg_to_rad(21.0 - phase))
			var from := spot + way * 2.6
			var to := court.inside(spot + way * 19.0, 0.6)
			var wait := 0.95 + 0.10 * absf(i - (count - 1) * 0.5)
			court.strip(from, to, 1.0, secs(wait), power(), { "look": "", "push": 6.0, "shake": 0.25, "sound": "boss_ice", "done": func() -> void: _ice_row(from, to) })
	if now(1.35):
		pose("toss", 0.18, "strike")
	if phase == 3 and now(2.1): # and once more between the first
		_aim = (court.here() - spot).normalized()
		for i in 4:
			var way := _aim.rotated((i - 1.5) * deg_to_rad(20.0))
			var from := spot + way * 2.6
			var to := court.inside(spot + way * 19.0, 0.6)
			court.strip(from, to, 1.0, secs(0.95), power(), { "look": "", "push": 6.0, "sound": "boss_ice", "done": func() -> void: _ice_row(from, to) })
	return t > (3.4 if phase == 3 else 2.3)


## A cone of cold. Whoever stands behind a pillar is safe.
func _breath(t: float) -> bool:
	if t < 0.4:
		turn_to(court.here(), 240.0)
	if now(0.0):
		pose("inhale", 1.2)
		court.sound("boss_wind", spot)
		say("breath")
	if now(0.4):
		_aim = ahead2()
		court.fan(spot + _aim * 2.4, _aim, 30.0, 17.0, secs(1.35), power(), { "cover": true, "look": "", "does": "root", "push": 5.0, "sound": "boss_breath" })
		court.marks.fan(spot + _aim * 2.4, _aim, deg_to_rad(30.0), 17.0, secs(3.0), Color("7fd0ff"))
	if now(1.6):
		pose("blow", 0.2)
	if each(0.45, 2.1, 3.2):
		var from := spot + _aim * 2.4
		court.strike(from, func(p: Vector2) -> bool: return court.in_fan(p, from, _aim, deg_to_rad(30.0), 17.0) and not court.covered(from, p), power("breath", 0.55), 4.0, "root")
	if t > 1.65 and t < 3.35:
		var mouth := bone_at("jaw", Vector3(0, -0.2, -1.2))
		for i in 2:
			var way := _aim.rotated(randf_range(-0.5, 0.5))
			var from := spot + _aim * 2.4
			var reach := 17.0
			for one: Dictionary in court.pillars: # it breaks at the pillars
				if court.beside(one["at"], from, from + way * reach) < one["wide"]:
					reach = minf(reach, from.distance_to(one["at"]))
			court.stream(Vector2(mouth.x, mouth.z), from + way * reach, 0.45, 2.0, 0.3, "frost")
	return t > 3.7


func _icicles(t: float) -> bool:
	if now(0.0):
		pose("roar", 0.6)
		voice("angry", 2.0)
		court.sound("boss_roar", spot, -3.0)
	var beat := 0.34 - 0.05 * phase
	if each(beat, 0.5, 2.2 + 0.5 * phase):
		var at := court.here()
		if randf() < 0.6:
			at += Vector2.from_angle(randf() * TAU) * randf_range(2.0, 6.5)
		court.fall("icicle", court.inside(at, 0.8), secs(1.25), 1.75, power(), { "look": "ice", "shake": 0.2, "sound": "boss_shatter" })
	if now(1.4):
		pose("", 0.6)
	return t > 3.2 + 0.4 * phase


func _call_shield(t: float) -> bool:
	if now(0.0):
		if shield > 0.0:
			return true
		pose("roar", 0.8)
		court.sound("boss_wind", spot)
	if now(1.0):
		_raise_shield()
	return t > 1.8


## New pillars, where the old ones were broken.
func _winter(t: float) -> bool:
	if now(0.0):
		pose("rear", 0.8)
	if now(0.8):
		pose("stomp", 0.14, "strike")
	if now(0.94):
		court.sound("boss_slam", spot)
		_player.shake(0.5)
		_new_pillars(PILLARS, secs(1.4))
	return t > 2.6


# --- Every frame -----------------------------------------------------------------------------------

func pose_more(delta: float) -> void:
	if attacking != "charge":
		body.shift.erase("body")
	var beat := pow(maxf(sin(_clock * (2.2 + phase)), 0.0), 6.0)
	body.light("eyes", 1.0 + 0.8 * phase + beat * 0.5)
	body.light("cracks2", 1.4 + beat * 1.6)
	body.light("cracks3", 2.0 + beat * 2.0)
	body.light("stump", 2.2 + beat)
	for i in _shards.size():
		var node := _shards[i]
		node.visible = shield > 0.0
		if node.visible:
			var turn := _clock * 1.5 + TAU * i / _shards.size()
			var near := clampf(shield / _shield_full, 0.0, 1.0)
			node.position = Vector3(cos(turn) * 3.3, 2.6 + 0.9 * sin(turn * 2.0 + i), sin(turn) * 3.6)
			node.rotation = Vector3(0.25, -turn, 0.5 + 0.2 * sin(_clock * 2.0 + i))
			node.scale = Vector3.ONE * (0.75 + 0.55 * near)
	if shield > 0.0:
		_feed_beat -= delta
		if _feed_beat <= 0.0: # light runs from the crystals to it, and it heals a little
			_feed_beat = 0.5
			for feed in _feeds:
				court.stream(Vector2(feed.spot.x, feed.spot.z), spot, 0.6, 1.0, 2.8, "ember")
			if r.health < r.full * PHASES[phase - 1] and not _feeds.is_empty():
				r.health = minf(r.health + r.full * 0.0006 * _feeds.size(), r.full * PHASES[phase - 1])
				changed.emit()
	for one: Dictionary in _risen.duplicate():
		one["left"] -= delta
		var node: MeshInstance3D = one["node"]
		var gone: float = one["length"] - one["left"]
		var up := minf(gone / 0.09, 1.0) * clampf(one["left"] / 0.4, 0.0, 1.0)
		node.position.y = lerpf(-2.6, -0.1, up)
		node.scale = Vector3.ONE * float(one["size"])
		if one["left"] <= 0.0:
			_risen.erase(one)
			court.give("spike", node)
