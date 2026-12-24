extends SceneTree
## Проходит маршруты от первого лица: идёт к точкам, открывает двери, запускает генератор.
## godot --headless --fixed-fps 60 --path . -s res://level1/tests/walk.gd -- scene=res://level1/tests/blockout.tscn route=street
var player: O4Player
var stage: Node

func _initialize() -> void:
	_run()

func _arg(key: String, other: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(key + "="):
			return a.trim_prefix(key + "=")
	return other

func _run() -> void:
	await process_frame
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://level1/data/plan.json"))
	stage = load(_arg("scene", "res://level1/tests/blockout.tscn")).instantiate()
	root.add_child(stage)
	for old in get_nodes_in_group("player"):
		old.free()
	var director := stage.get_node_or_null("Director") as O4Director
	if director:
		director.staged.connect(func(point: String, state: String) -> void:
			print("EVENT %s %s, игрок %s" % [point, state, player.global_position.snappedf(0.1) if player else Vector3.ZERO]))
	player = load("res://level1/player.tscn").instantiate()
	player.scripted = true
	player.use_arms = false
	root.add_child(player)
	var name := _arg("route", "street")
	var points: Array = plan.routes[name] if plan.routes.has(name) else plan.optional[name]
	var from := int(_arg("from", "0"))
	var y := float(_arg("y", "1.8"))
	player.global_position = Vector3(points[from][0], y, points[from][1])
	for i in 30:
		await physics_frame
	var bad := 0
	var total := 0.0
	var length := 0.0
	var trace: Array = []
	for i in range(from + 1, points.size()):
		var goal := Vector2(points[i][0], points[i][1])
		var t := 0.0
		var last := player.global_position
		var still := 0.0
		var ok := false
		while t < 60.0:
			var here := Vector2(player.global_position.x, player.global_position.z)
			if here.distance_to(goal) < 0.22:
				ok = true
				break
			var d := goal - here
			player.rotation.y = lerp_angle(player.rotation.y, atan2(-d.x, -d.y), 0.25)
			player.wish = Vector2(0, -clampf(d.length() * 2.0, 0.35, 1.0))
			await physics_frame
			t += 1.0 / 60.0
			length += player.global_position.distance_to(last)
			still = still + 1.0 / 60.0 if player.global_position.distance_to(last) < 0.004 else 0.0
			last = player.global_position
			if still > 0.35: # упёрлись: пробуем нажать «взаимодействовать»
				var used := false
				for p in [0.0, -0.35, 0.3]:
					player.pitch = p
					await physics_frame
					await physics_frame
					if player.target and player.target.has_method("wants_use") and player.target.wants_use():
						player.use()
						used = true
						break
				player.pitch = 0.0
				still = 0.0
				if used:
					player.wish = Vector2(0, 0.6)
					for k in 26:
						await physics_frame
					player.wish = Vector2.ZERO
					for k in 80:
						await physics_frame
				elif t > 6.0:
					break
		total += t
		if points[i].size() > 2 and ok: # рычаг или генератор: осмотреться и нажать
			player.wish = Vector2.ZERO
			var pressed := false
			for turn in 24:
				player.rotation.y = turn * TAU / 24.0
				for p in [-0.1, -0.45]:
					player.pitch = p
					await physics_frame
					await physics_frame
					if player.target and not player.target is O4Door and player.target.has_method("wants_use") and player.target.wants_use():
						player.use()
						pressed = true
						break
				if pressed:
					break
			player.pitch = 0.0
			print("USE %s #%d %s" % [name, i, "ok" if pressed else "НЕЧЕГО НАЖАТЬ"])
			for again in 3:
				for k in 480 if pressed else 1:
					await physics_frame
				var motor := get_first_node_in_group("generator") as O4Generator
				if motor == null or not motor.wants_use() or motor.global_position.distance_to(player.global_position) > 2.6:
					break
				motor.interact(player) # дизель схватывает не с первого раза
		trace.append([snappedf(player.global_position.x, 0.01), snappedf(player.global_position.y, 0.01), snappedf(player.global_position.z, 0.01)])
		if not ok:
			bad += 1
			var hit: Array = []
			for c in player.get_slide_collision_count():
				var k := player.get_slide_collision(c)
				if k.get_normal().y < 0.6:
					hit.append("%s %s" % [k.get_collider().get_parent().name if k.get_collider().name == "Leaf" else k.get_collider().name, k.get_position().snappedf(0.05)])
			print("STUCK %s #%d -> %s at %s  %s" % [name, i, goal, player.global_position.snappedf(0.05), hit])
			player.global_position = Vector3(goal.x, player.global_position.y + 0.3, goal.y)
			for k in 20:
				await physics_frame
	print("ROUTE %s points %d stuck %d time %.0f s length %.0f m end %s" % [name, points.size(), bad, total, length, player.global_position.snappedf(0.1)])
	if _arg("trace", "") != "":
		var file := FileAccess.open(_arg("trace", ""), FileAccess.WRITE)
		file.store_string(JSON.stringify(trace))
	quit(bad)
