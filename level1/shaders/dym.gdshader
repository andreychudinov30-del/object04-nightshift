shader_type spatial;
// Клуб дыма, пыли или пара: 64 кадра объёмного облака. RG — наклон поверхности, B — сколько света доходит сверху, A — плотность.
// Свет огибает клуб, а против лампы дым просвечивает.
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled, specular_disabled;
#include "gi.gdshaderinc"
uniform sampler2D sheet : filter_linear_mipmap, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform float soft = 0.22; // на каком расстоянии от стены дым растворяется, м
uniform float from : hint_range(0.0, 1.0) = 0.0; // с какого кадра начинать
uniform float glow = 0.0; // сам светится (раскалённый газ)
varying vec3 world;
varying float age;
varying vec2 turn;
varying float shade;
void vertex() {
	float size = length(MODEL_MATRIX[0].xyz);
	turn = vec2(cos(INSTANCE_CUSTOM.x), sin(INSTANCE_CUSTOM.x));
	age = clamp(INSTANCE_CUSTOM.y, 0.0, 0.999);
	vec2 p = vec2(VERTEX.x * turn.x - VERTEX.y * turn.y, VERTEX.x * turn.y + VERTEX.y * turn.x) * size;
	world = MODEL_MATRIX[3].xyz;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	VERTEX = vec3(p, 0.0);
	NORMAL = vec3(0.0, 0.0, 1.0);
}
vec4 frame(vec2 uv, float f) {
	return texture(sheet, (clamp(uv, vec2(0.01), vec2(0.99)) + vec2(mod(f, 8.0), floor(f / 8.0))) / 8.0);
}
void fragment() {
	float f = mix(from, 1.0, age) * 62.99;
	vec4 c = mix(frame(UV, floor(f)), frame(UV, floor(f) + 1.0), fract(f));
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, textureLod(depth_tex, SCREEN_UV, 0.0).r, 1.0);
	float gap = VERTEX.z - view.z / view.w;
	ALPHA = clamp(c.a * COLOR.a * smoothstep(0.0, soft, gap) * smoothstep(0.10, 0.32, -VERTEX.z), 0.0, 1.0);
	vec2 n = c.rg * 2.0 - 1.0;
	n = vec2(n.x * turn.x - n.y * turn.y, n.x * turn.y + n.y * turn.x) * 0.9;
	NORMAL = normalize(vec3(n, sqrt(max(1.0 - dot(n, n), 0.08))));
	shade = mix(0.35, 1.0, c.b);
	vec3 way;
	float e = o4_torch_light(world, way);
	ALBEDO = COLOR.rgb / (1.0 + e * 0.16); // у самой лампы дым не выгорает добела
	AO = shade;
	ROUGHNESS = 1.0;
	EMISSION = COLOR.rgb * glow * c.a;
}
void light() {
	float nl = dot(NORMAL, LIGHT) * 0.5 + 0.5;
	float through = pow(clamp(-dot(VIEW, LIGHT), 0.0, 1.0), 4.0); // лампа за клубом
	DIFFUSE_LIGHT += (mix(nl * nl, 0.45, 0.35) * shade + through * 1.5) * ATTENUATION * LIGHT_COLOR / PI;
}
