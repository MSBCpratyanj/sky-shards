extends RefCounted
## The trophies of the Mycel Matron, Tidecrown and Facet as building parts: the finished models of
## assets/creatures/boss_trophies/boss_trophies.glb (made by tools/creatures/species/boss_trophies.py). Called by part_shapes.gd.
## And as things that lie there, for weapon_models.gd.

const Rig = preload("res://scripts/creatures/rig.gd")
const Pieces = preload("res://scripts/bosses/pieces.gd")

static var _meshes := {}


static func has(shape: String) -> bool:
	return shape in ["trophy_mycel_matron", "trophy_tidecrown", "trophy_facet"]


static func build(b: RefCounted, shape: String) -> void:
	if _meshes.is_empty():
		var look := Rig._material("boss_trophies")
		look.set_shader_parameter("glow", 1.2)
		var scene: Node = Rig._scene("boss_trophies").instantiate()
		for node: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			for i in node.mesh.get_surface_count():
				node.mesh.surface_set_material(i, look)
			_meshes[String(node.name).to_lower()] = node.mesh
		scene.free()
	b.whole = _meshes[shape]
	b.solid(Vector3(0, 0.25, 0), Vector3(1.1, 0.5, 1.1))
	b.solid(Vector3(0, 1.05, 0), Vector3(0.75, 1.1, 0.75))


## The thing of a boss, about 0.35 m, with its middle at 0. False if it is none of these.
static func piece(m: RefCounted, id: String) -> bool:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	match id:
		"matron_gill":
			_turned(m, [Vector2(0.0, -0.16), Vector2(0.055, -0.14), Vector2(0.035, 0.0), Vector2(0.03, 0.05)], [Color("e9cfae", 0.0), Color("e9cfae", 0.05), Color("ffd08a", 0.5)])
			_turned(m, [Vector2(0.03, 0.05), Vector2(0.17, -0.02), Vector2(0.18, 0.01), Vector2(0.12, 0.09), Vector2(0.05, 0.14), Vector2(0.0, 0.15)],
				[Color("ffc25a", 0.9), Color("f7e2c4", 0.2), Color("d4785a", 0.0), Color("7a3f66", 0.0), Color("3c9490", 0.0)])
		"reef_pearl":
			_turned(m, [Vector2(0.0, -0.10), Vector2(0.07, -0.07), Vector2(0.10, 0.0), Vector2(0.07, 0.07), Vector2(0.0, 0.10)],
				[Color("bff5ea", 0.55), Color("dffaf2", 0.7), Color("f6fffb", 0.8), Color("ffffff", 0.9)], 10)
			for i in 5:
				var turn := TAU * i / 5.0
				Pieces._spike(m, Vector3(cos(turn) * 0.08, -0.13, sin(turn) * 0.08), Vector3(cos(turn) * 0.7, 1, sin(turn) * 0.7), 0.17 + 0.03 * (i % 2), 0.04, Color("a8402f", 0.0), Color("ffd9b0", 0.1), rng)
		"prism_heart":
			for i in 3:
				var turn := TAU * i / 3.0
				var color: Color = [Color("6d4be8", 0.35), Color("ee5a5f", 0.35), Color("2fb7c9", 0.35)][i]
				Pieces._spike(m, Vector3(cos(turn) * 0.10, -0.13, sin(turn) * 0.10), Vector3(cos(turn + 1.2) * 0.35, 1, sin(turn + 1.2) * 0.35), 0.28, 0.05, color, Color("ffffff", 0.7), rng)
			_turned(m, [Vector2(0.0, -0.07), Vector2(0.045, 0.0), Vector2(0.0, 0.07)], [Color("ffffff", 1.0), Color("ffffff", 1.0)], 4)
		_:
			return false
	return true


## A shape turned around the middle axis: points (radius, height) and a colour between each two.
static func _turned(m: RefCounted, line: Array, colors: Array, sides := 9) -> void:
	for k in line.size() - 1:
		var a: Vector2 = line[k]
		var b: Vector2 = line[k + 1]
		for i in sides:
			var one := Vector3(cos(TAU * i / sides), 0, sin(TAU * i / sides))
			var next := Vector3(cos(TAU * (i + 1) / sides), 0, sin(TAU * (i + 1) / sides))
			var out := (one + next) * (b.y - a.y) * 0.5 + Vector3.UP * (a.x - b.x)
			var color: Color = colors[k].darkened(0.05 * (i % 2))
			color.a = colors[k].a
			if a.x > 0.0:
				Pieces._face(m, one * a.x + Vector3.UP * a.y, next * a.x + Vector3.UP * a.y, next * b.x + Vector3.UP * b.y, out, color)
			if b.x > 0.0:
				Pieces._face(m, one * a.x + Vector3.UP * a.y, next * b.x + Vector3.UP * b.y, one * b.x + Vector3.UP * b.y, out, color)
