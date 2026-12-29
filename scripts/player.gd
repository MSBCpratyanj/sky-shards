extends CharacterBody3D
## Third-person explorer: movement, mouse capture and fall respawn.
## The origin is at the feet. The body never rotates. player_model.gd draws and animates the
## character, player_camera.gd is the orbit camera; both follow an interpolated position, so
## motion stays smooth on displays faster than the 60 Hz physics.

signal fell
signal footstep(at: Vector3)
signal jumped
signal landed(speed: float)
signal health_changed(value: float, change: float)
signal died

const Controls := preload("res://scripts/controls.gd")
const PlayerModel := preload("res://scripts/player_model.gd")
const Save := preload("res://scripts/save_game.gd")
const PlayerCamera := preload("res://scripts/player_camera.gd")
const Riding := preload("res://scripts/riding.gd")

const WALK_SPEED := 5.0
const SPRINT_SPEED := 8.0
const ACCELERATION := 40.0
const AIR_ACCELERATION := 18.0
const GRAVITY := 22.0
const JUMP_HEIGHT := 1.24 # The physics step adds a little, so the real apex is about 1.3.
const COYOTE_TIME := 0.1
const JUMP_BUFFER := 0.12
const FALL_LIMIT := -25.0
const MAX_HEALTH := 100.0
const HEALING := 3.0 ## per second, after some time without being hurt
const CALM := 8.0
const WORLD_EDGE := 260.0 ## how far one can fly
const CEILING := 110.0
const LANDING_SPEED := 2.5 ## Slower touchdowns are just uneven ground.

var spawn_point := Vector3.ZERO
var health := MAX_HEALTH
var mount: Node3D ## the creature under the saddle, see creatures.gd
var flying := false
var shown_at := Vector3.ZERO ## the smoothed place that is drawn
var riding := Riding.new(self) ## how the mount moves

var _pivot: PlayerCamera
var _model: PlayerModel
var _direction := Vector3.ZERO
var _coyote := 0.0
var _buffer := 0.0
var _air_time := 0.0
var _previous_position := Vector3.ZERO
var _recapture_pending := false
var _shape := CollisionShape3D.new()
var _calm := 0.0
var _shield := 0.0 # cannot be hurt again for a moment
var _harm := {} # poison and the like -> seconds left
var _safe := Vector3.INF # where the player last stood


func _ready() -> void:
	add_to_group("player")
	collision_layer = 1
	collision_mask = 1
	floor_snap_length = 0.2

	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.8
	_shape.shape = capsule
	_shape.position.y = 0.9
	add_child(_shape)

	_model = PlayerModel.new()
	_model.setup([get_rid()])
	_model.foot_planted.connect(footstep.emit)
	_model.top_level = true
	add_child(_model)
	_pivot = PlayerCamera.new()
	_pivot.setup([get_rid()])
	add_child(_pivot)
	_previous_position = global_position
	if Controls.may_capture():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func get_camera() -> Camera3D:
	return _pivot.camera


## Plays a one-shot gesture: "gather" or "place".
func play_action(kind: String) -> void:
	_model.play_action(kind)


## Returns whether it did any harm.
func take_damage(amount: float, from: Vector3) -> bool:
	if _shield > 0.0 or amount <= 0.0:
		return false
	_shield = 0.8
	_calm = CALM
	health = maxf(health - amount, 0.0)
	health_changed.emit(health, -amount)
	_pivot.shake(0.55)
	if health <= 0.0:
		died.emit()
		_start_again()
	elif mount == null:
		var away := (global_position - from) * Vector3(1, 0, 1)
		velocity = away.normalized() * 6.0 + Vector3.UP * 3.5
	return true


func heal(amount: float) -> void:
	health = minf(health + amount, MAX_HEALTH)
	health_changed.emit(health, amount)


func _start_again() -> void:
	set_mount(null, spawn_point)
	health = MAX_HEALTH
	health_changed.emit(health, 0.0)
	_shield = 2.0
	_harm.clear()
	global_position = spawn_point
	velocity = Vector3.ZERO
	_previous_position = spawn_point
	_pivot.snap()


## Shows a tool in the hand; null for empty hands.
func hold(tool: Mesh) -> void:
	_model.hold(tool)


# --- Riding -----------------------------------------------------------------

## Sits on a creature, or with null gets off, onto `spot` if one is given. Called by creatures.gd.
## Whether the shape that it has as a rider fits where the creature stands.
func has_room_on(creature: Node3D) -> bool:
	var shape := CapsuleShape3D.new()
	shape.radius = clampf(creature.radius() * 0.65, 0.42, 0.75) * 0.8
	shape.height = maxf(clampf(creature.info["size"][1], 1.6, 3.0) - 0.45, shape.radius * 2.0)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = 1
	query.exclude = [get_rid()]
	query.transform.origin = creature.floor_point() + Vector3.UP * (0.4 + shape.height * 0.5)
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func set_mount(creature: Node3D, spot := Vector3.INF) -> void:
	if creature == mount:
		return
	if mount:
		mount.ridden = false
	var from := _model.global_transform
	mount = creature
	flying = false
	_model.ride(creature != null)
	var capsule: CapsuleShape3D = _shape.shape
	capsule.radius = clampf(creature.radius() * 0.65, 0.42, 0.75) if creature else 0.35
	capsule.height = clampf(creature.info["size"][1], 1.6, 3.0) if creature else 1.8
	_shape.position.y = capsule.height * 0.5
	if creature:
		var tall: float = creature.rig.seat.y * creature._scale if creature.rig else 1.4
		_pivot.ride(tall - 0.55, 1.4 + creature.radius() * 1.9 + tall * 0.5)
		creature.ridden = true
		riding.start(creature, from)
		global_position = creature.floor_point() + Vector3.UP * 0.05
		_previous_position = global_position
		velocity = Vector3.ZERO
	else:
		_pivot.ride(0.0, 0.0)
		if spot.is_finite():
			global_position = spot
			_previous_position = spot
			velocity = Vector3.ZERO
		else: # jumps off, over the side
			velocity = velocity * 0.5 + Vector3.UP * 5.0 + Basis(Vector3.UP, riding.yaw).x * 3.0


## Called by creatures.gd when the mount has its pose of this frame.
func draw_rider(delta: float) -> void:
	if mount == null:
		return
	var pose: Dictionary = riding.pose()
	if not pose.is_empty():
		_model.sit(pose)
		_model.animate(delta, shown_at, velocity, true, Vector3.ZERO, Vector2(_pivot.rotation.y, _pivot.rotation.x))


## Pushes the player out of a large creature.
func nudge(way: Vector3) -> void:
	if mount == null:
		move_and_collide(way)


## Harm that goes on, such as poison, or roots that hold.
func afflict(what: String) -> void:
	if what in ["poison", "burn", "acid", "bleed"]:
		_harm[what] = 4.0
	elif what in ["root", "stun", "shock"]:
		_harm["slow"] = 1.4


func safe_place() -> Vector3:
	return _safe if _safe.is_finite() else spawn_point


func save_data() -> Dictionary:
	var at := _safe if _safe.is_finite() else spawn_point
	return { "at": Save.from_place(Transform3D(Basis(Vector3.UP, _pivot.rotation.y), at)), "look": _pivot.rotation.x, "health": health }


## Stands where the player stood, or at the start if there is no ground any more.
func load_data(data: Dictionary) -> void:
	health = clampf(Save.number(data.get("health"), MAX_HEALTH), 1.0, MAX_HEALTH)
	health_changed.emit(health, 0.0)
	var at: Variant = Save.to_place(data.get("at"))
	if at == null:
		return
	var from: Vector3 = at.origin + Vector3.UP * 0.5
	var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 3.0, 1, [get_rid()])
	if get_world_3d().direct_space_state.intersect_ray(query).is_empty():
		return
	global_position = at.origin + Vector3.UP * 0.02
	velocity = Vector3.ZERO
	_previous_position = global_position
	_pivot.rotation = Vector3(clampf(Save.number(data.get("look"), -0.25), -1.4, 1.2), at.basis.get_euler().y, 0.0)
	_pivot.snap()


## Looks from a high place, or with Vector3.INF from behind the shoulder again.
func look_from(place: Vector3) -> void:
	if place.is_finite():
		_pivot.look_from(place)
	else:
		_pivot.look_from_shoulder()


## Shakes the camera, 1 = an island arriving.
func shake(strength: float) -> void:
	_pivot.shake(strength)


## A click in the game window takes the mouse back. Menu buttons use up their own clicks, and
## capture waits for the button release, so this click can never break a block.
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and not Controls.active():
			_recapture_pending = true
			get_viewport().set_input_as_handled()
		elif not event.pressed and _recapture_pending:
			_recapture_pending = false
			Input.set_deferred("mouse_mode", Input.MOUSE_MODE_CAPTURED)
			get_viewport().set_input_as_handled()


func _physics_process(delta: float) -> void:
	_previous_position = global_position
	_shield -= delta
	_calm -= delta
	if _calm <= 0.0 and health < MAX_HEALTH:
		health = minf(health + HEALING * delta, MAX_HEALTH)
		health_changed.emit(health, 0.0)
	var typing := get_viewport().gui_get_focus_owner() is LineEdit # the name of a creature
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back") if not typing else Vector2.ZERO
	_direction = Basis(Vector3.UP, _pivot.rotation.y) * Vector3(input.x, 0.0, input.y)
	_coyote = COYOTE_TIME if is_on_floor() else _coyote - delta
	_buffer = JUMP_BUFFER if Input.is_action_just_pressed("jump") and not typing else _buffer - delta
	riding.typing = typing
	riding.aim_yaw = _pivot.rotation.y
	_suffer(delta)
	if mount:
		riding.step(delta, input, _direction)
	else:
		_walk(delta)

	var was_on_floor := is_on_floor()
	var fall_speed := -velocity.y
	move_and_slide()

	if is_on_floor():
		_air_time = 0.0
		_safe = global_position
		if not was_on_floor and fall_speed > LANDING_SPEED:
			_model.land(fall_speed)
			_pivot.land(fall_speed)
			landed.emit(fall_speed)
	else:
		_air_time += delta

	if global_position.y < FALL_LIMIT:
		_start_again()
		fell.emit()


func _suffer(delta: float) -> void:
	for what: String in _harm.keys():
		_harm[what] -= delta
		if what != "slow" and health > 6.0: # it hurts, but blows are what knocks one out
			health = maxf(health - 2.5 * delta, 5.0)
			_calm = maxf(_calm, 2.0)
			health_changed.emit(health, 0.0)
		if _harm[what] <= 0.0:
			_harm.erase(what)


func _walk(delta: float) -> void:
	var speed := SPRINT_SPEED if Input.is_action_pressed("sprint") else WALK_SPEED
	if _harm.has("slow"):
		speed *= 0.4
	var acceleration := ACCELERATION if is_on_floor() else AIR_ACCELERATION
	var flat := Vector2(velocity.x, velocity.z).move_toward(
		Vector2(_direction.x, _direction.z) * speed, acceleration * delta)
	velocity.x = flat.x
	velocity.z = flat.y

	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	if _buffer > 0.0 and _coyote > 0.0:
		velocity.y = sqrt(2.0 * GRAVITY * JUMP_HEIGHT)
		_buffer = 0.0
		_coyote = 0.0
		_air_time = 1.0
		_model.jump()
		jumped.emit()


func _process(delta: float) -> void:
	var at := _previous_position.lerp(global_position, Engine.get_physics_interpolation_fraction())
	if _previous_position.distance_to(global_position) > 2.0: # Teleported.
		at = global_position
	# Tiny hops over bumps still count as walking.
	var grounded := is_on_floor() or _air_time < 0.07
	shown_at = at
	if mount == null: # a rider is drawn after the mount, see draw_rider()
		_model.animate(delta, at, velocity, grounded, _direction, Vector2(_pivot.rotation.y, _pivot.rotation.x))
	_pivot.follow(delta, at, velocity, grounded)
	_model.set_opacity(_pivot.model_opacity())
