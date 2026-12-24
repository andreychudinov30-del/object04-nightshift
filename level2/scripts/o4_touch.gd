class_name O4Touch
extends StaticBody3D
## Невидимая кнопка на предмете карты. Подсказка меняется по ходу сюжета, ходить не мешает.

signal pressed
var prompt := ""
var live := true

static func make(world: Node3D, at: Vector3, size: Vector3, text: String) -> O4Touch:
	var it := O4Touch.new()
	it.collision_layer = 1 << 11
	it.collision_mask = 0
	it.prompt = text
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	it.add_child(shape)
	world.add_child(it)
	it.global_position = at
	return it

func wants_use() -> bool:
	return live

func get_prompt() -> String:
	return prompt if live else ""

func interact(_who: Node3D) -> void:
	if live:
		pressed.emit()
