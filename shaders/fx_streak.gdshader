shader_type spatial;
// Air that rushes past a mount: a thin line that fades at both ends. The particle turns it along its way.
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled, fog_disabled;

uniform vec4 color : source_color = vec4(0.85, 0.95, 1.0, 1.0);

void fragment() {
	float side = 1.0 - abs(UV.x * 2.0 - 1.0);
	float along = smoothstep(0.0, 0.35, UV.y) * smoothstep(1.0, 0.45, UV.y);
	ALBEDO = color.rgb * 1.25;
	ALPHA = clamp(side * side * along * COLOR.a * 0.75, 0.0, 1.0);
}
