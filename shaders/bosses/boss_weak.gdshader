shader_type spatial;
// The sign of an open weak point: a soft light and four hooks that turn around it and close in. Seen a little through the body.
render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled, cull_disabled;
#include "res://shaders/effects/fx_common.gdshaderinc"

uniform vec4 color : source_color = vec4(0.5, 0.96, 1.0, 1.0);
uniform float left = 1.0; // goes to 0 in the last second

void vertex() {
	MODELVIEW_MATRIX = billboard(VIEW_MATRIX, INV_VIEW_MATRIX, MODEL_MATRIX, 0.0);
}

void fragment() {
	vec2 at = UV * 2.0 - 1.0;
	float r = length(at);
	float beat = 0.5 + 0.5 * sin(TIME * 9.0);
	float halo = pow(max(1.0 - r, 0.0), 3.0) * (0.35 + 0.25 * beat);
	float turn = atan(at.y, at.x) + TIME * 0.9;
	float ring = 0.66 + 0.05 * beat;
	float hook = smoothstep(0.045, 0.02, abs(r - ring)) * smoothstep(0.50, 0.56, abs(sin(turn * 2.0)));
	vec2 p = mat2(vec2(cos(TIME * 0.9), -sin(TIME * 0.9)), vec2(sin(TIME * 0.9), cos(TIME * 0.9))) * at;
	vec2 q = abs(p);
	float tip = max(q.x, q.y);
	float side = min(q.x, q.y);
	float arrow = smoothstep(0.012, 0.0, side - (tip - 0.44 - 0.04 * beat) * 0.55) * step(0.44 + 0.04 * beat, tip) * step(tip, 0.58);
	ALBEDO = mix(color.rgb, vec3(1.0), 0.25 + 0.5 * (hook + arrow)) * 1.3;
	ALPHA = clamp((halo + hook * 0.9 + arrow) * (0.35 + 0.65 * left), 0.0, 1.0) * step(r, 1.0);
}
