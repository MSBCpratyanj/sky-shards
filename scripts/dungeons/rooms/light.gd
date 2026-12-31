extends "res://scripts/dungeons/room.gd"
## A beam of light runs through the hall along a grid. Mirrors on turning stones send it on, one of them can also be pushed
## along a rail. Flowers of crystal let the light through; when it has touched all of them the door opens.
##
## Data: size of the grid, `lamp` [cell, way], `mirrors` [{ cell, face, rail: [cells], at }], `flowers` [cells],
## `blocks` [cells]. A mirror has one bright side; `face` 0..3 is the corner to which it looks: +x+z, -x+z, -x-z, +x-z.

const CELL := 3.0
const GRID := Vector2i(7, 7)
const FIRST := 3.6 ## z of the first row
const HIGH := 1.55
const FACES := [Vector2i(1, 1), Vector2i(-1, 1), Vector2i(-1, -1), Vector2i(1, -1)]
const WAYS := [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]

var faces: Array[int] = []
var slots: Array[int] = []
var _heads: Array[Node3D] = []
var _feet: Array[Node3D] = []
var _beams: Array[MeshInstance3D] = []
var _flowers: Array[Dictionary] = []
var _held := 0.0
var _hits := {}


# --- The puzzle -------------------------------------------------------------

static func design(rng: RandomNumberGenerator, hard: float) -> Dictionary:
	for attempt in 400:
		var puzzle := _try(rng, 3 + roundi(hard * 2.0), 1 + roundi(hard * 1.4), hard)
		if not puzzle.is_empty():
			return { "w": 23.0, "d": 25.6, "h": 8.0, "exit": ["back", 0.0, 0.0], "data": puzzle }
	return {}


## Lays a path of light first, then takes it apart again.
static func _try(rng: RandomNumberGenerator, bends: int, flowers: int, hard: float) -> Dictionary:
	var used := {} # cells that the path crosses
	var side := 1 if rng.randf() < 0.5 else -1
	var at := Vector2i(0 if side == 1 else GRID.x - 1, rng.randi_range(0, 2))
	var way := Vector2i(side, 0)
	var lamp := at
	used[at] = "lamp"
	var mirrors: Array[Dictionary] = []
	var open: Array[Vector2i] = [] # cells on the path where a flower may stand
	for i in bends + 1:
		var run := rng.randi_range(2, 4)
		for k in run:
			at += way
			if not Rect2i(Vector2i.ZERO, GRID).has_point(at) or used.has(at):
				return {}
			used[at] = "path"
			if k < run - 1:
				open.append(at)
		if i == bends:
			break
		var turn := Vector2i(way.y, way.x) * (1 if rng.randf() < 0.5 else -1)
		used[at] = "mirror"
		mirrors.append({ "cell": at, "right": FACES.find(turn - way), "from": -way, "to": turn })
		way = turn
	var goals: Array[Vector2i] = [at]
	used[at] = "flower"
	while goals.size() < flowers and not open.is_empty():
		var cell: Vector2i = open.pop_at(rng.randi_range(0, open.size() - 1))
		used[cell] = "flower"
		goals.append(cell)
	# One mirror stands on a rail; the other places of it must be free.
	var order := range(mirrors.size())
	var railed := -1
	for i: int in order:
		var along: Vector2i = WAYS[rng.randi_range(0, 1)]
		var rail: Array[Vector2i] = [mirrors[i]["cell"]]
		for step_: int in [-1, 1, -2, 2]:
			var cell: Vector2i = mirrors[i]["cell"] + along * step_
			var touches := rail.any(func(one: Vector2i) -> bool: return (one - cell).length_squared() == 1)
			if touches and rail.size() < 3 and Rect2i(Vector2i.ZERO, GRID).has_point(cell) and not used.has(cell):
				rail.append(cell)
		if rail.size() == 3 and railed < 0:
			railed = i
			rail.sort()
			for cell in rail:
				if not used.has(cell):
					used[cell] = "rail"
			mirrors[i]["rail"] = rail
	if railed < 0:
		return {}
	# Broken columns on other cells, never beside the way in.
	var blocks: Array[Vector2i] = []
	for i in 40:
		var cell := Vector2i(rng.randi_range(0, GRID.x - 1), rng.randi_range(0, GRID.y - 1))
		if blocks.size() < 3 + roundi(hard * 2.0) and not used.has(cell) and cell.x != 3 and not blocks.any(func(one: Vector2i) -> bool: return (one - cell).length_squared() < 3):
			blocks.append(cell)
			used[cell] = "block"
	var list: Array[Dictionary] = []
	for one in mirrors:
		var rail: Array = one.get("rail", [one["cell"]])
		list.append({ "rail": rail, "at": rail.find(one["cell"]), "face": one["right"] })
	var puzzle := { "lamp": lamp, "way": Vector2i(side, 0), "mirrors": list, "flowers": goals, "blocks": blocks }
	puzzle["right"] = [list.map(func(one: Dictionary) -> int: return one["face"]), list.map(func(one: Dictionary) -> int: return one["at"])]
	# Turn everything away. At least two mirrors stand wrong, and the light must not be right by chance.
	for i in 20:
		var wrong := 0
		for k in list.size():
			list[k]["face"] = rng.randi_range(0, 3)
			wrong += int(list[k]["face"] != puzzle["right"][0][k])
			if list[k]["rail"].size() > 1:
				list[k]["at"] = (int(puzzle["right"][1][k]) + rng.randi_range(1, 2)) % 3
		if wrong >= 2 and not done(puzzle, list.map(func(one: Dictionary) -> int: return one["face"]), list.map(func(one: Dictionary) -> int: return one["at"])):
			return puzzle
	return {}


## The way of the light: points as cells, and which flowers it touches.
static func trace(puzzle: Dictionary, faces_: Array, slots_: Array) -> Dictionary:
	var stand := {}
	for i in puzzle["mirrors"].size():
		stand[puzzle["mirrors"][i]["rail"][slots_[i]]] = i
	var at: Vector2i = puzzle["lamp"]
	var way: Vector2i = puzzle["way"]
	var points: Array = [Vector2(at)]
	var hits := []
	for i in 60:
		at += way
		if not Rect2i(Vector2i.ZERO, GRID).has_point(at):
			points.append(Vector2(at) - Vector2(way) * 0.12)
			break
		if puzzle["blocks"].has(at) or at == puzzle["lamp"]:
			points.append(Vector2(at) - Vector2(way) * 0.26)
			break
		if puzzle["flowers"].has(at) and not hits.has(at):
			hits.append(at)
		if stand.has(at):
			var face: Vector2i = FACES[faces_[stand[at]]]
			if way.x * face.x + way.y * face.y < 0:
				points.append(Vector2(at))
				way = Vector2i(0, face.y) if way.x != 0 else Vector2i(face.x, 0)
			else: # its back
				points.append(Vector2(at) - Vector2(way) * 0.12)
				break
	return { "points": points, "hits": hits }


static func done(puzzle: Dictionary, faces_: Array, slots_: Array) -> bool:
	return trace(puzzle, faces_, slots_)["hits"].size() == puzzle["flowers"].size()


## Looks for settings that light all flowers, by following the light: [faces, slots] or nothing.
static func solve_it(puzzle: Dictionary) -> Array:
	var mirrors: Array = puzzle["mirrors"]
	var total := 1
	for one: Dictionary in mirrors:
		total *= 4 * one["rail"].size()
	for number in total:
		var rest := number
		var f := []
		var s := []
		for one: Dictionary in mirrors:
			f.append(rest % 4)
			rest /= 4
			s.append(rest % int(one["rail"].size()))
			rest /= int(one["rail"].size())
		if done(puzzle, f, s):
			return [f, s]
	return []


# --- The hall ---------------------------------------------------------------

static func spot(cell: Vector2, y := 0.0) -> Vector3:
	return Vector3((cell.x - (GRID.x - 1) * 0.5) * CELL, y, FIRST + cell.y * CELL)


func build(m: Mason) -> void:
	m.hall(w, d, h, { "niches": ["crystal", "none", "urn", "none"], "path": false })
	for x in GRID.x: # lines of bronze show the grid on the floor
		m.box(m.BRONZE, Vector3((x - 3) * CELL, 0.0, FIRST + 3 * CELL), Vector3(0.07, 0.03, 6 * CELL), 0.0, 0.0, m.DOWN)
	for y in GRID.y:
		m.box(m.BRONZE, Vector3(0, 0.0, FIRST + y * CELL), Vector3(6 * CELL, 0.03, 0.07), 0.0, 0.0, m.DOWN)
	for cell: Vector2i in data["blocks"]:
		var at := spot(cell)
		m.pillar(at, h * 0.72, 1.05, m.random(0, 3) * PI * 0.5, { "broken": m.random(0.45, 0.85), "moss": 0.1 })
		m.rubble(at + Vector3(0.7, 0, 0.6), 4, 0.6, 0.35)
	# The lamp: a crystal in a cradle of bronze.
	var lamp_at := spot(data["lamp"])
	m.pedestal(lamp_at, 1.15, 0.95)
	m.solid_taper(lamp_at, Vector2(1.35, 1.35), Vector2(0.8, 0.8), 2.1)
	for s: float in [-1.0, 1.0]:
		m.pipe(m.BRONZE, PackedVector3Array([lamp_at + Vector3(0, 1.1, s * 0.1), lamp_at + Vector3(0, 1.35, s * 0.42), lamp_at + Vector3(0, 1.75, s * 0.40), lamp_at + Vector3(0, 2.0, s * 0.16)]), PackedFloat32Array([0.05, 0.06, 0.05, 0.03]), 6)
	m.gem(m.EMBER, lamp_at + Vector3(0, HIGH, 0), 0.24, 0.66)
	m.lamp(lamp_at + Vector3(0, HIGH + 0.3, 0), m.fire, 9.0, 1.1)
	for one: Dictionary in data["mirrors"]: # rails
		if one["rail"].size() > 1:
			var a := spot(one["rail"][0])
			var b := spot(one["rail"][-1])
			var way := (b - a).normalized()
			var side := way.cross(Vector3.UP) * 0.34
			for s: float in [-1.0, 1.0]:
				m.box(m.BRONZE, (a + b) * 0.5 + side * s + Vector3.UP * 0.02, Vector3(absf(way.x) * (a.distance_to(b) + 1.3) + 0.12, 0.10, absf(way.z) * (a.distance_to(b) + 1.3) + 0.12), 0.02, 0.0, m.DOWN)
			m.box(m.DARK, (a + b) * 0.5, Vector3(absf(way.x) * (a.distance_to(b) + 1.2) + 0.6, 0.03, absf(way.z) * (a.distance_to(b) + 1.2) + 0.6), 0.0, 0.0, m.DOWN)
	for cell: Vector2i in data["flowers"]:
		var at := spot(cell)
		m.lathe(m.STONE, at, PackedVector2Array([Vector2(0.55, 0), Vector2(0.5, 0.12), Vector2(0.24, 0.26), Vector2(0.18, 0.7), Vector2(0.30, 0.95), Vector2(0.34, 1.0), Vector2(0.0, 1.02)]), 8)
		m.solid_taper(at, Vector2(0.95, 0.95), Vector2(0.5, 0.5), 1.7)
	for s: float in [-1.0, 1.0]:
		m.chandelier(Vector3(s * 5.6, h - 0.2, d * 0.5), h + 3.4, 1.2, false)
	tablet_stone(m, Vector3(-4.4, 0, 0.55), PI)
	_keep.append(Rect2(-9.8, 1.6, 19.6, d - 1.6))
	_keep.append(Rect2(-6, 0, 12, 3))


func furnish() -> void:
	tablet(Vector3(-4.4, 0, 0.55), PI, run.words("light"))
	for i in data["mirrors"].size():
		var one: Dictionary = data["mirrors"][i]
		faces.append(int(one["face"]))
		slots.append(int(one["at"]))
		var foot := piece(func(m: Mason) -> void:
			m.lathe(m.DARK, Vector3.ZERO, PackedVector2Array([Vector2(0.60, 0.0), Vector2(0.60, 0.16), Vector2(0.46, 0.24), Vector2(0.30, 0.34), Vector2(0.26, 0.78), Vector2(0.36, 0.86), Vector2(0.36, 0.94), Vector2(0.0, 0.94)]), 8)
			m.dial(Vector3(0, 0.26, 0), 0.5, 10, 0.12)
			, "mirror foot", Vector3(0, 1, d * 0.5))
		foot.position = spot(one["rail"][slots[i]])
		add_child(foot)
		var head := piece(_mirror, "mirror", Vector3(0, 1, d * 0.5))
		head.position.y = HIGH
		foot.add_child(head)
		_feet.append(foot)
		_heads.append(head)
		var body := device(Vector3.ZERO, 0.62, 2.1, func() -> String: return "" if solved else "Turn the mirror", turn_mirror.bind(i), foot)
		body.set_meta("mirror", i)
		if one["rail"].size() > 1: # a handle to push it along
			var along := (spot(one["rail"][1]) - spot(one["rail"][0])).normalized()
			var grip := piece(func(m: Mason) -> void:
				for s: float in [-1.0, 1.0]:
					m.pipe(m.BRONZE, PackedVector3Array([Vector3(s * 0.5, 0.2, 0), Vector3(s * 1.0, 0.5, 0), Vector3(s * 1.05, 0.95, 0)]), PackedFloat32Array([0.05, 0.05, 0.045]), 6)
					m.gem(m.CYAN, Vector3(s * 1.05, 1.08, 0), 0.10, 0.28)
				, "grip", Vector3(0, 1, d * 0.5))
			grip.rotation.y = -atan2(along.z, along.x)
			foot.add_child(grip)
			for s: float in [-1.0, 1.0]:
				device(along * s * 1.02 + Vector3.UP * 0.4, 0.22, 0.9, func() -> String: return "" if solved else "Push the mirror along its rail", slide.bind(i, int(-s)), foot)
		_turn_head(i, true)
	for cell: Vector2i in data["flowers"]:
		var flower := Node3D.new()
		flower.position = spot(cell, HIGH)
		add_child(flower)
		var petals: Array[Node3D] = []
		for k in 6:
			var petal := piece(func(m: Mason) -> void:
				m.block(m.CYAN, PackedVector3Array([Vector3(-0.03, 0, -0.03), Vector3(0.03, 0, -0.03), Vector3(0.03, 0, 0.03), Vector3(-0.03, 0, 0.03), Vector3(-0.13, 0.42, -0.03), Vector3(0.13, 0.42, -0.03), Vector3(0.03, 0.62, 0.03), Vector3(-0.03, 0.62, 0.03)]), 0.0)
				, "petal", Vector3(0, 1.5, d * 0.5))
			var arm := Node3D.new()
			arm.rotation.y = TAU * k / 6.0
			arm.position.y = -0.5
			flower.add_child(arm)
			arm.add_child(petal)
			petals.append(petal)
		var heart := MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radius = 0.24
		ball.height = 0.48
		ball.radial_segments = 14
		ball.rings = 7
		heart.mesh = ball
		var glow := ShaderMaterial.new()
		glow.shader = load("res://shaders/effects/fx_orb.gdshader")
		glow.set_shader_parameter("color", Color(theme["fire"]))
		heart.material_override = glow
		heart.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		flower.add_child(heart)
		_flowers.append({ "cell": cell, "node": flower, "petals": petals, "heart": heart, "open": 0.0, "lit": false })
	_aim()


## A round mirror in a frame of bronze; its bright side looks to -z.
static func _mirror(m: Mason) -> void:
	m.vault(m.BRONZE, Vector3.ZERO, 0.46, 0.60, 0.16, 0.0, TAU, 14, 0.0, 0.025)
	m.vault(m.CYAN, Vector3(0, 0, -0.03), 0.0, 0.47, 0.03, 0.0, TAU, 14, 0.0, 0.0, m.BACK)
	m.vault(m.DARK, Vector3(0, 0, 0.04), 0.0, 0.47, 0.06, 0.0, TAU, 14, 0.0, 0.0, m.FRONT)
	for s: float in [-1.0, 1.0]:
		m.pipe(m.BRONZE, PackedVector3Array([Vector3(s * 0.62, 0.05, 0), Vector3(s * 0.60, -0.42, 0), Vector3(s * 0.16, -0.62, 0)]), PackedFloat32Array([0.05, 0.05, 0.05]), 6)
	m.gem(m.CYAN, Vector3(0, 0.70, 0), 0.08, 0.2)


func _turn_head(i: int, at_once := false) -> void:
	var face: Vector2i = FACES[faces[i]]
	var to := atan2(-face.x, -face.y)
	if at_once:
		_heads[i].rotation.y = to
		return
	var tween := create_tween()
	tween.tween_property(_heads[i], "rotation:y", _heads[i].rotation.y + wrapf(to - _heads[i].rotation.y, -PI, PI), 0.35).set_trans(Tween.TRANS_QUAD)
	tween.tween_callback(_aim)


func turn_mirror(i: int) -> void:
	if solved:
		return
	faces[i] = (faces[i] + 1) % 4
	run.sound("chip_crystal", _feet[i].global_position + Vector3.UP, 2.0, 0.6)
	_clear_beam()
	_turn_head(i)


func slide(i: int, by: int) -> void:
	if solved:
		return
	var rail: Array = data["mirrors"][i]["rail"]
	var to := clampi(slots[i] + by, 0, rail.size() - 1)
	if to == slots[i]:
		say("It stands at the end of its rail")
		return
	slots[i] = to
	run.sound("remove_stone", _feet[i].global_position + Vector3.UP, 0.0, 1.2)
	_clear_beam()
	var tween := create_tween()
	tween.tween_property(_feet[i], "position", spot(rail[to]), 0.6).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(_aim)


func _clear_beam() -> void:
	for beam in _beams:
		beam.visible = false
	_hits = {}


## Sends the light through the hall.
func _aim() -> void:
	var way := trace(data, faces, slots)
	_clear_beam()
	var points: Array = way["points"]
	for i in points.size() - 1:
		if i >= _beams.size():
			_beams.append(_new_beam())
		_lay(_beams[i], spot(points[i], HIGH), spot(points[i + 1], HIGH))
	for cell: Vector2i in way["hits"]:
		_hits[cell] = true


func _new_beam() -> MeshInstance3D:
	var quad := PlaneMesh.new()
	quad.size = Vector2(2.0, 1.0)
	quad.center_offset = Vector3(0, 0, 0.5)
	quad.subdivide_depth = 6
	var node := MeshInstance3D.new()
	node.mesh = quad
	node.material_override = material("deep_beam", { "color": Color(theme["fire"]) })
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-1, -1, 0), Vector3(2, 2, 1))
	add_child(node)
	return node


static func _lay(beam: MeshInstance3D, from: Vector3, to: Vector3) -> void:
	var way := to - from
	var side := way.cross(Vector3.UP).normalized() if absf(way.normalized().y) < 0.99 else Vector3.RIGHT
	beam.visible = true
	beam.transform = Transform3D(Basis(side, side.cross(-way).normalized(), way), from)


func step(delta: float) -> void:
	var lit := 0
	for one in _flowers:
		var on: bool = _hits.has(one["cell"]) or solved
		lit += int(on)
		if on and not one["lit"]:
			run.sound("place_crystal", (one["node"] as Node3D).global_position, 2.0, 0.9 + 0.15 * lit)
		one["lit"] = on
		one["open"] = move_toward(one["open"], 1.0 if on else 0.0, delta * 1.8)
		var open: float = smoothstep(0.0, 1.0, one["open"])
		for petal: Node3D in one["petals"]:
			petal.rotation.x = 0.12 + open * 0.95
			petal.position.z = 0.05 + 0.08 * open
		(one["heart"] as Node3D).scale = Vector3.ONE * (0.25 + 0.75 * open) * (1.0 + 0.06 * sin(clock * 5.0))
	_held = _held + delta if lit == _flowers.size() else 0.0
	if _held > 0.7:
		solve()


func settle() -> void:
	for i in faces.size():
		faces[i] = data["right"][0][i]
		slots[i] = data["right"][1][i]
		_feet[i].position = spot(data["mirrors"][i]["rail"][slots[i]])
		_turn_head(i, true)
	_aim()


func clue() -> String:
	for i in faces.size():
		if slots[i] != data["right"][1][i]:
			return "The mirror on the rail stands in the wrong place"
	for i in faces.size():
		if faces[i] != data["right"][0][i]:
			var turns := posmod(int(data["right"][0][i]) - faces[i], 4)
			return "%s mirror on the way of the light wants to be turned %s" % [["The first", "The second", "The third", "The fourth", "The fifth"][i], ["", "once", "twice", "three times"][turns]]
	return ""
