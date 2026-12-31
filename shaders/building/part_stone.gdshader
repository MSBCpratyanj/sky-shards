shader_type spatial;
// Stone blocks, slabs and metal fittings: every piece shows another part of the texture.
#include "res://shaders/building/part_common.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float tiles_per_metre = 0.55;
uniform float spread = 0.32; // brightness difference between the pieces

varying flat vec3 v_seed;

void vertex() {
	v_seed = part_seed(MODEL_MATRIX, COLOR.r);
}

void fragment() {
	vec2 uv = UV * tiles_per_metre + v_seed.yz * 7.0;
	vec4 surface = texture(albedo_tex, uv);
	float pit = smoothstep(0.46, 0.24, surface.a); // small deep pits look like holes, so fill most of them
	surface.rgb = mix(surface.rgb, textureLod(albedo_tex, uv, 5.0).rgb, 0.75 * pit);
	vec3 orm = texture(orm_tex, uv).rgb;
	vec3 n = texture(normal_tex, uv).xyz * 2.0 - 1.0;
	n.xy *= 1.0 - 0.8 * pit;

	vec3 color = surface.rgb * tint.rgb * mix(vec3(0.94, 0.95, 1.05), vec3(1.06, 1.0, 0.94), v_seed.x);
	color *= 1.0 + spread * (v_seed.y - 0.6);
	color = mix(color, color * 1.35 + 0.02, COLOR.a * (0.3 + surface.a * 0.5));
	color *= 1.0 - 0.82 * COLOR.b;

	ALBEDO = color;
	ROUGHNESS = clamp(orm.g - COLOR.a * 0.1, 0.05, 1.0);
	METALLIC = orm.b;
	AO = mix(orm.r, 1.0, pit) * (1.0 - 0.6 * COLOR.b);
	AO_LIGHT_AFFECT = 0.3;
	NORMAL_MAP = n * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = 0.85;
}
