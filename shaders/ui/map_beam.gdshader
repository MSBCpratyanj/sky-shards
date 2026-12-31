shader_type spatial;
// The light over a place that the player follows (scripts/ui/map/map_beam.gd). Mixed and not added, so that it is seen before
// a bright sky too. The mesh is 90 m high around its middle.
render_mode blend_mix, unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 color : source_color = vec3(1.0, 0.62, 0.26);
uniform float strength = 1.0;

varying float up; // 0 at the ground, 1 at the top

void vertex() {
	up = VERTEX.y / 90.0 + 0.5;
}

void fragment() {
	float middle = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float core = pow(middle, 7.0);
	float drift = 0.90 + 0.10 * sin(up * 60.0 - TIME * 2.2);
	ALBEDO = mix(color, vec3(1.0, 0.97, 0.90), core * 0.40);
	ALPHA = (pow(middle, 1.5) * 0.62 + core * 0.36) * smoothstep(1.0, 0.30, up) * drift * strength;
}
