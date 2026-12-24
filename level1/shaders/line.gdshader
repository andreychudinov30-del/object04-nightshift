shader_type spatial;
// Провода, прутья и тонкие ветки: лента всегда повёрнута к камере и не тоньше пикселя, поэтому не рябит вдали.
// Вершина лежит на оси, NORMAL — направление оси, UV.x = -1 / +1 — край, UV.y — радиус в метрах. Цвет вершин — цвет.
render_mode cull_disabled, shadows_disabled, specular_disabled;
#include "gi.gdshaderinc"
uniform float sway = 0.0;
uniform float bend = 0.0; // ветки куста: качаются вместе с листьями
uniform float gloss = 0.35;
varying vec3 world;
varying float thin;
varying vec3 side_v;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float phase = dot(w, vec3(0.7, 0.4, 0.6));
	w.xz += sway * COLOR.a * vec2(sin(TIME * 0.9 + phase), cos(TIME * 0.7 + phase * 1.3)) * 0.06;
	if (bend > 0.0) {
		w += o4_bend(VERTEX, MODEL_MATRIX[3].xz) * bend + o4_trample(w, 0.45);
	}
	vec3 axis = normalize(mat3(MODEL_MATRIX) * NORMAL + vec3(1e-5, 2e-5, 0.0));
	vec3 eye = CAMERA_POSITION_WORLD - w;
	float dist = length(eye);
	vec3 side = normalize(cross(axis, eye) + vec3(1e-5, 0.0, 2e-5));
	float px = dist * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float r = max(UV.y, px * 0.55);
	thin = clamp(UV.y / r, 0.0, 1.0);
	w += side * UV.x * r;
	world = w;
	side_v = side * UV.x;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
	NORMAL = normalize(mat3(inverse(MODEL_MATRIX)) * normalize(eye / dist + side * UV.x * 0.8));
}
void fragment() {
	vec4 mask = clamp(COLOR, 0.0, 1.0); // на треугольниках мельче пикселя MSAA уводит цвет вершин за пределы 0..1
	vec3 n = normalize(mat3(INV_VIEW_MATRIX) * NORMAL);
	float dim = o4_dazzle_leaf(world, mask.rgb);
	const float ROUND = 0.5; // тонкий прут круглый: свет сбоку освещает в среднем половину
	ALBEDO = mask.rgb * dim * ROUND;
	ROUGHNESS = 0.6;
	IRRADIANCE = vec4(o4_irradiance(world, n).rgb / (dim * ROUND), 1.0);
	ALPHA = clamp(thin * 1.3, 0.05, 1.0);
}
