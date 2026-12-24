extends CanvasLayer
## Сенсорное управление для телефона, в духе Resident Evil 4: слева плавающий стик,
## справа обзор пальцем, прицел и огонь, разворот на 180°, кнопка действия только рядом с предметом.
## На компьютере не создаётся. Проверка на ПК: запуск с «-- --touch».

const INK := Color(0.91, 0.90, 0.85)
const RED := Color(0.82, 0.18, 0.12)
const AMBER := Color(0.90, 0.66, 0.28)
const STICK := 118.0   ## ход стика, в точках при высоте экрана 900
const RUN_AT := 1.32   ## стик уведён за край на эту долю — бег

static func wanted() -> bool:
	return OS.has_feature("mobile") or OS.get_cmdline_user_args().has("--touch")

## Подсказки про клавиши на телефоне говорят о кнопках.
static func reword(text: String) -> String:
	if text.begins_with("WASD"):
		return "Слева — идти, увести палец дальше — бежать. Справа проведите, чтобы осмотреться"
	if text.begins_with("ЛКМ"):
		return "Прицел, затем огонь. Рядом перезарядка и смена оружия"
	return text.replace("H — перевязаться", "Кнопка с крестом — перевязаться") \
		.replace("G — бросить бутылку.", "Кнопка броска — кинуть бутылку.") \
		.replace("G — зажечь и бросить фальшфейер", "Кнопка броска — зажечь и бросить фальшфейер") \
		.replace("вприсядку: Ctrl", "вприсядку: кнопка со стрелкой вниз")

var player: O4Player
var move := Vector2.ZERO
var run := false
var crouch := false

var _canvas: Control
var _u := 1.0
var _move_finger := -1
var _origin := Vector2.ZERO
var _knob := Vector2.ZERO
var _look_finger := -1
var _held := {}      ## палец -> кнопка
var _buttons := {}   ## имя -> [центр, радиус]
var _turn_left := 0.0
var _shown := false

func setup(who: O4Player) -> void:
	player = who

func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_canvas = Control.new()
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_paint)
	add_child(_canvas)

func _game() -> Node:
	var scene := get_tree().current_scene
	return scene.get_node_or_null("Game") if scene else null

func _hud() -> O4Hud:
	var scene := get_tree().current_scene
	return (scene.get_node_or_null("Hud") as O4Hud) if scene else null

func _active() -> bool:
	if get_tree().paused or player == null or not player.alive or player.held or player.scripted:
		return false
	var game := _game()
	return game == null or bool(game.get("playing"))

func _key(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = down
		Input.parse_input_event(event)

## ---------- расстановка ----------

func _layout() -> void:
	var screen := _canvas.size
	_u = screen.y / 900.0
	var safe := DisplayServer.get_display_safe_area()
	var window := Vector2(DisplayServer.window_get_size())
	var left := 0.0
	var right := 0.0
	if OS.has_feature("mobile") and window.x > 0.0:
		var k := screen.x / window.x
		left = maxf(safe.position.x, 0.0) * k
		right = maxf(window.x - safe.end.x, 0.0) * k
	var br := Vector2(screen.x - right, screen.y)
	var at := func(x: float, y: float) -> Vector2: return br + Vector2(x, y) * _u
	_buttons = {}
	var gun := player.gun
	if gun and gun.owned:
		_buttons["aim"] = [at.call(-392, -178), 66.0 * _u]
		_buttons["fire"] = [at.call(-200, -250), 86.0 * _u]
		_buttons["reload"] = [at.call(-372, -346), 46.0 * _u]
		_buttons["swap"] = [at.call(-92, -408), 46.0 * _u]
	_buttons["crouch"] = [at.call(-92, -92), 50.0 * _u]
	_buttons["jump"] = [at.call(-228, -80), 46.0 * _u]
	_buttons["turn"] = [at.call(-372, -54), 40.0 * _u]
	_buttons["torch"] = [at.call(-92, -522), 44.0 * _u]
	if player.meds > 0:
		_buttons["heal"] = [at.call(-204, -470), 44.0 * _u]
	var hud := _hud()
	if hud and hud.carry != "":
		_buttons["throw"] = [at.call(-502, -268), 48.0 * _u]
	if player.target:
		_buttons["use"] = [Vector2(screen.x * 0.63, screen.y * 0.56), 58.0 * _u]
	_buttons["pause"] = [Vector2(screen.x - right - 62.0 * _u, 62.0 * _u), 34.0 * _u]
	_buttons["goal"] = [Vector2(screen.x - right - 150.0 * _u, 62.0 * _u), 34.0 * _u]
	_buttons["_left"] = [Vector2(left + 250.0 * _u, screen.y - 250.0 * _u), 0.0]

## ---------- касания ----------

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_down(event.index, event.position)
		else:
			_up(event.index)
	elif event is InputEventScreenDrag:
		_drag(event.index, event.position, event.relative)

func _down(finger: int, at: Vector2) -> void:
	if not _active():
		return
	var hud := _hud()
	if hud and hud.paper.visible: # листок на экране: любое касание убирает
		hud.hide_note()
		return
	_layout()
	for name_: String in _buttons:
		var b: Array = _buttons[name_]
		if b[1] > 0.0 and at.distance_to(b[0]) <= b[1] * 1.15:
			_held[finger] = name_
			_press(name_)
			return
	if at.x < _canvas.size.x * 0.42 and at.y > _canvas.size.y * 0.22 and _move_finger == -1:
		_move_finger = finger
		_origin = at
		_knob = at
	elif _look_finger == -1:
		_look_finger = finger

func _up(finger: int) -> void:
	if finger == _move_finger:
		_move_finger = -1
		move = Vector2.ZERO
		run = false
	if finger == _look_finger:
		_look_finger = -1
	_held.erase(finger)

func _drag(finger: int, at: Vector2, by: Vector2) -> void:
	if finger == _move_finger:
		var pull := (at - _origin) / (STICK * _u)
		var far := pull.length()
		run = far > RUN_AT and pull.y < -0.5 * far
		move = pull.limit_length(1.0) if far > 0.16 else Vector2.ZERO
		_knob = _origin + pull.limit_length(RUN_AT) * STICK * _u
	elif finger == _look_finger or _held.get(finger, "") in ["fire", "aim"]:
		_look(by) # с пальцем на «огне» или «прицеле» тоже можно доводить

func _look(by: Vector2) -> void:
	if not _active():
		return
	var aim := player.gun.aim if player.gun else 0.0
	var sense: float = 3.6 / _canvas.size.y * float(O4Save.options.sense) * lerpf(1.0, 0.5, aim)
	player.rotate_y(-by.x * sense)
	var flip := -1.0 if O4Save.options.invert else 1.0
	player.pitch = clampf(player.pitch - by.y * sense * 0.8 * flip, -1.45, 1.45)

func _press(name_: String) -> void:
	var gun := player.gun
	match name_:
		"fire":
			player.fire()
		"aim":
			if gun.drawn:
				gun.aiming = not gun.aiming
			else:
				gun.draw(true)
		"reload": _key(KEY_R)
		"swap": _key(KEY_Q)
		"torch": _key(KEY_F)
		"heal": _key(KEY_H)
		"throw": _key(KEY_G)
		"jump": _key(KEY_SPACE)
		"use": _key(KEY_E)
		"goal": _key(KEY_TAB)
		"pause": _key(KEY_ESCAPE)
		"crouch": crouch = not crouch
		"turn": _turn_left = PI

func _release_all() -> void:
	_move_finger = -1
	_look_finger = -1
	_held.clear()
	move = Vector2.ZERO
	run = false
	_turn_left = 0.0

func _process(delta: float) -> void:
	var on := _active()
	if on != _shown:
		_shown = on
		_canvas.visible = on
		if not on:
			_release_all()
	if not on:
		return
	if _turn_left > 0.0:
		var step := minf(_turn_left, delta * 13.0)
		player.rotate_y(step)
		_turn_left -= step
	_layout()
	_canvas.queue_redraw()

## ---------- рисование ----------

func _paint() -> void:
	var hud := _hud()
	if _buttons.is_empty() or (hud and hud.paper.visible):
		return
	var u := _u
	var rest: Vector2 = _buttons["_left"][0]
	var centre := _origin if _move_finger != -1 else rest
	var knob := _knob if _move_finger != -1 else rest
	var alpha := 1.0 if _move_finger != -1 else 0.55
	_canvas.draw_circle(centre, STICK * u, Color(0, 0, 0, 0.20 * alpha))
	_canvas.draw_arc(centre, STICK * u, 0.0, TAU, 64, Color(RED if run else INK, 0.55 * alpha), 2.0 * u, true)
	for way: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		_chevron(centre + way * (STICK - 20.0) * u, way, 9.0 * u, Color(INK, 0.45 * alpha))
	_canvas.draw_circle(knob, 46.0 * u, Color(INK, 0.22 * alpha))
	_canvas.draw_arc(knob, 46.0 * u, 0.0, TAU, 40, Color(INK, 0.80 * alpha), 2.5 * u, true)
	for name_: String in _buttons:
		if name_ != "_left":
			_button(name_, _buttons[name_][0], _buttons[name_][1])

func _chevron(at: Vector2, way: Vector2, s: float, color: Color) -> void:
	var side := way.orthogonal()
	_canvas.draw_polyline(PackedVector2Array([at - way * s * 0.5 + side * s, at + way * s * 0.5, at - way * s * 0.5 - side * s]), color, 2.0 * _u, true)

func _button(name_: String, at: Vector2, r: float) -> void:
	var down := _held.values().has(name_)
	var lit: bool = down or (name_ == "aim" and player.gun.aiming) or (name_ == "crouch" and crouch) or (name_ == "torch" and player.torch_on)
	var rim := RED if name_ == "fire" else (AMBER if name_ == "use" else INK)
	var s := r * 0.46
	var w := maxf(2.2 * _u, r * 0.055)
	_canvas.draw_circle(at, r, Color(0, 0, 0, 0.52 if down else 0.30))
	if lit:
		_canvas.draw_circle(at, r - 4.0 * _u, Color(rim, 0.22))
	_canvas.draw_arc(at, r, 0.0, TAU, 56, Color(rim, 0.95 if lit else 0.58), 2.2 * _u, true)
	var ink := Color(INK, 1.0 if lit else 0.82)
	var line := func(points: Array) -> void:
		var path := PackedVector2Array()
		for p: Vector2 in points:
			path.append(at + p * s)
		_canvas.draw_polyline(path, ink, w, true)
	match name_:
		"fire": # пуля
			var shell := PackedVector2Array()
			for p: Vector2 in [Vector2(-0.3, 0.8), Vector2(-0.3, -0.25), Vector2(-0.18, -0.65), Vector2(0, -0.85), Vector2(0.18, -0.65), Vector2(0.3, -0.25), Vector2(0.3, 0.8)]:
				shell.append(at + p * s)
			_canvas.draw_colored_polygon(shell, ink)
			line.call([Vector2(-0.42, 0.95), Vector2(0.42, 0.95)])
		"aim": # прицел
			_canvas.draw_arc(at, s * 0.62, 0.0, TAU, 32, ink, w, true)
			for way: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
				_canvas.draw_line(at + way * s * 0.35, at + way * s, ink, w, true)
		"reload": # круговая стрелка
			_canvas.draw_arc(at, s * 0.75, -0.3, PI * 1.55, 30, ink, w, true)
			line.call([Vector2(-0.2, -1.0), Vector2(0.12, -0.74), Vector2(-0.18, -0.45)])
		"swap": # две встречные стрелки
			line.call([Vector2(-0.8, -0.35), Vector2(0.8, -0.35), Vector2(0.45, -0.65)])
			line.call([Vector2(0.8, 0.35), Vector2(-0.8, 0.35), Vector2(-0.45, 0.65)])
		"crouch":
			line.call([Vector2(-0.6, -0.55), Vector2(0, -0.05), Vector2(0.6, -0.55)])
			line.call([Vector2(-0.6, 0.1), Vector2(0, 0.6), Vector2(0.6, 0.1)])
		"jump":
			line.call([Vector2(-0.6, 0.2), Vector2(0, -0.45), Vector2(0.6, 0.2)])
			line.call([Vector2(-0.6, 0.65), Vector2(0.6, 0.65)])
		"turn": # разворот на 180°
			line.call([Vector2(-0.55, 0.8), Vector2(-0.55, -0.2), Vector2(-0.3, -0.65), Vector2(0.3, -0.65), Vector2(0.55, -0.2), Vector2(0.55, 0.55)])
			line.call([Vector2(0.22, 0.25), Vector2(0.55, 0.65), Vector2(0.88, 0.25)])
		"torch":
			line.call([Vector2(-0.8, -0.3), Vector2(0.0, -0.3), Vector2(0.4, -0.6), Vector2(0.4, 0.6), Vector2(0.0, 0.3), Vector2(-0.8, 0.3), Vector2(-0.8, -0.3)])
			for p: Vector2 in [Vector2(0.95, -0.55), Vector2(1.0, 0.0), Vector2(0.95, 0.55)]:
				line.call([p * 0.68, p])
		"heal":
			_canvas.draw_rect(Rect2(at + Vector2(-0.2, -0.7) * s, Vector2(0.4, 1.4) * s), ink)
			_canvas.draw_rect(Rect2(at + Vector2(-0.7, -0.2) * s, Vector2(1.4, 0.4) * s), ink)
		"throw": # бутылка
			line.call([Vector2(-0.15, -0.9), Vector2(0.15, -0.9), Vector2(0.15, -0.35), Vector2(0.4, 0.0), Vector2(0.4, 0.85), Vector2(-0.4, 0.85), Vector2(-0.4, 0.0), Vector2(-0.15, -0.35), Vector2(-0.15, -0.9)])
		"use": # рука-указатель: кружок в кружке
			_canvas.draw_circle(at, s * 0.34, ink)
			_canvas.draw_arc(at, s * 0.8, 0.0, TAU, 40, ink, w, true)
		"pause":
			for x: float in [-0.45, 0.15]:
				_canvas.draw_rect(Rect2(at + Vector2(x, -0.65) * s, Vector2(0.3, 1.3) * s), ink)
		"goal": # список
			for y: float in [-0.55, 0.0, 0.55]:
				_canvas.draw_circle(at + Vector2(-0.65, y) * s, w * 0.8, ink)
				line.call([Vector2(-0.3, y), Vector2(0.75, y)])
