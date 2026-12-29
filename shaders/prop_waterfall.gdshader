shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
// Thin fall that breaks into mist. UV.x across, UV.y from the lip (0) to the end (1).

global uniform float night_amount;

uniform sampler2D macro_noise : filter_linear_mipmap, repeat_enable;
uniform vec3 water_color : source_color = vec3(0.55, 0.92, 1.0);

void fragment() {
	float t = TIME * 0.35;
	float fall = pow(UV.y, 0.8); // stretches as it speeds up
	float a = texture(macro_noise, vec2(UV.x * 0.55, fall * 0.45 - t)).r;
	float b = texture(macro_noise, vec2(UV.x * 1.3 + 0.4, fall * 0.8 - t * 1.7)).r;
	float streaks = smoothstep(0.35, 0.75, a * 0.6 + b * 0.5);
	float sides = smoothstep(0.5, 0.2, abs(UV.x - 0.5) + (b - 0.5) * 0.25);
	ALBEDO = mix(water_color * 0.75, vec3(1.0), streaks);
	EMISSION = water_color * mix(0.12, 0.3, night_amount);
	ALPHA = sides * mix(0.35, 0.95, streaks) * smoothstep(1.0, 0.35, UV.y + (a - 0.5) * 0.3) * smoothstep(0.0, 0.04, UV.y);
	ROUGHNESS = 0.3;
}
