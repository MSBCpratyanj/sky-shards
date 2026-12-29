shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;
// Feathers, beaks, horns, claws and leather. COLOR.a = glow. UV2.x = 1 for feathers, which get
// a shaft and barbs from UV (across, along).

global uniform float night_amount;

varying vec3 tint;

void vertex() {
	tint = OUTPUT_IS_SRGB ? COLOR.rgb : pow(COLOR.rgb, vec3(2.2));
}

void fragment() {
	float feather = UV2.x;
	float side = abs(UV.x - 0.5) * 2.0;
	float barbs = 0.90 + 0.10 * sin((UV.y * 9.0 - side * 1.6) * 16.0);
	float shaft = 1.0 - smoothstep(0.02, 0.09, side);
	vec3 color = tint * mix(1.0, barbs * mix(1.0, 0.78, smoothstep(0.55, 1.0, side)) * (1.0 + 0.22 * shaft), feather);
	ALBEDO = color * 0.92;
	ROUGHNESS = mix(0.48, 0.82, feather);
	SPECULAR = 0.35;
	BACKLIGHT = color * 0.28 * feather;
	EMISSION = tint * COLOR.a * mix(0.10, 1.4, night_amount);
}
