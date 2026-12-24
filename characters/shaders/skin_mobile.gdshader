shader_type spatial;
render_mode diffuse_lambert_wrap, specular_schlick_ggx;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable; // R = occlusion, G = roughness, B = metallic (or a plain roughness map)
uniform bool orm_packed = true;
uniform float normal_strength : hint_range(0.0, 2.0) = 1.0;
instance uniform float wetness : hint_range(0.0, 1.0) = 0.0; // 0 = dry, 1 = soaked in the rain; set per mesh instance
uniform float sss_strength : hint_range(0.0, 1.0) = 0.45;
uniform vec3 scatter_color : source_color = vec3(0.86, 0.24, 0.15);

void fragment() {
	vec3 a = texture(albedo_tex, UV).rgb;
	vec3 orm = texture(orm_tex, UV).rgb;
	float rough = orm_packed ? orm.g : orm.r;
	vec2 n = (texture(normal_tex, UV).rg * 2.0 - 1.0) * normal_strength;
	// brows, stubble and the painted undercoat of the scalp: hair, so no wet shine and no light scattering
	float bare = smoothstep(0.015, 0.14, dot(a, vec3(0.3, 0.59, 0.11)));
	rough = mix(rough, rough * 0.58, wetness * bare);
	rough = mix(max(rough, 0.72), rough, bare);
	NORMAL_MAP = vec3(n * 0.5 + 0.5, 1.0);
	ALBEDO = a * mix(1.0, 0.90, wetness);
	ROUGHNESS = rough;
	SPECULAR = mix(0.2, 0.45, bare);
	AO = orm_packed ? orm.r : 1.0;
	AO_LIGHT_AFFECT = 0.25;
	// no screen-space scattering on phones: a soft red light bleed through thin and grazing areas instead
	BACKLIGHT = a * scatter_color * 0.07 * sss_strength;
}
