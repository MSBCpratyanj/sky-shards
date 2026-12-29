shader_type spatial;
// The light above the Skyheart: soft at its edges, fading towards the sky.
render_mode blend_add, unshaded, cull_back, shadows_disabled, fog_disabled;

uniform vec3 color : source_color = vec3(0.45, 1.0, 0.92);
uniform float strength = 0.55;

void fragment() {
	float middle = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float drift = 0.88 + 0.12 * sin(UV.y * 40.0 + TIME * 1.6);
	ALBEDO = color;
	ALPHA = pow(middle, 2.4) * smoothstep(0.0, 0.75, UV.y) * strength * drift;
}
