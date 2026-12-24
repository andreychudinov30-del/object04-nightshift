class_name O4Body
extends PhysicalBoneSimulator3D
## Тело чудовища из настоящих суставов. Пока оно живо, кости спят; после смерти тело падает, катится по ступеням и замирает.

## кость, до какой кости тянется, радиус, масса, вид сустава
const PARTS := [
	["Hips", "Spine", 0.125, 14.0, "root"],
	["Spine", "Chest", 0.12, 9.0, "spine"],
	["UpperChest", "Neck", 0.145, 17.0, "spine"],
	["Head", "", 0.115, 5.5, "neck"],
	["LeftUpperArm", "LeftLowerArm", 0.052, 2.8, "shoulder"],
	["LeftLowerArm", "LeftHand", 0.043, 2.0, "elbow"],
	["LeftHand", "LeftMiddleIntermediate", 0.036, 0.9, "wrist"],
	["RightUpperArm", "RightLowerArm", 0.052, 2.8, "shoulder"],
	["RightLowerArm", "RightHand", 0.043, 2.0, "elbow"],
	["RightHand", "RightMiddleIntermediate", 0.036, 0.9, "wrist"],
	["LeftUpperLeg", "LeftLowerLeg", 0.075, 8.0, "hip"],
	["LeftLowerLeg", "LeftFoot", 0.055, 4.5, "knee"],
	["LeftFoot", "LeftToes", 0.043, 1.6, "ankle"],
	["RightUpperLeg", "RightLowerLeg", 0.075, 8.0, "hip"],
	["RightLowerLeg", "RightFoot", 0.055, 4.5, "knee"],
	["RightFoot", "RightToes", 0.043, 1.6, "ankle"],
]
## Насколько сустав гнётся: вперёд-назад, вокруг кости, вбок (градусы в каждую сторону от середины).
const LIMITS := {"spine": Vector3(24, 14, 16), "neck": Vector3(38, 45, 26), "shoulder": Vector3(82, 40, 52), "elbow": Vector3(60, 14, 5), "wrist": Vector3(48, 12, 20), "hip": Vector3(56, 22, 26), "knee": Vector3(60, 7, 4), "ankle": Vector3(26, 8, 10)}
## Середина сустава: на сколько градусов он согнут, когда расслаблен.
const REST := {"hip": -30.0, "shoulder": -22.0}

var bones := {} ## имя кости -> PhysicalBone3D
var falling := false
var asleep := false
var time := 0.0
var _still := 0.0
var _skeleton: Skeleton3D

func setup(skeleton: Skeleton3D) -> void:
	_skeleton = skeleton
	skeleton.reset_bone_poses()
	var span := {}
	for of: Array in PARTS: # середины суставов: колени и локти наполовину согнуты
		var bone := skeleton.find_bone(of[0])
		if bone < 0:
			continue
		var here := skeleton.get_bone_global_pose(bone)
		var tip := _tip(of, here)
		var along := (tip - here.origin).normalized()
		var axis := Vector3.RIGHT
		var bend: float = REST.get(of[4], 0.0)
		if of[4] in ["elbow", "knee"]:
			var up := (here.origin - skeleton.get_bone_global_pose(skeleton.find_bone(of[0].replace("Lower", "Upper"))).origin).normalized()
			var fold := up.cross(along)
			axis = fold.normalized() if fold.length() > 0.16 else (Vector3.RIGHT if of[4] == "knee" else Vector3.LEFT)
			bend = 58.0 - rad_to_deg(up.angle_to(along))
		if bend != 0.0:
			skeleton.set_bone_global_pose(bone, Transform3D(Basis(axis, deg_to_rad(bend)) * here.basis, here.origin))
		span[of[0]] = axis
	for of: Array in PARTS:
		var bone := skeleton.find_bone(of[0])
		if bone < 0:
			continue
		var here := skeleton.get_bone_global_pose(bone)
		var tip := _tip(of, here)
		var along := tip - here.origin
		var side: Vector3 = span[of[0]]
		var long := along.length()
		var up := -along / long
		side = (side - up * side.dot(up)).normalized()
		var frame := Basis(side, up, side.cross(up))
		var body := PhysicalBone3D.new()
		body.name = "Kost_" + of[0]
		body.bone_name = of[0]
		body.mass = of[3]
		body.friction = 0.95
		body.bounce = 0.0
		body.linear_damp = 0.12
		body.angular_damp = 1.4
		body.collision_layer = 0
		body.collision_mask = 0
		var place := Transform3D(frame, here.origin + along * 0.5)
		body.body_offset = here.affine_inverse() * place
		body.joint_offset = place.affine_inverse() * Transform3D(frame, here.origin)
		var shape := CollisionShape3D.new()
		var capsule := CapsuleShape3D.new()
		capsule.radius = of[2]
		capsule.height = maxf(long + of[2] * 0.7, of[2] * 2.05)
		shape.shape = capsule
		if of[0] in ["Hips", "UpperChest"]: # таз и грудь шире, чем длиннее
			shape.basis = Basis(Vector3(0, 0, 1), PI * 0.5)
			capsule.height = maxf(0.34 if of[0] == "Hips" else 0.42, of[2] * 2.05)
		body.add_child(shape)
		if of[4] != "root":
			body.joint_type = PhysicalBone3D.JOINT_TYPE_6DOF
			var limit: Vector3 = LIMITS[of[4]]
			for k in 3:
				var letter: String = ["x", "y", "z"][k]
				body.set("joint_constraints/%s/angular_limit_enabled" % letter, true)
				body.set("joint_constraints/%s/angular_limit_upper" % letter, limit[k])
				body.set("joint_constraints/%s/angular_limit_lower" % letter, -limit[k])
				body.set("joint_constraints/%s/angular_damping" % letter, 1.0)
		add_child(body)
		bones[of[0]] = body
	skeleton.reset_bone_poses()
	active = false

func _tip(of: Array, here: Transform3D) -> Vector3:
	if of[1] == "":
		return here.origin + Vector3(0, 0.17, 0.045)
	return _skeleton.get_bone_global_pose(_skeleton.find_bone(of[1])).origin

## Падает. speed — с какой скоростью бежал; bone, at, push — куда и как сильно ударила пуля (Н·с).
func fall(speed: Vector3, bone := "", at := Vector3.ZERO, push := Vector3.ZERO) -> void:
	if falling:
		return
	falling = true
	asleep = false
	time = 0.0
	_still = 0.0
	active = true
	physical_bones_start_simulation()
	for what: String in bones:
		var body: PhysicalBone3D = bones[what]
		body.collision_layer = O4Gun.HIT_LAYER
		body.collision_mask = 1
		PhysicsServer3D.body_set_state(body.get_rid(), PhysicsServer3D.BODY_STATE_CAN_SLEEP, false)
		body.linear_velocity = speed * randf_range(0.85, 1.05)
		body.angular_velocity = Vector3.ZERO
	push_at(bone, at, push)
	set_physics_process(true)

func push_at(bone: String, at: Vector3, push: Vector3) -> void:
	if not falling or asleep or push == Vector3.ZERO:
		return
	var hit := _closest(bone)
	if hit:
		hit.apply_impulse(push * 0.55, at - hit.global_position)
	var chest: PhysicalBone3D = bones.get("UpperChest")
	if chest:
		chest.apply_central_impulse(push * 0.45)

func _closest(bone: String) -> PhysicalBone3D:
	if bones.has(bone):
		return bones[bone]
	return bones.get({"Chest": "UpperChest", "Neck": "Head"}.get(bone, "UpperChest"))

func middle() -> Vector3:
	return bones["Hips"].global_position if falling and bones.has("Hips") else _skeleton.global_position

func _physics_process(delta: float) -> void:
	if not falling or asleep:
		set_physics_process(false)
		return
	time += delta
	var fast := 0.0
	var loose := 1.4 + 5.0 * smoothstep(1.2, 4.0, time) # сначала тело падает свободно, потом мышцы оседают
	for body: PhysicalBone3D in bones.values():
		body.angular_damp = loose
		body.linear_damp = 0.12 + 1.6 * smoothstep(1.6, 4.0, time)
		if body.linear_velocity.length() > 11.0:
			body.linear_velocity = body.linear_velocity.limit_length(11.0)
		if body.angular_velocity.length() > 16.0:
			body.angular_velocity = body.angular_velocity.limit_length(16.0)
		fast = maxf(fast, body.linear_velocity.length() + body.angular_velocity.length() * 0.06)
	_still = _still + delta if fast < 0.16 else 0.0
	if time > 1.2 and _still > 0.45 or time > 7.0:
		freeze()

## Тело улеглось: физика больше не нужна, поза остаётся.
func freeze() -> void:
	if asleep or not falling:
		return
	asleep = true
	var into := _skeleton.global_transform.affine_inverse()
	var poses := {}
	for what: String in bones:
		var body: PhysicalBone3D = bones[what]
		poses[what] = into * body.global_transform * body.body_offset.affine_inverse()
	physical_bones_stop_simulation()
	active = false
	for of: Array in PARTS:
		if poses.has(of[0]):
			_skeleton.set_bone_global_pose(_skeleton.find_bone(of[0]), poses[of[0]])
	for body: PhysicalBone3D in bones.values():
		body.collision_layer = 0
		body.collision_mask = 0

## Встаёт снова: чудовище исчезло и вернётся в другом месте.
func rise() -> void:
	if not falling:
		return
	if not asleep:
		physical_bones_stop_simulation()
		active = false
	falling = false
	asleep = false
	for body: PhysicalBone3D in bones.values():
		body.collision_layer = 0
		body.collision_mask = 0
	_skeleton.reset_bone_poses()
