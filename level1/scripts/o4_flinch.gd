class_name O4Flinch
extends SkeletonModifier3D
## Вздрагивание от пули поверх любой анимации: кости отклоняются туда, куда ударило, и возвращаются как на пружине.

const STIFF := 175.0
const DAMP := 14.5
## Кость, куда попали -> какие кости и насколько сильно откликаются. Минус — запаздывают и мотаются навстречу.
const ECHO := {
	"Head": {"Spine": 0.12, "Chest": 0.2, "Neck": 0.75, "Head": 1.0, "LeftUpperArm": -0.35, "RightUpperArm": -0.35},
	"Chest": {"Hips": 0.14, "Spine": 0.42, "Chest": 0.62, "UpperChest": 0.45, "Neck": -0.45, "Head": -0.6, "LeftUpperArm": -0.8, "RightUpperArm": -0.8, "LeftLowerArm": -0.5, "RightLowerArm": -0.5},
	"Hips": {"Hips": -0.32, "Spine": -0.5, "Chest": -0.3, "Head": 0.35, "LeftUpperArm": 0.4, "RightUpperArm": 0.4, "LeftUpperLeg": 0.45, "RightUpperLeg": 0.45},
	"Arm": {"Chest": 0.2, "UpperChest": 0.25, "Head": -0.2},
	"Leg": {"Hips": -0.22, "Spine": -0.38, "Chest": -0.2, "Head": 0.25, "LeftUpperArm": 0.5, "RightUpperArm": 0.5},
}
var _bones: Array = [] ## [номер кости, имя], родители раньше детей
var _turn := {} ## имя -> отклонение: ось на угол
var _spin := {} ## имя -> скорость отклонения

func setup(skeleton: Skeleton3D) -> void:
	for what: String in ["Hips", "Spine", "Chest", "UpperChest", "Neck", "Head", "LeftUpperArm", "RightUpperArm", "LeftLowerArm", "RightLowerArm", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg"]:
		var bone := skeleton.find_bone(what)
		if bone >= 0:
			_bones.append([bone, what])
			_turn[what] = Vector3.ZERO
			_spin[what] = Vector3.ZERO
	active = false

## bone — куда попали, along — куда летела пуля (мир), power — 1 для обычного попадания.
func kick(bone: String, along: Vector3, power := 1.0) -> void:
	var skeleton := get_skeleton()
	if skeleton == null:
		return
	var way := (skeleton.global_basis.inverse() * along).normalized()
	var axis := Vector3.UP.cross(way)
	if axis.length() < 0.05:
		axis = Vector3.RIGHT
	axis = axis.normalized()
	var group := "Leg" if bone.contains("Leg") or bone.contains("Foot") else ("Arm" if bone.contains("Arm") or bone.contains("Hand") else ("Hips" if bone in ["Hips", "Spine"] else ("Head" if bone in ["Head", "Neck"] else "Chest")))
	var echo: Dictionary = ECHO[group]
	for what: String in echo:
		if _spin.has(what):
			_spin[what] += axis * float(echo[what]) * 9.5 * power
	if group in ["Arm", "Leg"] and _spin.has(bone): # висящая рука или нога мотнётся в другую сторону от корпуса
		_spin[bone] -= axis * 15.0 * power
		for what in ["Chest", "Hips"]: # и слегка развернёт тело
			_spin[what] += Vector3.UP * (3.4 if bone.begins_with("Left") else -3.4) * signf(way.z + 0.001) * -power
	_spin["Head"] += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 1.6 * power
	active = true

func _process_modification_with_delta(delta: float) -> void:
	var skeleton := get_skeleton()
	if skeleton == null:
		return
	var parts := clampi(ceili(delta / 0.008), 1, 8)
	var bit := minf(delta, 0.06) / parts
	var left := 0.0
	for pair: Array in _bones:
		var what: String = pair[1]
		var turn: Vector3 = _turn[what]
		var spin: Vector3 = _spin[what]
		for i in parts:
			spin += (-turn * STIFF - spin * DAMP) * bit
			turn += spin * bit
		turn = turn.limit_length(1.1)
		_turn[what] = turn
		_spin[what] = spin
		left = maxf(left, turn.length() + spin.length() * 0.05)
		var angle := turn.length()
		if angle > 0.0005:
			var pose := skeleton.get_bone_global_pose(pair[0])
			pose.basis = Basis(turn / angle, angle) * pose.basis
			skeleton.set_bone_global_pose(pair[0], pose)
	if left < 0.002:
		active = false
