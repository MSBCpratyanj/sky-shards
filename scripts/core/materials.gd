extends RefCounted
## Shared PBR material library. Textures come from tools/assets/make_textures.py.
##
##   const Mats = preload("res://scripts/core/materials.gd")
##   Mats.surface("bark", 0.6)                      # triplanar, 0.6 tiles per metre
##   Mats.surface("leaves", 0.5, Color.HOT_PINK)    # tinted greyscale surface
##   Mats.texture("grass", "albedo")                # for custom shaders
##
## Names: grass moss dirt rock stone_block wood_planks bark (coloured);
##        leaves crystal fabric metal (greyscale, meant to be tinted)
## Maps:  albedo (alpha = height), normal, orm (AO, roughness, metallic)

static var _cache := {}


static func texture(name: String, map: String) -> Texture2D:
	return load("res://assets/textures/%s_%s.png" % [name, map])


## Cached, so equal calls share one material (and batch together).
static func surface(name: String, tiles_per_metre := 0.5, tint := Color.WHITE,
		triplanar := true, normal_strength := 1.0) -> ORMMaterial3D:
	var key := [name, tiles_per_metre, tint, triplanar, normal_strength]
	if _cache.has(key):
		return _cache[key]
	var material := ORMMaterial3D.new()
	material.albedo_texture = texture(name, "albedo")
	material.albedo_color = tint
	material.normal_enabled = true
	material.normal_texture = texture(name, "normal")
	material.normal_scale = normal_strength
	material.orm_texture = texture(name, "orm")
	material.uv1_triplanar = triplanar
	material.uv1_scale = Vector3.ONE * tiles_per_metre
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_cache[key] = material
	return material


# --- Building parts ---------------------------------------------------------

## What the pieces of part_builder.gd can be made of. All of them share one material, building().
## name -> [layer of the build_* textures (and a bit more for polished stone), tiles per metre, tint, spread between pieces, metallic, worn edges]
const TIMBER := 0
const ASHLAR := 1
const SLATE := 2
const FORGED := 3
const CUT := 4 ## crystal: no layer of the textures, the shader makes it
const LOOKS := {
	"plank": [TIMBER, 0.75, Color(0.66, 0.51, 0.39), 0.16, 0.0, 0.55],
	"beam": [TIMBER, 0.75, Color(0.82, 0.645, 0.45), 0.10, 0.0, 0.85],
	"pale": [TIMBER, 0.9, Color(1.0, 0.78, 0.54), 0.08, 0.0, 0.9],
	"ashlar": [ASHLAR, 0.6, Color(0.74, 0.705, 0.75), 0.15, 0.0, 0.85],
	"trim": [ASHLAR, 0.6, Color(0.89, 0.85, 0.885), 0.09, 0.0, 0.95],
	"paving": [ASHLAR, 0.6, Color(0.78, 0.745, 0.79), 0.12, 0.0, 0.7],
	"mortar": [ASHLAR, 0.6, Color(0.30, 0.26, 0.34), 0.0, 0.0, 0.0],
	"tile_wood": [SLATE, 0.9, Color(0.28, 0.52, 0.55), 0.24, 0.0, 0.5],
	"tile_stone": [SLATE, 0.9, Color(0.36, 0.45, 0.60), 0.20, 0.0, 0.5],
	"iron": [FORGED, 1.5, Color(0.26, 0.26, 0.32), 0.05, 0.35, 0.7],
	"bronze": [FORGED, 1.5, Color(0.95, 0.66, 0.30), 0.06, 0.25, 0.9],
	"moon": [ASHLAR + 0.25, 0.6, Color(1.20, 1.17, 1.13), 0.05, 0.0, 0.9],
	"gem": [CUT, 0.5, Color(0.42, 0.76, 0.80), 0.14, 0.0, 1.0],
	"gem_deep": [CUT, 0.5, Color(0.27, 0.52, 0.62), 0.12, 0.0, 0.7],
	"tile_crystal": [CUT, 0.5, Color(0.26, 0.47, 0.60), 0.20, 0.0, 0.8],
}

static var _building: ShaderMaterial


## The material of all wooden and stone building parts, see shaders/building/part_build.gdshader.
static func building() -> ShaderMaterial:
	if _building == null:
		var tints := []
		var nature := PackedVector4Array()
		for look: Array in LOOKS.values():
			var tint: Color = look[2]
			tints.append(Color(tint, look[5]))
			nature.append(Vector4(look[0], look[1], look[3], look[4]))
		_building = ShaderMaterial.new()
		_building.shader = load("res://shaders/building/part_build.gdshader")
		_building.set_shader_parameter("albedo_tex", load("res://assets/textures/build_albedo.png"))
		_building.set_shader_parameter("detail_tex", load("res://assets/textures/build_detail.png"))
		_building.set_shader_parameter("tints", PackedColorArray(tints))
		_building.set_shader_parameter("nature", nature)
	return _building
