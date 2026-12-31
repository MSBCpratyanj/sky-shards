shader_type spatial;
// Stones, shards and heaps of the boss fights: colour in the vertices, alpha = how much it shines by itself.
// What shines a little is ice or glass: veins and a depth that moves with the eye. What does not is stone: grain.
render_mode cull_back;

varying vec3 spot;

float hash(vec3 p) {
	p = fract(p * 0.3183 + vec3(0.11, 0.17, 0.13));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	spot = VERTEX;
}

void fragment() {
	vec3 color = OUTPUT_IS_SRGB ? COLOR.rgb : pow(COLOR.rgb, vec3(2.2));
	float shine = COLOR.a;
	float clear = clamp(shine * 6.0, 0.0, 1.0) * (1.0 - smoothstep(0.55, 0.8, shine)); // ice and glass, not fire
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 inside = spot - (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz * 0.35; // as if one looked a little way in
	float cloud = noise(inside * vec3(2.6, 0.9, 2.6));
	float vein = 1.0 - smoothstep(0.0, 0.07, abs(noise(inside * vec3(3.4, 1.7, 3.4) + 7.0) - 0.5));
	vein *= smoothstep(0.52, 0.80, noise(inside * vec3(2.1, 1.3, 2.1) + 31.0)); // cracks that end somewhere, not a net
	vec3 ice = mix(color * 0.42, color, 0.25 + 0.75 * cloud) + color * vein * 0.2;
	float grain = 0.80 + 0.30 * noise(spot * 7.0) + 0.12 * noise(spot * 26.0);
	color = mix(color * mix(grain, 1.0, clamp(shine * 4.0, 0.0, 1.0)), ice, clear);
	ALBEDO = color;
	ROUGHNESS = mix(0.88, 0.18, clamp(shine * 3.0, 0.0, 1.0));
	SPECULAR = 0.45;
	EMISSION = color * (shine * mix(2.2, 1.1, clear) + edge * clamp(shine * 3.0, 0.0, 1.0) * 0.5 + vein * clear * 0.12);
	if (OUTPUT_IS_SRGB) { // no range above white there: keep the hue of what shines
		float most = max(max(EMISSION.r, EMISSION.g), max(EMISSION.b, 0.01));
		EMISSION *= min(1.0, 0.9 / most);
		ALBEDO *= 1.0 - 0.75 * smoothstep(0.5, 0.9, shine);
	}
}
