extends Node3D
## Просмотр персонажей: 1–6 — персонаж, 7 — руки от первого лица, 8 — Сутулый, 9 — Белолицый, Пробел — следующий клип,
## Tab — свет (дождь и уличный фонарь / темнота / фонарик / студия), M — версия для телефона,
## мышь — вращение, колесо — приближение.

const PEOPLE := ["hero", "technician", "duty_officer", "double", "scp096", "babadook", "fp_arms", "hunched", "whiteface"]
const NAMES := ["Главный герой", "Выживший техник", "Дежурный", "Двойник героя", "Скромник", "Бабадук", "Руки от первого лица", "Сутулый", "Белолицый"]
const LIGHTS := ["rain", "dark", "flashlight", "studio"]
const LIGHT_NAMES := ["дождь, холодный уличный свет", "темнота", "луч фонарика", "студия"]

var index := 0
var light_mode := 0
var mobile := false
var subject: O4Character
var clips: PackedStringArray = []
var clip_index := 0
var yaw := 0.35
var pitch := 0.05
var distance := 3.4
var focus := Vector3(0, 1.05, 0)
var camera: Camera3D
var wall: MeshInstance3D
var torch: SpotLight3D
var rig: Node3D
var env: Environment
var rain: GPUParticles3D
var floor_mat: StandardMaterial3D
var props: Node3D
var label: Label

func _ready() -> void:
	_build_world()
	_set_light(0)
	var shots := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			shots = arg.trim_prefix("--shots=")
	if shots != "":
		label.visible = false
		_run_shots(shots)
	else:
		_show(0)

func _build_world() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ssao_enabled = true
	env.ssao_radius = 0.35
	env.ssao_intensity = 1.6
	env.ssr_enabled = true
	env.glow_enabled = true
	env.glow_intensity = 0.22
	env.glow_hdr_threshold = 1.4
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	camera = Camera3D.new()
	camera.near = 0.03
	camera.fov = 34.0
	add_child(camera)
	torch = SpotLight3D.new()
	torch.light_color = Color(1.0, 0.95, 0.87)
	torch.spot_angle = 17.0
	torch.spot_angle_attenuation = 1.6
	torch.spot_range = 18.0
	torch.shadow_enabled = true
	torch.shadow_blur = 1.0
	torch.shadow_bias = 0.015
	torch.shadow_normal_bias = 0.25
	torch.position = Vector3(0.30, -0.24, 0.0)
	camera.add_child(torch)
	rig = Node3D.new()
	add_child(rig)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(30, 30)
	ground.mesh = plane
	floor_mat = StandardMaterial3D.new()
	var noise := FastNoiseLite.new()
	noise.frequency = 0.02
	noise.fractal_octaves = 5
	var rough := NoiseTexture2D.new()
	rough.noise = noise
	rough.seamless = true
	var bump := NoiseTexture2D.new()
	var fine := FastNoiseLite.new()
	fine.frequency = 0.12
	bump.noise = fine
	bump.seamless = true
	bump.as_normal_map = true
	bump.bump_strength = 3.0
	floor_mat.albedo_color = Color(0.10, 0.10, 0.105)
	floor_mat.roughness_texture = rough
	floor_mat.normal_enabled = true
	floor_mat.normal_texture = bump
	floor_mat.normal_scale = 0.25
	floor_mat.uv1_scale = Vector3(9, 9, 9)
	ground.material_override = floor_mat
	add_child(ground)
	# стена для проверки луча от первого лица
	wall = MeshInstance3D.new()
	var slab := QuadMesh.new()
	slab.size = Vector2(14, 6)
	wall.mesh = slab
	var concrete: StandardMaterial3D = floor_mat.duplicate()
	concrete.albedo_color = Color(0.20, 0.20, 0.19)
	concrete.normal_scale = 0.5
	concrete.roughness = 1.0
	concrete.uv1_scale = Vector3(5, 2.2, 1)
	concrete.albedo_texture = rough
	wall.material_override = concrete
	wall.position = Vector3(0, 3, -3.4)
	add_child(wall)
	rain = GPUParticles3D.new()
	rain.amount = 2600
	rain.lifetime = 0.55
	rain.preprocess = 1.0
	rain.visibility_aabb = AABB(Vector3(-6, -1, -6), Vector3(12, 8, 12))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(4.5, 0.6, 4.5)
	pm.direction = Vector3(0.05, -1, 0)
	pm.spread = 1.5
	pm.initial_velocity_min = 8.0
	pm.initial_velocity_max = 9.5
	pm.gravity = Vector3.ZERO
	rain.process_material = pm
	var drop := QuadMesh.new()
	drop.size = Vector2(0.0022, 0.13)
	var dm := StandardMaterial3D.new()
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.albedo_color = Color(0.75, 0.82, 0.95, 0.20)
	dm.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	dm.roughness = 0.2
	drop.material = dm
	rain.draw_pass_1 = drop
	rain.position.y = 4.2
	add_child(rain)
	props = Node3D.new()
	add_child(props)
	var ui := CanvasLayer.new()
	add_child(ui)
	label = Label.new()
	label.position = Vector2(24, 20)
	label.add_theme_font_size_override("font_size", 20)
	label.modulate = Color(1, 1, 1, 0.75)
	ui.add_child(label)

func _spot(pos: Vector3, target: Vector3, color: Color, energy: float, angle: float, size := 0.05) -> void:
	var s := SpotLight3D.new()
	rig.add_child(s)
	s.position = pos
	s.look_at(target, Vector3.UP if absf((target - pos).normalized().y) < 0.99 else Vector3.RIGHT)
	s.light_color = color
	s.light_energy = energy
	s.spot_range = 16.0
	s.spot_angle = angle
	s.light_size = size
	s.shadow_enabled = true
	s.shadow_blur = 1.3
	s.shadow_bias = 0.02
	s.shadow_normal_bias = 0.4

func _set_light(mode: int) -> void:
	light_mode = mode
	for child in rig.get_children():
		child.queue_free()
	var m: String = LIGHTS[mode]
	rain.visible = m == "rain"
	torch.visible = m == "flashlight"
	torch.light_energy = 9.0
	env.volumetric_fog_enabled = m in ["rain", "flashlight"]
	env.volumetric_fog_density = 0.007 if m == "rain" else 0.006
	env.volumetric_fog_albedo = Color(0.75, 0.8, 0.9)
	floor_mat.roughness = 0.42 if m == "rain" else 0.95
	env.tonemap_exposure = 1.0
	match m:
		"rain":
			env.background_color = Color(0.010, 0.014, 0.020)
			env.ambient_light_color = Color(0.45, 0.58, 0.75)
			env.ambient_light_energy = 0.07
			_spot(Vector3(1.9, 5.0, 2.1), Vector3(0, 0.9, 0), Color(0.74, 0.86, 1.0), 20.0, 34.0, 0.12)
			_spot(Vector3(-3.6, 3.6, -3.4), Vector3(0, 1.2, 0), Color(0.60, 0.76, 1.0), 18.0, 30.0, 0.10)
		"dark":
			env.background_color = Color(0.004, 0.005, 0.007)
			env.ambient_light_color = Color(0.4, 0.5, 0.65)
			env.ambient_light_energy = 0.035
			_spot(Vector3(-2.6, 2.9, -3.0), Vector3(0, 1.3, 0), Color(0.55, 0.70, 1.0), 5.0, 32.0, 0.15)
			_spot(Vector3(0.4, 2.6, -4.6), Vector3(0, 0.4, 0), Color(0.62, 0.72, 0.9), 3.2, 40.0, 0.2)
		"flashlight":
			env.background_color = Color(0.003, 0.0035, 0.005)
			env.ambient_light_color = Color(0.4, 0.5, 0.65)
			env.ambient_light_energy = 0.012
		"studio":
			env.background_color = Color(0.055, 0.06, 0.07)
			env.ambient_light_color = Color(0.7, 0.75, 0.85)
			env.ambient_light_energy = 0.35
			_spot(Vector3(2.4, 3.0, 3.2), Vector3(0, 1.2, 0), Color(1.0, 0.95, 0.9), 12.0, 34.0, 0.3)
			_spot(Vector3(-3.0, 2.4, 1.6), Vector3(0, 1.2, 0), Color(0.75, 0.85, 1.0), 5.0, 36.0, 0.3)
			_spot(Vector3(-1.0, 3.2, -3.4), Vector3(0, 1.4, 0), Color(0.9, 0.95, 1.0), 9.0, 34.0, 0.2)
	if subject:
		subject.wetness = 1.0 if m == "rain" else 0.0
	_update_label()

func _show(i: int) -> void:
	index = i
	if subject:
		subject.queue_free()
	for child in props.get_children():
		child.queue_free()
	subject = load("res://characters/%s.tscn" % PEOPLE[i]).instantiate()
	subject.force_mobile = mobile
	add_child(subject)
	subject.wetness = 1.0 if LIGHTS[light_mode] == "rain" else 0.0
	clips = subject.player.get_animation_list()
	clip_index = maxi(0, clips.find(subject.autoplay))
	var fp := subject is O4FirstPersonArms
	wall.visible = fp
	if fp:
		subject.camera.make_current()
		torch.visible = false
	else:
		camera.make_current()
		torch.visible = LIGHTS[light_mode] == "flashlight"
	focus = Vector3(0, 1.15 if PEOPLE[i] in ["scp096", "babadook", "hunched", "whiteface"] else 0.95, 0)
	distance = 5.0 if PEOPLE[i] in ["scp096", "babadook", "hunched", "whiteface"] else 4.0
	_update_label()

func _play(clip: String) -> void:
	subject.play(clip)
	for child in props.get_children():
		child.queue_free()
	# дверь и пульт двигаются синхронно с руками
	if clip in ["fp_door", "fp_panel"]:
		var prop: Node3D = load("res://characters/prop_%s_pc.gltf" % ("door" if clip == "fp_door" else "panel")).instantiate()
		props.add_child(prop)
		props.rotation.y = PI
		prop.position = Vector3(0.80, 0, 0.468) if clip == "fp_door" else Vector3(0, 1.30, 0.64)
		var p: AnimationPlayer = prop.find_child("AnimationPlayer", true, false)
		p.play(p.get_animation_list()[0])
	_update_label()

func _update_label() -> void:
	if label and subject and subject.player:
		label.text = "%s  |  %s  |  %s%s" % [NAMES[index], subject.player.current_animation, LIGHT_NAMES[light_mode], "  |  мобильная версия" if mobile else ""]

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask != 0:
		yaw -= event.relative.x * 0.006
		pitch = clampf(pitch + event.relative.y * 0.004, -0.4, 1.2)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			distance = maxf(0.5, distance * 0.92)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			distance = minf(9.0, distance * 1.08)
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode >= KEY_1 and event.keycode <= KEY_9:
			_show(event.keycode - KEY_1)
		elif event.keycode == KEY_TAB:
			_set_light((light_mode + 1) % LIGHTS.size())
			if subject is O4FirstPersonArms:
				torch.visible = false
		elif event.keycode == KEY_SPACE:
			clip_index = (clip_index + 1) % clips.size()
			_play(clips[clip_index])
		elif event.keycode == KEY_M:
			mobile = not mobile
			_show(index)

func _process(_delta: float) -> void:
	if subject == null or subject is O4FirstPersonArms or not camera.current:
		return
	# при приближении камера поднимается к лицу
	var head := focus
	var skeleton: Skeleton3D = subject.model.find_child("Skeleton3D", true, false)
	if skeleton:
		head = _face_point(skeleton)
	var target := head.lerp(focus, smoothstep(0.8, 3.0, distance))
	camera.position = target + Basis.from_euler(Vector3(-pitch, yaw, 0)) * Vector3(0, 0, distance)
	camera.look_at(target)
	_aim_torch(target)

## Точка между глаз и подбородком — на неё смотрят камера и фонарик.
func _face_point(skeleton: Skeleton3D) -> Vector3:
	var a := skeleton.get_bone_global_pose(skeleton.find_bone("LeftEye")).origin
	var b := skeleton.get_bone_global_pose(skeleton.find_bone("RightEye")).origin
	var h := skeleton.find_bone("Head")
	var turn := (skeleton.get_bone_global_pose(h).basis * skeleton.get_bone_global_rest(h).basis.inverse()).orthonormalized()
	return skeleton.global_transform * ((a + b) * 0.5 + turn * Vector3(0, -0.02, -0.03))

## Куда повёрнуто лицо (угол вокруг вертикали и наклон).
func _face_angles(skeleton: Skeleton3D) -> Vector2:
	var h := skeleton.find_bone("Head")
	var f := (skeleton.global_basis * skeleton.get_bone_global_pose(h).basis * skeleton.get_bone_global_rest(h).basis.inverse() * Vector3(0, 0, 1)).normalized()
	return Vector2(atan2(f.x, f.z), asin(clampf(f.y, -1.0, 1.0)))

## Фонарик «в руке» рядом с камерой: светит в точку взгляда, яркость не выжигает лицо вблизи.
func _aim_torch(target: Vector3, power := 3.0) -> void:
	torch.position = Vector3(0.30, -0.24, 0.0) * clampf(camera.position.distance_to(target) * 0.6, 0.45, 1.0)
	torch.look_at(target)
	torch.light_energy = power * camera.position.distance_to(target)

## Пакетные снимки: --shots=файл.json, [{who, clip, time, light, yaw, pitch, dist, look, fov, mobile, size, out}]
func _run_shots(path: String) -> void:
	set_process(false)
	for shot in JSON.parse_string(FileAccess.get_file_as_string(path)):
		mobile = shot.get("mobile", false)
		if shot.has("size"):
			get_window().size = Vector2i(shot.size[0], shot.size[1])
		_show(PEOPLE.find(shot.who))
		_set_light(LIGHTS.find(shot.light))
		if subject is O4FirstPersonArms:
			torch.visible = false
			subject.beam.visible = shot.get("beam", true)
			subject.beam.light_energy = subject.flashlight_energy * subject.CLOSE_WORK.get(shot.clip, 1.0)
		_play(shot.clip)
		subject.player.play(shot.clip, 0.0)
		subject.player.seek(shot.time, true)
		subject.player.pause()
		for p in props.get_children():
			if not p.is_queued_for_deletion():
				var ap: AnimationPlayer = p.find_child("AnimationPlayer", true, false)
				ap.seek(shot.time, true)
				ap.pause()
		if not subject is O4FirstPersonArms:
			var t := focus
			var turn := Vector2.ZERO
			if shot.has("look"):
				var sk: Skeleton3D = subject.model.find_child("Skeleton3D", true, false)
				sk.force_update_all_bone_transforms()
				var bone := sk.find_bone(shot.look)
				t = _face_point(sk) if shot.look == "Head" else sk.global_transform * sk.get_bone_global_pose(bone).origin
				if shot.get("front", false):
					turn = _face_angles(sk)
			camera.fov = shot.get("fov", 34.0)
			camera.position = t + Basis.from_euler(Vector3(-shot.get("pitch", 0.05) - turn.y, shot.get("yaw", 0.35) + turn.x, 0)) * Vector3(0, 0, shot.get("dist", 4.0))
			camera.look_at(t)
			_aim_torch(t, shot.get("torch", 3.0))
		for i in shot.get("frames", 10):
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shot.out)
		print("SHOT ", shot.out)
	get_tree().quit()
