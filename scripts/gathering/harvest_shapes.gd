extends RefCounted
## Models of the three harvest tools. They hang below the hand by a handle at the origin; their crystal points along -z.

const MeshBuilder = preload("res://scripts/world/world_mesh.gd")
const Props = preload("res://scripts/world/world_props.gd")

const TIP := Vector3(0, -0.095, -0.40) ## where the beam begins
const AHEAD := Vector3(0, 0.02, -1) ## not quite straight, as _crystal() cannot make those
const AXIS := -0.095 ## height of the body below the handle

const LOOKS := {
	"harvester_1": { "body": Color(0.60, 0.36, 0.21), "end": Color(0.74, 0.50, 0.30), "grip": Color(0.42, 0.24, 0.15), "ring": Color(0.86, 0.66, 0.34), "gem": Color(0.30, 0.92, 1.0), "metal": 0.0 },
	"harvester_2": { "body": Color(0.86, 0.62, 0.24), "end": Color(0.95, 0.76, 0.38), "grip": Color(0.46, 0.25, 0.15), "ring": Color(0.12, 0.52, 0.56), "gem": Color(1.0, 0.62, 0.16), "metal": 0.75 },
	"harvester_3": { "body": Color(0.27, 0.22, 0.52), "end": Color(0.40, 0.34, 0.70), "grip": Color(0.80, 0.60, 0.28), "ring": Color(0.98, 0.78, 0.36), "gem": Color(0.86, 0.40, 1.0), "metal": 0.55 },
}

static var _made := {}


static func tool(id: String) -> ArrayMesh:
	if not _made.has(id):
		_made[id] = _build(id)
	return _made[id]


static func _build(id: String) -> ArrayMesh:
	var look: Dictionary = LOOKS[id]
	var tier := int(id.get_slice("_", 1))
	var soft := MeshBuilder.new() # wood and leather
	var hard := MeshBuilder.new() # what shines
	var gems := MeshBuilder.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 40 + tier
	var shell := soft if tier == 1 else hard

	soft.tube(PackedVector3Array([Vector3(0, -0.07, 0.115), Vector3(0, -0.02, 0.095), Vector3(0, 0.0, 0.05), Vector3(0, 0.002, -0.01), Vector3(0, -0.004, -0.06), Vector3(0, -0.028, -0.10), Vector3(0, -0.07, -0.115)]),
			PackedFloat32Array([0.014, 0.016, 0.019, 0.018, 0.018, 0.016, 0.014]), 9, look["grip"], look["grip"])
	match tier:
		1: # a hollow branch
			_turned(shell, [[0.165, 0.0], [0.163, 0.034], [0.150, 0.046], [0.05, 0.050], [-0.08, 0.046], [-0.165, 0.052], [-0.200, 0.058], [-0.206, 0.046], [-0.17, 0.0]], look["body"], look["end"], 0.05)
			for at: float in [0.112, -0.115]:
				_ring(hard, at, 0.055, 0.030, look["ring"])
			var stub := Vector3(0.04, AXIS + 0.012, 0.02) # where a twig was, with a leaf
			soft.tube(PackedVector3Array([stub, stub + Vector3(0.035, 0.022, -0.03)]), PackedFloat32Array([0.013, 0.009]), 6, look["body"], look["end"])
			soft.leaf(stub + Vector3(0.033, 0.02, -0.028), Vector3(0.7, 0.5, -0.5).normalized(), Vector3.UP, 0.085, 0.05, Color(0.40, 0.74, 0.40), Vector3(0.3, 1, 0).normalized(), 0.0, 1.0)
		2: # a brass kettle with a glass eye on each side
			_turned(shell, [[0.175, 0.0], [0.172, 0.030], [0.150, 0.046], [0.120, 0.056], [0.02, 0.060], [-0.08, 0.056], [-0.130, 0.044], [-0.165, 0.050], [-0.205, 0.072], [-0.212, 0.068], [-0.17, 0.0]], look["body"], look["end"])
			for at: float in [0.112, -0.095, -0.145]:
				_ring(hard, at, 0.064 if at > -0.12 else 0.054, 0.022, look["ring"])
			for side: float in [-1.0, 1.0]:
				Props._crystal(gems, Vector3(side * 0.045, AXIS, 0.055), Vector3(side * 0.35, 0.0, -1.0), 0.10, 0.021, look["gem"], rng)
		3: # night blue with gold, and splinters that float around the tip
			_turned(shell, [[0.190, 0.0], [0.185, 0.020], [0.150, 0.042], [0.09, 0.058], [0.00, 0.062], [-0.09, 0.052], [-0.140, 0.042], [-0.175, 0.052], [-0.205, 0.066], [-0.212, 0.060], [-0.17, 0.0]], look["body"], look["end"])
			for at: float in [0.120, -0.06, -0.150]:
				_ring(hard, at, 0.060 if at > -0.1 else 0.048, 0.018, look["ring"])
			for i in 3: # fins
				var angle := PI * 0.5 + TAU * i / 3.0
				var out := Vector3(cos(angle), sin(angle), 0)
				hard.tube(PackedVector3Array([_at(out * 0.052, 0.10), _at(out * 0.088, 0.15), _at(out * 0.080, 0.205)]), PackedFloat32Array([0.012, 0.010, 0.002]), 6, look["ring"], look["ring"])
			Props._crystal(gems, Vector3(0, AXIS - 0.055, 0.075), Vector3(0, -0.12, -1.0), 0.13, 0.022, Color(0.35, 0.92, 1.0), rng)
			var halo := PackedVector3Array()
			for i in 25:
				halo.append(_at(Vector3(cos(TAU * i / 24.0), sin(TAU * i / 24.0), 0) * 0.082, -0.285))
			hard.tube(halo, _same(0.0065, 25), 6, look["ring"], look["ring"])
			for i in 3:
				var angle := -PI * 0.5 + TAU * i / 3.0
				Props._crystal(gems, _at(Vector3(cos(angle), sin(angle), 0) * 0.082, -0.255), AHEAD, 0.075, 0.013, Color(1.0, 0.55, 0.90), rng)

	# Three claws hold the crystal.
	for i in 3:
		var angle := PI * 0.5 + TAU * i / 3.0
		var out := Vector3(cos(angle), sin(angle), 0)
		var claws := soft if tier == 1 else hard
		claws.tube(PackedVector3Array([_at(out * 0.046, -0.185), _at(out * 0.066, -0.235), _at(out * 0.058, -0.285), _at(out * 0.034, -0.315)]), PackedFloat32Array([0.013, 0.012, 0.009, 0.004]), 6, look["ring"] if tier > 1 else look["body"], look["ring"] if tier > 1 else look["end"])
	Props._crystal(gems, _at(Vector3.ZERO, -0.175), AHEAD, 0.225, [0.030, 0.036, 0.040][tier - 1], look["gem"], rng)

	var mesh := ArrayMesh.new()
	gems.add_raw(mesh, Props.material("prop_crystal"))
	soft.add_raw(mesh, _surface(0.0, 0.62))
	hard.add_raw(mesh, _surface(look["metal"] if tier > 1 else 0.6, 0.34))
	return mesh


static func _at(across: Vector3, z: float) -> Vector3:
	return Vector3(across.x, AXIS + across.y, z)


static func _same(value: float, count: int) -> PackedFloat32Array:
	var list := PackedFloat32Array()
	list.resize(count)
	list.fill(value)
	return list


## A round body along z from a profile of [z, radius].
static func _turned(b: MeshBuilder, profile: Array, from: Color, to: Color, lumps := 0.0) -> void:
	var points := PackedVector3Array()
	var radii := PackedFloat32Array()
	for step: Array in profile:
		points.append(_at(Vector3.ZERO, step[0]))
		radii.append(step[1])
	var first := b.verts.size()
	b.tube(points, radii, 14, from, to, 1.0, lumps)
	for i in profile.size(): # tube() looks straight outwards; here the slope matters
		var before: Array = profile[maxi(i - 1, 0)]
		var after: Array = profile[mini(i + 1, profile.size() - 1)]
		var slope := Vector2(before[0] - after[0], after[1] - before[1]).normalized()
		for s in 15:
			var n := first + i * 15 + s
			b.normals[n] = (b.normals[n] * slope.x + Vector3(0, 0, slope.y)).normalized()


static func _ring(b: MeshBuilder, z: float, radius: float, wide: float, color: Color) -> void:
	_turned(b, [[z + wide * 0.5, radius - 0.008], [z + wide * 0.4, radius], [z - wide * 0.4, radius], [z - wide * 0.5, radius - 0.008]], color, color)


static func _surface(metal: float, rough: float) -> StandardMaterial3D:
	var look := StandardMaterial3D.new()
	look.vertex_color_use_as_albedo = true
	look.vertex_color_is_srgb = true
	look.metallic = metal
	look.metallic_specular = 0.5
	look.roughness = rough
	look.cull_mode = BaseMaterial3D.CULL_DISABLED
	return look
