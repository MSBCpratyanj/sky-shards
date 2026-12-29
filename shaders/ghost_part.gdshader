shader_type spatial;
// Placement hologram: bright edges, scanlines and a slow sweep. "valid" blends red to cyan.
render_mode unshaded, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 valid_color : source_color = vec4(0.08, 0.80, 1.0, 1.0);
uniform vec4 invalid_color : source_color = vec4(1.0, 0.16, 0.14, 1.0);
uniform float valid = 1.0;
uniform float fade = 1.0;

varying vec3 v_world;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 2.0);
	vec3 world_normal = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	float form = 0.55 + 0.30 * world_normal.y + 0.15 * world_normal.x;

	// Scanlines dissolve into a plain tone when they get thinner than a few pixels.
	float phase = v_world.y * 18.0 - TIME * 1.2;
	float clear = clamp(1.0 - fwidth(phase) * 1.6, 0.0, 1.0);
	float line = mix(0.5, smoothstep(0.25, 0.75, abs(fract(phase) * 2.0 - 1.0)), clear);
	float sweep = exp(-abs(fract(v_world.y * 0.35 - TIME * 0.35) - 0.5) * 22.0);

	vec3 color = mix(invalid_color.rgb, valid_color.rgb, valid);
	ALBEDO = color * (0.55 + form * 0.35 + COLOR.a * 0.5 + rim * 0.4 + sweep * 0.35);
	ALPHA = clamp(0.16 + form * 0.14 + line * 0.12 + rim * 0.25 + COLOR.a * 0.30 + sweep * 0.15, 0.0, 0.85) * fade;
}
