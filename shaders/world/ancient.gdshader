shader_type spatial;
// Everything the ancient builders made, in one material per place, so a whole ruin is one draw call: worn stone with
// carved lines and moss, bronze, wood, leaves, crystals, and channels in which energy flows.
// scripts/ancient/looks.gd has the list of looks and the settings of each place, scripts/ancient/stonework.gd makes the
// vertex data: COLOR.r number of the piece, .g look, .b more moss here, .a carving; UV metres from the middle of the
// face; CUSTOM0 distance to its four edges. All of it is measured on the ruin itself, so nothing changes while it moves.

const int LOOKS = 16;

uniform sampler2DArray albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable; // a = height
uniform sampler2DArray detail_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable; // normal, roughness, AO
uniform sampler2D moss_tex : source_color, filter_linear_mipmap, repeat_enable; // a = height
uniform vec4 tints[LOOKS] : source_color; // a = how much the edges are worn
uniform vec4 nature[LOOKS]; // layer (-1 energy, -2 leaves, -3 crystal, -4 soft), tiles per metre, spread between pieces, metallic
uniform vec4 energy : source_color = vec4(0.25, 0.95, 0.95, 1.0);
uniform float power = 0.5; // 0 = asleep, 1 = awake
uniform vec4 moss_tint : source_color = vec4(0.5, 0.6, 0.2, 1.0);
uniform float moss = 0.5;

varying flat vec3 v_tint;
varying flat vec4 v_place; // uv offset, tiles per metre, layer
varying flat vec4 v_kind; // metallic, wear, number of the piece, carving
varying vec4 v_edges;
varying vec3 v_along; // own tangents: across a bevel they may cancel out, which Godot's own would not survive
varying vec3 v_across;
varying vec4 v_spot; // place on the ruin, how much it looks up
#ifdef LAMPLIT
varying vec3 v_lamps; // what the braziers of a dungeon give here, see scripts/dungeons/mason.gd
#endif

vec3 hash3(float n) {
	return fract(sin(vec3(n, n + 1.7, n + 4.1) * 91.7) * vec3(437.58, 226.14, 193.45));
}

void vertex() {
	int look = int(COLOR.g * 255.0 + 0.5);
	vec3 seed = hash3(COLOR.r * 53.0);
	vec4 kind = nature[look];
	v_tint = tints[look].rgb * mix(vec3(0.95, 0.98, 1.04), vec3(1.05, 1.0, 0.95), seed.x) * (1.0 + kind.z * (seed.y - 0.5) * 2.0);
	v_place = vec4(seed.zy * 7.0, kind.y, kind.x);
	v_kind = vec4(kind.w, tints[look].a, COLOR.r, floor(COLOR.a * 8.0 + 0.5));
	v_edges = CUSTOM0;
	v_along = MODEL_NORMAL_MATRIX * TANGENT;
	v_across = MODEL_NORMAL_MATRIX * BINORMAL;
	v_spot = vec4(VERTEX, NORMAL.y);
#ifdef LAMPLIT
	v_lamps = CUSTOM1.rgb;
#endif
}

float line(float from, float wide) {
	return 1.0 - smoothstep(wide * 0.5, wide * 0.5 + 0.012, abs(from));
}

// How deep the chisel went. p = metres from the middle, edge = metres to the nearest edge.
float carved(int what, vec2 p, float edge) {
	float cut = line(edge - 0.10, 0.022);
	if (what == 2) { // a sign: two diamonds in a frame
		float far = abs(p.x) + abs(p.y);
		cut = max(cut, max(line(far - 0.26, 0.030), line(far - 0.13, 0.022)));
	} else if (what == 3) { // a band of angles
		float up = abs(fract(p.x * 1.1) - 0.5) * 0.5;
		cut = max(line(p.y - up + 0.17, 0.034), line(p.y - up + 0.08, 0.020));
		cut *= step(0.05, edge);
	} else if (what == 4) { // writing
		vec2 cell = vec2(floor(p.x / 0.20), 0.0);
		vec2 q = vec2(fract(p.x / 0.20) - 0.5, p.y / 0.26);
		vec3 h = hash3(cell.x + 40.0);
		vec3 k = hash3(cell.x + 90.0);
		float inside = step(abs(q.y), 0.5) * step(abs(q.x), 0.36) * step(0.06, edge);
		cut = step(0.35, h.x) * line(q.x + 0.25, 0.10);
		cut = max(cut, step(0.35, h.y) * line(q.x - 0.25, 0.10));
		cut = max(cut, line(q.y - (h.z - 0.5) * 0.8, 0.09));
		cut = max(cut, step(0.5, k.x) * line(q.x * (k.y > 0.5 ? 1.0 : -1.0) - q.y * 0.6, 0.10));
		cut *= inside;
	}
	return cut;
}

void fragment() {
	vec3 light = vec3(0.0);
	float layer = v_place.w;
	if (layer < -3.5) { // soft: sand, snow, mushrooms, coral, bones
		vec2 at = v_spot.xz + v_spot.y * vec2(0.62, -0.79);
		float grain = texture(moss_tex, at * v_place.z).a;
		float broad = texture(moss_tex, at * v_place.z * 0.21 + 0.4).a;
		float facing = clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
		ALBEDO = v_tint * mix(0.62, 1.22, grain * 0.55 + broad * 0.45) * mix(0.72, 1.12, clamp(UV.y, 0.0, 1.0));
		light = v_tint * v_kind.x * (0.10 + 0.5 * grain * facing + 0.35 * pow(1.0 - facing, 2.0)) * (0.55 + 0.6 * power);
		ROUGHNESS = mix(v_kind.y, 1.0, grain * 0.3);
		SPECULAR = 0.5 - 0.35 * v_kind.y;
		NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX) * (vec3(grain - 0.5, 0.0, broad - 0.5) * 0.5));
	} else if (layer < -2.5) { // crystal
		float facing = clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
		vec3 hue = v_tint * v_tint;
		ALBEDO = hue * 0.4;
		light = hue * (0.22 + 0.40 * v_kind.z + 0.5 * facing * facing) + mix(hue, vec3(1.0), 0.5) * pow(1.0 - facing, 3.0) * 0.45;
		light *= 0.7 + 0.5 * power;
		ROUGHNESS = 0.15;
	} else if (layer < -1.5) { // leaves
		ALBEDO = mix(moss_tint.rgb * 0.62, moss_tint.rgb * vec3(1.25, 1.2, 1.0), clamp(UV.y * 0.6 + v_kind.z * 0.5, 0.0, 1.0));
		ROUGHNESS = 0.85;
		SPECULAR = 0.15;
	} else if (layer < -0.5) { // energy
		float edge = min(min(v_edges.x, v_edges.y), min(v_edges.z, v_edges.w));
		float middle = smoothstep(0.0, 0.07, edge);
		float wave = 0.5 + 0.5 * sin(UV.x * 2.2 + (v_spot.x + v_spot.z) * 0.35 - TIME * 1.7);
		float veil = texture(moss_tex, UV * vec2(0.35, 0.9) + vec2(-TIME * 0.05, 0.0)).a;
		vec3 hue = energy.rgb;
		ALBEDO = hue * mix(0.08, 0.22, middle) * (0.6 + 0.4 * power);
		light = mix(hue * hue, mix(hue, vec3(1.0), 0.35), middle * 0.55 * power) * (0.35 + 0.5 * middle + 0.35 * veil);
		light *= mix(0.10, 1.25 + 0.55 * wave * wave, pow(power, 0.8));
		ROUGHNESS = 0.25;
	} else {
		vec3 uv = vec3(UV * v_place.z + v_place.xy, layer);
		vec4 surface = texture(albedo_tex, uv);
		vec4 detail = texture(detail_tex, uv);
		float edge = min(min(v_edges.x, v_edges.y), min(v_edges.z, v_edges.w));
		float worn = smoothstep(0.050, 0.018, edge + (surface.a - 0.5) * 0.07) * v_kind.y;
		float shade = smoothstep(0.0, 0.22, edge); // faces are a little deeper towards their edges, as if painted

		float forged = min(v_kind.x * 6.0, 1.0);
		surface.rgb = mix(surface.rgb, vec3(0.74), 0.62 * forged); // bronze is calmer than stone
		vec3 color = surface.rgb * v_tint * mix(mix(0.80, 0.92, forged), 1.05, shade);
		color = mix(color, color * 1.40 + v_tint * 0.05, worn);
		float ao = detail.a;
		int what = int(v_kind.w + 0.5);
		if (what > 0) {
			float cut = carved(what, UV, edge) * smoothstep(0.1, 0.45, surface.a);
			float lip = carved(what, UV + vec2(0.0, 0.016), edge) * (1.0 - cut);
			color *= 1.0 - 0.62 * cut;
			color += color * 0.35 * lip;
			ao *= 1.0 - 0.5 * cut;
			if (what == 4) {
				light += energy.rgb * cut * (0.12 + 0.9 * power);
			}
		}

		// Moss grows on what looks up, in the corners and near the ground, in patches.
		float patches = texture(moss_tex, (v_spot.xz + v_spot.y * vec2(0.73, -0.61)) * 0.083).a * 0.6 + texture(moss_tex, v_spot.xz * 0.031 + v_spot.y * 0.05).a * 0.4;
		float low = smoothstep(1.4, 0.0, v_spot.y);
		float want = moss * (0.58 + 0.24 * clamp(v_spot.w, -0.6, 1.0) * (1.0 - 0.75 * low) + 0.16 * low * (1.0 - max(v_spot.w, 0.0)) + 0.22 * (1.0 - shade)) + COLOR.b;
		want *= 1.0 - v_kind.x * 1.2; // less on metal
		float grown = smoothstep(0.0, 0.10, want - patches - surface.a * 0.10 - 0.10);
		if (grown > 0.01) {
			vec4 green = texture(moss_tex, (v_spot.xz + v_spot.y * vec2(0.6, 0.8)) * 0.7);
			float grey = dot(green.rgb, vec3(0.35, 0.5, 0.15));
			color = mix(color, moss_tint.rgb * (0.22 + 1.45 * grey), grown * 0.94);
			ao = mix(ao, 0.7 + 0.3 * green.a, grown);
			light *= 1.0 - grown;
		}

		ALBEDO = color;
		ROUGHNESS = clamp(detail.b + 0.08 - worn * 0.08, 0.05, 1.0);
		METALLIC = v_kind.x * (1.0 - grown);
		SPECULAR = 0.25;
		AO = ao;
		AO_LIGHT_AFFECT = 0.3;
		vec2 n = (detail.rg * 2.0 - 1.0) * (0.95 - 0.5 * worn);
		NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX) * (v_along * n.x + v_across * n.y));
	}
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	light *= 1.35; // the fallback renderer shows emission darker
#endif
#ifdef LAMPLIT
	light += ALBEDO * v_lamps * (0.6 + 0.4 * AO);
#endif
	EMISSION = light;
}
