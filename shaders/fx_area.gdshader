shader_type spatial;
// A circle on the ground: a warning that fills up (fill 0..1), or a wave that runs outwards (wave 0..1).
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled;

uniform vec4 color : source_color = vec4(1.0, 0.4, 0.3, 1.0);
uniform float fill = 0.0;
uniform float wave = 0.0;
uniform float strength = 1.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float line = smoothstep(0.045, 0.0, abs(r - 0.95)) * (0.7 + 0.3 * sin(a * 24.0 + TIME * 3.0));
	float inside = smoothstep(fill, fill - 0.10, r) * step(0.001, fill) * (0.20 + 0.35 * r);
	float ring = wave > 0.0 ? smoothstep(0.22, 0.0, abs(r - wave)) * (1.0 - wave) * 1.6 : 0.0;
	float all = (fill > 0.0 ? line : 0.0) + inside + ring;
	ALBEDO = color.rgb * 1.4;
	ALPHA = clamp(all * strength, 0.0, 1.0) * step(r, 1.0);
}
