shader_type spatial;
// The light behind a weapon or a shot. UV.x runs from now (0) to the oldest place (1), UV.y across it.
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled, fog_disabled;

uniform vec4 color : source_color = vec4(0.45, 0.95, 1.0, 1.0);
uniform float strength = 1.0;
uniform float rim = 1.0; // 1 = brightest along the tip (UV.y = 1), 0 = in the middle

void fragment() {
	float middle = 1.0 - abs(UV.y * 2.0 - 1.0);
	float across = mix(middle, UV.y * smoothstep(1.0, 0.93, UV.y), rim);
	float age = clamp(1.0 - UV.x, 0.0, 1.0);
	float line = smoothstep(0.70, 0.92, across) * age;
	ALBEDO = mix(color.rgb * 1.9, vec3(1.0), line * 0.55);
	ALPHA = clamp((pow(across, 1.7) * age * 0.85 + line * 1.0) * strength * color.a, 0.0, 1.0);
}
