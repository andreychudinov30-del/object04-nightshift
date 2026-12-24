shader_type spatial;
// Снег: рыхлый по сторонам, утоптанный на тропах, хвоя под соснами. В луче искрится, свет в нём рассеивается.
// Карта sneg_karta.png: R утоптано, G лёд, B хвоя и сор, A близость тропы. Пишет land.py.
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
#include "res://level1/shaders/gi.gdshaderinc"
#include "res://level1/shaders/relief.gdshaderinc"
uniform sampler2D map_tex : filter_linear_mipmap, repeat_disable;
uniform sampler2D grain_tex : filter_linear_mipmap_anisotropic, repeat_enable; // RG нормаль, B высота, A крупинки
uniform sampler2D tread_tex : filter_linear_mipmap_anisotropic, repeat_enable; // RG нормаль, B высота, A сор
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D litter_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 area = vec4(924.0, -164.0, 152.0, 276.0);
uniform vec3 fresh : source_color = vec3(0.86, 0.89, 0.93);
uniform vec3 packed : source_color = vec3(0.70, 0.73, 0.77);
uniform float relief = 1.0;
uniform float depth_tread : hint_range(0.0, 0.1) = 0.055; // глубина следов на тропе, м
uniform float depth_fresh : hint_range(0.0, 0.1) = 0.034; // неровность рыхлого снега, м
uniform float sparkle : hint_range(0.0, 4.0) = 1.0;
varying vec3 world;
varying vec3 facet;
varying float spark;
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
vec3 hash3(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yxz + 33.33);
	return fract((q.xxy + q.yzz) * q.zyx);
}
void fragment() {
	vec2 w = world.xz;
	float dist = length(VERTEX);
	vec4 c = texture(map_tex, (w - area.xy) / area.zw);
	vec4 big = texture(noise_tex, w * 0.047);
	vec4 mid = texture(noise_tex, w * 0.31);
	float tread = smoothstep(0.22, 0.62, c.r + (mid.g - 0.5) * 0.35);
	float second = smoothstep(0.42, 0.58, mid.r);
	float shade = 1.0;
	float top = 0.5;
	float dig = (tread > 0.5 ? depth_tread * abs(second * 2.0 - 1.0) : depth_fresh) * abs(tread * 2.0 - 1.0) * smoothstep(11.0, 5.0, dist) * step(0.5, o4_fine);
	if (dig > 0.001) { // следы и бугорки глубокие по-настоящему: ближний край загораживает дно
		const mat2 turned = mat2(vec2(0.96, 0.28), vec2(-0.28, 0.96));
		vec3 look = normalize(CAMERA_POSITION_WORLD - world);
		vec3 lamp = normalize(o4_torch.xyz - world);
		vec2 way = -look.xz / max(look.y, 0.20) * dig;
		vec2 back = lamp.xz / max(lamp.y, 0.16) * dig;
		vec2 gx = dFdx(w);
		vec2 gy = dFdy(w);
		float rnd = o4_jitter(FRAGCOORD.xy);
		int steps = int(mix(22.0, 10.0, clamp(look.y, 0.0, 1.0)) * (o4_fine > 1.5 ? 1.0 : 0.6));
		if (tread < 0.5) {
			w += o4_dig(grain_tex, w / 1.1, way / 1.1, gx / 1.1, gy / 1.1, steps, rnd, top) * 1.1;
			shade = o4_dig_shade(grain_tex, w / 1.1, back / 1.1, top, gx / 1.1, gy / 1.1, 6, rnd);
		} else if (second < 0.5) {
			w += o4_dig(tread_tex, w / 2.4, way / 2.4, gx / 2.4, gy / 2.4, steps, rnd, top) * 2.4;
			shade = o4_dig_shade(tread_tex, w / 2.4, back / 2.4, top, gx / 2.4, gy / 2.4, 6, rnd);
		} else {
			w += o4_dig(tread_tex, turned * w / 2.9 + 0.31, turned * way / 2.9, turned * gx / 2.9, turned * gy / 2.9, steps, rnd, top) * turned * 2.9;
			shade = o4_dig_shade(tread_tex, turned * w / 2.9 + 0.31, turned * back / 2.9, top, turned * gx / 2.9, turned * gy / 2.9, 6, rnd);
		}
		shade = mix(1.0, mix(shade, 1.0, 0.25), smoothstep(11.0, 6.0, dist) * step(0.01, o4_torch.w)); // снег просвечивает, тень в следе мягче, чем в щели стены
	}
	vec4 g1 = texture(grain_tex, w / 1.1);
	vec4 g2 = texture(grain_tex, mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * w / 4.3);
	vec4 tr = texture(tread_tex, w / 2.4);
	vec4 tr2 = texture(tread_tex, mat2(vec2(0.96, 0.28), vec2(-0.28, 0.96)) * w / 2.9 + 0.31);
	tr = mix(tr, tr2, second);
	float close = smoothstep(34.0, 5.0, dist);
	vec2 n = (g1.rg - 0.5) * mix(0.35, 1.15, close) + (g2.rg - 0.5) * 1.5 + (vec2(texture(noise_tex, w * 0.12 + 0.02).r, texture(noise_tex, w * 0.12 + 0.52).r) - 0.5) * 0.35;
	n = mix(n, (tr.rg - 0.5) * 2.1 * mix(0.5, 1.0, close) + (g1.rg - 0.5) * 0.35, tread);
	vec3 a = mix(fresh, packed * mix(0.86, 1.04, tr.b), tread);
	a *= 0.95 + 0.10 * big.r;
	float dirt = tread * smoothstep(0.50, 0.95, tr.a + (big.g - 0.5) * 0.5) * 0.55; // земля и песок на тропе
	vec3 lit = texture(litter_tex, w / 1.7).rgb;
	float needles = smoothstep(0.62, 0.86, c.b * 0.9 + mid.b * 0.42) * smoothstep(0.30, 0.52, dot(lit, vec3(0.6, 0.5, 0.2)) + 0.12) * (1.0 - tread);
	a = mix(a, lit * vec3(0.42, 0.36, 0.28), clamp(needles * 0.8 + dirt * 0.45, 0.0, 1.0));
	float rough = mix(0.86, 0.60, tread) - 0.22 * tread * smoothstep(0.5, 0.8, tr.b); // накатанное лоснится
	n *= relief * 1.25;
	NORMAL_MAP = vec3(n, sqrt(max(1.0 - dot(n, n), 0.05))) * 0.5 + 0.5;
	vec3 flat_n = normalize(mat3(INV_VIEW_MATRIX) * NORMAL);
	float dim = pow(o4_dazzle(world, flat_n, a), 1.7) * shade * 0.50; // белое слепит сильнее
	ALBEDO = a * dim;
	ROUGHNESS = rough;
	SPECULAR = 0.28;
	AO = mix(1.0, smoothstep(0.1, 0.62, tr.b), tread * 0.55) * mix(1.0, 0.72 + 0.28 * smoothstep(0.35, 0.6, g2.b), 0.6);
	AO_LIGHT_AFFECT = 0.35;
	// кристаллы: у каждой крупинки свой наклон, вспыхивает та, что поймала свет
	float px = max(length(fwidth(w)), 0.0016);
	float cell = exp2(ceil(log2(px * 1.6)));
	vec3 h = hash3(floor(w / cell) + 17.0);
	facet = normalize(mat3(VIEW_MATRIX) * normalize(vec3(h.x * 2.0 - 1.0, 0.75 + h.y, h.z * 2.0 - 1.0)));
	spark = step(0.86, fract(h.x * 7.3 + h.y * 3.1)) * sparkle * (1.0 - tread * 0.75) * smoothstep(26.0, 3.0, dist);
	vec3 irr;
	vec4 rad;
	float outside;
	o4_light(world + vec3(0.0, 0.12, 0.0), flat_n, normalize(world - CAMERA_POSITION_WORLD), irr, rad, outside);
	IRRADIANCE = vec4(irr * mix(1.0, 0.55 + 0.45 * top, clamp(dig * 30.0, 0.0, 1.0)) / dim, 1.0); // на дно следа неба доходит меньше
	RADIANCE = rad;
	EMISSION = o4_sky * spark * 0.35 * step(0.985, h.z); // редкие искры и без фонаря
}
void light() {
	float nl = dot(NORMAL, LIGHT);
	vec3 soft = clamp((vec3(nl) + vec3(0.16, 0.24, 0.36)) / vec3(1.16, 1.24, 1.36), 0.0, 1.0); // свет входит в снег и выходит рядом, синий дальше
	DIFFUSE_LIGHT += mix(vec3(max(nl, 0.0)), soft, 0.7) * ATTENUATION * LIGHT_COLOR / PI;
	vec3 h = normalize(LIGHT + VIEW);
	float r2 = ROUGHNESS * ROUGHNESS;
	r2 *= r2;
	float nh = max(dot(NORMAL, h), 0.0);
	float d = nh * nh * (r2 - 1.0) + 1.0;
	SPECULAR_LIGHT += r2 / (PI * d * d) * 0.028 * max(nl, 0.0) * ATTENUATION * LIGHT_COLOR;
	float f = max(dot(facet, h), 0.0);
	SPECULAR_LIGHT += pow(f, 420.0) * spark * 1.6 * ATTENUATION * LIGHT_COLOR * smoothstep(-0.05, 0.1, nl);
}
