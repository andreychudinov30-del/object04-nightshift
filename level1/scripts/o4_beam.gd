class_name O4Beam
extends RefCounted
## Видимый луч света в сыром воздухе: конус с шейдером torch_beam. Один и тот же для фонарика, столбов, фар и прожекторов.

static var _cones := {}

## Конус с вершиной в лампе, ось вдоль -Z. tangent — тангенс половины угла, length — длина, м.
static func cone(tangent: float, length: float) -> ArrayMesh:
	var key := Vector2(snappedf(tangent, 0.01), snappedf(length, 0.1))
	if _cones.has(key):
		return _cones[key]
	var shape := CylinderMesh.new()
	shape.top_radius = 0.0
	shape.bottom_radius = tangent * length
	shape.height = length
	shape.radial_segments = 28
	shape.rings = 0
	var arrays := shape.get_mesh_arrays()
	var turned := PackedVector3Array()
	for v: Vector3 in arrays[Mesh.ARRAY_VERTEX]: # сетку поворачиваем сразу, чтобы шейдер считал в пространстве света
		turned.append(Vector3(v.x, v.z, v.y - length * 0.5))
	var surface := []
	surface.resize(Mesh.ARRAY_MAX)
	surface[Mesh.ARRAY_VERTEX] = turned
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for i in range(0, index.size(), 3): # поворот отразил сетку, возвращаем обход граней
		var keep := index[i + 1]
		index[i + 1] = index[i + 2]
		index[i + 2] = keep
	surface[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surface)
	_cones[key] = mesh
	return mesh

static func make(tangent: float, length: float, color: Color, look: Dictionary) -> MeshInstance3D:
	var air := ShaderMaterial.new()
	air.shader = load("res://level1/shaders/torch_beam.gdshader")
	air.set_shader_parameter("noise_tex", load("res://level1/textures/air_noise.png"))
	air.set_shader_parameter("tan_angle", tangent)
	air.set_shader_parameter("reach", length)
	air.set_shader_parameter("color", color)
	for key: String in look:
		air.set_shader_parameter(key, look[key])
	var beam := MeshInstance3D.new()
	beam.name = "Air"
	beam.mesh = cone(tangent, length)
	beam.material_override = air
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return beam
