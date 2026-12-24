class_name O4Player
extends CharacterBody3D
## Игрок от первого лица: ходьба, бег, присед, прыжок, шаг на ступеньку, фонарик, взаимодействие.
## Камеру, руки и свет собирает O4Hands; настройки фонарика лежат в узле Torch.

signal prompt_changed(text: String)
signal stepped(surface: String, loud: float)
signal noise(at: Vector3, radius: float) ## шум, который слышат чудовища: место и дальность, м
signal hurt_by(amount: float, from: Vector3)
signal died(who: String)
signal changed ## здоровье, аптечки или выносливость

@export var walk_speed := 2.3
@export var run_speed := 4.4
@export var crouch_speed := 1.2
@export var step_height := 0.38
@export var jump_speed := 3.35 ## толчок прыжка, м/с: 3.35 — это 57 см
@export var mouse_sensitivity := 0.0022
@export var use_arms := true
@export var reach := 2.1

@export_group("Здоровье")
@export var mortal := false ## включает игра; без неё карту можно просто осматривать
@export var breath_seconds := 7.5 ## сколько секунд бега хватает
@export_group("")

const STAND := 1.78
const CROUCH := 1.05

var camera: Camera3D
var arms: Node3D
var hands: O4Hands
var torch: SpotLight3D
var torch_on := true
var torch_dead := false ## замёрз: не включается
var pitch := 0.0
var target: Node
## Ввод можно подменить: так карту проходит проверочный бот.
var scripted := false
var pad: Node ## сенсорные кнопки, только на телефоне
var wish := Vector2.ZERO
var want_run := false
var want_crouch := false
var want_jump := false
var health := 100.0
var stamina := 1.0
var meds := 0
var alive := true
var reading := false ## на экране листок: Белолицый в это время ждёт
var held := false ## управление отобрано: сцена, меню, смерть
var gun: O4Gun
var calm := 1.0 ## расход дыхания: в последней погоне меньше
var _leap := 0.0 ## прыжок нажат чуть раньше приземления — всё равно сработает
var _air := 0.0 ## сколько секунд ноги не касаются земли
var _fall := 0.0
var _tired := false
var _rest := 0.0
var _healing := 0.0
var _slow := 0.0
var _shake := 0.0
var _kick := Vector2.ZERO
var _roll := 0.0
var _face: Node3D
var _height := STAND
var _lift := 0.0
var _walked := 0.0
var _bob := 0.0
var _prompt := ""
var _nod := Vector3.ZERO ## голова на шее: наклон, поворот, крен; всё на пружинах
var _nod_speed := Vector3.ZERO
var _sink := Vector2.ZERO ## вбок и вниз, м
var _sink_speed := Vector2.ZERO
var _was_speed := Vector3.ZERO
var _was_yaw := 0.0
var _pace := 0.0 ## 0 стоит, 1 идёт, 2 бежит
var _live := 0.0
@onready var shape: CapsuleShape3D = $Shape.shape.duplicate()
@onready var head: Node3D = $Head
@onready var ray: RayCast3D = $Head/Ray

func _ready() -> void:
	$Shape.shape = shape
	floor_snap_length = 0.42
	floor_max_angle = deg_to_rad(50.0)
	ray.target_position = Vector3(0, 0, -reach)
	ray.add_exception(self)
	ray.collision_mask |= 1 << 11 # слой предметов O4Pickup
	hands = O4Hands.new()
	hands.name = "Hands"
	head.add_child(hands)
	hands.build(use_arms, $Torch)
	camera = hands.camera
	arms = hands.arms
	torch = hands.light
	gun = O4Gun.new()
	gun.name = "Gun"
	hands.add_child(gun)
	gun.setup(hands, self)
	hands.gun = gun
	if O4Quality.pick() > 0:
		var air: Node3D = (load("res://level1/scripts/o4_air.gd") as GDScript).new()
		air.name = "Air"
		air.setup(self)
		add_child(air)
	var touch := load("res://level1/scripts/o4_pad.gd") as GDScript
	if touch.wanted():
		pad = touch.new()
		pad.name = "Pad"
		pad.setup(self)
		add_child(pad)

## Поворот камеры читается до интерфейса: ни одна надпись или точка на экране не может его перехватить.
func _input(event: InputEvent) -> void:
	if scripted or held or not alive:
		return
	if pad == null and event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var sense: float = mouse_sensitivity * float(O4Save.options.sense) * lerpf(1.0, 0.6, gun.aim if gun else 0.0)
		rotate_y(-event.relative.x * sense)
		pitch = clampf(pitch - event.relative.y * sense * (-1.0 if O4Save.options.invert else 1.0), -1.45, 1.45)

func _unhandled_input(event: InputEvent) -> void:
	if scripted or held or not alive:
		return
	if event is InputEventMouseButton:
		if pad: # касание экрана не должно стрелять
			return
		if event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		elif event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			fire()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			gun.aiming = event.pressed and gun.drawn
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_ESCAPE:
				if not mortal: # без игры нет меню: просто отпускаем мышь
					Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			KEY_SPACE:
				if not reading:
					_leap = 0.14
			KEY_F:
				toggle_torch()
			KEY_E:
				use()
			KEY_R:
				gun.reload()
			KEY_1, KEY_Q:
				gun.draw(not gun.drawn)
			KEY_H:
				heal()

func fire() -> void:
	if gun.owned and not gun.drawn:
		gun.draw(true)
	else:
		gun.pull()

func toggle_torch() -> void:
	if torch_dead:
		O4Audio.at(self, "osechka", 2.0, -8.0)
		return
	set_torch(not torch_on)
	O4Audio.at(self, "fonarik", 2.0, -8.0)

func set_torch(on: bool) -> void:
	torch_on = on
	torch.visible = on

func use() -> void:
	if target:
		target.interact(self)

func _physics_process(delta: float) -> void:
	if held or not alive:
		wish = Vector2.ZERO
		want_run = false
		_leap = 0.0
	elif not scripted:
		wish = Vector2(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)), float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
		want_run = Input.is_physical_key_pressed(KEY_SHIFT)
		want_crouch = Input.is_physical_key_pressed(KEY_CTRL) or Input.is_physical_key_pressed(KEY_C)
	if pad and not held and alive and not scripted:
		wish = (wish + pad.move).limit_length(1.0)
		want_run = want_run or pad.run
		want_crouch = want_crouch or pad.crouch
	_feel(delta)
	_update_height(delta)
	var running := want_run and wish.y < 0.1 and wish != Vector2.ZERO and not _tired and _height > STAND - 0.2 and not (gun and gun.aiming)
	_breathe(running, delta)
	var speed := crouch_speed if _height < STAND - 0.2 else (run_speed if running else walk_speed)
	speed *= 1.0 - 0.45 * _slow - (0.35 if gun and gun.aiming else 0.0) - (0.4 if _healing > 0.0 else 0.0)
	var dir := (global_basis * Vector3(wish.x, 0, wish.y)).limit_length(1.0)
	var goal := dir * speed
	var rate := 2.5
	if is_on_floor(): # тело тяжёлое: разбежаться труднее, чем шагнуть, а остановиться быстрее
		rate = 11.0 if goal.length() < 0.1 else (6.5 if running else 8.5)
	velocity.x = lerpf(velocity.x, goal.x, 1.0 - exp(-rate * delta))
	velocity.z = lerpf(velocity.z, goal.z, 1.0 - exp(-rate * delta))
	if is_on_floor():
		if _air > 0.12:
			_land()
		_air = 0.0
		velocity.y = 0.0
	else:
		_air += delta
		velocity.y -= 9.81 * delta
		_fall = minf(velocity.y, 0.0)
	_jump(delta)
	if is_on_floor() and Vector2(velocity.x, velocity.z).length() > 0.2:
		_step_up(delta)
	var from := global_position
	move_and_slide()
	_unstick(from, delta)
	_steps((global_position - from) * Vector3(1, 0, 1), delta)
	_look_for_target()
	_soften_torch(delta)

## Прыжок: с земли, стоя, если над головой есть место и хватает дыхания.
func _jump(delta: float) -> void:
	if want_jump:
		_leap = 0.14
		want_jump = false
	_leap -= delta
	if _leap <= 0.0 or _air > 0.12 or _healing > 0.0:
		return
	if want_crouch or _height < STAND - 0.12 or stamina < 0.12 or _tired or test_move(global_transform, Vector3.UP * 0.25):
		return
	_leap = 0.0
	_air = 0.13
	_fall = 0.0
	velocity.y = jump_speed
	stamina = maxf(stamina - 0.12, 0.0)
	_rest = 0.9
	hands.jolt(Vector3(0.0, -0.35, 0.0))
	stepped.emit(surface_below(), 0.45)
	noise.emit(global_position, 5.0)

## Приземление: звук, просадка колен и рук, шум для чудовищ.
func _land() -> void:
	var hard := clampf(-_fall / 5.0, 0.0, 1.0)
	_fall = 0.0
	if hard < 0.18:
		return
	_bob = ceilf(_bob / PI) * PI + 0.01
	_lift -= 0.05 + 0.16 * hard
	_nod_speed += Vector3(-0.9 * hard - 0.15, 0.0, randf_range(-0.35, 0.35) * hard)
	_sink_speed.y -= 0.35 * hard
	hands.jolt(Vector3(0.0, -0.9 * hard - 0.25, 0.0))
	stepped.emit(surface_below(), 0.55 + 0.45 * hard)
	noise.emit(global_position, 6.0 + 9.0 * hard)

## Большой ровный пол физика изредка принимает за стену: тело касается только пола, а сдвинуться не может. Тогда шаг делается вручную.
func _unstick(from: Vector3, delta: float) -> void:
	var way := Vector3(velocity.x, 0, velocity.z) * delta
	if way.length() < 0.002 or not is_on_floor() or is_on_wall() or (global_position - from).length() > way.length() * 0.05:
		return
	for up: float in [0.004, 0.012, 0.03]:
		var lifted := global_transform.translated(Vector3.UP * up)
		if not test_move(lifted, way):
			global_position = lifted.origin + way
			return

## Поднимает капсулу на невысокий порог, ящик или бордюр.
func _step_up(delta: float) -> void:
	var ahead := Vector3(velocity.x, 0, velocity.z) * delta
	if not test_move(global_transform, ahead):
		return
	var up := global_transform.translated(Vector3.UP * step_height)
	if test_move(global_transform, Vector3.UP * step_height):
		return
	var push := ahead.normalized() * maxf(ahead.length(), 0.12)
	if test_move(up, push):
		return
	var hit := KinematicCollision3D.new()
	if test_move(up.translated(push), Vector3.DOWN * step_height, hit) and hit.get_normal().y > 0.7:
		var rise := step_height + hit.get_travel().y
		if rise > 0.02:
			global_position.y += rise + 0.005
			_lift -= rise # глаза поднимаются плавно, а не рывком
			var on := push.normalized() * maxf(ahead.length() / delta, 1.5) # с места на порог: толчок вперёд, иначе ноги цепляются за край
			velocity.x = on.x
			velocity.z = on.z

func _update_height(delta: float) -> void:
	var goal := CROUCH if want_crouch or not alive else STAND
	if goal > _height and test_move(global_transform, Vector3.UP * (goal - _height)):
		goal = _height
	_height = move_toward(_height, goal, delta * 3.2)
	shape.height = _height
	$Shape.position.y = _height * 0.5
	_lift = lerpf(_lift, 0.0, 1.0 - exp(-13.0 * delta))
	_carry_head(delta)
	head.position = Vector3(_sink.x, _height - 0.09 + _lift + _sink.y, 0.0)

## Голова идёт за телом: проседает на каждом шаге, кренится в повороте, клюёт при остановке, дышит. Шаг слышно ровно тогда, когда она внизу.
func _carry_head(delta: float) -> void:
	_live += delta
	var ground := Vector3(velocity.x, 0.0, velocity.z)
	var local := global_basis.inverse() * ground
	var push := global_basis.inverse() * (ground - _was_speed) / maxf(delta, 0.001)
	_was_speed = ground
	var spin := clampf(wrapf(rotation.y - _was_yaw, -PI, PI) / maxf(delta, 0.001), -6.0, 6.0)
	_was_yaw = rotation.y
	var fast := ground.length() if is_on_floor() else 0.0
	_pace = lerpf(_pace, fast / walk_speed if fast < walk_speed else 1.0 + (fast - walk_speed) / (run_speed - walk_speed), 1.0 - exp(-7.0 * delta))
	var walk := minf(_pace, 1.0)
	var run := clampf(_pace - 1.0, 0.0, 1.0)
	var steady := 1.0 - 0.75 * (gun.aim if gun else 0.0)
	var tired := 1.0 - stamina
	var step := cos(_bob * 2.0) # 1 — нога встала, голова внизу
	var swing := sin(_bob)
	var nod_goal := Vector3(clampf(push.z * 0.0026, -0.030, 0.030) - step * (0.0028 * walk + 0.0062 * run), swing * (0.0030 * walk + 0.0045 * run), clampf(-local.x * 0.0085, -0.030, 0.030) + clampf(spin * 0.0045 * (0.4 + walk + run), -0.030, 0.030) - swing * (0.0040 * walk + 0.0085 * run))
	var sink_goal := Vector2(swing * (0.010 * walk + 0.012 * run), -step * (0.013 * walk + 0.019 * run))
	# дыхание и живая рука оператора
	var air := _live * lerpf(1.5, 4.6, tired)
	nod_goal.x += sin(air) * lerpf(0.0014, 0.0075, tired) + sin(_live * 0.61) * 0.0016
	nod_goal.y += sin(_live * 0.43 + 1.0) * 0.0020 + sin(_live * 1.13) * 0.0009
	nod_goal.z += sin(_live * 0.37 + 2.0) * 0.0018
	sink_goal.y += sin(air) * lerpf(0.0022, 0.0085, tired)
	var parts := maxi(1, ceili(delta / 0.009))
	var bit := delta / parts
	for i in parts:
		_nod_speed += ((nod_goal * steady - _nod) * 210.0 - _nod_speed * 23.0) * bit
		_nod += _nod_speed * bit
		_sink_speed += ((sink_goal * steady - _sink) * 330.0 - _sink_speed * 30.0) * bit
		_sink += _sink_speed * bit

func _steps(moved: Vector3, _delta: float) -> void:
	if not is_on_floor():
		return
	var beat := floorf(_bob / PI)
	_bob += moved.length() * PI / lerpf(0.72, 0.95, clampf(_pace - 1.0, 0.0, 1.0))
	var fast := Vector2(velocity.x, velocity.z).length() > walk_speed + 0.5
	if floorf(_bob / PI) > beat:
		var low := _height < STAND - 0.2
		stepped.emit(surface_below(), 1.0 if fast else (0.25 if low else 0.55))
		noise.emit(global_position, 14.0 if fast else (1.6 if low else 6.0))

func surface_below() -> String:
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.3, global_position + Vector3.DOWN * 0.5, 1, [get_rid()]))
	return hit.collider.get_meta("surface", hit.collider.name) if hit else ""

func _look_for_target() -> void:
	ray.force_raycast_update()
	var found: Node = null
	var node: Node = ray.get_collider() if ray.is_colliding() else null
	while node and node != get_tree().root:
		if node.has_method("interact"):
			found = node
			break
		node = node.get_parent()
	target = found
	var text: String = found.get_prompt() if found and found.has_method("get_prompt") else ""
	if text != _prompt:
		_prompt = text
		prompt_changed.emit(text)

## Ищет ближайшего персонажа перед игроком: по расстоянию до него фонарь подбирает яркость на лице.
func _soften_torch(_delta: float) -> void:
	var near := INF
	var who: Node3D = null
	for point in get_tree().get_nodes_in_group("event_point"):
		if point is O4EventPoint and point.actor and _in_beam(point.actor) < near:
			near = _in_beam(point.actor)
			who = point.actor
	for beast: O4Monster in get_tree().get_nodes_in_group("hunters"):
		if beast.visible and _in_beam(beast) < near:
			near = _in_beam(beast)
			who = beast.actor
	hands.torch.face_at = near
	if who and near < 5.0:
		hands.torch.face_to = O4Torch.head_of(who)

func _in_beam(who: Node3D) -> float:
	var to := who.global_position + Vector3.UP * 1.3 - camera.global_position
	return to.length() if to.length() < 1.5 or to.normalized().dot(-camera.global_basis.z) > 0.55 else INF

## --- здоровье, дыхание, дрожь камеры ---

func hurt(amount: float, from: Vector3, who := "") -> void:
	if not mortal or not alive or held:
		return
	health = maxf(health - amount, 0.0)
	_healing = 0.0
	_slow = 1.0
	shake(0.9)
	var push := (global_position - from) * Vector3(1, 0, 1)
	velocity += push.normalized() * 3.2
	hurt_by.emit(amount, from)
	changed.emit()
	if health <= 0.0:
		alive = false
		died.emit(who)

func heal() -> void:
	if meds <= 0 or health >= 99.0 or _healing > 0.0 or not alive:
		return
	_healing = 1.9
	O4Audio.at(self, "bint", 2.0, -5.0)

func shake(power: float) -> void:
	_shake = maxf(_shake, power)

func kick(by: Vector2) -> void:
	_kick += by

## Лицом к чудовищу: камеру ведёт сцена смерти.
func face(what: Node3D) -> void:
	_face = what

func indoors() -> bool:
	var level := get_tree().get_first_node_in_group("level")
	return level != null and level.shelter > 0.5

func surface_kind(collider: Object, at: Vector3) -> String:
	var steps := get_node_or_null("Steps") as O4Steps
	return steps.kind_at(at, str(collider.get_meta("surface", collider.name))) if steps else "concrete"

func _breathe(running: bool, delta: float) -> void:
	if running:
		stamina = maxf(stamina - delta / breath_seconds * calm, 0.0)
		_rest = 0.9
		if stamina <= 0.0:
			_tired = true
	else:
		_rest -= delta
		if _rest < 0.0:
			stamina = minf(stamina + delta / 5.5, 1.0)
		if stamina > 0.35:
			_tired = false
	_slow = maxf(_slow - delta * 1.4, 0.0)
	if _healing > 0.0:
		_healing -= delta
		if _healing <= 0.0:
			meds -= 1
			health = minf(health + 55.0, 100.0)
			changed.emit()

func _feel(delta: float) -> void:
	_shake = maxf(_shake - delta * 1.7, 0.0)
	pitch = clampf(pitch + _kick.y * minf(delta * 18.0, 1.0), -1.45, 1.45)
	rotate_y(_kick.x * minf(delta * 18.0, 1.0))
	_kick = _kick.lerp(Vector2.ZERO, minf(delta * 18.0, 1.0))
	if _face and is_instance_valid(_face):
		var to := (O4Torch.head_of(_face.actor) if _face is O4Monster else _face.global_position + Vector3.UP * 1.55) - camera.global_position
		rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z), 1.0 - exp(-12.0 * delta))
		pitch = lerpf(pitch, clampf(atan2(to.y, Vector2(to.x, to.z).length()), -0.9, 0.9), 1.0 - exp(-10.0 * delta))
	var t := Time.get_ticks_msec() * 0.001
	var s := _shake * _shake
	head.rotation = Vector3(pitch + s * 0.045 * (sin(t * 47.0) * 0.7 + sin(t * 23.0) * 0.5) + _nod.x, s * 0.035 * sin(t * 39.0 + 1.0) + _nod.y, s * 0.05 * (sin(t * 31.0 + 2.0) * 0.7 + sin(t * 17.0) * 0.5) + _roll + _nod.z)
	_roll = lerpf(_roll, 0.0 if alive else 0.35, 1.0 - exp(-2.5 * delta))
