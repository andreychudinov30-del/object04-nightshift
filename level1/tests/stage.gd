extends Node3D
## Студия для проверки моделей: models=имя@x,z,yaw;имя@... из res://level1/models
func _ready() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var mat := ProceduralSkyMaterial.new()
	mat.sky_top_color = Color(0.24, 0.3, 0.4)
	mat.sky_horizon_color = Color(0.42, 0.45, 0.5)
	mat.ground_horizon_color = Color(0.2, 0.2, 0.2)
	mat.ground_bottom_color = Color(0.06, 0.055, 0.05)
	sky.sky_material = mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.background_energy_multiplier = 0.75
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.ssao_enabled = true
	env.ssr_enabled = true
	env.glow_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 40, 0)
	sun.light_color = Color(0.8, 0.87, 1.0)
	sun.light_energy = 0.7
	sun.shadow_enabled = true
	add_child(sun)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(200, 200)
	ground.mesh = plane
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.13, 0.12, 0.1)
	ground.material_override = gm
	add_child(ground)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("models="):
			for q in a.trim_prefix("models=").split(";"):
				var n := q.split("@")
				var node: Node3D = load("res://level1/models/%s.glb" % n[0]).instantiate()
				var at := n[1].split_floats(",")
				node.position = Vector3(at[0], at[3] if at.size() > 3 else 0.0, at[1])
				node.rotation_degrees.y = at[2]
				add_child(node)
