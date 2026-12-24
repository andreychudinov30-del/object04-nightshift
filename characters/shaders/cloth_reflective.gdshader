shader_type spatial;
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
uniform float retro_gain = 5.0; // brightness of the reflective tape when the light sits next to the camera
varying float v_tape;
varying float v_rough;

void fragment() {
	vec4 a = texture(albedo_tex, UV);
	vec3 orm = texture(orm_tex, UV).rgb;
	vec3 n = vec3((texture(normal_tex, UV).rg * 2.0 - 1.0) * normal_strength, 0.0);
	if (detail_strength > 0.0) n.xy += (texture(detail_tex, UV * detail_scale).rg * 2.0 - 1.0) * detail_strength;
	float rough = orm.g;
	float metal = orm_packed ? orm.b : 0.0;
	float soak = wetness * (1.0 - rain_repellent);
	vec3 col = a.rgb * tint * mix(1.0, 0.52, soak) * mix(1.0, 0.82, wetness * rain_repellent);
	rough = mix(rough, rough * 0.62, wetness);
	// rain: beads grow, stand and disappear one after another; wool only gets a few
	if (wetness > 0.01) {
		vec4 d = texture(drops_tex, UV * uv_metres / 0.11);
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
	v_tape = smoothstep(0.35, 0.5, metal);
	ROUGHNESS = rough;
	v_rough = rough;
	METALLIC = metal * (1.0 - v_tape);
}

void light() {
	// Lambert + GGX, plus a retroreflective lobe: glass beads send light back to its source
	float nl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	DIFFUSE_LIGHT += nl * ATTENUATION * LIGHT_COLOR / PI;
	vec3 h = normalize(LIGHT + VIEW);
	float nh = clamp(dot(NORMAL, h), 0.0, 1.0), nv = max(dot(NORMAL, VIEW), 0.02), lh = clamp(dot(LIGHT, h), 0.0, 1.0);
	float al = max(v_rough * v_rough, 0.003), a2 = al * al;
	float dd = nh * nh * (a2 - 1.0) + 1.0;
	float k = al * 0.5;
	float spec = a2 / (PI * dd * dd) * 0.25 / ((nl * (1.0 - k) + k) * (nv * (1.0 - k) + k));
	spec *= 0.04 + 0.96 * pow(1.0 - lh, 5.0);
	SPECULAR_LIGHT += spec * nl * ATTENUATION * LIGHT_COLOR * SPECULAR_AMOUNT;
	float back = clamp(dot(LIGHT, VIEW), 0.0, 1.0);
	SPECULAR_LIGHT += v_tape * retro_gain * (0.85 * pow(back, 260.0) + 0.15 * pow(back, 24.0)) * smoothstep(0.05, 0.45, nl) * ATTENUATION * LIGHT_COLOR / PI;
}
