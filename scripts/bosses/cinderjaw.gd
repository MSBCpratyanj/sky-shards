extends "res://scripts/bosses/boss.gd"
## Cinderjaw, the Walking Forge. Four plates of basalt take most of a blow until they break off, one after the other. When it
## has fought for a while it overheats: steam bursts out of it, the doors of the furnace in its chest open, and the fire
## in there is its weak point.

const Pieces = preload("res://scripts/bosses/pieces.gd")
const ROCK := Color(0.23, 0.18, 0.19, 0.0)
const FIRE := Color("ff7a1e", 0.95)
const PLATES := { "plate1": "leg1_l_a", "plate2": "leg1_r_a", "plate3": "shell_l", "plate4": "shell_r" }

var plates := {} ## those that it still has -> what they can take
var heat := 0.0 ## 0..1, full: it has to vent
var _plate_full := 1.0
var _aim := Vector2.UP
var _doors := 0.0
var _count := 0
var _from := Vector2.ZERO
var _to := Vector2.ZERO
var _smoke := 0.0
var _hand := 1.0
var _bits: Array[Dictionary] = [] # plates that fly off: { node, speed, left }


func prepare() -> void:
	court.look("lava", Pieces.boulder(0.62, ROCK, FIRE), Pieces.material(), true)
	for id: String in PLATES:
		plates[id] = r.full * 0.045
	_plate_full = r.full * 0.045
	body.show_part("cracks2", false)
	body.show_part("cracks3", false)
	spot = Vector2(0, -court.radius * 0.45)


# --- Entrance, phases ------------------------------------------------------------------

func entrance(t: float) -> void:
	var delta := get_physics_process_delta_time()
	if part_time < delta * 1.5: # falls out of the dark above
		high = 26.0
		_snap()
		pose("leap", 0.05)
		court.sound("boss_wind", spot)
	var land := 0.85
	if t < land:
		high = 26.0 * (1.0 - pow(t / land, 2.0))
	elif t < land + delta:
		high = 0.0
		pose("smash", 0.1, "strike")
		court.sound("boss_slam", spot, 3.0)
		_player.shake(1.0)
		court.wave(spot, 15.0, 0.0, "fire", { "tall": -9.0 })
		court.puff("fire", spot, 3.5)
		court.puff("stone", spot, 3.5)
	elif t > 1.6 and t < 1.6 + delta:
		pose("tall", 0.8)
	elif t > 2.4 and t < 2.4 + delta:
		pose("roar", 0.3)
		court.sound("boss_roar", spot)
		voice("angry", 3.0)
	elif t > 3.5 and t < 3.5 + delta:
		pose("", 0.5)
	if t > 2.4 and t < 3.4: # beats its chest
		if fposmod(t, 0.24) < delta:
			_hand = -_hand
			pose("beat_l" if _hand < 0.0 else "beat_r", 0.11)
			court.sound("boss_step", spot, 2.0)
			_player.shake(0.3)
	turn_to(court.here(), 120.0)


func turned(now_: int) -> void:
	court.wave(spot, 9.5, power("slam", 0.6), "fire")
	court.puff("fire", spot, 4.0)
	body.show_part("cracks%d" % now_, true)
	var keep := 2 if now_ == 2 else 0
	while plates.size() > keep:
		_break_plate(plates.keys()[0])
	heat = maxf(heat, 0.6)


func opened() -> void:
	court.sound("boss_vent", spot)
	heat = 0.0


func roam(delta: float) -> void:
	super(delta)
	if heat >= 1.0 and not "overheat" in _queue:
		queue("overheat")


func ending(t: float) -> void:
	_doors = lerpf(_doors, 1.0, 0.1)
	if fposmod(t, 0.4) < get_physics_process_delta_time():
		court.puff("fire", spot + Vector2.from_angle(t * 9.0) * 1.6, 1.0, 1.0 + t)


# --- Plates ------------------------------------------------------------------------------

func place_zones() -> void:
	super()
	for zone in zones: # a plate that broke off covers nothing any more
		if zone["part"].begins_with("plate"):
			zone["solid"] = false


func soften(zone: Dictionary, amount: float, mine: bool) -> float:
	var part_: String = zone.get("part", "")
	if zone.get("weak", false) and weak_open:
		return amount
	if plates.has(part_):
		plates[part_] -= amount * (1.0 if mine else 0.3)
		court.sound("boss_shield_hit", spot, -5.0, 0.7)
		if plates[part_] <= 0.0:
			_break_plate(part_)
		return amount * 0.35
	return amount * (1.0 - 0.11 * plates.size())


func _break_plate(id: String) -> void:
	if not plates.has(id):
		return
	plates.erase(id)
	body.show_part(id, false)
	var at := middle()
	for zone in zones:
		if zone["part"] == id:
			at = zone["at"]
	var here := court.to_local(at)
	court.puff("stone", Vector2(here.x, here.z), 1.0, here.y)
	court.puff("fire", Vector2(here.x, here.z), 1.0, here.y)
	court.sound("boss_shatter", spot, 2.0, 0.7)
	_player.shake(0.4)
	for i in 4:
		var node: MeshInstance3D = court.take("lava")
		node.position = here
		node.scale = Vector3.ONE * randf_range(0.5, 0.95)
		node.visible = true
		var out := Vector2(here.x, here.z) - spot
		out = out.normalized().rotated(randf_range(-0.8, 0.8)) * randf_range(3.0, 7.0)
		_bits.append({ "node": node, "speed": Vector3(out.x, randf_range(4.0, 8.0), out.y), "left": 2.6 })
	heat += 0.2
	if part != "turn":
		say("plate", true)


# --- Attacks -------------------------------------------------------------------------------

func attack(id: String, t: float) -> bool:
	match id:
		"slam": return _slam()
		"swipe": return _swipe()
		"lava": return _lava(t)
		"leap": return _leap(t)
		"vents": return _vents(t)
		"overheat": return _overheat(t)
	return true


func _end_attack() -> void:
	if attacking != "overheat":
		heat += 0.20 + 0.03 * phase
	super()


## Both fists: a circle before it, and fire runs outwards.
func _slam() -> bool:
	match stage:
		0:
			if then(0.0):
				_count = 0
			step()
		1:
			var warn := 1.25 if _count == 0 else 0.95
			if since() < warn - 0.6:
				turn_to(court.here(), 170.0)
			if then(0.0):
				pose("tall", warn * 0.75)
				voice("idle", 2.0)
			if then(0.15):
				_aim = (court.here() - spot).normalized()
				yaw = yaw_to(_aim)
				court.circle(spot + _aim * 3.4, 4.3, secs(warn), power("slam", 1.15), { "look": "fire", "shake": 0.8, "push": 9.0, "sound": "boss_slam" })
			if then(warn + 0.02):
				pose("smash", 0.13, "strike")
			if then(warn + 0.15):
				court.wave(spot + _aim * 3.0, 10.0 + 0.4 * phase, power(), "fire", { "does": "burn" })
				_count += 1
				step()
		2:
			if since() > 0.45:
				if _count < phase:
					step(1)
				else:
					return since() > 0.9
	return false


## An arm sweeps before it, then the other one.
func _swipe() -> bool:
	match stage:
		0:
			if then(0.0):
				_count = 0
				_hand = 1.0 if randf() < 0.5 else -1.0
			step()
		1:
			if then(0.0):
				_hand = -_hand
				pose("wind_l" if _hand < 0.0 else "wind_r", 0.65)
			if since() < 0.3:
				turn_to(court.here(), 260.0)
			if then(0.3):
				_aim = ahead2()
				court.fan(spot, _aim.rotated(_hand * -0.15), 74.0, 7.4, secs(0.85), power(), { "look": "dust", "push": 10.0, "shake": 0.4, "tall": 4.0, "sound": "boss_swing" })
			if then(1.02):
				pose("hit_l" if _hand < 0.0 else "hit_r", 0.2, "heavy")
				walk(court.inside(spot + _aim * 1.6, 3.0), 7.0)
			if since() > 1.5:
				_count += 1
				stand()
				step()
		2:
			if _count < mini(phase + 1, 3):
				step(1)
			else:
				return since() > 0.5
	return false


## Stones out of the crater. They can be shot; where they land the floor burns.
func _lava(t: float) -> bool:
	if now(0.0):
		pose("brace", 0.6)
		court.sound("boss_rumble", spot)
	turn_to(court.here(), 60.0)
	var beat := 0.42 - 0.05 * phase
	if each(beat, 0.7, 0.7 + beat * (2 + phase * 2)):
		var at := court.here()
		if randf() < 0.5:
			at += Vector2.from_angle(randf() * TAU) * randf_range(3.0, 7.0)
		court.sound("boss_spit", spot, 0.0, 0.7)
		var top := bone_at("shell", Vector3(0, 0.9, 0))
		court.puff("fire", Vector2(top.x, top.z), 0.6, top.y)
		court.hurl("lava", top, court.inside(at, 1.0), secs(1.5), 2.0, power(), { "arc": 6.0, "health": 1.0, "look": "fire", "shake": 0.25, "sound": "boss_splat", "does": "burn", "size": randf_range(0.9, 1.2),
			"pool": { "reach": 2.0, "seconds": 5.0 + phase, "harm": power("lava", 0.4), "color": Color("ff6a1e") } })
	return t > 1.7 + beat * (2 + phase * 2)


## Jumps high and comes down where the player stood.
func _leap(t: float) -> bool:
	if now(0.0):
		pose("brace", 0.45)
		voice("angry")
	if t < 0.5:
		turn_to(court.here(), 260.0)
	if now(0.55):
		_from = spot
		_to = court.inside(court.here(), 3.5)
		court.circle(_to, 4.9, secs(1.45), power(), { "look": "fire", "shake": 1.0, "push": 11.0, "tall": 5.0, "sound": "boss_slam", "done": func() -> void: court.wave(_to, 10.5, power("slam"), "fire", { "does": "burn" }) })
		pose("leap", 0.25)
		court.puff("stone", spot, 2.0)
	if t > 0.8:
		var u := clampf((t - 0.8) / 1.2, 0.0, 1.0)
		spot = _from.lerp(_to, smoothstep(0.0, 1.0, u))
		high = 9.0 * 4.0 * u * (1.0 - u)
	if now(1.8):
		pose("smash", 0.18, "strike")
	if now(2.02):
		high = 0.0
	return t > 2.9


## The floor splits into rays of fire, twice or three times, each between those before.
func _vents(t: float) -> bool:
	var beat := 1.45
	if now(0.0):
		pose("brace", 0.8)
		say("vents")
		_hand = randf() * TAU
		court.sound("boss_rumble", spot)
	for i in phase:
		if now(0.4 + i * beat):
			var count := 5 + phase
			for k in count:
				var way := Vector2.from_angle(_hand + TAU * (k + 0.5 * i) / count)
				var from := spot + way * 1.5
				var to := court.inside(spot + way * (_to_edge(spot, way) - 0.4), 0.3)
				court.strip(from, to, 1.05, secs(1.25), power(), { "look": "", "does": "burn", "tall": 3.0, "done": func() -> void: _flames(from, to) })
		if now(0.4 + i * beat + 1.13):
			pose("smash", 0.12, "strike")
		if now(0.4 + i * beat + 1.25):
			court.sound("boss_slam", spot)
			_player.shake(0.5)
		if i < phase - 1 and now(0.4 + i * beat + 1.45):
			pose("tall", 0.7)
	return t > 1.0 + phase * beat


func _flames(from: Vector2, to: Vector2) -> void:
	var count := clampi(int(from.distance_to(to) / 3.2), 2, 5)
	for i in count:
		court.puff("fire" if i % 2 == 0 else "stone", from.lerp(to, (i + 0.5) / count), 0.6)


func _to_edge(from: Vector2, way: Vector2) -> float:
	var b := from.dot(way)
	return -b + sqrt(maxf(b * b - from.length_squared() + court.radius * court.radius, 0.0))


## Too hot: steam all around it, then it sits down with open doors.
func _overheat(t: float) -> bool:
	if now(0.0):
		pose("brace", 0.8)
		say("overheat")
		court.sound("boss_vent", spot, -3.0, 1.4)
		court.circle(spot, 6.4, secs(1.7), power(), { "look": "smoke", "shake": 0.7, "push": 12.0, "tall": 4.0, "does": "burn", "sound": "boss_vent" })
	if t < 1.7 and each(0.12, 0.2, 1.6):
		court.puff("smoke", spot + Vector2.from_angle(randf() * TAU) * 1.8, 0.5, 2.0 + randf() * 2.0)
	heat = maxf(1.0 - t * 0.2, 0.0) if t > 1.7 else 1.0
	return t > 1.9


# --- Every frame ------------------------------------------------------------------------------

func pose_more(delta: float) -> void:
	var shake := sin(_clock * 47.0) * 0.04 * clampf(heat - 0.5, 0.0, 1.0)
	if attacking == "overheat":
		shake *= 3.0
	_doors = lerpf(_doors, 1.0 if weak_open else clampf(heat - 0.6, 0.0, 0.4) * 0.3, 1.0 - exp(-9.0 * delta))
	body.bend["gate_l"] = Vector3(0, -2.0 * _doors + shake, 0)
	body.bend["gate_r"] = Vector3(0, 2.0 * _doors - shake, 0)
	body.shift["body"] = Vector3(shake * 0.5, 0, 0)
	var warm := clampf(heat, 0.0, 1.0)
	var pulse := 1.0 + 0.25 * sin(_clock * (2.0 + 6.0 * warm))
	body.light("seams", (0.55 + 0.35 * phase + 1.8 * warm) * pulse)
	body.light("crater", (1.0 + 0.5 * phase + 2.5 * warm) * pulse)
	body.light("eyes", 1.2 + 0.6 * phase)
	body.light("cracks2", 1.2 + 1.5 * warm)
	body.light("cracks3", 1.8 + 1.5 * warm)
	_smoke -= delta * (0.5 + warm * 2.0 + phase * 0.3)
	if _smoke <= 0.0 and part not in ["wake", "end", "away", "gone"]:
		_smoke = 0.5
		var top := bone_at("shell", Vector3(0, 1.0, 0))
		court.puff("smoke", Vector2(top.x, top.z), 0.6, top.y)
	if weak_open and randf() < delta * 9.0:
		var chest := bone_at("chest", Vector3(0, -0.5, -2.0))
		court.puff("smoke", Vector2(chest.x, chest.z), 0.4, chest.y)
	for bit: Dictionary in _bits.duplicate():
		var node: MeshInstance3D = bit["node"]
		bit["left"] -= delta
		bit["speed"] += Vector3.DOWN * 18.0 * delta
		node.position += bit["speed"] * delta
		node.rotation += Vector3(3.0, 2.0, 1.0) * delta * minf(bit["speed"].length() * 0.2, 1.0)
		if node.position.y < 0.3:
			node.position.y = 0.3
			bit["speed"] = Vector3(bit["speed"].x * 0.4, absf(bit["speed"].y) * 0.25, bit["speed"].z * 0.4)
		if bit["left"] < 0.4:
			node.scale = Vector3.ONE * maxf(bit["left"], 0.01)
		if bit["left"] <= 0.0:
			_bits.erase(bit)
			court.give("lava", node)
