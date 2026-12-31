shader_type spatial;
// A mote of coloured light: the colour stays, only the very middle is brighter.
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
#include "res://shaders/effects/fx_common.gdshaderinc"

void vertex() {
	MODELVIEW_MATRIX = billboard(VIEW_MATRIX, INV_VIEW_MATRIX, MODEL_MATRIX, 0.0);
}

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float halo = pow(max(1.0 - r, 0.0), 2.0);
	float core = smoothstep(0.34, 0.10, r);
	ALBEDO = COLOR.rgb * (halo * 0.9 + core * 1.1) + vec3(core * 0.12);
	ALPHA = COLOR.a * clamp(halo * 0.8 + core, 0.0, 1.0);
}
