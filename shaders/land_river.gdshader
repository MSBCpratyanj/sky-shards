shader_type spatial;
// Streams and falls of the large islands, made by _stream() in tools/world/land.py. UV.x -1..1 across, UV.y seconds since
// the start of the stream: a pattern in it moves everywhere as fast as the water does there. UV2.x how much it falls,
// UV2.y half its width; COLOR.r foam, COLOR.g how much of it is there (it begins and ends inside a lake, or in mist).
render_mode cull_disabled, diffuse_lambert_wrap, specular_schlick_ggx;

global uniform float night_amount;
uniform sampler2D macro_noise : filter_linear_mipmap, repeat_enable;
uniform vec3 deep : source_color = vec3(0.06, 0.40, 0.48);
uniform vec3 pale : source_color = vec3(0.34, 0.72, 0.78);
uniform vec3 foam : source_color = vec3(0.90, 0.97, 0.98);

varying float fall;
varying float across;

void vertex() {
	fall = UV2.x;
	across = UV.x * UV2.y;
	float lump = textureLod(macro_noise, vec2(across * 0.11, (UV.y - TIME) * 0.23), 0.0).r - 0.5;
	VERTEX += NORMAL * lump * 0.7 * fall * (1.0 - UV.x * UV.x * 0.6);
}

void fragment() {
	float run = UV.y - TIME;
	float a = texture(macro_noise, vec2(across * 0.13, run * 0.11)).r;
	float b = texture(macro_noise, vec2(across * 0.31 + 0.4, run * 0.24)).r;
	float fine = texture(macro_noise, vec2(across * 0.75 + a * 0.2, run * 0.42 + 0.3)).r;
	float there = COLOR.g - (1.0 - COLOR.g) * (b * 0.9 - 0.25);
	float side = 1.0 - abs(UV.x);
	if (there < fine * 0.75 + a * 0.25 && COLOR.g < 0.995 || side < fall * (fine - 0.38) * 0.35) {
		discard;
	}
	float streak = a * 0.40 + b * 0.35 + fine * 0.25;
	float white = smoothstep(mix(0.60, 0.50, fall), mix(0.72, 0.62, fall), streak + COLOR.r * 0.16);
	white = max(white * mix(0.60, 0.95, fall), smoothstep(0.35, 0.0, side * UV2.y - (b - 0.4) * 0.7) * 0.55 * (1.0 - fall)); // foam along the banks
	white = max(white, COLOR.r * smoothstep(0.42, 0.58, fine + COLOR.r * 0.10) * 0.9);
	vec3 water = mix(deep, pale, clamp(fall * (0.35 + b * 0.9) + (a - 0.5) * 0.5, 0.0, 1.0));
	ALBEDO = mix(water, foam, white);
	NORMAL = normalize(NORMAL * (FRONT_FACING ? 1.0 : -1.0) + vec3(fine - 0.5, b - 0.5, 0.0) * mix(0.5, 0.9, fall));
	ROUGHNESS = mix(0.12, 0.6, max(white, fall * 0.5));
	SPECULAR = 0.5;
	EMISSION = foam * white * 0.10 * mix(1.0, 0.3, night_amount);
	BACKLIGHT = vec3(0.10, 0.22, 0.24) * fall * (1.0 - night_amount);
}
