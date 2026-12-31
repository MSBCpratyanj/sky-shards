extends RefCounted
## A gate of the ancients: a standing ring of carved stones with a line of light in it, on round steps, held by two
## stones that lean in. The same model stands on every isle, in the colours of the isle, and smaller at home (part
## `skygate`). The field of light in the ring is a mesh of its own, see shaders/outer/gate_field.gdshader.

const Builder = preload("res://scripts/ruins/ruin_builder.gd")
const Looks = preload("res://scripts/ancient/looks.gd")

const HOME := 0.60 ## the size of the one that is built at home
const FLOOR := 0.34 ## height of the steps, for size 1
const INNER := 2.25
const OUTER := 3.05
const RADIUS := 5.0 ## of the steps
const HIGH := FLOOR + 2.78 ## of the middle of the ring

static var _made := {} ## size -> { mesh, detail, solids }
static var _field: ArrayMesh
static var _shards: ArrayMesh


## Everything for a gate of this size: { mesh, detail, solids }. `detail` are leaves and rubble, only for the old ones.
static func get_model(size: float) -> Dictionary:
	if not _made.has(size):
		var b: Builder = Builder.new(77, "skygate")
		b.split = size > 0.9
		_build(b, size, size > 0.9)
		_made[size] = { "mesh": b.mesh(), "detail": b.detail(), "solids": b.solids }
	return _made[size]


static func _build(b: Builder, s: float, old: bool) -> void:
	var up := Vector3.UP
	# The steps. What one walks on are two smooth, flat slopes across each other, so that nobody stops at an edge.
	b.tier(Vector3.ZERO, RADIUS * s, -0.7, 0.17 * s, 12, { "inner": 3.7 * s, "moss": 0.12 if old else 0.0 })
	b.tier(Vector3.ZERO, 4.0 * s, 0.0, FLOOR * s, 12, { "inner": 3.1 * s, "carve": b.RUNES })
	for half in 2:
		var turn := Basis(Vector3.UP, PI * 0.25 * half)
		var cone := PackedVector3Array()
		for level: Array in [[5.35 * s * sqrt(0.5) * 1.04, -0.06], [4.05 * s * sqrt(0.5) * 1.04, FLOOR * s]]:
			for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				cone.append(turn * Vector3(c.x * level[0], level[1], c.y * level[0]))
		b.solid_wedge(cone)
	b.solid(Vector3(0, -0.4, 0), Vector3(6.8 * s, 0.7, 6.8 * s), PI * 0.125)
	b.ring(b.BRONZE, Vector3.ZERO, 2.95 * s, 3.12 * s, 0.0, (FLOOR + 0.006) * s, 0.0, TAU, 24, 0.0, 0.0, b.FLAT)
	b.ring(b.ENERGY, Vector3.ZERO, 2.80 * s, 2.95 * s, 0.0, (FLOOR - 0.004) * s, 0.0, TAU, 24, 0.0, 0.0, b.FLAT)
	b.ring(b.BRONZE, Vector3.ZERO, 2.66 * s, 2.80 * s, 0.0, (FLOOR + 0.006) * s, 0.0, TAU, 24, 0.0, 0.0, b.FLAT)
	b.ring(b.PALE, Vector3.ZERO, 1.35 * s, 2.64 * s, 0.0, FLOOR * s, 0.13, TAU + 0.13, 12, 0.010, 0.02, b.DOWN, b.PANEL)
	b.ring(b.DARK, Vector3.ZERO, 0.1 * s, 1.33 * s, 0.0, FLOOR * s, 0.0, TAU, 8, 0.010, 0.02, b.DOWN)
	for z: float in [-1.0, 1.0]: # light runs from the ring to the edge on both sides
		b.channel(Vector3(0, (FLOOR + 0.016) * s, z * 0.75 * s), Vector3(0, (FLOOR + 0.016) * s, z * 2.66 * s), 0.17 * s, 0.07 * s)
		b.channel(Vector3(0, (FLOOR + 0.016) * s, z * 3.12 * s), Vector3(0, (FLOOR + 0.016) * s, z * 3.72 * s), 0.17 * s, 0.07 * s)

	# The ring: sixteen stones, every second one with a sign, between two rims of bronze.
	var middle := Vector3(0, HIGH * s, 0)
	for i in 16:
		var from := TAU * (i - 0.5) / 16.0 + PI * 0.5
		var broad := i % 2 == 0
		b.vault(b.STONE if broad else b.PALE, middle, INNER * s, (OUTER + (0.08 if broad else 0.0)) * s, (0.92 if broad else 0.80) * s, from, from + TAU / 16.0, 1, 0.010, 0.045 * s, 0, b.SIGN if broad else b.ANGLES)
	b.arch_rims(middle, (INNER - 0.07) * s, (INNER + 0.10) * s, 0.98 * s, 0.0, TAU, 32)
	for z: float in [-1.0, 1.0]:
		b.vault(b.BRONZE, middle + Vector3(0, 0, z * 0.43 * s), 2.50 * s, 2.58 * s, 0.10 * s, 0.0, TAU, 32, 0.0, 0.015)
		b.vault(b.BRONZE, middle + Vector3(0, 0, z * 0.43 * s), 2.72 * s, 2.80 * s, 0.10 * s, 0.0, TAU, 32, 0.0, 0.015)
		for i in 32:
			var a := TAU * i / 32.0
			var c := TAU * (i + 1) / 32.0
			var at := middle + Vector3(0, 0, z * 0.472 * s)
			b.sheet(b.ENERGY, PackedVector3Array([at + Vector3(cos(a), sin(a), 0) * 2.575 * s, at + Vector3(cos(c), sin(c), 0) * 2.575 * s, at + Vector3(cos(c), sin(c), 0) * 2.725 * s, at + Vector3(cos(a), sin(a), 0) * 2.725 * s]), Vector3(0, 0, z))
	for turn: float in [PI * 0.25, PI * 0.75]: # raised stones at the shoulders, with a crystal on each
		var out := Vector3(cos(turn), sin(turn), 0)
		var before := b.place
		b.place = b.place * Transform3D(Basis(Vector3.BACK, turn - PI * 0.5), middle + out * (OUTER + 0.16) * s)
		b.taper(b.STONE, Vector3(0, -0.18 * s, 0), Vector2(0.95, 1.02) * s, Vector2(0.52, 0.74) * s, 0.50 * s, 0.045 * s, 0)
		b.box(b.BRONZE, Vector3(0, 0.35 * s, 0), Vector3(0.60, 0.09, 0.82) * s, 0.02 * s)
		b.gem(b.CYAN, Vector3(0, 0.66 * s, 0), 0.10 * s, 0.52 * s)
		b.place = before
	b._keystone(middle + up * (OUTER + 0.10) * s, 0.62 * s, 0.56 * s)
	b.box(b.BRONZE, middle + up * (OUTER + 0.74) * s, Vector3(0.52, 0.12, 0.62) * s, 0.025 * s)
	b.gem(b.CYAN, middle + up * (OUTER + 1.32) * s, 0.19 * s, 1.05 * s)

	# Two stones lean against the ring and hold it.
	for side: float in [-1.0, 1.0]:
		var x := side * s
		b.block(b.STONE, PackedVector3Array([Vector3(2.30 * x, 0.0, -0.98 * s), Vector3(4.10 * x, 0.0, -0.98 * s), Vector3(4.10 * x, 0.0, 0.98 * s), Vector3(2.30 * x, 0.0, 0.98 * s),
				Vector3(2.52 * x, 1.12 * s, -0.80 * s), Vector3(3.78 * x, 1.12 * s, -0.80 * s), Vector3(3.78 * x, 1.12 * s, 0.80 * s), Vector3(2.52 * x, 1.12 * s, 0.80 * s)]), 0.06 * s, b.DOWN, b.PANEL, 0.14 if old else 0.0)
		b.box(b.BRONZE, Vector3(3.15 * x, 1.17 * s, 0), Vector3(1.40, 0.13, 1.72) * s, 0.03 * s)
		b.block(b.STONE, PackedVector3Array([Vector3(2.62 * x, 1.2 * s, -0.72 * s), Vector3(3.68 * x, 1.2 * s, -0.72 * s), Vector3(3.68 * x, 1.2 * s, 0.72 * s), Vector3(2.62 * x, 1.2 * s, 0.72 * s),
				Vector3(2.90 * x, 2.55 * s, -0.54 * s), Vector3(3.42 * x, 2.55 * s, -0.54 * s), Vector3(3.42 * x, 2.55 * s, 0.54 * s), Vector3(2.90 * x, 2.55 * s, 0.54 * s)]), 0.05 * s, b.DOWN, b.PLAIN, 0.05 if old else 0.0)
		b.box(b.BRONZE, Vector3(3.17 * x, 2.58 * s, 0), Vector3(0.62, 0.10, 1.18) * s, 0.025 * s)
		for z: float in [-1.0, 1.0]:
			b.diamond(Vector3(3.14 * x, 0.60 * s, z * 0.92 * s), 0.26 * s, z)
		b.solid_taper(Vector3(3.2 * x, -0.1, 0), Vector2(1.9, 2.05) * s, Vector2(0.9, 1.1) * s, 2.7 * s)

	# Solid stones all around, and the field itself: one does not walk through it, one is taken along.
	for i in 12:
		var turn := TAU * (i + 0.5) / 12.0
		var at := middle + Vector3(cos(turn), sin(turn), 0) * 2.68 * s
		if at.y > 0.5 * s:
			b.solids.append({ "centre": at, "size": Vector3(0.86, 1.46, 0.9) * s, "basis": Basis(Vector3.BACK, turn) })
	for half in 2:
		b.solids.append({ "centre": middle, "size": Vector3(3.3, 3.3, 0.14) * s, "basis": Basis(Vector3.BACK, PI * 0.25 * half) })

	if not old:
		return
	# What time did to the old ones.
	b.ivy(middle + Vector3(-1.9, 2.5, -0.46), middle + Vector3(-0.5, 3.1, -0.46), 1.2, Vector3.FORWARD, 0.9)
	b.ivy(middle + Vector3(1.1, 2.85, 0.46), middle + Vector3(2.3, 2.05, 0.46), 1.5, Vector3.BACK, 0.9)
	b.ivy(Vector3(4.0, 1.12, -0.6), Vector3(4.0, 1.12, 0.6), 0.9, Vector3.RIGHT)
	for at: Vector3 in [Vector3(-3.7, 0.33, 1.5), Vector3(4.45, 0.17, 1.0), Vector3(-4.5, 0.17, -1.2), Vector3(2.4, 0.34, -3.0), Vector3(-1.9, 0.17, 4.25)]:
		b.tuft(at, 0.34, 18)
	b.rubble(Vector3(5.5, 0.0, 1.9), 4, 0.8, 0.5)
	b.rubble(Vector3(-5.6, 0.0, -1.4), 3, 0.7, 0.6)


# --- The light --------------------------------------------------------------

## The disc in the ring, for size 1. UV: from -1 to 1 across it.
static func field_mesh() -> ArrayMesh:
	if _field == null:
		var points := PackedVector3Array()
		var uvs := PackedVector2Array()
		var normals := PackedVector3Array()
		var indices := PackedInt32Array()
		points.append(Vector3.ZERO)
		uvs.append(Vector2.ZERO)
		normals.append(Vector3.BACK)
		for i in 49:
			var way := Vector2.from_angle(TAU * i / 48.0)
			points.append(Vector3(way.x, way.y, 0) * (INNER + 0.02))
			uvs.append(way)
			normals.append(Vector3.BACK)
			if i > 0:
				indices.append_array([0, i + 1, i])
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_INDEX] = indices
		_field = ArrayMesh.new()
		_field.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return _field


## Splinters that float around an open gate; they turn slowly about its middle.
static func shards_mesh() -> ArrayMesh:
	if _shards == null:
		var b: Builder = Builder.new(78, "skygate")
		for i in 10:
			var turn := TAU * (i + b.random(-0.25, 0.25)) / 10.0
			var far := b.random(3.75, 4.35)
			var size := b.random(0.10, 0.22)
			var at := Vector3(cos(turn) * far, sin(turn) * far, b.random(-0.35, 0.35))
			b.gem(b.CYAN if i % 3 != 1 else b.PALE, at, size * 0.55, size * 3.0, Basis(Vector3.BACK, turn - PI * 0.5) * Basis(Vector3.RIGHT, b.random(-0.5, 0.5)))
		_shards = b.mesh()
	return _shards
