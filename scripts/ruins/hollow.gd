extends "res://scripts/ruins/sanctum.gd"
## Hollow: five relays. Touching one switches it and both its neighbours. The relic lies in a
## chamber at the end of the hidden way between the hall and the lake below (on a small island: under the edge, at the
## end of a stair that goes down around the shore).

const TURNS := [0.0, 1.22, 2.18, -2.18, -1.22] ## from the back of the court, in circle order
const SIDE := 8.9

var _gems: Array[MeshInstance3D] = []


func _start_state() -> Array:
	return [1, 0, 0, 1, 0]


func _most() -> int:
	return 1


func _at(i: int) -> Vector3:
	return Vector3(sin(TURNS[i]), 0, cos(TURNS[i])) * SIDE


func _ports() -> Array:
	return range(5).map(_at)


func strength() -> float:
	return 1.0 if solved() else 0.45 + 0.09 * state.count(1)


## A hall of relays in the dark: giant pillars whose light climbs to the roof of the cave, a ring that hangs on chains
## over the core, and crystals that grew into everything.
func _build(b: Builder) -> void:
	for i in 6:
		var turn: float = [0.55, 0.95, 1.6, -0.55, -0.95, -1.6][i]
		var at := b.around(turn, 12.9)
		at.y = height(at.x, at.z) - 0.05
		b.pillar(at, [7.6, 6.4, 5.0, 7.6, 5.6, 4.6][i], 1.5, turn, { "side": [1, 2, 2, -1, 2, 0][i], "faces": [0.0, PI] } if i != 5 else { "broken": 0.45 })
		if i == 5:
			b.rubble(at + Vector3(1.8, 0.1, -1.6), 5, 0.9, 0.8)
	for side: float in [-1.0, 1.0]: # two giants that hold the ring
		var foot := CORE + Vector3(side * 3.6, -0.3, 2.4)
		b.box(b.STONE, foot + Vector3(0, 0.3, 0), Vector3(2.4, 1.1, 2.6), 0.07, 0.0, b.DOWN, b.SIGN, 0.08)
		b.solid(foot + Vector3(0, 0.3, 0), Vector3(2.4, 1.1, 2.6))
		b.box(b.BRONZE, foot + Vector3(0, 0.90, 0), Vector3(2.1, 0.18, 2.3), 0.04)
		var last := foot + Vector3(0, 0.95, 0)
		for i in 4:
			var t := (i + 1) / 4.0
			var next := foot + Vector3(-side * 0.8 * t, 0.95 + 5.75 * t, -0.6 * t)
			b.taper(b.STONE if i != 2 else b.DARK, last, Vector2(1.8, 2.0) * lerpf(1.0, 0.62, t - 0.25), Vector2(1.8, 2.0) * lerpf(1.0, 0.62, t), next.y - last.y, 0.05, b.DOWN, b.PANEL if i == 0 else b.PLAIN, Vector3(next.x - last.x, 0, next.z - last.z))
			last = next
		b.box(b.BRONZE, last + Vector3.UP * 0.08, Vector3(1.24, 0.2, 1.36), 0.04)
		b.gem(b.CYAN, last + Vector3.UP * 0.85, 0.26, 1.4)
		b.solid_taper(foot, Vector2(1.9, 2.1), Vector2(1.1, 1.2), 6.8, Vector3(-side * 0.8, 0, -0.6))
		b.sheet(b.ENERGY, PackedVector3Array([foot + Vector3(-0.12, 1.0, -1.02), last + Vector3(-0.09, -0.1, -0.68), last + Vector3(0.09, -0.1, -0.68), foot + Vector3(0.12, 1.0, -1.02)]), Vector3.FORWARD)
	for i in 3: # the ring, in three pieces
		b.halo(CORE + Vector3.UP * (6.3 + 0.12 * (i % 2)), 2.9, 0.95, 0.62, 0.3 + TAU * i / 3.0, 0.12 + TAU * (i + 1) / 3.0, 5)
	for i in 4:
		var turn: float = [0.55, 0.95, -0.55, -0.95][i]
		var top := b.around(turn, 12.4, [6.6, 5.4, 6.6, 4.6][i])
		var on := CORE + Vector3(signf(top.x) * 2.6, 6.6, [0.6, -0.8, 0.6, -0.8][i])
		b.chain(top, on, 0.5, 0.05)
	for i in 6: # crystals that grew into the walls
		var turn := 1.85 + i * 0.5
		var at := b.around(turn, 13.4)
		if absf(at.x) < 3.4:
			continue
		at.y = height(at.x, at.z) + 0.5
		var look := b.VIOLET if i % 2 == 0 else b.CYAN
		for k in 4:
			var out := Vector3(cos(k * 1.7), 0, sin(k * 1.7))
			b.gem(look if k != 2 else b.VIOLET, at + out * 0.42 * k * 0.6 - Vector3.UP * 0.12 * k, 0.40 - k * 0.06, 2.5 - k * 0.45, Basis(out.cross(Vector3.UP), -0.16 * k))
		b.rubble(at - Vector3.UP * 0.5, 3, 0.9, 0.6)
	for i in 5: # what the relays carry goes on to the pillars
		var at := _at(i)
		b.dais(Vector3(at.x, height(at.x, at.z), at.z), 1.35, TURNS[i])
	if inland:
		for spot: Array in [[Vector3(-6.2, 3.4, 6.4), 12.0], [Vector3(6.2, 3.4, 6.4), 12.0], [Vector3(-6.0, 3.4, -5.0), 12.0], [Vector3(6.0, 3.4, -5.0), 12.0]]:
			var lamp := Node3D.new()
			lamp.position = spot[0]
			add_child(lamp)
			main.world._glow_light(lamp, Color(0.35, 0.85, 1.0), 0.0, spot[1], 1.5)
	if inland:
		var hidden: Vector3 = island.place("hidden") - island.place("ruin")
		_chamber = Vector3(-hidden.x, hidden.y - 0.05, -hidden.z) # the ruin is turned around
		_floor_of_chamber(b)
	else:
		_build_stairs(b)


## Down around the shore on the left, into a chamber under the land.
func _build_stairs(b: Builder) -> void:
	var from := 2.35
	for i in 17:
		var turn := from + i * 0.075
		var far := rim(turn) + 0.5
		var at := Vector3(cos(turn) * far, -0.55 - i * 0.33, sin(turn) * far)
		b.box(b.STONE if i % 2 == 0 else b.DARK, at, Vector3(2.3, 0.30, 1.35), 0.04, -turn)
		b.solid(at, Vector3(2.3, 0.30, 1.35), -turn)
		if i % 4 == 0:
			var post := at + Vector3(cos(turn), 0, sin(turn)) * 1.0
			b.box(b.STONE, post + Vector3.UP * 0.6, Vector3(0.28, 1.0, 0.28), 0.03, -turn)
			b.box(b.BRONZE, post + Vector3.UP * 1.12, Vector3(0.32, 0.08, 0.32), 0.02, -turn)
			b.gem(b.CYAN, post + Vector3.UP * 1.4, 0.09, 0.36)
	var end := from + 17.6 * 0.075
	var out := rim(end) + 0.2
	var middle := Vector3(cos(end) * out, -6.25, sin(end) * out)
	_chamber = middle
	_floor_of_chamber(b)
	_chamber_turn = PI * 0.5 - end


func _floor_of_chamber(b: Builder) -> void:
	b.solid_disc(_chamber, 2.6, -0.9, 0.0)
	b.tier(_chamber, 2.7, -0.9, 0.0, 8, { "inner": 1.62, "per": 2, "carve": b.RUNES })
	b.ring(b.BRONZE, _chamber, 1.48, 1.62, -0.1, 0.006, PI / 8.0, TAU + PI / 8.0, 16, 0.0, 0.0, b.DOWN | b.AROUND)
	b.ring(b.PALE, _chamber, 0.3, 1.47, -0.2, 0.0, PI / 8.0, TAU + PI / 8.0, 8, 0.01, 0.022, b.DOWN, b.PANEL)
	for i in 4:
		var way := Vector3(cos(i * PI * 0.5 + 0.78), 0, sin(i * PI * 0.5 + 0.78))
		b.channel(_chamber + way * 1.64 + Vector3.UP * 0.02, _chamber + way * 2.45 + Vector3.UP * 0.02, 0.14, 0.07)


var _chamber := Vector3.ZERO
var _chamber_turn := 0.0


func _ready() -> void:
	super()
	var b := stones(51)
	b.pedestal(Vector3(0, 0.0, 0), 1.86, 0.86)
	b.socket(Vector3(0, 1.90, 0), 0.26)
	b.diamond(Vector3(0, 0.95, -0.40), 0.17)
	for i in 4: # claws around the crystal
		var way := Vector3(cos(i * PI * 0.5 + 0.78), 0, sin(i * PI * 0.5 + 0.78))
		b.pipe(b.BRONZE, PackedVector3Array([way * 0.26 + Vector3.UP * 1.86, way * 0.42 + Vector3.UP * 2.12, way * 0.40 + Vector3.UP * 2.42, way * 0.24 + Vector3.UP * 2.72]), PackedFloat32Array([0.06, 0.055, 0.04, 0.012]), 6)
	for i in 5:
		var body := device(b.mesh(), _at(i), TURNS[i], Vector3(0.9, 2.6, 0.9), _touch_text.bind(i), touch.bind(i))
		_gems.append(part(RuinProps.gem(0.75, 0.2, RuinProps.CYAN), body, Vector3(0, 2.4, 0)))
	make_relic(_chamber, _chamber_turn + PI)
	relic_open = true # the way down is the riddle
	_show_relic()
	refresh()


func _touch_text(i: int) -> String:
	if solved():
		return ""
	var friend := helper(to_global(_at(i)))
	return "%s keeps its neighbours calm. Switch only this relay" % friend.title() if friend else "Touch the relay"


func touch(i: int) -> void:
	if solved():
		return
	var also := [i] if helper(to_global(_at(i))) else [i, (i + 1) % 5, (i + 4) % 5]
	for k: int in also:
		state[k] = 1 - int(state[k])
	glow(_at(i) + Vector3.UP * 2.3)
	refresh()
	if not state.has(0):
		solve()


func refresh() -> void:
	super()
	for i in _gems.size():
		var on: bool = solved() or state[i] == 1
		_gems[i].mesh = RuinProps.gem(0.75, 0.2, RuinProps.CYAN if on else Color(0.20, 0.16, 0.30))
		_gems[i].position.y = 2.45 if on else 2.2
		var next: bool = solved() or state[(i + 1) % 5] == 1
		beam(i, _at(i) + Vector3.UP * 2.45 if on and next else Vector3.INF, _at((i + 1) % 5) + Vector3.UP * 2.45, 0.7)
	beam(5, CORE + Vector3.UP * 2.6 if solved() else Vector3.INF, CORE + Vector3.UP * 7.5, 2.5)
