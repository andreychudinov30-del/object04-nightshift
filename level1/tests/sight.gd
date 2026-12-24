extends SceneTree
## Проверяет, что видно из ключевых точек: труба котельной, окно, ворота архива, автобус, коридор под камерой.
var space: PhysicsDirectSpaceState3D

func _initialize() -> void:
	_run()

func see(a: Vector3, b: Vector3) -> bool:
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(a, b))
	return hit.is_empty() or hit.position.distance_to(b) < 0.35

func share(a: Vector3, targets: Array) -> float:
	var n := 0
	for b in targets:
		n += int(see(a, b))
	return float(n) / targets.size()

func ground(x: float, z: float) -> float:
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, 1.9 + 1.5, z), Vector3(x, -3, z)))
	return hit.position.y if hit else 0.0

func _run() -> void:
	await process_frame
	var scene := "res://level1/tests/blockout.tscn"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("scene="):
			scene = a.trim_prefix("scene=")
	var stage: Node = load(scene).instantiate()
	root.add_child(stage)
	for old in get_nodes_in_group("player"):
		old.free()
	for i in 4:
		await physics_frame
	space = root.world_3d.direct_space_state
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://level1/data/plan.json"))
	var c: Array = plan.chimney
	print("== труба котельной, видимая доля верхней половины")
	for q in [["у дерева", -3, -11], ["двор дома 4", -10, -27], ["двор дома 7", 9, -26], ["дорога", 1.6, -46], ["дорога у дома 8", -2.2, -70], ["въезд в квартал", 0, -97], ["улица", -1.6, -112], ["у автобуса", -3.4, -140], ["технический двор", 1.8, -187], ["у ворот архива", 6, -203], ["задний двор", 40, -150]]:
		var eye := Vector3(q[1], ground(q[1], q[2]) + 1.65, q[2])
		var top: Array = []
		for i in 12:
			top.append(Vector3(c[0], c[2] * (0.5 + 0.5 * i / 11.0), c[1]))
		print("  %-20s %.2f" % [q[0], share(eye, top)])
	var window: Array = []
	var home := Transform3D(Basis(Vector3.UP, deg_to_rad(-65)), Vector3(15.5, ground(15.5, -57.5), -47.5))
	for ix in 5:
		for iy in 4:
			window.append(home * Vector3(lerpf(-0.4, 0.4, ix / 4.0), lerpf(1.6, 2.7, iy / 3.0), 4.55))
	print("== освещённое окно дома 9, доля площади")
	for q in [["с дороги, z=-38", 1.8, -38], ["с дороги, z=-44", 1.6, -44], ["с дороги, z=-50", 0.8, -50], ["щель в заборе", 9.72, -37.6], ["левее щели", 8.9, -37.2], ["правее щели", 11.0, -37.2], ["у крыльца дома 7", 14, -25]]:
		print("  %-20s %.2f" % [q[0], share(Vector3(q[1], ground(q[1], q[2]) + (1.45 if "щель в" in q[0] else 1.65), q[2]), window)])
	var gates: Array = []
	for ix in 7:
		for iy in 4:
			gates.append(Vector3(lerpf(4.8, 11.2, ix / 6.0), lerpf(0.5, 4.0, iy / 3.0), -205.6))
	print("== ворота архива")
	for q in [["нижняя площадка", 25.0, 1.8, -155.0], ["верхняя площадка", 25.0, 4.8, -155.0], ["из арки", -1, 0, -171], ["въезд во двор", 0, 0, -177], ["дыра в сетке", 32.3, 0, -176]]:
		print("  %-20s %.2f" % [q[0], share(Vector3(q[1], q[2] + 1.65, q[3]), gates)])
	print("== автобус из комнаты 14: %.2f" % share(Vector3(14.8, 4.95, -131), [Vector3(3.4, 2.8, -133.5), Vector3(4.2, 2.8, -129), Vector3(2.8, 2.8, -138)]))
	print("== арка от въезда в квартал: %.2f" % share(Vector3(0, 1.65, -97), [Vector3(-1, 1.5, -165), Vector3(-1, 4, -165), Vector3(-3, 3, -165)]))
	var cam: Dictionary = {}
	for m in plan.marks:
		if m.name == "CAM01_Corridor":
			cam = m
	var way: Array = []
	for i in 14:
		way.append(Vector3(-14.0 + i * 3.0, -7.0 + 1.2, -235.4))
	print("== коридор с камеры диспетчерской: %.2f" % share(Vector3(cam.p[0], cam.p[1], cam.p[2]), way))
	quit()
