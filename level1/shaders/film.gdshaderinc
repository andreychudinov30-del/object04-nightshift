// Плёнка поверх кадра: виньетка, мягкое зерно, боль и тревога. С LENS ещё и расхождение цветов по самым краям.
uniform float vignette : hint_range(0.0, 1.0) = 0.5; // насколько темнеют края
uniform float vignette_start : hint_range(0.0, 1.0) = 0.36; // где начинается затемнение
uniform float grain : hint_range(0.0, 0.2) = 0.018; // сила зерна
uniform float grain_size : hint_range(1.0, 4.0) = 1.5; // размер зерна в точках экрана
uniform float stress : hint_range(0.0, 1.0) = 0.0; // чудовище рядом: края сжимаются, зерна чуть больше
uniform float hurt : hint_range(0.0, 1.0) = 0.0; // боль: кровь по краям
uniform float fade : hint_range(0.0, 1.0) = 0.0; // уход в чёрное
uniform sampler2D noise_tex : filter_linear, repeat_enable;
uniform sampler2D grain_tex : filter_linear, repeat_enable;
#ifdef LENS
uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
uniform float aberration : hint_range(0.0, 8.0) = 2.2; // расхождение красного и синего в самом углу, точек экрана
#endif

void fragment() {
	vec2 c = UV * 2.0 - 1.0;
	float r = length(c * vec2(0.94, 1.0)) / 1.373;
	float start = mix(vignette_start, 0.12, stress * 0.8);
	float edge = smoothstep(start, 1.06, r);
	float dark = clamp(vignette * edge * edge * (1.0 + stress * 0.9) * 1.35, 0.0, 0.97);
	float frame = floor(TIME * 24.0);
	float n = texture(grain_tex, FRAGCOORD.xy / (256.0 * grain_size) + fract(vec2(frame * 0.754878, frame * 0.569840))).r * 2.0 - 1.0;
	float g = n * grain * (1.0 + stress * 0.6);
	vec2 flow = vec2(UV.x * 1.6, UV.y * 0.9);
	float blot = texture(noise_tex, flow * 1.3).r * 0.65 + texture(noise_tex, flow * 4.1).g * 0.35;
	float blood = hurt * smoothstep(1.02 - 0.62 * hurt, 1.1, r + (blot - 0.5) * 0.55);
	vec3 col = vec3(0.16, 0.004, 0.002) * blood * (0.55 + 0.7 * blot);
	float a = 1.0 - (1.0 - dark) * (1.0 - blood * 0.92);
	col *= blood * 0.92 / max(a, 0.001);
#ifdef LENS
	float bend = smoothstep(0.52, 1.02, r); // в центре кадра линза чистая
	vec2 off = c * SCREEN_PIXEL_SIZE * aberration * bend * bend * (1.0 + stress * 0.8);
	vec3 base = vec3(textureLod(screen_tex, SCREEN_UV + off, 0.0).r, textureLod(screen_tex, SCREEN_UV, 0.0).g, textureLod(screen_tex, SCREEN_UV - off, 0.0).b);
	vec2 px = SCREEN_PIXEL_SIZE; // резкость: мелкие детали чётче, а крупные края без ореола
	vec3 u1 = textureLod(screen_tex, SCREEN_UV + vec2(px.x, 0.0), 0.0).rgb;
	vec3 u2 = textureLod(screen_tex, SCREEN_UV - vec2(px.x, 0.0), 0.0).rgb;
	vec3 u3 = textureLod(screen_tex, SCREEN_UV + vec2(0.0, px.y), 0.0).rgb;
	vec3 u4 = textureLod(screen_tex, SCREEN_UV - vec2(0.0, px.y), 0.0).rgb;
	vec3 low = min(min(u1, u2), min(u3, u4));
	vec3 high = max(max(u1, u2), max(u3, u4));
	base = clamp(base + (base - (u1 + u2 + u3 + u4) * 0.25) * 0.55, min(low, base) , max(high, base));
	base = mix(base, col, a);
	float luma = dot(base, vec3(0.3, 0.6, 0.1));
	base += g * mix(0.35, 1.0, smoothstep(0.0, 0.35, luma)); // в чёрном зерна почти нет
	COLOR = vec4(mix(base, vec3(0.0), fade), 1.0);
#else
	float light = max(g, 0.0) * 0.5; // светлое зерно слабее тёмного, чтобы чёрный оставался чёрным
	float dim = max(-g, 0.0);
	a = a + (1.0 - a) * dim;
	col = mix(col, vec3(0.62, 0.64, 0.68), light / max(a + light, 0.001));
	a = a + (1.0 - a) * light;
	COLOR = vec4(mix(col, vec3(0.0), fade), max(a, fade));
#endif
}
