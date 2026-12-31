shader_type spatial;
// Lightning and light beams, a ribbon with the bright line in the middle (UV.y).
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled;

uniform vec4 color : source_color = vec4(0.45, 0.95, 1.0, 1.0);
uniform float strength = 1.0;

void fragment() {
	float d = abs(UV.y * 2.0 - 1.0);
	float halo = pow(1.0 - d, 2.0);
	float core = smoothstep(0.25, 0.05, d);
	ALBEDO = mix(color.rgb * 1.6, vec3(1.0), core);
	ALPHA = clamp((halo * 0.6 + core) * strength, 0.0, 1.0);
}
