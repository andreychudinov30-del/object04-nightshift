shader_type spatial;
// Листья: просвечивают, намокают, на ветке дрожат. Куст (bend) качается от ветра вместе с ветками.
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "gi.gdshaderinc"
uniform sampler2D leaf_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float flutter = 0.0;
uniform float bend = 0.0;
uniform float gain = 0.8;
uniform float glow_through = 0.9;
varying vec3 world;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float ph = dot(w, vec3(1.3, 2.1, 1.7));
	float gust = o4_gust(w.xz);
	vec3 local = VERTEX;
	VERTEX += NORMAL * flutter * 0.02 * sin(TIME * (4.0 + gust * 3.0) + ph) * (0.35 + 0.65 * gust);
	if (bend > 0.0) {
		VERTEX += (inverse(MODEL_MATRIX) * vec4(o4_bend(local, MODEL_MATRIX[3].xz) * bend + o4_trample(w, 0.45), 0.0)).xyz;
	}
	world = w;
}
void fragment() {
	vec4 mask = clamp(COLOR, 0.0, 1.0); // на треугольниках мельче пикселя MSAA уводит цвет вершин за пределы 0..1
	vec4 c = texture(leaf_tex, UV);
	ALBEDO = c.rgb * mask.rgb * gain * mix(1.0, 0.72, o4_wet);
	float dim = o4_dazzle_leaf(world, ALBEDO);
	ALBEDO *= dim;
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	ALPHA_ANTIALIASING_EDGE = 0.3;
	ROUGHNESS = mix(0.7, 0.24, o4_wet * mask.a);
	BACKLIGHT = c.rgb / max(max(c.r, max(c.g, c.b)), 0.05) * 0.55; // против света лист горит своим цветом
	vec3 n = normalize(mat3(INV_VIEW_MATRIX) * NORMAL);
	vec4 through = o4_irradiance(world, vec3(0.0, 1.0, 0.0)); // свет неба проходит сквозь лист
	IRRADIANCE = vec4((o4_irradiance(world, n).rgb * 0.7 + through.rgb * glow_through) / dim, 1.0);
}
