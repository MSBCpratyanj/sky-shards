extends MeshInstance3D
## The warnings on the ground of a court, all on one mesh that lies on whatever ground there is, so
## they cost one draw call. Places are x and z in the court. A mark fills up and then calls `done`.

const MANY := 20
const FEW := 6
const CELL := 0.75

var circles: Array[Dictionary] = [] ## at, reach, left, length, color, done, stays
var strips: Array[Dictionary] = [] ## from, to, half, left, length, color, done, stays, strength
var waves: Array[Dictionary] = [] ## at, reach, far, speed, color, hit (bool)

var _side := 0
var _half := 0.0
var _heights := PackedFloat32Array() # NAN = no ground
var _look := ShaderMaterial.new()


func _init() -> void:
	_look.shader = load("res://shaders/guardians/guardian_mark.gdshader")
	_look.render_priority = 2
	material_override = _look
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Feels the ground around the court. `top` = how far above it to begin; what stands higher is ignored.
func lay(half: float, top: float, court: Transform3D, space: PhysicsDirectSpaceState3D, exclude: Array[RID], skip_props: bool) -> void:
	_side = ceili(half * 2.0 / CELL) + 1
	_half = (_side - 1) * CELL * 0.5
	_heights.resize(_side * _side)
	for z in _side:
		for x in _side:
			var at := Vector3(x * CELL - _half, 0, z * CELL - _half)
			var ray := PhysicsRayQueryParameters3D.create(court * (at + Vector3.UP * top), court * (at + Vector3.DOWN * 5.0), 1, exclude)
			var hit := space.intersect_ray(ray)
			for again in 3: # through trees and stones, down to the ground
				if not skip_props or hit.is_empty() or not (hit["collider"] as Node).is_in_group("harvestable"):
					break
				ray.exclude = ray.exclude + [hit["rid"]]
				hit = space.intersect_ray(ray)
			_heights[z * _side + x] = (court.affine_inverse() * (hit["position"] as Vector3)).y if not hit.is_empty() else NAN
	var points := PackedVector3Array()
	var over := 0.2 if skip_props else 0.07 # grass would hide them
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for z in _side:
		for x in _side:
			var y := _heights[z * _side + x]
			var at := Vector2(x * CELL - _half, z * CELL - _half)
			points.append(Vector3(at.x, (y if is_finite(y) else 0.0) + over + 0.08 * smoothstep(half * 0.65, half * 0.8, at.length()), at.y))
			uvs.append(at)
			if x > 0 and z > 0:
				var i := z * _side + x
				if is_finite(_heights[i]) and is_finite(_heights[i - 1]) and is_finite(_heights[i - _side]) and is_finite(_heights[i - _side - 1]):
					indices.append_array([i - _side - 1, i - _side, i - 1, i - _side, i, i - 1])
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = points
	data[Mesh.ARRAY_TEX_UV] = uvs
	data[Mesh.ARRAY_INDEX] = indices
	var plane := ArrayMesh.new()
	if not indices.is_empty():
		plane.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	mesh = plane
	visible = false


## Height of the ground in the court; 0 where there is none.
func ground(at: Vector2) -> float:
	if _side == 0:
		return 0.0
	var x := clampf((at.x + _half) / CELL, 0.0, _side - 1.001)
	var z := clampf((at.y + _half) / CELL, 0.0, _side - 1.001)
	var i := int(z) * _side + int(x)
	var a := _heights[i]
	var b := _heights[i + 1]
	var c := _heights[i + _side]
	var d := _heights[i + _side + 1]
	if not is_finite(a + b + c + d):
		return a if is_finite(a) else 0.0
	return lerpf(lerpf(a, b, x - int(x)), lerpf(c, d, x - int(x)), z - int(z))


func has_ground(at: Vector2) -> bool:
	var x := roundi((at.x + _half) / CELL)
	var z := roundi((at.y + _half) / CELL)
	return x >= 0 and z >= 0 and x < _side and z < _side and is_finite(_heights[z * _side + x])


# --- New marks --------------------------------------------------------------

func circle(at: Vector2, reach: float, seconds: float, color: Color, done := Callable()) -> Dictionary:
	var mark := { "at": at, "reach": reach, "left": seconds, "length": seconds, "color": color, "done": done, "stays": false }
	if circles.size() < MANY:
		circles.append(mark)
	return mark


## A quiet place that stays until it is given to `forget`.
func spot(at: Vector2, reach: float, color: Color) -> Dictionary:
	var mark := circle(at, reach, 1.0, color)
	mark["stays"] = true
	return mark


func strip(from: Vector2, to: Vector2, half: float, seconds: float, color: Color, done := Callable()) -> Dictionary:
	var mark := { "from": from, "to": to, "half": half, "left": seconds, "length": seconds, "color": color, "done": done, "stays": false, "strength": 1.0 }
	if strips.size() < FEW:
		strips.append(mark)
	return mark


## A ring that runs outwards; encounter.gd sees whom it reaches.
func wave(at: Vector2, speed: float, far: float, color: Color, damage := 0.0) -> Dictionary:
	var mark := { "at": at, "reach": 0.4, "far": far, "speed": speed, "color": color, "damage": damage, "hit": false }
	if waves.size() < FEW:
		waves.append(mark)
	return mark


func forget(mark: Dictionary) -> void:
	circles.erase(mark)
	strips.erase(mark)


func clear() -> void:
	circles.clear()
	strips.clear()
	waves.clear()
	_show()


# --- Every step -------------------------------------------------------------

func step(delta: float) -> void:
	for list: Array[Dictionary] in [circles, strips]:
		for mark: Dictionary in list.duplicate():
			if mark["stays"]:
				continue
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


func _show() -> void:
	visible = not (circles.is_empty() and strips.is_empty() and waves.is_empty())
	if not visible:
		return
	var a := PackedVector4Array()
	var b := PackedColorArray()
	for mark in circles:
		var full: float = 1.0 - float(mark["left"]) / float(mark["length"])
		var color: Color = mark["color"]
		color.a = 1.0 if mark["stays"] else smoothstep(0.0, 0.12, full)
		a.append(Vector4(mark["at"].x, mark["at"].y, mark["reach"], -1.0 if mark["stays"] else clampf(full, 0.0, 1.0)))
		b.append(color)
	_fill("circle", a, b, MANY)
	_look.set_shader_parameter("circles", circles.size())
	a = PackedVector4Array()
	b = PackedColorArray()
	var sizes := PackedVector4Array()
	for mark in strips:
		a.append(Vector4(mark["from"].x, mark["from"].y, mark["to"].x, mark["to"].y))
		sizes.append(Vector4(mark["half"], 1.0 if mark["stays"] else clampf(1.0 - float(mark["left"]) / float(mark["length"]), 0.0, 1.0), mark["strength"], 0))
		b.append(mark["color"])
	_fill("strip", a, b, FEW)
	sizes.resize(FEW)
	_look.set_shader_parameter("strip_size", sizes)
	_look.set_shader_parameter("strips", strips.size())
	a = PackedVector4Array()
	b = PackedColorArray()
	for mark in waves:
		a.append(Vector4(mark["at"].x, mark["at"].y, mark["reach"], smoothstep(0.0, 1.2, float(mark["far"]) - float(mark["reach"]))))
		b.append(mark["color"])
	_fill("wave", a, b, FEW)
	_look.set_shader_parameter("waves", waves.size())


func _fill(what: String, places: PackedVector4Array, colors: PackedColorArray, count: int) -> void:
	places.resize(count)
	var values := PackedVector4Array()
	for color in colors:
		var c := color.srgb_to_linear()
		values.append(Vector4(c.r, c.g, c.b, color.a))
	values.resize(count)
	_look.set_shader_parameter(what, places)
	_look.set_shader_parameter(what + "_color", values)
