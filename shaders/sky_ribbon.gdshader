shader_type spatial;
// The way of a sky current: a ribbon that always faces the camera, with light running along it.
// NORMAL = direction of the current, UV.x = side (-1..1), UV.y = metres from the start.
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled, fog_disabled;

global uniform float night_amount;

uniform vec4 color : source_color = vec4(0.4, 1.0, 0.95, 1.0);
uniform float strength = 1.0;
uniform float width = 0.9;
uniform float total = 100.0;

varying float v_far;
varying float v_side;

void vertex() {
	vec3 at = VERTEX + vec3(sin(UV.y * 0.31 + TIME * 0.5), cos(UV.y * 0.23 + TIME * 0.4), sin(UV.y * 0.27)) * 0.35;
	vec3 eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	vec3 side = normalize(cross(NORMAL, eye - at) + vec3(1e-5));
	v_far = distance(eye, at);
	v_side = UV.x;
	VERTEX = at + side * UV.x * width * (1.0 + v_far * 0.012);
}

void fragment() {
	float d = abs(v_side);
	float soft = pow(1.0 - d, 2.0);
	float core = smoothstep(0.16, 0.02, abs(v_side + 0.35 * sin(UV.y * 0.5 - TIME * 2.2)));
	float run = pow(0.5 + 0.5 * sin(UV.y * 0.55 - TIME * 4.4), 6.0);
	float ends = smoothstep(0.0, 6.0, UV.y) * smoothstep(0.0, 6.0, total - UV.y);
	float near = smoothstep(1.5, 7.0, v_far);
	ALBEDO = mix(color.rgb, vec3(1.0), core * run * 0.6);
	ALPHA = clamp((soft * (0.10 + 0.22 * run) + core * soft * (0.18 + 0.5 * run)) * ends * near * strength * mix(0.75, 1.0, night_amount), 0.0, 1.0);
}
