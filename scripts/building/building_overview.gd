extends Node3D
## The view from above while building: the camera hangs over the building instead of behind the player, who stands still
## meanwhile. building.gd goes on as always with the crosshair of this view, so placing, rotating, raising, taking down
## and rebuilding are the same there; only what is used by hand (doors, benches, trees) has to wait.
##
## One floor is looked at: what is above it is not drawn and not hit, so no roof is in the way. New parts go onto that
## floor. player_camera.gd flies the camera, hud_overview.gd shows the keys.

const Controls = preload("res://scripts/core/controls.gd")
const Grid = preload("res://scripts/building/building_grid.gd")
const Gfx = preload("res://scripts/core/gfx.gd")
const Props = preload("res://scripts/world/world_props.gd")

const REACH := 24.0 ## metres around the player, for the camera and for parts
const TILT := Vector2(0.65, 1.46) ## how steeply it looks down
const FAR := Vector2(7.0, 26.0) ## metres from what it looks at
const SLIDE := 0.0011 ## metres of the ground for each metre of distance and point of the mouse
const TURN := 0.004
const SPEED := 0.9 ## metres per second for each metre of distance
const NEAR_HOUSE := 6.0 ## a building this close to the middle of the picture gives the height of the floor
const CLEAR := 3.0 ## metres beside the line of sight that are kept free of leaves
const HITS := 12 ## how many hidden things one ray may pass

signal changed

var on := false
var level := 0 ## the floor that is looked at, 0 = the ground floor
var hud: Node ## to know when a page is open; null in small tests

var _building: Node3D
var _player: CharacterBody3D
var _focus := Vector3.ZERO # what the camera looks at
var _goal := Vector3.ZERO
var _turn := 0.0
var _tilt := 1.1
var _far := 15.0
var _far_goal := 15.0
var _height := 0.0 # of the floor, 0 storeys up
var _hidden: Array[Node3D] = []
var _bare := {} # leaves that are not drawn -> the material they had
var _wait := 0.0
var _no_leaves: ShaderMaterial
var _stale := false


func setup(building: Node3D, player: CharacterBody3D) -> void:
	_building = building
	_player = player
	building.built.connect(func(_id: String, _body: Node3D) -> void: _stale = true)
	building.unbuilt.connect(func(_id: String) -> void: _stale = true)
	building.improved.connect(func(_body: Node3D) -> void: _stale = true)
	if player and player.has_signal("health_changed"):
		player.connect("health_changed", func(_value: float, change: float) -> void:
			if change < 0.0:
				leave())
		player.connect("fell", leave)
		player.connect("died", leave)


# --- Going up and coming back -----------------------------------------------

## Why one cannot look from above now, "" if one can.
func problem() -> String:
	if _building.held().is_empty():
		return "Take a part into the hands first (%s)" % _building.Keys.glyph("build_menu")
	if _player.mount != null:
		return "Get off first"
	if _player.gliding > 0.0 or not _player.is_on_floor() and not _player.swimming:
		return "Not in the air"
	return ""


func enter() -> bool:
	if on or problem() != "":
		return false
	on = true
	_turn = _player.get_camera().global_rotation.y
	_goal = _player.global_position - Basis(Vector3.UP, _turn).z * 3.0
	_focus = _goal
	_find_height()
	level = _storey_of_player()
	_player.asleep = true # stands still
	_building.busy = true # nobody else takes the mouse
	_cut()
	_open_trees()
	_fly(0.0)
	changed.emit()
	return true


func leave() -> void:
	if not on:
		return
	on = false
	_player.asleep = false
	_building.busy = _player.mount != null
	_pivot().look_from_below()
	_uncut()
	for visual: Variant in _bare: # untyped, as the tree may be gone
		if is_instance_valid(visual):
			visual.set_surface_override_material(1, _bare[visual])
	_bare.clear()
	changed.emit()


func _pivot() -> Node3D:
	return _player.get_camera().get_parent()


## Called by building.gd at the start of each physics frame.
func step(delta: float) -> void:
	var free: bool = Controls.active() and not (hud != null and hud._covered())
	if Input.is_action_just_pressed("build_view") and free:
		if on:
			leave()
		elif not _building.busy:
			var reason := problem()
			if reason != "":
				_building.message.emit(reason)
			else:
				enter()
		return
	if not on:
		return
	if _building.held().is_empty() or _player.mount != null:
		leave()
		return
	if free:
		_building.busy = true # closing a page gives the mouse back to everyone
		var way := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		_slide(way * SPEED * _far * delta)
		if Input.is_action_just_pressed("jump"):
			go_to(level + 1)
		elif Input.is_action_just_pressed("sprint"):
			go_to(level - 1)
	_wait -= delta
	if _wait <= 0.0:
		_wait = 0.25
		_find_height()
		_open_trees()
	if _stale:
		_stale = false
		_cut()


func _process(delta: float) -> void:
	if on:
		_fly(delta)


func _fly(delta: float) -> void:
	var soft := 1.0 - exp(-18.0 * delta) if delta > 0.0 else 1.0
	_goal.y = _height + level * Grid.STOREY
	_focus = _focus.lerp(_goal, soft)
	_far = lerpf(_far, _far_goal, soft)
	var look := Basis(Vector3.UP, _turn) * Basis(Vector3.RIGHT, -_tilt)
	_pivot().look_from_above(Transform3D(look, _focus + look.z * _far))


# --- Moving about -----------------------------------------------------------

func _input(event: InputEvent) -> void:
	if not on or not Controls.active() or hud and hud._covered():
		return
	if event is InputEventMouseMotion:
		var by: Vector2 = event.screen_relative * float(Gfx.instance.value("mouse_sensitivity"))
		if event.ctrl_pressed or Input.is_key_pressed(KEY_CTRL):
			_turn = wrapf(_turn - by.x * TURN, -PI, PI)
			_tilt = clampf(_tilt + by.y * TURN, TILT.x, TILT.y)
		else:
			_slide(by * SLIDE * _far)
	elif event is InputEventMouseButton and event.ctrl_pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		if event.pressed:
			_far_goal = clampf(_far_goal * (0.88 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.136), FAR.x, FAR.y)
		get_viewport().set_input_as_handled() # the plain wheel chooses parts


## Over the ground, right and down as in the picture. It stays around the player.
func _slide(by: Vector2) -> void:
	var away := _goal + Basis(Vector3.UP, _turn) * Vector3(by.x, 0.0, by.y) - _player.global_position
	away.y = 0.0
	away = away.limit_length(REACH - 2.0)
	_goal = Vector3(_player.global_position.x + away.x, _goal.y, _player.global_position.z + away.z)


func reaches(at: Vector3) -> bool:
	return Vector2(at.x - _player.global_position.x, at.z - _player.global_position.z).length() < REACH


# --- Floors -----------------------------------------------------------------

## The floor that a part for this kind of place goes to.
func storey(slot: String) -> int:
	return 0 if slot == "base" else level


func go_to(floor_number: int) -> void:
	var to := clampi(floor_number, 0, top())
	if to == level:
		return
	level = to
	_cut()
	changed.emit()


## One floor more than there is anywhere within reach, to be able to build it.
func top() -> int:
	var highest := -1
	for building: Object in _building.buildings:
		for place: Vector4i in building.bodies:
			if place.y > highest and reaches(building.bodies[place].global_position):
				highest = place.y
	return highest + 1


func _storey_of_player() -> int:
	for building: Object in _building.buildings:
		var at: Vector3 = building.node.global_transform.affine_inverse() * _player.global_position
		var cell := Vector3i(roundi(at.x / Grid.TILE), floori((at.y + 0.4) / Grid.STOREY), roundi(at.z / Grid.TILE))
		if cell.y >= 0 and building.bodies.has(Vector4i(cell.x, cell.y, cell.z, Grid.FLOOR)):
			return cell.y
	return 0


## The height of the ground floor in the middle of the picture: that of the building there, or that of the player.
func _find_height() -> void:
	var least := NEAR_HOUSE
	_height = _player.global_position.y
	var best: Object = null
	for building: Object in _building.buildings:
		for body: Node3D in building.bodies.values():
			var away := Vector2(body.global_position.x - _goal.x, body.global_position.z - _goal.z).length()
			if away < least:
				least = away
				best = building
	if best != null:
		_height = best.node.global_position.y


## Hides what is above the floor, and shows the rest again.
func _cut() -> void:
	_uncut()
	for building: Object in _building.buildings:
		for place: Vector4i in building.bodies:
			if place.y > level:
				_hide(building.bodies[place])
		for key: Array in building.dressing: # posts [_, x, storey, z], roofs [_, place, side]
			if (key[2] if key[0] == "post" else key[1].y) > level:
				_hide(building.dressing[key]["node"])
	var more := true
	while more: # what stands on hidden parts, and what stands on that
		more = false
		for thing in _building.get_children():
			var under: Variant = thing.get_meta("on") if thing.has_meta("on") else null
			if is_instance_valid(under) and thing.visible and not under.visible:
				_hide(thing)
				more = true


func _hide(node: Node3D) -> void:
	node.visible = false
	_hidden.append(node)


func _uncut() -> void:
	for node: Variant in _hidden: # untyped, as it may be gone
		if is_instance_valid(node):
			node.visible = true
	_hidden.clear()


## Trees between the camera and the crosshair show only their trunk.
func _open_trees() -> void:
	if _no_leaves == null:
		_no_leaves = ShaderMaterial.new()
		_no_leaves.shader = Shader.new()
		_no_leaves.shader.code = "shader_type spatial;\nvoid fragment() { discard; }"
	var look := Basis(Vector3.UP, _turn) * Basis(Vector3.RIGHT, -_tilt)
	var now := {}
	for tree: Node3D in get_tree().get_nodes_in_group("harvestable"):
		if Vector2(tree.global_position.x - _goal.x, tree.global_position.z - _goal.z).length() > _far + 6.0:
			continue
		for visual: MeshInstance3D in tree.find_children("*", "MeshInstance3D", true, false):
			var mesh := visual.mesh
			if mesh == null or mesh.get_surface_count() != 2 or not Props.is_leaves(mesh.surface_get_material(1)):
				continue
			var crown: AABB = (visual.global_transform * Props.leaf_box(mesh)).grow(CLEAR)
			if crown.intersects_segment(_goal + look.z * _far, _goal) != null:
				now[visual] = true
				if visual.get_surface_override_material(1) != _no_leaves:
					_bare[visual] = visual.get_surface_override_material(1)
					visual.set_surface_override_material(1, _no_leaves)
	for visual: Variant in _bare.keys():
		if not now.has(visual):
			if is_instance_valid(visual):
				visual.set_surface_override_material(1, _bare[visual])
			_bare.erase(visual)


# --- What the crosshair hits ------------------------------------------------

## Like _cast_ray() of building.gd, but it passes what is not drawn, trees and living things.
func cast_ray() -> Dictionary:
	var camera: Camera3D = _player.get_camera()
	var centre := camera.get_viewport().get_visible_rect().size * 0.5
	var from := camera.project_ray_origin(centre)
	var way := camera.project_ray_normal(centre)
	var skip: Array[RID] = [_player.get_rid()]
	var hit := {}
	for i in HITS:
		hit = get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + way * _building.RAY_LENGTH, 1, skip))
		if hit.is_empty() or _is_seen(hit["collider"]):
			break
		skip.append(hit["rid"])
		hit = {}
	var length: float = from.distance_to(hit["position"]) if not hit.is_empty() else _building.RAY_LENGTH
	if not hit.is_empty() and not reaches(hit["position"]):
		hit = {}
	return { "from": from, "way": way, "length": length, "hit": hit }


func _is_seen(body: Object) -> bool:
	return body is Node3D and body.is_visible_in_tree() and not body is CharacterBody3D and not body.is_in_group("harvestable")
