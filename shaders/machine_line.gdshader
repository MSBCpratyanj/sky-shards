shader_type spatial;
// The bright connections that are shown while building.
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;
uniform float fade = 0.0;

void fragment() {
	ALBEDO = vec3(0.17, 1.0, 0.89);
	ALPHA = 0.55 * fade;
}
