// Настоящая глубина рельефа: луч взгляда спускается в карту высот, поэтому кирпичи, доски и камни загораживают друг друга.
// Лампа фонаря идёт обратным лучом: выступы отбрасывают тень в щели.
global uniform float o4_fine; // 0 — телефон, рельефа нет; 1 — короче; 2 — полный

// way — сдвиг развёртки на полную глубину; возвращает сдвиг в точке встречи, top — высота там.
vec2 o4_dig(sampler2D tex, vec2 uv, vec2 way, vec2 dx, vec2 dy, int steps, float jitter, out float top) {
	float each = 1.0 / float(steps);
	float at = 0.0;
	float was = 0.0;
	float h = 1.0 - textureGrad(tex, uv, dx, dy).b;
	float h0 = h;
	at = each * jitter;
	for (int i = 0; i < steps && at < h; i++) {
		was = at;
		h0 = h;
		at += each;
		h = 1.0 - textureGrad(tex, uv + way * at, dx, dy).b;
	}
	float over = at - h;
	float under = h0 - was;
	float t = clamp(under / max(under + over, 1e-4), 0.0, 1.0);
	at = min(mix(was, at, t), 1.0);
	top = 1.0 - at;
	return way * at;
}

// Тень рельефа от лампы: way — сдвиг развёртки к лампе, пока луч поднимается на всю глубину.
float o4_dig_shade(sampler2D tex, vec2 uv, vec2 way, float top, vec2 dx, vec2 dy, int steps, float jitter) {
	float dark = 0.0;
	for (int i = 0; i < steps; i++) {
		float k = (float(i) + 0.35 + jitter * 0.65) / float(steps);
		float h = textureGrad(tex, uv + way * k * (1.0 - top), dx, dy).b;
		dark = max(dark, (h - mix(top, 1.0, k)) * (1.0 - k * 0.5));
	}
	return 1.0 - smoothstep(0.02, 0.16, dark) * 0.85;
}

float o4_jitter(vec2 p) {
	return fract(52.9829189 * fract(dot(p, vec2(0.06711056, 0.00583715))));
}
