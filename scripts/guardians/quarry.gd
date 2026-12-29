extends "res://scripts/guardians/encounter.gd"
## The Mountain Bearer. Nothing that people carry is hard enough for its plates, but the three old
## pillars are: whoever stands so that it charges into one, or lets the falling blocks hit it, breaks
## pillar and plate, until the bell in its back rings.

static var _meshes := {}

var pillars: Array[Dictionary] = [] ## at, strength, body
var _wait := 1.6
var _state := "stand" ## stand, aim, charge, drop, dizzy
var _left := 0.0
var _way := Vector2.ZERO
var _end := Vector2.ZERO
var _target: Dictionary = {}
var _struck := false
var _count := 0
var _off: Array[float] = [0.0, 0.0, 0.0]
var _broken := 0


func prepare() -> void:
	var angles: Array[float] = [0.42, PI - 0.42, -PI * 0.5 + 0.85]
	for angle in angles:
		var at := Vector2(cos(angle), sin(angle)) * radius * 0.74
		var pillar := { "at": at, "strength": 2, "body": null, "node": null }
		pillar["body"] = device(at, 0.62, 3.0, func() -> String: return "", func() -> void: pass)
		pillar["node"] = add_mesh(_mesh(2), pillar["body"])
		pillar["node"].rotation.y = angle * 2.0
		pillars.append(pillar)


func begin() -> void:
	say("begin")
	title("make it run into a pillar")


func play(delta: float) -> void:
	for i in 3:
		if i < _broken:
			_off[i] = move_toward(_off[i], 1.0, delta * 1.1)
	_left -= delta
	pose.strike = move_toward(pose.strike, 0.0, delta * 2.0)
	pose.stagger = move_toward(pose.stagger, 1.0 if _state == "dizzy" else 0.0, delta * 3.0)
	match _state:
		"stand":
			pose.wind = move_toward(pose.wind, 0.0, delta * 2.5)
			var to := here()
			pose.look = lerpf(pose.look, clampf(angle_difference(yaw, yaw_to(to)), -0.6, 0.6), delta * 3.0)
			if spot.distance_to(to) > 5.0:
				walk(to, info["pace"], delta)
			else:
				turn_to(to, 1.7, delta)
				stand(delta)
			_wait -= delta
			if _wait <= 0.0:
				_count += 1
				if _count % 3 == 0:
					_begin_drop()
				elif absf(angle_difference(yaw, yaw_to(to))) < 0.6:
					_begin_charge()
		"aim":
			stand(delta)
			yaw = rotate_toward(yaw, atan2(-_way.x, -_way.y), delta * 4.0)
			pose.wind = move_toward(pose.wind, 1.0, delta * 2.2)
			if _left <= 0.0:
				_state = "charge"
				_struck = false
				pose.kind = "charge"
		"charge":
			_charge(delta)
		"drop":
			stand(delta)
			pose.wind = move_toward(pose.wind, 1.0 if _left > 0.35 else 0.0, delta * (1.6 if _left > 0.35 else 6.0))
			if _left <= 0.35 and _left + delta > 0.35:
				pose.strike = 1.0
				main.player.shake(0.3)
				puff("dust", spot + ahead() * 1.5)
			if _left <= 0.0:
				_rest(2.2)
		"dizzy":
			stand(delta)
			pose.wind = 0.0
			if _left <= 0.0:
				_rest(2.0)


func _rest(seconds: float) -> void:
	_state = "stand"
	_wait = seconds * (1.4 if gentle else 1.0)


func _begin_charge() -> void:
	_state = "aim"
	pose.kind = "charge"
	_left = float(info["warning"]) * (1.35 if gentle else 1.0)
	_way = (here() - spot).normalized() if here().distance_to(spot) > 0.5 else ahead()
	# To the edge of the court, or as far as the first pillar in the way.
	var along := spot.dot(_way)
	var far := -along + sqrt(maxf(along * along - spot.length_squared() + (radius - 0.4) * (radius - 0.4), 0.0))
	_end = spot + _way * maxf(far, 2.0)
	_target = {}
	for pillar in pillars:
		if pillar["strength"] > 0 and beside(pillar["at"], spot, _end) < float(info["charge_half"]) + 0.45:
			var near: float = (pillar["at"] - spot).dot(_way) - 1.9
			if near < spot.distance_to(_end) and near > -1.0:
				_end = spot + _way * maxf(near, 0.2)
				_target = pillar
	marks.strip(spot + _way * 0.5, _end + _way * 1.6, info["charge_half"], _left, Color(1.0, 0.48, 0.20))


func _charge(delta: float) -> void:
	var speed: float = float(info["charge_speed"]) * (0.8 if gentle else 1.0)
	pose.walk = 1.0
	pose.wind = move_toward(pose.wind, 0.5, delta * 3.0)
	pose.phase = fposmod(pose.phase + delta * 3.0, 1.0)
	spot = spot.move_toward(_end, speed * delta)
	if fmod(time, 0.16) < delta:
		puff("dust", spot)
	if not _struck and here().distance_to(spot + _way * 1.4) < 1.75 and above() < 2.4:
		_struck = hurt(info["charge_damage"], spot)
	if spot.distance_to(_end) < 0.05:
		pose.strike = 1.0
		pose.walk = 0.0
		if not _target.is_empty():
			main.player.shake(0.7)
			hit_pillar(_target, 2 if gentle or helpers("stone") > 0 else 1)
			_dizzy(3.8)
		else:
			main.player.shake(0.25)
			puff("stone", spot + _way * 1.5)
			_dizzy(1.1)


func _dizzy(seconds: float) -> void:
	_state = "dizzy"
	_left = seconds


func _begin_drop() -> void:
	_state = "drop"
	pose.kind = "drop"
	var warning: float = float(info["warning"]) * (1.35 if gentle else 1.0) + 0.25
	_left = warning
	say("blocks")
	var at := here()
	var turn := randf() * TAU
	for i in 4:
		var there := at if i == 0 else at + Vector2.from_angle(turn + i * TAU / 3.0) * randf_range(3.0, 4.2)
		if there.length() > radius + 1.5:
			there = there.normalized() * (radius + 1.0)
		throw_at("stone", Vector3.ZERO, there, info["block_reach"], warning + i * 0.22, info["block_damage"], Color(1.0, 0.70, 0.30), _landed.bind(there))


func _landed(at: Vector2) -> void:
	for pillar in pillars:
		if pillar["strength"] > 0 and at.distance_to(pillar["at"]) < float(info["block_reach"]) + 0.4:
			hit_pillar(pillar, 2 if gentle or helpers("stone") > 0 else 1)


func hit_pillar(pillar: Dictionary, force: int) -> void:
	pillar["strength"] = maxi(pillar["strength"] - force, 0)
	puff("stone", pillar["at"], 1.4)
	puff("stone", pillar["at"], 0.4)
	var node: MeshInstance3D = pillar["node"]
	node.mesh = _mesh(pillar["strength"])
	node.rotation.x = 0.07 if pillar["strength"] == 1 else 0.0
	if pillar["strength"] == 1:
		say("crack")
	else:
		pillar["body"].get_child(0).set_deferred("disabled", true)
		_broken += 1
		pose.extra["ring"] = 1.0
		puff("crystal", spot, 2.6)
		marks.wave(spot, 6.0, radius + 3.0, Color(0.5, 1.0, 0.95)) # the bell: harmless
		if _broken < 3:
			say("plate", true)
	var left := 0
	for one in pillars:
		left += one["strength"]
	calm = 1.0 if left == 0 else 1.0 - left / 6.0


func pose_more(_delta: float) -> void:
	for i in 3:
		pose.extra["off_%d" % i] = _off[i]


func peace(delta: float) -> void:
	super(delta)
	_off[2] = move_toward(_off[2], 1.0, delta * 1.1)


func _go_home(delta: float) -> bool:
	for i in 3: # the plates come back while it lies down
		_off[i] = move_toward(_off[i], 0.0, delta * 0.8)
	return super(delta)


static func _mesh(strength: int) -> ArrayMesh:
	var key := str(strength)
	if _meshes.has(key):
		return _meshes[key]
	var b := MeshBuilder.new()
	var profile := [[-0.4, 0.82, 0, 0], [0.16, 0.80, 0, 0], [0.24, 0.70, 0, 0], [0.32, 0.56, 0, 0], [0.70, 0.52, 0, 0]]
	if strength > 0:
		profile.append_array([[1.10, 0.50, 0, 0], [1.13, 0.46, 1, 0], [1.50, 0.455, 1, 1], [1.53, 0.50, 0, 0], [2.05, 0.47, 0, 0], [2.30, 0.46, 0, 0], [2.36, 0.56, 0, 0], [2.52, 0.60, 0, 0], [2.68, 0.58, 0, 0], [2.76, 0.46, 0, 0], [2.78, 0.0, 0, 0]])
	else:
		profile.append_array([[0.92, 0.46, 0, 0], [0.98, 0.26, 0, 0], [0.80, 0.0, 0, 0]])
	Props._carve(b, profile, Ruin._noise(21), 6, 0.0, 0.05 if strength == 2 else 0.22)
	var rng := RandomNumberGenerator.new()
	rng.seed = 6
	if strength < 2:
		for i in 3 + (1 - strength) * 5:
			var angle := i * 2.4
			Props._block(b, Vector3(cos(angle), 0.0, sin(angle)) * rng.randf_range(0.95, 1.6) + Vector3.UP * 0.12, rng.randf_range(0.16, 0.40), Ruin._noise(30 + i), rng)
	var mesh := ArrayMesh.new()
	b.add_smooth(mesh, ruin_stone())
	if strength > 0: # amber that shines through the cracks
		var gem := MeshBuilder.new()
		for i in (3 if strength == 2 else 8):
			var angle := i * 2.1
			var out := Vector3(cos(angle), 0, sin(angle))
			Props._crystal(gem, out * 0.36 + Vector3.UP * (0.8 + fmod(i * 0.53, 1.5)), out + Vector3.UP * 0.8, rng.randf_range(0.28, 0.42) * (1.0 if strength == 2 else 1.35), 0.07, Color(1.0, 0.62, 0.22), rng)
		gem.add_raw(mesh, Props.material("prop_crystal"))
	_meshes[key] = mesh
	return mesh
