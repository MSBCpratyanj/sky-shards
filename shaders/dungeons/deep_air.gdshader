shader_type spatial;
// What floats in the air of a dungeon: dust, embers, snow, spores or petals. One mesh for each room: VERTEX is where a mote
// starts, UV its corner (-1..1), UV2.x its size, UV2.y its seed. It moves through the whole room and comes in again.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 color : source_color = vec3(1.0, 0.85, 0.6);
uniform vec3 room = vec3(20.0, 8.0, 24.0);
uniform vec3 drift = vec3(0.1, -0.15, 0.05); // metres per second
uniform float petal = 0.0; // 1 = turning leaves instead of round motes
uniform float strength = 0.8;

varying float shown;

void vertex() {
	float seed = UV2.y;
	vec3 at = VERTEX + drift * TIME * (0.6 + 0.8 * seed);
	at += vec3(sin(TIME * 0.5 + seed * 40.0), sin(TIME * 0.37 + seed * 70.0) * 0.5, cos(TIME * 0.43 + seed * 55.0)) * 0.5;
	at = mod(at, room);
	float edge = min(min(at.y, room.y - at.y), 1.0);
	vec3 seen = (VIEW_MATRIX * MODEL_MATRIX * vec4(at, 1.0)).xyz;
	float blink = 0.55 + 0.45 * sin(TIME * (0.6 + seed) + seed * 90.0);
	shown = edge * smoothstep(0.4, 1.6, -seen.z) * smoothstep(26.0, 14.0, -seen.z) * mix(blink, 1.0, petal);
	vec2 corner = UV;
	if (petal > 0.5) {
		float a = TIME * (0.5 + seed) + seed * 50.0;
		corner = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * vec2(UV.x * (0.35 + 0.65 * abs(sin(a * 1.7))), UV.y);
	}
	POSITION = PROJECTION_MATRIX * vec4(seen + vec3(corner * UV2.x, 0.0), 1.0);
}

void fragment() {
	float away = length(UV);
	float dot_ = pow(max(1.0 - away, 0.0), 1.6);
	float leaf = 1.0 - smoothstep(0.85, 1.0, abs(UV.x) * 1.5 + UV.y * UV.y);
	ALBEDO = color;
	ALPHA = mix(dot_, leaf * 0.9, petal) * shown * strength;
}
