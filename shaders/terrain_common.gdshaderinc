// Shared by terrain, stone and grass, so blades match the ground they grow from.
uniform sampler2D macro_noise : filter_linear_mipmap, repeat_enable;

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
	return color * drift * mix(0.72, 1.32, smoothstep(0.2, 0.8, macro.x));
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
