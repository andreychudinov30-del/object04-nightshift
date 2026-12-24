class_name O4Level
extends Node3D
## Первая глава: следит, под крышей ли игрок, и меняет туман, свет на руках и звук дождя.
## Включение генератора приходит сюда через группу "powered".

signal power_changed(on: bool)

@export_file("*.tres") var earth := "res://level1/materials/ground.tres" ## материал земли с лужами
@export var indoor: PackedFloat32Array ## коробки помещений: x0 y0 z0 x1 y1 z1
@export var sky_light := Color(0.2, 0.26, 0.36) ## свет неба сверху
@export var horizon_light := Color(0.12, 0.14, 0.17) ## свет от горизонта и земли
@export_range(0.0, 1.0) var bounce := 0.7 ## слабый отсвет неба на самых тёмных стенах домов
@export_range(0.0, 1.0) var wet := 1.0
@export_range(0.0, 1.0) var snow := 0.0 ## зима: снег на крышах, перилах, лавках и статуях
@export_group("Туман")
@export var fog_outside := 0.018 ## объёмный туман на улице
@export var fog_inside := 0.006 ## в помещении
@export var fog_industrial := 0.034 ## у промзоны, за аркой
@export var haze_outside := 0.0105 ## экспоненциальный туман: дымка вдали
@export var haze_inside := 0.002
@export var haze_industrial := 0.017
@export var industrial_from := -112.0 ## откуда туман начинает густеть (z)
@export var industrial_to := -178.0 ## где он в полной силе
@export var air := 0.05 ## клочья тумана, которые ползут вокруг игрока
@export_group("Луна")
@export var moon := 0.44 ## холодный свет сбоку: у домов и деревьев появляются светлая и тёмная стороны
@export var moon_color := Color(0.76, 0.87, 1.0)
@export var moon_way := Vector3(0.62, -0.60, -0.42) ## куда светит
@export var moon_fog := 2.2 ## насколько видны её лучи в тумане
@export_group("")
@export var ambient_outside := 0.9
@export var ambient_inside := 0.12
@onready var env: Environment = $Environment.environment
var powered := false
var shelter := 0.0 ## 0 — улица, 1 — помещение
var thunder := 0.0 ## вспышка молнии, 0..1
var _power := 0.0
var _sky := 0.42
var exposure := 1.5 ## яркость сцены до настроек игрока
var _lowpass: AudioEffectLowPassFilter
var _outside_bus := -1
var _soaked := 1.0 ## сколько мороси на руках и оружии
var _mirrors: Array[O4Lamp] = [] ## лампы, которые отражаются в мокрой земле
var _earth: ShaderMaterial
var luna: DirectionalLight3D
var _mist: FogVolume

func _ready() -> void:
	_sky = env.background_energy_multiplier
	exposure = env.tonemap_exposure
	_light_sky(0.0)
	_make_night()
	O4Quality.apply(self)
	_publish("o4_wet", wet)
	_publish("o4_snow", snow)
	_publish("o4_bounce", bounce)
	_publish("o4_power", 0.0)
	_mirror_lamps()
	_outside_bus = AudioServer.get_bus_index(&"Outside")
	if _outside_bus >= 0 and AudioServer.get_bus_effect_count(_outside_bus) > 0:
		_lowpass = AudioServer.get_bus_effect(_outside_bus, 0) as AudioEffectLowPassFilter
	var player := get_tree().get_first_node_in_group("player") as O4Player
	var hud := get_node_or_null("Hud") as O4Hud
	if player and hud:
		hud.follow(player)

## Луна за тучами и живой туман. Тени от неё падают на землю, в окна и в сам туман.
func _make_night() -> void:
	luna = DirectionalLight3D.new()
	luna.name = "Luna"
	luna.light_color = moon_color
	luna.light_energy = moon
	luna.shadow_blur = 1.6 # мягкий край даёт сам фильтр: поиск полутени стоил 3-4 мс
	luna.light_specular = 0.6
	luna.light_volumetric_fog_energy = moon_fog
	luna.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	luna.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	luna.directional_shadow_max_distance = 75.0
	luna.directional_shadow_split_1 = 0.07
	luna.directional_shadow_split_2 = 0.20
	luna.directional_shadow_split_3 = 0.48
	luna.directional_shadow_blend_splits = true
	luna.directional_shadow_fade_start = 0.85
	luna.shadow_bias = 0.04
	luna.shadow_normal_bias = 1.4
	luna.shadow_caster_mask = 0xFFFFF & ~(O4Quality.GRASS_LAYER | O4Quality.FIR_LAYER | O4Hands.OWN_LAYER)
	for firs: Node in find_children("el_*", "MultiMeshInstance3D", true, false): # в чаще тень елей от луны не видна, а стоит дорого
		(firs as MultiMeshInstance3D).layers = O4Quality.FIR_LAYER
	add_child(luna)
	luna.look_at(luna.global_position + moon_way, Vector3.UP)
	_mist = FogVolume.new()
	_mist.name = "Vozduh"
	_mist.size = Vector3(120, 26, 120)
	_mist.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	var look := ShaderMaterial.new()
	look.shader = load("res://level1/shaders/fog_air.gdshader")
	look.set_shader_parameter("noise_tex", load("res://level1/textures/noise.png"))
	look.set_shader_parameter("density", air)
	_mist.material = look
	add_child(_mist)

func _light_sky(flash: float) -> void:
	var gain := 1.0 + flash * 9.0
	_publish("o4_sky", Vector3(sky_light.r, sky_light.g, sky_light.b) * gain)
	_publish("o4_horizon", Vector3(horizon_light.r, horizon_light.g, horizon_light.b) * gain)
	env.background_energy_multiplier = _sky * (1.0 + flash * 5.0)

## Отдаёт шейдеру земли лампы, которые видно в лужах.
func _mirror_lamps() -> void:
	_earth = load(earth) if ResourceLoader.exists(earth) else null
	var at := PackedVector4Array()
	var aim := PackedVector4Array()
	var zone := PackedVector4Array()
	for lamp in $Svet.get_children():
		if lamp is O4Lamp and (lamp as O4Lamp).mirror != Vector4.ZERO and _mirrors.size() < 16:
			_mirrors.append(lamp)
			var p: Vector3 = lamp.global_position
			var way: Vector3 = -lamp.global_basis.z
			at.append(Vector4(p.x, p.y, p.z, maxf(lamp.halo, 1.0)))
			aim.append(Vector4(way.x, way.y, way.z, 0))
			zone.append(lamp.mirror)
	if _earth == null:
		return
	at.resize(16)
	aim.resize(16)
	zone.resize(16)
	_earth.set_shader_parameter("lamp_count", 0 if O4Quality.level == 0 else _mirrors.size())
	_earth.set_shader_parameter("lamp_at", at)
	_earth.set_shader_parameter("lamp_aim", aim)
	_earth.set_shader_parameter("lamp_zone", zone)
	_shine_mirrors()

## Лампы мигают и включаются — их отражения тоже.
func _shine_mirrors() -> void:
	if _earth == null or _mirrors.is_empty():
		return
	var light := PackedVector4Array()
	for lamp in _mirrors:
		var power := (lamp.halo_strength * lamp.light_energy / maxf(lamp.base, 0.001)) if lamp.visible else 0.0
		var c := lamp.light_color.srgb_to_linear() * power
		light.append(Vector4(c.r, c.g, c.b, 1.0 if lamp is Light3D and lamp.is_class("SpotLight3D") and lamp.get("spot_angle") < 40.0 else 0.0))
	light.resize(16)
	_earth.set_shader_parameter("lamp_light", light)

func _publish(what: StringName, value: Variant) -> void:
	RenderingServer.global_shader_parameter_set(what, value)

func set_power(on: bool) -> void:
	if on == powered:
		return
	powered = on
	power_changed.emit(on)
	if not on or O4Lamp.instant:
		_set_glow(1.0 if on else 0.0)
		return
	var tween := create_tween()
	tween.tween_method(_set_glow, 0.0, 0.7, 0.1)
	tween.tween_method(_set_glow, 0.7, 0.1, 0.12)
	tween.tween_interval(0.35)
	tween.tween_method(_set_glow, 0.1, 1.0, 1.6)

func _set_glow(value: float) -> void:
	_power = value
	_publish("o4_power", value)

func is_indoor(p: Vector3) -> bool:
	for i in range(0, indoor.size(), 6):
		if p.x > indoor[i] and p.y > indoor[i + 1] and p.z > indoor[i + 2] and p.x < indoor[i + 3] and p.y < indoor[i + 4] and p.z < indoor[i + 5]:
			return true
	return false

func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	_shine_mirrors()
	O4Quality.tend(get_viewport(), delta)
	_soaked = move_toward(_soaked, wet if shelter < 0.5 and has_node("Rain") else 0.0, delta * (0.25 if shelter < 0.5 else 0.03)) # под крышей руки обсыхают медленно
	_publish("o4_rain", _soaked)
	shelter = move_toward(shelter, 1.0 if is_indoor(camera.global_position) else 0.0, delta * 1.3)
	_apply(camera.global_position)
	if thunder > 0.0:
		thunder = maxf(thunder - delta * 2.6, 0.0)
		_light_sky(thunder * (0.55 + 0.45 * sin(thunder * 60.0)))

func _apply(at: Vector3) -> void:
	var deep := smoothstep(industrial_from, industrial_to, at.z)
	env.volumetric_fog_density = lerpf(lerpf(fog_outside, fog_industrial, deep), fog_inside, shelter)
	env.fog_density = lerpf(lerpf(haze_outside, haze_industrial, deep), haze_inside, shelter)
	env.ambient_light_energy = lerpf(ambient_outside, ambient_inside, shelter)
	if _mist:
		_mist.global_position = Vector3(at.x, maxf(at.y, 0.0) + 8.0, at.z)
		(_mist.material as ShaderMaterial).set_shader_parameter("amount", 1.0 - shelter)
	var rain := get_node_or_null("Rain") as GPUParticles3D
	if rain:
		rain.global_position = at + Vector3(0, 3.5, 0)
		rain.visible = shelter < 0.5
	if _lowpass:
		_lowpass.cutoff_hz = lerpf(18000.0, 750.0, shelter)
		AudioServer.set_bus_volume_db(_outside_bus, lerpf(0.0, -9.0, shelter))

## Для снимков и сцен с переносом игрока: применяет среду места сразу.
func teleported(at: Vector3) -> void:
	shelter = 1.0 if is_indoor(at) else 0.0
	_apply(at)

## Ставит персонажа на точку события: preview_event("SCENE_Window_Figure"). Пустое имя убирает всех.
func preview_event(point: String) -> void:
	for node in get_tree().get_nodes_in_group("event_point"):
		node.clear()
	var found := find_child(point, true, false) if point != "" else null
	if found is O4EventPoint:
		found.spawn()
