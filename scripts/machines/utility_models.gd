extends RefCounted
## Models of the machines and benches, after docs/reference/overhaul/utility_equipment.webp: cream and
## mauve shells on dark iron, dark teal panels, amber lamps, cyan crystal. Ports and moving groups are
## named in machine_shapes.gd.

const Forge = preload("res://scripts/machines/forge.gd")


static func _leg(f: Forge, foot: Vector3, head: Vector3, size: float, look := "mauve") -> void:
	f.strut(look, foot + Vector3.UP * 0.05, head, Vector2(size, size * 0.9), Vector2(size * 0.72, size * 0.65), 0.02)
	f.block("iron", foot + Vector3.UP * 0.035, Vector3(size * 1.3, 0.07, size * 1.25), 0.016)


static func _lamp(f: Forge, where: Transform3D, size := Vector2(0.12, 0.035)) -> void:
	f.at(where, func() -> void:
		f.panel("iron", Forge.rect(size.x + 0.03, size.y + 0.03, size.y * 0.4), -0.02, 0.008, 0.005)
		f.mark("amber", Forge.rect(size.x, size.y, size.y * 0.35), 0.0095))


## A crystal behind glass between two iron rings, standing on `foot`.
static func _canister(f: Forge, foot: Vector3, radius: float, height: float) -> void:
	f.at(Transform3D(Basis.IDENTITY, foot), func() -> void:
		f.lathe("iron", PackedVector2Array([Vector2(radius * 1.05, 0), Vector2(radius * 1.15, 0.02), Vector2(radius * 1.15, 0.06), Vector2(radius * 0.9, 0.09)]), 10)
		f.lathe("cream", PackedVector2Array([Vector2(radius * 1.1, height - 0.09), Vector2(radius * 1.15, height - 0.07), Vector2(radius * 1.05, height - 0.02), Vector2(radius * 0.6, height)]), 10)
		f.gem("crystal", Vector3(0, height * 0.5, 0), radius * 0.55, height * 0.72, 6)
		f.glass(func() -> void: f.lathe("water", PackedVector2Array([Vector2(radius, 0.08), Vector2(radius, height - 0.08)]), 10, true, 0.5, 0)))


## Groups: 1, 2 rollers, 3 stones in the hopper, 4 crystals in the tray.
const ROLLERS := [Vector3(-0.215, 0.90, 0), Vector3(0.215, 0.90, 0)]

static func crusher(f: Forge) -> void:
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			_leg(f, Vector3(x * 0.62, 0, z * 0.42), Vector3(x * 0.44, 0.62, z * 0.27), 0.20)
		f.block("iron", Vector3(x * 0.53, 0.34, 0), Vector3(0.07, 0.07, 0.62), 0.012)
		_lamp(f, Transform3D(Basis(Vector3.RIGHT, -0.33), Vector3(x * 0.575, 0.22, 0.462)))
	f.block("iron", Vector3(0, 0.50, -0.02), Vector3(1.02, 0.14, 0.72), 0.02)
	# The housing: an eight-sided tube of mauve with cream fronts, dark inside.
	f.at(Transform3D(Basis.IDENTITY, Vector3(0, 0.90, 0)), func() -> void:
		var outer := Forge.rect(1.16, 0.70, 0.17)
		var inner := Forge.rect(0.92, 0.48, 0.11)
		f.frame("mauve", Forge._inset(outer, 0.03), inner, -0.36, 0.30, 0.01)
		f.frame("cream", outer, inner, 0.22, 0.38, 0.025)
		f.frame("cream", outer, inner, -0.42, -0.28, 0.025)
		f.panel("teal", Forge._inset(inner, -0.02), -0.38, -0.30, 0.0)
		f.mark("hole", inner, -0.299)
		f.frame("iron", Forge._inset(inner, -0.035), Forge._inset(inner, 0.018), 0.34, 0.395, 0.008)
		for x: float in [-1.0, 1.0]:
			_lamp(f, Transform3D(Basis(Vector3.BACK, x * 0.785), Vector3(x * 0.475, 0.238, 0.383)), Vector2(0.10, 0.03))
			for y: float in [-1.0, 1.0]:
				f.bolt("bronze", Vector3(x * 0.525, y * 0.13, 0.38), Vector3.BACK, 0.02)
			f.at(Forge.turn_y(x * PI * 0.5, Vector3(x * 0.55, 0, 0)), func() -> void:
				f.panel("teal", Forge.rect(0.46, 0.30, 0.06), -0.02, 0.014, 0.01))
		f.glass(func() -> void: f.mark("water", inner, 0.372)))
	for i in 2:
		f.group = 1 + i
		f.at(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), ROLLERS[i]), func() -> void:
			f.lathe("steel", PackedVector2Array([Vector2(0.14, -0.27), Vector2(0.175, -0.24), Vector2(0.175, 0.24), Vector2(0.14, 0.27)]), 9)
			f.lathe("bronze", PackedVector2Array([Vector2(0.07, 0.26), Vector2(0.07, 0.31), Vector2(0.05, 0.325)]), 6)
			for k in 9:
				for row in 3:
					var angle := TAU * (k + 0.5 * (row % 2) + 0.5 * i) / 9.0
					var out := Vector3(cos(angle), 0, sin(angle))
					_spike(f, out * 0.163 + Vector3.UP * (row - 1) * 0.165, out, 0.056, 0.066))
	f.group = 0
	# The hopper.
	f.plate("iron", Forge.rect(0.66, 0.54, 0.08), 1.22, 1.29, 0.014)
	f.at(Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.02)), func() -> void:
		f.bowl("mauve", "iron", Forge.rect(0.60, 0.48, 0.10), Forge.rect(1.12, 0.84, 0.18), 1.28, 1.60, 0.045)
		f.rim("cream", Forge.rect(1.16, 0.88, 0.19), Forge.rect(1.03, 0.75, 0.16), 1.55, 1.62, 0.018)
		f.at(Transform3D(Basis(Vector3.RIGHT, 0.51), Vector3(0, 1.43, 0.355)), func() -> void:
			f.panel("cream", PackedVector2Array([Vector2(-0.13, -0.155), Vector2(0.13, -0.155), Vector2(0.23, 0.155), Vector2(-0.23, 0.155)]), -0.03, 0.018, 0.012)
			f.emblem(Transform3D(Basis.IDENTITY, Vector3(0, -0.01, 0.0195)), 0.16, "teal")))
	f.group = 3
	for i in 13:
		var spot := Vector2.from_angle(i * 2.4) * sqrt(i / 13.0) * 0.40
		f.lump("rubble" if i % 4 != 3 else "violet", Vector3(spot.x * 1.05, 1.545 + 0.05 * (1.0 - spot.length() * 2.0) + f.random(-0.01, 0.02), spot.y * 0.72 - 0.02), f.random(0.085, 0.12))
	f.group = 0
	# Chute and tray.
	f.at(Transform3D(Basis(Vector3.RIGHT, 0.62), Vector3(0, 0.50, 0.41)), func() -> void:
		f.block("cream", Vector3(0, 0, 0), Vector3(0.40, 0.05, 0.26), 0.012)
		for x: float in [-1.0, 1.0]:
			f.block("cream", Vector3(x * 0.195, 0.045, 0), Vector3(0.045, 0.11, 0.26), 0.012)
		f.block("iron", Vector3(0, 0.03, 0), Vector3(0.33, 0.015, 0.25), 0.0))
	f.at(Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.47)), func() -> void:
		f.bowl("teal", "iron", Forge.rect(0.60, 0.26, 0.04), Forge.rect(0.68, 0.34, 0.05), 0.05, 0.27, 0.03)
		f.rim("cream", Forge.rect(0.72, 0.38, 0.06), Forge.rect(0.63, 0.29, 0.045), 0.24, 0.29, 0.012)
		f.plate("iron", Forge.rect(0.52, 0.22, 0.04), 0.0, 0.05, 0.01)
		f.gauge(Transform3D(Basis(Vector3.RIGHT, 0.17), Vector3(0, 0.145, 0.158)), 5, Vector2(0.36, 0.12), "cream"))
	f.group = 4
	for i in 16:
		var spot := Vector2(-0.26 + (i % 6) * 0.10 + f.random(-0.02, 0.02), -0.09 + (i / 6) * 0.085 + f.random(-0.02, 0.02))
		f.gem("violet" if i % 3 else "crystal", Vector3(spot.x, 0.235 + f.random(-0.01, 0.025), 0.47 + spot.y), f.random(0.038, 0.055), f.random(0.10, 0.14), 5, Basis(Vector3(f.random(-1, 1), 0.3, f.random(-1, 1)).normalized(), f.random(0.3, 1.4)))
	f.group = 0
	# The crystal beside it, with hoses.
	_canister(f, Vector3(-0.70, 0.62, 0.02), 0.092, 0.50)
	f.block("iron", Vector3(-0.62, 0.66, 0.02), Vector3(0.16, 0.07, 0.12), 0.012)
	for z: float in [-0.05, 0.09]:
		f.pipe("rubber", Forge.bend(PackedVector3Array([Vector3(-0.70, 1.10, z), Vector3(-0.69, 1.27, z), Vector3(-0.58, 1.33, z), Vector3(-0.48, 1.20, z)]), 5), 0.028, 6, 0.22)
	f.pipe("rubber", Forge.bend(PackedVector3Array([Vector3(-0.70, 0.62, 0.02), Vector3(-0.72, 0.47, 0.02), Vector3(-0.60, 0.40, 0.02), Vector3(-0.44, 0.46, 0.02)]), 5), 0.028, 6, 0.22)


static func _spike(f: Forge, foot: Vector3, out: Vector3, size: float, height: float) -> void:
	var side := Vector3.UP * size
	var other := out.cross(Vector3.UP) * size * 0.8
	f.detail = Forge.NEAR
	var corners := [foot + side, foot + other, foot - side, foot - other]
	for i in 4:
		f.face("steel", PackedVector3Array([corners[i], corners[(i + 1) % 4], foot + out * height]), foot, 0.75 if i % 2 else 0.4, 0.4)
	f.detail = Forge.NEAR | Forge.DISTANT


## Groups: 1 turret, 2 upper arm, 3 forearm, 4 claw, 5 the load.
const JOINTS := [Vector3(0, 0.92, 0.14), Vector3(0, 1.06, 0.14), Vector3(0, 1.66, -0.12), Vector3(0, 1.38, 0.52)]

static func harvester(f: Forge) -> void:
	# Four wide wheels carry it.
	for x: float in [-1.0, 1.0]:
		for z: float in [-0.33, 0.33]:
			f.at(Transform3D(Basis(Vector3.BACK, -x * PI * 0.5), Vector3(x * 0.43, 0.23, z)), func() -> void:
				f.lathe("iron", PackedVector2Array([Vector2(0.15, -0.10), Vector2(0.205, -0.075), Vector2(0.205, 0.065), Vector2(0.17, 0.10), Vector2(0.12, 0.10)]), 12)
				f.lathe("cream", PackedVector2Array([Vector2(0.125, 0.07), Vector2(0.125, 0.105), Vector2(0.09, 0.125), Vector2(0.06, 0.125)]), 8)
				f.lathe("teal", PackedVector2Array([Vector2(0.055, 0.12), Vector2(0.045, 0.14)]), 6)
				for i in 12:
					var out := Vector3(cos(TAU * i / 12.0), 0, sin(TAU * i / 12.0))
					f.block("iron", out * 0.203 + Vector3.UP * (-0.045 if i % 2 else 0.035), Vector3(0.075, 0.085, 0.036), 0.0, Basis(Vector3.UP, -TAU * i / 12.0) * Basis(Vector3.BACK, PI * 0.5) * Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.BACK, PI * 0.5)))
		f.strut("orange", Vector3(x * 0.30, 0.28, 0.33), Vector3(x * 0.25, 0.50, 0.22), Vector2(0.055, 0.055))
		f.strut("orange", Vector3(x * 0.30, 0.28, -0.33), Vector3(x * 0.25, 0.50, -0.26), Vector2(0.055, 0.055))
	f.block("iron", Vector3(0, 0.27, 0), Vector3(0.62, 0.14, 0.88), 0.025)
	f.block("iron", Vector3(0, 0.42, 0), Vector3(0.52, 0.18, 0.84), 0.025)
	# The hood.
	f.block("mauve", Vector3(0, 0.62, 0.20), Vector3(0.66, 0.34, 0.52), 0.05, Basis.IDENTITY, Vector2(0.74, 0.66), Vector2(0, -0.045))
	f.block("cream", Vector3(0, 0.50, 0.23), Vector3(0.72, 0.13, 0.56), 0.035)
	f.block("cream", Vector3(0, 0.66, 0.20), Vector3(0.26, 0.31, 0.545), 0.04, Basis.IDENTITY, Vector2(0.8, 0.69), Vector2(0, -0.045))
	f.at(Transform3D(Basis(Vector3.RIGHT, -0.36), Vector3(0, 0.655, 0.435)), func() -> void: f.emblem(Transform3D.IDENTITY, 0.13, "teal"))
	for x: float in [-1.0, 1.0]:
		_lamp(f, Forge.facing(Vector3(x * 0.23, 0.505, 0.515), Vector3(0, 0, 1)), Vector2(0.12, 0.045))
	f.gauge(Transform3D(Basis.IDENTITY, Vector3(0, 0.335, 0.455)), 5, Vector2(0.36, 0.12), "cream")
	# The load bed.
	f.at(Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.34)), func() -> void:
		f.bowl("teal", "iron", Forge.rect(0.72, 0.38, 0.05), Forge.rect(0.90, 0.50, 0.07), 0.50, 0.86, 0.035)
		f.rim("cream", Forge.rect(0.94, 0.54, 0.08), Forge.rect(0.83, 0.43, 0.06), 0.82, 0.89, 0.016)
		for x: float in [-0.40, 0.0, 0.40]:
			f.strut("cream", Vector3(x * 0.86, 0.50, -0.205), Vector3(x, 0.84, -0.262), Vector2(0.055, 0.03), Vector2(0.055, 0.03), 0.008)
		for x: float in [-1.0, 1.0]:
			for z: float in [-0.14, 0.14]:
				f.strut("cream", Vector3(x * 0.375, 0.50, z), Vector3(x * 0.458, 0.84, z), Vector2(0.03, 0.055), Vector2(0.03, 0.055), 0.008)
			f.block("orange", Vector3(x * 0.455, 0.80, 0.0), Vector3(0.05, 0.10, 0.07), 0.01))
	f.group = 5
	for i in 9:
		var spot := Vector3(-0.30 + (i % 5) * 0.15, 0.80, -0.43 + (i / 5) * 0.17)
		f.plant("green" if i % 3 else "deep_green", spot, 0.27, 6, 1.1)
	for i in 5:
		f.gem("pink" if i % 2 else "berry", Vector3(-0.27 + i * 0.13, 1.0 + 0.03 * (i % 2), -0.38 + 0.07 * (i % 2)), 0.035, 0.10, 5)
	for i in 3:
		f.at(Transform3D(Basis(Vector3.BACK, PI * 0.5 + 0.1 * i), Vector3(-0.05 + 0.05 * i, 0.80 + 0.05 * (i % 2), -0.24 - 0.11 * i)), func() -> void:
			f.lathe("wood", PackedVector2Array([Vector2(0.045, -0.28), Vector2(0.05, 0.28)]), 7))
	f.group = 0
	_canister(f, Vector3(0.26, 0.76, 0.02), 0.07, 0.36)
	f.pipe("iron", Forge.bend(PackedVector3Array([Vector3(-0.27, 0.70, -0.02), Vector3(-0.28, 1.05, -0.04), Vector3(-0.33, 1.26, -0.12)]), 4), 0.013, 5)
	f.gem("orange", Vector3(-0.335, 1.29, -0.13), 0.028, 0.10, 6, Basis(Vector3.RIGHT, -0.5), 0.6)
	# Turret and arm.
	f.plate("iron", Forge.ngon(12, 0.17), 0.76, 0.86, 0.014)
	f.at(Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.14)), func() -> void:
		f.plate("iron", Forge.ngon(10, 0.17), 0.74, 0.88, 0.014)
		f.group = 1
		f.plate("bronze", Forge.ngon(10, 0.155), 0.88, 0.94, 0.012)
		for x: float in [-1.0, 1.0]:
			f.block("mauve", Vector3(x * 0.085, 1.02, 0), Vector3(0.05, 0.20, 0.17), 0.014, Basis.IDENTITY, Vector2(1, 0.7)))
	f.group = 2
	_joint(f, JOINTS[1], 0.062, 0.13)
	_beam(f, JOINTS[1], JOINTS[2], 0.115, 0.085)
	f.strut("steel", JOINTS[1] + Vector3(0.0, 0.12, 0.11), JOINTS[1].lerp(JOINTS[2], 0.72) + Vector3(0, 0.04, 0.07), Vector2(0.03, 0.03))
	f.group = 3
	_joint(f, JOINTS[2], 0.055, 0.115)
	_beam(f, JOINTS[2], JOINTS[3], 0.095, 0.07)
	f.pipe("rubber", Forge.bend(PackedVector3Array([JOINTS[2] + Vector3(0.055, 0.02, 0), JOINTS[2].lerp(JOINTS[3], 0.4) + Vector3(0.085, 0.07, 0.02), JOINTS[3] + Vector3(0.05, 0.05, 0)]), 6), 0.017, 5, 0.25)
	f.group = 4
	_joint(f, JOINTS[3], 0.045, 0.10)
	f.at(Transform3D(Basis.IDENTITY, JOINTS[3]), func() -> void:
		f.lathe("iron", PackedVector2Array([Vector2(0.05, -0.12), Vector2(0.075, -0.10), Vector2(0.075, -0.05), Vector2(0.04, -0.02)]), 8)
		f.lathe("glyph", PackedVector2Array([Vector2(0.078, -0.085), Vector2(0.078, -0.07)]), 8, false, 0.5, 0)
		for i in 4:
			var out := Vector3(cos(PI * 0.5 * i + PI * 0.25), 0, sin(PI * 0.5 * i + PI * 0.25))
			f.strut("orange", out * 0.06 + Vector3.UP * -0.09, out * 0.155 + Vector3.UP * -0.19, Vector2(0.045, 0.03), Vector2(0.04, 0.026), 0.006, out.cross(Vector3.UP))
			f.strut("steel", out * 0.15 + Vector3.UP * -0.18, out * 0.055 + Vector3.UP * -0.36, Vector2(0.04, 0.026), Vector2(0.010, 0.010), 0.004, out.cross(Vector3.UP)))
	f.group = 0


static func _joint(f: Forge, where: Vector3, radius: float, width: float) -> void:
	f.at(Transform3D(Basis(Vector3.BACK, PI * 0.5), where), func() -> void:
		f.lathe("iron", PackedVector2Array([Vector2(radius * 0.8, -width * 0.9), Vector2(radius, -width * 0.8), Vector2(radius, width * 0.8), Vector2(radius * 0.8, width * 0.9)]), 10)
		f.lathe("bronze", PackedVector2Array([Vector2(radius * 0.5, -width), Vector2(radius * 0.5, width)]), 6))


static func _beam(f: Forge, from: Vector3, to: Vector3, size: float, end: float) -> void:
	f.strut("cream", from, to, Vector2(size, size * 1.25), Vector2(end, end * 1.2), 0.018)
	f.strut("teal", from.lerp(to, 0.18), from.lerp(to, 0.80), Vector2(size * 1.14, size * 0.62), Vector2(end * 1.18, end * 0.6), 0.008)


## Groups: 1 the crystal in the middle, 2 the murky water, 3 the clear water, 4 the valve wheel.
const WATER_FOOT := 0.43

static func purifier(f: Forge) -> void:
	f.plate("iron", Forge.rect(1.34, 0.98, 0.26), 0.0, 0.09, 0.02)
	f.plate("mauve", Forge.rect(1.22, 0.86, 0.24), 0.08, 0.16, 0.025)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			f.block("mauve", Vector3(x * 0.54, 0.09, z * 0.35), Vector3(0.24, 0.18, 0.20), 0.03, Basis.IDENTITY, Vector2(0.7, 0.7))
		f.at(Transform3D(Basis.IDENTITY, Vector3(x * 0.42, 0, 0)), func() -> void:
			f.lathe("iron", PackedVector2Array([Vector2(0.16, 0.14), Vector2(0.16, 0.30)]), 8)
			f.bowl("cream", "iron", Forge.ngon(8, 0.20), Forge.ngon(8, 0.295), 0.26, 0.44, 0.03)
			f.lathe("murk" if x < 0.0 else "water", PackedVector2Array([Vector2(0.225, 0.40), Vector2(0.225, WATER_FOOT)]), 8, false, 0.5, 2)
			f.group = 2 if x < 0.0 else 3
			f.lathe("murk" if x < 0.0 else "water", PackedVector2Array([Vector2(0.238, WATER_FOOT), Vector2(0.238, 0.70), Vector2(0.238, 0.96)]), 8, false, 0.5, 2)
			f.group = 0
			f.glass(func() -> void: f.lathe("water", PackedVector2Array([Vector2(0.25, 0.42), Vector2(0.285, 0.52), Vector2(0.285, 0.96), Vector2(0.14, 1.13)]), 8, false, 0.5, 0))
			for i in 4:
				var out := Vector3(cos(PI * 0.5 * i + PI * 0.25), 0, sin(PI * 0.5 * i + PI * 0.25))
				f.strut("cream", out * 0.285 + Vector3.UP * 0.40, out * 0.292 + Vector3.UP * 0.56, Vector2(0.09, 0.035), Vector2(0.05, 0.025), 0.008, out)
			f.lathe("cream", PackedVector2Array([Vector2(0.17, 1.095), Vector2(0.175, 1.115), Vector2(0.175, 1.15), Vector2(0.13, 1.18)]), 8)
			f.lathe("bronze", PackedVector2Array([Vector2(0.11, 1.17), Vector2(0.115, 1.19), Vector2(0.115, 1.21), Vector2(0.09, 1.23)]), 8)
			f.lathe("iron", PackedVector2Array([Vector2(0.06, 1.22), Vector2(0.06, 1.27)]), 8))
		var way := Forge.bend(PackedVector3Array([Vector3(x * 0.42, 1.26, 0), Vector3(x * 0.42, 1.46, 0), Vector3(x * 0.33, 1.60, 0), Vector3(x * 0.20, 1.63, 0), Vector3(x * 0.09, 1.56, 0)]), 5)
		f.pipe("stream", way.slice(0, 12), 0.036, 8)
		f.pipe("iron", way.slice(11), 0.046, 8)
		f.at(Transform3D(Basis(Vector3.BACK, PI * 0.5 + x * 0.2), way[11]), func() -> void:
			f.lathe("orange", PackedVector2Array([Vector2(0.05, -0.03), Vector2(0.058, -0.02), Vector2(0.058, 0.02), Vector2(0.05, 0.03)]), 8))
		f.pipe("rubber" if x < 0.0 else "stream", Forge.bend(PackedVector3Array([Vector3(x * 0.42, 0.30, 0.20), Vector3(x * 0.40, 0.24, 0.36), Vector3(x * 0.28, 0.24, 0.40), Vector3(x * 0.16, 0.30, 0.30)]), 5), 0.03, 7, 0.18 if x < 0.0 else 0.0)
	# The tower in the middle.
	f.block("cream", Vector3(0, 0.46, 0), Vector3(0.44, 0.66, 0.50), 0.05, Basis.IDENTITY, Vector2(0.72, 0.76))
	f.at(Transform3D(Basis(Vector3.RIGHT, -0.09), Vector3(0, 0.50, 0.222)), func() -> void:
		f.panel("teal", PackedVector2Array([Vector2(-0.13, -0.20), Vector2(0.13, -0.20), Vector2(0.095, 0.20), Vector2(-0.095, 0.20)]), -0.03, 0.014, 0.01)
		f.mark("glyph", PackedVector2Array([Vector2(0, 0.15), Vector2(0.045, 0.045), Vector2(0.032, 0.0), Vector2(0, -0.018), Vector2(-0.032, 0.0), Vector2(-0.045, 0.045)]), 0.016)
		f.gauge(Transform3D(Basis.IDENTITY, Vector3(0, -0.10, 0.005)), 5, Vector2(0.21, 0.09), "cream"))
	f.lathe("iron", PackedVector2Array([Vector2(0.21, 0.76), Vector2(0.225, 0.78), Vector2(0.225, 0.84), Vector2(0.16, 0.90)]), 10)
	f.lathe("bronze", PackedVector2Array([Vector2(0.12, 0.86), Vector2(0.12, 0.93), Vector2(0.07, 0.95)]), 8)
	f.group = 1
	f.gem("crystal", Vector3(0, 1.17, 0), 0.085, 0.46, 6)
	f.at(Transform3D(Basis.IDENTITY, Vector3(0, 1.17, 0)), func() -> void:
		for y: float in [-0.08, 0.09]:
			f.band("glyph", 0.125, 0.135, y - 0.005, y + 0.005, 14, 0.5, 0.002))
	f.group = 0
	f.glass(func() -> void: f.lathe("water", PackedVector2Array([Vector2(0.17, 0.86), Vector2(0.17, 1.48)]), 12, true, 0.5, 0))
	for x: float in [-1.0, 1.0]:
		f.strut("cream", Vector3(x * 0.20, 0.76, -0.02), Vector3(x * 0.185, 1.50, -0.02), Vector2(0.055, 0.14), Vector2(0.05, 0.12), 0.014)
	f.block("cream", Vector3(0, 1.57, 0), Vector3(0.42, 0.18, 0.34), 0.045, Basis.IDENTITY, Vector2(0.62, 0.62))
	f.block("mauve", Vector3(0, 1.68, 0), Vector3(0.24, 0.07, 0.20), 0.02, Basis.IDENTITY, Vector2(0.7, 0.7))
	_lamp(f, Transform3D(Basis(Vector3.RIGHT, -0.35), Vector3(0, 1.575, 0.142)), Vector2(0.035, 0.09))
	# The valve.
	f.at(Transform3D(Basis.IDENTITY, Vector3(0.30, 0.46, 0.40)), func() -> void:
		f.at(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO), func() -> void:
			f.lathe("iron", PackedVector2Array([Vector2(0.025, -0.20), Vector2(0.025, 0.03)]), 6)
			f.group = 4
			f.band("orange", 0.072, 0.095, -0.012, 0.012, 12, 0.5, 0.005)
			f.lathe("bronze", PackedVector2Array([Vector2(0.03, -0.015), Vector2(0.03, 0.02), Vector2(0.018, 0.03)]), 6))
		for i in 3:
			var out := Vector3(cos(TAU * i / 3.0), sin(TAU * i / 3.0), 0)
			f.strut("orange", out * 0.02, out * 0.08, Vector2(0.018, 0.014), Vector2.ZERO, 0.003)
		f.group = 0)


## Groups: 1 to 3 the berries of the three rows, which appear as the store fills.
static func garden_bed(f: Forge, style: String) -> void:
	var wood := style == "wood"
	var outer := Forge.rect(1.98, 1.98, 0.30)
	var inner := Forge.rect(1.66, 1.66, 0.22)
	f.rim("iron", Forge._inset(outer, 0.05), inner, 0.05, 0.16, 0.014)
	f.rim("wood" if wood else "stone", Forge._inset(outer, 0.02), inner, 0.10, 0.27, 0.02)
	f.rim("wood_dark" if wood else "cream", outer, inner, 0.26, 0.345, 0.022)
	for i in 4:
		f.at(Forge.turn_y(PI * 0.25 + PI * 0.5 * i), func() -> void:
			f.block("mauve", Vector3(0, 0.12, 1.16), Vector3(0.40, 0.24, 0.20), 0.035, Basis.IDENTITY, Vector2(0.85, 0.8))
			f.block("cream", Vector3(0, 0.27, 1.165), Vector3(0.44, 0.175, 0.16), 0.03)
			_lamp(f, Transform3D(Basis.IDENTITY, Vector3(0, 0.27, 1.25)), Vector2(0.14, 0.035)))
		f.at(Forge.turn_y(PI * 0.5 * i), func() -> void:
			f.panel("teal", PackedVector2Array([Vector2(-0.26, 0.10), Vector2(0.26, 0.10), Vector2(0.34, 0.255), Vector2(-0.34, 0.255)]), 0.94, 0.985, 0.012)
			if wood:
				for x: float in [-0.52, 0.52]:
					f.block("bronze", Vector3(x, 0.235, 0.975), Vector3(0.06, 0.20, 0.04), 0.01))
	f.emblem(Transform3D(Basis.IDENTITY, Vector3(-0.17, 0.175, 0.987)), 0.11, "cream")
	f.gauge(Transform3D(Basis.IDENTITY, Vector3(0.09, 0.178, 0.975)), 5, Vector2(0.28, 0.105), "cream")
	f.plate("soil", Forge.rect(1.68, 1.68, 0.22), 0.10, 0.245, 0.0)
	for i in 16:
		f.lump("soil", Vector3(f.random(-0.74, 0.74), 0.245, f.random(-0.74, 0.60)), f.random(0.035, 0.075), 0.6)
	# Water: a pipe around the bed, two gutters between the rows, and the pump that feeds them.
	var loop := PackedVector3Array([Vector3(0.52, 0.375, -0.80), Vector3(-0.66, 0.375, -0.80), Vector3(-0.80, 0.375, -0.66), Vector3(-0.80, 0.375, 0.66), Vector3(-0.66, 0.375, 0.80), Vector3(0.66, 0.375, 0.80), Vector3(0.80, 0.375, 0.66), Vector3(0.80, 0.375, -0.44)])
	f.pipe("stream", loop, 0.026, 7)
	for i in loop.size():
		f.block("iron", loop[i], Vector3(0.085, 0.075, 0.085), 0.014, Basis(Vector3.UP, PI * 0.25 * float(i > 0 and i < loop.size() - 1)))
	for z: float in [-0.27, 0.27]:
		for side: float in [-1.0, 1.0]:
			f.block("iron", Vector3(0, 0.262, z + side * 0.052), Vector3(1.50, 0.05, 0.026), 0.006)
			f.pipe("stream", Forge.bend(PackedVector3Array([Vector3(side * 0.80, 0.375, z), Vector3(side * 0.73, 0.40, z), Vector3(side * 0.68, 0.36, z), Vector3(side * 0.67, 0.27, z)]), 3), 0.018, 6)
			f.block("orange", Vector3(side * 0.80, 0.375, z), Vector3(0.07, 0.07, 0.10), 0.012)
		f.face("stream", PackedVector3Array([Vector3(-0.74, 0.268, z - 0.045), Vector3(0.74, 0.268, z - 0.045), Vector3(0.74, 0.268, z + 0.045), Vector3(-0.74, 0.268, z + 0.045)]), Vector3(0, -1, z), 0.5, 0.0, PackedVector3Array(),
				PackedVector2Array([Vector2(0, 0), Vector2(1.48, 0), Vector2(1.48, 1), Vector2(0, 1)]))
	for z in 3:
		for x in 4:
			if z == 0 and x == 3:
				continue # the pump stands here
			var foot := Vector3(-0.56 + x * 0.36 + f.random(-0.03, 0.03), 0.25, -0.53 + z * 0.53 + f.random(-0.03, 0.03))
			f.plant("green", foot, 0.25, 7, 0.65)
			f.plant("deep_green", foot, 0.17, 4, 1.6)
			f.group = z + 1
			for i in 3:
				var way := Vector3(cos(i * 2.1 + x), 0, sin(i * 2.1 + x))
				f.gem("berry", foot + way * 0.085 + Vector3.UP * (0.13 + 0.03 * i), 0.034, 0.075, 5)
			f.group = 0
	f.at(Transform3D(Basis.IDENTITY, Vector3(0.70, 0, -0.70)), func() -> void:
		f.plate("mauve", Forge.rect(0.52, 0.46, 0.09), 0.20, 0.40, 0.025)
		f.plate("iron", Forge.rect(0.44, 0.38, 0.08), 0.40, 0.45, 0.014)
		f.at(Transform3D(Basis.IDENTITY, Vector3(0.10, 0, 0)), func() -> void:
			f.lathe("water", PackedVector2Array([Vector2(0.115, 0.46), Vector2(0.115, 0.70)]), 8)
			f.glass(func() -> void: f.lathe("water", PackedVector2Array([Vector2(0.135, 0.44), Vector2(0.135, 0.76), Vector2(0.10, 0.81)]), 8, false, 0.5, 0))
			f.lathe("cream", PackedVector2Array([Vector2(0.12, 0.79), Vector2(0.125, 0.81), Vector2(0.11, 0.85), Vector2(0.06, 0.865)]), 8))
		_canister(f, Vector3(-0.13, 0.44, 0.03), 0.065, 0.32)
		f.block("cream", Vector3(-0.13, 0.62, -0.10), Vector3(0.17, 0.38, 0.10), 0.025)
		f.pipe("iron", Forge.bend(PackedVector3Array([Vector3(-0.13, 0.80, -0.10), Vector3(-0.10, 0.90, -0.10), Vector3(0.05, 0.92, -0.06), Vector3(0.10, 0.85, 0)]), 4), 0.022, 6)
		f.pipe("rubber", Forge.bend(PackedVector3Array([Vector3(-0.20, 0.56, -0.10), Vector3(-0.30, 0.56, -0.10), Vector3(-0.32, 0.46, -0.10), Vector3(-0.26, 0.38, -0.10)]), 4), 0.024, 6, 0.2))


## A table with drawers, a wall of tools and a picture of light. It needs no energy.
static func workbench(f: Forge) -> void:
	f.plate("iron", Forge.rect(1.80, 0.72, 0.10), 0.82, 0.88, 0.012)
	for i in 3:
		f.block("wood", Vector3(0, 0.915, -0.265 + 0.265 * i), Vector3(1.90 - 0.06 * absf(i - 1), 0.075, 0.262), 0.014)
	for x: float in [-1.0, 1.0]:
		f.block("cream", Vector3(x * 0.93, 0.905, 0.0), Vector3(0.10, 0.10, 0.66), 0.025)
	# Drawers on the left, a curved leg and a shelf with boxes on the right.
	f.at(Transform3D(Basis.IDENTITY, Vector3(-0.54, 0.44, 0.0)), func() -> void:
		f.frame("cream", Forge.rect(0.68, 0.76, 0.09), Forge.rect(0.54, 0.62, 0.03), -0.32, 0.37, 0.022)
		f.panel("iron", Forge.rect(0.56, 0.64), -0.30, 0.30, 0.0)
		for i in 3:
			f.at(Transform3D(Basis.IDENTITY, Vector3(0, 0.205 - i * 0.205, 0.33)), func() -> void:
				f.panel("teal", Forge.rect(0.51, 0.185, 0.03), -0.04, 0.02, 0.012)
				f.block("orange", Vector3(0, 0.02, 0.045), Vector3(0.18, 0.035, 0.035), 0.01)
				for x: float in [-0.08, 0.08]:
					f.block("iron", Vector3(x, 0.02, 0.028), Vector3(0.025, 0.03, 0.03), 0.004))
		for x: float in [-0.22, 0.22]:
			f.block("mauve", Vector3(x, -0.40, 0.02), Vector3(0.16, 0.08, 0.58), 0.015))
	for z: float in [-0.27, 0.27]:
		f.strut("mauve", Vector3(0.80, 0.0, z), Vector3(0.86, 0.45, z), Vector2(0.16, 0.13), Vector2(0.11, 0.11), 0.02)
		f.strut("cream", Vector3(0.86, 0.42, z), Vector3(0.80, 0.86, z), Vector2(0.11, 0.12), Vector2(0.15, 0.14), 0.02)
	f.block("iron", Vector3(0.85, 0.30, 0), Vector3(0.06, 0.07, 0.46), 0.012)
	f.block("wood", Vector3(0.30, 0.27, 0), Vector3(1.06, 0.045, 0.56), 0.012)
	_box(f, Vector3(0.52, 0.295, 0.08), Vector3(0.40, 0.29, 0.34), "cream")
	_box(f, Vector3(0.10, 0.295, 0.02), Vector3(0.28, 0.22, 0.30), "mauve")
	# The wall.
	f.at(Transform3D(Basis.IDENTITY, Vector3(0, 1.30, -0.38)), func() -> void:
		var outline := PackedVector2Array([Vector2(-0.90, -0.36), Vector2(0.90, -0.36), Vector2(0.90, 0.20), Vector2(0.78, 0.29), Vector2(0.30, 0.31), Vector2(-0.35, 0.37), Vector2(-0.74, 0.32), Vector2(-0.90, 0.14)])
		f.frame("cream", outline, Forge._inset(outline, 0.075), -0.05, 0.06, 0.018)
		f.panel("teal", Forge._inset(outline, 0.06), -0.03, 0.01, 0.0)
		f.at(Transform3D(Basis(Vector3.BACK, 0.09), Vector3(-0.30, 0.375, 0.02)), func() -> void: f.block("mauve", Vector3.ZERO, Vector3(0.80, 0.06, 0.20), 0.02))
		for x: float in [-0.48, -0.12]:
			_lamp(f, Transform3D(Basis(Vector3.BACK, 0.09) * Basis(Vector3.RIGHT, 0.6), Vector3(x, 0.375 + x * 0.09 - 0.02, 0.115)), Vector2(0.20, 0.03))
		f.at(Transform3D(Basis.IDENTITY, Vector3(0, -0.02, 0.022)), func() -> void: _tools(f))
		# The plant in the corner.
		f.at(Transform3D(Basis.IDENTITY, Vector3(0.70, 0.28, 0.03)), func() -> void:
			f.lathe("mauve", PackedVector2Array([Vector2(0.06, 0), Vector2(0.085, 0.09), Vector2(0.095, 0.10), Vector2(0.085, 0.115)]), 8)
			f.plant("green", Vector3(0, 0.10, 0), 0.20, 8, 0.8)
			f.plant("deep_green", Vector3(0, 0.10, 0), 0.24, 6, 0.1)
			for i in 9:
				var y := 0.05 - 0.055 * i
				f.leaf("green" if i % 2 else "deep_green", Vector3(0.10 + 0.02 * sin(i * 1.7), y, 0.07), Vector3(cos(i * 2.2), -0.25, absf(sin(i * 2.2)) + 0.3), 0.10, 0.065)))
	# On the table.
	f.at(Transform3D(Basis.IDENTITY, Vector3(-0.72, 0.955, -0.12)), func() -> void:
		f.lathe("mauve", PackedVector2Array([Vector2(0.14, 0), Vector2(0.14, 0.03), Vector2(0.09, 0.06)]), 8)
		f.lathe("iron", PackedVector2Array([Vector2(0.075, 0.05), Vector2(0.085, 0.09), Vector2(0.06, 0.11)]), 8)
		f.gem("crystal", Vector3(0, 0.235, 0), 0.062, 0.28, 6))
	f.at(Transform3D(Basis.IDENTITY, Vector3(-0.20, 0.955, 0.0)), func() -> void:
		f.lathe("iron", PackedVector2Array([Vector2(0.10, 0), Vector2(0.10, 0.015), Vector2(0.06, 0.03)]), 8)
		f.lathe("glyph", PackedVector2Array([Vector2(0.05, 0.031), Vector2(0.0, 0.032)]), 8, false, 0.5, 0)
		f.at(Transform3D(Basis(Vector3.RIGHT, -0.25), Vector3(0, 0.15, -0.03)), func() -> void:
			f.frame("iron", Forge.rect(0.46, 0.23, 0.03), Forge.rect(0.435, 0.205, 0.024), -0.006, 0.006, 0.002)
			f.mark("screen", Forge.rect(0.44, 0.21, 0.025), 0.001)
			f.emblem(Transform3D(Basis.IDENTITY, Vector3(-0.08, -0.01, 0.003)), 0.12)
			for i in 4:
				f.at(Transform3D(Basis.IDENTITY, Vector3(0.12, 0.06 - i * 0.035, 0.003)), func() -> void: f.mark("glyph", Forge.rect(0.10 - 0.03 * (i % 2), 0.012), 0.0))))
	f.at(Transform3D(Basis(Vector3.UP, 0.12), Vector3(0.28, 0.954, 0.14)), func() -> void:
		f.block("teal", Vector3(0, 0.004, 0), Vector3(0.44, 0.012, 0.28), 0.003)
		f.block("steel", Vector3(-0.08, 0.018, 0.03), Vector3(0.24, 0.014, 0.03), 0.004, Basis(Vector3.UP, 0.5))
		f.gem("violet", Vector3(0.12, 0.05, -0.03), 0.045, 0.12, 6, Basis(Vector3.BACK, 1.3)))
	f.block("iron", Vector3(0.74, 0.985, 0.20), Vector3(0.18, 0.06, 0.20), 0.014) # a vice
	for z: float in [0.11, 0.29]:
		f.block("steel", Vector3(0.74, 1.05, z), Vector3(0.18, 0.11, 0.05), 0.014)
	f.at(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.74, 1.03, 0.36)), func() -> void: f.lathe("bronze", PackedVector2Array([Vector2(0.018, -0.12), Vector2(0.018, 0.05)]), 6))
	f.block("bronze", Vector3(0.74, 1.03, 0.40), Vector3(0.14, 0.018, 0.018), 0.004, Basis(Vector3.BACK, 0.6))
	_box(f, Vector3(0.50, 0.955, -0.20), Vector3(0.24, 0.16, 0.16), "cream")


static func _box(f: Forge, foot: Vector3, size: Vector3, look: String) -> void:
	f.at(Transform3D(Basis.IDENTITY, foot), func() -> void:
		f.block("iron", Vector3(0, 0.02, 0), Vector3(size.x * 0.96, 0.04, size.z * 0.96), 0.008)
		f.block(look, Vector3(0, size.y * 0.42, 0), Vector3(size.x, size.y * 0.62, size.z), 0.02)
		f.block(look, Vector3(0, size.y * 0.86, 0), Vector3(size.x * 1.04, size.y * 0.24, size.z * 1.04), 0.022)
		f.block("orange", Vector3(0, size.y * 0.72, size.z * 0.5), Vector3(size.x * 0.16, size.y * 0.42, 0.03), 0.008)
		f.block("orange", Vector3(0, size.y * 0.97, 0), Vector3(size.x * 0.16, 0.02, size.z * 0.98), 0.004))


static func _tools(f: Forge) -> void:
	f.at(Transform3D(Basis.IDENTITY, Vector3(-0.22, 0.04, 0)), func() -> void: # wrench
		f.block("steel", Vector3.ZERO, Vector3(0.032, 0.24, 0.018), 0.005)
		for y: float in [-1.0, 1.0]:
			for x: float in [-1.0, 1.0]:
				f.block("steel", Vector3(x * 0.022, y * 0.145, 0), Vector3(0.022, 0.06, 0.02), 0.005, Basis(Vector3.BACK, -x * y * 0.35)))
	f.at(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.04, 0)), func() -> void: # pickaxe
		f.block("wood", Vector3(0, -0.04, 0), Vector3(0.034, 0.30, 0.03), 0.008)
		f.block("orange", Vector3(0, -0.13, 0), Vector3(0.042, 0.10, 0.036), 0.008)
		f.block("steel", Vector3(0, 0.115, 0), Vector3(0.07, 0.05, 0.045), 0.01)
		for x: float in [-1.0, 1.0]:
			f.strut("steel", Vector3(x * 0.03, 0.115, 0), Vector3(x * 0.15, 0.065, 0), Vector2(0.04, 0.03), Vector2(0.012, 0.012), 0.005))
	f.at(Transform3D(Basis.IDENTITY, Vector3(0.21, 0.04, 0)), func() -> void: # pliers
		for x: float in [-1.0, 1.0]:
			f.strut("steel", Vector3(-x * 0.012, -0.02, 0), Vector3(x * 0.022, 0.13, 0), Vector2(0.026, 0.02), Vector2(0.012, 0.014), 0.004)
			f.strut("orange", Vector3(x * 0.012, 0.0, 0), Vector3(x * 0.05, -0.15, 0), Vector2(0.026, 0.024), Vector2(0.022, 0.02), 0.005)
		f.bolt("bronze", Vector3(0, 0, 0.012), Vector3.BACK, 0.018))
	f.block("wood", Vector3(0.45, -0.08, 0.05), Vector3(0.28, 0.025, 0.12), 0.006)
	for i in 4:
		f.at(Transform3D(Basis.IDENTITY, Vector3(0.36 + i * 0.062, -0.065, 0.05)), func() -> void:
			f.lathe("porcelain" if i % 2 else "teal", PackedVector2Array([Vector2(0.024, 0), Vector2(0.024, 0.08), Vector2(0.012, 0.095)]), 7)
			f.lathe("orange", PackedVector2Array([Vector2(0.014, 0.092), Vector2(0.014, 0.115)]), 6))
	f.block("wood", Vector3(-0.50, 0.02, 0.05), Vector3(0.26, 0.025, 0.12), 0.006)
	for i in 2:
		f.at(Transform3D(Basis.IDENTITY, Vector3(-0.56 + i * 0.11, 0.033, 0.05)), func() -> void:
			f.lathe("violet" if i else "crystal", PackedVector2Array([Vector2(0.034, 0), Vector2(0.034, 0.07)]), 7)
			f.lathe("iron", PackedVector2Array([Vector2(0.038, 0.065), Vector2(0.038, 0.085), Vector2(0.02, 0.10)]), 7))


## A bench of the ancient builders: a crystal floats in a stone ring over a table of light. Group 1 = the crystal.
const FOCUS := Vector3(0, 1.50, -0.30)

static func crystal_bench(f: Forge) -> void:
	for x: float in [-1.0, 1.0]:
		f.block("stone_dark", Vector3(x * 0.72, 0.06, 0), Vector3(0.44, 0.12, 0.82), 0.03)
		f.block("stone", Vector3(x * 0.72, 0.45, -0.01), Vector3(0.36, 0.72, 0.68), 0.04, Basis.IDENTITY, Vector2(0.86, 0.90))
		f.block("bronze", Vector3(x * 0.72, 0.16, -0.01), Vector3(0.40, 0.07, 0.73), 0.016)
		f.gauge(Transform3D(Basis(Vector3.RIGHT, -0.04), Vector3(x * 0.72, 0.52, 0.330)), 3, Vector2(0.19, 0.32), "bronze", "glyph")
	f.block("stone_dark", Vector3(0, 0.42, -0.22), Vector3(1.12, 0.60, 0.12), 0.02)
	f.at(Transform3D(Basis.IDENTITY, Vector3(0, 0.46, -0.16)), func() -> void: f.emblem(Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.002)), 0.30, "bronze"))
	f.plate("stone_dark", Forge.rect(1.94, 0.90, 0.12), 0.82, 0.93, 0.025)
	f.rim("bronze", Forge.rect(1.97, 0.93, 0.13), Forge.rect(1.70, 0.66, 0.08), 0.92, 0.98, 0.014)
	f.plate("wood", Forge.rect(1.72, 0.68, 0.08), 0.92, 0.968, 0.0)
	# The ring with the crystal.
	f.block("stone", Vector3(0, 1.06, -0.36), Vector3(1.66, 0.18, 0.16), 0.03)
	for x: float in [-1.0, 1.0]:
		f.strut("stone", Vector3(x * 0.72, 1.05, -0.36), Vector3(x * 0.62, 1.62, -0.36), Vector2(0.20, 0.17), Vector2(0.13, 0.13), 0.025)
		f.block("bronze", Vector3(x * 0.62, 1.65, -0.36), Vector3(0.17, 0.10, 0.17), 0.02)
		f.gem("crystal", Vector3(x * 0.62, 1.79, -0.36), 0.05, 0.22, 6)
		f.strut("bronze", Vector3(x * 0.63, 1.50, -0.36), Vector3(x * 0.32, 1.50, -0.36), Vector2(0.07, 0.07))
	f.at(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 1.50, -0.37)), func() -> void:
		f.band("stone", 0.27, 0.37, -0.065, 0.065, 12, 0.5, 0.02)
		f.band("bronze", 0.25, 0.28, -0.05, 0.05, 12, 0.5, 0.008))
	f.at(Transform3D(Basis.IDENTITY, Vector3(0, 1.50, -0.37)), func() -> void:
		for i in 8:
			f.arc("glyph", 0.305, 0.335, TAU * (i + 0.2) / 8.0, TAU * (i + 0.8) / 8.0, 0.0675, 2))
	f.group = 1
	f.gem("crystal", FOCUS + Vector3(0, 0, -0.06), 0.105, 0.42, 6)
	f.group = 0
	# The table of light and the tools.
	f.at(Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 0.969, 0.06)), func() -> void:
		f.panel("iron", Forge.ngon(12, 0.24), 0.0, 0.016, 0.006)
		f.mark("screen", Forge.ngon(12, 0.20), 0.0175)
		for i in 6:
			f.arc("glyph", 0.205, 0.222, TAU * (i + 0.15) / 6.0, TAU * (i + 0.85) / 6.0, 0.018, 3))
	f.at(Transform3D(Basis(Vector3.UP, 0.5), Vector3(-0.55, 0.985, 0.10)), func() -> void:
		f.block("wood", Vector3(0, 0.012, 0.07), Vector3(0.04, 0.035, 0.22), 0.01)
		f.block("steel", Vector3(0, 0.02, -0.07), Vector3(0.14, 0.06, 0.06), 0.012))
	f.block("bronze", Vector3(0.55, 1.0, 0.04), Vector3(0.26, 0.06, 0.18), 0.014)
	for i in 3:
		f.gem("violet" if i == 1 else "crystal", Vector3(0.47 + i * 0.08, 1.06, 0.04), 0.026, 0.10, 5)


## A chest of stone and metal with a crystal lock.
static func vault(f: Forge) -> void:
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			_leg(f, Vector3(x * 0.50, 0, z * 0.32), Vector3(x * 0.42, 0.30, z * 0.26), 0.17)
	f.plate("iron", Forge.rect(1.12, 0.74, 0.14), 0.16, 0.26, 0.02)
	f.plate("teal", Forge.rect(1.16, 0.78, 0.14), 0.22, 0.62, 0.02, Vector2(1.04, 1.05))
	for x: float in [-1.0, 1.0]: # stone corners
		f.at(Transform3D(Basis.IDENTITY, Vector3(x * 0.50, 0.42, 0)), func() -> void: f.block("mauve", Vector3.ZERO, Vector3(0.27, 0.42, 0.88), 0.055, Basis.IDENTITY, Vector2(1.06, 1.03)))
		f.block("cream", Vector3(x * 0.38, 0.27, 0), Vector3(0.12, 0.13, 0.91), 0.03)
	f.block("cream", Vector3(0, 0.255, 0), Vector3(0.70, 0.09, 0.86), 0.025)
	f.plate("iron", Forge.rect(1.20, 0.86, 0.14), 0.62, 0.68, 0.012)
	for x: float in [-1.0, 1.0]:
		f.at(Transform3D(Basis.IDENTITY, Vector3(x * 0.33, 0.65, 0.4315)), func() -> void: f.mark("glyph", Forge.rect(0.24, 0.022, 0.006), 0.0))
	# The lid.
	f.plate("cream", Forge.rect(1.28, 0.94, 0.15), 0.67, 0.80, 0.03)
	f.plate("cream", Forge.rect(1.24, 0.90, 0.15), 0.79, 1.02, 0.03, Vector2(0.86, 0.66))
	for x: float in [-1.0, 1.0]:
		f.block("mauve", Vector3(x * 0.47, 0.90, 0), Vector3(0.27, 0.235, 0.92), 0.04, Basis.IDENTITY, Vector2(0.78, 0.70), Vector2(-x * 0.035, 0))
	f.block("mauve", Vector3(0, 0.99, 0), Vector3(0.46, 0.09, 0.46), 0.03, Basis.IDENTITY, Vector2(0.8, 0.75))
	for x: float in [-1.0, 1.0]: # handles
		for z: float in [-0.17, 0.17]:
			f.strut("cream", Vector3(x * 0.60, 0.80, z), Vector3(x * 0.62, 1.07, z * 0.82), Vector2(0.06, 0.06), Vector2(0.05, 0.05))
			f.block("iron", Vector3(x * 0.60, 0.80, z), Vector3(0.10, 0.10, 0.10), 0.02)
		f.at(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(x * 0.62, 1.08, 0)), func() -> void: f.lathe("orange", PackedVector2Array([Vector2(0.026, -0.15), Vector2(0.034, -0.13), Vector2(0.034, 0.13), Vector2(0.026, 0.15)]), 8))
	# The lock.
	f.at(Transform3D(Basis.IDENTITY, Vector3(0, 0.66, 0.43)), func() -> void:
		f.panel("iron", PackedVector2Array([Vector2(-0.24, -0.05), Vector2(-0.12, -0.17), Vector2(0.12, -0.17), Vector2(0.24, -0.05), Vector2(0.24, 0.05), Vector2(0.12, 0.17), Vector2(-0.12, 0.17), Vector2(-0.24, 0.05)]), -0.05, 0.035, 0.016)
		f.panel("bronze", PackedVector2Array([Vector2(0, -0.20), Vector2(0.095, -0.05), Vector2(0.095, 0.08), Vector2(0, 0.20), Vector2(-0.095, 0.08), Vector2(-0.095, -0.05)]), 0.02, 0.055, 0.012)
		f.gem("crystal", Vector3(0, 0, 0.06), 0.068, 0.30, 6)
		for x: float in [-1.0, 1.0]:
			_lamp(f, Transform3D(Basis.IDENTITY, Vector3(x * 0.165, 0, 0.038)), Vector2(0.06, 0.03)))
	f.emblem(Transform3D(Basis(Vector3.RIGHT, 0.045), Vector3(0, 0.40, 0.402)), 0.13, "cream")
	for z: float in [-1.0, 1.0]:
		for x: float in [-0.52, -0.40, 0.40, 0.52]:
			f.bolt("bronze", Vector3(x, 0.735, z * 0.47), Vector3(0, 0, z), 0.018)


static func lift(f: Forge) -> void:
	f.plate("stone_dark", Forge.rect(2.20, 2.20, 0.34), 0.0, 0.075, 0.02)
	f.rim("bronze", Forge.rect(2.10, 2.10, 0.32), Forge.rect(1.90, 1.90, 0.28), 0.07, 0.115, 0.012)
	f.plate("iron", Forge.ngon(16, 0.62), 0.07, 0.10, 0.01)
	f.at(Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 0.1015, 0)), func() -> void:
		for i in 8:
			f.arc("glyph", 0.44, 0.52, TAU * (i + 0.12) / 8.0, TAU * (i + 0.88) / 8.0, 0.0, 3)
		f.mark("glyph", Forge.ngon(6, 0.14), 0.0))
	for i in 4:
		f.at(Forge.turn_y(PI * 0.25 + PI * 0.5 * i), func() -> void:
			f.block("bronze", Vector3(0, 0.09, 1.32), Vector3(0.36, 0.14, 0.14), 0.025)
			f.gem("crystal", Vector3(0, 0.19, 1.32), 0.045, 0.14, 6, Basis.IDENTITY, 0.6))
	f.at(Transform3D(Basis.IDENTITY, Vector3(0, 0, -1.22)), func() -> void:
		f.block("stone_dark", Vector3(0, 0.08, 0), Vector3(0.76, 0.16, 0.40), 0.03)
		f.block("stone", Vector3(0, 0.56, 0), Vector3(0.62, 0.86, 0.30), 0.04, Basis.IDENTITY, Vector2(0.84, 0.90))
		for x: float in [-1.0, 1.0]:
			f.strut("bronze", Vector3(x * 0.33, 0.12, 0), Vector3(x * 0.27, 1.02, 0), Vector2(0.09, 0.33), Vector2(0.08, 0.29), 0.018)
		f.block("bronze", Vector3(0, 1.03, 0), Vector3(0.64, 0.12, 0.36), 0.025)
		f.at(Transform3D(Basis(Vector3.RIGHT, -0.03), Vector3(0, 0.58, 0.15)), func() -> void:
			f.panel("iron", Forge.rect(0.32, 0.56, 0.06), -0.02, 0.014, 0.01)
			for y: float in [0.15, 0.03, -0.13, -0.25]:
				_arrow(f, y, 1.0 if y > 0.0 else -1.0))
		f.lathe("bronze", PackedVector2Array([Vector2(0.10, 1.08), Vector2(0.13, 1.12), Vector2(0.10, 1.16)]), 8)
		f.gem("crystal", Vector3(0, 1.36, 0), 0.10, 0.46, 6)
		for i in 4:
			var out := Vector3(cos(PI * 0.5 * i + PI * 0.25), 0, sin(PI * 0.5 * i + PI * 0.25))
			f.strut("bronze", out * 0.10 + Vector3.UP * 1.12, out * 0.125 + Vector3.UP * 1.32, Vector2(0.035, 0.03), Vector2(0.014, 0.012), 0.005, out))


static func _arrow(f: Forge, y: float, way: float) -> void:
	for x: float in [-1.0, 1.0]:
		f.mark("glyph", PackedVector2Array([Vector2(x * 0.09, y), Vector2(0, y + 0.07 * way), Vector2(0, y + 0.105 * way), Vector2(x * 0.09, y + 0.035 * way)]), 0.016)


static func lift_plate(f: Forge) -> void:
	f.plate("stone", Forge.rect(1.84, 1.84, 0.28), -0.07, 0.07, 0.02)
	f.rim("bronze", Forge.rect(1.92, 1.92, 0.30), Forge.rect(1.70, 1.70, 0.25), -0.05, 0.08, 0.018)
	f.at(Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3.ZERO), func() -> void:
		f.panel("iron", Forge.ngon(8, 0.66), 0.05, 0.078, 0.006)
		f.panel("bronze", Forge.ngon(8, 0.30), 0.05, 0.082, 0.004)
		f.panel("stone_dark", Forge.ngon(8, 0.25), 0.05, 0.084, 0.004)
		f.emblem(Transform3D(Basis.IDENTITY, Vector3(0, -0.02, 0.0855)), 0.26)
		for i in 8:
			f.arc("glyph", 0.46, 0.51, TAU * (i + 0.1) / 8.0, TAU * (i + 0.9) / 8.0, 0.0795, 2))
	f.lathe("iron", PackedVector2Array([Vector2(0.24, -0.17), Vector2(0.34, -0.12), Vector2(0.40, -0.06)]), 10)
	f.at(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, -0.1715, 0)), func() -> void: f.mark("glyph", Forge.ngon(10, 0.18), 0.0))
	for i in 4:
		f.at(Forge.turn_y(PI * 0.25 + PI * 0.5 * i), func() -> void:
			f.block("iron", Vector3(0, -0.09, 0.90), Vector3(0.20, 0.08, 0.20), 0.016)
			f.gem("crystal", Vector3(0, -0.20, 0.90), 0.07, 0.24, 6)
			f.block("bronze", Vector3(0, 0.05, 1.12), Vector3(0.34, 0.09, 0.10), 0.02))
