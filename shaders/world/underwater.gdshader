shader_type spatial;
// What one sees below the surface of a lake: one picture over the whole screen, drawn by scripts/world/underwater.gd only
// while the camera is in the water. From the depth of each pixel it works out how much water lies in between.
//   haze      water swallows red first, then green, and scatters its own colour; it gets darker further down
//   ripples   light that the waves gather on everything below, and shafts of it in the water
//   surface   from below: a round window to the sky (light bends, so all of it fits into 97 degrees), a mirror around it
render_mode unshaded, depth_test_disabled, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;

uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D ripples : filter_linear_mipmap, repeat_enable; // see tools/assets/make_caustics.py
uniform float level = -1000.0; // height of the surface
uniform vec3 sun_way = vec3(0.3, 0.9, 0.2); // to the sun or the moon
uniform vec3 sun_light = vec3(1.0); // 1 = full daylight
uniform vec3 sky_high = vec3(0.2, 0.4, 0.8);
uniform vec3 sky_low = vec3(0.7, 0.8, 0.9);
uniform float brightness = 1.0; // of the water itself: day 1, night and caves less
uniform int shafts = 5; // steps, 0 = none

const vec3 SWALLOWED = vec3(0.30, 0.070, 0.055); // share of red, green and blue lost in a metre
const vec3 WATER = vec3(0.020, 0.235, 0.290);
const float NEAR = 0.0605; // where the camera begins to see, see player_camera.gd

vec2 slope_at(vec2 p, float lod) {
	vec2 a = textureLod(ripples, p * 0.17 + vec2(TIME * 0.021, TIME * 0.013), lod).ba;
	vec2 b = textureLod(ripples, p.yx * 0.39 - vec2(TIME * 0.031, -TIME * 0.024), lod).ba;
	return (a - 0.5) * 1.7 + (b.yx - 0.5) * 1.3;
}

// Light that the waves gather: 1 on average, up to 5 where the rays meet. `p` lies on the surface.
float gathered(vec2 p, float lod) {
	float a = textureLod(ripples, p * 0.23 + vec2(TIME * 0.017, TIME * 0.011), lod).r;
	float b = textureLod(ripples, p * 0.29 + vec2(0.37 - TIME * 0.015, TIME * 0.014), lod).g;
	float both = min(a, b);
	return both * both * 5.0;
}

// The colour of a long way through water in this direction.
vec3 haze(vec3 way, float depth) {
	float up = way.y * 0.5 + 0.5;
	float glare = pow(max(dot(way, sun_way), 0.0), 5.0);
	vec3 color = WATER * mix(0.42, 1.5, up * up) + vec3(0.03, 0.10, 0.09) * smoothstep(0.55, 1.0, up);
	color += sun_light * vec3(0.05, 0.17, 0.16) * glare;
	return color * brightness * exp(-SWALLOWED * depth * 1.1);
}

vec3 shown(vec2 uv, bool srgb) { // OpenGL works with other numbers for the same colours
	vec3 color = textureLod(screen, uv, 0.0).rgb;
	return srgb ? pow(color, vec3(2.2)) : color;
}

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	float raw = textureLod(depth_tex, SCREEN_UV, 0.0).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec4 seen = INV_PROJECTION_MATRIX * vec4(vec3(SCREEN_UV, raw) * 2.0 - 1.0, 1.0);
#else
	vec4 seen = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw, 1.0);
#endif
	vec4 ahead = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, 0.5, 1.0);
	vec3 look = normalize(ahead.xyz / ahead.w);
	vec3 way = normalize((INV_VIEW_MATRIX * vec4(look, 0.0)).xyz);
	vec3 eye = INV_VIEW_MATRIX[3].xyz;
	float far = length(seen.xyz) / max(abs(seen.w), 0.00001);
	far = min(far, 4000.0);

	// The waterline, when the camera is half in the water.
	vec3 lens = eye + way * NEAR / max(-look.z, 0.1);
	float over = lens.y - level - sin(lens.x * 21.0 + TIME * 2.6) * 0.0010 - sin(lens.z * 17.0 - TIME * 2.1) * 0.0010;
	if (over > 0.0008) {
		discard;
	}
	float line = smoothstep(-0.0016, 0.0, over);

	float under = max(level - eye.y, 0.0); // depth of the eye
	float to_surface = way.y > 0.0001 ? under / way.y : 100000.0;
	bool surface = far > to_surface;
	float path = min(far, to_surface);
	vec3 at = eye + way * path;
	vec3 side = cross(dFdx(at), dFdy(at));
	float depth = max(level - at.y, 0.0);
	vec2 lean = sun_way.xz / max(sun_way.y, 0.35) * 0.72; // the sun stands steeper in the water
	vec3 fog = haze(way, mix(under, depth, 0.35));
	vec3 through = exp(-SWALLOWED * path);
	float dense = 1.0 - exp(-0.105 * path);
	float sun = max(sun_light.r, max(sun_light.g, sun_light.b));

	vec3 color; // of what is there, before the haze
	vec3 extra = vec3(0.0);
	if (surface) {
		float lod = clamp(log2(path * 0.35), 0.0, 6.0);
		vec2 slope = slope_at(at.xz, lod) * mix(1.0, 0.45, smoothstep(4.0, 30.0, path));
		vec3 up = normalize(vec3(slope.x * 0.30, 1.0, slope.y * 0.30));
		float facing = max(dot(way, up), 0.0);
		float k = 1.0 - 1.33 * 1.33 * (1.0 - facing * facing); // below 0 the surface is a mirror
		float open = smoothstep(0.0, 0.16, k);
		vec3 out_there = normalize(1.33 * way + (sqrt(max(k, 0.0)) - 1.33 * facing) * up);
		vec3 sky = mix(sky_low, sky_high, smoothstep(0.0, 0.75, out_there.y));
		vec3 glint = sun_light * (pow(max(dot(out_there, sun_way), 0.0), 260.0) * 9.0 + pow(max(dot(out_there, sun_way), 0.0), 18.0) * 0.45);
		// The world above, seen along the bent ray. What is not in the picture gets the colour of the sky.
		vec4 spot = PROJECTION_MATRIX * vec4((VIEW_MATRIX * vec4(out_there, 0.0)).xyz, 1.0);
		vec2 uv = spot.xy / max(spot.w, 0.0001) * 0.5 + 0.5;
		vec2 edge = min(uv, 1.0 - uv);
		float inside = smoothstep(0.0, 0.10, min(edge.x, edge.y)) * step(0.001, spot.w);
		if (inside > 0.0) {
			float raw_there = textureLod(depth_tex, uv, 0.0).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
			vec4 there = INV_PROJECTION_MATRIX * vec4(vec3(uv, raw_there) * 2.0 - 1.0, 1.0);
#else
			vec4 there = INV_PROJECTION_MATRIX * vec4(uv * 2.0 - 1.0, raw_there, 1.0);
#endif
			float height = eye.y + out_there.y * length(there.xyz) / max(abs(there.w), 0.00001);
			sky = mix(sky, shown(uv, OUTPUT_IS_SRGB), inside * step(level - 0.05, height));
		}
		vec3 mirror = haze(vec3(way.x, -way.y, way.z), under * 0.5 + 1.2) * 1.15 + sun_light * vec3(0.02, 0.07, 0.07) * gathered(at.xz * 1.3, max(lod, 1.0));
		mirror *= 1.0 + slope.x * 0.35;
		color = mix(mirror, sky * vec3(0.80, 0.98, 1.0) + glint, open);
	} else {
		color = shown(SCREEN_UV, OUTPUT_IS_SRGB);
		// Ripples of light on whatever looks up.
		float upward = abs(side.y) / max(length(side), 0.0000001);
		upward = mix(0.25, 1.0, clamp(upward, 0.0, 1.0));
		vec2 above = at.xz + lean * depth;
		float lod = clamp(log2(path * 0.30), 0.0, 5.0) + smoothstep(1.0, 9.0, depth) * 1.6;
		float light = gathered(above, lod);
		float light_red = gathered(above + vec2(0.025, 0.015), lod);
		vec3 play = vec3(light_red, mix(light, light_red, 0.3), light) - 0.75;
		play *= upward * sun * smoothstep(0.0, 0.5, depth) * exp(-0.10 * depth);
		vec3 down = exp(-SWALLOWED * depth * 0.75);
		color *= down * (1.0 + play * 1.15);
	}

	// Shafts: light on the way to the eye.
	if (shafts > 0 && sun > 0.02) {
		float reach = min(path, 15.0);
		float glow = 0.0;
		for (int i = 0; i < shafts; i++) {
			float t = reach * (float(i) + 0.5) / float(shafts);
			vec3 p = eye + way * t;
			float d = max(level - p.y, 0.0);
			glow += max(gathered((p.xz + lean * d) * 0.62, 2.2) - 0.72, 0.0) * exp(-0.16 * d - 0.09 * t);
		}
		glow *= reach / float(shafts);
		extra += sun_light * vec3(0.055, 0.135, 0.125) * glow * mix(0.45, 1.5, pow(max(dot(way, sun_way), 0.0), 3.0));
	}

	color = color * through + fog * dense + extra;
	color = mix(color, vec3(0.65, 0.85, 0.88) * brightness * 0.7, line * 0.55);
	color = max(color, 0.0);
	ALBEDO = OUTPUT_IS_SRGB ? pow(color, vec3(1.0 / 2.2)) : color;
}
