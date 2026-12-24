class_name O4Steps
extends Node
## Шаги игрока: звук зависит от поверхности, на улице читается карта земли (лужа, грязь, трава, асфальт).

@export var volume := -13.0
var sounds := {}
var control: Image
var height: Image
var voices: Array[AudioStreamPlayer] = []
var turn := 0

func _ready() -> void:
	for kind: String in ["mud", "asphalt", "water", "wood", "metal", "grass", "concrete", "snow", "ice"]:
		sounds[kind] = []
		for i in range(1, 5):
			var path := "res://level1/sounds/shag_%s_%d.ogg" % [kind, i]
			if kind in ["snow", "ice"]:
				path = "res://level2/sounds/shag_%s_%d.wav" % [kind, i]
			if ResourceLoader.exists(path):
				sounds[kind].append(load(path))
	control = _image("control")
	height = _image("height")
	for i in 3:
		var voice := AudioStreamPlayer.new()
		voice.bus = &"Steps" if AudioServer.get_bus_index(&"Steps") >= 0 else &"Master"
		add_child(voice)
		voices.append(voice)
	var player := get_parent() as O4Player
	if player:
		player.stepped.connect(_on_step)

func _image(what: String) -> Image:
	var texture := load("res://level1/map/%s.png" % what) as Texture2D
	var image := texture.get_image() if texture else null
	if image and image.is_compressed():
		image.decompress()
	return image

func kind_at(p: Vector3, surface: String) -> String:
	if surface in ["snow", "ice", "wood", "metal"]: # вторая глава подписывает поверхности сама
		return surface
	if surface == "terrain" and control and height:
		var x := clampi(int((p.x + 46.0) * 8.0), 0, control.get_width() - 1)
		var y := clampi(int((p.z + 206.0) * 8.0), 0, control.get_height() - 1)
		if height.get_pixel(x, y).r > 0.51:
			return "water"
		var c := control.get_pixel(x, y)
		if c.r + c.g > 0.5:
			return "asphalt"
		return "grass" if c.b > 0.5 else "mud"
	for word: String in ["dom", "saray"]:
		if surface.begins_with(word):
			return "wood"
	return "metal" if surface == "bus" else "concrete"

func _on_step(surface: String, loud: float) -> void:
	var player := get_parent() as O4Player
	var list: Array = sounds.get(kind_at(player.global_position, surface), [])
	if list.is_empty():
		return
	var voice := voices[turn % voices.size()]
	turn += 1
	voice.stream = list.pick_random()
	voice.pitch_scale = randf_range(0.92, 1.08)
	voice.volume_db = volume + linear_to_db(clampf(loud, 0.1, 1.0)) + randf_range(-1.5, 1.0)
	voice.play()
