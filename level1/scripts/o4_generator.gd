class_name O4Generator
extends StaticBody3D
## Генератор технического двора. Запуск даёт питание всем узлам группы "powered".

signal started
signal failed ## первая попытка не удалась

@export var tries := 1 ## сколько раз нужно дёрнуть стартёр
@export var start_sound: AudioStream
@export var fail_sound: AudioStream
@export var run_sound: AudioStream
var running := false
var blocked := "" ## чего не хватает для запуска; пока не пусто, стартёр не крутит
signal asked ## игрок пытается запустить, а генератор ещё не готов
var _busy := false
var _done := 0

func wants_use() -> bool:
	return not running and not _busy

func get_prompt() -> String:
	return "" if running or _busy else (blocked if blocked != "" else "Запустить генератор")

func interact(_who: Node3D) -> void:
	if not wants_use():
		return
	if blocked != "":
		asked.emit()
		return
	_done += 1
	if _done < tries:
		_busy = true
		if fail_sound:
			O4Sound.at(self, fail_sound, 6.0)
		failed.emit()
		await get_tree().create_timer(1.6).timeout
		_busy = false
		return
	running = true
	if start_sound:
		O4Sound.at(self, start_sound, 9.0)
	await get_tree().create_timer(1.8 if start_sound else 0.1).timeout
	if run_sound:
		var hum := O4Sound.at(self, run_sound, 9.0)
		hum.name = "Running"
	power(true)
	started.emit()

func power(on: bool) -> void:
	for node in get_tree().get_nodes_in_group("powered"):
		if node.has_method("set_power"):
			node.set_power(on)

## Для контрольной точки: генератор уже работает, без задержки и стартёра.
func resume() -> void:
	running = true
	blocked = ""
	if run_sound:
		O4Sound.at(self, run_sound, 9.0).name = "Running"
	var before := O4Lamp.instant
	O4Lamp.instant = true
	power(true)
	O4Lamp.instant = before
