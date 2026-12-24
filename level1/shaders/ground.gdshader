shader_type spatial;
// Земля карты: грязь, трава, листва, асфальт и бетон по карте control.png, лужи по карте height.png (всё пишет ground.py).
// control: R асфальт, G бетон, B трава и дёрн, A опавшие листья. height: R глубина воды (0.5 = уровень), G мокрая грязь, B тень у стен.
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
#include "gi.gdshaderinc"
#include "relief.gdshaderinc"
uniform sampler2D control_tex : filter_linear_mipmap, repeat_disable;
uniform sampler2D height_tex : filter_linear_mipmap, repeat_disable;
uniform sampler2D contact_tex : filter_linear_mipmap, repeat_disable; // тени у корней травы, заборов, столбов и камней
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D mud_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mud_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mud_o : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_o : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D leaf_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D leaf_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D leaf_o : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D road_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D road_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D road_o : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D worn_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D worn_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D worn_o : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 area = vec4(-46.0, -206.0, 116.0, 250.0);
uniform float rain = 0.7;
uniform vec3 water_mud : source_color = vec3(0.115, 0.095, 0.07);
uniform vec3 water_road : source_color = vec3(0.06, 0.062, 0.06);
uniform float relief : hint_range(0.0, 3.0) = 1.5; // глубина рельефа: камешки, трещины, колеи

group_uniforms Mirror; // лампы, которые видны в лужах и на мокром асфальте; заполняет O4Level
uniform int lamp_count = 0;
uniform vec4 lamp_at[16]; // xyz — лампа, w — радиус ореола
uniform vec4 lamp_light[16]; // rgb — цвет и сила, a — 1 у прожектора: в сторону от луча он тусклее
uniform vec4 lamp_aim[16]; // xyz — куда светит
uniform vec4 lamp_zone[16]; // x0, z0, x1, z1 — откуда лампу видно, не через стены

global uniform vec4 o4_ring_a; // круги от шагов по воде: x, z, сколько секунд назад, сила
global uniform vec4 o4_ring_b;

varying vec3 world;

vec2 step_ring(vec4 ring, vec2 p) {
	if (ring.w < 0.01 || ring.z > 3.0) {
		return vec2(0.0);
	}
	vec2 to = p - ring.xy;
	float r = length(to);
	float x = r - ring.z * 0.95;
	return to / max(r, 0.03) * sin(x * 30.0) * exp(-x * x * 22.0) * exp(-ring.z * 1.5) * ring.w * smoothstep(3.4, 1.6, r);
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// Слой с двумя повёрнутыми выборками, чтобы плитка не читалась.
void layer(sampler2D ta, sampler2D tn, sampler2D to, vec2 p, vec2 dx, vec2 dy, float turn, float mixer, out vec3 a, out vec2 n, out vec3 o) {
	const mat2 r = mat2(vec2(0.788, 0.616), vec2(-0.616, 0.788));
	a = textureGrad(ta, p, dx, dy).rgb;
	n = textureGrad(tn, p, dx, dy).rg * 2.0 - 1.0;
	o = textureGrad(to, p, dx, dy).rgb;
	if (mixer > 0.01) {
		vec2 q = r * p * turn + 0.37;
		vec2 qx = r * dx * turn;
		vec2 qy = r * dy * turn;
		vec2 m = textureGrad(tn, q, qx, qy).rg * 2.0 - 1.0;
		m.y = -m.y;
		m = m * r;
		m.y = -m.y;
		a = mix(a, textureGrad(ta, q, qx, qy).rgb, mixer);
		o = mix(o, textureGrad(to, q, qx, qy).rgb, mixer);
		n = mix(n, m, mixer);
	}
}

vec2 hash2(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.xx + q.yz) * q.zy);
}

vec2 ripples(vec2 p) { // круги от капель мороси
	vec2 sum = vec2(0.0);
	for (int l = 0; l < 2; l++) {
		vec2 s = p * (l == 0 ? 2.6 : 4.3) + float(l) * 7.7;
		vec2 id = floor(s);
		for (int i = 0; i < 4; i++) {
			vec2 c = id + vec2(float(i & 1), float(i >> 1)) + floor(fract(s) * 2.0) - 1.0;
			float ph = hash2(c + 3.1).x;
			float t = fract(TIME * 0.75 + ph);
			float turn = floor(TIME * 0.75 + ph);
			vec2 h = hash2(c + turn * 17.0);
			if (h.x > 0.62) {
				continue;
			}
			vec2 d = s - c - 0.2 - 0.6 * h;
			float r = length(d);
			float w = (r - t * 0.62) * 22.0;
			sum += d / max(r, 0.02) * sin(w) * exp(-w * w * 0.12) * (1.0 - t) * (1.0 - t);
		}
	}
	return sum;
}

// Отражения ламп в мокрой земле. Экранные отражения не видят того, что выше кадра, поэтому фонари считаются отдельно.
// spread — размытие: в луже почти зеркало, на мокром асфальте длинная дорожка света.
vec3 mirror(vec3 p, vec3 r, float spread) {
	vec3 sum = vec3(0.0);
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), r) + vec3(1e-4));
	vec3 tall = cross(r, side);
	float squash = mix(1.0, clamp(r.y * 1.3, 0.14, 1.0), clamp(spread * 12.0, 0.0, 1.0));
	for (int i = 0; i < lamp_count; i++) {
		vec3 to = lamp_at[i].xyz - p;
		float along = dot(to, r);
		if (along < 0.2 || along > 80.0) {
			continue;
		}
		vec4 zone = lamp_zone[i];
		vec2 near = smoothstep(zone.xy - 1.0, zone.xy + 1.0, p.xz) * smoothstep(zone.zw + 1.0, zone.zw - 1.0, p.xz);
		vec2 off = vec2(dot(to, side), dot(to, tall) * squash);
		float miss = dot(off, off);
		float blur = along * spread;
		float body = exp(-miss / (0.030 + blur * blur)) * 0.10 / (0.10 + blur * blur);
		float size = lamp_at[i].w + blur * 2.0;
		float halo = max(1.0 - miss / (size * size), 0.0);
		float power = near.x * near.y * smoothstep(80.0, 45.0, along) * mix(1.0, 0.12 + 1.6 * pow(max(-dot(lamp_aim[i].xyz, to) / length(to), 0.0), 3.0), lamp_light[i].a);
		sum += lamp_light[i].rgb * power * (body * 9.0 + halo * halo * (0.16 + 0.55 / (1.0 + miss * 26.0 / (1.0 + blur * blur * 20.0))));
	}
	return sum;
}

void fragment() {
	o4_basis(VIEW, NORMAL, TANGENT, BINORMAL);
	vec2 w = world.xz;
	vec2 cuv = (w - area.xy) / area.zw;
	vec4 c = texture(control_tex, cuv);
	vec4 h = texture(height_tex, cuv);
	vec4 n1 = texture(noise_tex, w * 0.071);
	vec4 n2 = texture(noise_tex, w * 0.43);
	vec2 dx = dFdx(w);
	vec2 dy = dFdy(w);
	float dist = length(VERTEX);
	float mixer = smoothstep(0.38, 0.62, n1.r * 0.7 + n2.r * 0.3);
	float soil = clamp(1.0 - c.r - c.g - c.b, 0.0, 1.0);
	float shade = 1.0;
	float dig = smoothstep(9.0, 4.0, dist) * smoothstep(0.004, -0.022, (h.r - 0.5) * 0.2) * step(0.5, o4_fine); // под водой дно ровное
	if (dig > 0.01) { // рельеф ведёт самый заметный слой
		vec3 look = normalize(world - CAMERA_POSITION_WORLD);
		vec3 to = normalize(o4_torch.xyz - world);
		vec2 slide = look.xz / max(-look.y, 0.20) * dig;
		vec2 sun = to.xz / max(to.y, 0.16) * dig;
		float rnd = o4_jitter(FRAGCOORD.xy);
		int steps = int(mix(22.0, 10.0, clamp(-look.y, 0.0, 1.0)) * (o4_fine > 1.5 ? 1.0 : 0.6));
		float top;
		bool lit = o4_torch.w > 0.01 && to.y > 0.02;
		vec2 off;
		if (c.a > 0.55) {
			off = o4_dig(leaf_o, w / 1.25, slide * 0.030 / 1.25, dx / 1.25, dy / 1.25, steps, rnd, top) * 1.25;
			if (lit) shade = o4_dig_shade(leaf_o, (w + off) / 1.25, sun * 0.030 / 1.25, top, dx / 1.25, dy / 1.25, 6, rnd);
		} else if (c.r > max(soil, max(c.b, c.g))) {
			off = o4_dig(road_o, w / 2.6, slide * 0.020 / 2.6, dx / 2.6, dy / 2.6, steps, rnd, top) * 2.6;
			if (lit) shade = o4_dig_shade(road_o, (w + off) / 2.6, sun * 0.020 / 2.6, top, dx / 2.6, dy / 2.6, 6, rnd);
		} else if (c.g > max(soil, c.b)) {
			off = o4_dig(worn_o, w / 3.1, slide * 0.022 / 3.1, dx / 3.1, dy / 3.1, steps, rnd, top) * 3.1;
			if (lit) shade = o4_dig_shade(worn_o, (w + off) / 3.1, sun * 0.022 / 3.1, top, dx / 3.1, dy / 3.1, 6, rnd);
		} else if (c.b > soil) {
			off = o4_dig(grass_o, w / 2.1, slide * 0.035 / 2.1, dx / 2.1, dy / 2.1, steps, rnd, top) * 2.1;
			if (lit) shade = o4_dig_shade(grass_o, (w + off) / 2.1, sun * 0.035 / 2.1, top, dx / 2.1, dy / 2.1, 6, rnd);
		} else {
			off = o4_dig(mud_o, w / 2.0, slide * 0.045 / 2.0, dx / 2.0, dy / 2.0, steps, rnd, top) * 2.0;
			if (lit) shade = o4_dig_shade(mud_o, (w + off) / 2.0, sun * 0.045 / 2.0, top, dx / 2.0, dy / 2.0, 6, rnd);
		}
		w += off;
	}
	vec3 a = vec3(0.0);
	vec2 n = vec2(0.0);
	vec3 o = vec3(1.0, 0.7, 0.5);
	vec3 la;
	vec2 ln;
	vec3 lo;
	float best = 0.0;
	float sum = 0.0;
	vec3 oo = vec3(0.0);
	// Веса смешиваются по высоте текстуры: камешек торчит из грязи, грязь лежит в трещине.
	if (soil > 0.01) {
		layer(mud_a, mud_n, mud_o, w / 2.0, dx / 2.0, dy / 2.0, 0.71, mixer, la, ln, lo);
		float k = soil * soil * (0.12 + lo.b);
		la *= vec3(0.60, 0.53, 0.45);
		a += la * k; n += ln * k * 1.35; oo += lo * k; sum += k;
	}
	if (c.b > 0.01) {
		layer(grass_a, grass_n, grass_o, w / 2.1, dx / 2.1, dy / 2.1, 0.77, mixer, la, ln, lo);
		float k = c.b * c.b * (0.12 + lo.b) * mix(0.35, 1.3, smoothstep(0.25, 0.6, n1.r * 0.5 + n2.g * 0.5));
		la = mix(vec3(dot(la, vec3(0.3, 0.59, 0.11))), la, 0.45); // мокрая прошлогодняя трава почти серая
		la = pow(la, vec3(1.7)) * mix(vec3(0.50, 0.47, 0.34), vec3(0.95, 0.88, 0.63), n1.g * 0.6 + n2.b * 0.4);
		a += la * k; n += ln * k; oo += lo * k; sum += k;
	}
	if (c.r > 0.01) {
		layer(road_a, road_n, road_o, w / 2.6, dx / 2.6, dy / 2.6, 0.83, mixer, la, ln, lo);
		float k = c.r * c.r * (0.12 + lo.b);
		la *= mix(0.62, 0.92, n1.b * 0.6 + n2.g * 0.4) * vec3(1.0, 0.985, 0.95);
		lo.g = mix(lo.g, 0.62, 0.3);
		a += la * k; n += ln * k * 1.25; oo += lo * k; sum += k;
	}
	if (c.g > 0.01) {
		layer(worn_a, worn_n, worn_o, w / 3.1, dx / 3.1, dy / 3.1, 0.69, mixer * 0.85, la, ln, lo);
		la = mix(vec3(dot(la, vec3(0.3, 0.59, 0.11))), la, 0.35) * mix(0.62, 0.95, n1.b);
		if (w.y < -174.0) { // дорожные плиты 3 x 1.75 м
			vec2 s = vec2(w.x + 13.0, w.y + 206.0) / vec2(3.0, 1.75);
			s.x += step(1.0, mod(s.y, 2.0)) * 0.5;
			vec2 g = abs(fract(s) - 0.5) * vec2(3.0, 1.75);
			float gap = min(1.5 - g.x, 0.875 - g.y) + (n2.r - 0.5) * 0.035;
			float seam = smoothstep(0.055, 0.02, gap);
			la = mix(la * (0.86 + 0.28 * hash2(floor(s)).x), vec3(0.05, 0.043, 0.032), seam * 0.9);
			lo.b *= 1.0 - seam * 0.9;
			lo.r *= 1.0 - seam * 0.5;
		}
		float k = c.g * c.g * (0.12 + lo.b);
		a += la * k; n += ln * k; oo += lo * k; sum += k;
	}
	a /= max(sum, 1e-4);
	n /= max(sum, 1e-4);
	o = oo / max(sum, 1e-4);
	float rough = o.g;
	float hard = clamp(c.r + c.g, 0.0, 1.0);

	// Вода: общий уровень из карты, края повторяют рельеф текстуры.
	float depth = (h.r - 0.5) * 0.2 - (o.b - 0.55) * mix(0.03, 0.013, hard) - (n2.r - 0.5) * 0.006;
	float pud = smoothstep(-0.0015, 0.0035, depth);
	float damp = smoothstep(-0.035, 0.002, depth);

	// Листья лежат поверх, в глубокой воде их почти нет.
	float cover = clamp(c.a * 1.25 - 0.1, 0.0, 1.0);
	if (cover > 0.02) {
		layer(leaf_a, leaf_n, leaf_o, w / 1.25, dx / 1.25, dy / 1.25, 0.81, mixer, la, ln, lo);
		float m = smoothstep(1.0 - cover, 1.0 - cover + 0.10, lo.b * 0.62 + n2.b * 0.38 + 0.04) * (1.0 - 0.8 * smoothstep(0.004, 0.02, depth));
		vec3 lc = mix(la * vec3(0.66, 0.50, 0.32), la * vec3(0.85, 0.66, 0.38), n1.g);
		a = mix(a, lc, m);
		n = mix(n, ln * 1.1, m);
		o = mix(o, lo, m);
		rough = mix(rough, lo.g * 0.85, m);
		pud *= 1.0 - m;
		hard *= 1.0 - m;
	}
	a *= 0.86 + 0.28 * n1.a;

	// Мокрое темнее и глаже. Асфальт блестит пятнами, грязь лоснится.
	float wet = o4_wet * clamp(0.70 + 0.30 * h.g + damp, 0.0, 1.0);
	float shine = wet * mix(0.52 + 0.45 * h.g, 0.80 + 0.20 * n2.a, hard) * (1.0 - 0.45 * c.b);
	float film = wet * smoothstep(0.66, 0.36, o.b) * mix(0.55 + 0.45 * h.g, 0.85, hard) * (1.0 - 0.7 * c.b); // вода стоит в ямках между камешками
	a *= 1.0 - wet * mix(0.42, 0.50, hard) - 0.12 * damp * o4_wet;
	rough = mix(rough, 0.11 + rough * 0.30, shine);
	rough = mix(rough, 0.10, film);
	rough = mix(rough, 0.07 + 0.14 * o.b, damp * o4_wet * 0.9);
	pud *= o4_wet;
	float d = max(depth, 0.0);
	vec3 mud_water = mix(water_mud, water_road, hard) * 0.55;
	a = mix(a, mix(a * 0.75, mud_water, 1.0 - exp(-d * mix(85.0, 30.0, hard))), pud);
	rough = mix(rough, 0.035, pud);

	vec2 e = vec2(1.0 / area.z, 1.0 / area.w) * 0.14;
	vec2 slope = vec2(texture(height_tex, cuv + vec2(e.x, 0.0)).r - texture(height_tex, cuv - vec2(e.x, 0.0)).r, texture(height_tex, cuv + vec2(0.0, e.y)).r - texture(height_tex, cuv - vec2(0.0, e.y)).r) * 0.5;
	n += vec2(slope.x, -slope.y) * (1.0 - pud);
	n *= relief * (1.0 - pud) * (1.0 - 0.72 * film) * mix(0.6, 1.0, smoothstep(45.0, 6.0, dist));
	if (pud > 0.05 && dist < 26.0) {
		vec2 r = ripples(w) * rain * 0.16 * smoothstep(26.0, 8.0, dist);
		r += (step_ring(o4_ring_a, world.xz) + step_ring(o4_ring_b, world.xz)) * 0.55;
		n += vec2(r.x, -r.y) * pud;
	}
	NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, pud));
	NORMAL_MAP = vec3(n, sqrt(max(1.0 - dot(n, n), 0.03))) * 0.5 + 0.5;
	float contact = mix(texture(contact_tex, cuv).r, 1.0, pud * 0.7);
	a *= mix(0.30, 1.0, contact);
	a = clamp(a, vec3(0.004), vec3(0.9));
	vec3 flat_n = normalize(mat3(INV_VIEW_MATRIX) * NORMAL);
	float dim = o4_dazzle(world, flat_n, a) * mix(shade, 1.0, pud);
	ALBEDO = a * dim;
	ROUGHNESS = rough;
	SPECULAR = mix(0.5 + 0.35 * max(film, shine * 0.5), 1.35, pud); // вода отражает заметно сильнее, чем по учебнику: небо и дома в лужах читаются
	AO = clamp(mix(o.r, 1.0, pud) * mix(h.b, 1.0, 0.15) * contact, 0.0, 1.0);
	AO_LIGHT_AFFECT = 0.2;
	vec3 irr;
	vec4 rad;
	float outside;
	o4_light(world + vec3(0.0, 0.12, 0.0), flat_n, normalize(world - CAMERA_POSITION_WORLD), irr, rad, outside);
	IRRADIANCE = vec4(irr / dim, 1.0);
	RADIANCE = rad;
	if (lamp_count > 0) {
		float glaze = max(pud, max(film, 0.75 * shine * hard) * (1.0 - 0.6 * c.b));
		if (glaze > 0.03) {
			vec3 look = normalize(world - CAMERA_POSITION_WORLD);
			float tilt = mix(0.30 * smoothstep(34.0, 4.0, dist), 1.0, pud);
			vec3 wn = normalize(vec3(n.x * tilt, 1.0, -n.y * tilt));
			vec3 r = reflect(look, wn);
			r.y = abs(r.y);
			float fresnel = 0.055 + 0.945 * pow(1.0 - clamp(dot(-look, wn), 0.0, 1.0), 5.0);
			EMISSION = mirror(world, r, mix(0.05 + rough * 0.34, 0.006, pud)) * fresnel * glaze * mix(0.55, 1.0, pud) * mix(contact, 1.0, 0.5);
		}
	}
}
