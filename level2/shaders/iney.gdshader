shader_type spatial;
// Замёрзшее окно: перья инея от краёв, в середине проталина. Свет с другой стороны рассеивается в узоре.
render_mode cull_disabled, blend_mix, depth_draw_never, specular_schlick_ggx, diffuse_burley;
#include "res://level1/shaders/gi.gdshaderinc"
uniform sampler2D frost_tex : filter_linear_mipmap_anisotropic, repeat_disable; // R плотность, G узор
uniform vec3 lit : source_color = vec3(1.0, 0.72, 0.42);
uniform float lit_energy = 0.0;
uniform float thick : hint_range(0.0, 2.0) = 1.0;
varying vec3 world;
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec4 f = texture(frost_tex, UV);
	float a = clamp(f.r * thick, 0.0, 1.0);
	vec3 n = normalize(mat3(INV_VIEW_MATRIX) * (FRONT_FACING ? NORMAL : -NORMAL));
	ALBEDO = vec3(0.62, 0.70, 0.78) * (0.55 + 0.6 * f.g);
	float dim = o4_dazzle(world, n, ALBEDO);
	ALBEDO *= dim;
	ROUGHNESS = mix(0.07, 0.65, a);
	SPECULAR = 0.55;
	BACKLIGHT = vec3(0.55, 0.62, 0.70) * a;
	ALPHA = mix(0.16, 0.95, a);
	vec3 near = o4_irradiance(world, n).rgb;
	vec3 far = o4_irradiance(world - n * 0.7, -n).rgb;
	IRRADIANCE = vec4((near + far * 0.6) / dim, 1.0);
	EMISSION = lit * lit_energy * (0.35 + 0.65 * a) * (0.6 + 0.5 * f.g);
}
