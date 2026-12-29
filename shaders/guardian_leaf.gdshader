shader_type spatial;
render_mode cull_disabled;
// Leaves, fronds and petals on guardians: thin, so light shines through. Dry while it sleeps.

global uniform float night_amount;

uniform sampler2D leaf_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform float life = 1.0;
uniform float dry = 0.0; // 1 = brown
uniform vec3 dry_tint : source_color = vec3(0.62, 0.44, 0.30);
uniform float glow = 0.0;

varying float open;

void vertex() {
	open = UV2.y;
	float sway = sin(TIME * 1.7 + CUSTOM0.x * 3.0 + CUSTOM0.y * 2.0) * UV2.x * UV.y;
	VERTEX += NORMAL * sway * 1.5;
}

void fragment() {
	vec3 tint = OUTPUT_IS_SRGB ? COLOR.rgb : pow(COLOR.rgb, vec3(2.2));
	float veins = texture(leaf_albedo, UV).g;
	float light = dot(tint, vec3(0.30, 0.59, 0.11));
	tint = mix(tint, light * dry_tint * 1.7, dry);
	vec3 color = tint * mix(0.75, 1.25, veins) * mix(0.72, 1.0, UV.y);
	ALBEDO = color * open;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	BACKLIGHT = color * 0.55;
	ROUGHNESS = 0.7;
	SPECULAR = 0.25;
	AO = open;
	EMISSION = tint * (COLOR.a * mix(0.7, 1.6, night_amount) + glow * mix(0.10, 0.5, night_amount)) * life;
}
