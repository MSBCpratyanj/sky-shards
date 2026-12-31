extends RefCounted
## What the bosses leave to keep: how their trophies look as a building part ("trophy_<id>", called by part_shapes.gd) and as a
## thing that lies there (called by weapon_models.gd). A new boss adds a case to both.

const MeshBuilder = preload("res://scripts/world/world_mesh.gd")
const Pieces = preload("res://scripts/bosses/pieces.gd")

const SAND := Color("a9763f", 0.0)
const PALE := Color("f3dca8", 0.0)
const TEAL := Color("1f8f9a", 0.30)
const GLASS := Color("c9fff6", 0.85)
const ICE := Color("3f8fd0", 0.12)
const SNOW := Color("effbff", 0.45)
const ROCK := Color(0.21, 0.17, 0.18, 0.0)
const FIRE := Color("ff7a1e", 0.95)
const HOT := Color("ffd98a", 1.0)


static func has(shape: String) -> bool:
	return shape in ["trophy_sandmaw", "trophy_rimehorn", "trophy_cinderjaw"]


static func build(b: RefCounted, shape: String) -> void:
	# A stepped foot of stone with a bronze edge, as the builders made them.
	b.piece("ashlar", Vector3(0, 0.11, 0), Vector3(1.30, 0.22, 1.30), "rrnrrr", 0.045)
	b.piece("ashlar", Vector3(0, 0.33, 0), Vector3(1.02, 0.24, 1.02), "rrnrrr", 0.04)
	b.piece("bronze", Vector3(0, 0.475, 0), Vector3(0.90, 0.06, 0.90), "rrnrrr", 0.018)
	for i in 4:
		var turn := Basis(Vector3.UP, i * PI * 0.5)
		b.piece("bronze", turn * Vector3(0, 0.33, 0.52), Vector3(0.34, 0.12, 0.03), "rrnrrr", 0.01, turn)
	var made: ArrayMesh = b.mesh()
	var m := MeshBuilder.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	match shape:
		"trophy_sandmaw": _fangs(m, Vector3(0, 0.5, 0), 1.0, rng)
		"trophy_rimehorn": _antler(m, Vector3(0, 0.5, 0), 1.0, rng)
		"trophy_cinderjaw": _core(m, Vector3(0, 0.5, 0), 1.0, rng)
	m.add_raw(made, Pieces.material())
	b.whole = made
	b.solid(Vector3(0, 0.25, 0), Vector3(1.3, 0.5, 1.3))
	b.solid(Vector3(0, 1.15, 0), Vector3(0.75, 1.3, 0.75))


## The same small, about 0.35 m, with its middle at 0. False if this is nothing of a boss.
static func piece(m: RefCounted, id: String) -> bool:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	match id:
		"sandmaw_fang":
			_horn(m, [Vector3(-0.10, -0.17, 0), Vector3(-0.09, 0.02, 0), Vector3(0.0, 0.15, 0), Vector3(0.14, 0.20, 0)], [0.075, 0.065, 0.040, 0.0], SAND, PALE)
			Pieces._spike(m, Vector3(-0.08, -0.12, 0.05), Vector3(0.5, 1, 0.5), 0.22, 0.032, TEAL, GLASS, rng)
			Pieces._spike(m, Vector3(-0.11, -0.12, -0.04), Vector3(-0.4, 1, -0.4), 0.16, 0.026, TEAL, GLASS, rng)
		"rimehorn_tine":
			for tine: Array in [[Vector3(0, -0.18, 0), Vector3(0.05, 1, 0), 0.40, 0.045], [Vector3(0.01, -0.06, 0), Vector3(0.9, 1, 0.1), 0.24, 0.032], [Vector3(0, -0.02, 0), Vector3(-0.8, 1, 0), 0.20, 0.030]]:
				Pieces._spike(m, tine[0], tine[1], tine[2], tine[3], ICE, SNOW, rng)
		"cinderjaw_core":
			Pieces._stone(m, Vector3.ZERO, Vector3(0.15, 0.14, 0.15), ROCK, FIRE, rng)
			Pieces._spike(m, Vector3(0, 0.02, 0), Vector3(0.2, 1, 0.1), 0.20, 0.05, FIRE, HOT, rng)
		_:
			return false
	return true


## A bent horn along points, faceted.
static func _horn(m: RefCounted, points: Array, radii: Array, low: Color, high: Color, sides := 6) -> void:
	var rows: Array[PackedVector3Array] = []
	var fine := 9
	var curve := Curve3D.new()
	for i in points.size():
		var before: Vector3 = points[maxi(i - 1, 0)]
		var after: Vector3 = points[mini(i + 1, points.size() - 1)]
		curve.add_point(points[i], (before - after) / 6.0, (after - before) / 6.0)
	for k in fine:
		var t := k / (fine - 1.0) * (points.size() - 1.0)
		var i := mini(int(t), points.size() - 2)
		var at := curve.sample(i, t - i)
		var ahead := (curve.sample(i, minf(t - i + 0.05, 1.0)) - curve.sample(i, maxf(t - i - 0.05, 0.0))).normalized()
		var side := ahead.cross(Vector3(0.05, 0.1, 1.0)).normalized()
		var up := side.cross(ahead)
		var r := lerpf(radii[i], radii[i + 1], t - i)
		var row := PackedVector3Array()
		for s in sides:
			row.append(at + (side * cos(TAU * s / sides) + up * sin(TAU * s / sides) * 0.8) * maxf(r, 0.002))
		rows.append(row)
	for k in fine - 1:
		var mid := Vector3.ZERO
		for p in rows[k]:
			mid += p / sides
		for s in sides:
			var n := (s + 1) % sides
			var color := low.lerp(high, k / (fine - 2.0)).darkened(0.05 * (s % 3))
			color.a = lerpf(low.a, high.a, k / (fine - 2.0))
			var out := (rows[k][s] + rows[k][n]) * 0.5 - mid
			Pieces._face(m, rows[k][s], rows[k][n], rows[k + 1][n], out, color)
			Pieces._face(m, rows[k][s], rows[k + 1][n], rows[k + 1][s], out, color)


## Three fangs around a light that still breathes.
static func _fangs(m: RefCounted, at: Vector3, s: float, rng: RandomNumberGenerator) -> void:
	for i in 3:
		var out := Vector3(cos(TAU * i / 3.0 + 0.5), 0, sin(TAU * i / 3.0 + 0.5))
		_horn(m, [at + out * 0.30 * s, at + (out * 0.52 + Vector3.UP * 0.45) * s, at + (out * 0.36 + Vector3.UP * 1.05) * s, at + (out * -0.02 + Vector3.UP * (1.38 + 0.08 * i)) * s], [0.15 * s, 0.13 * s, 0.075 * s, 0.0], SAND, PALE)
		Pieces._stone(m, at + out * 0.33 * s + Vector3.UP * 0.06 * s, Vector3(0.19, 0.13, 0.19) * s, SAND.darkened(0.3), Color(0, 0, 0, 0), rng)
	for i in 6:
		var out := Vector3(cos(TAU * i / 6.0), 0, sin(TAU * i / 6.0))
		Pieces._spike(m, at + out * 0.06 * s, out * 0.28 + Vector3.UP, (0.80 if i == 0 else 0.36 + 0.09 * (i % 3)) * s, (0.105 if i == 0 else 0.062) * s, TEAL, GLASS, rng)


## The broken antler, set upright in snow.
static func _antler(m: RefCounted, at: Vector3, s: float, rng: RandomNumberGenerator) -> void:
	var beam: Array = [at + Vector3(-0.18, 0.0, 0) * s, at + Vector3(-0.10, 0.35, 0) * s, at + Vector3(0.06, 0.66, 0) * s, at + Vector3(0.10, 0.92, 0) * s]
	_horn(m, beam, [0.115 * s, 0.10 * s, 0.10 * s, 0.09 * s], Color("24457f", 0.05), ICE, 7)
	for i in 6: # the palm: tines side by side
		var a := deg_to_rad(-62.0 + 26.0 * i)
		var way := Vector3(sin(a), cos(a), 0.12 * (i % 2) - 0.06)
		var foot := at + Vector3(0.10, 0.80, 0) * s + way * 0.05 * s
		var long := (0.80 - 0.06 * absf(i - 2.5)) * s
		_horn(m, [foot, foot + way * long * 0.5 + Vector3(0, -0.04, 0) * s, foot + way * long + Vector3(0, 0.05, 0) * s], [0.085 * s, 0.075 * s, 0.0], ICE, SNOW, 5)
	for side: Array in [[Vector3(-0.12, 0.28, 0), Vector3(-0.75, 0.75, 0.25), 0.42], [Vector3(0.0, 0.52, 0), Vector3(-0.8, 0.7, -0.3), 0.38]]:
		Pieces._spike(m, at + side[0] * s, side[1], side[2] * s, 0.055 * s, ICE, SNOW, rng)
	for i in 7:
		var turn := TAU * i / 7.0
		Pieces._stone(m, at + Vector3(cos(turn) * 0.24, 0.03, sin(turn) * 0.24) * s, Vector3(0.15, 0.09, 0.15) * s, Color(0.88, 0.94, 1.0, 0.05), Color(0, 0, 0, 0), rng)


## Basalt columns around the fire of the furnace.
static func _core(m: RefCounted, at: Vector3, s: float, rng: RandomNumberGenerator) -> void:
	for i in 11:
		var ring := 0.34 if i < 7 else 0.19
		var turn := TAU * i / 7.0 if i < 7 else TAU * i / 4.0 + 0.6
		var front := cos(turn - PI * 0.5) # lower in front, so that one sees the fire
		var tall := (0.62 - 0.36 * front if i < 7 else 0.30 - 0.12 * front) * s
		_column(m, at + Vector3(cos(turn) * ring, -0.02, sin(turn) * ring) * s, tall, 0.115 * s, ROCK.lightened(0.05 * (i % 3)))
	Pieces._stone(m, at + Vector3(0, 0.50, 0) * s, Vector3(0.20, 0.22, 0.20) * s, FIRE, HOT, rng)
	for i in 5:
		var turn := TAU * i / 5.0
		Pieces._spike(m, at + Vector3(cos(turn) * 0.05, 0.55, sin(turn) * 0.05) * s, Vector3(cos(turn) * 0.35, 1, sin(turn) * 0.35), (0.62 if i == 0 else 0.38) * s, 0.075 * s, FIRE, HOT, rng)


static func _column(m: RefCounted, foot: Vector3, tall: float, wide: float, color: Color) -> void:
	var low := PackedVector3Array()
	var top := PackedVector3Array()
	for i in 6:
		var out := Vector3(cos(TAU * i / 6.0), 0, sin(TAU * i / 6.0)) * wide
		low.append(foot + out)
		top.append(foot + out * 0.96 + Vector3.UP * (tall + out.x * 0.35))
	var glow := Color("a33a16", 0.35)
	var part := low.duplicate()
	for i in 6:
		part[i] = low[i].lerp(top[i], 0.22)
	for i in 6:
		var n := (i + 1) % 6
		var out := low[i] + low[n] - foot * 2.0
		Pieces._face(m, low[i], low[n], part[n], out, glow)
		Pieces._face(m, low[i], part[n], part[i], out, glow)
		var tone := color.darkened(0.06 * (i % 3))
		tone.a = 0.0
		Pieces._face(m, part[i], part[n], top[n], out, tone)
		Pieces._face(m, part[i], top[n], top[i], out, tone)
		var cap := color.lightened(0.22)
		cap.a = 0.0
		Pieces._face(m, top[i], top[n], foot + Vector3.UP * tall, Vector3.UP, cap)
