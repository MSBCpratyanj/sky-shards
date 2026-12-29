shader_type spatial;
// Wood, stone, slate and metal of the building parts in one material, so a part is one draw call.
// materials.gd has the list of looks, part_builder.gd makes the vertex data:
// COLOR.r number of the piece (0 = the same everywhere), COLOR.g look, COLOR.b how dark; CUSTOM0 distance to four edges.
#include "part_common.gdshaderinc"

const int LOOKS = 16;

uniform sampler2DArray albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable; // a = height
uniform sampler2DArray detail_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable; // normal, roughness, AO
uniform vec4 tints[LOOKS] : source_color;
uniform vec4 nature[LOOKS]; // layer, tiles per metre, spread between the pieces, metallic

varying flat vec3 v_tint;
varying flat vec4 v_place; // uv offset, tiles per metre, layer
varying flat vec2 v_metal; // metallic, how much the edges are worn
varying vec4 v_edges;
varying vec3 v_along; // own tangents: across a bevel they may cancel out, which Godot's own would not survive
varying vec3 v_across;

void vertex() {
	int look = int(COLOR.g * 255.0 + 0.5);
	vec3 seed = COLOR.r > 0.001 ? part_seed(MODEL_MATRIX, COLOR.r) : vec3(0.5);
	vec4 kind = nature[look];
	v_tint = tints[look].rgb * mix(vec3(0.95, 0.98, 1.05), vec3(1.05, 1.0, 0.94), seed.x) * (1.0 + kind.z * (seed.y - 0.5) * 2.0);
	v_place = vec4(seed.zy * 7.0, kind.y, kind.x);
	v_metal = vec2(kind.w, tints[look].a);
	v_edges = CUSTOM0;
	v_along = MODEL_NORMAL_MATRIX * TANGENT;
	v_across = MODEL_NORMAL_MATRIX * BINORMAL;
}

void fragment() {
	vec3 uv = vec3(UV * v_place.z + v_place.xy, v_place.w);
	vec4 surface = texture(albedo_tex, uv);
	vec4 detail = texture(detail_tex, uv);

	float edge = min(min(v_edges.x, v_edges.y), min(v_edges.z, v_edges.w));
	float worn = smoothstep(0.036, 0.016, edge + (surface.a - 0.5) * 0.045) * v_metal.y;
	float shade = smoothstep(0.0, 0.16, edge); // faces are a little deeper towards their edges, as if painted

	vec3 color = surface.rgb * v_tint * mix(0.86, 1.04, shade);
	color = mix(color, color * 1.42 + v_tint * 0.05, worn);
	float dark = clamp(COLOR.b, 0.0, 1.0);
	color *= 1.0 - 0.85 * dark;

	ALBEDO = color;
	ROUGHNESS = clamp(detail.b + 0.08 - worn * 0.08, 0.05, 1.0);
	METALLIC = v_metal.x;
	SPECULAR = 0.2; // a low sun would turn whole roofs white
	AO = detail.a * (1.0 - 0.7 * dark);
	AO_LIGHT_AFFECT = 0.3;
	vec2 n = (detail.rg * 2.0 - 1.0) * (0.9 - 0.5 * worn);
	NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX) * (v_along * n.x + v_across * n.y));
}
