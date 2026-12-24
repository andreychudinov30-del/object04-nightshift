shader_type canvas_item;
// Затемнение под меню: слева плотнее, справа видно сцену.
void fragment() {
	float a = mix(0.86, 0.22, smoothstep(0.05, 0.75, UV.x)) + 0.25 * pow(abs(UV.y * 2.0 - 1.0), 3.0);
	COLOR = vec4(0.006, 0.007, 0.010, clamp(a, 0.0, 0.94));
}
