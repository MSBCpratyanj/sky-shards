shader_type canvas_item;
// One island on the map (scripts/ui/map/map_picture.gd), painted from the pictures of its ground:
//   splat_map  r earth, g moss, b rock, a gravel      extra_map  rg direction of the ground, b mud, a shade
//   water_map  r water, g its depth                   rim_map    the shore, metres from the middle by direction
// The light and the cliff below the shore follow the screen, not the island: islands turn when they dock.

uniform sampler2D splat_map : filter_linear_mipmap, repeat_disable;
uniform sampler2D extra_map : filter_linear_mipmap, repeat_disable;
uniform sampler2D height_map : filter_linear, repeat_disable;
uniform sampler2D water_map : filter_linear_mipmap, repeat_disable;
uniform sampler2D rim_map : filter_linear, repeat_enable;
uniform sampler2D noise_map : filter_linear_mipmap, repeat_enable;
uniform float map_size = 353.0; // metres that the pictures cover
uniform float side = 460.0; // metres of this rectangle
uniform float turn = 0.0; // of the island on the map
uniform float pixel = 1.0; // metres of one point of the screen
uniform float drop = 30.0; // metres of cliff that are seen
uniform vec3 grass = vec3(0.48, 0.64, 0.36);
uniform vec3 moss = vec3(0.34, 0.52, 0.38);
uniform vec3 earth = vec3(0.80, 0.66, 0.48);
uniform vec3 rock = vec3(0.62, 0.58, 0.66);

float rim(vec2 p) {
	return textureLod(rim_map, vec2(atan(p.y, p.x) / TAU + 0.5 / float(textureSize(rim_map, 0).x), 0.5), 0.0).r;
}

float wave(vec2 p) {
	return textureLod(noise_map, p, 0.0).r;
}

vec3 ground(vec2 p, vec2 to_light, float shore) {
	// Brush strokes: the borders of the colours wander a little.
	vec2 brush = vec2(wave(p * 0.021), wave(p.yx * 0.023 + 0.4)) - 0.5;
	vec2 uv = (p + brush * 7.0) / map_size + 0.5;
	vec4 splat = texture(splat_map, uv);
	vec4 extra = texture(extra_map, p / map_size + 0.5);
	float height = texture(height_map, p / map_size + 0.5).r;
	float broad = wave(p * 0.0031 + 0.2);

	vec3 color = grass * mix(vec3(0.86, 0.94, 1.02), vec3(1.14, 1.05, 0.88), smoothstep(0.3, 0.7, broad));
	color = mix(color, moss, smoothstep(0.25, 0.8, splat.g) * 0.85);
	color = mix(color, earth, smoothstep(0.2, 0.75, splat.r));
	color = mix(color, mix(earth, rock, 0.6) * 1.12, smoothstep(0.25, 0.8, splat.a) * 0.8);
	color = mix(color, rock, smoothstep(0.25, 0.7, splat.b));
	color = mix(color, earth * vec3(0.52, 0.47, 0.44), extra.b * 0.75);
	color *= 1.0 + clamp(height, -10.0, 40.0) * 0.006;
	color *= 0.93 + 0.14 * wave(p * 0.09);

	vec3 n = vec3(extra.r * 2.0 - 1.0, 0.0, extra.g * 2.0 - 1.0);
	n.y = sqrt(max(1.0 - dot(n.xz, n.xz), 0.05));
	n.xz *= 1.5;
	float light = dot(normalize(n), normalize(vec3(to_light.x, 1.15, to_light.y))) / 0.754;
	color *= mix(vec3(0.50, 0.50, 0.74), vec3(1.10, 1.06, 0.98), smoothstep(0.25, 1.15, light));
	color *= mix(0.72, 1.0, extra.a);

	// Lines of equal height, only from close by.
	float steps = height / 4.0;
	float wide = fwidth(steps);
	float line = smoothstep(wide * 1.6, wide * 0.4, abs(fract(steps + 0.5) - 0.5)) * smoothstep(0.45, 0.12, wide);
	color *= 1.0 - 0.13 * line;

	color = mix(color, earth * 1.28 + 0.05, smoothstep(4.5, 0.6, shore) * 0.55); // a light edge

	vec4 water = texture(water_map, p / map_size + 0.5);
	float wet = smoothstep(0.35, 0.60, water.r);
	if (water.r > 0.02) {
		float ripple = smoothstep(0.60, 0.68, wave(p * vec2(0.010, 0.035) + TIME * vec2(0.004, 0.002)));
		vec3 lake = mix(vec3(0.44, 0.83, 0.84), vec3(0.13, 0.42, 0.62), smoothstep(0.0, 0.8, water.g / max(water.r, 0.05)));
		lake += ripple * 0.10;
		color = mix(color, earth * 1.2 + 0.06, smoothstep(0.02, 0.35, water.r) * 0.65);
		color = mix(color, lake, wet);
		color = mix(color, vec3(0.86, 0.97, 0.95), smoothstep(0.38, 0.55, water.r) * smoothstep(0.80, 0.60, water.r) * 0.6);
	}
	return color;
}

void fragment() {
	vec2 p = (UV - 0.5) * side;
	float c = cos(turn);
	float s = sin(turn);
	vec2 down = vec2(s, c); // of the screen, as seen on the island
	vec2 to_light = vec2(-0.62 * c - 0.62 * s, 0.62 * s - 0.62 * c);
	float shore = rim(p) - length(p);
	if (shore < -drop * 1.7 - 20.0) {
		discard; // open sky
	}
	float soft = max(pixel, 0.3);
	float top = smoothstep(-soft, soft, shore);

	// The cliff: the outline again and again, lower and smaller.
	vec4 cliff = vec4(0.0);
	if (top < 0.99) {
		float around = atan(p.y, p.x);
		float ragged = wave(vec2(around * 0.9, 0.31)) * 0.65 + wave(vec2(around * 2.9, 0.77)) * 0.35;
		float deep = drop * mix(0.40, 1.50, smoothstep(0.32, 0.72, ragged));
		const int LAYERS = 16;
		for (int i = 0; i < LAYERS; i++) {
			float k = (float(i) + 0.5) / float(LAYERS);
			vec2 q = (p - down * deep * k) * (1.0 + 0.10 * k * k);
			float over = rim(q) - length(q);
			if (over > 0.0) {
				// Broad pillars of stone with a few layers across.
				float pillars = wave(vec2(around * 4.2, k * 0.05)) * 0.7 + wave(vec2(around * 11.0, k * 0.12 + 0.5)) * 0.3;
				float layers = wave(vec2(around * 0.8 + 0.2, k * 0.9));
				vec3 stone = mix(rock * vec3(0.90, 0.82, 0.80), rock * vec3(0.28, 0.30, 0.52), smoothstep(-0.05, 0.9, k));
				stone *= mix(0.72, 1.20, smoothstep(0.34, 0.66, pillars)) * mix(0.90, 1.10, smoothstep(0.4, 0.6, layers));
				cliff = vec4(stone, smoothstep(1.0, 0.72, k));
				break;
			}
		}
		// Haze around everything.
		float far = max(-shore, 0.0);
		float haze = exp(-far / 11.0) * 0.26;
		cliff.rgb = mix(vec3(0.62, 0.78, 1.0), cliff.rgb, cliff.a);
		cliff.a = cliff.a + haze * (1.0 - cliff.a);
	}
	vec3 color = cliff.rgb;
	if (top > 0.01) {
		color = mix(cliff.rgb, ground(p, to_light, shore), top);
	}
	COLOR = vec4(color, max(top, cliff.a));
}
