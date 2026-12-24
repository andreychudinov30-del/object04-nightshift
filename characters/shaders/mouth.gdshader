shader_type spatial;
render_mode diffuse_lambert_wrap, specular_schlick_ggx;
uniform vec3 color : source_color = vec3(0.6, 0.5, 0.4);
uniform float roughness : hint_range(0.0, 1.0) = 0.25;

void fragment() {
	// UV.x holds how deep the point lies in the mouth: almost no light reaches the throat
	float open = UV.x;
	ALBEDO = color * mix(0.03, 1.0, open);
	ROUGHNESS = roughness;
	SPECULAR = 0.5 * open;
	AO = mix(0.1, 1.0, open);
	AO_LIGHT_AFFECT = 0.6;
}
