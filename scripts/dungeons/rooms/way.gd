extends "res://scripts/dungeons/room.gd"
## A way between two rooms: straight, a corner, or stairs. Sometimes with fire or ice from the walls, with stones that move
## from side to side, or with a wall at its side that is not whole.

const WARN := 0.75
const BLOW := 1.0
const REST := 1.5
const HARM := 12.0
const SHIFT := 1.05 ## how far a sliding stone goes to each side

var _jets: Array[Dictionary] = []
var _blocks: Array[Dictionary] = []
var _hurt := 0.0
var _wall: Gate ## in front of the secret chamber
var _knocks := 0
var secret_open := false


func build(m: Mason) -> void:
	var rise: float = data.get("rise", 0.0)
	var exit: Array = spec["exit"]
	var how := { "plain": true, "bay": 4.4, "rise": 1.7, "low": minf(rise, 0.0), "niches": ["none"], "doors": [["front", 0.0, 0.0], exit] }
	spec["much"] = 0.55
	if data.get("secret", "") != "":
		how["doors"].append([data["secret"], d * 0.5, 0.0, Vector2(2.4, 3.2)])
	if rise != 0.0:
		var from := 1.8
		var long := 6.0
		how["floors"] = [[-w * 0.5, w * 0.5, 0.0, from, 0.0], [-w * 0.5, w * 0.5, from + long, d, rise]]
		how["path"] = false
	if data.has("corner"):
		how["path"] = false
	m.hall(w, d, h + maxf(rise, 0.0), how)
	if rise > 0.0:
		m.stairs(Vector3(0, 0, 1.8), 0.0, w - 0.85, 12, 0.5, 0.2)
	elif rise < 0.0:
		m.stairs(Vector3(0, rise, 7.8), PI, w - 0.85, 12, 0.5, 0.2)
	var s := 1.0 if int(spec["seed"]) % 2 == 0 else -1.0
	if data.has("trap"):
		_keep.append(Rect2(-w * 0.5, 0, w, d))
		for x: float in [-1.0, 1.0]:
			for z: float in [1.0, d - 1.0]:
				_sconce(m, Vector3(x * w * 0.5, 2.3, z), -x)
		if data["trap"] == "jets":
			for i in 3:
				_mouth(m, Vector3(w * 0.5 if i % 2 == 0 else -w * 0.5, 1.0, _jet_z(i)), -1.0 if i % 2 == 0 else 1.0)
		else:
			for i in 3: # the rails of the stones
				var z := _jet_z(i)
				m.box(m.BRONZE, Vector3(0, 0.0, z - 0.45), Vector3(w, 0.05, 0.12), 0.01, 0.0, m.DOWN)
				m.box(m.BRONZE, Vector3(0, 0.0, z + 0.45), Vector3(w, 0.05, 0.12), 0.01, 0.0, m.DOWN)
	elif data.has("corner"):
		m.chandelier(Vector3(0, h - 0.5, d * 0.5), h + 1.7, 0.7)
	elif data.has("secret"):
		_sconce(m, Vector3((w * 0.5) * (1.0 if data["secret"] == "left" else -1.0), 2.3, d * 0.5), -1.0 if data["secret"] == "left" else 1.0)
	else:
		_sconce(m, Vector3(s * w * 0.5, 2.3 + maxf(rise, 0.0) * 0.5, d * 0.5), -s)
		if d > 8.0:
			_sconce(m, Vector3(-s * w * 0.5, 2.3 + (rise if rise > 0.0 else 0.0), d - 1.2), s)


## A small bowl of fire on an arm.
func _sconce(m: Mason, at: Vector3, out: float) -> void:
	var before := m.enter(at, PI * 0.5 * -out)
	m.box(m.BRONZE, Vector3(0, 0, 0.0), Vector3(0.36, 0.62, 0.14), 0.03, 0.0, m.BACK)
	m.pipe(m.BRONZE, PackedVector3Array([Vector3(0, -0.12, 0), Vector3(0, -0.2, -0.3), Vector3(0, 0.02, -0.46)]), PackedFloat32Array([0.05, 0.045, 0.04]), 6)
	m.bowl(Vector3(0, 0.0, -0.5), 0.23, 0.26, true, 8.0)
	m.leave(before)


func _jet_z(i: int) -> float:
	return 3.4 + i * 3.2


## A face of bronze in the wall, with an open mouth.
func _mouth(m: Mason, at: Vector3, out: float) -> void:
	var before := m.enter(at, PI * 0.5 * -out)
	m.box(m.DARK, Vector3(0, 0.1, -0.05), Vector3(1.3, 1.6, 0.4), 0.06, 0.0, m.BACK)
	m.vault(m.BRONZE, Vector3(0, 0, -0.27), 0.28, 0.48, 0.2, 0.0, TAU, 10, 0.0, 0.03, m.BACK)
	m.vault(m.DARK, Vector3(0, 0, -0.22), 0.0, 0.3, 0.1, 0.0, TAU, 10, 0.0, 0.0, m.BACK)
	for s: float in [-1.0, 1.0]:
		m.gem(m.EMBER if theme["jet"] == "fire" else m.CYAN, Vector3(s * 0.36, 0.62, -0.28), 0.08, 0.2, Basis(Vector3.BACK, s * 0.8))
		m.box(m.BRONZE, Vector3(s * 0.36, 0.78, -0.27), Vector3(0.42, 0.09, 0.14), 0.02, 0.0, m.BACK)
	m.box(m.BRONZE, Vector3(0, -0.76, -0.26), Vector3(1.0, 0.12, 0.12), 0.02, 0.0, m.BACK)
	m.leave(before)


func furnish() -> void:
	var trap: String = data.get("trap", "")
	if trap == "jets":
		var ice: bool = theme["jet"] == "ice"
		for i in 3:
			var out := -1.0 if i % 2 == 0 else 1.0
			var from := Vector3(-out * (w * 0.5 - 0.3), 1.0, _jet_z(i))
			var pivot := Node3D.new()
			pivot.transform = Transform3D(Basis(Vector3.UP, 0.0 if out > 0.0 else PI), from)
			add_child(pivot)
			for k in 2: # two crossed curtains that lie on their side
				var sheet := fall(Vector3(0, 0, 0), Vector3(0, -(w - 0.7), 0), 1.0, "lava")
				remove_child(sheet)
				pivot.add_child(sheet)
				sheet.basis = Basis(Vector3.BACK, PI * 0.5) * Basis(Vector3.UP, k * PI * 0.5)
				var skin: ShaderMaterial = sheet.material_override
				skin.set_shader_parameter("color", Color(0.62, 0.90, 1.0) if ice else Color(1.0, 0.45, 0.10))
				skin.set_shader_parameter("glow", 1.1 if ice else 2.0)
				skin.set_shader_parameter("speed", 7.0)
			pivot.visible = false
			var light := MeshInstance3D.new() # the warning: a glow in the mouth
			var ball := SphereMesh.new()
			ball.radius = 0.26
			ball.height = 0.52
			ball.radial_segments = 12
			ball.rings = 6
			light.mesh = ball
			var glow := ShaderMaterial.new()
			glow.shader = load("res://shaders/effects/fx_orb.gdshader")
			light.material_override = glow
			light.position = from + Vector3(out * -0.02, 0, 0)
			light.scale = Vector3.ZERO
			add_child(light)
			_jets.append({ "pivot": pivot, "glow": light, "z": _jet_z(i), "phase": i * 1.15, "on": false, "hit": false })
	elif trap == "blocks":
		for i in 3:
			var body := AnimatableBody3D.new()
			body.sync_to_physics = false
			body.set_meta(DEVICE, true)
			var shape := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(2.4, 2.7, 1.3)
			shape.shape = box
			shape.position.y = 1.35
			body.add_child(shape)
			body.add_child(piece(func(m: Mason) -> void:
				m.box(m.DARK, Vector3(0, 0.3, 0), Vector3(2.4, 0.6, 1.3), 0.06, 0.0, m.DOWN)
				m.box(m.STONE, Vector3(0, 1.5, 0), Vector3(2.3, 1.76, 1.2), 0.07, 0.0, 0, m.SIGN)
				m.box(m.BRONZE, Vector3(0, 0.62, 0), Vector3(2.44, 0.12, 1.34), 0.03)
				m.box(m.BRONZE, Vector3(0, 2.38, 0), Vector3(2.44, 0.12, 1.34), 0.03)
				m.box(m.DARK, Vector3(0, 2.57, 0), Vector3(2.4, 0.26, 1.3), 0.05, 0.0, 0, m.ANGLES)
				for z: float in [-1.0, 1.0]:
					m.diamond(Vector3(0, 1.5, z * 0.63), 0.36, z)
				, "block", Vector3(0, 1.5, d * 0.5)))
			var side := 1.0 if i % 2 == 0 else -1.0
			body.position = Vector3(side * SHIFT, 0.02, _jet_z(i))
			add_child(body)
			_blocks.append({ "body": body, "z": _jet_z(i), "side": side, "phase": i * 0.6, "heard": false })
	if data.get("secret", "") != "":
		_hidden_wall()


## The wall in front of the secret chamber. sign 0: it is cracked and gives way after three blows; 1: a loose stone in the
## wall beside it opens it.
func _hidden_wall() -> void:
	var side: String = data["secret"]
	var size := Vector2(2.4, 3.2)
	_wall = Gate.new()
	_wall.transform = door_place([side, d * 0.5, 0.0])
	add_child(_wall)
	_wall.setup(run, self, size, false)
	var cracked := int(data.get("sign", 0)) == 0
	_wall.get_child(0).queue_free() # its stone looks like the wall
	var stone := piece(func(m: Mason) -> void:
		var y := 0.0
		for i in 3:
			var x := -1.2
			while x < 1.19:
				var to := minf(x + m.random(0.7, 1.3), 1.2)
				if 1.2 - to < 0.4:
					to = 1.2
				var off := m.random(-0.05, 0.05) + (m.random(-0.10, 0.10) if cracked else 0.0)
				m.box(m.STONE if m.random(0, 1) < 0.8 else m.DARK, Vector3((x + to) * 0.5, y + 0.53, off), Vector3(to - x - (0.05 if cracked else 0.014), 1.06 - (0.05 if cracked else 0.012), 0.6), 0.04, m.random(-0.03, 0.03) if cracked else 0.0)
				x = to
			y += 1.067
		if cracked: # a little light comes through
			for i in 7:
				var at := Vector3(m.random(-1.0, 1.0), m.random(0.3, 2.9), -0.31)
				m.sheet(m.ENERGY, PackedVector3Array([at, at + Vector3(m.random(-0.4, 0.4), m.random(0.15, 0.5), 0), at + Vector3(0.05, 0.06, 0), at + Vector3(0.03, 0, 0)]), Vector3.FORWARD)
		, "", Vector3(0, 1.5, d * 0.5))
	_wall.add_child(stone)
	_wall.move_child(stone, 0)
	if cracked:
		main.building.make_usable(_wall, func() -> String: return "" if secret_open else "Strike the cracked wall", func() -> void:
			_knocks += 1
			run.sound("rock_break", _wall.global_position + Vector3.UP * 1.5, 2.0, 1.1 - _knocks * 0.12)
			main.player.shake(0.08)
			if _knocks >= 3:
				open_secret())
	else:
		var s := 1.0 if side == "right" else -1.0
		var at := Vector3(s * (w * 0.5 - 0.02), 1.35, d * 0.5 - 2.3)
		var knob := piece(func(m: Mason) -> void:
			m.box(m.PALE, Vector3(0, 0, 0), Vector3(0.62, 0.5, 0.3), 0.05)
			m.diamond(Vector3(0, 0, -0.17), 0.13)
			, "knob", at)
		knob.transform = Transform3D(Basis(Vector3.UP, PI * 0.5 * s), at)
		add_child(knob)
		device(Vector3(0, -0.3, 0), 0.34, 0.6, func() -> String: return "" if secret_open else "Push the loose stone", func() -> void:
			var tween := create_tween()
			tween.tween_property(knob, "position", at + Vector3(s * 0.14, 0, 0), 0.3)
			open_secret(), knob)


func open_secret(at_once := false) -> void:
	if secret_open:
		return
	secret_open = true
	_wall.open(at_once)
	run.secret_found(self, at_once)


## The time within a round of a trap, 0 .. WARN + BLOW + REST.
static func beat(time: float, phase: float) -> float:
	return fposmod(time + phase, WARN + BLOW + REST)


func step(delta: float) -> void:
	_hurt -= delta
	var p := player_at()
	for one in _jets:
		var t := beat(clock, one["phase"])
		var on := t > WARN and t < WARN + BLOW
		(one["glow"] as Node3D).scale = Vector3.ONE * (smoothstep(0.0, WARN, t) if t < WARN else (1.0 if on else 0.0))
		var pivot: Node3D = one["pivot"]
		pivot.visible = on
		if on:
			var grown := smoothstep(WARN, WARN + 0.14, t) * smoothstep(WARN + BLOW, WARN + BLOW - 0.18, t)
			pivot.scale = Vector3(maxf(grown, 0.05), 0.7 + 0.3 * grown, 0.7 + 0.3 * grown)
			if not one["on"]:
				run.sound("melt" if theme["jet"] == "fire" else "crystal_break", to_global(Vector3(0, 1, one["z"])), 1.0, 1.3)
			if _hurt <= 0.0 and grown > 0.6 and absf(p.z - float(one["z"])) < 0.72 and p.y < 1.9:
				_hurt = 0.9
				main.player.take_damage(HARM, to_global(Vector3(p.x, 0.5, one["z"] + 0.4 * signf(float(one["z"]) - p.z))))
		one["on"] = on
	for one in _blocks:
		var body: AnimatableBody3D = one["body"]
		var t := fposmod(clock + float(one["phase"]), 6.4)
		# It rests, trembles, and then goes to the other side in one second.
		var x := 0.0
		if t < 2.2:
			x = 1.0
		elif t < 3.2:
			x = lerpf(1.0, -1.0, smoothstep(2.2, 3.2, t))
		elif t < 5.4:
			x = -1.0
		else:
			x = lerpf(-1.0, 1.0, smoothstep(5.4, 6.4, t))
		var tremble := 0.02 * sin(clock * 70.0) if t > 1.5 and t < 2.2 or t > 4.7 and t < 5.4 else 0.0
		var before := body.position.x
		body.position.x = float(one["side"]) * x * SHIFT + tremble
		var moving := absf(body.position.x - before) > 0.004 and tremble == 0.0
		if moving and not one["heard"]:
			run.sound("remove_stone", to_global(Vector3(0, 1, one["z"])), 0.0, 0.8)
		one["heard"] = moving
		var gap := p - body.position
		if moving and absf(gap.z) < 1.02 and absf(gap.x) < 1.62 and gap.x * (body.position.x - before) > 0.0 and p.y < 2.6:
			# In its way: it shoves one out of its lane before it could squeeze anybody.
			main.player.nudge(global_basis * Vector3(0, 0, (1.0 if gap.z > 0.0 else -1.0) * 0.16))
			if _hurt <= 0.0 and w * 0.5 - absf(p.x) < 0.75:
				_hurt = 1.0
				main.player.take_damage(HARM, to_global(Vector3(body.position.x, 0.5, p.z)))


func bottom() -> float:
	return minf(data.get("rise", 0.0), 0.0) - 1.0


func start() -> Vector3:
	return Vector3(0, 0.1, 0.8)
