extends "res://scripts/dungeons/room.gd"
## The court of the boss: a flat round floor of 20 m radius under a dome, rows of seats and columns around it.
## Its way out is the gate to the treasure; it opens when the boss is beaten.

const FREE := 20.0
const WALL := 26.4


var middle := Vector3(0, 0, 27)
var _lamp: SpotLight3D ## shines onto the boss from the side where one comes in
var _lit := 0.0


func build(m: Mason) -> void:
	var c := middle
	var side := 7.2 # half the width of the openings in front and behind
	# The floor.
	m.socket(c + Vector3(0, 0.004, 0), 1.3)
	m.ring(m.PALE, c, 1.3, 3.2, -0.2, 0.0, 0.0, TAU, 12, 0.012, 0.025, m.DOWN, m.PANEL)
	m.ring(m.BRONZE, c, 3.2, 3.42, -0.2, 0.006, 0.0, TAU, 24, 0.0, 0.0, m.FLAT)
	var from := 3.44
	var rows := [[2.2, m.STONE, m.PLAIN], [2.1, m.DARK, m.SIGN], [2.3, m.STONE, m.PLAIN], [2.0, m.PALE, m.PANEL], [2.3, m.STONE, m.PLAIN], [2.4, m.DARK, m.PLAIN], [2.4, m.STONE, m.PANEL]]
	for i in rows.size():
		var to: float = from + rows[i][0]
		if i == 3:
			m.ring(m.BRONZE, c, from, from + 0.14, -0.2, 0.006, 0.0, TAU, 40, 0.0, 0.0, m.FLAT)
			m.ring(m.ENERGY, c, from + 0.14, from + 0.42, -0.2, -0.002, 0.0, TAU, 40, 0.0, 0.0, m.FLAT)
			m.ring(m.BRONZE, c, from + 0.42, from + 0.56, -0.2, 0.006, 0.0, TAU, 40, 0.0, 0.0, m.FLAT)
			from += 0.57
			to += 0.2
		var count := int(TAU * (from + to) * 0.5 / 2.4)
		for k in count:
			m.ring(rows[i][1] if m.random(0, 1) > 0.15 else (m.STONE if rows[i][1] != m.STONE else m.PALE), c, from, to - 0.02, -0.2, m.random(-0.012, 0.0), TAU * k / count + i * 0.11, TAU * (k + 1) / count + i * 0.11, 1, 0.012, 0.024, m.DOWN, rows[i][2] if k % 3 == 0 else m.PLAIN)
		from = to
	m.ring(m.PALE, c, from, WALL + 0.4, -0.3, -0.004, 0.0, TAU, 44, 0.014, 0.03, m.DOWN)
	for i in 8: # channels from the middle to the ring of light
		var a := TAU * i / 8.0 + PI / 8.0
		m.channel(c + Vector3(cos(a), 0, sin(a)) * 3.42 + Vector3.UP * 0.012, c + Vector3(cos(a), 0, sin(a)) * 10.0 + Vector3.UP * 0.012, 0.16, 0.08)
	m.solid(c + Vector3(0, -0.5, 0), Vector3(WALL * 2.0 + 2.0, 1.0, WALL * 2.0 + 2.0))
	m.solid(Vector3(0, -0.5, 0), Vector3(6, 1.0, 3))
	# Parapet, seats and wall, in pieces around, with an opening in front and behind.
	var pieces := 36
	for i in pieces:
		var a := TAU * i / pieces
		var b := TAU * (i + 1) / pieces
		var mid := (a + b) * 0.5
		var x := cos(mid) * 21.0
		var open := absf(x) < side - 3.4
		if not open:
			m.ring(m.STONE, c, 20.7, 21.3, 0.0, 1.35, a, b, 1, 0.01, 0.045, m.DOWN, m.PANEL)
			m.ring(m.BRONZE, c, 20.62, 21.36, 1.35, 1.47, a, b, 1, 0.0, 0.02, m.DOWN)
			for t in 3:
				m.ring(m.STONE if t % 2 == 0 else m.DARK, c, 21.3 + t * 1.55, 21.3 + (t + 1) * 1.55 + 0.1, 0.4, 1.5 + t * 0.85, a, b, 1, 0.012, 0.05, m.DOWN | m.BACK, m.ANGLES if t == 1 else m.PLAIN, 0.0, 0.05)
			var way := Vector3(cos(mid), 0, sin(mid))
			m.solid(c + way * 21.1, Vector3(3.9, 5.0, 0.8), -mid + PI * 0.5)
			for t in 3:
				m.solid(c + way * (22.1 + t * 1.55) + Vector3.UP * (0.7 + t * 0.42), Vector3(4.2, 1.5 + t * 0.85, 1.6), -mid + PI * 0.5)
		else: # the sides of the openings
			pass
		# The wall behind, in courses.
		var y := 0.0
		for row in 9:
			var tall := 0.6 if row == 0 else 1.18
			var hole: bool = absf(cos(mid) * WALL) < 2.4 and y < 4.2
			if not hole:
				m.ring([m.DARK, m.STONE, m.STONE, m.PALE, m.STONE, m.STONE, m.DARK, m.STONE, m.STONE][row], c, WALL + m.random(-0.04, 0.03) - (0.12 if row == 0 else 0.0), WALL + 0.6, y, y + tall, a, b, 1, 0.006, 0.04, m.DOWN | m.BACK, m.PANEL if row in [3, 6] else m.PLAIN)
			y += tall
		m.ring(m.BRONZE, c, WALL - 0.22, WALL + 0.4, y - 0.04, y + 0.12, a, b, 1, 0.0, 0.03, m.BACK)
		m.ring(m.DARK, c, WALL - 0.35, WALL + 0.5, y + 0.12, y + 0.8, a, b, 1, 0.006, 0.04, m.BACK, m.ANGLES)
		var way2 := Vector3(cos(mid), 0, sin(mid))
		if absf(cos(mid) * WALL) > 2.4:
			m.solid(c + way2 * (WALL + 0.5), Vector3(4.9, 22.0, 1.0), -mid + PI * 0.5)
	# Doorways through the wall, and walls beside the lanes to them.
	for back in 2:
		var size: Vector2 = spec.get("in", Mason.DOOR) if back == 0 else Mason.DOOR
		var before := m.enter(Vector3(0, 0, 0) if back == 0 else Vector3(0, 0, d), PI if back == 0 else 0.0)
		m.doorway(0.0, 0.0, size)
		for s: float in [-1.0, 1.0]:
			for i in 7:
				m.box(m.STONE if i % 3 != 1 else m.PALE, Vector3(s * (size.x * 0.5 + 2.2), 0.6 + i * 1.3, 0.3), Vector3(3.2, 1.28, 1.1), 0.04, 0.0, m.BACK)
			m.solid(Vector3(s * (size.x * 0.5 + 3.0), 5.0, 0.5), Vector3(6.0, 12.0, 1.0))
			m.box(m.STONE, Vector3(s * 4.3, 1.1, -3.4), Vector3(0.9, 2.2, 5.6), 0.06, 0.0, m.DOWN, m.PANEL)
			m.box(m.BRONZE, Vector3(s * 4.3, 2.25, -3.4), Vector3(1.02, 0.14, 5.7), 0.03)
			m.solid(Vector3(s * 4.4, 2.5, -3.4), Vector3(0.9, 5.0, 5.8))
			m.bowl(Vector3(s * 4.3, 2.32, -5.7), 0.5, 0.6, true, 11.0)
		m.box(m.STONE, Vector3(0, size.y + 3.3, 0.45), Vector3(size.x + 5.0, 4.6, 0.9), 0.04, 0.0, m.BACK)
		m.solid(Vector3(0, size.y + 6.0, 0.5), Vector3(8.0, 12.0, 1.0))
		m.leave(before)
	# Columns on the seats, a ring on them, and the dome.
	for i in 16:
		var a := TAU * (i + 0.5) / 16.0
		var way := Vector3(cos(a), 0, sin(a))
		if absf(way.x) * 25.0 < 5.2:
			continue
		m.pillar(c + way * 25.2 + Vector3.UP * 3.1, 8.0, 1.25, -a + PI * 0.5, { "faces": [0.0], "soft": true })
		if i % 2 == 0:
			m.bowl(c + way * 22.0 + Vector3.UP * 1.5, 0.62, 0.8, true, 13.0)
		else:
			m.cluster(c + way * 22.2 + Vector3.UP * 1.4, 1.2, m.CYAN, true, 9.0)
	for i in 8: # what the fires around throw onto the floor
		var a := TAU * (i + 0.5) / 8.0
		m.lamps.append({ "at": c + Vector3(cos(a) * 13.0, 6.5, sin(a) * 13.0), "color": m.fire if i % 2 == 0 else m.energy.lerp(m.fire, 0.5), "reach": 15.0, "power": 1.05, "flicker": false, "still": true })
	var y0 := 11.0
	var rise := 8.6
	var levels := 6
	for k in levels:
		var a := PI * 0.5 * k / (levels + 0.6)
		var b := PI * 0.5 * (k + 1) / (levels + 0.6)
		var ra := cos(a) * (WALL + 0.4)
		var rb := cos(b) * (WALL + 0.4)
		var ya := y0 + sin(a) * rise
		var yb := y0 + sin(b) * rise
		var count := maxi(36 >> (k / 3), 12)
		for i in count:
			var wa := Vector3(cos(TAU * i / count + 0.003), 0, sin(TAU * i / count + 0.003))
			var wb := Vector3(cos(TAU * (i + 1) / count - 0.003), 0, sin(TAU * (i + 1) / count - 0.003))
			m.block(m.STONE if (i + k) % 5 != 0 else m.DARK, PackedVector3Array([c + wa * ra + Vector3.UP * ya, c + wb * ra + Vector3.UP * ya, c + wb * rb + Vector3.UP * yb, c + wa * rb + Vector3.UP * yb,
					c + wa * (ra + 0.5) + Vector3.UP * (ya + 0.5), c + wb * (ra + 0.5) + Vector3.UP * (ya + 0.5), c + wb * (rb + 0.4) + Vector3.UP * (yb + 0.5), c + wa * (rb + 0.4) + Vector3.UP * (yb + 0.5)]), 0.0, m.UP | m.AROUND, m.PANEL if k % 2 == 0 else m.PLAIN)
	for i in 16: # ribs of the dome
		var a := TAU * (i + 0.5) / 16.0
		var before := m.enter(c, -a)
		var line := PackedVector2Array()
		for k in 7:
			var t := PI * 0.5 * k / 6.6
			line.append(Vector2(cos(t) * (WALL - 0.3), y0 + sin(t) * (rise - 0.35)))
		m.band(m.STONE, line, 0.6, 0.0, 0.9, false, 0.05)
		m.band(m.BRONZE, line, -0.1, 0.0, 0.35, false, 0.02)
		m.leave(before)
	m.eye(c + Vector3.UP * (y0 + rise - 0.6), 0.0, 3.0, m.energy.lerp(Color.WHITE, 0.4), 0.42)
	m.solid(c + Vector3.UP * (y0 + rise * 0.75), Vector3(WALL * 2.0, 1.0, WALL * 2.0))
	for i in 10: # for the dressing: along the parapet and high on the wall
		var a := TAU * (i + 0.35) / 10.0
		var way := Vector3(cos(a), 0, sin(a))
		if absf(way.x) * 20.0 > 5.5:
			var turn := atan2(way.x, way.z) # looks to the middle
			m.bays.append([c + way * (WALL - 0.2) + Vector3.UP * 9.6, turn, 6.0])
			if i % 2 == 0:
				m.feet.append([c + way * 26.0 + Vector3.UP * 3.2, turn])
	spec["much"] = 0.9


func furnish() -> void:
	_lamp = SpotLight3D.new()
	_lamp.position = middle + Vector3(0, 17.5, -9.0)
	_lamp.rotation = Vector3(-1.12, PI, 0)
	_lamp.spot_range = 46.0
	_lamp.spot_angle = 58.0
	_lamp.spot_attenuation = 0.5
	_lamp.light_color = m_light()
	_lamp.light_energy = 0.0
	_lamp.visible = false
	add_child(_lamp)


func m_light() -> Color:
	return Color(theme["fire"]).lerp(Color("fff2dc"), 0.72)


## For a fight: the pillar of light in the middle goes, for it would hide the boss, and it gets brighter all around.
func fight_light(on: bool) -> void:
	var lit := 1.0 if on else 0.0
	_lamp.visible = true
	var tween := create_tween()
	tween.tween_method(_light, _lit, lit, 1.6)
	if not on:
		tween.tween_callback(func() -> void: _lamp.visible = false)


func _light(value: float) -> void:
	_lit = value
	_lamp.light_energy = value * (5.0 if Gfx.is_forward() else 2.6)
	for node: MeshInstance3D in shaft_nodes:
		node.material_override.set_shader_parameter("strength", node.get_meta("strength") * (1.0 - 0.88 * value))
	if not main.atmosphere.indoors.is_empty():
		main.atmosphere.indoors["strength"] = 0.9 + 0.75 * value
		main.atmosphere._apply_time()


## The free floor for the boss: its middle, looking to the way in.
func court() -> Transform3D:
	return global_transform * Transform3D(Basis.IDENTITY, middle)


func start() -> Vector3:
	return Vector3(0, 0.1, 1.2)
