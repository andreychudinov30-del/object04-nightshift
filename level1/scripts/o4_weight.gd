extends SkeletonModifier3D
## Вес чудовища поверх анимации: корпус валится вперёд на разгоне, кренится в повороте, руки и голова запаздывают,
## грудь дышит, а голова ведёт за игроком. Сами модели и анимации не меняются.

const STIFF := 62.0
const DAMP := 10.5
const NAMES: Array[String] = ["Hips", "Spine", "Chest", "UpperChest", "Neck", "Head", "LeftShoulder", "RightShoulder", "LeftUpperArm", "RightUpperArm", "LeftLowerArm", "RightLowerArm"]
## кость: наклон корпуса, запаздывание, взгляд, дыхание
const SHARE := {
	"Hips": [0.22, 0.0, 0.0, 0.0], "Spine": [0.34, 0.0, 0.05, 0.25], "Chest": [0.30, 0.0, 0.10, 0.45], "UpperChest": [0.14, 0.0, 0.10, 0.6],
	"Neck": [-0.25, 0.10, 0.30, -0.5], "Head": [-0.30, 0.18, 0.45, -0.5],
	"LeftShoulder": [0.0, 0.10, 0.0, 0.5], "RightShoulder": [0.0, 0.10, 0.0, 0.5],
	"LeftUpperArm": [-0.15, 0.55, 0.0, 0.0], "RightUpperArm": [-0.15, 0.55, 0.0, 0.0], "LeftLowerArm": [0.0, 0.40, 0.0, 0.0], "RightLowerArm": [0.0, 0.40, 0.0, 0.0],
}
var beast: O4Monster
var _bones: Array = []
var _lean := Vector2.ZERO ## вперёд, вбок
var _lean_speed := Vector2.ZERO
var _late := Vector2.ZERO ## руки догоняют корпус позже
var _late_speed := Vector2.ZERO
var _gaze := Vector2.ZERO ## поворот головы, рад
var _speed := Vector3.ZERO
var _yaw := 0.0
var _puff := 0.0 ## запыхался
var _time := 0.0

func setup(who: O4Monster, skeleton: Skeleton3D) -> void:
	beast = who
	_time = randf() * 9.0
	_yaw = beast.rotation.y
	for what in NAMES:
		var bone := skeleton.find_bone(what)
		if bone >= 0:
			_bones.append([bone, SHARE[what]])

func _process_modification_with_delta(delta: float) -> void:
	var skeleton := get_skeleton()
	if skeleton == null or beast == null or delta <= 0.0 or not beast.visible or beast.state in ["dead", "fallen"]:
		return
	delta = minf(delta, 0.05)
	_time += delta
	var side := beast.global_basis.orthonormalized()
	var now: Vector3 = beast.pace()
	var push := (now - _speed) / delta
	_speed = _speed.lerp(now, 1.0 - exp(-9.0 * delta))
	var spin := clampf(wrapf(beast.rotation.y - _yaw, -PI, PI) / delta, -5.0, 5.0)
	_yaw = beast.rotation.y
	var fast := now.length()
	# валится туда, куда разгоняется, и внутрь поворота
	var goal := Vector2(clampf(push.dot(side.z) * 0.012, -0.20, 0.22) + fast * 0.012, clampf(spin * (0.05 + fast * 0.028), -0.24, 0.24))
	var parts := maxi(1, ceili(delta / 0.01))
	var bit := delta / parts
	for i in parts:
		_lean_speed += ((goal - _lean) * STIFF - _lean_speed * DAMP) * bit
		_lean += _lean_speed * bit
		_late_speed += ((_lean - _late) * 34.0 - _late_speed * 5.0) * bit
		_late += _late_speed * bit
	_puff = move_toward(_puff, clampf(fast / 3.5, 0.0, 1.0), delta * (0.5 if fast > 2.0 else 0.12))
	var breath := sin(_time * lerpf(1.5, 5.2, _puff)) * lerpf(0.022, 0.050, _puff)
	_look(delta, side)
	var into := skeleton.global_basis.orthonormalized().inverse()
	var across := into * side.x
	var up := into * side.y
	var ahead := into * side.z
	var swing := _late - _lean
	for pair: Array in _bones:
		var k: Array = pair[1]
		var tilt: float = _lean.x * k[0] + swing.x * k[1] * 2.2 - breath * k[3] - _gaze.y * k[2]
		var roll: float = _lean.y * k[0] + swing.y * k[1] * 2.2
		var turn: Vector3 = across * tilt - ahead * roll + up * (_gaze.x * k[2])
		var angle := turn.length()
		if angle > 0.0004:
			var pose := skeleton.get_bone_global_pose(pair[0])
			pose.basis = Basis(turn / angle, angle) * pose.basis
			skeleton.set_bone_global_pose(pair[0], pose)

## Голова ведёт за игроком, когда чудовище о нём знает.
func _look(delta: float, side: Basis) -> void:
	var goal := Vector2.ZERO
	if beast.player and beast.hunting() and beast.to_player() < 16.0:
		var to := side.inverse() * (beast.player.camera.global_position - beast.eyes())
		var yaw := atan2(to.x, to.z)
		if absf(yaw) < 1.9:
			goal = Vector2(clampf(yaw, -1.05, 1.05), clampf(atan2(to.y, Vector2(to.x, to.z).length()), -0.45, 0.45) * 0.6)
	_gaze = _gaze.lerp(goal, 1.0 - exp(-4.5 * delta))
