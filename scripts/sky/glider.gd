extends Node3D
## The glider: a bent wing of cloth over bowed wood with a bronze keel, held with both hands. player.gd
## opens it. The origin is between the grips; it faces -Z. There are three of them, each larger than the last; how they
## fly stands in data/sky_gear.json.

const MeshBuilder = preload("res://scripts/world/world_mesh.gd")
const Props = preload("res://scripts/world/world_props.gd")

const GRIP := Vector3(0.27, 0, 0)
## `tail`: how far the back edge is drawn out into points; `middle`, `outer`, `stripe`, `hem`: the cloth.
const LOOKS := {
	1: { "span": 1.75, "tail": 0.0, "middle": Color(0.10, 0.50, 0.52), "outer": Color(0.40, 0.24, 0.56), "stripe": Color(0.92, 0.86, 0.72), "hem": Color(0.86, 0.60, 0.28), "wood": Color(0.50, 0.33, 0.22), "metal": Color(0.72, 0.50, 0.24), "gem": Color(0.35, 1.0, 0.95) },
	2: { "span": 2.05, "tail": 0.20, "middle": Color(0.55, 0.74, 0.30), "outer": Color(0.18, 0.50, 0.30), "stripe": Color(0.93, 0.88, 0.58), "hem": Color(0.95, 0.70, 0.30), "wood": Color(0.62, 0.44, 0.26), "metal": Color(0.80, 0.60, 0.30), "gem": Color(1.0, 0.78, 0.30) },
	3: { "span": 2.40, "tail": 0.42, "middle": Color(0.16, 0.15, 0.42), "outer": Color(0.34, 0.28, 0.74), "stripe": Color(0.98, 0.80, 0.40), "hem": Color(0.70, 0.86, 1.0), "wood": Color(0.24, 0.18, 0.30), "metal": Color(0.95, 0.76, 0.38), "gem": Color(0.78, 0.60, 1.0) },
}

static var _meshes := {}

var _open := 0.0
var _model := MeshInstance3D.new()


func _ready() -> void:
	set_wing(1)
	add_child(_model)
	visible = false


## Which of the three it is.
func set_wing(number: int) -> void:
	number = clampi(number, 1, LOOKS.size())
	if not _meshes.has(number):
		_meshes[number] = _build(LOOKS[number])
	_model.mesh = _meshes[number]


## `amount` 0 = folded away, 1 = open.
func show_open(amount: float, delta: float) -> void:
	_open = lerpf(_open, amount, 1.0 - exp(-14.0 * delta))
	visible = _open > 0.04
	scale = Vector3(lerpf(0.15, 1.0, _open), lerpf(0.5, 1.0, _open), lerpf(0.6, 1.0, _open))


## A point of the wing: `u` from tip to tip (-1..1), `v` from the front edge to the back (0..1).
static func _wing(look: Dictionary, u: float, v: float) -> Vector3:
	var out := absf(u)
	var front := -0.62 + 0.80 * out * out
	var deep := lerpf(1.05, 0.22, pow(out, 1.4)) * (1.0 - 0.10 * absf(sin(u * PI * 3.0)) * v)
	var up := 0.62 - 0.34 * out * out + 0.13 * sin(v * PI) * (1.0 - out * 0.7) - 0.07 * v
	var point := float(look["tail"]) * v * v * maxf(1.0 - absf(out - 0.5) * 3.2, 0.0) # one on each side
	return Vector3(u * float(look["span"]), up - point * 0.12, front + deep * v + point)


static func _build(look: Dictionary) -> ArrayMesh:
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
				var color: Color = look["stripe"] if stripe else (look["middle"] if absf(u) < 0.45 else look["outer"])
				if row == ALONG:
					color = look["hem"]
				cloth.add(_wing(look, u, v) + Vector3.UP * (0.006 if side == 0 else -0.006), Vector3.UP if side == 0 else Vector3.DOWN, color)
			if row > 0:
				var low := first + (row - 1) * (ACROSS + 1)
				for i in ACROSS:
					var quad := [low + i, low + i + 1, low + i + ACROSS + 1, low + i + 1, low + i + ACROSS + 2, low + i + ACROSS + 1]
					if side == 1:
						quad.reverse()
					cloth.indices.append_array(quad)
	cloth.add_smooth(mesh, _look(0.85, 0.0))
	var frame := MeshBuilder.new()
	var wood: Color = look["wood"]
	var bronze: Color = look["metal"]
	var edge := PackedVector3Array()
	var thick := PackedFloat32Array()
	for i in 17:
		var u := i / 8.0 - 1.0
		edge.append(_wing(look, u, 0.0))
		thick.append(lerpf(0.026, 0.010, absf(u)))
	frame.tube(edge, thick, 6, wood, wood)
	for u: float in [-0.5, 0.0, 0.5]: # ribs, the middle one is the keel
		var rib := PackedVector3Array()
		for i in 6:
			rib.append(_wing(look, u, i / 5.0) - Vector3.UP * 0.012)
		var size := 0.022 if u == 0.0 else 0.012
		frame.tube(rib, PackedFloat32Array([size, size, size, size, size, size * 0.6]), 6, bronze if u == 0.0 else wood, bronze if u == 0.0 else wood)
	for side: float in [-1.0, 1.0]: # from the keel and the front edge down to the grip
		var grip := Vector3(GRIP.x * side, 0, 0)
		frame.tube(PackedVector3Array([_wing(look, 0.0, 0.25), grip * 1.02 + Vector3.UP * 0.06, grip]), PackedFloat32Array([0.013, 0.014, 0.014]), 6, wood, wood)
		frame.tube(PackedVector3Array([_wing(look, 0.34 * side, 0.05), grip]), PackedFloat32Array([0.011, 0.013]), 6, wood, wood)
	frame.tube(PackedVector3Array([-GRIP * 1.35, Vector3.ZERO, GRIP * 1.35]), PackedFloat32Array([0.018, 0.018, 0.018]), 7, bronze, bronze)
	frame.add_smooth(mesh, _look(0.7, 0.1))
	var gem := MeshBuilder.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 2
	var nose := _wing(look, 0.0, 0.0)
	Props._crystal(gem, nose + Vector3(0, 0, 0.03), Vector3(0, 0.1, -1), 0.17, 0.045, look["gem"], rng)
	if float(look["tail"]) > 0.0: # at the tips too
		for side: float in [-1.0, 1.0]:
			Props._crystal(gem, _wing(look, side * 0.985, 0.4), Vector3(side, 0.15, 0.25), 0.12 + 0.2 * float(look["tail"]), 0.03, look["gem"], rng)
	gem.add_raw(mesh, Props.material("prop_crystal"))
	return mesh


static func _look(roughness: float, metal: float) -> StandardMaterial3D:
	var look := StandardMaterial3D.new()
	look.vertex_color_use_as_albedo = true
	look.vertex_color_is_srgb = true
	look.roughness = roughness
	look.metallic = metal
	return look
