shader_type sky;
// Default sky: one flat cloud layer, drawn only where the sky is visible.

#include "res://shaders/sky/sky.gdshaderinc"

void sky() {
	vec3 col = background(EYEDIR, !AT_CUBEMAP_PASS);
	if (AT_CUBEMAP_PASS) {
		col = mix(col, mix(cloud_shade, cloud_lit, 0.6), smoothstep(0.0, 0.3, EYEDIR.y) * coverage * 0.35);
	} else {
		vec4 c = clouds(EYEDIR, 0.5);
		col = col * (1.0 - c.a) + c.rgb;
	}
	COLOR = col;
}
