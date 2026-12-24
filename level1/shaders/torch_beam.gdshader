shader_type spatial;
// Луч света в сыром воздухе. Вместо объёмного света считается пересечение взгляда с конусом: несколько шагов, без теней.
// Где стоит стена или дерево, луч обрывается по глубине кадра. Годится для фонарика, столбов, фар и прожекторов.
render_mode unshaded, blend_add, cull_front, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 color : source_color = vec3(1.0, 0.94, 0.84);
uniform float strength = 1.0; // общая яркость: на улице в тумане больше, в комнате меньше
uniform float tan_angle = 0.55; // тангенс половины угла конуса
uniform float reach = 11.0; // длина видимого луча, м
uniform float dust : hint_range(0.0, 1.0) = 0.65; // неровность: пыль и морось
uniform float soft_limit = 2.6; // чем больше, тем ровнее луч в центре
uniform int steps : hint_range(3, 16) = 9;
uniform float core = 0.0; // плотный стержень в середине луча
uniform float core_width = 34.0; // чем больше, тем он тоньше
uniform float start = 0.9; // на каком расстоянии от лампы луч набирает силу, м
uniform float fading = 0.16; // как быстро он слабеет с расстоянием
uniform float bright = 0.8; // сила у самой лампы: меньше — ярче
uniform float drift = 1.0; // как быстро плывёт пыль
uniform float near_fade = 0.0; // вблизи луч прозрачнее, чтобы под столбом не стояла стена света, м
uniform float far_fade = 0.0; // с какого расстояния от глаза луч тает, м; 0 — не тает
varying flat vec3 eye;
varying vec3 spot;

void vertex() {
	eye = (inverse(MODELVIEW_MATRIX) * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	spot = VERTEX;
}

void fragment() {
	vec3 d = spot - eye;
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, textureLod(depth_tex, SCREEN_UV, 0.0).r, 1.0);
	float t1 = min(1.0, (view.z / view.w) / VERTEX.z);
	float k = tan_angle * tan_angle;
	float a = dot(d.xy, d.xy) - k * d.z * d.z;
	float b = dot(eye.xy, d.xy) - k * eye.z * d.z;
	float c = dot(eye.xy, eye.xy) - k * eye.z * eye.z;
	float t0 = 0.0;
	if (c > 0.0 || eye.z > 0.0) { // глаз снаружи конуса: ищем, где взгляд в него входит
		float q = b * b - a * c;
		if (q < 0.0) {
			discard;
		}
		q = sqrt(q);
		float ta = (-b - q) / a;
		float tb = (-b + q) / a;
		t0 = 2.0;
		if (ta > 0.0 && eye.z + d.z * ta < 0.0) {
			t0 = ta;
		}
		if (tb > 0.0 && eye.z + d.z * tb < 0.0) {
			t0 = min(t0, tb);
		}
	}
	if (t0 >= t1) {
		discard;
	}
	// шаги одинаковы для всех точек экрана и гуще вблизи: случайный сдвиг шагов давал рябь поверх стен
	float sum = 0.0;
	float move = TIME * drift;
	for (int i = 0; i < steps; i++) {
		float s = (float(i) + 0.5) / float(steps);
		float w_step = 2.0 * s / float(steps);
		vec3 p = eye + d * (t0 + (t1 - t0) * s * s);
		float h = -p.z;
		float r = length(p.xy) / max(tan_angle * h, 0.001);
		float body = smoothstep(1.0, 0.15, r);
		float glow = (0.45 * body + 0.55 * exp(-r * r * 6.0) + core * exp(-r * r * core_width)) * smoothstep(0.0, start, h) * smoothstep(reach, reach * 0.3, h) / (bright + h * h * fading);
		vec3 w = (MODEL_MATRIX * vec4(p, 1.0)).xyz;
		float n = texture(noise_tex, w.xz * 0.27 + vec2(w.y * 0.19 + move * 0.013, -move * 0.009)).r * texture(noise_tex, w.xy * 0.71 + vec2(move * 0.021, w.z * 0.53)).g;
		sum += glow * mix(1.0, n * n * 6.5, dust) * w_step;
	}
	float light = sum * (t1 - t0) * length(d) * strength;
	if (far_fade > 0.0) {
		light *= smoothstep(far_fade * 1.35, far_fade, length(eye)) * mix(0.42, 1.0, smoothstep(near_fade, near_fade * 3.2, length(eye)));
	}
	ALBEDO = color * (light / (1.0 + light * soft_limit)); // яркий центр сжимается, чтобы луч не закрывал то, что освещает
}
