shader_type spatial;
// Thin crystal window pane.
render_mode depth_draw_never, shadows_disabled, cull_disabled;
global uniform float night_amount;
uniform vec4 tint : source_color = vec4(0.45, 0.9, 0.95, 1.0);

void fragment() {
	float rim = pow(1.0 - abs(dot(normalize(NORMAL), VIEW)), 2.0);
	float streak = smoothstep(0.42, 0.5, fract((UV.x + UV.y * 0.6) * 0.8)) * smoothstep(0.66, 0.58, fract((UV.x + UV.y * 0.6) * 0.8));
	ALBEDO = tint.rgb * 0.5;
	EMISSION = tint.rgb * (0.05 + streak * 0.07) * mix(1.0, 1.6, night_amount);
	ALPHA = clamp(0.20 + rim * 0.5 + streak * 0.10, 0.0, 0.85);
	ROUGHNESS = 0.06;
	SPECULAR = 0.7;
}
