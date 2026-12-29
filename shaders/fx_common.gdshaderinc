// Camera facing particle quad that keeps the particle's size and turn (radians).
mat4 billboard(mat4 view, mat4 inv_view, mat4 model, float angle) {
	float size = length(model[1].xyz);
	float c = cos(angle);
	float s = sin(angle);
	vec4 right = inv_view[0] * c + inv_view[1] * s;
	vec4 up = inv_view[1] * c - inv_view[0] * s;
	return view * mat4(right * size, up * size, inv_view[2] * size, model[3]);
}
