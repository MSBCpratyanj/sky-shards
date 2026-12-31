shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
#define DEEP
#include "res://shaders/world/land.gdshaderinc"

// As the usual Lambert light. The sun is taken out where a cave sees no sky: further away than
// the shadows reach it would shine through the mountain.
void light() {
	float sun = LIGHT_IS_DIRECTIONAL ? mix(1.0, smoothstep(0.12, 0.45, tint.a), smoothstep(0.3, 0.7, tint.r)) : 1.0;
	DIFFUSE_LIGHT += clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION * LIGHT_COLOR / PI * sun;
}
