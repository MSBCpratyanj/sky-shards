extends "res://scripts/ruins/sanctum.gd"
## Grove: a beam of light has to be led over three lenses to the great bloom.
## `state` is the direction of each lens in eighths of a turn. 0 is +X, 2 is +Z.

const SUN := Vector3(9, 1.75, -5)
const LENSES: Array[Vector3] = [Vector3(-9, 1.75, -5), Vector3(-9, 1.75, 2.6), Vector3(9, 1.75, 2.6)]
const RIGHT := [2, 0, 3]
const PLANTERS: Array[Vector3] = [Vector3(-6.4, 0, 8.4), Vector3(-10.9, 0, -1.4), Vector3(6.6, 0, -8.8)]

var _lenses: Array[Node3D] = []
var _planters: Array[Node3D] = []


func _start_state() -> Array:
	return [5, 6, 1]


func _relic_start() -> Array:
	return [0, 0, 0]


func _most() -> int:
	return 7


func _ports() -> Array:
	return LENSES + [SUN]


func _gate() -> Dictionary:
	return { "moss": 0.10 }


func strength() -> float:
	if solved():
		return 1.0
	var right := 0
	for i in 3:
		right += int(int(state[i]) == RIGHT[i])
	return 0.3 + 0.15 * right


## A garden temple that a great tree has taken back: a round gate behind the bloom, a pergola on both sides, low walls
## with ivy, and roots over everything.
func _build(b: Builder) -> void:
	var gate := CORE + Vector3(0, 0.4, 1.9)
	for side: float in [-1.0, 1.0]: # the feet of the round gate
		b.taper(b.STONE, gate + Vector3(side * 4.6, -0.9, 0), Vector2(2.5, 2.2), Vector2(1.9, 1.7), 1.5, 0.06, b.DOWN, b.SIGN, Vector3.ZERO, 0.14)
		b.box(b.BRONZE, gate + Vector3(side * 4.6, 0.62, 0), Vector3(2.05, 0.16, 1.85), 0.035)
		b.solid(gate + Vector3(side * 4.6, -0.1, 0), Vector3(2.2, 1.6, 2.0))
	for part_: Array in [[0.05, PI * 0.42, 5], [PI * 0.57, PI - 0.05, 5]]:
		b.vault(b.STONE, gate, 3.85, 5.15, 1.25, part_[0], part_[1], part_[2], 0.012, 0.06, 0, b.PLAIN)
		b.arch_rims(gate, 3.74, 3.98, 1.4, part_[0], part_[1] - 0.02, 8)
		b.arch_rims(gate, 5.04, 5.24, 1.4, part_[0], part_[1] - 0.02, 8)
		for z: float in [-1.0, 1.0]:
			b.vault(b.BRONZE, gate + Vector3(0, 0, z * 0.63), 4.24, 4.76, 0.07, part_[0] + 0.1, part_[1] - 0.12, 8, 0.0, 0.015)
			b.vault(b.ENERGY, gate + Vector3(0, 0, z * 0.68), 4.38, 4.62, 0.03, part_[0] + 0.12, part_[1] - 0.14, 8, 0.0, 0.0, b.DOWN | b.UP | b.LEFT | b.RIGHT)
		for i in 5:
			var a := lerpf(part_[0], part_[1], (i + 0.5) / 5.0)
			b.solids.append({ "centre": gate + Vector3(cos(a), sin(a), 0) * 4.5, "size": Vector3(1.3, 1.4, 1.2), "basis": Basis(Vector3.BACK, a) })
	b.tilted(b.STONE, Transform3D(Basis(Vector3.BACK, 0.25), gate + Vector3(0.75, 5.9, 0.1)), Vector3(0.75, 0.55, 0.7), 0.06, 0, b.PANEL, 0.2) # what still hangs in the gap
	b.gem(b.CYAN, gate + Vector3(0, 4.75, 0), 0.34, 1.5)
	b.ivy(gate + Vector3(-3.3, 4.0, -0.7), gate + Vector3(-1.2, 5.05, -0.7), 1.3, Vector3.FORWARD)
	b.ivy(gate + Vector3(1.4, 4.9, -0.7), gate + Vector3(3.6, 3.6, -0.7), 1.5, Vector3.FORWARD, 1.2)
	b.ivy(gate + Vector3(-1.6, 3.4, 0), gate + Vector3(-0.8, 3.65, 0), 1.2, Vector3.FORWARD)
	# The pergola.
	var tops := {}
	for side: float in [-1.0, 1.0]:
		var places := [Vector3(side * 6.9, 0, 11.6), Vector3(side * 9.9, 0, 9.2), Vector3(side * 12.2, 0, 6.0)]
		for i in 3:
			var at: Vector3 = places[i]
			at.y = height(at.x, at.z) - 0.05
			var whole := side < 0.0 or i < 2
			b.pillar(at, 4.0, 0.95, b.inward(at), { "moss": 0.08 } if whole else { "broken": 0.4, "moss": 0.14 })
			tops[Vector2(side, i)] = at + Vector3.UP * 3.98
		for i in 2 if side < 0.0 else 1:
			b.lintel(tops[Vector2(side, i)], tops[Vector2(side, i + 1)], 0.5, 0.95)
			var out: Vector3 = -(tops[Vector2(side, i)] + tops[Vector2(side, i + 1)])
			out.y = 0.0
			b.ivy(tops[Vector2(side, i)] + out.normalized() * 0.5 + Vector3.UP * 0.5, tops[Vector2(side, i + 1)] + out.normalized() * 0.5 + Vector3.UP * 0.5, 1.5, out.normalized())
			b.tuft((tops[Vector2(side, i)] + tops[Vector2(side, i + 1)]) * 0.5 + Vector3.UP * 0.6, 0.9, 30)
	b.rubble(Vector3(11.4, height(11.4, 7.6), 7.6), 6, 1.1, 0.7)
	# Garden walls around the court, and beds in front of them.
	for entry: Array in [[-1.98, 13.6, 4.2, 2.0, 1.0, 1.0], [-1.42, 14.2, 3.0, 1.7, 0.5, 1.0], [-2.52, 13.4, 3.6, 1.5, 1.0, 0.35], [1.50, 13.6, 4.6, 2.0, 1.0, 1.0], [1.95, 13.4, 3.4, 1.7, 1.0, 0.45], [2.52, 13.4, 3.6, 1.5, 0.4, 1.0]]:
		var at := b.around(entry[0], entry[1])
		at.y = height(at.x, at.z) - 0.05
		b.wall(at, entry[2], entry[3], entry[0], { "ends": [entry[4], entry[5]], "moss": 0.10, "thick": 0.8 })
		var way := -Vector3(at.x, 0, at.z).normalized()
		var side := way.cross(Vector3.UP)
		if entry[4] + entry[5] >= 2.0:
			b.ivy(at + way * 0.55 + Vector3.UP * (entry[3] + 0.2) - side * entry[2] * 0.4, at + way * 0.55 + Vector3.UP * (entry[3] + 0.2) + side * entry[2] * 0.4, 1.3, way)
		for i in 3:
			b.tuft(at + way * 0.9 + side * (i - 1) * 1.1, 0.5, 18)
		b.rubble(at + way * 1.3 + side * entry[2] * 0.4, 2, 0.4)
	# Roots.
	for entry: Array in [[PI - 0.02, PI * 0.63, 1.2, -1.15, 0.36], [PI + 0.04, PI * 0.76, -1.2, 1.1, 0.26], [-0.04, PI * 0.31, 1.25, -1.15, 0.40], [0.0, PI * 0.20, -1.3, 1.0, 0.24]]: # they wind around the gate
		var line_ := PackedVector3Array()
		var foot := gate + Vector3(cos(entry[0]) * 6.0, -1.2, entry[2] * 1.6)
		line_.append(foot + Vector3(signf(foot.x) * 2.4, -0.3, entry[2] * 1.4))
		line_.append(foot + Vector3(signf(foot.x) * 0.9, 0.75, entry[2] * 0.4))
		for i in 6:
			var t := i / 5.0
			var a: float = lerpf(entry[0], entry[1], t)
			var z: float = lerpf(entry[2], entry[3], t) * 0.78
			line_.append(gate + Vector3(cos(a), sin(a), 0) * (4.5 + 0.95 * sqrt(maxf(1.0 - z * z, 0.12))) + Vector3(0, 0, z))
		b.root(line_, entry[4])
	for entry: Array in [[-1.98, 13.6, 2.0, 0.34], [-1.75, 13.2, 1.1, 0.24], [1.36, 13.6, 2.0, 0.36], [1.66, 13.3, 1.2, 0.22], [-2.62, 13.4, 1.2, 0.28]]: # and creep over the walls
		var way := b.around(entry[0], 1.0)
		var side := way.cross(Vector3.UP)
		b.root(PackedVector3Array([way * 17.2 + side * 1.4 + Vector3.DOWN * 0.6, way * 15.4 + side * 0.7 + Vector3.UP * float(entry[2]) * 0.55, way * (float(entry[1]) + 0.35) + Vector3.UP * (float(entry[2]) + 0.3),
				way * (float(entry[1]) - 0.62) - side * 0.3 + Vector3.UP * float(entry[2]) * 0.7, way * 12.2 - side * 1.0 + Vector3.UP * 0.05, way * 10.6 - side * 1.9 + Vector3.DOWN * 0.3]), entry[3])
	for at: Vector3 in LENSES + [SUN]:
		b.dais(Vector3(at.x, height(at.x, at.z), at.z), 1.25)
	b.pedestal(Vector3(SUN.x, height(SUN.x, SUN.z), SUN.z), 1.12, 0.78, b.inward(SUN))
	b.solid(Vector3(SUN.x, 0.5, SUN.z), Vector3(0.8, 1.3, 0.8))
	for i in 4:
		var way := Vector3(cos(i * PI * 0.5 + 0.78), 0, sin(i * PI * 0.5 + 0.78))
		b.pipe(b.BRONZE, PackedVector3Array([Vector3(SUN.x, 1.1, SUN.z) + way * 0.22, Vector3(SUN.x, 1.4, SUN.z) + way * 0.36, Vector3(SUN.x, 1.85, SUN.z) + way * 0.30]), PackedFloat32Array([0.05, 0.045, 0.015]), 5)


func _ready() -> void:
	super()
	part(RuinProps.gem(0.9, 0.24, Color(1.0, 0.9, 0.5)), self, SUN)
	var b := stones(21)
	b.pedestal(Vector3.ZERO, 1.02, 0.76)
	var frame := stones(22) # faces +X
	var quarter := frame.enter(Vector3.ZERO, -PI * 0.5)
	frame.vault(frame.BRONZE, Vector3.ZERO, 0.45, 0.62, 0.17, 0.0, TAU, 12, 0.0, 0.025)
	frame.vault(frame.BRONZE, Vector3.ZERO, 0.61, 0.70, 0.10, 0.0, TAU, 4, 0.12, 0.02)
	frame.leave(quarter)
	frame.gem(frame.CYAN, Vector3.ZERO, 0.46, 0.18, Basis(Vector3.BACK, PI * 0.5), 12)
	for s: float in [-1.0, 1.0]: # the fork that holds it
		frame.pipe(frame.BRONZE, PackedVector3Array([Vector3(0, -0.74, 0), Vector3(0, -0.60, s * 0.5), Vector3(0, -0.2, s * 0.74), Vector3(0, 0.0, s * 0.70)]), PackedFloat32Array([0.06, 0.06, 0.05, 0.05]), 6)
	frame.tilted(frame.BRONZE, Transform3D(Basis.IDENTITY, Vector3(0.42, -0.62, 0)), Vector3(0.75, 0.07, 0.10), 0.015)
	frame.gem(frame.EMBER, Vector3(0.85, -0.62, 0), 0.08, 0.26, Basis(Vector3.BACK, PI * 0.5))
	for i in 3:
		var at := LENSES[i]
		var body := device(b.mesh(), Vector3(at.x, height(at.x, at.z), at.z), 0.0, Vector3(0.95, 2.3, 0.95), _lens_text.bind(i), turn_lens.bind(i))
		_lenses.append(part(frame.mesh(), body, Vector3(0, at.y - body.position.y, 0)))
	var pot := stones(23)
	pot.ring(pot.STONE, Vector3.ZERO, 0.74, 1.04, -0.2, 0.50, PI / 8.0, TAU + PI / 8.0, 8, 0.008, 0.035, pot.DOWN, pot.PANEL, 0.05, 0.1)
	pot.ring(pot.BRONZE, Vector3.ZERO, 0.72, 1.03, 0.49, 0.58, PI / 8.0, TAU + PI / 8.0, 8, 0.0, 0.022, pot.DOWN)
	pot.ring(pot.SOIL, Vector3.ZERO, 0.02, 0.76, 0.2, 0.44, 0.0, TAU, 8, 0.0, 0.0, pot.DOWN | pot.AROUND)
	pot.diamond(Vector3(0, 0.22, -0.96), 0.15)
	for i in 3:
		var at := PLANTERS[i]
		var body := device(pot.mesh(), Vector3(at.x, height(at.x, at.z), at.z), atan2(at.x, at.z), Vector3(1.7, 0.6, 1.7), _planter_text.bind(i), plant.bind(i))
		var flowers: Array = main.world.plant_meshes()
		var bunch := Node3D.new()
		body.add_child(bunch)
		for k in 5:
			var one := part(flowers[(i + k % 2) % flowers.size()], bunch, Vector3(cos(k * 1.3) * 0.4, 0.44, sin(k * 1.3) * 0.4))
			one.scale = Vector3.ONE * 2.2
		_planters.append(bunch)
	make_relic(Vector3(-11.6, height(-11.6, 1.6), 1.6), -PI * 0.5)
	refresh()


func _lens_text(i: int) -> String:
	if solved():
		return ""
	var friend := helper(to_global(LENSES[i]))
	return "%s knows the angle. Set the lens" % friend.title() if friend and state[i] != RIGHT[i] else "Turn the lens"


func turn_lens(i: int) -> void:
	if solved():
		return
	state[i] = RIGHT[i] if helper(to_global(LENSES[i])) else (int(state[i]) + 1) % 8
	glow(LENSES[i])
	refresh()


static func _way(eighth: int) -> Vector3:
	return Vector3(cos(eighth * PI * 0.25), 0, sin(eighth * PI * 0.25))


func refresh() -> void:
	super()
	if _lenses.size() < 3:
		return
	for i in 3:
		_lenses[i].rotation.y = -int(state[i]) * PI * 0.25
	var reached := _trace()
	if reached and not solved():
		solve()


## Follows the light from lens to lens and draws it. True when it reaches the bloom.
func _trace() -> bool:
	var goal := CORE + Vector3.UP * 1.75
	var at := SUN
	var way := Vector3(-1, 0, 0)
	var seen := []
	for i in 5:
		beam(i, Vector3.INF, Vector3.INF)
	for i in 5:
		var next := -1
		var far := 14.0
		for k in 3:
			var to := LENSES[k] - at
			var along := to.dot(way)
			if along > 0.5 and along < 25.0 and (to - way * along).length() < 0.4 and (next < 0 or along < far):
				next = k
				far = along
		var home := Vector3(goal.x - at.x, 0, goal.z - at.z)
		if home.dot(way) > 0.5 and (home - way * home.dot(way)).length() < 0.45:
			beam(i, at, goal)
			return true
		beam(i, at, at + way * far)
		if next < 0 or next in seen:
			return false
		seen.append(next)
		at = LENSES[next]
		way = _way(state[next])
	return false


# --- Planters ---------------------------------------------------------------

func _planter_text(i: int) -> String:
	if relic_state[i] == 1:
		return ""
	var friend := helper(to_global(PLANTERS[i]), info["relic_helpers"])
	if friend:
		return "Let %s wake the planter" % friend.title()
	return "Plant it (3 fiber, 1 berry)" if main.progress.have({ "fiber": 3, "berry": 1 }) == "" else "!Flowers would grow here (3 fiber, 1 berry)"


func plant(i: int) -> void:
	if relic_state[i] == 1 or (helper(to_global(PLANTERS[i]), info["relic_helpers"]) == null and not main.progress.pay({ "fiber": 3, "berry": 1 })):
		return
	relic_state[i] = 1
	glow(PLANTERS[i] + Vector3.UP * 0.6, "wood")
	_show_relic()
	if not relic_state.has(0):
		open_relic()


func _show_relic() -> void:
	super()
	for i in _planters.size():
		_planters[i].visible = relic_state[i] == 1
