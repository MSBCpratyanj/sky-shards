shader_type spatial;
// Selection: the back faces of the target's own mesh, pushed outwards by a constant number
// of pixels. Drawn twice (a clear line and a wide faint one) for a soft edge.
render_mode unshaded, cull_front, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://shaders/world/foliage_wind.gdshaderinc"

uniform float softness = 0.0; // above 0 the target is a plant that sways (see foliage.gdshader)
uniform vec4 color : source_color = vec4(1.0, 0.92, 0.66, 1.0);
uniform float width = 0.0045; // fraction of the distance
uniform float opacity = 0.9;

void vertex() {
	vec3 at = VERTEX;
	if (softness > 0.0) {
		vec3 root = MODEL_MATRIX[3].xyz;
		vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		at += inverse(mat3(MODEL_MATRIX)) * plant_sway(root, max(world.y - root.y, 0.0), softness);
	}
	vec4 view = MODELVIEW_MATRIX * vec4(at, 1.0);
	vec3 direction = normalize(MODELVIEW_NORMAL_MATRIX * NORMAL);
	view.xyz += direction * width * clamp(-view.z, 1.5, 20.0);
	POSITION = PROJECTION_MATRIX * view;
}

void fragment() {
	float pulse = 0.78 + 0.22 * sin(TIME * 4.5);
	ALBEDO = color.rgb * (0.9 + 0.35 * pulse);
	ALPHA = opacity * pulse;
}
