extends RefCounted
## Materials of the building parts, shared by all of them. See part_builder.gd for the vertex data.

const Mats = preload("res://scripts/core/materials.gd")

## name -> [shader, texture set, tint, extra uniforms]
const LOOKS := {
	"wood": ["part_wood", "wood_planks", Color(1.0, 0.94, 0.88), {}],
	"wood_beam": ["part_wood", "wood_planks", Color(0.66, 0.54, 0.50), {}],
	"shingle_wood": ["part_wood", "wood_planks", Color(0.92, 0.50, 0.44), { "warmth": 0.8 }],
	"shingle_stone": ["part_stone", "rock", Color(0.62, 0.72, 0.98), { "tiles_per_metre": 0.8 }],
	"stone": ["part_stone", "stone_block", Color(1.0, 0.97, 0.93), {}],
	"stone_trim": ["part_stone", "stone_block", Color(0.74, 0.72, 0.80), {}],
	"metal": ["part_stone", "metal", Color(0.34, 0.35, 0.44), { "tiles_per_metre": 1.2, "spread": 0.1 }],
	"gold": ["part_stone", "metal", Color(0.92, 0.62, 0.26), { "tiles_per_metre": 1.2, "spread": 0.12 }],
	"ruin": ["part_stone", "stone_block", Color(0.80, 0.72, 0.86), { "tiles_per_metre": 0.55, "spread": 0.22 }],
	"ruin_dark": ["part_stone", "stone_block", Color(0.56, 0.50, 0.66), { "tiles_per_metre": 0.55, "spread": 0.18 }],
	"ruin_storm": ["part_stone", "stone_block", Color(0.46, 0.46, 0.62), { "tiles_per_metre": 0.55, "spread": 0.18 }],
	"cloth": ["part_wood", "wood_planks", Color(1.35, 0.62, 0.26), { "warmth": 0.9 }],
	"linen": ["part_stone", "fabric", Color(1.0, 0.95, 0.86), { "tiles_per_metre": 1.6, "spread": 0.04 }],
	"blanket": ["part_stone", "fabric", Color(1.0, 0.50, 0.24), { "tiles_per_metre": 1.6, "spread": 0.06 }],
	"blanket_blue": ["part_stone", "fabric", Color(0.30, 0.62, 0.78), { "tiles_per_metre": 1.6, "spread": 0.06 }],
	"soil": ["part_stone", "dirt", Color(0.80, 0.70, 0.66), { "tiles_per_metre": 0.8, "spread": 0.1 }],
	"plant": ["part_stone", "moss", Color(0.55, 1.15, 0.72), { "tiles_per_metre": 1.4, "spread": 0.4 }],
	"petal": ["part_crystal", "", Color(1.0, 0.45, 0.72), { "glow": 0.55 }],
	"violet": ["part_crystal", "", Color(0.68, 0.42, 1.0), {}],
	"crystal": ["part_crystal", "", Color(0.30, 0.95, 0.88), {}],
	"spring": ["part_crystal", "", Color(0.36, 1.0, 0.60), {}],
	"glass": ["part_glass", "", Color(0.45, 0.90, 0.95), {}],
	"ember": ["part_crystal", "", Color(1.0, 0.36, 0.08), {}],
	"flame": ["part_flame", "", Color(1.0, 0.55, 0.16), {}],
	"flame_high": ["part_flame", "", Color(1.0, 0.50, 0.14), { "foot": 0.88 }],
}

static var _cache := {}


static func get_material(name: String) -> ShaderMaterial:
	if _cache.has(name):
		return _cache[name]
	var look: Array = LOOKS.get(name, LOOKS["stone"])
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/building/%s.gdshader" % look[0])
	if look[1] != "":
		material.set_shader_parameter("albedo_tex", Mats.texture(look[1], "albedo"))
		material.set_shader_parameter("normal_tex", Mats.texture(look[1], "normal"))
		material.set_shader_parameter("orm_tex", Mats.texture(look[1], "orm"))
	material.set_shader_parameter("tint", look[2])
	for key: String in look[3]:
		material.set_shader_parameter(key, look[3][key])
	_cache[name] = material
	return material
