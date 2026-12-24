extends Node3D
## Мелкая жизнь вокруг игрока: пар изо рта, летящие листья, брызги дождя на камнях, примятая ногами трава,
## следы сапог, круги в лужах и банки, которые можно пнуть. Живёт в игроке, на телефоне не создаётся.

const Debris := preload("res://level1/scripts/o4_debris.gd")
const DROPS := 3 ## сколько капель за шаг физики ищут, обо что разбиться
var player: O4Player
var level: Node
var winter := false
var _breath: GPUParticles3D
var _leaves: GPUParticles3D
var _rain: GPUParticles3D
var _next_breath := 2.0
var _left := false
var _soles := 0.0 ## мокрые подошвы: в доме первые шаги оставляют след
var _rings: Array[Vector4] = [Vector4(0, 0, 9, 0), Vector4(0, 0, 9, 0)]
var _ring := 0
var _beast: Node3D
var _look_again := 0.0
var _warm: Array[Node] = []
var _frames := 0

func setup(who: O4Player) -> void:
	player = who
	player.stepped.connect(_on_step)

func _ready() -> void:
	level = get_tree().get_first_node_in_group("level")
	winter = level != null and float(level.get("snow")) > 0.5
	if not winter:
		_breath = O4Fx.puff(Color(0.74, 0.79, 0.86, 0.030), 6, 1.5, 0.05, 0.34, 0.60, Vector3(0.05, 0.10, 0), 20.0)
		_breath.position = Vector3(0.0, -0.13, -0.24)
		player.camera.add_child(_breath)
		_make_leaves()
		_make_rain()
	_warm_up()

## Новые материалы один раз рисуются крошечными ещё под затемнением: первый выстрел не дёргает картинку.
func _warm_up() -> void:
	for look: Material in [O4Fx.smoke_look(0.12), O4Fx.smoke_look(0.35), O4Fx.splash_look(false, 0.12), O4Fx.splash_look(true, 0.55), O4Fx._fire_look(), O4Fx._chip_look(0.9), O4Fx._chip_look(0.05, true)]:
		var speck := MeshInstance3D.new()
		speck.mesh = O4Fx._quad(look, Vector2.ONE * 0.004)
		speck.position = Vector3(0.0, 0.0, -1.0)
		speck.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		player.camera.add_child(speck)
		_warm.append(speck)

func _make_leaves() -> void:
	_leaves = GPUParticles3D.new()
	_leaves.amount = 26
	_leaves.lifetime = 9.0
	_leaves.preprocess = 9.0
	_leaves.top_level = true
	_leaves.visibility_aabb = AABB(Vector3(-13, -8, -13), Vector3(26, 14, 26))
	_leaves.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var move := ParticleProcessMaterial.new()
	move.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	move.emission_box_extents = Vector3(11.0, 2.0, 11.0)
	move.direction = Vector3(0.8, -0.5, 0.35)
	move.spread = 25.0
	move.initial_velocity_min = 0.5
	move.initial_velocity_max = 1.2
	move.gravity = Vector3(0.03, -0.05, 0.01)
	move.turbulence_enabled = true
	move.turbulence_noise_strength = 0.9
	move.turbulence_noise_scale = 3.2
	move.turbulence_influence_min = 0.05
	move.turbulence_influence_max = 0.12
	move.scale_min = 0.045
	move.scale_max = 0.085
	move.angle_max = 360.0
	_leaves.process_material = move
	var look := ShaderMaterial.new()
	look.shader = load("res://level1/shaders/list.gdshader")
	look.set_shader_parameter("leaf_tex", load("res://level1/textures/leaf.png"))
	look.set_shader_parameter("gi_sky", load("res://level1/map/gi_sky.png"))
	look.set_shader_parameter("gi_lamp", load("res://level1/map/gi_lamp.png"))
	_leaves.draw_pass_1 = O4Fx._quad(look)
	add_child(_leaves)

## Капли разбиваются о то, что под ними: асфальт, крыши машин, ступени.
func _make_rain() -> void:
	_rain = GPUParticles3D.new()
	_rain.amount = 72
	_rain.lifetime = 0.22
	_rain.emitting = false
	_rain.top_level = true
	_rain.visibility_aabb = AABB(Vector3(-9, -9, -9), Vector3(18, 18, 18))
	_rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var move := ParticleProcessMaterial.new()
	move.gravity = Vector3.ZERO
	move.angle_max = 360.0
	move.scale_min = 0.030
	move.scale_max = 0.075
	move.scale_curve = O4Fx._grow(0.35)
	move.color_ramp = O4Fx._ramp(Color(0.50, 0.55, 0.60, 0.40), 0.3)
	_rain.process_material = move
	_rain.draw_pass_1 = O4Fx._quad(O4Fx.splash_look(false, 0.10))
	add_child(_rain)

func _process(delta: float) -> void:
	_frames += 1
	if _frames == 6:
		for speck in _warm:
			speck.queue_free()
		_warm.clear()
	for i in 2:
		_rings[i].z += delta
	RenderingServer.global_shader_parameter_set(&"o4_ring_a", _rings[0])
	RenderingServer.global_shader_parameter_set(&"o4_ring_b", _rings[1])
	var at := player.global_position
	RenderingServer.global_shader_parameter_set(&"o4_feet", Vector4(at.x, at.y, at.z, 1.0 if player.is_on_floor() else 0.35))
	_find_beast(delta)
	var open := level == null or float(level.get("shelter")) < 0.5
	if _leaves:
		_leaves.global_position = at + Vector3(-3.0, 5.0, -1.5)
		_leaves.emitting = open
	if _breath:
		_breathe(delta, open)

func _breathe(delta: float, open: bool) -> void:
	var tired := 1.0 - player.stamina
	_next_breath -= delta
	if _next_breath > 0.0 or not player.alive or player.held:
		return
	_next_breath = lerpf(3.9, 1.25, tired) * randf_range(0.9, 1.1)
	(_breath.process_material as ParticleProcessMaterial).initial_velocity_max = 0.42 + tired * 0.5
	_breath.amount_ratio = 1.0 if open else 0.5
	_breath.restart()

## Трава расступается и перед ближайшим чудовищем.
func _find_beast(delta: float) -> void:
	_look_again -= delta
	if _look_again <= 0.0:
		_look_again = 0.4
		_beast = null
		var near := 22.0
		for one: Node3D in get_tree().get_nodes_in_group("hunters"):
			var far := one.global_position.distance_to(player.global_position)
			if one.visible and far < near:
				near = far
				_beast = one
	var spot := Vector4(0, -100, 0, 0)
	if is_instance_valid(_beast):
		var p := _beast.global_position
		spot = Vector4(p.x, p.y, p.z, 1.0)
	RenderingServer.global_shader_parameter_set(&"o4_feet_b", spot)

func _physics_process(delta: float) -> void:
	if player.is_on_floor():
		Debris.stir(player.global_position, player.velocity)
	if is_instance_valid(_beast):
		var moved: Variant = _beast.get_meta("was", _beast.global_position)
		_beast.set_meta("was", _beast.global_position)
		Debris.stir(_beast.global_position, (_beast.global_position - (moved as Vector3)) / maxf(delta, 0.001), 0.5)
	if _rain and level and float(level.get("shelter")) < 0.5:
		_rain.global_position = player.global_position
		var space := get_world_3d().direct_space_state
		var ahead := -player.camera.global_basis.z * 2.6
		for i in DROPS:
			var a := randf() * TAU
			var p := player.camera.global_position + Vector3(ahead.x, 0.0, ahead.z) + Vector3(cos(a), 0.0, sin(a)) * sqrt(randf()) * 4.6
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 5.0, p + Vector3.DOWN * 5.0, 1, [player.get_rid()]))
			if hit and hit.normal.y > 0.45:
				_rain.emit_particle(Transform3D(Basis.IDENTITY, hit.position + Vector3.UP * 0.012), Vector3.ZERO, Color.WHITE, Color.WHITE, GPUParticles3D.EMIT_FLAG_POSITION)

func _on_step(surface: String, loud: float) -> void:
	var steps := player.get_node_or_null("Steps") as O4Steps
	if steps == null:
		return
	_left = not _left
	var way := Vector3(player.velocity.x, 0.0, player.velocity.z)
	way = way.normalized() if way.length() > 0.3 else -player.global_basis.z
	var foot := player.global_position + way.cross(Vector3.UP) * (-0.085 if _left else 0.085) + way * 0.06
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(foot + Vector3.UP * 0.35, foot + Vector3.DOWN * 0.45, 1, [player.get_rid()]))
	if hit.is_empty() or hit.normal.y < 0.6:
		return
	var world := player.get_parent()
	var kind := steps.kind_at(player.global_position, surface)
	var inside := level != null and float(level.get("shelter")) > 0.5
	match kind:
		"snow":
			_soles = 1.0
			O4Fx.boot(world, hit.position, hit.normal, way, _left, kind)
			if loud > 0.3:
				O4Fx.burst(world, hit.position + Vector3.UP * 0.03, (way + Vector3.UP * 0.8).normalized(), O4Fx.splash(Color(0.80, 0.84, 0.92, 1.0), 3 if loud > 0.8 else 2, 0.42, 0.035, 0.10, 0.7 + loud * 0.9, true, 0.9, 40.0))
			if loud > 0.8:
				O4Fx.burst(world, hit.position + Vector3.UP * 0.05, Vector3.UP, O4Fx.puff(Color(0.80, 0.85, 0.93, 0.16), 3, 1.0, 0.08, 0.28, 0.6, Vector3(0, -0.2, 0), 60.0))
		"mud", "grass":
			_soles = 1.0
			O4Fx.boot(world, hit.position, hit.normal, way, _left, kind)
			if kind == "mud" and loud > 0.8:
				O4Fx.burst(world, hit.position + Vector3.UP * 0.03, (way + Vector3.UP).normalized(), O4Fx.splash(Color(0.085, 0.064, 0.042, 1.0), 2, 0.42, 0.04, 0.11, 1.3, true, 0.5, 34.0))
		"water":
			_soles = 1.0
			_ring = 1 - _ring
			_rings[_ring] = Vector4(hit.position.x, hit.position.z, 0.0, clampf(loud * 1.3, 0.3, 1.0))
			O4Fx.burst(world, hit.position + Vector3.UP * 0.02, (way * 0.35 + Vector3.UP).normalized(), O4Fx.splash(Color(0.36, 0.38, 0.40, 0.55 + 0.3 * loud), 3 + int(loud * 3.0), 0.36, 0.08, 0.13 + 0.17 * loud, 0.7 + 1.1 * loud, false, 0.06, 26.0))
			O4Fx.burst(world, hit.position + Vector3.UP * 0.02, (way * 0.35 + Vector3.UP).normalized(), O4Fx.chips(Color(0.38, 0.42, 0.45, 0.7), int(6 + loud * 16.0), Vector3(0.004, 0.013, 0.004), 1.1 + 1.6 * loud, 0.5, 38.0, 0.05, true))
		_:
			if inside:
				O4Fx.boot(world, hit.position, hit.normal, way, _left, "floor", _soles)
				_soles *= 0.86
			else:
				_soles = 1.0

func _exit_tree() -> void:
	RenderingServer.global_shader_parameter_set(&"o4_feet", Vector4(0, -100, 0, 0))
	RenderingServer.global_shader_parameter_set(&"o4_feet_b", Vector4(0, -100, 0, 0))
