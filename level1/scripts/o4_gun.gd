class_name O4Gun
extends Node3D
## Пистолет Макарова: достать, прицелиться, выстрелить, перезарядить. Лежит в O4Hands, рука сама берётся за рукоятку.
## Отдача, затвор, курок, гильзы и магазин движутся как у настоящего: железо тяжёлое и догоняет руку с опозданием.

signal fired
signal changed ## патроны или состояние изменились, интерфейс перерисовывается

const Debris := preload("res://level1/scripts/o4_debris.gd")
const MAG := 8
const DAMAGE := 25.0
const HIT_LAYER := 1 << 10 ## слой, на котором лежат тела чудовищ
const HIP := Vector3(0.116, -0.120, -0.325)
const AIM := Vector3(0.0, -0.0338, -0.262)
const LOW := Vector3(0.17, -0.46, -0.21)
const MUZZLE := Vector3(0.0, 0.0175, -0.1405) ## дульный срез
const PORT := Vector3(0.013, 0.0235, -0.051) ## окно, из которого летит гильза
const COCKED := deg_to_rad(50.0)
const TRAVEL := 0.030 ## ход затвора, м
const RELOAD := 1.75
const SHELL: Array[String] = ["gilza_1", "gilza_2"]

static var PALM := palm(Vector3(-0.006, -0.028, 0.109), -8.0, 15.0) ## кисть относительно пистолета

## Кисть на рукоятке: где запястье, наклон вдоль рукоятки, разворот ладони вокруг неё (градусы).
static func palm(wrist: Vector3, tilt: float, wrap: float) -> Transform3D:
	var base := Basis(Vector3(0, 1, 0), Vector3(0, 0, -1), Vector3(-1, 0, 0))
	return Transform3D(Basis(Vector3.RIGHT, deg_to_rad(tilt)) * Basis(Vector3.UP, deg_to_rad(wrap)) * base, wrist)

var owned := false
var mag := MAG
var reserve := 0
var drawn := false ## игрок держит пистолет
var aiming := false
var trigger_pull := 0.0
var busy := 0.0 ## идёт перезарядка или доставание
var reloading := false
var hands: O4Hands
var player: O4Player
var aim := 0.0 ## 0 — у бедра, 1 — прицел
var _up := 0.0 ## 0 — убран, 1 — в руке
var _kick := 0.0 ## ствол вверх
var _kick_speed := 0.0
var _back := 0.0 ## пистолет к плечу, м
var _back_speed := 0.0
var _twist := Vector2.ZERO ## увод вбок и крен: каждый выстрел чуть другой
var _twist_speed := Vector2.ZERO
var _slide := 0.0
var _locked := false ## затвор на задержке: патроны кончились
var _cocked := false
var _hammer := 0.0
var _wall := 0.0
var _cool := 0.0
var _hot := 0.0 ## только что стреляли: на бегу ствол не опускаем
var _heat := 0.0 ## из ствола тянется дымок
var _stage := 0
var _parts := {}
var _rest := {}
var _flash: OmniLight3D
var _fire: Node3D
var _petals: Array[MeshInstance3D] = []
var _smoke: Array[GPUParticles3D] = []
var _wisp: GPUParticles3D
var _flash_time := 0.0
var _model: Node3D
var _look: Material
var _sway := Vector3.ZERO
var _lag := Vector3.ZERO ## железо тяжелее фонаря: ствол догоняет руку с опозданием
var _lag_speed := Vector3.ZERO
var _fov := 68.0
var _punch := 0.0
var _time := 0.0
var _sprint := 0.0
var _left := Vector3.ZERO ## рука с фонарём помогает при перезарядке
var _shots := 0

func setup(from: O4Hands, who: O4Player) -> void:
	hands = from
	player = who
	_fov = hands.camera.fov
	_model = load("res://level1/items/pistol.glb").instantiate()
	add_child(_model)
	var fine := O4Quality.pick() > 0
	_look = load("res://level1/materials/hands/fp_pistol.tres") if fine else O4Pickup.look("pistol")
	for mesh: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = _look
		mesh.layers = 1 | O4Hands.OWN_LAYER
		_parts[String(mesh.name)] = mesh
		_rest[String(mesh.name)] = mesh.transform
	for what: String in ["Casing", "Round"]:
		if _parts.has(what):
			_parts[what].visible = false
	_flash = OmniLight3D.new()
	_flash.light_color = Color(1.0, 0.70, 0.36)
	_flash.omni_range = 20.0
	_flash.omni_attenuation = 0.62 # пологий спад: освещает двор, а руки в полуметре не пережигает
	_flash.light_energy = 0.0
	_flash.light_size = 0.03
	_flash.light_volumetric_fog_energy = 1.6
	_flash.shadow_enabled = fine
	_flash.shadow_bias = 0.06
	_flash.omni_shadow_mode = OmniLight3D.SHADOW_DUAL_PARABOLOID
	_flash.shadow_caster_mask = 0xFFFFF & ~O4Quality.GRASS_LAYER
	_flash.position = MUZZLE + Vector3(0, 0.03, -0.20)
	_flash.visible = false
	add_child(_flash)
	_make_fire()
	for i in 3:
		var cloud := O4Fx.puff(Color(0.62, 0.62, 0.64, 0.30), 6, 1.5, 0.055, 0.24, 1.7, Vector3(0.05, 0.16, 0), 13.0)
		cloud.position = MUZZLE + Vector3(0, 0, -0.03)
		add_child(cloud)
		_smoke.append(cloud)
	_wisp = O4Fx.puff(Color(0.70, 0.70, 0.72, 0.16), 16, 1.5, 0.012, 0.085, 0.05, Vector3(0.015, 0.20, 0), 12.0)
	_wisp.one_shot = false
	_wisp.explosiveness = 0.0
	_wisp.position = MUZZLE
	add_child(_wisp)
	visible = false

## Огонь: шар лицом к глазу и два языка вдоль ствола.
func _make_fire() -> void:
	_fire = Node3D.new()
	_fire.position = MUZZLE
	_fire.visible = false
	add_child(_fire)
	var picture := O4Fx.pic("vspyshka")
	for i in 3:
		var flame := ShaderMaterial.new()
		flame.shader = load("res://level1/shaders/muzzle.gdshader")
		flame.set_shader_parameter("flash_tex", picture)
		flame.set_shader_parameter("along", i > 0)
		flame.set_shader_parameter("power", 1.0 if i == 0 else 0.75)
		var quad := QuadMesh.new()
		quad.size = Vector2(0.19, 0.19) if i == 0 else Vector2(0.26, 0.13)
		quad.material = flame
		var petal := MeshInstance3D.new()
		petal.mesh = quad
		petal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		petal.extra_cull_margin = 0.5
		if i == 0:
			petal.position = Vector3(0, 0, -0.035)
		else: # картинка сбоку: пламя растёт слева направо, поэтому её ось X смотрит вперёд
			petal.transform = Transform3D(Basis(Vector3(0, 0, -1), Vector3(0, 1, 0) if i == 1 else Vector3(1, 0, 0), Vector3(1, 0, 0) if i == 1 else Vector3(0, -1, 0)), Vector3(0, 0, -0.13))
		_fire.add_child(petal)
		_petals.append(petal)

func presence() -> float:
	return smoothstep(0.05, 0.6, _up)

func hold_transform() -> Transform3D:
	return transform

func give(rounds: int) -> void:
	owned = true
	mag = mini(rounds, MAG)
	reserve += rounds - mag
	_locked = mag == 0
	draw(true)
	changed.emit()

func add_rounds(count: int) -> void:
	reserve += count
	changed.emit()

func draw(on: bool) -> void:
	if not owned or drawn == on:
		return
	drawn = on
	busy = 0.45
	aiming = false
	reloading = false
	_stage = 0
	_locked = mag == 0
	_put_magazine(0.0)
	if on:
		_play("svist", -14.0)
	hands.carry(on)
	changed.emit()

func can_fire() -> bool:
	return drawn and _up > 0.85 and busy <= 0.0 and _cool <= 0.0 and _wall < 0.6

func pull() -> void:
	if not can_fire():
		return
	if mag <= 0:
		trigger_pull = 1.0
		_cool = 0.3
		_cocked = false
		_play("osechka", -4.0)
		if reserve > 0:
			reload()
		return
	mag -= 1
	_cool = 0.17
	_hot = 0.7
	_heat = minf(_heat + 1.0, 3.0)
	trigger_pull = 1.0
	_kick_speed += lerpf(9.5, 6.5, aim)
	_back_speed += lerpf(1.55, 1.15, aim)
	_twist_speed += Vector2(randf_range(-1.5, 1.1), randf_range(-2.6, 0.9)) * lerpf(1.0, 0.5, aim)
	_punch = 1.0
	_slide = 1.0
	_cocked = true
	_locked = mag == 0
	_flash_time = 0.042
	_shots += 1
	_burn()
	_play("vystrel_%d" % randi_range(1, 3), 2.0, randf_range(0.96, 1.04))
	_eject()
	player.kick(Vector2(randf_range(-0.006, 0.006), lerpf(0.030, 0.020, aim)))
	player.shake(0.30)
	player.noise.emit(player.global_position, 60.0)
	O4Save.stats.shots += 1
	_bullet()
	fired.emit()
	changed.emit()

func _burn() -> void:
	var turn := randf() * 97.0
	for petal in _petals:
		petal.set_instance_shader_parameter("turn", turn)
	_fire.scale = Vector3.ONE * randf_range(0.80, 1.20)
	_fire.rotation.z = randf_range(-0.6, 0.6)
	_smoke[_shots % _smoke.size()].restart()

func reload() -> void:
	if reloading or not drawn or mag >= MAG or reserve <= 0 or busy > 0.0:
		return
	reloading = true
	aiming = false
	busy = RELOAD
	_stage = 0
	player.noise.emit(player.global_position, 3.5)

func _bullet() -> void:
	var from := hands.camera.global_position
	var spread := lerpf(0.030, 0.0045, aim) + player.velocity.length() * 0.004
	var angle := randf() * TAU
	var off := sqrt(randf()) * spread
	var forward := (-hands.camera.global_basis.z + hands.camera.global_basis.x * cos(angle) * off + hands.camera.global_basis.y * sin(angle) * off).normalized()
	var query := PhysicsRayQueryParameters3D.create(from, from + forward * 70.0, 1 | HIT_LAYER | Debris.LAYER, [player.get_rid()])
	query.collide_with_areas = true
	var hit := player.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return
	var monster: O4Monster = hit.collider.get_meta("monster") if hit.collider.has_meta("monster") else null
	if monster:
		O4Save.stats.hits += 1
		monster.wound(DAMAGE * float(hit.collider.get_meta("weight", 1.0)), hit.position, forward, String(hit.collider.get_meta("bone", "Chest")))
	elif hit.collider is RigidBody3D and hit.collider.collision_layer & Debris.LAYER: # банка или бутылка отлетает от пули
		var thing := hit.collider as RigidBody3D
		thing.sleeping = false
		thing.apply_impulse((forward + Vector3.UP * 0.35) * thing.mass * 7.0, hit.position - thing.global_position)
		O4Fx.burst(player.get_parent(), hit.position, hit.normal, O4Fx.sparks(12, 0.3, 4.0, 0.04))
		O4Audio.at(thing, "gilza_1", 5.0, 0.0, 0.6, player.indoors())
	else:
		O4Fx.impact(player.get_parent(), hit.position, hit.normal, player.surface_kind(hit.collider, hit.position))

## Гильза вылетает вправо-вверх, кувыркается, звенит и остаётся лежать.
func _eject() -> void:
	var at := global_transform * _rest["Casing"] as Transform3D
	at.origin += global_basis * (PORT - _rest["Casing"] * (_parts["Casing"].mesh as Mesh).get_aabb().get_center())
	var speed := global_basis * Vector3(randf_range(1.5, 2.3), randf_range(1.5, 2.2), randf_range(0.3, 0.9)) + player.velocity
	var spin := global_basis * Vector3(randf_range(-14, 14), randf_range(16, 34), randf_range(-14, 14))
	Debris.toss(player.get_parent(), _parts["Casing"].mesh, O4Pickup.look("pistol"), at, speed, spin, {"form": "tube", "mass": 0.012, "bounce": 0.46, "grip": 0.45, "life": 70.0, "sounds": SHELL, "loud": -7.0})

## Пустой магазин падает под ноги.
func _drop_magazine() -> void:
	var part: MeshInstance3D = _parts["Magazine"]
	Debris.toss(player.get_parent(), part.mesh, O4Pickup.look("pistol"), part.global_transform, global_basis * Vector3(-0.15, -1.1, 0.25) + player.velocity, global_basis * Vector3(randf_range(1, 4), randf_range(-2, 2), randf_range(-3, 3)), {"mass": 0.07, "bounce": 0.16, "grip": 0.7, "life": 90.0, "sounds": SHELL, "loud": 0.0, "pitch": 0.52, "shadow": true, "heavy": 1.4})

func _play(what: String, volume := 0.0, pitch := 1.0) -> void:
	var voice := O4Audio.at(self, what, 14.0, volume, pitch, player.indoors())
	if voice:
		voice.max_distance = 200.0

## Вызывает O4Hands каждый кадр, перед тем как поставить кисть.
func tick(delta: float) -> void:
	_time += delta
	busy = maxf(busy - delta, 0.0)
	_cool = maxf(_cool - delta, 0.0)
	_hot = maxf(_hot - delta, 0.0)
	_heat = maxf(_heat - delta * 0.7, 0.0)
	trigger_pull = move_toward(trigger_pull, 0.0, delta * 7.0)
	var ready := drawn and hands.settled()
	_up = move_toward(_up, 1.0 if ready else 0.0, delta * (3.2 if ready else 4.5))
	visible = _up > 0.01 and owned
	aim = lerpf(aim, 1.0 if aiming and drawn and not reloading and busy <= 0.0 else 0.0, 1.0 - exp(-13.0 * delta))
	_springs(delta)
	_slide = move_toward(_slide, 0.0, delta * 17.0)
	_look_wall(delta)
	_zoom(delta)
	var place := HIP.lerp(AIM, aim)
	var turn := Vector3(0.0, lerpf(0.045, 0.0, aim), lerpf(0.03, 0.0, aim))
	if reloading:
		_reload_step(delta)
	else:
		_sway = _sway.lerp(Vector3.ZERO, 1.0 - exp(-9.0 * delta))
		_left = _left.lerp(Vector3.ZERO, 1.0 - exp(-7.0 * delta))
	hands.reach = _left if hands.mirrored else Vector3.ZERO
	place += _sway
	turn += Vector3(_sway.x * -4.0, _sway.x * 2.2, _sway.x * 9.0)
	# дыхание: стволом водит чуть-чуть, а запыхавшись — заметно
	var tired := 1.0 - player.stamina
	var breath := lerpf(1.0, 0.22, aim) * (1.0 + tired * 1.8)
	place += Vector3(sin(_time * 0.83) * 0.0013, sin(_time * (1.55 + tired * 2.2)) * 0.0021, 0.0) * breath
	turn += Vector3(sin(_time * (1.55 + tired * 2.2) + 0.6) * 0.0065, sin(_time * 0.71) * 0.006, sin(_time * 0.59) * 0.008) * breath
	# на бегу ствол опущен и отведён, после выстрела сразу возвращается
	_sprint = lerpf(_sprint, hands.running() if _hot <= 0.0 and not reloading else 0.0, 1.0 - exp(-8.0 * delta))
	place += Vector3(-0.030, -0.030, 0.035) * _sprint
	turn += Vector3(-0.20, 0.42, 0.16) * _sprint
	place = place.lerp(Vector3(place.x, place.y - 0.02, place.z + 0.16), _wall)
	turn.x += _wall * 0.9
	place += Vector3(_twist.x * -0.05, _kick * 0.050, _kick * 0.10 + _back)
	turn += Vector3(_kick * 1.05, _twist.x, _twist.y)
	var rise := smoothstep(0.0, 1.0, _up)
	place = LOW.lerp(place, rise)
	turn.x -= (1.0 - rise) * 0.9
	turn += _lag * (1.0 - 0.9 * aim)
	transform = hands.camera.transform * hands.sway * Transform3D(Basis.from_euler(turn), place)
	_move_parts(delta)
	_shine(delta)

func _springs(delta: float) -> void:
	var parts := maxi(1, ceili(delta / 0.006)) # пружины считаем мелкими шагами: при низкой частоте кадров они бы разлетелись
	var bit := delta / parts
	for i in parts:
		_kick_speed += (-_kick * 260.0 - _kick_speed * 24.0) * bit
		_kick += _kick_speed * bit
		_back_speed += (-_back * 900.0 - _back_speed * 38.0) * bit
		_back += _back_speed * bit
		_twist_speed += (-_twist * 300.0 - _twist_speed * 22.0) * bit
		_twist += _twist_speed * bit
		_lag_speed += ((hands.bend() * 0.55 - _lag) * 70.0 - _lag_speed * 10.5) * bit
		_lag += _lag_speed * bit

## В прицеле мир ближе; на выстреле картинку на миг толкает.
func _zoom(delta: float) -> void:
	_punch = maxf(_punch - delta * 9.0, 0.0)
	hands.camera.fov = lerpf(_fov, _fov - 13.0, smoothstep(0.0, 1.0, aim)) + _punch * _punch * 1.5

## Затвор, спуск, курок, патрон: всё ходит отдельно.
func _move_parts(delta: float) -> void:
	var back := maxf(_slide, 1.0 if _locked and owned else 0.0)
	back = minf(back * 1.35, 1.0) # доля секунды затвор стоит в крайнем положении
	_shift("Slide", Vector3(0, 0, back * TRAVEL))
	_turn_part("Trigger", Vector3(deg_to_rad(18.0) * trigger_pull, 0, 0))
	var goal := COCKED if _cocked else trigger_pull * 0.35
	if back > 0.3:
		goal = COCKED * 1.22 # затвор отжимает курок
	_hammer = move_toward(_hammer, goal, delta * 40.0)
	_turn_part("Hammer", Vector3(_hammer, 0, 0))

func _shine(delta: float) -> void:
	var burning := _flash_time > 0.0 # гасим после показа: вспышка видна хотя бы один кадр при любой частоте
	_fire.visible = burning
	_flash.light_energy = 5.2 if burning else move_toward(_flash.light_energy, 0.0, delta * 130.0)
	_flash.visible = _flash.light_energy > 0.01
	_flash_time -= delta
	var warm := _heat > 0.15 and _cool < 0.05 and visible
	if warm != _wisp.emitting:
		_wisp.emitting = warm
	_wisp.amount_ratio = clampf(_heat * 0.6, 0.1, 1.0)

func _shift(what: String, by: Vector3) -> void:
	_parts[what].transform = _rest[what].translated_local(by)

func _turn_part(what: String, by: Vector3) -> void:
	_parts[what].transform = _rest[what] * Transform3D(Basis.from_euler(by), Vector3.ZERO)

## Магазин и патроны в нём ходят вместе: out 0 — на месте, 1 — снаружи.
func _put_magazine(out: float, shown := true, full := false) -> void:
	for what: String in ["Magazine", "Ammo"]:
		if _parts.has(what):
			_shift(what, Vector3(0, -0.150 * out, 0.042 * out))
			_parts[what].visible = shown and (what == "Magazine" or mag > 0 or full)

## Перезарядка: пистолет к себе и набок, старый магазин вон, рука с фонарём приносит новый, затвор срывается с задержки.
func _reload_step(delta: float) -> void:
	var t := RELOAD - busy
	var tilt := Vector3(-0.050, -0.012, 0.060) if t < 1.12 else Vector3.ZERO
	_sway = _sway.lerp(tilt, 1.0 - exp(-8.5 * delta))
	var goal := Vector3.ZERO
	if t > 0.10 and t < 0.50:
		goal = Vector3(0.05, -0.20, 0.10) # к карману
	elif t >= 0.50 and t < 0.98:
		goal = Vector3(0.150, -0.085, 0.050) # к рукоятке
	_left = _left.lerp(goal, 1.0 - exp(-9.0 * delta))
	if t < 0.62:
		var out := smoothstep(0.17, 0.34, t)
		_put_magazine(out * out, out < 0.98 and _stage < 2)
	else:
		var into := smoothstep(0.62, 0.88, t)
		_put_magazine(1.0 - into * into * (3.0 - 2.0 * into), true, true)
	if _stage == 0 and t > 0.17:
		_stage = 1
		_play("magazin_von", -5.0)
	elif _stage == 1 and t > 0.31:
		_stage = 2
		if mag == 0: # полупустой магазин уходит в карман, пустой падает на землю
			_drop_magazine()
	elif _stage == 2 and t > 0.86:
		_stage = 3
		_kick_speed += 1.6 # удар ладонью снизу
		_back_speed -= 0.25
		_play("magazin_vnutr", -4.0)
	elif _stage == 3 and t > 1.28:
		_stage = 4
		if _locked: # затвор срывается вперёд
			_locked = false
			_slide = 0.75
			_kick_speed -= 2.2
			_back_speed -= 0.45
		else:
			_slide = 1.0
		_cocked = true
		_play("zatvor", -4.0)
		var need := mini(MAG - mag, reserve)
		mag += need
		reserve -= need
		changed.emit()
	if busy <= 0.0:
		reloading = false
		_put_magazine(0.0)

## У самой стены ствол поднимается, чтобы не протыкать её.
func _look_wall(delta: float) -> void:
	var from := hands.camera.global_position
	var hit := player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from - hands.camera.global_basis.z * 0.75, 1, [player.get_rid()]))
	var near := 1.0 - smoothstep(0.42, 0.72, from.distance_to(hit.position)) if hit else 0.0
	_wall = lerpf(_wall, near, 1.0 - exp(-12.0 * delta))
