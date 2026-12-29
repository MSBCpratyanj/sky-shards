shader_type spatial;
// Streams and falls. UV.x -1..1 across, UV.y metres along; UV2.x how steep, UV2.y how wide.
render_mode cull_disabled, diffuse_lambert, specular_schlick_ggx;

global uniform float night_amount;
uniform sampler2D macro_noise : filter_linear_mipmap, repeat_enable;
uniform vec3 deep : source_color = vec3(0.07, 0.40, 0.48);
uniform vec3 foam : source_color = vec3(0.88, 0.96, 0.97);

void fragment() {
	float steep = clamp(UV2.x, 0.0, 1.0);
	float run = UV.y - TIME * mix(1.1, 6.5, steep);
	float across = UV.x * UV2.y * 0.5;
	float a = textureLod(macro_noise, vec2(across * 0.45, run * mix(0.10, 0.035, steep)), 0.0).r;
	float b = textureLod(macro_noise, vec2(across * 0.9 + 0.4, run * mix(0.17, 0.06, steep) * 1.3), 0.0).r;
	float streak = a * 0.6 + b * 0.4;
	float edge = 1.0 - smoothstep(0.70 + (a - 0.5) * 0.5, 0.98, abs(UV.x));
	if (edge < mix(0.02, 0.35, steep) * (0.6 + b)) {
		discard;
	}
	float white = smoothstep(mix(0.66, 0.40, steep), mix(0.80, 0.62, steep), streak + (1.0 - edge) * 0.35);
	ALBEDO = mix(deep * mix(0.9, 1.6, steep), foam, white * mix(0.55, 0.95, steep));
	NORMAL = normalize(NORMAL * (FRONT_FACING ? 1.0 : -1.0) + vec3((a - 0.5), (b - 0.5), 0.0) * 0.5);
	ROUGHNESS = mix(0.12, 0.5, steep);
	SPECULAR = 0.6;
	EMISSION = foam * white * 0.10 * mix(1.0, 0.35, night_amount);
}
