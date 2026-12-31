shader_type spatial;
// A large bubble: a bright rim in the colours of oil on water, a light on it, nearly nothing in the middle. It wobbles.
render_mode blend_mix, unshaded, depth_draw_never, shadows_disabled, cull_back, fog_disabled;

uniform float shake = 0.0; // more when somebody struggles in it

varying vec3 v_out;

void vertex() {
	vec3 n = NORMAL;
	float w = sin(n.x * 3.0 + TIME * 3.1) + sin(n.y * 4.0 - TIME * 2.6) + sin(n.z * 3.5 + TIME * 3.7);
	VERTEX += n * w * (0.018 + 0.05 * shake);
	v_out = n;
}

void fragment() {
	float face = clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
	float rim = pow(1.0 - face, 2.6);
	vec3 oil = 0.5 + 0.5 * cos(6.2832 * (vec3(0.0, 0.33, 0.67) + face * 1.7 + v_out.y * 0.4 + TIME * 0.05));
	vec3 light_way = normalize((VIEW_MATRIX * vec4(0.4, 0.8, 0.3, 0.0)).xyz);
	float spot = smoothstep(0.965, 0.99, dot(normalize(NORMAL), normalize(light_way + VIEW)));
	ALBEDO = mix(mix(vec3(0.45, 0.93, 0.95), oil, 0.45), vec3(1.0), spot);
	ALPHA = clamp(rim * 0.85 + spot * 0.9 + 0.09, 0.0, 1.0);
}
