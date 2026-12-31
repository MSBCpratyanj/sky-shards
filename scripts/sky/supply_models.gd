extends RefCounted
## The supply pod: a hull of pale stone between bronze ribs on three legs, with lights and a sail in the colour of what is in
## it. The hull is made of the pieces of part_builder.gd, so it shares the material of the buildings. Also its icon.

const Builder = preload("res://scripts/building/part_builder.gd")
const MeshBuilder = preload("res://scripts/world/world_mesh.gd")

const HULL := 0.50 ## how far the hull reaches from the middle
const TOP := 1.36 ## where the lid begins

static var _made := {}


static func icons() -> Dictionary:
	return { "map_supply": '<path d="M9 27 Q12 6 32 6 Q52 6 55 27 Q48 22 42 27 Q37 22 32 27 Q27 22 22 27 Q16 22 9 27Z" fill="#ff9a4a" stroke="#3a1c08" stroke-width="3.5" stroke-linejoin="round"/><path d="M11 28 L25 43 M53 28 L39 43 M32 28 V40" stroke="#f6e6cf" stroke-width="2.5"/><path d="M22 41 H42 L46 49 L41 59 H23 L18 49Z" fill="#c9c3dd" stroke="#1d2140" stroke-width="3.5" stroke-linejoin="round"/><path d="M32 44 L37 50 L32 56 L27 50Z" fill="#6ff0ff" stroke="#13304a" stroke-width="2"/>' }


static func _ring(sides: int, radius: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in sides:
		points.append(Vector2.from_angle(TAU * (i + 0.5) / sides) * radius)
	return points


## A flat eight-sided slab from one height to another.
static func _slab(b: Builder, look: String, radius: float, low: float, high: float, bevel: float) -> void:
	b.extrude(look, _ring(8, radius), high - low, Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, (low + high) * 0.5, 0)), "rrrrrrrr", "rr", bevel, Vector3.RIGHT)


## `gem` is a material of part_materials.gd. The lid is a mesh of its own, as it opens.
static func hull(gem: String) -> ArrayMesh:
	if _made.has("hull " + gem):
		return _made["hull " + gem]
	var b := Builder.new(31)
	_slab(b, "iron", 0.30, 0.16, 0.30, 0.05)
	_slab(b, "bronze", 0.47, 0.28, 0.37, 0.025)
	_slab(b, "moon", HULL, 0.37, 0.84, 0.03)
	_slab(b, "bronze", HULL + 0.035, 0.84, 0.92, 0.022)
	_slab(b, "moon", HULL, 0.92, TOP - 0.05, 0.03)
	_slab(b, "bronze", HULL + 0.03, TOP - 0.06, TOP, 0.022)
	for i in 8:
		var turn := Basis(Vector3.UP, TAU * i / 8.0)
		if i % 2 == 0:
			b.piece("bronze", turn * Vector3(0, 0.80, HULL * 0.945), Vector3(0.20, 0.88, 0.05), "rrffnr", 0.014, turn)
			b.gem(gem, turn * Vector3(0, 0.88, HULL * 0.96), 0.078, 0.42, turn * Basis.from_scale(Vector3(1.0, 1.0, 0.75)))
			for y: float in [0.44, 1.23]:
				b.stud("bronze", Transform3D(turn, turn * Vector3(0, y, HULL * 0.995)), 0.07, 0.025)
		else:
			for k in 3: # slits
				b.piece("iron", turn * Vector3(0, 0.52 + 0.085 * k, HULL * 0.925), Vector3(0.22, 0.045, 0.03), "rrrrnr", 0.010, turn)
			b.piece("gem", turn * Vector3(0, 1.12, HULL * 0.925), Vector3(0.22, 0.24, 0.05), "rrrrnr", 0.012, turn)
	for i in 3: # legs with broad feet
		var way := Basis(Vector3.UP, TAU * i / 3.0 + 0.4)
		b.extrude("bronze", PackedVector2Array([Vector2(0.38, 0.40), Vector2(0.80, 0.02), Vector2(0.93, 0.02), Vector2(0.80, 0.34), Vector2(0.46, 0.86)]), 0.11, Transform3D(way, Vector3.ZERO), "rrrrr", "rr", 0.026)
		b.piece("iron", way * Vector3(0.87, 0.02, 0), Vector3(0.30, 0.09, 0.26), "rrnrrr", 0.03, way)
	for i in 9: # what it threw up when it came down
		var angle := TAU * i / 9.0 + b.random(-0.25, 0.25)
		var far := b.random(1.05, 1.55)
		b.piece("ashlar", Vector3(cos(angle) * far, 0.03, sin(angle) * far), Vector3(b.random(0.22, 0.42), b.random(0.16, 0.30), b.random(0.20, 0.36)), "rrnrrr", 0.06,
				Basis(Vector3.UP, b.random(0.0, TAU)) * Basis(Vector3.RIGHT, b.random(-0.35, 0.35)))
	_made["hull " + gem] = b.mesh()
	return _made["hull " + gem]


## Its origin is the hinge at the back of the upper rim.
static func lid(gem: String) -> ArrayMesh:
	if _made.has("lid " + gem):
		return _made["lid " + gem]
	var made := Builder.new(33)
	for entry: Array in [["moon", 0.49, 0.0, 0.10, 0.03], ["bronze", 0.42, 0.09, 0.15, 0.02], ["moon", 0.37, 0.15, 0.25, 0.05], ["bronze", 0.24, 0.25, 0.31, 0.02]]:
		made.extrude(entry[0], _ring(8, entry[1]), entry[3] - entry[2], Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, (entry[2] + entry[3]) * 0.5, HULL * 0.92)), "rrrrrrrr", "rr", entry[4], Vector3.RIGHT)
	made.gem(gem, Vector3(0, 0.44, HULL * 0.92), 0.13, 0.40)
	for i in 4:
		var turn := Basis(Vector3.UP, TAU * i / 4.0 + PI * 0.25)
		made.piece("bronze", Vector3(0, 0.36, HULL * 0.92) + turn * Vector3(0, 0, 0.16), Vector3(0.05, 0.22, 0.05), "rrrrrr", 0.012, turn * Basis(Vector3.RIGHT, -0.35))
	_made["lid " + gem] = made.mesh()
	return _made["lid " + gem]


## The sail that slowed it down lies behind it in folds, with its ropes.
static func sail(color: Color) -> ArrayMesh:
	var key := "sail " + color.to_html()
	if _made.has(key):
		return _made[key]
	const ACROSS := 22
	const ALONG := 16
	var b := MeshBuilder.new()
	var pale := color.lerp(Color(1.0, 0.95, 0.86), 0.78)
	var at := func(u: float, v: float) -> Vector3:
		var wide := lerpf(0.55, 1.75, smoothstep(0.0, 0.55, v)) * (1.0 - 0.30 * smoothstep(0.75, 1.0, v))
		var x := (u - 0.5) * 2.0 * wide
		var fold := sin(u * 17.0 + v * 2.2) * 0.075 + sin(u * 8.0 - v * 7.0) * 0.08 + sin(v * 13.0 + u * 3.0) * 0.05
		var high := maxf(0.045 + (fold + 0.12) * (1.0 - pow(absf(u - 0.5) * 2.0, 4.0)) * smoothstep(1.0, 0.8, v), 0.03) + 0.42 * pow(1.0 - v, 5.0)
		return Vector3(x + 0.10 * sin(v * 6.0), high, -0.95 - v * 2.7 - 0.22 * sin(u * PI * 5.0) * smoothstep(0.7, 1.0, v))
	for row in ALONG + 1:
		for i in ACROSS + 1:
			var u := float(i) / ACROSS
			var v := float(row) / ALONG
			var p: Vector3 = at.call(u, v)
			var across: Vector3 = at.call(u + 0.01, v) - at.call(u - 0.01, v)
			var along: Vector3 = at.call(u, v + 0.01) - at.call(u, v - 0.01)
			var normal := along.cross(across).normalized()
			var stripe := int(u * 7.0) % 2 == 0
			var shade := clampf(0.70 + p.y * 1.5, 0.62, 1.0)
			b.add(p, normal if normal.y > 0.0 else -normal, (color if stripe else pale) * Color(shade, shade, shade), Vector2(u, v))
		if row > 0:
			b.join_rows((row - 1) * (ACROSS + 1), row * (ACROSS + 1), ACROSS)
	var rope := Color(0.86, 0.76, 0.60)
	for i in 5:
		var end: Vector3 = at.call(0.06 + 0.22 * i, 0.10 + 0.22 * absf(i - 2.0) * 0.5)
		var start := Vector3((i - 2) * 0.13, TOP - 0.10, -0.46)
		var sag := start.lerp(end, 0.55) + Vector3.DOWN * 0.16
		b.tube(PackedVector3Array([start, start.lerp(sag, 0.5) + Vector3.DOWN * 0.03, sag, end]), PackedFloat32Array([0.014, 0.014, 0.014, 0.012]), 5, rope, rope)
	var mesh := ArrayMesh.new()
	var cloth := StandardMaterial3D.new()
	cloth.vertex_color_use_as_albedo = true
	cloth.vertex_color_is_srgb = true
	cloth.roughness = 0.92
	cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	b.add_raw(mesh, cloth)
	_made[key] = mesh
	return mesh
