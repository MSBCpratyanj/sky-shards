extends "res://scripts/dungeons/room.gd"
## A flooded hall. Wheels on the near bank let water in or out by some marks. At one mark a float lifts the grating of a
## passage at the bottom: one dives through it into a well, climbs onto a ledge and pulls the lever of the way out. Then the
## water has to stand at the top, to swim over to the far bank.
##
## Data: `wheels` [marks each one adds], `level` at the start, `mark` of the grating. Marks go from 0 to TOP.

const NEAR := 5.0 ## where the basin begins
const FAR := 24.0
const FLOOR := -6.6
const TOP := 5
const LOWEST := -5.35 ## the water at mark 0
const WELL := Rect2(5.6, 10.0, 5.4, 7.0) ## with its walls, x and z
const PASS_Z := 12.4
const PASS := Vector2(2.2, 3.0) ## a swimmer is as tall as somebody who stands

var level := 0
var pulled := false
var _y := LOWEST
var _water: MeshInstance3D
var _grating: StaticBody3D
var _wheels: Array[Node3D] = []
var _arm: Node3D
var _stream := 0.0


# --- The puzzle -------------------------------------------------------------

static func design(rng: RandomNumberGenerator, hard: float) -> Dictionary:
	for attempt in 300:
		var wheels := []
		for i in 2 if hard < 0.4 else 3:
			var by := rng.randi_range(1, 3)
			wheels.append(by if i == 0 else (-by if i == 1 else by * (1 if rng.randf() < 0.5 else -1)))
		var puzzle := { "wheels": wheels, "level": rng.randi_range(0, 2), "mark": rng.randi_range(2, 3) }
		var way := solve_it(puzzle)
		if not way.is_empty() and way[0].size() >= 2 and way[1].size() >= 2 and wheels[0] != -int(wheels[1]):
			return { "w": 22.0, "d": 30.0, "h": 8.2, "exit": ["back", 0.0, 0.0], "data": puzzle }
	return {}


## The shortest way from one mark to another: numbers of the wheels, or null.
static func path(wheels: Array, from: int, to: int) -> Variant:
	var ways := { from: [] }
	var next := [from]
	while not next.is_empty():
		var at: int = next.pop_front()
		if at == to:
			return ways[at]
		for i in wheels.size():
			var there: int = at + int(wheels[i])
			if there >= 0 and there <= TOP and not ways.has(there):
				ways[there] = ways[at] + [i]
				next.append(there)
	return null


## The wheels up to the grating, and from there to the top; nothing if it cannot be done.
static func solve_it(puzzle: Dictionary) -> Array:
	var first: Variant = path(puzzle["wheels"], puzzle["level"], puzzle["mark"])
	var second: Variant = path(puzzle["wheels"], puzzle["mark"], TOP)
	return [first, second] if first != null and second != null else []


static func height(mark: int) -> float:
	return LOWEST + mark


# --- The hall ---------------------------------------------------------------

func _wheel_at(i: int) -> Vector3:
	var count: int = data["wheels"].size()
	return Vector3((i - (count - 1) * 0.5) * 3.2, 0, 3.7)


func build(m: Mason) -> void:
	var ledge := height(data["mark"]) + 0.28
	m.hall(w, d, h, { "low": FLOOR, "path": false, "rise": 5.0, "floors": [[-w * 0.5, w * 0.5, 0.0, NEAR, 0.0], [-w * 0.5, w * 0.5, NEAR, FAR, FLOOR], [-w * 0.5, w * 0.5, FAR, d, 0.0]] })
	# The banks: walls down to the bottom, and a rim.
	for bank in 2:
		var before := m.enter(Vector3(0, FLOOR, NEAR if bank == 0 else FAR), PI if bank == 0 else 0.0)
		var y := 0.0
		for row in 6:
			var x := -w * 0.5
			while x < w * 0.5 - 0.02:
				var to := minf(x + m.random(1.6, 2.6), w * 0.5)
				if w * 0.5 - to < 0.6:
					to = w * 0.5
				m.box(m.STONE if m.random(0, 1) < 0.75 else m.DARK, Vector3((x + to) * 0.5, y + 0.55, m.random(0.12, 0.2)), Vector3(to - x - 0.014, 1.09, 0.4), 0.035, 0.0, m.BACK, m.PANEL if row == 4 else m.PLAIN)
				x = to
			y += 1.1
		m.leave(before)
		var z := NEAR - 0.35 if bank == 0 else FAR + 0.35
		m.box(m.PALE, Vector3(0, 0.02, z), Vector3(w, 0.16, 0.8), 0.04)
		m.box(m.BRONZE, Vector3(0, 0.03, z + (0.42 if bank == 0 else -0.42)), Vector3(w, 0.18, 0.1), 0.02)
		m.solid(Vector3(0, FLOOR * 0.5 - 0.5, z - (1.0 if bank == 0 else -1.0)), Vector3(w, -FLOOR, 2.7))
	# Steps from the bottom back to the near bank.
	m.stairs(Vector3(-9.6, FLOOR, 20.2), PI, 2.4, 33, 0.4606, 0.2, false)
	m.box(m.STONE, Vector3(-8.25, FLOOR * 0.5 - 1.6, 9.0), Vector3(0.4, -FLOOR - 1.2, 7.6), 0.05, 0.0, m.DOWN, m.PANEL)
	# The well: a tower in the water. Its wall to the basin has the passage.
	var wx := WELL.position.x
	var tall := -FLOOR + 3.2
	for side in 3: # the three walls that one sees
		var long := WELL.size.y if side == 0 else WELL.size.x
		var at := [Vector3(wx, FLOOR, WELL.get_center().y), Vector3(WELL.get_center().x, FLOOR, WELL.position.y), Vector3(WELL.get_center().x, FLOOR, WELL.end.y)][side] as Vector3
		var before := m.enter(at, [PI * 0.5, 0.0, PI][side])
		var hole := [] if side > 0 else [[WELL.get_center().y - PASS_Z - PASS.x * 0.5, WELL.get_center().y - PASS_Z + PASS.x * 0.5, 0.0, PASS.y]]
		var y := 0.0
		var row := 0
		while y < tall - 0.05:
			var x := -long * 0.5
			while x < long * 0.5 - 0.02:
				var to := minf(x + m.random(1.2, 2.0), long * 0.5)
				if long * 0.5 - to < 0.5:
					to = long * 0.5
				for span: Array in Mason._spans(x, to, y, y + 0.98, hole):
					m.box(m.STONE if row % 3 != 2 else m.DARK, Vector3((float(span[0]) + float(span[1])) * 0.5, (float(span[2]) + float(span[3])) * 0.5, 0.4 + m.random(-0.03, 0.02)), Vector3(float(span[1]) - float(span[0]) - 0.012, float(span[3]) - float(span[2]) - 0.01, 0.8), 0.035)
				x = to
			y += 0.98
			row += 1
		m.box(m.BRONZE, Vector3(0, tall + 0.05, 0.4), Vector3(long + 0.3, 0.14, 1.1), 0.03)
		m.box(m.DARK, Vector3(0, tall + 0.3, 0.4), Vector3(long + 0.2, 0.4, 1.0), 0.04, 0.0, 0, m.ANGLES)
		if side == 0:
			var u: float = WELL.get_center().y - PASS_Z
			for s: float in [-1.0, 1.0]:
				m.box(m.BRONZE, Vector3(u + s * (PASS.x * 0.5 + 0.08), PASS.y * 0.5, -0.04), Vector3(0.2, PASS.y, 0.16), 0.02)
			m.box(m.BRONZE, Vector3(u, PASS.y + 0.1, -0.04), Vector3(PASS.x + 0.5, 0.24, 0.18), 0.03)
			m.diamond(Vector3(u, PASS.y + 0.62, -0.06), 0.26)
		m.leave(before)
	var z0 := PASS_Z - PASS.x * 0.5
	var z1 := PASS_Z + PASS.x * 0.5
	var top := h + 5.0
	m.solid(Vector3(wx + 0.4, (FLOOR + top) * 0.5, (WELL.position.y + z0) * 0.5), Vector3(0.8, top - FLOOR, z0 - WELL.position.y))
	m.solid(Vector3(wx + 0.4, (FLOOR + top) * 0.5, (WELL.end.y + z1) * 0.5), Vector3(0.8, top - FLOOR, WELL.end.y - z1))
	m.solid(Vector3(wx + 0.4, (FLOOR + PASS.y + top) * 0.5, PASS_Z), Vector3(0.8, top - FLOOR - PASS.y, PASS.x))
	for z: float in [WELL.position.y + 0.4, WELL.end.y - 0.4]:
		m.solid(Vector3(WELL.get_center().x, (FLOOR + top) * 0.5, z), Vector3(WELL.size.x, top - FLOOR, 0.8))
	# Inside the well: the ledge.
	m.box(m.STONE, Vector3(8.7, (FLOOR + ledge) * 0.5, 15.2), Vector3(4.6, ledge - FLOOR, 2.2), 0.05, 0.0, m.DOWN, m.PANEL)
	m.box(m.BRONZE, Vector3(8.7, ledge - 0.02, 14.12), Vector3(4.6, 0.12, 0.12), 0.02)
	m.solid(Vector3(8.7, (FLOOR + ledge) * 0.5, 15.3), Vector3(4.6, ledge - FLOOR, 2.2))
	m.bowl(Vector3(10.2, ledge, 15.7), 0.3, 0.6, true, 7.0)
	m.cluster(Vector3(10.4, FLOOR, 11.4), 1.1, m.CYAN, true, 7.0)
	# The scale with the marks on the wall of the well, seen from the near bank.
	var gx := 7.6
	m.box(m.DARK, Vector3(gx, -2.6, WELL.position.y - 0.08), Vector3(0.7, 6.0, 0.2), 0.03, 0.0, m.BACK)
	for i in TOP + 1:
		var y := height(i)
		m.box(m.BRONZE, Vector3(gx, y, WELL.position.y - 0.18), Vector3(0.62 if i == int(data["mark"]) or i == TOP else 0.36, 0.07, 0.1), 0.01, 0.0, m.BACK)
	m.diamond(Vector3(gx - 0.72, height(data["mark"]), WELL.position.y - 0.12), 0.24)
	m.gem(m.EMBER, Vector3(gx - 0.72, height(TOP), WELL.position.y - 0.14), 0.16, 0.42)
	for i in data["wheels"].size(): # the pipes of the wheels
		var at := _wheel_at(i)
		m.box(m.DARK, at + Vector3(0, 0.15, 0.2), Vector3(1.3, 0.34, 0.9), 0.05, 0.0, m.DOWN)
		m.taper(m.STONE, at + Vector3(0, 0.3, 0.2), Vector2(0.9, 0.6), Vector2(0.7, 0.46), 0.9, 0.05)
		m.pipe(m.BRONZE, PackedVector3Array([at + Vector3(0, 0.42, 0.4), at + Vector3(0, 0.42, 1.72)]), PackedFloat32Array([0.18, 0.18]), 10)
		m.pipe(m.BRONZE, PackedVector3Array([at + Vector3(0, 0.42, 1.72), at + Vector3(0, -1.5, 1.72)]), PackedFloat32Array([0.18, 0.18]), 10)
		m.gem(m.BRONZE, at + Vector3(0, 0.42, 1.72), 0.26, 0.52, Basis.IDENTITY, 8)
		m.ring(m.BRONZE, at + Vector3(0, -1.5, 1.72), 0.15, 0.27, -0.12, 0.06, 0.0, TAU, 10, 0.0, 0.02, 0)
		m.solid_taper(at + Vector3(0, 0, 0.2), Vector2(1.3, 0.9), Vector2(0.8, 0.5), 1.5)
		var by := int(data["wheels"][i])
		for k in absi(by): # as many signs as marks, up or down
			var y := 1.40
			var x := (k - (absi(by) - 1) * 0.5) * 0.26
			var s := signf(by)
			m.block(m.GLOW if by > 0 else m.ENERGY, PackedVector3Array([at + Vector3(x - 0.09, y, 0.12), at + Vector3(x + 0.09, y, 0.12), at + Vector3(x + 0.09, y, 0.2), at + Vector3(x - 0.09, y, 0.2),
					at + Vector3(x - 0.01, y + s * 0.2, 0.12), at + Vector3(x + 0.01, y + s * 0.2, 0.12), at + Vector3(x + 0.01, y + s * 0.2, 0.2), at + Vector3(x - 0.01, y + s * 0.2, 0.2)]), 0.0)
	for x: float in [-4.5, 0.0, 4.0]: # light under the water
		m.cluster(Vector3(x, FLOOR, 21.0 - absf(x)), 1.2, m.CYAN, true, 10.0)
	for x: float in [-7.6, 7.6]:
		m.brazier(Vector3(x, 0, 1.6), 1.25, 0.6)
		m.brazier(Vector3(x, 0, d - 1.8), 1.25, 0.6)
	m.chandelier(Vector3(-2.5, 5.6, 14.5), h + 4.8, 1.7, true)
	m.obelisk(Vector3(-3.0, FLOOR, 12.0), 4.6, 1.1, 0.4, { "broken": 0.6 })
	m.pillar(Vector3(1.6, FLOOR, 17.0), 6.0, 1.2, 0.3, { "broken": 0.5 })
	m.rubble(Vector3(0.0, FLOOR, 14.5), 9, 2.2, 0.8)
	m.falls.append({ "from": Vector3(-w * 0.5 + 0.3, 4.6, 16.0), "to": Vector3(-w * 0.5 + 0.7, FLOOR + 1.2, 16.0), "wide": 1.5, "kind": "lava" if biome == "ember" else "water" })
	m.box(m.BRONZE, Vector3(-w * 0.5 + 0.25, 4.7, 16.0), Vector3(0.8, 0.3, 2.0), 0.05)
	tablet_stone(m, Vector3(5.0, 0, 0.55), PI)
	m.corners.assign([Vector3(-w * 0.5, 0, 0), Vector3(w * 0.5, 0, d), Vector3(-w * 0.5, 0, d)])
	m.feet.clear()
	_keep.append(Rect2(-6.5, 0, 13, d))


func furnish() -> void:
	tablet(Vector3(5.0, 0, 0.55), PI, run.words("water"))
	level = int(data["level"])
	_y = height(level)
	_water = pool(-w * 0.5, w * 0.5, NEAR, FAR, _y)
	for i in data["wheels"].size():
		var by := int(data["wheels"][i])
		var wheel := piece(func(m: Mason) -> void:
			m.vault(m.BRONZE, Vector3.ZERO, 0.32, 0.42, 0.09, 0.0, TAU, 12, 0.0, 0.02)
			for k in 3:
				var a := TAU * k / 3.0
				m.pipe(m.BRONZE, PackedVector3Array([Vector3(-cos(a), -sin(a), 0) * 0.38, Vector3(cos(a), sin(a), 0) * 0.38]), PackedFloat32Array([0.035, 0.035]), 5)
			m.gem(m.GLOW if by > 0 else m.CYAN, Vector3(0, 0, -0.05), 0.10, 0.2, Basis(Vector3.RIGHT, PI * 0.5))
			, "wheel %d" % signi(by), _wheel_at(i) + Vector3.UP)
		wheel.position = _wheel_at(i) + Vector3(0, 0.88, -0.22)
		add_child(wheel)
		_wheels.append(wheel)
		device(_wheel_at(i) + Vector3(0, 0, 0.05), 0.55, 1.6, func() -> String:
			return "" if _is_done() else "Turn the wheel: the water %s by %d mark%s" % ["rises" if by > 0 else "falls", absi(by), "" if absi(by) == 1 else "s"], turn_wheel.bind(i))
	_grating = StaticBody3D.new()
	_grating.set_meta(DEVICE, true)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.3, PASS.y, PASS.x)
	shape.shape = box
	shape.position.y = PASS.y * 0.5
	_grating.add_child(shape)
	_grating.add_child(piece(func(m: Mason) -> void:
		for k in 5:
			m.pipe(m.IRON, PackedVector3Array([Vector3(0, 0, (k - 2) * 0.4), Vector3(0, PASS.y, (k - 2) * 0.4)]), PackedFloat32Array([0.05, 0.05]), 5)
		for y: float in [0.5, 1.5, 2.5]:
			m.box(m.IRON, Vector3(0, y, 0), Vector3(0.07, 0.12, PASS.x), 0.01)
		, "grating", Vector3(5, FLOOR + 1.5, PASS_Z)))
	_grating.position = Vector3(WELL.position.x + 0.4, FLOOR, PASS_Z)
	add_child(_grating)
	var ledge := height(data["mark"]) + 0.28
	_arm = lever(Vector3(8.6, ledge, 15.7), PI, func() -> String: return "" if pulled else "Pull the lever", pull)
	_grating.position.y = FLOOR if not _is_open() else FLOOR + PASS.y + 0.1


func _is_open() -> bool:
	return pulled or solved or level == int(data["mark"])


## The way is open and the water stands so high that one can swim over; it stays like that.
func _is_done() -> bool:
	return solved and level == TOP


func turn_wheel(i: int) -> void:
	if _is_done():
		return
	if absf(_y - height(level)) > 0.4:
		return
	var to := level + int(data["wheels"][i])
	if to < 0:
		say("There is not enough water left for that")
		return
	if to > TOP:
		say("The basin is too full for that")
		return
	level = to
	_stream = 1.0
	run.sound("remove_stone", _wheels[i].global_position, 0.0, 1.5)
	create_tween().tween_property(_wheels[i], "rotation:z", _wheels[i].rotation.z + (TAU if int(data["wheels"][i]) > 0 else -TAU), 1.3).set_trans(Tween.TRANS_SINE)


func pull() -> void:
	if pulled:
		return
	pulled = true
	throw(_arm, 0.7)
	say("Somewhere a bolt slides back. The far bank is open now")
	solve()


func step(delta: float) -> void:
	_y = move_toward(_y, height(level), delta * 0.9)
	_water.position.y = _y
	var open := _is_open() and absf(_y - height(level)) < 0.1 or pulled or solved
	var to := FLOOR + (PASS.y + 0.1 if open else 0.0)
	var p := player_at()
	if to < _grating.position.y and absf(p.x - _grating.position.x) < 1.2 and absf(p.z - PASS_Z) < 1.4 and p.y < FLOOR + PASS.y:
		to = _grating.position.y # somebody is just swimming through
	if absf(to - _grating.position.y) > 0.01:
		_grating.position.y = move_toward(_grating.position.y, to, delta * 1.6)
	if main.get("sound"):
		main.sound.hold("stream", 0.9 if absf(_y - height(level)) > 0.05 else 0.0, to_global(Vector3(0, _y, 8)), 0.8, 0.3)


func water_at(at: Vector3) -> float:
	return _y if at.z > NEAR and at.z < FAR and absf(at.x) < w * 0.5 + 0.5 and at.y > FLOOR - 1.0 else NOWHERE


func leave() -> void:
	if main.get("sound"):
		main.sound.hold("stream", 0.0)


func bottom() -> float:
	return FLOOR


func settle() -> void:
	pulled = true
	level = TOP
	_y = height(TOP)
	_water.position.y = _y
	_arm.rotation.x = 0.7
	_grating.position.y = FLOOR + PASS.y + 0.1


func clue() -> String:
	if not pulled and level != int(data["mark"]):
		var way: Variant = path(data["wheels"], level, data["mark"])
		return "The grating down there opens at mark %d. %s" % [int(data["mark"]) + 1, "Try the %s wheel first" % ["right", "middle", "left"][way[0] + (0 if data["wheels"].size() == 3 or way[0] == 0 else 1)]]
	if pulled:
		return "The way out is open. Let the water rise to the highest mark and swim over"
	return "The passage at the bottom of the tower is open. Dive with %s" % preload("res://scripts/core/keys.gd").glyph("descend")
