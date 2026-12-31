shader_type spatial;
// Small solid debris: splinters, pebbles, leaves and crystal pieces.
render_mode cull_disabled, shadows_disabled;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float roughness = 0.9;
uniform float glow = 0.0;

// The particle material only turns meshes around one axis, so tumble them here.
void vertex() {
	float id = float(INSTANCE_ID);
	vec3 axis = normalize(fract(sin(vec3(id * 12.99, id * 78.23, id * 37.72) + 1.3) * 43758.5) - 0.5 + vec3(0.001));
	float angle = INSTANCE_CUSTOM.x + id * 2.4;
	float c = cos(angle);
	float s = sin(angle);
	VERTEX = VERTEX * c + cross(axis, VERTEX) * s + axis * dot(axis, VERTEX) * (1.0 - c);
	NORMAL = NORMAL * c + cross(axis, NORMAL) * s + axis * dot(axis, NORMAL) * (1.0 - c);
}

void fragment() {
	vec3 surface = texture(albedo_tex, UV * 0.5).rgb;
	vec3 color = COLOR.rgb * mix(vec3(0.55), surface * 1.4, 0.75);
	ALBEDO = color;
	EMISSION = color * glow;
	ROUGHNESS = roughness;
	BACKLIGHT = color * 0.25;
}
