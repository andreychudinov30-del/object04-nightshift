class_name O4Film
extends CanvasLayer
## Плёнка поверх картинки, но под интерфейсом: виньетка, зерно, расхождение цветов по краям, боль, тревога и затемнение.

@export_range(0.0, 1.0) var vignette := 0.55 ## насколько темнеют края экрана
@export_range(0.0, 1.0) var vignette_start := 0.36 ## откуда начинается затемнение, доля от центра до угла
@export_range(0.0, 0.2) var grain := 0.022 ## сила зерна плёнки: едва заметно
@export_range(1.0, 4.0) var grain_size := 1.5 ## размер зерна в точках экрана
@export_range(0.0, 8.0) var aberration := 2.2 ## расхождение цветов в самом углу, точек экрана; в центре всегда 0
var hurt := 0.0 ## кровь по краям, 0..1
var stress := 0.0 ## чудовище рядом, 0..1
var fade := 0.0 ## чёрный экран, 0..1
var material: ShaderMaterial

func _ready() -> void:
	add_to_group("film")
	layer = 0
	process_mode = Node.PROCESS_MODE_ALWAYS
	material = ShaderMaterial.new()
	material.set_shader_parameter("noise_tex", load("res://level1/textures/air_noise.png"))
	material.set_shader_parameter("grain_tex", load("res://level1/textures/film_grain.png"))
	lens(O4Quality.level != 0 and O4Quality.pick() > 0)
	var sheet := ColorRect.new()
	sheet.name = "Sheet"
	sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE # иначе лист перехватит мышь и камера встанет
	sheet.material = material
	add_child(sheet)
	for key: String in ["vignette", "vignette_start", "grain", "grain_size", "aberration"]:
		material.set_shader_parameter(key, get(key))

## Линза с расхождением цветов читает экран, поэтому на телефоне и низком качестве берётся лёгкая плёнка.
func lens(on: bool) -> void:
	material.shader = load("res://level1/shaders/film_lens.gdshader" if on else "res://level1/shaders/film.gdshader")

func _process(_delta: float) -> void:
	material.set_shader_parameter("hurt", hurt)
	material.set_shader_parameter("stress", stress)
	material.set_shader_parameter("fade", fade)

## Плавно уводит экран в чёрное (1) или обратно (0).
func fade_to(value: float, seconds: float) -> Tween:
	var tween := create_tween().set_process_mode(Tween.TWEEN_PROCESS_IDLE)
	tween.tween_property(self, "fade", value, seconds)
	return tween
