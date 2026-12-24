class_name O4Door
extends Node3D
## Дверь на петлях. Узел стоит в петле, створка (Leaf) тянется вдоль локальной оси +X.
## Открывается от игрока. Для сцен: open(), close(), slam(), lock(), unlock().

signal opened
signal closed
signal refused ## игрок дёрнул запертую дверь

@export var width := 0.9
@export var height := 2.05
@export var open_angle := 95.0
## Угол, с которым дверь стоит на старте: приоткрытая дверь зовёт заглянуть.
@export var start_angle := 0.0
@export var locked := false
@export var seconds := 1.15
@export var prompt := "Открыть"
@export var open_sound: AudioStream
@export var locked_sound: AudioStream

var monsters := true ## чудовища могут её открыть
var angle := 0.0
var _tween: Tween
var _voice: AudioStreamPlayer3D
@onready var leaf: AnimatableBody3D = $Leaf

func _ready() -> void:
	add_to_group("o4_doors")
	_set_angle(start_angle)
	_voice = AudioStreamPlayer3D.new()
	_voice.unit_size = 4.0
	_voice.max_distance = 30.0
	_voice.bus = &"World" if AudioServer.get_bus_index(&"World") >= 0 else &"Master"
	_voice.position = Vector3(width * 0.5, height * 0.5, 0.0)
	add_child(_voice)

func is_open() -> bool:
	return absf(angle) > 25.0

func wants_use() -> bool:
	return not locked and not is_open()

func get_prompt() -> String:
	return "Заперто" if locked else ("Закрыть" if is_open() else prompt)

func interact(who: Node3D) -> void:
	if locked:
		_say(locked_sound)
		refused.emit()
		return
	if is_open():
		close()
		return
	var side := to_local(who.global_position).z
	open(1.0 if side > 0.0 else -1.0)

func open(direction := 1.0, time := -1.0) -> void:
	_say(open_sound)
	_swing(open_angle * direction, seconds if time < 0.0 else time)
	opened.emit()

func close(time := -1.0) -> void:
	_say(open_sound)
	_swing(0.0, seconds if time < 0.0 else time)
	closed.emit()

func slam() -> void:
	close(0.16)

func lock() -> void:
	locked = true

func unlock() -> void:
	locked = false

func _swing(to: float, time: float) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_method(_set_angle, angle, to, time)

func _set_angle(value: float) -> void:
	angle = value
	if leaf:
		leaf.rotation.y = deg_to_rad(value)

func _say(stream: AudioStream) -> void:
	if stream and _voice:
		_voice.stream = stream
		_voice.pitch_scale = randf_range(0.92, 1.06)
		_voice.play()
