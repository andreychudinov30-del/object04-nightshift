shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_schlick_ggx;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float density : hint_range(0.5, 4.0) = 1.6;
uniform float cutoff : hint_range(0.0, 1.0) = 0.24;
instance uniform float wetness : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec4 t = texture(albedo_tex, UV);
	float mip = max(textureQueryLod(albedo_tex, UV).y, 0.0);
	ALPHA = clamp(t.a * (density + mip * 0.30), 0.0, 1.0); // keeps the hair dense in the distance
	ALBEDO = t.rgb * mix(1.0, 0.7, wetness);
	// every card carries about 20 strands: round normals across them break the highlight into threads
	float strand = cos(UV.x * 6.2832 * 84.0) * 0.55 * exp(-mip * 0.55);
	NORMAL = normalize(NORMAL + TANGENT * strand);
	ROUGHNESS = mix(0.58, 0.46, wetness);
	SPECULAR = mix(0.20, 0.15, wetness);
	ALPHA_SCISSOR_THRESHOLD = cutoff;
}
