class_name O4TorchHand
extends O4GunHand
## Рука с фонариком. Фонарь остаётся там, где его ведёт анимация, а кисть берёт его естественным хватом:
## ладонь снизу и сбоку, пальцы обхватывают корпус, большой палец лежит на кнопке.

static var roll := 90.0 ## поворот кисти вокруг фонаря, градусы: 0 — ладонь наружу, 60 — снизу, 150 — слева
static var slant := 44.0 ## угол между корпусом и направлением пальцев: меньше — запястье дальше за фонарём
static var slide := -0.02 ## где на корпусе середина ладони, м от центра
static var depth := 0.034 ## ось фонаря перед ладонью, м
static var across := Vector2(0.002, 0.078) ## где ось фонаря пересекает ладонь: поперёк и вдоль, м
static var body := 0.0165 ## радиус корпуса, м
static var drift := 12.0 ## пальцы чуть разворачиваются поперёк корпуса, градусы
static var fore := Vector3(-0.42, 0.42, -0.80) ## откуда приходит предплечье: от локтя к кисти, в пространстве камеры
static var thumb_spot := Vector3(0.002, 0.052, 0.0275) ## где лежит подушечка большого пальца, в пространстве фонаря
const THICK := {"Index": 0.0085, "Middle": 0.0088, "Ring": 0.0084, "Little": 0.0074} ## половина толщины пальца
var hold := Transform3D.IDENTITY ## кисть относительно фонаря
var player: AnimationPlayer ## чтобы знать, спокойна ли рука: в жестах фонарь не должен крутиться вместе с анимацией
var lamp := Transform3D.IDENTITY ## где фонарь на самом деле, в пространстве скелета
var held := false
var _calm := Transform3D.IDENTITY ## где фонарь относительно глаз, когда рука спокойна
var _pose := {} ## направления фаланг относительно кисти
var _ready_pose := false

func _process_modification_with_delta(delta: float) -> void:
	var sk := get_skeleton()
	var prop := _bone("PropRight")
	var head := sk.get_bone_global_pose(_bone("CameraFP")).orthonormalized()
	var seen := head.affine_inverse() * sk.get_bone_global_pose(prop).orthonormalized()
	if not _ready_pose:
		build()
		_calm = seen
	if player == null or player.assigned_animation == "fp_idle":
		_calm = _calm.interpolate_with(seen, 1.0 - exp(-5.0 * delta))
	lamp = head * _calm
	held = true
	_lay("Right", lamp * hold, (head.basis * Basis(Vector3.RIGHT, PI * 0.5) * fore).normalized())
	var now := sk.get_bone_global_pose(_bone("RightHand"))
	for part: String in _pose:
		_point("Right" + part, (now.basis * (_pose[part] as Vector3)).normalized())
	sk.set_bone_global_pose(prop, lamp) # фонарь стоит, где стоял: свет и луч не сдвигаются

## Считает хват один раз: положение кисти и сгиб каждого пальца вокруг корпуса.
func build() -> void:
	_ready_pose = true
	var a := deg_to_rad(roll)
	var b := deg_to_rad(slant)
	var side := Vector3(-sin(a), 0, cos(a)) # фонарь: X — вправо, Y — вперёд, Z — вверх
	var fingers := Vector3.UP * cos(b) + side * sin(b)
	var thumb := Vector3.UP * sin(b) - side * cos(b)
	var face := Vector3.UP.cross(side) # куда смотрит ладонь
	hold.basis = Basis(-thumb, fingers, -face).orthonormalized()
	hold.origin = Vector3(0, slide, 0) - hold.basis * Vector3(across.x, across.y, -depth)
	var tube := hold.affine_inverse() # фонарь в пространстве кисти
	var axis := tube.basis.y.normalized()
	var sk := get_skeleton()
	var hand := sk.get_bone_global_rest(_bone("RightHand")).affine_inverse()
	for finger: String in THICK:
		var at := (hand * sk.get_bone_global_rest(_bone("Right%sProximal" % finger))).origin
		var way := (hand * sk.get_bone_global_rest(_bone("Right%sProximal" % finger))).basis.y.normalized()
		way = way.rotated(Vector3.BACK, -deg_to_rad(drift)).normalized()
		var hinge := way.cross(Vector3(0, 0, -1)).normalized() # вокруг этой оси палец сгибается к ладони
		var bent := 0.0
		for bone: String in ["Proximal", "Intermediate", "Distal"]:
			var next: String = {"Proximal": "Intermediate", "Intermediate": "Distal", "Distal": ""}[bone]
			var long: float = sk.get_bone_rest(_bone("Right%s%s" % [finger, next])).origin.length() if next != "" else 0.024
			var best := bent
			for step in 100: # сгибаем, пока конец фаланги не ляжет на корпус
				var turn := bent + deg_to_rad(step * 1.0)
				var tip := at + way.rotated(hinge, turn) * long
				if _gap(tip, tube.origin, axis) < THICK[finger] or _gap(at + way.rotated(hinge, turn) * long * 0.55, tube.origin, axis) < THICK[finger] - 0.002:
					break
				best = turn
			bent = best
			var dir := way.rotated(hinge, bent)
			_pose[finger + bone] = dir
			at += dir * long
	# большой палец: три кости дотягиваются до кнопки
	var root := (hand * sk.get_bone_global_rest(_bone("RightThumbMetacarpal"))).origin
	var l1 := sk.get_bone_rest(_bone("RightThumbProximal")).origin.length()
	var l2 := sk.get_bone_rest(_bone("RightThumbDistal")).origin.length()
	var spot := tube * thumb_spot
	var up := (tube.basis * Vector3(thumb_spot.x, 0, thumb_spot.z)).normalized()
	var last := (tube.basis * Vector3(-0.35, 0.93, -0.10)).normalized() # последняя фаланга лежит вдоль корпуса
	var knuckle := spot - last * 0.017 + up * 0.002 # сустав перед подушечкой
	var out := (hand * sk.get_bone_global_rest(_bone("RightThumbProximal"))).origin
	var bow := (out - root).normalized() + up * 0.35
	for i in 12: # две первые кости: подтягиваем цепочку к суставу
		out = knuckle + (out + bow * 0.004 - knuckle).normalized() * l2
		out = root + (out - root).normalized() * l1
	_pose["ThumbMetacarpal"] = (out - root).normalized()
	_pose["ThumbProximal"] = (knuckle - out).normalized()
	_pose["ThumbDistal"] = last

## Кладёт руку так, чтобы предплечье пришло в кисть с нужной стороны. Плечо при этом сдвигается, но оно всегда за кадром.
func _lay(side_name: String, goal: Transform3D, way: Vector3) -> void:
	var sk := get_skeleton()
	var upper := _bone(side_name + "UpperArm")
	var lower := _bone(side_name + "LowerArm")
	var a := sk.get_bone_global_pose(upper)
	var l1 := sk.get_bone_rest(lower).origin.length()
	var bend := goal.origin - way * sk.get_bone_rest(_bone(side_name + "Hand")).origin.length() # локоть
	var up := (bend - a.origin).normalized()
	a.basis = Basis(Quaternion(a.basis.y.normalized(), up)) * a.basis
	a.origin = bend - up * l1
	sk.set_bone_global_pose(upper, a)
	var b := sk.get_bone_global_pose(lower)
	b.basis = Basis(Quaternion(b.basis.y.normalized(), way)) * b.basis
	b.origin = bend
	_turn_wrist(side_name, b, Transform3D(goal.basis.orthonormalized(), goal.origin))

## Расстояние от точки до поверхности фонаря: корпус ровный, у кнопки и головки он толще.
func _gap(p: Vector3, on: Vector3, axis: Vector3) -> float:
	var v := p - on
	var y := v.dot(axis)
	return (v - axis * y).length() - (body + 0.004 * smoothstep(0.030, 0.042, y) + 0.005 * smoothstep(0.068, 0.082, y))
