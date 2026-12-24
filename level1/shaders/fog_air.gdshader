shader_type fog;
// Тяжёлый ночной воздух вокруг игрока: клочья и пустоты, у земли плотнее. Ползёт по ветру, поэтому лучи и тени в нём живые.
uniform float density : hint_range(0.0, 0.3) = 0.05;
uniform vec3 tint : source_color = vec3(0.66, 0.73, 0.84);
uniform float amount : hint_range(0.0, 1.0) = 1.0; // в помещении 0
uniform float height = 7.0; // на какой высоте воздух редеет, м
uniform sampler2D noise_tex : filter_linear, repeat_enable;
float cloud(vec3 p) { // объёмный шум из двух сдвинутых слоёв плоского
	float y = p.y * 0.9;
	float k = floor(y);
	vec2 q = p.xz + k * vec2(0.37, 0.71);
	return mix(textureLod(noise_tex, q, 0.0).r, textureLod(noise_tex, q + vec2(0.37, 0.71), 0.0).r, smoothstep(0.0, 1.0, y - k));
}
void fog() {
	vec3 p = WORLD_POSITION;
	vec3 wind = vec3(TIME * 0.32, TIME * -0.03, TIME * 0.19);
	float a = cloud((p + wind) * vec3(0.026, 0.16, 0.026));
	float b = cloud((p + wind * 1.7) * vec3(0.085, 0.42, 0.085) + 0.4);
	float body = smoothstep(0.40, 0.70, a * 0.66 + b * 0.34);
	float low = exp(-max(p.y, 0.0) / height);
	float edge = 1.0 - smoothstep(0.72, 1.0, length(UVW.xz * 2.0 - 1.0));
	DENSITY = density * amount * low * edge * body * body * 2.2;
	ALBEDO = tint;
}
