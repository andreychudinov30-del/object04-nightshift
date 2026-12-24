extends SceneTree
## Достаёт сетки травы и листьев из .glb в отдельные файлы для MultiMesh.
func _initialize() -> void:
	for n: String in ["trava_vysokaya", "trava_srednyaya", "trava_lezhachaya", "bur_yan", "list_1", "list_2", "list_3", "list_4"]:
		var scene: Node = load("res://level1/models/%s.glb" % n).instantiate()
		var node := scene.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
		print(n, " ", node.mesh.get_surface_count(), " ", ResourceSaver.save(node.mesh, "res://level1/map/mesh_%s.res" % n, ResourceSaver.FLAG_COMPRESS))
		scene.free()
	quit()
