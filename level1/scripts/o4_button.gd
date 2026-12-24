class_name O4Button
extends StaticBody3D
## Рычаг или кнопка: вызывает method у target. Если у target есть powered == false, показывает idle_prompt.

signal pressed

@export var target: NodePath
@export var method := "use"
@export var prompt := "Нажать"
@export var idle_prompt := "Нет питания"
@export var once := true
@export var sound: AudioStream
var used := false

func _live() -> bool:
	var node := get_node_or_null(target)
	return node != null and (not "powered" in node or node.powered)

func wants_use() -> bool:
	return _live() and not (once and used)

func get_prompt() -> String:
	if once and used:
		return ""
	return prompt if _live() else idle_prompt

func interact(who: Node3D) -> void:
	var node := get_node_or_null(target)
	if sound:
		O4Sound.at(self, sound, 2.5)
	if not wants_use():
		return
	used = true
	pressed.emit()
	if node.has_method(method):
		node.call(method, who)
