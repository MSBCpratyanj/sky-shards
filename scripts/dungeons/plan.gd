extends RefCounted
## Which rooms a dungeon has and where they lie. Everything follows from the dice of the isle and from how often its boss
## was beaten, so the arrangement need not be saved. Pure: no nodes, so the tests can look at hundreds of them.
##
## A plan is a chain of cells: the entrance hall, then ways and rooms in turn, the hall with the great door, the court and
## the treasure. Each cell is a box with its own frame, see mason.gd. Secret chambers hang on the side of a way.

const Mason = preload("res://scripts/dungeons/mason.gd")

const KINDS := {
	"hall": preload("res://scripts/dungeons/rooms/hall.gd"),
	"way": preload("res://scripts/dungeons/rooms/way.gd"),
	"light": preload("res://scripts/dungeons/rooms/light.gd"),
	"weights": preload("res://scripts/dungeons/rooms/weights.gd"),
	"water": preload("res://scripts/dungeons/rooms/water.gd"),
	"leaps": preload("res://scripts/dungeons/rooms/leaps.gd"),
	"song": preload("res://scripts/dungeons/rooms/song.gd"),
	"guards": preload("res://scripts/dungeons/rooms/guards.gd"),
	"secret": preload("res://scripts/dungeons/rooms/secret.gd"),
	"goal": preload("res://scripts/dungeons/rooms/goal.gd"),
	"court": preload("res://scripts/dungeons/rooms/court.gd"),
	"treasure": preload("res://scripts/dungeons/rooms/treasure.gd"),
}
const PUZZLES: Array[String] = ["light", "weights", "water", "leaps", "song", "guards"]
const GREAT_DOOR := Vector2(5.2, 6.4)
const WAY := Vector2(4.6, 4.8) ## width and height of the walls


## The arrangement for these dice. `clears`: how often it was finished before. `only`: exactly these rooms, for tests.
static func make(dice: int, clears: int, level: int, rules := {}, only: Array = []) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = dice * 31 + clears * 104729 + 7
	var hard := clampf((level - 6.0) / 20.0 + clears * 0.15, 0.0, 1.0)
	var span: Array = rules.get("rooms", {}).get("first" if clears == 0 and level < 12 else "more", [3, 4])
	var kinds := pick(rng, rng.randi_range(int(span[0]), int(span[1]))) if only.is_empty() else only
	var rooms: Array[Dictionary] = []
	for kind: String in kinds:
		var one := {}
		while one.is_empty(): # seldom a room finds nothing that can be solved with these dice
			one = KINDS[kind].design(rng, hard)
		one["kind"] = kind
		one["gated"] = true
		one["number"] = rooms.size()
		rooms.append(one)
	for attempt in 60:
		var own := RandomNumberGenerator.new()
		own.seed = rng.seed + attempt * 7717
		var cells := _chain(own, rooms, attempt < 59, clears)
		if not cells.is_empty():
			return { "cells": cells, "rooms": rooms.size(), "kinds": kinds, "hard": hard, "attempt": attempt }
	return {}


## Different rooms in a good order: never two of the same, and a fight never first.
static func pick(rng: RandomNumberGenerator, count: int) -> Array:
	var pool := PUZZLES.duplicate()
	var list := []
	for i in clampi(count, 3, 5):
		var k := rng.randi_range(0, pool.size() - 1)
		if i == 0:
			while pool[k] == "guards":
				k = rng.randi_range(0, pool.size() - 1)
		list.append(pool.pop_at(k))
	return list


## The cells with their places, or nothing if they would run into each other.
static func _chain(rng: RandomNumberGenerator, rooms: Array[Dictionary], turns: bool, clears: int) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	var add := func(cell: Dictionary) -> bool:
		var own: Dictionary = cell.duplicate(true)
		own["index"] = list.size()
		own["seed"] = rng.randi() & 0xffffff
		if list.is_empty():
			own["at"] = Vector3.ZERO
			own["turn"] = 0
		else:
			_join(own, list[-1], list[-1]["exit"])
			own["in"] = _size_of(list[-1]["exit"])
		if not fits(own, list):
			return false
		list.append(own)
		return true
	if not add.call(_cell("hall", 15.0, 14.0, 6.6)):
		return []
	var hidden := rng.randi_range(0, rooms.size() - 1)
	var hidden_too := rng.randi_range(0, rooms.size() - 1) if clears > 0 else -1
	for i in rooms.size() + 1:
		var last := i == rooms.size()
		for way: Dictionary in _ways(rng, turns, i == hidden or i == hidden_too and not last, i > 0):
			if not add.call(way):
				return []
			if way["data"].get("secret", "") != "":
				var chamber := _cell("secret", 7.6, 7.0, 4.9)
				chamber["index"] = 100 + list[-1]["index"]
				chamber["seed"] = rng.randi() & 0xffffff
				chamber["data"] = { "way": list[-1]["index"] }
				_join(chamber, list[-1], [way["data"]["secret"], way["d"] * 0.5, 0.0])
				if not fits(chamber, list):
					return []
				list[-1]["chamber"] = chamber
		if not last and not add.call(rooms[i]):
			return []
	var goal := _cell("goal", 19.0, 14.0, 9.0)
	goal["exit"] = ["back", 0.0, 0.0, GREAT_DOOR]
	goal["gated"] = true
	goal["data"] = { "kinds": rooms.map(func(room: Dictionary) -> String: return room["kind"]) }
	var court := _cell("court", 54.0, 54.0, 10.0)
	court["exit"] = ["back", 0.0, 0.0]
	court["gated"] = true
	for cell: Dictionary in [goal, court, _cell("treasure", 13.0, 13.0, 6.4)]:
		if not add.call(cell):
			return []
	return list


static func _cell(kind: String, w: float, d: float, h: float) -> Dictionary:
	return { "kind": kind, "w": w, "d": d, "h": h, "exit": ["back", 0.0, 0.0], "data": {} }


## The way between two rooms: straight, around a corner or over stairs, sometimes with a trap or a secret at its side.
static func _ways(rng: RandomNumberGenerator, turns: bool, secret: bool, trapped: bool) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	var way := func(long: float, extra := {}) -> Dictionary:
		var cell := _cell("way", WAY.x, long, WAY.y)
		cell["data"] = extra
		return cell
	var trap := ["jets", "blocks"][rng.randi_range(0, 1)] as String if trapped and rng.randf() < 0.75 else ""
	if turns and rng.randf() < 0.62:
		var side := "left" if rng.randf() < 0.5 else "right"
		list.append(way.call(5.0))
		var corner := _cell("way", 6.0, 6.0, WAY.y)
		corner["exit"] = [side, 3.0, 0.0]
		corner["data"] = { "corner": true }
		list.append(corner)
	if trap != "":
		list.append(way.call(13.2, { "trap": trap }))
	elif rng.randf() < 0.6:
		var rise := 2.4 if rng.randf() < 0.5 else -2.4
		var stairs: Dictionary = way.call(9.0, { "rise": rise })
		stairs["exit"] = ["back", 0.0, rise]
		list.append(stairs)
	if secret:
		list.append(way.call(9.2, { "secret": "left" if rng.randf() < 0.5 else "right", "sign": rng.randi_range(0, 1) }))
	if list.is_empty() or not turns and list.size() < 2:
		list.append(way.call(8.8))
	return list


static func _size_of(door: Array) -> Vector2:
	return door[3] if door.size() > 3 else Mason.DOOR


## Puts a cell behind a door of another one.
static func _join(cell: Dictionary, before: Dictionary, door: Array) -> void:
	var out: Vector3 = { "back": Vector3.BACK, "right": Vector3.RIGHT, "left": Vector3.LEFT }[door[0]]
	var at: Vector3 = { "back": Vector3(door[1], 0, before["d"]), "right": Vector3(before["w"] * 0.5, 0, door[1]), "left": Vector3(-before["w"] * 0.5, 0, door[1]) }[door[0]]
	var frame := frame_of(before)
	cell["at"] = frame * (at + Vector3.UP * float(door[2]) + out * Mason.T * 2.0)
	cell["turn"] = posmod(int(before["turn"]) + { "back": 0, "right": 1, "left": -1 }[door[0]], 4)


static func frame_of(cell: Dictionary) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, PI * 0.5 * int(cell["turn"])), cell["at"])


## The ground that a cell covers, with its walls.
static func rect_of(cell: Dictionary) -> Rect2:
	var frame := frame_of(cell)
	var a := frame * Vector3(-cell["w"] * 0.5 - Mason.T, 0, -Mason.T)
	var b := frame * Vector3(cell["w"] * 0.5 + Mason.T, 0, cell["d"] + Mason.T)
	var behind := 3.0 if cell["kind"] == "hall" else 0.0 # the stairs from above
	if behind > 0.0:
		a = frame * Vector3(-cell["w"] * 0.5 - Mason.T, 0, -Mason.T - behind)
	return Rect2(minf(a.x, b.x), minf(a.z, b.z), absf(a.x - b.x), absf(a.z - b.z))


static func fits(cell: Dictionary, list: Array[Dictionary]) -> bool:
	var mine := rect_of(cell).grow(-0.05)
	for other in list:
		if mine.intersects(rect_of(other)) or other.has("chamber") and mine.intersects(rect_of(other["chamber"])):
			return false
	return true


## The deepest and the highest floor, for the fall guard.
static func low_of(plan: Dictionary) -> float:
	var low := 0.0
	for cell: Dictionary in plan["cells"]:
		low = minf(low, cell["at"].y)
	return low - 14.0
