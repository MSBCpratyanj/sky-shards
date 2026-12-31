shader_type spatial;
// Fireflies: blinking lights that only exist at night (collapsed to nothing by day).
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
#include "res://shaders/effects/fx_common.gdshaderinc"

global uniform float night_amount;

varying float v_fade;

void vertex() {
	float life = INSTANCE_CUSTOM.y;
	float id = float(INSTANCE_ID);
	float blink = smoothstep(-0.2, 0.7, sin(TIME * (1.1 + fract(id * 0.37) * 1.4) + id * 1.9));
	float distance_to_eye = distance(MODEL_MATRIX[3].xyz, CAMERA_POSITION_WORLD);
	v_fade = smoothstep(0.0, 0.15, life) * smoothstep(1.0, 0.8, life) * (0.12 + 0.88 * blink)
			* smoothstep(0.7, 1.8, distance_to_eye) * smoothstep(0.35, 0.8, night_amount);
	MODELVIEW_MATRIX = billboard(VIEW_MATRIX, INV_VIEW_MATRIX, MODEL_MATRIX, 0.0);
	VERTEX *= step(0.001, v_fade);
}

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float halo = pow(max(1.0 - r, 0.0), 2.4) * 0.8;
	float centre = smoothstep(0.17, 0.06, r);
	ALBEDO = COLOR.rgb * halo * 0.9 + mix(COLOR.rgb, vec3(1.0), 0.5) * centre * 2.2;
	ALPHA = v_fade * clamp(halo + centre, 0.0, 1.0);
}
