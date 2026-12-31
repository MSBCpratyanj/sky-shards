shader_type spatial;
// Rings on the water: two thin lines on a flat square that grows, see "ripple" in scripts/core/effects.gd.
render_mode depth_draw_never, shadows_disabled, specular_disabled, diffuse_lambert_wrap, cull_disabled;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p) + 0.010 * sin(atan(p.y, p.x) * 5.0);
	float line = smoothstep(0.10, 0.0, abs(r - 0.86)) + 0.55 * smoothstep(0.09, 0.0, abs(r - 0.55));
	ALBEDO = COLOR.rgb;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ALPHA = clamp(line, 0.0, 1.0) * COLOR.a;
}
