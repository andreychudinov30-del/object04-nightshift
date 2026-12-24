shader_type spatial;
// Ореол фонаря во влажном воздухе: лист, повёрнутый к глазу. Мягко гаснет у стен и у самой камеры.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 color : source_color = vec3(1.0, 0.8, 0.55);
uniform float strength = 1.0;
uniform float size = 2.6; // радиус, м
uniform float facing = 0.0; // 1 — прожектор: ореол ярче, когда он светит в глаза
varying float power;
varying float near_fade;
void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	vec3 to_eye = CAMERA_POSITION_WORLD - at;
	float far = length(to_eye);
	vec3 aim = -normalize(MODEL_MATRIX[2].xyz);
	power = strength * mix(1.0, 0.12 + 1.6 * pow(max(dot(aim, to_eye / far), 0.0), 3.0), facing);
	near_fade = smoothstep(0.6, 4.0, far);
	vec3 p = VERTEX * size * (1.0 + far * 0.012);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	VERTEX = p;
}
void fragment() {
	float d = length(UV * 2.0 - 1.0);
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, textureLod(depth_tex, SCREEN_UV, 0.0).r, 1.0);
	float soft = clamp((VERTEX.z - view.z / view.w) / 1.1 + 0.25, 0.0, 1.0);
	float edge = smoothstep(1.0, 0.0, d);
	ALBEDO = color * power * near_fade * soft * edge * edge * (0.10 + 0.55 / (1.0 + d * d * 90.0) + 0.10 / (1.0 + d * d * 9.0));
}
