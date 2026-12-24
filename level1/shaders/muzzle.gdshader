shader_type spatial;
// Вспышка выстрела: огненный шар с языками, каждый раз другой. Лист лицом к глазу, ещё два — вдоль ствола.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform sampler2D flash_tex : filter_linear_mipmap, repeat_disable; // R пламя, G ядро, B дымный край; сверху в лоб, снизу сбоку
uniform bool along = false; // лист вдоль ствола
uniform float power = 1.0;
instance uniform float turn = 0.0;
varying float pick;
void vertex() {
	pick = floor(fract(turn * 0.7317) * 4.0);
	if (!along) {
		float c = cos(turn);
		float s = sin(turn);
		VERTEX = vec3(VERTEX.x * c - VERTEX.y * s, VERTEX.x * s + VERTEX.y * c, 0.0) * length(MODEL_MATRIX[0].xyz);
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	}
}
void fragment() {
	vec3 f = texture(flash_tex, (clamp(UV, vec2(0.004), vec2(0.996)) + vec2(pick, along ? 1.0 : 0.0)) / vec2(4.0, 2.0)).rgb;
	vec3 c = vec3(1.0, 0.33, 0.07) * pow(f.r, 1.5) * 5.0 + vec3(1.0, 0.72, 0.36) * pow(f.r, 4.0) * 9.0 + vec3(1.0, 0.93, 0.80) * f.g * f.g * 22.0 + vec3(0.35, 0.10, 0.03) * f.b;
	ALBEDO = c * power;
}
