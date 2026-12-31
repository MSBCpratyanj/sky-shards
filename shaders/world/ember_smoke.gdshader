shader_type spatial;
// The smoke above a crater: soft clouds that rise, grow and thin out, lit from below by the lava. VERTEX is the middle of a
// cloud, UV the corner (-1..1), UV2 size and seed.
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

global uniform float night_amount;

uniform sampler2D macro_noise : filter_linear_mipmap, repeat_enable;
uniform float high = 88.0; // metres until a cloud has gone
uniform vec3 glow : source_color = vec3(1.0, 0.34, 0.08);

varying float seed;
varying float part;

void vertex() {
	seed = UV2.y;
	float up = mod(VERTEX.y + TIME * 2.0, high);
	part = up / high;
	vec3 at = vec3(VERTEX.x, up, VERTEX.z) * vec3(1.0 + part * 0.6, 1.0, 1.0 + part * 0.6);
	at.x += part * part * 26.0 + sin(up * 0.09 + seed * 6.0) * 2.0; // the wind takes it along
	vec3 middle = (VIEW_MATRIX * MODEL_MATRIX * vec4(at, 1.0)).xyz;
	middle.xy += UV * UV2.x * mix(0.55, 1.9, sqrt(part));
	POSITION = PROJECTION_MATRIX * vec4(middle, 1.0);
	VERTEX = (inverse(VIEW_MATRIX * MODEL_MATRIX) * vec4(middle, 1.0)).xyz;
}

void fragment() {
	float away = length(UV);
	float a = texture(macro_noise, UV * 0.16 + vec2(seed, seed * 3.0 + TIME * 0.012)).r;
	float b = texture(macro_noise, UV * 0.42 + vec2(seed * 5.0 - TIME * 0.02, TIME * 0.03)).r;
	float thick = smoothstep(1.0, 0.25, away + (a - 0.5) * 0.9) * smoothstep(0.18, 0.70, a * 0.6 + b * 0.5);
	float lit = clamp(0.5 - UV.y * 0.35 + (b - 0.5) * 1.4, 0.0, 1.0);
	vec3 day = mix(vec3(0.10, 0.085, 0.10), vec3(0.42, 0.37, 0.40), lit);
	vec3 color = mix(day, day * vec3(0.10, 0.11, 0.17), night_amount);
	float below = exp(-part * 7.0) * (0.35 + 0.65 * clamp(0.5 + UV.y * 0.6, 0.0, 1.0));
	color += glow * below * mix(0.7, 1.1, night_amount) * (0.4 + b);
	ALBEDO = color;
	ALPHA = thick * 0.86 * smoothstep(0.0, 0.06, part) * smoothstep(1.0, 0.45, part) * smoothstep(3.0, 12.0, -VERTEX.z);
}
