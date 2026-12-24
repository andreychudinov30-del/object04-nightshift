shader_type spatial;
// Кинескоп: показывает feed (SubViewport с камеры), строки развёртки, помехи. Без питания тёмный.
render_mode specular_schlick_ggx;
#include "gi.gdshaderinc"
uniform sampler2D feed : source_color, filter_linear, repeat_disable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float live = 0.0; // 0 — помехи, 1 — изображение с камеры
uniform vec3 phosphor : source_color = vec3(0.72, 1.0, 0.84);
uniform float energy = 1.7;
uniform float snow = 0.12;
varying vec3 world;
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec2 c = UV - 0.5;
	vec2 u = UV + c * dot(c, c) * 0.16;
	float tear = step(0.985, fract(sin(floor(TIME * 9.0) * 13.7) * 77.1)) * 0.03;
	u.x += tear * step(0.5, fract(u.y * 3.0 + TIME)) + (texture(noise_tex, vec2(u.y * 2.0, TIME * 3.1)).r - 0.5) * 0.004;
	float grain = texture(noise_tex, u * vec2(3.1, 2.3) + fract(TIME * vec2(17.3, 11.9))).b;
	vec3 pic = texture(feed, u).rgb;
	float y = dot(pic, vec3(0.3, 0.59, 0.11));
	y = pow(clamp(y, 0.0, 1.0), 0.95) * 1.15 + 0.02;
	float v = mix(grain * 0.5, y + (grain - 0.5) * snow, live);
	v *= 0.82 + 0.18 * sin(u.y * 480.0 * 3.14159);
	v *= 0.9 + 0.1 * smoothstep(0.0, 0.08, abs(fract(u.y - TIME * 0.11) - 0.5) - 0.42);
	v *= smoothstep(0.72, 0.42, length(c * vec2(1.0, 1.05)));
	float edge = step(0.0, min(min(u.x, 1.0 - u.x), min(u.y, 1.0 - u.y)));
	ALBEDO = vec3(0.02, 0.024, 0.022);
	EMISSION = phosphor * max(v, 0.0) * energy * edge * o4_power;
	ROUGHNESS = 0.12;
	IRRADIANCE = vec4(o4_irradiance(world, normalize(mat3(INV_VIEW_MATRIX) * NORMAL)).rgb, 1.0);
}
