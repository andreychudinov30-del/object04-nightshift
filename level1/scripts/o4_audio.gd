class_name O4Audio
extends Node
## Звук игры: фон и погоня с плавным переходом, удары, голос рации с субтитрами, сердце и дыхание.

signal line_started(id: String, text: String, seconds: float)
signal line_finished(id: String)

const DIRS: Array[String] = ["res://level1/sounds/", "res://level2/sounds/"]
static var bank := {}
var music: Array[AudioStreamPlayer] = []
var mood_name := ""
var speaking := ""
var queue: Array[String] = []
var _turn := 0
var _voice: AudioStreamPlayer
var _heart: AudioStreamPlayer
var _breath: AudioStreamPlayer
var _alarm: AudioStreamPlayer
var _gap := 0.0
var _left := 0.0 ## сколько секунд осталось звучать реплике
var danger := 0.0 ## 0..1: страх, задаёт сердце
var tired := 0.0 ## 0..1: одышка
var words := {} ## реплики другой главы: имя -> текст
var hold := false ## реплика встала на середине: нет света, плёнка не крутится
var speakers: Array[AudioStreamPlayer3D] = [] ## громкоговорители: реплики на «g» звучат из них

## Звук по имени: take("vystrel_1"), take("fon_ulica", true) — по кругу.
static func take(what: String, looped := false) -> AudioStream:
	var key := what + ("*" if looped else "")
	if bank.has(key):
		return bank[key]
	var stream: AudioStream = null
	for dir in DIRS:
		for end: String in [".wav", ".ogg"]:
			if stream == null and ResourceLoader.exists(dir + what + end):
				stream = load(dir + what + end)
	if stream == null:
		push_warning("Нет звука " + what)
		return null
	if looped:
		stream = stream.duplicate()
		if stream is AudioStreamWAV:
			stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
			stream.loop_begin = 0
			stream.loop_end = int(stream.get_length() * stream.mix_rate)
		elif stream is AudioStreamOggVorbis:
			stream.loop = true
	bank[key] = stream
	return stream

## Разовый звук в точке мира. bus выбирается сам: в помещении — с эхом.
static func at(node: Node3D, what: String, size := 5.0, volume := 0.0, pitch := 1.0, indoors := false) -> AudioStreamPlayer3D:
	var stream := take(what)
	if stream == null or not node.is_inside_tree():
		return null
	var voice := O4Sound.at(node, stream, size, volume, pitch)
	var bus := &"Hall" if indoors else &"World"
	if AudioServer.get_bus_index(bus) >= 0:
		voice.bus = bus
	voice.max_distance = 120.0
	return voice

static func bus(name: StringName, volume := 0.0) -> StringName:
	if AudioServer.get_bus_index(name) < 0:
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, name)
		AudioServer.set_bus_send(i, &"Master")
		AudioServer.set_bus_volume_db(i, volume)
	return name

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	bus(&"Music", -5.0)
	bus(&"Voice", 1.0)
	for i in 2:
		music.append(_player(&"Music", -60.0))
	_voice = _player(&"Voice", 0.0)
	_heart = _player(&"Voice", -60.0)
	_heart.stream = take("serdce")
	_breath = _player(&"Voice", -60.0)
	_breath.stream = take("dyhanie", true)
	_alarm = _player(&"Music", -9.0)
	_alarm.stream = take("sirena", true)

func _player(where: StringName, volume: float) -> AudioStreamPlayer:
	var voice := AudioStreamPlayer.new()
	voice.bus = where
	voice.volume_db = volume
	add_child(voice)
	return voice

## Меняет фоновую музыку: "" — тишина.
func mood(what: String, volume := -8.0, fade := 1.6) -> void:
	if what == mood_name:
		return
	mood_name = what
	var old := music[_turn]
	_turn = 1 - _turn
	var fresh := music[_turn]
	create_tween().tween_property(old, "volume_db", -60.0, fade * 1.4).finished.connect(func() -> void:
		if old != music[_turn]:
			old.stop())
	if what == "":
		return
	fresh.stream = take(what, true)
	fresh.volume_db = -45.0
	fresh.play()
	create_tween().tween_property(fresh, "volume_db", volume, fade)

## Удар по нервам: звук прямо в уши.
func hit(what: String, volume := -3.0, pitch := 1.0) -> void:
	var voice := _player(&"Music", volume)
	voice.stream = take(what)
	voice.pitch_scale = pitch
	voice.finished.connect(voice.queue_free)
	voice.play()

func alarm(on: bool) -> void:
	if on:
		_alarm.play()
	else:
		_alarm.stop()

## Реплика рации. Если рация занята, ждёт своей очереди; now — перебивает.
func say(id: String, now := false) -> void:
	if now:
		hush()
	queue.append(id)

func is_talking() -> bool:
	return speaking != "" or not queue.is_empty()

func hush() -> void:
	queue.clear()
	_voice.stop()
	for horn in speakers:
		horn.stop()
	speaking = ""

## Ближние столбы говорят хором, дальние чуть запаздывают: звук идёт по морозу.
func _call_out(stream: AudioStream) -> void:
	var ear := get_viewport().get_camera_3d()
	if ear == null or stream == null:
		return
	var near := speakers.duplicate()
	near.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.global_position.distance_squared_to(ear.global_position) < b.global_position.distance_squared_to(ear.global_position))
	near.resize(mini(near.size(), 4))
	var first: float = near[0].global_position.distance_to(ear.global_position)
	for horn: AudioStreamPlayer3D in near:
		horn.stream = stream
		var late := (horn.global_position.distance_to(ear.global_position) - first) / 330.0
		if late < 0.02:
			horn.play()
		else:
			get_tree().create_timer(late, false).timeout.connect(func() -> void:
				if is_instance_valid(horn) and horn.stream == stream and speaking != "":
					horn.play())

func _process(delta: float) -> void:
	_voice.stream_paused = hold and speaking != ""
	if speaking != "":
		if not hold:
			_left -= delta
		if _left <= 0.0:
			var id := speaking
			speaking = ""
			_gap = 0.45
			line_finished.emit(id)
	elif _gap > 0.0:
		_gap -= delta
	elif not queue.is_empty():
		speaking = queue.pop_front()
		var stream := take("golos/" + speaking)
		var seconds: float = stream.get_length() if stream else 2.0
		_left = seconds
		if speaking.begins_with("g") and not speakers.is_empty():
			_call_out(stream)
		else:
			_voice.stream = stream
			_voice.volume_db = 0.0
			_voice.play()
		line_started.emit(speaking, words.get(speaking, O4Story.RADIO.get(speaking, O4Story.OWN.get(speaking, ""))), seconds)
	var duck := -7.0 if speaking != "" else 0.0
	var index := AudioServer.get_bus_index(&"Music")
	AudioServer.set_bus_volume_db(index, lerpf(AudioServer.get_bus_volume_db(index), -5.0 + duck, 1.0 - exp(-3.0 * delta)))
	_heart.volume_db = lerpf(_heart.volume_db, lerpf(-46.0, -7.0, sqrt(clampf(danger, 0.0, 1.0))), 1.0 - exp(-3.0 * delta))
	_heart.pitch_scale = lerpf(0.95, 1.7, clampf(danger, 0.0, 1.0))
	if not _heart.playing and danger > 0.05:
		_heart.play()
	_breath.volume_db = lerpf(_breath.volume_db, lerpf(-50.0, -13.0, clampf(tired, 0.0, 1.0)), 1.0 - exp(-2.5 * delta))
	_breath.pitch_scale = lerpf(0.9, 1.35, clampf(tired, 0.0, 1.0))
	if tired > 0.1 and not _breath.playing:
		_breath.play()
	elif tired <= 0.02 and _breath.volume_db < -45.0 and _breath.playing:
		_breath.stop()
