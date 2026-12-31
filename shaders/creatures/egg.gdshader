shader_type spatial;
render_mode cull_disabled;
// Shell of a creature's egg, see scripts/creatures/egg.gd. The pattern is worked out from the place on the shell, so the
// pieces of a broken one still fit together. One material for each egg.

global uniform float night_amount;

uniform vec4 base : source_color = vec4(0.9, 0.85, 0.75, 1.0);
uniform vec4 mark : source_color = vec4(0.4, 0.6, 0.5, 1.0);
uniform vec4 inner : source_color = vec4(1.0, 0.8, 0.5, 1.0); // what shines out of it
uniform int look = 0; // 0 spots, 1 bands, 2 veins, 3 scales
uniform float seed = 0.0;
uniform float cracks = 0.0; // 0..1
uniform float rare = 0.0; // 1 = glows at night
uniform float alive = 0.0; // how much one sees that something moves in it

varying vec3 place;

float hash(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1130, 0.1137) + seed * 0.017);
	p += dot(p, p.yzx + 19.19);
	return fract((p.x + p.y) * p.z);
}

vec3 spot(vec3 p) {
	return vec3(hash(p), hash(p + 17.3), hash(p + 41.7));
}

// x = distance to the nearest point, y = how much further the next one is, z = number of the nearest
vec3 cells(vec3 p) {
	vec3 cell = floor(p);
	vec3 f = fract(p);
	vec3 best = vec3(9.0, 9.0, 0.0);
	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			for (int z = -1; z <= 1; z++) {
				vec3 g = vec3(float(x), float(y), float(z));
				float d = length(g + spot(cell + g) * 0.85 - f);
				if (d < best.x) {
					best = vec3(d, best.x, hash(cell + g + 7.7));
				} else if (d < best.y) {
					best.y = d;
				}
			}
		}
	}
	return vec3(best.x, best.y - best.x, best.z);
}

void vertex() {
	place = VERTEX;
}

void fragment() {
	float high = clamp(place.y, 0.0, 1.0);
	vec3 color = mix(base.rgb * 0.80, base.rgb, smoothstep(0.0, 0.55, high));
	float rough = 0.42;
	float pattern = 0.0;
	if (look == 0) {
		vec3 big = cells(place * 6.5);
		pattern = smoothstep(0.40, 0.33, big.x + 0.16 * big.z);
		color = mix(color, mark.rgb, pattern * (0.65 + 0.35 * big.z));
	} else if (look == 1) {
		float turn = atan(place.z, place.x);
		float wave = place.y * 5.2 + 0.16 * sin(turn * 5.0 + seed) + 0.09 * sin(turn * 11.0);
		float band = abs(fract(wave) - 0.5);
		pattern = smoothstep(0.24, 0.20, band);
		color = mix(color, mark.rgb, pattern * 0.85);
		color = mix(color, base.rgb * 1.12, smoothstep(0.045, 0.02, band));
	} else if (look == 2) {
		vec3 net = cells(place * vec3(5.0, 3.4, 5.0) + 0.35 * sin(place.zxy * 9.0));
		pattern = smoothstep(0.13, 0.03, net.y);
		color = mix(color * (0.86 + 0.2 * net.z), mark.rgb, pattern);
	} else {
		vec3 plate = cells(place * vec3(7.0, 5.6, 7.0));
		pattern = smoothstep(0.02, 0.14, plate.y);
		color = mix(mark.rgb * 0.62, mix(color, mark.rgb, plate.z * 0.55), pattern);
		rough = 0.6;
	}
	float edge = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.5);
	vec3 shine = inner.rgb * alive * (0.10 + 0.22 * (1.0 - edge)) * (0.5 + night_amount);
	shine += inner.rgb * rare * (0.12 + pattern * 0.55 + edge * 0.7) * mix(0.12, 1.5, night_amount);
	if (cracks > 0.0) {
		float wide = cells(place * 3.6 + 5.0).y;
		float reach = smoothstep(1.05 - cracks * 1.2, 1.25 - cracks * 1.2, high + 0.12 * sin(place.x * 21.0));
		float line = smoothstep(0.050, 0.018, wide) * reach;
		color = mix(color, vec3(0.05, 0.03, 0.03), line);
		shine += inner.rgb * line * 2.2;
	}
	if (!FRONT_FACING) { // the inside of a piece
		color = mix(vec3(0.95, 0.90, 0.82), base.rgb, 0.25);
		shine = inner.rgb * 0.10;
	}
	ALBEDO = color;
	ROUGHNESS = rough;
	SPECULAR = 0.5;
	EMISSION = shine;
}
