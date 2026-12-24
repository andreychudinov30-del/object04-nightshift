class_name O4Game
extends Node
## Ведущий игры: меню, сюжет и задания, контрольные точки, чудовища, страх, смерть и финал.
## Работает, когда уровень запущен сам (F5). Если карта вставлена в другую сцену, ведущий молчит.

signal advanced(what: String) ## случилось событие сюжета: удобно для проверок и своих сцен

@export var enabled := true
@export var scares := true ## случайные шорохи, гром и шаги за спиной
var demo := false ## снимки и проверки карты: игра не вмешивается
var active := false
var playing := false
var flags := {} ## что уже случилось
var taken: Array = [] ## какие предметы подобраны

var level: O4Level
var player: O4Player
var hud: O4Hud
var film: O4Film
var audio: O4Audio
var menu: O4Menu
var director: O4Director
var generator: O4Generator
var gate: O4Gate
var lever: O4Button
var beasts := {} ## имя -> O4Monster

const START := Vector3(-1.6, 1.75, 3.4)
## Предметы: имя -> [вид, место, поворот, сколько патронов, бумага, остаётся лежать]
const ITEMS := {
	"klyuch": ["Klyuch", Vector3(11.22, 2.87, -28.72), 0.6, 0, "", false],
	"pistolet": ["pistol", Vector3(11.44, 2.87, -28.42), 1.9, 16, "", false],
	"tetrad7": ["Tetrad", Vector3(11.30, 2.87, -29.42), 0.35, 0, "motorist", true],
	"pat_dom7": ["Patrony", Vector3(11.50, 2.66, -31.80), 0.4, 8, "", false],
	"apt_vahta": ["Aptechka", Vector3(16.90, 1.08, -113.58), 0.2, 0, "", false],
	"pat_vahta": ["Patrony", Vector3(19.55, 1.10, -113.20), 1.1, 8, "", false],
	"pat_ostanovka": ["Patrony", Vector3(-12.75, 0.45, -128.40), 0.8, 8, "", false],
	"predohranitel": ["Predohranitel", Vector3(15.24, 3.80, -132.05), 0.5, 0, "", false],
	"tetrad14": ["Tetrad", Vector3(15.22, 3.80, -131.50), -0.3, 0, "rules", true],
	"pat_14": ["Patrony", Vector3(15.24, 3.80, -132.62), 0.9, 8, "", false],
	"pat_dizel": ["Patrony", Vector3(-6.40, 1.30, -193.55), 0.3, 16, "", false],
	"apt_podsobka": ["Aptechka", Vector3(24.50, 1.20, -191.45), 1.4, 0, "", false],
	"pat_podsobka": ["Patrony", Vector3(24.50, 1.20, -191.95), 0.5, 8, "", false],
	"apt_disp": ["Aptechka", Vector3(-20.60, -5.95, -250.95), 0.3, 0, "", false],
	"pat_disp": ["Patrony", Vector3(-21.60, -5.95, -250.95), 1.0, 8, "", false],
	"delo": ["Papka", Vector3(18.0, -7.0, -248.6), 0.2, 0, "file", false],
}
## Куда ведёт стрелка: задание -> место.
const AIMS := {
	"road": Vector3(0.5, 1.8, -16.0), "key": Vector3(11.22, 2.1, -28.72), "leave7": Vector3(0.0, 0.3, -98.5),
	"fuse": Vector3(15.24, 3.3, -132.05), "escape": Vector3(29.0, 0.3, -152.0), "yard": Vector3(-8.7, 0.2, -190.9),
	"start": Vector3(-8.7, 0.2, -190.9), "lever": Vector3(3.8, 0.1, -204.7), "down": Vector3(-23.9, -7.0, -249.2),
	"file": Vector3(18.0, -7.0, -248.6), "run": Vector3(-28.9, -7.0, -252.0),
}
const YARD := AABB(Vector3(-13, -2, -205.2), Vector3(49, 8, 32))
const ROAD := AABB(Vector3(-14, 0, -97), Vector3(32, 6, 76))
const QUARTER := AABB(Vector3(-16, -1, -160), Vector3(30, 5, 62))
const DORM := AABB(Vector3(13.5, -1, -157), Vector3(15, 8, 50))
const FLOOR2 := AABB(Vector3(13.5, 2.8, -152), Vector3(15, 2.6, 45)) ## второй этаж общежития
const BACK := AABB(Vector3(26.6, -1, -176), Vector3(22, 6, 72))
const STACKS := AABB(Vector3(-8, -8, -251), Vector3(28.5, 4, 13.6))

## ---------- что у каждой главы своё ----------

const SCENES := {1: "res://level1/level1.tscn", 2: "res://level2/level2.tscn"}

func chapter() -> int:
	return 1

func nav_file() -> String:
	return "res://level1/map/nav.res"

func things() -> Dictionary:
	return ITEMS

func aims() -> Dictionary:
	return AIMS

func goal_text(task: String) -> String:
	return O4Story.GOALS.get(task, "")

func death_text(who: String) -> String:
	return O4Story.DEATHS.get(who, O4Story.DEATHS[""])

func death_line() -> String:
	return ["r21", "r22", "r23"].pick_random()

func first_place() -> Vector3:
	return START

func first_yaw() -> float:
	return 0.0

func first_card() -> PackedStringArray:
	return ["23 ОКТЯБРЯ 1985", "Ночная смена. Без четверти четыре"]

## Откуда и куда смотрит камера меню.
func title_view() -> PackedVector3Array:
	return [Vector3(-2.5, 2.75, 10.6), Vector3(0.8, 2.3, -10.0)]

func speaker(id: String) -> String:
	return "ВЫ" if id.begins_with("own") else "РАЦИЯ"

## Звучит ли реплика из рации в руке.
func by_radio(id: String) -> bool:
	return not id.begins_with("own")

var _talk := {} ## реплики, которые уже прозвучали
var _hiss: AudioStreamPlayer
var _cam: Camera3D
var _fear := 0.0
var _chase := 0.0
var _scare := 18.0
var _storm := 25.0
var _seen := {}
var _tick := 0.0
var _ending := false
var _time := 0.0
var _cry: AudioStreamPlayer3D
var _task := "" ## текущее задание
var _guest := 80.0 ## через сколько секунд из темноты придёт Бабадук
var _look := 0.0

func _ready() -> void:
	level = get_parent() as O4Level
	set_process(false)
	if not enabled or demo or level == null or get_tree().current_scene != level:
		return
	active = true
	_begin.call_deferred()

func _begin() -> void:
	player = level.get_node("Player")
	hud = level.get_node("Hud")
	film = level.get_node("Film")
	director = level.get_node_or_null("Director")
	process_mode = Node.PROCESS_MODE_ALWAYS
	O4Save.load_options()
	audio = O4Audio.new()
	audio.name = "Audio"
	add_child(audio)
	audio.line_started.connect(func(id: String, text: String, seconds: float) -> void:
		hud.say(speaker(id), text, seconds)
		if by_radio(id) and playing:
			player.hands.gesture("fp_radio"))
	_hiss = audio._player(&"Voice", -60.0)
	_hiss.stream = O4Audio.take("pomehi_radio", true)
	menu = O4Menu.new()
	menu.name = "Menu"
	menu.world = level
	menu.chapter = chapter()
	add_child(menu)
	menu.apply()
	menu.start_new.connect(func(which: int) -> void:
		if which == chapter():
			new_game()
		else:
			O4Save.fresh = true
			travel(which))
	menu.resumed.connect(_unpause)
	menu.carry_on.connect(func() -> void:
		O4Save.resume = true
		get_tree().paused = false
		var where := int(O4Save.point.get("chapter", 1))
		if where == chapter():
			get_tree().reload_current_scene()
		else:
			travel(where))
	var region := NavigationRegion3D.new()
	region.navigation_mesh = load(nav_file())
	var map := level.get_world_3d().navigation_map
	NavigationServer3D.map_set_cell_size(map, 0.12)
	NavigationServer3D.map_set_cell_height(map, 0.1)
	level.add_child(region)
	player.mortal = true
	player.noise.connect(make_noise)
	player.died.connect(_die)
	player.hurt_by.connect(func(_amount: float, _from: Vector3) -> void:
		film.hurt = 1.0
		audio.hit("bol_%d" % randi_range(1, 3), -5.0))
	player.gun.fired.connect(_after_shot)
	_stage()
	set_process(true)
	if O4Save.fresh:
		film.fade = 1.0
		new_game()
	elif O4Save.resume and O4Save.has_point() and int(O4Save.point.get("chapter", 1)) == chapter():
		_restore(O4Save.point)
	else:
		_title()
	O4Save.fresh = false
	O4Save.resume = false

## Подключает всё, что есть только на карте этой главы.
func _stage() -> void:
	generator = level.get_node("Generator")
	gate = level.get_node("ArchiveGate")
	lever = level.find_child("Lever", true, false) as O4Button
	generator.tries = maxi(generator.tries, 2)
	generator.blocked = "Нужен предохранитель"
	generator.asked.connect(_fuse_box)
	generator.failed.connect(_diesel_coughs)
	generator.started.connect(_diesel_runs)
	lever.pressed.connect(_lever_down)
	gate.opened.connect(func() -> void: mark("gate"))
	for scene in ["SCENE_Kitchen_Sutuly", "SCENE_Dorm_Babadook"]: # вместо фигур — настоящие, они умеют охотиться
		director.done[scene] = true
	if randf() < 0.5: # из подсобки Белолицый выглядывает не каждый раз
		director.done["SCENE_Utility_Belolicy"] = true
	var shed := door("generator_door")
	shed._set_angle(0.0)
	shed.lock()
	shed.refused.connect(func() -> void:
		if flags.has("key"):
			shed.unlock()
			O4Audio.at(shed, "klyuchi", 4.0)
			shed.interact.call_deferred(player)
		else:
			hud.tip("Заперто. Ключ у моториста, дом № 7", 5.0))
	door("sector2").opened.connect(_finish)
	door("sector2").monsters = false
	level.find_child("Raport_dispetchera", true, false).read.connect(func() -> void: mark("report"))
	_zones()

## Переход в другую главу: темнота, название и загрузка.
func travel(which: int) -> void:
	menu.hide_all()
	get_tree().paused = false
	playing = false
	player.held = true
	audio.mood("", -8.0, 0.6)
	if film.fade < 0.99:
		await film.fade_to(1.0, 0.8).finished
	hud.active = false
	hud.card(["", "ГЛАВА ПЕРВАЯ", "ГЛАВА ВТОРАЯ"][which], ["", "Ночная смена", "Зимняя смена"][which])
	var path: String = SCENES[which]
	ResourceLoader.load_threaded_request(path)
	await get_tree().create_timer(1.6).timeout
	while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await get_tree().process_frame
	var scene := ResourceLoader.load_threaded_get(path) as PackedScene
	if scene:
		get_tree().change_scene_to_packed(scene)
	else:
		get_tree().change_scene_to_file(path)

func door(what: String) -> O4Door:
	return level.get_node("Doors/Door_" + what)

## ---------- начало ----------

func _title() -> void:
	player.held = true
	player.set_torch(false)
	player.hands.visible = false
	hud.active = false
	hud.dot.visible = false
	_cam = Camera3D.new()
	_cam.fov = 46.0
	_cam.far = 420.0
	level.add_child(_cam)
	_cam.look_at_from_position(title_view()[0], title_view()[1])
	_cam.make_current()
	film.fade = 1.0
	film.fade_to(0.0, 3.0)
	audio.mood(_place(), -7.0, 2.0)
	menu.open("title")

func new_game() -> void:
	menu.hide_all()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	O4Save.forget()
	flags = {}
	taken = []
	await film.fade_to(1.0, 0.9).finished
	_enter(first_place(), first_yaw())
	hud.card(first_card()[0], first_card()[1])
	await get_tree().create_timer(3.4, false).timeout
	hud.card("")
	film.fade_to(0.0, 2.6)
	_play()
	_save("start")
	_first_words()

func _first_words() -> void:
	for id in ["r01", "r02", "r03"]:
		say(id)
	hud.tip(O4Story.HINTS.move, 12.0)

## Ставит игрока в начало сцены и отдаёт ему камеру.
func _enter(at: Vector3, yaw: float) -> void:
	player.global_position = at
	player.velocity = Vector3.ZERO
	player.rotation.y = yaw
	player.pitch = 0.0
	if _cam:
		_cam.queue_free()
		_cam = null
	player.hands.visible = true
	player.hands.camera.make_current()
	level.teleported(at + Vector3.UP)
	_place_items()

func _play() -> void:
	player.held = false
	player.set_torch(true)
	hud.active = true
	playing = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_tick = 0.0

func _place_items() -> void:
	for id: String in things():
		if taken.has(id):
			continue
		var of: Array = things()[id]
		var item := O4Pickup.new()
		item.name = "Predmet_" + id
		item.id = id
		item.what = of[0]
		item.count = of[3]
		item.paper = of[4]
		item.stays = of[5]
		level.add_child(item)
		item.global_position = of[1]
		item.rotation.y = of[2]
		item.taken.connect(_picked.bind(id))

## ---------- сохранение ----------

func _save(what: String) -> void:
	if flags.has("cp_" + what):
		return
	flags["cp_" + what] = true
	var at := player.global_position
	O4Save.store({"name": what, "at": [at.x, at.y, at.z], "yaw": player.rotation.y, "health": player.health, "meds": player.meds, "gun": [player.gun.owned, player.gun.mag, player.gun.reserve], "flags": flags.duplicate(), "taken": taken.duplicate(), "talk": _talk.keys(), "done": director.done.keys() if director else [], "chapter": chapter()}.merged(_more_to_save()))
	if what != "start":
		hud.tip("Контрольная точка", 2.5)

## Что ещё запомнить в контрольной точке этой главы.
func _more_to_save() -> Dictionary:
	return {}

func _restore(p: Dictionary) -> void:
	flags = p.flags.duplicate()
	taken = p.taken.duplicate()
	for id in p.get("talk", []):
		_talk[id] = true
	for point in p.get("done", []) if director else []:
		director.done[point] = true
		var stage: Node = level.find_child(point, true, false)
		if stage is O4EventPoint:
			stage.clear()
	film.fade = 1.0
	_enter(Vector3(p.at[0], p.at[1] + 0.05, p.at[2]), p.yaw)
	player.health = maxf(p.health, 70.0)
	player.meds = int(p.meds)
	if p.gun[0]: # после смерти патронов не меньше обоймы: тупика не будет
		player.gun.owned = true
		player.gun.mag = maxi(int(p.gun[1]), 4)
		player.gun.reserve = maxi(int(p.gun[2]), 8)
		player.gun.draw(true)
	_resume_things(p)
	_items_text()
	await get_tree().create_timer(0.5, false).timeout
	film.fade_to(0.0, 1.8)
	_play()
	_resume_stage(p.name)

## Возвращает карту в то состояние, в котором её застала контрольная точка.
func _resume_things(_p: Dictionary) -> void:
	if flags.has("inserted"):
		generator.blocked = ""
	elif flags.has("fuse"):
		generator.blocked = "Вставить предохранитель"
	if flags.has("power"):
		generator.resume()
	if flags.has("gate"):
		lever.used = true
		gate.resume()

## С какого места продолжается сюжет.
func _resume_stage(point: String) -> void:
	match point:
		"start": _first_words()
		"key": _arm_road()
		"quarter": _arm_street()
		"dorm": _arm_street()
		"fuse": _arm_dorm(true)
		"yard": _arm_back()
		"power": _arm_yard(true)
		"report": _arm_stacks()
		"file": _run_begins()

## ---------- события ----------

func mark(what: String) -> void:
	if flags.has(what):
		return
	flags[what] = true
	_tick = 0.0
	advanced.emit(what)
	_marked(what)

func _marked(what: String) -> void:
	match what:
		"report":
			say("r16")
			_arm_stacks()
			_save("report")

func say(id: String, now := false) -> void:
	if _talk.has(id):
		return
	_talk[id] = true
	audio.say(id, now)

func _on(zone: String, action: Callable) -> void:
	(level.get_node("Events/" + zone) as O4Zone).entered.connect(func(_who: O4Player) -> void:
		if playing and player.alive:
			action.call())

func _zones() -> void:
	_on("Z03_House", func() -> void:
		mark("house"))
	_on("Z04_QuarterEntry", func() -> void:
		if flags.has("key") and not flags.has("fuse"):
			_drop("road")
			say("r07")
			_arm_street()
			_save("quarter"))
	_on("Z07_DormHall", func() -> void:
		if not flags.has("fuse"):
			say("r08")
			_save("dorm"))
	_on("Z08_DormCorridor", func() -> void: _arm_dorm(false))
	_on("Z10_BackYard", func() -> void:
		if flags.has("fuse") and not flags.has("power"):
			_drop("kitchen")
			_drop("dark")
			say("r10")
			_arm_back()
			_save("yard"))
	_on("Z11_TechYard", func() -> void:
		_drop("white")
		if flags.has("fuse") and flags.has("key") and not flags.has("power"):
			say("r11")
			_save("tech"))
	_on("Z13_Utility", func() -> void:
		await get_tree().create_timer(randf_range(4.0, 9.0), false).timeout
		if is_inside_tree() and playing and player.alive and player.global_position.y > -2.0:
			_beast("utility", "whiteface", _lair("utility", "lever", {"box": YARD, "least": 8.0, "most": 24.0, "other": Vector3(20.0, 0.2, -186.0)}), {"leash": YARD, "stare_limit": 5.0, "returns": false}))
	_on("Z14_Vestibule", func() -> void:
		if flags.has("gate"):
			say("r13"))
	_on("Z15_Airlock", func() -> void:
		for id: String in ["yard_a", "yard_b", "yard_c", "utility"]:
			_drop(id)
		_start_cry())
	_on("Z16_Corridor", func() -> void:
		mark("below")
		_save("below"))
	_on("Z17_Observation", func() -> void:
		if not flags.has("file"):
			say("r14"))
	_on("Z18_Dispatch", func() -> void:
		if flags.has("file"):
			return
		mark("dispatch")
		say("r15")
		get_tree().create_timer(40.0, false).timeout.connect(func() -> void: # не нашёл рапорт — рация подскажет сама
			if is_instance_valid(self) and playing:
				mark("report")))

func _picked(_what: String, id: String) -> void:
	if not taken.has(id) and not things()[id][5]:
		taken.append(id)
	if things()[id][4] != "":
		flags["read_" + id] = true
	_got(id)

## Предмет в руках: что теперь.
func _got(id: String) -> void:
	match id:
		"klyuch":
			mark("key")
			_items_text()
			_house_wakes()
		"pistolet":
			mark("pistol")
			hud.tip(O4Story.HINTS.gun, 11.0)
		"predohranitel":
			mark("fuse")
			_items_text()
			generator.blocked = "Вставить предохранитель"
			_fuse_taken()
		"delo":
			mark("file")
			_items_text()
			_drop("shelf") # пока игрок читает, никто не подкрадётся
			_drop("guest")
			_file_taken()
		_:
			_tip_heal(id)

func _tip_heal(id: String) -> void:
	if things()[id][0] == "Aptechka" and not flags.has("tip_heal"):
		flags["tip_heal"] = true
		hud.tip(O4Story.HINTS.heal + ". Аптечек: %d" % player.meds, 6.0)

func _items_text() -> void:
	hud.items.clear()
	if flags.has("key") and not flags.has("power"):
		hud.items.append("Ключ от дизельной")
	if flags.has("fuse") and not flags.has("inserted"):
		hud.items.append("Предохранитель")
	if flags.has("file"):
		hud.items.append("Пропуск в сектор 2")

## Дом 7: ключ взят. В дом кто-то стучится, потом тишина. На дороге уже ходят.
func _house_wakes() -> void:
	say("r05")
	_arm_road()
	_save("key")
	await get_tree().create_timer(9.0, false).timeout
	if not _still("key", "cp_quarter"):
		return
	var back := door("dom7_back")
	for i in 3:
		if not is_instance_valid(back):
			return
		O4Audio.at(back, "udar_dver_%d" % (i + 1), 8.0, 0.0, 0.9, true)
		if player.global_position.distance_to(back.global_position) < 9.0:
			player.shake(0.4)
		await get_tree().create_timer(0.8 + 0.5 * i, false).timeout

func _still(yes: String, no: String) -> bool:
	return is_inside_tree() and playing and player.alive and flags.has(yes) and not flags.has(no)

func _fuse_taken() -> void:
	say("r09")
	_save("fuse")
	_arm_dorm(true)

func _fuse_box() -> void:
	if not flags.has("fuse"):
		hud.tip("Гнездо предохранителя пустое. Запасной был у электрика в общежитии", 6.0)
		return
	flags["inserted"] = true
	generator.blocked = ""
	O4Audio.at(generator, "predohranitel", 5.0)
	_items_text()
	hud.tip("Предохранитель на месте. Теперь стартёр", 4.0)
	advanced.emit("inserted")

func _diesel_coughs() -> void:
	make_noise(generator.global_position, 45.0)
	_arm_yard(false)

func _diesel_runs() -> void:
	mark("power")
	_items_text()
	make_noise(generator.global_position, 60.0)
	_arm_yard(false)
	_save("power")
	say("r12", true)
	audio.hit("gul", -8.0)

func _lever_down() -> void:
	mark("lever")
	make_noise(lever.global_position, 40.0)
	await get_tree().create_timer(2.5, false).timeout
	if is_instance_valid(gate) and player.alive:
		make_noise(gate.global_position, 45.0)
		_beast("yard_c", "hunched", _lair("yard_c", "lever", {"box": YARD, "least": 28.0, "most": 46.0, "wide": 14.0, "other": Vector3(1.0, 0.2, -177.0)}), {"leash": YARD, "interest": gate.global_position})

func _file_taken() -> void:
	var card := hud.paper
	var waited := 0.0
	while card.visible and waited < 25.0:
		await get_tree().process_frame
		waited += get_process_delta_time()
	if not playing or not player.alive:
		return
	say("r17")
	_save("file")
	while audio.is_talking():
		await get_tree().process_frame
	_run_begins()

## ---------- чудовища ----------

func make_noise(at: Vector3, radius: float) -> void:
	for beast in pack():
		beast.hear(at, radius)

## Все, кто сейчас есть на карте.
func pack() -> Array[O4Monster]:
	var all: Array[O4Monster] = []
	for beast in beasts.values():
		if is_instance_valid(beast) and not beast.is_queued_for_deletion():
			all.append(beast)
	return all

## Новое место для чудовища: возле дороги игрока к заданию, но не у него на глазах.
func _lair(id: String, task: String, how: Dictionary) -> Vector3:
	return O4Lair.find("Beast_" + id, player, aims()[task], how)

## Две точки рядом с местом: спокойный Сутулый бродит между ними.
func _beat(at: Vector3, inside: AABB) -> Array:
	var map := level.get_world_3d().navigation_map
	var all := [at]
	for i in 12:
		var turn := randf() * TAU
		var spot := NavigationServer3D.map_get_closest_point(map, at + Vector3(sin(turn), 0, cos(turn)) * randf_range(8.0, 16.0))
		if inside.has_point(spot + Vector3.UP * 0.1) and spot.distance_to(at) > 5.0:
			all.append(spot)
			break
	return all

## Ставит чудовище один раз. Настройки: leash, patrol, ear, interest (сразу идёт туда), state, returns, speed, life.
func _beast(id: String, kind: String, at: Vector3, how := {}) -> O4Monster:
	if beasts.has(id):
		return beasts[id] if is_instance_valid(beasts[id]) else null
	var beast := O4Monster.new()
	beast.name = "Beast_" + id
	beast.kind = kind
	for key: String in ["leash", "ear", "speed", "returns", "stare_limit", "fury", "state", "life", "patience"]:
		if how.has(key):
			beast.set(key, how[key])
	if how.has("patrol"):
		beast.patrol = PackedVector3Array(how.patrol)
	beasts[id] = beast
	level.add_child(beast)
	var map := level.get_world_3d().navigation_map
	beast.global_position = NavigationServer3D.map_get_closest_point(map, at) if not how.get("exact", false) else at
	beast.rotation.y = how.get("yaw", 0.0)
	beast.noticed.connect(_noticed)
	beast.dead.connect(func(_who: O4Monster) -> void:
		advanced.emit("kill_" + id)
		audio.hit("vzdoh", -12.0))
	if how.has("interest"):
		beast.interest = how.interest
		beast.wake()
	return beast

func _drop(id: String) -> void:
	if beasts.has(id) and is_instance_valid(beasts[id]):
		beasts[id].dismiss()

func _noticed(who: O4Monster) -> void:
	audio.hit("udar_%d" % randi_range(1, 3), -4.0)
	_chase = 5.0
	if who.kind == "hunched" and not flags.has("tip_hunched"):
		flags["tip_hunched"] = true
		hud.tip(O4Story.HINTS.hunched, 9.0)
	elif who.kind == "babadook" and not flags.has("tip_dark"):
		flags["tip_dark"] = true
		hud.tip(O4Story.HINTS.dark, 9.0)

func _arm_road() -> void:
	var at := _lair("road", "leave7", {"box": ROAD, "least": 15.0, "most": 46.0, "wide": 9.0, "other": Vector3(0.6, 1.8, -58.0)})
	_beast("road", "hunched", at, {"leash": ROAD, "patrol": _beat(at, ROAD), "ear": 0.9})

func _arm_street() -> void:
	var at := _lair("street", "fuse", {"box": QUARTER, "least": 14.0, "most": 46.0, "wide": 9.0, "other": Vector3(-5.0, 0.2, -141.0)})
	_beast("street", "hunched", at, {"leash": QUARTER, "patrol": _beat(at, QUARTER), "ear": 0.9})

## Общежитие. До предохранителя Сутулый стоит тихо: то на кухне над столом, то в любом другом углу. После — охотится.
## Бабадук ждёт в темноте второго этажа и бросается сам.
func _arm_dorm(hunting: bool) -> void:
	if flags.has("power"):
		return
	if not beasts.has("kitchen"):
		var corner := _lair("kitchen", "fuse", {"box": FLOOR2, "least": 9.0, "most": 34.0, "wide": 5.0, "open": 14.0, "other": Vector3.INF})
		if (randf() < 0.22 and not O4Lair.used.get("table", false)) or corner == Vector3.INF:
			O4Lair.used["table"] = true
			_beast("kitchen", "hunched", Vector3(23.9, 3.3, -136.3), {"leash": DORM, "ear": 0.35, "state": "lean", "yaw": -PI * 0.5})
		else:
			O4Lair.used["table"] = false
			_beast("kitchen", "hunched", corner, {"leash": DORM, "ear": 0.35, "yaw": randf() * TAU})
	if hunting and beasts.has("dark") and not is_instance_valid(beasts.dark): # ушёл после первой встречи — вернётся ещё раз
		beasts.erase("dark")
	var dark: O4Monster = beasts.dark if beasts.has("dark") and is_instance_valid(beasts.dark) else null
	if not beasts.has("dark"):
		dark = _beast("dark", "babadook", _lair("dark", "fuse" if not hunting else "escape", {"box": FLOOR2, "least": 10.0, "most": 34.0, "wide": 3.0, "open": 15.0, "other": Vector3(20.4, 3.3, -148.6)}), {"leash": DORM})
	if dark and (hunting or dark.life <= 0.0):
		dark.life = 70.0
	if not hunting or not is_instance_valid(beasts.kitchen):
		return
	var cook: O4Monster = beasts.kitchen
	cook.ear = 1.0
	await get_tree().create_timer(7.0, false).timeout
	if is_instance_valid(cook) and cook.state in ["lean", "idle"] and player.alive:
		O4Audio.at(cook, "skrezhet", 9.0, 0.0, 1.0, true)
		cook.interest = player.global_position
		cook.wake()

func _arm_back() -> void:
	var white := _beast("white", "whiteface", _lair("white", "yard", {"box": BACK, "least": 11.0, "most": 36.0, "wide": 8.0, "other": Vector3(36.0, 0.3, -128.0)}), {"leash": BACK, "stare_limit": 9.0})
	if white and not flags.has("tip_white"):
		flags["tip_white"] = true
		hud.tip(O4Story.HINTS.white, 10.0)

## Технический двор: дизель слышно далеко. again — после смерти они начинают издалека.
func _arm_yard(again: bool) -> void:
	_beast("yard_a", "hunched", _lair("yard_a", "lever", {"box": YARD, "least": 26.0 if again else 18.0, "most": 44.0, "wide": 14.0, "other": Vector3(24.0, 0.2, -180.0)}), {"leash": YARD, "interest": generator.global_position, "ear": 0.8})
	if flags.has("power"):
		_beast("yard_b", "hunched", _lair("yard_b", "lever", {"box": YARD, "least": 34.0, "most": 48.0, "wide": 14.0, "other": Vector3(28.0, 0.2, -183.0)}), {"leash": YARD, "interest": generator.global_position, "ear": 0.8})

func _arm_stacks() -> void:
	_beast("shelf", "whiteface", _lair("shelf", "file", {"box": STACKS, "least": 9.0, "most": 52.0, "wide": 6.0, "other": Vector3(4.0, -7.0, -248.5)}), {"leash": STACKS, "stare_limit": 6.0})

## Бабадук приходит сам, раз в минуту-две: из темноты, каждый раз с другой стороны. Рядом с другими чудовищами не появляется.
func _invite(delta: float) -> void:
	if not flags.has("village") or flags.has("file") or _chase > 0.0 or _fear > 0.3 or player.reading:
		return
	_guest -= delta
	if _guest > 0.0 or audio.is_talking():
		return
	if beasts.has("dark") and is_instance_valid(beasts.dark):
		_guest = 20.0
		return
	var spot := _lair("guest", _task if aims().has(_task) else "lever", {"least": 9.0, "most": 24.0, "wide": 10.0})
	if spot == Vector3.INF:
		_guest = 9.0
		return
	_guest = randf_range(65.0, 125.0)
	_drop("guest")
	beasts.erase("guest")
	_beast("guest", "babadook", spot, {"life": 26.0, "patience": randf_range(1.0, 7.0), "returns": false})

## ---------- последняя погоня ----------

func _start_cry() -> void:
	if _cry or flags.has("file"):
		return
	_cry = AudioStreamPlayer3D.new()
	_cry.stream = O4Audio.take("scp_plach", true)
	_cry.unit_size = 5.0
	_cry.max_distance = 60.0
	_cry.bus = &"Hall"
	level.add_child(_cry)
	_cry.global_position = Vector3(-34.0, -6.0, -237.2)
	_cry.play()

func _run_begins() -> void:
	if flags.has("running"):
		return
	flags["running"] = true
	for id: String in ["shelf", "guest", "dark"]:
		_drop(id)
	if _cry:
		_cry.stop()
	director.done["SCENE_Chamber_Skromnik"] = true
	(level.find_child("SCENE_Chamber_Skromnik", true, false) as O4EventPoint).clear()
	say("r18", true)
	audio.alarm(true)
	audio.hit("scp_nachalo", 0.0)
	O4Audio.at(level.find_child("SCENE_Chamber_Skromnik", true, false), "scp_krik", 30.0, 4.0, 1.0, true)
	player.calm = 0.3
	player.stamina = 1.0
	var out := door("sector2")
	out.unlock()
	out.prompt = "Приложить пропуск"
	out.seconds = 0.8
	for what in ["stacks", "observation", "dispatch"]: # двери на пути распахнуты: бежать, а не искать ручку
		if not door(what).is_open():
			door(what).open(1.0, 0.7)
	advanced.emit("run")
	# он появляется, когда игрок выбегает в коридор, или через несколько секунд
	var waited := 0.0
	while waited < 8.0 and not (player.global_position.z > -238.6 and player.global_position.y < -5.0):
		await get_tree().physics_frame
		waited += 1.0 / 60.0
		if not player.alive or not is_inside_tree():
			return
	_beast("shy", "scp096", Vector3(26.0, -7.0, -235.4))
	audio.hit("udar_3", 0.0)

func _finish() -> void:
	if _ending or not flags.has("file"):
		return
	_ending = true
	playing = false
	player.held = true
	if beasts.has("shy") and is_instance_valid(beasts.shy):
		beasts.shy.awake = false
	advanced.emit("finish")
	await get_tree().create_timer(0.55, false).timeout
	audio.alarm(false)
	audio.mood("", -8.0, 0.2)
	audio.danger = 0.0
	audio.tired = 0.0
	_hiss.volume_db = -60.0
	hud.active = false
	hud.goal("")
	hud.dot.visible = false
	hud.hint.text = ""
	film.hurt = 0.0
	film.stress = 0.0
	film.fade_to(1.0, 0.25)
	O4Audio.at(player, "dver_vybita", 8.0, 0.0, 0.6, true)
	for beast in pack():
		beast.queue_free()
	await get_tree().create_timer(3.2, false).timeout
	audio.say("own01")
	await _spoken("own01")
	await get_tree().create_timer(1.6, false).timeout
	audio.say("r20")
	await _spoken("r20")
	await get_tree().create_timer(1.0, false).timeout
	audio.mood("fon_ulica", -9.0, 3.0)
	var s: Dictionary = O4Save.stats
	var papers := 0
	for key: String in flags:
		if key.begins_with("read_"):
			papers += 1
	hud.card("ОБЪЕКТ 04", "НОЧНАЯ СМЕНА\n\nВремя  %d:%02d     Смертей  %d\nВыстрелов  %d     Попаданий  %d     Упокоено  %d\nТетрадей прочитано  %d из 3\n\nСмена не кончилась" % [int(s.time) / 60, int(s.time) % 60, s.deaths, s.shots, s.hits, s.kills, papers])
	advanced.emit("end")
	await get_tree().create_timer(12.0, false).timeout
	O4Save.forget()
	hud.card("")
	await get_tree().create_timer(1.4, false).timeout
	O4Save.fresh = true
	travel(2)

func _spoken(id: String) -> void:
	var limit := 0.0
	while (audio.speaking == id or audio.queue.has(id)) and limit < 20.0:
		await get_tree().process_frame
		limit += get_process_delta_time()

## ---------- смерть ----------

func _die(who: String) -> void:
	playing = false
	O4Save.stats.deaths += 1
	audio.hush()
	audio.mood("", -8.0, 0.4)
	audio.alarm(false)
	audio.hit("udar_%d" % randi_range(1, 3), 1.0)
	player.gun.aiming = false
	film.hurt = 1.0
	var killer: O4Monster = null
	for beast in pack():
		if beast.kind == who and (killer == null or beast.to_player() < killer.to_player()):
			killer = beast
	if killer:
		killer.take(player)
		player.face(killer)
	advanced.emit("death")
	await get_tree().create_timer(1.25, false).timeout
	film.fade_to(1.0, 0.7)
	await get_tree().create_timer(1.1, false).timeout
	hud.active = false
	hud.goal("")
	hud.card(death_text(who))
	audio.say(death_line(), true)
	await get_tree().create_timer(4.6, false).timeout
	O4Save.resume = true
	get_tree().reload_current_scene()

## ---------- каждый кадр: страх, задание, музыка ----------

func _after_shot() -> void:
	if not flags.has("shot"):
		flags["shot"] = true

func _unhandled_input(event: InputEvent) -> void:
	if not active or not playing or not (event is InputEventKey and event.pressed and not event.echo):
		return
	if event.physical_keycode == KEY_ESCAPE:
		if hud.paper.visible: # сначала убрать листок
			hud.hide_note()
		elif get_tree().paused:
			if menu.page == "pause":
				_unpause()
		else:
			get_tree().paused = true
			menu.open("pause")
		get_viewport().set_input_as_handled()

func _unpause() -> void:
	O4Save.save_options()
	get_tree().paused = false
	menu.hide_all()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _process(delta: float) -> void:
	if get_tree().paused:
		return
	if _cam: # меню: камера чуть дышит
		_time += delta
		_cam.rotation += Vector3(sin(_time * 0.31), cos(_time * 0.23), 0.0) * 0.00012
		_storm -= delta
		if _storm < 0.0:
			_thunder()
		return
	if not playing:
		return
	O4Save.stats.time += delta
	_tick -= delta
	if _tick <= 0.0:
		_tick = 0.4
		_task = _goal()
		hud.goal(goal_text(_task))
		_watch_story()
	_look -= delta
	if _look <= 0.0:
		_look = 0.2
		_lead()
	_feel_fear(delta)
	_invite(delta)
	if scares:
		_haunt(delta)
	if director and director._player == null:
		director._player = player

## Первое невыполненное задание.
func _goal() -> String:
	var z := player.global_position.z
	if flags.has("file"):
		return "run" if flags.has("running") else ""
	if flags.has("report"):
		return "file"
	if flags.has("gate"):
		return "down"
	if flags.has("lever"):
		return "hold"
	if flags.has("power"):
		return "lever"
	if flags.has("fuse") and flags.has("key"):
		if DORM.has_point(player.global_position + Vector3.UP * 0.2) and player.global_position.x < 27.0:
			return "escape"
		return "start" if z < -174.0 else "yard"
	if flags.has("key"):
		return "leave7" if z > -96.0 else "fuse"
	return "road" if z > -14.0 and not flags.has("village") else "key"

## Стрелка: ведёт по той же сетке дорог, по которой ходят чудовища, на несколько шагов вперёд.
func _lead() -> void:
	if not aims().has(_task):
		hud.lead(Vector3.INF)
		return
	var way := NavigationServer3D.map_get_path(level.get_world_3d().navigation_map, player.global_position, aims()[_task], true)
	if way.size() < 2:
		hud.lead(Vector3.INF)
		return
	var ahead := way[way.size() - 1]
	var sum := 0.0
	for i in range(1, way.size()):
		var step := way[i - 1].distance_to(way[i])
		if sum < 3.5 and sum + step >= 3.5:
			ahead = way[i - 1].lerp(way[i], (3.5 - sum) / step)
		sum += step
	hud.lead(ahead, sum, _task == "run")

func _watch_story() -> void:
	var at := player.global_position
	if at.z < -13.0 and not flags.has("village"):
		mark("village")
		say("r04")
	if beasts.has("road") and is_instance_valid(beasts.road) and at.x < 9.0 and beasts.road.to_player() < 34.0 and beasts.road.state != "dead":
		say("r06")
		if not flags.has("tip_hunched"):
			flags["tip_hunched"] = true
			hud.tip(O4Story.HINTS.hunched, 9.0)
	for point in get_tree().get_nodes_in_group("event_point"): # первый взгляд на того, кто стоит в темноте
		if point is O4EventPoint and point.actor and not _seen.has(point.name) and _in_sight(point.actor.global_position + Vector3.UP * 1.5, 24.0, 0.95):
			_seen[point.name] = true
			if point.who not in ["duty_officer"]:
				audio.hit("udar_%d" % randi_range(1, 3), -9.0, randf_range(0.8, 0.95))
				_fear = maxf(_fear, 0.6)

func _in_sight(at: Vector3, far: float, cone: float) -> bool:
	var to := at - player.camera.global_position
	if to.length() > far or (-player.camera.global_basis.z).dot(to.normalized()) < cone:
		return false
	return player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(player.camera.global_position, at, 1, [player.get_rid()])).is_empty()

func _feel_fear(delta: float) -> void:
	var want := 0.0
	_chase -= delta
	for beast in pack():
		if not beast.visible or beast.state in ["dead", "away", "fallen"]:
			continue
		var far := beast.to_player()
		var near := clampf(1.0 - (far - 2.0) / 17.0, 0.0, 1.0)
		if beast.hunting():
			near = maxf(near, 0.6 * clampf(1.0 - (far - 20.0) / 30.0, 0.0, 1.0))
			if far < 32.0:
				_chase = 4.0
		want = maxf(want, near)
	_fear = lerpf(_fear, want, 1.0 - exp(-(3.0 if want > _fear else 0.7) * delta))
	audio.danger = maxf(_fear, 0.8 * (1.0 - smoothstep(20.0, 45.0, player.health)))
	audio.tired = 1.0 - smoothstep(0.12, 0.65, player.stamina)
	film.stress = _fear * 0.85
	film.hurt = move_toward(film.hurt, 0.55 * (1.0 - smoothstep(10.0, 55.0, player.health)), delta * 0.8)
	player.hands.torch.flicker = smoothstep(0.35, 1.0, _fear) * 0.85
	_hiss.volume_db = lerpf(-52.0, -17.0, sqrt(_fear)) if _fear > 0.12 else -60.0
	if _fear > 0.12 and not _hiss.playing:
		_hiss.play()
	elif _fear <= 0.05 and _hiss.playing:
		_hiss.stop()
	if _chase > 0.0:
		audio.mood("pogonya", -6.0, 0.35)
	elif _fear > 0.42:
		audio.mood("ryadom", -9.0, 1.0)
	else:
		audio.mood(_place(), -9.0, 2.5)

func _place() -> String:
	var at := player.global_position
	if at.y < -4.0:
		return "fon_arhiv"
	return "fon_trevoga" if level.shelter > 0.5 or at.z < -160.0 else "fon_ulica"

## Гром, шёпот, шаги за спиной: редко и не по расписанию.
func _haunt(delta: float) -> void:
	_storm -= delta
	if _storm <= 0.0 and player.global_position.y > -3.0:
		_thunder()
	_scare -= delta
	if _scare > 0.0 or _fear > 0.35 or audio.is_talking():
		return
	_scare = randf_range(24.0, 52.0)
	var behind := Marker3D.new()
	level.add_child(behind)
	behind.global_position = player.global_position + player.global_basis.z * randf_range(2.2, 4.5) + player.global_basis.x * randf_range(-2.0, 2.0) + Vector3.UP * 1.4
	get_tree().create_timer(6.0, false).timeout.connect(behind.queue_free)
	var inside := level.shelter > 0.5
	match randi() % 6:
		0, 1:
			O4Audio.at(behind, "shepot_%d" % randi_range(1, 8), 3.0, -3.0, randf_range(0.85, 1.05), inside)
		2:
			O4Audio.at(behind, "vzdoh", 2.5, -2.0, randf_range(0.8, 1.0), inside)
		3: # кто-то прошёл следом и остановился
			for i in 4:
				O4Audio.at(behind, "shag_monstr_%d" % randi_range(1, 4), 3.0, -9.0, 1.15, inside)
				await get_tree().create_timer(0.55, false).timeout
				if not is_instance_valid(behind):
					return
		4:
			behind.global_position += player.global_basis.z * 5.0
			O4Audio.at(behind, "skrezhet" if inside else "svist", 6.0, -9.0, randf_range(0.7, 0.95), inside)
		5:
			player.hands.torch.flicker = 1.0
			O4Audio.at(behind, "bab_stuk", 5.0, -6.0, randf_range(0.9, 1.1), inside)

func _thunder() -> void:
	_storm = randf_range(34.0, 75.0)
	level.thunder = 1.0
	await get_tree().create_timer(randf_range(0.5, 1.9), false).timeout
	if audio:
		audio.hit("grom_%d" % randi_range(1, 2), -7.0 - 12.0 * level.shelter, randf_range(0.85, 1.05))
