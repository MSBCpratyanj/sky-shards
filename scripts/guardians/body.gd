extends Node3D
## A living guardian, or with `statue` its sleeping shape. The meshes are worked out once on another
## thread (about a second each), then kept.

const Sculpt = preload("res://scripts/guardians/sculpt.gd")
const Pose = preload("res://scripts/guardians/pose.gd")
const Props = preload("res://scripts/world/world_props.gd")
const Mats = preload("res://scripts/core/materials.gd")
const FORMS := {
	"grove": preload("res://scripts/guardians/form_grove.gd"),
	"quarry": preload("res://scripts/guardians/form_quarry.gd"),
	"marsh": preload("res://scripts/guardians/form_marsh.gd"),
	"hollow": preload("res://scripts/guardians/form_hollow.gd"),
	"storm": preload("res://scripts/guardians/form_storm.gd"),
	"skyheart": preload("res://scripts/guardians/form_skyheart.gd"),
}
const SHADERS := ["guardian_skin", "guardian_gem", "guardian_leaf"]
const CUSTOM := Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT

static var _made := {} # id -> what _build() gives, and the meshes
static var _tasks := {} # id -> task on another thread

var id := ""
var pose := Pose.new()
var materials: Array[ShaderMaterial] = [null, null, null]

var _bones: Skeleton3D
var _mesh: MeshInstance3D
var _life := -1.0
var _statue := false


# --- Making the meshes ------------------------------------------------------

## Starts the work without waiting for it.
static func prepare(which: String) -> void:
	if not _made.has(which) and not _tasks.has(which):
		_tasks[which] = WorkerThreadPool.add_task(_build.bind(which), false, "guardian " + which)


static func is_ready(which: String) -> bool:
	return _made.has(which) or _tasks.has(which) and WorkerThreadPool.is_task_completed(_tasks[which])


static func wait_for_all() -> void:
	for which: String in _tasks:
		WorkerThreadPool.wait_for_task_completion(_tasks[which])
	_tasks.clear()


static func _get_made(which: String) -> Dictionary:
	if _tasks.has(which):
		WorkerThreadPool.wait_for_task_completion(_tasks[which])
		_tasks.erase(which)
	elif not _made.has(which):
		_build(which)
	return _made[which]


static func _build(which: String) -> void:
	var s := Sculpt.new()
	FORMS[which].build(s)
	var sleeping := Pose.new()
	sleeping.setup(s.names, s.parents, s.places)
	FORMS[which].pose(sleeping)
	var statue := ImporterMesh.new()
	var layers := []
	for entry: Array in s.finish(sleeping.everywhere()):
		statue.add_surface(Mesh.PRIMITIVE_TRIANGLES, entry[1], [], {}, null, "", CUSTOM)
		layers.append(entry[0])
	statue.generate_lods(50.0, 0.0, [])
	_made[which] = { "names": s.names, "parents": s.parents, "places": s.places, "alive": s.finish(), "statue": statue, "layers": layers, "triangles": s.triangles() }


static func triangles(which: String) -> int:
	return _get_made(which)["triangles"]


# --- One guardian -----------------------------------------------------------

func setup(which: String, statue := false) -> void:
	id = which
	_statue = statue
	_mesh = MeshInstance3D.new()
	add_child(_mesh)
	if not statue:
		dress()


## Puts the mesh on, once it is there.
func dress() -> void:
	var made := _get_made(id)
	var layers: Array = made["layers"]
	if _statue:
		if made["statue"] is ImporterMesh:
			made["statue"] = (made["statue"] as ImporterMesh).get_mesh()
		_mesh.mesh = made["statue"]
	else:
		if not made.has("mesh"):
			var mesh := ArrayMesh.new()
			for entry: Array in made["alive"]:
				mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, entry[1], [], {}, CUSTOM)
			made["mesh"] = mesh
			made.erase("alive")
		_bones = Skeleton3D.new()
		for name: String in made["names"]:
			_bones.add_bone(name)
		for i in made["parents"].size():
			var parent: int = made["parents"][i]
			_bones.set_bone_parent(i, parent)
			_bones.set_bone_rest(i, Transform3D(Basis.IDENTITY, made["places"][i] - (made["places"][parent] if parent >= 0 else Vector3.ZERO)))
		add_child(_bones)
		_mesh.reparent(_bones, false)
		_mesh.mesh = made["mesh"]
		_mesh.skin = _bones.create_skin_from_rest_transforms()
		_mesh.skeleton = NodePath("..")
		_mesh.custom_aabb = AABB(Vector3(-6, -3, -6), Vector3(12, 12, 12))
		pose.setup(made["names"], made["parents"], made["places"])
	var look: Dictionary = FORMS[id].look()
	for i in layers.size():
		var number: int = layers[i]
		materials[number] = _material(number, look)
		_mesh.set_surface_override_material(i, materials[number])
	if not _statue:
		animate()


static func _material(number: int, look: Dictionary) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/guardians/%s.gdshader" % SHADERS[number])
	match number:
		Sculpt.SKIN:
			for map: String in ["albedo", "normal", "orm"]:
				material.set_shader_parameter("grain_" + map, Mats.texture(look.get("texture", "rock"), map))
			material.set_shader_parameter("moss_albedo", Mats.texture("moss", "albedo"))
			material.set_shader_parameter("macro_noise", Props.macro_texture())
		Sculpt.GEM:
			material.set_shader_parameter("crystal_albedo", Mats.texture("crystal", "albedo"))
		Sculpt.LEAF:
			material.set_shader_parameter("leaf_albedo", Mats.texture("leaves", "albedo"))
	for key: String in look.get(["skin", "gem", "leaf"][number], {}):
		material.set_shader_parameter(key, look[["skin", "gem", "leaf"][number]][key])
	return material


func paint(key: String, value: Variant) -> void:
	for material in materials:
		if material:
			material.set_shader_parameter(key, value)


## Of a statue: whether its eyes shine softly.
func light_eyes(on: bool) -> void:
	paint("life", 0.0)
	paint("eyes", 0.75 if on else 0.0)
	paint("calm", 1.0 if on else 0.0)
	paint("dry", 0.0 if on else 0.85)
	if on:
		paint("life", 0.4)


## Once for every drawn frame.
func animate() -> void:
	pose.clear()
	FORMS[id].pose(pose)
	for i in pose.turns.size():
		_bones.set_bone_pose_rotation(i, pose.turns[i])
		_bones.set_bone_pose_position(i, _bones.get_bone_rest(i).origin + pose.moves[i])
		_bones.set_bone_pose_scale(i, pose.sizes[i])
	var life := 1.0 - pose.sleep
	paint("life", life)
	paint("calm", pose.calm)
	paint("eyes", clampf(life * 1.4 - 0.2, 0.0, 1.0))
	paint("pulse", maxf(pose.wind, pose.strike))
	paint("dry", clampf(1.0 - pose.calm - 0.25 * life, 0.0, 1.0))


## Where a bone is now, in the world.
func place(bone: String, offset := Vector3.ZERO) -> Vector3:
	var i: int = pose._names[bone]
	return _bones.global_transform * (_bones.get_bone_global_pose(i) * offset)
