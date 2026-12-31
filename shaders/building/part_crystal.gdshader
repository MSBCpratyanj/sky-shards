shader_type spatial;
// Glowing cut crystal (and embers): deep colour in the middle, bright facets and rims.
global uniform float night_amount;
uniform vec4 tint : source_color = vec4(0.3, 0.95, 0.88, 1.0);
uniform float glow = 1.5;

void fragment() {
	float facing = clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
	vec3 hue = pow(tint.rgb, vec3(1.3));
	float pulse = 0.94 + 0.06 * sin(TIME * 1.4 + NODE_POSITION_WORLD.x * 3.0);
	vec3 inside = hue * (0.20 + 0.40 * COLOR.r + 0.55 * facing * facing);
	inside += mix(hue, vec3(1.0), 0.5) * pow(1.0 - facing, 3.0) * 0.45;
	ALBEDO = hue * 0.35;
	EMISSION = inside * glow * pulse * mix(0.75, 1.0, night_amount);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	EMISSION *= 1.5; // the fallback renderer shows emission darker
#endif
	ROUGHNESS = 0.14;
}
