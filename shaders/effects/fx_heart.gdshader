shader_type spatial;
// A small heart that faces the camera.
render_mode depth_draw_never, shadows_disabled, unshaded;
#include "res://shaders/effects/fx_common.gdshaderinc"

void vertex() {
	MODELVIEW_MATRIX = billboard(VIEW_MATRIX, INV_VIEW_MATRIX, MODEL_MATRIX, INSTANCE_CUSTOM.x);
}

void fragment() {
	vec2 p = (UV * 2.0 - 1.0) * vec2(1.15, -1.15) + vec2(0.0, 0.12);
	float side = abs(p.x);
	float shape = p.x * p.x + pow(p.y * 1.15 - sqrt(side) * 0.62, 2.0);
	float edge = fwidth(shape) + 0.02;
	vec3 color = mix(COLOR.rgb * 0.8, COLOR.rgb * 1.25 + 0.08, smoothstep(-0.6, 0.7, p.y - p.x * 0.3));
	ALBEDO = OUTPUT_IS_SRGB ? color : pow(color, vec3(2.2));
	ALPHA = (1.0 - smoothstep(0.72 - edge, 0.72, shape)) * COLOR.a;
}
