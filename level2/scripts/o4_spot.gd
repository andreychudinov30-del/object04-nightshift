class_name O4Spot
extends StaticBody3D
## Театральный прожектор: гаснет сам, зажигает его игрок. В его луч Бабадук не входит.

signal lit
const TALL := 1.88
var on := false
var lamp: SpotLight3D
var _glass: MeshInstance3D

func _ready() -> void:
	var model: Node3D = load("res://level2/models/prozhektor.glb").instantiate()
	add_child(model)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.42, 2.0, 0.46)
	shape.shape = box
	shape.position.y = 1.0
	add_child(shape)
	lamp = SpotLight3D.new()
	lamp.set_script(load("res://level1/scripts/o4_lamp.gd"))
	lamp.light_color = Color(1.0, 0.86, 0.62)
	lamp.light_energy = 15.0
	lamp.spot_range = 17.0
	lamp.spot_angle = 27.0
	lamp.spot_angle_attenuation = 0.7
	lamp.spot_attenuation = 0.9
	lamp.light_size = 0.06
	lamp.light_specular = 0.6
	lamp.light_volumetric_fog_energy = 2.4
	lamp.shadow_enabled = true
	lamp.shadow_bias = 0.03
	lamp.shadow_normal_bias = 1.2
	lamp.set("halo", 0.9)
	lamp.set("beam", 0.34)
	lamp.set("beam_length", 11.0)
	lamp.set("beam_angle", 22.0)
	add_child(lamp)
	lamp.position = Vector3(0, TALL, -0.17)
	lamp.rotation.x = -0.10
	var disc := CylinderMesh.new()
	disc.top_radius = 0.115
	disc.bottom_radius = 0.115
	disc.height = 0.006
	var hot := StandardMaterial3D.new()
	hot.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hot.albedo_color = Color(7.0, 5.6, 3.6)
	disc.material = hot
	_glass = MeshInstance3D.new()
	_glass.mesh = disc
	_glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_glass.position = Vector3(0, TALL, -0.150)
	_glass.rotation.x = PI * 0.5
	add_child(_glass)
	set_on(false, true)

func set_on(value: bool, quiet := false) -> void:
	if value == on and not quiet:
		return
	on = value
	lamp.visible = on
	_glass.visible = on
	if quiet:
		return
	O4Audio.at(self, "prozhektor" if on else "prozhektor_gas", 11.0, 2.0, randf_range(0.95, 1.05), true)
	if on:
		lit.emit()

func wants_use() -> bool:
	return not on

func get_prompt() -> String:
	return "" if on else "Зажечь прожектор"

func interact(_who: Node3D) -> void:
	if not on:
		set_on(true)

## Светло ли здесь от него.
func covers(p: Vector3) -> bool:
	if not on:
		return false
	var to := p - lamp.global_position
	return to.length() < 15.0 and (-lamp.global_basis.z).dot(to.normalized()) > 0.90
