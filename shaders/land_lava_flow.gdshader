shader_type spatial;
// Streams and falls of lava, with the vertices of land_river.gdshader: UV.x -1..1 across, UV.y seconds since its start if it
// were water, UV2.x how much it falls, UV2.y half its width, COLOR.g how much of it is there.
render_mode cull_disabled, diffuse_lambert, specular_disabled;

uniform sampler2D macro_noise : filter_linear_mipmap, repeat_enable;
uniform sampler2D body_albedo : source_color, filter_linear_mipmap, repeat_enable;

varying float fall;
varying float across;

void vertex() {
	fall = UV2.x;
	across = UV.x * UV2.y;
	VERTEX += NORMAL * (1.0 - UV.x * UV.x) * mix(0.12, 0.5, fall);
}

vec3 glow(float hot) {
	vec3 color = mix(vec3(0.30, 0.012, 0.0), vec3(1.25, 0.13, 0.008), smoothstep(0.0, 0.45, hot));
	color = mix(color, vec3(1.9, 0.60, 0.07), smoothstep(0.35, 0.75, hot));
	return mix(color, vec3(2.2, 1.15, 0.26), smoothstep(0.80, 1.2, hot));
}

void fragment() {
	float slow = TIME * mix(0.16, 0.30, fall);
	float run = UV.y - slow;
	float side = 1.0 - abs(UV.x);
	float b = texture(macro_noise, vec2(across * 0.10, run * 0.13)).r;
	float fine = texture(macro_noise, vec2(across * 0.42 + b * 0.2, run * 0.30 + 0.3)).r;
	float there = COLOR.g - (1.0 - COLOR.g) * (b * 0.9 - 0.25);
	if (there < fine * 0.75 + b * 0.25 && COLOR.g < 0.995 || side < fall * (fine - 0.38) * 0.35) {
		discard;
	}
	vec4 crust = texture(body_albedo, vec2(across * 0.16, run * mix(0.34, 0.12, fall)) + b * 0.06);
	float cool = smoothstep(0.55, 0.0, side) * 0.6 + smoothstep(0.52, 0.38, b) * 0.35; // it sets along its banks first
	float hot = smoothstep(0.75, 0.20, crust.a + cool * 0.45 - 0.22) * 0.8 + (1.0 - cool) * 0.30 + fall * smoothstep(0.44, 0.62, fine) * 0.35;
	ALBEDO = crust.rgb * 0.7 * (1.0 - clamp(hot, 0.0, 1.0));
	EMISSION = glow(hot) * smoothstep(0.05, 0.35, hot) * 0.80;
	ROUGHNESS = 0.9;
}
