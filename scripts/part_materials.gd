extends RefCounted
## Materials of the building parts, shared by all of them. See part_builder.gd for the vertex data.

const Mats = preload("res://scripts/materials.gd")

## name -> [shader, texture set, tint, extra uniforms]
const LOOKS := {
	"wood": ["part_wood", "wood_planks", Color(1.0, 0.94, 0.88), {}],
	"wood_beam": ["part_wood", "wood_planks", Color(0.66, 0.54, 0.50), {}],
	"shingle_wood": ["part_wood", "wood_planks", Color(0.92, 0.50, 0.44), { "warmth": 0.8 }],
	"shingle_stone": ["part_stone", "rock", Color(0.62, 0.72, 0.98), { "tiles_per_metre": 0.8 }],
	"stone": ["part_stone", "stone_block", Color(1.0, 0.97, 0.93), {}],
	"stone_trim": ["part_stone", "stone_block", Color(0.74, 0.72, 0.80), {}],
	"metal": ["part_stone", "metal", Color(0.34, 0.35, 0.44), { "tiles_per_metre": 1.2, "spread": 0.1 }],
	"crystal": ["part_crystal", "", Color(0.30, 0.95, 0.88), {}],
	"glass": ["part_glass", "", Color(0.45, 0.90, 0.95), {}],
	"ember": ["part_crystal", "", Color(1.0, 0.36, 0.08), {}],
	"flame": ["part_flame", "", Color(1.0, 0.55, 0.16), {}],
}

static var _cache := {}


static func get_material(name: String) -> ShaderMaterial:
	if _cache.has(name):
		return _cache[name]
	var look: Array = LOOKS.get(name, LOOKS["stone"])
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/%s.gdshader" % look[0])
	if look[1] != "":
		material.set_shader_parameter("albedo_tex", Mats.texture(look[1], "albedo"))
		material.set_shader_parameter("normal_tex", Mats.texture(look[1], "normal"))
		material.set_shader_parameter("orm_tex", Mats.texture(look[1], "orm"))
	material.set_shader_parameter("tint", look[2])
	for key: String in look[3]:
		material.set_shader_parameter(key, look[3][key])
	_cache[name] = material
	return material
