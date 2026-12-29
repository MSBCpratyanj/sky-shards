shader_type spatial;
// The shield of the counting guardian: a thin shell of six-sided cells, brightest at its rim.
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_back;

uniform vec4 color : source_color = vec4(0.65, 0.55, 1.0, 1.0);
uniform float strength = 1.0;
uniform float hit = 0.0; // flares when a layer breaks

varying vec3 at;

void vertex() {
	at = VERTEX;
}

float cells(vec2 p) {
	const vec2 s = vec2(1.0, 1.7320508);
	vec4 c = floor(vec4(p, p - vec2(0.5, 1.0)) / s.xyxy) + 0.5;
	vec4 h = vec4(p - c.xy * s, p - (c.zw + 0.5) * s);
	vec2 q = abs(dot(h.xy, h.xy) < dot(h.zw, h.zw) ? h.xy : h.zw);
	return 0.5 - max(dot(q, s * 0.5), q.x);
}

void fragment() {
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2);
	vec3 n = normalize(at);
	vec2 p = vec2(atan(n.z, n.x) * 3.8197, asin(clamp(n.y, -1.0, 1.0)) * 4.2);
	float line = smoothstep(0.06, 0.01, cells(p));
	float sweep = smoothstep(0.86, 1.0, sin(n.y * 5.0 - TIME * 1.6));
	float a = edge * 0.55 + line * (0.10 + edge * 0.5 + sweep * 0.35) + hit * 0.5;
	ALBEDO = mix(color.rgb, vec3(1.0), edge * 0.25 + hit * 0.4) * 1.3;
	ALPHA = clamp(a * strength, 0.0, 1.0);
}
