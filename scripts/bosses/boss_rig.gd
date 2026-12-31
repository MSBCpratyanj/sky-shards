extends "res://scripts/creatures/rig.gd"
## The body of a boss: everything that rig.gd does (gait, feet, breath, swaying), and on top of it
## - poses from the data: `pose("rear", 0.6)` goes there in 0.6 s, `pose("", 0.4)` back. "poses" in data/bosses.json:
##   { name: { bone: [x, y, z in degrees], "@bone": [x, y, z in metres], "~leg1_l": [x, y, z in metres] } }; x bends up (+) or
##   down (-), y to the left, z to its right side; "~" moves the place where a foot stands (x right, y up, z back)
## - `bend`, `shift` and `swell` for single bones, set by the script of the boss in every frame
## - parts of the model with their own light or that can be hidden: every mesh of the GLB whose name is given to light() or show_part()

const Gfx = preload("res://scripts/core/gfx.gd")
const EASES := { "soft": 0, "strike": 1, "heavy": 2 } ## soft in and out, fast at the end, fast at the start

var bend := {} ## bone -> Vector3 (radians)
var shift := {} ## bone -> Vector3 (metres)
var swell := {} ## bone -> size, kept until it is changed

var _poses := {}
var _from := {} # bone or @bone -> Vector3
var _now := {}
var _to := {}
var _pose_time := 1.0
var _pose_length := 1.0
var _ease := 0
var _lights := {} # mesh name -> glow
var _swelled := {}
var _feet := {} # leg -> metres that a pose moves its foot


func setup(species: Dictionary) -> void:
	super(species)
	for key: String in species.get("poses", {}):
		var one := {}
		for bone: String in species["poses"][key]:
			var v: Array = species["poses"][key][bone]
			var value := Vector3(v[0], v[1], v[2])
			if not _bones.has(bone.trim_prefix("@")) and not _bones.has(bone.trim_prefix("~") + "_a"):
				push_error("Bosses: %s has no bone %s (pose %s)" % [id, bone, key])
				continue
			one[bone] = value if bone[0] in "@~" else value * (PI / 180.0)
		_poses[key] = one


func pose(key: String, seconds: float, easing := "soft") -> void:
	_from = _now.duplicate()
	_to = _poses.get(key, {})
	if key != "" and not _poses.has(key):
		push_error("Bosses: %s has no pose %s" % [id, key])
	_pose_time = 0.0
	_pose_length = maxf(seconds, 0.02)
	_ease = EASES.get(easing, 0)


func _advance(delta: float) -> void:
	super(delta)
	_pose_time += delta
	var t := clampf(_pose_time / _pose_length, 0.0, 1.0)
	match _ease:
		0: t = t * t * (3.0 - 2.0 * t)
		1: t = t * t * t
		2: t = 1.0 - pow(1.0 - t, 3.0)
	_now.clear()
	for bone: String in _from:
		_now[bone] = (_from[bone] as Vector3).lerp(_to.get(bone, Vector3.ZERO), t)
	for bone: String in _to:
		if not _from.has(bone):
			_now[bone] = (_to[bone] as Vector3) * t


## Called after the gait and before the legs find the floor, so the feet stay where they are.
func _pose_soft() -> void:
	super()
	for bone: String in _now:
		if bone.begins_with("@"):
			_offset[_bones[bone.substr(1)]] += _now[bone]
		elif bone.begins_with("~"):
			_feet[bone.substr(1)] = _now[bone]
		else:
			_q[_bones[bone]] = _q[_bones[bone]] * Quaternion.from_euler(_now[bone])
	for bone: String in bend:
		if _bones.has(bone):
			_q[_bones[bone]] = _q[_bones[bone]] * Quaternion.from_euler(bend[bone])
	for bone: String in shift:
		if _bones.has(bone):
			_offset[_bones[bone]] += shift[bone]


## A foot that a pose lifts or puts elsewhere.
func _pose_leg(number: int, wind: float, hit: float) -> void:
	var leg := _legs[number]
	var key := "leg%d_%s" % [leg["pair"], "l" if leg["side"] < 0.0 else "r"]
	if not _feet.has(key):
		super(number, wind, hit)
		return
	var foot: Vector3 = leg["foot"]
	leg["foot"] = foot + _feet[key]
	super(number, wind, hit)
	leg["foot"] = foot


func animate(delta: float, _detail := 2) -> void:
	_feet.clear()
	super(delta, 2)
	for i in _body_meshes.size():
		var key := String(_body_meshes[i].name).to_lower()
		if _lights.has(key):
			_materials[i].set_shader_parameter("glow", _lights[key])
	for bone: String in swell:
		if _bones.has(bone) and _swelled.get(bone, -1.0) != swell[bone]:
			_swelled[bone] = swell[bone]
			skeleton.set_bone_pose_scale(_bones[bone], Vector3.ONE * maxf(swell[bone], 0.001))


## How brightly a part of the model shines, instead of `glow`.
func light(part: String, strength: float) -> void:
	if not Gfx.is_forward(): # without a wide range of light red would turn yellow, and yellow white
		strength = 0.95 * strength / (1.0 + strength)
	_lights[part.to_lower()] = strength


func show_part(part: String, on: bool) -> void:
	for mesh in _body_meshes:
		if String(mesh.name).to_lower() == part.to_lower():
			mesh.visible = on


func has_part(part: String) -> bool:
	return _body_meshes.any(func(mesh: MeshInstance3D) -> bool: return String(mesh.name).to_lower() == part.to_lower())


## Something as large does not jump when it is hit: a short flash only.
func flinch(strength := 1.0) -> void:
	_flinch = strength * 0.12
	_flash = clampf(0.16 + strength * 0.3, 0.0, 0.5)


## Where a bone is now, moved by `at` metres in its own axes.
func point(bone: String, at := Vector3.ZERO) -> Vector3:
	if skeleton == null or not _bones.has(bone):
		return global_transform * Vector3(0, float(info["size"][2]), 0)
	return skeleton.global_transform * (skeleton.get_bone_global_pose(_bones[bone]) * at)
