shader_type canvas_item;
// Mist over what the player has not seen of an island (scripts/ui/map/map_picture.gd). `hidden` = nothing is known of it yet.

uniform sampler2D known_map : filter_linear, repeat_disable; // squares, white where the player was near
uniform sampler2D rim_map : filter_linear, repeat_enable;
uniform sampler2D noise_map : filter_linear_mipmap, repeat_enable;
uniform float known_size = 352.0; // metres
uniform float side = 460.0;
uniform float turn = 0.0;
uniform float hidden = 0.0;
uniform float pixel = 1.0; // metres of one point of the screen

float known(vec2 p) {
	vec2 uv = p / known_size + 0.5;
	vec2 far = vec2(6.0 / known_size, 0.0);
	return texture(known_map, uv).r * 0.28 + 0.18 * (texture(known_map, uv + far).r + texture(known_map, uv - far).r
			+ texture(known_map, uv + far.yx).r + texture(known_map, uv - far.yx).r);
}

void fragment() {
	vec2 p = (UV - 0.5) * side;
	float shore = textureLod(rim_map, vec2(atan(p.y, p.x) / TAU, 0.5), 0.0).r - length(p);
	if (shore < -45.0) {
		discard; // open sky
	}
	float c = cos(turn);
	float s = sin(turn);
	vec2 flat_ = vec2(c * p.x - s * p.y, s * p.x + c * p.y); // as on the screen
	// Calm, broad clouds. Seen from far away they are larger still, or they would only be grain.
	float big = mix(1.0, 0.45, smoothstep(0.7, 1.8, pixel));
	float a = textureLod(noise_map, flat_ * 0.0024 * big + vec2(TIME * 0.0016, 0.0), 2.0).r;
	float b = textureLod(noise_map, flat_ * vec2(0.0052, 0.0076) * big + vec2(-TIME * 0.0024, a * 0.10), 2.0).r;
	float cloud = smoothstep(0.26, 0.74, a * 0.62 + b * 0.38);
	float mist = 1.0 - smoothstep(0.30, 0.78, known(p + (vec2(a, b) - 0.5) * 16.0));
	float edge = mix(smoothstep(-5.0, 7.0, shore + (b - 0.5) * 14.0), smoothstep(-20.0, 46.0, shore + (cloud - 0.5) * 42.0), hidden);
	vec3 color = mix(vec3(0.40, 0.50, 0.71), vec3(0.72, 0.80, 0.93), cloud);
	color = mix(color, color * vec3(0.66, 0.70, 0.84), hidden);
	COLOR = vec4(color, edge * mix(mist * mix(0.58, 0.86, cloud), mix(0.42, 0.78, cloud), hidden));
}
