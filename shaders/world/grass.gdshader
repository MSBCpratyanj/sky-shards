shader_type spatial;
render_mode cull_disabled, world_vertex_coords, diffuse_lambert_wrap, specular_disabled;
// Instanced grass. Instances only carry xz, turn and size: height, density and moss come from
// `ground_map` (r height, g density, b moss), so every chunk can share one MultiMesh.
// Colour is taken from the ground texture under the root.

#include "res://shaders/world/terrain_common.gdshaderinc"
#include "res://shaders/world/foliage_wind.gdshaderinc"

global uniform vec3 player_position;
global uniform float night_amount;

uniform sampler2D ground_map : filter_linear, repeat_disable;
uniform sampler2D cover_map : hint_default_white, filter_linear, repeat_disable; // black under buildings
uniform float map_size = 56.0;
uniform mat4 to_island = mat4(1.0); // from the world to the island the map belongs to
uniform float grown = 1.0;
uniform float tallness = 1.0; // of all blades, see land.gd
uniform vec4 pressed[6]; // creatures: place and reach
uniform int pressed_count = 0;
uniform sampler2D grass_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D moss_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform vec2 fade_in = vec2(-2.0, -1.0);  // appears between these distances
uniform vec2 fade_out = vec2(20.0, 28.0); // sinks away between these distances

varying vec3 blade_color;
varying vec3 view_normal; // the same on both faces

void vertex() {
	vec2 root = MODEL_MATRIX[3].xz;
	vec2 home = (to_island * vec4(MODEL_MATRIX[3].xyz, 1.0)).xz; // the root on its island
	float along = UV.y;
	float random = fract(sin(dot(root, vec2(12.9898, 78.233))) * 43758.5453);
	float dist = distance(CAMERA_POSITION_WORLD.xz, root);
	vec4 ground = textureLod(ground_map, home / map_size + 0.5, 0.0);
	ground.g *= textureLod(cover_map, home / map_size + 0.5, 0.0).r;
	float size = smoothstep(random * 0.75, random * 0.75 + 0.25, ground.g) * smoothstep(random * 0.6, random * 0.6 + 0.4, grown);
	size *= smoothstep(fade_in.x, fade_in.y, dist + random * 1.5) * (1.0 - smoothstep(fade_out.x, fade_out.y, dist + random * 3.0));

	if (size < 0.02) {
		VERTEX = vec3(root.x, -1000.0, root.y); // bare ground or out of range: no area, no cost
	} else {
		float random2 = fract(random * 57.31);
		float surface = textureLod(ground_map, (to_island * vec4(VERTEX, 1.0)).xz / map_size + 0.5, 0.0).r - to_island[3].y;
		vec2 macro = macro_values(home);
		float tall = (VERTEX.y - MODEL_MATRIX[3].y) * size * mix(0.55, 1.35, smoothstep(0.25, 0.75, macro.x)) * mix(1.0, 0.65, ground.b) * tallness;
		vec3 at = vec3(mix(root.x, VERTEX.x, size), surface - 0.03 + tall, mix(root.y, VERTEX.z, size));

		// Rolling gusts, plus a small tremble.
		float wave = dot(root, wind.xy) * 0.55 - TIME * 1.9;
		float gust = 0.35 + 0.45 * sin(wave + macro.y * 5.0) + 0.2 * sin(wave * 2.3 + random * 4.0);
		vec2 lean = wind.xy * wind.z * gust * 0.42 + (random2 - 0.5) * 0.12;
		lean += vec2(sin(TIME * 4.1 + random * 30.0), cos(TIME * 3.7 + random * 21.0)) * 0.035;

		// The explorer parts the grass.
		vec2 away = at.xz - player_position.xz;
		float near = (1.0 - smoothstep(0.25, 0.95, length(away))) * (1.0 - smoothstep(0.4, 1.4, abs(surface - player_position.y)));
		lean = mix(lean, normalize(away + 0.0001) * 1.1, near);
		for (int i = 0; i < pressed_count; i++) {
			vec2 off = at.xz - pressed[i].xz;
			float push = (1.0 - smoothstep(0.35, 1.0, length(off) / pressed[i].w)) * step(abs(surface - pressed[i].y), 0.8);
			lean = mix(lean, normalize(off + 0.0001) * 1.2, push);
			near = max(near, push);
		}
		at.xz += lean * tall * along;
		at.y -= tall * (dot(lean, lean) * 0.35 + near * 0.35) * along;
		VERTEX = at;

		float mossy = smoothstep(0.25, 0.7, ground.b + (random - 0.5) * 0.3);
		vec3 base = mossy < 0.5 ? grass_color(textureLod(grass_albedo, home * GROUND_TILES, 5.0).rgb, macro)
				: macro_tint(textureLod(moss_albedo, home * GROUND_TILES * 1.2, 4.0).rgb * MOSS_TINT, macro.yx);
		vec3 tip = base * mix(vec3(1.5, 1.7, 1.5), vec3(2.3, 2.0, 1.25), random2);
		blade_color = mix(base * 0.72, tip, along * along * 0.75 + along * 0.25);
	}
	NORMAL = normalize(vec3(NORMAL.x * 0.35, 1.0, NORMAL.z * 0.35));
	view_normal = mat3(VIEW_MATRIX) * NORMAL;
}
void fragment() {
	NORMAL = normalize(view_normal);
	ALBEDO = blade_color;
	AO = mix(0.55, 1.0, UV.y);
	AO_LIGHT_AFFECT = 0.4;
	ROUGHNESS = 0.8;
	BACKLIGHT = blade_color * 0.4 * UV.y * (1.0 - night_amount);
}
