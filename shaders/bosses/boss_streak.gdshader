shader_type spatial;
// A streak of dust, frost or sparks that flies through the court: a soft spindle, thin at both ends. The mesh is two
// crossed strips along +y; UV.y runs from its foot to its tip.
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never;

uniform vec4 color : source_color = vec4(1.0);
uniform float strength = 0.6;

void fragment() {
	float side = 1.0 - abs(UV.x * 2.0 - 1.0);
	float body = smoothstep(0.0, 0.75, UV.y) * smoothstep(1.0, 0.86, UV.y);
	ALBEDO = color.rgb;
	ALPHA = clamp(side * side * body * strength, 0.0, 1.0);
}
