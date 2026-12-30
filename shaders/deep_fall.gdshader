shader_type spatial;
// Sand, water, snow or glowing rock that runs down in a curtain. UV in metres, x across and y down; COLOR.r is 0 at its
// side edges, COLOR.g 0 at its ends.
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled, diffuse_lambert_wrap, specular_disabled;

uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 color : source_color = vec3(0.9, 0.7, 0.42);
uniform float glow = 0.25;
uniform float speed = 2.4;
uniform float thick = 0.85;

void fragment() {
	float fast = texture(noise, vec2(UV.x * 0.9, UV.y * 0.10 - TIME * speed * 0.10)).a;
	float slow = texture(noise, vec2(UV.x * 0.35 + 0.4, UV.y * 0.05 - TIME * speed * 0.06)).a;
	float strand = smoothstep(0.30, 0.78, fast * 0.65 + slow * 0.55);
	ALBEDO = color * (0.6 + 0.65 * strand);
	EMISSION = color * glow * (0.4 + strand);
	ALPHA = smoothstep(0.0, 0.5, COLOR.r + (strand - 0.6) * 0.5) * COLOR.g * mix(0.35, 1.0, strand) * thick;
}
