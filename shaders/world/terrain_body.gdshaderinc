// Island ground and rock, shared by terrain.gdshader and terrain_high.gdshader. Vertex colour holds the splat weights:
// r dirt, g moss, b rock, a baked occlusion. Grass takes what is left.
// Grass, moss and dirt are projected from above; rock is triplanar.
// Layers and projections with no weight are never sampled. Sampling uses an explicit mip level:
// it is valid inside branches and much faster than textureGrad on integrated GPUs.

// All textures follow the island itself ("world_pos" is measured from its middle), so nothing
// slides over the ground when an island is pulled.

#include "res://shaders/world/terrain_common.gdshaderinc"

uniform vec3 stone_tint = vec3(1.0); // cliffs of an island whose rock has its own colour, see land.gd

group_uniforms textures;
uniform sampler2D grass_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D grass_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D grass_orm : filter_linear_mipmap, repeat_enable;
uniform sampler2D moss_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D moss_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D moss_orm : filter_linear_mipmap, repeat_enable;
uniform sampler2D dirt_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D dirt_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D dirt_orm : filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_orm : filter_linear_mipmap, repeat_enable;
group_uniforms;

// HIGH_DETAIL adds roughness/occlusion maps and turf bumps. Without it they come from the height
// channel (the textures are generated that way, so it looks nearly the same). A compile-time
// switch, because even an untaken branch costs 0.5 ms on integrated GPUs.

varying vec3 world_pos;
varying vec3 world_normal;
varying vec2 macro;
varying vec3 turf; // average grass colour, already tinted
varying vec3 moss_drift;

void vertex() {
	world_pos = VERTEX;
	world_normal = NORMAL;
	// Large-scale variation is smooth enough to compute per vertex.
	macro = macro_values(world_pos.xz);
	turf = grass_color(textureLod(grass_albedo, world_pos.xz * GROUND_TILES, 5.0).rgb, macro);
	moss_drift = macro_tint(MOSS_TINT, macro.yx);
}

// Two differently turned and scaled copies of a texture, switched by a noise mask, hide the
// tiling. Only the narrow blend zone pays for both.
const mat2 TURN = mat2(vec2(0.55, 0.61), vec2(-0.61, 0.55));

vec4 ground_albedo(sampler2D map, vec2 p, float lod, float pick) {
	if (pick < 0.01) {
		return textureLod(map, p, lod);
	}
	vec4 other = textureLod(map, TURN * p + 0.43, lod);
	return pick > 0.99 ? other : mix(textureLod(map, p, lod), other, pick);
}

// Offset to add to the world normal of a surface seen from above.
vec3 ground_bump(sampler2D map, vec2 p, float lod, float pick) {
	vec2 n = textureLod(map, pick < 0.5 ? p : TURN * p + 0.43, lod).xy * 2.0 - 1.0;
	n.y = -n.y;
	n = pick < 0.5 ? n : n * TURN * 1.22; // back to world axes
	return vec3(n.x, 0.0, n.y);
}

void fragment() {
	vec3 n = normalize(world_normal);
	float detail = textureLod(macro_noise, world_pos.xz * 0.19 + world_pos.y * 0.11, 0.0).r - 0.5;

	// Break up the smooth vertex weights with noise.
	float rock_w = clamp(COLOR.b + detail * 0.5 * step(0.02, COLOR.b), 0.0, 1.0);
	float dirt_w = clamp(COLOR.r + detail * 0.9 * step(0.02, COLOR.r), 0.0, 1.0) * (1.0 - rock_w);
	float moss_w = clamp(COLOR.g + detail * 1.1 * step(0.02, COLOR.g), 0.0, 1.0) * (1.0 - rock_w) * (1.0 - dirt_w);
	float grass_w = max(1.0 - rock_w - dirt_w - moss_w, 0.0);

	vec2 p = world_pos.xz * GROUND_TILES;
	float lod = texture_lod(dFdx(world_pos), dFdy(world_pos)); // for 1 tile per metre
	float ground_lod = lod - 1.25;
	float pick = smoothstep(0.44, 0.56, macro.y + detail * 0.35);

	vec4 grass = vec4(0.0);
	vec4 moss = vec4(0.0);
	vec4 dirt = vec4(0.0);
	vec4 rock = vec4(0.0);
	if (grass_w > 0.01) {
		// Real blades cover this layer, so the printed ones are kept faint.
		grass = ground_albedo(grass_albedo, p, ground_lod, pick);
		grass.rgb = turf * mix(0.80, 1.22, grass.a);
	}
	if (moss_w > 0.01) {
		moss = ground_albedo(moss_albedo, p * 1.2, ground_lod + 0.26, pick);
		moss.rgb *= moss_drift;
	}
	if (dirt_w > 0.01) {
		dirt = ground_albedo(dirt_albedo, p, ground_lod, pick);
		float grey = dot(dirt.rgb, vec3(0.35, 0.45, 0.2));
		dirt.rgb = mix(vec3(grey), dirt.rgb, 0.62) * vec3(1.0, 0.92, 1.06) * mix(0.72, 1.1, macro.x);
	}
	vec3 rock_bump = vec3(0.0);
#ifdef HIGH_DETAIL
	vec2 rock_ao_rough = vec2(0.0);
#endif
	if (rock_w > 0.01) {
		const float ROCK_TILES = 0.27;
		vec3 q = world_pos * ROCK_TILES;
		float rock_lod = lod - 1.89;
		vec3 side = pow(abs(n), vec3(5.0));
		side = max(side / (side.x + side.y + side.z) - 0.08, 0.0);
		side /= side.x + side.y + side.z;
		if (side.x > 0.0) {
			vec2 uv = vec2(q.z, -q.y);
			rock += textureLod(rock_albedo, uv, rock_lod) * side.x;
			vec2 b = textureLod(rock_normal, uv, rock_lod).xy * 2.0 - 1.0;
			rock_bump += vec3(0.0, b.y, b.x) * side.x;
#ifdef HIGH_DETAIL
			rock_ao_rough += textureLod(rock_orm, uv, rock_lod).rg * side.x;
#endif
		}
		if (side.y > 0.0) {
			rock += textureLod(rock_albedo, q.xz, rock_lod) * side.y;
			vec2 b = textureLod(rock_normal, q.xz, rock_lod).xy * 2.0 - 1.0;
			rock_bump += vec3(b.x, 0.0, -b.y) * side.y;
#ifdef HIGH_DETAIL
			rock_ao_rough += textureLod(rock_orm, q.xz, rock_lod).rg * side.y;
#endif
		}
		if (side.z > 0.0) {
			vec2 uv = vec2(q.x, -q.y);
			rock += textureLod(rock_albedo, uv, rock_lod) * side.z;
			vec2 b = textureLod(rock_normal, uv, rock_lod).xy * 2.0 - 1.0;
			rock_bump += vec3(b.x, b.y, 0.0) * side.z;
#ifdef HIGH_DETAIL
			rock_ao_rough += textureLod(rock_orm, uv, rock_lod).rg * side.z;
#endif
		}
		rock.rgb = rock_afar(rock.rgb, rock_albedo, q, side, rock_lod);
		// Sediment bands that wander with the noise.
		float band = sin(world_pos.y * 3.1 + macro.x * 7.0 + detail * 2.0) * 0.5 + 0.5;
		rock.rgb *= mix(vec3(0.86, 0.80, 1.02), vec3(1.42, 1.12, 1.16), smoothstep(0.25, 0.8, band)) * mix(0.95, 1.3, macro.y) * stone_tint;
	}

	// Height blend: the higher material wins, with a soft 0.22 band.
	vec4 weight = vec4(grass_w, moss_w, dirt_w, rock_w);
	vec4 level = weight + vec4(grass.a, moss.a, dirt.a, rock.a) * 0.5;
	level = mix(vec4(-1.0), level, step(vec4(0.01), weight));
	vec4 w = max(level - (max(max(level.x, level.y), max(level.z, level.w)) - 0.22), 0.0);
	w /= w.x + w.y + w.z + w.w;

	// With SSAO on, this shader also runs in the depth and normal pass. Normal and roughness use
	// the plain weights there, so the compiler can drop every albedo sample from that pass.
	vec3 bump = rock_bump * rock_w;
	float height = grass.a * w.x + moss.a * w.y + dirt.a * w.z + rock.a * w.w;
	vec2 ao_rough = vec2(mix(0.55, 1.0, smoothstep(0.1, 0.6, height)), 0.9);
	if (moss_w > 0.05) {
		bump += ground_bump(moss_normal, p * 1.2, ground_lod + 0.26, pick) * moss_w;
	}
	if (dirt_w > 0.05) {
		bump += ground_bump(dirt_normal, p, ground_lod, pick) * dirt_w * 0.8;
	}
#ifdef HIGH_DETAIL
	vec2 at = pick < 0.5 ? p : TURN * p + 0.43;
	ao_rough = rock_ao_rough * w.w;
	ao_rough += textureLod(grass_orm, at, ground_lod).rg * w.x;
	ao_rough += textureLod(moss_orm, pick < 0.5 ? p * 1.2 : TURN * p * 1.2 + 0.43, ground_lod + 0.26).rg * w.y;
	ao_rough += textureLod(dirt_orm, at, ground_lod).rg * w.z;
	bump += ground_bump(grass_normal, p, ground_lod, pick) * w.x * 0.25;
#endif

	vec3 albedo = grass.rgb * w.x + moss.rgb * w.y + dirt.rgb * w.z + rock.rgb * w.w;
	ALBEDO = albedo * mix(0.45, 1.0, COLOR.a);
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(n + bump, 0.0)).xyz);
	AO = ao_rough.x * COLOR.a;
	AO_LIGHT_AFFECT = 0.35;
	ROUGHNESS = ao_rough.y;
	SPECULAR = 0.3;
}
