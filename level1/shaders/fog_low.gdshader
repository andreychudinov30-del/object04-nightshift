shader_type fog;
// Слой тумана у земли: рваный, медленно ползёт, редеет кверху.
uniform float density : hint_range(0.0, 2.0) = 0.12;
uniform vec3 tint : source_color = vec3(0.62, 0.68, 0.76);
uniform float ground = 0.0; // высота земли в метрах
uniform float thickness = 1.3; // толщина слоя
uniform float slope = 0.0; // подъём земли к началу посёлка
uniform sampler2D noise_tex : filter_linear, repeat_enable;
void fog() {
	vec3 p = WORLD_POSITION;
	float base = ground + slope * 1.7 * smoothstep(-92.0, -14.0, p.z);
	float h = p.y - base;
	float a = texture(noise_tex, p.xz * 0.021 + vec2(TIME * 0.0021, TIME * 0.0013)).r;
	float b = texture(noise_tex, p.xz * 0.067 + vec2(-TIME * 0.0037, p.y * 0.05)).g;
	float body = smoothstep(0.28, 0.78, a * 0.62 + b * 0.38);
	float layer = exp(-max(h, 0.0) / (thickness * (0.55 + 0.9 * body)));
	vec3 e = 1.0 - smoothstep(vec3(0.7), vec3(1.0), abs(UVW * 2.0 - 1.0));
	DENSITY = density * layer * (0.18 + body) * e.x * e.z;
	ALBEDO = tint;
}
