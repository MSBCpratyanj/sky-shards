shader_type spatial;
// The light over a supply pod (scripts/sky/supply.gd), seen from very far away. Mixed and not added, or a bright sky would
// swallow it; by day it is a dense colour with a dark rim, at night its middle turns white.
render_mode blend_mix, unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled;

global uniform float night_amount;
uniform vec3 color : source_color = vec3(1.0, 0.6, 0.25);
uniform float strength = 1.0;
uniform float height = 210.0;

varying float up; // metres above the ground

void vertex() {
	up = UV2.x * height;
}

void fragment() {
	float middle = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float core = pow(middle, 9.0);
	float share = up / height;
	float ring = pow(0.5 + 0.5 * sin(up * 0.55 - TIME * 4.2), 14.0); // rings of light that climb
	vec3 deep = color * color * color * 0.9;
	vec3 lit = mix(color, vec3(1.0), mix(0.12, 0.5, night_amount) * core + ring * 0.22);
	ALBEDO = mix(mix(deep, color, night_amount), lit, smoothstep(0.15, 0.75, middle)) * mix(1.0, 1.5, night_amount * core);
	float soft = pow(middle, mix(0.8, 1.3, night_amount)) * mix(0.80, 0.62, night_amount) + core * 0.30 + ring * 0.20 * middle;
	ALPHA = clamp(soft, 0.0, 0.96) * smoothstep(1.0, 0.45, share) * smoothstep(0.0, 1.6, up) * strength;
}
