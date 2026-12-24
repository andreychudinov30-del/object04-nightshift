class_name O4EventPoint
extends Marker3D
## Место персонажа в будущей сцене. spawn() ставит персонажа и включает анимацию, clear() убирает.

@export var who := "" ## имя сцены из res://characters
@export var clip := ""
@export_multiline var note := ""
@export var preview := false ## показать персонажа сразу, чтобы примерить кадр
var actor: Node3D

func _ready() -> void:
	if preview:
		spawn()

func spawn(animation := "") -> Node3D:
	clear()
	var path := "res://characters/%s.tscn" % who
	if not ResourceLoader.exists(path):
		push_warning("Нет персонажа " + path)
		return null
	actor = load(path).instantiate()
	add_child(actor)
	O4Torch.claim(actor)
	if actor.has_method("play"):
		actor.play(animation if animation != "" else clip, 0.0)
	return actor

func clear() -> void:
	if actor:
		actor.queue_free()
		actor = null
