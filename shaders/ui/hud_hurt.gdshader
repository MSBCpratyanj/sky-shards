shader_type canvas_item;
// Red edges of the picture: a flash when hurt, and a slow pulse while health is low.

uniform float strength = 0.0;

void fragment() {
	vec2 from_middle = (UV - 0.5) * vec2(1.75, 2.0);
	float edge = smoothstep(0.55, 1.35, length(from_middle));
	COLOR = vec4(0.72, 0.04, 0.16, edge * strength);
}
