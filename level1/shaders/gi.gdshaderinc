// Рассеянный свет карты. Объём запечён заранее (bake_gi.py): сколько неба видно из точки и с какой стороны,
// плюс отражённый свет фонарей. Так в комнатах темно, под аркой мягкая тень, а у окна светлее.
#include "gi_table.gdshaderinc"
uniform sampler3D gi_sky : filter_linear, repeat_disable;
uniform sampler3D gi_lamp : filter_linear, repeat_disable;
global uniform vec3 o4_sky;
global uniform vec3 o4_horizon;
global uniform float o4_power;
global uniform float o4_wet;
global uniform float o4_snow; // 0 — осень первой главы, 1 — зима второй: снег лежит на всём, что открыто небу
global uniform float o4_bounce; // доля неба, которая достаётся даже самым тёмным стенам на улице
global uniform vec4 o4_torch; // xyz — лампа фонаря, w — его яркость сейчас
global uniform vec3 o4_torch_way; // куда он светит
global uniform vec4 o4_feet; // ноги игрока: место и сила, трава от них расступается
global uniform vec4 o4_feet_b; // ноги ближайшего чудовища
const vec3 POWER_TINT = vec3(0.86, 1.0, 0.92);

// l — свет ламп, а на улице ещё и слабый холодный отсвет: небо отражается от земли, тумана и соседних домов.
void o4_fetch(vec3 q, out vec4 s, out vec3 l, out float outside) {
	outside = 1.0;
	s = vec4(0.5, 0.5, 0.5, 1.0);
	l = o4_sky * o4_bounce;
	bool second = q.x > 500.0; // вторая глава построена в километре от первой
	int first = second ? GI_BLOCKS : 0;
	for (int i = (second ? GI_ALL : GI_BLOCKS) - 1; i >= first; i--) { // комнаты стоят в таблице после улицы и важнее её
		vec3 lo = GI_LO[i];
		vec3 hi = GI_HI[i];
		if (all(greaterThan(q, lo)) && all(lessThan(q, hi))) {
			vec3 t = clamp((q - lo) / (hi - lo) * GI_RES[i], vec3(0.5), GI_RES[i] - 0.5);
			vec3 uvw = (GI_AT[i] + t) / GI_SIZE;
			s = textureLod(gi_sky, uvw, 0.0);
			vec4 a = textureLod(gi_lamp, uvw, 0.0);
			l = a.rgb * a.rgb * 1.6 + POWER_TINT * (a.a * a.a * o4_power * 1.6) + (i == first ? o4_sky * o4_bounce : vec3(0.0));
			outside = i == first ? 1.0 : 0.0;
			break;
		}
	}
}

vec3 o4_ambient(vec4 s, vec3 l, vec3 n) {
	vec3 above = mix(o4_horizon, o4_sky, clamp(n.y * 0.5 + 0.5, 0.0, 1.0));
	return above * max(s.a * s.a + dot(s.xyz * 2.0 - 1.0, n) * s.a, 0.0) + l + o4_sky * 0.02; // глаз привыкает к темноте: чуть-чуть видно везде
}

vec4 o4_irradiance(vec3 p, vec3 n) {
	vec4 s;
	vec3 l;
	float outside;
	o4_fetch(p + n * 0.22, s, l, outside);
	return vec4(o4_ambient(s, l, n), s.a * s.a);
}

// Рассеянный свет и отражение сразу: rad.a — доля, на которую отражение неба заменяется светом комнаты.
void o4_light(vec3 p, vec3 n, vec3 eye, out vec3 irr, out vec4 rad, out float outside) {
	vec4 s;
	vec3 l;
	o4_fetch(p + n * 0.22, s, l, outside);
	irr = o4_ambient(s, l, n);
	vec3 r = reflect(eye, n);
	float open = clamp(s.a * s.a + dot(s.xyz * 2.0 - 1.0, r) * s.a, 0.0, 1.0);
	rad = vec4(o4_ambient(s, l, r), 1.0 - smoothstep(0.05, 0.55, open));
}

// Порывы ветра: медленная волна по карте, 0..1. Одна для травы, веток и листьев, поэтому они качаются вместе.
float o4_gust(vec2 p) {
	float t = TIME * 0.45;
	float a = sin(p.x * 0.11 + p.y * 0.07 - t) + sin(p.x * 0.043 - p.y * 0.09 - t * 0.63 + 1.7);
	return smoothstep(0.1, 1.7, a);
}

// Куст качается целиком: чем дальше от корня, тем сильнее. Ветки и листья считают сдвиг одинаково и не расходятся.
vec3 o4_bend(vec3 local, vec2 root) {
	float gust = o4_gust(root);
	float far = dot(local, local) * 0.012 * (0.4 + gust * 1.5);
	float ph = dot(root, vec2(0.9, 0.6));
	return vec3(sin(TIME * 1.3 + ph) + gust * 1.2, 0.0, cos(TIME * 1.05 + ph * 1.2) * 0.8 + gust * 0.5) * far;
}

// Трава и ветки расступаются и ложатся под ногами. soft — гибкость точки, 0 у корня.
vec3 o4_trample(vec3 p, float soft) {
	vec3 sum = vec3(0.0);
	for (int i = 0; i < 2; i++) {
		vec4 f = i == 0 ? o4_feet : o4_feet_b;
		vec2 off = p.xz - f.xz;
		float d = length(off);
		float k = f.w * smoothstep(0.85, 0.10, d) * smoothstep(1.5, 0.7, abs(p.y - f.y)) * soft;
		sum += (vec3(off.x, 0.0, off.y) / max(d, 0.06) * 0.34 - vec3(0.0, 0.20 * smoothstep(0.55, 0.05, d) + 0.05, 0.0)) * k;
	}
	return sum;
}

// Освещённость от фонаря в этой точке, без учёта наклона поверхности. Кривая повторяет рисунок линзы.
float o4_torch_light(vec3 p, out vec3 way) {
	vec3 to = p - o4_torch.xyz;
	float d = max(length(to), 0.3);
	way = to / d;
	float x = clamp((dot(way, o4_torch_way) - 0.9) * 10.0, 0.0, 1.0);
	return o4_torch.w * x * x * x * pow(d, -0.75);
}

// Глаз сжимает яркость пятна фонаря: белая стена приглушается сильно, тёмное дерево почти нет, поэтому ничего не выгорает.
// Возвращает множитель для ALBEDO. Рассеянный свет надо разделить на него же: тогда темнее становится только сам луч.
float o4_dazzle(vec3 p, vec3 n, vec3 albedo) {
	vec3 way;
	float e = o4_torch_light(p, way) * clamp(-dot(way, n), 0.0, 1.0);
	return 1.0 / (1.0 + e * dot(albedo, vec3(0.3, 0.59, 0.11)) * 0.62);
}

// То же для травы и листьев: они ловят свет любой стороной.
float o4_dazzle_leaf(vec3 p, vec3 albedo) {
	vec3 way;
	return 1.0 / (1.0 + o4_torch_light(p, way) * dot(albedo, vec3(0.3, 0.59, 0.11)) * 0.62);
}

// Полюса тел вращения и вырожденная развёртка дают касательную нулевой длины, а с ней NaN и белый шар свечения.
void o4_basis(vec3 view, inout vec3 n, inout vec3 t, inout vec3 b) {
	if (any(isnan(n)) || any(isinf(n)) || dot(n, n) < 0.25) {
		n = vec3(0.0, 0.0, 1.0); // не view: у испорченной точки он тоже NaN
	}
	if (any(isnan(t)) || any(isnan(b)) || any(isinf(t)) || any(isinf(b)) || dot(t, t) < 0.25 || dot(b, b) < 0.25) {
		t = normalize(cross(abs(n.y) < 0.9 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0), n));
		b = cross(n, t);
	}
}
