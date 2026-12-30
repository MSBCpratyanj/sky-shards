extends RefCounted
## The trophies of the Mycel Matron, Tidecrown and Facet as building parts: the finished models of
## assets/creatures/boss_trophies.glb (made by tools/creatures/species/boss_trophies.py). Called by part_shapes.gd.

const Rig = preload("res://scripts/creatures/rig.gd")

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
