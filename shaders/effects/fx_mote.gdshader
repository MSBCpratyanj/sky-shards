shader_type spatial;
// Floating dust and pollen around the camera. Fades over its life, near the camera and far away.
render_mode unshaded, depth_draw_never, shadows_disabled, fog_disabled;
#include "res://shaders/effects/fx_common.gdshaderinc"

global uniform float night_amount;

varying float v_fade;

void vertex() {
	float life = INSTANCE_CUSTOM.y;
	float distance_to_eye = distance(MODEL_MATRIX[3].xyz, CAMERA_POSITION_WORLD);
	float twinkle = 0.7 + 0.3 * sin(TIME * 1.7 + float(INSTANCE_ID) * 2.4);
	v_fade = smoothstep(0.0, 0.2, life) * smoothstep(1.0, 0.75, life) * twinkle
			* smoothstep(0.8, 2.2, distance_to_eye) * smoothstep(14.0, 8.0, distance_to_eye)
			* mix(0.7, 0.25, night_amount);
	MODELVIEW_MATRIX = billboard(VIEW_MATRIX, INV_VIEW_MATRIX, MODEL_MATRIX, 0.0);
}

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	ALBEDO = COLOR.rgb * mix(1.0, 0.5, night_amount);
	ALPHA = v_fade * smoothstep(1.0, 0.25, r);
}
