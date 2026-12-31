extends Node
## Rebuilds parts in the next better material where they stand: wood in stone, stone in crystal. The material key, held for a
## moment on such a part, does it; as long as it stays down, every other part that can become the same comes along when it
## comes under the crosshair, so a whole wall takes one sweep. With a crystal part in the hands wood becomes crystal at once.
## A short press still changes the material of the part in the hands.
##
## It costs what taking the part down and building it anew would: what is missing is paid, the rest comes back. There is no
## way back, or a sweep over a house could undo it by accident. The body stays the same one, so everything that knows it
## (neighbours, what stands on it, its door, fires, beds, gardens and their contents) goes on as before.

const Shapes = preload("res://scripts/building/part_shapes.gd")
const Machines = preload("res://scripts/machines/machine_shapes.gd")
const Keys = preload("res://scripts/core/keys.gd")

const ORDER: Array[String] = ["wood", "stone", "crystal"]
const SHINE := 8.0 ## metres around crystal parts in which their light works
const PLENTY := 12 ## so many of them around the player do all they can
const COMFORT := 1.0 ## then health and stamina come back faster by this share
const TAP := 0.25 ## seconds; a shorter press changes the material in the hands
const HOLD := 0.6 ## until the first part is rebuilt
const NEXT := 0.14 ## for each one after it

var hud: Node ## for the hint at the crosshair; null in small tests

var _building: Node3D
var _down := false # the key went down on a part that can be rebuilt
var _done := 0 # parts since then
var _for := 0.0
var _part: Node3D
var _shining := PackedVector3Array() # where parts of crystal are
var _look_again := true
var _to := "" # the material of this sweep


func setup(building: Node3D) -> void:
	_building = building
	for change: Signal in [building.built, building.unbuilt, building.improved]:
		change.connect(func(_a: Variant, _b: Variant = null) -> void: look_again())


func _ready() -> void:
	var timer := Timer.new()
	timer.wait_time = 1.0
	timer.autostart = true
	timer.timeout.connect(_comfort)
	add_child(timer)


# --- What crystal does ------------------------------------------------------

## The parts have changed.
func look_again() -> void:
	_look_again = true


## How many parts of crystal are close to a place, `most` at most.
func crystal_near(at: Vector3, most := PLENTY) -> int:
	if _look_again:
		_look_again = false
		_shining.clear()
		for part: Node3D in _building.placed_parts():
			if part.get_meta("style") == "crystal" and not part.is_queued_for_deletion():
				_shining.append(part.global_position)
	var sum := 0
	for place in _shining:
		if place.distance_squared_to(at) < SHINE * SHINE:
			sum += 1
			if sum >= most:
				break
	return sum


## Whether there is enough crystal here to keep night creatures away.
func glows(at: Vector3) -> bool:
	return crystal_near(at, PLENTY / 2) >= PLENTY / 2


func _comfort() -> void:
	var player: Node3D = _building._player
	if player:
		player.comfort = 1.0 + COMFORT * crystal_near(player.global_position + Vector3.UP) / PLENTY


# --- What it costs ----------------------------------------------------------

## The next better material that a part exists in, "" if it has the best.
func next(part: Node3D) -> String:
	if not is_instance_valid(part) or part.is_queued_for_deletion() or not part.has_meta("part"):
		return ""
	var styles: Dictionary = _building.definition(part.get_meta("part"))["styles"]
	for better in ORDER.slice(ORDER.find(part.get_meta("style")) + 1):
		if styles.has(better):
			return better
	return ""


## Whether a part can be rebuilt in this material, by default in the next better one.
func possible(part: Node3D, to := "") -> bool:
	var better := next(part)
	return better != "" and (to == "" or ORDER.find(to) >= ORDER.find(better) and _building.definition(part.get_meta("part"))["styles"].has(to))


## { pays, back }: what has to be added, and what is left over from the old part.
func price(part: Node3D, to := "") -> Dictionary:
	var before: Dictionary = _building.cost(part.get_meta("part"), part.get_meta("style"))
	var after: Dictionary = _building.cost(part.get_meta("part"), to if to != "" else next(part))
	var pays := {}
	var back := {}
	for thing: String in after:
		if int(after[thing]) > int(before.get(thing, 0)):
			pays[thing] = int(after[thing]) - int(before.get(thing, 0))
	for thing: String in before:
		if int(before[thing]) > int(after.get(thing, 0)):
			back[thing] = int(before[thing]) - int(after.get(thing, 0))
	return { "pays": pays, "back": back }


## Why it cannot be done now, "" if it can.
func problem(part: Node3D, to := "") -> String:
	if not possible(part, to):
		return "This part cannot be made any better"
	if _building.locked(_building.definition(part.get_meta("part"))) != "":
		return "Research %s first" % _building.locked(_building.definition(part.get_meta("part")))
	var short: String = _building.missing(price(part, to)["pays"])
	return "" if short == "" else "Not enough %s" % short


func improve(part: Node3D, to := "") -> bool:
	if problem(part, to) != "":
		return false
	to = to if to != "" else next(part)
	var cost := price(part, to)
	_building.pay(cost["pays"])
	for thing: String in cost["back"]:
		_building.inventory[thing] = _building.count(thing) + int(cost["back"][thing])
	_change(part, to)
	if part.has_meta("building"):
		_building._dress(part.get_meta("building"))
	_building.inventory_changed.emit()
	_building.part_placed.emit(_building._middle(part), _building._effect(part))
	_building.improved.emit(part)
	return true


## Another model and other solids for the same body.
func _change(part: Node3D, to: String) -> void:
	var shape: String = _building.definition(part.get_meta("part"))["shape"]
	var data := Shapes.get_shape(shape, to)
	var before: String = part.get_meta("style")
	_building._view.forget(part)
	part.set_meta("style", to)
	for child in part.get_children():
		if child is CollisionShape3D:
			part.remove_child(child)
			child.queue_free()
		elif child is MeshInstance3D and child.mesh == Shapes.get_shape("leg", before)["mesh"]:
			child.mesh = Shapes.get_shape("leg", to)["mesh"]
	for entry: Array in data["shapes"]:
		var collision := CollisionShape3D.new()
		collision.shape = entry[0]
		collision.transform = entry[1]
		part.add_child(collision)
	if part.has_node("Door"):
		for child in part.get_node("Door").get_children():
			if child is MeshInstance3D:
				child.mesh = Shapes.get_shape("door", door_style(to))["mesh"]
	var visual: MeshInstance3D = part.get_node("Visual")
	visual.mesh = Machines.world_mesh(shape, to) if Machines.has(shape) else data["mesh"]
	visual.create_tween().tween_property(visual, "scale", Vector3.ONE, 0.25).from(Vector3.ONE * 0.93).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Doors are of wood in a house of stone too.
static func door_style(style: String) -> String:
	return "crystal" if style == "crystal" else "wood"


# --- The key ----------------------------------------------------------------

## Called in each physics frame with the part under the crosshair while something is being built, null otherwise.
func work(part: Node3D, delta: float) -> void:
	var to := _to if _down else _wanted(part)
	var can := to != "" and possible(part, to)
	_hint(part if can else null, to)
	if Input.is_action_just_pressed("switch_material") and part_in_hands():
		if can:
			_down = true
			_to = to
			_done = 0
			_for = 0.0
			_part = part
		else:
			_building.switch_style()
	if not _down:
		return
	if not Input.is_action_pressed("switch_material") or not part_in_hands():
		_down = false
		_building.taking_down.emit(0.0)
		if _for < TAP and _done == 0 and part_in_hands():
			_building.switch_style()
		elif _done > 1:
			_building.message.emit("%d parts are of %s now" % [_done, _to])
		return
	if part != _part: # looking elsewhere starts again
		_part = part
		_for = minf(_for, TAP) if _done == 0 else 0.0
	_for += delta
	var wait := HOLD if _done == 0 else NEXT
	_building.taking_down.emit(clampf(_for / wait, 0.0, 1.0) if can and _done == 0 and _for > TAP else 0.0)
	if not can or _for < wait:
		return
	var reason := problem(part, _to)
	if improve(part, _to):
		_done += 1
		_for = 0.0
	else:
		_building.message.emit(reason)
		_down = false
		_building.taking_down.emit(0.0)


func part_in_hands() -> bool:
	return not _building.held().is_empty()


## What the key would make of this part.
func _wanted(part: Node3D) -> String:
	if part == null or not part_in_hands():
		return ""
	return "crystal" if _building.held()["style"] == "crystal" and possible(part, "crystal") else next(part)


func _hint(part: Node3D, to: String) -> void:
	if hud == null:
		return
	if part == null:
		hud.set_rows("upgrade", [])
		return
	var cost := price(part, to)
	var short: String = _building.missing(cost["pays"])
	if short != "":
		hud.set_rows("upgrade", [["", "In %s: not enough %s" % [to, short], 0, short, true]])
		return
	var text := "Hold to rebuild in %s (%s)" % [to, _list(cost["pays"])]
	hud.set_rows("upgrade", [[Keys.glyph("switch_material"), text, 0, "", false]])


static func _list(things: Dictionary) -> String:
	var texts := PackedStringArray()
	for thing: String in things:
		texts.append("%d %s" % [things[thing], thing])
	return ", ".join(texts)
