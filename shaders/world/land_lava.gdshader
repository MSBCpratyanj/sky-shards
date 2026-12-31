shader_type spatial;
// Lakes of lava (scripts/world/land_lava.gd): plates of dark crust drift on it, between them it glows. UV.x is the depth in metres.
render_mode diffuse_lambert, specular_disabled;

uniform sampler2D macro_noise : filter_linear_mipmap, repeat_enable;
uniform sampler2D crust_albedo : source_color, filter_linear_mipmap, repeat_enable; // a = height, low in the cracks

varying vec3 at;

void vertex() {
	at = VERTEX;
	VERTEX.y += (sin(TIME * 0.55 + at.x * 0.31) + sin(TIME * 0.43 + at.z * 0.27)) * 0.05;
}

vec3 glow(float hot) {
	vec3 color = mix(vec3(0.30, 0.012, 0.0), vec3(1.25, 0.13, 0.008), smoothstep(0.0, 0.45, hot));
	color = mix(color, vec3(1.9, 0.60, 0.07), smoothstep(0.35, 0.75, hot));
	return mix(color, vec3(2.2, 1.15, 0.26), smoothstep(0.80, 1.2, hot));
}

void fragment() {
	vec2 p = at.xz;
	vec2 way = vec2(texture(macro_noise, p * 0.006).r, texture(macro_noise, p.yx * 0.006 + 0.4).r) - 0.5;
	// Two copies move along and take turns, so that the plates never get stretched far.
	float t = TIME * 0.022;
	float a = fract(t);
	float b = fract(t + 0.5);
	vec4 one = texture(crust_albedo, p * 0.085 + way * a * 1.6 + floor(t) * 0.37);
	vec4 two = texture(crust_albedo, p.yx * 0.085 - way * b * 1.6 + floor(t + 0.5) * 0.23 + 0.5);
	float share = abs(a * 2.0 - 1.0);
	vec4 crust = mix(one, two, smoothstep(0.3, 0.7, share));
	float broad = texture(macro_noise, p * 0.017 + vec2(TIME * 0.004, -TIME * 0.003)).r;
	float shore = smoothstep(0.55, 0.05, UV.x);
	// Low places are cracks; where it wells up the crust is thin and everything shines.
	float thin = smoothstep(0.46, 0.70, broad) * 0.55 + shore * 0.35;
	float hot = smoothstep(0.50 + thin * 0.5, 0.10 + thin * 0.35, crust.a) + thin * 0.45;
	hot *= 0.90 + 0.10 * sin(TIME * 0.9 + broad * 23.0);
	ALBEDO = crust.rgb * 0.75 * (1.0 - clamp(hot, 0.0, 1.0));
	EMISSION = glow(hot) * smoothstep(0.02, 0.30, hot) * 0.80;
	ROUGHNESS = 0.9;
}
