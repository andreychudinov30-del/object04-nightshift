class_name O4Lamp
extends Light3D
## Светильник карты: мерцание, живой огонь и включение вместе с генератором (группа "powered").

@export_range(0.0, 1.0) var flicker := 0.0 ## 0 — ровный свет, 1 — почти сломанная лампа
@export var flame := false ## огонь: дрожит мягко, без провалов
@export var powered := false ## горит только при запущенном генераторе
@export var halo := 0.0 ## радиус ореола в туманном воздухе, м (0 — без ореола)
@export var halo_strength := 1.0
@export var beam := 0.0 ## сила видимого конуса света в тумане (0 — без конуса)
@export var beam_length := 7.5 ## его длина, м
@export_range(5.0, 70.0) var beam_angle := 40.0 ## половина угла конуса, градусы
@export var mirror := Vector4.ZERO ## откуда лампу видно в лужах: x0, z0, x1, z1 (0 — не отражается)
@export var motes := 0 ## пылинок и капель мороси в свете лампы; видны только вблизи
static var instant := false ## без задержки включения (для снимков)
var base := 1.0
var _on := true
var _time := 0.0
var _dip := 0.0
var _next := 0.0
var _halo: MeshInstance3D
var _glow: ShaderMaterial
var dust: GPUParticles3D
var cone: MeshInstance3D

func _ready() -> void:
	base = light_energy
	if halo > 0.0:
		_make_halo()
	if motes > 0:
		_make_motes()
	if beam > 0.0:
		cone = O4Beam.make(tan(deg_to_rad(beam_angle)), beam_length, light_color, {"dust": 0.40, "steps": 9, "core": 0.9, "core_width": 7.0, "start": 0.3, "bright": 0.35, "fading": 0.10, "soft_limit": 2.2, "drift": 4.0, "far_fade": 70.0, "near_fade": 5.0})
		add_child(cone)
	_time = randf() * 40.0
	_next = randf_range(0.5, 4.0)
	if powered:
		_on = false
		visible = false
	set_process(flicker > 0.0 or flame or halo > 0.0 or beam > 0.0)

## Лист со свечением вокруг лампы: дешёвый ореол, который виден и там, где нет объёмного тумана.
func _make_halo() -> void:
	_glow = ShaderMaterial.new()
	_glow.shader = load("res://level1/shaders/halo.gdshader")
	_glow.set_shader_parameter("color", light_color)
	_glow.set_shader_parameter("size", halo)
	_glow.set_shader_parameter("facing", 1.0 if is_class("SpotLight3D") and get("spot_angle") < 40.0 else 0.0)
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	_halo = MeshInstance3D.new()
	_halo.mesh = quad
	_halo.material_override = _glow
	_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_halo.extra_cull_margin = halo * 2.0
	add_child(_halo)

## Пылинки под фонарём. Дальше 18 метров их нет совсем, поэтому они почти бесплатны.
func _make_motes() -> void:
	var spot := self as Light3D as SpotLight3D
	var look := ShaderMaterial.new()
	look.shader = load("res://level1/shaders/lamp_motes.gdshader")
	look.set_shader_parameter("color", light_color)
	look.set_shader_parameter("to_lamp", global_transform.affine_inverse())
	look.set_shader_parameter("tan_angle", tan(deg_to_rad(minf(spot.spot_angle, 72.0))) if spot else 0.0)
	var move := ParticleProcessMaterial.new()
	move.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	move.emission_box_extents = Vector3(2.6, 2.4, 2.6) if spot else Vector3(2.0, 1.4, 2.0)
	move.gravity = Vector3(0, -0.02, 0)
	move.direction = Vector3(0.6, -1, 0.2)
	move.spread = 60.0
	move.initial_velocity_min = 0.03
	move.initial_velocity_max = 0.16
	move.turbulence_enabled = true
	move.turbulence_noise_strength = 0.2
	move.turbulence_noise_scale = 1.8
	move.scale_min = 0.006
	move.scale_max = 0.016
	var quad := QuadMesh.new()
	quad.material = look
	dust = GPUParticles3D.new()
	dust.amount = motes
	dust.lifetime = 8.0
	dust.preprocess = 8.0
	dust.process_material = move
	dust.draw_pass_1 = quad
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dust.visibility_aabb = AABB(Vector3(-4, -4, -4), Vector3(8, 8, 8))
	dust.visibility_range_end = 18.0
	dust.top_level = true
	add_child(dust)
	dust.global_transform = Transform3D(Basis.IDENTITY, global_position + (-global_basis.z * 3.4 if spot else Vector3.DOWN * 0.8))

func set_power(on: bool) -> void:
	if not powered or on == _on:
		return
	_on = on
	if not on:
		visible = false
		return
	visible = true
	if instant:
		return
	# Лампа прогревается: щелчок, провал и ровный свет.
	light_energy = 0.0
	var tween := create_tween()
	tween.tween_interval(randf_range(0.2, 2.4))
	tween.tween_property(self, "light_energy", base * 0.7, 0.05)
	tween.tween_property(self, "light_energy", base * 0.08, 0.09)
	tween.tween_interval(randf_range(0.05, 0.4))
	tween.tween_property(self, "light_energy", base, 0.12)

func _process(delta: float) -> void:
	if not _on or not visible:
		return
	if _glow:
		_glow.set_shader_parameter("strength", halo_strength * light_energy / maxf(base, 0.001))
	if cone:
		(cone.material_override as ShaderMaterial).set_shader_parameter("strength", beam * light_energy / maxf(base, 0.001))
	if flicker <= 0.0 and not flame:
		return
	_time += delta
	if flame:
		light_energy = base * (1.0 + 0.10 * sin(_time * 7.3) * sin(_time * 3.1) + 0.05 * sin(_time * 17.0))
		return
	if _time > _next:
		_dip = randf_range(0.04, 0.05 + 0.35 * flicker)
		_next = _time + _dip + (randf_range(0.03, 0.18) if randf() < 0.6 else randf_range(0.6, 9.0 - 7.0 * flicker))
	_dip = maxf(_dip - delta, 0.0)
	light_energy = base * (randf_range(0.05, 0.4) if _dip > 0.0 else 1.0)
