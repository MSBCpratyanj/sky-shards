extends "res://scripts/ruins/sanctum.gd"
## Storm: three conductors that keep a charge only for a while. All three at once open the cradle.
## Two stand beside the court, one high up; the relic waits at the end of floating steps.

const TOWERS: Array[Vector3] = [Vector3(-9.8, 0, -1.4), Vector3(9.8, 0, -1.4), Vector3(-7.4, 2.4, 9.6)]
const HOLDS := 16.0 ## seconds; two more after every try that ran out

var charge: Array[float] = [0.0, 0.0, 0.0]
var tries := 0

var _gems: Array[MeshInstance3D] = []
var _perch := Vector3.ZERO


func _ports() -> Array:
	return [TOWERS[0], TOWERS[1], Vector3(-5.2, 0, 7.4)]


func strength() -> float:
	if solved():
		return 1.0
	return 0.3 + 0.2 * charge.filter(func(left: float) -> bool: return left > 0.0).size()


## A temple that called the lightning: a broken arc of bronze and dark stone over the cradle, leaning obelisks with
## conductors on them, and steps that still hang where their tower once stood.
func _build(b: Builder) -> void:
	var arc := CORE + Vector3(0, 1.0, 1.9)
	for part_: Array in [[-0.12, PI * 0.36, 5], [PI * 0.70, PI + 0.12, 4]]:
		b.vault(b.STONE, arc, 4.35, 5.65, 1.4, part_[0], part_[1], part_[2], 0.012, 0.07, 0, b.PANEL)
		b.arch_rims(arc, 4.24, 4.50, 1.56, part_[0], part_[1] - 0.03, part_[2] * 2)
		b.arch_rims(arc, 5.52, 5.76, 1.56, part_[0] + 0.05, part_[1] - 0.03, part_[2] * 2)
		for z: float in [-0.72, 0.72]:
			b.vault(b.ENERGY, arc + Vector3(0, 0, z), 4.90, 5.08, 0.03, part_[0] + 0.1, part_[1] - 0.12, part_[2] * 2, 0.0, 0.0, b.DOWN | b.UP | b.LEFT | b.RIGHT)
		for i in 5:
			var a := lerpf(part_[0], part_[1], (i + 0.5) / 5.0)
			b.solids.append({ "centre": arc + Vector3(cos(a), sin(a), 0) * 5.0, "size": Vector3(1.3, 1.3, 1.4), "basis": Basis(Vector3.BACK, a) })
		for i in 3: # rods along the arc
			var a := lerpf(part_[0], part_[1], [0.45, 0.72, 0.97][i])
			var way := Vector3(cos(a), sin(a), 0)
			b.pipe(b.BRONZE, PackedVector3Array([arc + way * 5.6, arc + way * 6.1, arc + way * (6.9 + i * 0.3)]), PackedFloat32Array([0.13, 0.08, 0.012]), 6)
			b.gem(b.BRONZE, arc + way * 6.05, 0.17, 0.3)
	for side: float in [-1.0, 1.0]:
		b.box(b.STONE, arc + Vector3(side * 5.0, -1.2, 0), Vector3(2.4, 1.3, 2.3), 0.07, 0.0, b.DOWN, b.SIGN, 0.05)
		b.solid(arc + Vector3(side * 5.0, -1.2, 0), Vector3(2.4, 1.3, 2.3))
		b.box(b.BRONZE, arc + Vector3(side * 5.0, -0.52, 0), Vector3(2.0, 0.16, 1.9), 0.035)
	b.vault(b.STONE, arc + Vector3(0.9, 0.7, 0), 4.4, 5.6, 1.2, PI * 0.44, PI * 0.58, 1, 0.012, 0.07, 0, b.SIGN) # what still floats in the gap
	b.arch_rims(arc + Vector3(0.9, 0.7, 0), 4.30, 4.52, 1.34, PI * 0.45, PI * 0.57, 2)
	b.rubble(CORE + Vector3(2.0, 0.0, 3.6), 3, 0.9, 0.8)
	b.chain(Vector3(-12.0, height(-12.0, 5.2) + 6.0, 5.2), arc + Vector3(cos(2.35), sin(2.35), 0) * 5.7, 0.9, 0.05) # cables to the arc
	b.chain(Vector3(11.7, height(11.7, 4.8) + 7.0, 4.8), arc + Vector3(cos(0.9), sin(0.9), 0) * 5.7, 1.0, 0.05)
	for entry: Array in [[-12.4, 5.0, 6.6, 0.5], [12.2, 4.6, 7.8, -0.7], [5.6, 14.2, 5.6, 0.2], [-12.4, -5.6, 4.6, -0.3], [11.8, -6.8, 3.8, 0.4]]:
		var at := Vector3(entry[0], height(entry[0], entry[1]) - 0.05, entry[1])
		b.obelisk(at, entry[2], 1.5, b.inward(at), { "lean": Vector3(entry[3] * 0.7, 0, 0.2), "point": b.EMBER if entry[2] > 6.0 else b.CYAN })
		b.obelisk(at + Vector3(1.4 * signf(entry[3]), 0, 0.9), float(entry[2]) * 0.55, 1.0, b.inward(at) + 0.5, { "lean": Vector3(entry[3], 0, 0.3), "broken": 0.72 })
		for i in 3 if entry[2] > 5.0 else 0: # coils under the point
			var t := 0.80 + i * 0.055
			b.ring(b.BRONZE, at + Vector3(entry[3] * 0.7 * t, 0.4 + (float(entry[2]) - 0.4) * t, 0.2 * t), 0.2, 1.5 * lerpf(1.0, 0.34, t) * 0.5 + 0.20, -0.05, 0.05, 0.0, TAU, 8, 0.0, 0.02)
		for i in 2:
			b.gem(b.CYAN, at + Vector3(-0.9 + i * 0.3, 0.55 - i * 0.2, -0.9), 0.20 - i * 0.05, 1.2 - i * 0.4, Basis(Vector3.BACK, 0.35 - i * 0.8))
		b.rubble(at + Vector3(-signf(entry[3]) * 1.3, 0, -0.7), 3, 0.6, 0.5)
	# The high conductor stands on a ledge with a stair.
	var ledge := b.enter(Vector3(-7.4, 0, 9.6), 0.65)
	b.solid(Vector3(0, 1.0, 0), Vector3(3.0, 2.8, 3.0))
	for i in 3:
		var y := -0.4 + i * 0.86
		for x: float in [-0.76, 0.76]:
			for z: float in [-0.76, 0.76]:
				b.box(b.STONE if i != 1 else b.DARK, Vector3(x + (0.2 if i == 1 else 0.0) * signf(z), y + 0.43, z), Vector3(1.5 + (0.4 if i == 1 and x * z < 0.0 else (-0.4 if i == 1 else 0.0)), 0.86, 1.5), 0.05, 0.0, b.DOWN, b.PANEL if i == 2 else b.PLAIN, 0.04)
	b.box(b.BRONZE, Vector3(0, 2.24, 0), Vector3(3.2, 0.16, 3.2), 0.04)
	b.box(b.STONE, Vector3(0, 2.30, 0), Vector3(2.9, 0.19, 2.9), 0.03, 0.0, b.DOWN)
	b.leave(ledge)
	b.stairs(Vector3(-3.6, -0.05, 6.9), -PI * 0.5 + 0.62, 1.5, 7, 0.42, 0.345)
	# Floating steps up to the perch.
	var at := Vector3(8.0, 0.2, 7.4)
	for i in 9:
		var turn := 0.75 - i * 0.24
		at = Vector3(cos(turn) * (10.6 + i * 0.25), 0.55 + i * 0.95, sin(turn) * (10.6 + i * 0.25))
		_floating(b, at, Vector3(1.8, 0.5, 1.6), turn * 2.0, i % 3 == 0)
	_perch = at + Vector3(1.6, 0.9, -3.4)
	var up := b.enter(_perch, 0.3)
	b.solid(Vector3(0, -0.3, 0), Vector3(3.8, 0.6, 3.8))
	b.box(b.STONE, Vector3(0, -0.36, 0), Vector3(3.8, 0.5, 3.8), 0.07, 0.0, 0, b.ANGLES)
	b.box(b.BRONZE, Vector3(0, -0.07, 0), Vector3(3.9, 0.12, 3.9), 0.03)
	b.tile(Vector3(0, 0.0, 0), 3.4)
	b.taper(b.STONE, Vector3(0, -1.5, 0), Vector2(2.0, 2.0), Vector2(3.3, 3.3), 0.9, 0.08, 0)
	b.taper(b.DARK, Vector3(0, -2.9, 0), Vector2(0.5, 0.5), Vector2(1.9, 1.9), 1.4, 0.08, 0)
	b.gem(b.CYAN, Vector3(0, -3.2, 0), 0.3, 1.3)
	for x: float in [-1.6, 1.6]:
		b.pillar(Vector3(x, 0.0, 1.55), 2.2, 0.42, 0.0, { "soft": true })
		b.solid(Vector3(x, 1.0, 1.55), Vector3(0.5, 2.2, 0.5))
	b.leave(up)
	for tower: Vector3 in [TOWERS[0], TOWERS[1]]:
		b.dais(Vector3(tower.x, height(tower.x, tower.z), tower.z), 1.7)


## A step that hangs in the air: a slab with a rim of bronze, and the broken stone below it.
func _floating(b: Builder, at: Vector3, size: Vector3, turn: float, lit: bool) -> void:
	var before := b.enter(at, turn)
	b.solid(Vector3.ZERO, size)
	b.box(b.BRONZE, Vector3(0, 0.05, 0), Vector3(size.x + 0.08, 0.16, size.z + 0.08), 0.03)
	b.box(b.STONE, Vector3(0, 0.0, 0), size, 0.05, 0.0, 0, b.PANEL)
	b.taper(b.DARK, Vector3(0.05, -0.95, 0), Vector2(0.4, 0.4), Vector2(1.5, 1.3), 0.75, 0.06, b.UP)
	if lit:
		b.gem(b.CYAN, Vector3(0.05, -1.1, 0), 0.14, 0.7)
	b.leave(before)


func _ready() -> void:
	super()
	var b := stones(61)
	for i in 3:
		b.box(b.STONE if i != 1 else b.DARK, Vector3(0, 0.12 + i * 0.36, 0), Vector3(1.62 - i * 0.36, 0.38, 1.62 - i * 0.36), 0.045, 0.0, b.DOWN, b.PANEL if i == 0 else b.PLAIN)
		b.box(b.BRONZE, Vector3(0, 0.30 + i * 0.36, 0), Vector3(1.56 - i * 0.36, 0.07, 1.56 - i * 0.36), 0.015)
	b.taper(b.STONE, Vector3(0, 1.02, 0), Vector2(0.72, 0.72), Vector2(0.46, 0.46), 1.6, 0.04)
	b._slot(0.0, 1.06, 1.45, 0.36, 0.24, 0.62)
	for i in 3: # rings that hold the charge
		b.ring(b.BRONZE, Vector3.ZERO, 0.18, 0.44 - i * 0.05, 2.60 + i * 0.13, 2.68 + i * 0.13, 0.0, TAU, 10, 0.0, 0.02)
	b.box(b.DARK, Vector3(0, 2.78, 0), Vector3(0.36, 0.4, 0.36), 0.02)
	for i in 4:
		var way := Vector3(cos(i * PI * 0.5 + 0.78), 0, sin(i * PI * 0.5 + 0.78))
		b.pipe(b.BRONZE, PackedVector3Array([way * 0.22 + Vector3.UP * 2.72, way * 0.55 + Vector3.UP * 3.05, way * 0.68 + Vector3.UP * 3.45, way * 0.52 + Vector3.UP * 3.95, way * 0.26 + Vector3.UP * 4.5]), PackedFloat32Array([0.075, 0.075, 0.06, 0.045, 0.01]), 6)
	for i in 3:
		var at := TOWERS[i]
		var foot := at if at.y > 0.5 else Vector3(at.x, height(at.x, at.z), at.z)
		var body := device(b.mesh(), foot, atan2(at.x, at.z), Vector3(1.4, 3.2, 1.4), _charge_text.bind(i), charge_up.bind(i))
		_gems.append(part(RuinProps.gem(0.8, 0.2, Color(1.0, 0.93, 0.5)), body, Vector3(0, 3.5, 0)))
	make_relic(_perch, 1.9)
	relic_open = true # whoever gets up here has earned it
	_show_relic()
	refresh()


func _holds() -> float:
	return HOLDS + 2.0 * mini(tries, 8)


func _charge_text(i: int) -> String:
	if solved():
		return ""
	var friend := helper(to_global(TOWERS[i]))
	return "%s calls the lightning. Charge the conductor" % friend.title() if friend else "Charge the conductor"


func charge_up(i: int) -> void:
	if solved():
		return
	charge[i] = _holds() * (3.0 if helper(to_global(TOWERS[i])) else 1.0)
	glow(TOWERS[i] + Vector3.UP * 3.5)
	if charge.all(func(left: float) -> bool: return left > 0.0):
		_challenge("")
		solve()
	refresh()


func reset() -> void:
	charge = [0.0, 0.0, 0.0]
	_challenge("")
	super()


func tick(seconds: float) -> void:
	if solved() or charge.max() <= 0.0:
		return
	for i in 3:
		charge[i] = maxf(charge[i] - seconds, 0.0)
	var least := INF
	for left in charge:
		if left > 0.0:
			least = minf(least, left)
	if least == INF:
		tries += 1
		say("The charge is gone. Try again")
		_challenge("")
	else:
		_challenge("Conductors charged: %d of 3" % charge.filter(func(left: float) -> bool: return left > 0.0).size(), least / _holds())
	refresh()


func _challenge(title: String, value := 1.0) -> void:
	if main.hud:
		main.hud.show_challenge(title, value, Color(1.0, 0.92, 0.5))


func refresh() -> void:
	super()
	for i in _gems.size():
		_gems[i].visible = solved() or charge[i] > 0.0
		beam(i, TOWERS[i] + Vector3.UP * 3.5 if _gems[i].visible else Vector3.INF, CORE + Vector3.UP * (2.4 if solved() else 5.0), 1.3 if solved() else 0.6)
