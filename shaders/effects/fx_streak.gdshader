shader_type spatial;
// Air that rushes past a mount: a thin line that fades at both ends. The particle turns it along its way.
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, cull_disabled, fog_disabled, skip_vertex_transform;

uniform vec4 color : source_color = vec4(0.85, 0.95, 1.0, 1.0);

varying float near;

// It lies along its way through the world and turns its broad side to the camera, so all lines run to one point ahead.
void vertex() {
	vec3 middle = MODEL_MATRIX[3].xyz;
	vec3 to_eye = CAMERA_POSITION_WORLD - middle;
	vec3 across = cross(normalize(MODEL_MATRIX[1].xyz), to_eye);
	across = length(across) > 0.001 ? normalize(across) : MODEL_MATRIX[0].xyz;
	vec3 at = middle + MODEL_MATRIX[1].xyz * VERTEX.y + across * length(MODEL_MATRIX[0].xyz) * VERTEX.x;
	near = smoothstep(1.2, 3.5, distance(at, CAMERA_POSITION_WORLD));
	VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	float side = 1.0 - abs(UV.x * 2.0 - 1.0);
	float along = smoothstep(0.0, 0.35, UV.y) * smoothstep(1.0, 0.45, UV.y);
	ALBEDO = mix(color.rgb, vec3(1.0), 0.45) * 1.35;
	ALPHA = clamp(side * along * COLOR.a * near * 0.8, 0.0, 1.0);
}
