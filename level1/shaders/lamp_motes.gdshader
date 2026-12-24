shader_type spatial;
// Пылинки и морось под уличным фонарём: светятся только внутри его конуса, вдали тают.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform mat4 to_lamp; // из мира в пространство лампы
uniform float tan_angle = 1.2; // 0 — лампа светит во все стороны
uniform vec3 color : source_color = vec3(1.0, 0.8, 0.55);
uniform float strength = 1.0;
varying float lit;
void vertex() {
	vec3 w = MODEL_MATRIX[3].xyz;
	vec3 p = (to_lamp * vec4(w, 1.0)).xyz;
	float h = length(p);
	float inside = tan_angle > 0.0 ? step(0.0, -p.z) * smoothstep(1.0, 0.4, length(p.xy) / max(tan_angle * -p.z, 0.001)) : 1.0;
	float far = distance(w, CAMERA_POSITION_WORLD);
	float life = smoothstep(0.0, 0.12, INSTANCE_CUSTOM.y) * smoothstep(1.0, 0.85, INSTANCE_CUSTOM.y);
	float px = far * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float real = length(MODEL_MATRIX[0].xyz);
	float size = max(real, px * 1.3); // мельче пикселя не рисуем, зато гасим: вдали не мерцает
	lit = inside * strength / (0.4 + h * h * 0.10) * smoothstep(0.4, 1.2, far) * smoothstep(17.0, 9.0, far) * life * (real * real) / (size * size);
	size *= step(0.002, lit);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * size, INV_VIEW_MATRIX[1] * size, INV_VIEW_MATRIX[2] * size, MODEL_MATRIX[3]);
}
void fragment() {
	float d = length(UV * 2.0 - 1.0);
	ALBEDO = color * lit * smoothstep(1.0, 0.1, d);
}
