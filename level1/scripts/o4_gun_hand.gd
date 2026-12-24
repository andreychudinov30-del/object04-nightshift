class_name O4GunHand
extends SkeletonModifier3D
## Рука с пистолетом: ставит кисть в заданную точку поверх анимации, сгибает локоть и смыкает пальцы на рукоятке.

var weight := 0.0
var grip := Transform3D.IDENTITY ## где должна быть кисть, в пространстве скелета
var pole := Vector3(0.55, -0.9, -0.35) ## куда смотрит локоть, в пространстве скелета
var trigger := 0.0 ## 0 — палец на скобе, 1 — спуск выжат
## Куда смотрит каждая фаланга, в пространстве пистолета (зеркальном: рукоятка в левой руке).
const FINGERS := {
	"ThumbMetacarpal": Vector3(0.71, 0.135, -0.69), "ThumbProximal": Vector3(0.36, 0.125, -0.925), "ThumbDistal": Vector3(0.0, 0.20, -0.98),
	"IndexProximal": Vector3(0.175, 0.23, -0.956), "IndexIntermediate": Vector3(0.36, 0.08, -0.93), "IndexDistal": Vector3(0.95, 0.0, -0.32),
	"MiddleProximal": Vector3(0.45, 0.05, -0.89), "MiddleIntermediate": Vector3(0.97, 0.0, 0.25), "MiddleDistal": Vector3(0.55, 0.0, 0.84),
	"RingProximal": Vector3(0.41, 0.06, -0.91), "RingIntermediate": Vector3(0.98, 0.0, 0.20), "RingDistal": Vector3(0.62, 0.0, 0.78),
	"LittleProximal": Vector3(0.38, -0.28, -0.88), "LittleIntermediate": Vector3(0.95, -0.10, 0.20), "LittleDistal": Vector3(0.70, 0.0, 0.71)}
const PRESSED := {"IndexIntermediate": Vector3(0.44, 0.05, -0.89), "IndexDistal": Vector3(0.98, 0.0, -0.05)} ## спуск выжат
var _id := {}

func _bone(what: String) -> int:
	if not _id.has(what):
		_id[what] = get_skeleton().find_bone(what)
	return _id[what]

func _process_modification_with_delta(_delta: float) -> void:
	if weight < 0.001:
		return
	var goal := get_skeleton().get_bone_global_pose(_bone("LeftHand")).interpolate_with(grip, weight)
	_reach("Left", goal, pole)
	var gun := (goal.basis * O4Gun.PALM.basis.inverse()).orthonormalized()
	for part: String in FINGERS:
		var way: Vector3 = FINGERS[part]
		if PRESSED.has(part):
			way = way.lerp(PRESSED[part], trigger)
		_point("Left" + part, (gun * way).normalized())

## Поворачивает фалангу из покоя так, чтобы она смотрела в нужную сторону: складки кожи остаются на месте.
func _point(what: String, way: Vector3) -> void:
	var sk := get_skeleton()
	var id := _bone(what)
	sk.set_bone_pose_rotation(id, sk.get_bone_rest(id).basis.get_rotation_quaternion())
	var pose := sk.get_bone_global_pose(id)
	pose.basis = Basis(Quaternion(pose.basis.y.normalized(), way)) * pose.basis
	sk.set_bone_global_pose(id, pose)

## Ставит кисть в goal: сгибает локоть в сторону elbow_way.
func _reach(side_name: String, goal: Transform3D, elbow_way: Vector3) -> void:
	var sk := get_skeleton()
	var upper := _bone(side_name + "UpperArm")
	var lower := _bone(side_name + "LowerArm")
	var hand := _bone(side_name + "Hand")
	var a := sk.get_bone_global_pose(upper)
	var l1 := sk.get_bone_rest(lower).origin.length()
	var l2 := sk.get_bone_rest(hand).origin.length()
	var to := goal.origin - a.origin
	var d := clampf(to.length(), absf(l1 - l2) + 0.03, (l1 + l2) * 0.998)
	var u := to.normalized()
	var along := (l1 * l1 - l2 * l2 + d * d) / (2.0 * d)
	var out := sqrt(maxf(l1 * l1 - along * along, 0.0))
	var side := (elbow_way - u * elbow_way.dot(u)).normalized()
	var elbow := a.origin + u * along + side * out
	var wrist := a.origin + u * d
	a.basis = Basis(Quaternion(a.basis.y.normalized(), (elbow - a.origin).normalized())) * a.basis
	sk.set_bone_global_pose(upper, a)
	var b := sk.get_bone_global_pose(lower)
	var axis := (wrist - elbow).normalized()
	b.basis = Basis(Quaternion(b.basis.y.normalized(), axis)) * b.basis
	b.origin = elbow
	_turn_wrist(side_name, b, Transform3D(goal.basis.orthonormalized(), wrist))

## Поворот кисти целиком берёт на себя предплечье: треть у локтя, остальное у запястья. Само запястье только сгибается.
func _turn_wrist(side_name: String, b: Transform3D, goal: Transform3D) -> void:
	var sk := get_skeleton()
	var hand := _bone(side_name + "Hand")
	var axis := b.basis.y.normalized()
	var calm := (b.basis * sk.get_bone_rest(hand).basis).x # куда смотрела бы кисть без поворота
	var x0 := (calm - axis * calm.dot(axis)).normalized()
	var x1 := (goal.basis.x - axis * goal.basis.x.dot(axis)).normalized()
	var twist := atan2(x0.cross(x1).dot(axis), x0.dot(x1))
	b.basis = Basis(axis, twist * 0.35) * b.basis
	sk.set_bone_global_pose(_bone(side_name + "LowerArm"), b)
	var helper := _bone(side_name + "LowerArmTwist")
	if helper >= 0:
		sk.set_bone_pose_rotation(helper, (sk.get_bone_rest(helper).basis * Basis(Vector3.UP, twist * 0.65)).get_rotation_quaternion())
	sk.set_bone_global_pose(hand, goal)
