shader_type spatial;
// What floats in the air of an isle: grains of sand, snow, ash with embers, spores, petals. Quads that wrap around the
// camera in a box, so there is one draw call and nothing to simulate. VERTEX is a random place in the box (0..1), UV the
// corner, UV2 = number of the piece (0..1) and a random value. scripts/outer/climate.gd moves `offset`.
render_mode unshaded, depth_draw_never, shadows_disabled, cull_disabled, fog_disabled;

global uniform float night_amount;

uniform vec3 box = vec3(30.0, 14.0, 30.0);
uniform vec3 offset = vec3(0.0);
uniform vec3 way = vec3(0.0, -1.0, 0.0);
uniform float amount = 0.0;
uniform float size = 0.05;
uniform float long = 1.0; // more than 1 = stretched along its way
uniform float sway = 0.0; // metres
uniform float spin = 0.0;
uniform float glow = 0.0; // of the second colour: it shines at night too
uniform float shape = 0.0; // 0 = soft dot, 1 = flake, 2 = petal, 3 = ring with a core
uniform vec4 color : source_color = vec4(1.0);
uniform vec4 other : source_color = vec4(1.0);

varying vec4 v_color;
varying float v_kind;

void vertex() {
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 p = VERTEX * box + offset;
	float t = TIME * mix(0.6, 1.3, UV2.y);
	p += sway * vec3(sin(t + UV2.x * 60.0), 0.35 * sin(t * 1.7 + UV2.y * 40.0), cos(t * 0.83 + UV2.x * 90.0));
	p = eye + mod(p - eye, box) - box * 0.5;
	float gap = distance(p, eye);
	float show = smoothstep(0.0, 0.05, amount - UV2.x);
	show *= smoothstep(0.8, 2.6, gap) * smoothstep(box.x * 0.5, box.x * 0.30, gap);
	float s = size * mix(0.45, 1.35, UV2.y * UV2.y);
	vec2 corner = UV - 0.5;
	v_kind = step(0.72, fract(UV2.y * 7.31));
	vec3 at;
	if (long > 1.01) {
		vec3 side = normalize(cross(way, eye - p) + vec3(1e-5));
		at = p + side * corner.x * s + way * corner.y * s * long;
	} else {
		float a = spin * t + UV2.x * 40.0;
		// A petal or a flake turns over while it falls.
		float flat_ = shape > 0.5 && shape < 2.5 ? 0.35 + 0.65 * abs(sin(a * 0.7 + UV2.y * 20.0)) : 1.0;
		vec2 c = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * vec2(corner.x, corner.y * flat_);
		at = p + (INV_VIEW_MATRIX[0].xyz * c.x + INV_VIEW_MATRIX[1].xyz * c.y) * s;
	}
	v_color = mix(color, other, v_kind);
	float shine = glow * v_kind;
	v_color.rgb *= mix(mix(1.0, 0.30, night_amount), 1.0 + 0.8 * shine, shine);
	v_color.a *= show * mix(1.0, 0.65 + 0.35 * sin(TIME * 3.0 + UV2.x * 70.0), shine);
	POSITION = show > 0.002 ? PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0) : vec4(2.0, 2.0, 2.0, 1.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = smoothstep(1.0, 0.15, r);
	vec3 tint = v_color.rgb;
	if (shape > 2.5) { // a spore: a pale core in a soft ring
		a = smoothstep(0.34, 0.12, r) + smoothstep(0.22, 0.0, abs(r - 0.66)) * 0.35 + smoothstep(1.0, 0.0, r) * 0.25;
	} else if (shape > 1.5) { // a petal: a drop with a notch
		vec2 q = vec2(p.x * 1.5, p.y);
		float body = length(vec2(q.x / mix(0.45, 1.0, smoothstep(-1.0, 0.5, q.y)), q.y));
		float notch = smoothstep(0.0, 0.16, length((p - vec2(0.0, 1.02)) * vec2(1.4, 1.0)) - 0.10);
		a = smoothstep(0.98, 0.84, body) * notch;
		tint *= 0.78 + 0.30 * smoothstep(-0.9, 0.8, p.y) - 0.10 * smoothstep(0.08, 0.0, abs(p.x));
	} else if (shape > 0.5) { // a flake: six soft arms
		float turn = atan(p.y, p.x);
		float arms = 0.55 + 0.45 * cos(turn * 6.0);
		a = smoothstep(0.30 + 0.62 * arms, 0.05, r);
	}
	ALBEDO = tint;
	ALPHA = v_color.a * clamp(a, 0.0, 1.0);
}
