extends RefCounted
## Shapes of the things that beaten creatures leave. Every shape is made once and kept.
## The weapons are models from files, see weapon_shapes.gd.

const Props = preload("res://scripts/world/world_props.gd")
const MeshBuilder = preload("res://scripts/world/world_mesh.gd")
const Trophies = preload("res://scripts/bosses/trophies.gd")
const TrophiesB = preload("res://scripts/bosses/trophies_b.gd")

const CORD := Color(0.90, 0.84, 0.66, 0.0)
const CYAN := Color(0.30, 0.92, 1.0)

static var _kept := {}


# --- What creatures leave ---------------------------------------------------

## About 0.3 m large, the middle at the origin.
static func piece(id: String) -> Mesh:
	return _keep("piece " + id, func(mesh: ArrayMesh) -> void:
		var glass := MeshBuilder.new()
		var body := MeshBuilder.new()
		var rng := RandomNumberGenerator.new()
		rng.seed = 23
		if Trophies.piece(body, id) or TrophiesB.piece(body, id):
			body.add_raw(mesh, Trophies.Pieces.material())
			return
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
