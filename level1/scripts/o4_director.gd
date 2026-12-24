class_name O4Director
extends Node
## Выводит персонажей на карту: игрок входит в зону — на точке события появляется персонаж.
## Чтобы ставить сцены самому, снимите enabled или удалите узел Director: точки и зоны продолжат работать.

signal staged(point: String, state: String) ## состояние: "появился", "ушёл", "исчез"

@export var enabled := true
@export var vanish_distance := 8.0 ## ближе этого двойники и Бабадук не подпускают
@export var solid := true ## тот, кто остаётся стоять, непроходим для игрока

const CAST := ["double", "technician", "babadook", "scp096", "duty_officer", "hunched", "whiteface"]
@onready var events: Node = $"../Events"
var done := {} ## сцены, которые уже сыграны
var _player: O4Player
var _keep: Array[Resource] = [] # держит модели в памяти, чтобы появление не дёргало кадр
var _loading: Array[String] = []
var _walks := {} # точка -> сколько метров осталось пройти
var _shy := {} # точка -> на каком расстоянии исчезнуть
var _alert := {} # точка -> [на каком расстоянии замечает игрока, клип, что играть потом]

func _ready() -> void:
	if not enabled:
		set_process(false)
		return
	var tier := "mobile" if OS.has_feature("mobile") else "pc"
	for who in CAST:
		var path := "res://characters/%s_%s.gltf" % [who, tier]
		if ResourceLoader.exists(path):
			_loading.append(path)
	_on("Z04_QuarterEntry", func() -> void: _leave("SCENE_Window_Figure"))
	_on("Z05_Bus", func() -> void: _walk("SCENE_Bus_Technician", 0.0, 27.0, 5.0))
	_on("Z08_DormCorridor", func() -> void:
		_appear("SCENE_Dorm_Babadook", vanish_distance)
		if _appear("SCENE_Kitchen_Sutuly", 2.3):
			_alert["SCENE_Kitchen_Sutuly"] = [4.6, "hun_notice", "hun_idle"])
	_on("Z13_Utility", _on_utility)
	_on("Z09_LandingWindow", func() -> void: _appear("SCENE_Gate_Technician"))
	_off("Z09_LandingWindow", func() -> void: _leave("SCENE_Gate_Technician"))
	for zone in ["Z15_Airlock", "Z16_Corridor", "Z17_Observation"]:
		_on(zone, func() -> void:
			_appear("SCENE_Chamber_Skromnik")
			_appear("SCENE_Dispatch_Duty", 0.0, true))
	_on("Z18_Dispatch", _on_dispatch)
	_off("Z18_Dispatch", func() -> void: _leave("SCENE_Corridor_Technician"))
	_appear.call_deferred("SCENE_Window_Figure")

## Монитор работает только от генератора, поэтому без питания сцена ждёт следующего захода.
func _on_dispatch() -> void:
	if get_parent().get("powered"):
		_walk("SCENE_Corridor_Technician", -11.0, 15.4)

## Белолицый выглядывает из-за косяка и замирает, пока к нему не подойдут.
func _on_utility() -> void:
	var place := _appear("SCENE_Utility_Belolicy", 2.0)
	if place == null:
		return
	await get_tree().create_timer(5.6).timeout # к этому мигу он выглянул и склонил голову
	if place.actor:
		place.actor.play("wht_peek_hold", 0.5)

func _on(zone: String, action: Callable) -> void:
	_zone(zone).entered.connect(func(player: O4Player) -> void:
		_player = player
		action.call())

func _off(zone: String, action: Callable) -> void:
	_zone(zone).left.connect(func(_who: O4Player) -> void: action.call())

func _zone(zone: String) -> O4Zone:
	return events.get_node(zone) as O4Zone

func _point(point: String) -> O4EventPoint:
	return events.get_node(point) as O4EventPoint

func _appear(point: String, shy := 0.0, body := false) -> O4EventPoint:
	if done.has(point):
		return null
	done[point] = true
	var place := _point(point)
	var actor := place.spawn()
	if actor == null:
		return null
	if shy > 0.0:
		_shy[point] = shy
	if body and solid:
		_make_solid(actor)
	staged.emit(point, "появился")
	return place

## Персонаж идёт по прямой: from — откуда начать относительно точки, length — сколько метров пройти.
func _walk(point: String, from: float, length: float, shy := 0.0) -> void:
	var place := _appear(point, shy)
	if place:
		place.actor.position = Vector3(0, 0, from)
		_walks[point] = length

func _leave(point: String, state := "ушёл") -> void:
	var place := _point(point)
	_walks.erase(point)
	_shy.erase(point)
	_alert.erase(point)
	if place.actor:
		place.clear()
		staged.emit(point, state)

## Фонарик мигает, и персонажа больше нет.
func _vanish(point: String) -> void:
	_shy.erase(point)
	_walks.erase(point)
	var lit := _player != null and _player.torch_on
	if lit:
		_player.set_torch(false)
	await get_tree().create_timer(0.16).timeout
	_leave(point, "исчез")
	await get_tree().create_timer(0.22).timeout
	if lit and is_instance_valid(_player):
		_player.set_torch(true)

func _make_solid(actor: Node3D) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.26
	capsule.height = 1.8
	shape.shape = capsule
	shape.position.y = 0.9
	body.add_child(shape)
	actor.add_child(body)

## Модели грузятся в фоне по одной: у них общие шейдеры, и параллельная загрузка изредка даёт сбой.
func _load_next() -> void:
	if _loading.is_empty():
		return
	var path := _loading[0]
	match ResourceLoader.load_threaded_get_status(path):
		ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			if ResourceLoader.load_threaded_request(path) != OK:
				_loading.pop_front()
		ResourceLoader.THREAD_LOAD_LOADED:
			_keep.append(ResourceLoader.load_threaded_get(path))
			_loading.pop_front()
		ResourceLoader.THREAD_LOAD_FAILED:
			_loading.pop_front()

func _exit_tree() -> void:
	if not _loading.is_empty() and ResourceLoader.load_threaded_get_status(_loading[0]) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		ResourceLoader.load_threaded_get(_loading[0]) # не бросать загрузку на полпути

func _process(delta: float) -> void:
	_load_next()
	for point: String in _walks.keys():
		var actor := _point(point).actor
		if actor == null:
			_walks.erase(point)
			continue
		var pace := 0.8
		if point == "SCENE_Bus_Technician": # торопится к арке, а если догоняют, спешит сильнее
			var gap: float = actor.global_position.distance_to(_player.global_position) if is_instance_valid(_player) else 99.0
			pace = remap(clampf(gap, 7.0, 16.0), 7.0, 16.0, 1.35, 1.0)
		if actor.clip_speed() > 0.0:
			actor.player.speed_scale = pace / actor.clip_speed() # ноги не скользят
		actor.position.z += pace * delta
		_walks[point] -= pace * delta
		if _walks[point] <= 0.0:
			_leave(point)
	if _player == null or not is_instance_valid(_player):
		return
	for point: String in _alert.keys(): # стоявший неподвижно замечает игрока, если между ними нет стены
		var watcher := _point(point).actor
		if watcher == null:
			_alert.erase(point)
		elif watcher.global_position.distance_to(_player.global_position) < _alert[point][0] and _sees(watcher):
			watcher.play(_alert[point][1], 0.35)
			watcher.player.queue(_alert[point][2])
			_alert.erase(point)
	for point: String in _shy.keys():
		var actor := _point(point).actor
		if actor and actor.global_position.distance_to(_player.global_position) < _shy[point]:
			_vanish(point)

func _sees(actor: Node3D) -> bool:
	var from := actor.global_position + Vector3.UP * 1.7
	var to := _player.global_position + Vector3.UP * 1.5
	var ray := PhysicsRayQueryParameters3D.create(from, to)
	ray.exclude = [_player.get_rid()]
	return get_viewport().world_3d.direct_space_state.intersect_ray(ray).is_empty()
