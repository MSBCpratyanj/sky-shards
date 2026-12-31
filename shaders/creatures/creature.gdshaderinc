// Skin of all creatures and saddles. The maps are baked in Blender (tools/creatures):
// albedo.a = how much a place glows, orm = occlusion, roughness, metal.
// FADES: can leave out pixels. Only creatures that come or go use that version, as the card then has to work out the
// whole skin once more for the depth and once more for the shadow.

global uniform float night_amount;

uniform sampler2D albedo_map : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D orm_map : filter_linear_mipmap;
uniform mat3 tint = mat3(1.0); // colour of this individual
uniform float glow = 1.0;
uniform vec4 aura : source_color = vec4(0.0, 0.0, 0.0, 1.0); // a rare one shines in this colour at night
uniform vec4 flash : source_color = vec4(1.0, 0.3, 0.25, 0.0);
uniform float fade = 0.0; // 1 = gone
uniform float dissolve = 0.0; // 1 = turned into light, eaten away in patches with a bright edge
#ifdef SEE_THROUGH
uniform float solid = 0.70; // how much of what lies behind is covered
#endif
uniform vec4 light_color : source_color = vec4(1.0, 0.85, 0.6, 1.0);

#ifdef FADES
float patch_noise(vec3 at) {
	vec3 cell = floor(at);
	vec3 f = fract(at);
	f = f * f * (3.0 - 2.0 * f);
	vec4 n = vec4(cell.x + cell.y * 57.0 + cell.z * 113.0) + vec4(0.0, 57.0, 113.0, 170.0);
	vec4 low = fract(sin(n) * 43758.5453);
	vec4 high = fract(sin(n + 1.0) * 43758.5453);
	vec4 x = mix(low, high, f.x);
	return mix(mix(x.x, x.y, f.y), mix(x.z, x.w, f.y), f.z);
}
#endif

void fragment() {
	float ember = 0.0;
#ifdef FADES
	if (dissolve > 0.0) {
		vec3 place = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
		float left = patch_noise(place * 5.0) * 0.6 + patch_noise(place * 14.0) * 0.4 - dissolve * 1.12 + 0.06;
		if (left < 0.0) {
			discard;
		}
		ember = smoothstep(0.14, 0.0, left) * min(dissolve * 6.0, 1.0);
	}
	if (fade > 0.0) {
		float grain = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));
		if (grain < fade) {
			discard;
		}
	}
#endif
	vec4 skin = texture(albedo_map, UV);
	vec3 orm = texture(orm_map, UV).rgb;
	// The maps have deep shade painted where parts touch. Parts move here, so most of it is taken out again.
	float open = clamp((orm.r - 0.15) / 0.8, 0.0, 1.0);
	vec3 bare = skin.rgb * mix(vec3(0.84, 0.78, 0.84), vec3(1.0), open) / mix(vec3(0.50, 0.42, 0.55), vec3(1.0), open);
	vec3 color = max(tint * bare, vec3(0.0));
	color = max(mix(vec3(dot(color, vec3(0.30, 0.59, 0.11))), color, 1.17), vec3(0.0)) * 0.88; // the sun is bright
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.5);
	ALBEDO = mix(color, flash.rgb, flash.a * 0.7);
	AO = mix(0.55, 1.0, orm.r);
	AO_LIGHT_AFFECT = 0.25;
	ROUGHNESS = orm.g;
	METALLIC = orm.b;
	SPECULAR = 0.45;
	NORMAL_MAP = texture(normal_map, UV).xyz;
	EMISSION = color * skin.a * glow * mix(1.5, 3.2, night_amount) + flash.rgb * flash.a * 0.6 + color * edge * 0.10 + light_color.rgb * (ember * 1.5 + dissolve * 0.22);
	EMISSION += aura.rgb * (0.05 + skin.a * 1.5 + edge * 1.1) * night_amount;
#ifdef SEE_THROUGH
	ALPHA = mix(solid, 0.96, clamp(skin.a * 1.5 + edge * 0.5, 0.0, 1.0));
	EMISSION += color * 0.10; // light shines through
#endif
}
