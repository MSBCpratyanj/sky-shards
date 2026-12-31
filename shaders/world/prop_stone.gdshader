shader_type spatial;
// Boulders, pebbles and the carved beacon: triplanar stone in object space (so moving pieces
// keep their texture), moss where the surface faces the sky, optional glowing rune bands.
// COLOR.rgb = shade, COLOR.a = rune band mask. UV = around/across the band.

#include "res://shaders/world/terrain_common.gdshaderinc"
#include "res://shaders/world/seen_range.gdshaderinc"

global uniform float night_amount;

uniform sampler2D stone_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D stone_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D stone_orm : filter_linear_mipmap, repeat_enable;
uniform sampler2D moss_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D grass_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 stone_tint : source_color = vec3(1.0);
uniform float brightness = 1.35;
uniform float tiles = 0.55;
uniform float living_color = 1.0; // how much of the texture's own colour is kept
uniform float moss_amount = 0.6;
uniform vec3 cover_tint = vec3(1.0); // for isles whose meadows are not green
uniform vec3 rune_color : source_color = vec3(0.25, 1.0, 0.92);

#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
// OpenGL has room for about 256 objects with values of their own. There the size decides, which also stays the same on
// an island that moves.
#define own_seed fract(length(MODEL_MATRIX[1].xyz) * 37.0)
#else
instance uniform float own_seed = -1.0; // for things on islands that move
#endif

varying vec3 local_pos;
varying vec3 local_normal;
varying float seed;

void vertex() {
	float size = length(MODEL_MATRIX[0].xyz);
	seed = own_seed >= 0.0 ? own_seed : fract(length(MODEL_MATRIX[1].xyz) * 37.0); // the size stays the same while an island moves
	local_pos = VERTEX * size;
	local_normal = NORMAL;
#ifdef SEEN_RANGE
	seen_part = seen_range(MAIN_CAM_INV_VIEW_MATRIX[3].xyz, MODEL_MATRIX[3].xyz);
	VERTEX *= step(0.001, min(seen_part.x, seen_part.y));
#endif
}

float segment(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	return length(pa - ba * clamp(dot(pa, ba) / max(dot(ba, ba), 0.0001), 0.0, 1.0));
}

vec2 lattice(float h) {
	float k = floor(fract(h) * 6.0);
	return vec2(mod(k, 2.0) - 0.5, floor(k * 0.5) * 0.5 - 0.5) * vec2(0.5, 0.62);
}

// Angular glyphs: a spine plus three strokes between random lattice points.
float rune(vec2 uv) {
	float cell = floor(uv.x);
	vec2 p = vec2(fract(uv.x) - 0.5, uv.y - 0.5);
	float h = fract(sin(cell * 91.7 + 3.1) * 4375.85);
	float d = segment(p, vec2(-0.25 + 0.5 * step(0.5, h), -0.31), vec2(-0.25 + 0.5 * step(0.5, h), 0.31));
	d = min(d, segment(p, lattice(h * 7.1), lattice(h * 13.7)));
	d = min(d, segment(p, lattice(h * 13.7), lattice(h * 23.3)));
	d = min(d, segment(p, lattice(h * 31.9), lattice(h * 41.3)));
	return smoothstep(0.075, 0.035, d) + 0.35 * exp(-d * 9.0);
}

void fragment() {
#ifdef SEEN_RANGE
	if (seen_hole(seen_part, FRAGCOORD.xy)) {
		discard;
	}
#endif
	vec3 n = normalize(local_normal);
	vec3 p = local_pos * tiles + seed * 3.7;
	vec3 w = pow(abs(n), vec3(5.0));
	w = max(w / (w.x + w.y + w.z) - 0.06, 0.0);
	w /= w.x + w.y + w.z;
	float lod = texture_lod(dFdx(p), dFdy(p));

	vec4 stone = vec4(0.0);
	vec3 bump = vec3(0.0);
	vec2 ao_rough = vec2(0.0);
	if (w.x > 0.0) {
		vec2 uv = vec2(p.z, -p.y);
		stone += textureLod(stone_albedo, uv, lod) * w.x;
		vec2 t = textureLod(stone_normal, uv, lod).xy * 2.0 - 1.0;
		bump += vec3(0.0, t.y, t.x) * w.x;
		ao_rough += textureLod(stone_orm, uv, lod).rg * w.x;
	}
	if (w.y > 0.0) {
		stone += textureLod(stone_albedo, p.xz, lod) * w.y;
		vec2 t = textureLod(stone_normal, p.xz, lod).xy * 2.0 - 1.0;
		bump += vec3(t.x, 0.0, -t.y) * w.y;
		ao_rough += textureLod(stone_orm, p.xz, lod).rg * w.y;
	}
	if (w.z > 0.0) {
		vec2 uv = vec2(p.x, -p.y);
		stone += textureLod(stone_albedo, uv, lod) * w.z;
		vec2 t = textureLod(stone_normal, uv, lod).xy * 2.0 - 1.0;
		bump += vec3(t.x, t.y, 0.0) * w.z;
		ao_rough += textureLod(stone_orm, uv, lod).rg * w.z;
	}

	mat3 to_world = mat3(MODEL_MATRIX);
	vec3 world_n = normalize(to_world * normalize(n + bump));
	float up = normalize(to_world * n).y;
	float drift = textureLod(macro_noise, p.xz * 0.3 + p.y * 0.2, 0.0).r;
	stone.rgb = mix(vec3(dot(stone.rgb, vec3(0.3, 0.5, 0.2))), stone.rgb, living_color);
	vec3 color = stone.rgb * stone_tint * COLOR.rgb * brightness * mix(0.8, 1.2, drift) * mix(0.92, 1.1, seed);

	// Moss settles on top, first in the low parts of the stone.
	float mossy = smoothstep(0.35, 0.95, up + (drift - 0.5) * 0.9 - stone.a * 0.25 + (moss_amount - 0.5)) * step(0.01, moss_amount);
	if (mossy > 0.01) {
		vec4 cover = mix(textureLod(moss_albedo, p.xz * 1.4, lod + 0.5),
			textureLod(grass_albedo, p.xz * 1.4, lod + 0.5) * 1.15, smoothstep(0.35, 0.6, fract(seed * 5.1 + drift * 0.6)));
		// The textures only give light and dark; the colour is the green of the meadow.
		cover.rgb = dot(cover.rgb, vec3(0.30, 0.50, 0.20)) * mix(vec3(0.62, 1.02, 0.42), vec3(0.74, 1.18, 0.40), drift) * cover_tint;
		float k = smoothstep(0.35, 0.65, mossy + (cover.a - stone.a) * 0.35);
		color = mix(color, cover.rgb, k);
		ao_rough = mix(ao_rough, vec2(0.7 + 0.3 * cover.a, 0.95), k);
	}

	EMISSION = vec3(0.0);
	if (COLOR.a > 0.01) {
		float glyph = rune(UV);
		float pulse = 0.8 + 0.2 * sin(TIME * 1.4 + UV.x * 0.8);
		float edge = smoothstep(0.0, 0.06, UV.y) * smoothstep(1.0, 0.94, UV.y);
		color = mix(color, color * 0.35, COLOR.a * edge);
		EMISSION = rune_color * (glyph * edge * pulse * mix(1.9, 3.2, night_amount) + 0.05) * COLOR.a;
	}

	ALBEDO = color;
	NORMAL = normalize((VIEW_MATRIX * vec4(world_n, 0.0)).xyz);
	AO = ao_rough.x;
	AO_LIGHT_AFFECT = 0.35;
	ROUGHNESS = ao_rough.y;
	SPECULAR = 0.35;
}
