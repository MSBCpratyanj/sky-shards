extends "res://scripts/dungeons/room.gd"
## The hall below the entrance: the steps from above, a tablet, and the stone of light that brings one who has been here
## before straight to the first room that is not solved yet.

var _stone: MeshInstance3D
var _beam: MeshInstance3D


func build(m: Mason) -> void:
	m.hall(w, d, h, { "niches": ["fire", "urn", "none"] })
	# The way down from the isle: steps that vanish in the light.
	var before := m.enter(Vector3(0, 0, -Mason.T))
	m.stairs(Vector3(0, 0, 0.75), PI, 3.4, 9, 0.36, 0.3, false)
	for s: float in [-1.0, 1.0]:
		for i in 3:
			m.box(m.STONE, Vector3(s * 1.95, 0.9 + i * 1.75, -1.2), Vector3(0.5, 1.74, 4.0), 0.03, 0.0, m.BACK)
	m.box(m.DARK, Vector3(0, 5.6, -1.2), Vector3(4.4, 0.5, 4.0), 0.02)
	m.leave(before)
	m.lamp(Vector3(0, 3.6, -1.6), Color(1.0, 0.93, 0.8), 9.0, 1.3)
	m.chandelier(Vector3(0, h - 0.4, d * 0.5), h + 3.6, 1.3, true)
	for s: float in [-1.0, 1.0]:
		m.obelisk(Vector3(s * 4.6, 0, d * 0.5), 3.6, 0.9, 0.0)
	m.pedestal(Vector3(-3.6, 0, d - 3.4), 1.0, 0.9)
	m.dais(Vector3(-3.6, 0, d - 3.4), 1.3)
	m.solid_taper(Vector3(-3.6, 0, d - 3.4), Vector2(1.2, 1.2), Vector2(0.8, 0.8), 1.0)
	tablet_stone(m, Vector3(3.6, 0, d - 2.2), 0.0)
	_keep.append(Rect2(-1.8, 0, 3.6, d))
	_keep.append(Rect2(-5, d - 5, 3, 3))
	_keep.append(Rect2(2.4, d - 3.6, 2.6, 3.4))


func furnish() -> void:
	var glow := Color(1.0, 0.94, 0.82)
	shaft(Vector3(0, 6.0, -2.7), 1.5, 6.2, glow, 0.75)
	device(Vector3(0, 0, -0.7), 1.75, 4.0, func() -> String: return "Go back up to the isle", run.leave)
	tablet(Vector3(3.6, 0, d - 2.2), 0.0, [theme["about"]])
	_stone = piece(func(m: Mason) -> void: m.gem(m.CYAN, Vector3.ZERO, 0.24, 0.8), "guide", Vector3(-3.6, 1.6, d - 3.4))
	_stone.position = Vector3(-3.6, 1.75, d - 3.4)
	add_child(_stone)
	_beam = shaft(Vector3(-3.6, 6.4, d - 3.4), 0.4, 5.4, _energy(), 0.5)
	device(Vector3(-3.6, 1.0, d - 3.4), 0.5, 1.2, func() -> String: return run.ride_text(), run.ride)


func _energy() -> Color:
	return Looks.PLACES[biome][1] if Looks.PLACES.has(biome) else Color(0.2, 0.9, 0.9)


func clue() -> String:
	return ""


func step(delta: float) -> void:
	_stone.visible = run.ride_text() != ""
	_beam.visible = _stone.visible
	_stone.rotate_y(delta * 0.8)
	_stone.position.y = 1.75 + 0.08 * sin(clock * 1.4)


func start() -> Vector3:
	return Vector3(0, 0.1, 2.2)
