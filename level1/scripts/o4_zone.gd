class_name O4Zone
extends Area3D
## Зона будущего события. Подпишитесь на entered / left или поставьте once, чтобы сработала один раз.

signal entered(player: O4Player)
signal left(player: O4Player)

@export_multiline var note := ""
@export var once := false
var inside := false
var visits := 0

func _ready() -> void:
	body_entered.connect(func(body: Node3D) -> void:
		if body is O4Player and not (once and visits > 0):
			inside = true
			visits += 1
			entered.emit(body))
	body_exited.connect(func(body: Node3D) -> void:
		if body is O4Player:
			inside = false
			left.emit(body))
