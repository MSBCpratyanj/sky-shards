extends RefCounted
## Shapes and icons of the weapons, their ammunition and the things that beaten creatures leave.
## Weapons have the handle at the origin and the tip along -z, like everything that is held in the hand.
## Every shape is made once and kept.

const Props = preload("res://scripts/world_props.gd")
const MeshBuilder = preload("res://scripts/world_mesh.gd")

const WOOD := Color(0.42, 0.22, 0.14, 0.0)
const WOOD_LIGHT := Color(0.66, 0.40, 0.23, 0.0)
const GOLD := Color(0.88, 0.70, 0.36, 0.0)
const CORD := Color(0.90, 0.84, 0.66, 0.0)
const CYAN := Color(0.30, 0.92, 1.0)

## Inside of an SVG of 64 x 64, see hud_style.gd.
const ART := {
	"star_blade": '''
<g transform="rotate(45 32 32)"><path d="M32 -10 L43 6 L39 41 H25 L21 6Z" fill="#ff9e42"/><path d="M32 -10 L21 6 L30 10Z" fill="#fff6d8"/><path d="M21 6 L30 10 L31 41 H25Z" fill="#ffd98f"/><path d="M32 -10 L43 6 L30 10Z" fill="#ffc163"/>
<path d="M43 6 L48 14 L43 18 L46 27 L41 30 L39 41 L36 41 L39 12Z" fill="#7a5bd0" stroke="#33245f" stroke-width="1.400"/>
<path d="M14 40 Q20 46 32 41 Q44 46 50 40 L47 49 Q32 45 17 49Z" fill="#7a5bd0" stroke="#33245f" stroke-width="1.800"/><rect x="28" y="47" width="8" height="16" rx="3" fill="#8a4a2a" stroke="#4a2413" stroke-width="1.600"/><circle cx="32" cy="65" r="4.500" fill="#ffb65c" stroke="#7a4f1d" stroke-width="1.200"/></g>''',
	"spear": '''
<g transform="rotate(45 32 32)"><rect x="29.200" y="16" width="5.600" height="62" rx="2.600" fill="#a8683c" stroke="#4a2413" stroke-width="1.800"/><path d="M31 24 V74" stroke="#d79a63" stroke-width="1.400"/>
<path d="M32 -15 L40 2 L35.500 18 H28.500 L24 2Z" fill="#35c3d3" stroke="#17606f" stroke-width="1.600" stroke-linejoin="round"/><path d="M32 -15 L24 2 L31 5Z" fill="#d9fffb"/><path d="M24 2 L31 5 L31 18 H28.500Z" fill="#9df8f3"/>
<path d="M27 17 H37 V28 H27Z" fill="#efe1b2" stroke="#7a5a2c" stroke-width="1.600"/><path d="M27 21 H37 M27 24.500 H37" stroke="#a98a52" stroke-width="1.400"/>
<path d="M27 27 Q17 32 20 42 Q26 38 29 28Z" fill="#ff7a70" stroke="#8e2c3c" stroke-width="1.400"/></g>''',
	"crossbow": '''
<g transform="rotate(45 32 32)"><path d="M3 24 Q14 4 32 6 Q50 4 61 24" stroke="#4a2413" stroke-width="8" fill="none" stroke-linecap="round"/><path d="M3 24 Q14 4 32 6 Q50 4 61 24" stroke="#c98a52" stroke-width="4.600" fill="none" stroke-linecap="round"/>
<path d="M4 24 L32 36 L60 24" stroke="#fff3cf" stroke-width="2" fill="none"/><rect x="26.500" y="2" width="11" height="58" rx="4" fill="#8a4a2a" stroke="#4a2413" stroke-width="2"/><path d="M29.500 38 V57" stroke="#c98a52" stroke-width="2"/>
<path d="M32 -12 L38 0 L34.500 8 V36 H29.500 V8 L26 0Z" fill="#7deff0" stroke="#17606f" stroke-width="1.600" stroke-linejoin="round"/><path d="M32 -12 L26 0 L32 3Z" fill="#e6fffd"/>
<circle cx="4" cy="24" r="4" fill="#5fe3e6" stroke="#17606f" stroke-width="1.400"/><circle cx="60" cy="24" r="4" fill="#5fe3e6" stroke="#17606f" stroke-width="1.400"/></g>''',
	"bolt": '''
<g transform="rotate(45 32 32)"><g id="b"><path d="M20 12 V58" stroke="#4a2413" stroke-width="5.500"/><path d="M20 12 V58" stroke="#c98a52" stroke-width="2.600"/><path d="M20 -6 L27 8 L20 19 L13 8Z" fill="#5fe3e6" stroke="#17606f" stroke-width="1.700" stroke-linejoin="round"/><path d="M20 -6 L13 8 L20 10Z" fill="#e0fffb"/>
<path d="M20 44 L11 52 V63 L20 56 L29 63 V52Z" fill="#ff7a70" stroke="#8e2c3c" stroke-width="1.600" stroke-linejoin="round"/></g>
<path d="M44 16 V62" stroke="#4a2413" stroke-width="5.500"/><path d="M44 16 V62" stroke="#c98a52" stroke-width="2.600"/><path d="M44 -2 L51 12 L44 23 L37 12Z" fill="#5fe3e6" stroke="#17606f" stroke-width="1.700" stroke-linejoin="round"/><path d="M44 -2 L37 12 L44 14Z" fill="#e0fffb"/>
<path d="M44 48 L35 56 V67 L44 60 L53 67 V56Z" fill="#ff7a70" stroke="#8e2c3c" stroke-width="1.600" stroke-linejoin="round"/></g>''',
}

static var _kept := {}


## A weapon for the hand.
static func weapon(id: String) -> Mesh:
	return _keep(id, func(mesh: ArrayMesh) -> void:
		var glass := MeshBuilder.new()
		var body := MeshBuilder.new()
		var rng := RandomNumberGenerator.new()
		rng.seed = 11
		match id:
			"star_blade":
				Props._crystal(glass, Vector3(0, 0, -0.11), Vector3(0, 0.03, -1.0), 0.76, 0.060, Color(1.0, 0.66, 0.25), rng)
				_grip(body, 0.15)
				var shell := Color(0.42, 0.30, 0.78, 0.0)
				var shell_light := Color(0.66, 0.54, 0.98, 0.0)
				for side: float in [-1.0, 1.0]:
					body.tube(PackedVector3Array([Vector3(0, 0, -0.10), Vector3(side * 0.08, 0, -0.12), Vector3(side * 0.13, 0.0, -0.20)]), PackedFloat32Array([0.030, 0.020, 0.003]), 7, shell, shell_light)
				for i in 4: # teeth of shell along the back
					var z := -0.24 - i * 0.12
					body.tube(PackedVector3Array([Vector3(0, 0.035, z), Vector3(0, 0.085 - i * 0.007, z - 0.055)]), PackedFloat32Array([0.022, 0.002]), 6, shell, shell_light)
			"spear":
				body.tube(PackedVector3Array([Vector3(0, 0, 0.72), Vector3(0, 0.004, 0.0), Vector3(0, 0, -0.84)]), PackedFloat32Array([0.016, 0.021, 0.018]), 8, WOOD, WOOD_LIGHT)
				for i in 4:
					body.tube(PackedVector3Array([Vector3(0, 0, -0.74 - i * 0.030), Vector3(0, 0, -0.762 - i * 0.030)]), PackedFloat32Array([0.027, 0.027]), 8, CORD, CORD)
				for i in 3: # ribbons below the head
					var turn := TAU * i / 3.0
					body.blade(Vector3(0, 0, -0.73), Vector3(cos(turn) * 0.4, sin(turn) * 0.4, 1.0).normalized(), Vector3.UP, 0.17, 0.045, Color(1.0, 0.45, 0.42, 0.0), Vector3.UP, 0.0, 1.0)
				Props._crystal(glass, Vector3(0, 0, -0.82), Vector3(0, 0.01, -1), 0.36, 0.050, CYAN, rng)
			"crossbow":
				body.tube(PackedVector3Array([Vector3(0, 0.02, 0.24), Vector3(0, 0.045, 0.12), Vector3(0, 0.055, -0.10), Vector3(0, 0.055, -0.44)]), PackedFloat32Array([0.040, 0.028, 0.026, 0.024]), 8, WOOD, WOOD_LIGHT)
				body.tube(PackedVector3Array([Vector3(0, 0.05, 0.02), Vector3(0, -0.05, 0.05)]), PackedFloat32Array([0.020, 0.017]), 7, WOOD, WOOD)
				for side: float in [-1.0, 1.0]:
					var tip := Vector3(side * 0.31, 0.062, -0.24)
					body.tube(PackedVector3Array([Vector3(0, 0.062, -0.42), Vector3(side * 0.14, 0.062, -0.41), Vector3(side * 0.25, 0.062, -0.34), tip]), PackedFloat32Array([0.026, 0.021, 0.015, 0.010]), 7, GOLD, WOOD_LIGHT)
					body.tube(PackedVector3Array([tip, Vector3(0, 0.075, -0.13)]), PackedFloat32Array([0.0045, 0.0045]), 5, CORD, CORD)
					Props._crystal(glass, tip + Vector3(0, 0, 0.02), Vector3(side * 0.5, 0, -1).normalized(), 0.10, 0.022, CYAN, rng)
				_bolt(body, glass, Vector3(0, 0.092, -0.14), 0.42, rng)
			"bolt":
				_bolt(body, glass, Vector3(0, 0, 0.25), 0.55, rng)
		body.add_raw(mesh, Props.material("feather"))
		glass.add_raw(mesh, Props.material("prop_crystal")))


static func _grip(b: MeshBuilder, length: float) -> void:
	b.tube(PackedVector3Array([Vector3(0, 0, length), Vector3.ZERO, Vector3(0, 0, -0.13)]), PackedFloat32Array([0.024, 0.019, 0.028]), 8, WOOD, WOOD_LIGHT)
	b.ball(Vector3(0, 0, length), Vector3.ONE * 0.032, 6, 8, GOLD, GOLD)


static func _bolt(body: MeshBuilder, glass: MeshBuilder, back: Vector3, length: float, rng: RandomNumberGenerator) -> void:
	body.tube(PackedVector3Array([back, back + Vector3(0, 0, -length * 0.75)]), PackedFloat32Array([0.010, 0.010]), 6, WOOD_LIGHT, WOOD_LIGHT)
	for i in 3:
		var turn := TAU * i / 3.0 + 0.5
		body.blade(back + Vector3(0, 0, -0.13), Vector3(cos(turn) * 0.35, sin(turn) * 0.35, 1.0).normalized(), Vector3.UP, 0.14, 0.05, Color(1.0, 0.48, 0.44, 0.1), Vector3.UP, 0.0, 1.0)
	Props._crystal(glass, back + Vector3(0, 0, -length * 0.70), Vector3(0, 0.01, -1), length * 0.36, 0.030, CYAN, rng)


# --- What creatures leave ---------------------------------------------------

## About 0.3 m large, the middle at the origin.
static func piece(id: String) -> Mesh:
	return _keep("piece " + id, func(mesh: ArrayMesh) -> void:
		var glass := MeshBuilder.new()
		var body := MeshBuilder.new()
		var rng := RandomNumberGenerator.new()
		rng.seed = 23
		match id:
			"wood":
				for side: float in [-1.0, 1.0]:
					var at := Vector3(0, side * 0.03, side * 0.06)
					var along := Vector3(1, 0, side * 0.25).normalized()
					body.tube(PackedVector3Array([at - along * 0.17, at - along * 0.169, at + along * 0.169, at + along * 0.17]), PackedFloat32Array([0.0, 0.055, 0.050, 0.0]), 9, Color(0.50, 0.27, 0.19, 0.05), Color(0.78, 0.50, 0.30, 0.05))
			"stone":
				_rock(body, Vector3.ZERO, 0.15, Color(0.66, 0.62, 0.76, 0.05), rng)
				_rock(body, Vector3(0.13, -0.06, 0.06), 0.075, Color(0.74, 0.70, 0.84, 0.05), rng)
			"crystal":
				Props._crystal(glass, Vector3(0, -0.14, 0), Vector3(0.1, 1, 0).normalized(), 0.32, 0.062, CYAN, rng)
				Props._crystal(glass, Vector3(0.03, -0.14, 0.02), Vector3(0.75, 1, 0.3).normalized(), 0.20, 0.042, Color(0.55, 0.70, 1.0), rng)
				Props._crystal(glass, Vector3(-0.03, -0.14, 0), Vector3(-0.8, 1, 0.1).normalized(), 0.19, 0.040, CYAN, rng)
			"fiber":
				for i in 9:
					var turn := TAU * i / 9.0
					var out := Vector3(cos(turn), 0, sin(turn))
					body.tube(PackedVector3Array([out * 0.035 - Vector3.UP * 0.17, out * 0.022, out * 0.09 + Vector3.UP * (0.15 + 0.03 * (i % 3))]), PackedFloat32Array([0.007, 0.012, 0.002]), 5, Color(0.42, 0.66, 0.34, 0.05), Color(0.78, 0.92, 0.50, 0.12))
				body.tube(PackedVector3Array([Vector3(0, -0.025, 0), Vector3(0, 0.025, 0)]), PackedFloat32Array([0.045, 0.045]), 10, CORD, CORD)
			"hide":
				body.tube(PackedVector3Array([Vector3(-0.17, 0, 0), Vector3(-0.169, 0, 0), Vector3(0.169, 0, 0), Vector3(0.17, 0, 0)]), PackedFloat32Array([0.0, 0.085, 0.085, 0.0]), 12, Color(0.76, 0.52, 0.34, 0.05), Color(0.70, 0.46, 0.30, 0.05))
				for x: float in [-0.08, 0.08]:
					body.tube(PackedVector3Array([Vector3(x - 0.012, 0, 0), Vector3(x + 0.012, 0, 0)]), PackedFloat32Array([0.092, 0.092]), 12, CORD, CORD)
			"chitin":
				for i in 3:
					body.ball(Vector3(0, -0.05 + i * 0.055, 0.02 * i), Vector3(0.16 - i * 0.035, 0.05, 0.12 - i * 0.022), 6, 12, Color(0.62, 0.48, 0.95, 0.15), Color(0.28, 0.20, 0.52, 0.0))
			"meat":
				body.ball(Vector3(0.04, 0.02, 0), Vector3(0.13, 0.10, 0.10), 8, 12, Color(0.96, 0.52, 0.42, 0.05), Color(0.72, 0.28, 0.26, 0.0))
				body.tube(PackedVector3Array([Vector3(-0.04, 0, 0), Vector3(-0.17, -0.05, 0)]), PackedFloat32Array([0.026, 0.020]), 7, Color(0.97, 0.93, 0.84, 0.0), Color(0.97, 0.93, 0.84, 0.0))
				for side: float in [-1.0, 1.0]:
					body.ball(Vector3(-0.18, -0.05 + side * 0.018, side * 0.012), Vector3.ONE * 0.026, 5, 7, Color(0.99, 0.96, 0.88, 0.0), Color(0.9, 0.85, 0.75, 0.0))
			"honey":
				body.ball(Vector3(0, -0.03, 0), Vector3.ONE * 0.12, 9, 12, Color(1.0, 0.75, 0.22, 0.35), Color(0.94, 0.45, 0.06, 0.2))
				body.tube(PackedVector3Array([Vector3(0, 0.05, 0), Vector3(0, 0.12, 0), Vector3(0, 0.18, 0)]), PackedFloat32Array([0.088, 0.036, 0.0]), 12, Color(1.0, 0.74, 0.22, 0.35), Color(1.0, 0.86, 0.42, 0.4))
			"seedling":
				body.ball(Vector3(0, -0.07, 0), Vector3(0.09, 0.07, 0.09), 6, 10, Color(0.60, 0.40, 0.26, 0.0), Color(0.38, 0.23, 0.16, 0.0))
				for i in 3:
					var turn := TAU * i / 3.0
					body.leaf(Vector3(0, -0.02, 0), Vector3(cos(turn) * 0.6, 0.8, sin(turn) * 0.6).normalized(), Vector3.UP, 0.20, 0.10, Color(0.50, 0.90, 0.52, 0.15), Vector3.UP, 0.0, 1.0)
			_: # anything else: a small glowing bead
				body.ball(Vector3.ZERO, Vector3.ONE * 0.11, 8, 12, Color(1.0, 0.86, 0.62, 0.4), Color(0.86, 0.52, 0.42, 0.2))
		if not body.verts.is_empty():
			body.add_raw(mesh, Props.material("feather"))
		if not glass.verts.is_empty():
			glass.add_raw(mesh, Props.material("prop_crystal")))


static func _rock(b: MeshBuilder, at: Vector3, size: float, color: Color, rng: RandomNumberGenerator) -> void:
	var points := PackedVector3Array()
	for i in 6: # two rings of three, and the ends
		var turn := TAU * i / 6.0
		points.append(at + Vector3(cos(turn) * size, (0.28 if i % 2 == 0 else -0.22) * size * rng.randf_range(0.7, 1.3), sin(turn) * size) * rng.randf_range(0.85, 1.1))
	for end: float in [-0.75, 0.8]:
		var tip := at + Vector3(size * 0.15 * end, end * size, 0)
		for i in 6:
			b.facet(points[i], points[(i + 1) % 6], tip, points[i] + tip - at * 2.0, color.darkened(0.15 if end < 0.0 else 0.05 * (i % 3)), Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN)


static func _keep(key: String, make: Callable) -> Mesh:
	if not _kept.has(key):
		var mesh := ArrayMesh.new()
		make.call(mesh)
		_kept[key] = mesh
	return _kept[key]
