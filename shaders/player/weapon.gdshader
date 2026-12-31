shader_type spatial;
// All weapons: every part and colour of a model in one material, see scripts/weapons/weapon_shapes.gd.
// COLOR.rgb = colour, UV = metallic and roughness, UV2.x = how much it glows by itself, UV2.y = kind of the part.
// COLOR.a = how far a ribbon or a string moves at this place. VERTEX is in tool space: handle at the origin, tip along -z.
render_mode diffuse_burley, specular_schlick_ggx;

const float CRYSTAL = 1.0;
const float RIBBON = 2.0;
const float STRING = 3.0;
const float BOLT = 4.0;

uniform float charge : hint_range(0.0, 1.0) = 1.0; // energy in the crystals, 0 = none
uniform float flash = 0.0; // 1 = the moment of a shot or a hit
uniform float opacity : hint_range(0.0, 1.0) = 1.0; // like the body when the camera is close
uniform vec3 energy_color : source_color = vec3(0.2, 0.9, 1.0);
uniform float flow = 0.25; // how much the energy inside the crystals shows
uniform float flow_speed = 1.0;
uniform float size = 1.0; // of the weapon, 1 = as in its file
// Only for a barrel with a crystal in front:
uniform float barrel = 0.0;
uniform vec3 front = vec3(0.0);
uniform vec2 lens = vec2(0.0); // y and z of the round crystals at the sides
// Only for a crossbow:
uniform float pulled = 1.0; // 1 = the string is drawn, 0 = it is straight
uniform float pull = 0.0; // metres between the two
uniform float loaded = 1.0; // 0 = without a bolt
uniform vec3 bolt_middle = vec3(0.0);
// Ribbons:
uniform vec3 drift = vec3(0.0); // where moving and turning drags them, in tool space

varying vec3 place;
varying vec3 tint;

void vertex() {
	float kind = floor(UV2.y + 0.5);
	if (kind == RIBBON) {
		float far = COLOR.a;
		float beat = sin(TIME * 3.1 - far * 4.0) + 0.5 * sin(TIME * 5.3 - far * 6.0 + VERTEX.y * 30.0);
		VERTEX += (drift + vec3(beat * 0.014, beat * 0.006, 0.0)) * far * far;
	} else if (kind == STRING) {
		VERTEX.z -= pull * (1.0 - pulled) * COLOR.a;
	} else if (kind == BOLT) {
		VERTEX = mix(bolt_middle, VERTEX, loaded);
	}
	place = VERTEX;
	tint = OUTPUT_IS_SRGB ? COLOR.rgb : pow(COLOR.rgb, vec3(2.2)); // Compatibility lights in sRGB
}

void fragment() {
	if (opacity < 0.999) {
		float noise = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));
		if (noise >= opacity) {
			discard;
		}
	}
	float kind = floor(UV2.y + 0.5);
	float glow = UV2.x;
	float crystal = kind == CRYSTAL ? 1.0 : 0.0;
	float time = TIME * flow_speed;
	vec3 p = place / size;
	// Slow waves of energy: out of the middle of the side crystals, or along the weapon to its tip.
	float ways = barrel > 0.5 ? length(p.yz - lens / size) * 150.0 - TIME * 2.6 : p.z * 26.0 + time * 1.9 + sin(p.y * 34.0 + time) * 0.9;
	float waves = sin(ways + sin(p.y * 21.0 - p.z * 17.0 + time * 0.7) * 1.3) * 0.5 + 0.5;
	float beat = sin(TIME * 2.1) * 0.5 + 0.5;
	float energy = mix(0.05, 0.80 + 0.14 * beat + 0.26 * waves * waves, charge) + flash * 1.5;

	ALBEDO = mix(tint, tint * mix(0.22, 0.45, charge), glow);
	METALLIC = UV.x;
	ROUGHNESS = max(UV.y, 0.42); // smoother parts glare in this sun
	SPECULAR = 0.3;
	EMISSION = tint * glow * energy * 1.05 + vec3(0.22) * glow * (waves * 0.35 * charge + flash);
	if (crystal > 0.5) {
		float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.5);
		float vein = pow(waves, 3.0);
		EMISSION += (tint * (0.10 + flow * vein) + energy_color * (rim * 0.22 + flow * 0.22 * vein)) * mix(0.12, 1.0, charge);
		EMISSION += (tint * 0.6 + energy_color * 0.35) * flash;
		ROUGHNESS = 0.24;
		SPECULAR = 0.55;
	}
	if (barrel > 0.5) { // the front crystal lights the inside of the funnel
		vec3 from_front = p - front / size;
		float inside = (1.0 - glow) * smoothstep(0.088, 0.058, length(from_front.xy)) * smoothstep(0.045, 0.0, from_front.z);
		EMISSION += energy_color * inside * energy * 0.55;
	}
}
