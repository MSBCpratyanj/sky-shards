shader_type spatial;
// Every warning on the floor of a boss court, on one flat mesh. Places are in metres from the middle of the court
// (UV). Filled by scripts/bosses/marks.gd. A filled shape means "leave it before it is full", a bright ring that runs
// means "jump".
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, cull_disabled;

const int CIRCLES = 28;
const int STRIPS = 12;
const int FANS = 4;
const int WAVES = 6;

uniform int circles = 0;
uniform vec4 circle[CIRCLES]; // x, z, radius, how full (below 0: it stays, and burns)
uniform vec4 circle_color[CIRCLES]; // alpha = inner radius as a share: a ring that is safe inside
uniform int strips = 0;
uniform vec4 strip[STRIPS]; // from x, z, to x, z
uniform vec4 strip_size[STRIPS]; // half width, how full, strength
uniform vec4 strip_color[STRIPS];
uniform int fans = 0;
uniform vec4 fan[FANS]; // x, z, reach, how full
uniform vec4 fan_way[FANS]; // direction x, z, cosine of the half angle, strength
uniform vec4 fan_color[FANS];
uniform int waves = 0;
uniform vec4 wave[WAVES]; // x, z, radius, strength
uniform vec4 wave_color[WAVES];

varying vec2 at;

void vertex() {
	at = UV;
}

void over(inout vec4 under, vec3 color, float a) {
	a = clamp(a, 0.0, 1.0);
	under.rgb = mix(under.rgb, color, a / max(a + under.a * (1.0 - a), 0.001));
	under.a = a + under.a * (1.0 - a);
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float cloudy(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec4 all = vec4(0.0);
	float grain = cloudy(at * 2.3 + vec2(TIME * 0.25, -TIME * 0.18)) * 0.6 + cloudy(at * 5.1 - vec2(TIME * 0.35, 0.0)) * 0.4;
	for (int i = 0; i < circles; i++) {
		vec2 p = at - circle[i].xy;
		float r = length(p) / circle[i].z;
		if (r > 1.04) {
			continue;
		}
		float fill = circle[i].w;
		vec3 color = circle_color[i].rgb;
		if (fill < 0.0) { // a pool that stays: hot in the middle, eaten away at the rim
			float body = smoothstep(1.0, 0.62, r + (grain - 0.5) * 0.35);
			vec3 hot = mix(color, vec3(1.0, 0.92, 0.70), smoothstep(0.55, 0.95, grain) * body);
			over(all, hot * (0.75 + 0.5 * grain), body * 0.92 * -fill);
			over(all, color, smoothstep(0.06, 0.0, abs(r - 0.96)) * 0.6 * -fill);
			continue;
		}
		float inner = circle_color[i].a;
		float soft = 0.05 / circle[i].z;
		float turn = atan(p.y, p.x);
		float in_it = step(r, 0.97) * step(inner, r);
		float dashes = 0.70 + 0.30 * step(0.0, sin(turn * 18.0 + TIME * 2.5));
		float line = (smoothstep(soft + 0.035, soft, abs(r - 0.96)) + (inner > 0.0 ? smoothstep(soft + 0.03, soft, abs(r - inner)) : 0.0)) * dashes;
		float grown = inner > 0.0 ? inner + (1.0 - inner) * fill : fill;
		float inside = smoothstep(grown + 0.02, grown - 0.04, r) * (0.24 + 0.36 * r * r);
		float hurry = 0.78 + 0.22 * sin(TIME * 24.0) * smoothstep(0.66, 1.0, fill);
		over(all, color, in_it * (0.20 + inside * 1.3) * hurry * smoothstep(0.0, 0.10, fill + 0.02));
		over(all, mix(color, vec3(1.0), 0.45), line);
	}
	for (int i = 0; i < strips; i++) {
		vec2 way = strip[i].zw - strip[i].xy;
		float len = length(way);
		way /= max(len, 0.01);
		vec2 p = at - strip[i].xy;
		float along = dot(p, way);
		float side = dot(p, vec2(-way.y, way.x)) / strip_size[i].x;
		if (along < 0.0 || along > len || abs(side) > 1.0) {
			continue;
		}
		float arrow = smoothstep(0.55, 0.75, fract(along * 0.45 + abs(side) * 0.35 - TIME * 1.6));
		float line = smoothstep(0.86, 0.93, abs(side)) + smoothstep(0.12, 0.05, min(along, len - along));
		float inside = step(along / len, strip_size[i].y) * 0.34 + 0.18 + arrow * 0.24;
		over(all, strip_color[i].rgb, inside * strip_size[i].z);
		over(all, mix(strip_color[i].rgb, vec3(1.0), 0.45), line * 0.9 * strip_size[i].z);
	}
	for (int i = 0; i < fans; i++) {
		vec2 p = at - fan[i].xy;
		float r = length(p);
		float share = r / fan[i].z;
		float open = dot(p / max(r, 0.01), fan_way[i].xy);
		if (share > 1.0 || open < fan_way[i].z) {
			continue;
		}
		float edge = min((acos(clamp(fan_way[i].z, -1.0, 1.0)) - acos(clamp(open, -1.0, 1.0))) * r, fan[i].z - r);
		float line = smoothstep(0.16, 0.06, edge);
		float bands = smoothstep(0.55, 0.8, fract(r * 0.42 - TIME * 1.5));
		float inside = step(share, fan[i].w) * 0.32 + 0.18 + bands * 0.22;
		over(all, fan_color[i].rgb, inside * fan_way[i].w);
		over(all, mix(fan_color[i].rgb, vec3(1.0), 0.45), line * 0.9 * fan_way[i].w);
	}
	for (int i = 0; i < waves; i++) {
		float r = length(at - wave[i].xy) - wave[i].z;
		float front = smoothstep(0.50, 0.10, abs(r));
		float tail = smoothstep(-2.2, 0.0, r) * step(r, 0.0) * 0.40 * (0.6 + 0.6 * grain);
		over(all, wave_color[i].rgb, (front * 0.75 + tail) * wave[i].w);
		over(all, mix(wave_color[i].rgb, vec3(1.0), 0.7), smoothstep(0.16, 0.05, abs(r)) * wave[i].w);
	}
	ALBEDO = all.rgb * 1.15;
	ALPHA = all.a * smoothstep(0.0, 0.02, all.a);
}
