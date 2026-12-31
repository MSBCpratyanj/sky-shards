shader_type canvas_item;
// The sky behind the islands of the map: dark blue, soft clouds that move with the map, a few stars.

uniform sampler2D noise_map : filter_linear_mipmap, repeat_enable;
uniform vec2 area = vec2(1280.0, 720.0);
uniform vec2 focus = vec2(0.0);
uniform float zoom = 0.5; // points of the screen for each metre

float star(vec2 at, float size) {
	vec2 cell = floor(at / size);
	float luck = fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
	vec2 spot = (cell + 0.2 + 0.6 * vec2(fract(luck * 57.3), fract(luck * 91.7))) * size;
	return step(0.82, luck) * smoothstep(1.5, 0.4, length(at - spot)) * (0.35 + 0.65 * fract(luck * 13.1));
}

void fragment() {
	vec2 screen = (UV - 0.5) * area;
	vec2 world = focus + screen / zoom;
	// Clouds keep a useful size at every zoom: two sizes that fade into each other.
	float level = log2(max(zoom, 0.05) / 0.35) * 0.5;
	float share = fract(level);
	float big = exp2(-2.0 * floor(level)) ;
	vec2 calm = vec2(TIME * 0.0011, 0.0);
	vec2 p = world * vec2(0.00042, 0.00066) / big;
	float near = textureLod(noise_map, p + calm, 2.0).r * 0.6 + textureLod(noise_map, p * 2.7 + 0.3 - calm, 2.0).r * 0.4;
	vec2 q = p * 4.0;
	float other = textureLod(noise_map, q + calm, 2.0).r * 0.6 + textureLod(noise_map, q * 2.7 + 0.3 - calm, 2.0).r * 0.4;
	float cloud = smoothstep(0.40, 0.82, mix(near, other, share));

	float out_ = length(screen / area.y);
	vec3 color = mix(vec3(0.115, 0.185, 0.345), vec3(0.040, 0.060, 0.140), smoothstep(0.05, 0.95, out_));
	color += vec3(0.20, 0.10, 0.06) * smoothstep(0.1, 0.9, UV.y) * 0.28;
	color += vec3(0.75, 0.85, 1.0) * star(screen + focus * 0.05, 34.0) * (1.0 - cloud) * 0.55;
	color = mix(color, vec3(0.34, 0.43, 0.66), cloud * 0.34);
	color = mix(color, vec3(0.80, 0.68, 0.66), smoothstep(0.55, 1.0, cloud) * 0.13);
	COLOR = vec4(color, 1.0);
}
