shader_type spatial;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable; // R = occlusion, G = roughness, B = metallic (or a plain roughness map)
uniform bool orm_packed = true;
uniform float normal_strength : hint_range(0.0, 2.0) = 1.0;
instance uniform float wetness : hint_range(0.0, 1.0) = 0.0; // 0 = dry, 1 = soaked in the rain; set per mesh instance

void fragment() {
	vec3 orm = texture(orm_tex, UV).rgb;
	ALBEDO = texture(albedo_tex, UV).rgb * 0.72; // eyes sit in the shade of the lids and lashes
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = normal_strength;
	ROUGHNESS = orm_packed ? orm.g : orm.r;
	SPECULAR = 0.35;
}
