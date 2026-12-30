shader_type spatial;
// Spray at the falls: soft clouds that turn to the camera. VERTEX is the middle, UV the corner (-1..1), UV2 size and seed.
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled, diffuse_lambert_wrap, specular_disabled;

uniform sampler2D macro_noise : filter_linear_mipmap, repeat_enable;

varying float seed;

void vertex() {
	seed = UV2.y;
	vec3 middle = (VIEW_MATRIX * MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float breath = 1.0 + 0.12 * sin(TIME * 1.1 + seed * 40.0);
	middle.xy += UV * UV2.x * breath;
	POSITION = PROJECTION_MATRIX * vec4(middle, 1.0);
	VERTEX = (inverse(VIEW_MATRIX * MODEL_MATRIX) * vec4(middle, 1.0)).xyz;
}

void fragment() {
	float away = length(UV);
	float a = texture(macro_noise, UV * 0.13 + vec2(seed, seed * 3.0 + TIME * 0.05)).r;
	float b = texture(macro_noise, UV * 0.31 + vec2(seed * 5.0 - TIME * 0.03, TIME * 0.09)).r;
	float thick = smoothstep(1.0, 0.15, away + (a - 0.5) * 0.7) * smoothstep(0.25, 0.75, a * 0.6 + b * 0.5);
	ALBEDO = vec3(0.93, 0.97, 1.0);
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ALPHA = thick * 0.42 * smoothstep(0.6, 2.5, -VERTEX.z);
}
