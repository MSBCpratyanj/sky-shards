extends Node
## What the machines show: power, how full they are, and their moving pieces. energy.gd owns this node
## and says once a second how each device is doing (`tell`); nothing here changes the game.
##
## Pieces move inside the shader: a device that moves has a material of its own with up to five poses,
## all others share one per state (see look.gd). Only what works and stands near the player moves.

const Shapes = preload("res://scripts/machines/machine_shapes.gd")
const Look = preload("res://scripts/machines/look.gd")
const Energy = preload("res://scripts/machines/energy_models.gd")
const Utility = preload("res://scripts/machines/utility_models.gd")

const REACH := 40.0
## Seconds until a machine runs at full speed, and until it stands still.
const EASE := 1.2
const OWN := ["relay", "crusher", "harvester", "purifier", "garden_bed", "crystal_bench"]
## The path of the harvester's claw: part of the round, turn, height, distance from the turret.
const ARM := [[0.0, 0.0, 1.38, 0.38], [0.15, 0.5, 1.30, 0.80], [0.28, 0.5, 0.66, 0.86], [0.36, 0.5, 0.66, 0.86], [0.50, 0.5, 1.50, 0.55], [0.70, PI, 1.50, 0.46], [0.80, PI, 1.42, 0.46], [1.0, TAU, 1.38, 0.38]]
const ARM_SECONDS := 8.0

var player: Node3D
var _all := {} # device -> Record
var _wait := 0.0
var _wind_turn := 0.0
var _wind_looks := {} # level -> material, shared by all wind catchers
var _sun_looks := {} # [turn, power, level] -> material, shared by all leaves that look the same way
var _sun := Vector3(0.3, 0.8, 0.5)
var _bloom := 1.0


class Record:
	var part := ""
	var meshes: Array[MeshInstance3D] = []
	var own: ShaderMaterial
	var power := -1.0
	var full := 0.0
	var work := 0.0
	var shown := -1.0 # how full the moving pieces show it, which follows `full`
	var speed := 0.0 # 0 = stands still, 1 = runs
	var phase := 0.0 # seconds that it has run
	var near := true


func add(device: Node3D, more: Array[MeshInstance3D] = []) -> void:
	var record := Record.new()
	record.part = device.get_meta("part")
	record.meshes = [device.get_node("Visual") as MeshInstance3D]
	if Shapes.has(record.part):
		record.meshes[0].mesh = Shapes.world_mesh(record.part, device.get_meta("style"))
	record.meshes.append_array(more)
	if record.part in OWN:
		record.own = Look.fresh()
		record.phase = fposmod(device.global_position.x * 3.7 + device.global_position.z * 1.3, 8.0) if record.part != "harvester" else 0.0
		record.meshes[0].set_surface_override_material(0, record.own)
	_all[device] = record


func forget(device: Variant) -> void:
	_all.erase(device)


## How a device is doing. power: 0 = dead, 1 = plenty. full: gauges. work: whether it runs now.
func tell(device: Node3D, power: float, full: float, work: bool) -> void:
	var record: Record = _all.get(device)
	if record == null:
		return
	power = roundf(power * 4.0) / 4.0
	if is_equal_approx(record.power, power) and is_equal_approx(record.full, full) and record.work == float(work):
		return
	record.power = power
	record.full = full
	record.work = float(work)
	if record.shown < 0.0:
		record.shown = full
		if record.own != null:
			_pose(record)
	_dress(device, record)


## Whether the pieces of a device are moving at this moment.
func moving(device: Node3D) -> bool:
	return _all.has(device) and _all[device].speed > 0.0


## Where the moving pieces are, for tests.
func poses(device: Node3D) -> PackedVector4Array:
	return (_all[device].meshes[0].get_surface_override_material(0) as ShaderMaterial).get_shader_parameter("pose")


func _dress(device: Node3D, record: Record) -> void:
	var first := 0
	if record.own != null:
		Look.dress(record.own, record.power, record.full, record.work)
		first = 1
	elif record.part == "wind_catcher":
		if not _wind_looks.has(record.full):
			_wind_looks[record.full] = Look.fresh()
			Look.dress(_wind_looks[record.full], 1.0, record.full, 1.0)
		record.meshes[0].set_surface_override_material(0, _wind_looks[record.full])
		first = 1
	elif record.part == "sun_leaf":
		var key := [snappedf(device.global_rotation.y, 0.01), record.power, record.full]
		if not _sun_looks.has(key):
			_sun_looks[key] = Look.fresh()
			Look.dress(_sun_looks[key], record.power, record.full, 1.0)
			_turn_leaves(key)
		record.meshes[0].set_surface_override_material(0, _sun_looks[key])
		first = 1
	for i in range(first, record.meshes.size()):
		if is_instance_valid(record.meshes[i]):
			record.meshes[i].set_surface_override_material(0, Look.shared(record.power, record.full, record.work))


# --- Moving -----------------------------------------------------------------

## wind: 0 calm to 1 storm. sun: the way to it. day: 0 at night and under thick clouds, 1 in full light.
func move(delta: float, wind: float, sun: Vector3, day: float) -> void:
	_wait -= delta
	var look_round := _wait <= 0.0
	if look_round:
		_wait = 0.4
		var leaves := false
		for device: Variant in _all.keys():
			if not is_instance_valid(device):
				_all.erase(device)
				continue
			var record: Record = _all[device]
			record.near = player == null or device.global_position.distance_to(player.global_position) < REACH
			leaves = leaves or record.near and record.part == "sun_leaf"
		_sun = _sun.slerp(sun, 0.25) if _sun.dot(sun) > -0.9 else sun
		_bloom = move_toward(_bloom, day, 0.12)
		if leaves:
			for key: Array in _sun_looks:
				_turn_leaves(key)
	var windy := false
	for device: Variant in _all:
		if not is_instance_valid(device):
			continue
		var record: Record = _all[device]
		if not record.near:
			continue
		if record.part == "wind_catcher":
			windy = true
			record.speed = 1.0
			continue
		if record.own == null or record.power < 0.0:
			continue
		var goal := record.work
		if record.speed == 0.0 and goal == 0.0 and is_equal_approx(record.shown, record.full):
			continue
		record.speed = move_toward(record.speed, goal, delta / EASE)
		record.shown = move_toward(record.shown, record.full, delta * 0.5)
		record.phase += delta * record.speed
		_pose(record)
	if windy:
		_wind_turn = fposmod(_wind_turn - delta * (0.7 + 3.0 * wind), TAU)
		var rows := Look.rows([_about(Energy.HUB, Basis(Vector3.BACK, _wind_turn))])
		for level: float in _wind_looks:
			_wind_looks[level].set_shader_parameter("pose", rows)


static func _about(pivot: Vector3, turn: Basis, shift := Vector3.ZERO) -> Transform3D:
	return Transform3D(turn, pivot - turn * pivot + shift)


func _pose(record: Record) -> void:
	var t := record.phase
	var full := record.shown
	var list: Array[Transform3D] = []
	match record.part:
		"relay":
			list = [Transform3D(Basis(Vector3.UP, t * 0.7), Vector3.ZERO)]
		"crusher":
			var shake := Vector3(sin(t * 31.0), absf(sin(t * 23.0)), 0) * 0.006 * record.speed
			list = [_about(Utility.ROLLERS[0], Basis(Vector3.BACK, -t * 1.6)), _about(Utility.ROLLERS[1], Basis(Vector3.BACK, t * 1.6)),
					Transform3D(Basis.IDENTITY, shake),
					Transform3D(Basis.IDENTITY, Vector3(0, -0.11 * (1.0 - full), 0)) if full > 0.0 else Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3(0, 0.12, 0.45))]
		"harvester":
			list = _arm(t / ARM_SECONDS)
			list.append(Transform3D(Basis.IDENTITY, Vector3(0, -0.30 * (1.0 - minf(full * 1.6, 1.0)), 0)))
		"purifier":
			list = [_about(Vector3(0, 1.17, 0), Basis(Vector3.UP, t * 0.9), Vector3(0, 0.03 * sin(t * 1.6) * record.speed, 0)),
					_about(Vector3(0, Utility.WATER_FOOT, 0), Basis.from_scale(Vector3(1, 1.0 - 0.75 * full, 1))),
					_about(Vector3(0, Utility.WATER_FOOT, 0), Basis.from_scale(Vector3(1, 0.25 + 0.75 * full, 1))),
					_about(Vector3(0.30, 0.46, 0.40), Basis(Vector3.BACK, t * 0.8))]
		"garden_bed": # row by row the berries come out
			for i in 3:
				list.append(Transform3D(Basis.IDENTITY, Vector3(0, -0.24 * (1.0 - smoothstep(0.0, 1.0, clampf(full * 3.0 - i, 0.0, 1.0))), 0)))
		"crystal_bench":
			list = [_about(Utility.FOCUS + Vector3(0, 0, -0.06), Basis(Vector3.UP, t * 0.8), Vector3(0, (0.025 * sin(t * 1.5) + 0.03) * record.speed - 0.03, 0))]
	record.own.set_shader_parameter("pose", Look.rows(list))


## The claw reaches out, takes something and drops it into the load bed.
static func _arm(rounds: float) -> Array[Transform3D]:
	var at := fposmod(rounds, 1.0)
	var i := 0
	while i < ARM.size() - 2 and at >= ARM[i + 1][0]:
		i += 1
	var a: Array = ARM[i]
	var b: Array = ARM[i + 1]
	var w := smoothstep(0.0, 1.0, (at - float(a[0])) / (float(b[0]) - float(a[0])))
	var turn := lerpf(a[1], b[1], w)
	if int(floorf(rounds)) % 2 == 1:
		turn = -turn
	var joints := Utility.JOINTS
	var shoulder: Vector3 = joints[1]
	var first := Vector2(joints[2].z - joints[1].z, joints[2].y - joints[1].y)
	var second := Vector2(joints[3].z - joints[2].z, joints[3].y - joints[2].y)
	var goal := Vector2(lerpf(a[3], b[3], w), lerpf(a[2], b[2], w) - shoulder.y)
	var far := clampf(goal.length(), 0.2, first.length() + second.length() - 0.01)
	goal = goal.normalized() * far
	# Angles are measured from straight up towards the front.
	var lean := atan2(goal.x, goal.y) - acos(clampf((first.length_squared() + far * far - second.length_squared()) / (2.0 * first.length() * far), -1.0, 1.0))
	var elbow := Vector2(sin(lean), cos(lean)) * first.length()
	var fore := goal - elbow
	var upper_turn := lean - atan2(first.x, first.y)
	var fore_turn := atan2(fore.x, fore.y) - atan2(second.x, second.y)
	var turret := _about(joints[0], Basis(Vector3.UP, turn))
	var upper := turret * _about(joints[1], Basis(Vector3.RIGHT, upper_turn))
	var lower := upper * _about(joints[2], Basis(Vector3.RIGHT, fore_turn - upper_turn))
	return [turret, upper, lower, lower * _about(joints[3], Basis(Vector3.RIGHT, -fore_turn))]


## The leaves of one look turn towards the sun; at night they close to a bud.
func _turn_leaves(key: Array) -> void:
	var way: Vector3 = Basis(Vector3.UP, -float(key[0])) * _sun
	var height := clampf(asin(clampf(way.y, -1.0, 1.0)), 0.25, 1.3)
	var table := Transform3D(Basis(Vector3.UP, atan2(way.x, way.z)), Vector3.ZERO)
	var pitch := PI * 0.25 - lerpf(0.12, height, _bloom)
	var normal := Vector3(0, sin(PI * 0.25), cos(PI * 0.25))
	var list: Array[Transform3D] = [table]
	for leaf: Array in Energy.LEAVES:
		var fold := Basis(normal, -float(leaf[1]) * 0.85 * (1.0 - _bloom))
		list.append(table * _about(leaf[0], Basis(Vector3.RIGHT, pitch) * fold))
	(_sun_looks[key] as ShaderMaterial).set_shader_parameter("pose", Look.rows(list))
