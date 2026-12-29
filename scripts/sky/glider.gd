extends Node3D
## The glider: a bent wing of cloth over bowed wood with a bronze keel, held with both hands. player.gd
## opens it. The origin is between the grips; it faces -Z.

const MeshBuilder = preload("res://scripts/world_mesh.gd")
const Props = preload("res://scripts/world_props.gd")

const SPAN := 1.75
const GRIP := Vector3(0.27, 0, 0)

static var _mesh: ArrayMesh

var _open := 0.0


func _ready() -> void:
	if _mesh == null:
		_mesh = _build()
	var node := MeshInstance3D.new()
	node.mesh = _mesh
	add_child(node)
	visible = false


## `amount` 0 = folded away, 1 = open.
func show_open(amount: float, delta: float) -> void:
	_open = lerpf(_open, amount, 1.0 - exp(-14.0 * delta))
	visible = _open > 0.04
	scale = Vector3(lerpf(0.15, 1.0, _open), lerpf(0.5, 1.0, _open), lerpf(0.6, 1.0, _open))


## A point of the wing: `u` from tip to tip (-1..1), `v` from the front edge to the back (0..1).
static func _wing(u: float, v: float) -> Vector3:
	var out := absf(u)
	var front := -0.62 + 0.80 * out * out
	var deep := lerpf(1.05, 0.22, pow(out, 1.4)) * (1.0 - 0.10 * absf(sin(u * PI * 3.0)) * v)
	var up := 0.62 - 0.34 * out * out + 0.13 * sin(v * PI) * (1.0 - out * 0.7) - 0.07 * v
	return Vector3(u * SPAN, up, front + deep * v)


static func _build() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var cloth := MeshBuilder.new()
	const ACROSS := 24
	const ALONG := 6
	for side in 2: # above and below, so both have the right light
		var first := cloth.verts.size()
		for row in ALONG + 1:
			for i in ACROSS + 1:
				var u := 2.0 * i / ACROSS - 1.0
				var v := float(row) / ALONG
				var stripe := absf(absf(u) - 0.52) < 0.09
				var color := Color(0.92, 0.86, 0.72) if stripe else (Color(0.10, 0.50, 0.52) if absf(u) < 0.45 else Color(0.40, 0.24, 0.56))
				if row == ALONG:
					color = Color(0.86, 0.60, 0.28)
				cloth.add(_wing(u, v) + Vector3.UP * (0.006 if side == 0 else -0.006), Vector3.UP if side == 0 else Vector3.DOWN, color)
			if row > 0:
				var low := first + (row - 1) * (ACROSS + 1)
				for i in ACROSS:
					var quad := [low + i, low + i + 1, low + i + ACROSS + 1, low + i + 1, low + i + ACROSS + 2, low + i + ACROSS + 1]
					if side == 1:
						quad.reverse()
					cloth.indices.append_array(quad)
	cloth.add_smooth(mesh, _look(0.85, 0.0))
	var frame := MeshBuilder.new()
	var wood := Color(0.50, 0.33, 0.22)
	var bronze := Color(0.72, 0.50, 0.24)
	var edge := PackedVector3Array()
	var thick := PackedFloat32Array()
	for i in 17:
		var u := i / 8.0 - 1.0
		edge.append(_wing(u, 0.0))
		thick.append(lerpf(0.026, 0.010, absf(u)))
	frame.tube(edge, thick, 6, wood, wood)
	for u: float in [-0.5, 0.0, 0.5]: # ribs, the middle one is the keel
		var rib := PackedVector3Array()
		for i in 6:
			rib.append(_wing(u, i / 5.0) - Vector3.UP * 0.012)
		var size := 0.022 if u == 0.0 else 0.012
		frame.tube(rib, PackedFloat32Array([size, size, size, size, size, size * 0.6]), 6, bronze if u == 0.0 else wood, bronze if u == 0.0 else wood)
	for side: float in [-1.0, 1.0]: # from the keel and the front edge down to the grip
		var grip := Vector3(GRIP.x * side, 0, 0)
		frame.tube(PackedVector3Array([_wing(0.0, 0.25), grip * 1.02 + Vector3.UP * 0.06, grip]), PackedFloat32Array([0.013, 0.014, 0.014]), 6, wood, wood)
		frame.tube(PackedVector3Array([_wing(0.34 * side, 0.05), grip]), PackedFloat32Array([0.011, 0.013]), 6, wood, wood)
	frame.tube(PackedVector3Array([-GRIP * 1.35, Vector3.ZERO, GRIP * 1.35]), PackedFloat32Array([0.018, 0.018, 0.018]), 7, bronze, bronze)
	frame.add_smooth(mesh, _look(0.7, 0.1))
	var gem := MeshBuilder.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 2
	var nose := _wing(0.0, 0.0)
	Props._crystal(gem, nose + Vector3(0, 0, 0.03), Vector3(0, 0.1, -1), 0.17, 0.045, Color(0.35, 1.0, 0.95), rng)
	gem.add_raw(mesh, Props.material("prop_crystal"))
	return mesh


static func _look(roughness: float, metal: float) -> StandardMaterial3D:
	var look := StandardMaterial3D.new()
	look.vertex_color_use_as_albedo = true
	look.vertex_color_is_srgb = true
	look.roughness = roughness
	look.metallic = metal
	return look
