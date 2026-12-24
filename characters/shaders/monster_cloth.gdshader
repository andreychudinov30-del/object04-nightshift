shader_type spatial;
// Тонкая чёрная ткань Белолицего: рисунок нитей берётся из второй развёртки (UV2 в метрах), поэтому не тянется на складках.
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable; // R = occlusion, G = roughness, B = metallic (or a plain roughness map)
uniform bool orm_packed = true;
uniform float normal_strength : hint_range(0.0, 2.0) = 1.0;
instance uniform float wetness : hint_range(0.0, 1.0) = 0.0; // 0 = dry, 1 = soaked in the rain; set per mesh instance
uniform vec3 tint : source_color = vec3(1.0);
uniform float specular : hint_range(0.0, 1.0) = 0.5;
uniform float uv_metres = 1.7; // size of the 0..1 UV square in metres
uniform sampler2D detail_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable; // tileable weave
uniform float detail_scale = 1.0;
uniform float detail_strength : hint_range(0.0, 1.0) = 0.0;
uniform float rain_repellent : hint_range(0.0, 1.0) = 0.0; // 1 = water beads up (raincoat), 0 = soaks in (wool, cotton)
uniform sampler2D drops_tex : hint_default_black, filter_linear_mipmap_anisotropic, repeat_enable; // RG = normal, B = height, A = drop id
uniform float nap : hint_range(0.0, 1.0) = 0.12;

void fragment() {
	vec4 a = texture(albedo_tex, UV);
	vec3 orm = texture(orm_tex, UV).rgb;
	vec3 n = vec3((texture(normal_tex, UV).rg * 2.0 - 1.0) * normal_strength, 0.0);
	if (detail_strength > 0.0) n.xy += (texture(detail_tex, UV2 * detail_scale).rg * 2.0 - 1.0) * detail_strength;
	float rough = orm.g;
	float metal = orm_packed ? orm.b : 0.0;
	float soak = wetness * (1.0 - rain_repellent);
	vec3 col = a.rgb * tint * mix(1.0, 0.52, soak) * mix(1.0, 0.82, wetness * rain_repellent);
	rough = mix(rough, rough * 0.62, wetness);
	// rain: beads grow, stand and disappear one after another; wool only gets a few
	if (wetness > 0.01) {
		vec4 d = texture(drops_tex, UV2 / 0.11);
		float life = fract(d.a * 7.31 + TIME * 0.055);
		float grow = smoothstep(0.0, 0.25, life) * (1.0 - smoothstep(0.88, 1.0, life));
		float on = step(d.a, wetness * mix(0.18, 0.62, rain_repellent));
		float m = on * smoothstep(0.10, 0.22, d.b * grow);
		n.xy = mix(n.xy, (d.rg * 2.0 - 1.0) * 0.9, m);
		rough = mix(rough, 0.05, m);
	}
	NORMAL_MAP = vec3(n.xy * 0.5 + 0.5, 1.0);
	ALBEDO = col;
	AO = orm_packed ? orm.r : 1.0;
	AO_LIGHT_AFFECT = 0.35;
	SPECULAR = specular;
	ROUGHNESS = rough;
	METALLIC = metal;
	RIM = nap; // ворс ловит скользящий свет
	RIM_TINT = 0.6;
}
