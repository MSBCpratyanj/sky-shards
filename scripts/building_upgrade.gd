extends Node
## Rebuilds wooden parts in stone where they stand. The material key, held for a moment on a wooden part, does it; as long
## as it stays down, every other wooden part that comes under the crosshair follows, so a whole wall takes one sweep.
## A short press still changes the material of the part in the hands.
##
## It costs what taking the part down and building it in stone would: the stone is paid, the wood comes back. There is no
## way back to wood, or a sweep over a house could undo it by accident. The body stays the same one, so everything that
## knows it (neighbours, what stands on it, its door, fires, beds, gardens and their contents) goes on as before.

const Shapes = preload("res://scripts/part_shapes.gd")
const Machines = preload("res://scripts/machine_shapes.gd")
const Keys = preload("res://scripts/keys.gd")

const FROM := "wood"
const TO := "stone"
const TAP := 0.25 ## seconds; a shorter press changes the material in the hands
const HOLD := 0.6 ## until the first part is rebuilt
const NEXT := 0.14 ## for each one after it

var hud: Node ## for the hint at the crosshair; null in small tests

var _building: Node3D
var _down := false # the key went down on a part that can be rebuilt
var _done := 0 # parts since then
var _for := 0.0
var _part: Node3D


func setup(building: Node3D) -> void:
	_building = building


# --- What it costs ----------------------------------------------------------

## Whether a part exists in the better material too.
func possible(part: Node3D) -> bool:
	return is_instance_valid(part) and not part.is_queued_for_deletion() and part.get_meta("style") == FROM and _building.definition(part.get_meta("part"))["styles"].has(TO)


## { pays, back }: what has to be added, and what is left over from the old part.
func price(part: Node3D) -> Dictionary:
	var before: Dictionary = _building.cost(part.get_meta("part"), FROM)
	var after: Dictionary = _building.cost(part.get_meta("part"), TO)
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
func problem(part: Node3D) -> String:
	if not possible(part):
		return "Only wooden parts can be rebuilt in stone"
	if _building.locked(_building.definition(part.get_meta("part"))) != "":
		return "Research %s first" % _building.locked(_building.definition(part.get_meta("part")))
	var short: String = _building.missing(price(part)["pays"])
	return "" if short == "" else "Not enough %s" % short


func improve(part: Node3D) -> bool:
	if problem(part) != "":
		return false
	var cost := price(part)
	_building.pay(cost["pays"])
	for thing: String in cost["back"]:
		_building.inventory[thing] = _building.count(thing) + int(cost["back"][thing])
	_change(part)
	if part.has_meta("building"):
		_building._dress(part.get_meta("building"))
	_building.inventory_changed.emit()
	_building.part_placed.emit(_building._middle(part), _building._effect(part))
	_building.improved.emit(part)
	return true


## Another model and other solids for the same body.
func _change(part: Node3D) -> void:
	var shape: String = _building.definition(part.get_meta("part"))["shape"]
	var data := Shapes.get_shape(shape, TO)
	_building._view.forget(part)
	part.set_meta("style", TO)
	for child in part.get_children():
		if child is CollisionShape3D:
			part.remove_child(child)
			child.queue_free()
		elif child is MeshInstance3D and child.mesh == Shapes.get_shape("leg", FROM)["mesh"]:
			child.mesh = Shapes.get_shape("leg", TO)["mesh"]
	for entry: Array in data["shapes"]:
		var collision := CollisionShape3D.new()
		collision.shape = entry[0]
		collision.transform = entry[1]
		part.add_child(collision)
	var visual: MeshInstance3D = part.get_node("Visual")
	visual.mesh = Machines.world_mesh(shape, TO) if Machines.has(shape) else data["mesh"]
	visual.create_tween().tween_property(visual, "scale", Vector3.ONE, 0.25).from(Vector3.ONE * 0.93).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# --- The key ----------------------------------------------------------------

## Called in each physics frame with the part under the crosshair while something is being built, null otherwise.
func work(part: Node3D, delta: float) -> void:
	var can := part != null and possible(part)
	_hint(part if can else null)
	if Input.is_action_just_pressed("switch_material") and part_in_hands():
		if can:
			_down = true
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
			_building.message.emit("%d parts are of stone now" % _done)
		return
	if part != _part: # looking elsewhere starts again
		_part = part
		_for = minf(_for, TAP) if _done == 0 else 0.0
	_for += delta
	var wait := HOLD if _done == 0 else NEXT
	_building.taking_down.emit(clampf(_for / wait, 0.0, 1.0) if can and _done == 0 and _for > TAP else 0.0)
	if not can or _for < wait:
		return
	var reason := problem(part)
	if improve(part):
		_done += 1
		_for = 0.0
	else:
		_building.message.emit(reason)
		_down = false
		_building.taking_down.emit(0.0)


func part_in_hands() -> bool:
	return not _building.held().is_empty()


func _hint(part: Node3D) -> void:
	if hud == null:
		return
	if part == null:
		hud.set_rows("upgrade", [])
		return
	var cost := price(part)
	var short: String = _building.missing(cost["pays"])
	if short != "":
		hud.set_rows("upgrade", [["", "In stone: not enough %s" % short, 0, short, true]])
		return
	var text := "Hold to rebuild in stone (%s)" % _list(cost["pays"])
	hud.set_rows("upgrade", [[Keys.glyph("switch_material"), text, 0, "", false]])


static func _list(things: Dictionary) -> String:
	var texts := PackedStringArray()
	for thing: String in things:
		texts.append("%d %s" % [things[thing], thing])
	return ", ".join(texts)
