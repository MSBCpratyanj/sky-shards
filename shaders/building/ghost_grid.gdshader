shader_type spatial;
// Snapping feedback: projects the building's grid and the footprint of the part onto whatever
// surface lies inside this box, following the depth buffer (works on uneven ground).
render_mode unshaded, cull_front, depth_test_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform vec4 valid_color : source_color = vec4(0.08, 0.80, 1.0, 1.0);
uniform vec4 invalid_color : source_color = vec4(1.0, 0.16, 0.14, 1.0);
uniform float valid = 1.0;
uniform float fade = 1.0;
uniform mat4 to_local; // world to the grid of the building
uniform float tile = 3.0;
uniform vec2 size = vec2(1.5); // half the footprint

float box_distance(vec2 p, vec2 extent, float radius) {
	vec2 q = abs(p) - extent + radius;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radius;
}

void fragment() {
	float depth = textureLod(depth_tex, SCREEN_UV, 0.0).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(SCREEN_UV, depth) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, depth);
#endif
	vec4 view_pos = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	vec3 world = (INV_VIEW_MATRIX * vec4(view_pos.xyz / view_pos.w, 1.0)).xyz;
	vec3 at = (to_local * vec4(world, 1.0)).xyz;
	vec2 p = at.xz;

	float pixel = length(view_pos.xyz / view_pos.w) * 0.0016;
	vec2 to_line = (0.5 - abs(fract(p / tile) - 0.5)) * tile;
	float grid = 1.0 - smoothstep(0.012, 0.022 + pixel * 1.5, min(abs(to_line.x - tile * 0.5), abs(to_line.y - tile * 0.5)));
	grid *= smoothstep(tile * 1.5, tile * 0.5, length(p));

	float d = box_distance(p, size, 0.07);
	float frame = 1.0 - smoothstep(0.018, 0.034 + pixel, abs(d + 0.02));
	float halo = exp(-max(d, 0.0) * 6.0) * step(0.0, d);
	float corner = smoothstep(0.6, 0.85, min(abs(p.x) / size.x, abs(p.y) / size.y));
	float fill = step(d, 0.0) * (0.16 + 0.05 * sin(TIME * 4.0));

	float alpha = max(max(frame * (0.45 + corner * 0.55), grid * 0.5), fill + halo * 0.22);
	ALBEDO = mix(invalid_color.rgb, valid_color.rgb, valid) * (1.0 + frame * 0.5);
	ALPHA = clamp(alpha, 0.0, 1.0) * fade * smoothstep(3.2, 2.2, abs(at.y));
}
