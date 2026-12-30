shader_type spatial;
// Weed on the ground of the lakes, only drawn while the camera is under water. UV.y is the height along a leaf.
render_mode cull_disabled, diffuse_lambert_wrap, specular_schlick_ggx;

global uniform float night_amount;
global uniform vec3 player_position;

varying float glow;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float high = UV.y * UV.y;
	float size = length(MODEL_MATRIX[1].xyz);
	float phase = root.x * 0.7 + root.z * 0.9 + UV2.x * 4.0;
	vec2 sway = vec2(sin(TIME * 0.9 + phase - UV.y * 2.2), cos(TIME * 0.7 + phase * 1.3 - UV.y * 1.8)) * 0.17
			+ vec2(0.12, 0.07) * sin(TIME * 0.31 + root.x * 0.2);
	vec2 away = world.xz - player_position.xz;
	float near = smoothstep(1.5, 0.3, length(away)) * smoothstep(2.5, 1.0, abs(world.y - player_position.y - 0.9));
	world.xz += (sway * size + normalize(away + 0.001) * near * 0.7) * high;
	world.y -= dot(sway, sway) * high * size * 0.6;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(world, 1.0)).xyz;
	glow = COLOR.a * high;
}

void fragment() {
	float rib = smoothstep(0.10, 0.0, abs(UV.x - 0.5));
	vec3 color = COLOR.rgb * mix(0.45, 1.25, UV.y) * mix(1.0, 0.75, rib);
	ALBEDO = color;
	ROUGHNESS = 0.55;
	SPECULAR = 0.35;
	BACKLIGHT = color * 0.7;
	EMISSION = vec3(0.10, 0.75, 0.62) * smoothstep(0.75, 1.0, glow) * mix(0.10, 0.9, night_amount);
}
