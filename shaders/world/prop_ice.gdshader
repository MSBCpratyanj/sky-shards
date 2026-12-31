shader_type spatial;
// Ice cliffs, spires and frozen falls: blue inside, pale at the edges, with veins that lie deeper than the surface, and
// snow on what looks up. COLOR.rgb = shade, COLOR.a = how much it shines by itself (rime crystals).

#include "res://shaders/world/terrain_common.gdshaderinc"
#include "res://shaders/world/seen_range.gdshaderinc"

global uniform float night_amount;

uniform sampler2D ice_albedo : source_color, filter_linear_mipmap, repeat_enable; // a = height, high in the cracks
uniform sampler2D ice_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D snow_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 deep : source_color = vec3(0.07, 0.36, 0.62);
uniform vec3 pale : source_color = vec3(0.66, 0.90, 0.99);
uniform float tiles = 0.16;
uniform float snow = 0.55; // how much of it lies on top

varying vec3 local_pos;
varying vec3 local_normal;
varying vec3 local_eye;

void vertex() {
	float size = length(MODEL_MATRIX[0].xyz);
	local_pos = VERTEX * size;
	local_normal = NORMAL;
	local_eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz * size;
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
	vec3 n = normalize(local_normal);
	vec3 p = local_pos * tiles;
	vec3 inside = p + refract(normalize(local_pos - local_eye), n, 0.75) * 0.9 * tiles;
	vec3 w = pow(abs(n), vec3(4.0));
	w = max(w / (w.x + w.y + w.z) - 0.08, 0.0);
	w /= w.x + w.y + w.z;
	float lod = texture_lod(dFdx(p), dFdy(p));
	vec4 skin = vec4(0.0);
	float vein = 0.0;
	vec3 bump = vec3(0.0);
	if (w.x > 0.0) {
		vec2 uv = vec2(-p.y, p.z);
		skin += textureLod(ice_albedo, uv, lod) * w.x;
		vein += textureLod(ice_albedo, vec2(-inside.y, inside.z) * 1.7 + 0.3, lod + 0.8).a * w.x;
		vec2 t = textureLod(ice_normal, uv, lod).xy * 2.0 - 1.0;
		bump += vec3(0.0, t.x, t.y) * w.x;
	}
	if (w.y > 0.0) {
		skin += textureLod(ice_albedo, p.xz, lod) * w.y;
		vein += textureLod(ice_albedo, inside.xz * 1.7 + 0.3, lod + 0.8).a * w.y;
		vec2 t = textureLod(ice_normal, p.xz, lod).xy * 2.0 - 1.0;
		bump += vec3(t.x, 0.0, -t.y) * w.y;
	}
	if (w.z > 0.0) {
		vec2 uv = vec2(-p.y, p.x);
		skin += textureLod(ice_albedo, uv, lod) * w.z;
		vein += textureLod(ice_albedo, vec2(-inside.y, inside.x) * 1.7 + 0.3, lod + 0.8).a * w.z;
		vec2 t = textureLod(ice_normal, uv, lod).xy * 2.0 - 1.0;
		bump += vec3(t.y, t.x, 0.0) * w.z;
	}
	mat3 to_world = mat3(MODEL_MATRIX);
	float up = normalize(to_world * n).y;
	float facing = clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
	float rim = pow(1.0 - facing, 2.5);
	float drift = textureLod(macro_noise, p.xz * 0.8 + p.y * 0.6, 0.0).r;
	float light = clamp(0.10 + skin.a * 0.60 + (vein - 0.4) * 0.45 + (drift - 0.5) * 0.45 + rim * 0.55 + (COLOR.r - 1.0) * 1.5, 0.0, 1.0);
	vec3 color = mix(deep, pale, light) * COLOR.rgb;
	float lies = smoothstep(0.45, 0.80, up + (drift - 0.5) * 0.7 + (snow - 0.5)) * step(0.01, snow);
	vec4 white = textureLod(snow_albedo, p.xz * 2.2, lod + 1.1);
	lies = smoothstep(0.35, 0.6, lies + (white.a - 0.5) * 0.3);
	color = mix(color, white.rgb * vec3(0.95, 0.98, 1.02), lies);
	ALBEDO = color;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(to_world * normalize(n + bump * 0.55 * (1.0 - lies))), 0.0)).xyz);
	ROUGHNESS = mix(0.18 + 0.25 * skin.a, 0.85, lies);
	SPECULAR = mix(0.6, 0.3, lies);
	// Light goes into ice and comes out blue.
	EMISSION = mix(deep, pale, light * 0.6) * (1.0 - lies) * (mix(0.10, 0.05, night_amount) + COLOR.a * mix(0.25, 0.9, night_amount) * (0.5 + vein));
}
