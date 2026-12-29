shader_type spatial;
// A glowing ball that flies: bright rim and soft core.
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;

uniform vec4 color : source_color = vec4(0.6, 0.9, 1.0, 1.0);
uniform float strength = 1.0;

void fragment() {
	float edge = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float ripple = 0.85 + 0.15 * sin(UV.y * 26.0 + TIME * 14.0);
	ALBEDO = mix(color.rgb * 1.7, vec3(1.0), pow(1.0 - edge, 4.0) * 0.8) * ripple;
	ALPHA = clamp((0.25 + pow(edge, 1.5) * 0.4 + pow(1.0 - edge, 3.0)) * strength, 0.0, 1.0);
}
