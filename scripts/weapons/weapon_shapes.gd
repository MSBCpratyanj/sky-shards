extends RefCounted
## The approved models of the weapons, as they are held in the hand.
##
## A model is a file in assets/weapons; the entry "model" in data/weapons.json says how it is used:
##   file      its name, without .glb
##   size      in the hand, 1 = as in the file
##   grip      where the fist closes around it, in the file (metres, x = to the tip, y = up)
##   hold      how it is held, one of HOLDS; player_model.gd has the poses
##   front     where shots begin, in the file
##   support   where the other hand carries it, in the file
##   crystal   materials with energy inside, `solid` parts of these materials that have none
##   edge      parts that glow softly
##   ribbon, string, bolt    parts that move, see shaders/player/weapon.gdshader
##   energy, flow, flow_speed    colour of the energy, how much it shows and how fast it moves
##
## The files have 50 to 106 parts in 10 to 15 materials. They are put together once, when a weapon is needed for the first
## time: colours and the kind of a part go into the vertices, so that a weapon is one draw call. Shapes and colours stay as
## they are. In the files the tip points along +x; here, like everything that is held in the hand, along -z, with the middle
## of the grip at the origin.

const MeshBuilder = preload("res://scripts/world/world_mesh.gd")

const FILE := "res://assets/weapons/%s.glb"
const RULES := "res://data/weapons.json"
const CYAN := Color(0.10, 0.76, 1.0)
const CRYSTAL := 1.0
const RIBBON := 2.0
const STRING := 3.0
const BOLT := 4.0

## From the hand to the weapon. The arm hangs down along -y, the palm looks to -x, the thumb to -z.
## A pistol goes on where the forearm points; -PI / 2 would be exactly along it. The others lie across the palm.
static var HOLDS := {
	"pistol": Transform3D(Basis(Vector3.RIGHT, -1.36), Vector3(-0.056, -0.056, 0.004)),
	"crossbow": Transform3D(Basis(Vector3.RIGHT, -1.36), Vector3(-0.054, -0.056, 0.004)),
	"blade": Transform3D(Basis(Vector3.RIGHT, 0.25), Vector3(-0.050, -0.056, -0.006)),
	"spear": Transform3D(Basis(Vector3.RIGHT, 0.25), Vector3(-0.044, -0.062, -0.006)),
}

static var _models := {} # id -> entry "model"
static var _kept := {} # id -> mesh
static var _bolts := {}


static func models() -> Dictionary:
	if _models.is_empty():
		for entry: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(RULES)):
			if entry.has("model"):
				_models[entry["id"]] = entry["model"]
	return _models


static func has(id: String) -> bool:
	return models().has(id)


static func mesh(id: String) -> ArrayMesh:
	if not _kept.has(id):
		_kept[id] = _build(id)
	return _kept[id]


static func material(id: String) -> ShaderMaterial:
	return mesh(id).surface_get_material(0)


## From the file to the hand: +x becomes -z, +z becomes +x.
static func _place(id: String) -> Transform3D:
	var model: Dictionary = models()[id]
	var turn := Basis(Vector3.FORWARD, Vector3.UP, Vector3.RIGHT)
	return Transform3D(turn * float(model["size"]), turn * -_vector(model["grip"]) * float(model["size"]))


static func _vector(list: Array) -> Vector3:
	return Vector3(list[0], list[1], list[2])


## Where shots begin, for the weapon in the hand.
static func front(id: String) -> Vector3:
	return _place(id) * _vector(models()[id]["front"])


## The parts of a file: { name, at, mesh, look }.
static func _parts(id: String) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	var scene: Node = (load(FILE % models()[id]["file"]) as PackedScene).instantiate()
	for part: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		var at := Transform3D.IDENTITY
		var node: Node3D = part
		while node != scene:
			at = node.transform * at
			node = node.get_parent() as Node3D
		for surface in part.mesh.get_surface_count():
			list.append({ "name": String(part.name), "at": _place(id) * at, "arrays": part.mesh.surface_get_arrays(surface), "look": part.mesh.surface_get_material(surface) })
	scene.free()
	return list


static func _build(id: String) -> ArrayMesh:
	var model: Dictionary = models()[id]
	var size := float(model["size"])
	var places := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var looks := PackedVector2Array() # metallic, roughness
	var kinds := PackedVector2Array() # glow, kind
	var indices := PackedInt32Array()
	var bolt := AABB()
	for part in _parts(id):
		var name: String = part["name"]
		var look: BaseMaterial3D = part["look"]
		var some: PackedVector3Array = (part["at"] as Transform3D) * (part["arrays"][Mesh.ARRAY_VERTEX] as PackedVector3Array)
		var glow := 1.0 if look.emission_enabled else (0.32 if name in model.get("edge", []) else 0.0)
		var kind := 0.0
		var tints := PackedColorArray()
		tints.resize(some.size())
		tints.fill(Color(look.albedo_color, 1.0))
		if name in model.get("ribbon", []):
			kind = RIBBON
			var root := some[0] # the end nearest to the tip of the weapon is tied to it
			for p in some:
				if p.z < root.z:
					root = p
			for i in some.size():
				tints[i].a = clampf((some[i] - root).length() / (0.17 * size), 0.0, 1.0)
		elif name in model.get("string", []):
			kind = STRING
			var wide := 0.0
			for p in some:
				wide = maxf(wide, absf(p.x))
			for i in some.size():
				tints[i].a = 1.0 - absf(some[i].x) / wide
		elif name in model.get("bolt", []):
			kind = BOLT
			glow = 0.35 if look.resource_name == "cyan" else 0.0
			for p in some:
				bolt = AABB(p, Vector3.ZERO) if bolt.size == Vector3.ZERO and bolt.position == Vector3.ZERO else bolt.expand(p)
		elif look.resource_name in model.get("crystal", []) and not name in model.get("solid", []):
			kind = CRYSTAL
		var first := places.size()
		places.append_array(some)
		normals.append_array(Transform3D((part["at"] as Transform3D).basis.orthonormalized(), Vector3.ZERO) * (part["arrays"][Mesh.ARRAY_NORMAL] as PackedVector3Array))
		colors.append_array(tints)
		var pairs := PackedVector2Array()
		pairs.resize(some.size())
		pairs.fill(Vector2(look.metallic, look.roughness))
		looks.append_array(pairs)
		pairs.fill(Vector2(glow, kind))
		kinds.append_array(pairs)
		for index: int in part["arrays"][Mesh.ARRAY_INDEX]:
			indices.append(first + index)
	var all := []
	all.resize(Mesh.ARRAY_MAX)
	all[Mesh.ARRAY_VERTEX] = places
	all[Mesh.ARRAY_NORMAL] = normals
	all[Mesh.ARRAY_COLOR] = colors
	all[Mesh.ARRAY_TEX_UV] = looks
	all[Mesh.ARRAY_TEX_UV2] = kinds
	all[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all)
	mesh.surface_set_material(0, _look(id, bolt.get_center()))
	var hold: String = model["hold"]
	mesh.set_meta("hold", hold) # these tell player_model.gd how to hold it
	mesh.set_meta("lie", HOLDS[hold])
	if model.has("support"):
		mesh.set_meta("support", _place(id) * _vector(model["support"]))
	return mesh


static func _look(id: String, bolt: Vector3) -> ShaderMaterial:
	var model: Dictionary = models()[id]
	var look := ShaderMaterial.new()
	look.shader = load("res://shaders/player/weapon.gdshader")
	look.set_shader_parameter("size", float(model["size"]))
	look.set_shader_parameter("energy_color", Color.html(model.get("energy", "4df0ff")))
	look.set_shader_parameter("flow", float(model.get("flow", 0.25)))
	look.set_shader_parameter("flow_speed", float(model.get("flow_speed", 1.0)))
	if model.has("lens"):
		var lens := _place(id) * _vector(model["lens"])
		look.set_shader_parameter("barrel", 1.0)
		look.set_shader_parameter("front", front(id))
		look.set_shader_parameter("lens", Vector2(lens.y, lens.z))
	if model.has("pull"):
		look.set_shader_parameter("pull", float(model["pull"]) * float(model["size"]))
		look.set_shader_parameter("bolt_middle", bolt)
	return look


# --- What flies -------------------------------------------------------------

## The bolt that lies in a weapon, cut out of its model. Its middle is at the origin, its tip along -z.
static func bolt(id: String) -> ArrayMesh:
	if not _bolts.has(id):
		_bolts[id] = _light() if not models()[id].has("bolt") else _cut_bolt(id)
	return _bolts[id]


static func _cut_bolt(id: String) -> ArrayMesh:
	var b := MeshBuilder.new()
	var box := AABB()
	for part in _parts(id):
		if part["name"] in models()[id]["bolt"]:
			var some: PackedVector3Array = (part["at"] as Transform3D) * (part["arrays"][Mesh.ARRAY_VERTEX] as PackedVector3Array)
			var normals: PackedVector3Array = Transform3D((part["at"] as Transform3D).basis.orthonormalized(), Vector3.ZERO) * (part["arrays"][Mesh.ARRAY_NORMAL] as PackedVector3Array)
			var first := b.verts.size()
			for i in some.size():
				b.add(some[i], normals[i], Color((part["look"] as BaseMaterial3D).albedo_color, 1.0), Vector2(0.1, 0.4))
				box = AABB(some[i], Vector3.ZERO) if box.size == Vector3.ZERO and box.position == Vector3.ZERO else box.expand(some[i])
			for index: int in part["arrays"][Mesh.ARRAY_INDEX]:
				b.indices.append(first + index)
	for i in b.verts.size():
		b.verts[i] -= box.get_center()
	var look := StandardMaterial3D.new()
	look.vertex_color_use_as_albedo = true
	look.vertex_color_is_srgb = true
	look.roughness = 0.4
	look.emission_enabled = true
	look.emission = Color(0.05, 0.12, 0.14)
	var mesh := ArrayMesh.new()
	b.add_raw(mesh, look)
	return mesh


## Of a weapon that shoots only energy: a slim crystal of light, 0.5 m long.
static func _light() -> ArrayMesh:
	var b := MeshBuilder.new()
	var ring: Array[Vector3] = []
	for i in 6:
		ring.append(Vector3(cos(TAU * i / 6.0), sin(TAU * i / 6.0), 0) * 0.034 + Vector3(0, 0, -0.06))
	for i in 6:
		for tip: Vector3 in [Vector3(0, 0, -0.20), Vector3(0, 0, 0.30)]:
			b.facet(ring[i], ring[(i + 1) % 6], tip, ring[i] + ring[(i + 1) % 6], CYAN, Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN)
	var look := ShaderMaterial.new()
	look.shader = load("res://shaders/effects/fx_energy.gdshader")
	var mesh := ArrayMesh.new()
	b.add_raw(mesh, look)
	return mesh
