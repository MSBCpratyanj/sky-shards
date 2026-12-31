shader_type spatial;
// Fruit in the crown of a tree, like berries.gdshader but with one value for all that share the material: there are too
// many trees for a value of their own. UV2 and UV = the middle of each fruit, COLOR.a = glow.
#include "res://shaders/world/foliage_wind.gdshaderinc"

global uniform float night_amount;
uniform float ripe = 1.0;
uniform vec2 fade_out = vec2(33.0, 39.0); // it shrinks away between these distances

varying vec3 tint;

void vertex() {
	vec3 middle = vec3(UV2.x, UV.x, UV2.y);
	vec3 root = MODEL_MATRIX[3].xyz;
	VERTEX = mix(middle, VERTEX, ripe * (1.0 - smoothstep(fade_out.x, fade_out.y, distance(CAMERA_POSITION_WORLD, root))));
	tint = OUTPUT_IS_SRGB ? COLOR.rgb : pow(COLOR.rgb, vec3(2.2));
	tint = mix(tint * vec3(0.35, 0.8, 0.45), tint, smoothstep(0.5, 1.0, ripe));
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
