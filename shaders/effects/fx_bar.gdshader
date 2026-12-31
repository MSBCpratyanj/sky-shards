shader_type spatial;
// The health of a hostile creature, facing the camera.
render_mode unshaded, shadows_disabled, depth_draw_never;
#include "res://shaders/effects/fx_common.gdshaderinc"

uniform float value = 1.0;

void vertex() {
	MODELVIEW_MATRIX = billboard(VIEW_MATRIX, INV_VIEW_MATRIX, MODEL_MATRIX, 0.0);
}

void fragment() {
	vec2 edge = min(UV, 1.0 - UV) * vec2(9.0, 1.0);
	vec3 color = UV.x < value ? vec3(1.0, 0.27, 0.42) : vec3(0.10, 0.08, 0.17);
	color = min(edge.x, edge.y) < 0.16 ? vec3(0.03, 0.03, 0.07) : color;
	ALBEDO = OUTPUT_IS_SRGB ? color : pow(color, vec3(2.2));
	ALPHA = 0.92;
}
