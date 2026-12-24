shader_type spatial;
// Сухая трава: каждая травинка — настоящая полоска. COLOR — цвет, A — гибкость к кончику.
// Кончики просвечивают, внизу темно; ветер идёт порывами, волной по полю.
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "gi.gdshaderinc"
uniform float wind = 1.0;
uniform vec3 through : source_color = vec3(0.86, 0.78, 0.50); // цвет света, прошедшего сквозь травинку
uniform float glow_through = 0.62;
varying vec3 world;
varying float up;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float ph = dot(w.xz, vec2(0.55, 0.8));
	float gust = o4_gust(w.xz);
	float s = sin(TIME * 1.1 + ph) * 0.45 + sin(TIME * 2.7 + ph * 2.3) * 0.22 + sin(TIME * 5.3 + ph * 9.0) * 0.07 * gust + gust * 0.75;
	vec2 lean = vec2(s, s * 0.6) * COLOR.a * COLOR.a * 0.09 * wind;
	VERTEX.xz += lean;
	VERTEX.y -= dot(lean, lean) * 1.6; // согнутая травинка ниже
	VERTEX *= 1.0 - smoothstep(30.0, 38.0, distance(w, CAMERA_POSITION_WORLD)) * 0.9;
	VERTEX += (inverse(MODEL_MATRIX) * vec4(o4_trample(w, COLOR.a), 0.0)).xyz;
	world = w;
	up = COLOR.a;
	COLOR.rgb *= INSTANCE_CUSTOM.r == 0.0 ? vec3(1.0) : INSTANCE_CUSTOM.rgb;
}
void fragment() {
	vec4 mask = clamp(COLOR, 0.0, 1.0); // на треугольниках мельче пикселя MSAA уводит цвет вершин за пределы 0..1
	vec3 n = NORMAL;
	NORMAL = normalize(n);
	ALBEDO = mask.rgb * mix(1.0, 0.7, o4_wet);
	float dim = o4_dazzle_leaf(world, ALBEDO);
	ALBEDO *= dim;
	AO = clamp(mix(0.16, 1.0, smoothstep(0.0, 0.5, up)), 0.0, 1.0);
	AO_LIGHT_AFFECT = 0.75;
	ROUGHNESS = mix(0.8, 0.42, o4_wet);
	BACKLIGHT = through * glow_through * smoothstep(0.1, 0.9, up);
	IRRADIANCE = vec4(o4_irradiance(world, vec3(0.0, 1.0, 0.0)).rgb * mix(0.35, 1.0, up) / dim, 1.0);
}
