// Shared by the building part shaders. Vertex data is described in part_builder.gd.

vec3 part_hash(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.xxy + p.yxx) * p.zyx);
}

// Different for every part (by where it stands) and for every piece of it (tone).
vec3 part_seed(mat4 model, float tone) {
	return part_hash(round(vec3(model[3].x, 0.0, model[3].z) * 2.0) + vec3(17.0 + tone * 311.0, 131.0, 59.0 + tone * 97.0));
}
