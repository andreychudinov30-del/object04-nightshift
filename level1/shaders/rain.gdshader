shader_type spatial;
// Морось: тонкие штрихи, видны в основном в свете фонарей.
render_mode blend_add, cull_disabled, depth_draw_never, shadows_disabled, specular_disabled, diffuse_lambert_wrap;
void fragment() {
	float a = (1.0 - abs(UV.x * 2.0 - 1.0)) * smoothstep(0.0, 0.4, UV.y) * smoothstep(1.0, 0.7, UV.y);
	ALBEDO = vec3(0.6);
	ROUGHNESS = 1.0;
	ALPHA = a * 0.055 * smoothstep(0.4, 1.4, length(VERTEX)) * smoothstep(9.0, 5.0, length(VERTEX));
}
