shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Фонарик и пистолет вблизи: вытертые до металла края, тонкие царапины, жирные отпечатки пальцев и капли мороси.
// Металл живёт отражениями, поэтому он видит ночную улицу (панорама), свет этого места, пятно фонаря впереди и тёмную фигуру игрока.
#include "gi.gdshaderinc"
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable; // R — затенение, G — шероховатость, B — голый металл
uniform sampler2D detail_tex : hint_default_black, filter_linear_mipmap_anisotropic, repeat_enable; // RG — нормаль царапин, B — свежие царапины, A — отпечатки
uniform sampler2D drops_tex : filter_linear_mipmap, repeat_enable; // RG — нормаль капель, B — сами капли
uniform sampler2D env_tex : hint_default_black, filter_linear_mipmap, repeat_enable; // панорама, хранится корень яркости
uniform float mirror : hint_range(0.0, 4.0) = 1.0;
uniform float relief : hint_range(0.0, 2.0) = 1.25;
uniform float detail_scale = 3.0;
uniform float scratches : hint_range(0.0, 2.0) = 1.0;
uniform float grease : hint_range(0.0, 1.0) = 0.7;
uniform float drops_scale = 3.6;
uniform float drops : hint_range(0.0, 1.0) = 1.0; // сколько воды на металле под дождём
uniform float gain = 1.0;
global uniform float o4_rain; // 1 — игрок под дождём, 0 — под крышей и уже обсох
instance uniform float wetness : hint_range(0.0, 1.0) = 0.0;
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec3 night(vec3 r, float rough) {
	vec2 uv = vec2(atan(r.x, -r.z) * 0.1591549 + 0.5, acos(clamp(r.y, -1.0, 1.0)) * 0.3183099);
	vec3 c = textureLod(env_tex, uv, 0.6 + rough * 6.4).rgb;
	return c * c * 8.0;
}

void fragment() {
	o4_basis(VIEW, NORMAL, TANGENT, BINORMAL);
	vec3 orm = texture(orm_tex, UV).rgb;
	vec4 d = texture(detail_tex, UV * detail_scale);
	vec4 drop = texture(drops_tex, UV * drops_scale);
	float worn = d.b * scratches;
	float bead = smoothstep(0.50, 0.80, drop.b) * drops * o4_rain;
	vec2 n = (texture(normal_tex, UV).rg * 2.0 - 1.0) * relief + (d.rg * 2.0 - 1.0) * scratches * 0.8;
	n = clamp(mix(n, (drop.rg * 2.0 - 1.0) * 1.3, bead), -0.95, 0.95);
	vec3 a = texture(albedo_tex, UV).rgb * gain;
	float metal = max(orm.b, worn * 0.85);
	a = mix(a, vec3(0.42, 0.41, 0.39), worn * 0.7 * (1.0 - orm.b));
	float rough = mix(orm.g, 0.26, worn * 0.7);
	rough = mix(rough, mix(rough, 0.24, 0.55), d.a * grease * (1.0 - bead)); // жир от пальцев блестит на матовой краске
	rough = clamp(mix(rough * (1.0 - 0.22 * max(o4_rain, wetness)), 0.05, bead), 0.05, 1.0);
	NORMAL_MAP = vec3(n * 0.5 + 0.5, 1.0);
	ALBEDO = mix(a, a * 0.8, bead);
	ROUGHNESS = rough;
	METALLIC = metal * (1.0 - 0.6 * bead);
	SPECULAR = mix(0.5, 0.75, bead);
	AO = orm.r;
	AO_LIGHT_AFFECT = 0.45;
	vec3 nv = normalize(TANGENT * n.x + BINORMAL * n.y + NORMAL * sqrt(max(1.0 - dot(n, n), 0.05)));
	vec3 r = normalize(mat3(INV_VIEW_MATRIX) * reflect(-VIEW, nv));
	vec4 s;
	vec3 l;
	float outside;
	o4_fetch(world, s, l, outside);
	vec3 here = o4_ambient(s, l, r) + vec3(0.010, 0.011, 0.013);
	float ahead = max(dot(r, o4_torch_way), 0.0);
	vec3 spot = vec3(1.0, 0.93, 0.82) * o4_torch.w * (0.010 * ahead * ahead + 0.030 * pow(ahead, 9.0));
	float me = smoothstep(-0.15, 0.9, dot(r, mat3(INV_VIEW_MATRIX) * vec3(0.0, -0.35, 0.937))); // в металле видно самого игрока: тёмный силуэт
	RADIANCE = vec4((here * night(r, rough) * 1.5 + spot) * mirror * (1.0 - 0.8 * me) * mix(0.35, 1.0, orm.r), 1.0);
}
