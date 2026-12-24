shader_type spatial;
// Ствол сосны: внизу серая толстая кора, выше рыжая тонкая, с одной стороны налип снег.
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
#include "res://level1/shaders/gi.gdshaderinc"
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orh_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float orange_from = 4.5;
uniform float orange_to = 9.0;
uniform vec3 low : source_color = vec3(0.52, 0.45, 0.40);
uniform vec3 high : source_color = vec3(0.98, 0.58, 0.32);
uniform vec3 blown = vec3(-0.62, 0.0, -0.78); // откуда метёт
varying vec3 world;
varying float tall;
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	tall = VERTEX.y;
}
void fragment() {
	o4_basis(VIEW, NORMAL, TANGENT, BINORMAL);
	vec3 a = texture(albedo_tex, UV).rgb;
	vec3 o = texture(orh_tex, UV).rgb;
	vec3 n = texture(normal_tex, UV).rgb * 2.0 - 1.0;
	float rust = smoothstep(orange_from, orange_to, tall + (texture(noise_tex, UV * 0.23).r - 0.5) * 4.0);
	float grey = dot(a, vec3(0.3, 0.59, 0.11));
	a = mix(mix(vec3(grey), a, 0.55) * low, mix(vec3(grey), a, 0.8) * high * 1.05, rust);
	n.xy *= mix(1.7, 0.7, rust);
	vec3 nw = normalize(mat3(INV_VIEW_MATRIX) * NORMAL);
	float side = dot(normalize(vec3(nw.x, 0.0, nw.z) + 1e-4), normalize(blown));
	float s = smoothstep(0.35, 0.95, side + (texture(noise_tex, vec2(UV.x * 0.7, UV.y * 0.21)).g - 0.5) * 1.1 + (o.b - 0.5) * 0.5) + smoothstep(0.55, 0.05, tall + (o.b - 0.5) * 0.3) * 0.9 + smoothstep(0.35, 0.8, nw.y);
	s = clamp(s, 0.0, 1.0) * smoothstep(0.35, 0.6, o.b + s * 0.45);
	a = mix(a * mix(0.55, 1.0, o.r), vec3(0.80, 0.84, 0.90), s);
	float dim = o4_dazzle(world, nw, a);
	ALBEDO = a * dim;
	ROUGHNESS = mix(0.9, 0.88, s);
	SPECULAR = 0.25;
	n.xy *= 1.0 - 0.6 * s;
	NORMAL_MAP = vec3(n.xy, sqrt(max(1.0 - dot(n.xy, n.xy), 0.05))) * 0.5 + 0.5;
	vec3 irr;
	vec4 rad;
	float outside;
	o4_light(world, nw, normalize(world - CAMERA_POSITION_WORLD), irr, rad, outside);
	IRRADIANCE = vec4(irr / dim, 1.0);
	RADIANCE = rad;
	AO = o.r;
	AO_LIGHT_AFFECT = 0.3;
}
