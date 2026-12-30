shader_type spatial;
// A beam of light between two points: a strip that turns around its long side (z, one metre) to the camera.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 color : source_color = vec3(1.0, 0.8, 0.45);
uniform float wide = 0.34;
uniform float strength = 1.0;

varying float far;

void vertex() {
	vec3 along = normalize(MODEL_MATRIX[2].xyz);
	vec3 at = (MODEL_MATRIX * vec4(0.0, 0.0, VERTEX.z, 1.0)).xyz;
	vec3 side = normalize(cross(along, INV_VIEW_MATRIX[3].xyz - at));
	far = VERTEX.z * length(MODEL_MATRIX[2].xyz);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at + side * VERTEX.x * wide, 1.0);
}

void fragment() {
	float d = abs(UV.x * 2.0 - 1.0);
	float dust = texture(noise, vec2(UV.x * 0.3, far * 0.11 - TIME * 0.09)).a;
	float core = smoothstep(0.20, 0.06, d);
	float halo = pow(1.0 - d, 2.6);
	ALBEDO = mix(color * 1.2, vec3(1.0), core * 0.75);
	ALPHA = clamp((core * 0.9 + halo * (0.22 + 0.5 * dust)) * strength, 0.0, 1.0);
}
