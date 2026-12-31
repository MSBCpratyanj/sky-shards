shader_type spatial;
// Soft contact shadow under the explorer, for renderers without decals.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform float strength = 0.5;

void fragment() {
	float falloff = smoothstep(1.0, 0.0, length(UV * 2.0 - 1.0));
	ALBEDO = vec3(0.02, 0.015, 0.06);
	ALPHA = falloff * falloff * strength;
}
