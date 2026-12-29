// Shared code of sky.gdshader (clouds in the main pass) and sky_high.gdshader (clouds marched
// at half resolution). atmosphere.gd sets every uniform.
//
// Nothing here reads TIME, POSITION or LIGHT*: any of those makes Godot re-render the radiance
// map (ambient light and reflections) every frame. Motion comes from global uniforms instead,
// which do not mark the sky as dirty.

global uniform vec3 sky_clock; // xy: cloud drift, z: seconds. Registered by atmosphere.gd.
global uniform vec3 player_position;

uniform vec3 zenith : source_color = vec3(0.10, 0.12, 0.45);
uniform vec3 middle : source_color = vec3(0.40, 0.38, 0.75);
uniform vec3 horizon_sun : source_color = vec3(1.0, 0.7, 0.45); // horizon below the sun
uniform vec3 horizon_far : source_color = vec3(0.9, 0.55, 0.6); // horizon opposite the sun
uniform vec3 sun_color : source_color = vec3(1.0, 0.8, 0.6);
uniform vec3 cloud_lit : source_color = vec3(1.0, 0.9, 0.8);
uniform vec3 cloud_shade : source_color = vec3(0.5, 0.45, 0.7);
uniform vec3 sun_dir = vec3(0.6, 0.4, -0.7);
uniform vec3 moon_dir = vec3(0.6, 0.4, -0.7);
uniform vec3 cloud_light_dir = vec3(0.6, 0.4, -0.7); // sun by day, moon at night
uniform float sun_visible = 1.0;
uniform float night = 0.0;
uniform float coverage = 0.5;
uniform int cloud_steps = 1;
uniform sampler2D shape_noise : repeat_enable, filter_linear_mipmap;
uniform sampler2D detail_noise : repeat_enable, filter_linear_mipmap;

const vec3 PLANET_DIR = vec3(-0.447, 0.417, -0.791);
const float PLANET_SIZE = 0.2;
const vec3 RING_NORMAL = vec3(0.194, 0.9806, 0.029);
const float MOON_SIZE = 0.036;

vec3 hash3(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.xxy + p.yxx) * p.zyx);
}

// 0 opposite the sun, 1 towards it, ignoring height.
float sun_side(vec3 d) {
	vec2 a = normalize(d.xz + vec2(1e-5));
	vec2 b = normalize(sun_dir.xz + vec2(1e-5));
	return dot(a, b) * 0.5 + 0.5;
}

vec3 horizon_color(vec3 d) {
	return mix(horizon_far, horizon_sun, smoothstep(0.1, 1.0, sun_side(d)));
}

// Colour of the clear air: a dense layer at the horizon that thins out with height.
vec3 air(vec3 d) {
	float y = max(d.y, 0.0);
	vec3 col = mix(middle, zenith, 1.0 - exp(-max(y - 0.05, 0.0) * 2.6));
	col = mix(col, horizon_color(d), exp(-y * 6.5));

	// Light scattered forward around the sun, spread along the horizon when the sun is low.
	float low = 1.0 - smoothstep(0.0, 0.5, sun_dir.y);
	float c = max(dot(d, sun_dir), 0.0);
	float halo = pow(c, 6.0) * 0.22 + pow(c, 48.0) * 0.35 + pow(c, 400.0) * 0.8;
	halo *= mix(0.7, 1.0, low);
	halo += low * pow(c, 3.0) * exp(-abs(d.y) * 9.0) * 0.35;
	col += sun_color * halo * sun_visible;
	float m = max(dot(d, moon_dir), 0.0);
	col += vec3(0.30, 0.42, 0.80) * (pow(m, 24.0) * 0.10 + pow(m, 300.0) * 0.25) * night;
	return col;
}

vec3 stars(vec3 d) {
	// Nebula: two soft colour fields inside a tilted band.
	float band = exp(-pow(dot(d, normalize(vec3(0.62, 0.55, -0.56))) * 2.6, 2.0));
	vec2 uv = d.xz / (1.0 + abs(d.y));
	float n1 = texture(shape_noise, uv * 0.55 + 0.2).r;
	float n2 = texture(detail_noise, uv * 0.42 + n1 * 0.12).r;
	vec3 col = mix(vec3(0.10, 0.05, 0.24), vec3(0.03, 0.17, 0.24), n2) * band * smoothstep(0.25, 0.9, n1) * 0.8;
	col += vec3(0.24, 0.05, 0.16) * band * smoothstep(0.5, 0.95, n1 * 0.5 + n2 * 0.6) * 0.5;

	// Stars: at most one per cell of a 3D grid, at a random place inside the cell.
	vec3 p = d * 75.0;
	vec3 cell = floor(p);
	vec3 h = hash3(cell);
	float chance = 0.05 + band * 0.09;
	if (h.x < chance) {
		vec3 offset = 0.3 + 0.4 * hash3(cell + 17.0);
		float dist = length(p - cell - offset);
		float size = mix(0.10, 0.22, h.y * h.y * h.y);
		float twinkle = 0.72 + 0.28 * sin(sky_clock.z * (1.0 + h.z * 3.0) + h.y * 40.0);
		vec3 tint = mix(vec3(1.0, 0.78, 0.62), vec3(0.68, 0.84, 1.0), h.z);
		col += tint * smoothstep(size, 0.0, dist) * mix(0.7, 2.4, h.y * h.y) * twinkle;
	}
	return col;
}

void add_moon(vec3 d, inout vec3 col) {
	float c = dot(d, moon_dir);
	if (c < 0.995) {
		return;
	}
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), moon_dir));
	vec3 up = cross(moon_dir, right);
	vec2 p = vec2(dot(d, right), dot(d, up)) / MOON_SIZE;
	float r = length(p);
	float disc = 1.0 - smoothstep(0.96, 1.0, r);
	vec3 n = vec3(p, sqrt(max(1.0 - r * r, 0.0)));
	float craters = texture(detail_noise, p * 0.16 + 0.3).r;
	float seas = texture(shape_noise, p * 0.11 + 0.6).r;
	float light = smoothstep(-0.25, 0.7, dot(n, normalize(vec3(-0.55, 0.35, 0.6))));
	vec3 face = mix(vec3(0.62, 0.72, 0.95), vec3(1.0, 0.97, 0.90), smoothstep(0.3, 0.7, craters * 0.6 + seas * 0.4));
	face *= light * mix(0.35, 1.25, night);
	col = mix(col, col * mix(1.0, 0.25, night) + face, disc);
}

// The planet is seen through the air, so its dark side takes the colour of the sky.
void add_planet(vec3 d, inout vec3 col, bool detailed) {
	float b = dot(d, PLANET_DIR);
	if (b < 0.85) {
		return;
	}
	float day_haze = 1.0 - night;
	vec3 air_col = col;
	vec3 light_col = mix(sun_color, vec3(1.0, 0.95, 0.9), 0.6);
	float strength = mix(0.95, 0.85, day_haze);
	float disc = b * b - (1.0 - PLANET_SIZE * PLANET_SIZE);

	// Glow of the planet's own atmosphere, just outside the disc.
	float outside = sqrt(max(1.0 - b * b, 0.0)) / PLANET_SIZE - 1.0;
	vec3 side = normalize(d - PLANET_DIR * b);
	float lit_side = smoothstep(-0.5, 0.9, dot(side, sun_dir));
	if (outside > 0.0) {
		col += vec3(1.0, 0.62, 0.55) * exp(-outside * 16.0) * lit_side * 0.22 * strength;
	}

	float planet_t = 1000.0;
	if (disc > 0.0) {
		planet_t = b - sqrt(disc);
		vec3 n = (d * planet_t - PLANET_DIR) / PLANET_SIZE;
		float lat = dot(n, RING_NORMAL);
		float swirl = 0.0;
		float fine = 0.5;
		if (detailed) {
			vec2 around = vec2(atan(dot(n, vec3(0.871, 0.0, -0.492)), dot(n, -PLANET_DIR)) * 0.16, lat);
			swirl = texture(shape_noise, around * vec2(0.9, 0.5)).r - 0.5;
			fine = texture(detail_noise, vec2(around.x * 0.35, lat * 1.1 + swirl * 0.10)).r;
		}
		float bands = 0.5 + 0.5 * sin(lat * 15.0 + swirl * 2.6 + sin(lat * 6.0) * 1.4);
		vec3 surface = mix(vec3(0.72, 0.24, 0.24), vec3(0.98, 0.66, 0.42), smoothstep(0.15, 0.85, bands));
		surface = mix(surface, vec3(1.0, 0.87, 0.70), smoothstep(0.52, 0.75, fine) * 0.6);
		surface = mix(surface, vec3(0.48, 0.20, 0.36), smoothstep(0.55, 1.0, abs(lat)) * 0.7);

		float ndl = dot(n, sun_dir);
		float light = smoothstep(-0.18, 0.75, ndl);
		// Shadow of the ring: follow the light from the surface to the ring plane.
		float side_n = dot(n, RING_NORMAL);
		float side_s = dot(sun_dir, RING_NORMAL);
		if (side_n * side_s < 0.0) {
			float hit = length(n - sun_dir * (side_n / side_s));
			light *= 1.0 - 0.55 * smoothstep(1.35, 1.5, hit) * (1.0 - smoothstep(2.05, 2.25, hit));
		}
		float rim = pow(1.0 - clamp(-dot(n, d), 0.0, 1.0), 3.0);
		vec3 shaded = surface * light_col * light * strength * 1.15;
		shaded += vec3(1.0, 0.55, 0.60) * rim * smoothstep(-0.35, 0.6, ndl) * 0.45 * strength;
		shaded += air_col * mix(0.42, 0.62, day_haze);
		col = mix(col, shaded, smoothstep(0.0, 0.0022, disc));
	}

	float facing = dot(d, RING_NORMAL);
	if (abs(facing) > 0.001) {
		float t = dot(PLANET_DIR, RING_NORMAL) / facing;
		if (t > 0.0 && t < planet_t) {
			vec3 q = (d * t - PLANET_DIR) / PLANET_SIZE;
			float r = length(q);
			float ring = smoothstep(1.38, 1.5, r) * (1.0 - smoothstep(2.12, 2.24, r));
			if (ring > 0.0) {
				float grooves = detailed ? texture(detail_noise, vec2(r * 0.55, 0.37)).r : 0.5;
				ring *= 0.35 + 0.65 * smoothstep(0.3, 0.62, grooves);
				ring *= 1.0 - 0.85 * smoothstep(1.74, 1.77, r) * (1.0 - smoothstep(1.83, 1.86, r));
				// Shadow of the planet on the ring.
				float along = dot(q, sun_dir);
				float across = length(q - sun_dir * along);
				float shadow = along < 0.0 ? smoothstep(0.93, 1.06, across) : 1.0;
				vec3 ring_col = mix(vec3(0.50, 0.86, 0.86), vec3(0.95, 0.66, 0.88), smoothstep(1.5, 2.1, r));
				vec3 lit = ring_col * light_col * mix(0.06, 1.0, shadow) * strength * 0.95 + air_col * 0.45;
				col = mix(col, lit, ring * 0.72);
			}
		}
	}
}

// Rays that fan out from a low sun. They move slowly, as if clouds cut them.
vec3 sun_shafts(vec3 d) {
	float c = dot(d, sun_dir);
	float power = sun_visible * (1.0 - smoothstep(0.25, 0.65, sun_dir.y));
	if (power < 0.01 || c < 0.3) {
		return vec3(0.0);
	}
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), sun_dir));
	vec3 up = cross(sun_dir, right);
	vec2 p = vec2(dot(d, right), dot(d, up));
	float angle = atan(p.y, p.x) / TAU;
	float n = textureLod(detail_noise, vec2(angle, sky_clock.z * 0.0006), 2.0).r;
	n += textureLod(detail_noise, vec2(angle * 3.0, 0.5 - sky_clock.z * 0.0009), 1.0).r * 0.5;
	float ray = smoothstep(0.62, 1.0, n);
	return sun_color * ray * pow(c, 5.0) * smoothstep(0.02, 0.22, length(p)) * 0.16 * power;
}

vec2 cloud_uv(vec3 d) {
	return d.xz / (d.y + 0.16) * 0.105;
}

// Thickness of the cloud at a place (0 none). `fine` adds the small puffs.
float cloud_density(vec2 uv, float cover, bool fine) {
	float n = texture(shape_noise, uv + sky_clock.xy).r;
	float big = texture(shape_noise, uv * 0.31 + sky_clock.xy * 0.6 + 0.37).r;
	n = n * 0.68 + big * 0.42;
	if (fine) {
		n -= (texture(detail_noise, uv * 3.7 + sky_clock.xy * 2.1).r - 0.35) * 0.24;
	}
	return max(n - (1.0 - cover), 0.0);
}

// Returns colour (premultiplied) and opacity of the clouds above the horizon.
vec4 clouds(vec3 d, float dither) {
	if (d.y < 0.015) {
		return vec4(0.0);
	}
	vec2 uv = cloud_uv(d);
	// Keep the planet mostly clear, it is the landmark of this sky.
	float cover = coverage - 0.13 * smoothstep(0.90, 0.985, dot(d, PLANET_DIR));
	// Direction in which the sunlight crosses the layer, seen from above.
	vec2 to_light = cloud_light_dir.xz / (max(cloud_light_dir.y, 0.0) + 0.35) * 0.030;
	float towards = max(dot(d, cloud_light_dir), 0.0);
	vec3 col = vec3(0.0);
	float left = 1.0; // light that still passes

	if (cloud_steps <= 1) {
		float den = cloud_density(uv, cover, true);
		if (den > 0.0) {
			float shade = cloud_density(uv + to_light, cover, false);
			float light = exp(-shade * 7.5) * (0.50 + 0.50 * exp(-den * 5.0));
			light = clamp(light * 1.3, 0.0, 1.0);
			left = exp(-den * 13.0);
			col = mix(cloud_shade, cloud_lit, light) * (1.0 - left);
		}
	} else {
		float step_size = 1.0 / float(cloud_steps);
		for (int i = 0; i < cloud_steps; i++) {
			float h = (float(i) + dither) * step_size;
			vec2 q = uv * (1.0 + h * 0.10);
			// Flat bottoms and rounded tops.
			float den = cloud_density(q, cover + 0.02, true) - h * h * 0.20 - (1.0 - smoothstep(0.0, 0.12, h)) * 0.05;
			if (den > 0.0) {
				float shade = max(cloud_density(q + to_light * (1.0 - h * 0.5), cover, false) - h * 0.10, 0.0);
				float light = exp(-shade * 7.5) * mix(0.50, 1.25, h);
				float pass = exp(-den * 42.0 * step_size);
				col += mix(cloud_shade, cloud_lit, clamp(light * 1.15, 0.0, 1.1)) * left * (1.0 - pass);
				left *= pass;
				if (left < 0.03) {
					break;
				}
			}
		}
	}

	// Thin edges in front of the sun or moon light up.
	float a = 1.0 - left;
	col += mix(sun_color * sun_visible, vec3(0.35, 0.45, 0.7), night) * pow(towards, 10.0) * a * left * 1.6;
	col += sun_color * sun_visible * pow(towards, 260.0) * a * 1.1; // the sun shining through

	// High, thin streaks behind the main layer.
	vec2 wisp_uv = d.xz / (d.y + 0.30);
	float wisp = texture(detail_noise, wisp_uv * vec2(0.10, 0.27) + sky_clock.xy * 0.5).r;
	wisp *= texture(shape_noise, wisp_uv * 0.12 + 0.7).r;
	wisp = smoothstep(0.22, 0.60, wisp) * 0.42 * left;
	col += mix(cloud_lit, horizon_sun, 0.3) * wisp;
	a += wisp;

	// Distant clouds sink into the haze.
	return vec4(col, a) * smoothstep(0.015, 0.20, d.y);
}

// Endless layer of clouds far below the islands.
vec3 cloud_sea(vec3 d, vec3 haze, bool detailed) {
	float down = -d.y;
	vec3 deep = mix(cloud_shade, haze, 0.35);
	if (!detailed) {
		return mix(haze, mix(deep, cloud_lit, 0.45), smoothstep(0.0, 0.5, down));
	}
	float height = clamp(1.0 + player_position.y * 0.012, 0.4, 2.0);
	vec2 uv = d.xz / (down + 0.05) * 0.17 * height + player_position.xz * 0.0009;
	uv += sky_clock.xy * 0.7;
	vec2 to_light = normalize(cloud_light_dir.xz + vec2(1e-5)) * 0.018;
	float a = texture(shape_noise, uv).r * 0.7 + texture(shape_noise, uv * 2.7 + 0.3).r * 0.3;
	float b = texture(shape_noise, uv + to_light).r * 0.7 + texture(shape_noise, uv * 2.7 + 0.3 + to_light * 2.0).r * 0.3;
	a -= (texture(detail_noise, uv * 4.0).r - 0.5) * 0.22;
	float light = clamp(0.42 + (a - b) * 2.6 + (a - 0.5) * 0.9, 0.0, 1.0);
	vec3 col = mix(deep, cloud_lit, light);
	col = mix(mix(deep, middle, 0.45) * 0.8, col, smoothstep(0.25, 0.48, a)); // gaps between the clouds
	return mix(haze, col, smoothstep(0.0, 0.30, down));
}

// Everything except the clouds above the horizon. Used by all passes.
vec3 background(vec3 d, bool detailed) {
	vec3 haze = air(vec3(d.x, max(d.y, 0.0), d.z) / length(vec3(d.x, max(d.y, 0.0), d.z) + 1e-5));
	if (d.y < -0.002) {
		return cloud_sea(d, haze, detailed);
	}
	vec3 col = haze;
	if (detailed) {
		if (night > 0.02) {
			col += stars(d) * night * smoothstep(0.02, 0.35, d.y);
		}
		add_moon(d, col);
		col += sun_shafts(d);
		// The sun itself. Left out of the radiance map: the light already gives a highlight.
		float c = dot(d, sun_dir);
		col += sun_color * smoothstep(0.99955, 0.99975, c) * 10.0 * smoothstep(-0.02, 0.02, d.y) * sun_visible;
	}
	vec3 before = col;
	add_planet(d, col, detailed);
	return mix(before, col, smoothstep(0.0, 0.12, d.y));
}
