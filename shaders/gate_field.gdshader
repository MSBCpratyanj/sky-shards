shader_type spatial;
// The field of light in a gate of the ancients. Asleep it is a thin, dark film like still water; awake one looks into
// a turning deep sky with stars, and light runs from the rim to the middle.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 color : source_color = vec3(0.3, 0.95, 1.0);
uniform vec3 deep : source_color = vec3(0.03, 0.05, 0.16);
uniform float awake = 0.0; // 0 = asleep, 1 = open
uniform float burst = 0.0; // for a moment, when it opens or takes somebody along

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
	vec2 p = UV;
	float r = length(p);
	float t = TIME;
	float ripple = sin(r * 22.0 - t * 1.4 + noise(p * 3.0 + t * 0.15) * 5.0);
	// A spiral without a seam: the plane is turned by an angle that grows towards the middle.
	float turn = 2.6 * log(r + 0.12) + t * 0.22;
	vec2 q = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * p;
	float cloud = noise(q * 3.2) * 0.6 + noise(q * 7.5 + 11.0) * 0.3 + noise(q * 15.0 + 3.0) * 0.1;
	float arms = smoothstep(0.42, 0.78, cloud);
	vec2 cell = floor(q * 17.0);
	vec2 in_cell = fract(q * 17.0) - 0.5;
	float star = step(0.90, hash(cell)) * smoothstep(0.16, 0.0, length(in_cell - (vec2(hash(cell + 3.1), hash(cell + 7.7)) - 0.5) * 0.6));
	star *= 0.6 + 0.4 * sin(t * 2.0 + hash(cell) * 40.0);
	float rim = smoothstep(0.55, 1.0, r);
	float edge = smoothstep(0.90, 1.0, r);
	float eye = smoothstep(0.42, 0.0, r);

	vec3 open_ = deep * (0.7 + 0.6 * cloud);
	open_ += color * (arms * (0.22 + 0.55 * rim) + rim * rim * 0.55 + edge * 0.7);
	open_ += mix(color, vec3(1.0), 0.7) * (star * 0.9 * (1.0 - rim) + eye * eye * 0.75);
	open_ += color * max(ripple, 0.0) * 0.05;
	open_ = mix(open_, mix(color, vec3(1.0), 0.65) * 1.7, clamp(burst, 0.0, 1.0) * (0.55 + 0.45 * (1.0 - r)));

	vec3 shut = mix(deep, color, 0.10 + 0.10 * rim) + color * (0.05 * max(ripple, 0.0) + 0.16 * edge);
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float film = 0.34 + 0.25 * rim + 0.22 * (1.0 - facing);
	// It opens from the middle to the rim.
	float open_here = smoothstep(r - 0.12, r + 0.12, awake * 1.24 - 0.12);
	ALBEDO = mix(shut, open_, open_here);
	ALPHA = mix(film, 0.93, open_here);
}
