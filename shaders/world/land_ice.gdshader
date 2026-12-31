shader_type spatial;
// A frozen lake: one looks down into it. Three layers of cracks and bubbles lie below each other, wind has swept snow over a
// part of it. UV.x is how deep it seems to be. The ground that one walks on lies just under this sheet.
render_mode diffuse_lambert, specular_schlick_ggx;

global uniform float night_amount;
uniform sampler2D macro_noise : filter_linear_mipmap, repeat_enable;
uniform sampler2D ice_albedo : source_color, filter_linear_mipmap, repeat_enable; // a = height, high in the cracks
uniform sampler2D snow_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 deep : source_color = vec3(0.02, 0.13, 0.27);
uniform vec3 middle : source_color = vec3(0.10, 0.42, 0.62);
uniform vec3 shore : source_color = vec3(0.60, 0.84, 0.93);

varying vec3 at;
varying vec3 eye;

void vertex() {
	at = VERTEX;
	eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

void fragment() {
	vec2 p = at.xz;
	vec3 look = normalize(at - eye);
	vec2 lean = look.xz / max(-look.y, 0.22) * 0.75; // metres sideways for each metre down, bent by the ice
	vec4 top = texture(ice_albedo, p * 0.105);
	float upper = texture(ice_albedo, (p + lean * 0.35).yx * 0.17 + 0.3).a;
	float lower = texture(ice_albedo, (p + lean * 1.1) * 0.075 + 0.6).a;
	float cloud = texture(macro_noise, (p + lean * 0.8) * 0.021).r;
	float depth = UV.x * (0.75 + cloud * 0.5);
	vec3 color = mix(shore, middle, smoothstep(0.05, 0.9, depth));
	color = mix(color, deep, smoothstep(0.7, 2.2, depth));
	float crack = smoothstep(0.62, 0.95, top.a);
	color += vec3(0.20, 0.34, 0.40) * smoothstep(0.60, 0.95, lower) * 0.55;
	color += vec3(0.30, 0.46, 0.52) * smoothstep(0.66, 0.95, upper) * 0.45;
	color = mix(color, vec3(0.80, 0.93, 0.98), crack * 0.75);
	float drift = texture(macro_noise, p * 0.017 + 0.2).r * 0.6 + texture(macro_noise, vec2(p.x * 0.05 + p.y * 0.02, p.y * 0.016)).r * 0.4;
	vec4 white = texture(snow_albedo, p * 0.3);
	float swept = smoothstep(0.55, 0.66, drift + (white.a - 0.5) * 0.10 + smoothstep(0.35, 0.0, UV.x) * 0.5);
	color = mix(color, white.rgb * vec3(0.92, 0.96, 1.0), swept);
	ALBEDO = color;
	vec3 up = vec3((top.a - 0.5) * 0.06 + (cloud - 0.5) * 0.05, 1.0, (upper - 0.5) * 0.05);
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(mix(up, vec3(0.0, 1.0, 0.0), swept), 0.0)).xyz);
	ROUGHNESS = mix(0.08 + crack * 0.35, 0.85, swept);
	SPECULAR = mix(0.7, 0.3, swept);
	EMISSION = color * (0.05 + 0.05 * night_amount) * (1.0 - swept);
}
