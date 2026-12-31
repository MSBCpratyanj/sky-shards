shader_type spatial;
// Glass of the machines: tanks and windows. Clear in the middle, brighter towards the rim.
render_mode depth_draw_never, shadows_disabled;
global uniform float night_amount;

void vertex() {
	UV.x -= floor((UV.x + 32.0) / 64.0) * 64.0;
}

void fragment() {
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 2.2);
	float slope = fract((UV.x + UV.y * 0.7) * 1.3);
	float streak = smoothstep(0.40, 0.48, slope) * smoothstep(0.66, 0.58, slope);
	ALBEDO = vec3(0.32, 0.62, 0.68);
	EMISSION = vec3(0.35, 0.75, 0.80) * (streak * 0.05 + rim * 0.06) * mix(1.0, 0.6, night_amount);
	ALPHA = clamp(0.05 + rim * 0.45 + streak * 0.06 + COLOR.a * 0.35, 0.0, 0.8);
	ROUGHNESS = 0.12;
	SPECULAR = 0.35;
}
