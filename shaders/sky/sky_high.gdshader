shader_type sky;
render_mode use_half_res_pass;
// High and ultra: clouds with depth, marched at half resolution. Forward+ only.

#include "res://shaders/sky/sky.gdshaderinc"

void sky() {
	if (AT_HALF_RES_PASS) {
		float dither = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
		vec4 c = clouds(EYEDIR, dither);
		COLOR = c.rgb;
		ALPHA = c.a;
	} else if (AT_CUBEMAP_PASS) {
		vec3 col = background(EYEDIR, false);
		COLOR = mix(col, mix(cloud_shade, cloud_lit, 0.6), smoothstep(0.0, 0.3, EYEDIR.y) * coverage * 0.35);
	} else {
		vec4 c = HALF_RES_COLOR;
		COLOR = background(EYEDIR, true) * (1.0 - c.a) + c.rgb;
	}
}
