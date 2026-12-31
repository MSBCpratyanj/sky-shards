extends RefCounted
## The player in the saddle: how each kind of mount moves (walk, glide, climb, fly, burrow), its
## stamina, getting on and off, and where the rider's hands and feet are. player.gd owns this and
## calls step() instead of walking. "ride" in data/species.json has the speeds.

const GRAVITY := 22.0
const BRAKES := 70.0
const BOARD_TIME := 0.75
const TIRED := 0.12 ## of the stamina: below this it cannot hurry, above RESTED again
const RESTED := 0.25
const HURRY_COST := 9.0 ## stamina per second
const CLIMB_COST := 9.0
const FLY_COST := 3.0
const RECOVERY := 13.0

var yaw := 0.0
var aim_yaw := 0.0
var climbing := false
var fighting := 0.0

var typing := false ## keys are letters now

var _p: CharacterBody3D
var _mount: Node3D
var _ride := {}
var _board := 0.0
var _from := Transform3D.IDENTITY
var _gliding := 0.0
var _flight_time := 0.0
var _tired := false
var _rush := {} # factor, left
var _push := {} # the same from its boost, and how much faster it falls: dive
var _diving := false
var _wall := Vector3.ZERO
var _leaping := 0.0
var _in_current := false
var _stomp := -1.0 # seconds since a great leap that ends with a blow, -1 = none


func _init(player: CharacterBody3D) -> void:
	_p = player


func start(mount: Node3D, from: Transform3D) -> void:
	_mount = mount
	_ride = mount.info["ride"]
	yaw = mount.rotation.y
	_board = BOARD_TIME
	_from = from
	climbing = false
	_gliding = 0.0
	_tired = false
	_rush = {}
	_push = {}
	_diving = false
	_leaping = 0.0
	_stomp = -1.0


func _held(action: String) -> bool:
	return not typing and Input.is_action_pressed(action)


func _tapped(action: String) -> bool:
	return not typing and Input.is_action_just_pressed(action)


func boarding() -> bool:
	return _board > 0.0


func airborne() -> bool:
	return _mount != null and (_p.flying or not _p.is_on_floor() and not _p.swimming and not climbing and _p._air_time > 0.25)


func gliding() -> float:
	return _gliding if not _p.flying else (0.8 if _p.velocity.y < 1.0 else 0.2)


func mode() -> String:
	return _ride.get("mode", "walk")


func _speed(index: int, key := "speed") -> float:
	var speeds: Array = _ride[key]
	var load: float = 1.0 - 0.25 * clampf(_mount.r.load_weight() / maxf(_mount.r.most("carry"), 1.0), 0.0, 1.0)
	return float(speeds[index]) * _mount.r.most("speed") * load * _hurried() * (0.6 if _mount.has("root") else 1.0)


## How much faster it is now by an ability or its boost. The stronger one counts.
func _hurried() -> float:
	return maxf(float(_rush.get("factor", 1.0)), float(_push.get("factor", 1.0)))


func step(delta: float, input: Vector2, direction: Vector3) -> void:
	var r: RefCounted = _mount.r
	fighting = maxf(fighting - delta, 0.0)
	if not _rush.is_empty():
		_rush["left"] -= delta
		if _rush["left"] <= 0.0:
			_rush = {}
	if not _push.is_empty():
		_push["left"] -= delta
		if _push["left"] <= 0.0:
			_push = {}
	if _board > 0.0:
		_board -= delta
		_p.velocity = Vector3(0, _p.buoyancy(delta) if _p.swimming else (_p.velocity.y - GRAVITY * delta if not _p.is_on_floor() else 0.0), 0)
		return
	if _mount.has("stun"):
		input = Vector2.ZERO
		direction = Vector3.ZERO
	var share: float = r.stamina / r.most("stamina")
	_tired = share < (RESTED if _tired else TIRED)
	var fast: bool = _held("sprint") and not _tired and input != Vector2.ZERO
	var use := 0.0
	var dash: Vector3 = _mount.ridden_dash(delta)
	if dash != Vector3.ZERO:
		_p.velocity.x = dash.x
		_p.velocity.z = dash.z
		if not _p.is_on_floor() and not _p.flying:
			_p.velocity.y -= GRAVITY * delta
		elif _p.flying:
			_p.velocity.y = 0.0
		if _edge(dash) and not _p.flying:
			_p.velocity *= Vector3(0, 1, 0)
			_mount._dash_left = 0.0
		return
	if _diving:
		_p.velocity = _p.velocity.move_toward(Vector3(0, -34.0, 0) - _mount.global_basis.z * 14.0, 90.0 * delta)
		if _p.is_on_floor() or _p.immersed > 0.8 or _p.global_position.y < _p.FALL_LIMIT + 8.0:
			_land_dive()
		return
	if _p.flying:
		use = _fly(delta, input, fast)
	elif climbing or mode() == "climb" and _wall_ahead(input):
		use = _climb(delta, input)
	else:
		use = _run(delta, direction, fast)
	if _rush.is_empty() or _mount.has("tailwind") == false or not fast:
		var tire: float = _mount._m.companions.stamina_factor(r) if _mount._m.companions else 1.0 # masters tire less
		r.stamina = clampf(r.stamina + (RECOVERY if use == 0.0 else -use * tire) * delta, 0.0, r.most("stamina"))
	r.hunger = maxf(r.hunger - delta * 0.03, 0.0)
	# It turns the way it goes, large ones more slowly. In the air it follows the look.
	var flat := Vector2(_p.velocity.x, _p.velocity.z)
	var rate := lerpf(8.0, 3.4, clampf(_mount.radius() - 0.45, 0.0, 1.0))
	if climbing:
		yaw = lerp_angle(yaw, atan2(_wall.x, _wall.z), 1.0 - exp(-10.0 * delta))
	elif fighting > 0.0 and flat.length() < 2.0:
		yaw = lerp_angle(yaw, aim_yaw, 1.0 - exp(-rate * delta))
	elif flat.length() > 0.7:
		yaw = lerp_angle(yaw, atan2(-flat.x, -flat.y), 1.0 - exp(-rate * delta))


func _run(delta: float, direction: Vector3, fast: bool) -> float:
	var speed := _speed(1 if fast else 0) * (1.45 if _mount.buried else 1.0)
	var wanted := Vector2(direction.x, direction.z) * speed
	var rate := 22.0 if _p.is_on_floor() else 9.0
	var floor: bool = _p.is_on_floor()
	_leaping -= delta
	if _stomp >= 0.0:
		_stomp += delta
	if _stomp > 0.3 and floor:
		_stomp = -1.0
		_leaping = 0.0
		_p.shake(0.35)
		_mount._m.moves._area(_mount, { "reach": 2.6, "power": _mount.info["special"]["stomp"] }, _p.global_position)
	if floor and _leaping <= 0.0 and _edge(_p.velocity if Vector2(_p.velocity.x, _p.velocity.z).length() > 1.0 else direction):
		if mode() == "fly" and fast: # runs off the edge and into the air
			take_off()
			return 0.0
		if mode() != "glide": # it does not run off an island, but it does jump when told to
			wanted = Vector2.ZERO
			rate = BRAKES
	_gliding = move_toward(_gliding, 0.0, delta * 3.0)
	if _p.swimming:
		wanted *= float(_ride.get("swim", 0.62)) # those that live in the water are quicker there
		if dives() and _leaping <= 0.0 and (_p.diving or _p._wants_down()): # and go below the surface
			_p._dive(delta, maxf(speed * float(_ride["swim"]), 1.0))
			return HURRY_COST if fast else 0.0
		if _leaping > 0.0:
			_p.velocity.y -= GRAVITY * delta
	elif not floor:
		_p.velocity.y -= GRAVITY * delta
		var air := _air()
		if mode() == "glide" and _held("jump") and (_p.velocity.y < 1.0 or air.y > 0.5):
			_gliding = move_toward(_gliding, 1.0, delta * 6.0)
			# A current holds a glider up and takes it along; an updraft lifts it.
			_p.velocity.y = move_toward(_p.velocity.y, air.y if _in_current else -1.7, 60.0 * delta)
			var ahead: Vector3 = -Basis(Vector3.UP, aim_yaw).z
			wanted = Vector2(ahead.x, ahead.z) * float(_ride["glide"]) * _mount.r.most("speed") * _hurried() * (0.7 if _in_current else 1.0) + Vector2(air.x, air.z)
			rate = 16.0
		elif _leaping > 0.0:
			wanted = Vector2(_p.velocity.x, _p.velocity.z)
	var flat := Vector2(_p.velocity.x, _p.velocity.z).move_toward(wanted, rate * delta)
	_p.velocity.x = flat.x
	_p.velocity.z = flat.y
	if _p.swimming: # it paddles, and jumps out of the water where the bank is steep
		if _leaping <= 0.0:
			_p.velocity.y = _p.buoyancy(delta)
	if mode() == "fly":
		if _tapped("jump") and not _mount.buried and not _p.diving:
			take_off()
	elif _p._buffer > 0.0 and (_p._coyote > 0.0 or _p.swimming) and not _mount.buried:
		var height := float(_ride["jump"])
		if _p.swimming: # high enough for a bank, however heavy it is
			_leaping = 0.6
			height = maxf(height, _p.immersed + 0.9)
		_p.velocity.y = sqrt(2.0 * GRAVITY * height)
		_p._buffer = 0.0
		_p._coyote = 0.0
		_p._air_time = 1.0
		_mount.r.stamina = maxf(_mount.r.stamina - 4.0, 0.0)
	if _mount.buried:
		return 4.0
	return HURRY_COST if fast and (floor or _p.swimming) else 0.0


func take_off() -> void:
	if _tired:
		return
	_p.flying = true
	_flight_time = 0.0
	_p.velocity.y = maxf(_p.velocity.y, 5.5)


func _fly(delta: float, input: Vector2, fast: bool) -> float:
	_flight_time += delta
	var look: Basis = _p._pivot.global_basis
	if not _push.is_empty() and input == Vector2.ZERO:
		input = Vector2(0, -1)
	var wish := look * Vector3(input.x, 0.0, input.y) * _speed(1 if fast else 0, "air")
	if not _push.is_empty():
		wish *= 1.0 + float(_push["dive"]) * clampf(-wish.normalized().y * 1.3, 0.0, 1.0)
	wish.y += 7.0 * (float(_held("jump")) - float(_held("descend")))
	if input == Vector2.ZERO and wish.y == 0.0 and not _ride.get("hover", false):
		wish.y = -0.4
	if _tired: # it has to come down
		wish.y = minf(wish.y, -3.0)
	wish += _air()
	# Turn back at the edge of the world, and never below the clouds.
	var out := Vector2(_p.global_position.x, _p.global_position.z)
	if out.length() > _p.world_edge and wish.dot(Vector3(out.x, 0, out.y)) > 0.0:
		wish = -Vector3(out.x, 0, out.y).normalized() * 8.0
	if _p.global_position.y > _p.ceiling():
		wish.y = minf(wish.y, -1.0)
	elif _p.global_position.y < _p.FALL_LIMIT + 6.0:
		wish.y = maxf(wish.y, 6.0)
	_p.velocity = _p.velocity.move_toward(wish, _speed(0, "air") * 1.7 * delta)
	if (_p.is_on_floor() or _p.immersed > 0.3) and _flight_time > 0.6 and not _held("jump"):
		_p.flying = false
	if _p.global_position.y < _p.FALL_LIMIT + 10.0: # nothing to land on down there
		return 0.0
	var effort: float = (_p.sky.effort(_in_current) if _p.sky else 1.0) * _p.far_effort()
	return (HURRY_COST if fast else FLY_COST) * effort if input != Vector2.ZERO or not _ride.get("hover", false) else 0.0


## How the air moves here: sky currents, updrafts and the wind of the weather.
func _air() -> Vector3:
	_in_current = false
	if _p.sky == null:
		return Vector3.ZERO
	var at := _p.global_position + Vector3.UP
	var flow: Vector3 = _p.sky.flow(at)
	_in_current = flow.length_squared() > 1.0
	return flow + _p.sky.wind_on(at, _p)


func _wall_ahead(input: Vector2) -> bool:
	if input.y > -0.3 or _tired or _mount.buried:
		return false
	return _find_wall(_p._direction)


func _find_wall(way: Vector3) -> bool:
	if way.length() < 0.1:
		return false
	var from: Vector3 = _p.global_position + Vector3.UP * 0.7
	var ray := PhysicsRayQueryParameters3D.create(from, from + way.normalized() * (_shape_radius() + 0.75), 1, [_p.get_rid()])
	var hit: Dictionary = _p.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or absf(hit["normal"].y) > 0.55:
		return false
	_wall = -hit["normal"]
	_wall.y = 0.0
	_wall = _wall.normalized()
	return true


func _shape_radius() -> float:
	return (_p._shape.shape as CapsuleShape3D).radius


func _climb(delta: float, input: Vector2) -> float:
	if not climbing:
		climbing = true
	var still := _find_wall(_wall)
	if _tired or _tapped("jump") or input.y > 0.3 and _p.is_on_floor():
		climbing = false
		_p.velocity = -_wall * 4.0 + Vector3.UP * 3.0
		return 0.0
	if not still: # over the top
		climbing = false
		if input.y < 0.0:
			_p.velocity = _wall * 4.5 + Vector3.UP * 6.0
			_leaping = 0.5
		return 0.0
	var side := _wall.cross(Vector3.UP)
	var wish: Vector3 = (Vector3.UP * -input.y + side * input.x) * float(_ride["climb"]) * _mount.r.most("speed") * _hurried() + _wall * 1.5
	_p.velocity = _p.velocity.move_toward(wish, 40.0 * delta)
	return CLIMB_COST if input != Vector2.ZERO else 2.0


## Whether the ground ends where the mount is going, as far away as it needs to stop.
func _edge(going: Vector3) -> bool:
	going.y = 0.0
	if going.length() < 0.1:
		return false
	var stop: float = 0.9 + _mount.radius() * 0.4 + going.length_squared() / (2.0 * BRAKES)
	for more: float in [0.0, 0.8, 1.6]: # a gap that it can step over is no edge
		var over: Vector3 = _p.global_position + going.normalized() * (stop + more)
		var ray := PhysicsRayQueryParameters3D.create(over + Vector3.UP * 2.0, over + Vector3.DOWN * 6.0, 1, [_p.get_rid()])
		if not _p.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			return false
	return true


# --- Attacks and abilities, see creatures/moves.gd ----------------------------

func attack(kind: String, at: Vector3) -> bool:
	if _board > 0.0 or _mount.buried and kind != "special" or climbing:
		return false
	var move: Dictionary = _mount.info[kind]
	if move.get("ability", "") == "burrow" and _p.swimming: # there is no ground to go into
		if _mount.cool[kind] <= 0.0:
			_mount._m.message.emit("It needs ground under it for this")
		return false
	if move.get("ability", "") == "dive" and not _p.flying:
		if kind == "special" and _mount.cool[kind] <= 0.0:
			_mount._m.message.emit("It has to fly for this")
		return false
	fighting = 1.2
	return _mount._m.moves.begin(_mount, kind, at)


## What the crosshair points at.
func aim_point() -> Vector3:
	var camera: Camera3D = _p.get_camera()
	var from := camera.global_position
	var to := from - camera.global_basis.z * 60.0
	var hit: Dictionary = _p.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1, [_p.get_rid()]))
	var end: Vector3 = hit["position"] if not hit.is_empty() else to
	# Creatures have no bodies in the physics world, so a near one beside the line counts.
	var way := (to - from).normalized()
	for other: Node3D in _mount._m.around(from, 45.0):
		if other == _mount or not other.hostile() or not other.alive():
			continue
		var along: float = (other.middle() - from).dot(way)
		if along > 2.0 and along < from.distance_to(end) + 2.0 and (from + way * along).distance_to(other.middle()) < other.radius() + 0.8:
			return other.middle()
	return end


func dive() -> void:
	_diving = true


func _land_dive() -> void:
	_diving = false
	_p.velocity = Vector3.ZERO
	if _p.is_on_floor():
		_p.flying = false
		_p.shake(0.6)
		_mount._m.moves._area(_mount, _mount.info["special"], _p.global_position)


## Those that are at home in the water can go below its surface.
func dives() -> bool:
	return _mount != null and _board <= 0.0 and float(_ride.get("swim", 0.0)) >= 1.0


# --- Its boost, see creatures/boosts.gd ----------------------------------------

func push(factor: float, seconds: float, dive_faster := 0.0) -> void:
	_push = { "factor": factor, "left": seconds, "dive": dive_faster }


func boosted() -> bool:
	return not _push.is_empty() or _mount != null and _mount.dashing() or _leaping > 0.0


## It has its new speed at once.
func shoot_ahead() -> void:
	if mode() == "fly" and not _p.flying and not _p.swimming:
		take_off()
	var ahead: Vector3 = -_p._pivot.global_basis.z
	var speed := _speed(0, "air" if _p.flying else "speed")
	if _p.swimming:
		speed *= float(_ride.get("swim", 0.62))
		if _p._direction.length() > 0.2 and not _p.diving:
			ahead = _p._direction
	elif not _p.flying:
		ahead = (ahead * Vector3(1, 0, 1)).normalized()
		speed = float(_ride.get("glide", 8.0)) * _hurried()
		_p.velocity.y = maxf(_p.velocity.y, 3.5)
	if not _p.flying and not _p.diving:
		_p.velocity = Vector3(ahead.x * speed, _p.velocity.y, ahead.z * speed)
	else:
		_p.velocity = ahead * speed


func charge(speed: float, length: float, power: float) -> void:
	var way: Vector3 = _p._direction if _p._direction.length() > 0.2 else -Basis(Vector3.UP, yaw).z
	_mount.dash(way, speed * _mount.r.most("speed"), length, { "power": power, "does": "knock" })
	fighting = 0.4


## `hard`: it lands with a blow, if its special ability has one.
func leap(height: float, far: float, hard := true) -> void:
	var up := sqrt(2.0 * GRAVITY * height)
	var way: Vector3 = _p._direction if _p._direction.length() > 0.2 else -Basis(Vector3.UP, yaw).z
	var speed := far / (2.0 * up / GRAVITY)
	_p.velocity = way.normalized() * speed + Vector3.UP * up
	_p._air_time = 1.0
	_leaping = 2.0 * up / GRAVITY * 0.9
	_stomp = 0.0 if hard and float(_mount.info["special"].get("stomp", 0.0)) > 0.0 else -1.0


func rush(factor: float, seconds: float, lift: float) -> void:
	_rush = { "factor": factor, "left": seconds }
	if lift > 0.0:
		if mode() == "fly" and not _p.flying:
			take_off()
		_p.velocity.y += lift


# --- The rider --------------------------------------------------------------

## Where the body is: the seat, and in the first moment on the way up to it.
func pose() -> Dictionary:
	var rig: Node3D = _mount.rig
	if rig == null:
		return {}
	var seat: Transform3D = rig.socket("seat")
	seat.basis = seat.basis.orthonormalized()
	# The rider keeps upright better than the back of the creature.
	var up := seat.basis.y.lerp(Vector3.UP, 0.35 if not climbing else 0.1).normalized()
	var front := -seat.basis.z
	front = (front - up * front.dot(up)).normalized()
	seat.basis = Basis(front.cross(up), up, -front)
	var on := 1.0 - clampf(_board / BOARD_TIME, 0.0, 1.0)
	var result := { "seat": seat, "on": smoothstep(0.55, 1.0, on), "hands": [rig.socket("hand_r").origin, rig.socket("hand_l").origin], "feet": [rig.socket("foot_r").origin, rig.socket("foot_l").origin] }
	if _board > 0.0:
		var t := smoothstep(0.0, 1.0, on)
		var at := _from.origin + Vector3.UP * 0.86
		var over := at.lerp(seat.origin, t) + Vector3.UP * sin(t * PI) * (0.35 + maxf(seat.origin.y - at.y, 0.0) * 0.25)
		result["seat"] = Transform3D(_from.basis.orthonormalized().slerp(seat.basis, t), over)
	return result
