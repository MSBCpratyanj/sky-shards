shader_type spatial;
// Boards and beams. Each piece picks one of the 4 plank rows of the texture.
#include "res://shaders/building/part_common.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float warmth = 0.45; // how far the texture is pulled to one warm hue

// Where each plank row of wood_planks has its butt joint.
const float JOINTS[4] = float[](0.60, 0.235, 0.285, 0.32);

varying flat vec3 v_seed;

void vertex() {
	v_seed = part_seed(MODEL_MATRIX, COLOR.r);
}

void fragment() {
	int row = int(v_seed.x * 3.999);
	float along = abs(fract((UV.x / 1.5 + v_seed.z * 2.0) * 0.5) * 2.0 - 1.0); // there and back, never over a joint
	vec2 uv = vec2(JOINTS[row] + 0.08 + along * 0.84, (float(row) + 0.09 + clamp(UV.y, 0.0, 1.0) * 0.82) * 0.25);
	// Taken from the continuous coordinate, or the turning points would show as lines.
	vec2 dx = dFdx(vec2(UV.x * 0.56, UV.y * 0.205));
	vec2 dy = dFdy(vec2(UV.x * 0.56, UV.y * 0.205));
	vec4 surface = textureGrad(albedo_tex, uv, dx, dy);
	vec3 orm = textureGrad(orm_tex, uv, dx, dy).rgb;
	vec3 n = textureGrad(normal_tex, uv, dx, dy).xyz * 2.0 - 1.0;

	vec3 color = surface.rgb;
	color = mix(color, dot(color, vec3(0.3, 0.55, 0.15)) * vec3(1.32, 0.94, 0.60), warmth);
	color *= tint.rgb * mix(0.76, 1.12, v_seed.y);
	color = mix(color, color * 1.5 + vec3(0.03, 0.02, 0.01), COLOR.a * (0.25 + surface.a * 0.45)); // rubbed edges
	color *= 1.0 - 0.88 * COLOR.b;

	ALBEDO = color;
	ROUGHNESS = orm.g;
	AO = orm.r * (1.0 - 0.6 * COLOR.b);
	AO_LIGHT_AFFECT = 0.3;
	NORMAL_MAP = n * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = 1.0;
}
