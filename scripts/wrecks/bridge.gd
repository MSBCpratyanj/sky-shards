extends Node3D
## Connects a wreck with home: floating slabs between two ribbons of light, laid one after the other.
## If the wreck lies high above, two stones with a ray of light between them carry people instead.

const Kit = preload("res://scripts/wrecks/kit.gd")
const Wreck = preload("res://scripts/wrecks/wreck.gd")
const Building = preload("res://scripts/building/building.gd")

const WIDTH := 2.3
const STEP := 1.08
const COLOR := Color(0.40, 1.0, 0.92)

signal ride_wanted(to: Vector3)

var from := Vector3.ZERO ## at home
var to := Vector3.ZERO ## on the wreck
var high := false
var stones: Array[Node3D] = [] ## of the light, for tests as well

var _parts: Array[MultiMeshInstance3D] = []
var _rays: Array[Node3D] = []
var _count := 0.0
static var _meshes := {}


func lay(home: Vector3, deck: Vector3, is_high: bool, foot: Vector3, at_once := false) -> void:
	from = home
	to = deck
	high = is_high
	if high:
		_add_stones()
	else:
		_add_slabs(foot)
	if at_once:
		_count = 999.0
	_show()


static func _mesh(what: String) -> Mesh:
	if not _meshes.has(what):
		var k := Kit.new(5)
		match what:
			"slab":
				k.rough = 0.04
				k.hexa("carved", [Vector3(-1.08, -0.3, -0.36), Vector3(1.08, -0.3, -0.36), Vector3(1.0, -0.3, 0.36), Vector3(-1.0, -0.3, 0.36),
						Vector3(-1.15, 0, -0.47), Vector3(1.15, 0, -0.47), Vector3(1.12, 0, 0.47), Vector3(-1.12, 0, 0.47)], 0.07)
				for s: float in [-0.92, 0.92]:
					k.block("gold", Vector3(s, 0.0, 0), Vector3(0.09, 0.04, 0.8), Basis.IDENTITY, 0.01)
			"crystal":
				k.gem(Vector3.ZERO, 0.5, 0.12, COLOR)
			"stone":
				k.lathe("carved", Transform3D.IDENTITY, [[0.0, -0.4], [1.05, -0.4], [1.15, 0.05], [0.95, 0.12], [0.0, 0.12]], { "corners": 8, "runes": [1], "bevel": 0.04 })
				k.arc("gold", Transform3D(Basis.IDENTITY, Vector3.UP * 0.12), 0.75, 0.1, 0.05)
				for i in 3:
					var out := Vector3(cos(i * TAU / 3.0), 0, sin(i * TAU / 3.0)) * 1.25
					k.gem(out + Vector3.UP * 0.55, 0.7, 0.17, COLOR)
		var mesh := ArrayMesh.new()
		var data := k.surfaces()
		for material: String in data:
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data[material])
			mesh.surface_set_material(mesh.get_surface_count() - 1, Kit.look(material))
		_meshes[what] = mesh
	return _meshes[what]


func _add_slabs(foot: Vector3) -> void:
	var way := to - from
	var flat := Vector3(way.x, 0, way.z)
	var basis_ := Basis.looking_at(way.normalized())
	var slabs := []
	var crystals := []
	var count := maxi(roundi(flat.length() / STEP), 2)
	var down := from - foot if from.distance_to(foot) > 0.2 else way.normalized()
	var basis_down := Basis.looking_at(down.normalized())
	var few := maxi(roundi(down.length() / STEP), 1)
	for i in few:
		slabs.append(Transform3D(basis_down * Basis(Vector3.UP, sin(i * 3.1) * 0.05), foot.lerp(from, (i + 0.5) / few) + Vector3.DOWN * 0.03))
	for i in count:
		var at := from.lerp(to, (i + 0.5) / count)
		slabs.append(Transform3D(basis_ * Basis(Vector3.UP, sin(i * 2.7) * 0.07), at + Vector3.DOWN * (0.02 + 0.03 * absf(sin(i * 1.9)))))
		if i % 3 == 1:
			for s: float in [-1.0, 1.0]:
				crystals.append(Transform3D(Basis(Vector3.UP, i), at + basis_.x * s * 1.45 + Vector3.UP * 0.35))
	_add_many("slab", slabs, true)
	_add_many("crystal", crystals, false)
	for s: float in [-1.0, 1.0]:
		var ray := Wreck.ray(COLOR, 0.13)
		add_child(ray)
		Wreck.aim_ray(ray, from + basis_.x * s * 1.2 + Vector3.UP * 0.05, to + basis_.x * s * 1.2 + Vector3.UP * 0.05)
		_rays.append(ray)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.set_meta("bridge", true)
	add_child(body)
	Wreck._shape(body, Wreck._form("box", Vector3(WIDTH, 0.4, way.length() + 0.02)), Transform3D(basis_, from.lerp(to, 0.5) - basis_.y * 0.2))
	var long := down.length() + 0.8 # its foot goes into the ground of home
	Wreck._shape(body, Wreck._form("box", Vector3(WIDTH, 0.4, long)), Transform3D(basis_down, foot.lerp(from, 0.5) - down.normalized() * 0.4 - basis_down.y * 0.2))


func _add_many(what: String, places: Array, shadow: bool) -> void:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = _mesh(what)
	many.instance_count = places.size()
	for i in places.size():
		many.set_instance_transform(i, places[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	if not shadow:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	_parts.append(node)


func _add_stones() -> void:
	for i in 2:
		var stone := StaticBody3D.new()
		stone.collision_layer = 1
		stone.position = from if i == 0 else to
		Wreck._shape(stone, Wreck._form("drum", Vector3(1.05, 0.5, 0)), Transform3D(Basis.IDENTITY, Vector3.DOWN * 0.13))
		Wreck._shape(stone, Wreck._form("drum", Vector3(0.3, 1.6, 0)), Transform3D(Basis.IDENTITY, Vector3.UP * 0.8))
		var look := MeshInstance3D.new()
		look.mesh = _mesh("stone")
		stone.add_child(look)
		add_child(stone)
		var goal := to if i == 0 else from
		Building.make_usable(stone, func() -> String: return "Ride the light " + ("up" if i == 0 else "down"), func() -> void: ride_wanted.emit(goal))
		stones.append(stone)
	var ray := Wreck.ray(COLOR, 0.45)
	add_child(ray)
	Wreck.aim_ray(ray, from + Vector3.UP * 0.3, to + Vector3.UP * 0.3)
	_rays.append(ray)


func _process(delta: float) -> void:
	if _parts.is_empty():
		set_process(false)
		return
	_count += delta * 9.0
	_show()
	if _count > _parts[0].multimesh.instance_count:
		set_process(false)


func _show() -> void:
	for part in _parts:
		var all := part.multimesh.instance_count
		part.multimesh.visible_instance_count = clampi(int(_count) if part == _parts[0] else int(_count) / 3 * 2, 0, all)


## Metres from a point to the middle line of the bridge.
func distance(at: Vector3) -> float:
	if high:
		return minf(at.distance_to(from), at.distance_to(to))
	return at.distance_to(Geometry3D.get_closest_point_to_segment(at, from, to))
