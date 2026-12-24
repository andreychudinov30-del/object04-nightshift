@tool
extends EditorScenePostImport
## Назначает игровые материалы (кожа, глаза, ткань, волосы) и настраивает анимации после импорта .gltf.
## Подключён в файлах *.gltf.import (Import -> Import Script).

const MATERIALS := "res://characters/materials/%s/%s.tres"
const CLIPS := "res://characters/clips.json"
const NO_SHADOW := ["Cornea", "Tear", "Lashes"]

func _post_import(scene: Node) -> Object:
	var file := get_source_file().get_file().get_basename()
	var tier := "mobile" if file.ends_with("_mobile") else "pc"
	var character := file.trim_suffix("_" + tier)
	_walk(scene, tier)
	var player: AnimationPlayer = scene.find_child("AnimationPlayer", true, false)
	if player:
		player.playback_default_blend_time = 0.25
		_setup_clips(scene, player, character)
	return scene

func _walk(node: Node, tier: String) -> void:
	if node is MeshInstance3D and node.mesh:
		for i in node.mesh.get_surface_count():
			var old: Material = node.mesh.surface_get_material(i)
			if old == null:
				continue
			var path := MATERIALS % [tier, old.resource_name]
			if ResourceLoader.exists(path):
				node.mesh.surface_set_material(i, load(path))
			else:
				push_warning("Нет материала: " + path)
		for part in NO_SHADOW:
			if part in String(node.name):
				node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child in node.get_children():
		_walk(child, tier)

func _setup_clips(scene: Node, player: AnimationPlayer, character: String) -> void:
	var data = JSON.parse_string(FileAccess.get_file_as_string(CLIPS))
	var clips: Dictionary = data.get(character, {}) if data is Dictionary else {}
	var radio := scene.find_child("prop_radio", true, false)
	for clip_name in player.get_animation_list():
		var anim := player.get_animation(clip_name)
		if clips.has(clip_name):
			var info: Dictionary = clips[clip_name]
			anim.loop_mode = Animation.LOOP_LINEAR if info.loop else Animation.LOOP_NONE
			anim.set_meta("speed", info.speed) # скорость, с которой надо двигать персонажа, м/с
			if info.has("travel"): # куда (x, z вперёд, м) тело уходит за клип: после него сдвиньте персонажа на столько же
				anim.set_meta("travel", Vector3(info.travel[0], 0, info.travel[1]))
			for event in info.events:
				anim.add_marker(event, clampf(info.events[event], 0.0, anim.length))
		if radio: # рация видна только в своей анимации
			var track := anim.add_track(Animation.TYPE_VALUE)
			anim.track_set_path(track, NodePath(str(player.get_node(player.root_node).get_path_to(radio)) + ":visible"))
			anim.value_track_set_update_mode(track, Animation.UPDATE_DISCRETE)
			anim.track_insert_key(track, 0.0, clip_name == "fp_radio")
