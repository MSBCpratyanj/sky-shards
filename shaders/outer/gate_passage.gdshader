shader_type canvas_item;
// Fills the picture with turning light, see scripts/outer/passage.gd.

uniform vec3 color : source_color = vec3(0.3, 0.95, 1.0);
uniform float full = 0.0; // 0 = nothing, 1 = the whole picture
uniform float leaving = 0.0; // 1 = it opens from the middle, 0 = it closes from the edge

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 size = 1.0 / SCREEN_PIXEL_SIZE;
	vec2 p = (UV - 0.5) * vec2(size.x / size.y, 1.0) * 2.0;
	float r = length(p);
	float t = TIME;
	float turn = 1.5 * log(r + 0.25) - t * 0.5;
	vec2 q = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * p;
	float cloud = noise(q * 2.2 + 4.0) * 0.6 + noise(q * 5.0 - t * 0.2) * 0.28 + noise(q * 11.0) * 0.12;
	// Streaks that come towards the eye, without a seam: noise on a circle.
	vec2 way = p / max(r, 0.001);
	float streak = pow(noise(way * 9.0 + vec2(0.0, 0.0)) * noise(way * 23.0 + 7.0) * 1.9, 3.0) * smoothstep(0.1, 1.2, r);
	streak *= 0.6 + 0.4 * sin(r * 5.0 - t * 7.0 + noise(way * 9.0) * 20.0);
	vec2 cell = floor(q * 9.0);
	float star = step(0.93, hash(cell)) * smoothstep(0.12, 0.0, length(fract(q * 9.0) - 0.5));
	vec3 deep = mix(vec3(0.02, 0.03, 0.10), color * vec3(0.16, 0.18, 0.26), cloud);
	vec3 light = deep + color * smoothstep(0.45, 0.85, cloud) * 0.55 + mix(color, vec3(1.0), 0.6) * (streak * 1.1 + star * 0.8);
	light += mix(color, vec3(1.0), 0.75) * smoothstep(0.55, 0.0, r) * 0.55;

	float ragged = (cloud - 0.5) * 0.7;
	float reach = r / 2.1; // 1 is just outside the corners
	float here = leaving > 0.5
			? smoothstep(-0.10, 0.10, reach + ragged * 0.35 - (1.0 - full) * 1.45 + 0.15)
			: smoothstep(-0.12, 0.12, reach + ragged * 0.35 - (1.0 - full) * 1.45 + 0.25);
	float rim = here * (1.0 - here) * 4.0;
	COLOR = vec4(light + mix(color, vec3(1.0), 0.5) * rim * 0.9, max(here, smoothstep(0.93, 1.0, full)));
}
