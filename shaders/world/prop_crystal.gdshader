shader_type spatial;
// Opaque faceted crystal with fake inner depth: the vein texture is sampled at two depths
// along the refracted view ray. COLOR = tint. UV.x across a facet, UV.y foot to tip.

global uniform float night_amount;

uniform sampler2D crystal_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform float glow = 1.0;
uniform float grain = 1.0; // smaller = larger veins, for crystals as high as a house

#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
// OpenGL has room for about 256 objects with values of their own. There the size decides, which also stays the same on
// an island that moves.
#define own_seed fract(length(MODEL_MATRIX[1].xyz) * 37.0)
#else
instance uniform float own_seed = -1.0; // for things on islands that move
#endif

varying vec3 local_pos;
varying vec3 local_eye;
varying vec3 local_normal;
varying float seed;

void vertex() {
	local_pos = VERTEX;
	local_normal = NORMAL;
	local_eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	seed = own_seed >= 0.0 ? own_seed : fract(length(MODEL_MATRIX[1].xyz) * 37.0); // the size stays the same while an island moves
}

vec2 flatten(vec3 p, vec3 n) {
	vec3 side = normalize(vec3(n.z, 0.001, -n.x) + 0.0001);
	return vec2(dot(p, side), p.y + dot(p.xz, n.xz) * 0.35);
}

void fragment() {
	vec3 n = normalize(local_normal);
	vec3 ray = refract(normalize(local_pos - local_eye), n, 0.68);
	vec3 tint = OUTPUT_IS_SRGB ? COLOR.rgb : pow(COLOR.rgb, vec3(2.2));

	float near_layer = texture(crystal_albedo, flatten(local_pos + ray * 0.10, n) * 0.75 * grain + seed).g;
	float far_layer = texture(crystal_albedo, flatten(local_pos + ray * 0.34, n).yx * 0.55 * grain - seed).g;
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fresnel = pow(1.0 - facing, 3.0);
	float edge = smoothstep(0.40, 0.49, abs(UV.x - 0.5)) + smoothstep(0.93, 1.0, UV.y) * 0.5;
	float core = far_layer * far_layer * facing; // brightest when looking straight in

	vec3 deep = tint * tint * 0.55 + tint * 0.12;
	vec3 body = mix(deep, tint, clamp(UV.y * 0.75 + near_layer * 0.45 - 0.15, 0.0, 1.0));
	ALBEDO = body * mix(0.6, 1.15, near_layer) + tint * edge * 0.25;
	ROUGHNESS = mix(0.10, 0.28, near_layer);
	METALLIC = 0.0;
	SPECULAR = 0.75;
	float pulse = 0.9 + 0.1 * sin(TIME * 1.3 + seed * 6.28);
	vec3 light = tint * (0.06 + core * 0.80 + UV.y * 0.12) + mix(tint, vec3(1.0), 0.30) * (fresnel * 0.35 + edge * 0.22);
	EMISSION = light * glow * pulse * mix(0.6, 1.7, night_amount);
	AO = mix(0.4, 1.0, smoothstep(0.0, 0.25, UV.y));
}
