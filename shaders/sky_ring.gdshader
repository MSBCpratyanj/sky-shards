shader_type spatial;
// Rings of the sky currents. COLOR.a: 1 = light, 0 = carved stone. INSTANCE_CUSTOM: x = brightness, y = turn.
render_mode specular_disabled;

global uniform float night_amount;

uniform vec4 color : source_color = vec4(0.4, 1.0, 0.95, 1.0);

varying vec4 v_state;

void vertex() {
	v_state = INSTANCE_CUSTOM;
}

void fragment() {
	float light = COLOR.a;
	vec3 stone = OUTPUT_IS_SRGB ? COLOR.rgb : pow(COLOR.rgb, vec3(2.2));
	float pulse = 0.85 + 0.15 * sin(TIME * 2.0 + UV.x * 12.0);
	vec3 glow = mix(color.rgb, vec3(1.0), 0.06) * v_state.x * pulse;
	ALBEDO = mix(stone, color.rgb * 0.5, light);
	ROUGHNESS = 0.8;
	EMISSION = glow * light * mix(0.8, 1.7, night_amount) + color.rgb * 0.05 * (1.0 - light);
}
