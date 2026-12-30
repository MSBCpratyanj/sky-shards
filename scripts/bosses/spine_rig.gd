extends "res://scripts/bosses/boss_rig.gd"
## A body without legs whose spine lies on a curve in the court: Sandmaw. The bones s1, s2, ... run from the head to the tail.
## The script of the boss says where the head is and where it looks, and how the rest follows:
## - "stand": it rises out of a hole in the floor (`hole`) and bends over to its head
## - "trail": every part goes where the head has been: leaps, dives, crawling
## Positions are Vector3 in the court.

const DEEP := 3.2 ## metres below the floor; further parts of it lie flat there

var head := Vector3(0, -4, 0)
var facing := Vector3.UP
var hole := Vector2.ZERO
var way := "stand"
var sway := 1.0

var _spine := PackedInt32Array()
var _step := 0.6
var _line := PackedVector3Array() # where each bone is
var _path := PackedVector3Array() # where the head has been, newest first
var _head_look := Vector3.UP


func setup(species: Dictionary) -> void:
	super(species)
	_spine = _chain("s")
	if _spine.size() > 1:
		_step = _rest[_spine[1]].length()
	_line.resize(_spine.size() + 1)
	set_down(Vector2.ZERO)


## At once in the ground at this place.
func set_down(at: Vector2) -> void:
	hole = at
	head = Vector3(at.x, -DEEP, at.y)
	facing = Vector3.UP
	_head_look = facing
	_path.clear()
	for i in _line.size():
		_line[i] = head + Vector3.DOWN * 0.01 * i + Vector3.BACK * _step * i


## Begins to follow the head from where the body is now.
func begin_trail() -> void:
	way = "trail"
	_path.clear()
	for point in _line:
		_path.append(point)


func length() -> float:
	return _step * _spine.size()


## Where the part is that comes `at` metres behind the head.
func along_body(at: float) -> Vector3:
	var i := clampf(at / _step, 0.0, _line.size() - 1.001)
	return _line[int(i)].lerp(_line[int(i) + 1], fmod(i, 1.0))


func _advance(delta: float) -> void:
	super(delta)
	var wanted := facing.normalized()
	var turned := _head_look.lerp(wanted, 1.0 - exp(-14.0 * delta)) # not slerp: it stumbles over almost equal directions
	_head_look = turned.normalized() if turned.length() > 0.2 else wanted
	var want := _line.duplicate()
	if way == "trail":
		if _path.is_empty() or _path[0].distance_to(head) > 0.12:
			_path.insert(0, head)
			if _path.size() > 160:
				_path.resize(160)
		want[0] = head
		var left := _step
		var from := head
		var n := 1
		for point in _path:
			var gap := from.distance_to(point)
			while gap >= left and n < want.size():
				from = from.lerp(point, left / gap)
				want[n] = from
				n += 1
				gap = from.distance_to(point)
				left = _step
			left -= gap
			from = point
			if n >= want.size():
				break
		while n < want.size():
			want[n] = want[n - 1] + (want[n - 1] - want[maxi(n - 2, 0)]).normalized() * _step if n > 1 else want[0] - facing * _step
			n += 1
		_line = want
		return
	# From the head backwards along a soft bow to the hole, then down.
	var foot := Vector3(hole.x, -0.4, hole.y)
	var far := head.distance_to(foot)
	var a := head - _head_look * maxf(far * 0.42, 1.2)
	var b := foot + Vector3.UP * maxf(far * 0.40, 0.8)
	var fine := PackedVector3Array()
	for i in 25:
		fine.append(head.bezier_interpolate(a, b, foot, i / 24.0))
	if head.y < -0.4:
		fine = PackedVector3Array([head])
	var flat := Vector3(-_head_look.x, 0, -_head_look.z).normalized() if Vector2(_head_look.x, _head_look.z).length() > 0.05 else Vector3.BACK
	var last := fine[fine.size() - 1]
	fine.append(Vector3(last.x, minf(last.y, -DEEP + 1.0), last.z))
	fine.append(Vector3(last.x, -DEEP, last.z) + flat * 1.0)
	fine.append(Vector3(last.x, -DEEP, last.z) + flat * 20.0)
	want[0] = head
	var n := 1
	var from := head
	var left := _step
	for point in fine:
		var gap := from.distance_to(point)
		while gap >= left and n < want.size():
			from = from.lerp(point, left / gap)
			want[n] = from
			n += 1
			gap = from.distance_to(point)
			left = _step
		left -= gap
		from = point
	# A slow wave runs through what stands above the floor.
	for i in want.size():
		var free := clampf(want[i].y * 0.4, 0.0, 1.0) * sin(PI * clampf(float(i) / 9.0, 0.0, 1.0)) * sway
		want[i] += Vector3(sin(_time * 1.3 - i * 0.45), 0, cos(_time * 1.05 - i * 0.4)) * 0.22 * free
	var follow := 1.0 - exp(-16.0 * delta)
	for i in _line.size():
		_line[i] = _line[i].lerp(want[i], follow) if i > 0 else head


func _pose_soft() -> void:
	super()
	if _spine.is_empty():
		return
	var body: int = _bones["body"]
	_q[body] = Quaternion.IDENTITY
	_offset[body] = Vector3.ZERO
	skeleton.transform = Transform3D.IDENTITY
	# From the court into the space of the model.
	var court: Node3D = get_parent().court
	var inward := global_transform.affine_inverse() * court.global_transform
	var above := Transform3D(Basis.IDENTITY, _rest[_bones["root"]] + _rest[body])
	var up := Vector3.ZERO
	for i in _spine.size():
		var at := inward * _line[i]
		var ahead := (inward.basis * (_line[i] - _line[i + 1])).normalized()
		if i == 0:
			ahead = (ahead * 0.35 + (inward.basis * _head_look).normalized() * 0.65).normalized()
		if ahead.length() < 0.5:
			ahead = Vector3.UP
		if up == Vector3.ZERO: # the back is away from where it looks when it stands up, and above when it lies
			var level := Vector3(ahead.x, 0, ahead.z)
			var look_flat := inward.basis * Vector3(_head_look.x, 0, _head_look.z)
			up = Vector3.UP if level.length() > 0.35 else -look_flat
			if up.length() < 0.05:
				up = Vector3.BACK
		up = (up - ahead * up.dot(ahead)).normalized()
		if up.length() < 0.5:
			up = ahead.cross(Vector3.RIGHT).normalized()
		var side := ahead.cross(up).normalized()
		var here := Transform3D(Basis(side, side.cross(ahead).normalized() if side.cross(ahead).dot(up) > 0.0 else -side.cross(ahead).normalized(), -ahead).orthonormalized(), at)
		var local := above.affine_inverse() * here
		var bone := _spine[i]
		_q[bone] = _keep(bone, local.basis.get_rotation_quaternion())
		_offset[bone] = local.origin - _rest[bone]
		above = here


## Turns that bend and the poses give come on top of the curve.
func _keep(bone: int, q: Quaternion) -> Quaternion:
	return q * _q[bone]
