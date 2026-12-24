shader_type spatial;
// Кожа монстров: бледная, неровная, с мокрой чёрной пастью. Отличие от skin.gdshader: тёмные места здесь
// не волосы, а плоть и грим, а канал B карты ORM отмечает мокрую слизистую.
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable; // R = occlusion, G = roughness, B = wet tissue
uniform float normal_strength : hint_range(0.0, 2.0) = 1.0;
instance uniform float wetness : hint_range(0.0, 1.0) = 0.0; // 0 = dry, 1 = soaked in the rain; set per mesh instance
uniform float sss_strength : hint_range(0.0, 1.0) = 0.25;
uniform vec3 scatter_color : source_color = vec3(0.80, 0.42, 0.30);
uniform float occlusion_in_light : hint_range(0.0, 1.0) = 0.45; // how much a direct beam is held back in the sockets and folds
uniform float roughness_scale : hint_range(0.5, 1.5) = 1.0;
uniform sampler2D drops_tex : hint_default_black, filter_linear_mipmap_anisotropic, repeat_enable; // RG = normal, B = height, A = drop id
uniform float uv_metres = 1.1; // size of the 0..1 UV square in metres

void fragment() {
	vec3 a = texture(albedo_tex, UV).rgb;
	vec3 orm = texture(orm_tex, UV).rgb;
	float mucus = smoothstep(0.2, 0.8, orm.b);
	float dull = max(mucus, 1.0 - smoothstep(0.02, 0.09, a.g)); // нутро пасти, глазницы и чёрный грим: глухие, без белых бликов
	float rough = clamp(orm.g * roughness_scale, 0.08, 1.0);
	vec2 n = (texture(normal_tex, UV).rg * 2.0 - 1.0) * normal_strength;
	rough = mix(rough, rough * 0.68, wetness * (1.0 - mucus));
	if (wetness > 0.01) {
		vec4 d = texture(drops_tex, UV * uv_metres / 0.075);
		float life = fract(d.a * 5.17 + TIME * 0.09);
		float grow = smoothstep(0.0, 0.3, life) * (1.0 - smoothstep(0.85, 1.0, life));
		float m = step(d.a, wetness * 0.26 * (1.0 - mucus)) * smoothstep(0.10, 0.24, d.b * grow);
		n = mix(n, (d.rg * 2.0 - 1.0) * 0.8, m);
		rough = mix(rough, 0.06, m);
	}
	NORMAL_MAP = vec3(n * 0.5 + 0.5, 1.0);
	ALBEDO = a * mix(1.0, 0.88, wetness);
	ROUGHNESS = mix(rough, max(rough, 0.42), dull);
	SPECULAR = mix(0.40, 0.05, dull) * smoothstep(0.002, 0.05, a.g + mucus);
	AO = orm.r * mix(1.0, 0.3, dull);
	AO_LIGHT_AFFECT = occlusion_in_light;
	SSS_STRENGTH = sss_strength * (1.0 - mucus) * smoothstep(0.01, 0.10, a.g);
	BACKLIGHT = a * scatter_color * 0.03 * sss_strength;
	CLEARCOAT = wetness * 0.12 * (1.0 - mucus);
	CLEARCOAT_ROUGHNESS = 0.22;
}
