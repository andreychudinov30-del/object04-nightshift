shader_type spatial;
render_mode blend_add, depth_draw_never, specular_schlick_ggx, shadows_disabled;
uniform float cloud : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	// a clear wet film: only highlights and reflections are added over the iris
	ALBEDO = vec3(cloud * 0.1);
	ROUGHNESS = 0.04;
	SPECULAR = 0.55;
	ALPHA = 1.0;
}
