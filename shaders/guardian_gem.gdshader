shader_type spatial;
// Crystals of the guardians: as prop_crystal, but without values of its own for each thing, and able
// to turn from the colour of anger (COLOR) to `calm_color`. COLOR.a = how much it turns.

global uniform float night_amount;

uniform sampler2D crystal_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 calm_color : source_color = vec3(0.35, 1.0, 0.95);
uniform float calm = 0.0;
uniform float glow = 1.0;
uniform float life = 1.0;
uniform float pulse = 0.0;

varying vec3 rest;
varying vec3 seen;

void vertex() {
	rest = CUSTOM0.xyz;
	seen = NORMAL;
}

vec2 flatten(vec3 p, vec3 n) {
	vec3 side = normalize(vec3(n.z, 0.001, -n.x) + 0.0001);
	return vec2(dot(p, side), p.y + dot(p.xz, n.xz) * 0.35);
}

void fragment() {
	vec3 n = normalize(seen);
	vec3 ray = -normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz) * 0.8;
	vec3 tint = mix(OUTPUT_IS_SRGB ? COLOR.rgb : pow(COLOR.rgb, vec3(2.2)), calm_color, calm * COLOR.a);
	float near_layer = texture(crystal_albedo, flatten(rest + ray * 0.10, n) * 0.75).g;
	float far_layer = texture(crystal_albedo, flatten(rest + ray * 0.34, n).yx * 0.55 + 0.4).g;
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fresnel = pow(1.0 - facing, 3.0);
	float edge = smoothstep(0.40, 0.49, abs(UV.x - 0.5)) + smoothstep(0.93, 1.0, UV.y) * 0.5;
	float core = far_layer * far_layer * facing;
	vec3 deep = tint * tint * 0.55 + tint * 0.12;
	vec3 body = mix(deep, tint, clamp(UV.y * 0.75 + near_layer * 0.45 - 0.15, 0.0, 1.0));
	ALBEDO = (body * mix(0.6, 1.15, near_layer) + tint * edge * 0.25) * mix(0.55, 1.0, life);
	ROUGHNESS = mix(0.10, 0.28, near_layer);
	SPECULAR = 0.75;
	vec3 light = tint * (0.10 + core * 0.9 + UV.y * 0.16) + mix(tint, vec3(1.0), 0.30) * (fresnel * 0.35 + edge * 0.25);
	EMISSION = light * glow * mix(0.18, 1.0, life) * (0.9 + 0.1 * sin(TIME * 1.3 + rest.x * 4.0)) * (1.0 + pulse * 1.5) * mix(0.8, 1.7, night_amount);
	AO = mix(0.5, 1.0, smoothstep(0.0, 0.25, UV.y));
}
