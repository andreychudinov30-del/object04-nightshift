class_name O4Monster
extends Node3D
## Чудовище, которое охотится. Ходит по навигационной сетке, выбивает закрытые двери, бьёт и убивает.
## hunched — слепой, идёт на звук; whiteface — движется, только пока на него не смотрят;
## babadook — гонится из темноты, луч его замедляет и прогоняет; scp096 — гонится, пока не догонит.

signal noticed(who: O4Monster)
signal struck(who: O4Monster)
signal dead(who: O4Monster)
signal vanished(who: O4Monster)

const KINDS := {
	"hunched": {"health": 110.0, "damage": 35.0, "reach": 1.7, "speed": 4.05, "pace": 1.3, "tall": 1.62, "idle": "hun_idle", "walk": "hun_walk", "run": "hun_rush", "attack": "hun_attack_start", "lunge": 0.46, "voice": "hun_dyh", "loud": -7.0, "stride": 1.35},
	"whiteface": {"health": 60.0, "damage": 45.0, "reach": 1.3, "speed": 3.3, "pace": 3.3, "tall": 1.72, "idle": "wht_stare", "walk": "wht_walk", "run": "wht_rush", "attack": "wht_attack_start", "lunge": 0.40, "voice": "wht_shepot", "loud": -8.0, "stride": 1.1},
	"babadook": {"health": 150.0, "damage": 45.0, "reach": 1.4, "speed": 3.7, "pace": 1.5, "tall": 2.0, "idle": "bab_doorway_still", "walk": "bab_walk", "run": "bab_rush", "attack": "bab_attack_start", "lunge": 0.5, "voice": "", "loud": -8.0, "stride": 1.0},
	"scp096": {"health": 99999.0, "damage": 500.0, "reach": 1.35, "speed": 6.7, "pace": 6.7, "tall": 1.9, "idle": "scp_stand_cry", "walk": "scp_walk", "run": "scp_rush", "attack": "scp_rush", "lunge": 0.05, "voice": "scp_krik", "loud": 0.0, "stride": 1.9},
}

@export var kind := "hunched"
@export var leash := AABB() ## его участок: тут он живёт и сюда возвращается; в погоне выходит за край. Пустой — вся карта
@export var ear := 1.0 ## острота слуха
@export var patrol: PackedVector3Array = [] ## по этим точкам ходит, пока спокоен
var speed := 0.0
var health := 100.0
var state := "idle"
var player: O4Player
var actor: Node3D
var interest := Vector3.ZERO ## последнее место, где был звук
var awake := true
var stare_limit := 7.0 ## сколько секунд взгляда выдерживает Белолицый
var returns := true ## Белолицый возвращается после исчезновения
var fury := 1.0
var patience := 12.0 ## сколько секунд Бабадук стоит в темноте, прежде чем броситься
var nerve := 2.0 ## сколько секунд луча он выдерживает
var life := 0.0 ## через сколько секунд отступит сам; 0 — не отступает

static var fires: Array[Callable] = [] ## огонь и прожекторы: func(место) -> bool, светло ли там. В свет Бабадук не идёт

var _of: Dictionary
var _time := 0.0 ## время в текущем состоянии
var _map: RID
var legs: O4Legs
var _blows := 0
var _blow_time := 0.0
var _after := "chase" ## чем он был занят, когда упёрся в дверь
var _vain := 0.0 ## сколько секунд не может дотянуться до игрока
var _rounds := 0
var _pause := 0.0
var _leaving := false ## сюжету больше не нужен: исчезнет, как только на него не смотрят
var _flinch := 0.0
var _hit_done := false
var _post := 0
var _walked := 0.0
var _voice: AudioStreamPlayer3D
var _moan := 3.0
var _seen := 0.0
var _unseen := 0.0
var _looked := false ## уже проверил, не перегородил ли проход
var _turns := 0
var _scared_once := false
var _struck := false
var _calm := 0.0 ## сколько секунд Сутулого никто не тревожил
var _areas: Array[Area3D] = []
var body: O4Body ## суставы: тело падает само
var flinch: O4Flinch ## вздрагивает от пули
var _pushed := Vector3.ZERO ## пуля толкает назад, м/с
var _limp := 0.0 ## столько секунд хромает
var _was := Vector3.ZERO
var _moving := Vector3.ZERO ## с какой скоростью бежит на самом деле
var _gait := 0.0 ## разгоняется и тормозит не сразу: тело тяжёлое
var _gait_at := 0.0

func _ready() -> void:
	add_to_group("hunters")
	_of = KINDS[kind]
	health = _of.health
	if speed <= 0.0:
		speed = _of.speed
	if actor == null:
		actor = load("res://characters/%s.tscn" % kind).instantiate()
		add_child(actor)
	O4Torch.claim(actor)
	player = get_tree().get_first_node_in_group("player")
	_map = get_world_3d().navigation_map
	legs = O4Legs.new(self)
	_make_body()
	if _of.voice != "":
		_voice = AudioStreamPlayer3D.new()
		_voice.stream = O4Audio.take(_of.voice, true)
		_voice.unit_size = 14.0 if kind == "scp096" else 4.5
		_voice.volume_db = _of.loud
		_voice.max_distance = 90.0 if kind == "scp096" else 34.0
		_voice.position.y = 1.5
		_voice.pitch_scale = randf_range(0.92, 1.06)
		_voice.bus = &"World"
		add_child(_voice)
		_voice.play(randf() * 2.0)
	_play("hun_lean" if state == "lean" else _of.idle, 0.0)

## Тело для пуль: голова, корпус, руки и ноги. Лежит на своём слое, игроку пройти не мешает.
## Кость, до какой кости тянется, радиус, доля урона.
const FLESH := [["Head", "", 0.19, 2.3], ["Chest", "up", 0.25, 1.0], ["Hips", "up", 0.21, 0.8],
	["LeftUpperArm", "LeftLowerArm", 0.075, 0.7], ["RightUpperArm", "RightLowerArm", 0.075, 0.7], ["LeftLowerArm", "LeftHand", 0.07, 0.6], ["RightLowerArm", "RightHand", 0.07, 0.6],
	["LeftUpperLeg", "LeftLowerLeg", 0.105, 0.7], ["RightUpperLeg", "RightLowerLeg", 0.105, 0.7], ["LeftLowerLeg", "LeftFoot", 0.085, 0.6], ["RightLowerLeg", "RightFoot", 0.085, 0.6]]

func _make_body() -> void:
	var skeleton := actor.find_child("Skeleton3D", true, false) as Skeleton3D
	if skeleton == null:
		return
	var weight: SkeletonModifier3D = (load("res://level1/scripts/o4_weight.gd") as GDScript).new()
	weight.name = "Weight"
	skeleton.add_child(weight)
	weight.setup(self, skeleton)
	flinch = O4Flinch.new()
	flinch.name = "Flinch"
	skeleton.add_child(flinch)
	flinch.setup(skeleton)
	if kind != "scp096":
		body = O4Body.new()
		body.name = "Body"
		skeleton.add_child(body)
		body.setup(skeleton)
		for what: String in body.bones:
			body.bones[what].set_meta("monster", self)
			body.bones[what].set_meta("bone", what)
	for part: Array in FLESH:
		var bone := skeleton.find_bone(part[0])
		if bone < 0:
			continue
		var hold := BoneAttachment3D.new()
		hold.bone_name = part[0]
		skeleton.add_child(hold)
		var area := Area3D.new()
		area.collision_layer = O4Gun.HIT_LAYER
		area.collision_mask = 0
		area.monitoring = false
		var shape := CollisionShape3D.new()
		if part[1] == "":
			var ball := SphereShape3D.new()
			ball.radius = part[2]
			shape.shape = ball
			shape.position.y = 0.09
		else:
			var capsule := CapsuleShape3D.new()
			capsule.radius = part[2]
			capsule.height = 0.75 if part[0] == "Chest" else 0.5
			shape.shape = capsule
			if part[1] != "up":
				var along := (skeleton.get_bone_global_rest(bone).affine_inverse() * skeleton.get_bone_global_rest(skeleton.find_bone(part[1])).origin)
				capsule.height = along.length() + part[2]
				var side := along.normalized().cross(Vector3.RIGHT if absf(along.normalized().x) < 0.8 else Vector3.UP).normalized()
				shape.transform = Transform3D(Basis(along.normalized().cross(side), along.normalized(), side), along * 0.5)
		area.add_child(shape)
		area.set_meta("monster", self)
		area.set_meta("weight", part[3])
		area.set_meta("bone", part[0])
		hold.add_child(area)
		_areas.append(area)

func _become(what: String) -> void:
	_looked = false
	state = what
	_time = 0.0
	_hit_done = false

func _play(clip: String, blend := 0.25, rate := 1.0) -> void:
	if actor.player and actor.player.has_animation(clip):
		if actor.player.current_animation != clip or blend == 0.0:
			actor.play(clip, blend)
		actor.player.speed_scale = rate

## Настоящая скорость, м/с.
func pace() -> Vector3: return _moving

func _pace_clip(clip: String, now: float) -> void:
	_play(clip, 0.22)
	now = clampf(_gait + 0.4, now * 0.45, now)
	var own: float = actor.clip_speed()
	actor.player.speed_scale = clampf(now / own, 0.4, 2.6) if own > 0.0 else 1.0

func say(what: String, size := 7.0, volume := 0.0) -> void:
	var voice := O4Audio.at(self, what, size, volume, randf_range(0.93, 1.07), player.indoors() if player else false)
	if voice:
		voice.position.y = 1.5

func to_player() -> float:
	return global_position.distance_to(player.global_position)

func eyes() -> Vector3:
	if state in ["dead", "fallen"] and body and body.falling:
		return body.middle() + Vector3.UP * 0.35
	return global_position + Vector3.UP * float(_of.tall)

## Нет ли между точками стены или закрытой двери.
func clear(from: Vector3, to: Vector3) -> bool:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1, [player.get_rid()])).is_empty()

func sees_player() -> bool:
	return clear(eyes(), player.camera.global_position)

func _physics_process(delta: float) -> void:
	if player == null or not awake:
		return
	_time += delta
	_flinch -= delta
	if state == "dead":
		_sink(delta)
		return
	if state == "fallen": # упал замертво, но это не конец: растворится и вернётся
		if _time > 2.1 or (_time > 1.1 and body and body.asleep):
			vanish()
		return
	if _pushed.length() > 0.05:
		legs.step(_pushed.normalized(), _pushed.length() * delta, 0.05)
		_pushed = _pushed.lerp(Vector3.ZERO, 1.0 - exp(-7.0 * delta))
	_limp -= delta
	_moving = _moving.lerp((global_position - _was) / maxf(delta, 0.001) if _was.distance_to(global_position) < 0.6 else Vector3.ZERO, 0.35)
	_was = global_position
	if _leaving and to_player() > 5.0 and not watched(false):
		queue_free()
		return
	match kind:
		"whiteface":
			_white(delta)
		"babadook":
			_dark(delta)
		"scp096":
			_furious(delta)
		_:
			_hunt(delta)

## Идёт ли охота: по этому включается музыка погони.
func hunting() -> bool:
	if kind == "hunched":
		return state in ["notice", "chase", "prowl", "attack", "stun"] or (state == "door" and _after in ["chase", "prowl"])
	if kind == "whiteface":
		return state in ["stalk", "attack", "door"] and to_player() < 12.0 and _unseen > 0.0
	if kind == "babadook":
		return state in ["notice", "chase", "attack", "door"]
	return state != "dead"

## Последний миг: чудовище оказывается прямо перед лицом игрока.
func take(who: O4Player) -> void:
	awake = false
	visible = true
	who.hands.torch.grab = true
	var ahead := -who.global_basis.z
	var to := _flat(global_position - who.global_position)
	if to.length() > 0.2:
		ahead = to.normalized()
	global_position = who.global_position + ahead * 0.95
	rotation.y = atan2(-ahead.x, -ahead.z)
	_play(_of.attack, 0.05, 0.75)
	say({"hunched": "hun_ataka", "whiteface": "wht_krik", "babadook": "bab_krik", "scp096": "scp_krik"}[kind], 12.0, 3.0)

## Сюжету он больше не нужен. Уходит, но не на глазах у игрока.
func dismiss() -> void:
	returns = false
	if state in ["dead", "away"] or not visible or not watched(false):
		queue_free()
	else:
		_leaving = true

## ---------- ходьба ----------

func _go_nowhere() -> void:
	legs.forget()
	_vain = 0.0

## Шаг к цели. Возвращает true, когда дошёл или дальше пути нет.
func _advance(goal: Vector3, now: float, delta: float) -> bool:
	var was := global_position
	var clock := Time.get_ticks_msec() * 0.001
	if clock - _gait_at > 0.25: # стоял: разгон с места
		_gait = 0.0
	_gait_at = clock
	_gait = move_toward(_gait, now, delta * (8.5 if now > _gait else 13.0))
	now = maxf(_gait, minf(now, 0.6))
	if _limp > 0.0: # подстреленная нога подворачивается
		now *= 0.58 + 0.16 * sin(_time * 9.0)
	var how := legs.go(goal, now, delta)
	if how == O4Legs.DOOR:
		_after = state
		_blows = 0
		_blow_time = 0.0
		_become("door")
		return false
	if how == O4Legs.LOST: # выбраться не вышло: пропадает и заходит с другой стороны
		_lost()
		return true
	_walked_from(was, now, delta)
	return how != O4Legs.GOING

func _walked_from(was: Vector3, now: float, delta: float) -> void:
	_ground(delta)
	var gone := _flat(global_position - was)
	if gone.length() < 0.0005:
		return
	_turn_to(gone.normalized(), delta, 9.0)
	_walked += gone.length()
	if _walked > float(_of.stride) * (0.55 if now < 2.0 else 1.0):
		_walked = 0.0
		_footfall(now)

## Игрок стоит там, куда проходы не ведут (ящик, край обрыва): последние шаги напрямик.
func _reach_out(now: float, delta: float) -> void:
	var to := _flat(player.global_position - global_position)
	if to.length() < 0.55:
		return
	var chest := global_position + Vector3.UP * 0.8
	if clear(chest, chest + to.normalized() * 0.65):
		var was := global_position
		legs.step(to.normalized(), now * delta, 1.2)
		_walked_from(was, now, delta)
	else:
		_turn_to(to.normalized(), delta, 6.0)

## До игрока по земле. На ящике или ступенях он всё равно рядом.
func _near() -> float:
	var to := player.global_position - global_position
	return _flat(to).length() if absf(to.y) < 1.9 else to.length()

func _lost() -> void:
	var spot := O4Lair.find(name, player, player.global_position, {"box": leash, "least": 11.0, "most": 34.0, "wide": 10.0})
	if kind != "hunched" and kind != "scp096" and not _leaving:
		vanish()
		return
	if spot != Vector3.INF and not watched(false):
		global_position = spot
		_ground(1.0)
	if kind == "hunched":
		_seek(global_position)
	else:
		legs.forget()

func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)

func _ground(delta: float) -> void:
	var from := global_position + Vector3.UP * 0.9
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 2.6, 1, [player.get_rid()]))
	if hit:
		global_position.y = lerpf(global_position.y, hit.position.y, 1.0 - exp(-16.0 * delta))

func _turn_to(dir: Vector3, delta: float, rate: float) -> void:
	if dir.length() > 0.01:
		rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), 1.0 - exp(-rate * delta))

func _footfall(now: float) -> void:
	var near := to_player()
	if near > 30.0:
		return
	if kind == "whiteface":
		O4Audio.at(self, "wht_sdvig", 5.0, -9.0, randf_range(0.8, 1.2), player.indoors())
		return
	O4Audio.at(self, "shag_monstr_%d" % randi_range(1, 4), 6.5 if now > 2.0 else 4.0, -1.0 if now > 2.0 else -8.0, randf_range(0.88, 1.12), player.indoors())
	if now > 2.0 and near < 7.0:
		player.shake(0.28 * (1.0 - near / 7.0))

## ---------- двери ----------

## В погоне ломится: удары, потом дверь распахивается. Спокойный — медленно открывает. Запертую оставляет и идёт в обход.
func _open_door(delta: float) -> void:
	var door := legs.door
	if door == null or absf(door.angle) > 25.0:
		legs.door = null
		_become(_after)
		return
	var middle := door.global_transform * Vector3(door.width * 0.5, 0, 0)
	var side := door.to_local(global_position).z
	var out := 1.0 if side > 0.0 else -1.0
	_turn_to(_flat(middle - global_position).normalized(), delta, 10.0)
	if absf(side) > 0.8: # подойти вплотную
		legs.step(_flat(middle - global_position).normalized(), 1.6 * delta, 0.05)
		_ground(delta)
	var stays := door.locked or not door.monsters
	if kind == "babadook": # он не ломится: дверь перед ним медленно отворяется сама
		if stays:
			vanish()
		elif _blows == 0:
			_blows = 1
			door.open(out, 1.7)
			_play(_of.idle, 0.3)
			say("bab_stuk", 7.0, -2.0)
		elif _time > 4.0:
			_quit_door(door)
		return
	if not _after in ["chase", "stalk", "prowl"] and kind != "scp096": # никого не ищет: просто открывает
		_play(_of.idle, 0.3)
		if stays:
			_quit_door(door)
		elif _time > 0.5 and _blows == 0:
			_blows = 1
			door.open(out, 1.2)
		elif _time > 4.0:
			_quit_door(door)
		return
	_blow_time -= delta
	if _blow_time > 0.0:
		return
	var need := 0 if kind == "scp096" else 2
	if _blows >= need and not stays:
		door.open(out, 0.14)
		O4Audio.at(door, "dver_vybita", 9.0, 2.0, randf_range(0.94, 1.04), player.indoors())
		if player.global_position.distance_to(middle) < 6.0:
			player.shake(0.8)
		legs.door = null
		_become("chase" if kind != "whiteface" else "stalk")
		return
	if _blows > 3:
		_quit_door(door)
		return
	_blows += 1
	_blow_time = 0.72
	_play(_of.attack, 0.08, 1.5)
	actor.player.seek(0.25, true)
	O4Audio.at(door, "udar_dver_%d" % randi_range(1, 3), 9.0, 1.0, randf_range(0.9, 1.08), player.indoors())
	if player.global_position.distance_to(middle) < 5.0:
		player.shake(0.45)
	var shiver := door.create_tween()
	shiver.tween_method(door._set_angle, door.angle, door.angle + 2.4, 0.04)
	shiver.tween_method(door._set_angle, door.angle + 2.4, door.angle, 0.10)

## Дверь не поддалась: отходит от неё, а не стоит на пороге.
func _quit_door(door: O4Door) -> void:
	legs.bar(door)
	if kind == "whiteface":
		vanish()
	else:
		_seek(global_position)

## ---------- Сутулый: слепой охотник ----------

## Сюда приходит любой шум игрока.
func hear(at: Vector3, radius: float) -> void:
	if kind != "hunched" or state in ["dead", "stun"] or not awake or _leaving:
		return
	if leash.has_volume() and not leash.grow(26.0).has_point(at):
		return
	var far := global_position.distance_to(at)
	var reach := radius * ear
	if far > reach or (far > reach * 0.62 and not clear(eyes(), at + Vector3.UP)):
		return
	interest = at
	if state in ["idle", "patrol", "search", "home", "lean"]:
		wake()
	elif state == "door":
		_after = "chase"

## Насторожился: короткий вскрик и бросок.
func wake() -> void:
	if state in ["notice", "chase", "prowl", "attack", "dead"]:
		return
	_become("notice")
	_play("hun_notice", 0.18, 1.7)
	actor.player.seek(1.15, true)
	say("hun_zamet", 11.0, 2.0)
	noticed.emit(self)

## Пока его не тревожат и не видят, Сутулый перебирается туда, где его не ждут.
func _wander(delta: float, near: float) -> void:
	_calm = _calm + delta if state in ["idle", "patrol", "home"] and near > 20.0 else 0.0
	if _calm < 24.0:
		return
	_calm = randf_range(-14.0, 0.0)
	if watched(false) or state == "home" and near < 26.0:
		return
	var spot := O4Lair.find(name, player, player.global_position - player.global_basis.z * 14.0, {"box": leash, "least": 15.0, "most": 34.0, "wide": 12.0})
	if spot != Vector3.INF:
		global_position = spot
		_ground(1.0)
		_go_nowhere()
		if patrol.size() > 0:
			patrol = PackedVector3Array([spot, NavigationServer3D.map_get_closest_point(_map, spot.lerp(player.global_position, 0.45))])
		_post = 1
		_become("idle")

func _hunt(delta: float) -> void:
	var near := _near()
	_wander(delta, near)
	_moan -= delta
	if _moan <= 0.0 and state != "attack":
		var angry := state in ["chase", "prowl", "door"]
		_moan = randf_range(1.6, 3.0) if angry else randf_range(3.5, 7.0)
		say("hun_ryk_%d" % randi_range(1, 3), 10.0 if angry else 6.0, 0.0 if angry else -6.0)
	match state:
		"lean":
			pass
		"idle":
			_play("hun_idle", 0.4)
			if _time > 0.5 and not _looked: # в проходе не стоит
				_looked = true
				if not legs.roomy(global_position) or legs.tight(global_position):
					_seek(global_position)
			elif patrol.size() > 0 and _time > 3.0:
				_become("patrol")
		"patrol":
			_pace_clip("hun_walk", 0.95)
			if _advance(patrol[_post % patrol.size()], 0.95, delta) or _time > 45.0:
				_post += 1
				legs.forget()
				_become("idle")
		"notice":
			_turn_to(_flat(interest - global_position), delta, 7.0)
			if _time > 1.15:
				_go_nowhere()
				_become("chase")
		"chase":
			_pace_clip("hun_rush", speed)
			if near < 2.6 and sees_player():
				interest = player.global_position
			if near < _of.reach and sees_player():
				_become("attack")
				_play("hun_attack_start", 0.1, 1.15)
				say("hun_ataka", 10.0, 2.0)
				return
			if _advance(interest, speed, delta) and state == "chase":
				if near < 3.4 and sees_player():
					interest = player.global_position
					_reach_out(speed, delta)
					_vain += delta
					if _vain > 1.4: # не достаёт: мечется вокруг, а не стоит столбом
						_vain = 0.0
						_rounds = 0
						_become("prowl")
				else:
					_seek(interest)
			else:
				_vain = maxf(_vain - delta, 0.0)
		"prowl":
			_pace_clip("hun_rush", speed)
			if near < _of.reach and sees_player():
				interest = player.global_position
				_become("chase")
			elif legs.goal == Vector3.INF or _advance(legs.goal, speed, delta) or _time > 2.6:
				_rounds += 1
				if _rounds > 4 or not state == "prowl":
					_seek(interest)
					return
				_time = 0.0
				var next := legs.aside(player.global_position, 1.2, 4.5)
				legs.forget()
				legs.goal = next
				if _rounds % 2 == 0:
					_become("chase")
		"attack":
			_swing(delta, near)
		"search": # потерял: принюхивается, бродит рядом с последним звуком
			if near < 1.5 and sees_player():
				interest = player.global_position
				wake()
			elif _pause > 0.0:
				_pause -= delta
				_play("hun_idle", 0.35)
			elif legs.goal == Vector3.INF:
				_sniff()
			else:
				_pace_clip("hun_walk", _of.pace)
				if (_advance(legs.goal, _of.pace, delta) or _time > 14.0) and state == "search":
					legs.forget()
					_pause = 2.0 if _turns == 1 else randf_range(0.5, 1.4)
		"home": # след потерян, участок остался позади: возвращается
			_pace_clip("hun_walk", _of.pace)
			if near > 24.0 and not watched(false):
				_calm = 24.0
			if _advance(_yard(), _of.pace, delta) and state == "home" or leash.has_point(global_position + Vector3.UP * 0.2) and legs.roomy(global_position, 3.0):
				_go_nowhere()
				_become("idle")
		"door":
			_open_door(delta)
		"stun":
			if _time > 0.62:
				_become("chase")
	if state in ["patrol", "search", "idle", "home"] and near < 1.35 and sees_player():
		interest = player.global_position
		wake()

## Куда теперь: сначала с прохода в сторону, потом по кругу возле последнего звука, потом домой.
func _sniff() -> void:
	if _turns >= 4:
		_go_nowhere()
		_become("home" if leash.has_volume() and not leash.has_point(global_position + Vector3.UP * 0.2) else "idle")
		return
	var next := Vector3.INF
	if _turns > 0:
		next = legs.aside(interest, 1.5, 6.5)
	elif not legs.roomy(global_position) or legs.tight(global_position):
		next = legs.aside(global_position, 1.0, 5.0, global_basis.z)
	_turns += 1
	_time = 0.0
	if next == Vector3.INF:
		_pause = 2.0 if _turns == 1 else 0.3
	else:
		legs.goal = next

## Ищет рядом с этим местом, отойдя от дверей.
func _seek(around: Vector3) -> void:
	interest = around
	_turns = 0
	_pause = 0.0
	_go_nowhere()
	_become("search")

## Ближайшее место на своём участке.
func _yard() -> Vector3:
	if patrol.size() > 0:
		return patrol[0]
	var inside := leash.grow(-1.5)
	return NavigationServer3D.map_get_closest_point(_map, global_position.clamp(inside.position, inside.end))

## Удар с выпадом. От него можно отскочить.
func _swing(delta: float, near: float) -> void:
	var when: float = _of.lunge
	if _time < when:
		_turn_to(_flat(player.global_position - global_position), delta, 8.0)
	elif _time < when + 0.16 and near > 0.75:
		var ahead := global_basis.z * 5.0 * delta
		if clear(eyes(), eyes() + ahead.normalized() * 0.6):
			legs.step(ahead.normalized(), ahead.length(), 0.9)
			_ground(delta)
	if _time > when + 0.08 and not _hit_done:
		_hit_done = true
		if near < float(_of.reach) + 0.35 and sees_player() and player.alive:
			O4Audio.at(player, "krov", 6.0, 0.0)
			player.hurt(_of.damage, global_position, kind)
			_struck = true
			struck.emit(self)
	if _time > when + 0.75:
		interest = player.global_position
		_go_nowhere()
		_become("chase")

## Пуля. Тело вздрагивает там, куда попали; голова больнее; от раны в ногу хромает.
func wound(amount: float, at: Vector3, along: Vector3, bone := "Chest") -> void:
	if state in ["dead", "fallen"]:
		O4Fx.blood(get_parent(), at, along)
		if body:
			body.push_at(bone, at, along * 30.0)
		return
	if flinch:
		flinch.kick(bone, along, 1.3 if bone == "Head" else 1.0)
	_pushed += _flat(along).normalized() * (1.9 if kind == "hunched" else 1.2)
	if kind in ["babadook", "scp096"]:
		O4Fx.burst(get_parent(), at, -along, O4Fx.puff(Color(0.01, 0.01, 0.012, 0.8), 10, 0.8, 0.05, 0.3, 1.2))
	else:
		O4Fx.blood(get_parent(), at, along)
	O4Audio.at(self, "pulya_telo", 6.0, 0.0, randf_range(0.9, 1.1), player.indoors())
	if kind == "scp096":
		return
	health -= amount
	if kind == "whiteface" or (kind == "babadook" and health <= 0.0):
		_collapse(bone, at, along)
		return
	if kind == "babadook":
		return
	if health <= 0.0:
		die(bone, at, along)
		return
	interest = player.global_position
	if bone.contains("Leg"):
		_limp = 4.5
	if state == "lean":
		wake()
	elif _flinch <= 0.0 and state != "notice":
		_flinch = 1.7
		_become("stun")
		_play("hun_hit", 0.06)
		say("hun_bol", 8.0, 0.0)
	elif state in ["idle", "patrol", "search", "home"]:
		wake()

## Тело отпускает мышцы: дальше его ведёт физика.
func _drop(bone: String, at: Vector3, along: Vector3, push: float) -> void:
	for area in _areas:
		area.collision_layer = 0
	if body == null:
		return
	actor.player.pause()
	body.fall(_moving.limit_length(4.5), bone, at, along * push)
	get_tree().create_timer(0.42).timeout.connect(func() -> void:
		if is_instance_valid(self) and state in ["dead", "fallen"]:
			O4Audio.at(self, "telo_upalo", 5.0, 0.0, randf_range(0.92, 1.08), player.indoors()))

## Белолицый и Бабадук падают как убитые, но тело тает.
func _collapse(bone: String, at: Vector3, along: Vector3) -> void:
	_become("fallen")
	if _voice:
		_voice.stop()
	say({"whiteface": "wht_krik", "babadook": "bab_krik"}[kind], 9.0, -2.0)
	_drop(bone, at, along, 46.0)

func die(bone := "Chest", at := Vector3.ZERO, along := Vector3.ZERO) -> void:
	_become("dead")
	O4Save.stats.kills += 1
	if _voice:
		_voice.stop()
	say("hun_smert", 9.0, 1.0)
	_drop(bone, at if at != Vector3.ZERO else eyes(), along, 46.0)
	dead.emit(self)

## Тело уходит в землю, когда на него не смотрят: утром там ничего нет.
func _sink(_delta: float) -> void:
	if body and body.asleep and not has_meta("pool"):
		set_meta("pool", true)
		O4Fx.pool(get_parent(), body.middle())
	if _time > 16.0 and (not watched(false) or _time > 75.0):
		O4Fx.vanish(get_parent(), body.middle() if body else global_position, 0.6)
		queue_free()

## ---------- Белолицый: ходит, пока не смотрят ----------

## Видит ли игрок чудовище: в кадре и без преграды. lit — считать только освещённое.
func watched(lit := true) -> bool:
	var camera := player.camera
	var to := eyes() - camera.global_position
	var far := to.length()
	if far < 0.6:
		return true
	if (-camera.global_basis.z).dot(to / far) < 0.62 or not (clear(camera.global_position, eyes()) or clear(camera.global_position, global_position + Vector3.UP * 0.9)):
		return false
	return not lit or player.torch_on or far < 3.0

func _white(delta: float) -> void:
	var near := _near()
	match state:
		"away": # выжидает и появляется там, куда игрок не смотрит
			if _time > fury and player.alive and not player.held:
				var spot := _hidden_spot(11.0, 19.0)
				if spot != Vector3.INF:
					global_position = spot
					_ground(1.0)
					visible = true
					_go_nowhere()
					_seen = 0.0
					if _voice:
						_voice.play()
					_become("idle")
				else:
					_time = fury - 1.5
		"idle":
			_become("stalk")
		"stalk":
			if player.reading:
				actor.player.speed_scale = 0.0
				return
			if watched():
				_seen += delta
				_unseen = 0.0
				actor.player.speed_scale = 0.0 # застывает в том движении, в котором его поймали
				_turn_to(_flat(player.global_position - global_position), delta, 1.2)
				if near < 3.4 and not _scared_once:
					_scared_once = true
					noticed.emit(self)
				if _seen > stare_limit:
					vanish()
				return
			_unseen += delta
			if _unseen < 0.12:
				return
			_pace_clip("wht_rush", speed)
			if near < _of.reach and clear(eyes(), player.camera.global_position):
				_become("attack")
				_play("wht_attack_start", 0.06, 1.2)
				say("wht_krik", 9.0, 0.0)
				return
			_close_in(speed, delta)
		"attack":
			_swing(delta, near)
			if state == "chase": # ударил — исчез
				vanish()
		"door":
			_open_door(delta)
		"chase":
			_become("stalk")
		_:
			_become("stalk")

func _hidden_spot(least: float, most: float) -> Vector3:
	for i in 14:
		var turn := randf() * TAU
		var far := randf_range(least, most)
		var spot := NavigationServer3D.map_get_closest_point(_map, player.global_position + Vector3(sin(turn), 0, cos(turn)) * far)
		if absf(spot.y - player.global_position.y) > 2.2 or spot.distance_to(player.global_position) < least * 0.7 or (leash.has_volume() and not leash.has_point(spot)):
			continue
		var to := (spot + Vector3.UP * 1.6 - player.camera.global_position)
		if (-player.camera.global_basis.z).dot(to.normalized()) > 0.5 and clear(player.camera.global_position, spot + Vector3.UP * 1.6):
			continue
		var way := NavigationServer3D.map_get_path(_map, spot, player.global_position, true)
		if way.size() > 1 and way[way.size() - 1].distance_to(player.global_position) < 1.5:
			return spot
	return Vector3.INF

func vanish() -> void:
	var down := state == "fallen" and body != null
	O4Fx.vanish(get_parent(), body.middle() - Vector3.UP * 0.3 if down else global_position, 0.8 if down else 1.8)
	O4Audio.at(player, "wht_ischez", 8.0, -4.0)
	vanished.emit(self)
	if _voice:
		_voice.stop()
	visible = false
	health = _of.health
	_go_nowhere()
	if down: # встанет в другом месте
		body.rise()
		for area in _areas:
			area.collision_layer = O4Gun.HIT_LAYER
		_play(_of.idle, 0.0)
	if returns:
		fury = randf_range(13.0, 22.0) if kind == "whiteface" else randf_range(11.0, 20.0)
		if down:
			fury += 8.0
		_become("away")
	else:
		queue_free()

## ---------- Бабадук: гонится из темноты, боится луча ----------

func in_beam() -> bool:
	if not player.torch_on or player.torch == null:
		return false
	var to := eyes() - player.torch.global_position
	return to.length() < 16.0 and (-player.torch.global_basis.z).dot(to.normalized()) > 0.88 and clear(player.torch.global_position, eyes())

func in_fire() -> bool:
	for fire in fires:
		if fire.is_valid() and fire.call(eyes()):
			return true
	return false

func _dark(delta: float) -> void:
	var near := _near()
	if player.reading and state != "attack": # пока игрок читает, никто не нападает
		actor.player.speed_scale = 0.0
		return
	if life > 0.0 and state != "attack":
		life -= delta
		if life <= 0.0:
			returns = false
			if state == "away":
				queue_free()
			else:
				vanish()
			return
	match state:
		"idle", "lurk": # стоит в темноте и ждёт: заметит сам, или его заметят
			_play("bab_doorway_still", 0.4)
			if in_beam():
				_seen += delta
			if _seen > 0.55 or near < 5.5 or (near < 13.0 and _time > 1.5 and sees_player()) or _time > patience:
				_strike_out()
		"notice": # стук, поворот головы, рывок
			_turn_to(_flat(player.global_position - global_position), delta, 5.0)
			if _time > 0.95:
				_become("chase")
				_go_nowhere()
		"attack":
			_swing(delta, near)
			if state == "chase" and _struck: # достал — растворяется и заходит с другой стороны
				_struck = false
				vanish()
		"door":
			_open_door(delta)
		"away":
			if _time > fury and player.alive and not player.held and not player.reading:
				var spot := O4Lair.find(name, player, player.global_position - player.global_basis.z * 8.0, {"box": leash, "least": 7.5, "most": 19.0, "open": 9.0})
				if spot == Vector3.INF:
					_time = fury - 2.0
					return
				global_position = spot
				_ground(1.0)
				visible = true
				_seen = 0.0
				_go_nowhere()
				_strike_out()
		_:
			var fire := in_fire()
			var lit := fire or in_beam()
			_seen = _seen + delta * (2.5 if fire else 1.0) if lit else maxf(_seen - delta * 0.35, 0.0)
			_moan -= delta
			if _moan <= 0.0:
				_moan = randf_range(2.0, 3.4)
				say("bab_hrip", 8.0, -5.0)
			if _seen > nerve: # свет его гонит, но не убивает
				say("bab_hrip", 9.0, 0.0)
				vanish()
				return
			var now := float(_of.pace) if lit else speed
			_pace_clip("bab_walk" if lit else "bab_rush", now)
			if near < _of.reach and sees_player():
				_become("attack")
				_play("bab_attack_start", 0.1)
				say("bab_krik", 10.0, 2.0)
				return
			_close_in(now, delta)

## Идёт прямо на игрока. Если пути к нему нет — пропадает и заходит с другой стороны.
func _close_in(now: float, delta: float) -> void:
	if not _advance(player.global_position, now, delta):
		_vain = maxf(_vain - delta, 0.0)
		return
	if not visible or state in ["door", "away"]:
		return
	_reach_out(now, delta)
	_vain += delta
	if _vain > 2.2 and kind != "scp096":
		_vain = 0.0
		vanish()

func _strike_out() -> void:
	_become("notice")
	_play("bab_head_turn", 0.15, 2.4)
	say("bab_stuk", 12.0, 2.0)
	noticed.emit(self)

## ---------- Скромник: не остановить ----------

func _furious(delta: float) -> void:
	var near := _near()
	if state == "door":
		_open_door(delta)
		return
	# догоняет быстро, а рядом чуть сбавляет: у бегущего игрока есть шанс
	var now := lerpf(4.55, speed, smoothstep(5.0, 13.0, near)) * fury
	_pace_clip("scp_rush", now)
	if near < _of.reach and player.alive:
		player.hurt(_of.damage, global_position, kind)
		struck.emit(self)
		return
	_close_in(now, delta)
	player.shake(0.35 * clampf(1.0 - near / 12.0, 0.0, 1.0))
