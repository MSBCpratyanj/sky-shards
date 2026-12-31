shader_type canvas_item;
// Sleep creeps in from the edges of the picture: dark, slowly moving folds, clear in the middle.
uniform vec4 color : source_color = vec4(0.10, 0.03, 0.16, 1.0);
uniform float amount = 0.0;

void fragment() {
	vec2 at = UV * 2.0 - 1.0;
	float turn = atan(at.y, at.x);
	float r = length(at * vec2(0.92, 1.0));
	float folds = sin(turn * 5.0 + TIME * 0.7) * 0.05 + sin(turn * 9.0 - TIME * 1.1) * 0.03 + sin(turn * 3.0 + TIME * 0.4) * 0.06;
	float edge = smoothstep(mix(1.7, 0.36, amount), mix(2.0, 1.15, amount), r + folds);
	float glint = smoothstep(0.05, 0.0, abs(r + folds - mix(1.7, 0.80, amount))) * 0.10;
	COLOR = vec4(color.rgb + vec3(0.55, 0.32, 0.62) * glint, clamp(edge * 0.94 + 0.16 * amount, 0.0, 0.97) * min(amount * 3.0, 1.0));
}
