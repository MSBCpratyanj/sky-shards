shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;
// Leaves, fruit, flowers, ferns and mushrooms: one material for every plant.
// COLOR rgb = tint, a = glow (0 for leaves and stems; only fruit, bulbs and hearts glow). UV = across/along the leaf. UV2.x = flutter, UV2.y = occlusion.

#include "res://shaders/world/foliage_wind.gdshaderinc"
#include "res://shaders/world/seen_range.gdshaderinc"

global uniform float night_amount;

uniform sampler2D leaf_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform float softness = 0.006;
uniform float translucency = 0.45;
uniform vec2 fade_out = vec2(100000.0, 100001.0); // small plants shrink away between these distances

varying vec3 tint;
varying vec2 plant_uv;
varying vec3 view_normal; // both faces are lit like the canopy surface, so NORMAL is not used

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float seed = fract(length(MODEL_MATRIX[1].xyz) * 37.0); // from the size, which stays the same while an island moves
	tint = OUTPUT_IS_SRGB ? COLOR.rgb : pow(COLOR.rgb, vec3(2.2));
	// Every plant drifts a little in brightness and hue.
	tint *= mix(vec3(0.84, 0.98, 1.1), vec3(1.16, 1.02, 0.88), seed) * mix(0.88, 1.12, fract(seed * 7.3));
	plant_uv = VERTEX.xz * 0.45 + VERTEX.y * 0.31;

	mat3 to_world = mat3(MODEL_MATRIX);
	view_normal = mat3(VIEW_MATRIX) * to_world * NORMAL;
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 move = plant_sway(root, max(world.y - root.y, 0.0), softness) + leaf_flutter(world, UV2.x);
	VERTEX += inverse(to_world) * move;
	VERTEX *= 1.0 - smoothstep(fade_out.x, fade_out.y, distance(CAMERA_POSITION_WORLD, root) + seed * 4.0);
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
#ifdef NEAR_CAMERA
	// Only on trees that the camera is in (see world.gd): leaves in front of it dissolve.
	float grain = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	if (smoothstep(3.4, 4.8, length(VERTEX)) <= grain) {
		discard;
	}
#endif
	float detail = texture(leaf_albedo, plant_uv).g;
	float rib = smoothstep(0.0, 0.16, abs(UV.x - 0.5));
	vec3 color = tint * mix(0.62, 1.22, detail) * mix(1.22, 1.0, rib) * mix(0.8, 1.12, UV.y);
	ALBEDO = color * mix(0.35, 1.0, UV2.y);
	NORMAL = normalize(view_normal);
	AO = UV2.y;
	AO_LIGHT_AFFECT = 0.3;
	ROUGHNESS = 0.68;
	SPECULAR = 0.25;
	BACKLIGHT = color * translucency * UV2.y * (1.0 - night_amount);
	// Lit from inside: brighter and paler in the middle, deeper in colour at the rim.
	float facing = clamp(dot(normalize(view_normal), VIEW), 0.0, 1.0);
	EMISSION = mix(tint * tint * 0.5, tint, facing * facing) * COLOR.a * mix(0.30, 1.35, night_amount);
}
