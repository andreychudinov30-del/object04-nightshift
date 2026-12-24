class_name O4Character
extends Node3D
## Обёртка персонажа: сама берёт версию для ПК или телефона, проигрывает клипы, задаёт «мокрость».

@export_file("*.gltf") var pc_model: String
@export_file("*.gltf") var mobile_model: String
## Принудительно взять лёгкую версию (для проверки на ПК).
@export var force_mobile := false
@export var autoplay := ""
## 0 — сухой, 1 — промок под дождём.
@export_range(0.0, 1.0) var wetness := 0.0:
	set(value):
		wetness = value
		_apply_wetness()

var model: Node3D
var player: AnimationPlayer

func _ready() -> void:
	var light := force_mobile or OS.has_feature("mobile")
	model = load(mobile_model if light else pc_model).instantiate()
	add_child(model)
	player = model.find_child("AnimationPlayer", true, false)
	_apply_wetness()
	if player and autoplay != "":
		player.play(autoplay)

func play(clip: String, blend := 0.25) -> void:
	if player and player.has_animation(clip):
		player.play(clip, blend)

## Скорость (м/с), с которой нужно двигать тело во время текущего клипа ходьбы или бега.
func clip_speed() -> float:
	if player == null or player.current_animation == "":
		return 0.0
	return player.get_animation(player.current_animation).get_meta("speed", 0.0)

func _apply_wetness() -> void:
	if model == null:
		return
	for mesh in model.find_children("*", "MeshInstance3D", true, false):
		mesh.set_instance_shader_parameter("wetness", wetness)
