extends "res://scripts/dungeons/room.gd"
## A fight in two or three waves behind shut doors. Two kinds: "fire": the guards hardly feel a blow while the bowls are
## dark, and each wave puts some of them out; "totem": carved poles heal them until somebody breaks them.

const Foe = preload("res://scripts/dungeons/foe.gd")
const Species = preload("res://scripts/creatures/species.gd")
const COMING := 1.5 ## seconds between the light on the floor and the guard

var wave := -1 ## -1: not begun
var foes: Array[Node3D] = []
var _coming: Array[Dictionary] = []
var _next := 0.0
var _front: Gate
var _bowls: Array[Dictionary] = []
var _fires: MultiMesh
var _totems: Array[Dictionary] = []
var _mend := 0.0


static func design(rng: RandomNumberGenerator, hard: float) -> Dictionary:
	return { "w": 26.0, "d": 26.0, "h": 9.0, "exit": ["back", 0.0, 0.0], "data": { "waves": 2 + int(hard > 0.35), "twist": "fire" if rng.randf() < 0.5 else "totem", "extra": hard > 0.75 } }


func _corner(i: int) -> Vector3:
	return Vector3([-7.4, 7.4, 7.4, -7.4][i], 0, d * 0.5 + [-7.2, -7.2, 7.2, 7.2][i])


func build(m: Mason) -> void:
	var fire: bool = data["twist"] == "fire"
	m.hall(w, d, h, { "niches": ["empty", "none"] if fire else ["fire", "none"], "rise": 5.0, "path": false })
	var c := Vector3(0, 0, d * 0.5)
	m.ring(m.BRONZE, c, 5.0, 5.18, -0.1, 0.03, 0.0, TAU, 36, 0.0, 0.0, m.FLAT)
	m.ring(m.ENERGY, c, 5.18, 5.42, -0.1, 0.018, 0.0, TAU, 36, 0.0, 0.0, m.FLAT)
	m.ring(m.BRONZE, c, 5.42, 5.6, -0.1, 0.03, 0.0, TAU, 36, 0.0, 0.0, m.FLAT)
	m.ring(m.PALE, c, 0.8, 2.2, -0.1, 0.03, 0.0, TAU, 12, 0.012, 0.02, m.DOWN, m.SIGN)
	m.socket(c + Vector3.UP * 0.03, 0.8)
	for i in 4:
		var at := _corner(i)
		if fire:
			m.tier(at, 1.5, 0.0, 0.3, 8, { "inner": 0.4 })
			m.solid_disc(at, 1.45, -0.2, 0.3)
			m.brazier(at + Vector3.UP * 0.3, 1.35, 0.8, false)
		else:
			m.pillar(at, h + 0.6, 1.35, 0.0, { "faces": [0.0, PI * 0.5, PI, -PI * 0.5] })
	m.chandelier(Vector3(0, h - 0.6, d * 0.5), h + 4.8, 2.0, not fire)
	if fire:
		m.lamp(Vector3(0, 5.5, d * 0.5), m.energy, 19.0, 1.7)
	tablet_stone(m, Vector3(5.0, 0, 0.55), PI)
	_keep.append(Rect2(-9.5, 2.0, 19.0, d - 4.0))


func furnish() -> void:
	tablet(Vector3(5.0, 0, 0.55), PI, run.words("guards" if data["twist"] == "fire" else "guards_totem"))
	_front = add_gate(["front", 0.0, 0.0, spec.get("in", Mason.DOOR)])
	_front.open(true)
	if data["twist"] == "fire":
		var places: Array[Vector4] = []
		for i in 4:
			var at := _corner(i) + Vector3.UP * 1.55
			places.append(Vector4(at.x, at.y, at.z, 2.5))
			var light := OmniLight3D.new()
			light.light_color = Color(theme["fire"])
			light.omni_range = 9.0
			light.light_energy = 0.0
			light.visible = false
			light.position = at + Vector3.UP * 0.9
			add_child(light)
			_bowls.append({ "lit": false, "glow": 0.0, "light": light })
			device(_corner(i) + Vector3.UP * 0.3, 0.85, 1.6, func() -> String: return "" if solved or _bowls[i]["lit"] else "Light the bowl", ignite.bind(i))
		_fires = flame_mesh(places)
		for i in 4:
			burn(_fires, i, 0.0)
	else:
		for i in 3:
			var at := Vector3([-6.0, 6.0, 0.0][i], 0, d * 0.5 + [0.0, 0.0, 6.4][i])
			var pole := piece(func(m: Mason) -> void:
				m.box(m.DARK, Vector3(0, 0.15, 0), Vector3(1.1, 0.34, 1.1), 0.05, 0.0, m.DOWN)
				for k in 3: # three faces on top of each other
					var y := 0.32 + k * 0.82
					m.taper(m.STONE if k != 1 else m.PALE, Vector3(0, y, 0), Vector2(0.74, 0.74), Vector2(0.60 if k < 2 else 0.5, 0.60 if k < 2 else 0.5), 0.78, 0.06, m.DOWN)
					for turn in 4:
						var before := m.enter(Vector3(0, y, 0), turn * PI * 0.5)
						for s: float in [-1.0, 1.0]:
							m.gem(m.GLOW, Vector3(s * 0.16, 0.50, -0.34), 0.055, 0.12, Basis(Vector3.BACK, s * 0.6))
							m.box(m.BRONZE, Vector3(s * 0.16, 0.62, -0.345), Vector3(0.20, 0.06, 0.09), 0.01, 0.0)
						m.box(m.DARK, Vector3(0, 0.24, -0.35), Vector3(0.36, 0.09, 0.07), 0.01)
						m.leave(before)
				for s: float in [-1.0, 1.0]:
					m.pipe(m.BRONZE, PackedVector3Array([Vector3(s * 0.2, 2.6, 0), Vector3(s * 0.5, 2.9, 0), Vector3(s * 0.45, 3.35, 0)]), PackedFloat32Array([0.09, 0.06, 0.02]), 6)
				m.gem(m.GLOW, Vector3(0, 3.0, 0), 0.17, 0.5)
				, "totem", at + Vector3(0, 1.6, -1))
			pole.position = at
			pole.material_override = look.duplicate()
			add_child(pole)
			var ray := MeshInstance3D.new()
			var quad := PlaneMesh.new()
			quad.size = Vector2(2.0, 1.0)
			quad.center_offset = Vector3(0, 0, 0.5)
			ray.mesh = quad
			ray.material_override = material("deep_beam", { "color": Color(0.5, 1.0, 0.5), "wide": 0.16, "strength": 0.7 })
			ray.custom_aabb = AABB(Vector3(-1, -1, 0), Vector3(2, 2, 1))
			ray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			ray.visible = false
			add_child(ray)
			var body := device(Vector3.ZERO, 0.6, 2.7, func() -> String: return "" if solved or wave < 0 or _totems[i]["left"] <= 0 else "Strike the totem", crack.bind(i), pole)
			_totems.append({ "node": pole, "body": body, "left": 3, "ray": ray, "at": at })


func ignite(i: int) -> void:
	if _bowls[i]["lit"] or solved:
		return
	_bowls[i]["lit"] = true
	run.sound("charge", to_global(_corner(i) + Vector3.UP * 1.5), 0.0, 1.2)
	_protect()


func crack(i: int) -> void:
	var one := _totems[i]
	if wave < 0 or one["left"] <= 0:
		return
	one["left"] -= 1
	run.sound("rock_break", (one["node"] as Node3D).global_position + Vector3.UP * 1.5, 1.0, 1.3 - 0.15 * (3 - one["left"]))
	main.player.shake(0.06)
	var node: MeshInstance3D = one["node"]
	var tween := create_tween()
	if one["left"] > 0:
		tween.tween_property(node, "rotation:z", 0.06 * (1 if one["left"] == 1 else -1), 0.12)
		return
	(node.material_override as ShaderMaterial).set_shader_parameter("power", 0.0)
	tween.tween_property(node, "rotation:x", 0.35, 0.5).set_trans(Tween.TRANS_BOUNCE)
	tween.tween_property(node, "position:y", -3.6, 1.6).set_trans(Tween.TRANS_SINE)
	one["ray"].visible = false


func _lit() -> float:
	if _bowls.is_empty():
		return 1.0
	return float(_bowls.filter(func(one: Dictionary) -> bool: return one["lit"]).size()) / _bowls.size()


func _protect() -> void:
	for foe in foes:
		if is_instance_valid(foe):
			foe.show_shield(0.85 * (1.0 - _lit()))


func _begin() -> void:
	_front.shut()
	wave = 0
	_send()
	say("The doors fall shut")


## The next guards: first a light on the floor, then they are there.
func _send() -> void:
	var kinds: Array = theme["foes"][mini(wave, theme["foes"].size() - 1)].duplicate()
	if data["extra"]:
		kinds.append(kinds[0])
	for i in _bowls.size(): # the draught of their coming puts fires out
		if wave > 0 and i % 2 == wave % 2:
			_bowls[i]["lit"] = false
	for i in kinds.size():
		if not Species.get_info(kinds[i]).is_empty():
			var a := TAU * (i + 0.5) / kinds.size() + wave
			var at := Vector3(sin(a) * 5.0, 0.0, d * 0.5 + 3.5 + cos(a) * 3.4)
			var sign_ := shaft(at + Vector3.UP * 4.0, 0.9, 4.0, Color(theme["fire"]), 0.0)
			create_tween().tween_property(sign_.material_override, "shader_parameter/strength", 1.0, COMING)
			_coming.append({ "kind": kinds[i], "at": at, "left": COMING + i * 0.35, "sign": sign_ })
	run.sound("tower_use", to_global(Vector3(0, 1, d * 0.5)), 0.0, 0.7)


func step(delta: float) -> void:
	var p := player_at()
	if wave < 0 and not solved and p.z > 4.2 and p.y > -0.5:
		_begin()
	for one in _coming.duplicate():
		one["left"] -= delta
		if one["left"] <= 0.0:
			_coming.erase(one)
			var foe := Foe.add(main, self, one["kind"], to_global(one["at"] + Vector3.UP * 0.3), maxi(int(run.level) + wave - 1, 1))
			foe.r.yaw = atan2(p.x - one["at"].x, p.z - one["at"].z)
			foes.append(foe)
			main.creatures.dust.emit(to_global(one["at"] + Vector3.UP * 0.6), true)
			var sign_: MeshInstance3D = one["sign"]
			var tween := create_tween()
			tween.tween_property(sign_.material_override, "shader_parameter/strength", 0.0, 0.6)
			tween.tween_callback(sign_.queue_free)
			_protect()
	for i in _bowls.size():
		var one := _bowls[i]
		var to := 1.0 if one["lit"] else 0.0
		if one["glow"] != to:
			one["glow"] = move_toward(one["glow"], to, delta * 2.0)
			burn(_fires, i, one["glow"])
			one["light"].visible = one["glow"] > 0.02
		if one["glow"] > 0.0:
			one["light"].light_energy = float(one["glow"]) * (1.5 + 0.2 * sin(clock * 11.0 + i * 2.0))
	if wave < 0 or solved:
		return
	foes = foes.filter(func(foe: Variant) -> bool: return is_instance_valid(foe) and foe.alive() and not foe.tamed())
	for foe in foes:
		if foe.foe == null and foe.r.progress <= 0.0 and not foe.dazed():
			foe.foe = main.player
		var here := to_local(foe.global_position)
		if not holds(here, -0.2) or here.y < -1.5 or here.y > h: # thrown out of the room
			foe.global_position = to_global(Vector3(clampf(here.x, -8, 8), 0.4, clampf(here.z, 4, d - 4)))
			foe.velocity = Vector3.ZERO
	_mend -= delta
	for one in _totems:
		var ray: MeshInstance3D = one["ray"]
		var weak: Node3D = null
		for foe in foes:
			if one["left"] > 0 and foe.r.health < foe.r.most("health") and (weak == null or foe.r.health < weak.r.health):
				weak = foe
		ray.visible = weak != null
		if weak:
			weak.r.health = minf(weak.r.health + weak.r.most("health") * 0.022 * delta, weak.r.most("health"))
			load("res://scripts/dungeons/rooms/light.gd")._lay(ray, one["at"] + Vector3.UP * 3.0, to_local(weak.middle()))
	if foes.is_empty() and _coming.is_empty():
		_next += delta
		if _next > 1.2:
			_next = 0.0
			wave += 1
			if wave >= int(data["waves"]):
				for i in _bowls.size():
					_bowls[i]["lit"] = true
				_front.open()
				solve()
			else:
				_send()


## The player is gone: everything as before.
func leave() -> void:
	if solved or wave < 0:
		return
	clear()


func clear() -> void:
	for one in _coming:
		one["sign"].queue_free()
	_coming.clear()
	for foe in foes:
		if is_instance_valid(foe):
			foe.vanish()
	foes.clear()
	wave = -1
	_next = 0.0
	_front.open(true)


func settle() -> void:
	for i in _bowls.size():
		_bowls[i]["lit"] = true
	for one in _totems:
		one["left"] = 0
		one["node"].visible = false
		(one["body"] as StaticBody3D).collision_layer = 0


func clue() -> String:
	return "Light the four bowls. While they burn, the guards feel every blow" if data["twist"] == "fire" else "Three strikes bring a totem down"
