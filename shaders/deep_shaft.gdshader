shader_type spatial;
// Light that falls through the air of a dungeon: a cone, soft at its edges and thinner towards its end (UV.y).
render_mode unshaded, blend_add, cull_back, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 color : source_color = vec3(1.0, 0.8, 0.5);
uniform float strength = 0.4;

void fragment() {
	float middle = clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
	float dust = texture(noise, vec2(UV.x * 1.0, UV.y * 0.35 - TIME * 0.012)).a * 0.6 + texture(noise, vec2(UV.x * 2.0 + 0.3, UV.y * 0.22 + TIME * 0.02)).a * 0.4;
	ALBEDO = color;
	ALPHA = pow(middle, 2.2) * smoothstep(0.0, 0.7, 1.0 - UV.y) * smoothstep(0.0, 0.04, UV.y) * (0.45 + 0.75 * dust) * strength * smoothstep(0.6, 4.0, -VERTEX.z);
}
