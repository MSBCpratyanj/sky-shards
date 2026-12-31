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
signal stamina_changed(value: float, tired: bool)
signal died
signal splashed(at: Vector3, strength: float)
signal fell_hard(harm: float)

const Controls := preload("res://scripts/core/controls.gd")
const PlayerModel := preload("res://scripts/player/player_model.gd")
const Save := preload("res://scripts/saves/save_game.gd")
const PlayerCamera := preload("res://scripts/player/player_camera.gd")
const Riding := preload("res://scripts/creatures/riding.gd")
const Glider := preload("res://scripts/sky/glider.gd")
const Modes := preload("res://scripts/saves/modes.gd")

const WALK_SPEED := 5.0
const SPRINT_SPEED := 8.0
const EMBER := 300.0 ## seconds that a charm needs until it holds the player up again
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
const MAX_STAMINA := 100.0
const SPRINT_COST := 8.0 ## stamina per second: about 100 m at a run
const SWIM_COST := 9.0
const RECOVERY := 24.0 ## per second, half of it in the water
const BREATH := 0.7 ## seconds until it comes back
const RESTED := 25.0 ## who has used up everything cannot run before this
const WORLD_EDGE := 1100.0 ## how far one can fly
const CEILING := 110.0
const FAR_CEILING := 230.0 ## the same in the outer sky, where the isles are higher
const LANDING_SPEED := 2.5 ## Slower touchdowns are just uneven ground.
const HARD_LANDING := 17.0 ## faster ones hurt, that is a fall of more than 6.5 m
const FALL_HARM := 7.0 ## for each m/s above it: 20 m can knock one out
const SWIM_SPEED := 3.0
const SWIM_FAST := 4.6
const FLOAT_DEPTH := 1.30 ## how much of a swimmer is under water
const DIVE_SPEED := 2.6 ## up and down with the keys
const DRIFT := 0.22 ## how fast one rises without swimming
const LEAP := 0.45 ## seconds that a jump out of the water lasts
const REST := 3.0 ## seconds of standing still until a charm heals
const CARRIED_DRAG := 5.0 ## how fast the speed of the hook is lost in the air, instead of AIR_ACCELERATION

var spawn_point := Vector3.ZERO
var more_health := 0.0 ## a share on top, see progress.gd
var health := MAX_HEALTH
var stamina := MAX_STAMINA
var tired := false ## used up; walks until there is some again
var mount: Node3D ## the creature under the saddle, see creatures.gd
var flying := false
var shown_at := Vector3.ZERO ## the smoothed place that is drawn
var riding := Riding.new(self) ## how the mount moves
var sky: Node3D ## currents and wind, see sky.gd; null when only some parts are created
var gliding := 0.0 ## 1 = hangs under the open glider
var world: Node3D ## knows where water is; null when only some parts are created
var immersed := 0.0 ## metres of the body, or of the mount, that are under water
var swimming := false
var diving := false ## below the surface, where one swims in every direction
var surface := -1000.0 ## height of the water here
var survival: Node ## hunger, meals and the bed, see survival.gd; null when only some parts are created
var healing := 1.0 ## how fast health comes back; hunger and meals change this and the next three
var recovery := 1.0 ## how fast breath comes back
var comfort := 1.0 ## a home of crystal: how much faster both come back, see building_upgrade.gd
var effort := 1.0 ## how much of it running and swimming takes
var tide := 1.0 ## how much faster a meal makes one swim; the way costs the same breath
var protection := 0.0 ## the share of a blow that is not felt
var hurried := false ## ran or swam fast in this step
var asleep := false ## does not move
var hook: Node3D ## the grappling hook, see hook.gd; null when only some parts are created
var wears := {} ## what the charms that are worn do: name -> number, see sky/charms.gd; {} = nothing
var tailwind := 0.0 ## m/s that the wind adds to the glider now

var _pivot: PlayerCamera
var _model: PlayerModel
var _direction := Vector3.ZERO
var _coyote := 0.0
var _buffer := 0.0
var _air_time := 0.0
var _wedged := 0.0 ## how long it has been stuck between two solids
var _previous_position := Vector3.ZERO
var _recapture_pending := false
var _shape := CollisionShape3D.new()
var _calm := 0.0
var _breath := 0.0
var _shield := 0.0 # cannot be hurt again for a moment
var _ember := 0.0 # seconds until the ember of Rimehorn glows again
var _harm := {} # poison and the like -> seconds left
var _safe := Vector3.INF # where the player last stood
var _glider: Glider
var _glide_wanted := false
var _glide_way := Vector3.FORWARD
var _tilt := Vector2.ZERO # of the glider, forwards and sideways
var _leap := 0.0
var _stroke := 0.0 # until the next small splash
var _air_jumps := 0 # that are left before the ground
var world_edge := WORLD_EDGE ## further where there is an outer sky, see outer.gd
var swung := false ## still has the speed of the hook
var _still := 0.0 # seconds without moving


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
	_glider = Glider.new()
	_glider.top_level = true
	add_child(_glider)
	_previous_position = global_position
	if Controls.may_capture():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func get_camera() -> Camera3D:
	return _pivot.camera


func get_model() -> PlayerModel:
	return _model


## Plays a one-shot gesture: "gather" or "place".
func play_action(kind: String) -> void:
	_model.play_action(kind)


## Technologies can raise it.
func most_health() -> float:
	return MAX_HEALTH * (1.0 + more_health)


## Ends poison, burns and the like.
func cure() -> void:
	_harm.clear()


## Returns whether it did any harm.
func take_damage(amount: float, from: Vector3) -> bool:
	if _shield > 0.0 or amount <= 0.0 or not can_process(): # or stands still for a picture
		return false
	_shield = 0.8
	_calm = CALM
	amount *= (1.0 - protection) * Modes.number("harm")
	health = maxf(health - amount, 0.0)
	if health <= 0.0 and wears.has("last_ember") and _ember <= 0.0: # a charm holds the player up once
		health = most_health() * float(wears["last_ember"])
		_ember = EMBER
		_shield = 1.6
	health_changed.emit(health, -amount)
	_pivot.shake(0.55)
	if health <= 0.0:
		died.emit()
		_start_again()
	elif mount == null and not wears.has("steady"):
		var away := (global_position - from) * Vector3(1, 0, 1)
		velocity = away.normalized() * 6.0 + Vector3.UP * 3.5
	return true


func heal(amount: float) -> void:
	health = minf(health + amount, most_health())
	health_changed.emit(health, amount)


## Gives back stamina, for example from food.
func refresh(amount: float) -> void:
	stamina = clampf(stamina + amount, 0.0, MAX_STAMINA)
	tired = tired and stamina < RESTED
	stamina_changed.emit(stamina, tired)


## A blow or a shot: what it takes comes back only after a moment, as after running.
func spend(amount: float) -> void:
	_breath = BREATH
	refresh(-minf(amount, stamina))


## Whether poison or the like is at work.
func ailing() -> bool:
	return not _harm.is_empty()


func _start_again() -> void:
	var start: Vector3 = survival.wake_place() if survival else spawn_point # beside the bed, if there is one
	set_mount(null, start)
	_glide_wanted = false
	health = most_health()
	health_changed.emit(health, 0.0)
	_shield = 2.0
	_harm.clear()
	refresh(MAX_STAMINA)
	global_position = start
	velocity = Vector3.ZERO
	_previous_position = start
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
	_close_glider()
	mount = creature
	flying = false
	swimming = false
	_model.swim(false)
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
	if wears.has("cures") or wears.has("no_" + what):
		return
	if what in ["poison", "burn", "acid", "bleed"]:
		_harm[what] = 4.0
	elif what in ["root", "stun", "shock"]:
		_harm["slow"] = 1.4


## Out in the wide sky the high winds carry, so that a mount gets to the far isles without a rest.
func far_effort() -> float:
	return lerpf(1.0, 0.4, smoothstep(450.0, 700.0, Vector2(global_position.x, global_position.z).length())) if world_edge > WORLD_EDGE else 1.0


## How high one can fly here.
func ceiling() -> float:
	return lerpf(CEILING, FAR_CEILING, smoothstep(WORLD_EDGE - 250.0, WORLD_EDGE + 50.0, Vector2(global_position.x, global_position.z).length())) if world_edge > WORLD_EDGE else CEILING


func safe_place() -> Vector3:
	return _safe if _safe.is_finite() else spawn_point


func save_data() -> Dictionary:
	var at := _safe if _safe.is_finite() else spawn_point
	return { "at": Save.from_place(Transform3D(Basis(Vector3.UP, _pivot.rotation.y), at)), "look": _pivot.rotation.x, "health": health, "stamina": stamina }


## Stands where the player stood, or at the start if there is no ground any more.
func load_data(data: Dictionary) -> void:
	health = clampf(Save.number(data.get("health"), most_health()), 1.0, most_health())
	health_changed.emit(health, 0.0)
	stamina = clampf(Save.number(data.get("stamina"), MAX_STAMINA), 0.0, MAX_STAMINA)
	refresh(0.0)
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
	_ember = maxf(_ember - delta, 0.0)
	_calm -= delta
	_still = _still + delta if is_on_floor() and velocity.length_squared() < 0.05 else 0.0
	var rests := wears.has("rest") and _still > REST
	if (_calm <= 0.0 or rests) and healing > 0.0 and health < most_health():
		health = minf(health + HEALING * healing * comfort * delta * (float(wears["rest"]) if rests else 1.0), most_health())
		health_changed.emit(health, 0.0)
	_breath -= delta
	if _breath <= 0.0 and stamina < MAX_STAMINA:
		refresh(RECOVERY * recovery * float(wears.get("recovery", 1.0)) * comfort * delta * (0.5 if swimming and mount == null else 1.0))
	hurried = false
	var typing := asleep or get_viewport().gui_get_focus_owner() is LineEdit # the name of a creature
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back") if not typing else Vector2.ZERO
	_direction = Basis(Vector3.UP, _pivot.rotation.y) * Vector3(input.x, 0.0, input.y)
	_coyote = COYOTE_TIME if is_on_floor() else _coyote - delta
	_buffer = JUMP_BUFFER if Input.is_action_just_pressed("jump") and not typing else _buffer - delta
	riding.typing = typing
	riding.aim_yaw = _pivot.rotation.y
	_suffer(delta)
	_feel_water(delta)
	if mount:
		riding.step(delta, input, _direction)
	elif hook and hook.holds():
		_close_wing()
		velocity = hook.pull(velocity, _direction, delta)
		if not hook.holds(): # let go in this step
			_buffer = 0.0
	else:
		_walk(delta)

	var was_on_floor := is_on_floor()
	var fall_speed := -velocity.y
	var from := global_position
	move_and_slide()
	_get_free(from, delta)

	if is_on_floor() or swimming or mount:
		_air_jumps = int(wears.get("air_jumps", 0))
		swung = false
	if is_on_floor():
		_air_time = 0.0
		if world == null or not world.has_method("lava_level") or world.lava_level(global_position) < global_position.y:
			_safe = global_position
		if not was_on_floor and fall_speed > LANDING_SPEED:
			_model.land(fall_speed)
			_pivot.land(fall_speed)
			landed.emit(fall_speed)
			if not _spring():
				_fall_harm(fall_speed)
	else:
		_air_time += delta

	if global_position.y < FALL_LIMIT:
		var back: Vector3 = hook.charms.catch_fall() if hook and mount == null else Vector3.INF
		if back.is_finite():
			_put_back(back)
			return
		_start_again()
		fell.emit()


## A charm ends a fall where it began, and nothing is lost.
func _put_back(place: Vector3) -> void:
	hook.let_go()
	_glide_wanted = false
	_shield = 2.0
	global_position = place + Vector3.UP * 0.1
	velocity = Vector3.ZERO
	_previous_position = global_position
	_pivot.snap()


## In a narrow corner between two solids the body can end up a little inside both of them. Then it has speed, but stays
## where it is, whatever is pressed. Pushes away from what it touches, each a little longer than the last, free it.
func _get_free(from: Vector3, delta: float) -> void:
	if velocity.length() < 1.5 or global_position.distance_to(from) > 0.002 or get_slide_collision_count() == 0:
		_wedged = maxf(_wedged - delta * 0.25, 0.0)
		return
	_wedged += delta
	if _wedged > 0.1:
		global_position += (get_slide_collision(0).get_normal() + Vector3.UP * 0.7) * minf(_wedged * 0.8, 0.5)
		_wedged += 0.1


func _suffer(delta: float) -> void:
	for what: String in _harm.keys():
		_harm[what] -= delta
		if what != "slow" and health > 6.0: # it hurts, but blows are what knocks one out
			health = maxf(health - 2.5 * delta * Modes.number("harm"), 5.0)
			_calm = maxf(_calm, 2.0)
			health_changed.emit(health, 0.0)
		if _harm[what] <= 0.0:
			_harm.erase(what)


## Something springy throws one up again, higher with the jump key held: caps in the Sporewood, see land_field.gd.
func _spring() -> bool:
	for i in get_slide_collision_count():
		var under := get_slide_collision(i)
		if under.get_normal().y > 0.4 and under.get_collider() is Node and under.get_collider().has_meta("bounce"):
			velocity.y = sqrt(2.0 * GRAVITY * float(under.get_collider().get_meta("bounce")) * (1.0 if Input.is_action_pressed("jump") else 0.6))
			under.get_collider().get_meta("bounced").call()
			return true
	return false


## Nobody is hurt in the saddle, under the glider or by falling into water.
func _fall_harm(speed: float) -> void:
	if mount or gliding > 0.5 or speed <= HARD_LANDING or immersed > 0.8 or _shield > 1.0 or Modes.number("fall_harm") <= 0.0:
		return
	var harm := (speed - HARD_LANDING) * FALL_HARM * float(wears.get("fall_harm", 1.0)) * Modes.number("fall_harm")
	health = maxf(health - harm, 0.0)
	_calm = CALM
	health_changed.emit(health, -harm)
	_pivot.shake(clampf(harm * 0.02, 0.3, 1.0))
	fell_hard.emit(harm)
	if health <= 0.0:
		died.emit()
		_start_again()


# --- Water --------------------------------------------------------------------

## How deep one lies in the water while swimming.
func _draft() -> float:
	return FLOAT_DEPTH if mount == null else maxf(mount.draft(), 0.35)


func _feel_water(delta: float) -> void:
	_leap -= delta
	var before := swimming
	var level: float = world.water_level(global_position) if world else -1000.0
	surface = level
	immersed = maxf(level - global_position.y, 0.0)
	var deep := _draft()
	if flying:
		swimming = false
	elif not swimming:
		swimming = immersed > deep - 0.05
	else:
		swimming = immersed > deep - (0.18 if is_on_floor() else 0.45)
	var head_under := immersed > deep + (0.35 if diving else 0.5)
	var may_dive := mount == null or riding.dives()
	if diving and not (swimming and may_dive and head_under): # up again
		splashed.emit(Vector3(global_position.x, level, global_position.z), 0.25)
	diving = swimming and may_dive and head_under and (diving or _wants_down())
	if swimming and not before:
		if velocity.y < -2.5:
			splashed.emit(Vector3(global_position.x, level, global_position.z), clampf(-velocity.y / 12.0, 0.3, 1.0))
		_glide_wanted = false
	if swimming != before:
		_model.swim(swimming and mount == null)
		if mount == null:
			_pivot.ride(0.35 if swimming else 0.0, 0.4 if swimming else 0.0)
	if swimming and not diving or immersed > 0.15 and is_on_floor() and not swimming:
		_stroke -= delta * Vector2(velocity.x, velocity.z).length()
		if _stroke <= 0.0:
			_stroke = 1.7
			splashed.emit(Vector3(global_position.x, level, global_position.z) + velocity.normalized() * 0.5, 0.12)


## The speed up or down that brings a swimmer to the surface.
func buoyancy(delta: float) -> float:
	var wish := clampf((immersed - _draft()) * 5.0, -3.0, 4.0)
	return move_toward(velocity.y, wish, 70.0 * delta if velocity.y < -4.0 else 30.0 * delta)


## Whether the player runs or swims fast, which takes `cost` stamina per second.
func _hurries(cost: float, delta: float) -> bool:
	if tired or riding.typing or not Input.is_action_pressed("sprint") or _direction.length_squared() < 0.01:
		return false
	hurried = true
	stamina = maxf(stamina - cost * effort * delta, 0.0)
	tired = stamina <= 0.0
	_breath = BREATH
	stamina_changed.emit(stamina, tired)
	return true


func _wants_down() -> bool:
	return not riding.typing and Input.is_action_pressed("descend")


## Where the air comes out of the helmet.
func mouth() -> Vector3:
	return _model.head() + Vector3.UP * 0.05


## Under water one swims to where one looks. Two keys go up and down, and one rises slowly by itself.
func _dive(delta: float, speed: float) -> void:
	var ahead := maxf(_direction.dot(-Basis(Vector3.UP, _pivot.rotation.y).z), 0.0)
	var pitch: float = _pivot.rotation.x + 0.20 # the camera looks down a little when it looks straight ahead
	pitch = signf(pitch) * maxf(absf(pitch) - 0.10, 0.0) * ahead
	var wish := Vector3(_direction.x * cos(pitch), sin(pitch), _direction.z * cos(pitch)) * speed
	wish.y += DIVE_SPEED * (float(Input.is_action_pressed("jump") and not riding.typing) - float(_wants_down()))
	if absf(wish.y) < 0.05:
		wish.y = DRIFT
	velocity = velocity.move_toward(wish.limit_length(maxf(speed, DIVE_SPEED)), 13.0 * delta)


func _swim(delta: float) -> void:
	var speed := (SWIM_FAST if _hurries(SWIM_COST * float(wears.get("swim_effort", 1.0)) / tide, delta) else SWIM_SPEED) * float(wears.get("swim", 1.0)) * tide
	if _harm.has("slow"):
		speed *= 0.5
	if _leap <= 0.0 and mount == null and (diving or _wants_down()):
		_dive(delta, speed)
		return
	var flat := Vector2(velocity.x, velocity.z).move_toward(Vector2(_direction.x, _direction.z) * speed, 14.0 * delta)
	velocity.x = flat.x
	velocity.z = flat.y
	if _leap > 0.0:
		velocity.y -= GRAVITY * delta
		return
	velocity.y = buoyancy(delta)
	if _buffer > 0.0 and immersed < FLOAT_DEPTH + 0.3:
		_buffer = 0.0
		_leap = LEAP
		# Out of the water where the bank is steep, a small hop elsewhere.
		var way := _direction if _direction.length_squared() > 0.1 else -Basis(Vector3.UP, _pivot.rotation.y).z
		var from := global_position + Vector3.UP * 1.1
		var bank := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + way.normalized() * 1.1, 1, [get_rid()]))
		velocity.y = 4.5 if bank.is_empty() else 9.0
		splashed.emit(global_position + Vector3.UP * immersed, 0.4)
		jumped.emit()


func _walk(delta: float) -> void:
	if swimming:
		_glide_wanted = false
		_swim(delta)
		return
	if _air_jumps > 0 and _buffer == JUMP_BUFFER and _coyote <= 0.0 and not is_on_floor() and not _glide_wanted and not (hook and hook.from_above()) and _room_below(0.9):
		_air_jumps -= 1
		_jump()
		if hook:
			hook.puff(global_position)
	_glide_wanted = _wants_glider()
	if _glide_wanted:
		_glide(delta)
		return
	var speed := SPRINT_SPEED * float(wears.get("run", 1.0)) if _hurries(SPRINT_COST * float(wears.get("run_effort", 1.0)), delta) else WALK_SPEED
	if _harm.has("slow"):
		speed *= 0.4
	speed *= 1.0 - 0.45 * clampf(immersed / FLOAT_DEPTH, 0.0, 1.0) # wading
	var acceleration := ACCELERATION if is_on_floor() else AIR_ACCELERATION
	if swung and Vector2(velocity.x, velocity.z).length() > speed:
		acceleration = CARRIED_DRAG
	var flat := Vector2(velocity.x, velocity.z).move_toward(
		Vector2(_direction.x, _direction.z) * speed, acceleration * delta)
	velocity.x = flat.x
	velocity.z = flat.y

	if not is_on_floor():
		velocity.y -= GRAVITY * delta
		if wears.has("slow_fall") and not Input.is_action_pressed("descend"):
			velocity.y = maxf(velocity.y, move_toward(velocity.y, -float(wears["slow_fall"]), 60.0 * delta))
	if _buffer > 0.0 and _coyote > 0.0:
		_jump()


func _jump() -> void:
	velocity.y = sqrt(2.0 * GRAVITY * JUMP_HEIGHT * float(wears.get("jump", 1.0)))
	_buffer = 0.0
	_coyote = 0.0
	_air_time = 1.0
	_model.jump()
	jumped.emit()


## Whether the ground is further away than this.
func _room_below(room: float) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.1, global_position + Vector3.DOWN * room, 1, [get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


# --- Gliding on foot ----------------------------------------------------------

## Holding jump in the air opens the glider, once it is known and the ground is far enough away, so
## that an ordinary jump stays one.
func _wants_glider() -> bool:
	if sky == null or is_on_floor() or riding.typing or _harm.has("slow") or not Input.is_action_pressed("jump") or not sky.main.progress.knows("glider"):
		return false
	if _glide_wanted:
		return true
	var lift: float = sky.flow(global_position + Vector3.UP).y
	if velocity.y > 1.0 and lift < 0.5:
		return false
	return lift > 0.5 or _room_below(float(sky.rules["glider"]["room"]))


## Slower than a creature and always sinking, but it goes where one looks. Looking down is faster.
func _glide(delta: float) -> void:
	var rule: Dictionary = hook.glider if hook else sky.rules["glider"]
	var at := global_position + Vector3.UP
	var flow: Vector3 = sky.flow(at) * float(rule.get("lift", 1.0))
	var carried := flow.length_squared() > 1.0
	var wind: Vector3 = sky.wind_on(at, self)
	var dive := smoothstep(0.5, 1.15, -_pivot.rotation.x)
	var input := _direction.rotated(Vector3.UP, -_pivot.rotation.y)
	var speed := lerpf(rule["speed"], rule["dive_speed"], dive) * (float(rule["slow"]) if input.z > 0.3 else 1.0) * float(wears.get("glide", 1.0))
	var ahead := -Basis(Vector3.UP, _pivot.rotation.y - input.x * 0.7).z
	_glide_way = _glide_way.slerp(ahead, 1.0 - exp(-3.5 * delta)).normalized() if _glide_way.dot(ahead) > -0.98 else ahead
	var along := wind.dot(_glide_way) # a wing with the wind behind it takes more of it than one that cuts through it
	wind += _glide_way * along * (float(rule.get("along" if along > 0.0 else "against", 1.0)) - 1.0)
	tailwind = maxf(wind.dot(_glide_way), 0.0)
	var wish := _glide_way * speed * (0.7 if carried else 1.0) + (flow + wind) * Vector3(1, 0, 1)
	var flat := Vector2(velocity.x, velocity.z).move_toward(Vector2(wish.x, wish.z), float(rule["turn"]) * delta)
	velocity.x = flat.x
	velocity.z = flat.y
	var sink := lerpf(-float(rule["sink"]) * float(wears.get("sink", 1.0)), -float(rule["dive_sink"]), dive)
	if carried: # held up, unless one dives out of it
		sink = flow.y + sink * dive
	else:
		sink += minf(tailwind * float(rule.get("rise", 0.0)), float(rule["sink"]) * float(wears.get("sink", 1.0)) * 0.6) * (1.0 - dive)
	velocity.y = move_toward(velocity.y, sink, 45.0 * delta)
	var turn := signf(_glide_way.cross(ahead).y) * minf(_glide_way.angle_to(ahead), 1.0)
	_tilt = _tilt.lerp(Vector2(-0.30 - 0.45 * dive, turn * 0.8), 1.0 - exp(-5.0 * delta))


## The hook needs both hands.
func _close_wing() -> void:
	_glide_wanted = false


func _close_glider() -> void:
	_glide_wanted = false
	tailwind = 0.0
	if gliding > 0.0:
		gliding = 0.0
		_model.ride(mount != null)
		_pivot.ride(0.0, 0.0)


## The body hangs from the glider: hands on the grips, legs behind.
func _show_glider(delta: float, at: Vector3) -> void:
	var before := gliding
	gliding = move_toward(gliding, 1.0 if _glide_wanted else 0.0, delta * (5.0 if _glide_wanted else 7.0))
	if gliding > 0.0 and before == 0.0:
		_model.ride(true)
		_pivot.ride(0.55, 1.3)
		if velocity.length() > 1.0:
			_glide_way = (velocity * Vector3(1, 0, 1)).normalized() if Vector2(velocity.x, velocity.z).length() > 1.0 else -Basis(Vector3.UP, _pivot.rotation.y).z
	elif gliding <= 0.0 and before > 0.0:
		_model.ride(false)
		_pivot.ride(0.35 if swimming else 0.0, 0.4 if swimming else 0.0)
	if not _glide_wanted:
		tailwind = 0.0
	_glider.show_open(1.0 if _glide_wanted else 0.0, delta)
	if gliding <= 0.0:
		return
	var gust := clampf(tailwind * 0.12, 0.0, 1.0) # one feels the wind in the frame
	var sway := sin(Time.get_ticks_msec() * 0.0023) * 0.04 + sin(Time.get_ticks_msec() * 0.0113) * 0.035 * gust + sin(Time.get_ticks_msec() * 0.0291) * 0.012 * gust
	var facing := Basis(Vector3.UP, atan2(-_glide_way.x, -_glide_way.z))
	var wing := facing * Basis(Vector3.BACK, _tilt.y + sway) * Basis(Vector3.RIGHT, _tilt.x * 0.45)
	var hang := facing * Basis(Vector3.BACK, _tilt.y * 0.6 + sway) * Basis(Vector3.RIGHT, _tilt.x)
	var seat := Transform3D(hang, at + Vector3.UP * 0.90)
	_glider.global_transform = Transform3D(wing.scaled_local(_glider.scale), at + hang * Vector3(0, 0.76, -0.12) + Vector3.UP * 0.90)
	var hands := []
	var feet := []
	for side: float in [1.0, -1.0]:
		hands.append(_glider.global_position + wing * (Glider.GRIP * side))
		feet.append(seat * Vector3(0.10 * side, -0.70, 0.16 + 0.05 * side + sway))
	_model.sit({ "seat": seat, "on": gliding, "hands": hands, "feet": feet })


func _process(delta: float) -> void:
	var at := _previous_position.lerp(global_position, Engine.get_physics_interpolation_fraction())
	if _previous_position.distance_to(global_position) > 2.0: # Teleported.
		at = global_position
	# Tiny hops over bumps still count as walking.
	var grounded := is_on_floor() or _air_time < 0.07
	shown_at = at
	_show_glider(delta, at)
	if mount == null: # a rider is drawn after the mount, see draw_rider()
		_model.animate(delta, at, velocity, grounded, _direction, Vector2(_pivot.rotation.y, _pivot.rotation.x))
	_pivot.follow(delta, at, velocity, grounded and not swimming)
	if world:
		_pivot.mind_water(delta, world.water_level(_pivot.camera.global_position), surface, diving)
	_model.set_opacity(_pivot.model_opacity())
