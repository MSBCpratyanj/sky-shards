shader_type spatial;
// Curtains of light far away in a clear night. UV.x runs along the curtain, UV.y from foot to top.
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled, fog_disabled;

uniform float strength = 0.0;
uniform vec4 low : source_color = vec4(0.25, 1.0, 0.75, 1.0);
uniform vec4 high : source_color = vec4(0.75, 0.35, 1.0, 1.0);

float wave(float x, float t) {
	return sin(x * 9.0 + t * 0.21) * 0.5 + sin(x * 23.0 - t * 0.33) * 0.3 + sin(x * 51.0 + t * 0.47) * 0.2;
}

void vertex() {
	float w = wave(UV.x, TIME);
	VERTEX += NORMAL * w * 26.0 * (0.4 + UV.y);
	VERTEX.y += sin(UV.x * 13.0 + TIME * 0.13) * 9.0;
}

void fragment() {
	float rays = 0.5 + 0.5 * wave(UV.x * 6.0 + UV2.x, TIME * 1.6);
	float fine = 0.5 + 0.5 * sin(UV.x * 420.0 + wave(UV.x * 3.0, TIME) * 9.0);
	float foot = smoothstep(0.0, 0.10, UV.y);
	float fall = pow(1.0 - UV.y, 1.7);
	float ends = smoothstep(0.0, 0.18, UV.x) * smoothstep(1.0, 0.82, UV.x);
	float light = foot * fall * ends * (0.30 + 0.70 * rays) * (0.75 + 0.25 * fine);
	ALBEDO = mix(low.rgb, high.rgb, smoothstep(0.05, 0.75, UV.y)) * 1.1;
	ALPHA = clamp(light * strength, 0.0, 1.0);
}
