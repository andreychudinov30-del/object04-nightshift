extends RigidBody3D
## Мелочь с настоящей физикой: гильзы, пустой магазин, щепки, осколки, банки и бутылки под ногами.
## Сталкивается только с миром и друг с другом. Игрок и чудовища ходить через неё могут, но задевают её ногами (stir).

const LAYER := 1 << 12
const LIMIT: Array[int] = [10, 26, 48] ## сколько мелочи живёт сразу, по уровням качества
const SAME := "res://level1/scripts/o4_debris.gd"

static var loose: Array = [] ## всё, что можно задеть
static var spent: Array = [] ## то, что исчезает само: сначала самое старое
var sounds: Array[String] = []
var loud := -9.0
var pitch := 1.0
var heavy := 1.0 ## насколько трудно сдвинуть ногой
var _quiet := 0.0
var _last := Vector3.ZERO

## mesh — что летит, look — материал (null — свой у сетки), at — откуда. opts: form (box, tube), mass, bounce, grip, life, sounds, loud, pitch, shadow, heavy.
static func toss(world: Node, mesh: Mesh, look: Material, at: Transform3D, speed: Vector3, spin: Vector3, opts := {}) -> RigidBody3D:
	var it: RigidBody3D = (load(SAME) as GDScript).new()
	var box := mesh.get_aabb()
	var size := box.size * at.basis.get_scale()
	var view := MeshInstance3D.new()
	view.name = "View"
	view.mesh = mesh
	view.material_override = look
	view.scale = at.basis.get_scale()
	view.position = -box.get_center() * view.scale
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if opts.get("shadow", false) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	it.add_child(view)
	var shape := CollisionShape3D.new()
	if opts.get("form", "box") == "tube": # ось вдоль самой длинной стороны
		var tube := CylinderShape3D.new()
		var axis := size.max_axis_index()
		tube.height = maxf(size[axis], 0.016)
		tube.radius = maxf(minf(size[(axis + 1) % 3], size[(axis + 2) % 3]) * 0.5, 0.0055)
		tube.margin = 0.001
		shape.shape = tube
		if axis == Vector3.AXIS_Z:
			shape.rotation.x = PI * 0.5
		elif axis == Vector3.AXIS_X:
			shape.rotation.z = PI * 0.5
	else:
		var brick := BoxShape3D.new()
		brick.size = size.max(Vector3.ONE * 0.010)
		brick.margin = 0.001
		shape.shape = brick
	it.add_child(shape)
	it.collision_layer = LAYER
	it.collision_mask = 1 | LAYER
	it.mass = opts.get("mass", 0.03)
	it.continuous_cd = true
	it.linear_damp = 0.12
	it.angular_damp = opts.get("spin_damp", 1.1)
	var stuff := PhysicsMaterial.new()
	stuff.friction = opts.get("grip", 0.62)
	stuff.bounce = opts.get("bounce", 0.34)
	it.physics_material_override = stuff
	it.sounds.assign(opts.get("sounds", []))
	it.loud = opts.get("loud", -9.0)
	it.pitch = opts.get("pitch", 1.0)
	it.heavy = opts.get("heavy", 1.0)
	if not it.sounds.is_empty():
		it.contact_monitor = true
		it.max_contacts_reported = 2
		it.body_entered.connect(it._knock)
	world.add_child(it)
	it.global_transform = Transform3D(at.basis.orthonormalized(), at * box.get_center())
	it.linear_velocity = speed
	it.angular_velocity = spin
	loose.append(it)
	var life: float = opts.get("life", 45.0)
	if life > 0.0:
		spent.append(it)
		it.get_tree().create_timer(life, false).timeout.connect(it.queue_free)
		var most: int = LIMIT[clampi(O4Quality.level, 0, 2)]
		while spent.size() > most:
			var old: Variant = spent.pop_front()
			if is_instance_valid(old):
				old.queue_free()
	return it

func _exit_tree() -> void:
	loose.erase(self)
	spent.erase(self)

func _physics_process(delta: float) -> void:
	_quiet = maxf(_quiet - delta, 0.0)
	_last = linear_velocity
	if global_position.y < -14.0:
		queue_free()

func _knock(_what: Node) -> void:
	var hard := _last.length()
	if _quiet > 0.0 or hard < 0.45 or sounds.is_empty():
		return
	_quiet = 0.09
	var level := get_tree().get_first_node_in_group("level")
	O4Audio.at(self, sounds.pick_random(), 2.6, loud + linear_to_db(clampf(hard / 3.0, 0.12, 1.0)), pitch * randf_range(0.92, 1.1), level != null and float(level.get("shelter")) > 0.5)

## Ноги задевают то, что лежит на дороге: at — ступни, speed — куда идут.
static func stir(at: Vector3, speed: Vector3, reach := 0.36) -> void:
	var pace := Vector2(speed.x, speed.z).length()
	if pace < 0.4:
		return
	for one: Variant in loose:
		if not is_instance_valid(one) or one.freeze:
			continue
		var it := one as RigidBody3D
		var weight: float = one.heavy
		var off: Vector3 = it.global_position - at
		if absf(off.y) > 0.45 or Vector2(off.x, off.z).length() > reach or off.dot(speed) < 0.0:
			continue
		var way := (Vector3(speed.x, 0.0, speed.z).normalized() + Vector3(off.x, 0.0, off.z).normalized() * 0.55).normalized()
		var goal := pace * randf_range(0.75, 1.25) / weight
		if it.linear_velocity.dot(way) > goal * 0.6:
			continue
		it.sleeping = false
		it.linear_velocity = way * goal + Vector3.UP * randf_range(0.25, 0.8) * minf(goal, 2.5) * 0.4
		it.angular_velocity += Vector3(way.z, randf_range(-0.6, 0.6), -way.x) * goal * 7.0
