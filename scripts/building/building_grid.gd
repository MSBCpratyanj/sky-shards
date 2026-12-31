extends RefCounted
## The snap grid of one building: which place holds what, what may go where, and what falls
## when a part is taken away. No nodes and no graphics, so it is easy to test.
##
## A place is a Vector4i(x, storey, z, kind). Kinds: FLOOR is the bottom of a cell, SPACE is the
## room inside it, EDGE_X is its side towards +x and EDGE_Z its side towards +z.

enum { FLOOR, EDGE_X, EDGE_Z, SPACE }

const TILE := 3.0 ## metres between cell centres
const STOREY := 2.5
const SIDES: Array[Vector3i] = [Vector3i(0, 0, 1), Vector3i(1, 0, 0), Vector3i(0, 0, -1), Vector3i(-1, 0, 0)]
const NEEDS := {
	"floor": "Needs a wall below or a floor beside it", "wall": "Needs a floor or a wall below",
	"stairs": "Needs a floor below", "tower": "Needs a floor below", "roof": "Needs a wall below or a roof beside it",
}

var parts := {} ## Vector4i -> { slot, turn, holds }


## The place kinds that a part of this slot type can use.
static func kinds(slot: String) -> Array[int]:
	match slot:
		"wall": return [EDGE_X, EDGE_Z]
		"stairs", "roof", "tower": return [SPACE]
	return [FLOOR]


static func transform_of(place: Vector4i, turn: int) -> Transform3D:
	var at := Vector3(place.x * TILE, place.y * STOREY, place.z * TILE)
	match place.w:
		EDGE_X: return Transform3D(Basis(Vector3.UP, PI * 0.5 + PI * (turn % 2)), at + Vector3(TILE * 0.5, 0, 0))
		EDGE_Z: return Transform3D(Basis(Vector3.UP, PI * (turn % 2)), at + Vector3(0, 0, TILE * 0.5))
	return Transform3D(Basis(Vector3.UP, PI * 0.5 * (turn % 4)), at)


## The direction in which stairs with this turn go up. Must match transform_of.
static func uphill(turn: int) -> Vector3i:
	return SIDES[(turn + 2) % 4]


static func walls_of(x: int, y: int, z: int) -> Array[Vector4i]:
	return [Vector4i(x, y, z, EDGE_Z), Vector4i(x, y, z, EDGE_X), Vector4i(x, y, z - 1, EDGE_Z), Vector4i(x - 1, y, z, EDGE_X)]


func add(place: Vector4i, slot: String, turn: int, holds := false) -> void:
	parts[place] = { "slot": slot, "turn": turn, "holds": holds }


## Why a part cannot go there, or "" if it can. Knows nothing about the ground or the player.
func problem(place: Vector4i, slot: String, turn := 0) -> String:
	if parts.has(place):
		return "Something is already here"
	var above := Vector4i(place.x, place.y + 1, place.z, FLOOR)
	if slot in ["stairs", "tower"] and parts.has(above):
		return "The space above must be open"
	if place.w == FLOOR and _slot(Vector4i(place.x, place.y - 1, place.z, SPACE)) in ["stairs", "tower"]:
		return "This would block the way up"
	if slot == "base":
		return "" if place.y == 0 else "Foundations stand on the ground"
	return "" if _is_held(place, slot, parts) else NEEDS[slot]


## Everything that is no longer connected to a foundation.
func loose() -> Array[Vector4i]:
	var held := {}
	var waiting := parts.keys()
	var progress := true
	while progress:
		progress = false
		var left := []
		for place: Vector4i in waiting:
			if parts[place]["slot"] == "base" or _is_held(place, parts[place]["slot"], held):
				held[place] = parts[place]
				progress = true
			else:
				left.append(place)
		waiting = left
	var result: Array[Vector4i] = []
	result.assign(waiting)
	return result


func _is_held(place: Vector4i, slot: String, by: Dictionary) -> bool:
	var x := place.x
	var y := place.y
	var z := place.z
	match slot:
		"floor":
			for side in SIDES:
				if by.has(Vector4i(x + side.x, y, z + side.z, FLOOR)):
					return true
				var steps := Vector4i(x + side.x, y - 1, z + side.z, SPACE)
				if by.has(steps) and by[steps]["slot"] == "stairs" and uphill(by[steps]["turn"]) == -side:
					return true
			return _on_wall(x, y, z, by)
		"wall":
			var beside := Vector4i(x + 1, y, z, FLOOR) if place.w == EDGE_X else Vector4i(x, y, z + 1, FLOOR)
			var below := Vector4i(x, y - 1, z, place.w)
			return by.has(Vector4i(x, y, z, FLOOR)) or by.has(beside) or (by.has(below) and by[below]["holds"])
		"roof":
			for side in SIDES:
				var next := Vector4i(x + side.x, y, z + side.z, SPACE)
				if by.has(next) and by[next]["slot"] == "roof":
					return true
			return _on_wall(x, y, z, by)
	return by.has(Vector4i(x, y, z, FLOOR)) # stairs, tower


func _on_wall(x: int, y: int, z: int, by: Dictionary) -> bool:
	for wall in walls_of(x, y - 1, z):
		if by.has(wall) and by[wall]["holds"]:
			return true
	return false


func _slot(place: Vector4i) -> String:
	return parts[place]["slot"] if parts.has(place) else ""
