class_name O4Menu
extends CanvasLayer
## Главное меню, пауза и настройки. Кнопки собираются кодом, чтобы сцена оставалась простой.

signal start_new(which: int) ## новая игра с этой главы
signal carry_on
signal resumed

const INK := Color(0.86, 0.87, 0.82)
var page := "" ## "", "title", "pause", "options"
var _back := ""
var _shade: ColorRect
var _box: VBoxContainer
var _title: Label
var _under: Label
var world: Node
var chapter := 1 ## какая глава сейчас загружена

func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_shade = ColorRect.new()
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	var look := ShaderMaterial.new()
	look.shader = load("res://level1/shaders/menu_shade.gdshader")
	_shade.material = look
	add_child(_shade)
	var side := MarginContainer.new()
	side.set_anchors_preset(Control.PRESET_FULL_RECT)
	side.add_theme_constant_override("margin_left", 110)
	side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(side)
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	column.add_theme_constant_override("separation", 6)
	side.add_child(column)
	var wide := FontVariation.new()
	wide.base_font = ThemeDB.fallback_font
	wide.spacing_glyph = 12
	_title = Label.new()
	_title.add_theme_font_override("font", wide)
	_title.add_theme_font_size_override("font_size", 74)
	_title.add_theme_color_override("font_color", INK)
	column.add_child(_title)
	_under = Label.new()
	_under.add_theme_font_override("font", wide)
	_under.add_theme_font_size_override("font_size", 24)
	_under.add_theme_color_override("font_color", Color(0.80, 0.20, 0.13))
	column.add_child(_under)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 46)
	column.add_child(gap)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 10)
	column.add_child(_box)
	hide_all()

func hide_all() -> void:
	page = ""
	visible = false

func open(what: String) -> void:
	page = what
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for child in _box.get_children():
		_box.remove_child(child)
		child.queue_free()
	match what:
		"title":
			_title.text = "ОБЪЕКТ 04"
			_under.text = "НОЧНАЯ СМЕНА" if chapter == 1 else "ЗИМНЯЯ СМЕНА"
			if O4Save.has_point():
				_button("Продолжить. Глава %d" % int(O4Save.point.get("chapter", 1)), func() -> void: carry_on.emit())
			_button("Глава 1. Ночная смена", func() -> void: start_new.emit(1))
			_button("Глава 2. Зимняя смена", func() -> void: start_new.emit(2))
			_button("Настройки", func() -> void: _options("title"))
			_button("Выход", func() -> void: get_tree().quit())
		"pause":
			_title.text = "ПАУЗА"
			_under.text = ""
			_button("Вернуться в игру", func() -> void: resumed.emit())
			if O4Save.has_point():
				_button("С контрольной точки", func() -> void: carry_on.emit())
			_button("Настройки", func() -> void: _options("pause"))
			_button("Выйти в меню", func() -> void:
				O4Save.resume = false
				get_tree().paused = false
				get_tree().reload_current_scene())
		"options":
			_title.text = "НАСТРОЙКИ"
			_under.text = ""
			_slider("Чувствительность мыши", "sense", 0.2, 3.0)
			_slider("Громкость", "volume", 0.0, 1.0)
			_slider("Яркость", "bright", 0.6, 1.8)
			_quality()
			var flip := _button("Инверсия мыши: " + ("да" if O4Save.options.invert else "нет"), Callable())
			flip.pressed.connect(func() -> void:
				O4Save.options.invert = not O4Save.options.invert
				flip.text = "Инверсия мыши: " + ("да" if O4Save.options.invert else "нет"))
			_button("Назад", func() -> void:
				O4Save.save_options()
				open(_back))
	for child in _box.get_children():
		if child is Button:
			child.grab_focus.call_deferred()
			break

func _options(from: String) -> void:
	_back = from
	open("options")

func _button(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.flat = true
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.add_theme_font_size_override("font_size", 27)
	button.add_theme_color_override("font_color", Color(INK, 0.72))
	button.add_theme_color_override("font_hover_color", Color(1, 0.93, 0.8))
	button.add_theme_color_override("font_focus_color", Color(1, 0.93, 0.8))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	button.pressed.connect(func() -> void: _click())
	if action.is_valid():
		button.pressed.connect(action)
	button.mouse_entered.connect(func() -> void: button.grab_focus())
	_box.add_child(button)
	return button

func _click() -> void:
	var voice := AudioStreamPlayer.new()
	voice.stream = O4Audio.take("ui_klik")
	voice.volume_db = -8.0
	add_child(voice)
	voice.finished.connect(voice.queue_free)
	voice.play()

func _slider(text: String, key: String, low: float, high: float) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	var name_ := Label.new()
	name_.text = text
	name_.custom_minimum_size = Vector2(330, 0)
	name_.add_theme_font_size_override("font_size", 22)
	name_.add_theme_color_override("font_color", Color(INK, 0.8))
	row.add_child(name_)
	var bar := HSlider.new()
	bar.min_value = low
	bar.max_value = high
	bar.step = 0.01
	bar.value = O4Save.options[key]
	bar.custom_minimum_size = Vector2(300, 30)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.value_changed.connect(func(value: float) -> void:
		O4Save.options[key] = value
		apply())
	row.add_child(bar)
	_box.add_child(row)

func _quality() -> void:
	var names := ["низкое (телефон)", "среднее", "высокое"]
	var button := _button("Качество: " + names[maxi(O4Quality.level, 0)], Callable())
	button.pressed.connect(func() -> void:
		O4Save.options.quality = (maxi(O4Quality.level, 0) + 1) % 3
		apply()
		button.text = "Качество: " + names[O4Quality.level])

## Применяет настройки к звуку, яркости и качеству.
func apply() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(clampf(float(O4Save.options.volume), 0.0001, 1.0)))
	if world:
		var chosen := int(O4Save.options.quality)
		if chosen >= 0 and chosen != O4Quality.level:
			O4Quality.apply(world, chosen)
		var level := world as O4Level
		if level and level.env:
			level.env.tonemap_exposure = level.exposure * float(O4Save.options.bright)
