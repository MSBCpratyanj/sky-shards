shader_type spatial;
// Every warning on the ground of a guardian's court, on one mesh that lies on the ground. Places are
// in metres from the middle of the court (UV). Filled by scripts/guardians/marks.gd.
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, cull_disabled;

const int MANY = 20;
const int FEW = 6;

uniform int circles = 0;
uniform vec4 circle[MANY]; // x, z, radius, how full
uniform vec4 circle_color[MANY]; // alpha = strength; a negative fill means a quiet place that stays
uniform int strips = 0;
uniform vec4 strip[FEW]; // from x, z, to x, z
uniform vec4 strip_size[FEW]; // half width, how full, strength, 0
uniform vec4 strip_color[FEW];
uniform int waves = 0;
uniform vec4 wave[FEW]; // x, z, radius, strength
uniform vec4 wave_color[FEW];

varying vec2 at;

void vertex() {
	at = UV;
}

void over(inout vec4 under, vec3 color, float a) {
	a = clamp(a, 0.0, 1.0);
	under.rgb = mix(under.rgb, color, a / max(a + under.a * (1.0 - a), 0.001));
	under.a = a + under.a * (1.0 - a);
}

void fragment() {
	vec4 all = vec4(0.0);
	for (int i = 0; i < circles; i++) {
		vec2 p = at - circle[i].xy;
		float r = length(p) / circle[i].z;
		if (r > 1.06) {
			continue;
		}
		float fill = circle[i].w;
		float soft = 0.05 / circle[i].z;
		float turn = atan(p.y, p.x);
		vec3 color = circle_color[i].rgb;
		if (fill < 0.0) { // stays: a soft rim and rings that run inwards
			float rim = smoothstep(0.09, 0.0, abs(r - 0.95));
			float rings = smoothstep(0.75, 1.0, sin(r * 14.0 + TIME * 2.0)) * 0.25 * (1.0 - r);
			over(all, color, (rim * 0.75 + rings + 0.14 * step(r, 0.95)) * circle_color[i].a);
			continue;
		}
		float line = smoothstep(soft + 0.035, soft, abs(r - 0.96)) * (0.72 + 0.28 * step(0.0, sin(turn * 18.0 + TIME * 2.5)));
		float inside = smoothstep(fill + 0.02, fill - 0.04, r) * (0.22 + 0.38 * r * r);
		float hurry = 0.8 + 0.2 * sin(TIME * 22.0) * smoothstep(0.7, 1.0, fill);
		over(all, color, (step(r, 0.96) * 0.20 + inside * 1.35) * circle_color[i].a * hurry);
		over(all, mix(color, vec3(1.0), 0.45), line * circle_color[i].a);
	}
	for (int i = 0; i < strips; i++) {
		vec2 way = strip[i].zw - strip[i].xy;
		float len = length(way);
		way /= len;
		vec2 p = at - strip[i].xy;
		float along = dot(p, way);
		float side = dot(p, vec2(-way.y, way.x)) / strip_size[i].x;
		if (along < 0.0 || along > len || abs(side) > 1.0) {
			continue;
		}
		float arrow = smoothstep(0.55, 0.75, fract(along * 0.55 + abs(side) * 0.35 - TIME * 1.6));
		float line = smoothstep(0.86, 0.93, abs(side)) + smoothstep(0.12, 0.05, min(along, len - along));
		float inside = step(along / len, strip_size[i].y) * 0.36 + 0.18 + arrow * 0.26;
		over(all, strip_color[i].rgb, inside * strip_size[i].z);
		over(all, mix(strip_color[i].rgb, vec3(1.0), 0.45), line * 0.9 * strip_size[i].z);
	}
	for (int i = 0; i < waves; i++) {
		float r = length(at - wave[i].xy) - wave[i].z;
		float front = smoothstep(0.42, 0.10, abs(r));
		float tail = smoothstep(-1.7, 0.0, r) * step(r, 0.0) * 0.35;
		over(all, wave_color[i].rgb, (front * 0.75 + tail) * wave[i].w);
		over(all, mix(wave_color[i].rgb, vec3(1.0), 0.7), smoothstep(0.14, 0.04, abs(r)) * wave[i].w);
	}
	ALBEDO = all.rgb * 1.15;
	ALPHA = all.a;
}
