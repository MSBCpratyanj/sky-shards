// Lets the versions of a tree or stone for different distances melt into each other, tree by tree. Only with SEEN_RANGE
// defined (high and ultra, see Props.melting()): without it a whole group changes at once and nothing is discarded.
#ifdef SEEN_RANGE
uniform vec2 seen_between = vec2(-1000.0, 1000000.0); // metres from the camera
uniform float seen_blend = 8.0;

varying flat vec2 seen_part; // how much of it is there at the near end and at the far end

// If one part is 0 nothing of it is visible: then the caller lets all its triangles collapse.
vec2 seen_range(vec3 eye, vec3 root) {
	float away = distance(eye, root);
	return clamp(vec2(away - seen_between.x, seen_between.y - away) / seen_blend + 0.5, 0.0, 1.0);
}

// The version that goes and the one that comes use opposite points, so together they are always whole.
bool seen_hole(vec2 part, vec2 at) {
	float grain = fract(52.9829189 * fract(dot(at, vec2(0.06711056, 0.00583715))));
	return grain >= part.y || grain < 1.0 - part.x;
}
#endif
