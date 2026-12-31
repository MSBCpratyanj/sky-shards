shader_type spatial;
// Selection: a faint pulsing fresnel sheen over the front of the target.
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://shaders/world/foliage_wind.gdshaderinc"

uniform float softness = 0.0; // above 0 the target is a plant that sways (see foliage.gdshader)
uniform vec4 color : source_color = vec4(1.0, 0.92, 0.66, 1.0);

void vertex() {
	vec3 at = VERTEX;
	if (softness > 0.0) {
		vec3 root = MODEL_MATRIX[3].xyz;
		vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		at += inverse(mat3(MODEL_MATRIX)) * plant_sway(root, max(world.y - root.y, 0.0), softness);
	}
	vec4 view = MODELVIEW_MATRIX * vec4(at, 1.0);
	view.xyz *= 1.0 - 0.012 / max(-view.z, 0.5); // a centimetre towards the camera
	POSITION = PROJECTION_MATRIX * view;
}

void fragment() {
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 2.0);
	ALBEDO = color.rgb;
	ALPHA = (0.015 + rim * 0.16) * (0.7 + 0.3 * sin(TIME * 4.5));
}
