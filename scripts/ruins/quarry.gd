extends "res://scripts/ruins/sanctum.gd"
## Quarry: three resonators with four notes each. Turning one turns the next one as well; all three
## have to sound alike. `state` holds the notes.

const PLACES: Array[Vector3] = [Vector3(-9.4, 0, -1.8), Vector3(-6.6, 0, 7.6), Vector3(9.4, 0, -1.8)]
const NOTES: Array[Color] = [Color(0.35, 1.0, 0.95), Color(1.0, 0.75, 0.3), Color(1.0, 0.42, 0.75), Color(0.65, 0.5, 1.0)]
const PLATE := Vector3(10.6, 0, 3.4)
const HEAVY := 20 ## stone that is as heavy as a big friend

var _gems: Array[MeshInstance3D] = []
var _marks: Array[MeshInstance3D] = []
var _load: Node3D
var _plate: Node3D


func _start_state() -> Array:
	return [0, 3, 1]


func _relic_start() -> Array:
	return [0]


func _most() -> int:
	return 3


func _ports() -> Array:
	return PLACES + [PLATE]


func _gate() -> Dictionary:
	return { "pier": 1.25, "deep": 1.4 }


func strength() -> float:
	if solved():
		return 1.0
	return 0.65 if state[0] == state[1] or state[1] == state[2] or state[0] == state[2] else 0.35


## The works of the builders: a wall of cut steps with crystal veins, a gate of two giants, a crane, a great wheel,
## a track with its cart, and blocks that nobody came back for.
func _build(b: Builder) -> void:
	for i in 5: # the cut steps
		var wide := (21.0 - i * 3.0) * 0.62
		var at := Vector3(-0.4 + i * 0.3, 0.25 + i * 0.85, 14.0 + i * 0.45)
		b.solid(at, Vector3(wide, 1.0, 1.9))
		var x := -wide * 0.5
		while x < wide * 0.5 - 0.05:
			var to := minf(x + b.random(1.3, 2.3), wide * 0.5)
			if wide * 0.5 - to < 0.8:
				to = wide * 0.5
			b.box(b.STONE if b.random(0.0, 1.0) < 0.7 else b.PALE, at + Vector3((x + to) * 0.5, b.random(-0.03, 0.03), b.random(-0.12, 0.05)), Vector3(to - x - 0.015, 1.0, 1.9), 0.06, 0.0, b.DOWN | b.BACK, b.PANEL if b.random(0.0, 1.0) < 0.4 else b.PLAIN, 0.04)
			x = to
		b.box(b.VIOLET, at + Vector3(-1.1 + i * 0.8, 0.1, -0.98), Vector3(2.4, 0.12, 0.10), 0.0)
		for k in 3:
			b.gem(b.VIOLET, at + Vector3(-4.2 + i * 2.3 + k * 0.32, 0.72 - k * 0.12, -0.5 + k * 0.1), 0.26 - k * 0.05, 1.5 - k * 0.35, Basis(Vector3.BACK, 0.5 - k * 0.45))
	# The gate of two giants over the core.
	var z := CORE.z + 0.8
	for side: float in [-1.0, 1.0]:
		var x := side * 4.6
		b.box(b.STONE, Vector3(x, -0.05, z), Vector3(3.0, 0.9, 2.7), 0.07, 0.0, b.DOWN, b.PLAIN, 0.12)
		b.solid(Vector3(x, -0.05, z), Vector3(3.0, 0.9, 2.7))
		var last := Vector3(x, 0.4, z)
		for i in 3:
			var t := (i + 1) / 3.0
			var next := Vector3(x - side * 1.0 * t, 0.4 + 4.75 * t, z)
			b.taper(b.STONE, last, Vector2(lerpf(2.4, 1.6, i / 3.0), lerpf(2.0, 1.5, i / 3.0)), Vector2(lerpf(2.4, 1.6, t), lerpf(2.0, 1.5, t)), next.y - last.y, 0.06, b.DOWN, b.PANEL if i == 1 else b.PLAIN, Vector3(next.x - last.x, 0, 0))
			last = next
			if i == 0:
				b.box(b.BRONZE, Vector3(next.x, next.y, z), Vector3(2.32, 0.2, 2.0), 0.045)
		b.solid_taper(Vector3(x, 0.3, z), Vector2(2.4, 2.0), Vector2(1.6, 1.5), 4.9, Vector3(-side, 0, 0))
		b.diamond(Vector3(x - side * 0.62, 2.95, z - 0.88), 0.42)
		b.sheet(b.ENERGY, PackedVector3Array([Vector3(x - side * 0.86 - 0.1, 3.7, z - 0.86), Vector3(x - side * 1.0 - 0.1, 4.9, z - 0.78), Vector3(x - side * 1.0 + 0.1, 4.9, z - 0.78), Vector3(x - side * 0.86 + 0.1, 3.7, z - 0.86)]), Vector3.FORWARD)
		for k in 3:
			b.gem(b.VIOLET, Vector3(side * (6.9 + k * 0.4), 0.9 - k * 0.25, z + 0.1 - k * 0.5), 0.5 - k * 0.12, 2.9 - k * 0.8, Basis(Vector3.BACK, -side * (0.25 + k * 0.25)))
	for i in 3:
		b.box(b.STONE, Vector3((i - 1) * 3.0, 5.72, z), Vector3(2.98 if i == 1 else 3.1, 1.1 if i != 1 else 1.3, 1.9 if i != 1 else 2.1), 0.07, 0.0, 0, b.ANGLES if i != 1 else b.PLAIN, 0.05)
	b.box(b.BRONZE, Vector3(0, 5.12, z), Vector3(6.0, 0.18, 1.98), 0.04)
	b.coping(Vector3(0, 6.36, z), 9.3, 2.14, 0.18, 0.1)
	b._keystone(Vector3(0, 5.75, z), 0.78, 1.12)
	b.solid(Vector3(0, 5.75, z), Vector3(9.1, 1.2, 1.9))
	# The crane.
	var foot := Vector3(-11.9, height(-11.9, 4.2) - 0.1, 4.2)
	b.pillar(foot, 5.6, 1.1, b.inward(foot), { "side": 2 })
	var arm := Transform3D(Basis(Vector3.UP, 0.15) * Basis(Vector3.BACK, 0.12), foot + Vector3(1.9, 6.05, -0.3))
	b.tilted(b.WOOD, arm * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.2)), Vector3(6.8, 0.36, 0.2), 0.03)
	b.tilted(b.WOOD, arm * Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.2)), Vector3(6.8, 0.36, 0.2), 0.03)
	for x: float in [-3.1, -1.9, 0.4, 2.7]:
		b.tilted(b.IRON, arm * Transform3D(Basis.IDENTITY, Vector3(x, 0, 0)), Vector3(0.18, 0.44, 0.72), 0.02)
	b.tilted(b.STONE, arm * Transform3D(Basis.IDENTITY, Vector3(-3.0, -0.55, 0)), Vector3(1.0, 0.8, 1.0), 0.05) # its counterweight
	b.pipe(b.BRONZE, PackedVector3Array([foot + Vector3(0, 5.5, 0), foot + Vector3(0, 6.5, 0)]), PackedFloat32Array([0.42, 0.34]), 10)
	b.pipe(b.WOOD, PackedVector3Array([foot + Vector3(0.5, 4.2, -0.05), arm * Vector3(1.4, -0.15, 0)]), PackedFloat32Array([0.13, 0.11]), 6)
	b.chain(foot + Vector3(4.6, 6.2, -0.7), foot + Vector3(4.6, 4.0, -0.7), 0.0, 0.035)
	b.tilted(b.STONE, Transform3D(Basis(Vector3.UP, 0.5), foot + Vector3(4.6, 3.5, -0.7)), Vector3(1.25, 0.9, 1.0), 0.05, 0, b.SIGN)
	for turn: float in [0.0, PI * 0.5]:
		b.tilted(b.IRON, Transform3D(Basis(Vector3.UP, 0.5 + turn), foot + Vector3(4.6, 3.5, -0.7)), Vector3(1.29 if turn == 0.0 else 1.04, 0.94, 0.12), 0.012)
	# The great wheel, half in the ground.
	var hub := Vector3(9.6, 0.9, 11.4)
	var wheel := b.enter(hub, b.inward(hub))
	b.vault(b.BRONZE, Vector3.ZERO, 1.45, 1.95, 0.34, 0.0, TAU, 16, 0.0, 0.03)
	for i in 16:
		var a := TAU * (i + 0.5) / 16.0
		b.tilted(b.BRONZE, Transform3D(Basis(Vector3.BACK, a), Vector3(cos(a), sin(a), 0) * 2.05), Vector3(0.34, 0.30, 0.28), 0.03)
	for i in 6:
		var a := TAU * i / 6.0
		b.tilted(b.IRON, Transform3D(Basis(Vector3.BACK, a), Vector3(cos(a), sin(a), 0) * 0.9), Vector3(1.3, 0.2, 0.16), 0.02)
	b.pipe(b.BRONZE, PackedVector3Array([Vector3(0, 0, -0.35), Vector3(0, 0, 0.5)]), PackedFloat32Array([0.36, 0.36]), 10)
	b.diamond(Vector3(0, 0, -0.38), 0.22)
	b.box(b.STONE, Vector3(0, -0.3, 0.75), Vector3(3.2, 1.9, 0.8), 0.06, 0.0, b.DOWN, b.PANEL, 0.1)
	b.solid(Vector3(0, 0.0, 0.3), Vector3(3.6, 3.6, 1.4))
	b.leave(wheel)
	# The track with its cart.
	var ground := height(-12.8, -4.0)
	for i in 9:
		b.box(b.WOOD, Vector3(-12.9 + b.random(-0.06, 0.06), ground + 0.02, -9.6 + i * 1.15), Vector3(1.7, 0.12, 0.26), 0.02, b.random(-0.06, 0.06), b.DOWN)
	for x: float in [-0.52, 0.52]:
		b.box(b.IRON, Vector3(-12.9 + x, ground + 0.13, -5.0), Vector3(0.09, 0.12, 9.8), 0.012, 0.0, b.DOWN)
	var cart := b.enter(Vector3(-12.9, ground + 0.2, -5.4))
	for x: float in [-0.52, 0.52]:
		for along: float in [-0.5, 0.5]:
			b.pipe(b.IRON, PackedVector3Array([Vector3(x - 0.05, 0.22, along), Vector3(x + 0.05, 0.22, along)]), PackedFloat32Array([0.24, 0.24]), 10)
			b.gem(b.BRONZE, Vector3(x + signf(x) * 0.05, 0.22, along), 0.09, 0.12, Basis(Vector3.BACK, PI * 0.5))
	b.taper(b.WOOD, Vector3(0, 0.36, 0), Vector2(1.0, 1.5), Vector2(1.36, 1.95), 0.72, 0.03)
	for y: float in [0.42, 1.04]:
		b.box(b.IRON, Vector3(0, y, 0), Vector3(1.08 if y < 0.6 else 1.42, 0.10, 1.58 if y < 0.6 else 2.0), 0.02)
	for i in 5:
		b.gem(b.VIOLET if i % 2 == 0 else b.CYAN, Vector3([-0.3, 0.32, 0.05, -0.2, 0.3][i], 1.15, [-0.6, -0.4, 0.05, 0.5, 0.6][i]), 0.24, 0.95, Basis(Vector3.BACK, [0.4, -0.5, 0.1, 0.6, -0.4][i]))
	b.solid(Vector3(0, 0.6, 0), Vector3(1.3, 1.2, 1.9))
	b.leave(cart)
	for entry: Array in [[11.7, -5.0, 1.5], [8.2, -10.0, 1.2], [-8.4, -9.4, 1.4]]: # stacked blocks, cut and marked
		var at := Vector3(entry[0], height(entry[0], entry[1]), entry[1])
		var turn := b.inward(at)
		for i in 3:
			var size := Vector3(1.9 - i * 0.35, 0.72, 1.5 - i * 0.2)
			var to := at + Vector3(b.random(-0.15, 0.15), 0.34 + i * 0.72, b.random(-0.15, 0.15))
			var way := turn + b.random(-0.25, 0.25)
			b.box(b.PALE if i == 1 else b.STONE, to, size, 0.05, way, b.DOWN, b.SIGN if i == 1 else b.PLAIN, 0.05)
			b.solid(to, size, way)
			if i < 2:
				b.box(b.IRON, to, Vector3(size.x + 0.05, size.y + 0.03, 0.12), 0.012, way, b.DOWN)
		b.rubble(at + Vector3(1.4, 0.0, 0.8), 4, 0.8)
	for at: Vector3 in PLACES:
		b.dais(Vector3(at.x, height(at.x, at.z), at.z), 1.7)
	b.dais(Vector3(PLATE.x, height(PLATE.x, PLATE.z), PLATE.z), 1.75)


func _ready() -> void:
	super()
	var b := stones(31)
	b.ring(b.STONE, Vector3.ZERO, 0.4, 1.02, -0.3, 0.28, PI / 8.0, TAU + PI / 8.0, 8, 0.008, 0.035, b.DOWN, b.PANEL, 0.03, 0.08)
	b.ring(b.BRONZE, Vector3.ZERO, 0.6, 0.98, 0.27, 0.36, PI / 8.0, TAU + PI / 8.0, 8, 0.0, 0.02, b.DOWN)
	b.ring(b.STONE, Vector3.ZERO, 0.2, 0.78, 0.30, 0.76, PI / 8.0, TAU + PI / 8.0, 8, 0.008, 0.03, b.DOWN, b.PLAIN, 0.06)
	b.socket(Vector3(0, 0.79, 0), 0.52)
	for i in 3: # open rings around the crystal
		var from := 0.3 + i * 0.9
		b.ring(b.BRONZE, Vector3.ZERO, 0.64, 0.82, 0.92 + i * 0.55, 1.06 + i * 0.55, from, from + TAU * 0.8, 12, 0.0, 0.025)
	for i in 4:
		var turn := i * PI * 0.5 + PI * 0.25
		var way := Vector3(cos(turn), 0, sin(turn))
		b.box(b.BRONZE, way * 0.74 + Vector3.UP * 1.50, Vector3(0.13, 1.5, 0.13), 0.02, -turn)
		b.gem(b.CYAN, way * 0.74 + Vector3.UP * 2.36, 0.06, 0.24)
	var pip := stones(32)
	pip.gem(pip.CYAN, Vector3.ZERO, 0.07, 0.2)
	for i in 3:
		var at := PLACES[i]
		var body := device(b.mesh(), Vector3(at.x, height(at.x, at.z), at.z), atan2(at.x, at.z), Vector3(1.5, 2.3, 1.5), _tune_text.bind(i), tune.bind(i))
		_gems.append(part(RuinProps.gem(0.7, 0.2, NOTES[0]), body, Vector3(0, 1.4, 0)))
		for k in 4: # as many small lights as the number of the note
			_marks.append(part(pip.mesh(), body, Vector3((k - 1.5) * 0.2, 0.54, -0.78)))
	var plate := stones(33)
	plate.dial(Vector3(0, 0.14, 0), 1.0, 16, 0.14)
	plate.socket(Vector3(0, 0.12, 0), 0.24)
	var ground := Vector3(PLATE.x, height(PLATE.x, PLATE.z) + 0.05, PLATE.z)
	_plate = device(plate.mesh(), ground, 0.0, Vector3(1.9, 0.2, 1.9), _plate_text, load_plate)
	var heap := stones(34)
	heap.rubble(Vector3(0, 0.2, 0), 10, 0.5, 0.6)
	_load = part(heap.mesh(), _plate)
	make_relic(Vector3(11.2, height(11.2, 6.4), 6.4), PI * 0.22)
	refresh()


func _tune_text(i: int) -> String:
	if solved():
		return ""
	var friend := helper(to_global(PLACES[i]))
	return "%s holds the others still. Tune only this one" % friend.title() if friend else "Tune the resonator"


func tune(i: int) -> void:
	if solved():
		return
	state[i] = (int(state[i]) + 1) % 4
	if helper(to_global(PLACES[i])) == null:
		state[(i + 1) % 3] = (int(state[(i + 1) % 3]) + 1) % 4
	glow(PLACES[i] + Vector3.UP * 1.4)
	refresh()
	if state[0] == state[1] and state[1] == state[2]:
		solve()


func refresh() -> void:
	super()
	for i in _gems.size():
		var note := int(state[i])
		_gems[i].mesh = RuinProps.gem(0.7, 0.2, NOTES[note])
		_gems[i].position.y = 1.1 + note * 0.28
		for k in 4:
			_marks[i * 4 + k].visible = k <= note
	for i in 3: # one note joins them
		beam(i, PLACES[i] + Vector3.UP * 1.6 if solved() else Vector3.INF, PLACES[(i + 1) % 3] + Vector3.UP * 1.6)


# --- Weight -----------------------------------------------------------------

func _plate_text() -> String:
	if relic_open:
		return ""
	return "Pile %d stone on the plate" % HEAVY if main.progress.have({ "stone": HEAVY }) == "" else "!The plate needs weight: %d stone or a heavy friend" % HEAVY


func load_plate() -> void:
	if not relic_open and main.progress.pay({ "stone": HEAVY }):
		relic_state[0] = 1
		_press()


func _press() -> void:
	glow(_plate.position)
	open_relic()


func tick(_seconds: float) -> void:
	if not relic_open and helper(_plate.global_position, info["relic_helpers"]) != null:
		for friend: Node3D in main.creatures.friends():
			if friend.r.species in info["relic_helpers"] and _plate.to_local(friend.global_position).length() < 1.8:
				_press()
				return


func _show_relic() -> void:
	super()
	if _load:
		_load.visible = relic_state[0] == 1
