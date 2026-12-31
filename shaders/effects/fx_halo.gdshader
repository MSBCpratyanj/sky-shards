shader_type spatial;
// Soft round light behind something small that wants to be found. Always turned to the camera.
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
#include "res://shaders/effects/fx_common.gdshaderinc"

uniform vec4 color : source_color = vec4(1.0, 0.85, 0.5, 1.0);
global uniform float night_amount;

void vertex() {
	MODELVIEW_MATRIX = billboard(VIEW_MATRIX, INV_VIEW_MATRIX, MODEL_MATRIX, 0.0);
}

void fragment() {
	vec2 at = UV * 2.0 - 1.0;
	float r = length(at);
	float turn = atan(at.y, at.x);
	float rays = 0.75 + 0.25 * sin(turn * 5.0 + TIME * 0.9) * sin(turn * 3.0 - TIME * 0.6);
	float halo = pow(max(1.0 - r, 0.0), 2.2) * rays;
	ALBEDO = color.rgb * 1.3;
	ALPHA = clamp(halo * mix(0.80, 0.55, night_amount) * color.a, 0.0, 1.0);
}
