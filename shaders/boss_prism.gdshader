shader_type spatial;
// The prisms of Facet: solid glass that throws the light back in colours which change with the place one looks from.
// It knows all values of creature.gdshader, so the rig can light it, flash it and let it turn into light.
render_mode cull_disabled;

global uniform float night_amount;

uniform sampler2D albedo_map : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D orm_map : filter_linear_mipmap;
uniform mat3 tint = mat3(1.0);
uniform float glow = 1.0;
uniform vec4 flash : source_color = vec4(1.0, 0.3, 0.25, 0.0);
uniform float fade = 0.0;
uniform float dissolve = 0.0;
uniform vec4 light_color : source_color = vec4(1.0, 0.85, 0.6, 1.0);
uniform float real = 1.0; // 0 = only an image of it: paler, and one sees through it a little

vec3 spectrum(float t) {
	return clamp(vec3(0.5) + 0.62 * cos(6.2832 * (vec3(0.0, 0.33, 0.67) + t)), 0.0, 1.0);
}

float patch_noise(vec3 at) {
	vec3 cell = floor(at);
	vec3 f = fract(at);
	f = f * f * (3.0 - 2.0 * f);
	vec4 n = vec4(cell.x + cell.y * 57.0 + cell.z * 113.0) + vec4(0.0, 57.0, 113.0, 170.0);
	vec4 low = fract(sin(n) * 43758.5453);
	vec4 high = fract(sin(n + 1.0) * 43758.5453);
	vec4 x = mix(low, high, f.x);
	return mix(mix(x.x, x.y, f.y), mix(x.z, x.w, f.y), f.z);
}

void fragment() {
	float grain = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));
	float ember = 0.0;
	if (dissolve > 0.0) {
		vec3 place = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
		float left = patch_noise(place * 5.0) * 0.6 + patch_noise(place * 14.0) * 0.4 - dissolve * 1.12 + 0.06;
		if (left < 0.0) {
			discard;
		}
		ember = smoothstep(0.14, 0.0, left) * min(dissolve * 6.0, 1.0);
	}
	if (grain < max(fade, (1.0 - real) * 0.34)) {
		discard;
	}
	vec4 skin = texture(albedo_map, UV);
	vec3 orm = texture(orm_map, UV).rgb;
	vec3 n = normalize(NORMAL);
	float face = clamp(abs(dot(n, VIEW)), 0.0, 1.0);
	vec3 up = (INV_VIEW_MATRIX * vec4(n, 0.0)).xyz;
	vec3 color = max(tint * skin.rgb, vec3(0.0));
	float metal = orm.b;
	float glass = (1.0 - metal) * smoothstep(0.55, 0.25, orm.g); // the dark collars are not glass
	vec3 bent = spectrum(face * 1.35 + up.y * 0.45 + up.x * 0.30 + dot(color, vec3(0.5, 0.2, -0.4)));
	float rim = pow(1.0 - face, 2.2);
	vec3 inside = mix(color, color * 0.35 + bent * 0.75, 0.42);
	inside = max(mix(vec3(dot(inside, vec3(0.33))), inside, 1.45), vec3(0.0)) * 0.68; // deep like stained glass
	color = mix(color * 0.9, inside, glass);
	color = mix(color, vec3(dot(color, vec3(0.33))) * vec3(0.86, 0.96, 1.1), (1.0 - real) * 0.62);
	ALBEDO = mix(color, flash.rgb, flash.a * 0.6);
	AO = mix(0.6, 1.0, orm.r);
	AO_LIGHT_AFFECT = 0.2;
	ROUGHNESS = mix(orm.g, 0.10, glass);
	METALLIC = metal;
	SPECULAR = mix(0.45, 0.75, glass);
	NORMAL_MAP = texture(normal_map, UV).xyz;
	NORMAL_MAP_DEPTH = mix(1.0, 0.45, glass);
	vec3 lit = skin.rgb * skin.a * glow * mix(1.5, 3.0, night_amount);
	lit += (bent * (0.06 + 0.42 * rim) + color * 0.12) * glass * (0.55 + 0.45 * glow);
	EMISSION = lit + flash.rgb * flash.a * 0.5 + light_color.rgb * (ember * 1.5 + dissolve * 0.22);
}
