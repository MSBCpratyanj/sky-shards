extends Node3D
## One egg in its nest: the shell in its parents' colours, how it rocks when its time comes, and how it breaks.
## It only shows what nests.gd knows. No body in the physics, as creatures and players step over it.

const Species = preload("res://scripts/creatures/species.gd")
const Record = preload("res://scripts/creatures/record.gd")
const Builder = preload("res://scripts/building/part_builder.gd")
const MeshBuilder = preload("res://scripts/world/world_mesh.gd")
const Props = preload("res://scripts/world/world_props.gd")
const Gfx = preload("res://scripts/core/gfx.gd")

const LOOKS := ["spots", "bands", "veins", "scales"] ## "look" of "egg" in data/species.json
const SIDES := 26
const RINGS := 16
const PIECES := 11
const STIRS := 0.72 ## of its time, after which one sees it move
const FALL := 1.7 ## seconds that the pieces of the shell can be seen
## Rare colours shine in their own light.
const LIGHTS := { "albino": Color(0.75, 0.92, 1.0), "shadow": Color(0.72, 0.42, 1.0), "golden": Color(1.0, 0.78, 0.30), "prismatic": Color(0.42, 1.0, 0.86) }

var record: Record ## the young one
var left := 1.0 ## seconds in the cold until it hatches
var total := 1.0
var warmth := 1.0 ## how much faster than in the cold
var warmed_by := "" ## what keeps it warm
var parents: Array[String] = [] ## uid of both

var _shell: MeshInstance3D
var _look: ShaderMaterial
var _light: OmniLight3D
var _pieces: Array[Dictionary] = []
var _broken := 0.0
var _time := randf() * 10.0
var _rock := 0.0
var _way := 0.0

static var _shell_mesh: ArrayMesh
static var _piece_meshes: Array[ArrayMesh] = []
static var _nest_mesh: ArrayMesh
static var _down_mesh: ArrayMesh


func setup(young: Record) -> void:
	record = young
	var info: Dictionary = young.info
	var tall := height(info)
	var nest := MeshInstance3D.new()
	nest.mesh = _nest()
	nest.scale = Vector3.ONE * tall / 0.62
	nest.rotation.y = float(young.uid.hash() % 628) * 0.01
	nest.visibility_range_end = 90.0
	add_child(nest)
	var down := MeshInstance3D.new()
	down.mesh = _down()
	down.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	down.visibility_range_end = 45.0
	nest.add_child(down)
	_look = ShaderMaterial.new()
	_look.shader = load("res://shaders/creatures/egg.gdshader")
	var colors := shades(young)
	_look.set_shader_parameter("base", colors[0])
	_look.set_shader_parameter("mark", colors[1])
	_look.set_shader_parameter("look", maxi(LOOKS.find(info.get("egg", {}).get("look", "spots")), 0))
	_look.set_shader_parameter("seed", float(young.uid.hash() % 97))
	_look.set_shader_parameter("rare", 1.0 if young.mutation != "" else 0.0)
	_look.set_shader_parameter("inner", LIGHTS.get(young.mutation, Color(1.0, 0.78, 0.46)))
	_shell = MeshInstance3D.new()
	_shell.mesh = _egg()
	_shell.material_override = _look
	_shell.scale = Vector3.ONE * tall
	_shell.position.y = tall * 0.10
	_shell.visibility_range_end = 90.0
	add_child(_shell)
	if young.mutation != "":
		_light = OmniLight3D.new()
		_light.light_color = LIGHTS[young.mutation]
		_light.omni_range = 4.0
		_light.light_specular = 0.1
		_light.position.y = tall * 1.3
		_light.visible = false
		_light.distance_fade_enabled = true
		_light.distance_fade_begin = 25.0
		_light.distance_fade_length = 8.0
		add_child(_light)


static func height(info: Dictionary) -> float:
	return clampf(float(info["size"][1]) * 0.34, 0.48, 0.95)


## The two colours of its species, turned as those of the young one will be.
static func shades(young: Record) -> Array[Color]:
	var list: Array[Color] = []
	var shift: Vector3 = Record.MUTATIONS[young.mutation].get("shift", Vector3(0, 1, 1))
	for i in 2:
		var color := Color.html(young.info["colors"][i])
		color = Color.from_hsv(fposmod(color.h + young.hue + shift.x, 1.0), clampf(color.s * shift.y, 0.0, 1.0), clampf(color.v * young.shade * minf(shift.z, 1.25), 0.0, 1.0))
		list.append(color)
	list[0] = list[0].lerp(Color(1.0, 0.96, 0.88) if young.mutation != "shadow" else Color(0.2, 0.17, 0.3), 0.18) # a shell is paler than the creature
	list[1] = list[1].darkened(0.12)
	if absf(list[0].get_luminance() - list[1].get_luminance()) < 0.18: # so that the pattern can be seen
		list[1] = list[1].darkened(0.38)
	return list


func share() -> float:
	return clampf(1.0 - left / maxf(total, 1.0), 0.0, 1.0)


func middle() -> Vector3:
	return global_position + Vector3.UP * _shell.scale.y * 0.55


func broken() -> bool:
	return _broken > 0.0


## The shell flies apart. The nest is gone a little later.
func burst() -> void:
	_broken = 0.001
	_shell.visible = false
	var parts := _egg_pieces()
	for i in parts.size():
		var node := MeshInstance3D.new()
		node.mesh = parts[i]
		node.material_override = _look
		node.transform = _shell.transform
		add_child(node)
		var out: Vector3 = parts[i].get_meta("middle") - Vector3.UP * 0.35
		_pieces.append({ "node": node, "speed": out.normalized() * randf_range(1.0, 1.9) + Vector3.UP * randf_range(1.2, 2.4), "turn": Vector3(randf_range(-5, 5), randf_range(-5, 5), randf_range(-5, 5)) })


func _process(delta: float) -> void:
	_time += delta
	if _broken > 0.0:
		_break_apart(delta)
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null or camera.global_position.distance_to(global_position) > 45.0:
		if _light:
			_light.visible = false
		return
	# It lies still at first. Later it rocks now and then, and in the end nearly all the time.
	var near_end := clampf((share() - STIRS) / (1.0 - STIRS), 0.0, 1.0)
	if near_end > 0.0:
		_rock -= delta
		if _rock < -lerpf(3.2, 0.5, near_end):
			_rock = 0.6
			_way = randf() * TAU
	var swing := sin(clampf(_rock / 0.6, 0.0, 1.0) * PI * 3.0) * clampf(_rock / 0.6, 0.0, 1.0) * lerpf(0.07, 0.17, near_end)
	_shell.basis = Basis(Vector3(cos(_way), 0, sin(_way)), swing).scaled(Vector3.ONE * _shell.scale.y)
	_look.set_shader_parameter("cracks", smoothstep(0.80, 1.0, share()))
	_look.set_shader_parameter("alive", near_end * (0.6 + 0.4 * sin(_time * 3.4)))
	if _light:
		var dark: float = get_parent().dark
		_light.visible = dark > 0.05
		_light.light_energy = dark * (0.9 + 0.15 * sin(_time * 1.7))


func _break_apart(delta: float) -> void:
	_broken += delta
	for piece in _pieces:
		var node: MeshInstance3D = piece["node"]
		piece["speed"] += Vector3.DOWN * 7.5 * delta
		node.position += piece["speed"] * delta
		if node.position.y < 0.04 and piece["speed"].y < 0.0: # it stays where it falls
			node.position.y = 0.04
			piece["speed"] = Vector3.ZERO
			piece["turn"] = Vector3.ZERO
		node.rotation += piece["turn"] * delta
		node.scale = Vector3.ONE * _shell.scale.y * (1.0 - smoothstep(FALL * 0.65, FALL, _broken) * 0.98)
	if _light:
		_light.visible = false
	if _broken > FALL:
		scale = Vector3.ONE * maxf(1.0 - (_broken - FALL) * 1.6, 0.01) # and the nest sinks away
		if _broken > FALL + 0.6:
			queue_free()


# --- Models -----------------------------------------------------------------

## A place on the shell of an egg one metre high.
static func _point(ring: int, side: int) -> Vector3:
	var t := float(ring) / RINGS
	var y := -cos(t * PI)
	var wide := sqrt(maxf(1.0 - y * y, 0.0)) * (0.385 - 0.075 * y - 0.02 * y * y)
	var turn := TAU * side / SIDES
	return Vector3(cos(turn) * wide, (y + 1.0) * 0.5, sin(turn) * wide)


static func _faces(chosen: Callable) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring in RINGS:
		for side in SIDES:
			var a := _point(ring, side)
			var b := _point(ring, side + 1)
			var c := _point(ring + 1, side + 1)
			var d := _point(ring + 1, side)
			for three: Array in [[a, b, c], [a, c, d]]:
				var middle: Vector3 = (three[0] + three[1] + three[2]) / 3.0
				if (three[1] - three[0]).cross(three[2] - three[0]).length() < 1e-7 or not chosen.call(middle):
					continue
				for at: Vector3 in three:
					tool.set_normal(Vector3(at.x * 2.0, (at.y - 0.46) * 1.0, at.z * 2.0).normalized())
					tool.add_vertex(at)
	tool.index()
	return tool.commit()


static func _egg() -> ArrayMesh:
	if _shell_mesh == null:
		_shell_mesh = _faces(func(_at: Vector3) -> bool: return true)
	return _shell_mesh


static func _egg_pieces() -> Array[ArrayMesh]:
	if not _piece_meshes.is_empty():
		return _piece_meshes
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var seeds: Array[Vector3] = []
	for i in PIECES:
		seeds.append(_point(rng.randi_range(2, RINGS - 1), rng.randi_range(0, SIDES - 1)))
	for i in PIECES:
		var mesh := _faces(func(at: Vector3) -> bool:
			for k in PIECES:
				if k != i and at.distance_squared_to(seeds[k]) < at.distance_squared_to(seeds[i]):
					return false
			return true)
		mesh.set_meta("middle", seeds[i])
		_piece_meshes.append(mesh)
	return _piece_meshes


## A ring of bent twigs, wide enough for an egg 0.62 m high.
static func _nest() -> ArrayMesh:
	if _nest_mesh:
		return _nest_mesh
	var b := Builder.new(31)
	for i in 46:
		var low := i / 46.0
		var turn := i * 2.399 + b.random(-0.2, 0.2)
		var long := b.random(0.7, 1.25)
		var wide := 0.25 + 0.17 * sqrt(low) + b.random(-0.03, 0.03)
		var up := 0.02 + 0.19 * low * low + 0.03 * low
		var tilt := b.random(-0.06, 0.09)
		var thick := b.random(0.011, 0.021)
		var last := Vector3.ZERO
		for k in 5:
			var t := k / 4.0
			var out := wide + (0.05 if k in [0, 4] else 0.0) + b.random(-0.012, 0.012)
			var at := Vector3(cos(turn + long * t) * out, up + tilt * (t - 0.5) + b.random(-0.008, 0.008), sin(turn + long * t) * out)
			if k > 0:
				b.tube("wood_beam", last, at, thick * (1.0 - 0.12 * k), thick * (0.88 - 0.12 * k), 5)
			last = at
	_nest_mesh = b.mesh()
	return _nest_mesh


## Moss, leaves and down between the twigs.
static func _down() -> ArrayMesh:
	if _down_mesh:
		return _down_mesh
	var b := MeshBuilder.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	for i in 84:
		var turn := rng.randf() * TAU
		var inside := i < 50
		var wide := rng.randf_range(0.05, 0.27) if inside else rng.randf_range(0.30, 0.42)
		var at := Vector3(cos(turn) * wide, 0.05 + wide * 0.35 if inside else rng.randf_range(0.03, 0.17), sin(turn) * wide)
		var along := Vector3(cos(turn + rng.randf_range(-1.2, 1.2)), rng.randf_range(0.15, 0.75), sin(turn + rng.randf_range(-1.2, 1.2))).normalized()
		var color: Color = [Color(0.98, 0.93, 0.80, 0.45), Color(0.55, 0.72, 0.36, 0.45), Color(0.93, 0.80, 0.62, 0.45)][rng.randi() % 3] if inside else [Color(0.38, 0.62, 0.30, 0.45), Color(0.62, 0.74, 0.34, 0.45)][rng.randi() % 2]
		b.leaf(at, along, Vector3.UP, rng.randf_range(0.10, 0.17), rng.randf_range(0.045, 0.075), color, Vector3.UP, 0.0, 1.0)
	_down_mesh = ArrayMesh.new()
	b.add_raw(_down_mesh, Props.material("feather"))
	return _down_mesh
