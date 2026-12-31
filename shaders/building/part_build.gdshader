shader_type spatial;
// Wood, stone, slate and metal of the building parts in one material, so a part is one draw call.
// materials.gd has the list of looks, part_builder.gd makes the vertex data:
// COLOR.r number of the piece (0 = the same everywhere), COLOR.g look, COLOR.b how dark; CUSTOM0 distance to four edges.
// Looks on layer 4 are cut crystal: clear facets with veins of light inside, which glow softly at night.
#include "res://shaders/building/part_common.gdshaderinc"

global uniform float night_amount;

const int LOOKS = 16;

uniform sampler2DArray albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable; // a = height
uniform sampler2DArray detail_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable; // normal, roughness, AO
uniform vec4 tints[LOOKS] : source_color;
uniform vec4 nature[LOOKS]; // layer, tiles per metre, spread between the pieces, metallic

varying flat vec3 v_tint;
varying flat vec4 v_place; // uv offset, tiles per metre, layer
varying flat vec3 v_metal; // metallic, how much the edges are worn, a number of the piece
varying vec4 v_edges;
varying vec3 v_along; // own tangents: across a bevel they may cancel out, which Godot's own would not survive
varying vec3 v_across;

void vertex() {
	int look = int(COLOR.g * 255.0 + 0.5);
	vec3 seed = COLOR.r > 0.001 ? part_seed(MODEL_MATRIX, COLOR.r) : vec3(0.5);
	vec4 kind = nature[look];
	v_tint = tints[look].rgb * mix(vec3(0.95, 0.98, 1.05), vec3(1.05, 1.0, 0.94), seed.x) * (1.0 + kind.z * (seed.y - 0.5) * 2.0);
	v_place = vec4(seed.zy * 7.0, kind.y, kind.x);
	v_metal = vec3(kind.w, tints[look].a, seed.z);
	if (kind.x > 3.5) { // some of the crystals are violet
		v_tint = mix(v_tint, vec3(0.30, 0.25, 0.60) * (0.5 + v_tint.g), 0.50 * smoothstep(0.70, 0.88, seed.z));
		COLOR.a = clamp(VERTEX.y / 2.5, 0.0, 1.0);
	}
	v_edges = CUSTOM0;
	v_along = MODEL_NORMAL_MATRIX * TANGENT;
	v_across = MODEL_NORMAL_MATRIX * BINORMAL;
}

void fragment() {
	bool cut = v_place.w > 3.5;
	vec2 cut_lean = vec2(0.0);
	vec3 uv = vec3(UV * v_place.z + v_place.xy, v_place.w);
	vec3 along = normalize(v_along);
	vec3 across = normalize(v_across);
	float facing = clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
	if (cut) { // one looks into it: what lies deeper moves against the surface
		uv = vec3(uv.xy - vec2(dot(VIEW, along), dot(VIEW, across)) * 0.16 / (0.35 + facing), 1.0);
	}
	float polish = cut ? 4.0 : fract(v_place.w) * 8.0; // clouds and polished stone show no fine lines
	vec4 surface = texture(albedo_tex, uv, polish);
	vec4 detail = texture(detail_tex, uv, polish);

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
	if (cut) {
		float cloud = smoothstep(0.38, 0.64, surface.a);
		float tilt = v_metal.z * 6.283;
		float ray = abs(fract(dot(uv.xy, vec2(cos(tilt), sin(tilt))) * 1.7) - 0.5) * 2.0;
		float sheen = smoothstep(0.62, 0.66, ray) * smoothstep(1.0, 0.68, ray); // planes inside, sharp on one side
		float middle = smoothstep(0.0, 0.24, edge);
		// Cut like a gem: a table in the middle, and towards each edge a facet of its own that leans a little.
		vec4 near = step(v_edges, vec4(edge + 0.0001));
		float side = edge > 0.105 ? 0.0 : dot(near, vec4(1.0, 2.0, 3.0, 4.0));
		vec2 lean = fract(vec2(side * 0.37 + v_metal.z * 7.3, side * 0.61 + v_metal.z * 3.1)) - 0.5;
		cut_lean = lean * (side > 0.5 ? 0.42 : 0.16);
		float rim = pow(1.0 - facing, 3.0);
		float glint = smoothstep(0.034, 0.008, edge) * v_metal.y;
		vec3 light = mix(v_tint, vec3(0.88, 0.96, 1.0), 0.50);
		vec3 deep = v_tint * v_tint * vec3(0.45, 0.62, 0.85);
		float depth = clamp(0.24 + 0.52 * middle + 0.62 * (v_metal.z - 0.42) - 0.30 * cloud - 0.26 * sheen + lean.x * (side > 0.5 ? 0.95 : 0.2), 0.0, 1.0);
		vec3 body = mix(v_tint, deep, depth);
		body = mix(body, light, clamp(rim * 0.40 + glint * 0.55, 0.0, 0.8)) * (1.0 - 0.7 * dark);
		ALBEDO = body;
		float inside = middle * (0.25 + 0.75 * cloud) * (0.35 + 1.1 * v_metal.z) + 0.35 * sheen; // from the depth, not from the edges
		vec3 shine = v_tint * mix(v_tint, vec3(0.62), 0.45) * vec3(0.85, 1.12, 1.0);
		float share = mix(1.0, 0.30, COLOR.a) * pow(v_metal.y, 4.0); // most at the foot of a wall, little in floors and roofs
		EMISSION = (shine * (0.03 + 0.55 * inside * inside + 0.12 * inside) * share + light * glint * 0.06) * mix(0.15, 1.0, night_amount) * (1.0 - 0.7 * dark);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		EMISSION *= 1.5; // the fallback renderer shows emission darker
#endif
		ROUGHNESS = 0.14;
		SPECULAR = 0.55;
		METALLIC = 0.0;
	}
	AO = detail.a * (1.0 - 0.7 * dark);
	AO_LIGHT_AFFECT = 0.3;
	vec2 n = (detail.rg * 2.0 - 1.0) * (cut ? 0.05 : 0.9 - 0.5 * worn) + cut_lean;
	NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX) * (v_along * n.x + v_across * n.y));
}
