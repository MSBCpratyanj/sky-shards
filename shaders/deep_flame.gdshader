shader_type spatial;
// Flames of braziers in the dungeons: upright quads that turn to the camera, tongues of fire from moving noise.
// INSTANCE_CUSTOM: x = seed, y = how much it burns (0 = out).
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D noise : filter_linear_mipmap, repeat_enable; // a = height
uniform vec3 inner : source_color = vec3(1.0, 0.86, 0.5);
uniform vec3 outer : source_color = vec3(1.0, 0.38, 0.08);

varying flat vec2 seed;

void vertex() {
	seed = INSTANCE_CUSTOM.xy;
	vec3 at = MODEL_MATRIX[3].xyz;
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[3].xyz - at));
	float size = length(MODEL_MATRIX[1].xyz) * (0.35 + 0.65 * seed.y);
	vec3 p = at + (side * VERTEX.x + vec3(0.0, VERTEX.y, 0.0)) * size;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0);
}

void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y); // y up from the bowl
	float t = TIME * 0.9 + seed.x * 17.0;
	float a = texture(noise, vec2(UV.x * 0.32 + seed.x, p.y * 0.26 + t * 0.55)).a;
	float b = texture(noise, vec2(UV.x * 0.62 - seed.x * 3.0, p.y * 0.42 + t * 0.85)).a;
	p.x += (a - 0.5) * 0.9 * p.y;
	float wide = 0.62 * sqrt(clamp(p.y * 5.0, 0.0, 1.0)) * (1.0 - p.y * 0.82);
	float body = 1.0 - smoothstep(wide * 0.35, wide, abs(p.x));
	float lick = body * smoothstep(0.0, 0.42, 1.12 - p.y * 1.15 - (1.0 - b) * 0.75 * p.y);
	float halo = pow(max(1.0 - length(vec2(p.x, (p.y - 0.28) * 1.4)), 0.0), 2.0);
	float hot = smoothstep(0.35, 1.0, lick) * (1.0 - p.y * 0.55);
	ALBEDO = mix(outer * outer * 1.2, inner * 0.95, hot);
	ALPHA = clamp(lick * 0.80 + halo * 0.14, 0.0, 1.0) * step(0.02, seed.y);
}
