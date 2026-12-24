shader_type spatial;
// Настоящее стекло: капли, грязь по краям и конденсат. fog — насколько запотело.
render_mode cull_disabled, specular_schlick_ggx, depth_draw_never;
#include "gi.gdshaderinc"
uniform sampler2D glass_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform float fog : hint_range(0.0, 1.0) = 0.12;
uniform float dirt : hint_range(0.0, 1.0) = 0.45;
uniform float drops : hint_range(0.0, 1.0) = 1.0; // капли дождя: внутри помещений их нет
varying vec3 world;
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec4 mask = clamp(COLOR, 0.0, 1.0); // на треугольниках мельче пикселя MSAA уводит цвет вершин за пределы 0..1
	o4_basis(VIEW, NORMAL, TANGENT, BINORMAL);
	vec4 g = texture(glass_tex, UV * 0.95);
	vec4 m = texture(noise_tex, UV * 0.55);
	vec4 m2 = texture(noise_tex, UV * 1.9);
	float mist = clamp(fog * 1.5 - 0.55 + 0.75 * m.g + 0.25 * m2.g - mask.a * 0.0, 0.0, 1.0) * step(0.001, fog);
	mist *= 1.0 - 0.85 * g.b * drops;
	float dust = dirt * smoothstep(0.45, 1.0, g.a * 0.8 + 0.3 * m2.r);
	vec2 bend = (g.rg - 0.5) * 0.06 * o4_wet * drops;
	vec3 behind = textureLod(screen_tex, SCREEN_UV + bend, mist * 3.2).rgb;
	vec4 amb = o4_irradiance(world, normalize(mat3(INV_VIEW_MATRIX) * (FRONT_FACING ? NORMAL : -NORMAL)));
	ALBEDO = vec3(0.32, 0.33, 0.32) * (dust * 0.35 + mist * 0.22);
	EMISSION = behind * (vec3(0.9, 0.95, 0.92) - dust * 0.45 - mist * 0.18);
	ROUGHNESS = mix(0.05, 0.7, clamp(dust + mist, 0.0, 1.0));
	NORMAL_MAP = vec3(mix(vec2(0.5), g.rg, 0.8 * o4_wet * drops), 1.0);
	SPECULAR = 0.5;
	IRRADIANCE = vec4(amb.rgb, 1.0);
	ALPHA = 1.0;
}
