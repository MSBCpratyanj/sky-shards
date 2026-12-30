extends "res://scripts/dungeons/room.gd"
## The way out is on a gallery. A lift goes up there when its counterweight is exactly right: stones with one to five
## marks are carried onto the pan. Some stones stand behind bars that sink while something heavy lies on their plate.
##
## Data: `stones` [marks], `caged` { stone: plate }, `plates` [marks needed], `aim` marks on the pan, `most` stones on it.

const HIGH := 4.2 ## of the gallery
const EDGE := 20.5 ## where it begins
const LIFT := Vector3(0, 0, 18.75)
const PAN := Vector3(5.6, 0, 16.4)
const LEVEL := -0.13 ## of the lift, so that one can walk onto it
const PLATE_Z := 9.0

const STAND := 0 ## a stone is at: its stand, on a plate (1 + plate), on the pan, carried
const ON_PAN := 90
const CARRIED := 91

var where: Array[int] = []
var carried := -1
var up := false ## where the lift is or goes
var _y := 0.0
var _nodes: Array[Node3D] = []
var _stands: Array[Vector3] = []
var _plates: Array[Dictionary] = []
var _plate: AnimatableBody3D
var _pan: Node3D
var _marks: Array[MeshInstance3D] = []
var _lit: ShaderMaterial
var _dark: ShaderMaterial
var _shudder := 0.0
var _arms: Array[Node3D] = []


# --- The puzzle -------------------------------------------------------------

static func design(rng: RandomNumberGenerator, hard: float) -> Dictionary:
	for attempt in 400:
		var count := 4 + int(hard * 1.99)
		var stones := []
		for i in count:
			stones.append(rng.randi_range(1, 5))
		var caged := {}
		var plates := []
		for k in 1 + int(hard > 0.45):
			caged[count - 1 - k] = k
			plates.append(rng.randi_range(2, 4))
		var puzzle := { "stones": stones, "caged": caged, "plates": plates, "most": 3, "aim": rng.randi_range(5, 10) }
		var free := range(count - caged.size())
		# Not to be done without the stones behind the bars, and not with a single one.
		if sums(stones, free, 3).has(puzzle["aim"]) or stones.has(puzzle["aim"]):
			continue
		if not solve_it(puzzle).is_empty():
			return { "w": 22.0, "d": 27.0, "h": 10.0, "exit": ["back", 0.0, HIGH], "data": puzzle }
	return {}


## What can be put together with at most `most` of these stones: sum -> stones.
static func sums(stones: Array, of: Array, most: int) -> Dictionary:
	var found := {}
	for number in 1 << of.size():
		var list := []
		var sum := 0
		for i in of.size():
			if number >> i & 1:
				list.append(of[i])
				sum += int(stones[of[i]])
		if list.size() > 0 and list.size() <= most and (not found.has(sum) or found[sum].size() > list.size()):
			found[sum] = list
	return found


## The stones that go onto the pan and, before, what frees those behind bars: { free: [[plate, stone on it, freed]], pan: [stones] }.
static func solve_it(puzzle: Dictionary) -> Dictionary:
	var stones: Array = puzzle["stones"]
	var caged: Dictionary = puzzle["caged"]
	var free := []
	for i in stones.size():
		if not caged.has(i):
			free.append(i)
	var steps := []
	var more := true
	while more:
		more = false
		for stone: int in caged:
			if free.has(stone):
				continue
			for other: int in free:
				if int(stones[other]) >= int(puzzle["plates"][caged[stone]]):
					steps.append([caged[stone], other, stone])
					free.append(stone)
					more = true
					break
	var found := sums(stones, free, puzzle["most"])
	return { "free": steps, "pan": found[puzzle["aim"]] } if found.has(puzzle["aim"]) else {}


# --- The hall ---------------------------------------------------------------

func _stand_at(i: int) -> Vector3:
	var caged: Dictionary = data["caged"]
	if caged.has(i):
		return Vector3(8.6 if int(caged[i]) == 0 else -8.6, 0, PLATE_Z + 3.6)
	return Vector3(-7.4, 0, 5.0 + i * 2.5)


func _plate_at(k: int) -> Vector3:
	return Vector3(5.4 if k == 0 else -4.4, 0, PLATE_Z - 1.0 if k == 0 else PLATE_Z + 3.4)


func build(m: Mason) -> void:
	m.hall(w, d, h, { "doors": [["front", 0.0, 0.0], ["back", 0.0, HIGH]], "niches": ["fire", "none", "fire", "none"], "path": false, "rise": 4.4,
			"floors": [[-w * 0.5, w * 0.5, 0.0, EDGE, 0.0], [-w * 0.5, w * 0.5, EDGE, d, HIGH]] })
	# The wall below the gallery, its edge, and a parapet with an opening at the lift.
	for s: float in [-1.0, 1.0]:
		var before := m.enter(Vector3(s * (w * 0.25 + 0.9), 0, EDGE + 0.45))
		m.wall(Vector3.ZERO, w * 0.5 - 1.8, HIGH - 0.3, 0.0, { "thick": 0.8 })
		m.leave(before)
		m.box(m.STONE, Vector3(s * (w * 0.25 + 0.85), HIGH + 0.45, EDGE + 0.3), Vector3(w * 0.5 - 1.75, 0.9, 0.5), 0.05, 0.0, m.DOWN, m.PANEL)
		m.box(m.BRONZE, Vector3(s * (w * 0.25 + 0.85), HIGH + 0.94, EDGE + 0.3), Vector3(w * 0.5 - 1.7, 0.12, 0.62), 0.03)
		m.solid(Vector3(s * (w * 0.25 + 0.85), HIGH * 0.5 + 0.5, EDGE + 0.45), Vector3(w * 0.5 - 1.7, HIGH + 1.0, 0.9))
		m.brazier(Vector3(s * 4.6, HIGH, d - 3.0), 1.2, 0.55, true, 11.0)
		m.lamp(Vector3(s * 6.0, 4.6, 15.0), m.fire, 12.0, 0.9)
		# The frame of the lift.
		m.pillar(Vector3(s * 2.35, 0, LIFT.z - 1.0), 7.4, 0.85, PI, { "faces": [0.0, PI] })
		m.box(m.BRONZE, Vector3(s * 1.72, HIGH * 0.5 + 0.2, LIFT.z), Vector3(0.12, HIGH + 0.4, 0.2), 0.02)
	m.box(m.STONE, Vector3(0, HIGH * 0.5, EDGE + 0.3), Vector3(3.6, HIGH, 0.4), 0.03, 0.0, m.BACK)
	m.solid(Vector3(0, HIGH * 0.5 - 0.1, EDGE + 0.5), Vector3(3.8, HIGH, 0.9))
	m.lintel(Vector3(-2.35, 7.4, LIFT.z - 1.0), Vector3(2.35, 7.4, LIFT.z - 1.0), 0.6, 0.8, 0.5)
	# The wheels of the counterweight and its post.
	m.pillar(PAN + Vector3(2.2, 0, 0.0), 7.4, 0.8, PI * 0.5, {})
	m.lintel(Vector3(2.35, 7.4, LIFT.z - 1.0), PAN + Vector3(2.2, 7.4, 0), 0.45, 0.6, 0.2)
	for at: Vector3 in [PAN + Vector3(0, 7.3, 0.2), Vector3(0, 7.3, LIFT.z)]:
		var before := m.enter(at)
		m.vault(m.BRONZE, Vector3.ZERO, 0.42, 0.56, 0.22, 0.0, TAU, 12, 0.0, 0.02)
		m.vault(m.DARK, Vector3.ZERO, 0.06, 0.42, 0.12, 0.0, TAU, 6, 0.03, 0.02)
		m.leave(before)
	m.pipe(m.IRON, PackedVector3Array([PAN + Vector3(-0.5, 7.4, 0.2), Vector3(0.5, 7.4, LIFT.z)]), PackedFloat32Array([0.05, 0.05]), 5)
	for i in data["stones"].size():
		var at := _stand_at(i)
		m.tier(at, 1.0, 0.0, 0.34, 6, { "inner": 0.5 })
		m.ring(m.DARK, at, 0.0, 0.5, 0.0, 0.3, 0.0, TAU, 6, 0.0, 0.0)
		m.solid_disc(at, 0.98, -0.2, 0.34, 6)
	for k in data["plates"].size():
		var at := _plate_at(k)
		m.box(m.BRONZE, at + Vector3(0, 0.02, 0), Vector3(2.3, 0.12, 2.3), 0.03, 0.0, m.DOWN)
		m.channel(at + Vector3(0, 0.02, 1.15), Vector3(_stand_at(data["caged"].find_key(k)).x, 0.02, at.z + 1.15), 0.16, 0.07) if k == 1 else m.channel(at + Vector3(1.15, 0.02, 0), Vector3(_stand_at(data["caged"].find_key(k)).x, 0.02, at.z), 0.16, 0.07)
		var cage := _stand_at(data["caged"].find_key(k))
		for s: float in [-1.0, 1.0]: # the box around the caged stone
			for z: float in [-1.0, 1.0]:
				m.box(m.STONE, cage + Vector3(s * 1.25, 1.3, z * 1.25), Vector3(0.36, 2.6, 0.36), 0.04, 0.0, m.DOWN)
				m.solid(cage + Vector3(s * 1.25, 1.3, z * 1.25), Vector3(0.4, 2.6, 0.4))
		m.tier(cage + Vector3.UP * 2.6, 2.0, 0.0, 0.3, 4, { "inner": 0.0 })
		m.solid(cage + Vector3.UP * 2.75, Vector3(2.8, 0.3, 2.8))
	m.chandelier(Vector3(0, 8.4, 8.5), h + 4.0, 1.6, true)
	m.box(m.DARK, PAN + Vector3(0, -0.02, 0), Vector3(2.6, 0.14, 2.6), 0.03, 0.0, m.DOWN, m.PANEL)
	tablet_stone(m, Vector3(4.6, 0, 0.55), PI)
	_keep.append(Rect2(-6.4, 0, 12.8, d))
	_keep.append(Rect2(-9.0, 3.5, 18.0, 15.0))
	_keep.append(Rect2(6.8, PLATE_Z + 1.8, 4.2, 4.2))
	_keep.append(Rect2(-11, PLATE_Z + 1.8, 4.2, 4.2))


static func _stone_piece(m: Mason, marks: int) -> void:
	var s := 0.62 + marks * 0.07
	m.taper(m.STONE if marks % 2 == 0 else m.PALE, Vector3.ZERO, Vector2(s, s), Vector2(s * 0.86, s * 0.86), s * 0.95, 0.06, 0)
	m.box(m.BRONZE, Vector3(0, s * 0.12, 0), Vector3(s * 1.05, 0.10, s * 1.05), 0.02)
	m.box(m.BRONZE, Vector3(0, s * 0.86, 0), Vector3(s * 0.94, 0.08, s * 0.94), 0.02)
	for z: float in [-1.0, 1.0]:
		for i in marks:
			var row := i / 3
			var in_row := mini(marks - row * 3, 3)
			m.gem(m.EMBER, Vector3((i % 3 - (in_row - 1) * 0.5) * 0.19, s * (0.62 - row * 0.26), z * s * 0.47), 0.065, 0.15)


func furnish() -> void:
	tablet(Vector3(4.6, 0, 0.55), PI, run.words("weights"))
	_lit = look.duplicate()
	_lit.set_shader_parameter("power", 1.0)
	_dark = look.duplicate()
	_dark.set_shader_parameter("power", 0.0)
	for i in data["stones"].size():
		where.append(STAND)
		_stands.append(_stand_at(i) + Vector3.UP * 0.34)
		var marks := int(data["stones"][i])
		var stone := Node3D.new()
		add_child(stone)
		stone.add_child(piece(_stone_piece.bind(marks), "stone %d" % marks, Vector3(0, 1.5, 9)))
		stone.position = _stands[i]
		_nodes.append(stone)
		device(_stands[i] - Vector3(0, 0.3, 0), 0.62, 1.3, _stone_text.bind(i), _use_stand.bind(i))
	for k in data["plates"].size():
		var plate := piece(func(m: Mason) -> void:
			m.box(m.DARK, Vector3(0, 0.08, 0), Vector3(1.9, 0.18, 1.9), 0.04, 0.0, m.DOWN, m.SIGN)
			for i in int(data["plates"][k]):
				m.gem(m.EMBER, Vector3((i - (int(data["plates"][k]) - 1) * 0.5) * 0.3, 0.17, -0.72), 0.08, 0.12)
			, "", _plate_at(k) + Vector3.UP)
		plate.position = _plate_at(k) + Vector3.UP * 0.08
		add_child(plate)
		var body := _touch(_plate_at(k) + Vector3(0, 0.12, 0), Vector3(1.8, 0.24, 1.8), _plate_text.bind(k), _use_plate.bind(k))
		var high := CollisionShape3D.new()
		var tall := BoxShape3D.new()
		tall.size = Vector3(1.0, 1.0, 1.0)
		high.shape = tall
		high.position.y = 0.6
		high.disabled = true
		body.add_child(high)
		var bars := StaticBody3D.new()
		bars.set_meta(DEVICE, true)
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(2.5, 2.6, 2.5)
		shape.shape = box
		shape.position.y = 1.3
		bars.add_child(shape)
		bars.add_child(piece(func(m: Mason) -> void:
			for side in 4:
				var before := m.enter(Vector3.ZERO, side * PI * 0.5)
				for i in 5:
					m.pipe(m.IRON, PackedVector3Array([Vector3((i - 2) * 0.42, 0, -1.25), Vector3((i - 2) * 0.42, 2.6, -1.25)]), PackedFloat32Array([0.045, 0.045]), 5)
				for y: float in [0.7, 1.9]:
					m.box(m.IRON, Vector3(0, y, -1.25), Vector3(2.3, 0.10, 0.06), 0.01)
				m.leave(before)
			, "bars", _stand_at(data["caged"].find_key(k)) + Vector3.UP))
		bars.position = _stand_at(data["caged"].find_key(k))
		add_child(bars)
		_plates.append({ "node": plate, "high": high, "bars": bars, "shape": shape, "down": 0.0, "stone": -1, "open": false })
	# The lift.
	_plate = AnimatableBody3D.new()
	_plate.sync_to_physics = false
	_plate.set_meta(DEVICE, true)
	var form := CollisionShape3D.new()
	var slab := BoxShape3D.new()
	slab.size = Vector3(3.3, 0.36, 3.3)
	form.shape = slab
	form.position.y = -0.02 # its top is 3 cm above the floor
	_plate.add_child(form)
	_plate.add_child(piece(func(m: Mason) -> void:
		m.tile(Vector3(0, 0.16, 0), 3.3)
		m.box(m.DARK, Vector3(0, -0.12, 0), Vector3(3.3, 0.18, 3.3), 0.04)
		for x: float in [-1.0, 1.0]:
			for z: float in [-1.0, 1.0]:
				m.box(m.BRONZE, Vector3(x * 1.5, 0.3, z * 1.5), Vector3(0.24, 0.42, 0.24), 0.03)
		, "lift", LIFT + Vector3.UP))
	_plate.position = LIFT + Vector3.UP * LEVEL
	add_child(_plate)
	var ropes := piece(func(m: Mason) -> void:
		for x: float in [-1.0, 1.0]:
			for z: float in [-1.0, 1.0]:
				m.chain(Vector3(x * 1.5, 0.4, z * 1.5), Vector3(0, 3.0, 0), 0.0, 0.03)
		, "ropes", LIFT + Vector3.UP * 2.0)
	_plate.add_child(ropes)
	_arms.append(lever(Vector3(-1.15, 0.16, 0.9), PI * 0.5, _lift_text, pull, _plate))
	_arms.append(lever(Vector3(2.9, HIGH, EDGE + 2.2), 0.0, _call_text.bind(true), pull))
	_arms.append(lever(Vector3(-3.6, 0, LIFT.z - 1.4), 0.0, _call_text.bind(false), pull))
	# The pan.
	_pan = Node3D.new()
	_pan.position = PAN + Vector3.UP * 1.1
	add_child(_pan)
	_pan.add_child(piece(func(m: Mason) -> void:
		m.lathe(m.BRONZE, Vector3.ZERO, PackedVector2Array([Vector2(0.2, -0.22), Vector2(0.9, -0.16), Vector2(1.22, 0.06), Vector2(1.26, 0.16), Vector2(1.14, 0.14), Vector2(0.9, 0.0), Vector2(0.0, -0.04)]), 14)
		for i in 3:
			var a := TAU * i / 3.0 + 0.5
			m.chain(Vector3(cos(a) * 1.2, 0.12, sin(a) * 1.2), Vector3(0, 3.0, 0), 0.0, 0.03)
		m.chain(Vector3(0, 3.0, 0), Vector3(0, 6.2, 0.2), 0.0, 0.05)
		, "pan", PAN + Vector3.UP))
	_touch(PAN + Vector3(0, 1.0, 0), Vector3(2.0, 1.7, 2.0), _pan_text, _use_pan)
	# A column with a light for each mark, and a ring at the right number.
	var column := piece(func(m: Mason) -> void:
		m.box(m.DARK, Vector3(0, 1.9, 0), Vector3(0.7, 3.9, 0.4), 0.05, 0.0, m.DOWN)
		m.box(m.STONE, Vector3(0, 0.2, 0), Vector3(1.1, 0.5, 0.8), 0.05, 0.0, m.DOWN)
		m.box(m.STONE, Vector3(0, 3.95, 0), Vector3(1.0, 0.26, 0.7), 0.05)
		var y := 0.62 + (int(data["aim"]) - 1) * 0.29
		for s: float in [-1.0, 1.0]:
			m.box(m.BRONZE, Vector3(s * 0.33, y, -0.24), Vector3(0.08, 0.36, 0.14), 0.015)
			m.gem(m.CYAN, Vector3(s * 0.50, y, -0.22), 0.09, 0.24, Basis(Vector3.BACK, PI * 0.5))
			m.box(m.BRONZE, Vector3(0, y + s * 0.15, -0.24), Vector3(0.72, 0.06, 0.14), 0.015)
		, "", Vector3(4, 1.6, 15))
	column.position = Vector3(3.55, 0, LIFT.z - 2.15)
	add_child(column)
	device(column.position, 0.5, 3.6, func() -> String: return "", func() -> void: pass)
	for i in 11:
		var mark := piece(func(m: Mason) -> void:
			m.sheet(m.ENERGY, PackedVector3Array([Vector3(-0.2, -0.085, 0), Vector3(-0.2, 0.085, 0), Vector3(0.2, 0.085, 0), Vector3(0.2, -0.085, 0)]), Vector3.FORWARD)
			, "mark")
		mark.position = column.position + Vector3(0, 0.62 + i * 0.29, -0.215)
		mark.material_override = _dark
		add_child(mark)
		_marks.append(mark)
	_show()


## A box that can be used.
func _touch(at: Vector3, size: Vector3, text: Callable, action: Callable) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.set_meta(DEVICE, true)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = at
	add_child(body)
	main.building.make_usable(body, text, action)
	return body


# --- Carrying ---------------------------------------------------------------

func weight() -> int:
	var sum := 0
	for i in where.size():
		if where[i] == ON_PAN:
			sum += int(data["stones"][i])
	return sum


func _on_pan() -> Array:
	return range(where.size()).filter(func(i: int) -> bool: return where[i] == ON_PAN)


func _named(i: int) -> String:
	var marks := int(data["stones"][i])
	return "the stone with %d mark%s" % [marks, "" if marks == 1 else "s"]


func _shut_in(i: int) -> bool:
	return data["caged"].has(i) and where[i] == STAND and not _plates[data["caged"][i]]["open"]


func _stone_text(i: int) -> String:
	if solved:
		return ""
	if carried == i:
		return "Put " + _named(i) + " back"
	if where[i] != STAND or _shut_in(i):
		return ""
	return "Take " + _named(i) if carried < 0 else "!You carry a stone already"


func _use_stand(i: int) -> void:
	if solved:
		return
	if carried == i:
		_put(i, STAND)
	elif carried < 0 and where[i] == STAND and not _shut_in(i):
		_put(i, CARRIED)


func _plate_text(k: int) -> String:
	var lies: int = _plates[k]["stone"]
	if carried >= 0:
		return "Lay %s on the plate" % _named(carried) if lies < 0 else "!A stone lies here already"
	return "Take " + _named(lies) if lies >= 0 else "!A plate for something heavy"


func _use_plate(k: int) -> void:
	var lies: int = _plates[k]["stone"]
	if carried >= 0 and lies < 0:
		var stone := carried
		_put(stone, 1 + k)
		if int(data["stones"][stone]) < int(data["plates"][k]):
			say("The plate hardly moves. It wants more weight")
	elif carried < 0 and lies >= 0:
		_put(lies, CARRIED)


func _pan_text() -> String:
	if solved or _y > 0.1:
		return ""
	if carried >= 0:
		return "Lay %s on the pan" % _named(carried) if _on_pan().size() < int(data["most"]) else "!The pan is full"
	return "Take %s from the pan" % _named(_on_pan()[-1]) if not _on_pan().is_empty() else "!The pan of the lift is empty"


func _use_pan() -> void:
	if solved or _y > 0.1:
		return
	if carried >= 0:
		if _on_pan().size() < int(data["most"]):
			_put(carried, ON_PAN)
	elif not _on_pan().is_empty():
		_put(_on_pan()[-1], CARRIED)


func _put(i: int, to: int) -> void:
	for plate in _plates:
		if plate["stone"] == i:
			plate["stone"] = -1
	where[i] = to
	carried = i if to == CARRIED else (-1 if carried == i else carried)
	if to > STAND and to < ON_PAN:
		_plates[to - 1]["stone"] = i
	for plate in _plates: # a stone on it is in the way, and easier to aim at
		(plate["high"] as CollisionShape3D).disabled = plate["stone"] < 0
	run.sound("place_stone" if to != CARRIED else "chip_crystal", _nodes[i].global_position, 2.0, 0.7)
	_show()


## Puts every stone where it belongs.
func _show() -> void:
	var row := _on_pan()
	for i in where.size():
		var at := _stands[i]
		if where[i] == ON_PAN:
			var k := row.find(i)
			at = _pan.position + Vector3(cos(TAU * k / 3.0 + 0.5) * 0.5, 0.06, sin(TAU * k / 3.0 + 0.5) * 0.5)
		elif where[i] == CARRIED:
			continue
		elif where[i] != STAND:
			at = _plate_at(where[i] - 1) + Vector3.UP * 0.24
		_nodes[i].position = at
		_nodes[i].rotation = Vector3.ZERO
	for i in _marks.size():
		_marks[i].material_override = _lit if i < weight() else _dark


# --- The lift ---------------------------------------------------------------

func _lift_text() -> String:
	return "Pull the lever"


func _call_text(above: bool) -> String:
	return "" if above == up or absf(_y - (HIGH if up else 0.0)) > 0.05 else "Send the lift " + ("up" if above else "down")


func pull() -> void:
	for arm in _arms:
		throw(arm, 0.7 if not up else -0.7)
	if up:
		up = false
		return
	var sum := weight()
	if sum == int(data["aim"]) or solved:
		up = true
		run.sound("remove_stone", _plate.global_position, 3.0, 0.7)
		return
	_shudder = 0.7
	run.sound("rock_break", _plate.global_position, -4.0, 0.5)
	say("The pan is empty" if sum == 0 else ("The counterweight is too light" if sum < int(data["aim"]) else "The counterweight is too heavy. It would tear the chains"))
	create_tween().tween_callback(func() -> void:
		for arm in _arms:
			throw(arm, -0.7)).set_delay(0.6)


func step(delta: float) -> void:
	var p := player_at()
	var to := HIGH if up else 0.0
	var below := absf(p.x) < 2.0 and absf(p.z - LIFT.z) < 2.0 and p.y < _y - 0.6
	if not (below and not up):
		_y = move_toward(_y, to, delta * 1.5)
	_shudder = maxf(_shudder - delta, 0.0)
	_plate.position.y = LEVEL + _y + (0.05 * sin(_shudder * 60.0) * _shudder if _shudder > 0.0 else 0.0)
	_pan.position.y = PAN.y + 1.1 - 0.85 * _y / HIGH
	if _y > 0.0 or _shudder > 0.0:
		for i in _on_pan():
			_nodes[i].position.y = _pan.position.y + 0.06
	if carried >= 0:
		var player: Node3D = main.player
		var facing: Vector3 = -player._model.global_basis.z
		_nodes[carried].global_position = player.shown_at + facing * 0.72 + Vector3.UP * 0.75
		_nodes[carried].global_rotation = Vector3(0, atan2(-facing.x, -facing.z), 0)
	for plate in _plates:
		var lies: int = plate["stone"]
		var pressed: bool = lies >= 0 and int(data["stones"][lies]) >= int(data["plates"][_plates.find(plate)])
		plate["down"] = move_toward(plate["down"], 1.0 if pressed else 0.0, delta * 1.4)
		var stone := data["caged"].find_key(_plates.find(plate)) as int
		var bars: Node3D = plate["bars"]
		# Bars never close while the player stands in between.
		var in_way: bool = absf(p.x - bars.position.x) < 2.2 and absf(p.z - bars.position.z) < 2.2 and plate["open"]
		var open: bool = pressed or where[stone] != STAND or in_way or solved
		if open != plate["open"]:
			plate["open"] = open
			run.sound("remove_stone", bars.global_position + Vector3.UP, 0.0, 1.3)
		bars.position.y = move_toward(bars.position.y, -2.62 if open else 0.0, delta * 2.6)
		(plate["shape"] as CollisionShape3D).disabled = open
		(plate["node"] as Node3D).position.y = 0.08 - 0.07 * float(plate["down"])
		if lies >= 0:
			_nodes[lies].position.y = 0.24 - 0.07 * float(plate["down"])
	if not solved and p.y > HIGH - 0.4 and p.z > EDGE + 0.4:
		solve()


func leave() -> void:
	if carried >= 0:
		_put(carried, STAND)


func settle() -> void:
	for i: int in solve_it(data)["pan"]:
		where[i] = ON_PAN
	_show()


func clue() -> String:
	var way := solve_it(data)
	var marks := (way["pan"] as Array).map(func(i: int) -> String: return str(int(data["stones"][i])))
	return "The ring is at %d marks. The stones with %s marks together are right" % [int(data["aim"]), " and ".join(PackedStringArray(marks))]


func start() -> Vector3:
	return Vector3(0, 0.1, 1.6)
