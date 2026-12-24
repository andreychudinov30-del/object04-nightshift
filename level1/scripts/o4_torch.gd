class_name O4Torch
extends Node
## Настройка фонарика: конус, линза, тени, видимый луч в воздухе, пылинки и мерцание.
## Узел лежит в player.tscn. Сам свет создаёт O4Hands и отдаёт сюда через setup().

@export_group("Свет")
@export var energy := 15.0 ## яркость
@export_range(5.0, 60.0) var angle := 29.0 ## половина угла конуса, градусы
@export var edge_softness := 0.9 ## затухание к краю конуса (основной рисунок даёт линза)
@export var reach := 44.0 ## дальность, м
@export var falloff := 0.75 ## затухание с расстоянием: чем меньше, тем ровнее близкое и далёкое; при 0.85 трава у ног выгорала
@export var glare := 5.0 ## с какой освещённости лампа слабеет вблизи; остальное сжимает o4_dazzle в шейдерах
@export var color := Color(1.0, 0.955, 0.87)
@export var lens: Texture2D ## рисунок линзы: горячий центр, кольца отражателя, пыль и царапины
@export_range(0.0, 0.5) var spill_share := 0.10 ## слабая широкая засветка вокруг пятна
@export_range(0.0, 0.5) var bounce_share := 0.12 ## сколько света отскакивает от освещённой стены обратно в комнату
@export_range(0.01, 1.0) var close_share := 0.24 ## меньше этой доли яркость не падает, даже вплотную к стене
@export_range(0.0, 1.0) var glint := 0.30 ## сияние стекла вокруг головы фонаря
@export var face_light := 1.5 ## освещённость чудовищ и людей: у них свой свет, чтобы бледная кожа не выгорала
@export_group("Тени")
@export var shadow_softness := 0.028 ## размер лампы, м: чем больше, тем мягче дальние тени
@export var shadow_blur := 0.55
@export_group("Луч в воздухе")
@export_range(0.0, 3.0) var beam_outside := 0.0125 ## плотность луча на улице, в тумане
@export_range(0.0, 3.0) var beam_inside := 0.0065 ## плотность луча в помещении
@export var beam_length := 14.0
@export_range(0.0, 1.0) var beam_dust := 0.72 ## неровность луча: пыль и морось
@export_range(0.0, 8.0) var beam_core := 2.6 ## плотный стержень луча от стекла вперёд, вдоль корпуса фонаря
@export_range(3, 16) var beam_steps := 12 ## шагов на пиксель: 12 для ПК, 5 для телефона
@export var motes := 260 ## пылинок вокруг игрока
@export_group("Объёмный туман")
@export var fog_energy := 0.16 ## доля настоящего объёмного света (только ПК)

const BEAST_LAYER := 1 << 18 ## слой персонажей: основной луч их не освещает, для них есть face

var light: SpotLight3D
var spill: SpotLight3D
var bounce: OmniLight3D ## свет, отскочивший от того, на что светит луч: углы комнат не проваливаются в чёрное
var _hit := Vector3.ZERO
var _hit_far := INF
var face: SpotLight3D ## тот же луч, но только для персонажей и с подобранной яркостью
var face_at := INF ## расстояние до ближайшего персонажа в луче, м; задаёт игрок
var face_to := Vector3.ZERO ## где его голова: вблизи луч сам находит лицо
var grab := false ## чудовище схватило игрока: свет идёт снизу прямо в лицо
var _adapt := 1.0 ## глаз привыкает к близкой освещённой стене
var _probe := 0
var _shine := PackedFloat32Array([0.0, 0.0, 0.0, 0.0, 0.0]) ## насколько ярко освещено то, во что упёрся каждый луч
var flicker := 0.0 ## 0 — горит ровно, 1 — почти умер
var _beam: MeshInstance3D
var _air: ShaderMaterial
var _dust: GPUParticles3D
var _glow: StandardMaterial3D
var _dust_look: ShaderMaterial
var _time := 0.0
var _dip := 0.0
var _next := 0.0
var _level: Node

func setup(where: Node3D) -> SpotLight3D:
	light = SpotLight3D.new()
	light.name = "Beam"
	light.light_color = color
	light.light_energy = energy
	light.spot_range = reach
	light.spot_angle = angle
	light.spot_angle_attenuation = edge_softness
	light.spot_attenuation = falloff
	light.light_projector = lens
	light.light_volumetric_fog_energy = fog_energy
	light.light_size = shadow_softness
	light.shadow_enabled = true
	light.shadow_bias = 0.025
	light.shadow_normal_bias = 0.9
	light.shadow_blur = shadow_blur
	where.add_child(light)
	spill = SpotLight3D.new() # слабая широкая засветка от стекла
	spill.light_color = color
	spill.light_energy = energy * spill_share
	spill.light_specular = 0.3
	spill.light_volumetric_fog_energy = 0.0
	spill.spot_range = 8.0
	spill.spot_angle = 66.0
	spill.spot_angle_attenuation = 0.6
	spill.spot_attenuation = 0.8
	light.add_child(spill)
	bounce = OmniLight3D.new()
	bounce.top_level = true
	bounce.light_color = color.lerp(Color(1.0, 0.90, 0.78), 0.5)
	bounce.light_energy = 0.0
	bounce.light_specular = 0.0
	bounce.light_volumetric_fog_energy = 0.0
	bounce.omni_attenuation = 1.1
	bounce.light_cull_mask = 0xFFFFF & ~BEAST_LAYER & ~(1 << 19) # руки подсвечивает свой отсвет
	light.add_child(bounce)
	light.light_cull_mask = 0xFFFFF & ~BEAST_LAYER
	spill.light_cull_mask = 0xFFFFF & ~BEAST_LAYER
	face = light.duplicate(0) as SpotLight3D
	for child in face.get_children():
		child.free()
	face.name = "Face"
	face.transform = Transform3D.IDENTITY
	face.light_cull_mask = BEAST_LAYER
	face.shadow_caster_mask = BEAST_LAYER # карта теней только из самого персонажа, поэтому почти бесплатно
	face.light_volumetric_fog_energy = 0.0
	face.spot_attenuation = 0.35 # почти ровный: рука у самой лампы не выгорает
	face.light_energy = 0.0
	face.visible = false
	light.add_child(face)
	_beam = O4Beam.make(tan(deg_to_rad(angle * 0.94)), beam_length, color, {"dust": beam_dust, "steps": beam_steps, "core": beam_core, "start": 0.03, "bright": 0.028, "fading": 0.36, "soft_limit": 1.9})
	_beam.position.z = 0.04 # вершина конуса за стеклом: луч выходит из него всей шириной
	_air = _beam.material_override
	_air.render_priority = 8
	light.add_child(_beam)
	_make_dust()
	_make_glint()
	_level = get_tree().get_first_node_in_group("level")
	return light

## Переводит персонажа в свой слой света. Вызывается при появлении каждого чудовища или человека.
static func claim(actor: Node) -> void:
	for mesh: MeshInstance3D in actor.find_children("*", "MeshInstance3D", true, false):
		mesh.layers = BEAST_LAYER

## Где у персонажа голова. Если костей нет, берётся рост человека.
static func head_of(actor: Node3D) -> Vector3:
	if not actor.has_meta("skull"):
		var bones := actor.find_child("Skeleton3D", true, false) as Skeleton3D
		actor.set_meta("skull", [bones, bones.find_bone("Head") if bones else -1])
	var skull: Array = actor.get_meta("skull")
	if skull[1] < 0:
		return actor.global_position + Vector3.UP * 1.6
	return (skull[0] as Skeleton3D).global_transform * ((skull[0] as Skeleton3D).get_bone_global_pose(skull[1]) * Vector3(0, 0.08, 0))

## Блик стекла: сзади линзы не видно, но её сияние выглядывает из-за кромки корпуса.
func _make_glint() -> void:
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.32, 0.55, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1), Color(0.42, 0.40, 0.37), Color(0.10, 0.09, 0.08), Color(0, 0, 0)])
	var disc := GradientTexture2D.new()
	disc.gradient = fade
	disc.fill = GradientTexture2D.FILL_RADIAL
	disc.fill_from = Vector2(0.5, 0.5)
	disc.fill_to = Vector2(0.5, 0.0)
	_glow = StandardMaterial3D.new()
	_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_glow.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_glow.disable_fog = true
	_glow.albedo_texture = disc
	_glow.albedo_color = Color.BLACK
	var quad := QuadMesh.new()
	quad.size = Vector2(0.15, 0.15)
	quad.material = _glow
	var spot := MeshInstance3D.new()
	spot.name = "Glint"
	spot.mesh = quad
	spot.position = Vector3(0, 0, 0.012)
	spot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	light.add_child(spot)

func _make_dust() -> void:
	if motes <= 0:
		return
	_dust = GPUParticles3D.new()
	_dust.name = "Dust"
	_dust.amount = motes
	_dust.lifetime = 7.0
	_dust.preprocess = 7.0
	_dust.top_level = true
	_dust.visibility_aabb = AABB(Vector3(-5, -3, -5), Vector3(10, 6, 10))
	var move := ParticleProcessMaterial.new()
	move.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	move.emission_box_extents = Vector3(3.6, 1.7, 3.6)
	move.gravity = Vector3(0, -0.012, 0)
	move.direction = Vector3(1, 0.1, 0.3)
	move.spread = 180.0
	move.initial_velocity_min = 0.01
	move.initial_velocity_max = 0.07
	move.turbulence_enabled = true
	move.turbulence_noise_strength = 0.12
	move.turbulence_noise_scale = 1.4
	move.scale_min = 0.0035
	move.scale_max = 0.010
	_dust.process_material = move
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	_dust_look = ShaderMaterial.new()
	_dust_look.shader = load("res://level1/shaders/motes.gdshader")
	_dust_look.set_shader_parameter("tan_angle", tan(deg_to_rad(angle)))
	quad.material = _dust_look
	_dust.draw_pass_1 = quad
	_dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	light.add_child(_dust)

## Пять лучей по очереди меряют, насколько ярко освещено то, на что светит фонарь: важны и расстояние, и наклон.
## Стена прямо перед лампой — свет мягче; земля, по которой луч скользит, остаётся как была.
func _look_ahead(delta: float) -> float:
	_probe = (_probe + 1) % 5
	var turn := Vector3(0, 0, -1)
	if _probe > 0:
		var side := TAU * 0.25 * _probe
		turn = Vector3(cos(side) * 0.17, sin(side) * 0.17, -1).normalized()
	var from := light.global_position
	var way := light.global_basis * turn
	var ray := PhysicsRayQueryParameters3D.create(from, from + way * 24.0, 1)
	var hit := light.get_world_3d().direct_space_state.intersect_ray(ray)
	if _probe == 0:
		_hit_far = from.distance_to(hit.position) if hit else INF
		_hit = from + way * minf(_hit_far, lerpf(9.0, 3.4, _level.shelter if _level else 1.0)) # в длинном коридоре свет отражают ближние стены
		if hit:
			_hit += hit.normal * clampf(_hit_far * 0.25, 0.25, 0.9)
	_shine[_probe] = pow(maxf(from.distance_to(hit.position), 0.3), -falloff) * maxf(-way.dot(hit.normal), 0.0) * (1.0 if _probe == 0 else 0.85) if hit else 0.0
	var most := 0.0
	for i in 5:
		most = maxf(most, _shine[i])
	var goal := clampf(glare / maxf(energy * most, 0.001), close_share, 1.0)
	_adapt = lerpf(_adapt, goal, 1.0 - exp(-(7.0 if goal < _adapt else 2.5) * delta)) # на близкую стену глаз реагирует сразу, обратно привыкает медленно
	return _adapt

func _process(delta: float) -> void:
	if light == null:
		return
	_time += delta
	var shelter: float = _level.shelter if _level else 1.0
	var alive := 1.0
	if flicker > 0.01: # рядом чудовище: лампа дрожит и проваливается
		if _time > _next:
			_dip = randf_range(0.03, 0.05 + 0.16 * flicker)
			_next = _time + _dip + randf_range(0.04, 1.5 - 1.25 * flicker)
		_dip = maxf(_dip - delta, 0.0)
		alive = (randf_range(0.02, 0.35) if _dip > 0.0 else 1.0 - 0.25 * flicker * absf(sin(_time * 23.0)))
	var gain := _look_ahead(delta)
	# на лице держим постоянную освещённость: вплотную лампа слабее, вдали светит в полную силу
	face.visible = face_at < reach
	if face.visible:
		var want := minf(46.0, face_light * lerpf(0.65, 1.0, smoothstep(1.0, 3.0, face_at)) * pow(maxf(face_at, 0.7), 0.35) * (1.0 + maxf(face_at - 7.0, 0.0) * 0.12))
		face.light_energy = lerpf(face.light_energy, want, 1.0 - exp(-14.0 * delta)) if face.light_energy > 0.0 else want
		face.light_color = color * maxf(alive, 0.55 if face_at < 1.4 else 0.0) # вплотную лампа не гаснет совсем: лицо должно быть видно
		var to := face_to - light.global_position
		var ahead := -light.global_basis.z
		var turn := smoothstep(4.5, 1.3, face_at)
		if grab:
			var eye := get_viewport().get_camera_3d().global_transform
			face.global_position = eye * Vector3(-0.13, -0.26, 0.0)
			face.look_at(face_to, eye.basis.y)
			face.light_energy = 1.9
		elif turn > 0.0 and to.length() > 0.1 and ahead.dot(to.normalized()) > 0.2:
			var way := ahead.slerp(to.normalized(), turn).normalized()
			face.global_basis = Basis.looking_at(way, light.global_basis.y if absf(way.dot(light.global_basis.y)) < 0.98 else light.global_basis.x)
		else:
			face.basis = Basis.IDENTITY
	else:
		face.light_energy = 0.0
	light.light_energy = energy * gain
	_throw_bounce(delta, alive * gain, shelter)
	light.light_specular = 0.5 * lerpf(0.3, 1.0, gain) # вблизи зеркальный блик слепит сильнее самого света
	light.light_color = color * alive
	spill.light_color = color * alive
	spill.light_energy = energy * spill_share * lerpf(gain, 1.0, 0.2)
	var thick := lerpf(beam_outside, beam_inside, shelter) * alive * lerpf(gain, 1.0, 0.5)
	_air.set_shader_parameter("strength", thick * 3.6)
	_glow.albedo_color = color * glint * alive
	_tell_shaders(light.light_energy * alive if light.is_visible_in_tree() else 0.0)
	if _dust:
		_dust.global_transform = Transform3D(Basis.IDENTITY, light.global_position - light.global_basis.z * 2.2)
		_dust.emitting = light.is_visible_in_tree()
		_dust_look.set_shader_parameter("to_torch", light.global_transform.affine_inverse())
		_dust_look.set_shader_parameter("strength", alive * lerpf(1.25, 1.35, shelter))

## Пятно фонаря само становится слабой лампой: свет отражается от стены и пола в комнату.
func _throw_bounce(delta: float, power: float, shelter: float) -> void:
	bounce.global_position = bounce.global_position.lerp(_hit, 1.0 - exp(-12.0 * delta)) if bounce.global_position.distance_to(_hit) < 12.0 else _hit
	var far := clampf(_hit_far, 0.4, 9.0)
	var want := bounce_share * energy * power * smoothstep(0.2, 3.0, far) * lerpf(0.4 * smoothstep(26.0, 9.0, _hit_far), 1.0, shelter)
	bounce.light_energy = lerpf(bounce.light_energy, want, 1.0 - exp(-10.0 * delta))
	bounce.omni_range = 3.5 + far * 0.75
	bounce.visible = bounce.light_energy > 0.004 and light.is_visible_in_tree()

## Шейдеры карты знают, где лампа и как она светит: каждая поверхность сама сжимает яркость (o4_dazzle в gi.gdshaderinc).
func _tell_shaders(power: float) -> void:
	var at := light.global_position
	RenderingServer.global_shader_parameter_set(&"o4_torch", Vector4(at.x, at.y, at.z, power))
	RenderingServer.global_shader_parameter_set(&"o4_torch_way", -light.global_basis.z)

func _exit_tree() -> void:
	RenderingServer.global_shader_parameter_set(&"o4_torch", Vector4.ZERO)
