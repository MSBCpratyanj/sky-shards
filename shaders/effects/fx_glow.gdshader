shader_type spatial;
// Bright spark: a small white-hot centre in a coloured round glow.
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
#include "res://shaders/effects/fx_common.gdshaderinc"

uniform float core = 1.0; // 0 = only the glow, for large ones: there the centre would be a white disc

void vertex() {
	MODELVIEW_MATRIX = billboard(VIEW_MATRIX, INV_VIEW_MATRIX, MODEL_MATRIX, 0.0);
}

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float halo = pow(max(1.0 - r, 0.0), 2.5);
	float centre = smoothstep(0.32, 0.08, r) * core;
	ALBEDO = COLOR.rgb * (halo * 1.3) + mix(COLOR.rgb, vec3(1.0), 0.7) * centre * 1.6;
	ALPHA = COLOR.a * clamp(halo + centre, 0.0, 1.0);
}
