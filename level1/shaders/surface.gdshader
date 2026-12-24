shader_type spatial;
// Общий материал карты. Развёртка в метрах. Цвет вершин: R — грязь, G — износ краски, B — намокание, A — затенение в щелях.
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
#include "gi.gdshaderinc"
#include "relief.gdshaderinc"

group_uniforms Base;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orh_tex : filter_linear_mipmap_anisotropic, repeat_enable; // R затенение, G шероховатость, B высота
uniform vec3 tint : source_color = vec3(1.0);
uniform float frost : hint_range(0.0, 1.0) = 1.0; // сколько изморози на стене зимой, только вторая глава
uniform float gain = 1.0;
uniform float saturation = 1.0;
uniform vec2 tile = vec2(1.0); // размер одной плитки в метрах
uniform float normal_depth = 1.0;
uniform float rough_scale = 1.0;
uniform float metallic = 0.0;
uniform float macro = 0.18;
uniform float relief_depth : hint_range(0.0, 0.06) = 0.016; // настоящая глубина щелей и кладки, м

group_uniforms Paint;
uniform sampler2D peel_tex : filter_linear_mipmap_anisotropic, repeat_enable; // R порог, G трещины, B потёки, A пятна
uniform bool painted = false;
uniform vec3 paint_color : source_color = vec3(0.3, 0.4, 0.45);
uniform float paint_loss = 0.3;
uniform float paint_rough = 0.5;
uniform float paint_tile = 1.3;
uniform float paint_edge = 1.6;

group_uniforms Weather;
uniform vec3 grime_color : source_color = vec3(0.07, 0.055, 0.04);
uniform float grime = 0.8;
uniform float porosity = 0.55;
uniform float wet_min = 0.0; // намокание там, куда дождь не попадает
uniform vec3 moss_color : source_color = vec3(0.09, 0.1, 0.035);
uniform float moss = 0.0;

group_uniforms Boards;
uniform float board_spread = 0.0; // разброс оттенков между досками; номер доски лежит во втором наборе UV
uniform float foot = 0.0; // до какой высоты от земли доски отсырели и обросли мхом, м

group_uniforms Light;
uniform vec3 glow : source_color = vec3(0.0);
uniform float glow_energy = 0.0;
uniform bool glow_powered = false;

varying vec3 world;
varying vec3 facing;
varying vec2 board; // x — случайное число доски, y — высота над землёй

void vertex() {
	board = vec2(UV2.x, VERTEX.y);
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec4 mask = clamp(COLOR, 0.0, 1.0); // на треугольниках мельче пикселя MSAA уводит цвет вершин за пределы 0..1
	o4_basis(VIEW, NORMAL, TANGENT, BINORMAL);
	vec2 uv = UV / tile;
	vec2 shift = vec2(0.0); // сдвиг рельефа, м
	float shade = 1.0;
	float far = length(VERTEX);
	float dig = relief_depth * smoothstep(9.0, 4.5, far) * step(0.5, o4_fine);
	if (dig > 0.0005) {
		vec3 look = vec3(dot(VIEW, TANGENT), -dot(VIEW, BINORMAL), dot(VIEW, NORMAL));
		vec2 gx = dFdx(uv);
		vec2 gy = dFdy(uv);
		float rnd = o4_jitter(FRAGCOORD.xy);
		vec2 way = -look.xy / max(look.z, 0.22) * dig / tile;
		float top;
		int steps = int(mix(20.0, 9.0, clamp(look.z, 0.0, 1.0)) * (o4_fine > 1.5 ? 1.0 : 0.6));
		vec2 off = o4_dig(orh_tex, uv, way, gx, gy, steps, rnd, top);
		uv += off;
		shift = off * tile;
		vec3 to = mat3(VIEW_MATRIX) * (o4_torch.xyz - world);
		vec3 lamp = normalize(vec3(dot(to, TANGENT), -dot(to, BINORMAL), dot(to, NORMAL)));
		if (o4_torch.w > 0.01 && lamp.z > 0.05) {
			shade = o4_dig_shade(orh_tex, uv, lamp.xy / max(lamp.z, 0.18) * dig / tile, top, gx, gy, 6, rnd);
			shade = mix(1.0, shade, smoothstep(9.0, 5.0, far));
		}
	}
	vec3 a = texture(albedo_tex, uv).rgb;
	vec3 n = texture(normal_tex, uv).rgb * 2.0 - 1.0;
	vec3 o = texture(orh_tex, uv).rgb;
	n.xy *= normal_depth;
	a = mix(vec3(dot(a, vec3(0.3, 0.59, 0.11))), a, saturation) * tint * gain;
	float rough = clamp(o.g * rough_scale, 0.05, 1.0);
	vec3 side = abs(facing); // пятна ложатся по плоскости стены, без косых полос
	vec2 plane = side.y > max(side.x, side.z) ? world.xz : (side.x > side.z ? world.zy : world.xy);
	vec4 big = texture(peel_tex, plane * 0.083 + 0.37);
	a *= 1.0 + (big.a - 0.5) * 2.0 * macro;
	vec2 puv = (UV + shift * 0.5) / paint_tile;
	vec4 k = texture(peel_tex, puv);
	if (board_spread > 0.0) { // доски разного возраста: посветлее, порыжее, серебристо-серые
		vec3 own = fract(board.x * vec3(1.0, 7.13, 13.7));
		a *= 1.0 + (own.x - 0.5) * board_spread;
		a = mix(a, a * vec3(1.22, 0.98, 0.72), own.y * board_spread);
		a = mix(a, vec3(dot(a, vec3(0.3, 0.59, 0.11))) * vec3(0.96, 1.0, 1.05), own.z * own.z * board_spread * 0.9);
	}
	float metal = metallic;
	if (painted) {
		float loss = clamp(paint_loss + (mask.g - 0.5) * 1.3 + (big.a - 0.5) * 0.3, 0.0, 1.0);
		float d = k.r + (0.5 - o.b) * 0.22;
		float have = smoothstep(loss - 0.012, loss + 0.022, d);
		vec2 e = vec2(1.6 / 1024.0, 0.0);
		vec2 slope = vec2(texture(peel_tex, puv + e.xy).r, texture(peel_tex, puv + e.yx).r) - k.r;
		float lip = have * (1.0 - smoothstep(loss + 0.02, loss + 0.09, d));
		vec3 c = paint_color * (0.8 + 0.4 * k.a) * (1.0 - 0.45 * k.g);
		c = mix(c, c * vec3(1.12, 1.08, 0.98) + 0.012, lip * 0.6);
		a = mix(a * (1.0 - 0.4 * smoothstep(loss - 0.09, loss - 0.01, d) * (1.0 - have)), c, have);
		n.xy = mix(n.xy, n.xy * 0.35 + (vec2(k.g) - 0.5) * 0.0, have) - slope * vec2(1.0, -1.0) * paint_edge * 9.0 * lip;
		rough = mix(rough, paint_rough + 0.2 * k.a + 0.2 * k.g, have);
		metal *= 1.0 - have;
	}
	float dirt = clamp(mask.r * grime * (0.35 + 1.1 * k.b) + (mask.r - 0.5) * 0.5 * step(0.5, mask.r), 0.0, 1.0);
	a = mix(a, grime_color * (0.7 + 0.6 * k.a), dirt * 0.85);
	rough = mix(rough, 0.92, dirt * 0.6);
	if (moss > 0.0) {
		float m = smoothstep(0.62, 0.85, big.r * 0.45 + k.a * 0.35 + clamp(facing.y, 0.0, 1.0) * 0.25 + (1.0 - o.b) * 0.15) * moss;
		a = mix(a, moss_color * (0.6 + 0.8 * o.b), m);
		rough = mix(rough, 0.95, m);
	}
	float contact = 1.0;
	if (foot > 0.0) { // у земли сыро, темно и растёт мох, край пятна рваный
		float ragged = k.a * 0.55 + big.a * 0.35 + (1.0 - o.b) * 0.25;
		float low = smoothstep(foot * (0.35 + ragged), 0.02, board.y);
		a *= 1.0 - 0.58 * low;
		float m = low * smoothstep(0.42, 0.62, k.r * 0.45 + big.r * 0.30 + (1.0 - o.b) * 0.30 + low * 0.16);
		a = mix(a, moss_color * (0.55 + 0.9 * o.b), m * 0.85);
		rough = mix(rough, 0.94, max(m, low * 0.5));
		contact = mix(0.42, 1.0, smoothstep(0.0, 0.16, board.y));
	}
	if (board_spread > 0.0) { // стыки досок и перекладин
		contact *= mix(0.45, 1.0, smoothstep(0.15, 0.85, mask.a));
	}
	a *= contact;
	float wet = max(mask.b, wet_min) * o4_wet;
	float film = wet * (0.55 + 0.45 * smoothstep(0.35, 0.7, k.b));
	a *= 1.0 - film * porosity * 0.62;
	rough = mix(rough, 0.08 + rough * 0.26, film * 0.9);
	float pool = smoothstep(0.75, 0.95, facing.y) * wet * smoothstep(0.55, 0.3, o.b * 0.6 + k.a * 0.4);
	rough = mix(rough, 0.07, pool);
	n.xy *= 1.0 - pool * 0.9;
	vec3 flat_n = normalize(mat3(INV_VIEW_MATRIX) * NORMAL);
	if (o4_snow > 0.0) { // снег лежит на верхних гранях, на стенах — изморозь; под крышей ничего
		vec4 sky_here;
		vec3 lamps;
		float open;
		o4_fetch(world + flat_n * 0.22, sky_here, lamps, open);
		open *= o4_snow * smoothstep(0.35, 0.70, sky_here.a);
		float lie = smoothstep(0.50, 0.78, flat_n.y + (o.b - 0.5) * 0.45 + (k.a - 0.5) * 0.35) * open;
		float rime = open * 0.26 * frost * smoothstep(0.46, 0.86, big.g * 0.18 + k.a * 0.30 + o.b * 0.52); // иней садится мелко, на выступах
		float white = max(lie, rime * (1.0 - metal * 0.5));
		a = mix(a, vec3(0.80, 0.84, 0.90) * (0.94 + 0.1 * k.a), white);
		rough = mix(rough, 0.88, white);
		metal *= 1.0 - white;
		n.xy *= 1.0 - 0.65 * lie;
	}
	a = clamp(a, vec3(0.004), vec3(0.95));
	float dim = o4_dazzle(world, flat_n, a) * shade;
	ALBEDO = a * dim;
	SPECULAR = 0.5 * mix(0.35, 1.0, dim);
	ROUGHNESS = max(rough, 0.07); // зеркальнее нельзя: блик фонаря уходит за предел яркости
	METALLIC = metal;
	NORMAL_MAP = vec3(n.xy, sqrt(max(1.0 - dot(n.xy, n.xy), 0.02))) * 0.5 + 0.5;
	AO = clamp(o.r * mix(1.0, mask.a, 0.85), 0.0, 1.0);
	AO_LIGHT_AFFECT = 0.25;
	vec3 irr;
	vec4 rad;
	float outside;
	o4_light(world, flat_n, normalize(world - CAMERA_POSITION_WORLD), irr, rad, outside);
	IRRADIANCE = vec4(irr / dim, 1.0);
	RADIANCE = rad;
	EMISSION = glow * glow_energy * (glow_powered ? o4_power : 1.0);
	EMISSION += o4_sky * (o4_bounce * 0.05 * outside * (0.35 + 0.65 * o.r) * (0.6 + 0.6 * n.y * 0.5 + 0.4 * (1.0 - rough))); // мокрая доска или кирпич ловит небо, даже если сама почти чёрная
}
