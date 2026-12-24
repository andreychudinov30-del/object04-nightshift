class_name O4Pickup
extends StaticBody3D
## Предмет, который можно взять: патроны, аптечка, ключ, предохранитель, пропуск, бумаги.

signal taken(what: String)

const NAMES := {"pistol": "Взять пистолет", "Patrony": "Взять патроны", "Aptechka": "Взять аптечку", "Predohranitel": "Взять предохранитель", "Klyuch": "Взять ключ", "Propusk": "Взять пропуск", "Papka": "Взять личное дело", "Tetrad": "Прочитать тетрадь", "Katushka": "Взять плёнку", "Butylka": "Взять бутылку", "Faer": "Взять фальшфейеры"}
const OTHER := "res://level2/models/predmety.glb" ## предметы второй главы: у них свои материалы
const OWN_LOOK: Array[String] = ["Katushka", "Butylka", "Faer", "FaerOdin", "Oskolki"]
const GAP := {"Patrony": 0.016, "Aptechka": 0.0}
@export var what := "Patrony"
@export var count := 8
@export var paper := "" ## ключ бумаги из O4Story.PAPERS
@export var stays := false ## бумага остаётся лежать
var id := ""
static var _looks := {}
static var _meshes := {}
var _glint: MeshInstance3D

static func look(of: String) -> StandardMaterial3D:
	if not _looks.has(of):
		var m := StandardMaterial3D.new()
		var path := "res://level1/items/%s_" % of
		m.albedo_texture = load(path + "albedo.png")
		var orm: Texture2D = load(path + "orm.png")
		m.ao_enabled = true
		m.ao_texture = orm
		m.roughness_texture = orm
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		m.metallic = 1.0
		m.metallic_texture = orm
		m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
		m.normal_enabled = true
		m.normal_texture = load(path + "normal.png")
		_looks[of] = m
	return _looks[of]

static func mesh_of(name_: String) -> Mesh:
	if _meshes.is_empty():
		for path: String in ["res://level1/items/props.glb", OTHER]:
			if not ResourceLoader.exists(path):
				continue
			var scene: Node = load(path).instantiate()
			for node: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
				_meshes[String(node.name)] = node.mesh
			scene.free()
	return _meshes.get(name_)

func _ready() -> void:
	collision_layer = 1 << 11 # луч взгляда его видит, а ходить он не мешает
	collision_mask = 0
	var size := Vector3(0.1, 0.1, 0.1)
	if what == "pistol":
		var model: Node3D = load("res://level1/items/pistol.glb").instantiate()
		add_child(model)
		model.rotation = Vector3(0, 0, PI * 0.5) # лежит на боку
		model.position.y = 0.017
		for node: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			node.material_override = look("pistol")
			node.visible = not node.name in [&"Casing", &"Round"]
		size = Vector3(0.16, 0.05, 0.2)
	else:
		var node := MeshInstance3D.new()
		node.mesh = mesh_of(what)
		if not what in OWN_LOOK:
			node.material_override = look("props")
		add_child(node)
		if node.mesh:
			size = node.mesh.get_aabb().size
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = (size + Vector3.ONE * 0.06).max(Vector3(0.17, 0.13, 0.17)) # мелочь легче поймать взглядом
	shape.shape = box
	shape.position.y = size.y * 0.5
	add_child(shape)
	if not stays:
		_glint = MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(0.16, 0.16)
		var spark := ShaderMaterial.new()
		spark.shader = load("res://level1/shaders/glint.gdshader")
		quad.material = spark
		_glint.mesh = quad
		_glint.position.y = size.y + 0.02
		_glint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_glint)

func wants_use() -> bool:
	return true

func get_prompt() -> String:
	if what == "Patrony":
		return "%s (%d)" % [NAMES[what], count]
	return NAMES.get(what, "Взять")

func interact(who: Node3D) -> void:
	var player := who as O4Player
	match what:
		"pistol":
			player.gun.give(count)
			O4Audio.at(player, "zatvor", 4.0, -4.0)
		"Patrony":
			player.gun.add_rounds(count)
			O4Audio.at(player, "podbor", 4.0, -2.0)
		"Aptechka":
			player.meds += 1
			player.changed.emit()
			O4Audio.at(player, "podbor", 4.0, -2.0)
		"Klyuch":
			O4Audio.at(player, "klyuchi", 4.0, -2.0)
		"Butylka":
			O4Audio.at(player, "posuda_1", 3.0, -10.0, 1.2)
		_:
			O4Audio.at(player, "bumaga" if paper != "" else "podbor", 3.0, -4.0)
	if paper != "":
		var hud := get_tree().get_first_node_in_group("hud")
		if hud:
			var page: Array = O4Story.PAPERS.get(paper, O4CampStory.PAPERS.get(paper, ["", ""]))
			hud.show_note(page[0], page[1])
	taken.emit(what)
	if not stays:
		queue_free()
