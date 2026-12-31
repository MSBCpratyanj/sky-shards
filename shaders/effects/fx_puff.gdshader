shader_type spatial;
// Soft dust puff: round, broken up by noise, lit like a ball, and fading where it meets the ground.
render_mode depth_draw_never, shadows_disabled, specular_disabled, diffuse_lambert_wrap;
#include "res://shaders/effects/fx_common.gdshaderinc"

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;

varying float v_seed;

void vertex() {
	v_seed = fract(INSTANCE_CUSTOM.x * 7.31 + float(INSTANCE_ID) * 0.618);
	MODELVIEW_MATRIX = billboard(VIEW_MATRIX, INV_VIEW_MATRIX, MODEL_MATRIX, INSTANCE_CUSTOM.x);
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 h = fract(sin(vec4(dot(i, vec2(12.9898, 78.233)), dot(i + vec2(1.0, 0.0), vec2(12.9898, 78.233)),
			dot(i + vec2(0.0, 1.0), vec2(12.9898, 78.233)), dot(i + vec2(1.0, 1.0), vec2(12.9898, 78.233)))) * 43758.5453);
	return mix(mix(h.x, h.y, f.x), mix(h.z, h.w, f.x), f.y);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	vec2 q = p * 2.0 + v_seed * 40.0;
	float noise = value_noise(q) * 0.65 + value_noise(q * 2.3) * 0.35;
	float shape = smoothstep(1.0, 0.1, r + (noise - 0.5) * 0.55) * smoothstep(1.0, 0.75, r);

	float depth = textureLod(depth_tex, SCREEN_UV, 0.0).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec4 behind = INV_PROJECTION_MATRIX * vec4(vec3(SCREEN_UV, depth) * 2.0 - 1.0, 1.0);
#else
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
#endif
	float gap = VERTEX.z - behind.z / behind.w;

	ALBEDO = COLOR.rgb;
	NORMAL = normalize(vec3(p.x, -p.y, 1.1 - r * 0.6));
	BACKLIGHT = COLOR.rgb * 0.5; // light passes through, so the shaded side stays airy
	ROUGHNESS = 1.0;
	ALPHA = COLOR.a * shape * clamp(gap * 7.0, 0.0, 1.0) * smoothstep(0.3, 1.0, -VERTEX.z);
}
