class_name O4Monitor
extends Node3D
## Монитор диспетчерской: живая картинка с выбранной камеры. switch_to() меняет камеру, cut() даёт помехи.

@export var camera_path: NodePath ## точка камеры (Marker3D или Camera3D)
@export var zone_path: NodePath ## камера снимает, только пока игрок в этой зоне
@export var fov := 62.0
@export var resolution := Vector2i(512, 384)
@export var live := true
var view: SubViewport
var eye: Camera3D
var material: ShaderMaterial
var powered := false

func _ready() -> void:
	view = SubViewport.new()
	view.size = resolution
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	view.msaa_3d = Viewport.MSAA_DISABLED
	view.positional_shadow_atlas_size = 1024
	add_child(view)
	eye = Camera3D.new()
	eye.fov = fov
	eye.near = 0.08
	eye.far = 70.0
	view.add_child(eye)
	_plain_picture.call_deferred()
	for node in find_children("*", "MeshInstance3D", true, false):
		for i in node.mesh.get_surface_count():
			var source: Material = node.mesh.surface_get_material(i)
			if source is ShaderMaterial and source.resource_path.ends_with("/screen.tres"):
				material = source.duplicate()
				node.set_surface_override_material(i, material)
	if material:
		material.set_shader_parameter("feed", view.get_texture())
	switch_to(get_node_or_null(camera_path))
	set_process(powered)

## Старая камера не видит тумана и свечения, а монитору так дешевле рисовать второй кадр.
func _plain_picture() -> void:
	var world := get_viewport().find_world_3d()
	var base: Environment = world.environment if world else null
	if base == null:
		return
	var plain := base.duplicate() as Environment
	plain.glow_enabled = false
	plain.volumetric_fog_enabled = false
	plain.ssr_enabled = false
	plain.ssao_enabled = false
	plain.tonemap_exposure = base.tonemap_exposure * 0.8
	eye.environment = plain

func set_power(on: bool) -> void:
	powered = on
	set_process(on)

func switch_to(point: Node3D) -> void:
	if point:
		eye.global_transform = point.global_transform
		if "fov" in point:
			eye.fov = point.fov
	cut(not live)

func cut(noise: bool) -> void:
	live = not noise
	if material:
		material.set_shader_parameter("live", 1.0 if live else 0.0)

func _process(_delta: float) -> void:
	var zone := get_node_or_null(zone_path)
	var watched: bool = zone == null or not zone is O4Zone or zone.inside or get_tree().get_first_node_in_group("player") == null
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if watched and live and Engine.get_process_frames() % 2 == 0 else SubViewport.UPDATE_DISABLED
