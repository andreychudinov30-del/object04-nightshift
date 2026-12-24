@tool
extends EditorScenePostImport
## Модели карты: материалы берутся по имени из res://level1/materials, настройки узлов — из полей extras.
## far — дальность видимости в метрах, shadow=0 — не отбрасывает тень.

func _post_import(scene: Node) -> Object:
	_walk(scene)
	return scene

func _walk(node: Node) -> void:
	if node is MeshInstance3D:
		var mesh: Mesh = node.mesh
		for i in mesh.get_surface_count():
			var name := mesh.surface_get_material(i).resource_name if mesh.surface_get_material(i) else ""
			var path := "res://level2/materials/%s.tres" % name
			if not ResourceLoader.exists(path):
				path = "res://level1/materials/%s.tres" % name
			if ResourceLoader.exists(path):
				mesh.surface_set_material(i, load(path))
			elif name != "":
				push_warning("нет материала " + name)
		var extras: Dictionary = node.get_meta("extras", {})
		if extras.has("far"):
			node.visibility_range_end = float(extras.far)
			node.visibility_range_end_margin = 2.0
		if extras.has("shadow") and float(extras.shadow) == 0.0:
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child in node.get_children():
		_walk(child)
