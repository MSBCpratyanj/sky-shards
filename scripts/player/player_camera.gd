extends Node3D
## Over-the-shoulder camera. This node is the pivot: rotation.x is pitch, rotation.y is yaw.
## player.gd calls follow() once per rendered frame. Mouse look is applied without any delay.
##
## Collision uses three sphere casts. A wide one, and one from where the camera will be in a
## moment, pull it in early and smoothly. A narrow one is the hard limit, so the camera never
## enters geometry.

const Controls := preload("res://scripts/core/controls.gd")
const Gfx := preload("res://scripts/core/gfx.gd")

const MOUSE_SPEED := 0.0025
const PITCH_LIMITS := Vector2(-1.4, 1.2)
const ZOOM_LIMITS := Vector2(2.5, 7.0)
const ZOOM_STEP := 0.5
const PIVOT_HEIGHT := 1.6
const SHOULDER := 0.62
const SPRINT_FOV := 5.0
const LOOK_AHEAD := 0.14 ## Seconds.
const RISE := 0.4 ## Seconds to the view from above.

var camera: Camera3D
var _exclude: Array[RID] = []
var _wide := SphereShape3D.new()
var _narrow := SphereShape3D.new()
var _zoom_target := 4.0
var _zoom := 4.0
var _distance := 4.0
var _shoulder := SHOULDER
var _anchor := Vector3.INF
var _last_yaw := 0.0
var _yaw_speed := 0.0
var _sprint := 0.0
var _bob_phase := 0.0
var _bob := 0.0
var _dip := 0.0
var _dip_speed := 0.0
var _shake := 0.0
var _lookout := Vector3.ZERO ## a high place to look from instead of the shoulder
var _wants_lookout := false
var _raised := 0.0
var _lift := 0.0 # higher and further back in the saddle
var _lift_target := 0.0
var _back_target := 0.0
var _above := Transform3D.IDENTITY ## where it is in the view from above, see building_overview.gd
var _wants_above := false
var _risen := 0.0
var _sunk := 0.0 ## 1 = under water with the player
var _surface := -1000.0


func setup(exclude: Array[RID]) -> void:
	_exclude = exclude


func _ready() -> void:
	top_level = true
	rotation.x = -0.25
	_wide.radius = 0.28
	_narrow.radius = 0.16
	camera = Camera3D.new()
	camera.near = 0.06
	add_child(camera)
	camera.make_current()


func _input(event: InputEvent) -> void:
	if not Controls.active() or _wants_above:
		return
	if event is InputEventMouseMotion:
		var motion: Vector2 = event.screen_relative * MOUSE_SPEED * float(Gfx.instance.value("mouse_sensitivity"))
		rotation.y = wrapf(rotation.y - motion.x, -PI, PI)
		rotation.x = clampf(rotation.x - motion.y, PITCH_LIMITS.x, PITCH_LIMITS.y)
	elif event is InputEventMouseButton and event.ctrl_pressed:
		# The plain wheel selects blocks, so zoom needs Ctrl and keeps the event to itself.
		var step := 0.0
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			step = -ZOOM_STEP
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			step = ZOOM_STEP
		if step != 0.0:
			if event.pressed:
				_zoom_target = clampf(_zoom_target + step, ZOOM_LIMITS.x, ZOOM_LIMITS.y)
			get_viewport().set_input_as_handled()


func land(speed: float) -> void:
	_dip_speed -= clampf(speed * 0.11, 0.0, 1.6)


## Glides up to a high place that the player can look around from.
func look_from(place: Vector3) -> void:
	_lookout = place
	_wants_lookout = true


func look_from_shoulder() -> void:
	_wants_lookout = false


## Shows the world from there, without the player's head in between. Call it whenever the place changes.
func look_from_above(place: Transform3D) -> void:
	_above = place
	_wants_above = true


func look_from_below() -> void:
	_wants_above = false


func ride(lift: float, back: float) -> void:
	_lift_target = lift
	_back_target = back


func shake(strength: float) -> void:
	_shake = maxf(_shake, strength)


## Jump straight to the player after a respawn.
func snap() -> void:
	_anchor = Vector3.INF


func follow(delta: float, at: Vector3, velocity: Vector3, grounded: bool) -> void:
	delta = minf(delta, 0.1)
	_lift = _damp(_lift, _lift_target, 6.0, delta)
	var head := at + Vector3.UP * (PIVOT_HEIGHT + _lift)
	_raised = move_toward(_raised, 1.0 if _wants_lookout else 0.0, delta * 1.1)
	if _raised > 0.0: # up first, then across, so it does not pass through things
		var rise := smoothstep(0.0, 0.75, _raised)
		var over := smoothstep(0.35, 1.0, _raised)
		head = Vector3(lerpf(head.x, _lookout.x, over), lerpf(head.y, _lookout.y, rise), lerpf(head.z, _lookout.z, over))
		grounded = false
	if not _anchor.is_finite() or _anchor.distance_to(head) > 3.0:
		_anchor = head
	var flat := 1.0 - exp(-20.0 * delta)
	_anchor.x = lerpf(_anchor.x, head.x, flat)
	_anchor.z = lerpf(_anchor.z, head.z, flat)
	_anchor.y = lerpf(_anchor.y, head.y, 1.0 - exp(-13.0 * delta))
	var clear := _cast(_narrow, head, _anchor - head)
	global_position = head + (_anchor - head) * clear

	# Shoulder offset, then the arm backwards.
	var side := global_basis.x * SHOULDER
	var room := SHOULDER * _cast(_wide, global_position, side)
	_shoulder = minf(_damp(_shoulder, room, 9.0, delta), SHOULDER * _cast(_narrow, global_position, side))
	var from := global_position + global_basis.x * _shoulder
	_zoom = _damp(_zoom, _zoom_target + _back_target, 10.0 if _back_target == 0.0 else 4.0, delta)
	var back := global_basis.z * _zoom
	var soft := _zoom * _cast(_wide, from, back)
	var hard := _zoom * _cast(_narrow, from, back)
	_yaw_speed = _damp(_yaw_speed, wrapf(rotation.y - _last_yaw, -PI, PI) / maxf(delta, 0.001), 20.0, delta)
	_last_yaw = rotation.y
	var travel := Vector3(velocity.x, 0, velocity.z) * LOOK_AHEAD
	travel *= _cast(_narrow, from, travel)
	var turn := clampf(_yaw_speed * LOOK_AHEAD, -0.6, 0.6)
	soft = minf(soft, _zoom * _cast(_narrow, from + travel, back.rotated(Vector3.UP, turn)))
	_distance = minf(_damp(_distance, soft, 20.0 if soft < _distance else 4.0, delta), hard)

	# Landing dip and a light running bob move only the camera, never the aim pivot.
	var speed := Vector2(velocity.x, velocity.z).length()
	var steps := maxi(ceili(delta * 150.0), 1)
	for i in steps:
		_dip_speed += (-150.0 * _dip - 19.0 * _dip_speed) * delta / steps
		_dip += _dip_speed * delta / steps
	_bob_phase = fmod(_bob_phase + speed * delta * 2.2, TAU)
	_bob = _damp(_bob, clampf((speed - 4.0) / 4.0, 0.0, 1.0) if grounded else 0.0, 6.0, delta)
	var space := clampf(_distance / 2.0, 0.0, 1.0)
	camera.position = Vector3(_shoulder + cos(_bob_phase * 0.5) * 0.010 * _bob * space,
		(_dip + sin(_bob_phase) * 0.013 * _bob) * space, _distance)
	camera.rotation = Vector3(0.0, 0.0, cos(_bob_phase * 0.5) * 0.0025 * _bob)
	_shake = move_toward(_shake, 0.0, delta * 1.1)
	if _shake > 0.0:
		var time := Time.get_ticks_msec() * 0.001
		camera.position += Vector3(sin(time * 47.0), sin(time * 59.0 + 1.0), 0.0) * 0.045 * _shake * _shake * space
		camera.rotation.z += sin(time * 41.0) * 0.006 * _shake * _shake

	_sprint = _damp(_sprint, smoothstep(5.5, 7.8, speed) * (1.0 + 0.6 * smoothstep(10.0, 20.0, speed) + 0.5 * smoothstep(22.0, 40.0, speed)), 5.0, delta)
	camera.fov = float(Gfx.instance.value("fov")) + SPRINT_FOV * _sprint
	_risen = move_toward(_risen, 1.0 if _wants_above else 0.0, delta / RISE)
	if _risen > 0.0:
		camera.global_transform = camera.global_transform.interpolate_with(_above, smoothstep(0.0, 1.0, _risen))


## The camera stays above the water, `here` is the level at its place, or below it with a diver, who is under `surface`.
## Call after follow().
func mind_water(delta: float, here: float, surface: float, diving: bool) -> void:
	_sunk = move_toward(_sunk, 1.0 if diving else 0.0, delta * 2.8)
	if surface > -900.0:
		_surface = surface
	var at := camera.global_position
	var height := maxf(at.y, here + 0.22)
	if _sunk > 0.0 and _risen <= 0.0 and _raised <= 0.0:
		height = lerpf(height, minf(at.y, _surface - 0.28), smoothstep(0.0, 1.0, _sunk))
		var from := global_position + global_basis.x * _shoulder
		from.y = minf(from.y, lerpf(from.y, _surface - 0.28, _sunk))
		var way := Vector3(at.x, height, at.z) - from
		camera.global_position = from + way * _cast(_narrow, from, way) # not into the bank
	else:
		camera.global_position.y = height


## How visible the character should be: fades out when the camera comes very near.
func model_opacity() -> float:
	return maxf(smoothstep(0.55, 1.25, _distance), _risen)


func _cast(shape: Shape3D, from: Vector3, motion: Vector3) -> float:
	if motion.length_squared() < 0.0001:
		return 1.0
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform.origin = from
	query.motion = motion
	query.collision_mask = 1
	query.exclude = _exclude
	return get_world_3d().direct_space_state.cast_motion(query)[0]


static func _damp(from: float, to: float, rate: float, delta: float) -> float:
	return lerpf(from, to, 1.0 - exp(-rate * delta))
