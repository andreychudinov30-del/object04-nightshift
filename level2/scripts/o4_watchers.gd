class_name O4Watchers
extends Node
## Статуи и снеговики поворачиваются к игроку, только пока он на них не смотрит. creep — ещё и подходят, м за раз.

var player: O4Player
var list: Array[Node3D] = []
var creep := 0.0
var moved := 0 ## сколько раз кто-то сдвинулся
var _turn := 0
var _rest := {}

func _physics_process(delta: float) -> void:
	if player == null or list.is_empty() or player.held:
		return
	_turn = (_turn + 1) % list.size()
	var who := list[_turn]
	if not is_instance_valid(who):
		list.remove_at(_turn)
		return
	_rest[who] = float(_rest.get(who, 0.0)) - delta * list.size()
	var to := (player.global_position - who.global_position) * Vector3(1, 0, 1)
	var far := to.length()
	if far < 2.6 or far > 42.0 or _rest[who] > 0.0 or _seen(who):
		return
	var yaw := atan2(to.x, to.z)
	var off := absf(angle_difference(who.rotation.y, yaw))
	if creep > 0.0 and far > 4.5:
		who.global_position += to.normalized() * minf(creep, far - 4.0)
		O4Audio.at(who, "shag_snow_%d" % randi_range(1, 4), 7.0, 2.0, 0.7)
		_rest[who] = randf_range(1.6, 3.6)
		moved += 1
	elif off < 0.22:
		return
	who.rotation.y = yaw
	if creep <= 0.0:
		_rest[who] = randf_range(0.4, 1.4)
		moved += 1
		if far < 9.0:
			O4Audio.at(who, "shag_snow_%d" % randi_range(1, 4), 2.0, -16.0, 0.6)

func _seen(who: Node3D) -> bool:
	var eye := player.camera.global_position
	var head := who.global_position + Vector3.UP * 1.3
	var to := head - eye
	if (-player.camera.global_basis.z).dot(to.normalized()) < 0.42:
		return false
	return player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye, head, 1, [player.get_rid()])).is_empty()
