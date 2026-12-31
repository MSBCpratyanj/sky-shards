extends Node3D
## Body of a creature: the skinned meshes from assets/creatures, its saddle, and its movement.
## Nothing here is recorded: every pose is worked out from what the creature does (the variables
## below), so all of it blends. Feet are placed with IK. Chains of bones are found by their names,
## see tools/creatures/README.md. All bones rest with the axes of the model: -z ahead, y up.

const Charm = preload("res://scripts/creatures/charm.gd")

const FOLDER := "res://assets/creatures/"
const STRIKE := 0.4 ## the moment of an attack at which it hits, as part of its length
const DETAIL := 0.5 ## how soon simpler versions of the meshes are used; at 0.5 they are off by two pixels at most
const LAYERS := ["saddle", "reinforced", "advanced", "armor", "bags", "decor"]
const WALK := { "four": [0.0, 0.5, 0.75, 0.25], "six": [0.0, 0.5, 0.5, 0.0, 0.0, 0.5], "eight": [0.0, 0.5, 0.55, 0.05, 0.1, 0.6, 0.65, 0.15], "two": [0.0, 0.5], "hop": [0.12, 0.16, 0.0, 0.04] }
const RUN := { "four": [0.0, 0.14, 0.52, 0.64], "six": [0.0, 0.5, 0.42, 0.92, 0.84, 0.34] }

# What it does -----------------------------------------------------------------

var speed := Vector3.ZERO ## m/s, in the axes of the model
var turning := 0.0 ## rad/s, + = to the left
var ridden := false
var flight := 0.0 ## 0 on the ground, 1 in the air
var glide := 0.0 ## 1 = wings held still
var buried := 0.0
var climb := 0.0 ## 1 = on a wall
var kneel := 0.0 ## lets somebody get on
var sleep := 0.0
var eat := 0.0
var alert := 0.0
var joy := 0.0
var dazed := 0.0
var glow := 1.0
var look := Vector2.ZERO ## where the head turns: yaw, pitch
var tilt := Vector2.ZERO ## pitch and roll with the ground or in a curve
var growth := 1.0
var dying := 0.0 ## 0 = stands, 1 = lies there
var falling := 0.0 ## 1 = drops out of the air, limp
var fall_side := 1.0 ## 1 = falls to its left side, -1 = to the right

var info: Dictionary
var skeleton: Skeleton3D
var seat := Vector3(0, 1.5, 0) ## at rest, unscaled
var id := ""

static var calm_step := 1.0 / 25.0 ## seconds between two poses of one that only breathes or is some way off
static var _scenes := {}
static var _skins: Array[Shader] = [] # the usual one, and the one that can leave out pixels
static var _saddle_materials := {}

var _bones := {} # name -> index
var _parent := PackedInt32Array()
var _rest := PackedVector3Array()
var _q: Array[Quaternion] = []
var _offset := PackedVector3Array()
var _g: Array[Transform3D] = []
var _legs: Array[Dictionary] = []
var _necks := PackedInt32Array()
var _tails: Array[PackedInt32Array] = []
var _soft: Array[Dictionary] = [] # chains that sway: { bones, stiff, phase }
var _tents: Array[PackedInt32Array] = []
var _petals := PackedInt32Array()
var _arms: Array[PackedInt32Array] = []
var _wings: Array[Dictionary] = [] # { bones, side, second }
var _parts := {} # layer -> MeshInstance3D
var _body_meshes: Array[MeshInstance3D] = []
var _materials: Array[ShaderMaterial] = []
var _leg_length := 0.8
var _hip := 0.8
var _gait := "four"
var _phase := 0.0
var _time := 0.0
var _moving := 0.0
var _run := 0.0
var _coil := 0.0 # a serpent that hangs still: 1 = the S of the drawing
var _drawn := 0.0 # 1 = calm and without a rider: it holds itself as in the drawing of the field guide
var _flap := 0.0
var _move := ""
var _move_time := 0.0
var _move_length := 0.6
var _flinch := 0.0
var _flash := 0.0
var _lag := Vector3.ZERO
var _lag_speed := Vector3.ZERO
var _last_speed := Vector3.ZERO
var _blink := 2.0
var _saddle_key := ""
var _fading := 0.0
var _waiting := 0
var _since := randf() * calm_step # seconds since the last pose; by chance, so that not all of them move in the same frame
var _upper := PackedInt32Array() # the bones that the legs hang on, those before them first
var _positions := PackedByteArray() # bones that are not at their place of rest
var _grown: MeshInstance3D # what only a grown up one has
var _bare: MeshInstance3D # what makes room for a saddle: the crystal in the middle of a shell, a bedroll
var _shown := Vector4.ZERO # flash and glow that the materials have now
var _fades := false
var _charm: MeshInstance3D # sign of its mastery
var _charm_lift := 0.0 # what grows higher than its head: spikes, tails
var _rank := 0


func setup(species: Dictionary) -> void:
	info = species
	id = species["id"]
	_gait = species["gait"]
	var scene := _scene(id)
	if scene == null:
		push_error("Creatures: no model for " + id)
		return
	var body: Node = scene.instantiate()
	skeleton = body.find_children("*", "Skeleton3D", true, false)[0]
	skeleton.get_parent().remove_child(skeleton)
	skeleton.owner = null
	add_child(skeleton)
	body.free()
	for mesh: MeshInstance3D in skeleton.find_children("*", "MeshInstance3D", false, false):
		mesh.owner = null
		var material := _material(id, mesh.name.to_lower().begins_with("membrane"))
		if mesh.name.to_lower().begins_with("membrane_clear"): # glass: what lies inside is seen well
			material.set_shader_parameter("solid", 0.36)
		mesh.material_override = material
		mesh.lod_bias = DETAIL
		if mesh.name.to_lower().begins_with("membrane"):
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_materials.append(material)
		_body_meshes.append(mesh)
		if mesh.name == "Grown":
			_grown = mesh
		elif mesh.name == "Bare":
			_bare = mesh
	_find_bones()
	_time = randf() * 50.0


## Where the files of a creature begin: each has a folder of its own, and its saddle lies there too.
static func place(file: String) -> String:
	return FOLDER + file.trim_suffix("_saddle") + "/" + file


static func _scene(file: String) -> PackedScene:
	if not _scenes.has(file):
		var path := place(file) + ".glb"
		_scenes[file] = load(path) if ResourceLoader.exists(path) else null
	return _scenes[file]


static func _material(file: String, membrane := false) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/creatures/creature_membrane.gdshader") if membrane else skin(false)
	for map: String in ["albedo", "normal", "orm"]:
		material.set_shader_parameter(map + "_map", load("%s_%s.png" % [place(file), map]))
	return material


## The skin that can fade cannot be drawn into depth and shadows the short way, so it is only used while something fades.
static func skin(fades: bool) -> Shader:
	if _skins.is_empty():
		_skins = [load("res://shaders/creatures/creature.gdshader"), load("res://shaders/creatures/creature_fading.gdshader")]
	return _skins[int(fades)]


func _let_fade(yes: bool) -> void:
	if yes == _fades:
		return
	_fades = yes
	for material in _materials:
		if material.shader in _skins:
			material.shader = skin(yes)


## Colours of this individual: hue 0..1 turns around, saturation, brightness.
func set_look(hue: float, saturation: float, brightness: float) -> void:
	var c := cos(hue * TAU)
	var s := sin(hue * TAU)
	# Turns colours around the grey axis, keeping their brightness.
	var turn := Basis(Vector3(0.299 + 0.701 * c + 0.168 * s, 0.299 - 0.299 * c - 0.328 * s, 0.299 - 0.3 * c + 1.25 * s),
			Vector3(0.587 - 0.587 * c + 0.330 * s, 0.587 + 0.413 * c + 0.035 * s, 0.587 - 0.588 * c - 1.05 * s),
			Vector3(0.114 - 0.114 * c - 0.497 * s, 0.114 - 0.114 * c + 0.292 * s, 0.114 + 0.886 * c - 0.203 * s))
	var grey := Vector3(0.299, 0.587, 0.114) * (1.0 - saturation)
	var fade := Basis(Vector3.ONE * grey.x + Vector3.RIGHT * saturation, Vector3.ONE * grey.y + Vector3.UP * saturation, Vector3.ONE * grey.z + Vector3.BACK * saturation)
	var all := (turn * fade).scaled(Vector3.ONE * brightness)
	for material in _materials:
		material.set_shader_parameter("tint", all)


## Rare ones shine at night, along their edges most of all. Black = no light.
func set_aura(color: Color) -> void:
	for material in _materials:
		material.set_shader_parameter("aura", color)


## Shows a saddle { tier } or none, and what else is worn. The meshes are only loaded when needed.
func dress(saddle: Dictionary, worn: Dictionary) -> void:
	var key := "%s %s" % [saddle.get("tier", -1), worn]
	if key == _saddle_key:
		return
	_saddle_key = key
	var any := not saddle.is_empty() or worn.values().has(true)
	if any and _parts.is_empty():
		var scene := _scene(id + "_saddle")
		if scene:
			if not _saddle_materials.has(id):
				_saddle_materials[id] = _material(id + "_saddle")
			var gear: Node = scene.instantiate()
			for mesh: MeshInstance3D in gear.find_children("*", "MeshInstance3D", true, false):
				mesh.get_parent().remove_child(mesh)
				mesh.owner = null
				skeleton.add_child(mesh)
				mesh.skeleton = NodePath("..")
				mesh.material_override = _saddle_materials[id]
				if mesh.name.to_lower() != "saddle": # the rest is too small to cast a shadow of its own
					mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				_parts[mesh.name.to_lower()] = mesh
			gear.free()
	var tier := int(saddle.get("tier", -1))
	if _bare:
		_bare.visible = tier < 0
	for layer: String in _parts:
		_parts[layer].visible = { "saddle": tier >= 0, "reinforced": tier >= 1, "advanced": tier >= 2 }.get(layer, worn.get(layer, false))


## Floats over its head from the first rank on. One node, a shared mesh, no values of its own.
func set_rank(rank: int) -> void:
	if rank == _rank:
		return
	_rank = rank
	if _charm == null:
		_charm = MeshInstance3D.new()
		_charm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_charm.visibility_range_end = 35.0
		add_child(_charm)
		if _bones.has("top"):
			var head := (skeleton.transform * skeleton.get_bone_global_rest(_bones["top"])).origin.y
			for mesh in _body_meshes:
				_charm_lift = clampf((skeleton.transform * mesh.get_aabb()).end.y - head, _charm_lift, 0.35)
	_charm.visible = rank > 0
	if rank > 0:
		_charm.mesh = Charm.mesh(rank)


func _pose_charm() -> void:
	var top_bone: Vector3 = skeleton.transform * skeleton.get_bone_global_pose(_bones["top"]).origin if _bones.has("top") else Vector3.UP * float(info["size"][1])
	var size := clampf(float(info["size"][1]) * 0.55, 0.6, 1.5)
	_charm.position = top_bone + Vector3.UP * (_charm_lift + 0.30 * size + 0.03 * sin(_time * 1.8))
	_charm.rotation.y = _time * 0.7
	_charm.scale = Vector3.ONE * size


## How much room its body takes at rest, unscaled, with its feet at 0.
func bounds() -> AABB:
	var box := AABB()
	for i in _body_meshes.size():
		var part := skeleton.transform * _body_meshes[i].get_aabb()
		box = part if i == 0 else box.merge(part)
	return box


func shows(layer: String) -> bool:
	return _parts.has(layer) and _parts[layer].visible


func _find_bones() -> void:
	var count := skeleton.get_bone_count()
	for i in count:
		_bones[String(skeleton.get_bone_name(i))] = i
		_parent.append(skeleton.get_bone_parent(i))
		_rest.append(skeleton.get_bone_rest(i).origin)
		_q.append(Quaternion.IDENTITY)
		_offset.append(Vector3.ZERO)
		_g.append(skeleton.get_bone_global_rest(i))
	_necks = _chain("neck")
	for prefix: String in ["tail", "tail_l_", "tail_r_"]:
		var chain := _chain(prefix)
		if not chain.is_empty():
			_tails.append(chain)
	for prefix: String in ["ant_l_", "ant_r_"]:
		_add_soft(_chain(prefix), 0.8)
	for i in range(1, 9):
		if _bones.has("crest%d" % i):
			_add_soft(PackedInt32Array([_bones["crest%d" % i]]), 0.5)
		if _bones.has("fin%d" % i):
			_add_soft(PackedInt32Array([_bones["fin%d" % i]]), 0.6)
		if _bones.has("petal%d" % i):
			_petals.append(_bones["petal%d" % i])
		var arm := _chain("tent%d_" % i)
		if not arm.is_empty():
			_tents.append(arm)
	for side: String in ["l", "r"]:
		var s := -1.0 if side == "l" else 1.0
		if _bones.has("arm_%s_a" % side):
			_arms.append(_limb("arm_" + side))
		for prefix: String in ["wing_", "wing2_"]:
			if _bones.has(prefix + side + "_a"):
				_wings.append({ "bones": _limb(prefix + side), "side": s, "second": prefix == "wing2_" })
	var pair := 1
	while _bones.has("leg%d_l_a" % pair):
		for side: String in ["l", "r"]:
			var limb := _limb("leg%d_%s" % [pair, side])
			var a := _g[limb[0]].origin
			var b := _g[limb[1]].origin
			var c := _g[limb[2]].origin
			var straight := (c - a).normalized()
			var pole := (b - a) - straight * (b - a).dot(straight)
			if pole.length() < 0.02:
				pole = Vector3(0, 0, -1)
			_legs.append({ "bones": limb, "pair": pair, "side": -1.0 if side == "l" else 1.0, "foot": c, "thigh": b - a, "shin": c - b, "pole": pole.normalized(), "length": (b - a).length() + (c - b).length() })
		pair += 1
	if not _legs.is_empty():
		_leg_length = _legs[0]["length"]
		_hip = _g[_legs[0]["bones"][0]].origin.y
	if _bones.has("seat"):
		seat = _g[_bones["seat"]].origin
	var needed := {}
	for leg in _legs:
		var bone := _parent[leg["bones"][0]]
		while bone >= 0:
			needed[bone] = true
			bone = _parent[bone]
	for i in count: # a parent always comes before its children
		if needed.has(i):
			_upper.append(i)
	_positions.resize(count)


func _chain(prefix: String) -> PackedInt32Array:
	var chain := PackedInt32Array()
	while _bones.has(prefix + str(chain.size() + 1)):
		chain.append(_bones[prefix + str(chain.size() + 1)])
	return chain


func _limb(prefix: String) -> PackedInt32Array:
	var limb := PackedInt32Array()
	for part: String in ["_a", "_b", "_c"]:
		if _bones.has(prefix + part):
			limb.append(_bones[prefix + part])
	return limb


func _add_soft(chain: PackedInt32Array, loose: float) -> void:
	if not chain.is_empty():
		_soft.append({ "bones": chain, "loose": loose, "phase": _soft.size() * 1.7 })


func has_bone(bone: String) -> bool:
	return _bones.has(bone)


## Place of a socket (seat, hand_l, foot_r, mouth, top...) in the world, as it is drawn now.
func socket(bone: String) -> Transform3D:
	if skeleton == null or not _bones.has(bone):
		return global_transform.translated_local(Vector3.UP * float(info["size"][1]))
	return skeleton.global_transform * skeleton.get_bone_global_pose(_bones[bone])


func top() -> Vector3:
	return socket("top").origin


# --- Moments ------------------------------------------------------------------

## Starts an attack or gesture that hits after `wait` seconds.
func act(move: String, wait := 0.25) -> void:
	_move = move
	_move_time = 0.0
	_move_length = maxf(wait / STRIKE, 0.42)


func acting() -> bool:
	return _move != ""


func flinch(strength := 1.0) -> void:
	_flinch = strength
	_flash = 1.0


func fade(amount: float) -> void:
	_fading = amount
	_let_fade(amount > 0.0)
	for material in _materials:
		material.set_shader_parameter("fade", amount)
	for layer: String in _parts:
		if amount >= 0.6:
			_parts[layer].visible = false
			_saddle_key = ""
	if amount <= 0.0:
		dissolve(0.0)


## Turns into light of a colour, 1 = gone.
func dissolve(amount: float, color := Color.WHITE) -> void:
	_let_fade(amount > 0.0 or _fading > 0.0)
	for material in _materials:
		material.set_shader_parameter("dissolve", amount)
		material.set_shader_parameter("light_color", color)
	if amount >= 0.35:
		for layer: String in _parts:
			_parts[layer].visible = false
			_saddle_key = ""


# --- Every frame ----------------------------------------------------------------

## `detail`: 2 = near, everything; 1 = no small swaying; 0 = far away, only now and then.
func animate(delta: float, detail := 2) -> void:
	if skeleton == null:
		return
	delta = minf(delta, 0.1)
	_time += delta
	if detail == 0:
		_waiting += 1
		if _waiting % 4 != 0:
			_advance(delta)
			return
	_advance(delta)
	_since += delta
	if (detail < 2 or _calm()) and _since < calm_step:
		return
	_since = fmod(_since, maxf(calm_step, 0.001))
	_q.fill(Quaternion.IDENTITY)
	_offset.fill(Vector3.ZERO)
	var t := _move_time / _move_length if _move != "" else 0.0
	var wind := _bump(t, 0.0, 0.27, STRIKE)
	var hit := _bump(t, 0.28, STRIKE + 0.03, 1.0)
	_pose_body(wind, hit, t)
	_pose_head(wind, hit, t)
	_pose_tails(wind, hit)
	_pose_arms(wind, hit)
	_pose_wings(wind, hit)
	if detail == 2 or not _tents.is_empty():
		_pose_soft()
	# Bones above the legs first, then the legs reach for their places on the ground.
	for i in _upper:
		var local := Transform3D(Basis(_q[i]), _rest[i] + _offset[i])
		_g[i] = local if _parent[i] < 0 else _g[_parent[i]] * local
	for leg_number in _legs.size():
		_pose_leg(leg_number, wind, hit)
	for i in _q.size():
		skeleton.set_bone_pose_rotation(i, _q[i])
		var moved := _offset[i] != Vector3.ZERO
		if moved or _positions[i] != 0:
			skeleton.set_bone_pose_position(i, _rest[i] + _offset[i])
			_positions[i] = int(moved)
	if _rank > 0:
		_pose_charm()
	_pose_eyes(delta)
	if _bones.has("head"):
		skeleton.set_bone_pose_scale(_bones["head"], Vector3.ONE * lerpf(1.42, 1.0, growth))
	if _grown:
		_grown.visible = growth >= 1.0
	var light := glow * (1.0 + 2.0 * (wind if _move in ["cast", "shock", "spit"] else 0.0) + 2.5 * (hit if _move in ["cast", "shock"] else 0.0)) * (1.0 - 0.75 * sleep)
	var shown := Vector4(_flash, light, 1.0, 0.0)
	if not shown.is_equal_approx(_shown):
		_shown = shown
		for material in _materials:
			material.set_shader_parameter("flash", Color(1.0, 0.35, 0.25, _flash))
			material.set_shader_parameter("glow", light)


## Only breathes and looks about, so nobody sees that it does not move in every frame.
func _calm() -> bool:
	return _moving < 0.05 and _move == "" and joy < 0.05 and _flinch <= 0.0 and flight < 0.05 and kneel <= 0.0 and buried <= 0.0 and dying <= 0.0 and falling <= 0.0 and dazed < 0.05 and climb <= 0.0 and absf(turning) < 0.15


func _advance(delta: float) -> void:
	var flat := Vector2(speed.x, speed.z).length()
	var pace := maxf(flat, absf(turning) * 0.45 * _leg_length)
	var walks: float = info["speed"][0]
	_moving = _toward(_moving, clampf(pace / 0.7, 0.0, 1.0), 9.0, delta)
	_run = _toward(_run, smoothstep(walks * 1.6, maxf(float(info["speed"][1]) * 0.9, walks * 2.0), flat), 6.0, delta)
	var busy := ridden or _moving > 0.15 or _move != "" or speed.length() > 0.8 or maxf(maxf(sleep, kneel), maxf(dazed, maxf(dying, falling))) > 0.05
	_drawn = move_toward(_drawn, 0.0 if busy else 1.0, delta * 1.5)
	if _gait == "serpent":
		var still := not ridden and _move == "" and sleep < 0.05 and dazed < 0.05 and dying <= 0.0 and falling <= 0.0
		_coil = _toward(_coil, 1.0 - smoothstep(0.15, 0.9, _moving) if still else 0.0, 2.0, delta)
	_phase = fposmod(_phase + pace / maxf(_stride(flat), 0.1) * delta, 1.0)
	_flap = fposmod(_flap + delta * (1.1 + 1.0 * (1.0 - glide) + 0.8 * clampf(speed.y * 0.2, 0.0, 1.0)) * (1.0 if float(info["size"][1]) > 1.7 else 1.6), 1.0)
	_flinch = move_toward(_flinch, 0.0, delta * 4.0)
	_flash = move_toward(_flash, 0.0, delta * 5.0)
	if _move != "":
		_move_time += delta
		if _move_time >= _move_length:
			_move = ""
	# Soft parts trail behind changes of speed.
	var push := (speed - _last_speed) / maxf(delta, 0.001)
	_last_speed = speed
	push = push.limit_length(30.0)
	for i in 2:
		var h := delta * 0.5
		_lag_speed += (-90.0 * _lag - 9.0 * _lag_speed - push * 0.5 - speed * 0.55 + Vector3(turning * 1.2, 0, 0)) * h
		_lag += _lag_speed * h
	_lag = _lag.limit_length(0.7)


## Metres that one cycle of all legs covers.
func _stride(flat: float) -> float:
	var length := _leg_length * (2.7 if _gait == "hop" else lerpf(1.25, 2.6 if _gait == "four" else 2.1, _run))
	return maxf(length, flat / 3.4)


## Rises from `a` to `b`, falls until `c`.
static func _bump(t: float, a: float, b: float, c: float) -> float:
	return smoothstep(a, b, t) * (1.0 - smoothstep(b, c, t)) if t > 0.0 else 0.0


static func _toward(from: float, to: float, rate: float, delta: float) -> float:
	return lerpf(from, to, 1.0 - exp(-rate * delta))


func _pose_body(wind: float, hit: float, t: float) -> void:
	var body: int = _bones["body"]
	var tall: float = info["size"][1]
	var step := sin(_phase * TAU * 2.0)
	var breath := sin(_time * lerpf(1.7, 0.9, sleep)) * 0.012 * tall
	var ground := 1.0 - flight
	var height := breath
	var pitch := 0.0
	var roll := 0.0
	var yaw := 0.0
	var ahead := 0.0
	match _gait:
		"hop":
			var air := sin(clampf((_phase - 0.32) / 0.68, 0.0, 1.0) * PI)
			height += air * _leg_length * lerpf(0.45, 0.9, _run) * _moving * ground
			pitch += (cos(clampf((_phase - 0.32) / 0.68, 0.0, 1.0) * PI)) * 0.30 * _moving * ground
			height -= (1.0 - air) * 0.10 * _leg_length * _moving
		"float", "serpent":
			height += sin(_time * 1.3) * 0.07 * tall * (1.0 - sleep) + 0.65 * _coil # room for the tail below
			pitch -= clampf(-speed.z / 14.0, -0.3, 0.5) * 0.35
		"worm":
			height -= buried * (tall + 0.9)
			roll += sin(_time * 1.5) * 0.05
		"two":
			height += (absf(sin(_phase * TAU)) * 0.05 - 0.03) * _leg_length * _moving * ground
			roll += sin(_phase * TAU) * 0.05 * _moving * ground
			pitch -= 0.10 * _run * ground
		_:
			height += step * lerpf(0.015, 0.02, _run) * _leg_length * _moving * ground
			roll += sin(_phase * TAU) * 0.025 * (1.0 - _run) * _moving * ground
			pitch += sin(_phase * TAU + 0.6) * 0.085 * _run * ground
			height += sin(_phase * TAU + 2.0) * 0.07 * _leg_length * _run * ground
	var low := maxf(sleep, maxf(kneel * 0.75, dazed * 0.45))
	if _legs.is_empty():
		height -= low * maxf(float(info["size"][2]) - 0.55, 0.0) * (0.75 if _gait != "worm" else 0.35)
	else:
		height -= low * _hip * (0.42 if _gait != "two" else 0.35)
	pitch += dazed * sin(_time * 2.6) * 0.03 - eat * 0.10
	roll += dazed * sin(_time * 1.9) * 0.06
	height += joy * absf(sin(_time * 7.0)) * 0.10 * tall * ground * (1.0 - sleep)
	yaw += joy * sin(_time * 7.0) * 0.08
	pitch += _flinch * 0.16
	ahead -= _flinch * 0.12
	var reach := 0.22 * tall
	match _move:
		"bite", "sting":
			ahead += (-0.45 * wind + 0.9 * hit) * reach
			height -= wind * 0.06 * tall
			pitch -= hit * 0.06
		"spit":
			ahead += (-0.4 * wind + 0.35 * hit) * reach
			pitch += wind * 0.08
		"slash":
			ahead += (-0.25 * wind + 0.55 * hit) * reach
			yaw += 0.22 * wind - 0.30 * hit
			pitch += 0.08 * wind - 0.10 * hit
		"slam":
			pitch += 0.50 * wind - 0.10 * hit
			height += 0.12 * tall * wind - 0.05 * tall * hit
		"cast":
			height += 0.06 * tall * (wind + hit)
			pitch += 0.12 * wind
		"shock":
			height -= 0.08 * tall * wind
			ahead += sin(_time * 70.0) * 0.02 * wind
			height += sin(_time * 63.0) * 0.015 * hit
		"charge":
			pitch -= 0.12 * (wind + hit)
			height -= 0.05 * tall * (wind + hit)
		"dive":
			pitch -= 0.75 * hit
	# Beaten: it staggers and its knees give way. Those with legs then topple over, birds and floating ones sink down.
	var lie := _toppled()
	if dying > 0.0:
		var weak := smoothstep(0.0, 0.26, dying)
		var sway := sin(dying * 24.0) * weak * (1.0 - smoothstep(0.24, 0.42, dying))
		if _legs.is_empty():
			var rest: float = float(info["size"][2]) - float(info["size"][0]) * (0.62 if not _tents.is_empty() else 0.80)
			height = lerpf(height, -maxf(rest, 0.0) if _gait != "worm" else -tall * 0.30, smoothstep(0.0, 0.75, dying) * (1.0 - falling))
			roll += sway * 0.14
			pitch += sway * 0.05
		elif _is_bird():
			height -= _hip * (0.62 * weak + 0.20 * lie) * (1.0 - falling)
			pitch -= 0.10 * lie
			roll += sway * 0.16
		else:
			height -= _hip * 0.34 * weak * (1.0 - lie)
			roll += sway * 0.12
			ahead -= weak * 0.10 * tall * (1.0 - lie)
	if falling > 0.0:
		pitch -= 0.30 * falling
		roll += sin(_time * 5.0) * 0.18 * falling
	_offset[body] = Vector3(0, height, -ahead)
	_q[body] = Quaternion.from_euler(Vector3(pitch, yaw, roll))
	# The whole model: slopes, walls, whirling, falling over.
	var turn := 0.0
	var over := 0.0
	if _move == "spin":
		turn = -TAU * smoothstep(0.15, 0.85, t)
	elif _move == "roll":
		over = TAU * 2.0 * smoothstep(0.1, 0.95, t)
	var middle: float = info["size"][2]
	lie *= (1.35 if not _legs.is_empty() else 0.42) if not _is_bird() else 0.10
	if _gait == "worm":
		lie *= 0.4
	skeleton.transform = Transform3D.IDENTITY
	var root := Basis.from_euler(Vector3(tilt.x + climb * PI * 0.5, turn, tilt.y + over + lie * fall_side))
	var pivot := Vector3(0, middle if (_move == "roll" or flight > 0.5) else 0.0, 0)
	skeleton.transform = Transform3D(root, pivot - root * pivot + Vector3.UP * lie * float(info["size"][0]) * (0.55 if not _legs.is_empty() and not _is_bird() else 0.0) + root * Vector3.UP * climb * 0.0)


## Two legs and wings.
func _is_bird() -> bool:
	return _gait == "two" and not _wings.is_empty()


## How far it has toppled over: faster and faster, then one small bounce.
func _toppled() -> float:
	var t := clampf((dying - 0.26) / 0.54, 0.0, 1.0)
	return pow(t / 0.62, 2.0) if t < 0.62 else 1.0 - 0.09 * sin((t - 0.62) / 0.38 * PI)


func _pose_head(wind: float, hit: float, _t: float) -> void:
	var pitch := look.y * (1.0 - eat)
	var yaw := look.x * (1.0 - eat) * (1.0 - sleep)
	yaw += sin(_time * 0.43) * 0.10 * (1.0 - alert) * (1.0 - _moving)
	pitch += sin(_time * 1.1) * 0.02 - _run * 0.08 - sin(_phase * TAU * 2.0 + 0.8) * 0.03 * _moving
	var bow := eat * 0.62 + sleep * 0.38 + dazed * 0.30 + kneel * 0.12
	var jaw := maxf(sin(_time * 9.0), 0.0) * 0.22 * eat + 0.06 * alert
	var roll := joy * sin(_time * 5.0) * 0.18 + dazed * sin(_time * 1.6) * 0.14
	match _move:
		"bite":
			pitch += 0.45 * wind - 0.30 * hit
			jaw += 0.75 * wind + 0.10 * hit
		"spit":
			pitch += 0.40 * wind - 0.22 * hit
			jaw += 0.15 * wind + 0.70 * hit
		"cast", "shock":
			pitch += 0.35 * wind + 0.25 * hit
			jaw += 0.45 * hit
		"charge":
			pitch -= 0.35 * (wind + hit)
		"sting", "slam":
			pitch -= 0.25 * hit
			jaw += 0.3 * wind
		"roll":
			jaw += 0.25
	pitch += _flinch * 0.35
	jaw += _flinch * 0.3
	if dying > 0.0: # lets the head hang
		var limp := smoothstep(0.1, 0.8, dying)
		yaw *= 1.0 - limp
		roll *= 1.0 - limp
		pitch = lerpf(pitch, -0.42, limp)
		jaw = lerpf(jaw, 0.10, limp)
	var count := _necks.size() + (1 if _bones.has("head") else 0)
	if count == 0:
		return
	var serpent := _gait == "serpent"
	for i in _necks.size():
		var share := 1.0 / count
		var q := Vector3((pitch - bow) * share * (1.0 if _necks.size() < 4 else 1.15), yaw * share, roll * share)
		if serpent: # raised neck, waves running back through the body
			q.y += sin(_time * 2.0 + i * 0.7) * 0.10 * lerpf(1.0, 1.8, flight)
			q.x += lerpf([0.16, 0.12, -0.04, -0.20][mini(i, 3)] * (1.0 - _run), [-0.10, -0.12, 0.0, 0.03][mini(i, 3)], _coil)
			q = q.lerp(Vector3(-0.05, 0.16 * fall_side, 0.0), smoothstep(0.1, 0.8, dying))
		elif _gait == "worm":
			q.z += sin(_time * 1.3 + i * 0.5) * 0.05
			q.x += sin(_time * 1.0 + i * 0.6) * 0.035 + (-0.10 * hit if _move == "bite" else 0.0)
		_q[_necks[i]] = Quaternion.from_euler(q)
	if _bones.has("head"):
		_q[_bones["head"]] = Quaternion.from_euler(Vector3((pitch - bow * 0.8) / count + eat * 0.12, yaw / count + yaw * 0.15, roll * 0.7))
	if _bones.has("jaw"):
		_q[_bones["jaw"]] = Quaternion(Vector3.RIGHT, -clampf(jaw, 0.0, 0.9))
	for side: String in ["l", "r"]:
		if _bones.has("ear_" + side):
			var s := -1.0 if side == "l" else 1.0
			var twitch := maxf(sin(_time * 1.7 + s * 2.0) - 0.93, 0.0) * 5.0
			_q[_bones["ear_" + side]] = Quaternion.from_euler(Vector3(-_lag.z * 0.6 + twitch * 0.5 - _run * 0.35, 0.0, -s * (0.35 * sleep + 0.25 * dazed + 0.12 * _run) + s * alert * 0.1))
	# Petals of a flower head open to bite.
	for i in _petals.size():
		var a := TAU * i / _petals.size()
		var open := 0.08 * sin(_time * 1.4 + a) + 0.45 * hit * (1.0 if _move in ["bite", "spit", "cast"] else 0.0) - 0.5 * sleep - 0.3 * wind
		var out: Vector3 = _rest[_petals[i]]
		var axis := out.cross(Vector3(0, 0, 1) if not _tents.is_empty() else Vector3(0, 0, -1))
		if not _tents.is_empty(): # the rim of a bell
			axis = Vector3(out.x, 0, out.z).cross(Vector3.UP)
			open = sin(_time * 2.2 - 0.6) * 0.20 + 0.1 * flight
		if axis.length() > 0.01:
			_q[_petals[i]] = Quaternion(axis.normalized(), open)


func _pose_tails(wind: float, hit: float) -> void:
	var serpent := _gait == "serpent"
	for chain_number in _tails.size():
		var chain := _tails[chain_number]
		var count := chain.size()
		var twin := _tails.size() > 1
		var s := (-1.0 if chain_number == 0 else 1.0) if twin else 0.0
		for i in count:
			var part := float(i + 1) / count
			var wave := sin(_time * lerpf(1.4, 1.0, sleep) - i * 0.75 + chain_number * 0.9)
			var stride := sin(_phase * TAU - i * 0.8)
			var q := Vector3(wave * 0.03, (wave * 0.09 * (1.0 + joy * 2.2) + stride * 0.08 * _moving) * (1.0 - 0.6 * sleep), 0)
			q.y += _lag.x * 0.35 * part - turning * 0.05
			q.x += _lag.y * 0.25 * part + _lag.z * 0.10
			if serpent:
				q = Vector3(sin(_time * 1.6 - i * 0.8) * lerpf(0.13, 0.05, _coil), sin(_time * 2.0 - (i + 2) * 0.7) * lerpf(0.14, 0.24, flight) * (1.0 - 0.5 * _coil), 0)
				q.x += lerpf([0.10, 0.18, 0.26, 0.26, 0.18, -0.05, -0.22, -0.2][mini(i, 7)] * (1.0 - _run) * (1.0 - flight * 0.6), [0.75, 0.99, 0.82, 0.41, 0.19, -0.96, -1.68, 0.0][mini(i, 7)], _coil)
			if dying > 0.0: # lies in a loose curve
				q = q.lerp(Vector3(-0.015, (0.15 if serpent else 0.07) * fall_side * (1.0 if i < 4 else -1.0), 0.0), smoothstep(0.1, 0.8, dying))
			q.x += (sleep * 0.10 + dazed * 0.06 + _flinch * -0.10) * (1.0 if not serpent else 0.3)
			if _move == "sting" and count >= 4:
				q.x += (0.16 * wind - 0.30 * hit) * (1.0 if part < 0.8 else -0.4)
				q.y += s * (0.05 * wind - 0.05 * hit)
			elif _move == "cast":
				q.x -= 0.10 * (wind + hit)
			elif _move in ["spin", "roll"]:
				q.y += 0.12
			_q[chain[i]] = Quaternion.from_euler(q)


func _pose_arms(wind: float, hit: float) -> void:
	for n in _arms.size():
		var arm := _arms[n]
		var s := -1.0 if n == 0 else 1.0
		var swing := sin(_phase * TAU + (0.0 if n == 0 else PI)) * _moving * (1.0 - flight)
		var idle := sin(_time * 1.6 + n * 0.9) * 0.05
		var upper := Vector3(swing * 0.38 + idle, 0, s * (0.05 + 0.03 * sin(_time * 1.6)))
		var lower := Vector3(0.10 * _moving + idle * 0.6, 0, 0)
		var hand := Vector3(idle, 0, 0)
		var first := 1.0 if n == 0 else 0.55
		match _move:
			"slash":
				upper += Vector3(1.05 * wind - 0.55 * hit, 0, s * (0.35 * wind) - s * 0.45 * hit) * first
				upper.y += s * 0.55 * hit * first
				lower.x += (0.55 * wind - 0.35 * hit) * first
				hand.x += (0.3 * wind - 0.3 * hit) * first
			"slam":
				upper.x += 1.5 * wind - 0.25 * hit
				lower.x += 0.6 * wind
			"cast":
				upper += Vector3(0.6, 0, s * 0.7) * (wind + hit)
		upper.x += alert * 0.18 + eat * 0.35
		upper.x -= dazed * 0.25
		for k in arm.size():
			_q[arm[k]] = Quaternion.from_euler([upper, lower, hand][k])


func _pose_wings(wind: float, hit: float) -> void:
	for wing in _wings:
		var bones: PackedInt32Array = wing["bones"]
		var s: float = wing["side"]
		var second: bool = wing["second"]
		var beat := _flap * TAU - (0.5 if second else 0.0)
		var up := [0.0, 0.0, 0.0]
		var back := [0.0, 0.0, 0.0]
		var size := lerpf(0.62, 0.10, glide)
		var twist := 0.0
		if info.get("hover", false):
			size = lerpf(0.26, 0.50, clampf(-speed.z / 8.0 + flight * 0.4, 0.0, 1.0)) * lerpf(1.0, 0.45, glide)
			if id == "petalfin": # spread and raised, turned so that one sees their colours
				var held := smoothstep(0.0, 1.0, _drawn)
				size *= 1.0 - 0.45 * held
				up = [0.16 * held, 0.10 * held, 0.08 * held]
				twist = 0.34 * held
		elif id == "lanternmoth":
			beat = _time * (5.0 + 17.0 * flight) - (0.6 if second else 0.0)
			size = lerpf(0.10, 0.75, flight)
			up[0] = lerpf(0.16 if second else 0.55, 0.15, flight) - (0.05 if second else 0.25) * sleep
			back[0] = lerpf(0.52 if second else 0.45, 0.0, flight)
		elif id == "skyrill": # arms with skin between them and the flanks
			size = 0.05
			up[0] = lerpf(lerpf(-0.10, -0.40, _moving) + 0.10 * sin(_phase * TAU) * _moving, 0.22, flight)
			back[0] = lerpf(lerpf(0.10, 0.55, _moving), -0.12, flight)
			back[1] = lerpf(-0.35 * _moving, 0.0, flight)
		else: # a bird: half open and raised on the ground
			up[0] = lerpf(0.50 + 0.10 * alert - 0.75 * sleep, 0.12, flight)
			back[0] = lerpf(0.55 + 0.35 * sleep, 0.0, flight)
			back[1] = lerpf(0.45, 0.0, flight)
			back[2] = lerpf(0.35, 0.0, flight)
			up[1] = lerpf(0.25, 0.0, flight)
			size *= flight
			up[0] += 0.05 * sin(_time * 1.5) * (1.0 - flight)
		up[0] += sin(beat) * size
		up[1] += sin(beat - 0.75) * size * 0.65
		up[2] += sin(beat - 1.4) * size * 0.50
		if _move in ["flap", "cast"]:
			up[0] += 0.8 * wind - 0.7 * hit
			up[1] += 0.3 * wind - 0.3 * hit
		elif _move == "dive":
			back[0] += 0.7 * hit
			back[1] += 0.5 * hit
			up[0] += 0.6 * wind
		elif _move in ["bite", "slam"]:
			up[0] += (0.35 * wind) * (1.0 - flight * 0.5)
		up[0] += joy * absf(sin(_time * 9.0)) * 0.3
		if dying > 0.0 or falling > 0.0: # blown upwards while it falls, spread flat on the ground
			var limp := smoothstep(0.05, 0.5, maxf(dying, falling))
			var wave := sin(_time * 13.0 + (1.0 if second else 0.0)) * 0.10
			for k in 3:
				up[k] = lerpf(up[k], ([0.75, 0.30, 0.25][k] + wave) * falling + [-0.05, -0.06, -0.05][k] * (1.0 - falling), limp)
				back[k] = lerpf(back[k], [0.18, 0.20, 0.15][k], limp)
		for k in bones.size():
			_q[bones[k]] = Quaternion(Vector3.UP, -s * back[k]) * Quaternion(Vector3.BACK, s * up[k])
		if twist > 0.0:
			_q[bones[0]] = _q[bones[0]] * Quaternion(Vector3.RIGHT, twist)


func _pose_soft() -> void:
	for soft in _soft:
		var bones: PackedInt32Array = soft["bones"]
		var loose: float = soft["loose"]
		for i in bones.size():
			var wave := sin(_time * 1.9 + soft["phase"] - i * 0.6)
			_q[bones[i]] = Quaternion.from_euler(Vector3(wave * 0.05 - _lag.z * 0.35 * loose + _lag.y * 0.3 * loose + sleep * 0.08, wave * 0.02, _lag.x * 0.45 * loose + wave * 0.03))
	for n in _tents.size():
		var arm := _tents[n]
		var root := _rest[arm[0]]
		var out := Vector3(root.x, 0, root.z)
		out = out.normalized() if out.length() > 0.02 else Vector3.FORWARD
		var axis := out.cross(Vector3.UP)
		var sting := (0.35 * _bump(_move_time / _move_length, 0.0, 0.27, STRIKE) - 0.5 * _bump(_move_time / _move_length, 0.28, 0.43, 1.0)) if _move == "sting" else 0.0
		for i in arm.size():
			var wave := sin(_time * 1.8 - i * 0.7 + n * 1.3)
			var trail := Quaternion.from_euler(Vector3(-_lag.z * 0.30 + speed.z * -0.012, 0, _lag.x * 0.3))
			_q[arm[i]] = trail * Quaternion(axis, lerpf(wave * 0.10 + sting, -0.32, smoothstep(0.1, 0.8, dying) * (1.0 - falling)))
	if _gait == "float" and not _tents.is_empty(): # the bell pumps
		var pump := sin(_time * 2.2) * 0.035 * (1.0 - dying) + 0.10 * smoothstep(0.2, 0.8, dying)
		skeleton.set_bone_pose_scale(_bones["body"], Vector3(1.0 + pump, 1.0 - pump * 1.3, 1.0 + pump))


## Two-bone IK: thigh and shin turn so that the foot is where it belongs.
func _pose_leg(number: int, wind: float, hit: float) -> void:
	var leg := _legs[number]
	var bones: PackedInt32Array = leg["bones"]
	var foot: Vector3 = leg["foot"]
	var pairs := _legs.size() / 2
	var table: Array = WALK.get(_gait, WALK["four"])
	var off: float = table[number % table.size()]
	if RUN.has(_gait):
		off += angle_difference(off * TAU, RUN[_gait][number % 6] * TAU) / TAU * _run
	var duty := lerpf(0.66, 0.42, _run) if _gait != "hop" else 0.34
	var p := fposmod(_phase + off, 1.0)
	var flow := Vector3(speed.x, 0, speed.z) + Vector3(turning * foot.z, 0, -turning * foot.x)
	var pace := flow.length()
	var step := flow / maxf(pace, 0.01) * _stride(Vector2(speed.x, speed.z).length()) * duty * minf(pace / 0.6, 1.0)
	var reach: float = leg["length"]
	step = step.limit_length(reach * 1.05)
	var lift := 0.0
	var target := foot
	if p < duty:
		target += step * (0.5 - p / duty)
	else:
		var s := (p - duty) / (1.0 - duty)
		target += step * (smoothstep(0.0, 1.0, s) - 0.5)
		lift = sin(s * PI) * reach * lerpf(0.16, 0.30, _run) * _moving
	if id == "coralstrider": # one foot ahead of the other
		target.z += leg["side"] * -0.16 * reach * smoothstep(0.0, 1.0, _drawn) * (1.0 - flight)
	target.y += lift
	var ankle := lift / reach * -1.2
	if joy > 0.0:
		target.y += maxf(sin(_time * 7.0 + off * TAU), 0.0) * 0.12 * reach * joy
	if _move == "slam" and leg["pair"] == 1 and pairs > 1:
		target += Vector3(0, 0.55 * wind, -0.25 * wind - 0.1 * hit) * reach
	elif _move == "slam" and pairs == 1 and number == 0:
		target += Vector3(0, 0.45 * wind, -0.35 * wind - 0.2 * hit) * reach
	if flight > 0.0: # drawn in and trailing
		var hang := _g[bones[0]].origin + Vector3((foot.x - _g[bones[0]].origin.x) * 0.7, -reach * 0.62, reach * (0.34 if leg["pair"] > 1 or pairs == 1 else -0.10))
		if id == "skyrill":
			hang = foot + Vector3(leg["side"] * 0.12, reach * 0.35, 0.25 * reach if leg["pair"] > 1 else -0.25 * reach)
		target = target.lerp(hang, flight)
		ankle = lerpf(ankle, -0.7, flight)
	if sleep > 0.0:
		target.x += leg["side"] * 0.10 * reach * sleep
	if dying > 0.0:
		var give := smoothstep(0.0, 0.26, dying)
		var lies := clampf(_toppled(), 0.0, 1.0)
		if _is_bird():
			target += Vector3(leg["side"] * 0.12, 0.0, 0.30) * reach * lies
		else: # slides apart, then hangs loose
			target += Vector3(leg["side"] * 0.12 * give * (1.0 - lies), 0.22 * lies, (0.16 if leg["pair"] > 1 else -0.16) * give) * reach
			ankle = lerpf(ankle, -0.5, lies)
	var parent := _g[_parent[bones[0]]]
	var hip := parent * _rest[bones[0]]
	var way := target - hip
	var a: float = leg["thigh"].length()
	var b: float = leg["shin"].length()
	var distance := clampf(way.length(), absf(a - b) + 0.01, a + b - 0.002)
	way = way.normalized()
	var pole: Vector3 = parent.basis * leg["pole"]
	pole = (pole - way * pole.dot(way))
	pole = pole.normalized() if pole.length() > 0.01 else Vector3.FORWARD
	var along := (a * a - b * b + distance * distance) / (2.0 * distance)
	var knee := hip + way * along + pole * sqrt(maxf(a * a - along * along, 0.0))
	var ankle_at := hip + way * distance
	var upper := Basis(_arc(parent.basis * leg["thigh"], knee - hip)) * parent.basis
	var lower := Basis(_arc(upper * leg["shin"], ankle_at - knee)) * upper
	var sole := Basis.from_euler(Vector3(ankle, 0, 0))
	_q[bones[0]] = (parent.basis.inverse() * upper).get_rotation_quaternion()
	_q[bones[1]] = (upper.inverse() * lower).get_rotation_quaternion()
	if bones.size() > 2:
		_q[bones[2]] = (lower.inverse() * sole).get_rotation_quaternion()


static func _arc(from: Vector3, to: Vector3) -> Quaternion:
	return Quaternion(from.normalized(), to.normalized()) if from.normalized().dot(to.normalized()) > -0.999 else Quaternion(Vector3.UP, PI)


func _pose_eyes(delta: float) -> void:
	_blink -= delta
	if _blink < -0.16:
		_blink = randf_range(1.8, 5.5)
	var shut := maxf(sleep, 1.0 if _blink < 0.0 else 0.0)
	shut = maxf(shut, clampf(dying * 3.0, 0.0, 1.0))
	shut = maxf(shut, dazed * 0.45)
	for side: String in ["eye_l", "eye_r"]:
		if _bones.has(side):
			skeleton.set_bone_pose_scale(_bones[side], Vector3(1.0, lerpf(1.0, 0.08, shut), 1.0) * lerpf(1.12, 1.0, growth))
