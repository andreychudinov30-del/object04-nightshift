class_name O4FirstPersonArms
extends O4Character
## Руки от первого лица с камерой и рабочим фонариком. Вперёд — по -Z, как у камеры Godot.

signal clip_event(clip: String, event: String)

@export var flashlight_energy := 26.0
var camera: Camera3D
var beam: SpotLight3D
var _last := 0.0
## Фонарик у самой двери или пульта светит мягче — глаз героя привыкает к близкому яркому пятну.
const CLOSE_WORK := {"fp_door": 0.30, "fp_panel": 0.22}
var _clip := ""

func _ready() -> void:
	super()
	model.rotation.y = PI # glTF смотрит на +Z, камера Godot — на -Z
	var skeleton: Skeleton3D = model.find_child("Skeleton3D", true, false)
	camera = Camera3D.new()
	camera.fov = 68.0
	camera.near = 0.02
	camera.rotation.x = PI / 2.0
	_attach(skeleton, "CameraFP").add_child(camera)
	beam = SpotLight3D.new()
	beam.rotation.x = PI / 2.0
	beam.position = Vector3(0.0, 0.11, 0.0)
	beam.light_color = Color(1.0, 0.95, 0.86)
	beam.spot_range = 22.0
	beam.spot_angle = 24.0
	beam.spot_angle_attenuation = 1.4
	beam.shadow_enabled = true
	beam.light_energy = flashlight_energy
	_attach(skeleton, "PropRight").add_child(beam)
	# слабая широкая засветка вокруг пятна, как у настоящего отражателя
	var spill := SpotLight3D.new()
	spill.light_color = beam.light_color
	spill.spot_range = 7.0
	spill.spot_angle = 58.0
	spill.spot_angle_attenuation = 0.7
	spill.light_energy = flashlight_energy * 0.035
	spill.light_specular = 0.4
	beam.add_child(spill)

func _attach(skeleton: Skeleton3D, bone: String) -> BoneAttachment3D:
	var node := BoneAttachment3D.new()
	node.bone_name = bone
	skeleton.add_child(node)
	return node

func _process(delta: float) -> void:
	if player:
		var goal: float = flashlight_energy * CLOSE_WORK.get(player.assigned_animation, 1.0)
		beam.light_energy = move_toward(beam.light_energy, goal, delta * flashlight_energy * 1.5)
	if player == null or not player.is_playing():
		return
	var now := player.current_animation_position
	if player.current_animation != _clip or now < _last:
		_clip = player.current_animation
		_last = -0.001
	var anim := player.get_animation(_clip)
	for marker in anim.get_marker_names():
		var t := anim.get_marker_time(marker)
		if t > _last and t <= now:
			if marker == "light":
				beam.visible = true
			elif marker == "light_off":
				beam.visible = false
			clip_event.emit(_clip, String(marker))
	_last = now
