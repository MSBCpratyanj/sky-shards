extends Node3D
## Pulling islands home with an anchor tower. Using a tower lets the player choose an island,
## then a place on the shore of home; the hook flies out and the chain pulls the island there.
## The islands are world_sky_island.gd; hologram, hook and chain are drawn by anchor_view.gd.

signal message(text: String)
signal prompt_changed(rows: Array) ## the lines beside the crosshair, see hud.gd
signal hooked(at: Vector3)
signal pulling(at: Vector3) ## a few times per second, somewhere under the moving island
signal docked(island: Node3D, seam: PackedVector3Array)

enum Step { IDLE, ISLAND, PLACE, THROW, PULL }

const Controls = preload("res://scripts/core/controls.gd")
const Keys = preload("res://scripts/core/keys.gd")
const SkyIsland = preload("res://scripts/world/world_sky_island.gd")
const View = preload("res://scripts/world/anchor_view.gd")

const REACH := 1000.0
const LOOKOUT := 10.0 ## height above the tower's floor from which the player looks around
const LEASH := 10.0 ## how far the player may walk from the tower while choosing
const OVERLAP := 3.3 ## metres that a docked island reaches over the shore, so its edge is walkable
const APPROACH := 9.5 ## the last metres are straight and slow
const HOOK_SPEED := 190.0
const PULL_SPEED := 26.0
const PULL_TIME := Vector2(12.0, 30.0)
const COMPLETE := 0.72 ## of the way: from here on the island gets everything that one sees from close by
const CLEAR := 85.0 ## metres above the ground of the others for an island that has to pass over them

var step := Step.IDLE
var island: SkyIsland ## the chosen one
var goal := Transform3D.IDENTITY ## where it will be

var sky: Node ## makes pulling cheaper on some days
var wrecks: Node ## a visitor can be in the way
var ruins: Node ## see ruins.gd; it lies behind each island and has to face away from home

var _player: CharacterBody3D
var _world: Node3D
var _building: Node3D
var _view: View
var _tower: Node3D
var _rows: Array = []
var _fresh := false
var _time := 0.0
var _length := 1.0 # seconds that the current step takes
var _dust := 0.0
var _hook := Vector3.ZERO # on the island
var _hook_angle := 0.0
var _path := {}


func setup(player: CharacterBody3D, world: Node3D, building: Node3D) -> void:
	_player = player
	_world = world
	_building = building


func _ready() -> void:
	_view = View.new()
	add_child(_view)
	_building.tower_used.connect(use)


## Starts choosing with this tower.
func use(tower: Node3D) -> void:
	if step != Step.IDLE:
		return
	if _world.sky_islands.all(func(i: SkyIsland) -> bool: return i.docked or i.outer):
		message.emit("There are no more islands to pull")
		return
	_tower = tower
	_fresh = true
	_building.busy = true
	step = Step.ISLAND
	_player.look_from(tower.global_position + Vector3.UP * LOOKOUT)


## Whether it is paid for and on its way to `goal`.
func is_pulling(which: SkyIsland) -> bool:
	return which == island and (step == Step.THROW or step == Step.PULL)


func cancel() -> void:
	if step == Step.ISLAND or step == Step.PLACE:
		_finish()


func _finish() -> void:
	step = Step.IDLE
	_player.look_from(Vector3.INF)
	island = null
	_building.busy = false
	_view.clear()
	_show([])


func _physics_process(_delta: float) -> void:
	if step == Step.PULL and Controls.active() and Input.get_vector("move_left", "move_right", "move_forward", "move_back") != Vector2.ZERO:
		_player.look_from(Vector3.INF) # whoever wants to walk need not watch
	if step != Step.ISLAND and step != Step.PLACE:
		return
	if not is_instance_valid(_tower) or _tower.is_queued_for_deletion() or _player.global_position.distance_to(_tower.global_position) > LEASH:
		cancel()
		return
	var click := Controls.active() and not _fresh and (Input.is_action_just_pressed("place_block") or Input.is_action_just_pressed("break_block"))
	_fresh = not Controls.active() # the click that closes a menu does not count
	if Controls.active() and Input.is_action_just_pressed("empty_hands"):
		cancel()
	elif step == Step.ISLAND:
		_choose_island(click)
	else:
		_choose_place(click)


func _process(delta: float) -> void:
	if step == Step.THROW:
		_time += delta
		var to := island.global_transform * _hook
		_view.show_chain(_ring(), _ring().lerp(to, minf(_time / _length, 1.0)), 0.06, 0.0)
		if _time >= _length:
			_start_pull()
	elif step == Step.PULL:
		_time += delta
		var t := minf(_time / _length, 1.0)
		island.global_transform = place_on_path(_path, t)
		if t > COMPLETE and island.land:
			island.land.complete()
		_view.show_chain(_ring(), island.global_transform * _hook, 0.02 + 0.04 * (1.0 - smoothstep(0.0, 0.08, t)), 1.0)
		_dust -= delta
		if _dust <= 0.0:
			_dust = 0.35
			pulling.emit(island.global_transform * (Vector3(randf_range(-0.6, 0.6), 0.0, randf_range(-0.6, 0.6)) * island.radius + Vector3.DOWN * island.depth * 0.45))
		if t >= 1.0:
			_arrive()


# --- Choosing ---------------------------------------------------------------

func _choose_island(click: bool) -> void:
	var camera: Camera3D = _player.get_camera()
	var way := -camera.global_basis.z
	var best := 0.0
	island = null
	for option: SkyIsland in _world.sky_islands:
		var to := option.global_position + Vector3.DOWN * option.depth * 0.25 - camera.global_position
		var spare := asin(minf(option.radius / to.length(), 1.0)) + 0.05 - way.angle_to(to)
		if not option.docked and not option.outer and spare > best:
			best = spare
			island = option
	_view.mark(island)
	if island == null:
		_show([["mouse_right", "Look at a drifting island", 0, "", true], [Keys.glyph("empty_hands"), "Cancel", 0, "", false]])
		return
	var distance := _ring().distance_to(island.global_position)
	if distance > REACH * (1.0 + _building.bonus("anchor_reach")):
		_show([["mouse_right", "%s is too far away" % island.title, 0, "", true], [Keys.glyph("empty_hands"), "Cancel", 0, "", false]])
		return
	_show([["mouse_right", "Choose %s (%d m away, %s)" % [island.title, roundi(distance), _price_text()], 0, "", false], [Keys.glyph("empty_hands"), "Cancel", 0, "", false]])
	if click:
		step = Step.PLACE
		_view.mark(null)


func _choose_place(click: bool) -> void:
	goal = dock_place(island, _shore_angle())
	var path := make_path(island, goal)
	var trouble := problem(island, goal, path)
	_view.show_goal(island.shell, goal, trouble == "")
	var rows := [["mouse_right", trouble if trouble != "" else "Pull %s here (%s)" % [island.title, _price_text()], 0, "", trouble != ""]]
	rows.append_array([[Keys.glyph("empty_hands"), "Cancel", 0, "", false]])
	_show(rows)
	if not click:
		return
	if trouble != "":
		message.emit(trouble)
	else:
		_throw(path)


## The headland of home nearest to where the player looks.
func _shore_angle() -> float:
	var at := Vector2(_player.get_camera().global_position.x, _player.get_camera().global_position.z)
	var back: Vector3 = _player.get_camera().global_basis.z
	var way := -Vector2(back.x, back.z).normalized()
	var along := at.dot(way)
	var ring: float = _world.land.radius
	return _world.berth((at + way * (sqrt(maxf(along * along - at.length_squared() + ring * ring, 0.0)) - along)).angle())


## Where an island ends up at this part of the shore. The side that is hooked will face home.
func dock_place(which: SkyIsland, angle: float) -> Transform3D:
	var side := _hook_side(which)
	var out := Vector2.from_angle(angle)
	var distance: float = _world.home_rim(angle) + which.rim(side) - OVERLAP
	var middle := out * distance
	var place := Transform3D(Basis(Vector3.UP, side - angle - PI), Vector3(middle.x, 0.0, middle.y))
	# Level with the ground of home, on average along the seam.
	var lift := 0.0
	var line: float = _world.home_rim(angle) - OVERLAP * 0.5
	for i in 5:
		var p := out * line + out.orthogonal() * (i - 2) * 1.4
		var local := place.affine_inverse() * Vector3(p.x, 0.0, p.y)
		lift += (_world.ground_height(p.x, p.y) - which.height_at(local.x, local.z)) / 5.0
	place.origin.y = lift
	return place


## Direction on the island (not turned with it) from its middle to the tower.
func _hook_side(which: SkyIsland) -> float:
	if is_finite(which.front):
		return which.front
	if ruins and ruins.of(which.info["id"]):
		return wrapf(ruins.of(which.info["id"]).angle + PI, -PI, PI)
	var from := which.to_local(_tower.global_position if is_instance_valid(_tower) else Vector3.ZERO)
	return atan2(from.z, from.x)


## Why an island cannot be pulled to `place`, or "".
func problem(which: SkyIsland, place: Transform3D, path: Dictionary) -> String:
	for other: SkyIsland in _world.sky_islands:
		if other == which or not other.docked:
			continue
		if too_close(which, place, other):
			return "%s is already there" % other.title
		if ruins and ruins.gap(ruins.circles(which, place), ruins.circles(other, other.global_transform)) < -1.0:
			return "The ruin of %s is in the way" % other.title
	if wrecks and ruins and wrecks.has_method("blocks") and wrecks.blocks(ruins.circles(which, place)):
		return "The visitor is in the way. It leaves again"
	var stops: Array[Transform3D] = [place.affine_inverse()]
	for i in 30:
		stops.append(place_on_path(path, i / 30.0).affine_inverse())
	for part: Node3D in _building.placed_parts():
		for stop in stops:
			var at := stop * part.global_position
			if _flat(at) < which.rim(atan2(at.z, at.x)) + 1.5 and at.y < 7.0 and at.y > -which.depth * (1.0 - _flat(at) / which.radius) - 5.0:
				return "%s is in the way" % _building.definition(part.get_meta("part"))["name"]
	for resource: String in which.info["price"]:
		if int(_building.inventory.get(resource, 0)) < price(which, resource):
			return "Not enough %s (needs %s)" % [resource, _price_text(which)]
	return ""


## Whether an island would touch another one if it was at `place`.
func too_close(which: SkyIsland, place: Transform3D, other: SkyIsland) -> bool:
	var apart := _flat(other.global_position - place.origin)
	if apart > other.radius + which.radius:
		return false
	# Their outlines are uneven: what counts is the way from middle to middle and a little to both sides.
	var there := place.affine_inverse() * other.global_position
	var here := other.global_transform.affine_inverse() * place.origin
	for i in range(-6, 7):
		var turn := i * 0.07
		var out := Vector2.from_angle(atan2(there.z, there.x) + turn)
		var p := place * (Vector3(out.x, 0, out.y) * which.rim(out.angle()))
		var q := other.global_transform.affine_inverse() * p
		if _flat(q) < other.rim(atan2(q.z, q.x)) + 1.0:
			return true
	return _flat(here) < 1.0


func price(which: SkyIsland, resource: String) -> int:
	return ceili(int(which.info["price"][resource]) * (1.0 - _building.bonus("anchor_price")) * (1.0 - discount(which)))


func discount(which: SkyIsland) -> float:
	return clampf(sky.pull_discount(which.info["id"]), 0.0, 0.9) if sky and sky.has_method("pull_discount") else 0.0


func _price_text(which: SkyIsland = island) -> String:
	var texts := PackedStringArray()
	for resource: String in which.info["price"]:
		texts.append("%d %s" % [price(which, resource), resource])
	return ", ".join(texts)


# --- Path -------------------------------------------------------------------

## An arc around home, so the island never passes through it, then straight in. It goes the
## short way, unless a docked island is there; if both ways are blocked it goes over the top.
func make_path(which: SkyIsland, place: Transform3D) -> Dictionary:
	var from := which.global_transform
	var start := Vector2(from.origin.x, from.origin.z)
	var end := Vector2(place.origin.x, place.origin.z)
	var turn := angle_difference(start.angle(), end.angle())
	var path := { "from": from, "to": place, "side": _hook_side(which), "tower": _ring(),
			"start": start, "end": end, "turn": turn, "over": 0.0 }
	if _is_blocked(which, path):
		path["turn"] = turn - TAU * signf(turn)
		if _is_blocked(which, path):
			path["turn"] = turn
			path["over"] = which.depth * 0.8 + CLEAR
	return path


func _is_blocked(which: SkyIsland, path: Dictionary) -> bool:
	for other: SkyIsland in _world.sky_islands:
		if other == which:
			continue
		for i in 24: # the end has its own check
			var at := place_on_path(path, i / 24.0)
			if too_close(which, at, other):
				return true
			if ruins and ruins.gap(ruins.circles(which, at), ruins.circles(other, other.global_transform)) < 0.0:
				return true
	return false


func place_on_path(path: Dictionary, t: float) -> Transform3D:
	var near := smoothstep(0.0, 0.75, t)
	var last := smoothstep(0.55, 1.0, t)
	var start: Vector2 = path["start"]
	var end: Vector2 = path["end"]
	var angle: float = start.angle() + path["turn"] * smoothstep(0.0, 0.8, t)
	var distance: float = end.length() + APPROACH * (1.0 - last) + (start.length() - end.length() - APPROACH) * (1.0 - near)
	var from: Transform3D = path["from"]
	var to: Transform3D = path["to"]
	var height := to.origin.y + 0.8 * (1.0 - last) + (from.origin.y - to.origin.y - 0.8) * (1.0 - near)
	height += path["over"] * smoothstep(0.0, 0.3, t) * smoothstep(0.85, 0.6, t)
	var at := Vector3(cos(angle) * distance, height, sin(angle) * distance)
	# The hooked side points to the tower, and to the middle of home at the end.
	var tower: Vector3 = path["tower"]
	var facing: float = path["side"] - atan2(tower.z - at.z, tower.x - at.x)
	facing = lerp_angle(from.basis.get_euler().y, facing, smoothstep(0.0, 0.3, t))
	facing = lerp_angle(facing, to.basis.get_euler().y, smoothstep(0.35, 0.95, t))
	# It sways a little on the chain.
	var sway := smoothstep(0.0, 0.1, t) * smoothstep(1.0, 0.8, t) * 0.03
	var tilt := Basis(Vector3(1, 0, 0), sin(t * 31.0) * sway) * Basis(Vector3(0, 0, 1), cos(t * 23.0) * sway)
	return Transform3D(tilt * Basis(Vector3.UP, facing), at)


# --- Pulling ----------------------------------------------------------------

func _throw(path: Dictionary) -> void:
	for resource: String in island.info["price"]:
		_building.inventory[resource] -= price(island, resource)
	_building.inventory_changed.emit()
	_path = path
	_hook_angle = path["side"]
	var shore := island.rim(_hook_angle) * 0.97
	_hook = Vector3(cos(_hook_angle) * shore, -1.6, sin(_hook_angle) * shore)
	_length = _ring().distance_to(island.global_transform * _hook) / HOOK_SPEED
	_time = 0.0
	step = Step.THROW
	_view.mark(null)
	_show([])


func _start_pull() -> void:
	var length := 0.0
	for i in 40:
		length += place_on_path(_path, i / 40.0).origin.distance_to(place_on_path(_path, (i + 1) / 40.0).origin)
	_length = clampf(length / PULL_SPEED, PULL_TIME.x, PULL_TIME.y) / (1.0 + _building.bonus("anchor_speed"))
	_time = 0.0
	step = Step.PULL
	if ruins:
		ruins.make_room(island, _path["to"])
	hooked.emit(island.global_transform * _hook)
	message.emit("Got it! %s is on its way" % island.title)


func _arrive() -> void:
	island.global_transform = _path["to"]
	island.dock()
	var angle: float = _path["end"].angle()
	var out := Vector2.from_angle(angle)
	var seam := PackedVector3Array()
	for i in 7:
		var p: Vector2 = out * (_world.home_rim(angle) - OVERLAP * 0.5) + out.orthogonal() * (i - 3) * 1.8
		seam.append(Vector3(p.x, _world.ground_height(p.x, p.y) + 0.2, p.y))
	var arrived := island
	_finish()
	message.emit("%s is now part of your home" % arrived.title)
	docked.emit(arrived, seam)


# --- Helpers ----------------------------------------------------------------

## Where the chain leaves the tower.
func _ring() -> Vector3:
	return _tower.global_transform * Vector3(0, 3.95, 0) if is_instance_valid(_tower) else Vector3(0, 5, 0)


func _show(rows: Array) -> void:
	if rows != _rows:
		_rows = rows
		prompt_changed.emit(rows)


static func _flat(at: Vector3) -> float:
	return Vector2(at.x, at.z).length()
