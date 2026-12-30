shader_type spatial;
// Stones, shards and heaps of the boss fights: colour in the vertices, alpha = how much it shines by itself.
render_mode cull_back;

varying float height;

void vertex() {
	height = VERTEX.y;
}

void fragment() {
	vec3 color = OUTPUT_IS_SRGB ? COLOR.rgb : pow(COLOR.rgb, vec3(2.2));
	float shine = COLOR.a;
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = color;
	ROUGHNESS = mix(0.88, 0.22, clamp(shine * 3.0, 0.0, 1.0));
	SPECULAR = 0.4;
	EMISSION = color * (shine * 2.2 + edge * clamp(shine * 3.0, 0.0, 1.0) * 0.6);
}
