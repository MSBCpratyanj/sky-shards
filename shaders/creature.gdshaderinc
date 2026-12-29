// Skin of all creatures and saddles. The maps are baked in Blender (tools/creatures):
// albedo.a = how much a place glows, orm = occlusion, roughness, metal.

global uniform float night_amount;

uniform sampler2D albedo_map : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D orm_map : filter_linear_mipmap;
uniform mat3 tint = mat3(1.0); // colour of this individual
uniform float glow = 1.0;
uniform vec4 flash : source_color = vec4(1.0, 0.3, 0.25, 0.0);
uniform float fade = 0.0; // 1 = gone

void fragment() {
	if (fade > 0.0) {
		float grain = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));
		if (grain < fade) {
			discard;
		}
	}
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
	EMISSION = color * skin.a * glow * mix(1.5, 3.2, night_amount) + flash.rgb * flash.a * 0.6 + color * edge * 0.10;
#ifdef SEE_THROUGH
	ALPHA = mix(0.70, 0.96, clamp(skin.a * 1.5 + edge * 0.5, 0.0, 1.0));
	EMISSION += color * 0.10; // light shines through
#endif
}
