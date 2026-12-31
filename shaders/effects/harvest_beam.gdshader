shader_type spatial;
// The beam of the harvest tool: a ribbon along -z from 0 to 1 that turns towards the camera. UV.x = across, UV.y = along.
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled, world_vertex_coords;

uniform vec4 color : source_color = vec4(0.37, 0.94, 0.92, 1.0);
uniform float width = 0.11; // half of it, in metres
uniform float power = 1.0;

varying float metres;

void vertex() {
	vec3 from = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 to = (MODEL_MATRIX * vec4(0.0, 0.0, -1.0, 1.0)).xyz;
	metres = distance(from, to);
	vec3 way = (to - from) / max(metres, 0.001);
	vec3 at = mix(from, to, UV.y);
	vec3 side = normalize(cross(way, at - CAMERA_POSITION_WORLD));
	vec3 up = cross(side, way);
	float loose = sin(UV.y * 3.14159); // it only sways between its ends
	float run = UV.y * metres;
	at += (side * sin(run * 5.0 - TIME * 17.0) + up * cos(run * 4.1 - TIME * 13.0)) * 0.022 * loose;
	at += side * (UV.x - 0.5) * 2.0 * width * mix(0.65, 1.0, UV.y);
	VERTEX = at;
}

void fragment() {
	float off = abs(UV.x - 0.5) * 2.0;
	float run = UV.y * metres;
	float pulse = 0.72 + 0.28 * sin(run * 14.0 + TIME * 26.0); // towards the tool
	float glow = pow(1.0 - off, 2.2) * 0.55;
	float core = smoothstep(0.22, 0.05, off);
	// A thread that winds around the core.
	float thread = smoothstep(0.10, 0.02, abs((UV.x - 0.5) * 2.0 - 0.34 * sin(run * 11.0 + TIME * 20.0)));
	ALBEDO = (color.rgb * (glow * pulse + thread * 0.7) + mix(color.rgb, vec3(1.0), 0.75) * core * (0.75 + 0.25 * pulse)) * power;
	ALPHA = clamp(glow + core + thread, 0.0, 1.0) * power;
}
