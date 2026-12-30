extends "res://scripts/dungeons/room.gd"
## A small chamber behind a wall that is not whole, with a chest.

const Chest = preload("res://scripts/dungeons/chest.gd")

var chest: Chest


func build(m: Mason) -> void:
	m.hall(w, d, h, { "doors": [["front", 0.0, 0.0, Vector2(2.4, 3.2)]], "niches": ["crystal", "urn"], "bay": 3.6, "path": false, "rise": 1.9 })
	m.dais(Vector3(0, 0, d - 2.5), 1.7)
	for s: float in [-1.0, 1.0]:
		m.urn(Vector3(s * 2.2, 0, d - 0.9), 1.1)
		m.cluster(Vector3(s * 2.9, 0, 1.2), 0.9, m.VIOLET)
	_keep.append(Rect2(-1.6, 0, 3.2, d - 0.8))


func furnish() -> void:
	chest = Chest.new()
	chest.position = Vector3(0, 0.02, d - 2.4)
	add_child(chest)
	chest.setup(run, self, 0.8, "Open the chest", func() -> bool: return run.is_taken(self), func() -> void: run.take_secret(self))
