class_name O4Quality
extends RefCounted
## Уровни качества. 0 — телефон и слабый ПК, 1 — средний, 2 — высокий. Меняет только то, что дорого видеокарте.

static var level := -1 ## -1 — ещё не выбран
static var share := 1.0 ## доля разрешения, в которой рисуется мир; надписи всегда в полном
const BUDGET := 15.0 ## мс видеокарты на кадр: чуть меньше 1/60 секунды
static var _heavy := 0.0
static var _easy := 0.0

static func pick() -> int:
	if OS.has_feature("mobile") or RenderingServer.get_current_rendering_method() != "forward_plus":
		return 0
	return 2

static func apply(world: Node, value := -1) -> void:
	level = value if value >= 0 else (level if level >= 0 else pick())
	var view := world.get_viewport()
	var full := RenderingServer.get_current_rendering_method() == "forward_plus"
	view.msaa_3d = [Viewport.MSAA_DISABLED if full else Viewport.MSAA_2X, Viewport.MSAA_2X, Viewport.MSAA_2X][level]
	view.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if level == 0 else Viewport.SCREEN_SPACE_AA_SMAA
	view.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if full else Viewport.SCALING_3D_MODE_BILINEAR
	view.scaling_3d_scale = [0.77, 0.9, share][level]
	RenderingServer.viewport_set_measure_render_time(view.get_viewport_rid(), true)
	view.positional_shadow_atlas_size = [2048, 4096, 4096][level]
	view.positional_shadow_atlas_16_bits = false # иначе дальние стены в коридорах чернеют целыми кусками
	view.set_positional_shadow_atlas_quadrant_subdiv(0, Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_1) # четверть атласа отдана фонарику
	view.mesh_lod_threshold = [2.5, 1.5, 1.0][level]
	RenderingServer.positional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM][level])
	RenderingServer.directional_shadow_atlas_set_size([1024, 2048, 2048][level], true)
	RenderingServer.directional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM][level])
	var luna := world.get_node_or_null("Luna") as DirectionalLight3D
	if luna:
		luna.visible = level > 0
		luna.shadow_enabled = level > 0
		if level == 1:
			luna.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
			luna.directional_shadow_max_distance = 55.0
	var node := world.get_node_or_null("Environment") as WorldEnvironment
	if node:
		var env := node.environment
		env.volumetric_fog_enabled = full and level > 0
		if env.volumetric_fog_enabled: # мелкая сетка: в тумане видны лучи и клочья, а не мутное пятно
			RenderingServer.environment_set_volumetric_fog_volume_size([64, 96, 160][level], [64, 64, 112][level])
			RenderingServer.environment_set_volumetric_fog_filter_active(true)
		env.ssr_enabled = full and level > 1
		env.ssao_enabled = full and level > 0
		env.ssil_enabled = full and level > 1
		RenderingServer.environment_set_ssil_quality(RenderingServer.ENV_SSIL_QUALITY_MEDIUM, true, 0.5, 4, 50.0, 300.0)
		RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_HIGH if level > 1 else RenderingServer.ENV_SSAO_QUALITY_MEDIUM, true, 0.5, 2, 50.0, 300.0)
	RenderingServer.global_shader_parameter_set(&"o4_fine", float(level))
	for lamp in world.get_node("Svet").get_children(): # тени дальних ламп стоят дорого, а видно их плохо
		if lamp is Light3D and lamp.distance_fade_enabled:
			var long: bool = lamp.distance_fade_begin > 100.0
			lamp.distance_fade_shadow = ([16.0, 40.0, 55.0] if long else [7.0, 13.0, 18.0])[level]
			lamp.shadow_caster_mask = 0xFFFFF & ~GRASS_LAYER # трава отбрасывает тени только от фонарика
		if lamp is O4Lamp and lamp.dust:
			lamp.dust.visible = level > 0
			lamp.dust.emitting = level > 0
		if lamp is O4Lamp and lamp.cone:
			(lamp.cone.material_override as ShaderMaterial).set_shader_parameter("steps", [4, 6, 9][level])
	grass_shadows(world, level > 0)
	var film := world.get_node_or_null("Film") as O4Film
	if film and film.material:
		film.lens(full and level > 0)

## Плавность важнее мелочей: если видеокарта не успевает, мир рисуется чуть мельче и растягивается с резкостью, а когда ей легко — возвращается.
static func tend(view: Viewport, delta: float) -> void:
	if level < 2 or O4Lamp.instant or delta > 0.25:
		return
	var cost := RenderingServer.viewport_get_measured_render_time_gpu(view.get_viewport_rid())
	var wider := minf(share + 0.1, 1.0)
	_heavy = _heavy + delta if cost > BUDGET else maxf(_heavy - delta, 0.0)
	_easy = _easy + delta if share < 1.0 and cost * pow(wider / share, 2.0) < BUDGET * 0.9 else 0.0
	if _heavy > 2.0 and share > 0.75: # мельче 0.7 картинка уже мылит
		share -= 0.1
	elif _easy > 8.0:
		share = wider
	else:
		return
	_heavy = 0.0
	_easy = 0.0
	view.scaling_3d_scale = share

const GRASS_LAYER := 1 << 9
const FIR_LAYER := 1 << 10 ## ели: тень от фонаря и ламп есть, от луны нет

## Ближняя трава, ветки и доски на земле отбрасывают тень, но только от фонарика: она лежит в своём слое, который лампы не замечают.
static func grass_shadows(world: Node, on: bool) -> void:
	for patch in world.find_children("trava_*", "MultiMeshInstance3D", true, false):
		if String(patch.name).ends_with("_1") and not "lezhachaya" in patch.name:
			patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			patch.layers = GRASS_LAYER if on else 1
	var litter := world.get_node_or_null("Zemlya/Melochi")
	if litter:
		for patch: MultiMeshInstance3D in litter.get_children():
			if patch.name.begins_with("doska") or patch.name.begins_with("vetka"):
				patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				patch.layers = GRASS_LAYER if on else 1
