class_name O4Gate
extends Node3D
## Главные ворота архива: две створки разъезжаются по рельсу, когда есть питание.

signal opened

@export var gap := 2.5 ## на сколько метров уходит каждая створка
@export var seconds := 7.0
@export var move_sound: AudioStream
@export var stop_sound: AudioStream
@export var width := 7.4 ## ширина проёма, м
var powered := false
var is_open := false

func _ready() -> void:
	add_to_group("o4_gates")

func set_power(on: bool) -> void:
	powered = on

func use(_who: Node3D = null) -> void:
	if is_open or not powered:
		return
	is_open = true
	if move_sound:
		O4Sound.at(self, move_sound, 9.0, 2.0)
	var tween := create_tween().set_parallel().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).set_trans(Tween.TRANS_SINE)
	tween.tween_property($Left, "position:x", $Left.position.x - gap, seconds)
	tween.tween_property($Right, "position:x", $Right.position.x + gap, seconds * 1.08)
	tween.chain().tween_callback(func() -> void:
		if stop_sound:
			O4Sound.at(self, stop_sound, 9.0, 3.0)
		opened.emit())

## Для контрольной точки: ворота уже открыты.
func resume() -> void:
	is_open = true
	$Left.position.x -= gap
	$Right.position.x += gap
