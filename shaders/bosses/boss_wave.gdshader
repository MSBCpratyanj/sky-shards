shader_type spatial;
// A low wave of sand, fire or ice that runs over the floor of a boss court. The mesh is a ring of radius 1; UV.x is how
// far a point lies before or behind the front in metres, UV.y the way around.
render_mode cull_disabled, shadows_disabled, depth_draw_opaque, diffuse_burley, specular_disabled;

uniform vec4 low_color : source_color = vec4(0.85, 0.65, 0.4, 1.0);
uniform vec4 high_color : source_color = vec4(1.0, 0.9, 0.65, 1.0);
uniform float shine = 0.3;
uniform float reach = 1.0;

varying float up;
varying float along;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	float lumps = noise(vec2(UV.y * 60.0, TIME * 2.5)) * 0.6 + noise(vec2(UV.y * 150.0, -TIME * 4.0)) * 0.4;
	up = VERTEX.y;
	along = UV.x;
	VERTEX.xz *= max(reach + UV.x + (lumps - 0.5) * 0.35 * step(0.05, up), 0.02) / max(reach, 0.05);
	VERTEX.y *= 0.55 + 0.9 * lumps;
	NORMAL = normalize(vec3(VERTEX.x * 0.8, 0.8, VERTEX.z * 0.8));
}

void fragment() {
	float grain = noise(vec2(UV.y * 340.0, UV.x * 9.0 - TIME * 5.0));
	float tip = smoothstep(0.22, 0.55, up + grain * 0.16);
	vec3 color = mix(low_color.rgb, high_color.rgb, tip) * (0.82 + 0.3 * grain);
	float thin = smoothstep(-1.5, -0.4, along + grain * 0.5);
	if (thin < 0.35 + 0.4 * grain) {
		discard;
	}
	ALBEDO = color;
	ROUGHNESS = 0.95;
	EMISSION = color * shine * (0.35 + tip);
}
