shader_type spatial;
// The explorer: one material for the whole skinned mesh. Vertex layout: scripts/player/player_mesh.gd.

global uniform float night_amount;

uniform sampler2D cloth_albedo : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D cloth_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D cloth_orm : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D shell_albedo : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D shell_orm : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float tiles_per_metre = 8.0;
uniform float opacity : hint_range(0.0, 1.0) = 1.0;

varying vec3 tint;
varying flat vec4 surface; // roughness, metallic, kind, glow

void vertex() {
	tint = OUTPUT_IS_SRGB ? COLOR.rgb : pow(COLOR.rgb, vec3(2.2)); // Compatibility lights in sRGB.
	float packed = CUSTOM0.x + 0.5;
	surface = vec4(floor(mod(packed, 64.0)) / 63.0, floor(mod(packed / 64.0, 4.0)) / 3.0,
		floor(mod(packed / 256.0, 4.0)) / 2.0, floor(packed / 1024.0) / 15.0);
}

// A pressed seam: x = height, y = how much of it is inside the groove.
vec2 seam(float distance_to_seam, float along) {
	float width = max(fwidth(distance_to_seam), 0.0012);
	float groove = 1.0 - smoothstep(0.0008, 0.0008 + width * 1.6, distance_to_seam);
	float piping = smoothstep(0.010, 0.004, distance_to_seam);
	return vec2(piping * 0.0009 - groove * 0.0016, groove * clamp(0.0022 / width, 0.25, 1.0));
}

// Two rows of dashes beside a cloth seam.
float stitches(float distance_to_seam, float along) {
	float row = 1.0 - smoothstep(0.0005, 0.0013, abs(distance_to_seam - 0.0062));
	float fade = clamp(1.6 - fwidth(distance_to_seam) * 900.0, 0.0, 1.0);
	return row * step(0.35, fract(along * 130.0)) * fade;
}

vec3 bump(vec3 normal, vec3 position, float height) {
	vec3 dx = dFdx(position);
	vec3 dy = dFdy(position);
	vec3 r1 = cross(dy, normal);
	vec3 r2 = cross(normal, dx);
	float det = dot(dx, r1);
	vec3 gradient = sign(det) * (dFdx(height) * r1 + dFdy(height) * r2);
	return normalize(abs(det) * normal - gradient);
}

// A small painted sky for the visor, so the glass reads as glass on every renderer.
vec3 painted_sky(vec3 dir) {
	vec3 zenith = mix(vec3(0.16, 0.20, 0.55), vec3(0.02, 0.03, 0.10), night_amount);
	vec3 horizon = mix(vec3(1.0, 0.58, 0.42), vec3(0.16, 0.12, 0.32), night_amount);
	vec3 ground = mix(vec3(0.05, 0.20, 0.22), vec3(0.01, 0.03, 0.06), night_amount);
	vec3 sky = mix(horizon, zenith, smoothstep(0.02, 0.55, dir.y));
	sky = mix(ground, sky, smoothstep(-0.10, 0.03, dir.y));
	// Soft cloud streaks.
	float streak = sin(dir.x * 7.0 + dir.y * 21.0) * sin(dir.z * 6.0 - dir.y * 13.0);
	return sky + horizon * 0.35 * smoothstep(0.35, 0.9, streak) * smoothstep(0.05, 0.25, dir.y);
}

void fragment() {
	if (opacity < 0.999) {
		float noise = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));
		if (noise >= opacity) {
			discard;
		}
	}
	vec2 uv = UV * tiles_per_metre;
	float cloth = step(0.25, surface.z) * step(surface.z, 0.75);
	float glass = step(0.75, surface.z);

	vec3 weave = texture(cloth_albedo, uv).rgb;
	vec3 weave_orm = texture(cloth_orm, uv).rgb;
	float mottle = texture(cloth_albedo, UV * 1.7 + 0.37).g; // Large soft stains.
	vec3 scuffs = texture(shell_albedo, UV * 3.1 + 0.13).rgb;
	float smudge = texture(shell_orm, UV * 2.3).g;

	vec2 vertical = seam(UV2.x, UV.y) * (1.0 - glass);
	vec2 across = seam(UV2.y, UV.x) * (1.0 - glass);
	float groove = max(vertical.y, across.y);
	float thread = max(stitches(UV2.x, UV.y), stitches(UV2.y, UV.x)) * cloth;

	vec3 albedo = tint;
	albedo *= mix(vec3(1.0), mix(vec3(1.0), weave * 1.12, 0.6), cloth);
	albedo *= mix(1.0, 0.94 + 0.07 * smoothstep(0.80, 0.96, mottle), cloth);
	albedo *= mix(1.0, 0.86 + 0.18 * scuffs.g, (1.0 - cloth) * (1.0 - glass));
	albedo = mix(albedo, albedo * 1.5 + 0.03, thread * 0.55);
	albedo *= 1.0 - 0.6 * groove;

	float roughness = surface.x + (smudge - 0.4) * 0.22 * (1.0 - cloth) * (1.0 - glass * 0.85);
	NORMAL = bump(NORMAL, VERTEX, vertical.x + across.x + thread * 0.0005);
	NORMAL_MAP = texture(cloth_normal, uv).xyz;
	NORMAL_MAP_DEPTH = 0.75 * cloth;

	ALBEDO = albedo;
	METALLIC = surface.y;
	SPECULAR = 0.5;
	ROUGHNESS = clamp(roughness, 0.04, 1.0);
	AO = COLOR.a * mix(1.0, weave_orm.r, cloth * 0.5) * (1.0 - 0.5 * groove);
	AO_LIGHT_AFFECT = 0.45;
	RIM = mix(0.18, 0.42, cloth);
	RIM_TINT = 0.55;

	vec3 glow = tint * surface.w * 2.6;
	if (glass > 0.5) {
		vec3 view_normal = NORMAL;
		float facing = clamp(dot(view_normal, VIEW), 0.0, 1.0);
		float fresnel = 0.24 + 0.76 * pow(1.0 - facing, 3.5);
		vec3 mirrored = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, view_normal), 0.0)).xyz;
		vec3 reflection = painted_sky(mirrored) * fresnel * mix(0.75, 0.6, night_amount);
		glow += OUTPUT_IS_SRGB ? pow(reflection, vec3(1.0 / 2.2)) * 0.8 : reflection;
		RIM = 0.0;
	}
	EMISSION = glow;
}
