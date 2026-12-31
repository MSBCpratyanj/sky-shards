shader_type spatial;
// Dark cable on the ground. INSTANCE_CUSTOM: where the piece starts, how long it is, whether energy flows.
render_mode shadows_disabled;
global uniform float night_amount;

varying float v_along;
varying flat float v_flow;

void vertex() {
	v_along = INSTANCE_CUSTOM.x + UV.y * INSTANCE_CUSTOM.y;
	v_flow = INSTANCE_CUSTOM.z;
}

void fragment() {
	float rib = 0.75 + 0.25 * sin(v_along * 55.0);
	float seam = smoothstep(0.05, 0.02, abs(fract(v_along / 1.35) - 0.5) * 1.35); // a bronze clip now and then
	ALBEDO = mix(vec3(0.028, 0.040, 0.050) * rib, vec3(0.30, 0.13, 0.035), seam);
	METALLIC = seam * 0.6;
	ROUGHNESS = 0.55;
	float wave = fract((v_along - TIME * 0.9) / 4.5);
	float pulse = smoothstep(0.80, 0.96, wave) * smoothstep(1.0, 0.97, wave);
	EMISSION = vec3(0.01, 0.50, 0.55) * v_flow * (0.05 + pulse * mix(0.55, 0.8, night_amount)) * (1.0 - seam);
	if (OUTPUT_IS_SRGB) { // the fallback renderer lights in sRGB
		ALBEDO = pow(ALBEDO, vec3(1.0 / 2.2));
		EMISSION = pow(EMISSION, vec3(1.0 / 2.2)) * 0.7;
	}
}
