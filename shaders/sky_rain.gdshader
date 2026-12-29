shader_type spatial;
// Rain, crystal glitter and streaks of wind: quads that wrap around the camera in a box, so there is
// one draw call and nothing to simulate. VERTEX is a random place in the box (0..1), UV the corner,
// UV2 = number of the quad (0..1) and a random value. sky/weather.gd moves `offset`.
render_mode unshaded, depth_draw_never, shadows_disabled, cull_disabled, fog_disabled;

global uniform float night_amount;

uniform vec3 box = vec3(26.0, 18.0, 26.0);
uniform vec3 offset = vec3(0.0);
uniform vec3 way = vec3(0.0, -1.0, 0.0);
uniform float amount = 0.0;
uniform float width = 0.012;
uniform float size = 0.7;
uniform vec4 color : source_color = vec4(0.75, 0.86, 1.0, 0.35);
uniform vec4 other : source_color = vec4(0.75, 0.86, 1.0, 0.35);
uniform float glitter = 0.0; // 1 = small stars instead of streaks
uniform sampler2D roof : filter_nearest, repeat_disable; // height of the highest thing in every square metre
const float CELLS = 24.0;

varying vec4 v_color;
varying float v_twinkle;

void vertex() {
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 p = VERTEX * box + offset;
	p = eye + mod(p - eye, box) - box * 0.5;
	float gap = distance(p, eye);
	float show = smoothstep(0.0, 0.04, amount - UV2.x);
	show *= smoothstep(0.7, 2.4, gap) * smoothstep(box.x * 0.5, box.x * 0.33, gap);
	float top = texelFetch(roof, ivec2(mod(floor(p.xz), CELLS)), 0).r;
	show *= step(top, p.y - 0.1);
	vec2 corner = UV - 0.5;
	vec3 at;
	if (glitter > 0.5) {
		float s = size * mix(0.5, 1.3, UV2.y);
		at = p + (INV_VIEW_MATRIX[0].xyz * corner.x + INV_VIEW_MATRIX[1].xyz * corner.y) * s;
	} else {
		vec3 side = normalize(cross(way, eye - p) + vec3(1e-5));
		at = p + side * corner.x * width * (1.0 + gap * 0.08) + way * corner.y * size * mix(0.6, 1.2, UV2.y);
	}
	v_twinkle = pow(0.5 + 0.5 * sin(TIME * mix(2.0, 5.0, UV2.y) + UV2.x * 90.0), 3.0);
	v_color = mix(color, other, step(0.6, UV2.y));
	v_color.rgb *= mix(1.0, glitter > 0.5 ? 1.0 : 0.55, night_amount);
	v_color.a *= show;
	POSITION = show > 0.001 ? PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0) : vec4(2.0, 2.0, 2.0, 1.0);
}

void fragment() {
	vec2 p = abs(UV * 2.0 - 1.0);
	float shape;
	if (glitter > 0.5) {
		float star = max(1.0 - p.x * 1.0 - p.y * 3.5, 1.0 - p.y * 1.0 - p.x * 3.5);
		float halo = pow(max(1.0 - length(p), 0.0), 2.0) * 0.7;
		shape = clamp(star, 0.0, 1.0) * (0.25 + v_twinkle) + halo * (0.4 + 0.6 * v_twinkle);
	} else {
		shape = (1.0 - p.x) * (1.0 - p.y * p.y);
	}
	ALBEDO = v_color.rgb;
	ALPHA = v_color.a * clamp(shape, 0.0, 1.0);
}
