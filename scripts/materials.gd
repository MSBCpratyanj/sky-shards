extends RefCounted
## Shared PBR material library. Textures come from tools/make_textures.py.
##
##   const Mats = preload("res://scripts/materials.gd")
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
