shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable; // R = occlusion, G = roughness, B = metallic (or a plain roughness map)
uniform bool orm_packed = true;
uniform float normal_strength : hint_range(0.0, 2.0) = 1.0;
instance uniform float wetness : hint_range(0.0, 1.0) = 0.0; // 0 = dry, 1 = soaked in the rain; set per mesh instance
uniform float sss_strength : hint_range(0.0, 1.0) = 0.45;
uniform vec3 scatter_color : source_color = vec3(0.86, 0.24, 0.15);
uniform sampler2D drops_tex : hint_default_black, filter_linear_mipmap_anisotropic, repeat_enable; // RG = normal, B = height, A = drop id
uniform float uv_metres = 0.42; // size of the 0..1 UV square in metres

void fragment() {
	vec3 a = texture(albedo_tex, UV).rgb;
	vec3 orm = texture(orm_tex, UV).rgb;
	float rough = orm_packed ? orm.g : orm.r;
	vec2 n = (texture(normal_tex, UV).rg * 2.0 - 1.0) * normal_strength;
	// brows, stubble and the painted undercoat of the scalp: hair, so no wet shine and no light scattering
	float bare = smoothstep(0.015, 0.14, dot(a, vec3(0.3, 0.59, 0.11)));
	rough = mix(rough, rough * 0.70, wetness * bare);
	rough = mix(max(rough, 0.72), rough, bare);
	// rain on skin: small beads that swell, stay for a moment and run off
	if (wetness > 0.01) {
		vec4 d = texture(drops_tex, UV * uv_metres / 0.075);
		float life = fract(d.a * 5.17 + TIME * 0.09);
		float grow = smoothstep(0.0, 0.3, life) * (1.0 - smoothstep(0.85, 1.0, life));
		float m = step(d.a, wetness * 0.26 * bare) * smoothstep(0.10, 0.24, d.b * grow);
		n = mix(n, (d.rg * 2.0 - 1.0) * 0.8, m);
		rough = mix(rough, 0.06, m);
	}
	NORMAL_MAP = vec3(n * 0.5 + 0.5, 1.0);
	ALBEDO = a * mix(1.0, 0.90, wetness);
	ROUGHNESS = rough;
	SPECULAR = mix(0.2, 0.45, bare);
	AO = orm_packed ? orm.r : 1.0;
	AO_LIGHT_AFFECT = 0.25;
	SSS_STRENGTH = sss_strength * bare;
	BACKLIGHT = a * scatter_color * 0.03 * sss_strength;
	CLEARCOAT = wetness * 0.12 * bare;
	CLEARCOAT_ROUGHNESS = 0.22;
}
