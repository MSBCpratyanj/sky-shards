shader_type spatial;
// Coloured light of the prism lamp: rays in the air, and a fan on the floor.
// See _rays() in scripts/outer/goods.gd. UV.x across a ray, UV.y outwards. COLOR = colour, alpha 0 = in the air.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

global uniform float night_amount;

void fragment() {
	vec3 color = OUTPUT_IS_SRGB ? COLOR.rgb : pow(COLOR.rgb, vec3(2.2));
	float across = 1.0 - abs(UV.x * 2.0 - 1.0);
	float body = smoothstep(0.0, 0.8, across) * smoothstep(1.0, 0.25, UV.y) * smoothstep(0.0, 0.06, UV.y);
	float shimmer = 0.88 + 0.12 * sin(TIME * 0.9 + UV.y * 5.0 + COLOR.r * 9.0 + COLOR.b * 5.0);
	ALBEDO = color;
	ALPHA = body * shimmer * night_amount * mix(0.13, 0.62, COLOR.a);
}
