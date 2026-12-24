shader_type spatial;
// Лёд озера: чёрная глубина, трещины и пузыри на разной глубине, наметённый снег. Перед ногами светится и отражает.
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
#include "res://level1/shaders/gi.gdshaderinc"
uniform sampler2D ice_tex : filter_linear_mipmap_anisotropic, repeat_enable; // R трещины, G муть, B снег, A царапины
uniform sampler2D grain_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D map_tex : filter_linear_mipmap, repeat_disable;
uniform vec4 area = vec4(924.0, -164.0, 152.0, 276.0);
uniform vec3 deep : source_color = vec3(0.012, 0.026, 0.036);
uniform vec3 body : source_color = vec3(0.10, 0.19, 0.23);
uniform vec3 fresh : source_color = vec3(0.84, 0.88, 0.93);
uniform float snow_cover : hint_range(0.0, 1.0) = 0.46;
varying vec3 world;
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec2 w = world.xz;
	float dist = length(VERTEX);
	vec3 eye = normalize(world - CAMERA_POSITION_WORLD);
	vec2 slip = eye.xz / max(-eye.y, 0.16) * 0.72; // луч зрения преломляется во льду
	vec4 top = texture(ice_tex, w / 9.0);
	vec4 far = texture(ice_tex, w / 31.0 + 0.4);
	vec4 noise = texture(noise_tex, w * 0.061);
	float shore = smoothstep(-52.0, -37.0, world.z) + smoothstep(-113.0, -128.0, world.z);
	float cover = snow_cover + shore * 0.55 + (noise.r - 0.5) * 0.55;
	float lie = top.b * 0.55 + far.b * 0.45;
	float snow = smoothstep(1.0 - cover - 0.05, 1.0 - cover + 0.12, lie + (texture(grain_tex, w / 3.1).b - 0.5) * 0.16);
	vec3 a = deep;
	float white = 0.0;
	for (int i = 1; i <= 4; i++) { // четыре слоя в глубине
		float t = float(i) * 0.085;
		vec4 q = texture(ice_tex, (w + slip * t) / 9.0 + float(i / 3) * 0.37, 0.4 * float(i));
		white += (q.r * (i <= 2 ? 0.75 : 0.35) + q.g * 0.30) * exp(-float(i - 1) * 0.55);
	}
	a = mix(a, body, clamp(far.g * 0.55 + noise.g * 0.25, 0.0, 0.7));
	a = mix(a, vec3(0.50, 0.60, 0.64), clamp(white * 0.42, 0.0, 0.85));
	a = mix(a, vec3(0.62, 0.70, 0.74), clamp(top.r * 0.75 + top.a * 0.10, 0.0, 0.8));
	vec4 g = texture(grain_tex, w / 1.3);
	vec2 n = (texture(grain_tex, w / 6.0).rg - 0.5) * 0.10 + vec2(dFdx(top.r), -dFdy(top.r)) * 0.4;
	float rough = 0.09 + 0.16 * top.a + 0.25 * top.r + 0.10 * noise.a;
	a = mix(a, fresh * (0.93 + 0.1 * g.b), snow);
	rough = mix(rough, 0.86, snow);
	n = mix(n, (g.rg - 0.5) * 1.1, snow);
	NORMAL_MAP = vec3(n, sqrt(max(1.0 - dot(n, n), 0.05))) * 0.5 + 0.5;
	vec3 flat_n = vec3(0.0, 1.0, 0.0);
	float dim = o4_dazzle(world, flat_n, a);
	ALBEDO = a * dim;
	ROUGHNESS = rough;
	SPECULAR = mix(0.75, 0.25, snow);
	vec3 irr;
	vec4 rad;
	float outside;
	o4_light(world + vec3(0.0, 0.12, 0.0), flat_n, eye, irr, rad, outside);
	IRRADIANCE = vec4(irr / dim, 1.0);
	RADIANCE = rad;
}
