class_name O4Throw
extends RigidBody3D
## Брошенная бутылка или горящий фальшфейер. Бутылка бьётся и звенит, фальшфейер светит, пока не догорит.

signal broke(at: Vector3)
const GLOW := 7.0 ## в этом круге от огня светло, м
const BURNS := 26.0 ## сколько секунд горит
var kind := "bottle"
var left := BURNS
var done := false
var light: OmniLight3D
var _noise: AudioStreamPlayer3D

static func toss(world: Node3D, player: O4Player, what: String) -> O4Throw:
	var it := O4Throw.new()
	it.kind = what
	var eye := player.camera.global_transform
	var from := eye * Vector3(0.24, -0.06, -0.42)
	if not player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye.origin, eye * Vector3(0.3, -0.06, -0.6), 1, [player.get_rid()])).is_empty():
		from = eye.origin
	world.add_child(it)
	it.global_transform = Transform3D(eye.basis.orthonormalized() * Basis(Vector3.RIGHT, 0.6), from)
	it.linear_velocity = -eye.basis.z * (12.0 if what == "bottle" else 8.0) + Vector3.UP * 2.3 + player.velocity * 0.6
	it.angular_velocity = eye.basis.x * -11.0 + Vector3(randf_range(-3, 3), randf_range(-3, 3), 0)
	return it

func _ready() -> void:
	collision_layer = 0
	collision_mask = 1
	mass = 0.5
	continuous_cd = true
	contact_monitor = true
	max_contacts_reported = 3
	linear_damp = 0.25
	angular_damp = 1.2 if kind == "bottle" else 3.5
	var grip := PhysicsMaterial.new()
	grip.friction = 0.95
	grip.bounce = 0.12
	physics_material_override = grip
	var shape := CollisionShape3D.new()
	var body := CapsuleShape3D.new()
	body.radius = 0.036 if kind == "bottle" else 0.022
	body.height = 0.25
	shape.shape = body
	if kind != "bottle":
		shape.rotation.x = PI * 0.5
	add_child(shape)
	var node := MeshInstance3D.new()
	node.mesh = O4Pickup.mesh_of("Butylka" if kind == "bottle" else "FaerOdin")
	if kind == "bottle":
		node.position.y = -0.13
	add_child(node)
	body_entered.connect(_touched)
	if kind != "bottle":
		_ignite()

func _touched(_what: Node) -> void:
	if done:
		return
	if kind == "bottle":
		done = true
		_shatter.call_deferred()
	elif linear_velocity.length() > 1.5:
		O4Audio.at(self, "gilza_1", 3.0, -8.0, 0.6)

func _shatter() -> void:
	var at := global_position
	var world := get_parent() as Node3D
	var spot := Marker3D.new()
	world.add_child(spot)
	spot.global_position = at
	O4Audio.at(spot, "butylka", 14.0, 3.0, randf_range(0.93, 1.07), world.get("shelter") != null and float(world.get("shelter")) > 0.5)
	O4Fx.burst(world, at, Vector3.UP, O4Fx.chips(Color(0.42, 0.62, 0.50, 0.72), 34, Vector3(0.016, 0.022, 0.003), 3.4, 0.9, 80.0, 0.06))
	O4Fx.burst(world, at, Vector3.UP, O4Fx.puff(Color(0.75, 0.82, 0.80, 0.14), 4, 0.8, 0.06, 0.20, 0.8, Vector3(0, -0.2, 0), 80.0))
	var down := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.2, at + Vector3.DOWN * 3.0, 1))
	if down and down.normal.y > 0.8:
		var bits := MeshInstance3D.new()
		bits.mesh = O4Pickup.mesh_of("Oskolki")
		spot.add_child(bits)
		bits.global_position = down.position + Vector3.UP * 0.004
		bits.rotation.y = randf() * TAU
	spot.get_tree().create_timer(90.0, false).timeout.connect(spot.queue_free)
	broke.emit(at)
	queue_free()

func _ignite() -> void:
	O4Audio.at(self, "fakel_zazh", 7.0, 0.0)
	light = OmniLight3D.new()
	light.set_script(load("res://level1/scripts/o4_lamp.gd"))
	light.light_color = Color(1.0, 0.17, 0.10)
	light.light_energy = 9.0
	light.omni_range = 13.0
	light.omni_attenuation = 1.1
	light.light_volumetric_fog_energy = 0.75 # чтобы за огнём было видно, кто стоит
	light.shadow_enabled = true
	light.shadow_bias = 0.04
	light.set("flame", true)
	light.set("halo", 1.5)
	add_child(light)
	light.top_level = true
	var tip := StandardMaterial3D.new()
	tip.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tip.albedo_color = Color(14.0, 4.6, 3.0)
	var drop := SphereMesh.new()
	drop.radius = 0.021
	drop.height = 0.05
	drop.radial_segments = 12
	drop.rings = 6
	drop.material = tip
	var hot := MeshInstance3D.new()
	hot.mesh = drop
	hot.position.z = 0.125
	hot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(hot)
	var smoke := O4Fx.puff(Color(0.75, 0.22, 0.17, 0.10), 26, 3.2, 0.10, 0.95, 0.5, Vector3(0.12, 0.55, 0.0), 30.0)
	var sparks := O4Fx.sparks(34, 0.45, 2.8, 0.03, 40.0, Color(9.0, 3.4, 1.8, 1.0))
	for node: GPUParticles3D in [smoke, sparks]:
		node.one_shot = false
		node.explosiveness = 0.0
		node.position.z = 0.13
		node.rotation.y = PI
		add_child(node)
		node.emitting = true
	_noise = AudioStreamPlayer3D.new()
	_noise.stream = O4Audio.take("fakel", true)
	_noise.unit_size = 4.0
	_noise.volume_db = -4.0
	_noise.max_distance = 40.0
	add_child(_noise)
	_noise.play()
	O4Monster.fires.append(covers)

func _exit_tree() -> void:
	O4Monster.fires.erase(covers)

## Светло ли здесь от огня.
func covers(p: Vector3) -> bool:
	return kind != "bottle" and not done and p.distance_to(global_position) < GLOW

func _physics_process(delta: float) -> void:
	if kind == "bottle":
		left -= delta
		if left < 0.0 or global_position.y < -8.0:
			queue_free()
		return
	light.global_position = global_position + Vector3.UP * 0.16
	left -= delta
	if left < 4.0:
		light.set("base", 9.0 * clampf(left / 4.0, 0.0, 1.0) * randf_range(0.55, 1.0))
	if left <= 0.0 and not done:
		done = true
		_noise.stop()
		light.visible = false
		for node in get_children():
			if node is GPUParticles3D:
				node.emitting = false
		get_tree().create_timer(4.0, false).timeout.connect(queue_free)
