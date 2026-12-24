class_name O4Fx
extends RefCounted
## Частицы и следы: объёмный дым и пыль, искры, щепки, брызги, дырки от пуль с рельефом, кровь, отпечатки сапог, исчезновение.

const DIR := "res://level1/textures/fx/"
const Debris := preload("res://level1/scripts/o4_debris.gd")
const MARKS: Array[int] = [14, 44, 96] ## сколько следов на стенах и земле живёт сразу, по уровням качества

static var _soft: Texture2D
static var _looks := {}
static var _marks: Array = []

## Хватает ли видеокарты на объёмный дым: на телефоне остаются простые облачка.
static func rich() -> bool:
	return O4Quality.level != 0 and RenderingServer.get_current_rendering_method() == "forward_plus"

static func pic(what: String) -> Texture2D:
	var path := DIR + what + ".png"
	return load(path) if ResourceLoader.exists(path) else null

static func soft() -> Texture2D:
	if _soft == null:
		var fade := Gradient.new()
		fade.set_color(0, Color(1, 1, 1, 1))
		fade.set_color(1, Color(1, 1, 1, 0))
		var texture := GradientTexture2D.new()
		texture.gradient = fade
		texture.fill = GradientTexture2D.FILL_RADIAL
		texture.fill_from = Vector2(0.5, 0.5)
		texture.fill_to = Vector2(0.5, 0.02)
		texture.width = 64
		texture.height = 64
		_soft = texture
	return _soft

## ---------- материалы ----------

static func smoke_look(near := 0.22, from := 0.0, glow := 0.0) -> Material:
	var key := "smoke%.2f_%.2f_%.2f" % [near, from, glow]
	if not _looks.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://level1/shaders/dym.gdshader")
		m.set_shader_parameter("sheet", pic("dym"))
		m.set_shader_parameter("soft", near)
		m.set_shader_parameter("from", from)
		m.set_shader_parameter("glow", glow)
		_looks[key] = m
	return _looks[key]

static func splash_look(solid: bool, rough: float) -> Material:
	var key := "splash%s_%.2f" % [solid, rough]
	if not _looks.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://level1/shaders/bryzgi.gdshader")
		m.set_shader_parameter("sheet", pic("bryzgi"))
		m.set_shader_parameter("solid", solid)
		m.set_shader_parameter("rough", rough)
		_looks[key] = m
	return _looks[key]

static func _dot_look() -> Material:
	if not _looks.has("dot"):
		var m := StandardMaterial3D.new()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.billboard_keep_scale = true
		m.vertex_color_use_as_albedo = true
		m.albedo_texture = soft()
		m.roughness = 1.0
		m.proximity_fade_enabled = true
		m.proximity_fade_distance = 0.25
		_looks["dot"] = m
	return _looks["dot"]

static func _fire_look() -> Material:
	if not _looks.has("fire"):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.vertex_color_use_as_albedo = true
		m.albedo_texture = soft()
		m.disable_fog = true
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_looks["fire"] = m
	return _looks["fire"]

static func _chip_look(rough: float, clear := false) -> Material:
	var key := "chip%.2f%s" % [rough, clear]
	if not _looks.has(key):
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.roughness = rough
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		if clear:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.metallic_specular = 0.9
		_looks[key] = m
	return _looks[key]

## ---------- частицы ----------

static func _emitter(amount: int, life: float, small: float, big: float, speed: float, gravity: Vector3, spread: float) -> GPUParticles3D:
	var node := GPUParticles3D.new()
	node.amount = maxi(amount, 1)
	node.lifetime = life
	node.one_shot = true
	node.explosiveness = 0.92
	node.emitting = false
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var move := ParticleProcessMaterial.new()
	move.direction = Vector3(0, 0, -1)
	move.spread = spread
	move.initial_velocity_min = speed * 0.4
	move.initial_velocity_max = speed
	move.damping_min = 0.6
	move.damping_max = 1.6
	move.gravity = gravity
	move.angle_max = 360.0
	move.scale_min = small
	move.scale_max = big
	node.process_material = move
	return node

static func _ramp(color: Color, hold := 0.0) -> GradientTexture1D:
	var fade := Gradient.new()
	fade.set_color(0, color)
	fade.set_color(1, Color(color.r, color.g, color.b, 0.0))
	if hold > 0.0:
		fade.add_point(hold, color)
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	ramp.use_hdr = maxf(color.r, maxf(color.g, color.b)) > 1.0
	return ramp

static func _grow(from: float) -> CurveTexture:
	var curve := Curve.new()
	curve.add_point(Vector2(0, from))
	curve.add_point(Vector2(1, 1))
	var texture := CurveTexture.new()
	texture.curve = curve
	return texture

static func _quad(look: Material, size := Vector2.ONE) -> QuadMesh:
	var quad := QuadMesh.new()
	quad.size = size
	quad.material = look
	return quad

## Облачко: цвет, число частиц, жизнь, начальный и конечный размер. Крупное — объёмный клуб, мелкое — точки.
static func puff(color: Color, amount: int, life: float, small: float, big: float, speed := 0.5, gravity := Vector3(0, 0.25, 0), spread := 35.0) -> GPUParticles3D:
	var node := _emitter(amount, life, small, big, speed, gravity, spread)
	var move := node.process_material as ParticleProcessMaterial
	var full := rich() and big >= 0.06
	if full: # клуб сам растёт и редеет внутри картинки, поэтому берём его чуть крупнее
		move.scale_min = small * 1.5
		move.scale_max = big * 1.45
		move.damping_min = 1.2
		move.damping_max = 2.6
	move.scale_curve = _grow(0.6 if full else 0.35)
	move.color_ramp = _ramp(color, 0.45 if full else 0.0)
	node.draw_pass_1 = _quad(smoke_look(clampf(big * 0.7, 0.06, 0.35)) if full else _dot_look())
	return node

## Искры: раскалённые чёрточки вдоль полёта.
static func sparks(amount: int, life: float, speed: float, length := 0.05, spread := 48.0, color := Color(9.0, 4.4, 1.5, 1.0)) -> GPUParticles3D:
	var node := _emitter(amount, life, 0.45, 1.0, speed, Vector3(0, -7.5, 0), spread)
	var move := node.process_material as ParticleProcessMaterial
	move.angle_max = 0.0
	move.damping_min = 0.4
	move.damping_max = 3.0
	move.initial_velocity_min = speed * 0.25
	var ramp := _ramp(color, 0.25)
	ramp.gradient.set_color(ramp.gradient.get_point_count() - 1, Color(color.r * 0.35, color.g * 0.10, 0.0, 0.0))
	move.color_ramp = ramp
	node.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
	node.draw_pass_1 = _quad(_fire_look(), Vector2(0.0055, length))
	return node

## Щепки, крошка, капли: маленькие твёрдые кусочки.
static func chips(color: Color, amount: int, size: Vector3, speed: float, life: float, spread := 42.0, rough := 0.9, round_ := false) -> GPUParticles3D:
	var node := _emitter(amount, life, 0.5, 1.35, speed, Vector3(0, -9.0, 0), spread)
	var move := node.process_material as ParticleProcessMaterial
	move.angular_velocity_min = -900.0
	move.angular_velocity_max = 900.0
	move.damping_min = 0.1
	move.damping_max = 0.6
	var tones := Gradient.new()
	tones.set_color(0, color.darkened(0.35))
	tones.set_color(1, color.lightened(0.12))
	var tone := GradientTexture1D.new()
	tone.gradient = tones
	move.color_initial_ramp = tone
	var mesh: PrimitiveMesh
	if round_:
		var ball := SphereMesh.new()
		ball.radius = size.x * 0.5
		ball.height = size.y
		ball.radial_segments = 6
		ball.rings = 3
		mesh = ball
		node.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Y_TO_VELOCITY
		move.angular_velocity_min = 0.0
		move.angular_velocity_max = 0.0
		move.angle_max = 0.0
	else:
		var prism := PrismMesh.new()
		prism.size = size
		mesh = prism
	mesh.material = _chip_look(rough, color.a < 0.99)
	node.draw_pass_1 = mesh
	return node

## Брызги воды и крови или комья земли и снега.
static func splash(color: Color, amount: int, life: float, small: float, big: float, speed: float, solid := false, rough := 0.12, spread := 24.0) -> GPUParticles3D:
	if not rich():
		return puff(color, amount * 2, life, small * 0.3, minf(big * 0.4, 0.055), speed, Vector3(0, -5.0, 0), spread)
	var node := _emitter(amount, life, small, big, speed, Vector3(0, -4.5 if not solid else -7.5, 0), spread)
	var move := node.process_material as ParticleProcessMaterial
	move.scale_curve = _grow(0.35)
	move.color_ramp = _ramp(color, 0.55)
	node.draw_pass_1 = _quad(splash_look(solid, rough))
	return node

static func burst(world: Node, at: Vector3, along: Vector3, node: GPUParticles3D) -> void:
	world.add_child(node)
	var up := Vector3.UP if absf(along.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
	node.global_transform = Transform3D(Basis.looking_at(along, up), at)
	node.emitting = true
	node.get_tree().create_timer(node.lifetime + 0.5).timeout.connect(node.queue_free)

## Короткий отсвет: искры, рикошет.
static func blink(world: Node, at: Vector3, color: Color, energy: float, reach: float, life := 0.09) -> void:
	if not rich():
		return
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	light.light_volumetric_fog_energy = 0.4
	world.add_child(light)
	light.global_position = at
	var tween := light.create_tween()
	tween.tween_property(light, "light_energy", 0.0, life)
	tween.tween_callback(light.queue_free)

## ---------- следы ----------

## След на поверхности. bump — рельеф, orm — затенение, шероховатость, металл. turn — поворот вокруг нормали, если важен.
static func mark(world: Node, at: Vector3, normal: Vector3, texture: Texture2D, size: float, life := 60.0, bump: Texture2D = null, orm: Texture2D = null, turn := INF) -> Decal:
	var decal := Decal.new()
	decal.texture_albedo = texture
	decal.texture_normal = bump
	decal.texture_orm = orm
	decal.size = Vector3(size, clampf(size * 1.2, 0.12, 0.3), size)
	decal.cull_mask = 1
	decal.normal_fade = 0.25
	decal.upper_fade = 0.6
	decal.lower_fade = 0.6
	decal.distance_fade_enabled = true
	decal.distance_fade_begin = 18.0
	decal.distance_fade_length = 6.0
	world.add_child(decal)
	var side := normal.cross(Vector3.UP if absf(normal.y) < 0.95 else Vector3.RIGHT).normalized()
	decal.global_transform = Transform3D(Basis(side, normal, side.cross(normal)).rotated(normal, turn if turn != INF else randf() * TAU), at)
	decal.get_tree().create_timer(life, false).timeout.connect(decal.queue_free)
	_marks.append(decal)
	var most := MARKS[clampi(O4Quality.level, 0, 2)]
	while _marks.size() > most:
		var old: Variant = _marks.pop_front()
		if is_instance_valid(old):
			old.queue_free()
	return decal

static func hole(world: Node, at: Vector3, normal: Vector3, kind: String, size: float) -> void:
	mark(world, at, normal, pic("sled_%s_a" % kind), size, 150.0, pic("sled_%s_n" % kind), pic("sled_%s_o" % kind))

## Настоящие кусочки, которые отлетают и остаются лежать.
static func _litter(world: Node, at: Vector3, normal: Vector3, color: Color, size: Vector3, count: int, rough := 0.95) -> void:
	if not rich():
		return
	for i in count:
		var prism := PrismMesh.new()
		prism.size = size * randf_range(0.6, 1.4)
		prism.left_to_right = randf()
		var m := StandardMaterial3D.new()
		m.albedo_color = color * randf_range(0.75, 1.15)
		m.roughness = rough
		var way := (normal + Vector3(randf_range(-0.8, 0.8), randf_range(-0.1, 0.9), randf_range(-0.8, 0.8))).normalized()
		Debris.toss(world, prism, m, Transform3D(Basis.from_euler(Vector3(randf(), randf(), randf()) * TAU), at + normal * 0.03), way * randf_range(1.2, 3.0), Vector3(randf(), randf(), randf()) * 24.0, {"mass": 0.02, "life": 28.0, "bounce": 0.25, "grip": 0.85})

## Пуля попала в мир: у бетона, дерева, железа, земли, воды, снега и льда всё своё.
static func impact(world: Node, at: Vector3, normal: Vector3, kind: String) -> void:
	var spot := at + normal * 0.02
	var up := (normal + Vector3.UP * 0.6).normalized()
	var volume := -4.0
	var pitch := 1.0
	match kind:
		"wood":
			hole(world, at, normal, "derevo", randf_range(0.085, 0.115))
			burst(world, spot, normal, puff(Color(0.40, 0.32, 0.22, 0.34), 6, 1.3, 0.08, 0.30, 1.2, Vector3(0, -0.12, 0), 26.0))
			burst(world, spot, normal, chips(Color(0.44, 0.32, 0.18), 16, Vector3(0.005, 0.030, 0.0035), 3.6, 0.9, 36.0))
			_litter(world, spot, normal, Color(0.42, 0.30, 0.17), Vector3(0.007, 0.050, 0.006), 2)
			volume = -6.0
			pitch = 0.72
		"metal":
			hole(world, at, normal, "metall", randf_range(0.055, 0.070))
			burst(world, spot, up, sparks(26, 0.42, 6.5, 0.055, 52.0))
			burst(world, spot, normal, puff(Color(0.42, 0.42, 0.43, 0.20), 4, 0.8, 0.05, 0.20, 0.8, Vector3(0, 0.25, 0), 24.0))
			blink(world, at + normal * 0.12, Color(1.0, 0.62, 0.26), 1.6, 3.2)
			pitch = 1.55
		"mud", "grass":
			burst(world, spot, up, splash(Color(0.085, 0.064, 0.042, 1.0), 5, 0.6, 0.10, 0.26, 1.7, true, 0.55))
			burst(world, spot, up, chips(Color(0.10, 0.075, 0.05), 14, Vector3(0.012, 0.014, 0.011), 3.0, 0.85, 30.0, 0.8))
			burst(world, spot, up, puff(Color(0.17, 0.14, 0.105, 0.36), 5, 1.2, 0.10, 0.36, 1.0, Vector3(0, -0.4, 0), 26.0))
			volume = -11.0
			pitch = 0.7
		"water":
			burst(world, spot, Vector3.UP, splash(Color(0.42, 0.46, 0.48, 0.80), 5, 0.42, 0.12, 0.34, 1.5, false, 0.06, 12.0))
			burst(world, spot, Vector3.UP, chips(Color(0.40, 0.45, 0.48, 0.75), 20, Vector3(0.006, 0.020, 0.006), 3.2, 0.7, 26.0, 0.05, true))
			volume = -13.0
			pitch = 0.62
		"snow":
			burst(world, spot, up, puff(Color(0.80, 0.85, 0.92, 0.52), 8, 1.4, 0.12, 0.46, 1.5, Vector3(0, -0.45, 0), 34.0))
			burst(world, spot, up, splash(Color(0.82, 0.86, 0.93, 1.0), 4, 0.6, 0.10, 0.24, 1.7, true, 0.85))
			volume = -14.0
			pitch = 0.6
		"ice":
			hole(world, at, normal, "led", randf_range(0.30, 0.42))
			burst(world, spot, normal, puff(Color(0.80, 0.88, 0.95, 0.36), 6, 0.9, 0.08, 0.28, 1.3, Vector3(0, -0.4, 0), 34.0))
			burst(world, spot, up, chips(Color(0.70, 0.82, 0.88, 0.80), 20, Vector3(0.010, 0.014, 0.004), 3.4, 0.9, 48.0, 0.08))
			volume = -5.0
			pitch = 1.25
		_:
			hole(world, at, normal, "beton%d" % randi_range(0, 1), randf_range(0.13, 0.19))
			burst(world, spot, normal, puff(Color(0.52, 0.50, 0.47, 0.50), 8, 1.5, 0.08, 0.40, 1.9, Vector3(0, -0.18, 0), 24.0))
			burst(world, spot, normal, chips(Color(0.45, 0.43, 0.40), 20, Vector3(0.009, 0.011, 0.007), 3.8, 0.9, 46.0))
			burst(world, spot, normal, sparks(5, 0.16, 4.5, 0.035, 60.0, Color(5.0, 2.6, 1.0, 1.0)))
			_litter(world, spot, normal, Color(0.42, 0.40, 0.37), Vector3(0.018, 0.016, 0.014), 3)
	var voice := Marker3D.new()
	world.add_child(voice)
	voice.global_position = at
	O4Audio.at(voice, "pulya_beton", 5.0, volume, randf_range(0.88, 1.12) * pitch)
	voice.get_tree().create_timer(2.0).timeout.connect(voice.queue_free)

static func _stain(world: Node, at: Vector3, normal: Vector3, size: float, life: float) -> Decal:
	var n := randi_range(0, 2)
	return mark(world, at, normal, pic("krov_%d_a" % n), size, life, pic("krov_%d_n" % n), pic("krov_%d_o" % n))

static func blood(world: Node, at: Vector3, along: Vector3) -> void:
	burst(world, at, along, splash(Color(0.115, 0.010, 0.008, 0.95), 4, 0.40, 0.09, 0.26, 1.5, false, 0.16, 26.0))
	burst(world, at, along, chips(Color(0.10, 0.008, 0.006), 18, Vector3(0.007, 0.022, 0.007), 3.0, 0.75, 27.0, 0.14, true))
	burst(world, at, -along, puff(Color(0.13, 0.016, 0.013, 0.40), 4, 0.65, 0.07, 0.24, 0.7, Vector3(0, -0.5, 0), 30.0))
	var space := (world as Node3D).get_world_3d().direct_space_state
	for way: Vector3 in [(along + Vector3.DOWN * 0.55).normalized() * 3.0, (along + Vector3(randf_range(-0.4, 0.4), -0.15, randf_range(-0.4, 0.4))).normalized() * 2.6, Vector3.DOWN * 2.5]:
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + way, 1))
		if hit:
			_stain(world, hit.position, hit.normal, randf_range(0.34, 0.72), 140.0)

## Лужа под телом: медленно расползается.
static func pool(world: Node, at: Vector3) -> void:
	var hit := (world as Node3D).get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.4, at + Vector3.DOWN * 1.5, 1))
	if hit.is_empty():
		return
	var decal := mark(world, hit.position, hit.normal, pic("krov_2_a"), 1.0, 90.0, pic("krov_2_n"), pic("krov_2_o"))
	decal.size = Vector3(0.25, 0.3, 0.25)
	decal.create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD).tween_property(decal, "size", Vector3(1.35, 0.3, 1.25), 9.0)

## Чёрный дым, в котором исчезает то, чего быть не должно.
static func vanish(world: Node, at: Vector3, height := 1.8) -> void:
	for i in 3:
		burst(world, at + Vector3.UP * height * (0.25 + 0.3 * i), Vector3.UP, puff(Color(0.012, 0.012, 0.016, 0.88), 11, 2.1, 0.35, 1.05, 0.8, Vector3(0, 0.35, 0), 180.0))

## Отпечаток сапога. kind — земля под ногой, way — куда идёт, power 0..1 — насколько заметен. На твёрдом полу след мокрый и пропадает.
static func boot(world: Node, at: Vector3, normal: Vector3, way: Vector3, left: bool, kind: String, power := 1.0) -> void:
	if not rich() or power < 0.05:
		return
	var pressed := kind in ["snow", "mud", "grass"]
	var name_ := "sapog%d_" % (0 if left else 1)
	var tone: Color = {"snow": Color(0.80, 0.86, 0.96, 0.62), "mud": Color(0.13, 0.10, 0.075, 0.60), "grass": Color(0.10, 0.085, 0.06, 0.40)}.get(kind, Color(0.045, 0.042, 0.04, 0.55))
	var decal := mark(world, at, normal, pic(name_ + ("a" if pressed else "mokro")), 0.33, 240.0 if pressed else 45.0, pic(name_ + "n") if pressed else null, pic(name_ + ("o" if pressed else "vlaga")), atan2(-way.z, way.x))
	decal.size = Vector3(0.145, 0.24, 0.34)
	decal.modulate = Color(tone.r, tone.g, tone.b, tone.a * power)
	decal.distance_fade_begin = 9.0
	decal.distance_fade_length = 4.0
