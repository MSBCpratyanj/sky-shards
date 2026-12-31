extends "res://scripts/bosses/boss_rig.gd"
## The body of Facet: prisms that touch nothing and float around a core. Each has one bone, and this file works out where
## each of them is: in the shape of a guardian, of a spider or of a ring, and on the way from one to the other.
## Their places at rest and the poses are in data/facet.json, which the model is made from too.

const PATH := "res://data/facet.json"
const CORE := Vector3(0, 4.45, 0)
const SHAPES := ["guardian", "spider", "ring"]
const CHANGE := 1.5 ## seconds from one shape to the next
const EMPTY := { "arm_l": Vector3.ZERO, "arm_r": Vector3.ZERO, "elbow_l": Vector3.ZERO, "elbow_r": Vector3.ZERO, "lean": Vector3.ZERO, "ring": Vector3.ZERO, "way": Vector3.ZERO }
const SHOULDER := Vector3(1.75, 5.95, 0.05)
const ELBOW := Vector3(3.05, 4.2, -0.25)
const HIP := Vector3(0, 3.2, 0)

var shape := 0
var ring_speed := 0.5 ## rad/s
var roll := 0.0 ## of the whole ring, when it rolls as a wheel
var image := false ## only a mirror image

var _prisms: Array[Dictionary] = [] # { bone, name, a, b, long, side, legs: [leg, part], ring: [outer, share, count] }
var _shells: Array[Dictionary] = [] # { bone, way }
var _old := 0
var _change := 99.0
var _own := {} # pose -> { value: Vector3 (radians; way in metres) }
var _was := EMPTY.duplicate()
var _is := EMPTY.duplicate()
var _wish := EMPTY.duplicate()
var _ring := 0.0
var _core := CORE
var _trunk := Basis.IDENTITY


func setup(species: Dictionary) -> void:
	super(species)
	var read: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	for key: String in read["poses"]:
		var one := EMPTY.duplicate()
		for value: String in read["poses"][key]:
			var v: Array = read["poses"][key][value]
			one[value] = Vector3(v[0], v[1], v[2]) * (1.0 if value == "way" else PI / 180.0)
		_own[key] = one
	for row: Dictionary in read["prisms"]:
		var a := _place(row["a"])
		var b := _place(row["b"])
		_prisms.append({ "bone": _bones[row["name"]], "name": String(row["name"]), "a": a, "b": b, "long": a.distance_to(b), "side": signf((a + b).x) if absf((a + b).x) > 0.05 else 0.0 })
	_give_places()
	for i in 6:
		var angle := TAU * i / 6.0
		_shells.append({ "bone": _bones["shell%d" % (i + 1)], "way": Vector3(cos(angle), sin(angle), 0) })
	var glass: Shader = load("res://shaders/bosses/boss_prism.gdshader")
	for i in _materials.size():
		_materials[i].shader = glass


static func _place(v: Array) -> Vector3:
	return Vector3(v[0], v[2], -float(v[1]))


## Which prism goes where in the spider and in the ring: the long ones reach down, the short ones are the spikes inside.
func _give_places() -> void:
	var order: Array = range(_prisms.size())
	order.sort_custom(func(x: int, y: int) -> bool: return _prisms[x]["long"] > _prisms[y]["long"])
	var head := order.filter(func(i: int) -> bool: return _prisms[i]["name"] in ["face_l", "face_r", "crown3"])
	var rest := order.filter(func(i: int) -> bool: return not i in head)
	var used := {}
	for part: int in [1, 2, 0]: # each leg takes the nearest one that is left, on its own side
		for leg in 8:
			var foot := _foot(leg)
			var best := -1
			var least := INF
			for n in mini(rest.size(), 24):
				var i: int = rest[n]
				if used.has(i):
					continue
				var middle: Vector3 = (_prisms[i]["a"] + _prisms[i]["b"]) * 0.5
				var far := Vector2(middle.x, middle.z).distance_to(Vector2(foot.x, foot.z)) + (n * 0.25 if part > 0 else 0.0)
				if far < least:
					least = far
					best = i
			used[best] = true
			_prisms[best]["leg"] = [leg, part]
	for i: int in head:
		_prisms[i]["leg"] = []
	for n in order.size():
		var outer: bool = n < 16
		_prisms[order[n]]["ring"] = [outer, float(n) / 16.0 if outer else float(n - 16) / (order.size() - 16)]


func change(to: int, at_once := false) -> void:
	if to == shape:
		return
	_old = shape
	shape = to
	_change = 99.0 if at_once else 0.0


func changing() -> bool:
	return _change < CHANGE


func pose(key: String, seconds: float, easing := "soft") -> void:
	if key != "" and not _own.has(key):
		push_error("Facet has no pose " + key)
	_was = _is.duplicate()
	_wish = _own.get(key, EMPTY)
	_pose_time = 0.0
	_pose_length = maxf(seconds, 0.02)
	_ease = EASES.get(easing, 0)


func _advance(delta: float) -> void:
	super(delta)
	var t := clampf(_pose_time / _pose_length, 0.0, 1.0)
	match _ease:
		0: t = t * t * (3.0 - 2.0 * t)
		1: t = t * t * t
		2: t = 1.0 - pow(1.0 - t, 3.0)
	for value: String in EMPTY:
		_is[value] = (_was[value] as Vector3).lerp(_wish[value], t)
	_change += delta
	_ring += ring_speed * delta


# --- The shapes: where the middle of a prism is and which way it points --------------------

func _in_guardian(one: Dictionary) -> Array:
	var a: Vector3 = one["a"]
	var b: Vector3 = one["b"]
	var s: float = one["side"]
	var name_: String = one["name"]
	var way: Vector3 = _is["way"]
	var down := Vector3.DOWN * way.x
	if name_.begins_with("thigh") or name_.begins_with("shin") or name_.begins_with("foot"):
		var step := sin(_phase * TAU + (0.0 if s < 0.0 else PI))
		var much := 0.5 if name_.begins_with("thigh") else 1.0
		var flat := Vector3(speed.x, 0, speed.z).normalized() if Vector2(speed.x, speed.z).length() > 0.1 else Vector3.ZERO
		var move := (flat * step * 0.75 + Vector3.UP * maxf(cos(_phase * TAU + (0.0 if s < 0.0 else PI)), 0.0) * 0.45) * much * _moving
		var wide := Vector3(s * 0.32 * maxf(way.x, 0.0), 0, 0) * (1.0 if name_.begins_with("thigh") else 0.75)
		var sink := down * (0.72 if name_.begins_with("thigh") else (0.12 if name_.begins_with("shin") else 0.0))
		return [a + move + wide + sink, b + move + wide + down * (0.40 if name_.begins_with("thigh") else 0.0)]
	var p := [a, b]
	var arm := name_.begins_with("upper") or name_.begins_with("fore") or name_.begins_with("hand")
	for i in 2:
		var at: Vector3 = p[i]
		if arm or name_.begins_with("shoulder"):
			var key := "_l" if s < 0.0 else "_r"
			var shoulder := SHOULDER * Vector3(s, 1, 1)
			var swing: Vector3 = _is["arm" + key] + Vector3(sin(_phase * TAU + (PI if s < 0.0 else 0.0)) * 0.35 * _moving + sin(_time * 1.3 + s) * 0.04, 0, 0)
			if arm:
				if not name_.begins_with("upper"):
					var elbow := ELBOW * Vector3(s, 1, 1)
					at = elbow + Basis.from_euler(_is["elbow" + key]) * (at - elbow)
				at = shoulder + Basis.from_euler(swing) * (at - shoulder)
			else:
				at = shoulder + Basis.from_euler(swing * 0.3) * (at - shoulder)
		p[i] = HIP + _trunk * (at - HIP) + down
	return p


static func _foot(leg: int) -> Vector3:
	var s := -1.0 if leg < 4 else 1.0
	var angle: float = [0.62, 1.22, 1.85, 2.50][leg % 4]
	return Vector3(s * sin(angle), 0, -cos(angle)) * (4.7 if leg % 4 in [0, 3] else 4.4)


func _in_spider(one: Dictionary) -> Array:
	var way: Vector3 = _is["way"]
	var core := _core
	var leg: Array = one["leg"]
	if leg.is_empty():
		var half: float = one["long"] * 0.5
		if one["name"] == "crown3":
			var up := (_trunk * Vector3(0, 0.75, 0.65)).normalized()
			var at := core + _trunk * Vector3(0, 0.75, 1.35)
			return [at - up * half * 0.3, at + up * half * 1.7]
		var bite := 0.12 * sin(_time * 3.0) + way.z * 0.5
		var from := core + _trunk * Vector3(one["side"] * 0.62, -0.45, -1.05)
		var dir := (_trunk * Vector3(one["side"] * (-0.12 + bite), -0.8 + way.z * 0.5, -0.62)).normalized()
		return [from, from + dir * half * 2.0]
	var number: int = leg[0]
	var part: int = leg[1]
	var foot := _foot(number)
	var s := signf(foot.x)
	# Two groups of four step in turn.
	var p := fposmod(_phase * 1.0 + (0.5 if (number % 4 + (0 if number < 4 else 1)) % 2 == 0 else 0.0), 1.0)
	var flow := Vector3(speed.x, 0, speed.z) + Vector3(turning * foot.z, 0, -turning * foot.x)
	var step := flow.limit_length(4.0) * 0.30
	var lift := 0.0
	if p < 0.6:
		foot += step * (0.5 - p / 0.6)
	else:
		foot += step * ((p - 0.6) / 0.4 - 0.5)
		lift = sin((p - 0.6) / 0.4 * PI) * 0.8 * _moving
	foot.y = lift
	if number % 4 == 0: # the front legs rise as a threat
		foot += Vector3(-s * 0.3, 4.6, -1.2) * way.z
	if flight > 0.0: # drawn in for a leap
		foot = foot.lerp(core + (foot - core) * 0.62 + Vector3.DOWN * 0.6, flight)
	var out := Vector3(foot.x, 0, foot.z).normalized()
	var hip := core + out * 1.15 + Vector3.UP * 0.15
	var knee := hip.lerp(Vector3(foot.x, foot.y, foot.z), 0.42)
	knee.y = maxf(core.y, foot.y * 0.6) + 2.0 - 0.35 * maxf(way.x, 0.0) + 0.06 * sin(_time * 1.7 + number)
	var from := hip
	var to := knee
	if part > 0:
		from = knee.lerp(foot, 0.0 if part == 1 else 0.52)
		to = knee.lerp(foot, 0.48 if part == 1 else 1.0)
	return [from, to]


func _in_ring(one: Dictionary) -> Array:
	var ring: Array = one["ring"]
	var turn := Basis.from_euler(_is["ring"]) * Basis(Vector3.BACK, roll)
	var half: float = one["long"] * 0.5
	if ring[0]:
		var n := roundi(float(ring[1]) * 16.0)
		var angle: float = TAU * ring[1] + _ring
		var out := Vector3(cos(angle), sin(angle), 0)
		var along := Vector3(-out.y, out.x, 0)
		var at := out * (3.45 + 0.10 * sin(_time * 2.0 + n * 2.4)) + Vector3(0, 0, (0.34 if n % 2 else -0.34))
		return [_core + turn * (at - along * half + out * 0.06), _core + turn * (at + along * half + out * 0.06)]
	var angle: float = TAU * ring[1] - _ring * 1.7
	var out := Vector3(cos(angle), sin(angle), 0)
	var from := out * (1.35 + 0.12 * sin(_time * 2.6 + angle * 3.0))
	return [_core + turn * from, _core + turn * (from + out * half * 2.0)]


func _segment(one: Dictionary, which: int) -> Array:
	match which:
		1: return _in_spider(one)
		2: return _in_ring(one)
	return _in_guardian(one)


static func _core_of(which: int, way: Vector3) -> Vector3:
	match which:
		1: return Vector3(0, 3.1 - way.x * 0.42 + way.z * 0.25, 0)
		2: return Vector3(0, 4.5 - way.x, 0)
	return CORE + Vector3.DOWN * way.x


func _pose_soft() -> void:
	super()
	var way: Vector3 = _is["way"]
	_trunk = Basis.from_euler(_is["lean"] + Vector3(_flinch * 0.1, 0, 0))
	var t := smoothstep(0.0, 1.0, _change / CHANGE)
	var core := _core_of(shape, way)
	if t < 1.0:
		core = _core_of(_old, way).lerp(core, t) + Vector3.UP * sin(t * PI) * 0.9
	core += Vector3(0, sin(_time * 1.3) * (0.10 if shape < 2 else 0.18), 0)
	if shape == 0 and _change > CHANGE:
		core = HIP + _trunk * (core - HIP + Vector3.UP * way.x) - Vector3.UP * way.x
	_core = core
	var body: int = _bones["body"]
	_q[body] = Quaternion.from_euler(_is["lean"] * (1.0 if shape < 2 else 0.0) + (_is["ring"] * 0.6 if shape == 2 else Vector3.ZERO))
	_offset[body] = core - _rest[body]
	var open := way.y
	for shell in _shells: # the cage opens like the leaves of a lens
		var bone: int = shell["bone"]
		var out: Vector3 = shell["way"]
		_offset[bone] = out * open * 0.62 + Vector3(0, 0, 0.28) * open
		_q[bone] = Quaternion(out.cross(Vector3.BACK).normalized(), -open * 0.75) * Quaternion(Vector3.BACK, _time * 0.35)
		_offset[bone] = Quaternion(Vector3.BACK, _time * 0.35) * _offset[bone]
	for i in _prisms.size():
		var one := _prisms[i]
		var bone: int = one["bone"]
		var ends := _segment(one, shape)
		var middle: Vector3 = (ends[0] + ends[1]) * 0.5
		var dir: Vector3 = (ends[1] - ends[0]).normalized()
		if _change < CHANGE: # one after the other they fly in a curve to their new places
			var own := smoothstep(0.0, 1.0, clampf(_change / CHANGE * 1.7 - 0.7 * i / _prisms.size(), 0.0, 1.0))
			if own < 1.0:
				var was := _segment(one, _old)
				var from: Vector3 = (was[0] + was[1]) * 0.5
				middle = from.lerp(middle, own)
				middle += (middle - core).normalized() * sin(own * PI) * 1.8
				dir = _between((was[1] - was[0]).normalized(), dir, own)
		middle += Vector3(sin(_time * 1.1 + i * 1.9), sin(_time * 1.4 + i * 2.7), sin(_time * 0.9 + i * 3.1)) * 0.035
		var q := _arc((one["b"] - one["a"]).normalized(), dir)
		q = Quaternion(dir, 0.10 * sin(_time * 0.8 + i) + _flinch * 0.6 * sin(i * 5.0)) * q
		_q[bone] = q
		_offset[bone] = middle - q * ((one["b"] - one["a"]) * 0.5) - _rest[bone]


static func _between(a: Vector3, b: Vector3, t: float) -> Vector3:
	return a.slerp(b, t).normalized() if a.dot(b) > -0.98 else a.lerp(b + Vector3(0.1, 0.2, 0.05), t).normalized()


## The middle of a prism, in the world.
func prism(name_: String) -> Vector3:
	for one in _prisms:
		if one["name"] == name_:
			return point(name_, (one["b"] - one["a"]) * 0.5)
	return global_position


## Only an image: it throws no shadow, is pale, and no light burns in its core.
func be_image() -> void:
	image = true
	for material in _materials:
		material.set_shader_parameter("real", 0.0)
	for mesh in _body_meshes:
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
