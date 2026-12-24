shader_type spatial;
// Короткий блик на предмете, который можно взять: вспыхивает раз в несколько секунд, видно только вблизи.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
varying float power;
void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	float far = distance(at, CAMERA_POSITION_WORLD);
	float phase = fract(TIME * 0.42 + fract(at.x * 3.7 + at.z * 1.9));
	power = smoothstep(0.0, 0.05, phase) * smoothstep(0.22, 0.05, phase) * smoothstep(9.0, 5.0, far) * smoothstep(0.35, 0.8, far);
	VERTEX *= 0.55 + 0.6 * power;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX[3].z += 0.05;
}
void fragment() {
	vec2 p = abs(UV * 2.0 - 1.0);
	float star = max(0.0, 1.0 - length(p)) * (0.05 / (p.x + 0.05) * 0.5 + 0.05 / (p.y + 0.05) * 0.5) + smoothstep(0.35, 0.0, length(p)) * 0.5;
	ALBEDO = vec3(1.0, 0.95, 0.82) * star * star * power * 1.3;
}
