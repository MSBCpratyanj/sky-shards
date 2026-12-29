shader_type canvas_item;
// Behind the pause menu: blurs the game and darkens it, more so on the left where the menu sits.
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float blur : hint_range(0.0, 1.0) = 1.0;
uniform float dim : hint_range(0.0, 1.0) = 1.0;
uniform vec3 ink : source_color = vec3(0.04, 0.05, 0.1);

void fragment() {
	vec3 c = textureLod(screen, SCREEN_UV, 0.0).rgb;
	if (blur > 0.01) {
		float lod = blur * 3.0;
		vec2 step_uv = SCREEN_PIXEL_SIZE * exp2(lod);
		c = textureLod(screen, SCREEN_UV, lod).rgb * 0.2;
		for (int i = 0; i < 8; i++) {
			float a = float(i) * 0.7854;
			vec2 at = SCREEN_UV + vec2(cos(a), sin(a)) * step_uv * (i % 2 == 0 ? 1.0 : 1.9);
			c += textureLod(screen, at, lod).rgb * 0.1;
		}
	}
	float left = 1.0 - smoothstep(0.05, 0.7, UV.x);
	float grey = dot(c, vec3(0.3, 0.6, 0.1));
	c = max(mix(vec3(grey), c, 1.0 + 0.3 * blur), 0.0);
	c = mix(c, ink, dim * (0.1 + 0.25 * blur + 0.62 * left * (1.0 - 0.35 * blur)));
	COLOR = vec4(c, 1.0);
}
