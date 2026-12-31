shader_type spatial;
// Everything solid of a machine in one surface: stone, metal, wood, crystals, lights, water.
// The vertex data is described in scripts/machines/forge.gd, the values come from look.gd.
global uniform float night_amount;

uniform sampler2D metal_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D metal_bump : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D stone_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D stone_bump : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wood_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wood_bump : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;

uniform float power = 1.0; // 0 = dead, 0.5 = waiting, 1 = full of energy
uniform float fill = 1.0; // gauges and cells: how full
uniform float work = 1.0; // 1 while the machine really works: water flows, the amber lights are bright
uniform vec4 pose[15]; // three rows for each of the five moving pieces

// Tint, and roughness, metal, texture (0 metal, 1 stone, 2 wood), how strong the texture is.
const vec3 TINT[21] = {
	vec3(0.385, 0.345, 0.425), vec3(0.265, 0.240, 0.315), vec3(0.800, 0.705, 0.595), vec3(0.440, 0.350, 0.480), vec3(0.135, 0.320, 0.325),
	vec3(0.215, 0.200, 0.262), vec3(0.690, 0.430, 0.215), vec3(0.660, 0.340, 0.190), vec3(0.780, 0.560, 0.360), vec3(0.470, 0.320, 0.220),
	vec3(0.900, 0.860, 0.770), vec3(0.310, 0.200, 0.160), vec3(0.270, 0.640, 0.390), vec3(0.120, 0.430, 0.360), vec3(0.900, 0.420, 0.470),
	vec3(0.500, 0.490, 0.560), vec3(0.160, 0.300, 0.320), vec3(0.520, 0.480, 0.560), vec3(0.880, 0.470, 0.180), vec3(0.760, 0.330, 0.210), vec3(0.262, 0.236, 0.345) };
const vec4 KIND[21] = {
	vec4(0.86, 0.0, 1.0, 0.75), vec4(0.88, 0.0, 1.0, 0.75), vec4(0.58, 0.0, 0.0, 0.16), vec4(0.62, 0.0, 0.0, 0.2), vec4(0.45, 0.1, 0.0, 0.2),
	vec4(0.52, 0.40, 0.0, 0.25), vec4(0.56, 0.50, 0.0, 0.5), vec4(0.52, 0.50, 0.0, 0.5), vec4(0.72, 0.0, 2.0, 1.0), vec4(0.78, 0.0, 2.0, 1.0),
	vec4(0.30, 0.0, 0.0, 0.3), vec4(0.96, 0.0, 1.0, 1.6), vec4(0.70, 0.0, 0.0, 0.8), vec4(0.70, 0.0, 0.0, 0.8), vec4(0.70, 0.0, 0.0, 0.8),
	vec4(0.46, 0.40, 0.0, 0.5), vec4(0.60, 0.0, 0.0, 0.4), vec4(0.85, 0.0, 1.0, 1.2), vec4(0.55, 0.0, 0.0, 0.6), vec4(0.92, 0.0, 0.0, 0.8), vec4(0.70, 0.0, 1.0, 1.0) };

const vec3 CYAN = vec3(0.005, 0.40, 0.48);
const vec3 AMBER = vec3(1.0, 0.36, 0.05);

varying flat int v_look;
varying flat vec3 v_tint;
varying flat vec4 v_kind;
varying vec3 v_place;

void vertex() {
	float group = floor((UV.x + 32.0) / 64.0);
	UV.x -= group * 64.0;
	if (group > 0.5) {
		int row = (int(group) - 1) * 3;
		vec4 p = vec4(VERTEX, 1.0);
		VERTEX = vec3(dot(pose[row], p), dot(pose[row + 1], p), dot(pose[row + 2], p));
		mat3 turn = transpose(mat3(pose[row].xyz, pose[row + 1].xyz, pose[row + 2].xyz));
		NORMAL = normalize(turn * NORMAL + vec3(0.0, 1e-5, 0.0));
		TANGENT = normalize(turn * TANGENT + vec3(1e-5, 0.0, 0.0));
	}
	v_place = VERTEX;
	v_look = int(COLOR.r * 255.0 + 0.5);
	int plain = min(v_look, 20);
	v_tint = pow(TINT[plain], vec3(2.2));
	v_kind = KIND[plain];
}

float soft_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 h = fract(sin(vec4(dot(i, vec2(12.99, 78.23)), dot(i + vec2(1.0, 0.0), vec2(12.99, 78.23)), dot(i + vec2(0.0, 1.0), vec2(12.99, 78.23)), dot(i + vec2(1.0), vec2(12.99, 78.23)))) * 43758.5);
	return mix(mix(h.x, h.y, f.x), mix(h.z, h.w, f.x), f.y);
}

void fragment() {
	float ground = mix(0.62, 1.0, smoothstep(-0.02, 0.45, v_place.y));
	float pulse = 0.90 + 0.10 * sin(TIME * 1.7 + NODE_POSITION_WORLD.x * 2.1 + NODE_POSITION_WORLD.z);
	float lit = power * mix(1.0, pulse, step(0.02, power));
	float shine = 0.0;
	METALLIC = 0.0;

	if (v_look < 32) {
		vec2 uv = UV * (v_kind.z > 1.5 ? 0.6 : 0.8);
		vec4 surface;
		vec3 bump;
		float detail;
		if (v_kind.z < 0.5) {
			surface = texture(metal_tex, uv);
			bump = texture(metal_bump, uv).xyz;
			detail = (surface.a - 0.657) * 0.9;
		} else if (v_kind.z < 1.5) {
			surface = texture(stone_tex, uv);
			bump = texture(stone_bump, uv).xyz;
			detail = max(surface.a - 0.62, -0.22) * 1.1;
		} else {
			surface = texture(wood_tex, uv);
			bump = texture(wood_bump, uv).xyz;
			detail = (dot(surface.rgb, vec3(0.33)) - 0.446) * 2.4;
		}
		vec3 color = v_tint * (1.0 + detail * v_kind.w) * (0.86 + 0.28 * COLOR.g);
		color = mix(color, color * mix(1.55, 1.3, v_kind.y) + 0.012, COLOR.a * 0.8); // worn edges
		ALBEDO = color * ground * (1.0 - COLOR.b);
		ROUGHNESS = clamp(v_kind.x - detail * 0.35 - COLOR.a * 0.06, 0.1, 1.0);
		METALLIC = v_kind.y;
		AO = ground * (1.0 - 0.7 * COLOR.b);
		AO_LIGHT_AFFECT = 0.25;
		NORMAL_MAP = bump;
		NORMAL_MAP_DEPTH = 0.55 * v_kind.w;
	} else {
		float facing = clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
		ROUGHNESS = 0.16;
		vec3 color = CYAN;
		vec3 glow = vec3(0.0);
		if (v_look == 32 || v_look == 42) { // crystal
			vec3 hue = v_look == 32 ? CYAN : vec3(0.42, 0.13, 0.78);
			float rim = pow(1.0 - facing, 3.0);
			float side = abs(UV.x * 2.0 - 1.0);
			float line = smoothstep(0.90, 1.0, side) * 0.5; // light along the cut edges
			float tone = 0.35 + 0.65 * COLOR.g;
			float vein = soft_noise(vec2(v_place.x + v_place.z, v_place.y * 0.6) * 7.0 + COLOR.g * 9.0);
			vec3 live = hue * (0.45 + 0.8 * tone + 0.45 * UV.y);
			color = mix(hue * 0.12 + vec3(0.05, 0.06, 0.08) * (0.7 + tone), live * 0.62, power);
			glow = hue * (0.10 + 0.55 * tone * vein + 0.35 * facing * UV.y) + mix(hue, vec3(0.55, 1.0, 1.0), 0.5) * (rim * 0.4 + line * 0.55);
			shine = lit * 0.95;
			ROUGHNESS = 0.12;
		} else if (v_look == 33) { // lines of light
			color = mix(vec3(0.02, 0.05, 0.06), CYAN, power);
			glow = mix(CYAN, vec3(0.03, 0.80, 0.86), 0.5) * 1.05;
			shine = lit;
		} else if (v_look == 34) { // gauges
			float on = step(COLOR.g, fill);
			color = mix(vec3(0.02, 0.05, 0.06), CYAN, on);
			glow = mix(CYAN, vec3(0.03, 0.80, 0.86), 0.5) * 1.05;
			shine = on * (0.55 + 0.45 * lit);
		} else if (v_look == 35) { // amber lamps
			color = mix(vec3(0.16, 0.06, 0.02), AMBER, max(work, power * 0.35));
			glow = AMBER * 1.0;
			shine = max(work * (0.75 + 0.25 * sin(TIME * 2.6)), power * 0.18);
		} else if (v_look == 36 || v_look == 37) { // water in the tanks
			vec3 hue = v_look == 36 ? vec3(0.03, 0.50, 0.55) : vec3(0.36, 0.12, 0.55);
			vec2 way = vec2(atan(v_place.z, v_place.x + 0.6) * 3.0, v_place.y * 5.0 - TIME * 0.5 * work);
			float cloud = soft_noise(way * 2.0) * 0.6 + soft_noise(way * 5.0) * 0.4;
			vec2 cell = fract(way * 2.6) - 0.5;
			float bubble = smoothstep(0.16, 0.12, length(cell)) * smoothstep(0.07, 0.12, length(cell)) * step(0.72, soft_noise(floor(way * 2.6) * 3.7));
			color = hue * (0.55 + 0.7 * cloud) + hue * bubble;
			glow = hue * (0.4 + cloud * 0.6 + bubble);
			shine = 0.10 + 0.30 * power;
			ROUGHNESS = 0.08;
		} else if (v_look == 38) { // water that runs through a channel or a pipe
			float flow = UV.x - TIME * 0.55 * work;
			float wave = soft_noise(vec2(flow * 9.0, UV.y * 5.0));
			float band = smoothstep(0.25, 0.0, abs(fract(flow * 0.8) - 0.5)) * work;
			color = mix(vec3(0.03, 0.16, 0.18), vec3(0.03, 0.52, 0.56), 0.25 + 0.75 * power) * (0.6 + 0.6 * wave);
			glow = CYAN * (0.35 + 0.5 * wave + 0.9 * band);
			shine = lit * 0.75;
			ROUGHNESS = 0.07;
		} else if (v_look == 39) { // the panels of the sun leaf: UV.y runs from the stalk to the tip
			vec2 p = vec2(abs(UV.x), UV.y);
			float veins = smoothstep(0.035, 0.012, p.x) + smoothstep(0.05, 0.015, abs(fract((p.y - p.x * 0.75) * 4.6) - 0.5) * 0.45);
			vec3 hue = mix(vec3(0.01, 0.32, 0.30), vec3(0.42, 0.62, 0.05), clamp(p.y * 0.9 + 0.35 * soft_noise(UV * 6.0) - p.x * 0.5, 0.0, 1.0));
			color = mix(hue * 0.45, vec3(0.62, 0.80, 0.25), clamp(veins, 0.0, 1.0) * 0.5);
			glow = hue * 0.34 + vec3(0.45, 0.70, 0.12) * clamp(veins, 0.0, 1.0) * 0.40;
			shine = lit * 0.75;
			ROUGHNESS = 0.18;
		} else if (v_look == 40) { // pictures of light on the benches
			vec2 grid = abs(fract(UV * 14.0) - 0.5);
			float lines = smoothstep(0.42, 0.49, max(grid.x, grid.y));
			color = vec3(0.01, 0.10, 0.12);
			glow = CYAN * (0.18 + 0.6 * lines);
			shine = lit;
		} else if (v_look == 43) { // crystal cell: bright up to its charge. UV.y runs from below to above.
			float edge = fill * 1.04 - 0.02 + 0.012 * sin(UV.x * 16.0 + TIME * 1.3) * step(0.01, fill);
			float full = smoothstep(edge + 0.012, edge - 0.012, UV.y);
			float shard = COLOR.g * 0.6 + 0.4 * soft_noise(UV * vec2(7.0, 5.0));
			float top = smoothstep(0.05, 0.0, abs(UV.y - edge)) * step(0.01, fill);
			color = mix(vec3(0.035, 0.085, 0.11) * (0.7 + 0.6 * shard), CYAN * (0.45 + 0.6 * shard), full);
			glow = CYAN * (0.25 + 0.75 * shard) + vec3(0.3, 0.8, 0.75) * top;
			shine = max(full, top) * (0.62 + 0.25 * lit);
			ROUGHNESS = 0.10;
		} else if (v_look == 44) { // berries
			color = vec3(0.80, 0.07, 0.16);
			glow = color * 0.25;
			shine = 0.6;
			ROUGHNESS = 0.3;
		} else { // dark openings
			color = vec3(0.012, 0.012, 0.018);
			ROUGHNESS = 0.8;
		}
		ALBEDO = color * (1.0 - COLOR.b);
		EMISSION = glow * shine * mix(0.50, 1.4, night_amount);
	}
	if (OUTPUT_IS_SRGB) { // the fallback renderer lights in sRGB
		ALBEDO = pow(max(ALBEDO, vec3(0.0)), vec3(1.0 / 2.2));
		EMISSION = pow(max(EMISSION, vec3(0.0)), vec3(1.0 / 2.2)) * 0.7;
	}
}
