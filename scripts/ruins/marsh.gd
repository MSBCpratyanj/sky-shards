extends "res://scripts/ruins/sanctum.gd"
## Marsh: three sluices with signs, to be opened in the order that a recording sings: open eye, leaf,
## open eye, stone. `state` is how many were right so far. The relic waits behind hidden crystals.

const ORDER := [0, 1, 0, 2]
const NAMES := ["the open eye", "the leaf", "the stone"]
const GATES: Array[Vector3] = [Vector3(-9.8, 0, 1.0), Vector3(-6.4, 0, 8.2), Vector3(9.8, 0, 1.0)]
const BASINS := [[-11.6, 4.8, 1.7], [11.6, -2.0, 1.4], [-7.6, -9.8, 1.3], [10.2, 8.6, 1.6]]
const HIDDEN: Array[Vector3] = [Vector3(-11.6, 0, -6.2), Vector3(9.4, 0, -9.0), Vector3(3.6, 0, 14.0)]

var _doors: Array[Node3D] = []
var _streams: Array[MeshInstance3D] = []
var _pool: MeshInstance3D
var _secrets: Array[Node3D] = []


func _start_state() -> Array:
	return [0]


func _relic_start() -> Array:
	return [0, 0, 0]


func _most() -> int:
	return 4


func _gate() -> Dictionary:
	return { "moss": 0.08 }


func strength() -> float:
	return 1.0 if solved() else 0.3 + 0.15 * int(state[0])


## A temple in which water was made clean: an aqueduct on arches behind the core, three sluices whose channels lead to
## its pool, and round basins.
func _build(b: Builder) -> void:
	var tops := []
	for i in 5:
		var turn := PI * 0.5 - lerpf(0.95, 2.19, i / 4.0)
		var at := b.around(turn, 13.8)
		at.y = height(at.x, at.z) - 0.05
		b.pillar(at, 4.9 if i < 4 else 3.4, 1.15, turn, { "moss": 0.08, "side": 0 } if i < 4 else { "broken": 0.7, "moss": 0.12 })
		tops.append(at + Vector3.UP * 4.88)
	for i in 3:
		var a: Vector3 = tops[i]
		var c: Vector3 = tops[i + 1]
		var middle := (a + c) * 0.5
		var turn := b.inward(middle)
		var here := b.enter(Vector3(middle.x, 0, middle.z), turn)
		var ground := height(middle.x, middle.z)
		b.vault(b.STONE, Vector3(0, ground + 2.75, 0), 1.35, 2.1, 0.95, 0.0, PI, 9, 0.012, 0.045, b.UP)
		for z: float in [-1.0, 1.0]:
			b.vault(b.BRONZE, Vector3(0, ground + 2.75, z * 0.45), 1.24, 1.46, 0.16, 0.0, PI, 9, 0.0, 0.02)
		b._keystone(Vector3(0, ground + 4.35, 0), 0.42, 0.56)
		b.leave(here)
		b.lintel(a, c, 0.6, 1.25, 0.35) # the channel of the aqueduct
		b.ivy(a + Vector3.UP * 0.55 - middle.normalized() * 0.62, c + Vector3.UP * 0.55 - middle.normalized() * 0.62, 1.4, -Vector3(middle.x, 0, middle.z).normalized())
	b.rubble(b.around(PI * 0.5 - 2.12, 12.2, height(-6.4, 10.4)), 5, 1.0, 0.8)
	# The rim of the pool around the core, open at its front.
	for part_: Array in [[0.0, TAU * 0.62, 13], [TAU * 0.88, TAU, 3]]:
		b.ring(b.STONE, CORE, 3.06, 3.56, -0.6, 0.36, part_[0], part_[1], part_[2], 0.010, 0.04, b.DOWN, b.PANEL, 0.05, 0.12)
		b.ring(b.BRONZE, CORE, 3.02, 3.40, 0.34, 0.44, part_[0], part_[1], part_[2], 0.0, 0.022, b.DOWN)
	for gate in GATES: # channels to the middle, level enough to walk over them
		var from := Vector3(gate.x, 0.0, gate.z) * 0.86
		var to := CORE * 0.72
		var way := to - from
		var side := way.cross(Vector3.UP).normalized() * 0.36
		b.tilted(b.DARK, Transform3D(Basis(Vector3.UP, atan2(way.x, way.z)), (from + to) * 0.5 + Vector3.DOWN * 0.085), Vector3(0.62, 0.2, way.length()), 0.0, b.DOWN)
		var stones_ := int(way.length() / 1.2)
		for s: float in [-1.0, 1.0]:
			for i in stones_:
				var c := from.lerp(to, (i + 0.5) / stones_) + side * s
				b.tilted(b.PALE if i % 4 != 1 else b.BRONZE, Transform3D(Basis(Vector3.UP, atan2(way.x, way.z)), c + Vector3.DOWN * 0.05), Vector3(0.18, 0.2, way.length() / stones_ - 0.012), 0.022, b.DOWN)
		var at := Vector3(gate.x, height(gate.x, gate.z), gate.z)
		b.dais(at, 1.9, 0.0)
	# Low walls where the reeds begin.
	for entry: Array in [[-1.98, 13.8, 4.0, 1.5, 1.0, 0.4], [1.92, 14.0, 4.4, 1.7, 0.45, 1.0], [2.45, 13.6, 3.4, 1.4, 1.0, 0.4]]:
		var at := b.around(entry[0], entry[1])
		at.y = height(at.x, at.z) - 0.05
		b.wall(at, entry[2], entry[3], entry[0], { "ends": [entry[4], entry[5]], "moss": 0.12 })
	for entry: Array in [[-12.0, -2.6], [11.9, -4.4], [6.8, -10.6]]:
		b.rubble(Vector3(entry[0], height(entry[0], entry[1]), entry[1]), 5, 1.0)
	for entry: Array in BASINS:
		var at := Vector3(entry[0], height(entry[0], entry[1]) - 0.05, entry[1])
		b.basin(at, entry[2])
		for i in 3:
			var out := Vector3(cos(i * 2.1 + entry[0]), 0, sin(i * 2.1 + entry[0]))
			b.tuft(at + out * (float(entry[2]) + 0.6), 0.45, 16)
		b.box(b.STONE, at + Vector3.UP * 0.1, Vector3(0.5, 0.5, 0.5), 0.05, 0.6, b.DOWN) # something to look at in the middle
		b.gem(b.CYAN, at + Vector3.UP * 0.68, 0.14, 0.6)


func _ready() -> void:
	super()
	var pools := []
	for entry: Array in BASINS:
		pools.append([Vector3(entry[0], height(entry[0], entry[1]) + 0.17, entry[1]), entry[2]])
	part(RuinProps.waters(pools), self)
	var water := ArrayMesh.new()
	RuinProps.water(water, Vector3.ZERO, 3.05, true)
	_pool = part(water, self, CORE)
	for i in 3:
		var at := GATES[i]
		var b := stones(41 + i)
		for x: float in [-1.22, 1.22]:
			b.pillar(Vector3(x, 0.0, 0.1), 2.5, 0.52, 0.0, { "soft": true })
			b.box(b.BRONZE, Vector3(signf(x) * 0.88, 1.1, -0.12), Vector3(0.10, 2.2, 0.34), 0.02, 0.0, b.DOWN) # the grooves of the door
		b.box(b.STONE, Vector3(0, 2.72, 0.1), Vector3(3.3, 0.46, 0.86), 0.05, 0.0, 0, b.ANGLES, 0.06)
		b.box(b.BRONZE, Vector3(0, 3.0, 0.1), Vector3(3.4, 0.12, 0.96), 0.03, 0.0, 0, b.PLAIN, 0.15)
		b.box(b.STONE, Vector3(0, 0.98, 0.58), Vector3(2.0, 2.2, 0.3), 0.04, 0.0, b.DOWN | b.UP, b.PANEL, 0.05)
		b.box(b.STONE, Vector3(0, 0.0, 0.05), Vector3(2.0, 0.2, 1.2), 0.03, 0.0, b.DOWN)
		b._keystone(Vector3(0, 2.76, 0.1), 0.40, 0.52)
		b.ivy(Vector3(-1.4, 2.95, -0.36), Vector3(1.4, 2.95, -0.36), 0.6, Vector3.FORWARD, 0.8)
		var body := device(b.mesh(), Vector3(at.x, height(at.x, at.z), at.z), atan2(at.x, at.z), Vector3(2.8, 2.6, 1.0), _gate_text.bind(i), open_gate.bind(i))
		var door := stones(44)
		door.box(door.IRON, Vector3.ZERO, Vector3(1.7, 1.7, 0.12), 0.02)
		for s: float in [-1.0, 1.0]:
			door.box(door.BRONZE, Vector3(0, s * 0.80, -0.03), Vector3(1.7, 0.12, 0.14), 0.02)
			door.box(door.BRONZE, Vector3(s * 0.80, 0, -0.03), Vector3(0.12, 1.5, 0.14), 0.02)
		_sign(door, i)
		_doors.append(part(door.mesh(), body, Vector3(0, 0.95, -0.12)))
		var from := Vector3(at.x, 0.0, at.z) * 0.86
		var to := CORE * 0.72
		var way := to - from
		var stream := part(_stream_mesh(way.length()), self, from + Vector3.UP * 0.045)
		stream.rotation.y = atan2(way.x, way.z)
		_streams.append(stream)
	for i in 3:
		var at := HIDDEN[i]
		_secrets.append(device(RuinProps.crystals(true, 5 + i), Vector3(at.x, height(at.x, at.z), at.z), i * 2.0, Vector3(0.8, 1.0, 0.8),
				func() -> String: return "Touch the hidden crystal" if relic_state[i] == 0 and _secrets[i].visible else "",
				touch.bind(i)))
	make_relic(Vector3(-9.6, height(-9.6, -7.2), -7.2), PI * 1.3)
	refresh()


## Eye, leaf and stone in glowing lines on a door that faces -Z.
static func _sign(b: Builder, which: int) -> void:
	var z := -0.09
	var stroke := func(at: Vector3, size: Vector3, turn: float) -> void:
		b.tilted(b.CYAN, Transform3D(Basis(Vector3.BACK, turn), at), size, 0.0)
	match which:
		0:
			for s: float in [-1.0, 1.0]:
				stroke.call(Vector3(-0.27, s * 0.15, z), Vector3(0.66, 0.08, 0.05), s * 0.5)
				stroke.call(Vector3(0.27, s * 0.15, z), Vector3(0.66, 0.08, 0.05), -s * 0.5)
			b.gem(b.EMBER, Vector3(0, 0, z), 0.13, 0.3)
		1:
			for s: float in [-1.0, 1.0]:
				stroke.call(Vector3(s * 0.17, 0.22, z), Vector3(0.08, 0.62, 0.05), s * 0.55)
				stroke.call(Vector3(s * 0.17, -0.22, z), Vector3(0.08, 0.62, 0.05), -s * 0.55)
			stroke.call(Vector3(0, -0.12, z), Vector3(0.07, 1.15, 0.05), 0.0)
		2:
			for i in 6:
				var angle := TAU * i / 6.0
				stroke.call(Vector3(cos(angle) * 0.42, sin(angle) * 0.42, z), Vector3(0.08, 0.50, 0.05), angle)


static func _stream_mesh(length: float) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var b := Props.MeshBuilder.new()
	for z: float in [-0.5, 0.5]:
		for x: float in [-0.5, 0.5]:
			b.add(Vector3(x * 0.5, 0, (z + 0.5) * length), Vector3.UP, Color.WHITE, Vector2(x * 0.6 + 0.5, 0.5))
	b.indices.append_array([0, 1, 3, 0, 3, 2])
	b.add_raw(mesh, RuinProps.water_material(true))
	return mesh


func _gate_text(i: int) -> String:
	if solved():
		return ""
	var friend := helper(to_global(GATES[i]))
	if friend and ORDER[int(state[0])] != i:
		return "!%s pulls you back. Not this one yet" % friend.title()
	return "Open the sluice with %s" % NAMES[i]


func open_gate(i: int) -> void:
	if solved() or _gate_text(i).begins_with("!"):
		return
	_doors[i].position.y = 0.95
	var tween := create_tween()
	tween.tween_property(_doors[i], "position:y", 2.0, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_interval(0.5)
	tween.tween_property(_doors[i], "position:y", 0.95, 0.6)
	if ORDER[int(state[0])] == i:
		state[0] = int(state[0]) + 1
		glow(GATES[i] + Vector3.UP)
		if state[0] == ORDER.size():
			solve()
	else:
		say("The water turns back")
		state[0] = 1 if i == ORDER[0] else 0
	refresh()


func refresh() -> void:
	super()
	if _pool == null:
		return
	var count := ORDER.size() if solved() else int(state[0])
	_pool.position = CORE + Vector3.UP * lerpf(-0.45, 0.33, count / 4.0)
	for i in _streams.size():
		_streams[i].visible = solved() or ORDER.slice(0, count).has(i)


# --- Hidden crystals --------------------------------------------------------

func tick(_seconds: float) -> void:
	for i in _secrets.size():
		var reach := 3.2
		if helper(_secrets[i].global_position, info["relic_helpers"]):
			reach = 12.0
		_show_secret(i, relic_state[i] == 1 or _secrets[i].global_position.distance_to(main.player.global_position) < reach)


func _show_secret(i: int, on: bool) -> void:
	_secrets[i].visible = on
	_secrets[i].collision_layer = 1 if on else 0


func touch(i: int) -> void:
	if relic_state[i] == 1:
		return
	relic_state[i] = 1
	glow(HIDDEN[i] + Vector3.UP * 0.8)
	say("%d of 3 hidden crystals" % relic_state.count(1))
	if not relic_state.has(0):
		open_relic()
