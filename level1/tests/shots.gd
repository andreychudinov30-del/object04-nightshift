extends SceneTree
## Снимки с точек: godot --path . -s res://level1/tests/shots.gd -- scene=... shots=список.json
## [{name, eye:[x,z] или [x,y,z], look:[x,y,z], torch, power, fov, frames, open:[двери], hide:[узлы], who, out}]

func _initialize() -> void:
	_run()

func _run() -> void:
	await process_frame
	O4Lamp.instant = true
	var scene := "res://level1/tests/blockout.tscn"
	var list := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("scene="):
			scene = a.trim_prefix("scene=")
		elif a.begins_with("shots="):
			list = a.trim_prefix("shots=")
	var stage: Node = load(scene).instantiate()
	root.add_child(stage)
	for old in get_nodes_in_group("player"):
		old.queue_free()
	var rig := Node3D.new()
	root.add_child(rig)
	var camera := Camera3D.new()
	camera.near = 0.04
	camera.far = 420.0
	rig.add_child(camera)
	var torch := SpotLight3D.new()
	torch.light_energy = 19.0
	torch.light_color = Color(1.0, 0.95, 0.86)
	torch.spot_range = 24.0
	torch.spot_angle = 27.0
	torch.spot_angle_attenuation = 3.0
	torch.spot_attenuation = 0.6
	torch.light_volumetric_fog_energy = 0.3
	torch.shadow_enabled = true
	torch.position = Vector3(0.2, -0.25, -0.1)
	camera.add_child(torch)
	var spill := SpotLight3D.new()
	spill.light_color = torch.light_color
	spill.light_energy = 1.4
	spill.light_volumetric_fog_energy = 0.0
	spill.spot_range = 9.0
	spill.spot_angle = 58.0
	spill.spot_angle_attenuation = 0.7
	spill.light_specular = 0.4
	torch.add_child(spill)
	camera.make_current()
	for i in 3:
		await physics_frame
	var space := root.world_3d.direct_space_state
	var powered := false
	for q in JSON.parse_string(FileAccess.get_file_as_string(list)):
		root.size = Vector2i(q.get("size", [1280, 720])[0], q.get("size", [1280, 720])[1])
		var e: Array = q.eye
		var eye := Vector3(e[0], 0, e[-1])
		if e.size() == 3:
			eye.y = e[1]
		else:
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(e[0], 3.4, e[1]), Vector3(e[0], -5, e[1])))
			eye.y = (hit.position.y if hit else 0.0) + 1.69
		camera.position = eye
		camera.fov = q.get("fov", 72.0)
		camera.look_at(Vector3(q.look[0], q.look[1], q.look[2]))
		torch.visible = q.get("torch", false)
		torch.light_energy = 19.0 * O4Player.torch_share(q.get("near", 11.0)) # near — расстояние до персонажа в луче
		if q.get("power", false) and not powered:
			powered = true
			for node in get_nodes_in_group("powered"):
				node.set_power(true)
		for d in q.get("open", []):
			var door := stage.find_child("Door_" + d, true, false)
			if door:
				door._set_angle(95.0)
		if stage.has_method("teleported"):
			stage.teleported(eye)
		if stage.has_method("preview_event"):
			stage.preview_event(q.get("who", ""))
		var environment: Environment = root.world_3d.environment
		var kept := {}
		for key in q.get("env", {}): # проверка: снимок с другими настройками окружения
			kept[key] = environment.get(key)
			environment.set(key, q.env[key])
		var hidden: Array[Node] = []
		for pattern in q.get("hide", []): # проверка: снимок без части моделей
			for node in stage.find_children(pattern, "Node3D", true, false):
				if node.visible:
					node.visible = false
					hidden.append(node)
		for i in int(q.get("frames", 6)):
			await process_frame
		root.get_texture().get_image().save_png(q.out)
		print("SHOT ", q.out)
		for key in kept:
			environment.set(key, kept[key])
		for node in hidden:
			node.visible = true
	quit()
