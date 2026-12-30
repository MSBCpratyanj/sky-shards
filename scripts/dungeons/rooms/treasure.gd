extends "res://scripts/dungeons/room.gd"
## Behind the court: the great chest, and the light that brings one back up.

const Chest = preload("res://scripts/dungeons/chest.gd")

var chest: Chest


func build(m: Mason) -> void:
	m.hall(w, d, h, { "doors": [["front", 0.0, 0.0]], "niches": ["crystal", "urn", "fire"], "rise": 3.6 })
	m.dais(Vector3(0, 0, 6.2), 2.4)
	m.tier(Vector3(0, 0, 6.2), 1.75, 0.0, 0.16, 8, { "inner": 0.0 })
	m.solid_disc(Vector3(0, 0, 6.2), 1.7, -0.2, 0.16)
	m.tier(Vector3(0, 0, d - 2.2), 1.5, 0.0, 0.14, 12, { "inner": 1.0, "carve": m.RUNES })
	m.ring(m.ENERGY, Vector3(0, 0, d - 2.2), 0.0, 1.05, -0.1, 0.08, 0.0, TAU, 12, 0.0, 0.0)
	m.solid_disc(Vector3(0, 0, d - 2.2), 1.45, -0.2, 0.13)
	m.lamp(Vector3(0, 2.6, d - 2.2), m.energy, 9.0, 1.2)
	m.eye(Vector3(0, h + 3.2, 6.2), 0.0, 0.8, Color(1.0, 0.82, 0.5), 0.5)
	for s: float in [-1.0, 1.0]:
		m.pillar(Vector3(s * 3.4, 0, 6.2), h + 1.4, 0.9, 0.0, { "faces": [0.0, PI * 0.5 * s, PI] })
		m.brazier(Vector3(s * 3.4, 0, 3.0), 1.2, 0.55)
		for i in 9: # heaps of crystals and urns along the walls
			var at := Vector3(s * m.random(4.3, 5.7), 0.05, m.random(2.0, d - 1.0))
			if i % 3 == 0:
				m.urn(at, m.random(0.7, 1.2))
			else:
				m.cluster(at, m.random(0.4, 0.9), [m.CYAN, m.VIOLET, m.EMBER][i % 3], false)
	_keep.append(Rect2(-3, 0, 6, d))


func furnish() -> void:
	chest = Chest.new()
	chest.position = Vector3(0, 0.16, 6.2)
	add_child(chest)
	chest.setup(run, self, 1.15, "Open the great chest", run.is_chest_taken, run.take_chest)
	var tone: Color = Looks.PLACES[biome][1] if Looks.PLACES.has(biome) else Color(0.2, 0.9, 0.9)
	shaft(Vector3(0, h + 2.8, d - 2.2), 1.0, h + 2.7, tone, 0.9)
	device(Vector3(0, 0.13, d - 2.2), 0.9, 2.6, func() -> String: return "Rise into the light", run.leave)
