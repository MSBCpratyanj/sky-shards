extends Node
## Photo mode: the interface goes away, the world stands still, and a camera of its own flies around the player. Opened and
## closed with one key (keys.gd, "photo"). hud_photo.gd is the panel with its settings, this file does what they say.
##
## Nothing here changes the game. The clock, the player and the camera of the player stay as they are: another hour is only
## shown (atmosphere.show_hour), the pose of the player is put back from a copy, and leave() gives back everything else that
## enter() took. That also means that saving goes on as usual meanwhile.

const Gfx = preload("res://scripts/core/gfx.gd")
const Keys = preload("res://scripts/core/keys.gd")
const Controls = preload("res://scripts/core/controls.gd")
const Panel_ = preload("res://scripts/ui/pages/hud_photo.gd")

const REACH := 25.0 ## metres that the camera may be away from the player
const BODY := 0.16 ## its size, so that it does not look into walls
const PACE := 4.5 ## metres per second
const HURRY := 3.0
const ZOOM := Vector2(0.6, 6.0)
const PITCH := 1.5
const LOOK_SPEED := 0.0028
const TITLE := "Sky Shards"
const POSES := ["was", "look", "gather", "place", "slash"] ## "look" = turned to the camera, the others are gestures of player_model.gd
const MOMENT := 0.45 ## the part of a gesture at which it is held

static var folder := "" ## where pictures go; "" = the pictures of the user. Tests set another one

var main: Node
var on := false
var camera: Camera3D
var zoom := 1.0
var roll := 0.0 ## degrees
var blur := 0.0 ## 0 to 1
var sharp := "me" ## or "middle": what the blur leaves sharp
var pose := "was"
var goes_on := false
var taken := PackedStringArray() ## the pictures since enter()
var source := Callable() ## tests without a window give an image here

var _panel: Panel_
var _yaw := 0.0
var _pitch := 0.0
var _speed := Vector3.ZERO
var _focus := 5.0
var _lens := CameraAttributesPractical.new()
var _begin := Transform3D.IDENTITY
var _begin_fov := 75.0
var _middle := Vector3.ZERO # the head of the player
var _before := {} # what leave() puts back
var _model_was := {}
var _ball := SphereShape3D.new()
var _dragging := false
var _until_leaves := 0.0
var _busy := false # a picture is being taken, or it is just being left


func setup(game: Node) -> void:
	main = game
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ball.radius = BODY


## Whether depth of field is there at all; the light renderer does not have it.
static func has_blur() -> bool:
	return Gfx.is_forward()


# --- Going in and out -------------------------------------------------------

## Why there can be no picture now, "" if there can.
func problem() -> String:
	if on or _busy or main.hud == null or main.hud._covered() or not main.hud.visible:
		return "Not while a page is open"
	if main.player.asleep or main.building.overview.on or get_tree().paused:
		return "Not now"
	if main.dungeons and main.dungeons.busy:
		return "Not now"
	if main.anchor and main.anchor.step != main.anchor.Step.IDLE:
		return "Not while an island is chosen"
	return ""


func enter() -> bool:
	if problem() != "":
		return false
	on = true
	taken.clear()
	var player: CharacterBody3D = main.player
	_before = { "mouse": Input.mouse_mode, "busy": main.building.busy, "seen": player.visible, "asleep": player.asleep,
			"process": player.process_mode, "body": player.disable_mode, "camera": get_viewport().get_camera_3d() }
	get_tree().paused = true
	Controls.release()
	main.building.busy = true # nobody acts, also if the world goes on
	main.hud.visible = false
	main.hud.set_process_input(false)
	_model_was = _remember_model()

	var eye: Camera3D = player.get_camera()
	camera = Camera3D.new()
	camera.near = eye.near
	camera.far = eye.far
	camera.cull_mask = eye.cull_mask & ~Gfx.AIDS
	add_child(camera)
	_middle = player.shown_at + Vector3.UP * 1.4
	_begin = eye.global_transform
	_begin_fov = eye.fov
	player.get_model().set_opacity(1.0)
	reset()
	camera.make_current()
	main.world.hides_nobody = true
	main.world._open_leaves()
	if has_blur():
		RenderingServer.camera_attributes_set_dof_blur_quality(RenderingServer.DOF_BLUR_QUALITY_HIGH, true)
	_panel = Panel_.new()
	_panel.setup(self)
	add_child(_panel)
	return true


func leave() -> void:
	if not on or _busy:
		return
	_busy = true
	_let_go()
	var player: CharacterBody3D = main.player
	get_tree().paused = true
	main.atmosphere.show_hour(-1.0)
	_show_lamps()
	_restore_model()
	player.get_model().set_opacity(player._pivot.model_opacity())
	player.visible = _before["seen"]
	player.asleep = _before["asleep"]
	player.process_mode = _before["process"]
	player.disable_mode = _before["body"]
	main.building.busy = _before["busy"]
	if is_instance_valid(_before["camera"]):
		_before["camera"].make_current()
	main.world.hides_nobody = false
	main.world._open_leaves()
	camera.queue_free()
	camera = null
	_soft_blur()
	_panel.queue_free()
	_panel = null
	main.hud.visible = true
	main.hud.set_process_input(true)
	Input.mouse_mode = _before["mouse"]
	on = false
	goes_on = false
	if not taken.is_empty():
		main.hud.show_toast("%s in %s" % ["Your picture is" if taken.size() == 1 else "%d pictures are" % taken.size(), place_name()])
	# The click or key that ended it is over before the world goes on, so it does nothing there.
	await get_tree().physics_frame
	while main.hud._acting():
		await get_tree().physics_frame
	_busy = false
	if not main.hud._menu_open():
		get_tree().paused = false


func _exit_tree() -> void:
	if on:
		_soft_blur()
		get_tree().paused = false


## As atmosphere.gd sets it.
func _soft_blur() -> void:
	if has_blur():
		RenderingServer.camera_attributes_set_dof_blur_quality(RenderingServer.DOF_BLUR_QUALITY_LOW, false)


## The camera and all settings as they were at first.
func reset() -> void:
	var ahead := -_begin.basis.z
	_yaw = atan2(-ahead.x, -ahead.z)
	_pitch = clampf(asin(clampf(ahead.y, -1.0, 1.0)), -PITCH, PITCH)
	_speed = Vector3.ZERO
	camera.global_position = _begin.origin
	zoom = 1.0
	roll = 0.0
	blur = 0.0
	sharp = "me"
	set_hour(-1.0)
	set_pose("was")
	set_seen(true)
	set_goes_on(false)
	_aim()


# --- What the panel sets ----------------------------------------------------

## -1 = the real one.
func set_hour(hour: float) -> void:
	main.atmosphere.show_hour(hour)
	_show_lamps()


func _show_lamps() -> void:
	main.building._update_lights()
	main.world._update_glow_lights()


func set_seen(yes: bool) -> void:
	main.player.visible = yes and _before["seen"]


## Why the player cannot take a pose, "" if it can.
func pose_problem() -> String:
	var player: CharacterBody3D = main.player
	if player.mount:
		return "Not in the saddle"
	return "" if (player.is_on_floor() or player.swimming) and player.gliding <= 0.0 else "Not in the air"


func set_pose(wanted: String) -> void:
	_restore_model()
	pose = wanted if pose_problem() == "" else "was"
	if pose == "was":
		return
	_pose_steps(40)
	var model: Node3D = main.player.get_model()
	if model.ACTION_TIME.has(pose):
		model.play_action(pose)
		_pose_steps(roundi(float(model.ACTION_TIME[pose]) * MOMENT * 60.0))


## The model moves for so many sixtieths of a second, on the spot and turned to the camera.
func _pose_steps(count: int, delta := 1.0 / 60.0) -> void:
	var player: CharacterBody3D = main.player
	var model: Node3D = player.get_model()
	var to: Vector3 = camera.global_position - (player.shown_at + Vector3.UP * 1.5)
	var flat := to * Vector3(1, 0, 1)
	model.set_block_signals(true) # no steps are heard, no dust is seen
	for i in count:
		model.animate(delta, player.shown_at, Vector3.ZERO, true, flat.normalized() if flat.length() > 0.3 else Vector3.ZERO, Vector2(atan2(-to.x, -to.z), atan2(to.y, flat.length())))
	model.set_block_signals(false)


## In the saddle the mount would wait for its rider.
func goes_on_problem() -> String:
	return "Not in the saddle" if main.player.mount else ""


## The world moves; the player stands still and cannot be hurt.
func set_goes_on(yes: bool) -> void:
	goes_on = yes and goes_on_problem() == ""
	var player: CharacterBody3D = main.player
	player.disable_mode = CollisionObject3D.DISABLE_MODE_KEEP_ACTIVE if goes_on else _before["body"]
	player.process_mode = Node.PROCESS_MODE_DISABLED if goes_on else _before["process"]
	player.asleep = goes_on or _before["asleep"]
	get_tree().paused = not goes_on


# --- The model of the player ------------------------------------------------

## All that the model knows and shows, so that it can be put back, whatever player_model.gd is like inside.
func _remember_model() -> Dictionary:
	var model: Node3D = main.player.get_model()
	var values := {}
	for entry in model.get_property_list():
		if entry["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE and entry["type"] != TYPE_OBJECT:
			var value: Variant = model.get(entry["name"])
			values[entry["name"]] = value.duplicate(true) if value is Array or value is Dictionary else value
	var places := []
	for node: Node3D in [model] + model.find_children("*", "Node3D", true, false):
		places.append([node, node.transform])
	var bones := []
	for skeleton: Skeleton3D in model.find_children("*", "Skeleton3D", true, false):
		for i in skeleton.get_bone_count():
			bones.append([skeleton, i, skeleton.get_bone_pose_position(i), skeleton.get_bone_pose_rotation(i), skeleton.get_bone_pose_scale(i)])
	return { "values": values, "places": places, "bones": bones }


func _restore_model() -> void:
	if _model_was.is_empty():
		return
	var model: Node3D = main.player.get_model()
	for key: String in _model_was["values"]:
		var value: Variant = _model_was["values"][key]
		model.set(key, value.duplicate(true) if value is Array or value is Dictionary else value)
	for place: Array in _model_was["places"]:
		if is_instance_valid(place[0]):
			place[0].transform = place[1]
	for bone: Array in _model_was["bones"]:
		bone[0].set_bone_pose_position(bone[1], bone[2])
		bone[0].set_bone_pose_rotation(bone[1], bone[3])
		bone[0].set_bone_pose_scale(bone[1], bone[4])


# --- The camera -------------------------------------------------------------

func _process(delta: float) -> void:
	if not on or camera == null or _busy:
		return
	var wish := Vector3.ZERO
	if not _panel.typing():
		var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		wish = Basis(Vector3.UP, _yaw) * Basis(Vector3.RIGHT, _pitch) * Vector3(input.x, 0.0, input.y)
		wish.y += Input.get_action_strength("jump") - Input.get_action_strength("descend")
	_speed = _speed.lerp(wish * PACE * (HURRY if Input.is_action_pressed("sprint") else 1.0), 1.0 - exp(-9.0 * minf(delta, 0.1)))
	if _speed.length() > 0.01:
		go(_speed * minf(delta, 0.1))
	_aim()
	_until_leaves -= delta
	if _until_leaves <= 0.0 and not goes_on: # otherwise the world does it
		_until_leaves = 0.2
		main.world._open_leaves()
	if pose == "look":
		_pose_steps(1, delta)


## Turns the camera.
func look(way: Vector2) -> void:
	_yaw = wrapf(_yaw - way.x * LOOK_SPEED / zoom, -PI, PI)
	_pitch = clampf(_pitch - way.y * LOOK_SPEED / zoom, -PITCH, PITCH)
	_aim()


## Moves it as far as there is room, along a wall if it touches one.
func go(way: Vector3) -> void:
	var left := _step(way)
	if left.length() > 0.001:
		for part: Vector3 in [Vector3(left.x, 0, 0), Vector3(0, 0, left.z), Vector3(0, left.y, 0)]:
			_step(part)


## Returns what is left of the way.
func _step(way: Vector3) -> Vector3:
	_get_free()
	var from := camera.global_position
	var to := from + way
	var away := to - _middle
	if away.length() > REACH:
		to = _middle + away.normalized() * REACH
	to.y = maxf(to.y, minf(main.world.water_level(to) + 0.25, from.y + 1.0))
	if from.distance_to(to) < 0.0001:
		return Vector3.ZERO
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _ball
	query.transform.origin = from
	query.motion = to - from
	query.collision_mask = 1
	query.exclude = [main.player.get_rid()]
	var space: PhysicsDirectSpaceState3D = main.player.get_world_3d().direct_space_state
	var share: float = space.cast_motion(query)[0]
	if share < 1.0: # a finger's breadth stays free, or it would be caught in what it touches
		share = maxf(share - 0.01 / from.distance_to(to), 0.0)
	camera.global_position = from + (to - from) * share
	return (to - from) * (1.0 - share)


## Out of what it touches.
func _get_free() -> void:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _ball
	query.collision_mask = 1
	query.exclude = [main.player.get_rid()]
	for i in 4:
		query.transform.origin = camera.global_position
		var touch: Dictionary = main.player.get_world_3d().direct_space_state.get_rest_info(query)
		if touch.is_empty():
			return
		var normal: Vector3 = touch["normal"]
		camera.global_position += normal * clampf(BODY + 0.01 - (camera.global_position - (touch["point"] as Vector3)).dot(normal), 0.005, BODY)


func _aim() -> void:
	camera.global_basis = Basis(Vector3.UP, _yaw) * Basis(Vector3.RIGHT, _pitch) * Basis(Vector3.BACK, deg_to_rad(roll))
	camera.fov = clampf(rad_to_deg(2.0 * atan(tan(deg_to_rad(_begin_fov) * 0.5) / zoom)), 5.0, 120.0)
	camera.attributes = _lens if blur > 0.0 and has_blur() else null
	if camera.attributes:
		_focus = _distance()
		_lens.dof_blur_far_enabled = true
		_lens.dof_blur_far_distance = _focus * 1.12 + 0.25
		_lens.dof_blur_far_transition = _focus * 1.6 + 1.0
		_lens.dof_blur_near_enabled = _focus > 0.8
		_lens.dof_blur_near_distance = _focus * 0.82 - 0.1
		_lens.dof_blur_near_transition = _focus * 0.6
		_lens.dof_blur_amount = 0.02 + 0.18 * blur


## To what stays sharp.
func _distance() -> float:
	var ahead := -camera.global_basis.z
	if sharp == "middle":
		var ray := PhysicsRayQueryParameters3D.create(camera.global_position, camera.global_position + ahead * 150.0, 1)
		var hit: Dictionary = main.player.get_world_3d().direct_space_state.intersect_ray(ray)
		return 150.0 if hit.is_empty() else camera.global_position.distance_to(hit["position"])
	return maxf((_middle - camera.global_position).dot(ahead), 0.4)


# --- Keys and mouse ---------------------------------------------------------

## Called by the panel when a button goes down beside it.
func grab() -> void:
	_dragging = true
	if Controls.may_capture():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _let_go() -> void:
	if _dragging:
		_dragging = false
		Controls.release()


func _input(event: InputEvent) -> void:
	if on and _dragging:
		if event is InputEventMouseMotion:
			look(event.screen_relative)
			get_viewport().set_input_as_handled()
			return
		if event is InputEventMouseButton and not event.pressed and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			_let_go()
			get_viewport().set_input_as_handled()
			return
	var key := event as InputEventKey
	if key == null:
		return
	var code := key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
	if not on:
		if key.pressed and not key.echo and code == Keys.code("photo") and not get_viewport().gui_get_focus_owner() is LineEdit and enter():
			get_viewport().set_input_as_handled()
		return
	if code in [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN]:
		return # for the slider that has the focus
	get_viewport().set_input_as_handled() # nothing else hears a key now
	if not key.pressed or key.echo:
		return
	if code == KEY_ESCAPE or code == Keys.code("photo"):
		leave()
	elif code == KEY_ENTER or code == KEY_KP_ENTER:
		snap()
	elif code == KEY_TAB:
		_panel.fold()


# --- The picture ------------------------------------------------------------

## The folder for the pictures. Test runs never write into that of the user.
static func place() -> String:
	if folder != "":
		return folder
	var pictures := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES) if Controls.may_capture() else ""
	return pictures.path_join(TITLE) if pictures != "" and DirAccess.dir_exists_absolute(pictures) else "user://pictures"


## As one would say it: "Pictures\Sky Shards".
static func place_name() -> String:
	var parts := ProjectSettings.globalize_path(place()).replace("\\", "/").split("/", false)
	return "\\".join(parts.slice(maxi(parts.size() - 2, 0)))


## Takes a picture without the panel. Returns the file, "" if there is none.
func snap() -> String:
	if not on or _busy:
		return ""
	_busy = true
	_panel.visible = false
	if DisplayServer.get_name() == "headless":
		await get_tree().process_frame
	else:
		for i in 3: # what is smoothed over several frames settles, too
			await RenderingServer.frame_post_draw
	var image: Image = source.call() if source.is_valid() else get_viewport().get_texture().get_image()
	_panel.visible = true
	_busy = false
	var file := _write(image)
	if file == "":
		_panel.tell("The picture could not be saved", "Is there room on the disk?", true)
	else:
		taken.append(file)
		_panel.flash()
		_panel.tell(file.get_file(), "saved in " + place_name())
	return file


func _write(image: Image) -> String:
	if image == null or image.is_empty() or DirAccess.make_dir_recursive_absolute(place()) != OK:
		return ""
	var stem := place().path_join("%s %s" % [TITLE, Time.get_datetime_string_from_system(false, true).replace(":", "-")])
	var file := stem + ".png"
	var count := 2
	while FileAccess.file_exists(file):
		file = "%s (%d).png" % [stem, count]
		count += 1
	return file if image.save_png(file) == OK else ""
