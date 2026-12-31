shader_type spatial;
// Sand that runs over the edge of an isle and is carried away by the wind, with the vertices of land_river.gdshader: UV.x
// -1..1 across, UV.y seconds since its start, UV2.x how much it falls, UV2.y half its width, COLOR.g how much is there.
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;

uniform sampler2D macro_noise : filter_linear_mipmap, repeat_enable;
uniform sampler2D body_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 tint = vec3(1.25, 0.98, 0.78);

varying float fall;
varying float across;

void vertex() {
	fall = UV2.x;
	across = UV.x * UV2.y;
	float lump = textureLod(macro_noise, vec2(across * 0.09, (UV.y - TIME * 0.8) * 0.2), 0.0).r - 0.5;
	VERTEX += NORMAL * lump * 1.1 * fall * (1.0 - UV.x * UV.x * 0.5);
}

void fragment() {
	float run = UV.y - TIME * mix(0.35, 0.8, fall);
	float a = texture(macro_noise, vec2(across * 0.16, run * 0.10)).r;
	float fine = texture(macro_noise, vec2(across * 0.85 + a * 0.2, run * 0.36 + 0.3)).r;
	float side = 1.0 - abs(UV.x);
	float there = COLOR.g * smoothstep(0.0, mix(0.55, 0.40, fall), side + (fine - 0.5) * 0.35);
	float veil = a * 0.45 + fine * 0.55;
	if (there < 1.02 - smoothstep(0.30, 0.62, veil) * mix(1.0, 0.72, fall)) {
		discard;
	}
	vec4 grain = texture(body_albedo, vec2(run * 0.22, across * 0.35));
	ALBEDO = grain.rgb * tint * mix(0.72, 1.12, veil) * mix(1.0, 0.92 + veil * 0.3, fall);
	ROUGHNESS = 1.0;
	BACKLIGHT = vec3(0.30, 0.20, 0.10) * fall;
}
