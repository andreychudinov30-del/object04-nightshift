shader_type spatial;
// Хвоя карточками: на верхней стороне лежит снег, снизу темно, против света просвечивает. Цвет вершин: R затенение внутри кроны, G сколько снега, B гибкость, A случайное число.
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx, alpha_to_coverage;
#include "res://level1/shaders/gi.gdshaderinc"
uniform sampler2D leaf_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D snow_tex : filter_linear_mipmap_anisotropic, repeat_disable;
uniform float snow = 1.0;
uniform float sway = 1.0;
varying vec3 world;
varying float up;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float gust = o4_gust(w.xz);
	float ph = dot(w, vec3(0.7, 0.9, 1.1));
	VERTEX.xz += vec2(sin(TIME * 0.9 + ph) + gust, cos(TIME * 0.75 + ph) * 0.7) * COLOR.b * (0.012 + 0.035 * gust) * sway;
	VERTEX.y += sin(TIME * 1.3 + ph * 1.7) * COLOR.b * 0.012 * sway;
	world = w;
}
void fragment() {
	vec4 mask = clamp(COLOR, 0.0, 1.0);
	vec4 c = texture(leaf_tex, UV);
	vec3 fn = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	vec3 fw = normalize(mat3(INV_VIEW_MATRIX) * fn); // куда смотрит видимая сторона карточки
	float over = smoothstep(-0.05, 0.45, fw.y);
	float lies = texture(snow_tex, UV).r * mask.g * snow;
	float s = smoothstep(0.10, 0.42, lies) * over;
	float shade = mix(0.30, 1.0, mask.r);
	vec3 n = normalize(NORMAL);
	ALBEDO = mix(c.rgb * (0.78 + 0.44 * mask.a) * shade, vec3(0.80, 0.84, 0.90) * mix(0.72, 1.0, mask.r), s);
	float dim = o4_dazzle_leaf(world, ALBEDO) * mix(1.0, 0.55, s); // снег на ветке рыхлый и в тени соседних
	ALBEDO *= dim;
	ALPHA = max(c.a, smoothstep(0.25, 1.0, lies * 1.5) * over * 0.85); // снег держится на иголках, а не висит сплошным листом
	ALPHA_SCISSOR_THRESHOLD = 0.38;
	ALPHA_ANTIALIASING_EDGE = 0.25;
	ROUGHNESS = mix(0.55, 0.9, s);
	SPECULAR = 0.3;
	NORMAL = n;
	BACKLIGHT = mix(vec3(0.10, 0.15, 0.07), vec3(0.22, 0.25, 0.30), s);
	AO = shade;
	AO_LIGHT_AFFECT = 0.5;
	vec3 nw = normalize(mat3(INV_VIEW_MATRIX) * n);
	IRRADIANCE = vec4(o4_irradiance(world, normalize(nw + vec3(0.0, 0.4, 0.0))).rgb * mix(0.45, 1.0, mask.r) * mix(0.75, 1.15, over) / dim, 1.0);
}
