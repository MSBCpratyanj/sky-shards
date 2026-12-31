// Ground of the large islands (scripts/world/land.gd). What lies where comes from two pictures of the whole island:
//   splat_map  r earth, g moss, b rock, a gravel      extra_map  rg direction of the ground, b mud (or heat), a shade
// Grass takes what is left. Only layers that are there are sampled. HIGH_DETAIL adds bumps for turf and gravel.
#include "res://shaders/world/terrain_common.gdshaderinc"

uniform sampler2D splat_map : filter_linear_mipmap, repeat_disable;
uniform sampler2D extra_map : filter_linear_mipmap, repeat_disable;
uniform float map_size = 353.0;
uniform vec3 rock_tint : source_color = vec3(0.86, 0.82, 0.88);
uniform vec3 earth_tint : source_color = vec3(1.22, 1.0, 0.76);
uniform vec3 gravel_tint = vec3(1.35, 1.27, 1.22);
uniform float gravel_moss = 0.0; // 1 = the stones on the roads look like the moss layer, not like the rock
uniform float heat = 0.0; // above 0, extra_map.b says how hot the ground is: it glows in its cracks, see tools/world/ember.py

uniform sampler2D grass_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D grass_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D moss_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D dirt_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D dirt_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_normal : hint_normal, filter_linear_mipmap, repeat_enable;

varying vec3 at; // on the island
varying vec2 macro;
varying vec3 turf;
#ifdef DEEP
varying vec3 lean; // direction of the ground
varying vec4 tint; // r inside a cave, g damp, a light of the sky
#endif

void vertex() {
	at = VERTEX;
	macro = macro_values(at.xz);
	turf = grass_color(textureLod(grass_albedo, at.xz * GROUND_TILES, 5.0).rgb, macro);
#ifdef DEEP
	lean = NORMAL;
	tint = COLOR;
#else
	NORMAL = vec3(0.0, 1.0, 0.0);
#endif
}

const mat2 TURN = mat2(vec2(0.55, 0.61), vec2(-0.61, 0.55));

vec4 layer(sampler2D map, vec2 p, float lod, float pick) {
	if (pick < 0.01) {
		return textureLod(map, p, lod);
	}
	vec4 other = textureLod(map, TURN * p + 0.43, lod);
	return pick > 0.99 ? other : mix(textureLod(map, p, lod), other, pick);
}

vec3 bump(sampler2D map, vec2 p, float lod) {
	vec2 n = textureLod(map, p, lod).xy * 2.0 - 1.0;
	return vec3(n.x, 0.0, -n.y);
}

void fragment() {
	vec2 uv = (at.xz + map_size * 0.5) / map_size;
	vec4 splat = texture(splat_map, uv);
	vec4 extra = texture(extra_map, uv);
	vec3 n;
	n.xz = extra.rg * 2.0 - 1.0;
	n.y = sqrt(max(1.0 - dot(n.xz, n.xz), 0.02));
#ifdef DEEP
	float cave = smoothstep(0.3, 0.7, tint.r);
	n = normalize(mix(n, lean, cave));
	float even = smoothstep(0.70, 0.88, n.y);
	splat = mix(splat, vec4(0.25 * even, tint.g * even * 0.75, 1.0 - even * 0.95, 0.55 * even * (1.0 - tint.g)), cave);
	extra.b *= 1.0 - cave;
	extra.a = mix(extra.a, 1.0, cave);
#endif

	extra.a = mix(extra.a, max(extra.a, 0.92), smoothstep(0.65, 0.35, n.y)); // the shade of hollows means nothing on a wall

	float detail = textureLod(macro_noise, at.xz * 0.19 + at.y * 0.11, 0.0).r - 0.5;
	float fine = textureLod(macro_noise, at.xz * 0.83 + 0.3, 0.0).r - 0.5;
	float rock_w = clamp(splat.b + (detail * 0.7 + fine * 0.3) * step(0.02, splat.b) * step(splat.b, 0.98), 0.0, 1.0);
	float gravel_w = clamp(splat.a + (detail + fine * 0.6) * step(0.02, splat.a), 0.0, 1.0) * (1.0 - rock_w);
	float dirt_w = clamp(splat.r + (detail * 0.9 + fine * 0.5) * step(0.02, splat.r), 0.0, 1.0) * (1.0 - rock_w) * (1.0 - gravel_w);
	float mud_w = heat > 0.0 ? 0.0 : extra.b * (1.0 - rock_w);
	float moss_w = clamp(splat.g + detail * 1.2 * step(0.02, splat.g), 0.0, 1.0) * (1.0 - rock_w) * (1.0 - dirt_w) * (1.0 - gravel_w);
	float grass_w = max(1.0 - rock_w - dirt_w - moss_w - gravel_w, 0.0);

	vec2 p = at.xz * GROUND_TILES;
	float lod = texture_lod(dFdx(at), dFdy(at));
	float ground_lod = lod - 1.25;
	float pick = smoothstep(0.44, 0.56, macro.y + detail * 0.35);

	vec4 grass = vec4(0.0);
	vec4 moss = vec4(0.0);
	vec4 dirt = vec4(0.0);
	vec4 gravel = vec4(0.0);
	vec4 rock = vec4(0.0);
	vec3 bend = vec3(0.0);
	if (grass_w > 0.01) {
		grass = layer(grass_albedo, p, ground_lod, pick);
		grass.rgb = turf * mix(0.80, 1.22, grass.a);
	}
	if (moss_w > 0.01) {
		moss = layer(moss_albedo, p * 1.2, ground_lod + 0.26, pick);
		moss.rgb = mix(moss.rgb * vec3(0.80, 0.86, 1.05), turf * 0.8, 0.55) * mix(0.7, 1.2, moss.a);
	}
	if (dirt_w > 0.01 || gravel_w > 0.01) {
		vec2 q = pick < 0.5 ? p : TURN * p + 0.43;
		vec4 earth = textureLod(dirt_albedo, q, ground_lod);
		float grey = dot(earth.rgb, vec3(0.35, 0.45, 0.2));
		dirt = vec4(mix(vec3(grey), earth.rgb, 0.30) * earth_tint * mix(1.15, 1.6, macro.x), earth.a);
		if (gravel_w > 0.01) {
			vec4 stones = gravel_moss > 0.5 ? textureLod(moss_albedo, q * 1.5, ground_lod + 0.6) : textureLod(rock_albedo, q * 1.9, ground_lod + 0.9);
			gravel = vec4(mix(vec3(dot(stones.rgb, vec3(0.33))), stones.rgb, 0.35) * gravel_tint, stones.a);
		}
		bend += bump(dirt_normal, q, ground_lod) * max(dirt_w, gravel_w) * 0.8;
	}
	if (rock_w > 0.01) {
		const float ROCK_TILES = 0.27;
		vec3 q = at * ROCK_TILES;
		float rock_lod = lod - 1.89;
		vec3 side = pow(abs(n), vec3(5.0));
		side = max(side / (side.x + side.y + side.z) - 0.10, 0.0);
		side /= side.x + side.y + side.z;
		if (side.x > 0.0) {
			vec2 u = vec2(q.z, -q.y);
			rock += textureLod(rock_albedo, u, rock_lod) * side.x;
			vec2 b = textureLod(rock_normal, u, rock_lod).xy * 2.0 - 1.0;
			bend += vec3(0.0, b.y, b.x) * side.x * rock_w;
		}
		if (side.y > 0.0) {
			rock += textureLod(rock_albedo, q.xz, rock_lod) * side.y;
			vec2 b = textureLod(rock_normal, q.xz, rock_lod).xy * 2.0 - 1.0;
			bend += vec3(b.x, 0.0, -b.y) * side.y * rock_w;
		}
		if (side.z > 0.0) {
			vec2 u = vec2(q.x, -q.y);
			rock += textureLod(rock_albedo, u, rock_lod) * side.z;
			vec2 b = textureLod(rock_normal, u, rock_lod).xy * 2.0 - 1.0;
			bend += vec3(b.x, b.y, 0.0) * side.z * rock_w;
		}
		rock.rgb = rock_afar(rock.rgb, rock_albedo, q, side, rock_lod);
		float band = sin(at.y * 1.9 + macro.x * 7.0 + detail * 2.0) * 0.5 + 0.5;
		rock.rgb = mix(vec3(dot(rock.rgb, vec3(0.3, 0.5, 0.2))), rock.rgb, 0.42);
		rock.rgb *= rock_tint * mix(vec3(1.05, 1.0, 1.05), vec3(1.55, 1.36, 1.24), smoothstep(0.2, 0.8, band)) * mix(0.9, 1.2, macro.y);
	}

	// The higher material wins, with a soft band.
	vec4 weight = vec4(grass_w, max(moss_w, gravel_w), dirt_w, rock_w);
	vec4 second = moss_w > gravel_w ? moss : gravel;
	vec4 level = weight + vec4(grass.a, second.a, dirt.a, rock.a) * 0.45;
	level = mix(vec4(-1.0), level, step(vec4(0.01), weight));
	vec4 w = max(level - (max(max(level.x, level.y), max(level.z, level.w)) - 0.25), 0.0);
	w /= w.x + w.y + w.z + w.w;
	vec3 color = grass.rgb * w.x + second.rgb * w.y + dirt.rgb * w.z + rock.rgb * w.w;
	float high = grass.a * w.x + second.a * w.y + dirt.a * w.z + rock.a * w.w;
	color = mix(color, color * vec3(0.42, 0.38, 0.36), mud_w * 0.8);
#ifdef HIGH_DETAIL
	bend += bump(grass_normal, p, ground_lod) * grass_w * 0.25;
#endif

	if (heat > 0.0 && extra.b > 0.01) {
		float open_ = smoothstep(0.42, 0.08, high) * w.y * step(gravel_w, moss_w) + smoothstep(0.30, 0.05, high) * w.w * 0.7;
		open_ = mix(open_, 0.10, smoothstep(2.0, 5.0, ground_lod)); // from afar one sees the glow of all cracks together
		float breath = 0.72 + 0.28 * sin(TIME * 0.7 + macro.x * 19.0 + detail * 5.0);
		vec3 ember = mix(vec3(0.85, 0.06, 0.005), vec3(1.6, 0.50, 0.07), clamp(open_ * extra.b * 1.3 - 0.25, 0.0, 1.0));
		EMISSION = heat * breath * (ember * open_ * smoothstep(0.05, 0.6, extra.b) * 1.7 + color * vec3(1.5, 0.36, 0.06) * extra.b * extra.b * 1.1);
	}

	ALBEDO = color * mix(0.42, 1.0, extra.a);
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(n + bend, 0.0)).xyz);
	AO = mix(0.55, 1.0, smoothstep(0.1, 0.6, high)) * extra.a;
	AO_LIGHT_AFFECT = 0.35;
#ifdef DEEP
	AO *= mix(1.0, mix(0.35, 1.0, tint.a * tint.a), cave);
	AO_LIGHT_AFFECT = 0.35 * (1.0 - cave);
#endif
	ROUGHNESS = mix(0.92, 0.35, mud_w);
	SPECULAR = 0.3;
}
