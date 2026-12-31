shader_type spatial;
// Small fish in the lakes. Each swims around the middle of its shoal; everything about its way comes from
// INSTANCE_CUSTOM: r place on the circle, g radius, b height, a speed. Only drawn while the camera is under water.
render_mode cull_disabled, diffuse_lambert_wrap, specular_schlick_ggx;

global uniform float night_amount;
global uniform vec3 player_position;

vec3 place(vec4 own, float time) {
	float turn = own.r * TAU + time * own.a;
	float wide = own.g * (1.0 + 0.16 * sin(time * 0.37 + own.r * 19.0));
	return vec3(cos(turn) * wide, own.b + 0.22 * sin(time * 0.6 + own.r * 31.0), sin(turn) * wide);
}

void vertex() {
	vec3 middle = MODEL_MATRIX[3].xyz;
	vec3 here = middle + place(INSTANCE_CUSTOM, TIME);
	vec3 way = normalize(middle + place(INSTANCE_CUSTOM, TIME + 0.12) - here);
	vec3 away = here - player_position - vec3(0.0, 0.9, 0.0);
	here += normalize(away + 0.001) * smoothstep(2.6, 0.4, length(away)) * 1.7; // it keeps out of the way
	here.y = min(here.y, middle.y + 0.9);
	vec3 right = normalize(cross(way, vec3(0.0, 1.0, 0.0)));
	vec3 up = cross(right, way);
	float size = length(MODEL_MATRIX[1].xyz);
	float along = VERTEX.z; // the head is at -Z
	vec3 v = VERTEX;
	v.x += sin(TIME * 11.0 * (0.7 + abs(INSTANCE_CUSTOM.a)) + INSTANCE_CUSTOM.r * 40.0 - along * 5.0) * 0.11 * smoothstep(-0.35, 0.6, along);
	vec3 world = here + (right * v.x + up * v.y - way * v.z) * size;
	vec3 n = right * NORMAL.x + up * NORMAL.y - way * NORMAL.z;
	VERTEX = world;
	NORMAL = n;
	MODELVIEW_MATRIX = VIEW_MATRIX;
	MODELVIEW_NORMAL_MATRIX = mat3(VIEW_MATRIX);
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.32;
	SPECULAR = 0.7;
	METALLIC = 0.0;
	EMISSION = COLOR.rgb * COLOR.a * mix(0.10, 0.9, night_amount);
}
