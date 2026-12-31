extends RefCounted
## Materials of the machines. All solid parts of a machine share one shader; what differs is its state:
## how much power, how full, whether it works, and where its moving pieces are (see life.gd).
## Machines in the same state share a material, so equal ones are drawn together.

const Mats = preload("res://scripts/core/materials.gd")
const PartMaterials = preload("res://scripts/building/part_materials.gd")
const STEPS := 10 ## fine enough for the gauges, coarse enough to share

static var _shared := {}


## Makes the names of the surfaces known, so that pictures and holograms of a part find their material.
static func register(shape: String) -> void:
	PartMaterials._cache["machine_" + shape] = shared(1.0, 1.0, 1.0)
	if not PartMaterials._cache.has("machine_glass"):
		var glass := ShaderMaterial.new()
		glass.shader = load("res://shaders/machines/machine_glass.gdshader")
		PartMaterials._cache["machine_glass"] = glass


## A material of its own, for a machine that moves.
static func fresh() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/machines/machine_body.gdshader")
	for entry: Array in [["metal", "metal"], ["stone", "stone_block"], ["wood", "wood_planks"]]:
		material.set_shader_parameter(entry[0] + "_tex", Mats.texture(entry[1], "albedo"))
		material.set_shader_parameter(entry[0] + "_bump", Mats.texture(entry[1], "normal"))
	material.set_shader_parameter("pose", rest())
	return material


static func rest() -> PackedVector4Array:
	var rows := PackedVector4Array()
	for i in 5:
		rows.append_array([Vector4(1, 0, 0, 0), Vector4(0, 1, 0, 0), Vector4(0, 0, 1, 0)])
	return rows


static func rows(poses: Array[Transform3D]) -> PackedVector4Array:
	var result := rest()
	for i in poses.size():
		var t := poses[i]
		result[i * 3] = Vector4(t.basis.x.x, t.basis.y.x, t.basis.z.x, t.origin.x)
		result[i * 3 + 1] = Vector4(t.basis.x.y, t.basis.y.y, t.basis.z.y, t.origin.y)
		result[i * 3 + 2] = Vector4(t.basis.x.z, t.basis.y.z, t.basis.z.z, t.origin.z)
	return result


static func shared(power: float, full: float, work: float) -> ShaderMaterial:
	var key := Vector3i(roundi(power * 4.0), ceili(clampf(full, 0.0, 1.0) * STEPS), int(work > 0.5))
	if not _shared.has(key):
		var material := fresh()
		dress(material, key.x / 4.0, key.y / float(STEPS), key.z)
		_shared[key] = material
	return _shared[key]


static func dress(material: ShaderMaterial, power: float, full: float, work: float) -> void:
	material.set_shader_parameter("power", power)
	material.set_shader_parameter("fill", full)
	material.set_shader_parameter("work", work)
