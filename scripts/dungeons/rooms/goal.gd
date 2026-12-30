extends "res://scripts/dungeons/room.gd"
## The hall with the great door. Over it is a sign for each room; when all of them shine it can be opened.

const SIGNS := { "light": 0, "weights": 1, "water": 2, "leaps": 3, "song": 4, "guards": 5 }

var _signs: Array[MeshInstance3D] = []
var _lit := {}
var _light: MeshInstance3D


func build(m: Mason) -> void:
	m.hall(w, d, h, { "doors": [["front", 0.0, 0.0], ["back", 0.0, 0.0, spec["exit"][3]]], "niches": ["crystal", "urn", "fire"], "rise": 4.4 })
	for s: float in [-1.0, 1.0]:
		m.brazier(Vector3(s * 4.4, 0, d - 2.6), 1.5, 0.75, true, 13.0)
		m.obelisk(Vector3(s * 6.6, 0, d - 4.6), 5.4, 1.2, 0.0)
		# Tall wings beside the door.
		for i in 3:
			var x := s * (3.9 + i * 0.75)
			m.taper(m.STONE if i != 1 else m.BRONZE, Vector3(x, 0, d - 0.25), Vector2(0.72, 1.0), Vector2(0.6, 0.6), 7.6 - i * 1.5, 0.05, m.DOWN | m.BACK, m.PANEL if i != 1 else m.PLAIN)
	m.eye(Vector3(0, h + 4.0, d * 0.45), 0.0, 1.1, m.energy, 0.35)
	_keep.append(Rect2(-6, 2, 12, d - 2))


func furnish() -> void:
	var kinds: Array = data["kinds"]
	var count := kinds.size()
	for i in count:
		var angle := lerpf(-0.72, 0.72, float(i) / maxf(count - 1, 1.0)) if count > 1 else 0.0
		var at := Vector3(sin(angle) * 5.0, 5.9 + cos(angle) * 3.1, d - 0.55)
		var sign_ := piece(func(m: Mason) -> void: _sign(m, SIGNS[kinds[i]]), "sign %s" % kinds[i], Vector3(0, 6, d - 3))
		sign_.position = at
		sign_.material_override = look.duplicate()
		sign_.material_override.set_shader_parameter("power", 0.03)
		add_child(sign_)
		_signs.append(sign_)
	_light = shaft(Vector3(0, 7.2, d - 1.1), 0.8, 7.0, _tone(), 0.0)
	main.building.make_usable(gate, func() -> String:
		if gate.is_open:
			return ""
		return "Open the great door" if run.all_solved() else "!%d of %d signs are dark" % [run.left(), kinds.size()], func() -> void:
			if run.all_solved():
				gate.open()
				main.player.shake(0.2)
				run.sound("rock_break", gate.global_position + Vector3.UP * 3.0, 5.0, 0.5))


func _tone() -> Color:
	return Looks.PLACES[biome][1] if Looks.PLACES.has(biome) else Color(0.2, 0.9, 0.9)


## A round stone with the sign of a kind of room, drawn with lines of light.
static func _sign(m: Mason, which: int) -> void:
	m.vault(m.DARK, Vector3(0, 0, 0.05), 0.0, 0.62, 0.3, 0.0, TAU, 12, 0.0, 0.0, m.BACK)
	m.vault(m.BRONZE, Vector3(0, 0, 0), 0.60, 0.78, 0.44, 0.0, TAU, 12, 0.0, 0.03, m.BACK)
	var line := func(points: Array) -> void:
		var row := PackedVector2Array()
		for p: Vector2 in points:
			row.append(p)
		for i in row.size() - 1:
			var way := (row[i + 1] - row[i]).normalized() * 0.03
			var side := Vector2(-way.y, way.x) * 1.4
			m.sheet(m.ENERGY, PackedVector3Array([_flat(row[i] - way - side), _flat(row[i + 1] + way - side), _flat(row[i + 1] + way + side), _flat(row[i] - way + side)]), Vector3.FORWARD)
	match which:
		0: # a beam that turns at a mirror
			line.call([Vector2(-0.42, -0.2), Vector2(0.18, -0.2), Vector2(0.18, 0.4)])
			line.call([Vector2(0.0, -0.4), Vector2(0.4, 0.0)])
		1: # a balance
			line.call([Vector2(0, 0.4), Vector2(0, -0.4)])
			line.call([Vector2(-0.4, 0.1), Vector2(0.4, 0.3)])
			line.call([Vector2(-0.4, 0.1), Vector2(-0.4, -0.2)])
			line.call([Vector2(0.4, 0.3), Vector2(0.4, 0.0)])
		2: # waves
			for y: float in [-0.22, 0.02, 0.26]:
				line.call([Vector2(-0.42, y - 0.06), Vector2(-0.21, y + 0.08), Vector2(0, y - 0.06), Vector2(0.21, y + 0.08), Vector2(0.42, y - 0.06)])
		3: # steps in the air
			for i in 3:
				line.call([Vector2(-0.42 + i * 0.3, -0.28 + i * 0.26), Vector2(-0.18 + i * 0.3, -0.28 + i * 0.26)])
		4: # a bell
			line.call([Vector2(-0.34, -0.22), Vector2(-0.18, 0.1), Vector2(0, 0.36), Vector2(0.18, 0.1), Vector2(0.34, -0.22), Vector2(-0.34, -0.22)])
			line.call([Vector2(0, -0.22), Vector2(0, -0.42)])
		_: # two blades
			line.call([Vector2(-0.34, -0.36), Vector2(0.34, 0.36)])
			line.call([Vector2(0.34, -0.36), Vector2(-0.34, 0.36)])
			line.call([Vector2(-0.38, -0.12), Vector2(-0.12, -0.38)])
			line.call([Vector2(0.38, -0.12), Vector2(0.12, -0.38)])


static func _flat(p: Vector2) -> Vector3:
	return Vector3(-p.x, p.y, -0.115)


func step(_delta: float) -> void:
	for i in _signs.size():
		if run.is_solved(i) and not _lit.has(i):
			_lit[i] = true
			var skin: ShaderMaterial = _signs[i].material_override
			var tween := create_tween()
			tween.tween_interval(0.35 * _lit.size())
			tween.tween_callback(run.sound.bind("place_crystal", _signs[i].global_position, 3.0, 0.8 + i * 0.12))
			tween.tween_method(func(value: float) -> void: skin.set_shader_parameter("power", value), 0.03, 1.0, 0.7)
	(_light.material_override as ShaderMaterial).set_shader_parameter("strength", 0.45 if run.all_solved() and not gate.is_open else 0.0)
