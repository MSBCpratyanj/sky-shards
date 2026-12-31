extends RefCounted
## Builds the explorer as one smooth skinned mesh (a single draw call).
## The model faces -Z, the right side is +X and the feet stand at y = 0.
##
## Three surface builders do most of the work:
##   _loft  smooth body made of rounded cross-sections stacked along Y
##   _pad   padded panel that follows a loft (knee pads, visor, pockets)
##   _tube  tube or flat strap along a path
##
## Vertex data for shaders/player/character.gdshader:
##   COLOR    rgb = sRGB tint, a = baked occlusion
##   UV       metres along the surface, UV2 = distance in metres to the nearest seams
##   CUSTOM0  one packed number: roughness, metallic, kind (0 shell, 0.5 fabric, 1 visor), glow.
##            The Compatibility renderer only delivers the first component on skinned meshes.

enum Bone { HIPS, SPINE, CHEST, NECK, HEAD, ANTENNA, ANTENNA_TIP, PACK, ROLL,
	UPPER_ARM_R, FOREARM_R, HAND_R, UPPER_ARM_L, FOREARM_L, HAND_L,
	THIGH_R, SHIN_R, FOOT_R, TOE_R, THIGH_L, SHIN_L, FOOT_L, TOE_L,
	INDEX_R, FINGERS_R, THUMB_R, FINGERS_L, THUMB_L }

## Parent and rest position in model space. Every rest rotation is zero.
const BONES := [
	[-1, Vector3(0, 0.86, 0)], [0, Vector3(0, 0.96, 0)], [1, Vector3(0, 1.1, 0)],
	[2, Vector3(0, 1.33, 0.005)], [3, Vector3(0, 1.4, 0)],
	[4, Vector3(0.115, 1.69, 0.05)], [5, Vector3(0.115, 1.77, 0.05)],
	[2, Vector3(0, 1.1, 0.12)], [7, Vector3(0, 1.28, 0.2)],
	[2, Vector3(0.212, 1.232, 0)], [9, Vector3(0.212, 0.985, 0)], [10, Vector3(0.212, 0.765, 0)],
	[2, Vector3(-0.212, 1.232, 0)], [12, Vector3(-0.212, 0.985, 0)], [13, Vector3(-0.212, 0.765, 0)],
	[0, Vector3(0.095, 0.83, 0)], [15, Vector3(0.095, 0.46, 0)],
	[16, Vector3(0.095, 0.1, 0)], [17, Vector3(0.095, 0.03, -0.09)],
	[0, Vector3(-0.095, 0.83, 0)], [19, Vector3(-0.095, 0.46, 0)],
	[20, Vector3(-0.095, 0.1, 0)], [21, Vector3(-0.095, 0.03, -0.09)],
	[11, Vector3(0.212, 0.676, -0.0375)], [11, Vector3(0.212, 0.676, 0.011)], [11, Vector3(0.204, 0.728, -0.030)],
	[14, Vector3(-0.212, 0.676, -0.0125)], [14, Vector3(-0.204, 0.728, -0.030)],
]

const FRONT := -PI / 2.0

## Tint, roughness, metallic, kind, glow.
const MATERIALS := {
	"suit": [Color(0.97, 0.53, 0.22), 0.82, 0.0, 0.5, 0.0],
	"suit_dark": [Color(0.80, 0.38, 0.15), 0.85, 0.0, 0.5, 0.0],
	"dark": [Color(0.20, 0.19, 0.31), 0.78, 0.0, 0.5, 0.0],
	"rubber": [Color(0.15, 0.15, 0.22), 0.62, 0.0, 0.0, 0.0],
	"cream": [Color(0.93, 0.89, 0.79), 0.36, 0.0, 0.0, 0.0],
	"cream_cloth": [Color(0.88, 0.83, 0.72), 0.85, 0.0, 0.5, 0.0],
	"stripe": [Color(0.94, 0.44, 0.15), 0.38, 0.0, 0.0, 0.0],
	"teal": [Color(0.16, 0.60, 0.57), 0.84, 0.0, 0.5, 0.0],
	"teal_dark": [Color(0.10, 0.43, 0.45), 0.84, 0.0, 0.5, 0.0],
	"teal_shell": [Color(0.13, 0.55, 0.53), 0.42, 0.0, 0.0, 0.0],
	"boot": [Color(0.13, 0.46, 0.46), 0.55, 0.0, 0.0, 0.0],
	"purple": [Color(0.60, 0.40, 0.80), 0.9, 0.0, 0.5, 0.0],
	"purple_light": [Color(0.70, 0.52, 0.86), 0.9, 0.0, 0.5, 0.0],
	"metal": [Color(0.70, 0.72, 0.78), 0.32, 0.85, 0.0, 0.0],
	"gold": [Color(0.95, 0.70, 0.30), 0.32, 0.85, 0.0, 0.0],
	"visor": [Color(0.05, 0.12, 0.27), 0.07, 0.0, 1.0, 0.0],
	"pink": [Color(1.0, 0.28, 0.55), 0.35, 0.0, 0.0, 0.28],
	"lamp": [Color(0.72, 0.96, 1.0), 0.3, 0.0, 0.0, 1.0],
	"red": [Color(0.95, 0.25, 0.22), 0.4, 0.0, 0.0, 0.25],
}

static var _cached: ArrayMesh

var _vertices := PackedVector3Array()
var _normals := PackedVector3Array()
var _tangents := PackedFloat32Array()
var _uvs := PackedVector2Array()
var _seams := PackedVector2Array()
var _colors := PackedColorArray()
var _custom := PackedFloat32Array()
var _bones := PackedInt32Array()
var _weights := PackedFloat32Array()
var _indices := PackedInt32Array()
var _mirror := false


static func get_mesh() -> ArrayMesh:
	if _cached == null:
		_cached = new()._build()
	return _cached


## Cross-section: y, half width, half depth front, half depth back, centre x, centre z, squareness.
static func _key(y: float, rx: float, front: float, back := -1.0, cx := 0.0, cz := 0.0,
		power := 2.0) -> PackedFloat32Array:
	return PackedFloat32Array([y, rx, front, front if back < 0.0 else back, cx, cz, power])


func _build() -> ArrayMesh:
	var torso := _build_torso()
	_build_harness(torso)
	_build_pack()
	_build_head()
	for side in 2:
		_mirror = side == 1
		_build_leg(side)
		_build_arm(side)
	_mirror = false

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _vertices
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_TANGENT] = _tangents
	arrays[Mesh.ARRAY_TEX_UV] = _uvs
	arrays[Mesh.ARRAY_TEX_UV2] = _seams
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_CUSTOM0] = _custom
	arrays[Mesh.ARRAY_BONES] = _bones
	arrays[Mesh.ARRAY_WEIGHTS] = _weights
	arrays[Mesh.ARRAY_INDEX] = _indices
	# The importer adds automatic levels of detail, chosen by size on screen.
	var importer := ImporterMesh.new()
	importer.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, null, "",
		Mesh.ARRAY_CUSTOM_R_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	importer.generate_lods(60.0, 25.0, [])
	return importer.get_mesh()


# --- Body parts ---------------------------------------------------------------------------

func _build_torso() -> Array:
	var keys := [
		_key(0.722, 0.012, 0.012), _key(0.735, 0.085, 0.07, 0.08),
		_key(0.775, 0.145, 0.105, 0.12, 0, 0, 2.2), _key(0.84, 0.17, 0.12, 0.134, 0, 0, 2.3),
		_key(0.90, 0.162, 0.118, 0.124, 0, 0, 2.3), _key(0.96, 0.152, 0.114, 0.112, 0, 0, 2.3),
		_key(1.03, 0.160, 0.124, 0.112, 0, 0, 2.35), _key(1.10, 0.177, 0.135, 0.116, 0, 0, 2.4),
		_key(1.17, 0.190, 0.137, 0.120, 0, 0, 2.4), _key(1.23, 0.194, 0.127, 0.119, 0, 0, 2.3),
		_key(1.28, 0.192, 0.110, 0.112, 0, 0, 2.1), _key(1.315, 0.160, 0.097, 0.104, 0, 0.002),
		_key(1.345, 0.112, 0.091, 0.097, 0, 0.004), _key(1.372, 0.098, 0.090, 0.095, 0, 0.005),
	]
	var folds := func(y: float, a: float) -> float:
		return 0.0045 * exp(-pow((y - 1.0) / 0.055, 2.0)) * sin(y * 150.0 + 1.6 * sin(a * 2.0)) \
			+ 0.003 * exp(-pow((y - 0.80) / 0.04, 2.0)) * sin(y * 130.0 + 2.0 * cos(a * 2.0))
	var skin := func(p: Vector3) -> Vector3:
		if p.y < 1.03:
			return Vector3(Bone.HIPS, Bone.SPINE, smoothstep(0.88, 1.0, p.y))
		return Vector3(Bone.SPINE, Bone.CHEST, smoothstep(1.03, 1.14, p.y))
	_loft(keys, "suit", skin, { "seg": 40, "rings": 64, "bump": folds,
		"seams": [FRONT, 0.35, PI - 0.35, PI / 2.0], "bands": [[11.2, "suit"], [13.0, "dark"]] })

	# Dark side panels, a raised belt with a buckle and pouches.
	for a: float in [0.0, PI]:
		_pad(keys, 6.6, a, 1.6, 0.36, 0.004, "dark", skin, { "power": 3.0 })
	_loft(keys, "rubber", Bone.HIPS, { "seg": 48, "rings": 8, "from": 3.95, "to": 4.75,
		"bump": func(y: float, _a: float) -> float:
			return -0.004 + 0.016 * pow(clampf(1.0 - pow((y - 0.918) / 0.0245, 4.0), 0.0, 1.0), 0.4) })
	_box(_facing(keys, 4.35, FRONT, 0.012), Vector3(0.028, 0.021, 0.007), 0.006, "gold", Bone.HIPS, 0.002)
	_box(_facing(keys, 4.35, FRONT, 0.018), Vector3(0.015, 0.010, 0.006), 0.004, "rubber", Bone.HIPS)
	for a: float in [FRONT + 0.72, FRONT - 0.72, 0.12, PI - 0.12, PI / 2.0]:
		var wide := 0.034 if absf(a - FRONT) < 1.0 else 0.04
		_box(_facing(keys, 4.15, a, 0.024), Vector3(wide, 0.036, 0.02), 0.013, "teal", Bone.HIPS, 0.005)
		_box(_facing(keys, 4.45, a, 0.027), Vector3(wide + 0.003, 0.016, 0.021), 0.009, "teal_dark", Bone.HIPS, 0.002)
		_box(_facing(keys, 4.32, a, 0.049), Vector3(0.007, 0.009, 0.004), 0.003, "metal", Bone.HIPS)
	return keys


## Backpack straps, chest strap and the chest unit with its lamp.
func _build_harness(torso: Array) -> void:
	for side: float in [1.0, -1.0]:
		var points := PackedVector3Array()
		var normals := PackedVector3Array()
		# Over the shoulder, in a plane of constant x, from the back to the lower chest.
		for i in 25:
			var angle := lerpf(-0.55, 3.35, i / 24.0) # 0 is backwards, PI/2 up, PI forwards.
			var out := Vector3(0, sin(angle), cos(angle))
			var x := side * (0.092 + 0.012 * smoothstep(2.4, 3.4, angle))
			points.append(_torso_exit(torso, Vector3(x, 1.12, 0), out) + out * 0.006)
		# Then around the ribs to the bottom of the pack.
		for i in 9:
			var a := lerpf(FRONT + 0.72, PI / 2.0 - 0.75, i / 8.0)
			var p := _surface(torso, lerpf(6.0, 5.6, i / 8.0), a, 0.006)
			points.append(Vector3(p.x * side, p.y, p.z))
		points = _smooth_path(points, 2)
		for i in points.size():
			var along := points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]
			var out := Vector3(points[i].x * 0.6, points[i].y - 1.12, points[i].z)
			normals.append((out - along * out.dot(along) / along.length_squared()).normalized())
		_tube(points, 1.0, "dark", Bone.CHEST, { "normals": normals, "flat": Vector2(0.023, 0.007), "seg": 8 })
		var buckle := Transform3D(Basis.IDENTITY, _torso_exit(torso, Vector3(side * 0.098, 1.2, 0), Vector3.FORWARD))
		_box(buckle.translated(Vector3(0, 0, -0.012)), Vector3(0.028, 0.013, 0.007), 0.005, "metal", Bone.CHEST)

	var strap := PackedVector3Array()
	for i in 9:
		strap.append(_torso_exit(torso, Vector3(lerpf(-0.09, 0.09, i / 8.0), 1.145, 0), Vector3.FORWARD) + Vector3.FORWARD * 0.01)
	var forward := PackedVector3Array()
	forward.resize(9)
	forward.fill(Vector3.FORWARD)
	_tube(strap, 1.0, "dark", Bone.CHEST, { "normals": forward, "flat": Vector2(0.012, 0.006), "seg": 8 })

	var unit := Transform3D(Basis(Vector3.RIGHT, 0.04), Vector3(0, 1.148, -0.152))
	_box(unit, Vector3(0.052, 0.036, 0.018), 0.012, "cream", Bone.CHEST, 0.003)
	_dome(unit * Transform3D(Basis.IDENTITY, Vector3(-0.02, 0.004, -0.019)), 0.021, 0.006, "rubber")
	_dome(unit * Transform3D(Basis.IDENTITY, Vector3(-0.02, 0.004, -0.023)), 0.0155, 0.009, "lamp")
	for i in 3:
		_dome(unit * Transform3D(Basis.IDENTITY, Vector3(0.018, 0.016 - i * 0.015, -0.0195)), 0.0052, 0.004,
			["red", "gold", "teal_shell"][i])
	# Hose from the chest unit into the pack side.
	_tube(_smooth_path(PackedVector3Array([Vector3(0.045, 1.125, -0.155), Vector3(0.08, 1.08, -0.165),
		Vector3(0.14, 1.04, -0.13), Vector3(0.185, 1.03, -0.05), Vector3(0.175, 1.035, 0.05),
		Vector3(0.12, 1.05, 0.13)]), 3), 0.0095, "rubber", Bone.CHEST, { "seg": 10, "ribs": true })


func _build_pack() -> void:
	var at := Transform3D(Basis(Vector3.RIGHT, -0.03), Vector3(0, 1.085, 0.205))
	_box(at, Vector3(0.134, 0.168, 0.075), 0.055, "teal", Bone.PACK, 0.014, 4)
	_box(at.translated_local(Vector3(0, 0.125, 0.006)), Vector3(0.140, 0.052, 0.080), 0.036, "teal_dark", Bone.PACK, 0.008, 3)
	# Lower pocket with its flap, and closing straps.
	_box(at.translated_local(Vector3(0, -0.072, 0.082)), Vector3(0.088, 0.062, 0.026), 0.022, "teal", Bone.PACK, 0.008, 3)
	_box(at.translated_local(Vector3(0, -0.026, 0.090)), Vector3(0.092, 0.022, 0.024), 0.012, "teal_dark", Bone.PACK, 0.004)
	for x: float in [-0.058, 0.058]:
		_box(at.translated_local(Vector3(x, 0.045, 0.083)), Vector3(0.011, 0.095, 0.008), 0.004, "cream_cloth", Bone.PACK)
		_box(at.translated_local(Vector3(x, 0.03, 0.092)), Vector3(0.016, 0.012, 0.006), 0.004, "metal", Bone.PACK)
		_box(at.translated_local(Vector3(x, -0.036, 0.115)), Vector3(0.009, 0.014, 0.004), 0.003, "metal", Bone.PACK)
	# A small reflective badge.
	_box(at.translated_local(Vector3(0, 0.045, 0.087)), Vector3(0.022, 0.022, 0.005), 0.004, "stripe", Bone.PACK, 0.002)

	# Side tanks.
	var tank := [_key(-0.125, 0.004, 0.004), _key(-0.122, 0.02, 0.02), _key(-0.108, 0.033, 0.033),
		_key(-0.085, 0.037, 0.037), _key(0.0, 0.037, 0.037), _key(0.085, 0.037, 0.037),
		_key(0.108, 0.033, 0.033), _key(0.122, 0.02, 0.02), _key(0.125, 0.004, 0.004)]
	for x: float in [-0.163, 0.163]:
		var xf := at.translated_local(Vector3(x, -0.03, 0.02))
		_loft(tank, "cream", Bone.PACK, { "seg": 20, "rings": 24, "xf": xf,
			"bands": [[2.6, "cream"], [3.4, "stripe"], [8.0, "cream"]] })
		for y: float in [-0.055, 0.06]:
			_ring(xf.translated_local(Vector3(0, y, 0)), 0.038, 0.007, "rubber", Bone.PACK)
		_loft([_key(0.115, 0.012, 0.012), _key(0.14, 0.012, 0.012), _key(0.143, 0.017, 0.017), _key(0.156, 0.017, 0.017),
			_key(0.16, 0.013, 0.013), _key(0.161, 0.001, 0.001)], "metal", Bone.PACK, { "seg": 14, "rings": 12, "xf": xf })

	# Bedroll across the top, along X.
	var across := Transform3D(Basis(Vector3.BACK, -PI / 2.0), Vector3(0, 1.318, 0.215))
	var roll := [_key(-0.186, 0.002, 0.002), _key(-0.187, 0.03, 0.03), _key(-0.187, 0.049, 0.049), _key(-0.18, 0.059, 0.059),
		_key(-0.165, 0.062, 0.062), _key(-0.09, 0.0615, 0.0615), _key(0.0, 0.062, 0.062), _key(0.09, 0.0615, 0.0615),
		_key(0.165, 0.062, 0.062), _key(0.18, 0.059, 0.059), _key(0.187, 0.049, 0.049), _key(0.187, 0.03, 0.03), _key(0.186, 0.002, 0.002)]
	var lumps := func(y: float, a: float) -> float:
		var pinch := exp(-pow((absf(y) - 0.1) / 0.014, 2.0)) * 0.007
		return 0.0022 * sin(a * 5.0 + y * 25.0) * smoothstep(0.19, 0.16, absf(y)) - pinch
	_loft(roll, "purple", Bone.ROLL, { "seg": 24, "rings": 44, "xf": across, "bump": lumps, "seams": [1.2],
		"bands": [[2.6, "purple_light"], [9.4, "purple"], [12.0, "purple_light"]] })
	for x: float in [-0.1, 0.1]:
		_ring(across.translated_local(Vector3(0, x, 0)), 0.0575, 0.007, "rubber", Bone.ROLL, 0.013)
	for end: float in [-0.188, 0.188]: # Rolled layers.
		for radius: float in [0.016, 0.031]:
			_ring(across.translated_local(Vector3(0, end, 0)), radius, 0.0028, "purple", Bone.ROLL)


func _build_head() -> void:
	# The helmet is lofted from ear to ear, so its poles hide under the ear caps and
	# the orange crest is a clean band over the top.
	var keys := []
	for i in 25:
		var angle := PI * i / 24.0
		var s := maxf(sin(angle), 0.01)
		keys.append(_key(-0.196 * cos(angle), 0.202 * s, 0.206 * s, 0.208 * s, 0.0, 0.0, 2.08))
	var xf := Transform3D(Basis(Vector3.BACK, -PI / 2.0), Vector3(0, 1.548, 0))
	_loft(keys, "cream", Bone.HEAD, { "seg": 48, "rings": 36, "xf": xf, "rows": [6.5, 17.5],
		"bands": [[10.5, "cream"], [13.5, "stripe"], [24.0, "cream"]], "hseams": [6.5, 10.5, 13.5, 17.5] })

	var tilt := FRONT + 0.03
	_pad(keys, 12.0, tilt, 7.7, 0.62, 0.012, "visor", Bone.HEAD, { "xf": xf, "power": 2.7, "dome": 0.012, "seg": 48, "worn": 0.0 })
	var rim := _outline(keys, 12.0, tilt, 7.9, 0.65, 2.7, 0.005, 56, xf)
	_tube(rim, 0.0155, "rubber", Bone.HEAD, { "closed": true, "seg": 10 })
	_tube(_outline(keys, 12.0, tilt, 8.35, 0.71, 2.7, 0.0, 56, xf), 0.0095, "cream", Bone.HEAD, { "closed": true, "seg": 8 })

	# Ear caps, a vent at the back and the antenna.
	for side: float in [1.0, -1.0]:
		var ear := Transform3D(Basis(Vector3.BACK, -PI / 2.0 * side), Vector3(0.166 * side, 1.545, 0.012))
		_loft([_key(0, 0.064, 0.064), _key(0.018, 0.063, 0.063), _key(0.029, 0.057, 0.057), _key(0.034, 0.046, 0.046), _key(0.035, 0.001, 0.001)],
			"teal_shell", Bone.HEAD, { "seg": 28, "rings": 12, "xf": ear, "hseams": [2.5] })
		# A comms pod with grille bars, tilted so the round cap does not read as an eye.
		var pod := Transform3D(Basis(Vector3.RIGHT, -0.35), Vector3(0.203 * side, 1.545, 0.012))
		_box(pod, Vector3(0.013, 0.024, 0.044), 0.011, "teal_shell", Bone.HEAD, 0.002)
		for i in 3:
			_box(pod.translated_local(Vector3(0.012 * side, 0, -0.022 + i * 0.016)), Vector3(0.005, 0.015, 0.0042), 0.003, "rubber", Bone.HEAD)
	for i in 3:
		_box(Transform3D(Basis(Vector3.RIGHT, 0.34 - i * 0.12), Vector3(0, 1.462 + i * 0.026, 0.187 + i * 0.0065)),
			Vector3(0.05 - i * 0.004, 0.007, 0.010), 0.005, "rubber", Bone.HEAD)
	var mount := Vector3(0.115, 1.69, 0.05)
	_loft([_key(-0.012, 0.024, 0.024), _key(0.006, 0.021, 0.021), _key(0.014, 0.013, 0.013), _key(0.022, 0.008, 0.008), _key(0.022, 0.001, 0.001)],
		"rubber", Bone.HEAD, { "seg": 18, "rings": 14, "xf": Transform3D(Basis(Vector3.BACK, -0.3), mount) })
	var whip := func(p: Vector3) -> Vector3:
		return Vector3(Bone.ANTENNA, Bone.ANTENNA_TIP, smoothstep(1.74, 1.8, p.y))
	var rod := PackedVector3Array()
	for i in 9:
		rod.append(mount + Vector3.UP * (0.005 + i * 0.0185))
	_tube(rod, 0.0048, "metal", whip, { "seg": 8 })
	_ellipsoid(Vector3(0.115, 1.86, 0.05), Vector3.ONE * 0.024, "pink", Bone.ANTENNA_TIP)

	# Collar: a soft dark neck and a metal locking ring.
	_ring(Transform3D(Basis.IDENTITY, Vector3(0, 1.362, 0.004)), 0.118, 0.021, "metal", Bone.NECK, 0.019, 40)
	_ring(Transform3D(Basis.IDENTITY, Vector3(0, 1.334, 0.004)), 0.121, 0.016, "rubber", Bone.CHEST, 0.013, 40)


func _build_leg(side: int) -> void:
	var offset := side * 4
	var skin := func(p: Vector3) -> Vector3:
		return Vector3(Bone.THIGH_R + offset, Bone.SHIN_R + offset, smoothstep(0.525, 0.395, p.y))
	var x := 0.095
	var keys := [
		_key(0.18, 0.064, 0.064, 0.066, x, 0.004), _key(0.24, 0.074, 0.074, 0.078, x, 0.004),
		_key(0.30, 0.076, 0.075, 0.083, x, 0.004), _key(0.36, 0.073, 0.073, 0.080, x, 0.002),
		_key(0.42, 0.071, 0.074, 0.073, x), _key(0.47, 0.073, 0.079, 0.073, x),
		_key(0.53, 0.077, 0.080, 0.077, x), _key(0.60, 0.084, 0.085, 0.085, x),
		_key(0.68, 0.090, 0.092, 0.095, x), _key(0.76, 0.091, 0.096, 0.104, x),
		_key(0.81, 0.082, 0.090, 0.100, x), _key(0.845, 0.055, 0.065, 0.070, x), _key(0.86, 0.004, 0.004, 0.004, x),
	]
	var folds := func(y: float, a: float) -> float:
		var back := 0.5 + 0.5 * sin(a)
		return 0.0065 * exp(-pow((y - 0.45) / 0.06, 2.0)) * (0.25 + back) * sin(y * 135.0 + 1.5 * cos(a * 1.0 + 0.5)) \
			+ 0.0055 * exp(-pow((y - 0.285) / 0.035, 2.0)) * sin(y * 140.0 + 1.8 * sin(a + 1.0)) \
			+ 0.0045 * exp(-pow((y - 0.75) / 0.05, 2.0)) * (1.0 - 0.6 * back) * sin(y * 120.0 + a * 1.5)
	_loft(keys, "suit", skin, { "seg": 26, "rings": 70, "bump": folds, "seams": [0.0, PI] })
	_pad(keys, 4.85, FRONT, 1.35, 0.85, 0.013, "rubber", skin, { "power": 2.6, "dome": 0.010, "seg": 32 })
	_pad(keys, 4.95, FRONT, 0.72, 0.5, 0.030, "cream", skin, { "power": 2.6, "dome": 0.004, "seg": 28, "sink": 0.012 })
	for y: float in [0.425, 0.505]: # Knee pad straps.
		_loft(keys, "rubber", skin, { "seg": 28, "rings": 5, "from": _t_at(keys, y - 0.011), "to": _t_at(keys, y + 0.011),
			"bump": func(at: float, _a: float) -> float: return 0.0065 - 0.011 * pow(absf(at - y) / 0.011, 4.0) })
	# Cargo pocket on the outer thigh.
	_pad(keys, 8.0, 0.0, 0.95, 0.52, 0.013, "suit", skin, { "power": 4.5, "dome": 0.006, "seg": 32 })
	_pad(keys, 8.65, 0.0, 0.32, 0.56, 0.020, "suit_dark", skin, { "power": 4.0, "dome": 0.002, "seg": 32 })

	# Boot: sole outline at the bottom, shaft at the top, in one continuous surface.
	var boot := [
		_key(0.026, 0.060, 0.158, 0.080, x, 0.006, 2.5), _key(0.044, 0.064, 0.166, 0.086, x, 0.006, 2.5),
		_key(0.066, 0.0645, 0.160, 0.087, x, 0.006, 2.4), _key(0.088, 0.063, 0.139, 0.085, x, 0.006, 2.3),
		_key(0.110, 0.063, 0.112, 0.082, x, 0.006, 2.2), _key(0.138, 0.065, 0.089, 0.079, x, 0.006, 2.1),
		_key(0.170, 0.069, 0.078, 0.078, x, 0.006), _key(0.205, 0.075, 0.078, 0.080, x, 0.006),
		_key(0.240, 0.081, 0.082, 0.085, x, 0.006), _key(0.262, 0.084, 0.085, 0.088, x, 0.006),
	]
	var foot := func(p: Vector3) -> Vector3:
		if p.z < -0.03 and p.y < 0.13:
			return Vector3(Bone.FOOT_R + offset, Bone.TOE_R + offset, smoothstep(-0.06, -0.115, p.z))
		return Vector3(Bone.FOOT_R + offset, Bone.SHIN_R + offset, smoothstep(0.12, 0.19, p.y))
	var creases := func(y: float, a: float) -> float:
		return 0.003 * exp(-pow((y - 0.135) / 0.03, 2.0)) * sin(y * 170.0 + 1.2 * sin(a)) * (0.5 - 0.5 * sin(a))
	_loft(boot, "boot", foot, { "seg": 36, "rings": 32, "bump": creases, "seams": [0.55, PI - 0.55], "hseams": [1.2] })
	_loft([ _key(0.0, 0.002, 0.002, 0.002, x, -0.03), _key(0.0, 0.052, 0.13, 0.07, x, 0.006, 2.5),
			_key(0.001, 0.063, 0.160, 0.084, x, 0.006, 2.5), _key(0.007, 0.069, 0.171, 0.0915, x, 0.006, 2.5),
			_key(0.024, 0.071, 0.174, 0.0935, x, 0.006, 2.5), _key(0.034, 0.069, 0.171, 0.0915, x, 0.006, 2.5),
			_key(0.037, 0.060, 0.158, 0.082, x, 0.006, 2.5)],
		"rubber", foot, { "seg": 40, "rings": 18, "hseams": [4.0] })
	_pad(boot, 1.9, FRONT, 1.55, 0.98, 0.007, "rubber", foot, { "power": 2.6, "dome": 0.003, "seg": 32 }) # Toe cap.
	_pad(boot, 2.0, PI / 2.0, 1.6, 0.7, 0.006, "rubber", foot, { "power": 2.6, "seg": 24 }) # Heel counter.
	# Padded cuff and instep straps.
	_ring(Transform3D(Basis.IDENTITY, Vector3(x, 0.262, 0.0075)), 0.081, 0.013, "teal_dark", Bone.SHIN_R + offset, 0.017, 32)
	for t: float in [4.55, 6.5]:
		_loft(boot, "cream_cloth" if t > 5.0 else "rubber", foot, { "seg": 32, "rings": 6, "from": t - 0.4, "to": t + 0.4,
			"bump": func(at: float, _a: float) -> float:
				return 0.008 - 0.012 * pow(absf(_t_at(boot, at) - t) / 0.4, 4.0) })
		_box(_facing(boot, t, FRONT + 0.75, 0.012), Vector3(0.012, 0.012, 0.005), 0.004, "metal",
			(Bone.SHIN_R if t > 5.0 else Bone.FOOT_R) + offset)


func _build_arm(side: int) -> void:
	var offset := side * 3
	var x := 0.212
	var skin := func(p: Vector3) -> Vector3:
		return Vector3(Bone.UPPER_ARM_R + offset, Bone.FOREARM_R + offset, smoothstep(1.035, 0.935, p.y))
	var keys := [
		_key(0.752, 0.044, 0.046, 0.046, x), _key(0.80, 0.053, 0.055, 0.055, x), _key(0.86, 0.057, 0.059, 0.059, x),
		_key(0.92, 0.057, 0.058, 0.060, x), _key(0.985, 0.056, 0.057, 0.061, x), _key(1.05, 0.060, 0.062, 0.062, x),
		_key(1.12, 0.066, 0.068, 0.068, x), _key(1.18, 0.071, 0.074, 0.074, x), _key(1.23, 0.071, 0.075, 0.075, x),
		_key(1.260, 0.061, 0.065, 0.065, x - 0.008), _key(1.281, 0.038, 0.044, 0.044, x - 0.018), _key(1.286, 0.003, 0.003, 0.003, x - 0.022),
	]
	var folds := func(y: float, a: float) -> float:
		var inner := 0.5 - 0.5 * sin(a)
		return 0.006 * exp(-pow((y - 0.985) / 0.05, 2.0)) * (0.3 + inner) * sin(y * 145.0 + 1.4 * cos(a)) \
			+ 0.004 * exp(-pow((y - 0.83) / 0.03, 2.0)) * sin(y * 150.0 + 1.6 * sin(a)) \
			+ 0.0035 * exp(-pow((y - 1.15) / 0.035, 2.0)) * sin(y * 130.0 + a)
	_loft(keys, "suit", skin, { "seg": 24, "rings": 62, "bump": folds, "seams": [PI / 2.0 - 0.6],
		"bands": [[5.75, "suit"], [6.25, "cream_cloth"], [11.0, "suit"]], "hseams": [5.75, 6.25] })
	_pad(keys, 4.0, PI / 2.0, 0.95, 0.85, 0.008, "rubber", skin, { "power": 2.6, "dome": 0.008, "seg": 28 }) # Elbow.
	_pad(keys, 8.15, 0.1, 1.55, 1.15, 0.011, "cream", Bone.UPPER_ARM_R + offset, { "power": 2.5, "dome": 0.006, "seg": 40 })
	_pad(keys, 8.3, 0.1, 0.62, 0.5, 0.019, "teal_shell", Bone.UPPER_ARM_R + offset, { "power": 3.0, "dome": 0.002, "seg": 28 })

	# Glove: cuff, palm, four curled fingers and a thumb. The palm faces the body.
	var hand := Bone.HAND_R + offset
	var cuff := func(p: Vector3) -> Vector3:
		return Vector3(hand, Bone.FOREARM_R + offset, smoothstep(0.755, 0.785, p.y))
	_loft([_key(0.742, 0.036, 0.042, 0.042, x), _key(0.755, 0.047, 0.050, 0.050, x), _key(0.775, 0.056, 0.058, 0.058, x),
			_key(0.812, 0.063, 0.065, 0.065, x), _key(0.820, 0.062, 0.064, 0.064, x), _key(0.820, 0.052, 0.054, 0.054, x)],
		"cream_cloth", cuff, { "seg": 28, "rings": 20, "bands": [[2.0, "cream_cloth"], [3.0, "dark"], [5.0, "cream_cloth"]] })
	_loft([_key(0.652, 0.004, 0.012, 0.012, x), _key(0.656, 0.021, 0.043, 0.041, x, 0, 2.4), _key(0.672, 0.0285, 0.051, 0.048, x, 0, 2.4),
			_key(0.70, 0.031, 0.053, 0.049, x, 0, 2.3), _key(0.73, 0.0315, 0.047, 0.045, x, 0, 2.2), _key(0.765, 0.034, 0.038, 0.038, x)],
		"cream_cloth", hand, { "seg": 28, "rings": 20, "seams": [0.0] })
	# The fingers can close around a grip, see player_model.gd.
	var joint := func(bone: int, root: float) -> Variant:
		return func(p: Vector3) -> Vector3: return Vector3(bone, hand, smoothstep(root - 0.022, root + 0.004, p.y))
	for i in 4:
		var z := -0.0375 + i * 0.0245
		var reach: float = [0.92, 1.05, 1.0, 0.82][i]
		_tube(_smooth_path(PackedVector3Array([Vector3(x + 0.004, 0.678, z), Vector3(x + 0.003, 0.64, z * 1.02),
			Vector3(x - 0.008, 0.64 - 0.032 * reach, z), Vector3(x - 0.029, 0.64 - 0.052 * reach, z * 0.95)]), 2),
			0.0152 if i < 3 else 0.0138, "cream_cloth", joint.call(Bone.FINGERS_L if side == 1 else (Bone.INDEX_R if i == 0 else Bone.FINGERS_R), 0.676), { "seg": 9, "taper": 0.85 })
	_tube(_smooth_path(PackedVector3Array([Vector3(x - 0.006, 0.735, -0.026), Vector3(x - 0.012, 0.708, -0.055),
		Vector3(x - 0.02, 0.675, -0.068), Vector3(x - 0.028, 0.652, -0.066)]), 2), 0.0172, "cream_cloth", joint.call(Bone.THUMB_L if side == 1 else Bone.THUMB_R, 0.728), { "seg": 9, "taper": 0.82 })
	_box(Transform3D(Basis.IDENTITY, Vector3(x + 0.029, 0.702, -0.001)), Vector3(0.007, 0.024, 0.034), 0.006, "dark", hand, 0.003)
	if side == 1: # Wrist computer on the left arm.
		_box(Transform3D(Basis.IDENTITY, Vector3(x + 0.058, 0.862, 0)), Vector3(0.012, 0.032, 0.026), 0.008, "rubber", Bone.FOREARM_L, 0.002)
		_box(Transform3D(Basis.IDENTITY, Vector3(x + 0.0695, 0.862, 0)), Vector3(0.003, 0.022, 0.018), 0.002, "lamp", Bone.FOREARM_L)
		_ring(Transform3D(Basis.IDENTITY, Vector3(x, 0.862, 0)), 0.059, 0.005, "rubber", Bone.FOREARM_L, 0.013)


# --- Surface builders -----------------------------------------------------------------------

## Interpolated cross-section at a fractional key index (Catmull-Rom).
func _section(keys: Array, t: float) -> PackedFloat32Array:
	var last := keys.size() - 1
	var i := clampi(int(t), 0, last - 1)
	var f := clampf(t - i, 0.0, 1.0)
	var a: PackedFloat32Array = keys[maxi(i - 1, 0)]
	var b: PackedFloat32Array = keys[i]
	var c: PackedFloat32Array = keys[i + 1]
	var d: PackedFloat32Array = keys[mini(i + 2, last)]
	var result := PackedFloat32Array()
	result.resize(7)
	for k in 7:
		result[k] = cubic_interpolate(b[k], c[k], a[k], d[k], f)
	return result


func _section_point(s: PackedFloat32Array, a: float, out: float) -> Vector3:
	var c := cos(a)
	var n := sin(a)
	var p := 2.0 / s[6]
	return Vector3(
		s[4] + s[1] * signf(c) * pow(absf(c), p) + c * out,
		s[0],
		s[5] + (s[2] if n < 0.0 else s[3]) * signf(n) * pow(absf(n), p) + n * out)


func _surface(keys: Array, t: float, a: float, out := 0.0) -> Vector3:
	return _section_point(_section(keys, t), a, out)


## Key index at height y.
func _t_at(keys: Array, y: float) -> float:
	var low := 0.0
	var high := keys.size() - 1.0
	for i in 14:
		var middle := (low + high) * 0.5
		if _section(keys, middle)[0] < y:
			low = middle
		else:
			high = middle
	return (low + high) * 0.5


## Where a ray from inside the torso leaves it.
func _torso_exit(keys: Array, from: Vector3, direction: Vector3) -> Vector3:
	var low := 0.0
	var high := 0.4
	for i in 14:
		var middle := (low + high) * 0.5
		var p := from + direction * middle
		var inside := p.y < 1.37
		if inside:
			var s := _section(keys, _t_at(keys, p.y))
			var depth := s[2] if p.z < 0.0 else s[3]
			inside = pow(absf(p.x) / s[1], s[6]) + pow(absf(p.z) / depth, s[6]) < 1.0
		if inside:
			low = middle
		else:
			high = middle
	return from + direction * low


## Transform on a loft surface whose -Z axis points outwards.
func _facing(keys: Array, t: float, a: float, out: float) -> Transform3D:
	var at := _surface(keys, t, a, out)
	var along := _surface(keys, t, a + 0.05, out) - _surface(keys, t, a - 0.05, out)
	var up := _surface(keys, t + 0.05, a, out) - _surface(keys, t - 0.05, a, out)
	var normal := up.cross(along).normalized()
	return Transform3D(Basis.looking_at(normal, Vector3.UP), at)


## Options: seg, rings, from, to, bump(y, angle), xf, seams (angles), hseams (key indices),
## bands ([[end index, material], ...]), rows (extra key indices that get an exact ring).
func _loft(keys: Array, mat: String, skin: Variant, options := {}) -> void:
	var seg: int = options.get("seg", 24)
	var rings: int = options.get("rings", 16)
	var from: float = options.get("from", 0.0)
	var to: float = options.get("to", keys.size() - 1.0)
	var xf: Transform3D = options.get("xf", Transform3D.IDENTITY)
	var bump: Callable = options.get("bump", Callable())
	var seams: Array = options.get("seams", [])
	var hseams: Array = options.get("hseams", [])
	var bands: Array = options.get("bands", [[to, mat]])

	# Move the nearest ring onto each material border and seam, so those stay crisp.
	var ts := PackedFloat32Array()
	for j in rings + 1:
		ts.append(lerpf(from, to, float(j) / rings))
	var exact: Array = hseams + options.get("rows", [])
	for band in bands:
		exact.append(band[0])
	for t: float in exact:
		var j := roundi((t - from) / (to - from) * rings)
		if j > 0 and j < rings:
			ts[j] = t

	var cols := seg + 1
	var points := PackedVector3Array()
	var uvs := PackedVector2Array()
	var marks := PackedVector2Array()
	var middle := Vector3.ZERO
	var lengths := PackedFloat32Array([0.0])
	for j in rings + 1:
		var s := _section(keys, ts[j])
		var radius := (s[1] * 2.0 + s[2] + s[3]) / 4.0
		if j > 0:
			var previous := _section(keys, ts[j - 1])
			lengths.append(lengths[j - 1] + Vector2(s[0] - previous[0], s[1] - previous[1]).length())
		if j == rings / 2:
			middle = xf * Vector3(s[4], s[0], s[5])
		for i in cols:
			var a := TAU * i / seg - PI
			var out: float = bump.call(s[0], a) if bump.is_valid() else 0.0
			points.append(xf * _section_point(s, a, out))
			var distance := 1.0
			for seam: float in seams:
				distance = minf(distance, absf(wrapf(a - seam, -PI, PI)) * radius)
			marks.append(Vector2(distance, 1.0))
	var around := maxf(roundf(_section(keys, (from + to) * 0.5)[1] * TAU * 8.0), 1.0) / 8.0
	for j in rings + 1:
		var distance := 1.0
		for t: float in hseams:
			distance = minf(distance, absf(lengths[j] - lengths[_nearest(ts, t)]))
		for i in cols:
			uvs.append(Vector2(around * i / seg, lengths[j]))
			marks[j * cols + i].y = distance

	var mats: Array[String] = []
	for j in rings:
		var centre := (ts[j] + ts[j + 1]) * 0.5
		var name: String = bands[-1][1]
		for band in bands:
			if centre < band[0]:
				name = band[1]
				break
		mats.append(name)
	_grid(points, uvs, marks, cols, true, mats, skin, middle)


func _nearest(values: PackedFloat32Array, value: float) -> int:
	var best := 0
	for i in values.size():
		if absf(values[i] - value) < absf(values[best] - value):
			best = i
	return best


## Padded panel on a loft: centre (t, a), half size (ht, ha), superellipse outline.
func _pad(keys: Array, t: float, a: float, ht: float, ha: float, thickness: float, mat: String,
		skin: Variant, options := {}) -> void:
	var seg: int = options.get("seg", 28)
	var power: float = 2.0 / options.get("power", 2.5)
	var dome: float = options.get("dome", 0.0)
	var sink: float = options.get("sink", 0.005)
	var worn: float = options.get("worn", 0.14)
	var xf: Transform3D = options.get("xf", Transform3D.IDENTITY)
	var radii := [0.0, 0.45, 0.78, 0.89, 0.965, 1.0, 1.0]
	var heights := [1.0, 1.0, 1.0, 0.98, 0.72, 0.25, 0.0]
	var points := PackedVector3Array()
	var uvs := PackedVector2Array()
	var marks := PackedVector2Array()
	var tones := PackedFloat32Array()
	var scale := _surface(keys, t - ht, a).distance_to(_surface(keys, t + ht, a)) * 0.5
	for r in radii.size():
		for i in seg + 1:
			var angle := TAU * i / seg
			var u := signf(cos(angle)) * pow(absf(cos(angle)), power) * radii[r] as float
			var v := signf(sin(angle)) * pow(absf(sin(angle)), power) * radii[r] as float
			var out: float = -sink + (thickness + sink) * heights[r] + dome * (1.0 - radii[r] * radii[r])
			points.append(xf * _surface(keys, t + ht * v, a + ha * u, out))
			uvs.append(Vector2(u, v) * scale)
			marks.append(Vector2(1.0, absf(radii[r] - 0.78) * scale))
			tones.append(1.0 + (worn if r in [3, 4] else 0.0) - (0.35 if r >= 5 and worn > 0.0 else 0.0))
	var mats: Array[String] = []
	mats.resize(radii.size() - 1)
	mats.fill(mat)
	var s := _section(keys, t)
	_grid(points, uvs, marks, seg + 1, true, mats, skin, xf * Vector3(s[4], s[0], s[5]), PackedVector3Array(), tones)


## The edge of a pad as a closed path.
func _outline(keys: Array, t: float, a: float, ht: float, ha: float, roundness: float, out: float,
		count: int, xf: Transform3D) -> PackedVector3Array:
	var points := PackedVector3Array()
	var power := 2.0 / roundness
	for i in count:
		var angle := TAU * i / count
		points.append(xf * _surface(keys, t + ht * signf(sin(angle)) * pow(absf(sin(angle)), power),
			a + ha * signf(cos(angle)) * pow(absf(cos(angle)), power), out))
	return _resample_closed(points, count)


## Even spacing, because superellipse corners would otherwise be sampled thinly.
func _resample_closed(points: PackedVector3Array, count: int) -> PackedVector3Array:
	var curve := Curve3D.new()
	for p in points:
		curve.add_point(p)
	curve.add_point(points[0])
	var result := PackedVector3Array()
	for i in count:
		result.append(curve.sample_baked(curve.get_baked_length() * i / count))
	return result


func _smooth_path(points: PackedVector3Array, steps: int) -> PackedVector3Array:
	var result := PackedVector3Array()
	var last := points.size() - 1
	for i in last:
		for k in steps:
			result.append(points[i].cubic_interpolate(points[i + 1], points[maxi(i - 1, 0)], points[mini(i + 2, last)], float(k) / steps))
	result.append(points[last])
	return result


## Options: seg, closed, taper (end radius factor), normals + flat (strap with half width, half height), ribs.
func _tube(path: PackedVector3Array, radius: float, mat: String, skin: Variant, options := {}) -> void:
	var seg: int = options.get("seg", 10)
	var closed: bool = options.get("closed", false)
	var taper: float = options.get("taper", 1.0)
	var flat: Vector2 = options.get("flat", Vector2.ONE)
	var normals: PackedVector3Array = options.get("normals", PackedVector3Array())
	var power := 0.6 if options.has("flat") else 1.0
	var count := path.size()
	var points := PackedVector3Array()
	var uvs := PackedVector2Array()
	var marks := PackedVector2Array()
	var length := 0.0
	var side := Vector3.ZERO
	var rows := 0
	for i in count + (1 if closed else 0):
		var at := path[i % count]
		var ahead := path[(i + 1) % count] if closed else path[mini(i + 1, count - 1)]
		var behind := path[(i - 1 + count) % count] if closed else path[maxi(i - 1, 0)]
		var along := (ahead - behind).normalized()
		if not normals.is_empty():
			side = along.cross(normals[i % count]).normalized()
		elif side == Vector3.ZERO:
			side = along.cross(Vector3.RIGHT if absf(along.x) < 0.8 else Vector3.UP).normalized()
		else:
			side = (side - along * side.dot(along)).normalized()
		var up := side.cross(along)
		if i > 0:
			length += path[i - 1].distance_to(at)
		var size := radius * lerpf(1.0, taper, float(i) / count)
		if options.has("ribs"):
			size *= 1.0 + 0.09 * (1.0 if i % 2 == 0 else -1.0)
		# Rounded ends: three extra rings that close to a point.
		var offsets := [[0.0, 1.0]]
		if not closed and i == 0:
			offsets = [[-1.0, 0.01], [-0.87, 0.5], [-0.5, 0.87], [0.0, 1.0]]
		elif not closed and i == count - 1:
			offsets = [[0.0, 1.0], [0.5, 0.87], [0.87, 0.5], [1.0, 0.01]]
		for step in offsets:
			var centre: Vector3 = at + along * step[0] * size * flat.y
			for k in seg + 1:
				var a := TAU * k / seg
				var c := signf(cos(a)) * pow(absf(cos(a)), power)
				var s := signf(sin(a)) * pow(absf(sin(a)), power)
				points.append(centre + (side * c * flat.x + up * s * flat.y) * size * step[1])
				uvs.append(Vector2(float(k) / seg * 0.125, length + step[0] * size))
				marks.append(Vector2.ONE)
			rows += 1
	var mats: Array[String] = []
	mats.resize(rows - 1)
	mats.fill(mat)
	_grid(points, uvs, marks, seg + 1, true, mats, skin, path[mini(rows / 2, count - 1)] if closed else Vector3.INF)


func _ring(xf: Transform3D, major: float, minor: float, mat: String, skin: Variant, height := -1.0, count := 24) -> void:
	var path := PackedVector3Array()
	var normals := PackedVector3Array()
	for i in count:
		var out := Vector3(cos(TAU * i / count), 0, sin(TAU * i / count))
		path.append(xf * (out * major))
		normals.append(xf.basis * out)
	var tall := minor if height < 0.0 else height
	var options := { "closed": true, "normals": normals, "seg": 8 }
	options["flat"] = Vector2(tall, minor)
	_tube(path, 1.0, mat, skin, options)


func _ellipsoid(centre: Vector3, radii: Vector3, mat: String, skin: Variant) -> void:
	var keys := []
	for i in 9:
		var s := maxf(sin(PI * i / 8.0), 0.01)
		keys.append(_key(-radii.y * cos(PI * i / 8.0), radii.x * s, radii.z * s))
	_loft(keys, mat, skin, { "seg": 16, "rings": 12, "xf": Transform3D(Basis.IDENTITY, centre) })


## Small button or lens on the chest; it bulges towards -Z.
func _dome(xf: Transform3D, radius: float, height: float, mat: String) -> void:
	_loft([_key(0, radius, radius), _key(height * 0.6, radius * 0.93, radius * 0.93),
			_key(height, radius * 0.6, radius * 0.6), _key(height * 1.08, 0.0005, 0.0005)],
		mat, Bone.CHEST, { "seg": 18, "rings": 7, "xf": xf * Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3.ZERO) })


## Rounded box. `bulge` puffs the faces out so cloth looks filled.
func _box(xf: Transform3D, half: Vector3, radius: float, mat: String, bone: int, bulge := 0.0, corner := 2) -> void:
	radius = minf(radius, minf(half.x, minf(half.y, half.z)))
	var mats: Array[String] = []
	var steps := PackedFloat32Array() # -2..-1 is the first corner, -1..1 the flat part.
	for i in corner + 1:
		steps.append(-2.0 + float(i) / corner)
	if bulge > 0.004:
		steps.append_array([-0.5, 0.0, 0.5])
	elif bulge > 0.0:
		steps.append(0.0)
	for i in corner + 1:
		steps.append(1.0 + float(i) / corner)
	mats.resize(steps.size() - 1)
	mats.fill(mat)
	for axis in 3:
		for direction: float in [-1.0, 1.0]:
			var u_axis := (axis + 1) % 3
			var v_axis := (axis + 2) % 3
			var points := PackedVector3Array()
			var normals := PackedVector3Array()
			var uvs := PackedVector2Array()
			var marks := PackedVector2Array()
			var tones := PackedFloat32Array()
			for v in steps:
				for u in steps:
					# Corners use an even angle, so the rounding is a true arc.
					var tilt := Vector2(maxf(absf(u) - 1.0, 0.0) * signf(u), maxf(absf(v) - 1.0, 0.0) * signf(v)) * PI / 4.0
					var normal := Vector3.ZERO
					normal[axis] = direction
					normal[u_axis] = tan(tilt.x)
					normal[v_axis] = tan(tilt.y)
					normal = normal.normalized()
					var p := normal * radius
					p[axis] += direction * (half[axis] - radius)
					p[u_axis] += clampf(u, -1.0, 1.0) * (half[u_axis] - radius)
					p[v_axis] += clampf(v, -1.0, 1.0) * (half[v_axis] - radius)
					var fu := p[u_axis] / half[u_axis]
					var fv := p[v_axis] / half[v_axis]
					p[axis] += direction * bulge * (1.0 - fu * fu) * (1.0 - fv * fv)
					normal[u_axis] += 2.0 * fu * bulge / half[u_axis] * (1.0 - fv * fv) * absf(normal[axis])
					normal[v_axis] += 2.0 * fv * bulge / half[v_axis] * (1.0 - fu * fu) * absf(normal[axis])
					points.append(xf * p)
					normals.append((xf.basis * normal).normalized())
					uvs.append(Vector2(p[u_axis], p[v_axis]))
					var edge := minf(half[u_axis] - absf(p[u_axis]), half[v_axis] - absf(p[v_axis]))
					marks.append(Vector2(1.0, absf(edge - radius * 0.9) if bulge > 0.004 else 1.0))
					tones.append(1.0 + 0.14 * clampf(maxf(absf(tilt.x), absf(tilt.y)) * 1.3, 0.0, 1.0))
			_grid(points, uvs, marks, steps.size(), false, mats, bone, xf.origin, normals, tones)


## Adds a grid of points as smooth triangles. `inside` is any point behind the surface;
## INF means the winding is already consistent with row x column.
func _grid(points: PackedVector3Array, uvs: PackedVector2Array, marks: PackedVector2Array, cols: int,
		closed: bool, mats: Array[String], skin: Variant, inside: Vector3,
		normals := PackedVector3Array(), tones := PackedFloat32Array()) -> void:
	var rows := points.size() / cols
	if _mirror:
		for i in points.size():
			points[i].x = -points[i].x
			if not normals.is_empty():
				normals[i].x = -normals[i].x
		inside.x = -inside.x

	var given := not normals.is_empty()
	if not given:
		normals.resize(points.size())
	var tangents := PackedVector3Array()
	tangents.resize(points.size())
	for r in rows:
		for c in cols:
			var i := r * cols + c
			var left := i - 1 if c > 0 else (i + cols - 2 if closed else i)
			var right := i + 1 if c < cols - 1 else (i - cols + 2 if closed else i)
			var across := points[right] - points[left]
			tangents[i] = across.normalized()
			if not given:
				var along := points[mini(r + 1, rows - 1) * cols + c] - points[maxi(r - 1, 0) * cols + c]
				normals[i] = along.cross(across).normalized()
	if not given:
		# A row that collapses to a point takes the average normal of the next row.
		for r: int in [0, rows - 1]:
			if points[r * cols].distance_to(points[r * cols + cols / 2]) < 0.006:
				var total := Vector3.ZERO
				var beside := (1 if r == 0 else rows - 2) * cols
				for c in cols - 1:
					total += normals[beside + c]
				for c in cols:
					normals[r * cols + c] = total.normalized()
		var sample := (rows / 2) * cols
		var behind := inside
		if not inside.is_finite(): # Open tubes: compare with the centre of the ring.
			behind = (points[sample] + points[sample + (cols - 1) / 2]) * 0.5
		if normals[sample].dot(points[sample] - behind) < 0.0:
			for i in normals.size():
				normals[i] = -normals[i]

	# Emit row intervals; a material change repeats the shared ring.
	var start := 0
	while start < rows - 1:
		var end := start
		while end < rows - 1 and mats[end] == mats[start]:
			end += 1
		var base := _vertices.size()
		var mat: Array = MATERIALS[mats[start]]
		var tint: Color = mat[0]
		var packed := roundf(mat[1] * 63.0) + 64.0 * roundf(mat[2] * 3.0) + 256.0 * roundf(mat[3] * 2.0) + 1024.0 * roundf(mat[4] * 15.0)
		for i in range(start * cols, (end + 1) * cols):
			var p := points[i]
			var n := normals[i]
			var t := tangents[i]
			t = (t - n * n.dot(t)).normalized()
			if not t.is_normalized():
				t = n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
			_vertices.append(p)
			_normals.append(n)
			_tangents.append(t.x)
			_tangents.append(t.y)
			_tangents.append(t.z)
			_tangents.append(-1.0 if _mirror else 1.0)
			_uvs.append(uvs[i])
			_seams.append(marks[i])
			var color := tint
			if not tones.is_empty():
				color = Color(tint.r * tones[i], tint.g * tones[i], tint.b * tones[i])
			# Dust climbs from the soles.
			color = color.lerp(Color(0.55, 0.47, 0.52), 0.38 * smoothstep(0.32, 0.0, p.y) * (0.75 + 0.25 * sin(p.x * 90.0 + p.z * 70.0)))
			color.a = _occlusion(p, n)
			_colors.append(color.clamp())
			_custom.append(packed)
			var bone := Vector3(skin, 0, 0) if skin is int else skin.call(Vector3(absf(p.x) if _mirror else p.x, p.y, p.z)) as Vector3
			_bones.append(int(bone.x))
			_bones.append(int(bone.y))
			_bones.append(0)
			_bones.append(0)
			_weights.append(1.0 - bone.z)
			_weights.append(bone.z)
			_weights.append(0.0)
			_weights.append(0.0)
		# Godot front faces are clockwise.
		var probe_row := (end - start) / 2
		var a := base + mini(probe_row, end - start - 1) * cols + cols / 4
		var facing := (_vertices[a + cols + 1] - _vertices[a]).cross(_vertices[a + 1] - _vertices[a + cols])
		var flip := facing.dot(_normals[a] + _normals[a + cols + 1]) < 0.0
		for r in end - start:
			for c in cols - 1:
				var i := base + r * cols + c
				if flip:
					_indices.append_array([i, i + cols, i + 1, i + 1, i + cols, i + cols + 1])
				else:
					_indices.append_array([i, i + 1, i + cols, i + 1, i + cols + 1, i + cols])
		start = end


## Soft contact shading where parts meet, baked in the rest pose.
func _occlusion(p: Vector3, n: Vector3) -> float:
	var dark := 0.0
	dark += 0.55 * exp(-Vector2((p.y - 0.76) / 0.07, p.x / 0.05).length_squared()) # Between the legs.
	dark += 0.5 * exp(-Vector3((absf(p.x) - 0.165) / 0.035, (p.y - 1.13) / 0.09, p.z / 0.1).length_squared()) # Armpits.
	dark += 0.5 * exp(-Vector2((p.y - 1.335) / 0.03, Vector2(p.x, p.z).length() / 0.16).length_squared()) # Under the helmet.
	dark += 0.45 * exp(-Vector3(p.x / 0.15, (p.y - 1.08) / 0.2, (p.z - 0.125) / 0.03).length_squared()) # Behind the pack.
	dark += 0.25 * maxf(-n.y, 0.0)
	return clampf(1.0 - dark, 0.15, 1.0)
