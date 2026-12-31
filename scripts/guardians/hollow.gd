extends "res://scripts/guardians/encounter.gd"
## The Counter. It shows an order by beams to its five relays, one more with every round, and wants
## the relays woken in the same order. Meanwhile its light sweeps over the floor: walk with it or
## jump. Each round breaks a layer of its shield.

const ARM := 0.28 ## half the width of an arm of light: narrow enough to jump over where one stands

var relays: Array[Dictionary] = [] ## at, body, gem, pips, number
var order: Array[int] = [] ## of this round
var done := 0 ## how many were woken
var showing := false
var round_ := 0
var _show_at := 0.0
var _counted := 0
var _rest := 0.0
var _angle := 0.0
var _way := 1.0
var _arms: Array[Dictionary] = []
var _walls: Array[MeshInstance3D] = []
var _warm := 0.0
var _again := 0.0
var _shield: MeshInstance3D
var _shield_look := ShaderMaterial.new()
var _flare := 0.0


func prepare() -> void:
	for i in 5:
		var angle := -PI * 0.5 + PI / 5.0 + TAU * i / 5.0
		var at := Vector2(cos(angle), sin(angle)) * radius * 0.82
		var relay := { "at": at, "number": 0, "flash": 0.0 }
		relay["body"] = device(at, 0.5, 2.3, _text.bind(i), _use.bind(i))
		var pylon := add_mesh(Ruin.pylon(true), relay["body"])
		pylon.scale = Vector3.ONE * 1.12
		pylon.set_surface_override_material(0, ruin_stone())
		var light := MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radius = 0.5
		ball.height = 1.0
		ball.radial_segments = 14
		ball.rings = 7
		light.mesh = ball
		var look := ShaderMaterial.new()
		look.shader = load("res://shaders/effects/fx_orb.gdshader")
		look.set_shader_parameter("color", Color(0.45, 1.0, 0.95))
		light.material_override = look
		light.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		light.position.y = 2.32
		light.visible = false
		relay["body"].add_child(light)
		relay["light"] = light
		var pips := MultiMesh.new() # one small crystal for every count
		pips.transform_format = MultiMesh.TRANSFORM_3D
		pips.mesh = Ruin.gem(0.26, 0.085, Color(1.0, 0.85, 0.45))
		pips.instance_count = 5
		pips.visible_instance_count = 0
		var many := MultiMeshInstance3D.new()
		many.multimesh = pips
		many.position.y = 3.25
		many.custom_aabb = AABB(Vector3(-1.5, -0.5, -1.5), Vector3(3, 1, 3))
		many.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		relay["body"].add_child(many)
		relay["pips"] = pips
		relay["holder"] = many
		relays.append(relay)
	_shield = MeshInstance3D.new()
	var shell := SphereMesh.new()
	shell.radius = 1.0
	shell.height = 2.0
	shell.radial_segments = 40
	shell.rings = 20
	_shield.mesh = shell
	_shield_look.shader = load("res://shaders/guardians/guardian_shield.gdshader")
	_shield.material_override = _shield_look
	_shield.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shield.visible = false
	add_child(_shield)
	for i in 2: # the light that sweeps: a low wall
		var wall := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(1, 1)
		wall.mesh = quad
		var look := ShaderMaterial.new()
		look.shader = load("res://shaders/effects/fx_beam.gdshader")
		look.set_shader_parameter("color", Color(0.80, 0.45, 1.0))
		wall.material_override = look
		wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wall.visible = false
		add_child(wall)
		_walls.append(wall)


func begin() -> void:
	say("begin")
	_shield.visible = true
	_begin_round()


func _begin_round() -> void:
	var length := int((info["lengths_gentle"] if gentle else info["lengths"])[round_])
	order.clear()
	while order.size() < length:
		var pick := randi() % 5
		if order.is_empty() or pick != order[-1]:
			if order.count(pick) == 0:
				order.append(pick)
	_way = 1.0 if round_ % 2 == 0 else -1.0
	_show()


func _show() -> void:
	showing = true
	done = 0
	_counted = 0
	_show_at = 1.0
	_again = info["again"]
	for relay in relays:
		_number(relay, 0)
		relay["light"].visible = false


func _number(relay: Dictionary, count: int) -> void:
	relay["number"] = count
	var pips: MultiMesh = relay["pips"]
	pips.visible_instance_count = count
	for i in count:
		pips.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3((i - (count - 1) * 0.5) * 0.34, 0, 0)))


func _text(which: int) -> String:
	if step != "play" or _rest > 0.0 or relays[which]["light"].visible and not showing:
		return ""
	return "!It is still counting. Watch the order." if showing else "Wake the relay"


func _use(which: int) -> void:
	if step != "play" or showing or _rest > 0.0 or relays[which]["light"].visible:
		return
	main.player.play_action("place")
	if which != order[done]:
		say("wrong", true)
		marks.wave(spot, 5.0, radius * 1.4, Color(0.85, 0.40, 1.0), info["wrong_damage"])
		pose.strike = 1.0
		_show()
		return
	done += 1
	var relay := relays[which]
	relay["light"].visible = true
	_number(relay, done)
	puff("crystal", relay["at"], 2.2)
	bolt(lift(relay["at"], 2.3), lift(spot, 3.4), Color(0.45, 1.0, 0.95), true)
	calm = (round_ + float(done) / order.size()) / 3.0 * 0.995
	if done == order.size():
		_layer()


func _layer() -> void:
	round_ += 1
	_flare = 1.0
	_rest = 3.0
	_warm = 0.0
	main.player.shake(0.3)
	for i in 3:
		puff("crystal", spot + Vector2.from_angle(TAU * i / 3.0) * 1.8, 2.0)
	if round_ >= 3:
		calm = 1.0
	else:
		say("layer", true)


func play(delta: float) -> void:
	title("remember the order" if showing else "wake the relays in that order")
	pose.strike = move_toward(pose.strike, 0.0, delta * 1.5)
	pose.stagger = move_toward(pose.stagger, 1.0 if _rest > 0.6 else 0.0, delta * 2.5)
	spot = spot.move_toward(Vector2.ZERO, delta * 1.6)
	high = lerpf(high, 0.25, delta)
	turn_to(relays[order[_counted - 1]]["at"] if showing and _counted > 0 else here(), 2.6, delta)
	if _rest > 0.0:
		_rest -= delta
		if _rest <= 0.0:
			_begin_round()
	elif showing:
		_count(delta)
	else:
		_again -= delta
		if _again <= 0.0 and done == 0:
			_show()
	pose.extra["count"] = move_toward(pose.more("count"), _counted if showing else done, delta * 4.0)
	_sweep(delta)


func _count(delta: float) -> void:
	_show_at -= delta
	pose.wind = move_toward(pose.wind, 0.6 if _counted < order.size() else 0.0, delta * 2.0)
	if _show_at > 0.0:
		return
	_show_at = float(info["count_seconds"]) * (1.35 if gentle else 1.0)
	if _counted < order.size():
		var relay := relays[order[_counted]]
		_counted += 1
		_number(relay, _counted)
		relay["flash"] = 1.0
		relay["light"].visible = true
		bolt(lift(spot, 3.9), lift(relay["at"], 2.3), Color(1.0, 0.85, 0.45), true)
		puff("glints", relay["at"], 2.4)
		return
	showing = false
	var keep := gentle or helpers("crystal") > 0 # then the numbers stay
	if keep:
		say("numbers")
	for relay in relays:
		relay["light"].visible = false
		if not keep:
			_number(relay, 0)


## Two arms of light that turn around the guardian.
func _sweep(delta: float) -> void:
	_warm = move_toward(_warm, 1.0 if _rest <= 0.0 else 0.0, delta / float(info["warning"]))
	if _warm <= 0.0:
		_clear_arms()
		return
	if _arms.is_empty():
		for i in 2:
			var arm := marks.strip(Vector2.ZERO, Vector2.RIGHT, ARM, 1.0, Color(0.85, 0.45, 1.0))
			arm["stays"] = true
			_arms.append(arm)
		_angle = here().angle() + PI * 0.5
	var speed: float = (float(info["sweep"]) + 0.06 * round_) * (0.75 if gentle else 1.0) * (0.45 if showing else 1.0)
	if _warm >= 1.0:
		_angle += speed * _way * delta
	for i in 2:
		var way := Vector2.from_angle(_angle + PI * i)
		_arms[i]["from"] = spot + way * 1.3
		_arms[i]["to"] = spot + way * (radius + 0.6)
		_arms[i]["strength"] = 0.35 + 0.65 * _warm * (0.5 + 0.5 * float(_warm >= 1.0))
		var wall := _walls[i]
		wall.visible = _warm >= 1.0
		var length := radius - 0.7
		wall.position = lift(spot + way * (1.3 + length * 0.5), 0.32)
		wall.basis = Basis(Vector3.UP, -(_angle + PI * i)).scaled_local(Vector3(length, 0.62, 1))
		if _warm >= 1.0 and here().length() > 1.0 and beside(here(), _arms[i]["from"], _arms[i]["to"]) < ARM + 0.08 and above() < 0.4:
			hurt(info["sweep_damage"], here() - way.orthogonal() * _way)
			if _arms.is_empty(): # that was the last blow, all is put away
				return


func _clear_arms() -> void:
	for arm in _arms:
		marks.forget(arm)
	_arms.clear()
	for wall in _walls:
		wall.visible = false


func pose_more(delta: float) -> void:
	_flare = move_toward(_flare, 0.0, delta * 1.2)
	var layers := 3 - round_ + _flare
	_shield.visible = step == "play" and layers > 0.05 or step == "peace" and _flare > 0.0
	if _shield.visible:
		_shield.position = lift(spot, 2.75 + high)
		_shield.scale = Vector3(1.0, 1.25, 1.0) * (1.75 + 0.18 * layers + _flare * 0.5)
		_shield_look.set_shader_parameter("strength", clampf(0.35 + layers * 0.25, 0.0, 1.0) * smoothstep(0.0, 1.0, time if round_ == 0 else 1.0))
		_shield_look.set_shader_parameter("hit", _flare)
	var camera := get_viewport().get_camera_3d()
	for relay in relays:
		relay["flash"] = move_toward(relay["flash"], 0.0, delta)
		relay["light"].scale = Vector3.ONE * (0.9 + 0.12 * sin(time * 4.0) + relay["flash"] * 0.8)
		if relay["number"] > 0 and camera:
			var way: Vector3 = to_local(camera.global_position) - relay["body"].position
			relay["holder"].rotation.y = atan2(way.x, way.z)


func end() -> void:
	_clear_arms()
	showing = false
	for relay in relays:
		_number(relay, 0)


func peace(delta: float) -> void:
	super(delta)
	pose.extra["count"] = 5.0
	for relay in relays:
		relay["light"].visible = true
