shader_type spatial;
// Окно без настоящей комнаты за ним: рисует глубину комнаты, занавеску, отражение и потёки на стекле. UV 0..1 на проём.
render_mode cull_back, specular_schlick_ggx;
#include "gi.gdshaderinc"
uniform sampler2D glass_tex : filter_linear_mipmap, repeat_enable; // RG нормаль капель, B капли, A грязь
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float curtain = 0.45; // доля окон с занавеской
uniform vec3 lit : source_color = vec3(1.0, 0.7, 0.4);
uniform float lit_energy = 0.0;
uniform vec2 size = vec2(1.3, 1.4);
varying vec3 world;
varying float seed;
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	seed = fract(sin(dot(floor(MODEL_MATRIX[3].xyz * 1.7 + 0.5), vec3(12.9, 78.2, 37.7))) * 4375.5);
}
void fragment() {
	o4_basis(VIEW, NORMAL, TANGENT, BINORMAL);
	vec4 g = texture(glass_tex, UV * size * 0.9 + seed);
	vec3 v = normalize(mat3(INV_VIEW_MATRIX) * -VIEW);
	vec3 nw = normalize(mat3(INV_VIEW_MATRIX) * NORMAL);
	vec3 tw = normalize(mat3(INV_VIEW_MATRIX) * TANGENT);
	vec3 d = vec3(dot(v, tw), v.y, max(-dot(v, nw), 0.08)); // луч внутрь комнаты
	vec2 p = (fract(UV * 0.9999) - vec2(0.5)) * size; // большой проём: своя комната у каждой секции
	vec3 room = vec3(1.7, 1.45, 3.4);
	vec3 o = vec3(p.x, -p.y + 0.05, 0.0);
	vec3 t3 = vec3((room.x - sign(d.x) * o.x) / max(abs(d.x), 0.002), (room.y - sign(d.y) * o.y) / max(abs(d.y), 0.002), room.z / d.z);
	float t = max(min(min(t3.x, t3.y), t3.z), 0.0);
	vec3 h = o + d * t;
	float depth = clamp(h.z / room.z, 0.0, 1.0);
	vec3 wall = mix(vec3(0.13, 0.12, 0.09), vec3(0.07, 0.09, 0.08), step(0.5, seed));
	wall *= t == t3.y ? (d.y > 0.0 ? 1.3 : 0.45) : (t == t3.z ? 0.9 : 0.7);
	wall *= 0.75 + 0.5 * texture(noise_tex, h.xy * 0.3 + h.z * 0.21).r;
	float day = exp(-depth * 2.6);
	float has = step(1.0 - curtain, fract(seed * 7.13));
	float fold = sin(p.x * 34.0 + sin(p.x * 7.0 + seed * 9.0) * 3.0) * 0.5 + 0.5;
	float open_w = 0.12 + 0.5 * fract(seed * 3.7);
	float cloth = has * smoothstep(open_w * 0.5, open_w * 0.5 + 0.02, abs(p.x + (seed - 0.5) * 0.4) + 0.05 * sin(p.y * 3.0));
	vec4 amb = o4_irradiance(world, nw);
	vec3 inside = wall * day * amb.rgb * 0.8 + wall * lit * lit_energy * (0.5 + 0.8 * exp(-length(h - vec3(0.0, 1.2, 1.6)) * 0.6));
	vec3 cl = mix(vec3(0.42, 0.38, 0.28), vec3(0.36, 0.42, 0.44), fract(seed * 5.1)) * (0.45 + 0.55 * fold);
	inside = mix(inside, cl * (amb.rgb * 0.5 + lit * lit_energy * 0.8), cloth);
	float dust = 0.8 * smoothstep(0.20, 1.25, g.a * 0.85 + 0.25 * texture(noise_tex, UV * size * 0.23 + seed).r + 0.35 * (1.0 - smoothstep(0.0, 0.18, min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y)))));
	ALBEDO = vec3(0.075, 0.071, 0.060) * dust;
	EMISSION = inside * (1.0 - 0.75 * dust);
	ROUGHNESS = mix(0.10, 0.72, dust) + g.b * 0.02;
	NORMAL_MAP = vec3(mix(vec2(0.5), g.rg, 0.6 * o4_wet * smoothstep(0.35, 0.7, g.b)) + (vec2(texture(noise_tex, UV * 1.3 + seed).g, texture(noise_tex, UV * 1.1 - seed).g) - 0.5) * 0.05, 1.0);
	SPECULAR = 0.6;
	IRRADIANCE = vec4(amb.rgb, 1.0);
}
