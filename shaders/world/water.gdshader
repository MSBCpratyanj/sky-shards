shader_type spatial;
// Still water of ponds and basins: opaque, so it costs little. Rings run outwards; the shore is lighter.
render_mode diffuse_lambert, specular_schlick_ggx;

global uniform float night_amount;
uniform vec4 deep : source_color = vec4(0.05, 0.30, 0.42, 1.0);
uniform vec4 shallow : source_color = vec4(0.25, 0.85, 0.85, 1.0);
uniform float glow = 0.25;

varying vec2 flat_pos;

void vertex() {
	flat_pos = VERTEX.xz;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = sin(flat_pos.x * 3.1 + TIME * 0.8) + sin(flat_pos.y * 3.7 - TIME * 0.7) + sin((flat_pos.x + flat_pos.y) * 2.3 + TIME * 1.1);
	float ripple = sin(r * 26.0 - TIME * 1.6 + a) * 0.5 + 0.5;
	float line = smoothstep(0.86, 1.0, ripple) * (1.0 - smoothstep(0.6, 1.0, r));
	vec3 color = mix(deep.rgb, shallow.rgb, smoothstep(0.35, 1.0, r + a * 0.05) + line * 0.35);
	ALBEDO = color;
	EMISSION = shallow.rgb * (glow * (0.25 + line)) * mix(0.6, 1.5, night_amount);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(cos(flat_pos.x * 3.1 + TIME * 0.8), 0.0, cos(flat_pos.y * 3.7 - TIME * 0.7), 0.0)).xyz * 0.05);
	ROUGHNESS = 0.12;
	SPECULAR = 0.6;
}
