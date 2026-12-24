shader_type spatial;
// Кожа монстров, версия для телефонов: без экранного рассеивания и капель.
render_mode diffuse_lambert_wrap, specular_schlick_ggx;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable; // R = occlusion, G = roughness, B = wet tissue
uniform float normal_strength : hint_range(0.0, 2.0) = 1.0;
instance uniform float wetness : hint_range(0.0, 1.0) = 0.0;
uniform float sss_strength : hint_range(0.0, 1.0) = 0.25;
uniform vec3 scatter_color : source_color = vec3(0.80, 0.42, 0.30);
uniform float occlusion_in_light : hint_range(0.0, 1.0) = 0.45;
uniform float roughness_scale : hint_range(0.5, 1.5) = 1.0;

void fragment() {
	vec3 a = texture(albedo_tex, UV).rgb;
	vec3 orm = texture(orm_tex, UV).rgb;
	float mucus = smoothstep(0.2, 0.8, orm.b);
	float dull = max(mucus, 1.0 - smoothstep(0.02, 0.09, a.g)); // нутро пасти, глазницы и чёрный грим: глухие, без белых бликов
	vec2 n = (texture(normal_tex, UV).rg * 2.0 - 1.0) * normal_strength;
	NORMAL_MAP = vec3(n * 0.5 + 0.5, 1.0);
	ALBEDO = a * mix(1.0, 0.88, wetness);
	ROUGHNESS = clamp(orm.g * roughness_scale, mix(0.08, 0.42, dull), 1.0) * mix(1.0, 0.62, wetness * (1.0 - mucus));
	SPECULAR = mix(0.40, 0.05, dull) * smoothstep(0.002, 0.05, a.g + mucus);
	AO = orm.r * mix(1.0, 0.3, dull);
	AO_LIGHT_AFFECT = occlusion_in_light;
	BACKLIGHT = a * scatter_color * 0.07 * sss_strength;
}
