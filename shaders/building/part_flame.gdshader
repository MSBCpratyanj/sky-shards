shader_type spatial;
// Campfire flame on a cone: licks upwards and thins out towards the tip and the sides.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec4 tint : source_color = vec4(1.0, 0.55, 0.16, 1.0);
uniform float foot = 0.0; // height at which it begins

varying float v_height;

float wave(vec2 p) {
	return sin(p.x * 6.0 + p.y * 5.0) * 0.5 + sin(p.x * 11.0 - p.y * 8.0 + 1.7) * 0.3 + sin(p.y * 17.0 + p.x * 3.0) * 0.2;
}

void vertex() {
	v_height = clamp((VERTEX.y - foot) / 0.9, 0.0, 1.0);
	float t = TIME * 5.0 + NODE_POSITION_WORLD.x * 7.0;
	VERTEX.xz += vec2(sin(t + VERTEX.y * 7.0), cos(t * 0.83 + VERTEX.y * 6.0)) * 0.09 * v_height;
}

void fragment() {
	float facing = abs(dot(normalize(NORMAL), VIEW));
	float lick = wave(vec2(UV.y * 6.2831, v_height * 1.4 - TIME * 2.6)) * 0.5 + 0.5;
	float body = smoothstep(0.1, 0.75, facing) * smoothstep(1.0, 0.25, v_height + lick * 0.45);
	ALBEDO = mix(tint.rgb * vec3(1.0, 0.45, 0.25), vec3(1.0, 0.86, 0.5), body * (1.0 - v_height)) * 1.5;
	ALPHA = body * 0.8;
}
