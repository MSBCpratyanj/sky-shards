shader_type spatial;
// Air bubbles: a bright rim, a small light, nothing in between. They burst at the surface.
render_mode unshaded, depth_draw_never, shadows_disabled, fog_disabled;
#include "res://shaders/effects/fx_common.gdshaderinc"

uniform float level = 1000.0;
uniform float brightness = 1.0;

varying float v_fade;

void vertex() {
	MODELVIEW_MATRIX = billboard(VIEW_MATRIX, INV_VIEW_MATRIX, MODEL_MATRIX, 0.0);
	float height = MODEL_MATRIX[3].y;
	v_fade = smoothstep(0.0, 0.06, INSTANCE_CUSTOM.y) * smoothstep(level - 0.02, level - 0.15, height);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float rim = smoothstep(0.55, 0.92, r) * smoothstep(1.0, 0.94, r);
	float light = smoothstep(0.26, 0.05, length(p - vec2(-0.38, -0.42)));
	ALBEDO = mix(vec3(0.45, 0.85, 0.90), vec3(1.0), light) * brightness;
	ALPHA = clamp(rim * 0.62 + light * 0.9 + 0.05 * step(r, 1.0), 0.0, 1.0) * v_fade * smoothstep(0.15, 0.5, -VERTEX.z);
}
