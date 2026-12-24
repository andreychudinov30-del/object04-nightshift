class_name O4Hands
extends Node3D
## Руки от первого лица. Камера и свет стоят отдельно от модели, поэтому руку с фонариком можно
## переложить: без оружия фонарь справа, с пистолетом — слева, а пистолет справа.

const ARMS := "res://characters/fp_arms.tscn"
const EYES := Vector3(0, -1.688, 0) ## модель стоит так, чтобы её глаза попали в голову игрока
const MIRROR := Transform3D(Basis(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1)), Vector3.ZERO)

const WEAR := "res://level1/materials/hands/%s.tres"
const CLOSE_UP := {"hero_Hand": "fp_hand", "hero_Jacket": "fp_sleeve", "prop_flashlight": "fp_torch", "prop_flashlight_Lens": "fp_lens"}
const OWN_LAYER := 1 << 19 ## слой рук и оружия: их подсвечивает отдельный слабый отсвет

@export var clip := "fp_idle"
@export var aim_distance := 9.0 ## на этом расстоянии центр пятна совпадает с центром экрана
@export_group("Тяжесть рук")
@export var weight := 1.0 ## насколько руки отстают от поворота головы: 0 — приклеены к экрану
@export var spring := 118.0 ## упругость: меньше — ленивее
@export var damping := 14.0 ## как быстро гаснет качание
@export var step_swing := 1.0 ## размах покачивания на ходу
@export_group("")

var camera: Camera3D
var arms: O4FirstPersonArms
var torch: O4Torch
var light: SpotLight3D
var gun: O4Gun
var mirrored := false
var lowered := 0.0 ## 0 — руки на месте, 1 — убраны вниз
var spread := 0.0 ## сдвиг рук к краю экрана, м
var reach := Vector3.ZERO ## сдвиг руки с фонарём: помогает менять магазин, м (в пространстве камеры)
var sway := Transform3D.IDENTITY ## сдвиг и поворот рук от инерции и шагов, в пространстве камеры
var _look := Vector2.ZERO ## куда смотрели в прошлом кадре
var _bend := Vector3.ZERO ## отставание: наклон, поворот, крен
var _bend_speed := Vector3.ZERO
var _drop := Vector3.ZERO ## сдвиг: вбок, вниз, назад
var _drop_speed := Vector3.ZERO
var _walk := 0.0
var _run := 0.0
var _hand: O4GunHand
var _grip: O4TorchHand
var _radio: Node3D ## рация в левой руке, видна только в своём жесте
var _skeleton: Skeleton3D
var _aim := Vector3.FORWARD ## куда смотрит корпус фонаря, в пространстве головы
var _lens_at := Vector3(0.22, -0.22, -0.1) ## где его стекло
var _turn := Quaternion.IDENTITY ## доворот руки, чтобы фонарь смотрел в центр взгляда
var _turned := false
var _time := 0.0
var _shift := Vector3.ZERO
var _phase := 0 ## 0 — руки на месте, 1 — опускаются, 2 — поднимаются
var _carry := false
var _bounce: OmniLight3D
var _optics: CameraAttributesPractical ## фокус: резко то, на что смотришь
var _focus := 30.0
var _blur: CompositorEffect

func build(use_arms: bool, tuning: O4Torch) -> void:
	torch = tuning
	camera = Camera3D.new()
	camera.fov = 68.0
	camera.near = 0.02
	camera.far = 420.0
	add_child(camera)
	if O4Quality.pick() > 0:
		_optics = CameraAttributesPractical.new()
		_optics.dof_blur_far_enabled = true
		_optics.dof_blur_amount = 0.055
		camera.attributes = _optics
		RenderingServer.camera_attributes_set_dof_blur_bokeh_shape(RenderingServer.DOF_BOKEH_CIRCLE)
		RenderingServer.camera_attributes_set_dof_blur_quality(RenderingServer.DOF_BLUR_QUALITY_MEDIUM, true)
		_blur = (load("res://level1/scripts/o4_blur.gd") as GDScript).new()
		_blur.near = camera.near
		_blur.far = camera.far
		var film := Compositor.new()
		film.compositor_effects = [_blur]
		camera.compositor = film
	if use_arms and ResourceLoader.exists(ARMS):
		arms = load(ARMS).instantiate()
		arms.autoplay = clip
		arms.flashlight_energy = 0.0 # свет даёт O4Torch, у модели только корпус фонарика
		add_child(arms)
		arms.position = EYES
		arms.beam.shadow_enabled = false
		arms.camera.current = false
		_skeleton = arms.model.find_child("Skeleton3D", true, false)
		_hand = O4GunHand.new()
		_skeleton.add_child(_hand)
		_grip = O4TorchHand.new()
		_grip.player = arms.player
		_skeleton.add_child(_grip)
		_radio = arms.model.find_child("prop_radio", true, false)
		for named in arms.player.get_animation_list(): # дорожка видимости после импорта не срабатывала: рука поднималась пустой
			var anim := arms.player.get_animation(named)
			for i in anim.get_track_count():
				if String(anim.track_get_path(i)).ends_with("prop_radio:visible"):
					anim.track_set_enabled(i, false)
		for mesh: MeshInstance3D in arms.model.find_children("*", "MeshInstance3D", true, false):
			mesh.layers = 1 | OWN_LAYER
			_dress(mesh)
	_bounce = OmniLight3D.new() # свет, отражённый от того, что перед игроком; виден только на руках
	_bounce.light_cull_mask = OWN_LAYER
	_bounce.omni_range = 1.5
	_bounce.omni_attenuation = 0.7
	_bounce.light_color = Color(1.0, 0.94, 0.85)
	_bounce.light_specular = 0.6
	_bounce.light_volumetric_fog_energy = 0.0
	_bounce.position = Vector3(0.0, 0.16, -0.95)
	add_child(_bounce)
	var fill := OmniLight3D.new() # холодный отсвет неба со спины, чтобы руки и пистолет не были чёрным силуэтом
	fill.light_cull_mask = OWN_LAYER
	fill.omni_range = 2.2
	fill.light_color = Color(0.80, 0.87, 1.0)
	fill.light_energy = 0.11
	fill.light_specular = 0.8
	fill.light_volumetric_fog_energy = 0.0
	fill.position = Vector3(-0.35, 0.42, 0.25)
	add_child(fill)
	light = torch.setup(self)
	camera.make_current()
	_place()

## Подробные материалы вблизи: кожа с порами, грубая ткань, потёртый металл. Сам герой остаётся прежним.
func _dress(mesh: MeshInstance3D) -> void:
	for i in mesh.mesh.get_surface_count():
		var old := mesh.mesh.surface_get_material(i)
		var path := WEAR % CLOSE_UP.get(old.resource_name if old else "", "")
		if arms.model.scene_file_path.contains("_mobile") and ResourceLoader.exists(path.replace(".tres", "_mobile.tres")):
			path = path.replace(".tres", "_mobile.tres")
		if ResourceLoader.exists(path):
			mesh.set_surface_override_material(i, load(path))

## Взять пистолет или убрать: руки уходят вниз, фонарь перекладывается, руки возвращаются.
func carry(on: bool) -> void:
	_carry = on
	if arms == null:
		mirrored = on
	elif mirrored != on:
		_phase = 1

func settled() -> bool:
	return mirrored == _carry

func gesture(what: String, blend := 0.3) -> void:
	if arms and not mirrored and arms.player.has_animation(what):
		arms.play(what, blend)
		if what != clip:
			arms.player.queue(clip)

func _process(delta: float) -> void:
	_time += delta
	if _phase == 1:
		lowered = move_toward(lowered, 1.0, delta * 4.6)
		if lowered >= 1.0:
			mirrored = _carry
			arms.play(clip, 0.0)
			_phase = 2
	elif _phase == 2:
		lowered = move_toward(lowered, 0.0, delta * 3.2)
		if lowered <= 0.0:
			_phase = 0
	if _radio:
		_radio.visible = arms.player.current_animation == "fp_radio"
	_feel_weight(delta)
	_pull_focus(delta)
	_place()
	if light == null:
		return
	# луч — продолжение корпуса: свет стоит в стекле и смотрит туда же, куда фонарь в кисти
	light.position = _lens_at + _aim * 0.012
	light.basis = Basis.looking_at(_aim, Vector3.UP if absf(_aim.y) < 0.98 else Vector3.RIGHT)
	_bounce.light_energy = lerpf(_bounce.light_energy, (0.30 + 0.55 * (1.0 - torch._adapt)) if light.is_visible_in_tree() else 0.02, 1.0 - exp(-6.0 * delta))
	if gun:
		gun.tick(delta)
		_hold(delta)

## Глаз наводится не мгновенно: посмотрел на дверь вблизи — даль поплыла, поднял взгляд — двор снова резкий.
func _pull_focus(delta: float) -> void:
	if _optics == null:
		return
	var fine := O4Quality.level > 1
	_blur.enabled = fine
	if not fine:
		_optics.dof_blur_far_enabled = false
		return
	var from := camera.global_position
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from - camera.global_basis.z * 40.0, 1))
	var far := from.distance_to(hit.position) if hit else 40.0
	_focus = exp(lerpf(log(_focus), log(clampf(far, 0.6, 40.0)), 1.0 - exp(-5.0 * delta)))
	_optics.dof_blur_far_distance = _focus * 2.2 + 1.2
	_optics.dof_blur_far_transition = _focus * 3.5 + 3.0
	var near := 1.0 - smoothstep(4.0, 11.0, _focus) # вдаль смотрим резко: провода и ветки на небе не двоятся
	_optics.dof_blur_amount = 0.055 * near
	_optics.dof_blur_far_enabled = near > 0.02

## Удар по рукам: приземление, толчок.
func jolt(by: Vector3) -> void:
	_drop_speed += by

## Руки тяжёлые: отстают от поворота, качаются в такт шагам, проседают при приземлении.
## Насколько руки сейчас отогнуты инерцией, радианы.
func bend() -> Vector3: return _bend * weight

## Насколько игрок сейчас бежит, 0..1.
func running() -> float: return _run

func _feel_weight(delta: float) -> void:
	if delta <= 0.0:
		return
	var who := get_parent().get_parent() as O4Player
	var facing := global_basis.get_euler()
	var turned := Vector2(wrapf(facing.y - _look.x, -PI, PI), facing.x - _look.y) / delta
	_look = Vector2(facing.y, facing.x)
	if turned.length() > 25.0: # перенос или сцена, а не движение мыши
		turned = Vector2.ZERO
	var pace := Vector2(who.velocity.x, who.velocity.z).length() if who and who.is_on_floor() else 0.0
	_walk = lerpf(_walk, clampf(pace / 2.3, 0.0, 1.0), 1.0 - exp(-7.0 * delta))
	_run = lerpf(_run, clampf((pace - 2.6) / 1.6, 0.0, 1.0), 1.0 - exp(-6.0 * delta))
	var climb := clampf(who.velocity.y, -6.0, 4.0) if who and not who.is_on_floor() else 0.0
	var bend_goal := Vector3(clampf(-turned.y * 0.036, -0.075, 0.075) - climb * 0.006, clampf(-turned.x * 0.040, -0.115, 0.115), clampf(-turned.x * 0.028, -0.075, 0.075))
	var side := global_basis.inverse() * (who.velocity if who else Vector3.ZERO)
	var drop_goal := Vector3(-side.x * 0.0035 + clampf(turned.x * 0.0020, -0.011, 0.011), -climb * 0.006 - _run * 0.018 - clampf(turned.y * 0.0018, -0.008, 0.008), _run * 0.012)
	var parts := maxi(1, ceili(delta / 0.008)) # пружина мелкими шагами: при низкой частоте кадров она бы разлетелась
	var bit := delta / parts
	for i in parts:
		_bend_speed += ((bend_goal - _bend) * spring - _bend_speed * damping) * bit
		_bend += _bend_speed * bit
		_drop_speed += ((drop_goal - _drop) * spring - _drop_speed * damping) * bit
		_drop += _drop_speed * bit
	var beat := who._bob if who else 0.0
	var wide := step_swing * (_walk + 0.9 * _run)
	var swing := Vector3(sin(beat) * 0.0065, -absf(cos(beat)) * 0.0075 + 0.004, sin(beat * 2.0) * 0.0025) * wide
	var tilt := Vector3(cos(beat * 2.0) * 0.006, sin(beat) * 0.010, sin(beat) * 0.016) * wide
	var calm := 1.0 - 0.82 * (gun.aim if gun else 0.0) # в прицеле руки почти неподвижны
	sway = Transform3D(Basis.from_euler((_bend * weight + tilt) * calm), (_drop * weight + swing) * calm)

func _inside(node: Node3D) -> Transform3D: # положение узла модели относительно рук, без отражения
	return arms.global_transform.affine_inverse() * node.global_transform

func _place() -> void:
	if arms == null:
		_aim = (Vector3(0, 0, -aim_distance) - _lens_at).normalized()
		return
	var eye := Transform3D(Basis.IDENTITY, EYES) * _inside(arms.camera)
	camera.transform = (MIRROR * eye * MIRROR).orthonormalized() if mirrored else eye.orthonormalized()
	var down := lowered * lowered * (3.0 - 2.0 * lowered)
	_shift = EYES + Vector3(spread, -0.42 * down, 0.10 * down) + Vector3(-reach.x if mirrored else reach.x, reach.y, reach.z) # до отражения
	arms.transform = Transform3D(MIRROR.basis, Vector3(-_shift.x, _shift.y, _shift.z)) if mirrored else Transform3D(Basis.IDENTITY, _shift)
	_find_torch()
	var fix := Quaternion(_aim, (camera.transform * Vector3(0, 0, -aim_distance) - _lens_at).normalized())
	_turn = _turn.slerp(fix, 0.12) if _turned and _phase != 2 else fix
	_turned = true
	arms.transform = Transform3D(Basis(_turn), _lens_at - _turn * _lens_at) * arms.transform
	arms.transform = camera.transform * sway * camera.transform.affine_inverse() * arms.transform
	_find_torch()

## Где стекло фонаря и куда смотрит его корпус на самом деле.
func _find_torch() -> void:
	var beam := arms.transform * _inside(arms.beam)
	_lens_at = beam.origin
	_aim = -beam.basis.z.normalized()
	if _grip and _grip.held: # фонарь держит кисть: в жестах он не улетает вслед за анимацией
		var held := arms.transform * _inside(_skeleton) * _grip.lamp
		_lens_at = held * Vector3(0, 0.11, 0)
		_aim = held.basis.y.normalized()

## Кисть идёт за пистолетом: положение оружия известно, рука подстраивается под рукоятку.
func _hold(_delta: float) -> void:
	if arms == null:
		return
	var held := gun.hold_transform()
	var virtual := MIRROR * held * MIRROR # как если бы пистолет держала левая рука неотражённой модели
	var chain := MIRROR * arms.transform * _inside(_skeleton)
	_hand.grip = chain.affine_inverse() * (virtual * O4Gun.PALM)
	_hand.weight = gun.presence() if mirrored else 0.0
	_hand.trigger = gun.trigger_pull
