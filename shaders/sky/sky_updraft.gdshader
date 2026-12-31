shader_type spatial;
// A column of rising air, or with speed 0 the light above an island event. UV.x around, UV.y metres
// from the foot, UV2.x = 0 at the foot and 1 at the top.
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled, fog_disabled;

global uniform float night_amount;

uniform vec4 color : source_color = vec4(0.6, 1.0, 0.95, 1.0);
uniform float strength = 1.0;
uniform float speed = 6.0;

varying float v_far;

void vertex() {
	v_far = distance((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, CAMERA_POSITION_WORLD);
}

void fragment() {
	float edge = abs(dot(normalize(NORMAL), VIEW));
	float turn = UV.x * TAU;
	float streak;
	if (speed > 0.0) {
		float y = UV.y - TIME * speed;
		streak = pow(0.5 + 0.5 * sin(turn * 5.0 + y * 0.45), 8.0) * (0.5 + 0.5 * sin(y * 1.1 + turn * 2.0));
		streak += pow(0.5 + 0.5 * sin(turn * 8.0 - y * 0.32 + 1.7), 12.0) * (0.5 + 0.5 * sin(y * 0.8 - turn * 3.0));
		streak *= smoothstep(0.0, 0.5, edge);
	} else {
		streak = pow(edge, 2.0) * (0.75 + 0.25 * sin(TIME * 1.6 - UV.y * 0.4));
	}
	float ends = (speed > 0.0 ? smoothstep(0.0, 0.18, UV2.x) : smoothstep(0.8, 3.5, UV.y)) * pow(1.0 - UV2.x, speed > 0.0 ? 0.6 : 1.5);
	ALBEDO = color.rgb;
	ALPHA = clamp(streak * ends * strength * smoothstep(1.0, 5.0, v_far) * mix(0.8, 1.0, night_amount), 0.0, 1.0);
}
