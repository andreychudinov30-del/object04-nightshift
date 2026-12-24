shader_type spatial;
// Летящий лист: кувыркается, с одной стороны светлее, просвечивает против лампы.
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "gi.gdshaderinc"
uniform sampler2D leaf_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable; // 4 x 4 листа
varying vec3 world;
varying flat vec2 cell;
varying float fade;
void vertex() {
	float size = length(MODEL_MATRIX[0].xyz);
	float rnd = INSTANCE_CUSTOM.x;
	float t = INSTANCE_CUSTOM.y * 9.0;
	vec3 axis = normalize(vec3(sin(rnd * 3.0), 0.6 * cos(rnd * 5.0), cos(rnd * 2.0)));
	float a = rnd * 4.0 + t * (2.2 + 2.5 * fract(rnd * 1.7));
	float s = sin(a);
	float c = cos(a);
	mat3 r = mat3(vec3(c + axis.x * axis.x * (1.0 - c), axis.y * axis.x * (1.0 - c) + axis.z * s, axis.z * axis.x * (1.0 - c) - axis.y * s), vec3(axis.x * axis.y * (1.0 - c) - axis.z * s, c + axis.y * axis.y * (1.0 - c), axis.z * axis.y * (1.0 - c) + axis.x * s), vec3(axis.x * axis.z * (1.0 - c) + axis.y * s, axis.y * axis.z * (1.0 - c) - axis.x * s, c + axis.z * axis.z * (1.0 - c)));
	world = MODEL_MATRIX[3].xyz + r * vec3(VERTEX.xy, 0.10 * (VERTEX.x * VERTEX.x - VERTEX.y * VERTEX.y)) * size;
	VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
	NORMAL = mat3(VIEW_MATRIX) * (r * vec3(0.0, 0.0, 1.0));
	MODELVIEW_MATRIX = mat4(1.0);
	MODELVIEW_NORMAL_MATRIX = mat3(1.0);
	float pick = floor(fract(rnd * 0.731) * 16.0);
	cell = vec2(mod(pick, 4.0), floor(pick / 4.0));
	fade = smoothstep(0.0, 0.06, INSTANCE_CUSTOM.y) * smoothstep(1.0, 0.95, INSTANCE_CUSTOM.y);
}
void fragment() {
	vec4 c = texture(leaf_tex, (clamp(UV, vec2(0.02), vec2(0.98)) + cell) * 0.25);
	ALBEDO = c.rgb * 0.85;
	float dim = o4_dazzle_leaf(world, ALBEDO);
	ALBEDO *= dim;
	ALPHA = c.a * fade;
	ALPHA_SCISSOR_THRESHOLD = 0.4;
	ROUGHNESS = 0.42;
	BACKLIGHT = c.rgb * 0.6;
	IRRADIANCE = vec4(o4_irradiance(world, vec3(0.0, 1.0, 0.0)).rgb / dim, 1.0);
}
