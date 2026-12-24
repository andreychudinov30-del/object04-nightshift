class_name O4Note
extends StaticBody3D
## Бумага, которую можно прочитать.

signal read
@export var title := ""
@export_multiline var text := ""
@export var prompt := "Прочитать"
@export var sound: AudioStream

func wants_use() -> bool:
	return true

func get_prompt() -> String:
	return prompt

func interact(_who: Node3D) -> void:
	if sound:
		O4Sound.at(self, sound, 1.5)
	var hud := get_tree().get_first_node_in_group("hud")
	if hud:
		hud.show_note(title, text)
	read.emit()
