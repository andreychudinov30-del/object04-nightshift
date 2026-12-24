class_name O4Hud
extends CanvasLayer
## Интерфейс: здоровье с кардиограммой, дыхание, патроны, задание, субтитры рации, подсказки, листок бумаги.
## Без игры (mortal у игрока выключен) остаются только подсказка взаимодействия и листок.

const INK := Color(0.86, 0.87, 0.82)
const AMBER := Color(0.93, 0.70, 0.34)
const RED := Color(0.86, 0.16, 0.10)

var player: O4Player
var hint: Label
var dot: ColorRect
var paper: PanelContainer
var heading: Label
var body: Label
var canvas: Control
var active := false ## рисовать ли здоровье и патроны
var items: Array[String] = [] ## что лежит в карманах
var gauge := 0.0 ## шкала над подсказкой: лёд трещит, он чувствует взгляд. 0..1
var gauge_text := ""
var carry := "" ## что в руке для броска
var _gauge_show := 0.0
var _goal := ""
var _goal_time := 99.0
var _sub := ""
var _sub_who := ""
var _sub_left := 0.0
var _tip := ""
var _tip_left := 0.0
var _big := ""
var _small := ""
var _big_alpha := 0.0
var _big_goal := 0.0
var _hits: Array = [] ## [угол, сколько осталось]
var _marker := 0.0
var _spread := 0.0
var _beat := 0.0
var _dim := 0.0
var _way := Vector3.INF ## точка на дороге, куда смотрит стрелка
var _way_left := 0.0
var _way_red := false
var _way_turn := 0.0
var _way_show := 0.0
var _way_side := 0.0
var _font: Font
var _bold: FontVariation
var _wide: FontVariation

func _ready() -> void:
	add_to_group("hud")
	layer = 5
	_font = ThemeDB.fallback_font
	_bold = FontVariation.new()
	_bold.base_font = _font
	_bold.variation_embolden = 0.7
	_wide = FontVariation.new()
	_wide.base_font = _font
	_wide.spacing_glyph = 5
	canvas = Control.new()
	canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.draw.connect(_paint)
	add_child(canvas)
	dot = ColorRect.new()
	dot.color = Color(1, 1, 1, 0.5)
	dot.custom_minimum_size = Vector2(3, 3)
	dot.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE # точка в центре экрана перехватывала мышь, и камера вставала у дверей
	dot.visible = false
	add_child(dot)
	hint = Label.new()
	hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hint.position.y += 46
	hint.add_theme_font_size_override("font_size", 20)
	hint.add_theme_color_override("font_color", Color(0.92, 0.9, 0.84))
	hint.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	add_child(hint)
	_make_paper()

func _make_paper() -> void:
	paper = PanelContainer.new()
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := StyleBoxTexture.new()
	box.texture = _paper_texture()
	box.set_texture_margin_all(24)
	box.set_content_margin_all(44)
	paper.add_theme_stylebox_override("panel", box)
	paper.custom_minimum_size = Vector2(640, 0)
	paper.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	paper.grow_horizontal = Control.GROW_DIRECTION_BOTH
	paper.grow_vertical = Control.GROW_DIRECTION_BOTH
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 16)
	heading = Label.new()
	body = Label.new()
	var foot := Label.new()
	foot.text = "Коснитесь, чтобы убрать" if _touch() else "E — убрать"
	for label: Label in [heading, body, foot]:
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.add_theme_color_override("font_color", Color(0.13, 0.12, 0.16))
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x = 552 # ширина известна сразу, поэтому высота листа считается верно с первого раза
		column.add_child(label)
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	foot.add_theme_font_size_override("font_size", 15)
	foot.add_theme_color_override("font_color", Color(0.13, 0.12, 0.16, 0.6))
	heading.add_theme_font_size_override("font_size", 25)
	body.add_theme_font_size_override("font_size", 19)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paper.add_child(column)
	paper.visible = false
	add_child(paper)

func _paper_texture() -> ImageTexture:
	var random := FastNoiseLite.new()
	random.seed = 4
	random.frequency = 0.021
	var fine := FastNoiseLite.new()
	fine.seed = 9
	fine.frequency = 0.35
	var image := Image.create(320, 320, false, Image.FORMAT_RGBA8)
	for y in 320:
		for x in 320:
			var edge := minf(minf(x, 319 - x), minf(y, 319 - y))
			var tone := 0.93 + 0.10 * random.get_noise_2d(x, y) + 0.035 * fine.get_noise_2d(x, y) - 0.16 * exp(-edge / 11.0)
			var ragged := edge > 2.0 + 2.6 * absf(random.get_noise_2d(x * 5.0, y * 5.0))
			image.set_pixel(x, y, Color(0.80 * tone, 0.755 * tone, 0.63 * tone, 1.0 if ragged else 0.0))
	return ImageTexture.create_from_image(image)

func follow(who: O4Player) -> void:
	player = who
	who.prompt_changed.connect(func(text: String) -> void:
		hint.text = ("" if _touch() else "[E]  ") + text if text != "" and text != "Заперто" else text
		dot.visible = text != "")
	who.hurt_by.connect(func(_amount: float, from: Vector3) -> void:
		var to := who.to_local(from)
		_hits.append([atan2(to.x, -to.z), 1.6]))
	who.gun.fired.connect(func() -> void: _spread = minf(_spread + 14.0, 40.0))

func show_note(title: String, text: String) -> void:
	if paper.visible and heading.text == title:
		hide_note()
		return
	heading.text = title
	body.text = text
	paper.visible = true
	_fit_paper()
	if player:
		player.reading = true

func _fit_paper() -> void:
	paper.reset_size()
	paper.set_anchors_and_offsets_preset(Control.PRESET_CENTER)

func hide_note() -> void:
	paper.visible = false
	if player:
		player.reading = false

func _unhandled_input(event: InputEvent) -> void:
	if paper.visible and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode in [KEY_ESCAPE, KEY_E, KEY_SPACE]:
		hide_note()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and event.physical_keycode == KEY_TAB:
		_goal_time = 0.0

func _touch() -> bool:
	return player != null and player.pad != null

## ---------- что показывать ----------

func goal(text: String) -> void:
	if text != _goal:
		_goal = text
		_goal_time = 0.0

func say(who: String, text: String, seconds: float) -> void:
	_sub_who = who
	_sub = text
	_sub_left = seconds

func tip(text: String, seconds := 8.0) -> void:
	_tip = (load("res://level1/scripts/o4_pad.gd") as GDScript).reword(text) if _touch() else text
	_tip_left = seconds

## Стрелка к заданию: точка на дороге впереди и сколько метров осталось. INF убирает стрелку.
func lead(at: Vector3, left := 0.0, urgent := false) -> void:
	_way = at
	_way_left = left
	_way_red = urgent

func hit_marker() -> void:
	_marker = 0.22

## Крупная надпись посреди экрана: дата, смерть, финал. Пустая строка убирает.
func card(big: String, small := "") -> void:
	if big != "" or small != "":
		_big = big
		_small = small
	_big_goal = 1.0 if big != "" or small != "" else 0.0

func _process(delta: float) -> void:
	_goal_time += delta
	_sub_left -= delta
	_tip_left -= delta
	_marker -= delta
	_spread = lerpf(_spread, 0.0, 1.0 - exp(-9.0 * delta))
	_big_alpha = move_toward(_big_alpha, _big_goal, delta * 0.9)
	_beat += delta * (1.0 + (0.9 * (1.0 - player.health / 100.0) if player else 0.0))
	_dim = lerpf(_dim, 1.0 if player and (player.health < 99.0 or player.stamina < 0.99) else 0.45, 1.0 - exp(-3.0 * delta))
	_turn_arrow(delta)
	_gauge_show = move_toward(_gauge_show, 1.0 if active and gauge > 0.02 else 0.0, delta * 3.0)
	for hit: Array in _hits.duplicate():
		hit[1] -= delta
		if hit[1] <= 0.0:
			_hits.erase(hit)
	if paper.visible and absf(paper.size.y - paper.get_combined_minimum_size().y) > 1.0:
		_fit_paper()
	canvas.queue_redraw()

func _turn_arrow(delta: float) -> void:
	var on := active and player != null and player.alive and not player.held and not paper.visible and _way != Vector3.INF and _way_left > 1.3
	if on:
		var to := player.to_local(_way)
		var turn := atan2(to.x, -to.z)
		_way_turn = lerp_angle(_way_turn, turn, 1.0 - exp(-9.0 * delta)) if _way_show > 0.02 else turn
		_way_side = clampf(to.y / 1.4, -1.0, 1.0) # лестница: стрелка смотрит выше или ниже
	_way_show = move_toward(_way_show, 1.0 if on else 0.0, delta * 2.5)

## ---------- рисование ----------

func _text(at: Vector2, text: String, size: float, color: Color, font: Font = null, width := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var with := font if font else _font
	canvas.draw_string(with, at + Vector2(1.5, 1.5), text, align, width, int(size), Color(0, 0, 0, color.a * 0.75))
	canvas.draw_string(with, at, text, align, width, int(size), color)

func _paint() -> void:
	var screen := canvas.size
	var u := screen.y / 900.0
	if active and player:
		_paint_health(screen, u)
		_paint_gun(screen, u)
		_paint_goal(u)
		_paint_arrow(screen, u)
		if carry != "":
			_text(Vector2(screen.x - 446.0 * u, screen.y - 132.0 * u) if not _touch() else Vector2(screen.x - 610.0 * u, 140.0 * u), carry.get_slice("    ", 0) if _touch() else carry, 17.0 * u, Color(AMBER, 0.8), _font, 400.0 * u, HORIZONTAL_ALIGNMENT_RIGHT)
		if _gauge_show > 0.01:
			_paint_gauge(screen, u)
		for hit: Array in _hits if player.alive else []:
			var around := screen * 0.5
			var angle: float = hit[0] - PI * 0.5
			canvas.draw_arc(around, 150.0 * u, angle - 0.32, angle + 0.32, 18, Color(RED, clampf(hit[1], 0.0, 1.0) * 0.75), 7.0 * u, true)
	if _tip_left > 0.0:
		var show := clampf(_tip_left * 1.5, 0.0, 1.0)
		_text(Vector2(0, screen.y - 205.0 * u), _tip, 19.0 * u, Color(INK, 0.9 * show), _font, screen.x, HORIZONTAL_ALIGNMENT_CENTER)
	if _sub_left > -0.4 and _sub != "":
		_paint_subtitle(screen, u)
	if _big_alpha > 0.01:
		var ink := Color(INK, _big_alpha)
		_text(Vector2(0, screen.y * 0.47), _big, 54.0 * u, ink, _wide, screen.x, HORIZONTAL_ALIGNMENT_CENTER)
		var y := screen.y * 0.47 + 48.0 * u
		for line in _small.split("\n"):
			_text(Vector2(0, y), line, 22.0 * u, Color(INK, _big_alpha * 0.8), _font, screen.x, HORIZONTAL_ALIGNMENT_CENTER)
			y += 32.0 * u

func _paint_health(screen: Vector2, u: float) -> void:
	var at := Vector2(46.0 * u, screen.y - 62.0 * u)
	if _touch(): # низ экрана занят пальцами: здоровье под заданием
		at = Vector2(46.0 * u, 172.0 * u + 24.0 * u * ((1 if player.meds > 0 else 0) + items.size()))
	var part := player.health / 100.0
	var color := INK if part > 0.6 else (AMBER if part > 0.3 else RED)
	var glow := _dim * (1.0 if part > 0.3 else 0.75 + 0.25 * sin(_beat * 9.0))
	var c := Color(color, glow)
	canvas.draw_rect(Rect2(at + Vector2(0, -15) * u, Vector2(5, 15) * u), c) # крест
	canvas.draw_rect(Rect2(at + Vector2(-5, -10) * u, Vector2(15, 5) * u), c)
	_text(at + Vector2(24, 0) * u, str(int(ceilf(player.health))), 25.0 * u, c, _bold)
	# кардиограмма: чем хуже, тем чаще и рванее
	var wave := PackedVector2Array()
	var width := 132.0 * u
	var base := at + Vector2(82, -9) * u
	var rate := lerpf(2.3, 1.1, part)
	for i in 67:
		var x := i / 66.0
		var p := fposmod(x * 2.2 * rate - _beat * 0.9, 1.0)
		var h := exp(-pow((p - 0.30) * 26.0, 2.0)) * -0.22 + exp(-pow((p - 0.36) * 42.0, 2.0)) - exp(-pow((p - 0.41) * 40.0, 2.0)) * 0.38 + exp(-pow((p - 0.60) * 13.0, 2.0)) * 0.20
		wave.append(base + Vector2(x * width, -h * 22.0 * u * (0.45 + 0.55 * part)))
	canvas.draw_polyline(wave, Color(color, glow * 0.8), 1.7 * u, true)
	canvas.draw_rect(Rect2(at + Vector2(0, 9) * u, Vector2(214, 3) * u), Color(0, 0, 0, 0.45 * _dim))
	canvas.draw_rect(Rect2(at + Vector2(0, 9) * u, Vector2(214.0 * part, 3) * u), c)
	if player.stamina < 0.995:
		canvas.draw_rect(Rect2(at + Vector2(0, 17) * u, Vector2(214.0 * player.stamina, 2) * u), Color(INK, 0.55) if player.stamina > 0.3 else Color(AMBER, 0.9))
	var y := at.y - 40.0 * u
	if player.meds > 0:
		_text(Vector2(at.x, y), "Аптечка × %d" % player.meds + ("    H — перевязаться" if part < 0.7 and not _touch() else ""), 17.0 * u, Color(INK, 0.85 if part < 0.7 else 0.5))
		y -= 24.0 * u
	for item in items:
		_text(Vector2(at.x, y), item, 17.0 * u, Color(AMBER, 0.7))
		y -= 24.0 * u

func _paint_gun(screen: Vector2, u: float) -> void:
	var gun := player.gun
	if gun == null or not gun.owned:
		return
	var glow := 1.0 if gun.drawn else 0.35
	var right := screen.x - 46.0 * u
	var y := screen.y - 58.0 * u
	if _touch(): # патроны вверху, левее паузы
		right = screen.x - 210.0 * u
		y = 76.0 * u
	var empty := gun.mag == 0
	var shown := str(gun.mag)
	var small := "/ %d" % gun.reserve
	var w := _font.get_string_size(small, HORIZONTAL_ALIGNMENT_LEFT, -1, int(23.0 * u)).x
	_text(Vector2(right - w, y), small, 23.0 * u, Color(INK, 0.65 * glow))
	var w2 := _bold.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, int(46.0 * u)).x
	_text(Vector2(right - w - w2 - 10.0 * u, y), shown, 46.0 * u, Color(RED if empty else INK, glow), _bold)
	for i in O4Gun.MAG: # обойма: по риске на патрон
		var x := right - (O4Gun.MAG - i) * 11.0 * u
		canvas.draw_rect(Rect2(x, y + 12.0 * u, 7.0 * u, 13.0 * u), Color(AMBER if i < gun.mag else Color(0.3, 0.3, 0.3), (0.85 if i < gun.mag else 0.4) * glow))
	if gun.reloading:
		_text(Vector2(right - 260.0 * u, y + (48.0 if _touch() else -48.0) * u), "Перезарядка", 17.0 * u, Color(INK, 0.7), _font, 260.0 * u, HORIZONTAL_ALIGNMENT_RIGHT)
	elif empty and gun.drawn:
		_text(Vector2(right - 260.0 * u, y + (48.0 if _touch() else -48.0) * u), ("Перезарядите" if _touch() else "R — перезарядить") if gun.reserve > 0 else "Патронов нет", 17.0 * u, Color(RED, 0.9), _font, 260.0 * u, HORIZONTAL_ALIGNMENT_RIGHT)
	if gun.drawn and gun.aim < 0.5 and gun.presence() > 0.8 and not paper.visible and player.alive:
		var middle := screen * 0.5
		var gap := (9.0 + _spread + player.velocity.length() * 2.6) * u
		var a := 0.55 * (1.0 - gun.aim * 2.0)
		for way: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			canvas.draw_line(middle + way * gap, middle + way * (gap + 7.0 * u), Color(1, 1, 1, a), 1.6 * u, true)
	if _marker > 0.0:
		var middle := screen * 0.5
		for way: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			canvas.draw_line(middle + way * 6.0 * u, middle + way * 13.0 * u, Color(RED, _marker * 4.0), 2.2 * u, true)

## Узкая шкала внизу: чем полнее, тем ближе беда. У края дрожит.
func _paint_gauge(screen: Vector2, u: float) -> void:
	var part := clampf(gauge, 0.0, 1.0)
	var color := INK.lerp(AMBER, smoothstep(0.1, 0.5, part)).lerp(RED, smoothstep(0.5, 0.85, part))
	var shake := Vector2(sin(_beat * 53.0), cos(_beat * 47.0)) * 2.2 * u * smoothstep(0.55, 1.0, part)
	var width := 300.0 * u
	var at := Vector2((screen.x - width) * 0.5, screen.y - 176.0 * u) + shake
	canvas.draw_rect(Rect2(at - Vector2(1, 1) * u, Vector2(width + 2.0 * u, 7.0 * u)), Color(0, 0, 0, 0.5 * _gauge_show))
	canvas.draw_rect(Rect2(at + Vector2(width * 0.5 * (1.0 - part), 0), Vector2(width * part, 5.0 * u)), Color(color, _gauge_show))
	_text(at + Vector2(-100.0 * u, 27.0 * u), gauge_text, 15.0 * u, Color(color, _gauge_show), _wide, width + 200.0 * u, HORIZONTAL_ALIGNMENT_CENTER)

func _paint_goal(u: float) -> void:
	if _goal == "":
		return
	var show := clampf(_goal_time * 1.6, 0.0, 1.0) * lerpf(1.0, 0.42, smoothstep(9.0, 12.0, _goal_time))
	var at := Vector2(46.0, 54.0) * u
	var urgent := _goal.begins_with("БЕГИ")
	canvas.draw_rect(Rect2(at + Vector2(-14, -17) * u, Vector2(3, (56.0 if urgent else 46.0) * smoothstep(0.0, 0.7, _goal_time)) * u), Color(RED if urgent else AMBER, show))
	_text(at, "ЗАДАНИЕ", 14.0 * u, Color(AMBER, show * 0.85), _wide)
	var count := int(_goal_time * 46.0)
	_text(at + Vector2(0, 36 if urgent else 25) * u, _goal.left(count), (30.0 if urgent else 21.0) * u, Color(RED if urgent else INK, show), _bold if urgent else _font)

## Маленькая стрелка вверху экрана: лежит как стрелка компаса и ярче, когда идёшь не туда.
func _paint_arrow(screen: Vector2, u: float) -> void:
	if _way_show < 0.01:
		return
	var off := smoothstep(0.25, 1.1, absf(angle_difference(0.0, _way_turn)))
	var show := _way_show * lerpf(0.62, 0.95, off)
	var ink := RED if _way_red else AMBER
	var middle := Vector2(screen.x * 0.5, 62.0 * u)
	var size := 15.0 * u
	var tilt := 0.80
	var at := func(x: float, y: float) -> Vector2:
		var p := Vector2(x, y).rotated(-_way_turn)
		return middle + Vector2(p.x, -p.y * tilt) * size
	var left := PackedVector2Array([at.call(0.0, 1.35), at.call(0.0, -1.25), at.call(-0.27, -1.25), at.call(-0.27, 0.12), at.call(-0.86, 0.12)])
	var right := PackedVector2Array([at.call(0.0, 1.35), at.call(0.86, 0.12), at.call(0.27, 0.12), at.call(0.27, -1.25), at.call(0.0, -1.25)])
	var rim := PackedVector2Array([left[0], right[1], right[2], right[3], left[2], left[3], left[4], left[0], right[1]])
	canvas.draw_polyline(rim, Color(0, 0, 0, 0.5 * show), 5.0 * u, true) # тёмная кайма: видно и на светлой стене
	canvas.draw_colored_polygon(left, Color(ink.lightened(0.16), show))
	canvas.draw_colored_polygon(right, Color(ink.darkened(0.20), show))
	canvas.draw_polyline(rim, Color(ink, show), 1.2 * u, true)
	if absf(_way_side) > 0.55: # впереди лестница
		var up := 3.0 * signf(_way_side)
		var by := middle + Vector2(28.0 * u, 0)
		canvas.draw_polyline(PackedVector2Array([by + Vector2(-5, up) * u, by + Vector2(0, -up) * u, by + Vector2(5, up) * u]), Color(ink, show), 2.0 * u, true)
	_text(Vector2(middle.x - 60.0 * u, middle.y + 33.0 * u), "%d м" % int(roundf(_way_left)), 14.0 * u, Color(INK, show * 0.7), _font, 120.0 * u, HORIZONTAL_ALIGNMENT_CENTER)

func _paint_subtitle(screen: Vector2, u: float) -> void:
	var show := clampf((_sub_left + 0.4) * 3.0, 0.0, 1.0)
	var size := int(23.0 * u)
	var width := minf(screen.x * 0.62, 900.0 * u)
	var block := _font.get_multiline_string_size(_sub, HORIZONTAL_ALIGNMENT_CENTER, width, size)
	var top := screen.y - 96.0 * u - block.y
	var left := (screen.x - width) * 0.5
	canvas.draw_rect(Rect2(left - 18.0 * u, top - 26.0 * u - _font.get_ascent(size), width + 36.0 * u, block.y + 38.0 * u), Color(0, 0, 0, 0.34 * show))
	_text(Vector2(left, top - 8.0 * u), _sub_who, 14.0 * u, Color(AMBER, show * 0.9), _wide, width, HORIZONTAL_ALIGNMENT_CENTER)
	canvas.draw_multiline_string(_font, Vector2(left, top + 18.0 * u), _sub, HORIZONTAL_ALIGNMENT_CENTER, width, size, -1, Color(INK, show))
