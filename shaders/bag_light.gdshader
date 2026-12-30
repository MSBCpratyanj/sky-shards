shader_type spatial;
// The light above a bag that was left behind. It covers what is behind it, so that it is seen before a bright sky too.
render_mode blend_mix, unshaded, cull_back, shadows_disabled, fog_disabled, depth_draw_never;

uniform vec3 color : source_color = vec3(1.0, 0.44, 0.07);
uniform float strength = 0.72;

void fragment() {
	float middle = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float drift = 0.9 + 0.1 * sin(UV.y * 40.0 + TIME * 1.6);
	ALBEDO = mix(color, vec3(1.0, 0.86, 0.50), smoothstep(0.80, 1.0, middle) * 0.45);
	// Strong in the lower half, open towards the sky, and soft where it begins above the bag.
	ALPHA = pow(middle, 1.8) * smoothstep(0.0, 0.5, UV.y) * smoothstep(1.0, 0.975, UV.y) * strength * drift;
}
