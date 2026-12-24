class_name O4Camp
extends O4Game
## Ведущий второй главы: зимний лагерь. Три плёнки, клуб, лёд озера и станция, где всё можно закончить по-разному.

const O := Vector3(1000, 0, 0) ## лагерь стоит в километре от карты первой главы
const STOL := AABB(O + Vector3(20, 3.9, -1), Vector3(22, 3.8, 14))
const HALL := AABB(O + Vector3(20.6, 3.9, -0.4), Vector3(13.0, 3.0, 12.8)) ## обеденный зал
const COOK := AABB(O + Vector3(34.4, 3.9, -0.4), Vector3(7.2, 3.0, 8.0)) ## кухня
const MED := AABB(O + Vector3(20, 3.9, 28), Vector3(16, 3.6, 9))
const KORP := AABB(O + Vector3(-46, 3.9, 38), Vector3(18, 3.6, 8))
const KLUB := AABB(O + Vector3(-44, 3.9, -15), Vector3(24, 5.6, 14))
const STATION := AABB(O + Vector3(2.5, 1.0, -141), Vector3(8, 3.4, 5.5))
const WOOD := AABB(O + Vector3(-14, 0, 53), Vector3(36, 11, 38))
const ALLEY := AABB(O + Vector3(-17, 2, 13), Vector3(33, 7, 35))
const WEST := AABB(O + Vector3(-50, 2, 13), Vector3(66, 7, 36)) ## аллея и двор корпусов
const CAMP := AABB(O + Vector3(-50, 2, -16), Vector3(100, 8, 65))
const LAKE := AABB(O + Vector3(-16, -1.5, -132), Vector3(42, 5, 98))
## Битая посуда на полу столовой: x, z, радиус.
const CROCKERY: Array[Vector3] = [Vector3(32.3, 5.6, 0.75), Vector3(31.0, 6.6, 0.6), Vector3(28.4, 6.0, 0.65), Vector3(24.2, 6.4, 0.55), Vector3(37.2, 3.4, 0.75), Vector3(39.4, 5.2, 0.7), Vector3(35.5, 6.7, 0.5)]
## Вехи: между ними крепкий лёд.
const MARKS: Array[Vector2] = [Vector2(4, -45), Vector2(4.2, -51), Vector2(3.4, -57), Vector2(5.2, -63), Vector2(7.6, -69), Vector2(9, -75), Vector2(8.2, -81), Vector2(6, -87), Vector2(3.6, -93), Vector2(2.6, -99), Vector2(3.4, -105), Vector2(4.6, -111), Vector2(5.4, -117), Vector2(5.8, -123), Vector2(5.97, -131)]
const THIN: Array[Vector2] = [Vector2(-54, -62), Vector2(-83, -93)] ## тонкий лёд: здесь держит только вприсядку, z от и до
const HORNS: Array[Vector3] = [Vector3(3.3, 8.7, 51.6), Vector3(-2.75, 8.8, 36.2), Vector3(-8.6, 8.8, 13.4), Vector3(14.6, 8.8, 8.2), Vector3(14.8, 8.8, 30.2), Vector3(-16.6, 8.8, 40.9), Vector3(-14.6, 8.8, -6.6), Vector3(5.6, 8.6, -13.6)]
const ROOM_HORNS: Array[Vector3] = [Vector3(33.6, 7.05, 12.5), Vector3(35.6, 6.9, 31.85), Vector3(-31.35, 6.8, 45.65), Vector3(-33.6, 8.0, -14.4), Vector3(-33.6, 8.0, -1.6)]
## Предметы: имя -> [вид, место, поворот, сколько, бумага, остаётся лежать]
const THINGS := {
	"pistolet": ["pistol", O + Vector3(7.0, 4.662, 46.75), 1.9, 8, "", false],
	"zhurnal": ["Tetrad", O + Vector3(7.08, 4.967, 46.2), 0.35, 0, "zhurnal", true],
	"pat_storozhka": ["Patrony", O + Vector3(6.25, 4.672, 48.6), 0.4, 8, "", false],
	"apt_storozhka": ["Aptechka", O + Vector3(6.85, 4.672, 48.6), 0.2, 0, "", false],
	"povar": ["Tetrad", O + Vector3(33.6, 5.242, 4.32), 1.4, 0, "povar", true],
	"but_1": ["Butylka", O + Vector3(22.15, 5.067, 11.3), 0.0, 1, "", false],
	"but_2": ["Butylka", O + Vector3(24.8, 5.067, 3.4), 0.0, 1, "", false],
	"but_3": ["Butylka", O + Vector3(29.2, 5.067, 8.8), 0.0, 1, "", false],
	"but_4": ["Butylka", O + Vector3(33.45, 5.242, 4.05), 0.0, 1, "", false],
	"but_5": ["Butylka", O + Vector3(35.1, 5.155, 7.4), 0.0, 1, "", false],
	"pat_kuhnya": ["Patrony", O + Vector3(35.42, 5.155, 7.42), 0.5, 8, "", false],
	"katushka_stol": ["Katushka", O + Vector3(40.4, 4.760, 10.95), 0.7, 0, "", false],
	"istoriya": ["Papka", O + Vector3(25.75, 5.068, 28.8), 0.25, 0, "istoriya", true],
	"pat_med": ["Patrony", O + Vector3(25.5, 5.068, 28.62), 1.1, 8, "", false],
	"apt_med": ["Aptechka", O + Vector3(29.5, 4.95, 36.62), 1.4, 0, "", false],
	"katushka_med": ["Katushka", O + Vector3(31.5, 4.95, 36.58), 0.2, 0, "", false],
	"klyuch_korpus": ["Klyuch", O + Vector3(3.65, 6.214, 38.2), 0.25, 0, "", false],
	"pismo": ["Tetrad", O + Vector3(-37.97, 5.002, 45.66), -0.3, 0, "pismo", true],
	"pat_korpus": ["Patrony", O + Vector3(-34.87, 5.002, 38.32), 0.9, 8, "", false],
	"katushka_korp": ["Katushka", O + Vector3(-45.25, 5.118, 42.95), 1.2, 0, "", false],
	"apt_klub": ["Aptechka", O + Vector3(-21.0, 5.168, -1.8), 0.3, 0, "", false],
	"pat_klub": ["Patrony", O + Vector3(-22.3, 4.870, -14.4), 0.5, 8, "", false],
	"efir": ["Tetrad", O + Vector3(-43.12, 6.068, -12.05), 1.5, 0, "efir", true],
	"klyuch_bereg": ["Klyuch", O + Vector3(-43.12, 6.072, -11.02), 1.1, 0, "", false],
	"faery": ["Faer", O + Vector3(12.0, 1.155, -39.6), 0.4, 4, "", false],
	"apt_elling": ["Aptechka", O + Vector3(12.33, 1.155, -39.5), 0.2, 0, "", false],
	"faer_led_1": ["Faer", O + Vector3(8.7, 0.012, -75.4), 0.7, 2, "", false],
	"faer_led_2": ["Faer", O + Vector3(3.0, 0.012, -96.0), 2.0, 2, "", false],
	"stanciya": ["Tetrad", O + Vector3(3.45, 2.318, -138.42), 1.7, 0, "stanciya", true],
}
const REELS: Array[String] = ["reel_stol", "reel_med", "reel_korp"]

var where_to := { ## куда ведёт стрелка; часть мест меняется по ходу
	"out": O + Vector3(40, 1.0, 95.6), "gate": O + Vector3(0, 4.2, 48.0), "hut": O + Vector3(7.0, 4.3, 47.1),
	"reel_stol": O + Vector3(40.2, 4.4, 10.3), "reel_med": O + Vector3(32.3, 4.4, 35.9), "reel_key": O + Vector3(2.9, 4.1, 38.4), "reel_korp": O + Vector3(-44.7, 4.45, 43.0),
	"club": O + Vector3(-42.4, 5.4, -11.4), "deck": O + Vector3(-42.4, 5.4, -11.4), "shorekey": O + Vector3(-42.4, 5.4, -11.1), "flares": O + Vector3(12.1, 0.65, -38.8),
	"lake": O + Vector3(4.2, 0.0, -51), "run": O + Vector3(5.97, 1.6, -137.0),
}
var bottles := 0
var flares := 0
var deck: O4Touch
var radio: O4Touch
var spots: Array[O4Spot] = []
var statues: O4Watchers
var snowmen: O4Watchers
var shy: O4EventPoint ## тот, кто плачет в медпункте
var ninth: O4EventPoint ## девятая статуя аллеи
var stare := 0.0 ## сколько он ещё стерпит взгляд, 0..1
var stress := 0.0 ## как близко лёд к пролому, 0..1
var rolling := false ## плёнки крутятся
var _sob: AudioStreamPlayer3D
var _hum: AudioStreamPlayer3D
var _waltz: AudioStreamPlayer3D
var _hiss3: AudioStreamPlayer3D
var _reel_meshes: Array[MeshInstance3D] = []
var _want := ""
var _next_out := 14.0 ## через сколько погаснет прожектор
var _unlit := 0.0
var _alone := 0.0 ## сколько секунд на льду без огня
var _cracked := 0
var _groan := 6.0
var _breath: GPUParticles3D
var _breath_in := 2.0
var _count_in := 70.0
var _sheet: ColorRect
var _crack_look: Texture2D
var _stride := 2.3 ## обычный шаг игрока, м/с

## ---------- что у этой главы своё ----------

func chapter() -> int:
	return 2

func nav_file() -> String:
	return "res://level2/map/nav.res"

func things() -> Dictionary:
	return THINGS

func aims() -> Dictionary:
	return where_to

func goal_text(task: String) -> String:
	return O4CampStory.GOALS.get(task, "")

func death_text(who: String) -> String:
	if who == "babadook" and flags.has("frozen"):
		who = "holod"
	return O4CampStory.DEATHS.get(who, O4CampStory.DEATHS[""])

func death_line() -> String:
	return ["g21", "g22", "g23"].pick_random()

func first_place() -> Vector3:
	return O + Vector3(55.4, 0.55, 96.2)

func first_yaw() -> float:
	return PI * 0.5

func first_card() -> PackedStringArray:
	return ["23 ОКТЯБРЯ 1985", "Зимняя смена. Без четверти четыре"]

func title_view() -> PackedVector3Array:
	return [O + Vector3(1.9, 5.7, 58.5), O + Vector3(-0.4, 6.5, 44.0)]

func speaker(id: String) -> String:
	return O4CampStory.WHO.get(id.left(1), "РАЦИЯ")

func by_radio(id: String) -> bool:
	return id.left(1) in ["v", "r"]

func door(what: String) -> O4Door:
	return level.get_node("Doors/Dver_" + what)

func reels() -> int:
	return REELS.reduce(func(sum: int, id: String) -> int: return sum + int(flags.has(id)), 0)

## Место игрока в координатах лагеря.
func here() -> Vector3:
	return player.global_position - O

## ---------- подготовка карты ----------

func _begin() -> void:
	level.get_node("Film").fade = 1.0
	for i in 2: # лучи находят землю только после первого шага физики
		await get_tree().physics_frame
	super()

## Карта стоит в километре от начала координат: с обычным зазором в 1 мм игрок там прилипает к полу.
const MARGIN := 0.006

func _stage() -> void:
	player.safe_margin = MARGIN
	audio.words = O4CampStory.LINES
	O4Monster.fires.clear()
	for i in HORNS.size() + ROOM_HORNS.size():
		var room := i >= HORNS.size()
		var horn := _source("", O + (ROOM_HORNS[i - HORNS.size()] if room else HORNS[i]), 7.0 if room else 13.0, 0.0 if room else 5.0, 60.0 if room else 190.0)
		horn.bus = &"Hall" if room else &"World"
		audio.speakers.append(horn)
	_waltz = _source("muzyka", O + Vector3(-8.6, 8.8, 13.4), 6.0, -9.0, 75.0)
	_footprints()
	statues = _watch(level.get_node("Ulica/Statui").get_children() + level.get_node("Ulica/Snegoviki").get_children())
	statues.list.erase(level.get_node("Ulica/Statui/protyanul_ruku")) # на её руке висит ключ: до поры стоит смирно
	snowmen = _watch(_lake_snowmen())
	snowmen.creep = 1.1
	for band in THIN: # на тонком льду трещины видно заранее
		for i in 9:
			var z := lerpf(band.x, band.y, (i + randf()) / 9.0)
			_crack(O + Vector3(_path_x(z) + randf_range(-2.4, 2.4), 0.0, z), randf_range(1.8, 4.2), 100000.0)
	_stride = player.walk_speed
	for at: Array in [[Vector3(-32.8, 4.4, -13.7), -128.0], [Vector3(-32.8, 4.4, -2.3), -52.0], [Vector3(-24.9, 4.4, -6.2), 90.0]]:
		var spot := O4Spot.new()
		spot.name = "Prozhektor_%d" % spots.size()
		level.add_child(spot)
		spot.global_position = O + at[0]
		spot.rotation.y = deg_to_rad(at[1])
		spots.append(spot)
		O4Monster.fires.append(spot.covers)
	deck = O4Touch.make(level, O + Vector3(-43.36, 6.20, -11.55), Vector3(0.50, 0.30, 0.60), "Поставить плёнки")
	deck.pressed.connect(_play_tapes)
	radio = O4Touch.make(level, O + Vector3(3.16, 2.50, -138.9), Vector3(0.42, 0.42, 0.66), "Ответить на рацию")
	radio.live = false
	radio.pressed.connect(_answer)
	for what: String in ["korpus4_vhod", "klub_kostyum", "bereg_kalitka", "stanciya_vhod", "stanciya_dom"]:
		door(what).monsters = false
	_guard("korpus4_vhod", "key4", "Заперто. Ключ у того, кто не успел уйти: статуя на аллее", "g07")
	_guard("bereg_kalitka", "shorekey", "Калитка заперта. Ключ в радиоузле", "")
	door("klub_kostyum").refused.connect(func() -> void: O4Audio.at(door("klub_kostyum"), "stuk_okno", 6.0, 0.0, 0.9, true))
	door("stanciya_dom").opened.connect(_dawn)
	door("stolovaya_holod").opened.connect(func() -> void: _creak("stolovaya_holod", 9.0))
	door("klub_radiouzel").opened.connect(func() -> void: _creak("klub_radiouzel", 7.0))
	player.stepped.connect(_on_step)
	_breath = O4Fx.puff(Color(0.80, 0.86, 0.96, 0.055), 9, 1.7, 0.05, 0.36, 0.42, Vector3(0, 0.10, 0), 13.0)
	player.camera.add_child(_breath)
	_breath.position = Vector3(0.0, -0.13, -0.24)
	var layer := CanvasLayer.new()
	layer.layer = 1
	_sheet = ColorRect.new()
	_sheet.color = Color(1, 1, 1, 0)
	_sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_sheet)
	add_child(layer)

func _source(what: String, at: Vector3, size: float, volume: float, far: float) -> AudioStreamPlayer3D:
	var voice := AudioStreamPlayer3D.new()
	if what != "":
		voice.stream = O4Audio.take(what, true)
	voice.unit_size = size
	voice.volume_db = volume
	voice.max_distance = far
	voice.bus = &"World" if AudioServer.get_bus_index(&"World") >= 0 else &"Master"
	level.add_child(voice)
	voice.global_position = at
	return voice

func _watch(who: Array) -> O4Watchers:
	var eyes := O4Watchers.new()
	for node: Node3D in who:
		eyes.list.append(node)
	eyes.player = player
	eyes.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(eyes)
	return eyes

func _guard(what: String, key: String, text: String, line: String) -> void:
	var at := door(what)
	at.refused.connect(func() -> void:
		if flags.has(key):
			_open_up(what)
			O4Audio.at(at, "klyuchi", 4.0)
			at.interact.call_deferred(player)
		else:
			hud.tip(text, 6.0)
			if line != "":
				say(line))

func _open_up(what: String) -> void:
	door(what).unlock()
	door(what).monsters = what != "bereg_kalitka"

func _creak(what: String, far: float) -> void:
	if player.global_position.distance_to(door(what).global_position) > 3.5: # открыл не игрок
		return
	O4Audio.at(door(what), "skrezhet", 5.0, -7.0, 0.7, true)
	make_noise(door(what).global_position, far)

## Земля под точкой: луч сверху.
func ground(x: float, z: float, from := 11.0, solid := 1) -> Dictionary:
	return player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(O + Vector3(x, from, z), O + Vector3(x, -3.0, z), solid, [player.get_rid()]))

func _lake_snowmen() -> Array:
	var out := []
	for at: Vector2 in [Vector2(8.6, -60), Vector2(1.2, -72), Vector2(13.6, -82), Vector2(-1.6, -92), Vector2(8.4, -103)]:
		var man: Node3D = load("res://level2/models/snegovik_%d.glb" % (out.size() % 3)).instantiate()
		man.name = "Snegovik_led_%d" % out.size()
		level.add_child(man)
		man.global_position = O + Vector3(at.x, -0.03, at.y)
		man.rotation.y = randf() * TAU
		out.append(man)
	return out

## Цепочка босых детских следов от трубы до ворот.
func _footprints() -> void:
	var way: Array[Vector2] = [Vector2(47.0, 96.2), Vector2(40, 95.6), Vector2(32, 93.6), Vector2(25, 90.5), Vector2(19, 88.6), Vector2(13.5, 85.5), Vector2(10, 80.5), Vector2(6.5, 75), Vector2(1.5, 70), Vector2(-1.5, 64), Vector2(-0.6, 57), Vector2(0, 50.5), Vector2(0, 47)]
	var curve := Curve2D.new()
	for i in way.size():
		var along := (way[mini(i + 1, way.size() - 1)] - way[maxi(i - 1, 0)]) * 0.17
		curve.add_point(way[i], -along, along)
	var buffer := PackedFloat32Array()
	var side := 1.0
	var far := 0.0
	var count := 0
	while far < curve.get_baked_length():
		var p := curve.sample_baked(far)
		var ahead := (curve.sample_baked(far + 0.3) - p).normalized()
		p += Vector2(-ahead.y, ahead.x) * side * 0.075 + Vector2(randf_range(-0.02, 0.02), randf_range(-0.02, 0.02))
		var hit := ground(p.x, p.y, 9.0)
		if hit:
			var up: Vector3 = hit.normal
			var front := Vector3(ahead.x, 0, ahead.y).rotated(Vector3.UP, -side * 0.14).slide(up).normalized()
			var right := front.cross(up).normalized()
			var at: Vector3 = hit.position + up * 0.012
			var b := Basis(right * 0.078 * side, up, -front * 0.175)
			buffer.append_array([b.x.x, b.y.x, b.z.x, at.x, b.x.y, b.y.y, b.z.y, at.y, b.x.z, b.y.z, b.z.z, at.z])
			count += 1
		side = -side
		far += randf_range(0.31, 0.37)
	var sheet := PlaneMesh.new()
	sheet.size = Vector2.ONE
	var look := StandardMaterial3D.new()
	look.albedo_texture = _foot()
	look.albedo_color = Color(0.10, 0.13, 0.19, 0.80)
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.cull_mode = BaseMaterial3D.CULL_DISABLED
	look.roughness = 1.0
	sheet.material = look
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = sheet
	many.instance_count = count
	many.buffer = buffer
	many.custom_aabb = AABB(O + Vector3(-10, -2, 40), Vector3(70, 12, 62))
	var node := MultiMeshInstance3D.new()
	node.name = "Sledy"
	node.multimesh = many
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	level.add_child(node)

## Отпечаток ступни: пятка, свод и пять пальцев.
func _foot() -> ImageTexture:
	var image := Image.create(48, 96, true, Image.FORMAT_RGBA8)
	var toes: Array[Vector3] = [Vector3(0.30, 0.09, 0.105), Vector3(0.48, 0.06, 0.07), Vector3(0.62, 0.085, 0.062), Vector3(0.74, 0.125, 0.055), Vector3(0.83, 0.18, 0.05)]
	for y in 96:
		for x in 48:
			var p := Vector2((x + 0.5) / 48.0, (y + 0.5) / 96.0)
			var middle := 0.50 + 0.10 * sin(p.y * 4.2 - 0.5)
			var half := 0.33 * smoothstep(0.97, 0.86, p.y) * smoothstep(0.17, 0.30, p.y) * (1.0 - 0.36 * exp(-pow((p.y - 0.62) / 0.13, 2.0)))
			var a := smoothstep(0.05, -0.07, absf(p.x - middle) - half)
			for toe in toes:
				a = maxf(a, smoothstep(1.25, 0.75, Vector2((p.x - toe.x), (p.y - toe.y) * 2.0).length() / toe.z))
			image.set_pixel(x, y, Color(1, 1, 1, a))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

## Ставит на карту всё, что зависит от уже случившегося. Вызывается в начале и после каждой загрузки.
func _enter(at: Vector3, yaw: float) -> void:
	super(at, yaw)
	if not flags.has("key4"):
		var top := ground(-4.2, 21.6)
		if ninth == null and top:
			ninth = _point("Devyataya", "whiteface", top.position, PI * 0.5)
			ninth.spawn("wht_stare")
	else:
		_open_up("korpus4_vhod")
		_let_turn()
	if O4Save.stats.deaths > 0: # после каждой смерти на аллее одной статуей больше
		var free := ground(4.2, 18.0)
		if free:
			var more: Node3D = load("res://level2/models/statuya_%s.glb" % ["idyot", "slushaet", "bezhit"].pick_random()).instantiate()
			level.add_child(more)
			more.global_position = free.position
			more.rotation.y = -PI * 0.5
			statues.list.append(more)
	if not flags.has("provoked"):
		if not flags.has("reel_med"):
			_seat("scp_sit_cry", Vector3(33.35, 4.30, 36.15), 0.35)
		elif not flags.has("med_left"):
			_seat("scp_stand_cry", Vector3(26.7, 4.30, 33.0), PI * 0.5)
	if flags.has("shorekey"):
		_open_up("bereg_kalitka")
	if flags.has("gate") and not flags.has("played"):
		_waltz.play()
	if flags.has("played"):
		_show_reels()
		deck.live = false
	player.torch_dead = flags.has("frozen") and not flags.has("station")

func _play() -> void:
	super()
	if player.torch_dead:
		player.set_torch(false)

func _point(title: String, who: String, at: Vector3, yaw: float) -> O4EventPoint:
	var point := O4EventPoint.new()
	point.name = title
	point.who = who
	level.add_child(point)
	point.global_position = at
	point.rotation.y = yaw
	return point

func _place_items() -> void:
	super()
	if not flags.has("heard"):
		var early := level.get_node_or_null("Predmet_klyuch_bereg")
		if early:
			early.free()

## Ключ от калитки появляется, когда плёнки дослушаны.
func _show_key() -> void:
	if level.has_node("Predmet_klyuch_bereg") or taken.has("klyuch_bereg"):
		return
	var of: Array = THINGS.klyuch_bereg
	var item := O4Pickup.new()
	item.name = "Predmet_klyuch_bereg"
	item.what = of[0]
	level.add_child(item)
	item.global_position = of[1]
	item.rotation.y = of[2]
	item.taken.connect(_picked.bind("klyuch_bereg"))

func _more_to_save() -> Dictionary:
	return {"bottles": bottles, "flares": flares}

func _resume_things(p: Dictionary) -> void:
	bottles = int(p.get("bottles", 0))
	flares = int(p.get("flares", 0))
	if flags.has("ice"): # без огня лёд не пройти: тупика не будет
		flares = maxi(flares, 4)
	_carry_text()

func _resume_stage(point: String) -> void:
	match point:
		"start": _first_words()
		"station": _inside()

func _first_words() -> void:
	hud.tip(O4Story.HINTS.move, 11.0)

## ---------- события ----------

func _goal() -> String:
	if _ending:
		return ""
	if flags.has("station"):
		return "door"
	if flags.has("chase"):
		return "run"
	if flags.has("flares"):
		return "lake"
	if flags.has("shorekey"):
		return "flares"
	if flags.has("heard"):
		return "shorekey"
	if rolling:
		return "tapes"
	if reels() == 3:
		return "deck" if flags.has("club") else "club"
	if not flags.has("out"):
		return "out"
	if not flags.has("gate"):
		return "gate"
	if not flags.has("pistol") and not flags.has("hut_skip"):
		return "hut"
	return _pick_reel()

## Какая плёнка ближе. Внутри дома стрелка ведёт к той, что в нём.
func _pick_reel() -> String:
	var open: Array[String] = []
	for id in REELS:
		if not flags.has(id):
			open.append(id if id != "reel_korp" or flags.has("key4") else "reel_key")
	var at := player.global_position
	for id in open:
		var home: AABB = {"reel_stol": STOL, "reel_med": MED, "reel_korp": KORP}.get(id, AABB())
		if home.has_volume() and home.grow(2.0).has_point(at):
			_want = id
	if not _want in open:
		var near := INF
		for id in open:
			var far: float = where_to[id].distance_to(at)
			if far < near:
				near = far
				_want = id
	return _want

func _watch_story() -> void:
	var at := here()
	if not flags.has("station"):
		if not flags.has("gate"):
			_watch_wood(at)
		elif at.z > -17.0:
			_watch_camp(at)
		else:
			_watch_shore(at)
	where_to["lake"] = where_to["run"]
	for mark_ in MARKS:
		if mark_.y < at.z - 2.5:
			where_to["lake"] = O + Vector3(mark_.x, 0.0, mark_.y)
			break
	for point: O4EventPoint in [shy, ninth]: # первый взгляд на того, кто стоит в темноте
		if point and point.actor and not _seen.has(point.name) and _in_sight(point.actor.global_position + Vector3.UP * 1.3, 14.0, 0.95):
			_seen[point.name] = true
			audio.hit("udar_%d" % randi_range(1, 3), -11.0, 0.85)
			_fear = maxf(_fear, 0.5)

func _watch_wood(at: Vector3) -> void:
	if at.x < 46.0:
		mark("out")
	if at.x < 36.5:
		mark("tracks")
	if at.z < 84.0:
		mark("wood")
	if at.z < 48.8 and absf(at.x) < 3.4:
		mark("gate")

func _watch_camp(at: Vector3) -> void:
	var p := player.global_position
	var n := reels()
	if STOL.grow(9.0).has_point(p) and n < 3:
		_arm_hall()
		if not flags.has("reel_stol"):
			say("g05")
	if MED.grow(6.0).has_point(p) and not flags.has("reel_med"):
		say("g06")
	if at.z < 36.0 or flags.has("key4") or STOL.has_point(p) or MED.has_point(p):
		flags["hut_skip"] = true
	if at.distance_to(Vector3(4.2, 4.0, 38.4)) < 3.4:
		say("h03")
	if flags.has("reel_med") and at.x < 19.0:
		mark("med_left")
	if flags.has("reel_korp") and not KORP.grow(1.5).has_point(p):
		_drop("bed")
	if n >= 1 and n < 3 and level.shelter < 0.3:
		var spot := _lair("alley", _task, {"box": ALLEY, "least": 18.0, "most": 44.0, "wide": 9.0, "other": O + Vector3(1.0, 4.0, 14.5)}) if not beasts.has("alley") else Vector3.ZERO
		_beast("alley", "hunched", spot, {"leash": ALLEY, "patrol": _beat(spot, ALLEY), "ear": 0.9})
	if n == 3 and KLUB.has_point(p) and at.x < -24.4:
		mark("club")

func _watch_shore(at: Vector3) -> void:
	if at.z < -18.0:
		mark("shore")
	if at.z < -48.0:
		if flags.has("flares"):
			mark("ice")
		elif not flags.has("tip_flares"):
			flags["tip_flares"] = true
			hud.tip("Без огня на льду не пройти. Фальшфейеры в лодочной, на берегу справа", 9.0)
	if not flags.has("ice"):
		return
	if at.z < -65.0:
		mark("frozen")
	if at.z < -80.0:
		mark("called")
	if at.z < -90.0:
		mark("half")
	if at.z < -104.0:
		mark("chase")
	if at.z < -136.2 and STATION.has_point(player.global_position + Vector3.UP * 0.3):
		mark("station")

func _marked(what: String) -> void:
	match what:
		"out":
			say("h01")
			say("g01")
		"tracks":
			say("h02")
		"wood":
			say("g02")
			_beast("wood", "whiteface", _lair("wood", "gate", {"box": WOOD, "least": 12.0, "most": 34.0, "wide": 9.0, "other": O + Vector3(-6.0, 5.0, 64.0)}), {"leash": WOOD, "stare_limit": 6.0})
			hud.tip(O4Story.HINTS.white, 10.0)
		"gate":
			_drop("wood")
			say("g03")
			say("g04")
			_waltz.play()
			_save("gate")
		"key4":
			_ninth_leaves()
		"reel_stol":
			_one_more(what)
			_kitchen_wakes()
		"reel_med":
			_one_more(what)
			_boy_moves()
		"reel_korp":
			_one_more(what)
			_cabin_wakes()
		"med_left":
			if shy:
				shy.clear()
				_sob.stop()
		"club":
			for id: String in ["alley", "statue", "bed", "guest", "hall_a", "hall_b"]:
				_drop(id)
			_save("club")
		"shorekey":
			_open_up("bereg_kalitka")
		"shore":
			_drop("guest")
			say("g12")
			_save("shore")
			_window_knock()
		"ice":
			say("v03")
			_save("ice")
		"frozen":
			_freeze()
		"called":
			audio.say("g02")
			say("v05")
		"half":
			_save("half")
		"chase":
			_he_comes()
		"station":
			_arrive()

func _got(id: String) -> void:
	match id:
		"pistolet":
			mark("pistol")
			hud.tip(O4Story.HINTS.gun, 11.0)
		"klyuch_korpus":
			mark("key4")
		"katushka_stol":
			mark("reel_stol")
		"katushka_med":
			mark("reel_med")
		"katushka_korp":
			mark("reel_korp")
		"klyuch_bereg":
			mark("shorekey")
		"faery", "faer_led_1", "faer_led_2":
			flares += int(THINGS[id][3])
			mark("flares")
			hud.tip(O4CampStory.HINTS.flare, 7.0)
		_:
			if THINGS[id][0] == "Butylka":
				bottles += 1
				if not flags.has("tip_bottle"):
					flags["tip_bottle"] = true
					hud.tip(O4CampStory.HINTS.bottle, 8.0)
			else:
				_tip_heal(id)
	_items_text()

func _items_text() -> void:
	hud.items.clear()
	if flags.has("shorekey") and not flags.has("ice"):
		hud.items.append("Ключ от калитки")
	if flags.has("key4") and not flags.has("reel_korp"):
		hud.items.append("Ключ от корпуса № 4")
	if reels() > 0 and not flags.has("played"):
		hud.items.append("Плёнки: %d из 3" % reels())
	_carry_text()

func _carry_text() -> void:
	var fire := _throws_fire()
	hud.carry = "Фальшфейеры × %d    G — зажечь" % flares if fire and flares > 0 else ("Бутылки × %d    G — бросить" % bottles if bottles > 0 else "")

func _throws_fire() -> bool:
	return flares > 0 and (bottles == 0 or here().z < -19.0)

func _one_more(what: String) -> void:
	var n := reels()
	_save(what)
	await get_tree().create_timer(1.2, false).timeout
	if playing and player.alive:
		say(["", "g08", "g09", "g10"][n])

## В каком доме место, или -1 на улице.
func _house(at: Vector3) -> int:
	var homes: Array[AABB] = [STOL, MED, KORP, KLUB]
	for i in homes.size():
		if homes[i].has_point(at + Vector3.UP * 0.3):
			return i
	return -1

## Стены глушат: то, что в доме, с улицы слышно только вблизи, и наоборот.
func make_noise(at: Vector3, radius: float) -> void:
	var home := _house(at)
	for beast in pack():
		beast.hear(at, radius if _house(beast.global_position) == home else radius * 0.35)

## ---------- столовая: слепые дежурные ----------

func _arm_hall() -> void:
	if beasts.has("hall_a"):
		return
	var a := _lair("hall_a", "reel_stol", {"box": HALL, "least": 7.0, "most": 30.0, "wide": 6.0, "open": 9.0, "other": O + Vector3(30.4, 4.4, 10.2)})
	var b := _lair("hall_b", "reel_stol", {"box": COOK, "least": 7.0, "most": 34.0, "wide": 5.0, "open": 9.0, "other": O + Vector3(36.0, 4.4, 2.2)})
	_beast("hall_a", "hunched", a, {"leash": STOL, "patrol": _beat(a, HALL), "ear": 0.95})
	_beast("hall_b", "hunched", b, {"leash": STOL, "patrol": _beat(b, COOK), "ear": 0.95})

## Плёнка взята: на кухне падает посуда, и оба идут туда.
func _kitchen_wakes() -> void:
	await get_tree().create_timer(2.6, false).timeout
	if not playing or not player.alive:
		return
	var spot := Marker3D.new()
	level.add_child(spot)
	spot.global_position = O + Vector3(36.4, 5.0, 0.4)
	O4Audio.at(spot, "butylka", 14.0, 5.0, 0.62, true)
	O4Audio.at(spot, "skrezhet", 12.0, 0.0, 0.8, true)
	player.shake(0.25)
	make_noise(spot.global_position, 26.0)
	await get_tree().create_timer(5.0, false).timeout
	spot.queue_free()

func _on_step(_surface: String, loud: float) -> void:
	if not playing or loud < 0.3 or not STOL.has_point(player.global_position):
		return
	var at := here()
	for spot in CROCKERY:
		if Vector2(at.x - spot.x, at.z - spot.y).length() < spot.z + 0.08:
			O4Audio.at(player, "posuda_%d" % randi_range(1, 3), 6.0, -1.0, randf_range(0.9, 1.1), true)
			make_noise(player.global_position, 15.0)
			if not flags.has("tip_crockery"):
				flags["tip_crockery"] = true
				hud.tip(O4CampStory.HINTS.crockery, 8.0)
			return

func throw_it() -> void:
	if not playing or player.held or player.reading or not player.alive:
		return
	var fire := _throws_fire()
	if not fire and bottles <= 0:
		return
	var it := O4Throw.toss(level, player, "flare" if fire else "bottle")
	player.kick(Vector2(0.012, -0.03))
	O4Audio.at(player, "svist", 2.0, -14.0, 1.6)
	if fire:
		flares -= 1
	else:
		bottles -= 1
		it.broke.connect(func(at: Vector3) -> void:
			make_noise(at, 24.0)
			advanced.emit("broke"))
	advanced.emit("throw")
	_carry_text()

func _unhandled_input(event: InputEvent) -> void:
	if active and playing and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_G and not get_tree().paused:
		throw_it()
		return
	super(event)

## ---------- медпункт: не смотреть в лицо ----------

func _seat(clip: String, at: Vector3, yaw: float) -> void:
	if shy == null:
		shy = _point("Malchik", "scp096", O + at, yaw)
		_sob = _source("scp_plach", O + at + Vector3.UP, 4.0, 0.0, 34.0)
	shy.global_position = O + at
	shy.rotation.y = yaw
	shy.spawn(clip)
	_sob.global_position = O + at + Vector3.UP
	_sob.play()

## Плач обрывается, свет гаснет, и он уже стоит в коридоре, на пути к выходу.
func _boy_moves() -> void:
	if flags.has("provoked") or shy == null:
		return
	_sob.stop()
	audio.hit("vzdoh", -6.0, 0.7)
	await get_tree().create_timer(1.3, false).timeout
	if not playing or not player.alive or flags.has("provoked"):
		return
	var lamps: Array[Node3D] = [level.get_node("Svet/Med_izolyator"), level.get_node("Svet/Med_koridor")]
	for lamp in lamps:
		lamp.visible = false
	player.hands.torch.flicker = 1.0
	var had := player.torch_on
	player.set_torch(false)
	audio.hit("udar_1", -9.0, 0.7)
	_seat("scp_stand_cry", Vector3(26.7, 4.30, 33.0), PI * 0.5)
	await get_tree().create_timer(1.5, false).timeout
	for lamp in lamps:
		lamp.visible = true
	if player.alive and playing:
		player.set_torch(had)
		hud.tip(O4CampStory.HINTS.shy, 9.0)

func _gaze(delta: float) -> void:
	var seen := false
	if shy and shy.actor and player.alive and not player.reading:
		var head := O4Torch.head_of(shy.actor)
		var eye := player.camera.global_position
		var to := head - eye
		var far := maxf(to.length(), 0.1)
		var ahead := (-player.camera.global_basis.z).dot(to / far)
		var face := shy.global_basis.z.dot(-to / far)
		if far < 15.0 and ahead > cos(deg_to_rad(15.0) + atan(0.22 / far)) and face > -0.1:
			seen = player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye, head, 1, [player.get_rid()])).is_empty()
		if seen:
			stare += delta / lerpf(1.35, 2.7, clampf(far / 10.0, 0.0, 1.0))
			if not flags.has("tip_shy"):
				flags["tip_shy"] = true
				hud.tip(O4CampStory.HINTS.shy, 7.0)
	if not seen:
		stare = maxf(stare - delta * 0.4, 0.0)
	if stare >= 1.0:
		_provoke()

func _provoke() -> void:
	stare = 0.0
	if shy == null or shy.actor == null:
		return
	mark("provoked")
	var at := shy.global_position
	var yaw := shy.rotation.y
	shy.clear()
	_sob.stop()
	audio.hit("scp_nachalo", 0.0)
	audio.hit("udar_3", -2.0)
	player.stamina = 1.0
	var beast := _beast("shy", "scp096", at, {"exact": true, "yaw": yaw, "fury": 0.92})
	await get_tree().create_timer(17.0, false).timeout
	if is_instance_valid(beast) and player.alive:
		beast.dismiss()

## ---------- аллея и четвёртый корпус: Белолицый ----------

func _ninth_leaves() -> void:
	if ninth:
		ninth.clear()
	_open_up("korpus4_vhod")
	_let_turn()
	audio.hit("udar_1", -7.0, 0.85)
	say("g11")
	_beast("statue", "whiteface", _lair("statue", "reel_korp", {"box": WEST, "least": 13.0, "most": 34.0, "wide": 9.0, "other": O + Vector3(-4.0, 4.0, 22.5)}), {"leash": WEST, "stare_limit": 7.0})
	hud.tip(O4CampStory.HINTS.statue, 9.0)

## Пока ключ висел на руке, эта статуя не двигалась. Теперь можно и ей.
func _let_turn() -> void:
	var hand := level.get_node("Ulica/Statui/protyanul_ruku") as Node3D
	if not statues.list.has(hand):
		statues.list.append(hand)

func _cabin_wakes() -> void:
	_drop("statue")
	await get_tree().create_timer(1.6, false).timeout
	if not playing or not player.alive:
		return
	for lamp: String in ["Korpus_stol", "Korpus_veranda"]:
		level.get_node("Svet/" + lamp).visible = false
	O4Audio.at(door("korpus4_spalnya"), "skrezhet", 7.0, -3.0, 0.8, true)
	audio.hit("vzdoh", -8.0, 0.8)
	_beast("bed", "whiteface", _lair("bed", "gate", {"box": KORP, "least": 6.0, "most": 18.0, "wide": 4.0, "open": 5.0, "other": O + Vector3(-33.0, 4.4, 42.0)}), {"leash": KORP, "stare_limit": 5.0})

## ---------- клуб: плёнки и свет ----------

func _show_reels() -> void:
	if not _reel_meshes.is_empty():
		return
	for side: float in [-1.0, 1.0]:
		var node := MeshInstance3D.new()
		node.mesh = O4Pickup.mesh_of("Katushka")
		node.scale = Vector3.ONE * 0.7
		level.add_child(node)
		node.global_position = O + Vector3(-43.35, 6.262, -11.55 + side * 0.125)
		_reel_meshes.append(node)

func _play_tapes() -> void:
	if rolling or flags.has("heard"):
		return
	if reels() < 3:
		hud.tip("Плёнок %d из 3" % reels(), 5.0)
		return
	mark("club")
	flags["played"] = true
	deck.live = false
	_waltz.stop()
	_items_text()
	_show_reels()
	O4Audio.at(deck, "magnit_pusk", 5.0, 2.0, 1.0, true)
	_hum = _source("magnit", deck.global_position, 3.0, -8.0, 30.0)
	_hum.bus = &"Hall"
	_hum.play()
	for spot in spots:
		spot.set_on(true)
		await get_tree().create_timer(0.35, false).timeout
	_next_out = 11.0
	_unlit = 0.0
	for id: String in ["t1", "t2", "t3"]:
		audio.say(id)
	rolling = true
	hud.tip(O4CampStory.HINTS.lights, 10.0)
	advanced.emit("tapes")

func _tapes(delta: float) -> void:
	var lit := 0
	for spot in spots:
		lit += int(spot.on)
	var near := KLUB.grow(1.0).has_point(player.global_position)
	audio.hold = lit < 2 or not near
	_hum.pitch_scale = lerpf(_hum.pitch_scale, 0.35 if audio.hold else 1.0, 1.0 - exp(-4.0 * delta))
	for node in _reel_meshes:
		node.rotate_y(-delta * 2.4 * _hum.pitch_scale)
	_next_out -= delta
	if audio.speaking == "t3" and audio._left < 19.0 and not flags.has("blackout"): # посреди третьей плёнки гаснет всё сразу
		flags["blackout"] = true
		for spot in spots:
			spot.set_on(false)
		lit = 0
		_unlit = 0.0
		_next_out = 16.0
		audio.hit("udar_3", -2.0, 0.75)
		player.shake(0.35)
	if _next_out <= 0.0 and lit > 0:
		var pick: O4Spot = null # гаснет самый дальний от игрока
		for spot in spots:
			if spot.on and (pick == null or spot.global_position.distance_to(player.global_position) > pick.global_position.distance_to(player.global_position)):
				pick = spot
		pick.set_on(false)
		_next_out = maxf(randf_range(10.5, 13.5) - 2.2 * (3 - audio.queue.size()), 7.5) # обойти зал всегда успеваешь
	var aim: O4Spot = null
	for spot in spots:
		if not spot.on and (aim == null or spot.global_position.distance_to(player.global_position) < aim.global_position.distance_to(player.global_position)):
			aim = spot
	if aim:
		where_to["tapes"] = aim.global_position
	else:
		where_to.erase("tapes")
	_unlit = _unlit + delta if lit < 3 else 0.0
	if lit == 3 and is_instance_valid(beasts.get("stage")):
		_drop("stage")
	elif (lit < 2 or _unlit > 8.5) and near and not is_instance_valid(beasts.get("stage")):
		beasts.erase("stage")
		_unlit = 0.0
		var spot := _lair("stage", "deck", {"box": KLUB, "least": 6.0, "most": 17.0, "wide": 6.0, "open": 7.0})
		if spot != Vector3.INF:
			_beast("stage", "babadook", spot, {"leash": KLUB, "patience": 0.6, "life": 24.0, "returns": false})
	if not audio.is_talking():
		_tapes_end()

func _tapes_end() -> void:
	rolling = false
	audio.hold = false
	where_to.erase("tapes")
	_drop("stage")
	_hum.stop()
	O4Audio.at(deck, "magnit_pusk", 5.0, 2.0, 0.6, true)
	for spot in spots:
		spot.set_on(false)
	audio.hit("udar_2", -7.0, 0.8)
	mark("heard")
	await get_tree().create_timer(2.4, false).timeout
	if not playing or not player.alive:
		return
	_show_key()
	say("v01")
	say("v02")
	_save("tapes")

## ---------- берег и лёд ----------

func _window_knock() -> void:
	await get_tree().create_timer(5.0, false).timeout
	if playing and player.alive and not flags.has("flares"):
		O4Audio.at(door("elling_vhod"), "stuk_okno", 12.0, 3.0, 0.85)

## Фонарь замерзает: мигает и гаснет насовсем.
func _freeze() -> void:
	for i in 7:
		player.set_torch(i % 2 == 0)
		await get_tree().create_timer(randf_range(0.06, 0.30), false).timeout
		if not player.alive:
			return
	player.set_torch(false)
	player.torch_dead = true
	O4Audio.at(player, "prozhektor_gas", 2.0, -10.0, 1.5)
	_alone = 0.0
	say("v04")
	hud.tip(O4CampStory.HINTS.flare + ". " + O4CampStory.HINTS.dark_ice, 9.0)

func on_ice() -> bool:
	var at := here()
	return at.z < -46.0 and at.z > -130.5 and at.y < 0.7

## Как далеко игрок от дорожки между вехами, м.
func off_path() -> float:
	var at := Vector2(here().x, here().z)
	var best := INF
	for i in range(1, MARKS.size()):
		best = minf(best, at.distance_to(Geometry2D.get_closest_point_to_segment(at, MARKS[i - 1], MARKS[i])))
	return best

## Середина дорожки на этой глубине озера.
func _path_x(z: float) -> float:
	for i in range(1, MARKS.size()):
		if z >= MARKS[i].y:
			return lerpf(MARKS[i - 1].x, MARKS[i].x, clampf(inverse_lerp(MARKS[i - 1].y, MARKS[i].y, z), 0.0, 1.0))
	return MARKS[-1].x

func thin_ice() -> bool:
	return THIN.any(func(band: Vector2) -> bool: return here().z < band.x and here().z > band.y)

func _walk_ice(delta: float) -> void:
	var wind := on_ice() and not flags.has("chase") # ветер в лицо: по озеру идёшь медленнее
	player.walk_speed = move_toward(player.walk_speed, _stride * (0.78 if wind else 1.0), delta)
	if not on_ice() or not player.alive:
		stress = maxf(stress - delta * 0.3, 0.0)
		return
	var quick := Vector2(player.velocity.x, player.velocity.z).length()
	var off := off_path()
	_groan -= delta
	if _groan < 0.0:
		_groan = randf_range(5.0, 12.0) if not flags.has("chase") else randf_range(0.7, 1.6)
		_ice_sound("led_gul_%d" % randi_range(1, 2) if randf() < 0.45 and not flags.has("chase") else "led_tresk_%d" % randi_range(1, 4), randf_range(6.0, 26.0))
	if flags.has("chase"): # теперь трещит у него за спиной, а не под ногами
		stress = maxf(stress - delta * 0.5, 0.0)
		return
	var add := -0.13
	if quick > 3.0:
		add = 0.34
	elif quick < 0.4 or player.want_crouch:
		add = -0.22
	elif thin_ice():
		add = 0.20
		if not flags.has("tip_thin"):
			flags["tip_thin"] = true
			hud.tip(O4CampStory.HINTS.thin, 7.0)
	if off > 4.5:
		add = maxf(add, 0.0) + clampf((off - 4.5) * 0.11, 0.04, 0.5)
	stress = clampf(stress + add * delta, 0.0, 1.0)
	var step := int(stress * 4.0)
	if step > _cracked:
		_crack(player.global_position + Vector3(randf_range(-0.6, 0.6), 0, randf_range(-0.6, 0.6)), 1.4 + step * 0.9)
		O4Audio.at(player, "led_tresk_%d" % randi_range(1, 4), 9.0, -3.0 + step * 1.5, randf_range(0.8, 1.0))
		player.shake(0.12 * step)
		if not flags.has("tip_ice"):
			flags["tip_ice"] = true
			hud.tip(O4CampStory.HINTS.ice, 8.0)
	_cracked = step
	if stress >= 1.0:
		player.hurt(999.0, player.global_position, "voda" if off > 4.5 else "led")

func _ice_sound(what: String, far: float) -> void:
	var spot := Marker3D.new()
	level.add_child(spot)
	var turn := randf() * TAU
	spot.global_position = player.global_position + Vector3(sin(turn) * far, 0.0, cos(turn) * far)
	O4Audio.at(spot, what, 14.0, 1.0, randf_range(0.8, 1.1))
	get_tree().create_timer(8.0, false).timeout.connect(spot.queue_free)

## Трещины расходятся по льду под ногами.
func _crack(at: Vector3, size: float, life := 45.0) -> void:
	if _crack_look == null:
		_crack_look = _draw_cracks()
	at.y = 0.0
	O4Fx.mark(level, at, Vector3.UP, _crack_look, size, life)

func _draw_cracks() -> ImageTexture:
	var n := 256
	var image := Image.create(n, n, true, Image.FORMAT_RGBA8)
	image.fill(Color(0.82, 0.90, 1.0, 0.0))
	var ends: Array = []
	for i in 9:
		ends.append([Vector2(n, n) * 0.5, TAU * (i + randf() * 0.7) / 9.0, 1.0])
	while not ends.is_empty():
		var one: Array = ends.pop_back()
		var p: Vector2 = one[0]
		var way: float = one[1]
		var power: float = one[2]
		while power > 0.06 and p.x > 3 and p.y > 3 and p.x < n - 4 and p.y < n - 4:
			p += Vector2.from_angle(way)
			power -= 0.0075
			if randf() < 0.07:
				way += randf_range(-0.7, 0.7)
			if randf() < 0.022:
				ends.append([p, way + [-1.0, 1.0].pick_random() * randf_range(0.6, 1.2), power * 0.75])
			var wide := 0.6 + 1.5 * power
			for y in range(int(p.y - 2), int(p.y + 3)):
				for x in range(int(p.x - 2), int(p.x + 3)):
					var a := clampf(wide - Vector2(x + 0.5, y + 0.5).distance_to(p), 0.0, 1.0) * clampf(power * 1.6, 0.0, 0.95)
					if a > image.get_pixel(x, y).a:
						image.set_pixel(x, y, Color(0.82, 0.90, 1.0, a))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

## Без огня на льду долго не простоять: он выходит из темноты.
func _dark_ice(delta: float) -> void:
	if not flags.has("frozen") or flags.has("chase") or not on_ice():
		return
	var warm := false
	for fire in O4Monster.fires:
		warm = warm or (fire.is_valid() and fire.call(player.global_position + Vector3.UP))
	_alone = 0.0 if warm else _alone + delta
	if _alone > 11.0 and not is_instance_valid(beasts.get("lake")):
		beasts.erase("lake")
		_alone = 3.0
		var spot := _lair("lake", "lake", {"box": LAKE, "least": 9.0, "most": 18.0, "wide": 9.0, "open": 6.0})
		if spot != Vector3.INF:
			_beast("lake", "babadook", spot, {"patience": 0.4, "life": 20.0, "returns": false, "speed": 3.1})

## ---------- последняя погоня и станция ----------

func _he_comes() -> void:
	for id: String in ["lake", "guest"]:
		_drop(id)
	hud.tip("", 0.0) # «не бегите» больше не годится
	audio.say("v06", true)
	audio.hit("scp_nachalo", 0.0)
	player.calm = 0.25
	player.stamina = 1.0
	stress = 0.0
	var at := here()
	var behind := O + Vector3(clampf(at.x + 2.5, 1.0, 9.0), 0.0, at.z + 29.0)
	var he := _beast("comes", "scp096", behind, {"yaw": PI})
	for i in 6:
		_crack(behind + Vector3(randf_range(-2.0, 2.0), 0, -4.0 * i), 4.0)
	audio.hit("udar_3", 0.0)
	var front := door("stanciya_vhod")
	var asked := false
	while player.alive and playing and not flags.has("station"):
		await get_tree().physics_frame
		if not is_inside_tree():
			return
		var left := player.global_position.distance_to(front.global_position)
		if is_instance_valid(he): # издали он быстрее, вблизи дышит в спину: бегущий успеет, замешкавшийся — нет
			he.fury = lerpf(0.52 if left < 6.0 else 0.68, 1.12, clampf((he.to_player() - 3.0) / 13.0, 0.0, 1.0))
		if left < 11.0 and not asked: # дверь открывают изнутри
			asked = true
			front.open(1.0, 0.7)

func _arrive() -> void:
	player.torch_dead = false
	player.set_torch(true)
	var front := door("stanciya_vhod")
	front.close(0.2)
	front.lock()
	audio.hit("dver_vybita", -5.0, 0.7)
	if is_instance_valid(beasts.get("comes")):
		beasts.comes.awake = false
	_save("station")
	await get_tree().create_timer(0.9, false).timeout
	for i in 4:
		if not is_inside_tree() or not player.alive:
			return
		O4Audio.at(front, "udar_dver_%d" % (i % 3 + 1), 14.0, 5.0, 0.85, true)
		player.shake(0.55)
		await get_tree().create_timer(0.75 + 0.3 * i, false).timeout
	if is_instance_valid(beasts.get("comes")):
		beasts.comes.queue_free()
	await get_tree().create_timer(2.6, false).timeout
	_inside()

## Тишина. Дверь на дорогу открыта, а на столе оживает рация.
func _inside() -> void:
	if radio.live or _ending:
		return
	var front := door("stanciya_vhod")
	front._set_angle(0.0)
	front.lock()
	door("stanciya_dom").unlock()
	audio.say("v07")
	await _spoken("v07")
	await get_tree().create_timer(1.2, false).timeout
	if _ending or not is_inside_tree():
		return
	radio.live = true
	_hiss3 = _source("pomehi_radio", radio.global_position, 3.0, -4.0, 20.0)
	_hiss3.play()
	advanced.emit("choice")
	audio.say("r01")

func _close_all() -> void:
	_ending = true
	playing = false
	player.held = true
	audio.hush()
	audio.danger = 0.0
	audio.tired = 0.0
	_hiss.volume_db = -60.0
	hud.active = false
	hud.goal("")
	hud.gauge = 0.0
	hud.carry = ""
	hud.dot.visible = false
	hud.hint.text = ""
	film.hurt = 0.0
	film.stress = 0.0
	player.hands.torch.flicker = 0.0
	if _hiss3:
		_hiss3.stop()

## Концовка первая: открыл дверь, не ответив. За ней утро.
func _dawn() -> void:
	if _ending or not flags.has("station"):
		return
	_close_all()
	advanced.emit("dawn")
	audio.mood("", -8.0, 2.0)
	var sun := SpotLight3D.new()
	sun.light_color = Color(1.0, 0.95, 0.86)
	sun.light_energy = 0.0
	sun.spot_range = 16.0
	sun.spot_angle = 48.0
	sun.shadow_enabled = true
	sun.light_volumetric_fog_energy = 3.0
	level.add_child(sun)
	sun.look_at_from_position(O + Vector3(8.9, 3.2, -146.0), O + Vector3(8.6, 2.2, -139.0))
	create_tween().tween_property(sun, "light_energy", 90.0, 2.6)
	create_tween().tween_property(_sheet, "color:a", 1.0, 3.4).set_delay(0.7).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	await get_tree().create_timer(4.8, false).timeout
	audio.say("h04")
	await _spoken("h04")
	await get_tree().create_timer(1.4, false).timeout
	film.fade = 1.0
	await create_tween().tween_property(_sheet, "color", Color(0.0, 0.0, 0.0, 1.0), 2.6).finished
	_sheet.color.a = 0.0
	_last_card("24 ОКТЯБРЯ 1985", "Смена кончилась")

## Концовка вторая: ответил на рацию. Смена началась сначала.
func _answer() -> void:
	if _ending:
		return
	_close_all()
	advanced.emit("answer")
	player.hands.gesture("fp_radio")
	audio.mood("", -8.0, 1.0)
	audio.say("h05")
	await _spoken("h05")
	O4Audio.at(door("stanciya_dom"), "udar_dver_1", 14.0, 4.0, 0.7, true)
	await get_tree().create_timer(0.7, false).timeout
	audio.hit("udar_3", 0.0, 0.8)
	film.fade = 1.0
	await get_tree().create_timer(2.4, false).timeout
	_last_card("23 ОКТЯБРЯ 1985", "Без четверти четыре. Смена началась сначала\nВ следующий раз сначала откройте дверь")

func _last_card(big: String, small: String) -> void:
	var s: Dictionary = O4Save.stats
	var papers := 0
	for key: String in flags:
		if key.begins_with("read_"):
			papers += 1
	hud.card(big, small + "\n\nВремя  %d:%02d     Смертей  %d\nВыстрелов  %d     Попаданий  %d     Упокоено  %d\nБумаг прочитано  %d из 6" % [int(s.time) / 60, int(s.time) % 60, s.deaths, s.shots, s.hits, s.kills, papers])
	advanced.emit("end")
	await get_tree().create_timer(13.0, false).timeout
	hud.card("")
	await get_tree().create_timer(1.3, false).timeout
	O4Save.forget()
	travel(1)

## ---------- смерть ----------

func _die(who: String) -> void:
	audio.hold = false
	rolling = false
	hud.gauge = 0.0
	hud.carry = ""
	for horn in audio.speakers:
		horn.stop()
	audio.speakers = [] # эти слова он слышит уже не снаружи
	if who in ["led", "voda"]:
		_sink()
	super(who)

## Лёд расходится, и он уходит под воду.
func _sink() -> void:
	audio.hit("led_lomaetsya", 2.0)
	for i in 3:
		_crack(player.global_position + Vector3(randf_range(-0.5, 0.5), 0, randf_range(-0.5, 0.5)), 3.4)
	O4Fx.burst(level, player.global_position, Vector3.UP, O4Fx.puff(Color(0.55, 0.66, 0.78, 0.55), 30, 1.3, 0.06, 0.4, 3.4, Vector3(0, -6.0, 0), 50.0))
	player.collision_mask = 0
	film.fade_to(1.0, 0.75)
	while is_inside_tree() and not player.alive and player.global_position.y > -6.0:
		player.velocity.y = maxf(player.velocity.y, -2.6) # вода держит: уходит медленно
		await get_tree().physics_frame

## ---------- каждый кадр ----------

func _process(delta: float) -> void:
	super(delta)
	if get_tree().paused or not playing:
		return
	_waltz.stream_paused = audio.speaking.begins_with("g")
	if rolling:
		_tapes(delta)
	_walk_ice(delta)
	_dark_ice(delta)
	hud.gauge = maxf(stare, stress)
	hud.gauge_text = "НЕ СМОТРИ ЕМУ В ЛИЦО" if stare >= stress else ("ВЕРНИСЬ К ВЕХАМ" if off_path() > 4.5 else ("ТОНКИЙ ЛЁД. ПРИСЯДЬ" if thin_ice() else "ЛЁД ТРЕЩИТ. ШАГОМ"))
	_breathe_out(delta)

func _feel_fear(delta: float) -> void:
	super(delta)
	_gaze(delta)
	film.stress = maxf(film.stress, maxf(stare, stress * 0.6))

## Пар изо рта на морозе.
func _breathe_out(delta: float) -> void:
	_breath_in -= delta * (1.0 + 1.6 * (1.0 - player.stamina))
	if _breath_in > 0.0 or level.shelter > 0.5 or not player.alive:
		return
	_breath_in = randf_range(2.9, 3.7)
	_breath.restart()
	_breath.emitting = true

func _place() -> String:
	if not playing and _cam:
		return "fon_les"
	if rolling:
		return ""
	if here().z < -30.0 and not flags.has("station"):
		return "fon_ozero"
	return "fon_trevoga" if level.shelter > 0.5 else "fon_les"

## Бабадук бродит и по лагерю: приходит, когда рядом больше никого.
func _invite(delta: float) -> void:
	if not flags.has("gate") or flags.has("shore") or rolling or level.shelter > 0.3 or _chase > 0.0 or _fear > 0.3 or player.reading:
		return
	_guest -= delta
	if _guest > 0.0 or audio.is_talking():
		return
	var spot := _lair("guest", _task if where_to.has(_task) else "club", {"box": CAMP, "least": 9.0, "most": 24.0, "wide": 10.0})
	if spot == Vector3.INF:
		_guest = 9.0
		return
	_guest = randf_range(75.0, 135.0)
	_drop("guest")
	beasts.erase("guest")
	_beast("guest", "babadook", spot, {"life": 26.0, "patience": randf_range(1.0, 7.0), "returns": false})

## Грома зимой нет: вместо него стреляет лёд на озере.
func _thunder() -> void:
	_storm = randf_range(30.0, 70.0)
	if audio and not flags.has("station"):
		audio.hit("led_gul_%d" % randi_range(1, 2) if randf() < 0.5 else "led_tresk_%d" % randi_range(1, 4), -17.0 - 9.0 * level.shelter, randf_range(0.7, 0.95))

## Где-то за деревьями кто-то пересчитывает детей.
func _haunt(delta: float) -> void:
	if flags.has("station") or rolling:
		return
	super(delta)
	_count_in -= delta
	if _count_in > 0.0 or _fear > 0.3 or audio.is_talking() or here().z < -20.0:
		return
	_count_in = randf_range(120.0, 200.0)
	var spot := Marker3D.new()
	level.add_child(spot)
	var turn := randf() * TAU
	spot.global_position = player.global_position + Vector3(sin(turn), 0.1, cos(turn)) * 13.0
	O4Audio.at(spot, "schet", 7.0, -5.0, 1.0, level.shelter > 0.5)
	get_tree().create_timer(16.0, false).timeout.connect(spot.queue_free)
