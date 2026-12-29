// Wind shared by bark, leaves and small plants. `wind` is set by atmosphere.gd:
// xy = direction on the xz plane, z = strength.
global uniform vec3 wind;

// Sway of a whole plant in world space. `root` is its foot, `height` the vertex height above it.
// Bark and leaves call this with the same values, so they stay attached.
vec3 plant_sway(vec3 root, float height, float softness) {
	float phase = dot(root.xz, wind.xy) * 0.35 - TIME * 1.1;
	float gust = 0.55 + 0.3 * sin(phase) + 0.15 * sin(phase * 2.7 + 1.3);
	float swing = gust + 0.25 * sin(TIME * 2.3 + root.x * 1.7 + root.z);
	float bend = height * height * softness * wind.z * swing;
	return vec3(wind.x * bend, -abs(bend) * 0.15, wind.y * bend);
}

vec3 leaf_flutter(vec3 at, float amount) {
	vec3 t = vec3(3.1, 3.9, 3.4) * TIME + at.zxy * 2.6 + at.y;
	return sin(t) * amount * (0.4 + 0.6 * wind.z);
}
