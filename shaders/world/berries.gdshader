shader_type spatial;
// Berries that swell where they hang. UV2 and UV = the middle of each berry, COLOR.a = glow.
#include "res://shaders/world/foliage_wind.gdshaderinc"

global uniform float night_amount;
#ifdef GROWING
instance uniform float ripe = 1.0;
#else
const float ripe = 1.0; // most are, and OpenGL has room for about 256 objects with values of their own
#endif

varying vec3 tint;

void vertex() {
	vec3 middle = vec3(UV2.x, UV.x, UV2.y);
	VERTEX = mix(middle, VERTEX, ripe);
	tint = OUTPUT_IS_SRGB ? COLOR.rgb : pow(COLOR.rgb, vec3(2.2));
	tint = mix(tint * vec3(0.35, 0.8, 0.45), tint, smoothstep(0.5, 1.0, ripe));
	vec3 root = MODEL_MATRIX[3].xyz;
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX += inverse(mat3(MODEL_MATRIX)) * plant_sway(root, max(at.y - root.y, 0.0), 0.006);
}

void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = tint;
	ROUGHNESS = 0.22;
	SPECULAR = 0.6;
	EMISSION = mix(tint * tint * 0.4, tint, facing) * COLOR.a * mix(0.30, 1.5, night_amount) * ripe;
}
