shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, sss_mode_skin;
// Кожа рук от первого лица. Свет входит внутрь и выходит рядом: граница тени мягкая и красноватая, тонкие края пальцев просвечивают.
// Крупный рельеф — в карте, поры и бороздки — повторяющейся плиткой, поэтому вблизи не мылит. Блеск двойной: кожный жир и влага.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable; // R — затенение, G — шероховатость, B — ладонь
uniform sampler2D detail_tex : hint_default_black, filter_linear_mipmap_anisotropic, repeat_enable; // RG — нормаль, B — высота
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D drops_tex : filter_linear_mipmap, repeat_enable;
uniform float detail_scale = 7.6; // плитка 40 мм, слегка растянута: бороздки видно и на небольшом экране
uniform float pores : hint_range(0.0, 2.0) = 1.2;
uniform float relief : hint_range(0.0, 2.0) = 1.25;
uniform float gloss : hint_range(0.0, 1.0) = 0.40;
uniform float sss_strength : hint_range(0.0, 1.0) = 0.34;
uniform vec3 scatter = vec3(0.26, 0.13, 0.095); // насколько каждый цвет заходит за границу тени
uniform vec3 blood : source_color = vec3(0.78, 0.20, 0.13);
global uniform float o4_rain;
instance uniform float wetness : hint_range(0.0, 1.0) = 0.0;
varying float thin;

void fragment() {
	vec3 a = texture(albedo_tex, UV).rgb;
	vec3 orm = texture(orm_tex, UV).rgb;
	vec3 d = texture(detail_tex, UV * detail_scale).rgb;
	vec4 spots = texture(noise_tex, UV * 3.1);
	vec4 fine_spots = texture(noise_tex, UV * 11.0);
	vec4 drop = texture(drops_tex, UV * 3.4);
	float fine = pores * mix(1.0, 0.72, orm.b);
	float bead = smoothstep(0.5, 0.8, drop.b) * max(o4_rain, wetness) * 0.45;
	vec2 n = (texture(normal_tex, UV).rg * 2.0 - 1.0) * relief + (d.rg * 2.0 - 1.0) * fine;
	n = mix(n, (drop.rg * 2.0 - 1.0) * 1.1, bead * 0.7);
	float low = 1.0 - d.b; // бороздки и поры темнее и матовее
	NORMAL_MAP = vec3(clamp(n, -0.95, 0.95) * 0.5 + 0.5, 1.0);
	a = mix(vec3(dot(a, vec3(0.3, 0.59, 0.11))), a, 0.80) * vec3(0.93, 0.95, 0.97);
	a = mix(a, a * vec3(1.06, 0.86, 0.80), smoothstep(0.42, 0.78, spots.r) * 0.55); // кровь под кожей лежит пятнами
	a = mix(a, a * vec3(0.90, 0.97, 1.04), smoothstep(0.55, 0.85, spots.g) * 0.35); // и холоднее там, где жилы
	a *= 0.94 + 0.12 * fine_spots.b;
	a = mix(a, a * vec3(0.52, 0.44, 0.38), low * low * (0.35 + 0.5 * smoothstep(0.4, 0.8, spots.b)) * fine * 0.6); // грязь в складках
	ALBEDO = a * 0.80;
	float oil = smoothstep(0.35, 0.75, fine_spots.r * 0.5 + spots.a * 0.5);
	ROUGHNESS = clamp(orm.g + low * 0.20 * fine - 0.08 * oil - max(o4_rain, wetness) * 0.09, 0.12, 1.0);
	ROUGHNESS = mix(ROUGHNESS, 0.08, bead);
	SPECULAR = gloss;
	AO = orm.r * (1.0 - low * 0.30 * fine);
	AO_LIGHT_AFFECT = 0.35;
	SSS_STRENGTH = sss_strength;
	thin = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
}

float ggx(float nh, float a) {
	float a2 = a * a;
	float q = nh * nh * (a2 - 1.0) + 1.0;
	return a2 / max(PI * q * q, 1e-4);
}

void light() {
	float nl = dot(NORMAL, LIGHT);
	vec3 soft = clamp((vec3(nl) + scatter) / (vec3(1.0) + scatter), 0.0, 1.0);
	soft = mix(soft, soft * soft, 0.35);
	vec3 through = blood * pow(clamp(dot(VIEW, -normalize(LIGHT + NORMAL * 0.35)), 0.0, 1.0), 3.0) * thin * 0.22; // край пальца против света
	DIFFUSE_LIGHT += (soft + through) * ATTENUATION * LIGHT_COLOR / PI;
	if (nl > 0.0) {
		vec3 h = normalize(LIGHT + VIEW);
		float nh = clamp(dot(NORMAL, h), 0.0, 1.0);
		float vh = clamp(dot(VIEW, h), 0.0, 1.0);
		float nv = clamp(dot(NORMAL, VIEW), 0.05, 1.0);
		float a = ROUGHNESS * ROUGHNESS;
		float lobes = mix(ggx(nh, a), ggx(nh, a * 0.40 + 0.03), 0.16); // широкий матовый блеск и узкий влажный
		float k = a * 0.5;
		float g = 0.25 / ((nl * (1.0 - k) + k) * (nv * (1.0 - k) + k));
		float f = 0.028 + 0.972 * pow(1.0 - vh, 5.0);
		SPECULAR_LIGHT += vec3(lobes * g * f * nl) * ATTENUATION * LIGHT_COLOR * SPECULAR_AMOUNT;
	}
}
