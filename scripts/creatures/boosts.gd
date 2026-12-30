extends Node3D
## The boost of a mount: a burst through the air, a sprint, a charge, a leap, a rush up a wall, or a surge through water.
## "boost" of "ride" in data/species.json says which and how strong. riding.gd moves the mount; this decides whether it
## can, takes the stamina, and shows it: lines of air that rush past, dust, spray.
##
## kind      what it does                                  its numbers
## burst     flies fast where one looks, faster downwards  factor, seconds, dive
## spring    jumps up high; in the air it glides faster    height, far, factor, seconds
## sprint    runs faster for a while                       factor, seconds
## scramble  the same, and up walls as well                factor, seconds
## charge    straight ahead, knocks foes over              speed, length, power
## leap      a long jump                                   height, far

const Style = preload("res://scripts/hud_style.gd")

const KEY := "empty_hands" ## it has nothing else to do in the saddle
## What a mount does in the water, those that live there first. "surge" of its boost goes before.
const SURGE := [{ "factor": 2.0, "seconds": 1.8, "cost": 14, "pause": 3.5 }, { "factor": 1.5, "seconds": 1.4, "cost": 16, "pause": 4.5 }]
const ABOUT := {
	"burst": "Bursts ahead through the air. Look down to dive much faster", "spring": "Springs up high. In the air it shoots ahead", "sprint": "Runs much faster for a moment",
	"scramble": "Rushes ahead, and up walls too", "charge": "Rushes straight ahead and knocks foes over", "leap": "One long leap ahead",
}
const HINTS := { "burst": "look down to dive", "spring": "then hold jump", "sprint": "keep running", "scramble": "works on walls", "charge": "knocks foes over", "leap": "far ahead" }

var _m: Node3D
var _player: CharacterBody3D
var _lines: GPUParticles3D
var _way: ParticleProcessMaterial
var _look: ShaderMaterial
var _left := 0.0
var _puff := 0.0


func setup(manager: Node3D, player: CharacterBody3D) -> void:
	_m = manager
	_player = player


func _ready() -> void:
	var line := QuadMesh.new()
	line.size = Vector2(0.085, 2.8)
	_look = ShaderMaterial.new()
	_look.shader = load("res://shaders/fx_streak.gdshader")
	line.material = _look
	_way = ParticleProcessMaterial.new()
	_way.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	_way.emission_ring_axis = Vector3.BACK
	_way.emission_ring_height = 2.5
	_way.emission_ring_radius = 2.4
	_way.emission_ring_inner_radius = 1.1
	_way.direction = Vector3.BACK
	_way.spread = 2.0
	_way.gravity = Vector3.ZERO
	_way.initial_velocity_min = 3.0
	_way.initial_velocity_max = 7.0
	_way.scale_min = 0.5
	_way.scale_max = 1.25
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.2, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color.WHITE, Color(1, 1, 1, 0)])
	_way.color_ramp = GradientTexture1D.new()
	_way.color_ramp.gradient = fade
	_lines = GPUParticles3D.new()
	_lines.amount = 52
	_lines.lifetime = 0.42
	_lines.local_coords = false
	_lines.emitting = false
	_lines.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
	_lines.process_material = _way
	_lines.draw_pass_1 = line
	_lines.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lines.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_lines.visibility_aabb = AABB(Vector3(-20, -20, -20), Vector3(40, 40, 40))
	add_child(_lines)


# --- What it can do now -----------------------------------------------------

## The boost that counts at this moment: in the water another than on land.
func current(c: Node3D) -> Dictionary:
	var boost: Dictionary = c.info["ride"].get("boost", {})
	if _player.mount == c and _player.swimming and not boost.is_empty():
		var surge: Dictionary = SURGE[0 if at_home_in_water(c.info) else 1].duplicate()
		surge.merge(boost.get("surge", {}), true)
		surge["kind"] = "surge"
		surge["name"] = surge.get("name", "Swim faster")
		return surge
	return boost


static func at_home_in_water(info: Dictionary) -> bool:
	return float(info["ride"].get("swim", 0.0)) >= 1.0


## For the panel of the mount: name, how long it still rests 0..1, whether it has the strength, a hint.
func shown(c: Node3D) -> Array:
	var boost := current(c)
	if boost.is_empty():
		return []
	return [boost["name"], clampf(c.cool["boost"] / float(boost["pause"]), 0.0, 1.0), c.r.stamina >= float(boost["cost"]) and _possible(c, boost), HINTS.get(boost["kind"], "")]


func _possible(c: Node3D, boost: Dictionary) -> bool:
	var riding: RefCounted = _player.riding
	if riding.boarding() or c.has("stun") or c.has("root") or c.dashing():
		return false
	match boost["kind"]:
		"surge", "burst":
			return true
		"spring":
			return true
		"scramble":
			return _player.is_on_floor() or riding.climbing
		"sprint":
			return _player.is_on_floor()
	return _player.is_on_floor() and not c.buried


## The key was pressed.
func go(c: Node3D) -> bool:
	var boost := current(c)
	if boost.is_empty() or c.cool["boost"] > 0.0 or c.r.stamina < float(boost["cost"]) or not _possible(c, boost):
		return false
	c.cool["boost"] = float(boost["pause"])
	c.r.stamina -= float(boost["cost"])
	var riding: RefCounted = _player.riding
	var seconds := float(boost.get("seconds", 0.8))
	match boost["kind"]:
		"burst":
			riding.push(float(boost["factor"]), seconds, float(boost.get("dive", 0.5)))
			riding.shoot_ahead()
		"spring":
			if _player.is_on_floor():
				riding.leap(float(boost["height"]), float(boost["far"]))
			else:
				riding.push(float(boost["factor"]), seconds)
				riding.shoot_ahead()
		"charge":
			riding.charge(float(boost["speed"]), float(boost["length"]), float(boost["power"]))
			seconds = float(boost["length"]) / float(boost["speed"])
		"leap":
			riding.leap(float(boost["height"]), float(boost["far"]), false)
		_:
			riding.push(float(boost["factor"]), seconds)
			if boost["kind"] == "surge":
				riding.shoot_ahead()
	if c.rig and boost["kind"] == "charge":
		c.rig.act("charge", 0.3)
	_show(c, boost, seconds)
	return true


# --- What one sees ----------------------------------------------------------

func _show(c: Node3D, boost: Dictionary, seconds: float) -> void:
	_left = maxf(seconds, 0.6)
	_puff = 0.0
	var wet: bool = boost["kind"] == "surge"
	_look.set_shader_parameter("color", Color.html(boost.get("color", "9fe8ff" if wet else "e6f4ff")))
	var wide: float = c.radius() + 0.9
	_way.emission_ring_radius = wide + 1.2
	_way.emission_ring_inner_radius = wide * 0.75
	_lines.amount_ratio = 1.0 if boost["kind"] in ["burst", "spring", "surge"] else 0.8
	_lines.emitting = true
	_player.shake(0.14)
	if _player.is_on_floor():
		_m.dust.emit(c.floor_point(), true)
	elif wet:
		_player.splashed.emit(Vector3(c.global_position.x, _player.surface, c.global_position.z), 0.6)


func _process(delta: float) -> void:
	if _left <= 0.0:
		return
	_left -= delta
	var c: Node3D = _player.mount
	if c == null or _left <= 0.0 or not _player.riding.boosted() and _left > 0.6:
		_left = 0.0
		_lines.emitting = false
		return
	var going: Vector3 = _player.velocity
	if going.length() < 2.0:
		return
	var way := going.normalized()
	if not _player.flying and not _player.diving: # a leap still goes ahead
		way = (going * Vector3(1.0, 0.3, 1.0)).normalized()
	_lines.global_transform = Transform3D(Basis.looking_at(way, Vector3.UP if absf(way.y) < 0.97 else Vector3.RIGHT), c.middle() + way * 2.0)
	_puff -= delta
	if _puff <= 0.0:
		_puff = 0.16
		if _player.swimming:
			if not _player.diving:
				_player.splashed.emit(Vector3(c.global_position.x, _player.surface, c.global_position.z), 0.32)
		elif _player.is_on_floor():
			_m.dust.emit(c.floor_point() - way * c.radius(), false)
