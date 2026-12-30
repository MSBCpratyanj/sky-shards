shader_type spatial;
// Air that rushes past a mount: a thin line that fades at both ends. The particle turns it along its way.
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, cull_disabled, fog_disabled;

uniform vec4 color : source_color = vec4(0.85, 0.95, 1.0, 1.0);

void fragment() {
	float side = 1.0 - abs(UV.x * 2.0 - 1.0);
	float along = smoothstep(0.0, 0.35, UV.y) * smoothstep(1.0, 0.45, UV.y);
	ALBEDO = mix(color.rgb, vec3(1.0), 0.45) * 1.35;
	ALPHA = clamp(side * along * COLOR.a * 0.8, 0.0, 1.0);
}
