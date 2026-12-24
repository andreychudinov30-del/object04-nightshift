shader_type spatial;
// Пылинки и морось: видны только там, где на них падает луч фонарика.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform mat4 to_torch; // из мира в пространство фонарика
uniform float tan_angle = 0.55;
uniform float strength = 1.0;
varying float lit;
void vertex() {
	vec3 w = MODEL_MATRIX[3].xyz;
	vec3 p = (to_torch * vec4(w, 1.0)).xyz;
	float h = -p.z;
	float r = length(p.xy) / max(tan_angle * h, 0.001);
	float far = distance(w, CAMERA_POSITION_WORLD);
	lit = step(0.0, h) * smoothstep(1.0, 0.25, r) * strength / (0.6 + h * h * 0.35) * smoothstep(0.25, 0.6, far) * smoothstep(5.5, 3.0, far) * smoothstep(0.0, 0.15, INSTANCE_CUSTOM.y) * smoothstep(1.0, 0.8, INSTANCE_CUSTOM.y); // y — возраст пылинки
	float size = length(MODEL_MATRIX[0].xyz) * step(0.002, lit);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * size, INV_VIEW_MATRIX[1] * size, INV_VIEW_MATRIX[2] * size, MODEL_MATRIX[3]);
}
void fragment() {
	float d = length(UV * 2.0 - 1.0);
	ALBEDO = vec3(1.0, 0.95, 0.86) * lit * smoothstep(1.0, 0.0, d);
}
