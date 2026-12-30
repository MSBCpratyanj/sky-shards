// Shared by terrain, stone and grass, so blades match the ground they grow from.
uniform sampler2D macro_noise : filter_linear_mipmap, repeat_enable;

uniform float withered = 0.0; // 0 = healthy ground, see restoration.gd

const float GROUND_TILES = 0.42; // texture tiles per metre
const vec3 MOSS_TINT = vec3(0.80, 0.86, 1.05);

// x: broad light/dark drift, y: warm/cool drift, both 0..1
vec2 macro_values(vec2 p) {
	return vec2(
		textureLod(macro_noise, p * 0.021, 0.0).r,
		textureLod(macro_noise, p.yx * 0.047 + 0.37, 0.0).r);
}

vec3 macro_tint(vec3 color, vec2 macro) {
	vec3 drift = mix(vec3(0.82, 0.98, 1.18), vec3(1.28, 1.08, 0.74), smoothstep(0.25, 0.75, macro.y));
	vec3 living = color * drift * mix(0.72, 1.32, smoothstep(0.2, 0.8, macro.x));
	return mix(living, dot(living, vec3(0.35, 0.45, 0.2)) * vec3(1.45, 1.12, 0.95), withered);
}

uniform vec3 grass_hue = vec3(0.70, 1.20, 0.40); // the texture only gives light and dark
uniform float drift_share = 1.0; // how much the colour of the ground wanders; snow does less than a meadow

// Colour of turf and blades: fresh green that drifts between warm and cool.
vec3 grass_color(vec3 color, vec2 macro) {
	float light = dot(color, vec3(0.30, 0.50, 0.20));
	vec3 drift = mix(vec3(0.80, 1.0, 1.15), vec3(1.26, 1.05, 0.80), smoothstep(0.25, 0.75, macro.y));
	drift = mix(vec3(1.0), drift * mix(0.78, 1.25, smoothstep(0.2, 0.8, macro.x)), drift_share);
	vec3 living = light * grass_hue * drift;
	return mix(living, light * vec3(1.45, 1.12, 0.95), withered);
}

// Rock from afar: a much larger copy of the texture takes over, or one would see it repeat. `side` says which way it faces.
vec3 rock_afar(vec3 near, sampler2D map, vec3 q, vec3 side, float lod) {
	float share = smoothstep(1.0, 3.5, lod) * 0.8;
	if (share < 0.01) {
		return near;
	}
	vec2 u = side.y > 0.5 ? q.xz : (side.x > side.z ? vec2(q.z, -q.y) : vec2(q.x, -q.y));
	vec3 large = textureLod(map, mat2(vec2(0.13, 0.05), vec2(-0.05, 0.13)) * u + 0.31, lod - 2.85).rgb;
	float patch_ = textureLod(macro_noise, u * 0.041, 0.0).r;
	return mix(near, large, share) * mix(1.0, mix(0.68, 1.36, smoothstep(0.25, 0.75, patch_)), share);
}

// Mip level of a 512 px texture tiled once per metre. A compromise between the long and the
// short axis of the pixel footprint keeps the ground crisp at shallow angles.
float texture_lod(vec3 dx, vec3 dy) {
	float a = dot(dx, dx);
	float b = dot(dy, dy);
	float longest = log2(max(a, b) + 1e-12) * 0.5;
	float shortest = log2(min(a, b) + 1e-12) * 0.5;
	return max(mix(longest, shortest, 0.55), longest - 2.0) + 9.0;
}
