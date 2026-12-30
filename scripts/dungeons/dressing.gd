extends RefCounted
## What each biome brings into its dungeon: sand that runs in, ice, glowing cracks, mushrooms, coral, petals, bones, salt
## and lianas. Works on a Mason after its hall is built, at the corners, the feet of the walls, the cornices and the ribs
## that it wrote down. Runs on another thread and touches no node.

const Mason = preload("res://scripts/dungeons/mason.gd")

const DUST := Mason.DUST
const GROWTH := Mason.GROWTH
const GLOW := Mason.GLOW


## `keep`: parts of the floor (x, z) that stay free. `much`: 1 = usual.
static func dress(m: Mason, w: float, d: float, h: float, keep: Array[Rect2] = [], much := 1.0) -> void:
	var free := func(at: Vector3, r: float) -> bool:
		return not keep.any(func(rect: Rect2) -> bool: return rect.grow(r).has_point(Vector2(at.x, at.z)))
	var corners := m.corners.filter(func(at: Vector3) -> bool: return free.call(at, 1.2))
	var feet := m.feet.filter(func(one: Array) -> bool: return free.call(one[0], 1.2))
	var bays := m.bays.duplicate()
	var before := m.place
	m.place = Transform3D.IDENTITY
	m.wide = clampf(w / 13.0, 0.42, 1.0)
	match m.biome:
		"frost": _frost(m, w, d, h, corners, feet, bays, much)
		"ember": _ember(m, w, d, h, corners, feet, bays, much)
		"mushroom": _mushroom(m, w, d, h, corners, feet, bays, much)
		"coral": _coral(m, w, d, h, corners, feet, bays, much)
		"blossom": _blossom(m, w, d, h, corners, feet, bays, much)
		"bones": _bones(m, w, d, h, corners, feet, bays, much)
		"salt": _salt(m, w, d, h, corners, feet, bays, much)
		"jungle": _jungle(m, w, d, h, corners, feet, bays, much)
		_: _dunes(m, w, d, h, corners, feet, bays, much)
	m.place = before


static func _in(turn: float) -> Vector3: ## from a wall into the room
	return Basis(Vector3.UP, turn) * Vector3.FORWARD


static func _along(turn: float) -> Vector3:
	return Basis(Vector3.UP, turn) * Vector3.RIGHT


static func _drifts(m: Mason, corners: Array, feet: Array, size: float, high: float, chance := 0.7) -> void:
	size *= m.wide
	high *= m.wide
	for at: Vector3 in corners:
		m.heap(at, Vector2(m.random(2.2, 3.4), m.random(2.2, 3.4)) * size, high * m.random(0.8, 1.3))
	for one: Array in feet:
		if m.random(0, 1) < chance:
			var at: Vector3 = one[0] + _along(one[1]) * m.random(-1.0, 1.0)
			m.heap(at, Vector2(m.random(1.6, 2.6), m.random(0.8, 1.3)) * size, high * m.random(0.45, 0.8), DUST, one[1])


static func _dunes(m: Mason, w: float, d: float, h: float, corners: Array, feet: Array, bays: Array, much: float) -> void:
	_drifts(m, corners, feet, 1.15, 1.15, 0.8 * much)
	var runs := 0
	for one: Array in feet:
		if runs < 2 and m.random(0, 1) < 0.5 * much: # sand runs in between the stones
			runs += 1
			var top: Vector3 = one[0] + Vector3.UP * (h - 0.7) + _in(one[1]) * 0.42
			m.falls.append({ "from": top, "to": one[0] + _in(one[1]) * 0.6 + Vector3.UP * 0.35, "wide": m.random(0.7, 1.2), "kind": "sand" })
			m.heap(one[0] + _in(one[1]) * 0.5, Vector2(2.4, 1.7), 1.25, DUST, one[1])
		elif m.random(0, 1) < 0.35:
			var at: Vector3 = one[0] + _in(one[1]) * 0.55 + _along(one[1]) * m.random(-0.7, 0.7)
			m.urn(at, m.random(0.7, 1.15))
	for one: Array in bays: # cloth between the columns
		if m.random(0, 1) < 0.35 * much:
			_banner(m, one[0], one[1], 1.3, m.random(2.0, 2.8))


## Cloth that hangs on a wall, with a sign.
static func _banner(m: Mason, at: Vector3, turn: float, wide: float, long: float) -> void:
	var before := m.enter(at, turn)
	m.box(m.BRONZE, Vector3(0, 0.02, -0.12), Vector3(wide + 0.3, 0.09, 0.09), 0.02)
	var a := wide * 0.5
	var pieces := 5
	for i in pieces:
		var y0 := -long * i / pieces
		var y1 := -long * (i + 1.0) / pieces
		var z0 := -0.12 - 0.07 * sin(i * 1.3)
		var z1 := -0.12 - 0.07 * sin((i + 1) * 1.3)
		m.block(m.GROWTH, PackedVector3Array([Vector3(-a, y1, z1), Vector3(a, y1, z1), Vector3(a, y1, z1 + 0.03), Vector3(-a, y1, z1 + 0.03), Vector3(-a, y0, z0), Vector3(a, y0, z0), Vector3(a, y0, z0 + 0.03), Vector3(-a, y0, z0 + 0.03)]), 0.0, m.UP | m.DOWN | m.BACK)
	for s: float in [-1.0, 1.0]:
		m.block(m.GROWTH, PackedVector3Array([Vector3(s * a * 0.5, -long - 0.45, -0.10), Vector3(s * a * 0.5 + 0.01, -long - 0.45, -0.10), Vector3(s * a * 0.5 + 0.01, -long - 0.45, -0.08), Vector3(s * a * 0.5, -long - 0.45, -0.08),
				Vector3(s * a, -long, -0.13), Vector3(0, -long, -0.13), Vector3(0, -long, -0.10), Vector3(s * a, -long, -0.10)]), 0.0, m.DOWN | m.BACK)
	m.diamond(Vector3(0, -long * 0.45, -0.24), 0.3)
	m.leave(before)


## An icicle, or anything that hangs down to a point.
static func _spike(m: Mason, look: int, at: Vector3, long: float, thick: float, up := false) -> void:
	var s := 1.0 if up else -1.0
	var lean := Basis.from_euler(Vector3(m.random(-0.06, 0.06), m.random(0, TAU), m.random(-0.06, 0.06)))
	var profile := PackedVector2Array([Vector2(thick, 0.0), Vector2(thick * 0.66, long * 0.22), Vector2(thick * 0.46, long * 0.5), Vector2(thick * 0.18, long * 0.82), Vector2(0.0, long)])
	if not up:
		lean = lean * Basis(Vector3.RIGHT, PI)
	m.lathe(look, at - Vector3.UP * s * 0.05, profile, 6, lean, 0.12)


static func _frost(m: Mason, w: float, d: float, h: float, corners: Array, feet: Array, bays: Array, much: float) -> void:
	_drifts(m, corners, feet, 1.0, 0.8, 0.75 * much)
	for one: Array in bays: # icicles along the cornices
		var side := _along(one[1])
		for i in int(9 * much):
			var at: Vector3 = one[0] + Vector3.UP * 0.62 + side * m.random(-0.46, 0.46) * float(one[2]) + _in(one[1]) * m.random(0.12, 0.32)
			var long := m.random(0.35, 1.0) * (2.0 if m.random(0, 1) < 0.18 else 1.0)
			_spike(m, GROWTH if i % 4 != 0 else GLOW, at, long, 0.05 + long * 0.075)
	for rib: Array in m.ribs:
		for i in int(5 * much):
			var t := m.random(0.12, 0.88) * PI
			_spike(m, GROWTH, Vector3(cos(t) * rib[1] * 0.94, rib[2] + sin(t) * rib[3] * 0.94 + 0.2, rib[0] + m.random(-0.3, 0.3)), m.random(0.4, 1.3), 0.12)
	for at: Vector3 in corners: # ice that grew up from the floor
		var in_ := (Vector3(0, 0, d * 0.5) - at).normalized()
		for i in int(4 * much):
			var spot := at + in_ * m.random(0.7, 2.0) + in_.cross(Vector3.UP) * m.random(-1.1, 1.1)
			_prism(m, GROWTH if i % 3 != 0 else GLOW, spot, m.random(0.7, 2.1), m.random(0.18, 0.34), in_, 0.35)
	for one: Array in feet:
		if m.random(0, 1) < 0.4 * much:
			for i in 4:
				_prism(m, GROWTH, one[0] + _in(one[1]) * m.random(0.2, 0.7) + _along(one[1]) * m.random(-0.9, 0.9), m.random(0.4, 1.3), m.random(0.12, 0.24), _in(one[1]), 0.4)


## A six-sided pillar of ice or salt with a slanting head.
static func _prism(m: Mason, look: int, at: Vector3, high: float, thick: float, way: Vector3, lean := 0.25) -> void:
	var axis := way.cross(Vector3.UP).normalized()
	var turn := Basis(axis, -m.random(-0.1, lean)) * Basis(Vector3.UP, m.random(0, TAU))
	var before := m.place
	m.place = m.place * Transform3D(turn, at + Vector3.DOWN * 0.15)
	for i in 3: # three four-sided stones make the six sides
		var a := TAU * i / 3.0
		var c := PackedVector3Array()
		for y: float in [0.0, high]:
			c.append(Vector3(0, y + (thick * 0.9 if y > 0.0 else 0.0), 0))
			for k in 3:
				var b := a + TAU * k / 6.0
				c.append(Vector3(cos(b) * thick * (1.0 if y == 0.0 else 0.92), y + (thick * (0.5 * sin(b * 1.0 + 0.6)) if y > 0.0 else 0.0), sin(b) * thick * (1.0 if y == 0.0 else 0.92)))
		m.block(look, c, 0.0, m.DOWN)
	m.place = before


static func _cracks(m: Mason, w: float, d: float, count: int, keep_mid := 1.8) -> void:
	for i in count:
		var s := 1.0 if i % 2 == 0 else -1.0
		var at := Vector3(s * m.random(keep_mid, w * 0.5 - 0.8), 0.014, m.random(1.5, d - 1.5))
		var way := Vector3(m.random(-1, 1), 0, m.random(-1, 1)).normalized()
		var wide := m.random(0.10, 0.2)
		for k in 5:
			var next := at + way * m.random(0.5, 1.1)
			if absf(next.x) > w * 0.5 - 0.3 or absf(next.x) < keep_mid - 0.2 or next.z < 0.4 or next.z > d - 0.4:
				break
			var side := way.cross(Vector3.UP) * wide * 0.5
			var side2 := side * 0.7
			m.sheet(m.ENERGY, PackedVector3Array([at - side, next - side2, next + side2, at + side]), Vector3.UP)
			at = next
			wide *= 0.8
			way = way.rotated(Vector3.UP, m.random(-0.9, 0.9))


static func _ember(m: Mason, w: float, d: float, h: float, corners: Array, feet: Array, bays: Array, much: float) -> void:
	_drifts(m, corners, feet, 1.0, 0.7, 0.45 * much)
	if w > 8.0:
		_cracks(m, w, d, int(9 * much))
	var runs := 0
	for one: Array in feet:
		if runs < 2 and w > 8.0 and m.random(0, 1) < 0.45 * much: # rock that glows runs down the wall into a basin
			runs += 1
			var before := m.enter(one[0], one[1])
			m.falls.append({ "from": m.place * Vector3(0, h - 1.0, -0.36), "to": m.place * Vector3(0, 0.25, -0.62), "wide": 0.95, "kind": "lava" })
			m.box(m.BRONZE, Vector3(0, h - 0.95, -0.25), Vector3(1.5, 0.3, 0.7), 0.05)
			m.ring(m.DARK, Vector3(0, 0, -0.35), 1.0, 1.4, -0.1, 0.42, PI, TAU, 7, 0.01, 0.04, m.DOWN)
			m.ring(m.GLOW, Vector3(0, 0, -0.35), 0.0, 1.05, 0.0, 0.26, PI, TAU, 7, 0.0, 0.0, m.DOWN | m.AROUND)
			m.solid_taper(Vector3(0, 0, -0.5), Vector2(2.7, 2.0), Vector2(2.4, 1.6), 0.5)
			m.lamp(Vector3(0, 1.4, -1.3), Color(1.0, 0.36, 0.10), 9.0, 1.1, true)
			m.leave(before)
		elif m.random(0, 1) < 0.6 * much: # columns of basalt
			for i in 5:
				var at: Vector3 = one[0] + _in(one[1]) * m.random(0.1, 0.6) + _along(one[1]) * (i - 2) * 0.42
				_prism(m, GROWTH, at, m.random(0.4, 1.9), 0.27, _in(one[1]), 0.05)
	for at: Vector3 in corners:
		var in_ := (Vector3(0, 0, d * 0.5) - at).normalized()
		for i in 6:
			_prism(m, GROWTH if i % 5 != 4 else GLOW, at + in_ * m.random(0.4, 1.7) + in_.cross(Vector3.UP) * m.random(-1.2, 1.2), m.random(0.6, 2.6), m.random(0.25, 0.36), in_, 0.08)


static func mushroom(m: Mason, at: Vector3, high: float, wide: float, way := Vector3.UP, glow := true) -> void:
	var foot := at + Vector3.DOWN * 0.05
	var bend := Vector3(m.random(-0.15, 0.15), 0, m.random(-0.15, 0.15)) * high
	var top := foot + way * high + bend
	m.limb(GROWTH, PackedVector3Array([foot, foot.lerp(top, 0.5) + bend * 0.4, top]), PackedFloat32Array([wide * 0.22, wide * 0.13, wide * 0.15]), 8)
	var lean := Basis.from_euler(Vector3(m.random(-0.15, 0.15), 0, m.random(-0.15, 0.15)))
	m.lathe(GLOW if glow else DUST, top, PackedVector2Array([Vector2(wide * 0.93, -wide * 0.10), Vector2(wide, 0.0), Vector2(wide * 0.90, wide * 0.20), Vector2(wide * 0.62, wide * 0.42), Vector2(wide * 0.28, wide * 0.54), Vector2(0.0, wide * 0.57)]), 12, lean, 0.04)
	m.lathe(GROWTH, top, PackedVector2Array([Vector2(wide * 0.12, -wide * 0.02), Vector2(wide * 0.55, 0.0), Vector2(wide * 0.94, -wide * 0.10)]), 12, lean * Basis(Vector3.RIGHT, 0.0), 0.04) # gills


static func _mushroom(m: Mason, w: float, d: float, h: float, corners: Array, feet: Array, bays: Array, much: float) -> void:
	_drifts(m, corners, feet, 1.1, 0.5, 0.7 * much)
	for at: Vector3 in corners:
		var in_ := (Vector3(0, 0, d * 0.5) - at).normalized()
		var tall := m.random(2.2, 3.6) if w > 8.0 else m.random(0.9, 1.4)
		var spot := at + in_ * (1.35 if w > 8.0 else 0.8)
		mushroom(m, spot, tall, tall * 0.46)
		m.solid_taper(spot, Vector2(0.7, 0.7), Vector2(0.4, 0.4), tall)
		m.lamp(spot + Vector3(0, tall - 0.5, 0) + in_ * 0.4, Color(0.70, 0.45, 1.0), 7.0, 0.8)
		for i in 5:
			mushroom(m, at + in_ * m.random(0.6, 2.4) + in_.cross(Vector3.UP) * m.random(-1.5, 1.5), m.random(0.25, 0.9), m.random(0.14, 0.36), Vector3.UP, i % 2 == 0)
	for one: Array in feet:
		for i in int(3 * much):
			mushroom(m, one[0] + _in(one[1]) * m.random(0.15, 0.7) + _along(one[1]) * m.random(-1.3, 1.3), m.random(0.2, 0.75), m.random(0.12, 0.3), Vector3.UP, i % 2 == 0)
		if m.random(0, 1) < 0.55 * much: # shelves on the wall
			for i in 4:
				var at: Vector3 = one[0] + Vector3.UP * (1.3 + i * m.random(0.45, 0.7)) + _along(one[1]) * m.random(-0.8, 0.8)
				m.lathe(GLOW if i % 2 == 0 else GROWTH, at, PackedVector2Array([Vector2(0.05, -0.12), Vector2(0.42, 0.0), Vector2(0.40, 0.07), Vector2(0.0, 0.13)]) , 10)
	_roots(m, bays, h, 0.7 * much)


## Roots that come through the walls and creep down.
static func _roots(m: Mason, bays: Array, h: float, chance: float) -> void:
	for one: Array in bays:
		if m.random(0, 1) > chance:
			continue
		var side := _along(one[1])
		var in_ := _in(one[1])
		for i in 2:
			var at: Vector3 = one[0] + side * m.random(-0.4, 0.4) * float(one[2]) + Vector3.UP * 0.4 + in_ * 0.2
			var points := PackedVector3Array([at])
			for k in 5:
				at += Vector3.DOWN * (h * 0.17) + side * m.random(-0.55, 0.55) + in_ * m.random(-0.04, 0.14)
				points.append(at)
			m.root(points, m.random(0.09, 0.19))


static func coral(m: Mason, look: int, at: Vector3, way: Vector3, long: float, thick: float, deep: int) -> void:
	var end := at + way * long
	var mid := at.lerp(end, 0.5) + Vector3(m.random(-0.1, 0.1), 0, m.random(-0.1, 0.1)) * long
	m.limb(look, PackedVector3Array([at, mid, end]), PackedFloat32Array([thick, thick * 0.8, thick * (0.62 if deep > 0 else 0.5)]), 6)
	if deep <= 0:
		m.lathe(GLOW if look == GROWTH and m.random(0, 1) < 0.5 else look, end, PackedVector2Array([Vector2(thick * 0.5, -0.02), Vector2(thick * 0.72, thick * 0.4), Vector2(thick * 0.4, thick * 1.0), Vector2(0, thick * 1.1)]), 6)
		return
	for i in 2 + (1 if m.random(0, 1) < 0.4 else 0):
		var next := (way + Vector3(m.random(-0.8, 0.8), m.random(0.1, 0.5), m.random(-0.8, 0.8))).normalized()
		coral(m, look, end, next, long * m.random(0.6, 0.85), thick * 0.66, deep - 1)


static func _coral(m: Mason, w: float, d: float, h: float, corners: Array, feet: Array, bays: Array, much: float) -> void:
	_drifts(m, corners, feet, 1.1, 0.5, 0.6 * much)
	for at: Vector3 in corners:
		var in_ := (Vector3(0, 0, d * 0.5) - at).normalized()
		var size := 1.0 if w > 8.0 else 0.55
		coral(m, GROWTH, at + in_ * 1.1 * size, (Vector3.UP + in_ * 0.2).normalized(), 0.95 * size, 0.19 * size, 3)
		m.lamp(at + in_ * 1.6 + Vector3.UP * 1.6, Color(1.0, 0.45, 0.62), 6.0, 0.55)
		coral(m, GLOW, at + in_ * 1.7 * size + in_.cross(Vector3.UP) * 0.9, Vector3.UP, 0.42, 0.09, 2)
		_fan(m, at + in_ * 1.3 * size - in_.cross(Vector3.UP) * 1.2, in_, 1.1 * size)
	for one: Array in feet:
		if m.random(0, 1) < 0.6 * much:
			coral(m, GROWTH if m.random(0, 1) < 0.7 else GLOW, one[0] + _in(one[1]) * 0.4 + _along(one[1]) * m.random(-1.0, 1.0), Vector3.UP, m.random(0.35, 0.6), 0.10, 2)
			_fan(m, one[0] + _in(one[1]) * 0.35 + _along(one[1]) * m.random(-1.2, 1.2), _in(one[1]), m.random(0.6, 1.1))
		if m.random(0, 1) < 0.4:
			for i in 5: # urchins and shells
				m.lathe(GROWTH, one[0] + _in(one[1]) * m.random(0.3, 1.0) + _along(one[1]) * m.random(-1.3, 1.3), PackedVector2Array([Vector2(0.10, 0.0), Vector2(0.17, 0.06), Vector2(0.13, 0.14), Vector2(0, 0.17)]), 7)
	for one: Array in bays: # weed
		if m.random(0, 1) < 0.5 * much:
			m.ivy(one[0] - _along(one[1]) * 1.2 + Vector3.UP * 0.6, one[0] + _along(one[1]) * 1.2 + Vector3.UP * 0.6, m.random(0.8, 1.6), _in(one[1]), 0.7)


## A fan of coral: ribs that spread in one plane.
static func _fan(m: Mason, at: Vector3, face: Vector3, size: float) -> void:
	var side := face.cross(Vector3.UP).normalized()
	for i in 9:
		var a := lerpf(-1.05, 1.05, i / 8.0)
		var way := Vector3.UP * cos(a) + side * sin(a)
		var bend := face * 0.12 * size
		m.limb(GROWTH, PackedVector3Array([at, at + way * size * 0.5 + bend, at + way * size * (1.0 - 0.18 * absf(a)) + bend * 0.4]), PackedFloat32Array([0.05, 0.045, 0.03]) , 5)
	for k in 3:
		var r := size * (0.42 + 0.24 * k)
		var arc := PackedVector3Array()
		var radii := PackedFloat32Array()
		for i in 9:
			var a := lerpf(-1.0, 1.0, i / 8.0)
			arc.append(at + (Vector3.UP * cos(a) + side * sin(a)) * r * (1.0 - 0.1 * absf(a)) + face * 0.09 * size)
			radii.append(0.022)
		m.pipe(GLOW if k == 2 else GROWTH, arc, radii, 4)


static func _blossom(m: Mason, w: float, d: float, h: float, corners: Array, feet: Array, bays: Array, much: float) -> void:
	_drifts(m, corners, feet, 1.15, 0.32, 0.9 * much)
	if w > 8.0:
		for i in int(7 * much): # petals on the floor
			var s := 1.0 if i % 2 == 0 else -1.0
			var at := Vector3(s * m.random(2.6, w * 0.5 - 1.5), 0.0, m.random(2, d - 2))
			for k in 26:
				_petal(m, at + Vector3(m.random(-1, 1), 0, m.random(-1, 1)) * m.random(0.2, 1.7), m.random(0.07, 0.13))
	_roots(m, bays, h, 0.55 * much)
	for one: Array in bays:
		var side := _along(one[1])
		if m.random(0, 1) < 0.7 * much:
			m.ivy(one[0] - side * float(one[2]) * 0.45 + Vector3.UP * 0.7, one[0] + side * float(one[2]) * 0.45 + Vector3.UP * 0.7, m.random(0.8, 1.9), _in(one[1]), 0.8)
			for i in 9:
				_flower(m, one[0] + side * m.random(-0.45, 0.45) * float(one[2]) + Vector3.UP * m.random(-0.8, 0.7) + _in(one[1]) * 0.28, _in(one[1]), m.random(0.10, 0.19))
	for at: Vector3 in corners if w > 8.0 else []: # a small tree of blossoms
		var in_ := (Vector3(0, 0, d * 0.5) - at).normalized()
		var foot := at + in_ * 1.4
		var top := foot + Vector3.UP * 2.1 + in_ * 0.5
		m.root(PackedVector3Array([top, top.lerp(foot, 0.5) - in_ * 0.2, foot, foot - in_ * 0.4 + Vector3.DOWN * 0.1]), 0.2)
		m.solid_taper(foot, Vector2(0.7, 0.7), Vector2(0.4, 0.4), 2.0)
		m.lamp(top + Vector3.UP * 0.2 + in_ * 1.2, Color(1.0, 0.55, 0.72), 6.5, 0.7)
		for i in 5:
			var a := TAU * i / 5.0
			var spot := top + Vector3(cos(a), 0.35, sin(a)) * 0.75
			m.root(PackedVector3Array([top - Vector3.UP * 0.3, top.lerp(spot, 0.6), spot]), 0.08)
			for k in 7:
				_flower(m, spot + Vector3(m.random(-1, 1), m.random(-0.6, 0.8), m.random(-1, 1)) * 0.6, Vector3(m.random(-1, 1), m.random(0.1, 1), m.random(-1, 1)).normalized(), m.random(0.16, 0.28))


static func _petal(m: Mason, at: Vector3, size: float) -> void: ## lies on the floor
	var a := m.random(0, TAU)
	var long := Vector3(cos(a), 0, sin(a)) * size
	var side := Vector3(-sin(a), 0, cos(a)) * size * 0.55
	at.y += m.random(0.012, 0.03)
	m.sheet(GROWTH, PackedVector3Array([at - long, at + side + Vector3.UP * 0.02, at + long + Vector3.UP * m.random(0.0, 0.05), at - side + Vector3.UP * 0.02]), Vector3.UP)


static func _flower(m: Mason, at: Vector3, way: Vector3, size: float) -> void:
	var x := way.cross(Vector3.UP if absf(way.y) < 0.9 else Vector3.RIGHT).normalized()
	var turn := Basis(x, way, x.cross(way))
	m.lathe(GROWTH, at, PackedVector2Array([Vector2(size * 0.15, 0), Vector2(size * 0.75, size * 0.18), Vector2(size, size * 0.5), Vector2(size * 0.62, size * 0.30), Vector2(0, size * 0.12)]), 10, turn, 0.20)
	m.lathe(GLOW, at + way * size * 0.12, PackedVector2Array([Vector2(size * 0.24, 0), Vector2(size * 0.18, size * 0.22), Vector2(0, size * 0.3)]), 6, turn)


static func _bones(m: Mason, w: float, d: float, h: float, corners: Array, feet: Array, bays: Array, much: float) -> void:
	_drifts(m, corners, feet, 1.1, 0.7, 0.6 * much)
	if w > 8.0: # the ribs of something huge along the walls
		var side := 1.0 if m.random(0, 1) < 0.5 else -1.0
		var count := int((d - 6.0) / 2.6)
		for s: float in [side, -side] if d > 20.0 else [side]:
			for i in count:
				var z := 3.6 + i * 2.6
				if m.random(0, 1) < 0.25:
					continue
				var tall := h * m.random(0.55, 0.85)
				var x := s * (w * 0.5 - 0.35)
				m.limb(GROWTH, PackedVector3Array([Vector3(x - s * 0.5, -0.1, z), Vector3(x + s * 0.02, tall * 0.35, z + 0.1), Vector3(x - s * 0.15, tall * 0.7, z + 0.2), Vector3(x - s * 1.1, tall * 0.94, z + 0.3), Vector3(x - s * 2.1, tall, z + 0.4)]), PackedFloat32Array([0.27, 0.23, 0.19, 0.13, 0.04]), 8)
				m.solid_taper(Vector3(x - s * 0.3, 0, z), Vector2(0.8, 0.6), Vector2(0.4, 0.4), 2.4)
	for at: Vector3 in corners:
		var in_ := (Vector3(0, 0, d * 0.5) - at).normalized()
		if w > 8.0:
			_skull(m, at + in_ * 1.7, atan2(-in_.x, -in_.z), m.random(0.75, 1.1))
		for i in 6:
			_bone(m, at + in_ * m.random(0.6, 2.6) + in_.cross(Vector3.UP) * m.random(-1.5, 1.5), m.random(0.4, 0.9))
	for one: Array in feet:
		for i in int(3 * much):
			_bone(m, one[0] + _in(one[1]) * m.random(0.3, 1.0) + _along(one[1]) * m.random(-1.4, 1.4), m.random(0.3, 0.7))
	for one: Array in bays:
		if m.random(0, 1) < 0.4 * much:
			_banner(m, one[0], one[1], 1.1, m.random(1.6, 2.4))


static func _bone(m: Mason, at: Vector3, long: float) -> void:
	var a := m.random(0, TAU)
	var way := Vector3(cos(a), m.random(0.0, 0.25), sin(a))
	var from := at + Vector3.UP * 0.07
	var to := from + way * long
	var t := long * 0.08
	m.limb(GROWTH, PackedVector3Array([from, from.lerp(to, 0.08), from.lerp(to, 0.25), from.lerp(to, 0.75), from.lerp(to, 0.92), to]), PackedFloat32Array([t * 0.9, t * 1.5, t * 0.8, t * 0.8, t * 1.5, t * 0.9]), 6)


## The skull of a large animal: a long snout, horns, dark hollows with a little light.
static func _skull(m: Mason, at: Vector3, turn: float, s: float) -> void:
	var before := m.enter(at, turn)
	m.lathe(GROWTH, Vector3(0, 0.45 * s, 0.3 * s), Transform2D(0, Vector2(s, s), 0, Vector2.ZERO) * PackedVector2Array([Vector2(0.0, -0.5), Vector2(0.38, -0.40), Vector2(0.55, -0.1), Vector2(0.50, 0.25), Vector2(0.34, 0.55), Vector2(0.28, 1.0), Vector2(0.20, 1.25), Vector2(0, 1.30)]), 9, Basis(Vector3.RIGHT, -PI * 0.5 - 0.12))
	for x: float in [-1.0, 1.0]:
		m.lathe(m.DARK, Vector3(x * 0.33 * s, 0.68 * s, -0.12 * s), Transform2D(0, Vector2(s, s), 0, Vector2.ZERO) * PackedVector2Array([Vector2(0.0, -0.06), Vector2(0.15, 0.0), Vector2(0.10, 0.09), Vector2(0, 0.10)]), 7, Basis(Vector3.BACK, -x * 0.9) * Basis(Vector3.RIGHT, -0.5))
		m.gem(GLOW, Vector3(x * 0.38 * s, 0.76 * s, -0.17 * s), 0.05 * s, 0.09 * s)
		m.limb(GROWTH, PackedVector3Array([Vector3(x * 0.35, 0.8, 0.5) * s, Vector3(x * 0.95, 1.05, 0.55) * s, Vector3(x * 1.25, 1.5, 0.3) * s, Vector3(x * 1.1, 1.9, 0.0) * s]), PackedFloat32Array([0.14, 0.12, 0.08, 0.01]), 7)
		for i in 4:
			_spike(m, GROWTH, Vector3(x * 0.2 * s, 0.34 * s, (-0.35 - i * 0.14) * s), 0.2 * s, 0.04 * s)
	m.solid_taper(Vector3(0, 0, -0.1), Vector2(1.2, 2.2) * s, Vector2(0.7, 1.4) * s, 0.9 * s)
	m.leave(before)


static func _salt(m: Mason, w: float, d: float, h: float, corners: Array, feet: Array, bays: Array, much: float) -> void:
	_drifts(m, corners, feet, 1.0, 0.45, 0.6 * much)
	for at: Vector3 in corners:
		var in_ := (Vector3(0, 0, d * 0.5) - at).normalized()
		var big := 1.0 if w > 8.0 else 0.5
		for i in int(9 * much):
			_prism(m, GROWTH if i % 4 != 0 else GLOW, at + in_ * m.random(0.3, 1.9) * big + in_.cross(Vector3.UP) * m.random(-1.5, 1.5) * big, m.random(0.5, 3.0) * big, m.random(0.16, 0.42) * big, in_, 0.5)
		m.lamp(at + in_ * 2.4 * big + Vector3.UP * 1.5, Color(1.0, 0.60, 0.84), 6.5, 0.65)
	for one: Array in feet:
		if m.random(0, 1) < 0.7 * much:
			for i in 6:
				_prism(m, GROWTH if i % 5 != 0 else GLOW, one[0] + _in(one[1]) * m.random(0.0, 0.6) + _along(one[1]) * m.random(-1.2, 1.2), m.random(0.3, 1.5), m.random(0.09, 0.24), _in(one[1]), 0.6)
	for rib: Array in m.ribs:
		for i in int(3 * much):
			var t := m.random(0.2, 0.8) * PI
			var at := Vector3(cos(t) * rib[1] * 0.96, rib[2] + sin(t) * rib[3] * 0.96, rib[0])
			for k in 3:
				_spike(m, GROWTH if k > 0 else GLOW, at + Vector3(m.random(-0.3, 0.3), 0.2, m.random(-0.3, 0.3)), m.random(0.4, 1.2), 0.13)


static func _jungle(m: Mason, w: float, d: float, h: float, corners: Array, feet: Array, bays: Array, much: float) -> void:
	_drifts(m, corners, feet, 1.1, 0.4, 0.7 * much)
	_roots(m, bays, h, 0.8 * much)
	for one: Array in bays:
		var side := _along(one[1])
		m.ivy(one[0] - side * float(one[2]) * 0.48 + Vector3.UP * 0.7, one[0] + side * float(one[2]) * 0.48 + Vector3.UP * 0.7, m.random(1.0, 2.8), _in(one[1]), 1.0 * much)
	for rib: Array in m.ribs: # lianas that hang through the hall
		for i in int((3 if w > 8.0 else 1) * much):
			var t := m.random(0.15, 0.85) * PI
			var at := Vector3(cos(t) * rib[1] * 0.94, rib[2] + sin(t) * rib[3] * 0.94, rib[0])
			if absf(at.x) < 2.0 and w > 8.0:
				at.x += 2.5 * signf(at.x + 0.01)
			var long := minf(m.random(1.5, h * 0.75), at.y - 2.6)
			if long < 0.8:
				continue
			var points := PackedVector3Array()
			for k in 6:
				points.append(at + Vector3(m.random(-0.12, 0.12), -long * k / 5.0, m.random(-0.12, 0.12)))
			m.root(points, 0.07)
			for k in int(long * 5.0):
				var p := at + Vector3.DOWN * long * m.random(0.1, 1.0)
				var a := m.random(0, TAU)
				m.leaf(p, Vector3(cos(a), -0.4, sin(a)).normalized(), Vector3(-sin(a), 0, cos(a)), m.random(0.2, 0.36))
	for at: Vector3 in corners + feet.map(func(one: Array) -> Vector3: return one[0] + _in(one[1]) * 0.4):
		if m.random(0, 1) < 0.75 * much:
			_fern(m, at + (Vector3(0, 0, d * 0.5) - at).normalized() * m.random(0.4, 1.2), m.random(0.7, 1.3))
	for one: Array in feet:
		if m.random(0, 1) < 0.4 * much: # flowers that shine
			var at: Vector3 = one[0] + _in(one[1]) * 0.6 + _along(one[1]) * m.random(-1, 1)
			for i in 3:
				var top := at + Vector3(m.random(-0.4, 0.4), m.random(0.6, 1.1), m.random(-0.4, 0.4))
				m.limb(GROWTH, PackedVector3Array([at, at.lerp(top, 0.6), top]), PackedFloat32Array([0.035, 0.03, 0.025]), 5)
				m.lathe(GLOW, top, PackedVector2Array([Vector2(0.03, 0), Vector2(0.13, 0.10), Vector2(0.17, 0.24), Vector2(0.08, 0.16), Vector2(0, 0.10)]), 8, Basis.IDENTITY, 0.12)


static func _fern(m: Mason, at: Vector3, size: float) -> void:
	var was := m.fine
	m.fine = m.split
	for i in 9:
		var a := TAU * i / 9.0 + m.random(-0.2, 0.2)
		var out := Vector3(cos(a), 0, sin(a))
		var side := out.cross(Vector3.UP)
		for k in 6:
			var t := (k + 0.5) / 6.0
			var p := at + out * size * t + Vector3.UP * size * (0.9 * t - 0.85 * t * t)
			for s: float in [-1.0, 1.0]:
				m.leaf(p, (side * s + out * 0.5 - Vector3.UP * 0.15).normalized(), out, size * 0.42 * (1.0 - t * 0.7))
	m.fine = was


# --- Outside ----------------------------------------------------------------

## What of the biome comes out of the way down: large pieces beside the platform and on the gatehouse (see entrance.gd).
static func outside(m: Mason, top: float) -> void:
	var sides := [1.0, -1.0]
	var before := m.place
	match m.biome:
		"frost":
			for s: float in sides:
				for i in 7:
					_prism(m, GROWTH if i % 3 != 0 else GLOW, Vector3(s * m.random(8.6, 11.6), 0, m.random(-6.2, -3.4)), m.random(1.6, 5.2), m.random(0.34, 0.62), Vector3(s, 0, -0.3).normalized(), 0.3)
				for i in 12: # icicles along the edge of the roof
					_spike(m, GROWTH if i % 4 != 0 else GLOW, Vector3(s * 3.62, 7.2, 1.2 + i * 0.56), m.random(0.5, 1.7), 0.14)
				m.heap(Vector3(s * 2.0, 9.2, 4.6), Vector2(1.6, 2.2), 0.5)
			for i in 9:
				_spike(m, GROWTH, Vector3((i - 4) * 0.5, top + 5.3 - 0.02 * (i - 4) * (i - 4), -1.05), m.random(0.4, 1.1), 0.11)
		"ember":
			for s: float in sides:
				for i in 10:
					_prism(m, GROWTH if i % 4 != 0 else GLOW, Vector3(s * m.random(8.4, 11.6), 0, m.random(-6.4, -3.0)), m.random(1.0, 4.6), m.random(0.4, 0.6), Vector3(s, 0, 0), 0.06)
			m.place = before * Transform3D(Basis.IDENTITY, Vector3(0, 0, -16.0))
			_cracks(m, 17.0, 9.0, 8, 3.4)
		"mushroom":
			for s: float in sides:
				var tall := 6.4 if s > 0.0 else 4.6
				mushroom(m, Vector3(s * 9.8, 0, -4.8), tall, tall * 0.42)
				m.solid_taper(Vector3(s * 9.8, 0, -4.8), Vector2(1.2, 1.2), Vector2(0.7, 0.7), tall)
				for i in 8:
					mushroom(m, Vector3(s * m.random(8.0, 11.8), 0, m.random(-8.0, -3.0)), m.random(0.5, 2.0), m.random(0.3, 0.8), Vector3.UP, i % 2 == 0)
				for i in 4:
					mushroom(m, Vector3(s * m.random(1.0, 3.2), 7.8, m.random(1.6, 6.8)), m.random(0.5, 1.5), m.random(0.3, 0.7), Vector3.UP, i % 2 == 0)
		"coral":
			for s: float in sides:
				coral(m, GROWTH, Vector3(s * 9.7, -0.1, -4.8), Vector3(s * 0.12, 1, 0).normalized(), 1.7, 0.34, 4)
				_fan(m, Vector3(s * 8.4, 0, -6.6), Vector3.FORWARD, 2.3)
				coral(m, GLOW, Vector3(s * 10.8, -0.1, -2.6), Vector3.UP, 0.9, 0.18, 3)
				coral(m, GROWTH, Vector3(s * 2.6, 7.7, 1.8), Vector3(s * 0.3, 1, -0.2).normalized(), 0.6, 0.13, 3)
				for i in 6:
					m.lathe(GROWTH if i % 2 == 0 else GLOW, Vector3(s * m.random(7.4, 11.0), -0.02, m.random(-8.0, -5.5)), PackedVector2Array([Vector2(0.2, 0.0), Vector2(0.36, 0.14), Vector2(0.27, 0.3), Vector2(0, 0.36)]), 8)
		"blossom":
			for s: float in sides: # a tree on each side, one of them leans over the roof
				var foot := Vector3(s * 9.6, -0.1, -4.2)
				var crown := Vector3(s * 8.6, 5.4 if s > 0.0 else 4.0, -3.4)
				m.root(PackedVector3Array([crown, crown.lerp(foot, 0.5) + Vector3(s * 0.5, 0, 0), foot, foot + Vector3(s * 0.7, -0.2, -0.4)]), 0.42)
				m.solid_taper(foot, Vector2(1.0, 1.0), Vector2(0.6, 0.6), 4.0)
				for i in 8:
					var a := TAU * i / 8.0
					var spot := crown + Vector3(cos(a), 0.45 + 0.25 * (i % 2), sin(a)) * (1.7 if i % 2 == 0 else 1.0)
					m.root(PackedVector3Array([crown - Vector3.UP * 0.5, crown.lerp(spot, 0.6), spot]), 0.13)
					for k in 12:
						_flower(m, spot + Vector3(m.random(-1, 1), m.random(-0.5, 0.8), m.random(-1, 1)) * 0.95, Vector3(m.random(-1, 1), m.random(0.2, 1), m.random(-1, 1)).normalized(), m.random(0.26, 0.42))
				for k in 60:
					_petal(m, Vector3(s * m.random(3.3, 6.6), top, m.random(-3.2, -1.3)), m.random(0.08, 0.14))
			m.ivy(Vector3(-3.0, 8.0, 0.85), Vector3(3.0, 8.0, 0.85), 1.4, Vector3.FORWARD, 1.0)
			for i in 16:
				_flower(m, Vector3(m.random(-3.0, 3.0), m.random(7.3, 8.2), 0.72), Vector3.FORWARD, m.random(0.18, 0.32))
		"bones":
			for s: float in sides: # ribs that rise around the platform like a cage
				for i in 4:
					var z := -6.4 + i * 2.7
					var x := s * (9.6 + 0.5 * sin(i * 1.3))
					var tall := 7.0 - absf(i - 1.4) * 0.9
					m.limb(GROWTH, PackedVector3Array([Vector3(x - s * 0.9, -0.3, z), Vector3(x + s * 0.5, tall * 0.35, z + 0.1), Vector3(x + s * 0.3, tall * 0.68, z + 0.3), Vector3(x - s * 1.1, tall * 0.93, z + 0.5), Vector3(x - s * 2.8, tall, z + 0.7)]), PackedFloat32Array([0.42, 0.36, 0.29, 0.19, 0.04]), 9)
					m.solid_taper(Vector3(x - s * 0.3, 0, z), Vector2(1.2, 0.9), Vector2(0.6, 0.6), 3.0)
				for i in 7:
					_bone(m, Vector3(s * m.random(6.6, 10.0), 0, m.random(-10.0, -7.6)), m.random(0.6, 1.2))
			_skull(m, Vector3(0, top + 6.6, 0.9), 0.0, 1.9)
		"salt":
			for s: float in sides:
				for i in 12:
					_prism(m, GROWTH if i % 4 != 0 else GLOW, Vector3(s * m.random(8.4, 11.8), 0, m.random(-6.6, -2.8)), m.random(1.0, 5.6), m.random(0.3, 0.75), Vector3(s, 0, -0.4).normalized(), 0.55)
				for i in 5:
					_prism(m, GROWTH if i % 3 != 0 else GLOW, Vector3(s * m.random(1.6, 3.2), 7.8, m.random(1.6, 5.0)), m.random(0.6, 1.9), m.random(0.16, 0.3), Vector3(s, 0, 0), 0.5)
		"jungle":
			for s: float in sides:
				for i in 4: # roots from the roof over the walls
					var z := 1.0 + i * 1.7
					m.root(PackedVector3Array([Vector3(s * 0.6, 9.5, z), Vector3(s * 2.2, 8.6, z + 0.2), Vector3(s * 3.75, 7.9, z), Vector3(s * 3.95, 5.6, z + m.random(-0.4, 0.4)), Vector3(s * 3.9, 3.8, z + m.random(-0.5, 0.5)), Vector3(s * 4.4, top - 0.1, z + m.random(-0.6, 0.6))]), m.random(0.18, 0.32))
				m.root(PackedVector3Array([Vector3(s * 4.0, top + 8.2, -0.9), Vector3(s * 4.6, top + 5.6, -1.0), Vector3(s * 3.9, top + 3.2, -1.05), Vector3(s * 4.8, top + 1.2, -1.3), Vector3(s * 5.6, top - 0.1, -2.0)]), 0.24)
				m.ivy(Vector3(s * 5.4, top + 8.2, -0.7), Vector3(s * 3.0, top + 8.2, -0.7), 2.2, Vector3.FORWARD, 1.2)
				for i in 6:
					_fern(m, Vector3(s * m.random(6.0, 11.4), 0, m.random(-9.0, -4.0)), m.random(1.3, 2.3))
			m.ivy(Vector3(-3.4, 8.1, 0.85), Vector3(3.4, 8.1, 0.85), 2.4, Vector3.FORWARD, 1.2)
		_:
			for s: float in sides: # the desert climbs up the platform
				m.heap(Vector3(s * 9.4, -0.1, -4.6), Vector2(3.8, 3.4), 2.1)
				m.heap(Vector3(s * 10.8, -0.1, 1.0), Vector2(3.2, 4.4), 2.4)
				for i in 3:
					m.urn(Vector3(s * (6.6 + i * 0.75), 0.0, -8.0 - 0.5 * (i % 2)), m.random(0.8, 1.4))
				_banner(m, Vector3(s * 4.3, top + 6.3, -0.78), 0.0, 1.0, 3.6)
	m.place = before
