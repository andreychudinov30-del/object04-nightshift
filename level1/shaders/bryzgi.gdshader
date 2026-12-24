shader_type spatial;
// Брызги воды, крови и комья грязи: картинка с толщиной, поэтому капли блестят по-настоящему.
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled, diffuse_lambert_wrap, specular_schlick_ggx;
uniform sampler2D sheet : filter_linear_mipmap, repeat_disable; // RG нормаль, B толщина, A сама капля
uniform float rough = 0.12;
uniform bool solid = false; // комья вместо капель
varying float cell;
varying vec2 turn;
void vertex() {
	float size = length(MODEL_MATRIX[0].xyz);
	float a = solid ? INSTANCE_CUSTOM.x : (fract(INSTANCE_CUSTOM.x * 3.7) - 0.5) * 0.9;
	turn = vec2(cos(a), sin(a));
	cell = floor(fract(INSTANCE_CUSTOM.x * 1.618) * 4.0) + (solid ? 4.0 : 0.0);
	vec2 p = vec2(VERTEX.x * turn.x - VERTEX.y * turn.y, VERTEX.x * turn.y + VERTEX.y * turn.x) * size;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	VERTEX = vec3(p, 0.0);
	NORMAL = vec3(0.0, 0.0, 1.0);
}
void fragment() {
	vec4 c = texture(sheet, (clamp(UV, vec2(0.01), vec2(0.99)) + vec2(mod(cell, 4.0), floor(cell / 4.0))) / vec2(4.0, 2.0));
	vec2 n = c.rg * 2.0 - 1.0;
	NORMAL = normalize(vec3(n.x * turn.x - n.y * turn.y, n.x * turn.y + n.y * turn.x, 0.55));
	ALBEDO = COLOR.rgb * mix(1.3, 0.7, c.b);
	ALPHA = c.a * COLOR.a * smoothstep(0.10, 0.30, -VERTEX.z);
	ROUGHNESS = rough;
	SPECULAR = solid ? 0.3 : 0.7;
}
