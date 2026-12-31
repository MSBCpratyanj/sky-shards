shader_type spatial;
render_mode diffuse_lambert_wrap;
// Firm living things of the outer sky: great mushrooms, corals, shells (scripts/biomes/growth.gd). They do not sway.
// COLOR rgb = tint, a = how much it shines by itself, mostly at night. UV2.x = 1 smooth skin, 0 fibres that run
// upwards, UV2.y = how much light gets there.

#include "res://shaders/world/seen_range.gdshaderinc"

global uniform float night_amount;

uniform sampler2D macro_noise : filter_linear_mipmap, repeat_enable;
uniform sampler2D detail_map : source_color, filter_linear_mipmap, repeat_enable; // only light and dark count
uniform float detail_tiles = 0.35; // per metre
uniform float detail_amount = 0.5;
uniform float detail_middle = 0.5; // what the picture is on average
uniform float softness = 0.45; // light that goes through
uniform float gloss = 0.25;

varying vec3 tint;
varying vec3 place;
varying vec3 side;
varying float shine;

void vertex() {
	float size = length(MODEL_MATRIX[1].xyz);
	float seed = fract(size * 37.0); // from the size, which stays the same while an island moves
	tint = OUTPUT_IS_SRGB ? COLOR.rgb : pow(COLOR.rgb, vec3(2.2));
	tint *= mix(vec3(0.86, 0.98, 1.12), vec3(1.14, 1.02, 0.88), seed) * mix(0.90, 1.12, fract(seed * 7.3));
	place = VERTEX * size + seed * 3.7;
	side = NORMAL;
	shine = COLOR.a * (0.88 + 0.12 * sin(TIME * 0.8 + seed * 40.0 + VERTEX.y * 0.4));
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
	vec3 n = normalize(side);
	float flat_ = smoothstep(0.45, 0.75, abs(n.y));
	float turn = smoothstep(0.40, 0.60, abs(n.x) / (abs(n.x) + abs(n.z) + 0.001));
	vec2 tiles = detail_tiles * mix(vec2(2.6, 0.30), vec2(1.0), step(0.5, UV2.x));
	vec2 at = (flat_ > 0.5 ? place.xz : mix(place.xy, place.zy, step(0.5, turn))) * tiles;
	float detail = texture(detail_map, at).g;
	if (flat_ < 0.5 && turn > 0.0 && turn < 1.0) { // where two sides meet they melt into each other
		detail = mix(detail, texture(detail_map, (turn < 0.5 ? place.zy : place.xy) * tiles).g, 0.5 - abs(turn - 0.5));
	}
	detail -= detail_middle;
	float broad = textureLod(macro_noise, at * 0.31, 0.0).r - 0.5;
	vec3 color = tint * (1.0 + detail * detail_amount * 2.0 + broad * 0.55);
	color = mix(color, color * vec3(1.10, 0.92, 1.12), smoothstep(0.0, 0.3, broad));
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = pow(1.0 - facing, 3.0);
	ALBEDO = color * mix(0.30, 1.0, UV2.y);
	AO = UV2.y;
	AO_LIGHT_AFFECT = 0.35;
	ROUGHNESS = mix(0.80, 0.28, gloss);
	SPECULAR = mix(0.2, 0.6, gloss);
	BACKLIGHT = color * softness * UV2.y * (1.0 - night_amount);
	// Lit from inside, and a soft edge like velvet.
	EMISSION = mix(tint * tint * 0.6, tint, 0.35 + 0.65 * facing) * shine * mix(0.34, 1.5, night_amount) * (1.0 + detail)
			+ color * rim * 0.16 * mix(1.0, 0.10, night_amount) * UV2.y;
}
