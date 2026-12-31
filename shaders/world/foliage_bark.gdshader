shader_type spatial;
// Trunks, branches and hanging roots. UV = around/along. Sways exactly like foliage.gdshader.

#include "res://shaders/world/foliage_wind.gdshaderinc"
#include "res://shaders/world/seen_range.gdshaderinc"

uniform sampler2D bark_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bark_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bark_orm : filter_linear_mipmap, repeat_enable;
uniform sampler2D moss_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform float softness = 0.006;
uniform vec3 bark_tint : source_color = vec3(1.0);
uniform float grey = 0.0; // how much of the bark's own colour is gone
uniform float moss_share = 0.8;

varying float height;
varying vec3 world_normal;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	height = world.y - root.y;
	world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
	VERTEX += inverse(mat3(MODEL_MATRIX)) * plant_sway(root, max(height, 0.0), softness);
#ifdef SEEN_RANGE
	seen_part = seen_range(MAIN_CAM_INV_VIEW_MATRIX[3].xyz, MODEL_MATRIX[3].xyz);
	VERTEX *= step(0.001, min(seen_part.x, seen_part.y));
#endif
}

void fragment() {
#ifdef SEEN_RANGE
	if (seen_hole(seen_part, FRAGCOORD.xy)) {
		discard;
	}
#endif
	vec4 bark = texture(bark_albedo, UV);
	vec3 orm = texture(bark_orm, UV).rgb;
	vec4 moss = texture(moss_albedo, UV * 1.7);
	// Moss creeps up from the roots and lies on top of branches.
	float mossy = smoothstep(0.75, 0.05, height) * 0.7 + smoothstep(0.35, 0.95, world_normal.y) * 0.75;
	mossy = smoothstep(0.45, 0.75, mossy + (moss.a - bark.a) * 0.6);
	vec3 wood = mix(bark.rgb, vec3(dot(bark.rgb, vec3(0.35, 0.45, 0.2))), grey) * bark_tint;
	ALBEDO = mix(wood * 1.5, moss.rgb * vec3(0.45, 1.15, 0.95), mossy * moss_share) * mix(0.55, 1.0, smoothstep(-0.1, 0.35, height));
	NORMAL_MAP = texture(bark_normal, UV).rgb;
	NORMAL_MAP_DEPTH = 1.2;
	AO = orm.r;
	ROUGHNESS = orm.g;
	SPECULAR = 0.25;
}
