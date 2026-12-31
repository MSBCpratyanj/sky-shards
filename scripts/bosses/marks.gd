extends MeshInstance3D
## The warnings on the floor of a boss court, all on one flat mesh: one draw call. Places are x and z in the court.
## A mark fills up and then calls `done`; how long that takes is the time one has to get away. Nothing hurts here:
## court.gd does that. When a list is full the mark is not drawn, but it still fills up and calls `done`.

const CIRCLES := 28
const STRIPS := 12
const FANS := 4
const WAVES := 6
const OVER := 0.06 ## metres above the floor

var circles: Array[Dictionary] = [] ## at, reach, inner (metres, safe inside), left, length, color, done, stays
var strips: Array[Dictionary] = [] ## from, to, half, left, length, color, done
var fans: Array[Dictionary] = [] ## at, way (Vector2), wide (half the angle), reach, left, length, color, done
var waves: Array[Dictionary] = [] ## at, reach, far, speed, color, harm, tall, hit (Array)

var _look := ShaderMaterial.new()


func _init() -> void:
	_look.shader = load("res://shaders/bosses/boss_mark.gdshader")
	_look.render_priority = 2
	material_override = _look
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false


func lay(half: float) -> void:
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-half, OVER, -half), Vector3(half, OVER, -half), Vector3(half, OVER, half), Vector3(-half, OVER, half)])
	data[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(-half, -half), Vector2(half, -half), Vector2(half, half), Vector2(-half, half)])
	data[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	var plane := ArrayMesh.new()
	plane.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	mesh = plane


# --- New marks --------------------------------------------------------------

func circle(at: Vector2, reach: float, seconds: float, color: Color, done := Callable(), inner := 0.0) -> Dictionary:
	var mark := { "at": at, "reach": reach, "inner": inner, "left": seconds, "length": seconds, "color": color, "done": done, "stays": false }
	circles.append(mark)
	return mark


func strip(from: Vector2, to: Vector2, half: float, seconds: float, color: Color, done := Callable()) -> Dictionary:
	var mark := { "from": from, "to": to, "half": half, "left": seconds, "length": seconds, "color": color, "done": done, "stays": false }
	strips.append(mark)
	return mark


## `wide`: half of its angle in radians.
func fan(at: Vector2, way: Vector2, wide: float, reach: float, seconds: float, color: Color, done := Callable()) -> Dictionary:
	var mark := { "at": at, "way": way.normalized(), "wide": wide, "reach": reach, "left": seconds, "length": seconds, "color": color, "done": done, "stays": false }
	fans.append(mark)
	return mark


## A place that stays: `left` counts down and it fades at the end.
func pool(at: Vector2, reach: float, seconds: float, color: Color) -> Dictionary:
	var mark := circle(at, reach, seconds, color)
	mark["stays"] = true
	return mark


func wave(at: Vector2, speed: float, far: float, color: Color, harm := 0.0, tall := 0.38) -> Dictionary:
	var mark := { "at": at, "reach": 0.4, "far": far, "speed": speed, "color": color, "harm": harm, "tall": tall, "hit": [] }
	waves.append(mark)
	return mark


func forget(mark: Dictionary) -> void:
	circles.erase(mark)
	strips.erase(mark)
	fans.erase(mark)
	waves.erase(mark)


func clear() -> void:
	circles.clear()
	strips.clear()
	fans.clear()
	waves.clear()
	visible = false


# --- Every step -------------------------------------------------------------

func step(delta: float) -> void:
	for list: Array[Dictionary] in [circles, strips, fans]:
		for mark: Dictionary in list.duplicate():
			mark["left"] -= delta
			if mark["left"] <= 0.0:
				list.erase(mark)
				if (mark["done"] as Callable).is_valid():
					(mark["done"] as Callable).call()
	for mark: Dictionary in waves.duplicate():
		mark["reach"] += float(mark["speed"]) * delta
		if mark["reach"] >= mark["far"]:
			waves.erase(mark)
	_show()


static func _full(mark: Dictionary) -> float:
	return clampf(1.0 - float(mark["left"]) / maxf(float(mark["length"]), 0.01), 0.0, 1.0)


func _show() -> void:
	visible = not (circles.is_empty() and strips.is_empty() and fans.is_empty() and waves.is_empty())
	if not visible:
		return
	var a := PackedVector4Array()
	var b := PackedVector4Array()
	var c := PackedVector4Array()
	for mark in circles.slice(0, CIRCLES):
		var fill := _full(mark)
		if mark["stays"]:
			fill = -clampf(minf(float(mark["left"]) / 0.8, (float(mark["length"]) - float(mark["left"])) / 0.25 + 0.05), 0.02, 1.0)
		a.append(Vector4(mark["at"].x, mark["at"].y, mark["reach"], fill))
		b.append(_color(mark["color"], float(mark["inner"]) / float(mark["reach"])))
	_give("circle", a, CIRCLES)
	_give("circle_color", b, CIRCLES)
	_look.set_shader_parameter("circles", mini(circles.size(), CIRCLES))
	a = PackedVector4Array()
	b = PackedVector4Array()
	for mark in strips.slice(0, STRIPS):
		a.append(Vector4(mark["from"].x, mark["from"].y, mark["to"].x, mark["to"].y))
		c.append(Vector4(mark["half"], _full(mark), smoothstep(0.0, 0.08, _full(mark) + 0.02), 0))
		b.append(_color(mark["color"], 1.0))
	_give("strip", a, STRIPS)
	_give("strip_size", c, STRIPS)
	_give("strip_color", b, STRIPS)
	_look.set_shader_parameter("strips", mini(strips.size(), STRIPS))
	a = PackedVector4Array()
	b = PackedVector4Array()
	c = PackedVector4Array()
	for mark in fans.slice(0, FANS):
		a.append(Vector4(mark["at"].x, mark["at"].y, mark["reach"], _full(mark)))
		c.append(Vector4(mark["way"].x, mark["way"].y, cos(float(mark["wide"])), smoothstep(0.0, 0.08, _full(mark) + 0.02)))
		b.append(_color(mark["color"], 1.0))
	_give("fan", a, FANS)
	_give("fan_way", c, FANS)
	_give("fan_color", b, FANS)
	_look.set_shader_parameter("fans", mini(fans.size(), FANS))
	a = PackedVector4Array()
	b = PackedVector4Array()
	for mark in waves.slice(0, WAVES):
		a.append(Vector4(mark["at"].x, mark["at"].y, mark["reach"], smoothstep(0.0, 1.2, float(mark["far"]) - float(mark["reach"]))))
		b.append(_color(mark["color"], 1.0))
	_give("wave", a, WAVES)
	_give("wave_color", b, WAVES)
	_look.set_shader_parameter("waves", mini(waves.size(), WAVES))


static func _color(color: Color, last: float) -> Vector4:
	var c := color.srgb_to_linear()
	return Vector4(c.r, c.g, c.b, last)


func _give(what: String, values: PackedVector4Array, count: int) -> void:
	values.resize(count)
	_look.set_shader_parameter(what, values)
