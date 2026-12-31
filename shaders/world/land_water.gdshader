shader_type spatial;
// Lakes and ponds of the large islands. Opaque: UV.x is the depth in metres, so the ground under it is painted, not seen.
render_mode diffuse_lambert, specular_schlick_ggx;

global uniform float night_amount;
uniform sampler2D macro_noise : filter_linear_mipmap, repeat_enable;
uniform vec3 deep : source_color = vec3(0.03, 0.19, 0.30);
uniform vec3 middle : source_color = vec3(0.06, 0.42, 0.50);
uniform vec3 shore : source_color = vec3(0.42, 0.72, 0.66);
uniform float cave = 0.0; // 1 = no sky above it, a faint light of its own
uniform float murk = 1.0; // less: clear water, whose colour changes slowly with the depth
uniform float reef = 0.0; // dark patches of coral on a pale floor
uniform float mirror = 0.0; // 1 = still and bright like a mirror
uniform float spoiled = 0.0; // 1 = corrupted water, see restoration.gd

varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 a = textureLod(macro_noise, at.xz * 0.11 + vec2(TIME * 0.011, TIME * 0.007), 0.0).rg;
	vec2 b = textureLod(macro_noise, at.zx * 0.23 - vec2(TIME * 0.013, -TIME * 0.009), 0.0).rg;
	vec2 slope = vec2(dFdx(a.x + b.x), dFdy(a.x + b.x));
	float wave = a.r + b.r - 1.0;
	float depth = UV.x + wave * 0.12;
	float tone = depth * murk;
	vec3 color = mix(shore, middle, smoothstep(0.05, 0.55, tone));
	color = mix(color, deep, smoothstep(0.5, 1.35, tone));
	if (reef > 0.0) {
		float heads = textureLod(macro_noise, at.xz * 0.045 + slope * 0.6, 0.0).r + (textureLod(macro_noise, at.xz * 0.19, 0.0).r - 0.5) * 0.5;
		color = mix(color, color * vec3(0.42, 0.50, 0.62), smoothstep(0.54, 0.66, heads) * smoothstep(0.35, 1.2, depth) * reef);
	}
	float rim = smoothstep(0.13, 0.03, abs(depth - 0.10 - 0.05 * sin(TIME * 0.7 + a.r * 9.0)));
	color = mix(color, vec3(0.86, 0.95, 0.94), rim * 0.55);
	color = mix(color, vec3(0.30, 0.16, 0.36) * (0.7 + wave), spoiled);
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = color;
	vec3 up = vec3(wave * 0.16 + (a.r - 0.5) * 0.12, 1.0, (b.r - 0.5) * 0.18);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(up), 0.0)).xyz);
	ROUGHNESS = 0.10;
	SPECULAR = mix(0.75, 0.35, facing);
	NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, mirror * 0.85));
	METALLIC = mirror * 0.72;
	ROUGHNESS = mix(ROUGHNESS, 0.04, mirror);
	ROUGHNESS = mix(ROUGHNESS, 0.45, cave);
	SPECULAR *= 1.0 - 0.8 * cave;
	EMISSION = color * 0.05 * night_amount + vec3(0.75, 0.9, 1.0) * smoothstep(0.42, 0.62, wave) * 0.10 * (1.0 - night_amount) * (1.0 - cave) + mix(deep, middle, 0.5) * 0.35 * cave;
}
