extends Node3D
## The explorer's body: skinned mesh, procedural animation, foot IK and contact shadows.
## player.gd calls animate() once per rendered frame. The model faces -Z; angles are radians.

signal foot_planted(at: Vector3)

const Gfx := preload("res://scripts/core/gfx.gd")
const Mats := preload("res://scripts/core/materials.gd")
const PlayerMesh := preload("res://scripts/player/player_mesh.gd")
const Bone := PlayerMesh.Bone

const THIGH := 0.37
const SHIN := 0.36
const ANKLE := Vector3(0.095, 0.1, 0.0)
const BALL_Z := -0.09 ## Toe joint, relative to the ankle.
const HEEL_Z := 0.07
const TURN_RATE := 13.0
const IK_REACH := 0.45 ## Highest step or dip a foot follows.
const MODEL_LAYER := 2 ## Render layer, so the contact shadow decals skip the character.
const ACTION_TIME := { "gather": 0.42, "place": 0.36, "slash": 0.42, "slash_back": 0.42, "cleave": 0.42, "cleave_back": 0.42, "stab": 0.62, "shoot": 0.50 }
const FIGHTING := ["slash", "slash_back", "cleave", "cleave_back", "stab", "shoot"] ## actions with a weapon, see the section Weapons
const EDGE := { "slash": -1.45, "slash_back": 1.45, "cleave": -1.10, "cleave_back": 1.75 } ## turn of the hand, so that the edge of a blade leads

var _skeleton: Skeleton3D
var _body: MeshInstance3D
var _material: ShaderMaterial
var _blobs: Array[Node3D] = []
var _exclude: Array[RID] = []
var _globals: Array[Transform3D] = [] ## Bone poses in model space.
var _parents := PackedInt32Array()
var _offsets := PackedVector3Array() ## Rest position relative to the parent.

var _time := 0.0
var _phase := 0.0
var _move := 0.0
var _run := 0.0
var _air := 0.0
var _rise := 0.0
var _turn := 0.0
var _turn_phase := 0.0
var _lean := Vector2.ZERO ## x = sideways, y = forward.
var _last_velocity := Vector3.ZERO
var _look := Vector2.ZERO
var _glance := Vector2.ZERO
var _glance_timer := 3.0
var _idle_time := 0.0
var _pelvis_ground := 0.0
var _foot_ground := [0.0, 0.0]
var _foot_normal := [Vector3.UP, Vector3.UP]
var _squash := 0.0
var _squash_speed := 0.0
var _action := ""
var _last_action := "" ## Still blending out after _action ends.
var _action_time := 0.0
var _action_weight := 0.0
var _face_aim := 0.0
var _springs := {}
var _riding := false
var _swims := false
var _swim := 0.0 ## 1 in deep water
var _prone := 0.0 ## 1 = lies flat and swims, 0 = treads water
var _stroke := 0.0
var _slope := 0.0 ## how steeply it swims up or down
var _seat := 0.0 ## 0 on foot, 1 in the saddle
var _pose := {} ## of the rider: seat, hands, feet in the world, and how firmly it sits (on)
var _hand: BoneAttachment3D
var _tool: MeshInstance3D
var _random := RandomNumberGenerator.new()


func setup(exclude: Array[RID]) -> void:
	_exclude = exclude


func _ready() -> void:
	_build_skeleton()
	_build_shadows()


## Dips and springs back; `speed` is the fall speed at impact.
func land(speed: float) -> void:
	_squash_speed -= clampf(speed * 0.21, 0.4, 3.2)
	_phase = 0.0


func jump() -> void:
	_squash = -0.10
	_squash_speed = 2.4


func play_action(kind: String) -> void:
	if ACTION_TIME.has(kind) and _point < 0.5: # a tool that points at something stays there
		_action = kind
		_last_action = kind
		_action_time = 0.0
		_face_aim = 0.7
		if kind == "shoot" and _grips:
			_steady = STEADY
			_face_aim = STEADY


func ride(yes: bool) -> void:
	_riding = yes
	if not yes:
		rotation = Vector3(0, rotation.y, 0)


func swim(yes: bool) -> void:
	_swims = yes


## Middle of the helmet, in the world.
func head() -> Vector3:
	return to_global(_globals[Bone.HEAD].origin) + global_basis.y * 0.12


## Where the saddle, its grip and its stirrups are now, see riding.gd. Call before animate().
func sit(pose: Dictionary) -> void:
	_pose = pose


## Shows a tool in the right hand; null for none. Its handle is at the origin, its tip along -z.
func hold(tool: Mesh) -> void:
	if _hand == null:
		if tool == null:
			return
		_hand = BoneAttachment3D.new()
		_skeleton.add_child(_hand)
		_hand.bone_name = Bone.keys()[Bone.UPPER_ARM_R + 2]
		_tool = MeshInstance3D.new()
		_hand.add_child(_tool)
	_tool.mesh = tool
	_grips = tool != null and tool.has_meta("hold")
	if _grips:
		_style = tool.get_meta("hold")
		_carry = maxf(_carry, 0.3)
		_tool.transform = tool.get_meta("lie")
	elif tool != null:
		_carry = 0.0
		_tool.transform = Transform3D(Basis(Vector3.RIGHT, 0.25), Vector3(0, -0.075, -0.01))


# --- Weapons in the hand --------------------------------------------------------------------
# The mesh of a weapon says how it is held ("hold", "lie", "support"), see weapon_shapes.gd. The hand closes around its grip.

const STEADY := 1.15 ## seconds that the arm stays up after a shot
const UPPER := 0.247 ## length of the upper arm and of the forearm
const FORE := 0.235

## Turns of the closed fingers around z, with a little around the others: index, other fingers, thumb.
const ON_TRIGGER := [Vector3(0.0, 0.0, -0.98), Vector3(0.0, 0.0, -1.30), Vector3(0.0, 0.35, -1.0)]
const FIST := [Vector3(0.0, 0.0, -1.42), Vector3(0.0, 0.0, -1.42), Vector3(0.30, 0.10, -1.15)]
const THUMB_ROOT := Vector3(-0.022, 0.030, 0.010) ## it reaches around the back of the grip
const THUMB_FIST := Vector3(-0.012, 0.012, -0.006)

## How blades and the spear are carried: [standing, walking, running]. Radians; `rise` is where the tip points, `swing` how
## much the arm swings with the steps.
const CARRIED := {
	"blade": { "pitch": [0.06, 0.02, -0.15], "elbow": [0.38, 0.50, 1.85], "spread": [0.27, 0.30, 0.44], "swing": [0.0, 0.30, 0.34], "rise": [-0.36, -0.26, 0.80], "turn": [-0.05, -0.05, -0.10] },
	"spear": { "pitch": [0.10, 0.06, -0.10], "elbow": [0.62, 0.66, 1.45], "spread": [0.30, 0.34, 0.46], "swing": [0.0, 0.14, 0.18], "rise": [0.50, 0.42, 0.34], "turn": [0.05, 0.05, 0.05] },
}

var _style := "" ## how the last weapon was held; "" before there was one
var _grips := false ## there is a weapon with a grip in the hand
var _carry := 0.0 ## 1 = the arm carries it
var _raised := 0.0 ## 1 = it points at the crosshair
var _steady := 0.0 # seconds that it still does
var _holds := 0.0 ## 1 = the left hand holds it as well
var _aim := Vector2.ZERO
var _target := Vector3.INF ## in the world, what a weapon that shoots points at


func _shoots() -> bool:
	return _style == "pistol" or _style == "crossbow"


## Whether the arm is up and points at something.
func aims() -> bool:
	return _grips and _shoots() and _steady > 0.0


## The place under the crosshair, so that the barrel lies on the way of the shot. Call it again as long as aims() is true.
func aim_at(place: Vector3) -> void:
	_target = place


## Turn and rise of the line from a place of the body to the target, or of the camera if there is none.
func _line_of_sight(from: Vector3) -> Vector2:
	var way := _target - to_global(from) if _target.is_finite() else Vector3.ZERO
	if way.length() < 1.2:
		return _aim
	var line := Vector2(atan2(-way.x, -way.z), atan2(way.y, Vector2(way.x, way.z).length()))
	return line if absf(wrapf(line.x - _aim.x, -PI, PI)) < 0.8 and absf(line.y - _aim.y) < 0.6 else _aim


## Direction of sight for the body, which has not turned all the way yet.
func _sight(from: Vector3) -> Basis:
	var line := _line_of_sight(from)
	return Basis(Vector3.UP, clampf(wrapf(line.x - rotation.y, -PI, PI), -1.5, 1.5)) * Basis(Vector3.RIGHT, line.y)


func _pose_weapon(delta: float) -> void:
	_steady -= delta
	if _steady <= 0.0 and _raised < 0.05:
		_target = Vector3.INF
	_carry = _damp(_carry, 1.0 if _grips and not _riding and _point_for <= 0.0 else 0.0, 13.0, delta)
	_raised = _damp(_raised, 1.0 if aims() and not _riding else 0.0, 34.0 if _steady > 0.0 else 7.0, delta)
	_holds = 0.0
	var weight := _carry * (1.0 - _seat)
	if weight > 0.01 and _tool != null:
		match _style:
			"pistol":
				_pose_pistol(weight)
			"crossbow":
				_pose_crossbow(weight)
			_:
				_pose_blade(weight)
		_keep_clear(weight * (1.0 - _raised))
	_close_fingers()


## Lifted knees do not go through what the hand carries: the hand moves aside.
func _keep_clear(weight: float) -> void:
	const NEAR := 0.075 + 0.085 # of the thigh and of the grip
	var hand := Bone.HAND_R
	var tool := _globals[hand].basis * _tool.basis
	for round in 2:
		var grip := _globals[hand] * _tool.position
		var ends := [grip, grip - tool.y * 0.10 + tool.z * 0.05] if _shoots() else [grip + tool.z * 0.13, grip - tool.z * 0.22]
		var aside := Vector3.ZERO
		for thigh: int in [Bone.THIGH_R, Bone.THIGH_L]:
			var pair := Geometry3D.get_closest_points_between_segments(ends[0], ends[1], _globals[thigh].origin, _globals[thigh + 1].origin)
			var gap := pair[0] - pair[1]
			var lacks := NEAR - gap.length()
			if lacks > 0.0:
				aside += Vector3(maxf(gap.x, 0.02), maxf(gap.y, 0.0), gap.z).normalized() * lacks # to the right and up, never between the legs
		if aside == Vector3.ZERO:
			return
		_bend_arm(0, _globals[hand].origin + aside * weight, _globals[hand].basis, _globals[hand - 1].origin - _globals[hand - 2].origin.lerp(_globals[hand].origin, 0.5), 1.0)


## Weight of what else the arm does: placing things, eating, gathering.
func _busy() -> float:
	return _action_weight if not _last_action in FIGHTING else 0.0


## 0 to 1 to 0 with the recoil of a shot.
func _kick() -> float:
	return _curve([0, 0, 0.20, 0, 0.30, 1, 0.62, 0.12, 1, 0]) if _last_action == "shoot" else 0.0


func _set_arm(i: int, upper: Basis, fore: Basis, hand: Basis, weight: float) -> void:
	var first := Bone.UPPER_ARM_R + i * 3
	_set_bone(first, Transform3D(_toward(_globals[first].basis, upper, weight), _globals[first].origin))
	_set_bone(first + 1, Transform3D(_toward(_globals[first + 1].basis, fore, weight), _child(first + 1, Basis.IDENTITY).origin))
	_set_bone(first + 2, Transform3D(_toward(_globals[first + 2].basis, hand, weight), _child(first + 2, Basis.IDENTITY).origin))


## Brings the wrist to a place of the body; the elbow bends towards `out`.
func _bend_arm(i: int, wrist: Vector3, hand: Basis, out: Vector3, weight: float) -> void:
	var shoulder := _globals[Bone.UPPER_ARM_R + i * 3].origin
	var way := wrist - shoulder
	var distance := clampf(way.length(), 0.12, (UPPER + FORE) * 0.995)
	way = way.normalized()
	out = (out - way * out.dot(way)).normalized()
	var along := (UPPER * UPPER + distance * distance - FORE * FORE) / (2.0 * distance)
	var elbow := shoulder + way * along + out * sqrt(maxf(UPPER * UPPER - along * along, 0.0))
	_set_arm(i, _limb_basis(elbow - shoulder, -out), _limb_basis(shoulder + way * distance - elbow, -out), hand, weight)


## Carried at the side with a bent elbow, or stretched to where the player looks.
func _pose_pistol(weight: float) -> void:
	weight *= (1.0 - _swim) * (1.0 - _busy())
	var kick := _kick()
	var swing := -cos(TAU * (_phase - 0.04)) * _move
	var first := Bone.UPPER_ARM_R
	var body := _globals[Bone.CHEST].basis
	var lean := _tool.rotation.x
	# Carried: the upper arm hangs, the forearm points ahead and a little down. While running higher and further out,
	# so that the thigh does not touch it.
	var pitch := 0.10 + swing * lerpf(0.10, 0.26, _run) + sin(_time * 1.9 + 0.6) * 0.015 + _air * 0.25
	var elbow := 0.98 + 0.62 * _run + swing * 0.08 + _air * 0.4
	var upper := body * Basis(Vector3.BACK, 0.36 + _air * 0.2 + _run * 0.22) * Basis(Vector3.RIGHT, pitch)
	var fore := upper * Basis(Vector3.UP, 0.10 - 0.56 * _run) * Basis(Vector3.RIGHT, elbow)
	var hand := fore * Basis(Vector3.UP, 0.30 * _run) * Basis(Vector3.RIGHT, -0.34 + 0.22 * _run - pitch - elbow - lean)
	if _run > 0.01: # upright, although the elbow is out
		var barrel := hand * _tool.basis
		hand = _toward(hand, Basis.looking_at(-barrel.z, body.y) * _tool.basis.inverse(), _run * 0.75)
	# Raised: along the line of sight, and the whole arm gives way with the shot.
	var sight := _sight(_globals[first].origin + Vector3(0, 0.06, 0))
	var up_arm := sight * Basis(Vector3.UP, -0.30) * Basis(Vector3.RIGHT, PI * 0.5 - 0.30 - kick * 0.20)
	var up_fore := sight * Basis(Vector3.UP, 0.02) * Basis(Vector3.RIGHT, PI * 0.5 - 0.04 + kick * 0.26)
	var up_hand := sight * Basis(Vector3.RIGHT, kick * 0.17 - lean)
	_set_arm(0, _toward(upper, up_arm, _raised), _toward(fore, up_fore, _raised), _toward(hand, up_hand, _raised), weight)


## Carried upright beside the shoulder; for a shot the stock comes to the shoulder and the other hand below the front.
func _pose_crossbow(weight: float) -> void:
	weight *= (1.0 - _swim) * (1.0 - _busy())
	var kick := _kick()
	var swing := -cos(TAU * (_phase - 0.04)) * _move
	var body := _globals[Bone.CHEST].basis
	var shoulder := _globals[Bone.UPPER_ARM_R].origin
	var lie := _tool.transform
	var breath := sin(_time * 1.9 + 0.6)
	var carried := body * Basis(Vector3.UP, -0.10 + swing * 0.05) * Basis(Vector3.RIGHT, 0.62 + 0.10 * _run + swing * lerpf(0.04, 0.12, _run) + breath * 0.012 + _air * 0.12)
	var grip := shoulder + body * Vector3(0.055 + 0.07 * _run, -0.285 + 0.09 * _run + 0.004 * breath + 0.03 * _air + absf(swing) * 0.012, -0.205 - swing * lerpf(0.015, 0.045, _run))
	var sight := _sight(shoulder + Vector3(0, 0.02, 0))
	var raised := sight * Basis(Vector3.RIGHT, kick * 0.09)
	var ready := shoulder + sight * Vector3(-0.055, -0.115 + kick * 0.008, -0.265 + kick * 0.045)
	var tool := _toward(carried, raised, _raised)
	grip = grip.lerp(ready, _raised)
	var hand := tool * lie.basis.inverse()
	_bend_arm(0, grip - hand * lie.origin, hand, (body * Vector3(0.80, -0.65, 0.35)).normalized(), weight)
	if _raised > 0.01 and _tool.mesh != null and _tool.mesh.has_meta("support"):
		_support(grip + tool * (_tool.mesh.get_meta("support") as Vector3), tool, 0.036, weight * _raised)


## The left hand holds something from below: the palm looks up, the fingers go across and close around it.
func _support(at: Vector3, tool: Basis, thick: float, weight: float) -> void:
	var palm := Basis(tool.y, (tool * Vector3(-0.90, 0.0, 0.43)).normalized(), Vector3.ZERO)
	palm.z = palm.x.cross(palm.y)
	_bend_arm(1, at - palm * Vector3(0.030 + thick, -0.062, 0.0), palm, (_globals[Bone.CHEST].basis * Vector3(-0.45, -0.85, 0.10)).normalized(), weight)
	_holds = weight


## Blades and the spear: low beside the body when nothing happens, up when running. In a blow the edge leads.
func _pose_blade(weight: float) -> void:
	var way: Dictionary = CARRIED[_style]
	var now := func(key: String) -> float: return lerpf(way[key][0], lerpf(way[key][1], way[key][2], _run), _move)
	var lie := _tool.transform.basis
	var body := _globals[Bone.CHEST].basis
	var swing := -cos(TAU * (_phase - 0.04)) * _move
	var pitch: float = now.call("pitch") + swing * now.call("swing") + sin(_time * 1.9 + 0.6) * 0.015 + _air * 0.35
	var elbow: float = now.call("elbow") + swing * 0.12 * _run + _air * 0.35
	var upper := body * Basis(Vector3.BACK, now.call("spread") + _air * 0.30) * Basis(Vector3.RIGHT, pitch)
	var fore := upper * Basis(Vector3.UP, 0.12 - 0.62 * _run * _move) * Basis(Vector3.RIGHT, elbow)
	var rise: float = now.call("rise") + swing * 0.5 * now.call("swing") + _air * (0.45 if _style == "blade" else -0.15)
	var hand := Basis(Vector3.UP, now.call("turn")) * Basis(Vector3.RIGHT, rise) * lie.inverse()
	var free := weight * (1.0 - _action_weight)
	_set_arm(0, upper, fore, hand, free * (1.0 - _swim))
	if _swim > 0.01: # it goes on along the forearm, away from the body
		var wrist := Bone.UPPER_ARM_R + 2
		var trailing := _globals[wrist - 1].basis.orthonormalized() * Basis(Vector3.RIGHT, -1.05) * lie.inverse()
		_set_bone(wrist, Transform3D(_toward(_globals[wrist].basis, trailing, free * _swim), _globals[wrist].origin))
	if _action_weight > 0.01 and _last_action == "stab":
		_pose_thrust(weight * _action_weight)
	if _action_weight > 0.01 and EDGE.has(_last_action):
		var wrist := Bone.UPPER_ARM_R + 2
		var roll: float = EDGE[_last_action] * _curve([0, 0.2, 0.22, 1, 0.70, 1, 1, 0])
		_set_bone(wrist, Transform3D(_globals[wrist].basis.orthonormalized() * Basis(lie.z.normalized(), roll * _action_weight), _globals[wrist].origin))


## Both hands bring the spear straight ahead along the line of sight. The left one guides it, the shaft slides through.
func _pose_thrust(weight: float) -> void:
	var shoulder := _globals[Bone.UPPER_ARM_R].origin
	var other := _globals[Bone.UPPER_ARM_L].origin
	var sight := _sight(shoulder.lerp(other, 0.5) + Vector3(0, -0.12, 0))
	var out := _curve([0, 0.10, 0.26, -0.13, 0.40, 0.42, 0.60, 0.40, 1, 0.12]) # of the right hand, ahead of the shoulder
	var grip := shoulder + sight * Vector3(-0.06, -0.20 + maxf(out, 0.0) * 0.18, -out)
	var tool := sight * Basis(Vector3.UP, 0.05)
	var hand := tool * _tool.basis.inverse()
	_bend_arm(0, grip - hand * _tool.position, hand, (_globals[Bone.CHEST].basis * Vector3(0.75, -0.45, 0.50)).normalized(), weight)
	var ahead := maxf(sight.z.dot(grip - other) + 0.30, 0.13) # at least a hand in front of the right one
	_support(grip - tool.z * clampf(ahead, 0.13, 0.42), tool, 0.018, weight * (1.0 - smoothstep(0.62, 0.95, _action_time)))


## After everything else has moved the hand.
func _close_fingers() -> void:
	var closed: Array = ON_TRIGGER if _shoots() else FIST
	for i in 3:
		var bone := Bone.INDEX_R + i
		var pose := _child(bone, Basis.from_euler(closed[i] * _carry))
		if bone == Bone.THUMB_R:
			pose.origin += _globals[Bone.HAND_R].basis * (THUMB_ROOT if _shoots() else THUMB_FIST) * _carry
		_set_bone(bone, pose)
	for i in 2:
		var turn: Vector3 = FIST[i + 1] * Vector3(1.0, -1.0, -1.0) * _holds
		_set_bone(Bone.FINGERS_L + i, _child(Bone.FINGERS_L + i, Basis.from_euler(turn)))


static func _toward(from: Basis, to: Basis, weight: float) -> Basis:
	return from.orthonormalized().slerp(to.orthonormalized(), clampf(weight, 0.0, 1.0))


# --- Pointing a tool ------------------------------------------------------------------------

var _point := 0.0 ## 1 = the right arm holds its tool towards _point_at
var _point_for := 0.0 # seconds
var _point_at := Vector3.ZERO


## Holds the tool in the hand towards a place in the world. Call it again as long as it lasts.
func point(at: Vector3) -> void:
	_point_at = at
	_point_for = 0.15
	_face_aim = maxf(_face_aim, 0.3)


## What is in the right hand, for the place of its tip; null before there was anything.
func tool_node() -> MeshInstance3D:
	return _tool


func _point_arm(delta: float) -> void:
	_point_for -= delta
	_point = _damp(_point, 1.0 if _point_for > 0.0 and not _riding else 0.0, 14.0, delta)
	var first := Bone.UPPER_ARM_R
	var shoulder := _globals[first].origin
	var goal := to_local(_point_at) - shoulder + Vector3(0, 0.10, 0) # the tool hangs below the hand
	goal.z = minf(goal.z, -0.35 * Vector2(goal.x, goal.y).length()) # never backwards through the body
	goal = goal.normalized()
	var way := goal * 0.33 + Vector3(-0.03, -0.12, 0)
	var distance := way.length()
	way /= distance
	var out := Vector3(0.75, -0.65, 0.25) # the elbow points down and out
	out = (out - way * out.dot(way)).normalized()
	var along := (UPPER * UPPER + distance * distance - FORE * FORE) / (2.0 * distance)
	var elbow := shoulder + way * along + out * sqrt(maxf(UPPER * UPPER - along * along, 0.0))
	var wrist := shoulder + way * distance
	_set_bone(first, Transform3D(_globals[first].basis.orthonormalized().slerp(_limb_basis(elbow - shoulder, -out).orthonormalized(), _point), shoulder))
	_set_bone(first + 1, Transform3D(_globals[first + 1].basis.orthonormalized().slerp(_limb_basis(wrist - elbow, -out).orthonormalized(), _point), _child(first + 1, Basis.IDENTITY).origin))
	var hum := Vector3(sin(_time * 71.0), sin(_time * 57.0), 0) * 0.012 if _point_for > 0.0 else Vector3.ZERO
	var hand := Basis.looking_at(goal, Vector3.UP) * Basis.from_euler(hum) * Basis(Vector3.RIGHT, -_tool.rotation.x if _tool else 0.0)
	_set_bone(first + 2, Transform3D(_globals[first + 2].basis.orthonormalized().slerp(hand, _point), _child(first + 2, Basis.IDENTITY).origin))


## 1 is solid, 0 is invisible. The shadow always stays.
func set_opacity(value: float) -> void:
	_material.set_shader_parameter("opacity", value)
	if _grips:
		(_tool.mesh.surface_get_material(0) as ShaderMaterial).set_shader_parameter("opacity", value)
	_body.cast_shadow = (GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if value < 0.02
		else GeometryInstance3D.SHADOW_CASTING_SETTING_ON)


## at: feet position, aim: camera yaw and pitch.
func animate(delta: float, at: Vector3, velocity: Vector3, grounded: bool, wish: Vector3, aim: Vector2) -> void:
	delta = minf(delta, 0.1)
	if delta <= 0.0:
		return
	_time += delta
	_aim = aim
	global_position = at
	_seat = _pose["on"] if _riding and not _pose.is_empty() else _damp(_seat, 0.0, 12.0, delta)
	if _riding and not _pose.is_empty():
		var seat: Transform3D = _pose["seat"]
		global_transform = Transform3D(seat.basis, seat.origin - seat.basis.y * 0.77)
		_turn = 0.0
		velocity = Vector3.ZERO
	else:
		_update_facing(delta, wish, aim.x)

	var local := Basis(Vector3.UP, -rotation.y) * velocity
	var flat := Vector3(local.x, 0, local.z)
	var speed := flat.length()
	_update_state(delta, velocity, speed, grounded)

	var pelvis := _pelvis_pose(speed)
	var chest := _chest_pose(aim.x)
	var feet := _foot_targets(delta, flat, speed)
	pelvis.origin.y += _pelvis_ground * (1.0 - _seat) + _squash
	if _swim > 0.01:
		pelvis = pelvis.interpolate_with(_swim_pelvis(), _swim)
		chest = chest.slerp(Basis.from_euler(Vector3(0.22 * _prone, sin(_stroke * TAU) * 0.38 * _prone, 0)), _swim)
		for i in 2:
			feet[i] = feet[i].interpolate_with(_swim_foot(i, pelvis), _swim)
	if _seat > 0.01 and _riding: # astride, with the feet in the stirrups
		for i in 2:
			var side := 1.0 - 2.0 * i
			var place := to_local(_pose["feet"][i]) + Vector3(0, ANKLE.y, 0.02)
			feet[i] = feet[i].interpolate_with(Transform3D(Basis(Vector3.UP, -side * 0.25) * Basis(Vector3.RIGHT, 0.10), place), _seat)

	_set_bone(Bone.HIPS, pelvis)
	_set_bone(Bone.SPINE, _child(Bone.SPINE, Basis.IDENTITY.slerp(chest, 0.45)))
	_set_bone(Bone.CHEST, _child(Bone.CHEST, Basis.IDENTITY.slerp(chest, 0.55)))
	_pose_head(delta, aim, speed)
	for i in 2:
		_pose_leg(i, feet[i])
		_pose_arm(i, aim.y)
		if i == 0 and (_point_for > 0.0 or _point > 0.01):
			_point_arm(delta)
		if _riding and _seat > 0.01:
			_reach(i)
	_pose_weapon(delta)
	_pose_secondary(delta)
	for i in _globals.size():
		var parent := _parents[i]
		_skeleton.set_bone_pose(i, _globals[i] if parent < 0 else _globals[parent].inverse() * _globals[i])
	_update_shadows(feet)


# --- State ----------------------------------------------------------------------------------

func _update_facing(delta: float, wish: Vector3, aim_yaw: float) -> void:
	_face_aim -= delta
	var before := rotation.y
	if wish.length_squared() > 0.01:
		rotation.y = lerp_angle(rotation.y, atan2(-wish.x, -wish.z), 1.0 - exp(-TURN_RATE * delta))
	elif _face_aim > 0.0: # Standing still: turn towards what is being worked on.
		rotation.y = lerp_angle(rotation.y, aim_yaw, 1.0 - exp(-TURN_RATE * delta))
	_turn = _damp(_turn, wrapf(rotation.y - before, -PI, PI) / delta, 10.0, delta)


func _update_state(delta: float, velocity: Vector3, speed: float, grounded: bool) -> void:
	_swim = _damp(_swim, 1.0 if _swims else 0.0, 7.0, delta)
	var steep := velocity.y if _swims else 0.0
	_slope = _damp(_slope, clampf(atan2(steep, maxf(speed, 0.4)), -1.25, 1.0) * smoothstep(0.5, 1.5, absf(steep)), 5.0, delta)
	_prone = _damp(_prone, smoothstep(0.6, 2.4, Vector2(speed, steep).length()), 5.0, delta)
	_stroke = fposmod(_stroke + delta * lerpf(0.55, 0.40 + speed * 0.17, _prone), 1.0)
	if _swims:
		grounded = true # neither walks nor falls
		_phase = 0.0
	_move = _damp(_move, smoothstep(0.3, 2.5, speed) if grounded and not _swims else 0.0, 13.0, delta)
	_run = _damp(_run, smoothstep(5.3, 7.8, speed), 8.0, delta)
	_air = _damp(_air, 0.0 if grounded else 1.0, 24.0 if grounded else 15.0, delta)
	_rise = _damp(_rise, smoothstep(-4.0, 4.5, velocity.y), 14.0, delta)
	_idle_time = 0.0 if speed > 0.3 or not grounded else _idle_time + delta

	# Lean into acceleration and turns.
	var push := (velocity - _last_velocity) / delta
	_last_velocity = velocity
	push = Basis(Vector3.UP, -rotation.y) * Vector3(push.x, 0, push.z)
	var target := Vector2(clampf(push.x * 0.006, -0.22, 0.22), clampf(-push.z * 0.007, -0.22, 0.26))
	target.x -= clampf(_turn * speed * 0.004, -0.16, 0.16)
	_lean = _lean.lerp(target, 1.0 - exp(-7.0 * delta))

	# Landing and jumping squash the whole body through one spring.
	var steps := _steps(delta)
	for step in steps:
		_squash_speed += (-190.0 * _squash - 19.0 * _squash_speed) * delta / steps
		_squash += _squash_speed * delta / steps
	_squash = clampf(_squash, -0.30, 0.07)

	# Gait: advance by distance travelled, so a planted foot never slides.
	if grounded and speed > 0.2 and not _swims:
		var before := _phase
		_phase = fposmod(_phase + speed / _stride(speed) * delta, 1.0)
		for i in 2:
			if fposmod(_phase + i * 0.5, 1.0) < fposmod(before + i * 0.5, 1.0) and speed > 1.0 and _air < 0.5:
				foot_planted.emit(to_global(Vector3(0.09 * (1 - 2 * i), _foot_ground[i], -0.25)))
	_turn_phase += clampf(absf(_turn), 0.0, 9.0) * delta * 0.32

	if _action != "":
		_action_time += delta / ACTION_TIME[_action]
		if _action_time >= 1.0:
			_action = ""
	_action_weight = _damp(_action_weight, 1.0 if _action != "" and _action_time < 0.8 else 0.0, 24.0 if _action != "" else 11.0, delta)


## Metres covered by one full cycle (two steps).
static func _stride(speed: float) -> float:
	return 0.9 + 0.23 * speed


func _duty() -> float:
	return lerpf(0.36, 0.27, _run)


# --- Pose -----------------------------------------------------------------------------------

func _pelvis_pose(speed: float) -> Transform3D:
	var swing := cos(TAU * (_phase - 0.04))
	var bounce := -cos(TAU * 2.0 * (_phase - _duty() * 0.5))
	var idle := 1.0 - _move
	var shift := sin(_time * 0.55) * idle * (1.0 - _air) # Slow weight shift.
	var origin := Vector3(0, 0.86, 0)
	origin.y += -0.014 - 0.022 * _move - 0.02 * _run + bounce * lerpf(0.020, 0.032, _run) * _move
	origin.y += sin(_time * 1.9) * 0.0025 * idle
	origin.x += shift * 0.022 + sin(TAU * _phase) * 0.012 * _move
	origin.z += -_lean.y * 0.10 + 0.02 * _run
	var yaw := swing * lerpf(0.13, 0.20, _run) * _move + shift * 0.03
	var pitch := -_lean.y * 0.45 - lerpf(0.03, 0.12, _run) * _move + _squash * 0.6
	var roll := sin(TAU * _phase) * 0.045 * _move + shift * 0.035 - _lean.x * 0.6
	return Transform3D(Basis.from_euler(Vector3(pitch, yaw, roll)), origin)


## In deep water the surface is 1.3 m above the origin, see player.gd.
func _swim_pelvis() -> Transform3D:
	var bob := sin(_time * 1.7) * 0.03
	var roll := sin(_stroke * TAU) * 0.30 * _prone
	var turn := Basis(Vector3.RIGHT, lerpf(-0.10, -1.34, _prone) + _slope * _prone) * Basis(Vector3.UP, roll)
	return Transform3D(turn, Vector3(0, lerpf(0.86, 1.15, _prone) + bob, lerpf(0.0, 0.30, _prone)))


## Kicks up and down behind the body, or treads water below it.
func _swim_foot(i: int, pelvis: Transform3D) -> Transform3D:
	var side := 1.0 - 2.0 * i
	var kick := sin((_stroke * 3.0 + i * 0.5) * TAU)
	var tread := Transform3D(Basis(Vector3.UP, -side * 0.35) * Basis(Vector3.RIGHT, -0.7), pelvis.origin + Vector3(side * (0.17 + 0.05 * kick), -0.60 + 0.07 * kick, 0.02 - 0.13 * sin((_stroke + i * 0.5) * TAU)))
	var tilt := Basis(Vector3.RIGHT, _slope * _prone)
	var trail := Transform3D(tilt * Basis(Vector3.RIGHT, -2.45), pelvis.origin + tilt * Vector3(side * 0.09, -0.06 + 0.12 * kick, 0.69))
	return tread.interpolate_with(trail, _prone)


## Rotation of the upper body relative to the hips.
func _chest_pose(aim_yaw: float) -> Basis:
	var swing := cos(TAU * (_phase - 0.04))
	var idle := 1.0 - _move
	var yaw := -swing * lerpf(0.26, 0.42, _run) * _move
	var pitch := -_lean.y * 0.7 - lerpf(0.05, 0.13, _run) * _move + _squash * 1.3
	var roll := -sin(_time * 0.55) * 0.045 * idle - _lean.x * 0.4 - sin(TAU * _phase) * 0.04 * _move
	pitch += sin(_time * 1.9) * 0.012 * idle # Breathing.
	pitch += _air * lerpf(-0.16, 0.05, _rise)
	yaw += clampf(_look.x, -0.8, 0.8) * 0.3
	if _raised > 0.01: # turned to the aim, the arm with the pistol or the arm that carries the front a little ahead
		yaw = lerpf(yaw, clampf(wrapf(aim_yaw - rotation.y, -PI, PI), -1.3, 1.3) + (0.16 if _style == "pistol" else -0.52), _raised)
	if _action_weight > 0.01:
		if _last_action in FIGHTING:
			var turn := _fighting_chest(aim_yaw)
			yaw = lerpf(yaw, turn.x, _action_weight)
			pitch += turn.y * _action_weight
		elif _last_action == "place":
			yaw += _curve([0, 0, 0.45, 0.28, 0.75, 0.24, 1, 0]) * _action_weight
			pitch -= _curve([0, 0, 0.45, 0.14, 0.75, 0.12, 1, 0]) * _action_weight
		else:
			yaw += _curve([0, 0, 0.32, -0.45, 0.58, 0.5, 0.75, 0.42, 1, 0]) * _action_weight
			pitch -= _curve([0, 0, 0.32, -0.12, 0.58, 0.42, 0.75, 0.36, 1, 0]) * _action_weight
	return Basis.from_euler(Vector3(pitch, yaw, roll))


func _pose_head(delta: float, aim: Vector2, speed: float) -> void:
	_glance_timer -= delta
	if _glance_timer <= 0.0:
		var relaxed := _idle_time > 4.0 and _glance == Vector2.ZERO
		_glance = Vector2(_random.randf_range(-0.8, 0.8), _random.randf_range(-0.15, 0.25)) if relaxed else Vector2.ZERO
		_glance_timer = _random.randf_range(1.2, 2.2) if relaxed else _random.randf_range(2.0, 4.5)
	if _idle_time < 0.1:
		_glance = Vector2.ZERO
	var yaw := wrapf(aim.x - rotation.y, -PI, PI)
	# Do not twist the neck when the camera looks at the face.
	var weight := smoothstep(2.5, 1.5, absf(yaw))
	var target := Vector2(clampf(yaw, -1.15, 1.15), clampf(aim.y * 0.75, -0.6, 0.5)) * weight + _glance
	_look = _look.lerp(target, 1.0 - exp(-8.0 * delta))
	var chest := _globals[Bone.CHEST].basis
	var wanted := Basis.from_euler(Vector3(_look.y - 0.04 * _move, _look.x, -_lean.x * 0.3))
	_set_bone(Bone.NECK, _child(Bone.NECK, Basis.IDENTITY.slerp(chest.inverse() * wanted, 0.3)))
	var head := _child(Bone.HEAD, Basis.IDENTITY)
	head.basis = wanted
	head.origin.y -= clampf(-_squash, 0.0, 0.2) * 0.12
	_set_bone(Bone.HEAD, head)


## Ankle transforms in model space, with planted feet matched to the ground.
func _foot_targets(delta: float, flat: Vector3, speed: float) -> Array[Transform3D]:
	var result: Array[Transform3D] = []
	var duty := _duty()
	var reach := _stride(speed) * duty * 0.5
	var heading := flat / speed if speed > 0.2 else Vector3.FORWARD
	var lowest := INF
	for i in 2:
		var side := 1.0 - 2.0 * i
		var p := fposmod(_phase + i * 0.5, 1.0)
		var along := 0.0
		var lift := 0.0
		var pitch := 0.0 # Positive raises the toes.
		var planted := 1.0
		if p < duty:
			var t := p / duty
			along = lerpf(reach, -reach, t)
			pitch = 0.26 * smoothstep(0.28, 0.0, t) - lerpf(0.62, 0.8, _run) * smoothstep(0.55, 1.0, t)
		else:
			var t := (p - duty) / (1.0 - duty)
			var tangent := -2.0 * reach / duty * (1.0 - duty) * 0.32
			along = _hermite(-reach, reach, tangent, tangent, t)
			lift = lerpf(0.13, 0.27, _run) * pow(sin(PI * pow(t, 0.75)), 1.3)
			pitch = lerpf(lerpf(-0.62, -0.8, _run) - 0.55 * sin(PI * minf(t * 1.6, 1.0)) * (0.6 + _run), 0.26, smoothstep(0.15, 0.95, t))
			planted = 0.0
		var walking := heading * along + Vector3(side * lerpf(0.088, 0.065, _run), 0, 0.02)
		var standing := Vector3(side * 0.112, 0, -0.035 if i == 0 else 0.03)
		var turning := maxf(sin(TAU * (_turn_phase + i * 0.5)), 0.0) * clampf(absf(_turn) * 0.14, 0.0, 1.0) * (1.0 - _move)
		var ground_at := standing.lerp(walking, _move)
		pitch = pitch * _move - turning * 0.35
		lift = lift * _move + turning * 0.075

		_probe_ground(i, ground_at, delta)
		var height: float = _foot_ground[i]
		lowest = minf(lowest, height)
		var slope := Quaternion(Vector3.UP, (_foot_normal[i] as Vector3).lerp(Vector3.UP, 0.7 * _move * (1.0 - planted)).normalized())
		var splay := Basis(Vector3.UP, -side * lerpf(0.17, 0.05, _move))
		var foot := Basis(slope) * splay
		# Roll over the ball of the foot or the heel, whichever carries the weight.
		var pivot := Vector3(0, 0, BALL_Z if pitch < 0.0 else HEEL_Z)
		var ankle := pivot + Basis(Vector3.RIGHT, pitch) * (Vector3(0, ANKLE.y, 0) - pivot)
		var grounded := Transform3D(foot * Basis(Vector3.RIGHT, pitch),
			ground_at + Vector3.UP * (height + lift) + foot * ankle)
		result.append(grounded.interpolate_with(_air_foot(side), _air))
	_pelvis_ground = _damp(_pelvis_ground, clampf(lowest, -IK_REACH, 0.12) * (1.0 - _air), 14.0, delta)
	return result


## One knee up while rising, legs reaching down for the landing.
func _air_foot(side: float) -> Transform3D:
	var kick := sin(_time * 7.0) * 0.03 * (1.0 - _rise)
	var rise := Vector3(0.10, 0.40, -0.14) if side > 0.0 else Vector3(-0.09, 0.15, 0.20)
	var fall := Vector3(0.14, 0.20 + kick, -0.08) if side > 0.0 else Vector3(-0.15, 0.24 - kick, 0.12)
	var pitch := lerpf(-0.25 if side > 0.0 else -0.35, -0.35 if side > 0.0 else -1.05, _rise)
	return Transform3D(Basis.from_euler(Vector3(pitch, -side * 0.12, 0)), fall.lerp(rise, _rise))


func _probe_ground(i: int, at: Vector3, delta: float) -> void:
	var height := 0.0
	var normal := Vector3.UP
	if _air < 0.6 and is_inside_tree():
		var from := to_global(Vector3(at.x, IK_REACH + 0.05, at.z))
		var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * (IK_REACH * 2.0 + 0.05), 1, _exclude)
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty() and hit.normal.y > 0.5:
			height = hit.position.y - global_position.y
			normal = global_basis.inverse() * hit.normal
	_foot_ground[i] = _damp(_foot_ground[i], height, 22.0, delta)
	_foot_normal[i] = (_foot_normal[i] as Vector3).lerp(normal, 1.0 - exp(-14.0 * delta)).normalized()


func _pose_leg(i: int, foot: Transform3D) -> void:
	var first := Bone.THIGH_R + i * 4
	var hip := _child(first, Basis.IDENTITY).origin
	var to_ankle := foot.origin - hip
	var distance := clampf(to_ankle.length(), 0.18, (THIGH + SHIN) * 0.992)
	var down := to_ankle.normalized()
	var ankle := hip + down * distance
	# The knee bends towards the toes, slightly outwards.
	var pole := foot.basis * Vector3(0.12 * (1 - 2 * i), 0, -1.0)
	pole = (pole + _globals[Bone.HIPS].basis * Vector3.FORWARD * 1.5)
	pole = (pole - down * pole.dot(down)).normalized()
	var cosine := clampf((THIGH * THIGH + distance * distance - SHIN * SHIN) / (2.0 * THIGH * distance), -1.0, 1.0)
	var knee := hip + (down * cosine + pole * sqrt(1.0 - cosine * cosine)) * THIGH
	_set_bone(first, Transform3D(_limb_basis(knee - hip, pole), hip))
	_set_bone(first + 1, Transform3D(_limb_basis(ankle - knee, pole), knee))
	_set_bone(first + 2, Transform3D(foot.basis, ankle))
	# Toes stay flat while the heel lifts.
	var lift := clampf(-asin(clampf(-(foot.basis * Vector3.FORWARD).y, -1.0, 1.0)), -0.75, 0.0)
	var flatten := -lift * 0.85 * (1.0 - _air)
	_set_bone(first + 3, _child(first + 3, Basis(Vector3.RIGHT, flatten)))


## Basis whose -Y axis runs along a limb and whose -Z axis faces the pole.
static func _limb_basis(along: Vector3, pole: Vector3) -> Basis:
	var y := -along.normalized()
	var x := y.cross(-pole).normalized()
	return Basis(x, y, x.cross(y))


## The hand holds the grip of the saddle. An arm that is doing something else lets go.
func _reach(i: int) -> void:
	var side := 1.0 - 2.0 * i
	var weight := _seat * (1.0 - _action_weight)
	var first := Bone.UPPER_ARM_R + i * 3
	var shoulder := _globals[first].origin
	var wrist: Vector3 = shoulder.lerp(to_local(_pose["hands"][i]) + Vector3(0, 0.03, 0.05), 1.0)
	var way := wrist - shoulder
	var distance := clampf(way.length(), 0.12, (UPPER + FORE) * 0.99)
	way = way.normalized()
	var out := Vector3(side * 0.55, -0.75, 0.30) # the elbow points down and out
	out = (out - way * out.dot(way)).normalized()
	var along := (UPPER * UPPER + distance * distance - FORE * FORE) / (2.0 * distance)
	var elbow := shoulder + way * along + out * sqrt(maxf(UPPER * UPPER - along * along, 0.0))
	var upper := _limb_basis(elbow - shoulder, -out).orthonormalized()
	var fore := _limb_basis(shoulder + way * distance - elbow, -out).orthonormalized()
	_set_bone(first, Transform3D(_globals[first].basis.orthonormalized().slerp(upper, weight), shoulder))
	_set_bone(first + 1, Transform3D(_globals[first + 1].basis.orthonormalized().slerp(fore, weight), _child(first + 1, Basis.IDENTITY).origin))
	_set_bone(first + 2, _child(first + 2, Basis.from_euler(Vector3(0.45, 0.1 * side, 0))))


func _pose_arm(i: int, aim_pitch: float) -> void:
	var side := 1.0 - 2.0 * i
	var swing := -cos(TAU * (_phase - 0.04)) * side
	var idle := sin(_time * 1.9 + 0.6) * 0.02 * (1.0 - _move)
	var pitch := swing * lerpf(0.55, 0.85, _run) * _move + lerpf(0.06, -0.12, _run * _move) + idle
	var spread := lerpf(0.15, 0.17, _run) + absf(_squash) * 1.6 - _lean.x * side * 0.25
	var inward := (0.12 + maxf(swing, 0.0) * 0.4 * _run) * _move
	var elbow := lerpf(0.26, lerpf(0.75 + 0.28 * swing, 1.5 + 0.22 * swing, _run), _move)
	var wrist := 0.06

	var flail := sin(_time * 10.0 + i * 1.3) * 0.12 * (1.0 - _rise)
	pitch = lerpf(pitch, lerpf(0.35 + flail, 0.75 * side - 0.05, _rise), _air)
	spread = lerpf(spread, lerpf(1.10 + flail, 0.55, _rise), _air)
	elbow = lerpf(elbow, lerpf(0.55, 0.95, _rise), _air)

	if _swim > 0.01: # crawl: under the body to the hip, over the water to the front; or sculls
		var turn := fposmod(_stroke + i * 0.5, 1.0)
		var pull := smoothstep(0.0, 1.0, turn / 0.6) * 0.5 if turn < 0.6 else 0.5 + 0.5 * smoothstep(0.0, 1.0, (turn - 0.6) / 0.4)
		var scull := sin(_time * 3.2 + i * 0.4)
		var bend := (0.35 + 0.5 * sin(PI * turn / 0.6)) if turn < 0.6 else 1.25 * sin(PI * (turn - 0.6) / 0.4) + 0.2
		pitch = lerpf(pitch, lerpf(0.55 + 0.18 * scull, wrapf(PI * 0.98 - pull * TAU, -PI, PI), _prone), _swim) if _prone < 0.5 else PI * 0.98 - pull * TAU
		spread = lerpf(spread, lerpf(0.95 + 0.22 * scull, 0.16 + (0.35 if turn > 0.6 else 0.0) * sin(PI * clampf((turn - 0.6) / 0.4, 0.0, 1.0)), _prone), _swim)
		elbow = lerpf(elbow, lerpf(0.55, bend, _prone), _swim)
		inward = lerpf(inward, 0.0, _swim)

	if _action_weight > 0.01 and _last_action in FIGHTING:
		var goal := _fighting_arm(i, aim_pitch)
		pitch = lerpf(pitch, goal[0], _action_weight)
		spread = lerpf(spread, goal[1], _action_weight)
		inward = lerpf(inward, goal[2], _action_weight)
		elbow = lerpf(elbow, goal[3], _action_weight)
		wrist = lerpf(wrist, goal[4], _action_weight)
	elif _action_weight > 0.01:
		var w := _action_weight
		var placing := _last_action == "place"
		if i == 0 and placing:
			pitch = lerpf(pitch, _curve([0, 0.5, 0.45, 1.5, 0.75, 1.45, 1, 0.6]) + aim_pitch * 0.5, w)
			elbow = lerpf(elbow, _curve([0, 1.5, 0.45, 0.18, 0.75, 0.2, 1, 0.6]), w)
			spread = lerpf(spread, 0.02, w)
			wrist = lerpf(wrist, _curve([0, 0.2, 0.4, 0.95, 0.75, 0.9, 1, 0.2]), w)
			inward = lerpf(inward, 0.12, w)
		elif i == 0:
			pitch = lerpf(pitch, _curve([0, 1.0, 0.32, 2.65, 0.58, 0.85, 0.75, 0.75, 1, 0.3]) + aim_pitch * 0.4, w)
			elbow = lerpf(elbow, _curve([0, 0.9, 0.32, 1.45, 0.58, 0.22, 0.75, 0.3, 1, 0.4]), w)
			spread = lerpf(spread, _curve([0, 0.3, 0.32, 0.42, 0.58, 0.0, 1, 0.15]), w)
			inward = lerpf(inward, _curve([0, 0, 0.32, -0.1, 0.58, 0.45, 1, 0.1]), w)
		else: # The other arm counterbalances.
			pitch = lerpf(pitch, 0.55 if placing else _curve([0, 0.2, 0.32, 0.85, 0.58, -0.45, 1, 0.0]), w)
			elbow = lerpf(elbow, 1.15, w)

	var upper := Basis(Vector3.BACK, spread * side) * Basis(Vector3.UP, inward * side) * Basis(Vector3.RIGHT, pitch)
	var first := Bone.UPPER_ARM_R + i * 3
	_set_bone(first, _child(first, upper))
	_set_bone(first + 1, _child(first + 1, Basis(Vector3.UP, 0.25 * side) * Basis(Vector3.RIGHT, elbow)))
	_set_bone(first + 2, _child(first + 2, Basis.from_euler(Vector3(wrist, 0.1 * side, -0.08 * side))))


# --- Weapons ----------------------------------------------------------------

## Turn and bow of the chest while a weapon is used. It turns towards the aim also while the legs run another way.
func _fighting_chest(aim_yaw: float) -> Vector2:
	var to_aim := clampf(wrapf(aim_yaw - rotation.y, -PI, PI), -1.3, 1.3)
	match _last_action:
		"slash": # from the right to the left
			return Vector2(to_aim * 0.8 + _curve([0, -0.2, 0.22, -0.62, 0.50, 0.55, 0.72, 0.50, 1, 0]), -_curve([0, 0, 0.22, -0.05, 0.50, 0.22, 1, 0]))
		"slash_back":
			return Vector2(to_aim * 0.8 + _curve([0, 0.2, 0.22, 0.50, 0.50, -0.55, 0.72, -0.48, 1, 0]), -_curve([0, 0, 0.22, 0.10, 0.50, 0.16, 1, 0]))
		"cleave": # a heavy blade: from high on the right down to the left, with the whole body
			return Vector2(to_aim * 0.8 + _curve([0, -0.2, 0.24, -0.80, 0.50, 0.70, 0.76, 0.66, 1, 0]), -_curve([0, 0, 0.24, -0.14, 0.50, 0.34, 0.76, 0.28, 1, 0]))
		"cleave_back": # and from low on the left up to the right
			return Vector2(to_aim * 0.8 + _curve([0, 0.3, 0.24, 0.72, 0.50, -0.66, 0.76, -0.60, 1, 0]), -_curve([0, 0.1, 0.24, 0.26, 0.50, -0.04, 0.76, -0.04, 1, 0]))
		"stab":
			return Vector2(to_aim * 0.8 + _curve([0, 0, 0.26, -0.70, 0.42, 0.45, 0.62, 0.40, 1, 0]), -_curve([0, 0, 0.26, -0.06, 0.42, 0.26, 0.62, 0.22, 1, 0]))
	if _grips:
		return Vector2(to_aim + (0.16 if _style == "pistol" else -0.52), _curve([0, 0, 0.22, -0.01, 0.32, 0.05, 0.6, 0, 1, 0]))
	return Vector2(to_aim - 0.12, _curve([0, 0, 0.22, -0.02, 0.32, 0.10, 0.6, 0, 1, 0])) # shoot: the recoil


## Goal for an arm while a weapon is used: pitch, spread, inward, elbow, wrist. The wrist is what is left so that the weapon
## points where it should: with a wrist of -(pitch + elbow) it lies level.
func _fighting_arm(i: int, aim_pitch: float) -> Array[float]:
	const TOOL := 0.25 # how the tool lies in the hand, see hold()
	var pitch := 0.4
	var spread := 0.12
	var inward := 0.0
	var elbow := 0.9
	var up := 0.0 # where the weapon points
	match _last_action:
		"slash":
			if i == 1:
				return [_curve([0, 0.3, 0.22, 0.75, 0.50, -0.35, 1, 0.0]), 0.35, 0.0, 1.0, 0.1]
			pitch = _curve([0, 1.1, 0.22, 1.95, 0.50, 1.15, 0.72, 0.95, 1, 0.5]) + aim_pitch * 0.7
			inward = _curve([0, -0.4, 0.22, -1.15, 0.50, 0.75, 0.72, 0.85, 1, 0.2])
			elbow = _curve([0, 1.0, 0.22, 1.15, 0.42, 0.12, 0.72, 0.35, 1, 0.5])
			up = _curve([0, 0.8, 0.22, 1.25, 0.42, 0.05, 0.60, -0.25, 1, 0.4]) + aim_pitch * 0.7
		"slash_back":
			if i == 1:
				return [_curve([0, 0.2, 0.22, -0.2, 0.50, 0.6, 1, 0.0]), 0.40, 0.0, 1.1, 0.1]
			pitch = _curve([0, 1.0, 0.22, 1.30, 0.50, 1.45, 0.72, 1.35, 1, 0.5]) + aim_pitch * 0.7
			inward = _curve([0, 0.4, 0.22, 1.05, 0.50, -0.70, 0.72, -0.80, 1, 0.0])
			elbow = _curve([0, 1.0, 0.22, 1.30, 0.42, 0.15, 0.72, 0.30, 1, 0.5])
			up = _curve([0, 0.6, 0.22, 0.55, 0.42, 0.05, 0.60, 0.10, 1, 0.4]) + aim_pitch * 0.7
		"cleave":
			if i == 1:
				return [_curve([0, 0.4, 0.24, 1.10, 0.50, -0.45, 0.76, -0.40, 1, 0.0]), 0.42, 0.0, 0.9, 0.1]
			pitch = _curve([0, 1.3, 0.24, 2.55, 0.50, 0.95, 0.76, 0.75, 1, 0.4]) + aim_pitch * 0.7
			inward = _curve([0, -0.3, 0.24, -0.70, 0.50, 0.70, 0.76, 0.80, 1, 0.2])
			elbow = _curve([0, 1.1, 0.24, 1.35, 0.42, 0.10, 0.76, 0.25, 1, 0.5])
			up = _curve([0, 1.0, 0.24, 1.95, 0.42, 0.10, 0.60, -0.60, 0.76, -0.62, 1, 0.1]) + aim_pitch * 0.7
		"cleave_back":
			if i == 1:
				return [_curve([0, 0.2, 0.24, -0.35, 0.50, 0.75, 1, 0.0]), 0.45, 0.0, 1.0, 0.1]
			pitch = _curve([0, 0.8, 0.24, 0.80, 0.50, 1.70, 0.76, 1.95, 1, 0.5]) + aim_pitch * 0.7
			inward = _curve([0, 0.5, 0.24, 1.00, 0.50, -0.65, 0.76, -0.80, 1, 0.0])
			elbow = _curve([0, 0.8, 0.24, 0.85, 0.42, 0.10, 0.76, 0.35, 1, 0.5])
			up = _curve([0, -0.1, 0.24, -0.35, 0.42, 0.05, 0.60, 0.75, 0.76, 0.85, 1, 0.3]) + aim_pitch * 0.7
		"stab":
			if i == 1: # points ahead, then swings back
				return [_curve([0, 0.4, 0.26, 1.35, 0.42, -0.30, 0.65, -0.35, 1, 0.0]), 0.22, 0.1, _curve([0, 0.6, 0.26, 0.25, 0.42, 0.8, 1, 0.4]), 0.0]
			pitch = _curve([0, 0.2, 0.26, -0.55, 0.42, 1.48, 0.60, 1.40, 1, 0.3]) + aim_pitch * _curve([0, 0, 0.26, 0.2, 0.42, 1, 0.6, 1, 1, 0])
			elbow = _curve([0, 1.0, 0.26, 1.95, 0.42, 0.06, 0.60, 0.15, 1, 0.5])
			spread = _curve([0, 0.15, 0.26, 0.30, 0.42, 0.0, 1, 0.12])
			inward = _curve([0, 0, 0.26, 0.05, 0.42, -0.30, 0.6, -0.26, 1, 0])
			up = aim_pitch + 0.03
		"shoot" when _grips: # the arms that hold it: _pose_pistol(), _pose_crossbow()
			return [0.35, 0.22, 0.10, 0.75, 0.1]
		"shoot":
			var kick := _curve([0, 0, 0.22, 0, 0.32, 1, 0.60, 0.1, 1, 0])
			if i == 1: # carries the front
				return [1.22 + aim_pitch + kick * 0.10, 0.0, 0.62, 0.42, -0.2]
			pitch = 1.05 + aim_pitch + kick * 0.05
			elbow = 0.42 + kick * 0.45
			inward = 0.14
			spread = 0.04
			up = aim_pitch + kick * 0.22
	return [pitch, spread, inward, elbow, clampf(up - pitch - elbow - TOOL, -2.3, 0.7)]


## Antenna, backpack and bedroll trail behind on springs.
func _pose_secondary(delta: float) -> void:
	var pack := _child(Bone.PACK, Basis.IDENTITY)
	var drift := _spring("pack", pack.origin, 420.0, 17.0, 0.028, delta)
	pack.origin += Vector3(drift.x * 0.3, drift.y, maxf(drift.z, 0.0) * 0.3)
	pack.basis = pack.basis * Basis.from_euler(Vector3(-drift.y * 1.8, 0, -drift.x * 1.8))
	_set_bone(Bone.PACK, pack)
	var roll := _child(Bone.ROLL, Basis.IDENTITY)
	drift = _spring("roll", roll.origin, 300.0, 13.0, 0.022, delta)
	roll.origin += Vector3(0, maxf(drift.y, -0.008), 0)
	roll.basis = roll.basis * Basis.from_euler(Vector3(drift.z * 3.0, 0, -drift.x * 4.0))
	_set_bone(Bone.ROLL, roll)

	var base := _child(Bone.ANTENNA, Basis.IDENTITY)
	drift = _spring("antenna", base * Vector3(0, 0.17, 0), 260.0, 7.0, 0.085, delta)
	var bend := base.basis.inverse() * drift * 5.0
	var tilt := Basis.from_euler(Vector3(bend.z, 0, -bend.x) * 0.55)
	_set_bone(Bone.ANTENNA, Transform3D(base.basis * tilt, base.origin))
	_set_bone(Bone.ANTENNA_TIP, _child(Bone.ANTENNA_TIP, tilt))


## Offset of a damped point mass that hangs on `anchor` (model space), at most `limit` away.
func _spring(id: String, anchor: Vector3, stiffness: float, damping: float, limit: float, delta: float) -> Vector3:
	var at := to_global(anchor)
	if not _springs.has(id) or (_springs[id][2] as Vector3).distance_to(at) > 1.5:
		_springs[id] = [at, Vector3.ZERO, at]
	var state: Array = _springs[id]
	var position_now: Vector3 = state[0]
	var velocity: Vector3 = state[1]
	var previous: Vector3 = state[2]
	var steps := _steps(delta)
	var h := delta / steps
	var anchor_velocity := (at - previous) / delta
	for step in steps:
		var target := previous.lerp(at, (step + 1.0) / steps)
		# A little of the drag is against the still air, so parts trail at speed.
		velocity += (stiffness * (target - position_now) - damping * (velocity - anchor_velocity * 0.8)) * h
		position_now += velocity * h
	var offset := (position_now - at).limit_length(limit)
	state[0] = at + offset
	state[1] = velocity
	state[2] = at
	return global_basis.inverse() * offset


# --- Helpers -------------------------------------------------------------------------------

func _set_bone(bone: int, pose: Transform3D) -> void:
	_globals[bone] = pose


## Rest position carried by the parent, with a rotation relative to it.
func _child(bone: int, turn: Basis) -> Transform3D:
	return _globals[_parents[bone]] * Transform3D(turn, _offsets[bone])


static func _damp(from: float, to: float, rate: float, delta: float) -> float:
	return lerpf(from, to, 1.0 - exp(-rate * delta))


static func _steps(delta: float) -> int:
	return maxi(ceili(delta * 150.0), 1)


static func _hermite(a: float, b: float, ta: float, tb: float, t: float) -> float:
	var t2 := t * t
	var t3 := t2 * t
	return a * (2 * t3 - 3 * t2 + 1) + ta * (t3 - 2 * t2 + t) + b * (3 * t2 - 2 * t3) + tb * (t3 - t2)


## Smooth value at the current action time from [time, value, time, value, ...].
func _curve(keys: Array) -> float:
	var t := _action_time if _action != "" else 1.0
	for i in range(2, keys.size(), 2):
		if t <= keys[i]:
			return lerpf(keys[i - 1], keys[i + 1], smoothstep(keys[i - 2], keys[i], t))
	return keys[-1]


func _build_skeleton() -> void:
	_skeleton = Skeleton3D.new()
	var skin := Skin.new()
	var names: Array = Bone.keys()
	for i in PlayerMesh.BONES.size():
		var parent: int = PlayerMesh.BONES[i][0]
		var at: Vector3 = PlayerMesh.BONES[i][1]
		_skeleton.add_bone(names[i])
		_skeleton.set_bone_parent(i, parent)
		_parents.append(parent)
		_offsets.append(at - PlayerMesh.BONES[parent][1] if parent >= 0 else at)
		_skeleton.set_bone_rest(i, Transform3D(Basis.IDENTITY, _offsets[i]))
		skin.add_bind(i, Transform3D(Basis.IDENTITY, -at))
		_globals.append(Transform3D(Basis.IDENTITY, at))
	_skeleton.reset_bone_poses()
	add_child(_skeleton)

	_material = ShaderMaterial.new()
	_material.shader = load("res://shaders/player/character.gdshader")
	for map in ["albedo", "normal", "orm"]:
		_material.set_shader_parameter("cloth_" + map, Mats.texture("fabric", map))
	for map in ["albedo", "orm"]:
		_material.set_shader_parameter("shell_" + map, Mats.texture("metal", map))
	_body = MeshInstance3D.new()
	_body.mesh = PlayerMesh.get_mesh()
	_body.skin = skin
	_body.material_override = _material
	_body.layers = MODEL_LAYER
	_body.extra_cull_margin = 0.5
	_skeleton.add_child(_body)
	_body.skeleton = NodePath("..")


# --- Contact shadows -----------------------------------------------------------------------

## One wide blob under the body and a tight one under each foot. Decals on Forward+,
## flat quads elsewhere.
func _build_shadows() -> void:
	var sizes := [Vector2(0.95, 0.95), Vector2(0.24, 0.42), Vector2(0.24, 0.42)]
	for size: Vector2 in sizes:
		var blob: Node3D
		if Gfx.is_forward():
			var decal := Decal.new()
			var fade := Gradient.new()
			fade.set_color(0, Color(0.02, 0.015, 0.06, 1.0))
			fade.set_color(1, Color(0.02, 0.015, 0.06, 0.0))
			fade.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC
			var texture := GradientTexture2D.new()
			texture.gradient = fade
			texture.fill = GradientTexture2D.FILL_RADIAL
			texture.fill_from = Vector2(0.5, 0.5)
			texture.fill_to = Vector2(1.0, 0.5)
			decal.texture_albedo = texture
			decal.size = Vector3(size.x, 0.5, size.y)
			decal.cull_mask = 0xFFFFF & ~MODEL_LAYER
			decal.normal_fade = 0.3
			blob = decal
		else:
			var quad := MeshInstance3D.new()
			var plane := PlaneMesh.new()
			plane.size = size
			quad.mesh = plane
			var material := ShaderMaterial.new()
			material.shader = load("res://shaders/player/character_shadow.gdshader")
			quad.material_override = material
			quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			blob = quad
		blob.top_level = true
		add_child(blob)
		_blobs.append(blob)


func _update_shadows(feet: Array[Transform3D]) -> void:
	# In the air only the wide blob stays, found with a longer ray, and shows where you land.
	var from := global_position + Vector3.UP * 0.5
	var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 7.0, 1, _exclude)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	_blobs[0].visible = not hit.is_empty()
	if not hit.is_empty():
		var height := maxf(global_position.y - hit.position.y, 0.0)
		_place_blob(0, hit.position, hit.normal, 0.5 * clampf(1.0 - height / 6.0, 0.0, 1.0))
	for i in 2:
		var ankle := feet[i].origin
		var above: float = ankle.y - ANKLE.y - _foot_ground[i]
		var strength := 0.6 * (1.0 - _air) * clampf(1.0 - above / 0.2, 0.0, 1.0)
		_blobs[i + 1].visible = strength > 0.02
		if strength > 0.02:
			var ground := to_global(Vector3(ankle.x, _foot_ground[i], ankle.z) + feet[i].basis * Vector3(0, 0, -0.045))
			_place_blob(i + 1, ground, (global_basis * _foot_normal[i]).normalized(), strength)


func _place_blob(i: int, at: Vector3, normal: Vector3, strength: float) -> void:
	var blob := _blobs[i]
	if normal.is_zero_approx(): # the ray began inside of something, for one frame after being put elsewhere
		normal = Vector3.UP
	blob.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, normal)) * Basis(Vector3.UP, rotation.y), at + normal * 0.012)
	if blob is Decal:
		(blob as Decal).modulate = Color(1, 1, 1, strength)
	else:
		((blob as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("strength", strength)
