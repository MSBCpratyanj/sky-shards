shader_type spatial;
// Water in the rooms of a dungeon: one sees into it from above, it shines a little, and rings run over it.
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled, diffuse_lambert, specular_schlick_ggx;

uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 deep : source_color = vec3(0.02, 0.16, 0.20);
uniform vec3 shine : source_color = vec3(0.2, 0.9, 0.9);
uniform float glow = 0.3;

varying vec3 spot;

void vertex() {
	spot = VERTEX;
}

void fragment() {
	vec2 p = spot.xz;
	vec2 bend = vec2(textureLod(noise, p * 0.05 + TIME * 0.012, 4.0).a, textureLod(noise, p * 0.05 - TIME * 0.010 + 0.5, 4.0).a) - 0.5;
	float a = textureLod(noise, p * 0.055 + bend * 0.25 + vec2(TIME * 0.012, TIME * 0.008), 3.2).a;
	float b = textureLod(noise, p * 0.075 - bend * 0.2 - vec2(TIME * 0.010, -TIME * 0.013), 3.2).a;
	float web = smoothstep(0.045, 0.0, abs(a - b)) * smoothstep(0.30, 0.55, a);
	vec3 up = normalize((VIEW_MATRIX * vec4((a - 0.5) * 0.8, 1.0, (b - 0.5) * 0.8, 0.0)).xyz);
	float grazing = pow(1.0 - clamp(abs(dot(up, VIEW)), 0.0, 1.0), 3.0);
	NORMAL = FRONT_FACING ? up : -up;
	ALBEDO = mix(deep, shine * 0.45, grazing * 0.6);
	EMISSION = shine * shine * (web * 0.55 + grazing * 0.30 + 0.05) * glow;
	ROUGHNESS = 0.08;
	SPECULAR = 0.6;
	ALPHA = clamp(0.55 + 0.4 * grazing + web * 0.3, 0.0, 0.97);
}
