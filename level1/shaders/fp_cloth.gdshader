shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// Рукав от первого лица: швы и крупные складки — из карт куртки, переплетение грубого полотна и мятые складки — плитками.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D weave_tex : hint_default_black, filter_linear_mipmap_anisotropic, repeat_enable; // RG — нормаль, B — высота нитей
uniform sampler2D folds_tex : hint_default_black, filter_linear_mipmap_anisotropic, repeat_enable; // RG — нормаль, B — высота складок
uniform vec3 tint = vec3(2.5, 2.35, 2.05);
uniform float weave_scale = 38.0;
uniform float weave : hint_range(0.0, 2.0) = 0.8;
uniform float folds_scale = 4.8;
uniform float folds : hint_range(0.0, 2.0) = 0.7;
uniform float seams : hint_range(0.0, 2.0) = 1.2;
instance uniform float wetness : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec3 a = texture(albedo_tex, UV).rgb;
	vec3 orm = texture(orm_tex, UV).rgb;
	vec3 w = texture(weave_tex, UV * weave_scale).rgb;
	vec3 f = texture(folds_tex, UV * folds_scale).rgb;
	vec2 n = (texture(normal_tex, UV).rg * 2.0 - 1.0) * seams + (f.rg * 2.0 - 1.0) * folds + (w.rg * 2.0 - 1.0) * weave;
	float gap = 1.0 - w.b; // просветы между нитями
	float rub = smoothstep(0.62, 0.95, f.b); // гребни складок вытерты и светлее
	vec3 col = a * tint * (1.0 - gap * 0.55 * weave) * mix(1.0, 1.35, rub * folds) * mix(0.80, 1.0, smoothstep(0.1, 0.5, f.b));
	NORMAL_MAP = vec3(clamp(n, -0.95, 0.95) * 0.5 + 0.5, 1.0);
	ALBEDO = col * (1.0 - 0.38 * wetness);
	ROUGHNESS = clamp(0.90 + gap * 0.08 - rub * 0.06 - wetness * 0.22, 0.0, 1.0);
	SPECULAR = 0.28;
	AO = orm.r * (1.0 - gap * 0.35 * weave) * mix(0.75, 1.0, smoothstep(0.0, 0.45, f.b));
	AO_LIGHT_AFFECT = 0.45;
	RIM = 0.22 * (1.0 - wetness); // ворс по краю
	RIM_TINT = 0.7;
}
