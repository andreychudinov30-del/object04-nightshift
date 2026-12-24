shader_type spatial;
// Снежинки: мягкие, светятся в луче фонаря и чуть-чуть от неба. Под крышей их нет.
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#include "res://level1/shaders/gi.gdshaderinc"
uniform float bright = 1.0;
varying vec3 world;
varying float open_sky;
varying float tone;
void vertex() {
	world = MODEL_MATRIX[3].xyz;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * length(MODEL_MATRIX[0].xyz), INV_VIEW_MATRIX[1] * length(MODEL_MATRIX[1].xyz), INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	vec4 s;
	vec3 l;
	float outside;
	o4_fetch(world, s, l, outside);
	open_sky = outside;
	tone = INSTANCE_CUSTOM.y;
	if (outside < 0.5) {
		VERTEX *= 0.0;
	}
}
void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float a = smoothstep(1.0, 0.15, r);
	vec3 way;
	float e = o4_torch_light(world, way);
	float d = length(world - CAMERA_POSITION_WORLD);
	ALBEDO = (o4_sky * 0.55 + o4_horizon * 0.35 + vec3(1.0, 0.94, 0.84) * e * 0.55) * bright;
	ALPHA = a * smoothstep(0.35, 1.1, d) * smoothstep(17.0, 9.0, d) * 0.85;
}
