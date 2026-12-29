shader_type spatial;
// First pass of the hologram: only fills the depth buffer, so its inner faces stay hidden.
render_mode unshaded, depth_draw_always, shadows_disabled, fog_disabled;

void fragment() {
	ALBEDO = vec3(0.0);
	ALPHA = 0.0;
}
