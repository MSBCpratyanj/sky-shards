shader_type spatial;
// A flying bolt of light: white in the middle, coloured at the rim. COLOR = colour.
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_back, fog_disabled;

void fragment() {
	float facing = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	ALBEDO = mix(COLOR.rgb * 1.5, vec3(1.0), facing * facing * 0.55);
	ALPHA = 0.45 + 0.40 * facing;
}
