class_name O4Save
extends RefCounted
## Контрольная точка, настройки и счёт. Точка живёт в памяти и в файле, поэтому «Продолжить» работает и завтра.

const FILE := "user://object04_save.json"
const OPTIONS_FILE := "user://object04_options.json"
static var disk := true ## проверки выключают запись, чтобы не трогать сохранение игрока
static var point := {} ## последняя контрольная точка
static var fresh := false ## глава только что загружена и должна начаться сразу, без меню
static var resume := false ## после смерти сцена загружается заново и сразу продолжает
static var stats := {"deaths": 0, "shots": 0, "hits": 0, "kills": 0, "time": 0.0}
static var options := {"sense": 1.0, "volume": 0.9, "bright": 1.0, "quality": -1, "invert": false}
static var keep: Array = [] ## тяжёлые ресурсы остаются в памяти между перезагрузками

static func store(data: Dictionary) -> void:
	point = data
	_write(FILE, {"point": data, "stats": stats})

static func has_point() -> bool:
	if disk and point.is_empty() and FileAccess.file_exists(FILE):
		var all: Variant = JSON.parse_string(FileAccess.get_file_as_string(FILE))
		if all is Dictionary and all.get("point") is Dictionary:
			point = all.point
			for key in all.get("stats", {}):
				stats[key] = all.stats[key]
	return not point.is_empty()

static func forget() -> void:
	point = {}
	stats = {"deaths": 0, "shots": 0, "hits": 0, "kills": 0, "time": 0.0}
	if disk and FileAccess.file_exists(FILE):
		DirAccess.remove_absolute(FILE)

static func load_options() -> void:
	if disk and FileAccess.file_exists(OPTIONS_FILE):
		var all: Variant = JSON.parse_string(FileAccess.get_file_as_string(OPTIONS_FILE))
		if all is Dictionary:
			for key in all:
				options[key] = all[key]

static func save_options() -> void:
	_write(OPTIONS_FILE, options)

static func _write(path: String, what: Variant) -> void:
	if not disk:
		return
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(what))
