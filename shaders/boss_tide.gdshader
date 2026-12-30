shader_type spatial;
// Water in the fight with Tidecrown. A wall of water that crosses the court (along its own x, UV.x is metres from its
// middle, UV.y goes from its back over the crest down to its foot) and leaves a gap; or, with `round`, a column.
render_mode cull_disabled, shadows_disabled, depth_draw_opaque, diffuse_burley;

uniform vec4 deep : source_color = vec4(0.02, 0.22, 0.30, 1.0);
uniform vec4 clear : source_color = vec4(0.10, 0.62, 0.66, 1.0);
uniform vec4 foam : source_color = vec4(0.88, 0.99, 0.97, 1.0);
uniform float gap_at = 0.0;
uniform float gap_half = 2.0;
uniform float half_wide = 20.0;
uniform float rise = 1.0; // 0 = flat
uniform bool round = false;

varying float v_edge;
varying float v_up;
varying vec2 v_at;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	v_at = UV;
	v_up = VERTEX.y;
	v_edge = 1.0;
	if (round) {
		float lumps = noise(vec2(UV.x * 7.0, UV.y * 5.0 - TIME * 7.0));
		VERTEX.xz *= 0.82 + 0.4 * lumps;
		VERTEX.y *= rise * (0.9 + 0.25 * lumps);
	} else {
		float gap = abs(UV.x - gap_at) - gap_half;
		v_edge = smoothstep(0.0, 1.5, gap) * smoothstep(half_wide, half_wide - 2.5, abs(UV.x));
		float lumps = noise(vec2(UV.x * 0.55, TIME * 1.3)) * 0.6 + noise(vec2(UV.x * 1.7, UV.y * 2.0 - TIME * 2.2)) * 0.4;
		float tall = v_edge * rise * (0.74 + 0.5 * lumps);
		VERTEX.y *= tall;
		VERTEX.z *= mix(0.5, 1.0, v_edge);
		v_up *= tall;
	}
}

void fragment() {
	if (v_edge < 0.03 || rise < 0.02) {
		discard;
	}
	vec2 way = round ? vec2(v_at.x * 9.0, v_at.y * 5.0 - TIME * 8.0) : vec2(v_at.x * 1.3, v_at.y * 5.0 + TIME * 2.6);
	float streaks = noise(way * vec2(1.6, 0.7)) * 0.6 + noise(way * vec2(4.1, 1.5)) * 0.4;
	float crest = round ? smoothstep(0.35, 1.0, v_at.y) : smoothstep(1.25, 2.25, v_up + streaks * 0.7);
	float foot = round ? smoothstep(0.22, 0.0, v_at.y) : smoothstep(0.55, 0.05, v_up) * smoothstep(0.75, 1.0, v_at.y);
	float edge = round ? 0.0 : 1.0 - smoothstep(0.15, 0.75, v_edge);
	float white = clamp(max(max(crest, foot), edge) * (0.45 + streaks * 0.9) + smoothstep(0.72, 0.86, streaks) * 0.6, 0.0, 1.0);
	float thin = clamp(1.0 - abs(dot(normalize(NORMAL), VIEW)), 0.0, 1.0);
	vec3 water = mix(deep.rgb, clear.rgb, clamp(0.25 + v_up * 0.28 + thin * 0.5 + streaks * 0.25, 0.0, 1.0));
	ALBEDO = mix(water, foam.rgb, white);
	ROUGHNESS = mix(0.12, 0.8, white);
	SPECULAR = 0.6;
	EMISSION = mix(clear.rgb * 0.16 * (0.4 + thin), foam.rgb * 0.10, white);
}
