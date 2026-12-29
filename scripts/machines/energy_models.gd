extends RefCounted
## Models of the energy equipment, after docs/reference/overhaul/energy_equipment.webp: grey violet stone,
## bronze fittings, dark iron, cyan crystal. Ports and moving groups are named in machine_shapes.gd.

const Forge = preload("res://scripts/machines/forge.gd")


## A bronze box around the foot of a buttress and the stone that leans against the housing.
static func _buttress(f: Forge, angle: float, foot: float, head: float, height: float, wide := 0.17) -> void:
	f.at(Forge.turn_y(angle), func() -> void:
		f.block("bronze", Vector3(0, 0.11, foot), Vector3(wide * 1.25, 0.20, wide * 1.35), 0.025, Basis.IDENTITY, Vector2(0.88, 0.88))
		f.strut("stone", Vector3(0, 0.16, foot - 0.01), Vector3(0, height, head), Vector2(wide, wide * 1.05), Vector2(wide * 0.78, wide * 0.80), 0.022))


## Crystal in a reinforced housing: four buttresses carry a bronze crown that holds it.
static func generator(f: Forge) -> void:
	f.plate("stone_dark", Forge.ngon(8, 0.70), 0.0, 0.12, 0.03, Vector2(0.96, 0.96))
	f.plate("stone", Forge.ngon(8, 0.61), 0.12, 0.56, 0.03, Vector2(0.84, 0.84))
	f.plate("stone_dark", Forge.ngon(8, 0.56), 0.54, 0.63, 0.025)
	f.band("bronze", 0.33, 0.50, 0.62, 0.70)
	f.plate("hole", Forge.ngon(8, 0.35), 0.60, 0.645, 0.0)
	for i in 8: # the crown is bolted down
		f.bolt("copper", Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 8.0) * 0.415 + Vector3.UP * 0.70, Vector3.UP, 0.02)
	for i in 4:
		var angle := PI * 0.25 + PI * 0.5 * i
		_buttress(f, angle, 0.63, 0.49, 0.72)
		f.at(Forge.turn_y(angle), func() -> void:
			f.block("bronze", Vector3(0, 0.75, 0.475), Vector3(0.20, 0.17, 0.19), 0.025)
			f.bolt("copper", Vector3(0, 0.76, 0.572), Vector3.BACK, 0.028)
			f.strut("stone_dark", Vector3(0, 0.80, 0.465), Vector3(0, 1.23, 0.375), Vector2(0.115, 0.12), Vector2(0.085, 0.09))
			f.block("bronze", Vector3(0, 1.25, 0.365), Vector3(0.15, 0.15, 0.15), 0.022)
			f.strut("bronze", Vector3(0, 1.25, 0.33), Vector3(0, 1.22, 0.235), Vector2(0.06, 0.06)))
	f.band("bronze", 0.325, 0.365, 1.20, 1.27, 8, 0.5, 0.01)
	f.gem("crystal", Vector3(0, 1.26, 0), 0.265, 1.40, 7, Basis.IDENTITY, 0.6)
	for i in 6:
		var way := Vector3(cos(i * 1.05 + 0.4), 0, sin(i * 1.05 + 0.4))
		f.gem("crystal", way * 0.235 + Vector3.UP * (0.74 + f.random(-0.02, 0.05)), 0.075, f.random(0.32, 0.48), 5, Basis(way.cross(Vector3.UP).normalized(), -0.32), 0.5)
	f.gauge(Transform3D(Basis(Vector3.RIGHT, -0.17), Vector3(0, 0.34, 0.545)), 3, Vector2(0.34, 0.22), "bronze", "bar")


## A pedestal with a ring that turns while energy passes through it.
static func relay(f: Forge) -> void:
	f.plate("stone_dark", Forge.ngon(8, 0.36), 0.0, 0.10, 0.022)
	f.plate("stone", Forge.ngon(8, 0.30), 0.10, 0.22, 0.022, Vector2(0.92, 0.92))
	f.plate("stone", Forge.ngon(8, 0.245), 0.22, 1.00, 0.018, Vector2(0.80, 0.80))
	f.band("bronze", 0.18, 0.262, 0.24, 0.31)
	for i in 4:
		f.at(Forge.turn_y(PI * 0.25 + PI * 0.5 * i), func() -> void:
			f.strut("stone_dark", Vector3(0, 0.08, 0.29), Vector3(0, 0.90, 0.20), Vector2(0.10, 0.11), Vector2(0.075, 0.07)))
	for turn: float in [0.0, PI]:
		f.at(Forge.turn_y(turn), func() -> void:
			f.gauge(Transform3D(Basis(Vector3.RIGHT, -0.05), Vector3(0, 0.82, 0.200)), 3, Vector2(0.17, 0.21), "iron", "glyph"))
	f.band("bronze", 0.12, 0.235, 0.96, 1.03)
	f.plate("stone", Forge.ngon(8, 0.255), 1.03, 1.14, 0.022, Vector2(0.94, 0.94))
	f.plate("bronze", Forge.ngon(8, 0.165), 1.14, 1.21, 0.018, Vector2(0.85, 0.85))
	f.plate("iron", Forge.ngon(8, 0.10), 1.21, 1.25, 0.01)
	f.group = 1
	f.at(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 1.72, 0)), func() -> void:
		f.band("iron", 0.195, 0.285, -0.05, 0.05, 16, 0.5, 0.014)
		f.band("bronze", 0.265, 0.305, -0.035, 0.035, 16, 0.5, 0.01))
	f.at(Transform3D(Basis.IDENTITY, Vector3(0, 1.72, 0)), func() -> void:
		for i in 4:
			var turn := Basis(Vector3.BACK, PI * 0.5 * i)
			f.at(Transform3D(turn, Vector3.ZERO), func() -> void:
				f.block("bronze", Vector3(0, 0.255, 0), Vector3(0.105, 0.135, 0.135), 0.018)
				f.block("bronze", Vector3(0, 0.325, 0), Vector3(0.07, 0.03, 0.08), 0.008)
				f.gem("crystal", Vector3(0, 0.44 if i != 2 else 0.41, 0), 0.062, 0.26, 6)
				for side: float in [0.0, PI]:
					f.at(Forge.turn_y(side), func() -> void:
						f.arc("glyph", 0.225, 0.252, PI * 0.5 + 0.38, PI * 0.5 + 1.19, 0.0535, 3))))
	f.group = 0


## Three jointed leaves on a turntable. Groups: 1 turntable, 2 to 4 the leaves (hinges in LEAVES).
const LEAVES := [[Vector3(-0.30, 1.08, 0.02), 0.98], [Vector3(0.0, 1.24, -0.12), 0.02], [Vector3(0.30, 1.02, 0.06), -1.02]]
const LEAF := [Vector2(0, 0.05), Vector2(0.12, 0.13), Vector2(0.215, 0.34), Vector2(0.215, 0.54), Vector2(0.13, 0.74), Vector2(0, 0.88), Vector2(-0.13, 0.74), Vector2(-0.215, 0.54), Vector2(-0.215, 0.34), Vector2(-0.12, 0.13)]

static func sun_leaf(f: Forge) -> void:
	f.plate("stone_dark", Forge.ngon(8, 0.50), 0.0, 0.13, 0.03, Vector2(0.95, 0.95))
	f.plate("bronze", Forge.ngon(8, 0.42), 0.13, 0.22, 0.02)
	f.plate("bronze", Forge.ngon(8, 0.39), 0.22, 0.32, 0.02, Vector2(0.94, 0.94))
	f.plate("stone", Forge.ngon(8, 0.32), 0.32, 0.50, 0.02, Vector2(0.84, 0.84))
	f.band("bronze", 0.16, 0.265, 0.50, 0.56)
	for i in 4:
		f.at(Forge.turn_y(PI * 0.25 + PI * 0.5 * i), func() -> void:
			f.strut("stone", Vector3(0, 0.02, 0.45), Vector3(0, 0.50, 0.27), Vector2(0.14, 0.13), Vector2(0.10, 0.09), 0.018))
	f.gauge(Transform3D(Basis(Vector3.RIGHT, -0.25), Vector3(0, 0.41, 0.30)), 3, Vector2(0.20, 0.13), "iron", "bar")
	f.group = 1
	f.plate("iron", Forge.ngon(12, 0.20), 0.56, 0.62, 0.012)
	f.plate("bronze", Forge.ngon(8, 0.15), 0.62, 0.72, 0.015, Vector2(0.8, 0.8))
	f.block("iron", Vector3(0, 0.76, 0), Vector3(0.20, 0.12, 0.16), 0.02)
	for i in 3:
		var hinge: Vector3 = LEAVES[i][0]
		var elbow := hinge * Vector3(1.05, 0.0, 1.6) + Vector3(0, 0.88 if i != 1 else 0.96, 0)
		f.strut("bronze", Vector3(hinge.x * 0.18, 0.76, 0), elbow, Vector2(0.085, 0.075), Vector2(0.065, 0.06))
		f.strut("iron", elbow, hinge, Vector2(0.06, 0.06), Vector2(0.05, 0.05))
		for joint: Vector3 in [elbow, hinge, Vector3(hinge.x * 0.22, 0.77, 0)]:
			f.at(Transform3D(Basis(Vector3.BACK, PI * 0.5), joint), func() -> void:
				f.lathe("bronze", PackedVector2Array([Vector2(0.035, -0.075), Vector2(0.052, -0.06), Vector2(0.052, 0.06), Vector2(0.035, 0.075)]), 8)
				f.lathe("iron", PackedVector2Array([Vector2(0.026, -0.09), Vector2(0.026, 0.09)]), 6))
	for i in 3:
		f.group = 2 + i
		var plane := Basis(Vector3.RIGHT, -PI * 0.25) * Basis(Vector3.BACK, LEAVES[i][1])
		f.at(Transform3D(plane, LEAVES[i][0]), func() -> void:
			var outline := PackedVector2Array(LEAF)
			var inner := Forge._inset(outline, 0.022)
			f.frame("bronze", outline, inner, -0.022, 0.022, 0.008)
			f.block("bronze", Vector3(0, 0.05, 0), Vector3(0.085, 0.13, 0.065), 0.014)
			for side: float in [1.0, -1.0]:
				var points := PackedVector3Array()
				var uvs := PackedVector2Array()
				for p in inner:
					points.append(Vector3(p.x, p.y, 0.006 * side))
					uvs.append(Vector2(p.x / 0.88, p.y / 0.88))
				f.face("leaf_panel", points, Vector3(0, 0.4, -side), 0.5, 0.0, PackedVector3Array(), uvs)
				f.at(Transform3D(Basis.from_scale(Vector3(1, 1, side)), Vector3.ZERO), func() -> void:
					f.mark("green", PackedVector2Array([Vector2(-0.010, 0.1), Vector2(0.010, 0.1), Vector2(0.003, 0.84), Vector2(-0.003, 0.84)]), 0.012)))
	f.group = 0


## A tall conductor: stone foot with a copper coil, porcelain insulators, crystals at the ends.
static func storm_rod(f: Forge) -> void:
	f.plate("stone_dark", Forge.ngon(8, 0.47), 0.0, 0.14, 0.03, Vector2(0.95, 0.95))
	f.plate("stone", Forge.ngon(8, 0.39), 0.14, 0.50, 0.03, Vector2(0.86, 0.86))
	for i in 4:
		_buttress(f, PI * 0.25 + PI * 0.5 * i, 0.40, 0.25, 0.86, 0.13)
		f.at(Forge.turn_y(PI * 0.25 + PI * 0.5 * i), func() -> void:
			f.block("bronze", Vector3(0, 0.88, 0.235), Vector3(0.13, 0.10, 0.10), 0.018)
			f.strut("stone_dark", Vector3(0, 0.88, 0.215), Vector3(0, 1.90, 0.10), Vector2(0.09, 0.08), Vector2(0.055, 0.05)))
	for i in 5:
		f.lathe("copper", PackedVector2Array([Vector2(0.265, 0.505 + i * 0.066), Vector2(0.295, 0.522 + i * 0.066), Vector2(0.295, 0.540 + i * 0.066), Vector2(0.265, 0.557 + i * 0.066)]), 14)
	f.plate("stone", Forge.ngon(8, 0.24), 0.50, 1.92, 0.02, Vector2(0.50, 0.50))
	for i in 4:
		f.at(Forge.turn_y(PI * 0.5 * i), func() -> void:
			for k in 4:
				f.at(Transform3D(Basis(Vector3.RIGHT, -0.078), Vector3(0, 0.98 + k * 0.20, 0.189 - k * 0.0157)), func() -> void:
					f.mark("glyph", Forge.rect(0.052 - k * 0.006, 0.14), 0.0)))
	f.band("bronze", 0.06, 0.155, 1.88, 1.98)
	f.plate("bronze", Forge.ngon(8, 0.105), 1.98, 2.34, 0.014, Vector2(0.75, 0.75))
	f.lathe("iron", PackedVector2Array([Vector2(0.055, 2.30), Vector2(0.036, 4.02)]), 8)
	for y: float in [3.02, 3.10, 3.18]:
		_insulator(f, Transform3D(Basis.IDENTITY, Vector3(0, y, 0)), 0.115)
	for side: float in [-1.0, 1.0]:
		var bow := [Vector3(side * 0.05, 2.36, 0), Vector3(side * 0.36, 2.74, 0), Vector3(side * 0.36, 2.98, 0), Vector3(side * 0.27, 3.16, 0), Vector3(side * 0.27, 3.40, 0)]
		f.block("bronze", Vector3(side * 0.09, 2.40, 0), Vector3(0.12, 0.12, 0.13), 0.02)
		for i in 4:
			f.strut("iron", bow[i], bow[i + 1] + (bow[i + 1] - bow[i]).normalized() * 0.03, Vector2(0.072, 0.072) if i < 2 else Vector2(0.056, 0.056))
		var way: Vector3 = (bow[1] - bow[0]).normalized()
		for i in 3:
			_insulator(f, Transform3D(Basis(Vector3.BACK, -side * 0.68), bow[0] + way * (0.14 + i * 0.055)), 0.085)
		_tip(f, Vector3(side * 0.27, 3.42, 0), 0.8)
	f.band("bronze", 0.03, 0.075, 2.62, 2.70)
	_tip(f, Vector3(0, 4.02, 0), 1.15)


static func _insulator(f: Forge, where: Transform3D, radius: float) -> void:
	f.at(where, func() -> void:
		f.lathe("porcelain", PackedVector2Array([Vector2(radius * 0.7, -0.022), Vector2(radius, -0.008), Vector2(radius, 0.008), Vector2(radius * 0.7, 0.022)]), 10, false))


## A crystal in a bronze cup with prongs.
static func _tip(f: Forge, foot: Vector3, size: float) -> void:
	f.at(Transform3D(Basis.from_scale(Vector3.ONE * size), foot), func() -> void:
		f.lathe("bronze", PackedVector2Array([Vector2(0.035, -0.06), Vector2(0.075, 0.03), Vector2(0.075, 0.05), Vector2(0.05, 0.06)]), 6)
		for i in 3:
			var way := Vector3(cos(i * TAU / 3.0), 0, sin(i * TAU / 3.0))
			f.strut("bronze", way * 0.06 + Vector3.UP * 0.03, way * 0.078 + Vector3.UP * 0.15, Vector2(0.032, 0.024), Vector2(0.014, 0.012), 0.004)
		f.gem("crystal", Vector3(0, 0.23, 0), 0.068, 0.38, 6))


## A lying capsule of crystal between two stone heads. The crystal itself shows the charge.
static func battery(f: Forge) -> void:
	var middle := 0.98
	var radius := 0.40
	f.plate("stone_dark", Forge.rect(0.98, 0.84, 0.12), 0.0, 0.11, 0.025)
	for side: float in [-1.0, 1.0]:
		for front: float in [-1.0, 1.0]:
			f.strut("stone", Vector3(side * 0.34, 0.08, front * 0.33), Vector3(side * 0.34, 0.66, front * 0.25), Vector2(0.22, 0.19), Vector2(0.18, 0.13), 0.022)
			f.block("bronze", Vector3(side * 0.34, 0.15, front * 0.36), Vector3(0.25, 0.10, 0.19), 0.02)
		f.block("stone_dark", Vector3(side * 0.34, 0.42, 0), Vector3(0.16, 0.50, 0.44), 0.02)
	f.block("iron", Vector3(0, 0.44, 0), Vector3(0.60, 0.12, 0.30), 0.02)
	f.block("bronze", Vector3(0, 0.51, 0), Vector3(0.52, 0.05, 0.36), 0.012)
	for front: float in [-1.0, 1.0]:
		f.at(Forge.turn_y(0.0 if front > 0.0 else PI), func() -> void:
			f.gauge(Transform3D(Basis.IDENTITY, Vector3(0, 0.30, 0.17)), 3, Vector2(0.20, 0.13), "iron", "glyph"))
	# The crystal: eight long faces, each in three pieces.
	var ring := Forge.ngon(8, radius)
	for i in 8:
		var a := ring[i]
		var c := ring[(i + 1) % 8]
		for s in 3:
			var x0 := -0.42 + s * 0.28
			var points := PackedVector3Array([Vector3(x0, a.y + middle, a.x), Vector3(x0 + 0.28, a.y + middle, a.x), Vector3(x0 + 0.28, c.y + middle, c.x), Vector3(x0, c.y + middle, c.x)])
			var uvs := PackedVector2Array()
			for p in points:
				uvs.append(Vector2(p.x + 0.5, (p.y - middle) / (radius * 1.848) + 0.5))
			f.face("cell", points, Vector3(x0, middle, 0), f.random(0.0, 1.0), 0.0, PackedVector3Array(), uvs)
	f.at(Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0, middle, 0)), func() -> void:
		for side: float in [-1.0, 1.0]:
			f.lathe("stone", PackedVector2Array([Vector2(0.46, 0.335), Vector2(0.485, 0.36), Vector2(0.485, 0.43), Vector2(0.36, 0.52), Vector2(0.30, 0.53)]) if side > 0.0 else PackedVector2Array([Vector2(0.30, -0.53), Vector2(0.36, -0.52), Vector2(0.485, -0.43), Vector2(0.485, -0.36), Vector2(0.46, -0.335)]), 8)
			f.band("bronze", 0.39, 0.445, side * 0.205 - 0.045, side * 0.205 + 0.045, 8))
	for i in 4: # rails between the heads
		var way := Vector2.from_angle(PI * 0.25 + PI * 0.5 * i) * 0.415
		f.block("bronze", Vector3(0, middle + way.y, way.x), Vector3(0.68, 0.045, 0.045), 0.01, Basis(Vector3.RIGHT, PI * 0.25))
	for side: float in [-1.0, 1.0]:
		f.block("bronze", Vector3(side * 0.205, middle + 0.415, 0), Vector3(0.13, 0.07, 0.22), 0.02)
		for front: float in [-1.0, 1.0]:
			f.bolt("copper", Vector3(side * 0.205, middle, front * 0.412), Vector3(0, 0, front), 0.026)
	for front: float in [0.0, PI]:
		f.at(Forge.turn_y(front, Vector3(0, middle, 0)), func() -> void:
			f.panel("iron", Forge.rect(0.34, 0.24, 0.07), 0.34, 0.405, 0.014)
			f.gauge(Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.415)), 5, Vector2(0.29, 0.18), "bronze", "bar", 0.25))


## A lantern house on a stone foot: the roof protects the crystal.
static func energy_lamp(f: Forge) -> void:
	f.plate("stone_dark", Forge.rect(0.54, 0.54, 0.10), 0.0, 0.10, 0.025)
	f.plate("bronze", Forge.rect(0.46, 0.46, 0.08), 0.10, 0.15, 0.014)
	f.plate("stone", Forge.rect(0.42, 0.42, 0.07), 0.15, 1.00, 0.02, Vector2(0.72, 0.72))
	for i in 4:
		f.at(Forge.turn_y(PI * 0.5 * i), func() -> void:
			if i % 2 == 0:
				f.at(Transform3D(Basis(Vector3.RIGHT, -0.07), Vector3(0, 0.64, 0.170)), func() -> void:
					f.panel("cream", PackedVector2Array([Vector2(-0.105, -0.27), Vector2(0.105, -0.27), Vector2(0.075, 0.26), Vector2(-0.075, 0.26)]), -0.02, 0.014, 0.01)
					f.mark("stone", PackedVector2Array([Vector2(0, -0.13), Vector2(0.055, 0.0), Vector2(0, 0.13), Vector2(-0.055, 0.0)]), 0.0155)
					f.mark("glyph", PackedVector2Array([Vector2(0, -0.07), Vector2(0.028, 0.0), Vector2(0, 0.07), Vector2(-0.028, 0.0)]), 0.0165)))
	f.plate("bronze", Forge.rect(0.36, 0.36, 0.06), 0.98, 1.04, 0.014)
	f.plate("bronze", Forge.rect(0.52, 0.52, 0.12), 1.04, 1.12, 0.02)
	f.plate("stone_dark", Forge.rect(0.38, 0.38, 0.09), 1.12, 1.15, 0.01)
	for i in 4:
		f.at(Forge.turn_y(PI * 0.25 + PI * 0.5 * i), func() -> void:
			f.block("bronze", Vector3(0, 1.15, 0.255), Vector3(0.075, 0.09, 0.075), 0.014)
			f.strut("bronze", Vector3(0, 1.13, 0.255), Vector3(0, 1.74, 0.315), Vector2(0.055, 0.055), Vector2(0.05, 0.05))
			f.strut("wood_dark", Vector3(0, 1.56, 0.295), Vector3(0, 1.72, 0.16), Vector2(0.04, 0.035))
			# Roof ribs.
			f.strut("bronze", Vector3(0, 1.80, 0.60), Vector3(0, 1.97, 0.34), Vector2(0.075, 0.05), Vector2(0.06, 0.045))
			f.strut("bronze", Vector3(0, 1.965, 0.35), Vector3(0, 2.20, 0.10), Vector2(0.06, 0.045), Vector2(0.04, 0.04)))
	f.plate("bronze", Forge.rect(0.56, 0.56, 0.10), 1.72, 1.78, 0.014)
	f.lathe("slate", PackedVector2Array([Vector2(0.54, 1.765), Vector2(0.605, 1.775), Vector2(0.605, 1.81), Vector2(0.33, 1.965), Vector2(0.10, 2.20)]), 8, false, 0.5, 1)
	f.lathe("bronze", PackedVector2Array([Vector2(0.12, 2.17), Vector2(0.135, 2.20), Vector2(0.135, 2.235), Vector2(0.075, 2.27), Vector2(0.085, 2.30), Vector2(0.05, 2.36), Vector2(0.01, 2.39)]), 8)
	for i in 4:
		f.at(Transform3D(Basis(Vector3.UP, PI * 0.5 * i) * Basis(Vector3.RIGHT, -1.04), Basis(Vector3.UP, PI * 0.5 * i) * Vector3(0, 1.905, 0.425)), func() -> void:
			f.panel("bronze", PackedVector2Array([Vector2(0, -0.065), Vector2(0.05, 0), Vector2(0, 0.065), Vector2(-0.05, 0)]), -0.01, 0.018, 0.006)
			f.mark("glyph", PackedVector2Array([Vector2(0, -0.045), Vector2(0.034, 0), Vector2(0, 0.045), Vector2(-0.034, 0)]), 0.0195))
	f.lathe("iron", PackedVector2Array([Vector2(0.10, 1.66), Vector2(0.10, 1.70), Vector2(0.14, 1.73)]), 8)
	f.gem("crystal", Vector3(0, 1.42, 0), 0.125, 0.54, 6)
	for i in 3:
		var way := Vector3(cos(i * TAU / 3.0 + 0.5), 0, sin(i * TAU / 3.0 + 0.5))
		f.strut("iron", way * 0.09 + Vector3.UP * 1.70, way * 0.105 + Vector3.UP * 1.50, Vector2(0.022, 0.018), Vector2(0.012, 0.012), 0.004)


## A mast with a wheel (group 1) that turns in the wind.
const HUB := Vector3(0, 3.62, 0.36)

static func wind_catcher(f: Forge) -> void:
	f.plate("stone_dark", Forge.ngon(8, 0.48), 0.0, 0.14, 0.03, Vector2(0.95, 0.95))
	f.plate("stone", Forge.ngon(8, 0.36), 0.14, 1.02, 0.03, Vector2(0.66, 0.66))
	f.band("bronze", 0.20, 0.375, 0.14, 0.21)
	f.band("bronze", 0.10, 0.265, 0.98, 1.07)
	f.gauge(Transform3D(Basis(Vector3.RIGHT, -0.13), Vector3(0, 0.72, 0.285)), 3, Vector2(0.20, 0.20), "iron", "bar")
	for i in 4:
		f.at(Forge.turn_y(PI * 0.25 + PI * 0.5 * i), func() -> void:
			f.block("bronze", Vector3(0, 0.12, 0.43), Vector3(0.17, 0.20, 0.17), 0.022)
			f.strut("wood", Vector3(0, 0.16, 0.42), Vector3(0, 1.96, 0.085), Vector2(0.10, 0.10), Vector2(0.075, 0.07))
			f.block("iron", Vector3(0, 1.10, 0.25), Vector3(0.12, 0.09, 0.12), 0.014))
	f.lathe("wood_dark", PackedVector2Array([Vector2(0.115, 1.05), Vector2(0.105, 2.2), Vector2(0.085, 3.46)]), 8)
	for y: float in [1.92, 2.62, 3.30]:
		f.band("bronze", 0.05, 0.135 - (y - 1.9) * 0.018, y, y + 0.08)
	f.plate("bronze", Forge.ngon(8, 0.15), 3.42, 3.50, 0.014)
	f.block("iron", Vector3(0, 3.62, 0.03), Vector3(0.24, 0.24, 0.50), 0.03)
	f.block("bronze", Vector3(0, 3.75, 0.03), Vector3(0.17, 0.05, 0.40), 0.014)
	for side: float in [-1.0, 1.0]:
		f.at(Forge.turn_y(side * PI * 0.5, Vector3(side * 0.12, 3.62, 0.03)), func() -> void:
			f.mark("glyph", Forge.rect(0.24, 0.045, 0.01), 0.002))
	# The vane behind the wheel, a leaf of cloth in a wooden frame.
	f.strut("wood", Vector3(0, 3.62, -0.20), Vector3(0, 3.68, -0.62), Vector2(0.05, 0.05))
	f.at(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0, 3.70, -0.55)), func() -> void:
		var vane := PackedVector2Array([Vector2(0.0, -0.05), Vector2(0.20, -0.20), Vector2(0.52, -0.16), Vector2(0.62, 0.05), Vector2(0.50, 0.26), Vector2(0.18, 0.18)])
		f.frame("bronze", vane, Forge._inset(vane, 0.022), -0.016, 0.016, 0.006)
		f.panel("cloth", Forge._inset(vane, 0.018), -0.005, 0.005, 0.0))
	f.group = 1
	wheel(f, HUB)
	f.group = 0


static func wheel(f: Forge, hub: Vector3) -> void:
	f.at(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), hub), func() -> void:
		f.lathe("bronze", PackedVector2Array([Vector2(0.13, -0.09), Vector2(0.16, -0.07), Vector2(0.16, 0.05), Vector2(0.10, 0.09)]), 10)
		f.lathe("iron", PackedVector2Array([Vector2(0.08, 0.08), Vector2(0.07, 0.13), Vector2(0.05, 0.14)]), 8)
		f.band("wood", 0.60, 0.635, -0.018, 0.018, 20, 0.5, 0.006))
	f.at(Transform3D(Basis.IDENTITY, hub), func() -> void:
		f.gem("crystal", Vector3(0, 0, 0.20), 0.055, 0.22, 6, Basis(Vector3.RIGHT, PI * 0.5), 0.5)
		for i in 6:
			f.at(Transform3D(Basis(Vector3.BACK, TAU * i / 6.0), Vector3.ZERO), func() -> void:
				f.strut("wood", Vector3(0, 0.10, 0), Vector3(0, 1.20, 0), Vector2(0.055, 0.045), Vector2(0.035, 0.03), 0.008)
				f.at(Transform3D(Basis(Vector3.UP, 0.42), Vector3.ZERO), func() -> void:
					var sail := PackedVector2Array([Vector2(0.0, 0.34), Vector2(0.20, 0.42), Vector2(0.30, 0.90), Vector2(0.20, 1.18), Vector2(0.0, 1.22)])
					f.panel("cream" if i % 2 == 0 else "cloth", sail, -0.006, 0.010, 0.0)
					f.strut("bronze", Vector3(0.0, 1.22, 0.0), Vector3(0.21, 1.17, 0.0), Vector2(0.03, 0.03))
					f.strut("bronze", Vector3(0.20, 1.18, 0.0), Vector3(0.30, 0.90, 0.0), Vector2(0.024, 0.024)))
				f.block("bronze", Vector3(0, 0.62, 0), Vector3(0.09, 0.09, 0.07), 0.014)))
