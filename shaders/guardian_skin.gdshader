shader_type spatial;
// Stone, bark and hide of the guardians. The grain is laid on triplanar where the body is at rest, so
// it moves with the limbs. See scripts/guardians/sculpt.gd for what the vertices carry.

global uniform float night_amount;

uniform sampler2D grain_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D grain_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D grain_orm : filter_linear_mipmap, repeat_enable;
uniform sampler2D moss_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D macro_noise : filter_linear_mipmap, repeat_enable;
uniform float tiles = 0.5;
uniform float grain = 1.0; // how strong the texture is
uniform float own_color = 0.3; // how much of the texture's own colour stays
uniform float brightness = 1.5;
uniform float bump = 1.0;
uniform float wet = 0.0;
uniform float moss = 0.3;
uniform vec3 moss_tint : source_color = vec3(0.75, 1.0, 0.85);
uniform vec3 glow_wild : source_color = vec3(1.0, 0.45, 0.2);
uniform vec3 glow_calm : source_color = vec3(0.3, 1.0, 0.9);
uniform vec3 eye_color : source_color = vec3(0.5, 1.0, 0.95);
uniform float glow = 1.0;
uniform float life = 1.0; // 0 = asleep: grey, and more moss
uniform float calm = 0.0;
uniform float eyes = 1.0;
uniform float pulse = 0.0; // the glow flares up before a blow

varying vec3 rest;
varying vec3 rest_normal;
varying vec2 marks; // metal, eye

void vertex() {
	rest = vec3(UV, UV2.x);
	rest_normal = CUSTOM0.xyz;
	marks = vec2(CUSTOM0.w, UV2.y);
}

void fragment() {
	vec3 n = normalize(rest_normal);
	vec3 p = rest * tiles;
	vec3 w = pow(abs(n), vec3(5.0));
	w = max(w / (w.x + w.y + w.z) - 0.06, 0.0);
	w /= w.x + w.y + w.z;
	vec3 dx = dFdx(p);
	vec3 dy = dFdy(p);
	float lod = max(log2(max(dot(dx, dx), dot(dy, dy)) + 1e-12) * 0.5 + 9.1, 0.0);

	vec4 stone = vec4(0.0);
	vec3 bend = vec3(0.0);
	vec2 orm = vec2(0.0);
	if (w.x > 0.0) {
		vec2 uv = vec2(p.z, -p.y);
		stone += textureLod(grain_albedo, uv, lod) * w.x;
		vec2 t = textureLod(grain_normal, uv, lod).xy * 2.0 - 1.0;
		bend += vec3(0.0, t.y, t.x) * w.x;
		orm += textureLod(grain_orm, uv, lod).rg * w.x;
	}
	if (w.y > 0.0) {
		stone += textureLod(grain_albedo, p.xz, lod) * w.y;
		vec2 t = textureLod(grain_normal, p.xz, lod).xy * 2.0 - 1.0;
		bend += vec3(t.x, 0.0, -t.y) * w.y;
		orm += textureLod(grain_orm, p.xz, lod).rg * w.y;
	}
	if (w.z > 0.0) {
		vec2 uv = vec2(p.x, -p.y);
		stone += textureLod(grain_albedo, uv, lod) * w.z;
		vec2 t = textureLod(grain_normal, uv, lod).xy * 2.0 - 1.0;
		bend += vec3(t.x, t.y, 0.0) * w.z;
		orm += textureLod(grain_orm, uv, lod).rg * w.z;
	}
	float light = dot(stone.rgb, vec3(0.30, 0.59, 0.11));
	vec3 tex = mix(vec3(light), stone.rgb, own_color) * brightness * 2.0;
	float drift = textureLod(macro_noise, p.xz * 0.35 + p.y * 0.27, 0.0).r;
	vec3 tint = OUTPUT_IS_SRGB ? COLOR.rgb : pow(COLOR.rgb, vec3(2.2));
	vec3 color = tint * mix(vec3(1.0), tex, grain) * mix(0.78, 1.2, drift);

	// The bumps were made for the body at rest: turn them the way the skin has turned.
	vec3 now = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float up = now.y;
	float eye = step(0.5, marks.y);
	float metal = marks.x * mix(0.55, 1.0, life);

	float asleep = 1.0 - life;
	float grey = dot(color, vec3(0.30, 0.59, 0.11));
	color = mix(color, vec3(grey) * vec3(1.02, 0.97, 1.06) + 0.015, asleep * 0.55);
	float mossy = smoothstep(0.30, 0.95, up + (drift - 0.5) * 1.1 - stone.a * 0.3 + (moss + asleep * 0.22 - 0.5)) * step(0.01, moss) * (1.0 - eye);
	if (mossy > 0.01) {
		vec4 cover = textureLod(moss_albedo, p.xz * 2.2, lod + 1.1);
		float k = smoothstep(0.35, 0.65, mossy + (cover.a - stone.a) * 0.35);
		color = mix(color, cover.rgb * moss_tint, k);
		orm = mix(orm, vec2(0.7 + 0.3 * cover.a, 0.95), k);
		metal *= 1.0 - k;
	}

	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 shine = mix(glow_wild, glow_calm, calm);
	float lit = COLOR.a * (1.0 - eye);
	float beat = 0.82 + 0.18 * sin(TIME * 2.1 + rest.y * 2.0);
	float power = glow * life * beat * (1.0 + pulse * 1.6);
	color = mix(color, shine * 0.35 * life + color * 0.25, lit * 0.9);
	color = mix(color, vec3(0.02, 0.025, 0.03) + eye_color * 0.10, eye);
	ALBEDO = color;
	EMISSION = shine * lit * power * mix(1.15, 2.2, night_amount)
		+ mix(shine, eye_color, clamp(calm + asleep, 0.0, 1.0)) * eye * eyes * mix(1.7, 2.6, night_amount) * (1.0 + pulse)
		+ color * edge * 0.10;
	vec3 side = normalize(cross(NORMAL, vec3(0.31, 0.87, 0.38)));
	NORMAL = normalize(NORMAL + (side * (bend.x + bend.z) + cross(NORMAL, side) * bend.y) * bump * (1.0 - eye));
	AO = mix(1.0, orm.x, grain);
	AO_LIGHT_AFFECT = 0.35;
	ROUGHNESS = mix(mix(orm.y, 0.22 + 0.2 * light, wet), 0.38, metal * 0.8);
	ROUGHNESS = mix(ROUGHNESS, 0.15, eye);
	METALLIC = metal * 0.75;
	SPECULAR = mix(0.35, 0.6, wet);
}
