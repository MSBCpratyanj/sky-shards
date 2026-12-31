extends RefCounted
## What one finds on the isles of the outer sky: the chest of the ancients with its lid, the shrine, the lookout, and the
## camp of a traveller. The first three are made with scripts/ancient/kit.gd, the camp with the wood and cloth of the buildings.

const Builder = preload("res://scripts/ruins/ruin_builder.gd")
const Looks = preload("res://scripts/ancient/looks.gd")
const Parts = preload("res://scripts/building/part_builder.gd")

const LID := 0.66 ## height of the hinge of the chest, above its foot
const HINGE := 0.36 ## behind its middle
const CHEST := [Color(1.10, 1.02, 0.94), Color(1.0, 0.72, 0.26), Color(0.42, 0.47, 0.18), 0.35]

static var _made := {}


## { mesh, solids } of "chest", "lid", "shrine", "lookout" or "camp".
static func get_model(what: String) -> Dictionary:
	if not _made.has(what):
		if what == "camp":
			var p := Parts.new(5)
			_camp(p)
			_made[what] = { "mesh": p.mesh(), "solids": p.solids }
		else:
			var b: Builder = Builder.new(hash(what), "treasure")
			match what:
				"chest": _chest(b)
				"lid": _lid(b)
				"shrine": _shrine(b)
				"lookout": _lookout(b)
			_made[what] = { "mesh": b.mesh(), "solids": b.solids }
	return _made[what]


## An open chest has lost its light, so there are two of this material.
static func chest_look(open: bool) -> ShaderMaterial:
	var look := Looks.of("treasure open" if open else "treasure", CHEST)
	look.set_shader_parameter("power", 0.02 if open else 1.0)
	return look


# --- The chest --------------------------------------------------------------

## A shrine in small: a casket of stone and bronze with lit lines on a round foot. It looks towards -z.
static func _chest(b: Builder) -> void:
	b.tier(Vector3.ZERO, 1.02, -0.4, 0.12, 8, { "inner": 0.70, "moss": 0.25 })
	b.ring(b.STONE, Vector3.ZERO, 0.0, 0.72, -0.1, 0.115, 0.0, TAU, 8, 0.008, 0.01, b.DOWN)
	b.taper(b.STONE, Vector3(0, 0.12, 0), Vector2(1.00, 0.68), Vector2(1.12, 0.78), 0.50, 0.03, b.DOWN | b.UP, b.PANEL)
	b.box(b.BRONZE, Vector3(0, 0.15, 0), Vector3(1.10, 0.09, 0.78), 0.02)
	for x: float in [-1.0, 1.0]: # straps
		b.block(b.BRONZE, PackedVector3Array([Vector3(x * 0.34 - 0.05, 0.16, -0.37), Vector3(x * 0.34 + 0.05, 0.16, -0.37), Vector3(x * 0.34 + 0.05, 0.16, 0.37), Vector3(x * 0.34 - 0.05, 0.16, 0.37),
				Vector3(x * 0.38 - 0.05, 0.63, -0.42), Vector3(x * 0.38 + 0.05, 0.63, -0.42), Vector3(x * 0.38 + 0.05, 0.63, 0.42), Vector3(x * 0.38 - 0.05, 0.63, 0.42)]), 0.012)
		for z: float in [-1.0, 1.0]: # claws at the corners
			b.block(b.BRONZE, PackedVector3Array([Vector3(x * 0.46, 0.10, z * 0.30), Vector3(x * 0.62, 0.10, z * 0.30), Vector3(x * 0.62, 0.10, z * 0.46), Vector3(x * 0.46, 0.10, z * 0.46),
					Vector3(x * 0.50, 0.42, z * 0.31), Vector3(x * 0.585, 0.42, z * 0.31), Vector3(x * 0.585, 0.42, z * 0.415), Vector3(x * 0.50, 0.42, z * 0.415)]) if x * z > 0.0 else PackedVector3Array([
					Vector3(x * 0.46, 0.10, z * 0.46), Vector3(x * 0.62, 0.10, z * 0.46), Vector3(x * 0.62, 0.10, z * 0.30), Vector3(x * 0.46, 0.10, z * 0.30),
					Vector3(x * 0.50, 0.42, z * 0.415), Vector3(x * 0.585, 0.42, z * 0.415), Vector3(x * 0.585, 0.42, z * 0.31), Vector3(x * 0.50, 0.42, z * 0.31)]), 0.012)
	# The rim, and inside a bed of light.
	for z: float in [-1.0, 1.0]:
		b.box(b.BRONZE, Vector3(0, 0.62, z * 0.36), Vector3(1.18, 0.08, 0.10), 0.018)
	for x: float in [-1.0, 1.0]:
		b.box(b.BRONZE, Vector3(x * 0.54, 0.62, 0), Vector3(0.10, 0.08, 0.64), 0.018)
	b.sheet(b.ENERGY, PackedVector3Array([Vector3(-0.5, 0.585, -0.32), Vector3(0.5, 0.585, -0.32), Vector3(0.5, 0.585, 0.32), Vector3(-0.5, 0.585, 0.32)]), Vector3.UP)
	b.diamond(Vector3(0, 0.36, -0.385), 0.17)
	b.diamond(Vector3(0, 0.36, 0.385), 0.12, 1.0)
	b.solid(Vector3(0, 0.36, 0), Vector3(1.16, 0.96, 0.82))
	b.solid(Vector3(0, -0.13, 0), Vector3(1.62, 0.5, 1.62), PI * 0.125)


## The lid, measured from its hinge at the back.
static func _lid(b: Builder) -> void:
	b.taper(b.STONE, Vector3(0, 0.0, -HINGE), Vector2(1.16, 0.80), Vector2(0.86, 0.46), 0.24, 0.03, b.DOWN, b.SIGN)
	b.box(b.BRONZE, Vector3(0, 0.03, -HINGE), Vector3(1.20, 0.07, 0.84), 0.018)
	b.box(b.BRONZE, Vector3(0, 0.25, -HINGE), Vector3(0.70, 0.05, 0.32), 0.014)
	b.gem(b.EMBER, Vector3(0, 0.36, -HINGE), 0.075, 0.26)
	for x: float in [-1.0, 1.0]:
		b.block(b.BRONZE, PackedVector3Array([Vector3(x * 0.38 - 0.05, 0.0, -0.43 - HINGE), Vector3(x * 0.38 + 0.05, 0.0, -0.43 - HINGE), Vector3(x * 0.38 + 0.05, 0.0, 0.43 - HINGE), Vector3(x * 0.38 - 0.05, 0.0, 0.43 - HINGE),
				Vector3(x * 0.30 - 0.05, 0.265, -0.25 - HINGE), Vector3(x * 0.30 + 0.05, 0.265, -0.25 - HINGE), Vector3(x * 0.30 + 0.05, 0.265, 0.25 - HINGE), Vector3(x * 0.30 - 0.05, 0.265, 0.25 - HINGE)]), 0.012)
	b.box(b.BRONZE, Vector3(0, -0.05, -0.43 - HINGE), Vector3(0.22, 0.20, 0.06), 0.015)


# --- The shrine -------------------------------------------------------------

## Three leaning stones around a bowl in which a crystal floats, under half a ring.
static func _shrine(b: Builder) -> void:
	b.tier(Vector3.ZERO, 2.5, -0.6, 0.16, 8, { "inner": 1.55, "moss": 0.2 })
	b.ring(b.PALE, Vector3.ZERO, 0.5, 1.56, 0.0, 0.158, 0.2, TAU + 0.2, 8, 0.010, 0.02, b.DOWN, b.PANEL)
	b.solid_disc(Vector3.ZERO, 2.5, -0.5, 0.15, 8) # one steps up on it
	for i in 3:
		var turn := TAU * i / 3.0 + PI * 0.5
		var out := Vector3(cos(turn), 0, sin(turn))
		var before := b.enter(out * 1.85 + Vector3(0, 0.12, 0), -turn - PI * 0.5)
		b.box(b.BRONZE, Vector3(0, 0.08, 0), Vector3(0.86, 0.12, 0.66), 0.025)
		b.taper(b.STONE, Vector3(0, 0.12, 0), Vector2(0.78, 0.58), Vector2(0.46, 0.36), 1.75, 0.045, b.DOWN, b.SIGN, Vector3(0, 0, -0.42), 0.08)
		b.box(b.BRONZE, Vector3(0, 1.90, -0.43), Vector3(0.52, 0.10, 0.42), 0.02)
		b.gem(b.CYAN, Vector3(0, 2.14, -0.43), 0.10, 0.42)
		b.solid_taper(Vector3(0, 0, 0), Vector2(0.8, 0.6), Vector2(0.5, 0.4), 1.9, Vector3(0, 0, -0.42))
		b.leave(before)
		b.channel(out * 1.40 + Vector3(0, 0.17, 0), out * 0.62 + Vector3(0, 0.17, 0), 0.14, 0.05)
	b.ring(b.BRONZE, Vector3.ZERO, 0.50, 0.62, 0.1, 0.20, 0.0, TAU, 16, 0.0, 0.015, b.DOWN)
	b.taper(b.STONE, Vector3(0, 0.12, 0), Vector2(0.66, 0.66), Vector2(0.46, 0.46), 0.56, 0.035, b.DOWN, b.PANEL)
	b.ring(b.BRONZE, Vector3.ZERO, 0.30, 0.52, 0.66, 0.80, 0.0, TAU, 12, 0.0, 0.02, 0)
	b.ring(b.ENERGY, Vector3.ZERO, 0.0, 0.31, 0.66, 0.74, 0.0, TAU, 12, 0.0, 0.0, b.FLAT)
	b.gem(b.CYAN, Vector3(0, 1.32, 0), 0.19, 0.86)
	b.solid(Vector3(0, 0.55, 0), Vector3(0.86, 1.1, 0.86))
	for at: Vector3 in [Vector3(2.35, 0.1, 0.9), Vector3(-2.2, 0.1, 1.1), Vector3(-0.6, 0.12, -2.35)]:
		b.tuft(at, 0.3, 14)


# --- The lookout ------------------------------------------------------------

## A bench of stone and a standing ring that one looks through, on a round floor at a high place.
static func _lookout(b: Builder) -> void:
	b.tier(Vector3.ZERO, 2.2, -0.9, 0.14, 8, { "inner": 1.3, "moss": 0.2 })
	b.ring(b.PALE, Vector3.ZERO, 0.0, 1.32, 0.0, 0.138, 0.0, TAU, 8, 0.010, 0.02, b.DOWN)
	b.solid_disc(Vector3.ZERO, 2.2, -0.8, 0.13, 8)
	b.taper(b.STONE, Vector3(0, 0.1, -1.35), Vector2(0.66, 0.50), Vector2(0.40, 0.34), 0.95, 0.04, b.DOWN, b.PANEL)
	b.box(b.BRONZE, Vector3(0, 1.08, -1.35), Vector3(0.50, 0.10, 0.42), 0.02)
	var eye := Vector3(0, 1.62, -1.35)
	b.vault(b.STONE, eye, 0.34, 0.54, 0.26, 0.0, TAU, 8, 0.008, 0.025, 0, b.ANGLES)
	b.vault(b.BRONZE, eye, 0.30, 0.36, 0.32, 0.0, TAU, 16, 0.0, 0.012)
	for z: float in [-1.0, 1.0]:
		for i in 16:
			var a := TAU * i / 16.0
			var c := TAU * (i + 1) / 16.0
			var at := eye + Vector3(0, 0, z * 0.137)
			b.sheet(b.ENERGY, PackedVector3Array([at + Vector3(cos(a), sin(a), 0) * 0.42, at + Vector3(cos(c), sin(c), 0) * 0.42, at + Vector3(cos(c), sin(c), 0) * 0.46, at + Vector3(cos(a), sin(a), 0) * 0.46]), Vector3(0, 0, z))
	b.gem(b.CYAN, eye + Vector3(0, 0.74, 0), 0.07, 0.34)
	b.solid(Vector3(0, 1.0, -1.35), Vector3(0.9, 2.2, 0.5))
	for x: float in [-1.0, 1.0]: # the bench
		b.taper(b.STONE, Vector3(x * 0.52, 0.1, 0.55), Vector2(0.22, 0.46), Vector2(0.18, 0.40), 0.36, 0.025, b.DOWN)
	b.box(b.STONE, Vector3(0, 0.53, 0.55), Vector3(1.56, 0.15, 0.56), 0.035, 0.0, 0, b.PLAIN, 0.15)
	b.box(b.BRONZE, Vector3(0, 0.455, 0.55), Vector3(1.44, 0.04, 0.60), 0.01)
	b.solid(Vector3(0, 0.33, 0.55), Vector3(1.56, 0.56, 0.56))
	b.tuft(Vector3(1.7, 0.1, 1.1), 0.3, 14)
	b.tuft(Vector3(-1.9, 0.1, -0.5), 0.26, 12)


# --- The camp ---------------------------------------------------------------

## A tent that is open at one side, a bed roll, a cold fire, a box with a book on it, and a lantern on a crook.
static func _camp(b: Parts) -> void:
	const HIGH := 1.75
	const LONG := 1.25 ## half the length of the tent
	const WIDE := 1.25
	for z: float in [-1.0, 1.0]:
		for x: float in [-1.0, 1.0]: # crossed poles
			_pole(b, Vector3(x * (WIDE + 0.12), -0.25, z * LONG), Vector3(-x * 0.16, HIGH + 0.22, z * LONG), 0.038)
	_pole(b, Vector3(0.02, HIGH, -LONG - 0.28), Vector3(-0.02, HIGH, LONG + 0.28), 0.042)
	# The cloth hangs a little between the poles, and one side is rolled up.
	_cloth(b, "blanket", Vector3(0, HIGH + 0.03, 0), Vector3(-WIDE, 0.03, 0), LONG + 0.12, 0.10)
	_cloth(b, "blanket", Vector3(0, HIGH + 0.03, 0), Vector3(WIDE * 0.42, 1.12, 0), LONG + 0.12, 0.04)
	b.tube("linen", Vector3(WIDE * 0.45, 1.09, -LONG - 0.12), Vector3(WIDE * 0.45, 1.09, LONG + 0.12), 0.075, 0.075, 10)
	for z: float in [-0.7, 0.7]:
		b.box("wood_beam", Vector3(WIDE * 0.45, 1.09, z), Vector3(0.17, 0.17, 0.035), 0.01, Basis(Vector3.BACK, 0.5))
	for z: float in [-1.0, 0.0, 1.0]: # pegs
		_pole(b, Vector3(-WIDE - 0.02, 0.10, z * LONG), Vector3(-WIDE + 0.10, -0.25, z * LONG), 0.022)
	b.box("linen", Vector3(-0.45, 0.06, 0.02), Vector3(0.78, 0.10, 1.96), 0.045) # the bed
	b.box("blanket_blue", Vector3(-0.45, 0.10, 0.32), Vector3(0.84, 0.11, 1.30), 0.05, Basis(Vector3.UP, 0.05))
	b.box("linen", Vector3(-0.45, 0.17, -0.74), Vector3(0.56, 0.14, 0.32), 0.06, Basis(Vector3.UP, -0.12))
	# The box with the book.
	b.piece("plank", Vector3(0.55, 0.20, -0.85), Vector3(0.62, 0.42, 0.46), "rrnrrr", 0.03, Basis(Vector3.UP, 0.18))
	for y: float in [0.08, 0.34]:
		b.piece("iron", Vector3(0.55, y, -0.85), Vector3(0.645, 0.045, 0.485), "rrrrrr", 0.01, Basis(Vector3.UP, 0.18))
	for side: float in [-1.0, 1.0]:
		b.box("linen", Vector3(0.55 + side * 0.105, 0.437, -0.85), Vector3(0.20, 0.035, 0.27), 0.012, Basis(Vector3.UP, 0.4) * Basis(Vector3.BACK, side * 0.12))
	b.piece("beam", Vector3(0.55, 0.418, -0.85), Vector3(0.44, 0.02, 0.30), "rrrrrr", 0.006, Basis(Vector3.UP, 0.4))
	# The cold fire.
	var fire := Vector3(2.35, 0, 0.35)
	for i in 8:
		var a := TAU * i / 8.0
		b.piece("ashlar", fire + Vector3(cos(a) * 0.46, 0.05, sin(a) * 0.46), Vector3(0.20, 0.22, 0.27) * b.random(0.8, 1.15), "rrnrrr", 0.055, Basis(Vector3.UP, -a + b.random(-0.2, 0.2)) * Basis(Vector3.BACK, b.random(-0.15, 0.15)))
	b.tube("soil", fire + Vector3(0, -0.05, 0), fire + Vector3(0, 0.05, 0), 0.40, 0.24, 12)
	_pole(b, fire + Vector3(-0.28, 0.06, 0.05), fire + Vector3(0.24, 0.13, -0.08), 0.045)
	_pole(b, fire + Vector3(0.02, 0.05, 0.26), fire + Vector3(0.05, 0.16, -0.22), 0.04)
	b.piece("beam", fire + Vector3(-0.1, 0.14, 1.35), Vector3(1.25, 0.30, 0.32), "rrrrrr", 0.09, Basis(Vector3.UP, 0.12)) # a log to sit on
	b.solid(fire + Vector3(-0.1, 0.14, 1.35), Vector3(1.25, 0.32, 0.34), Basis(Vector3.UP, 0.12))
	# The lantern still glows a little.
	_pole(b, Vector3(1.05, -0.3, -1.55), Vector3(1.12, 1.95, -1.52), 0.04)
	_pole(b, Vector3(1.12, 1.90, -1.52), Vector3(1.48, 1.86, -1.46), 0.026)
	b.piece("iron", Vector3(1.44, 1.72, -1.47), Vector3(0.17, 0.03, 0.17), "rrrrrr", 0.01)
	b.piece("iron", Vector3(1.44, 1.44, -1.47), Vector3(0.17, 0.03, 0.17), "rrrrrr", 0.01)
	for x: float in [-0.07, 0.07]:
		for z: float in [-0.07, 0.07]:
			b.piece("iron", Vector3(1.44 + x, 1.58, -1.47 + z), Vector3(0.018, 0.27, 0.018), "rrnnrr", 0.004)
	b.gem("ember", Vector3(1.44, 1.58, -1.47), 0.05, 0.19)
	b.solid(Vector3(0.55, 0.22, -0.85), Vector3(0.66, 0.46, 0.5), Basis(Vector3.UP, 0.18))
	b.solid(Vector3(-0.72, 0.85, 0), Vector3(0.10, 2.2, 2.7), Basis(Vector3.BACK, -0.62))


## A round branch.
static func _pole(b: Parts, from: Vector3, to: Vector3, radius: float) -> void:
	b.tube("wood_beam", from, to, radius, radius * 0.8, 8)


## A sheet from the ridge down to one side that sags between the ends.
static func _cloth(b: Parts, look: String, top: Vector3, low: Vector3, long: float, sag: float) -> void:
	const ROWS := 5
	const LINES := 6
	var normal := (low - top).cross(Vector3.BACK).normalized() * signf(low.x)
	if normal.y > 0.0:
		normal = -normal
	var at := func(i: int, k: int) -> Vector3:
		var s := float(i) / LINES
		var t := float(k) / ROWS
		return top.lerp(low, t) + Vector3(0, 0, lerpf(-long, long, s)) + normal * sag * sin(PI * t) * (0.65 + 0.35 * sin(PI * s))
	for i in LINES:
		for k in ROWS:
			var a: Vector3 = at.call(i, k)
			var c: Vector3 = at.call(i + 1, k)
			var d: Vector3 = at.call(i + 1, k + 1)
			var e: Vector3 = at.call(i, k + 1)
			var thick := normal * 0.028
			b.wedge(look, [a + thick, c + thick, d + thick, e + thick, a, c, d, e] if low.x < 0.0 else [e + thick, d + thick, c + thick, a + thick, e, d, c, a])
