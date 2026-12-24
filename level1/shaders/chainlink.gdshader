shader_type spatial;
// Сетка-рабица: ячейка 5 см нарисована формулой, вдали плавно переходит в полупрозрачную дымку без муара. UV в метрах.
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "gi.gdshaderinc"
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float cell = 0.055;
uniform float wire = 0.0024;
varying vec3 world;
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec4 mask = clamp(COLOR, 0.0, 1.0); // на треугольниках мельче пикселя MSAA уводит цвет вершин за пределы 0..1
	vec2 u = vec2(UV.x + UV.y, UV.x - UV.y) * 0.7071 + (texture(noise_tex, UV * 0.4).rg - 0.5) * 0.02;
	vec2 fw = max(fwidth(u), vec2(1e-5));
	vec2 d = abs(fract(u / cell) - 0.5) * cell;
	vec2 w = max(vec2(wire), fw * 0.6);
	vec2 line = (1.0 - smoothstep(w * 0.6, w * 1.2, d)) * clamp(vec2(wire) / w, 0.0, 1.0);
	float a = clamp(max(line.x, line.y), 0.0, 1.0);
	float far = clamp(max(fw.x, fw.y) / cell * 2.0 - 0.4, 0.0, 1.0);
	a = mix(a, wire * 3.0 / cell, far);
	float rust = smoothstep(0.35, 0.7, texture(noise_tex, UV * 0.23).g + 0.25 * mask.r);
	ALBEDO = mix(vec3(0.3, 0.31, 0.31), vec3(0.16, 0.075, 0.035), rust);
	METALLIC = 0.4 * (1.0 - rust);
	ROUGHNESS = mix(0.5, 0.35, o4_wet);
	IRRADIANCE = vec4(o4_irradiance(world, normalize(mat3(INV_VIEW_MATRIX) * NORMAL)).rgb, 1.0);
	ALPHA = a;
}
