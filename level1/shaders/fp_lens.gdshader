shader_type spatial;
render_mode specular_schlick_ggx;
// Стекло фонарика: пыль, царапины, капли; за стеклом — гранёный отражатель и лампа. При включённой лампе видно накал.
global uniform vec4 o4_torch; // w — яркость лампы сейчас
global uniform float o4_rain;
uniform sampler2D detail_tex : hint_default_black, filter_linear_mipmap_anisotropic, repeat_enable; // RG — нормаль царапин, B — сами царапины, A — отпечатки
uniform sampler2D drops_tex : filter_linear_mipmap, repeat_enable; // RG — нормаль капель, B — капли
uniform vec3 warm : source_color = vec3(1.0, 0.90, 0.72);
uniform float radius = 0.019; // радиус стекла, м
varying vec3 place;
varying vec3 out_way;

void vertex() {
	place = VERTEX;
	out_way = NORMAL;
}

void fragment() {
	vec3 side = normalize(cross(abs(out_way.y) < 0.9 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0), out_way));
	vec2 q = vec2(dot(place, side), dot(place, cross(out_way, side)));
	vec4 d = texture(detail_tex, q * 14.0);
	vec4 drop = texture(drops_tex, q * 16.0);
	float bead = smoothstep(0.45, 0.75, drop.b) * o4_rain;
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	float haze = d.a * 0.5 + d.b * 0.8;
	vec2 deep = (vec4(VIEW, 0.0) * VIEW_MATRIX * MODEL_MATRIX).xy; // взгляд в осях модели: отражатель лежит глубже стекла
	float ring = 0.5 + 0.5 * sin(length(q - deep * 0.004) * 5200.0);
	NORMAL_MAP = vec3(clamp(mix((d.rg * 2.0 - 1.0) * 0.5, (drop.rg * 2.0 - 1.0) * 1.2, bead), -0.9, 0.9) * 0.5 + 0.5, 1.0);
	ALBEDO = mix(vec3(0.10, 0.105, 0.11) * (0.5 + 0.5 * ring), vec3(0.30, 0.29, 0.27), haze * 0.35);
	METALLIC = 0.55 * (1.0 - haze);
	ROUGHNESS = mix(0.05 + 0.32 * haze, 0.04, bead);
	SPECULAR = 0.9;
	EMISSION = warm * min(o4_torch.w, 12.0) * mix(0.55, 0.16, edge) * (0.82 + 0.18 * ring) * (1.0 - 0.35 * haze) + vec3(0.03, 0.035, 0.045) * edge;
}
