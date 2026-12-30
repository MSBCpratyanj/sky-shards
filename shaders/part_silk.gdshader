shader_type spatial;
// The cloth of the silk canopy (scripts/outer/goods.gd), woven from petals. It moves in the wind, and light goes through it.
// UV = place on the cloth, -1 to 1; from UV.y = 2 on it is the rim that hangs down. UV2.x = how far the cloth can move up and
// down, UV2.y = how far the rim swings.
render_mode cull_disabled, diffuse_lambert_wrap;

global uniform float night_amount;
global uniform vec3 wind;

uniform vec3 pale : source_color = vec3(1.0, 0.86, 0.92);
uniform vec3 pink : source_color = vec3(0.98, 0.46, 0.68);
uniform vec3 deep : source_color = vec3(0.76, 0.20, 0.46);
uniform vec3 gold : source_color = vec3(1.0, 0.74, 0.32);

void vertex() {
	vec2 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	float strong = 0.45 + 0.55 * clamp(wind.z, 0.0, 1.6);
	float wave = sin(dot(at, vec2(1.9, 1.2)) - TIME * 1.7) * 0.6 + sin(dot(at, vec2(-1.4, 2.6)) + TIME * 1.15) * 0.4;
	VERTEX.y += wave * 0.055 * strong * UV2.x;
	NORMAL = normalize(NORMAL + vec3(cos(dot(at, vec2(1.9, 1.2)) - TIME * 1.7), 0.0, cos(dot(at, vec2(-1.4, 2.6)) + TIME * 1.15)) * 0.10 * strong * UV2.x);
	float swing = sin(dot(at, vec2(3.1, 2.7)) - TIME * 2.3) * 0.7 + sin(TIME * 1.1 + at.x) * 0.5;
	VERTEX += NORMAL * swing * 0.045 * strong * UV2.y * UV2.y;
}

void fragment() {
	vec3 color;
	if (UV.y > 1.5) { // the rim: petals side by side
		float down = UV.y - 2.0;
		color = mix(pink, deep, down * 0.75);
		color = mix(color, gold, smoothstep(0.86, 0.94, down));
	} else { // a flower with two rings of petals
		float r = length(UV);
		float a = atan(UV.y, UV.x);
		float outer = 0.98 - 0.24 * pow(abs(sin(a * 4.0)), 2.0);
		float inner = 0.56 - 0.16 * pow(abs(cos(a * 4.0)), 2.0);
		float soft = fwidth(r) + 0.006;
		float vein = 0.5 + 0.5 * cos(a * 48.0);
		color = mix(pink, deep, 0.55);
		vec3 petal = mix(pink, pale, smoothstep(outer, 0.42, r)) * (0.94 + 0.06 * vein);
		color = mix(color, petal, smoothstep(outer + soft, outer - soft, r));
		color = mix(color, pale, smoothstep(soft + 0.010, 0.010, abs(r - outer)) * 0.7);
		petal = mix(pale, pink, smoothstep(0.10, inner, r)) * (0.94 + 0.06 * vein);
		color = mix(color, petal, smoothstep(inner + soft, inner - soft, r));
		color = mix(color, deep, smoothstep(soft + 0.006, 0.006, abs(r - inner)) * 0.35);
		color = mix(color, gold, smoothstep(0.11 + soft, 0.11 - soft, r));
		color = mix(color, gold, smoothstep(0.955, 0.965, max(abs(UV.x), abs(UV.y))));
	}
	float facing = abs(dot(normalize(NORMAL), VIEW));
	ALBEDO = color;
	BACKLIGHT = color * 0.55;
	ROUGHNESS = 0.52;
	SPECULAR = 0.35;
	EMISSION = color * (pow(1.0 - facing, 3.0) * 0.10 * (1.0 - night_amount) + 0.035 * night_amount);
}
