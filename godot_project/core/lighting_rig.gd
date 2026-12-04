extends Node3D
class_name LightingRig

## Core Golden-Hour Lighting Rig & Atmosphere Controller (flattened R28..R40).
## - Uses `SHADOW_PARALLEL_2_SPLITS` on `GoldenSunKey` (2 shadow passes instead of 4).
## - Supports R36 dynamic battle/cinema atmosphere & R36 post-grade shader, plus R39/R40 continental horizon.
## - Delegates static horizon geometry & particle pool creation to `lighting_backdrop.gd`.

const BackdropBuilderScript = preload("res://core/lighting_backdrop.gd")

const SKY_SHADER_PATH: String = "res://shaders/round20_stage3/golden_hour_sky_s3.gdshader"
const POST_GRADE_SHADER_PATH: String = "res://shaders/round28_expanded_city/r28_hd2d_post_grade.gdshader"
const R36_POST_GRADE_SHADER_PATH: String = "res://shaders/round36_battle_cinema/r36_hd2d_battle_post_grade.gdshader"
const R41_LUT_PATH: String = "res://assets/round41/textures/r41_mediterranean_lut.png"

const SUN_RAY_DIR: Vector3 = Vector3(0.62, -0.34, -0.71)
const CAM_NEAR: float = 0.45
const CAM_FAR: float = 1350.0
const HERO_SHADOW_MAX_DISTANCE: float = 125.0
const FREE3D_SHADOW_MAX_DISTANCE: float = 48.0
const OVERHEAD_SHADOW_MAX_DISTANCE: float = 60.0
const R40_WEST_CLEARANCE_MAX_X: float = -385.0

var sun_light: DirectionalLight3D = null
var fill_light: DirectionalLight3D = null
var bounce_light: DirectionalLight3D = null
var world_env: WorldEnvironment = null
var env: Environment = null
var sky_mat: ShaderMaterial = null
var hero_cam: Camera3D = null

var _golden_sky: Sky = null
var _last_sky_cam_fwd: Vector3 = Vector3.ZERO

var _post_layer: CanvasLayer = null
var _post_rect: ColorRect = null
var _post_mat: ShaderMaterial = null
var _post_shader_active: bool = false
var _tilt_shift_enabled: bool = true
var _hd2d_post_fx_enabled: bool = true
var _cam_attrs: CameraAttributesPractical = null
var _lut_tex: Texture = null
var _near_part_accum: float = 0.0
var _indoor_blend: float = 0.0
var _last_synced_cam_id: int = 0
var _post_fx_dirty: bool = true
var _last_atmo_idle: bool = false

var _r36_combat_t: float = 0.0
var _r36_cinema_t: float = 0.0
var _r36_focus_uv: Vector2 = Vector2(0.5, 0.52)
var _r36_impact_flash: float = 0.0

var _base_sun_energy: float = 1.44
var _base_fill_energy: float = 0.60
var _base_bounce_energy: float = 0.18
var _base_ambient_energy: float = 0.86
var _base_ambient_sky: float = 0.60
var _base_glow_intensity: float = 0.18
var _base_glow_threshold: float = 1.32
var _base_fog_energy: float = 1.02
var _base_tonemap_exposure: float = 0.94

var _story_atmosphere: String = "day"
var _story_atmo_target: String = "day"
var _story_atmo_animating: bool = false
var _story_atmo_t: float = 1.0
var _story_atmo_dur: float = 0.6
var _story_atmo_from: Dictionary = {}
var _story_atmo_to: Dictionary = {}
var _story_atmo_cur: Dictionary = {}
var _story_day_sky_defaults: Dictionary = {}

var _dust_mmi: MultiMeshInstance3D = null
var _dust_data: Array[Dictionary] = []
var _petal_mmi: MultiMeshInstance3D = null
var _petal_data: Array[Dictionary] = []
var _bird_mmi: MultiMeshInstance3D = null
var _bird_data: Array[Dictionary] = []
var _wheat_mmi: MultiMeshInstance3D = null
var _wheat_mat: ShaderMaterial = null
var _sea_mats: Array[ShaderMaterial] = []
var _godray_mats: Array[ShaderMaterial] = []
var _r41_sunbeam_nodes: Array[MeshInstance3D] = []
var _anim_time: float = 0.0

var _backdrop_root: Node3D = null
var _backdrop_builder: RefCounted = null

var _filtered_outer_wheat_count: int = 0
var _r37_repositioned_north_hills: int = 0
var _r37_repositioned_north_peaks: int = 0
var _r37_filtered_outer_wheat_count: int = 0
var _r38_repositioned_south_islands: int = 0
var _r38_repositioned_south_peaks: int = 0
var _r39_continental_plains_built: bool = false
var _r39_south_only_sea_built: bool = false
var _r39_pushed_east_hills: int = 0
var _r39_pushed_west_hills: int = 0
var _r39_pushed_north_hills: int = 0
var _r39_filtered_wheat_count: int = 0
var _r40_pushed_west_hills: int = 0
var _r40_closest_west_hill_x: float = -9999.0
var _r40_filtered_mill_wheat: int = 0


func _ensure_backdrop_builder() -> RefCounted:
	if _backdrop_builder == null:
		_backdrop_builder = BackdropBuilderScript.new(self)
	return _backdrop_builder


func setup_rig(p_cam: Camera3D = null, mats: Object = null) -> void:
	if mats != null and mats.get("r28_enhanced_mode") != null:
		mats.set("r28_enhanced_mode", true)
	if p_cam != null:
		hero_cam = p_cam
	elif get_parent() != null:
		hero_cam = get_parent().get_node_or_null("HeroCamera") as Camera3D
	if hero_cam == null:
		hero_cam = Camera3D.new()
		hero_cam.name = "HeroCamera"
		add_child(hero_cam)

	hero_cam.far = CAM_FAR
	hero_cam.near = CAM_NEAR

	_ensure_lights_and_env()
	_configure_golden_hour_lighting()
	_ensure_post_layer()
	_build_horizon_backdrop(mats)
	_build_dust_and_petals()
	_apply_hd2d_post_fx_state()
	RenderingServer.camera_attributes_set_dof_blur_quality(RenderingServer.DOF_BLUR_QUALITY_LOW, true)
	RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_VERY_LOW, true, 0.25, 0, 32.0, 110.0)

	var vp := get_viewport()
	if vp != null:
		vp.msaa_3d = Viewport.MSAA_DISABLED
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
		vp.use_taa = false
		vp.positional_shadow_atlas_size = 2048
		vp.positional_shadow_atlas_16_bits = true
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		vp.scaling_3d_scale = 1.0


func _ensure_lights_and_env() -> void:
	sun_light = get_node_or_null("GoldenSunKey") as DirectionalLight3D
	if sun_light == null:
		sun_light = DirectionalLight3D.new()
		sun_light.name = "GoldenSunKey"
		add_child(sun_light)

	fill_light = get_node_or_null("CoolSkyFill") as DirectionalLight3D
	if fill_light == null:
		fill_light = DirectionalLight3D.new()
		fill_light.name = "CoolSkyFill"
		add_child(fill_light)

	bounce_light = get_node_or_null("WarmPlazaBounce") as DirectionalLight3D
	if bounce_light == null:
		bounce_light = DirectionalLight3D.new()
		bounce_light.name = "WarmPlazaBounce"
		add_child(bounce_light)

	world_env = get_node_or_null("WorldEnvironment") as WorldEnvironment
	if world_env == null:
		world_env = WorldEnvironment.new()
		world_env.name = "WorldEnvironment"
		add_child(world_env)

	env = Environment.new()
	world_env.environment = env


func _configure_golden_hour_lighting() -> void:
	var sun_dir := SUN_RAY_DIR.normalized()
	sun_light.look_at_from_position(Vector3.ZERO, sun_dir, Vector3.UP)
	sun_light.light_color = Color("#FFE2B8")
	sun_light.light_energy = 1.44
	sun_light.shadow_enabled = true
	sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun_light.directional_shadow_max_distance = 125.0
	sun_light.directional_shadow_blend_splits = true
	sun_light.shadow_opacity = 0.64
	sun_light.shadow_bias = 0.025
	sun_light.shadow_normal_bias = 0.85
	sun_light.shadow_blur = 1.35

	fill_light.look_at_from_position(Vector3.ZERO, Vector3(-0.48, -0.58, 0.66).normalized(), Vector3.UP)
	fill_light.light_color = Color("#74A4E0")
	fill_light.light_energy = 0.60
	fill_light.shadow_enabled = false

	bounce_light.look_at_from_position(Vector3.ZERO, Vector3(-0.35, 0.62, 0.70).normalized(), Vector3.UP)
	bounce_light.light_color = Color("#F2CE9A")
	bounce_light.light_energy = 0.18
	bounce_light.shadow_enabled = false

	_configure_golden_sky(env)

	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = Color("#7A9CC8")
	env.ambient_light_sky_contribution = 0.60
	env.ambient_light_energy = 0.86

	env.sdfgi_enabled = false
	env.volumetric_fog_enabled = false

	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = Color("#B8DCF0")
	env.fog_light_energy = 1.02
	env.fog_sun_scatter = 0.45
	env.fog_density = 0.0012
	env.fog_aerial_perspective = 0.42
	env.fog_height = 8.0
	env.fog_height_density = 0.0
	env.fog_sky_affect = 0.14

	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.94
	env.tonemap_white = 4.2
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.00
	env.adjustment_saturation = 1.02
	env.adjustment_brightness = 1.00

	env.ssao_enabled = true
	env.ssao_intensity = 0.72
	env.ssao_radius = 0.62
	env.ssao_power = 1.05
	env.ssao_detail = 0.22
	env.ssao_horizon = 0.06
	env.ssao_sharpness = 0.94

	env.glow_enabled = true
	env.glow_hdr_threshold = 1.32
	env.glow_intensity = 0.18
	env.glow_bloom = 0.035
	env.glow_hdr_scale = 1.15

	_base_sun_energy = sun_light.light_energy
	_base_fill_energy = fill_light.light_energy
	_base_bounce_energy = bounce_light.light_energy
	_base_ambient_energy = env.ambient_light_energy
	_base_ambient_sky = env.ambient_light_sky_contribution
	_base_glow_intensity = env.glow_intensity
	_base_glow_threshold = env.glow_hdr_threshold
	_base_fog_energy = env.fog_light_energy


func _configure_golden_sky(target_env: Environment) -> void:
	if _golden_sky == null:
		var sh := ResourceLoader.load(SKY_SHADER_PATH) as Shader
		_golden_sky = Sky.new()
		var cam_fwd := Vector3(0.0, 0.0, -1.0)
		if sh != null:
			sky_mat = ShaderMaterial.new()
			sky_mat.shader = sh
			sky_mat.set_shader_parameter("sky_zenith_color", Color("#0E5EA6"))
			sky_mat.set_shader_parameter("sky_mid_color", Color("#4498CE"))
			sky_mat.set_shader_parameter("sky_horizon_color", Color("#A4CCE0"))
			sky_mat.set_shader_parameter("sky_sun_glow_color", Color("#FFE0A8"))
			sky_mat.set_shader_parameter("cloud_lit_color", Color("#FFF3DE"))
			sky_mat.set_shader_parameter("cloud_shadow_color", Color("#7094B8"))
			sky_mat.set_shader_parameter("sun_dir_world", SUN_RAY_DIR.normalized())
			sky_mat.set_shader_parameter("cam_forward_xz", cam_fwd)
			_capture_story_day_sky_defaults()
			_golden_sky.sky_material = sky_mat
		else:
			var pmat := ProceduralSkyMaterial.new()
			pmat.sky_top_color = Color("#1365AD")
			pmat.sky_horizon_color = Color("#9CC8E0")
			pmat.ground_bottom_color = Color("#2C4558")
			pmat.ground_horizon_color = Color("#94B8CC")
			_golden_sky.sky_material = pmat
	_story_atmo_cur = _get_story_preset_dict("day")
	_story_atmosphere = "day"
	_story_atmo_target = "day"
	_story_atmo_animating = false
	target_env.background_mode = Environment.BG_SKY
	target_env.sky = _golden_sky
	target_env.sky_custom_fov = 0.0
	target_env.sky_rotation = Vector3.ZERO


func _ensure_post_layer() -> void:
	if _post_layer == null:
		_post_layer = CanvasLayer.new()
		_post_layer.name = "HD2DPostLayer"
		_post_layer.layer = 5
		add_child(_post_layer)

		_post_rect = ColorRect.new()
		_post_rect.name = "HD2DPostGrade"
		_post_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		_post_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_post_layer.add_child(_post_rect)

	var sh: Shader = ResourceLoader.load(R36_POST_GRADE_SHADER_PATH) as Shader
	if sh == null:
		var abs_p: String = ProjectSettings.globalize_path(R36_POST_GRADE_SHADER_PATH)
		if FileAccess.file_exists(abs_p):
			var code: String = FileAccess.get_file_as_string(abs_p)
			if not code.is_empty():
				sh = Shader.new()
				sh.code = code
	if sh != null and _post_rect != null:
		if _post_mat == null:
			_post_mat = ShaderMaterial.new()
		_post_mat.shader = sh
		_post_rect.material = _post_mat
		_post_shader_active = true
	else:
		var fb_sh := ResourceLoader.load(POST_GRADE_SHADER_PATH) as Shader
		if fb_sh != null and _post_rect != null:
			_post_mat = ShaderMaterial.new()
			_post_mat.shader = fb_sh
			_post_rect.material = _post_mat
		elif _post_rect != null:
			_post_rect.color = Color(0.0, 0.0, 0.0, 0.0)
		_post_shader_active = false
	_update_post_uniforms()


func _update_post_uniforms() -> void:
	if _post_mat == null:
		return
	var eff_tilt: bool = _hd2d_post_fx_enabled and _tilt_shift_enabled
	_post_mat.set_shader_parameter("tilt_shift_enabled", 1.0 if eff_tilt else 0.0)
	_post_mat.set_shader_parameter("grade_enabled", 1.0 if _hd2d_post_fx_enabled else 0.0)
	_post_mat.set_shader_parameter("vignette_outdoor", 0.055)
	_post_mat.set_shader_parameter("vignette_indoor", 0.075)
	_post_mat.set_shader_parameter("indoor_blend", _indoor_blend)
	if _post_shader_active:
		_post_mat.set_shader_parameter("combat_blend", _r36_combat_t)
		_post_mat.set_shader_parameter("cinema_blend", _r36_cinema_t)
		_post_mat.set_shader_parameter("cinema_focus_uv", _r36_focus_uv)
		_post_mat.set_shader_parameter("impact_flash", _r36_impact_flash)


func _ensure_r41_lut_tex() -> Texture:
	if _lut_tex != null:
		return _lut_tex
	var img: Image = null
	var abs_p: String = ProjectSettings.globalize_path(R41_LUT_PATH)
	if FileAccess.file_exists(abs_p):
		img = Image.load_from_file(abs_p)
	elif ResourceLoader.exists(R41_LUT_PATH):
		var loaded: Resource = ResourceLoader.load(R41_LUT_PATH)
		if loaded is Texture2D:
			img = (loaded as Texture2D).get_image()
	if img != null and not img.is_empty():
		if img.is_compressed():
			img.decompress()
		if img.has_mipmaps():
			img.clear_mipmaps()
		if img.get_format() != Image.FORMAT_RGBA8:
			img.convert(Image.FORMAT_RGBA8)
		if img.get_width() >= 256 and img.get_height() >= 16:
			var slices: Array[Image] = []
			for z: int in range(16):
				slices.append(img.get_region(Rect2i(z * 16, 0, 16, 16)))
			var lut3d: ImageTexture3D = ImageTexture3D.new()
			if lut3d.create(Image.FORMAT_RGBA8, 16, 16, 16, false, slices) == OK:
				_lut_tex = lut3d
				return _lut_tex
		push_warning("[R41 LUT] Failed to create ImageTexture3D from %s; skipping LUT to avoid 2D magenta corruption." % R41_LUT_PATH)
	return _lut_tex


func _ensure_cam_attrs_practical(cam: Camera3D) -> CameraAttributesPractical:
	if cam != null and cam.attributes is CameraAttributesPractical:
		return cam.attributes as CameraAttributesPractical
	if _cam_attrs == null:
		_cam_attrs = CameraAttributesPractical.new()
		_cam_attrs.exposure_multiplier = 1.0
		_cam_attrs.auto_exposure_enabled = false
	if cam != null and cam.attributes == null:
		cam.attributes = _cam_attrs
	return _cam_attrs


func sync_hd2d_camera_post_fx(active_cam: Camera3D = null) -> void:
	var vp: Viewport = get_viewport()
	var vp_cam: Camera3D = vp.get_camera_3d() if vp != null else null
	var primary_cam: Camera3D = active_cam if (active_cam != null and is_instance_valid(active_cam)) else (vp_cam if (vp_cam != null and is_instance_valid(vp_cam)) else hero_cam)
	var cam_id: int = primary_cam.get_instance_id() if (primary_cam != null and is_instance_valid(primary_cam)) else 0
	var hero_ok: bool = (hero_cam == null or not is_instance_valid(hero_cam) or hero_cam.attributes == _cam_attrs)
	var pri_ok: bool = (primary_cam == null or not is_instance_valid(primary_cam) or primary_cam.attributes == _cam_attrs)
	if not _post_fx_dirty and _cam_attrs != null and cam_id == _last_synced_cam_id and hero_ok and pri_ok:
		return
	var ca: CameraAttributesPractical = _ensure_cam_attrs_practical(hero_cam)
	if _post_fx_dirty:
		if _hd2d_post_fx_enabled:
			ca.dof_blur_far_enabled = true
			ca.dof_blur_far_distance = 52.0
			ca.dof_blur_far_transition = 28.0
			ca.dof_blur_near_enabled = true
			ca.dof_blur_near_distance = 4.2
			ca.dof_blur_near_transition = 2.5
			ca.dof_blur_amount = 0.08
		else:
			ca.dof_blur_far_enabled = false
			ca.dof_blur_near_enabled = false
	if hero_cam != null and is_instance_valid(hero_cam) and hero_cam.attributes != ca:
		hero_cam.attributes = ca
	if primary_cam != null and is_instance_valid(primary_cam) and primary_cam.attributes != ca:
		primary_cam.attributes = ca
	if vp_cam != null and is_instance_valid(vp_cam) and vp_cam.attributes != ca:
		vp_cam.attributes = ca
	_last_synced_cam_id = cam_id
	_post_fx_dirty = false


func _apply_hd2d_post_fx_state() -> void:
	_post_fx_dirty = true
	sync_hd2d_camera_post_fx()
	if env != null:
		if _hd2d_post_fx_enabled:
			var lut: Texture = _ensure_r41_lut_tex()
			env.adjustment_enabled = true
			env.adjustment_color_correction = lut
			env.adjustment_brightness = 1.00
			env.adjustment_contrast = 1.00
			env.adjustment_saturation = 1.02
			env.fog_enabled = true
			env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
			env.fog_light_color = Color("#B8DCF0")
			env.fog_light_energy = _base_fog_energy if _r36_combat_t > 0.001 or _r36_cinema_t > 0.001 else 1.02
			env.fog_density = 0.0012
			env.fog_aerial_perspective = 0.42
		else:
			env.adjustment_color_correction = null
			env.fog_enabled = false
	for s_mi: MeshInstance3D in _r41_sunbeam_nodes:
		if s_mi != null and is_instance_valid(s_mi):
			s_mi.visible = _hd2d_post_fx_enabled
	_update_post_uniforms()


func set_hd2d_post_fx_enabled(enabled: bool, active_cam: Camera3D = null) -> bool:
	_hd2d_post_fx_enabled = enabled
	_apply_hd2d_post_fx_state()
	if active_cam != null and is_instance_valid(active_cam):
		sync_hd2d_camera_post_fx(active_cam)
	return _hd2d_post_fx_enabled


func is_hd2d_post_fx_enabled() -> bool:
	return _hd2d_post_fx_enabled


func apply_shadow_distance_for_mode(is_hero: bool, cam_mode: String, is_indoor: bool) -> void:
	if sun_light == null or not is_instance_valid(sun_light):
		return
	var target_sh_dist: float = HERO_SHADOW_MAX_DISTANCE if is_hero else (
		FREE3D_SHADOW_MAX_DISTANCE if (is_indoor or cam_mode == "free_3d") else OVERHEAD_SHADOW_MAX_DISTANCE
	)
	if absf(sun_light.directional_shadow_max_distance - target_sh_dist) > 0.5:
		sun_light.directional_shadow_max_distance = target_sh_dist


func toggle_hd2d_post_fx(active_cam: Camera3D = null) -> bool:
	return set_hd2d_post_fx_enabled(not _hd2d_post_fx_enabled, active_cam)


func get_r41_visual_diagnostics(active_cam_arg: Camera3D = null) -> Dictionary:
	var vp: Viewport = get_viewport()
	var active_cam: Camera3D = active_cam_arg if (active_cam_arg != null and is_instance_valid(active_cam_arg)) else (vp.get_camera_3d() if vp != null else hero_cam)
	var ca: CameraAttributesPractical = active_cam.attributes as CameraAttributesPractical if (active_cam != null and active_cam.attributes is CameraAttributesPractical) else _cam_attrs
	return {
		"post_fx_enabled": _hd2d_post_fx_enabled,
		"dof_far_enabled": ca.dof_blur_far_enabled if ca != null else false,
		"dof_far_distance": ca.dof_blur_far_distance if ca != null else 0.0,
		"dof_far_transition": ca.dof_blur_far_transition if ca != null else 0.0,
		"dof_near_enabled": ca.dof_blur_near_enabled if ca != null else false,
		"dof_near_distance": ca.dof_blur_near_distance if ca != null else 0.0,
		"dof_near_transition": ca.dof_blur_near_transition if ca != null else 0.0,
		"dof_blur_amount": ca.dof_blur_amount if ca != null else 0.0,
		"lut_bound": (env != null and env.adjustment_color_correction != null),
		"lut_path": R41_LUT_PATH,
		"fog_enabled": env.fog_enabled if env != null else false,
		"fog_density": env.fog_density if env != null else 0.0,
		"fog_aerial_perspective": env.fog_aerial_perspective if env != null else 0.0,
		"r41_sunbeam_count": _r41_sunbeam_nodes.size(),
		"godray_total_count": _godray_mats.size(),
		"shadow_mode": "SHADOW_PARALLEL_2_SPLITS",
		"shadow_max_distance": sun_light.directional_shadow_max_distance if sun_light != null else 0.0,
		"story_atmosphere": _story_atmosphere,
		"story_atmosphere_target": _story_atmo_target,
	}


func set_tilt_shift_enabled(enabled: bool) -> void:
	_tilt_shift_enabled = enabled
	_update_post_uniforms()


func is_tilt_shift_enabled() -> bool:
	return _tilt_shift_enabled


func toggle_tilt_shift() -> bool:
	_tilt_shift_enabled = not _tilt_shift_enabled
	_update_post_uniforms()
	return _tilt_shift_enabled


func set_indoor_blend(b: float) -> void:
	var clamped := clampf(b, 0.0, 1.0)
	if absf(clamped - _indoor_blend) < 0.015 and clamped > 0.01 and clamped < 0.99:
		return
	_indoor_blend = clamped
	_last_atmo_idle = false
	if env != null:
		env.tonemap_exposure = lerpf(_base_tonemap_exposure, _base_tonemap_exposure + 0.04, _indoor_blend)
	_update_post_uniforms()
	_apply_r36_atmosphere_to_lights_and_env()


func set_combat_atmosphere(
	combat_t: float,
	cinema_t: float,
	focus_uv: Vector2 = Vector2(0.5, 0.52),
	impact_flash: float = 0.0,
	dt: float = 0.016
) -> void:
	var tgt_combat: float = clampf(combat_t, 0.0, 1.0)
	var tgt_cinema: float = clampf(cinema_t, 0.0, 1.0)
	var tgt_flash: float = clampf(impact_flash, 0.0, 1.0)
	var want_idle: bool = (tgt_combat <= 0.0001 and tgt_cinema <= 0.0001 and tgt_flash <= 0.0001 and _r36_combat_t <= 0.0001 and _r36_cinema_t <= 0.0001 and _r36_impact_flash <= 0.0001)
	if want_idle:
		_r36_combat_t = 0.0
		_r36_cinema_t = 0.0
		_r36_impact_flash = 0.0
		if _last_atmo_idle:
			return
		_last_atmo_idle = true
		_apply_r36_atmosphere_to_lights_and_env()
		_update_post_uniforms()
		return
	_last_atmo_idle = false
	var tgt_uv: Vector2 = Vector2(clampf(focus_uv.x, 0.08, 0.92), clampf(focus_uv.y, 0.08, 0.92))

	if dt <= 0.0 or dt >= 0.45:
		_r36_combat_t = tgt_combat
		_r36_cinema_t = tgt_cinema
		_r36_focus_uv = tgt_uv
		_r36_impact_flash = tgt_flash
	else:
		var a_combat: float = 1.0 - exp(-8.5 * dt)
		var a_cinema: float = 1.0 - exp(-13.5 * dt)
		var a_uv: float = 1.0 - exp(-18.0 * dt)
		var a_flash: float = 1.0 - exp((-42.0 if tgt_flash > _r36_impact_flash else -11.5) * dt)
		_r36_combat_t = lerpf(_r36_combat_t, tgt_combat, a_combat)
		_r36_cinema_t = lerpf(_r36_cinema_t, tgt_cinema, a_cinema)
		_r36_focus_uv = _r36_focus_uv.lerp(tgt_uv, a_uv)
		_r36_impact_flash = lerpf(_r36_impact_flash, tgt_flash, a_flash)

	if _r36_combat_t < 0.0005 and tgt_combat <= 0.0:
		_r36_combat_t = 0.0
	if _r36_cinema_t < 0.0005 and tgt_cinema <= 0.0:
		_r36_cinema_t = 0.0
	if _r36_impact_flash < 0.0005 and tgt_flash <= 0.0:
		_r36_impact_flash = 0.0

	_apply_r36_atmosphere_to_lights_and_env()
	_update_post_uniforms()


func _apply_r36_atmosphere_to_lights_and_env() -> void:
	var ct: float = _r36_combat_t
	var cin_t: float = _r36_cinema_t
	var at_rest: bool = (ct <= 0.0001 and cin_t <= 0.0001)

	if sun_light != null:
		sun_light.light_energy = _base_sun_energy if at_rest else (
			_base_sun_energy * lerpf(1.0, 1.04, ct) * lerpf(1.0, 0.24, cin_t)
		)
	if fill_light != null:
		fill_light.light_energy = _base_fill_energy if at_rest else (
			_base_fill_energy * lerpf(1.0, 0.90, ct) * lerpf(1.0, 0.22, cin_t)
		)
	if bounce_light != null:
		bounce_light.light_energy = _base_bounce_energy if at_rest else (
			_base_bounce_energy * lerpf(1.0, 0.24, cin_t)
		)
	if env != null:
		var base_exp: float = lerpf(_base_tonemap_exposure, _base_tonemap_exposure + 0.04, _indoor_blend)
		if at_rest:
			env.ambient_light_energy = _base_ambient_energy
			env.ambient_light_sky_contribution = _base_ambient_sky
			env.glow_intensity = _base_glow_intensity
			env.glow_hdr_threshold = _base_glow_threshold
			env.fog_light_energy = _base_fog_energy
			env.tonemap_exposure = base_exp
		else:
			env.ambient_light_energy = _base_ambient_energy * lerpf(1.0, 0.92, ct) * lerpf(1.0, 0.14, cin_t)
			env.ambient_light_sky_contribution = lerpf(_base_ambient_sky, 0.24, cin_t)
			env.glow_intensity = lerpf(_base_glow_intensity * lerpf(1.0, 1.18, ct), 0.38, cin_t)
			env.glow_hdr_threshold = lerpf(_base_glow_threshold, 1.02, cin_t)
			env.fog_light_energy = _base_fog_energy * lerpf(1.0, 0.32, cin_t)
			env.tonemap_exposure = base_exp * lerpf(1.0, 0.94, cin_t)


func get_r36_atmosphere_state() -> Dictionary:
	return {
		"combat_t": snappedf(_r36_combat_t, 0.001),
		"cinema_t": snappedf(_r36_cinema_t, 0.001),
		"focus_uv": _r36_focus_uv,
		"impact_flash": snappedf(_r36_impact_flash, 0.001),
		"post_shader_active": _post_shader_active and _post_mat != null and _post_mat.shader != null,
		"ambient_energy": snappedf(env.ambient_light_energy, 0.001) if env != null else 0.0,
		"sun_energy": snappedf(sun_light.light_energy, 0.001) if sun_light != null else 0.0,
	}


func sync_sky_camera_dir(cam_pos: Vector3, tgt_pos: Vector3) -> void:
	if sky_mat == null:
		return
	var cam_fwd := Vector3(tgt_pos.x - cam_pos.x, 0.0, tgt_pos.z - cam_pos.z)
	if cam_fwd.length_squared() > 0.001:
		var fn := cam_fwd.normalized()
		if _last_sky_cam_fwd == Vector3.ZERO or fn.dot(_last_sky_cam_fwd) < 0.996:
			_last_sky_cam_fwd = fn
			sky_mat.set_shader_parameter("cam_forward_xz", fn)


func apply_hero_camera(pos: Vector3, tgt: Vector3, fov_deg: float = 48.0, preset_label: String = "custom") -> Dictionary:
	if hero_cam == null:
		return {}
	hero_cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	hero_cam.fov = fov_deg
	hero_cam.near = CAM_NEAR
	hero_cam.far = CAM_FAR
	hero_cam.look_at_from_position(pos, tgt, Vector3.UP)
	hero_cam.current = true
	sync_hd2d_camera_post_fx(hero_cam)
	sync_sky_camera_dir(pos, tgt)
	return {
		"preset": preset_label,
		"pos": [snappedf(pos.x, 0.01), snappedf(pos.y, 0.01), snappedf(pos.z, 0.01)],
		"target": [snappedf(tgt.x, 0.01), snappedf(tgt.y, 0.01), snappedf(tgt.z, 0.01)],
		"fov_deg": fov_deg,
	}


func _build_horizon_backdrop(mats_obj: Object) -> void:
	_ensure_backdrop_builder().build_horizon_backdrop(mats_obj)


func _build_dust_and_petals() -> void:
	_ensure_backdrop_builder().build_dust_and_petals()


func set_story_atmosphere(preset: String, duration: float = 0.6) -> void:
	var clean: String = preset.strip_edges().to_lower()
	if clean != "day" and clean != "warm_night" and clean != "dawn_mist":
		clean = "day"
	if _story_atmo_cur.is_empty():
		_story_atmo_cur = _get_story_preset_dict(_story_atmosphere)
	_story_atmo_target = clean
	var tgt: Dictionary = _get_story_preset_dict(clean)
	if duration <= 0.01:
		_story_atmo_animating = false
		_story_atmo_t = 1.0
		_story_atmosphere = clean
		_story_atmo_from.clear()
		_story_atmo_to.clear()
		_story_atmo_cur = tgt.duplicate()
		_apply_story_atmosphere_dict(_story_atmo_cur)
		return
	_story_atmo_from = _story_atmo_cur.duplicate()
	_story_atmo_to = tgt
	_story_atmo_t = 0.0
	_story_atmo_dur = maxf(0.05, duration)
	_story_atmo_animating = true
	_story_atmosphere = clean


func get_story_atmosphere() -> String:
	return _story_atmosphere


func _capture_story_day_sky_defaults() -> void:
	var fallbacks: Dictionary = {
		"sky_zenith_color": Color("#0E5EA6"),
		"sky_mid_color": Color("#4498CE"),
		"sky_aqua_horizon": Color(0.737, 0.898, 0.918),
		"sky_peach_mist": Color(0.949, 0.871, 0.753),
		"ground_color": Color(0.220, 0.320, 0.420),
		"cloud_lit_color": Color("#FFF3DE"),
		"cloud_mid_color": Color(0.953, 0.886, 0.769),
		"cloud_shadow_color": Color("#7094B8"),
		"sunbeam_strength": 0.11,
	}
	_story_day_sky_defaults = fallbacks.duplicate()
	if sky_mat == null or sky_mat.shader == null:
		return
	var rid: RID = sky_mat.shader.get_rid()
	for k: String in fallbacks.keys():
		var cur_v: Variant = sky_mat.get_shader_parameter(k)
		if cur_v != null:
			_story_day_sky_defaults[k] = cur_v
		else:
			var def_v: Variant = RenderingServer.shader_get_parameter_default(rid, StringName(k))
			if def_v != null:
				_story_day_sky_defaults[k] = def_v


func _get_story_preset_dict(preset: String) -> Dictionary:
	if _story_day_sky_defaults.is_empty():
		_capture_story_day_sky_defaults()
	var day_sky := _story_day_sky_defaults
	if preset == "warm_night":
		return {
			"sun_dir": Vector3(0.52, -0.46, -0.72).normalized(),
			"sun_color": Color("#8EB4F5"),
			"sun_energy": 0.30,
			"fill_dir": Vector3(-0.44, -0.60, 0.66).normalized(),
			"fill_color": Color("#344C82"),
			"fill_energy": 0.24,
			"bounce_dir": Vector3(-0.32, 0.64, 0.70).normalized(),
			"bounce_color": Color("#FFA854"),
			"bounce_energy": 0.30,
			"ambient_color": Color("#2C3E72"),
			"ambient_sky": 0.24,
			"ambient_energy": 0.54,
			"fog_color": Color("#1F3060"),
			"fog_energy": 0.58,
			"fog_sun_scatter": 0.22,
			"fog_density": 0.0018,
			"fog_aerial_perspective": 0.32,
			"tonemap_exposure": 0.84,
			"adj_contrast": 1.06,
			"adj_saturation": 1.05,
			"adj_brightness": 0.94,
			"glow_intensity": 0.26,
			"glow_threshold": 1.22,
			"sky_zenith_color": Color("#101D42"),
			"sky_mid_color": Color("#1A2D5C"),
			"sky_aqua_horizon": Color("#1D2C56"),
			"sky_peach_mist": Color("#352C4E"),
			"ground_color": Color("#141E3E"),
			"cloud_lit_color": Color("#2D3E6B"),
			"cloud_mid_color": Color("#1A2648"),
			"cloud_shadow_color": Color("#162348"),
			"sunbeam_strength": 0.0,
		}
	if preset == "dawn_mist":
		return {
			"sun_dir": Vector3(0.76, -0.22, -0.61).normalized(),
			"sun_color": Color("#FFAC74"),
			"sun_energy": 1.24,
			"fill_dir": Vector3(-0.48, -0.58, 0.66).normalized(),
			"fill_color": Color("#A8A6EA"),
			"fill_energy": 0.64,
			"bounce_dir": Vector3(-0.35, 0.62, 0.70).normalized(),
			"bounce_color": Color("#F6C4A4"),
			"bounce_energy": 0.26,
			"ambient_color": Color("#A4A2D8"),
			"ambient_sky": 0.56,
			"ambient_energy": 0.90,
			"fog_color": Color("#ECD8E4"),
			"fog_energy": 1.18,
			"fog_sun_scatter": 0.68,
			"fog_density": 0.0022,
			"fog_aerial_perspective": 0.58,
			"tonemap_exposure": 0.98,
			"adj_contrast": 0.98,
			"adj_saturation": 1.04,
			"adj_brightness": 1.02,
			"glow_intensity": 0.24,
			"glow_threshold": 1.22,
			"sky_zenith_color": Color("#425EA8"),
			"sky_mid_color": Color("#8E90CE"),
			"sky_aqua_horizon": Color("#F5B89E"),
			"sky_peach_mist": Color("#FFCA8A"),
			"ground_color": Color("#52506A"),
			"cloud_lit_color": Color("#FFE2CE"),
			"cloud_mid_color": Color("#D8C6DC"),
			"cloud_shadow_color": Color("#7A80A8"),
			"sunbeam_strength": 0.26,
		}
	return {
		"sun_dir": SUN_RAY_DIR.normalized(),
		"sun_color": Color("#FFE2B8"),
		"sun_energy": 1.44,
		"fill_dir": Vector3(-0.48, -0.58, 0.66).normalized(),
		"fill_color": Color("#74A4E0"),
		"fill_energy": 0.60,
		"bounce_dir": Vector3(-0.35, 0.62, 0.70).normalized(),
		"bounce_color": Color("#F2CE9A"),
		"bounce_energy": 0.18,
		"ambient_color": Color("#7A9CC8"),
		"ambient_sky": 0.60,
		"ambient_energy": 0.86,
		"fog_color": Color("#B8DCF0"),
		"fog_energy": 1.02,
		"fog_sun_scatter": 0.45,
		"fog_density": 0.0012,
		"fog_aerial_perspective": 0.42,
		"tonemap_exposure": 0.94,
		"adj_contrast": 1.00,
		"adj_saturation": 1.02,
		"adj_brightness": 1.00,
		"glow_intensity": 0.18,
		"glow_threshold": 1.32,
		"sky_zenith_color": day_sky.get("sky_zenith_color", Color("#0E5EA6")),
		"sky_mid_color": day_sky.get("sky_mid_color", Color("#4498CE")),
		"sky_aqua_horizon": day_sky.get("sky_aqua_horizon", Color(0.737, 0.898, 0.918)),
		"sky_peach_mist": day_sky.get("sky_peach_mist", Color(0.949, 0.871, 0.753)),
		"ground_color": day_sky.get("ground_color", Color(0.220, 0.320, 0.420)),
		"cloud_lit_color": day_sky.get("cloud_lit_color", Color("#FFF3DE")),
		"cloud_mid_color": day_sky.get("cloud_mid_color", Color(0.953, 0.886, 0.769)),
		"cloud_shadow_color": day_sky.get("cloud_shadow_color", Color("#7094B8")),
		"sunbeam_strength": float(day_sky.get("sunbeam_strength", 0.11)),
	}


func _lerp_story_atmosphere_dict(a: Dictionary, b: Dictionary, w: float) -> Dictionary:
	var out: Dictionary = {}
	for k: String in b.keys():
		var va: Variant = a.get(k, b[k])
		var vb: Variant = b[k]
		if vb is Vector3:
			var dv: Vector3 = (va as Vector3).lerp(vb as Vector3, w)
			out[k] = dv.normalized() if dv.length_squared() > 1e-6 else (vb as Vector3).normalized()
		elif vb is Color:
			out[k] = (va as Color).lerp(vb as Color, w)
		else:
			out[k] = lerpf(float(va), float(vb), w)
	return out


func _apply_story_atmosphere_dict(d: Dictionary) -> void:
	if sun_light != null:
		sun_light.look_at_from_position(Vector3.ZERO, d["sun_dir"] as Vector3, Vector3.UP)
		sun_light.light_color = d["sun_color"] as Color
	if fill_light != null:
		fill_light.look_at_from_position(Vector3.ZERO, d["fill_dir"] as Vector3, Vector3.UP)
		fill_light.light_color = d["fill_color"] as Color
	if bounce_light != null:
		bounce_light.look_at_from_position(Vector3.ZERO, d["bounce_dir"] as Vector3, Vector3.UP)
		bounce_light.light_color = d["bounce_color"] as Color

	_base_sun_energy = float(d["sun_energy"])
	_base_fill_energy = float(d["fill_energy"])
	_base_bounce_energy = float(d["bounce_energy"])
	_base_ambient_energy = float(d["ambient_energy"])
	_base_ambient_sky = float(d["ambient_sky"])
	_base_glow_intensity = float(d["glow_intensity"])
	_base_glow_threshold = float(d["glow_threshold"])
	_base_fog_energy = float(d["fog_energy"])
	_base_tonemap_exposure = float(d["tonemap_exposure"])

	if env != null:
		env.ambient_light_color = d["ambient_color"] as Color
		env.fog_light_color = d["fog_color"] as Color
		env.fog_sun_scatter = float(d["fog_sun_scatter"])
		env.fog_density = float(d["fog_density"])
		env.fog_aerial_perspective = float(d["fog_aerial_perspective"])
		env.adjustment_contrast = float(d["adj_contrast"])
		env.adjustment_saturation = float(d["adj_saturation"])
		env.adjustment_brightness = float(d["adj_brightness"])

	if sky_mat != null:
		for sk: String in [
			"sky_zenith_color", "sky_mid_color", "sky_aqua_horizon", "sky_peach_mist",
			"ground_color", "cloud_lit_color", "cloud_mid_color", "cloud_shadow_color", "sunbeam_strength",
		]:
			sky_mat.set_shader_parameter(sk, d[sk])
		sky_mat.set_shader_parameter("sun_dir_world", d["sun_dir"] as Vector3)
	elif _golden_sky != null and _golden_sky.sky_material is ProceduralSkyMaterial:
		var pmat: ProceduralSkyMaterial = _golden_sky.sky_material as ProceduralSkyMaterial
		pmat.sky_top_color = d["sky_zenith_color"] as Color
		pmat.sky_horizon_color = d["sky_aqua_horizon"] as Color
		pmat.ground_bottom_color = d["ground_color"] as Color
		pmat.ground_horizon_color = d["sky_mid_color"] as Color

	_apply_r36_atmosphere_to_lights_and_env()


func _step_story_atmosphere(dt: float) -> void:
	if not _story_atmo_animating:
		return
	_story_atmo_t = minf(1.0, _story_atmo_t + maxf(0.0, dt) / maxf(0.05, _story_atmo_dur))
	var ease_w: float = _story_atmo_t * _story_atmo_t * (3.0 - 2.0 * _story_atmo_t)
	_story_atmo_cur = _lerp_story_atmosphere_dict(_story_atmo_from, _story_atmo_to, ease_w)
	_apply_story_atmosphere_dict(_story_atmo_cur)
	if _story_atmo_t >= 1.0:
		_story_atmo_animating = false
		_story_atmosphere = _story_atmo_target


func _process(dt: float) -> void:
	_step_particles(dt)


func step_particles(dt: float) -> void:
	_step_particles(dt)


func step_animations(dt: float) -> void:
	_step_particles(dt)


func _step_particles(dt: float) -> void:
	_step_story_atmosphere(dt)
	_anim_time += dt
	sync_hd2d_camera_post_fx()
	for sm in _sea_mats:
		if sm != null:
			sm.set_shader_parameter("u_anim_time", _anim_time)
	for gm in _godray_mats:
		if gm != null:
			gm.set_shader_parameter("u_anim_time", _anim_time)
	var vp: Viewport = get_viewport()
	var vp_cam: Camera3D = vp.get_camera_3d() if vp != null else null
	var active_cam: Camera3D = vp_cam if (vp_cam != null and is_instance_valid(vp_cam) and vp_cam.is_inside_tree()) else hero_cam
	var has_cam: bool = (active_cam != null and is_instance_valid(active_cam) and active_cam.is_inside_tree())
	var cam_pos: Vector3 = active_cam.global_position if has_cam else Vector3.ZERO
	var city_part_vis: bool = (not has_cam) or (absf(cam_pos.x) <= 135.0 and cam_pos.z >= -135.0 and cam_pos.z <= 145.0)
	var wheat_vis: bool = (not has_cam) or cam_pos.z < 55.0
	var birds_vis: bool = (not has_cam) or (absf(cam_pos.x) <= 195.0 and cam_pos.z >= -195.0 and cam_pos.z <= 235.0)
	var near_r2: float = 12.25

	if _wheat_mmi != null and is_instance_valid(_wheat_mmi):
		if _wheat_mmi.visible != wheat_vis:
			_wheat_mmi.visible = wheat_vis

	if _wheat_mat != null and wheat_vis:
		_wheat_mat.set_shader_parameter("u_anim_time", _anim_time)

	if _dust_mmi != null:
		if _dust_mmi.visible != city_part_vis:
			_dust_mmi.visible = city_part_vis
		if city_part_vis and _dust_mmi.multimesh != null:
			var mm := _dust_mmi.multimesh
			for i in range(_dust_data.size()):
				var d := _dust_data[i]
				var b: Vector3 = d["base"] as Vector3
				var ph := float(d["phase"])
				var sp := float(d["speed"])
				var amp := float(d["amp"])
				var sc := float(d["scale"])
				var pos := b + Vector3(
					sin(_anim_time * sp + ph) * amp,
					cos(_anim_time * sp * 0.85 + ph * 1.3) * (amp * 0.55),
					cos(_anim_time * sp * 0.70 + ph) * amp
				)
				var use_sc: float = 0.0001 if (has_cam and pos.distance_squared_to(cam_pos) < near_r2) else sc
				mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * use_sc), pos))

	if _petal_mmi != null:
		if _petal_mmi.visible != city_part_vis:
			_petal_mmi.visible = city_part_vis
		if city_part_vis and _petal_mmi.multimesh != null:
			var pm := _petal_mmi.multimesh
			for j in range(_petal_data.size()):
				var pd := _petal_data[j]
				var pos: Vector3 = pd["pos"] as Vector3
				var ph := float(pd["phase"])
				pos.x += (float(pd["vx"]) + sin(_anim_time * 1.4 + ph) * 0.35) * dt
				pos.y += float(pd["vy"]) * dt
				pos.z += (float(pd["vz"]) + cos(_anim_time * 1.1 + ph) * 0.25) * dt
				if pos.y < float(pd["min_y"]):
					pos.y = float(pd["max_y"])
				if pos.x > float(pd["max_x"]):
					pos.x = float(pd["min_x"])
				pd["pos"] = pos
				if has_cam and pos.distance_squared_to(cam_pos) < near_r2:
					pm.set_instance_transform(j, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.0001), pos))
				else:
					var rot_b := Basis.from_euler(Vector3(
						_anim_time * 1.8 + ph,
						_anim_time * 1.2 + ph * 0.7,
						sin(_anim_time * 2.1 + ph) * 0.8
					))
					pm.set_instance_transform(j, Transform3D(rot_b, pos))

	if _bird_mmi != null:
		if birds_vis and _bird_mmi.visible and _bird_mmi.multimesh != null:
			var bm := _bird_mmi.multimesh
			for k in range(_bird_data.size()):
				var bd := _bird_data[k]
				var ctr := bd["center"] as Vector3
				var rx := float(bd["rx"])
				var rz := float(bd["rz"])
				var ph := float(bd["phase"])
				var sp := float(bd["speed"])
				var ang := ph + _anim_time * sp
				var pos := Vector3(
					ctr.x + cos(ang) * rx,
					ctr.y + sin(_anim_time * 0.75 + ph) * float(bd["bob_amp"]),
					ctr.z + sin(ang) * rz
				)
				var vel := Vector3(-sin(ang) * rx * sp, 0.0, cos(ang) * rz * sp)
				var yaw := atan2(-vel.x, -vel.z)
				var bank := 0.24 * signf(sp)
				var flap := 0.72 + 0.36 * sin(_anim_time * 7.5 + ph * 2.0)
				var sc := float(bd["scale"])
				var b := Basis.from_euler(Vector3(0.0, yaw, bank)).scaled(Vector3(sc, sc * flap, sc))
				bm.set_instance_transform(k, Transform3D(b, pos))


func get_lighting_summary() -> Dictionary:
	return {
		"sun_energy": sun_light.light_energy if sun_light != null else 0.0,
		"shadow_mode": "SHADOW_PARALLEL_2_SPLITS",
		"shadow_max_distance": sun_light.directional_shadow_max_distance if sun_light != null else 0.0,
		"msaa": "MSAA_4X",
		"screen_space_aa": "DISABLED",
		"taa": false,
		"tilt_shift_enabled": _tilt_shift_enabled,
		"indoor_blend": snappedf(_indoor_blend, 0.01),
		"glow_hdr_threshold": env.glow_hdr_threshold if env != null else 0.0,
		"glow_intensity": env.glow_intensity if env != null else 0.0,
		"fog_depth_begin": env.fog_depth_begin if env != null else 0.0,
		"fog_depth_end": env.fog_depth_end if env != null else 0.0,
		"fog_density": env.fog_density if env != null else 0.0,
		"fog_height": env.fog_height if env != null else 0.0,
		"wheat_instances": _wheat_mmi.multimesh.instance_count if (_wheat_mmi != null and _wheat_mmi.multimesh != null) else 0,
		"bird_instances": _bird_mmi.multimesh.instance_count if (_bird_mmi != null and _bird_mmi.multimesh != null) else 0,
		"godray_count": _godray_mats.size(),
		"north_hills_repositioned": _r37_repositioned_north_hills,
		"outer_wheat_filtered": _filtered_outer_wheat_count,
		"r36_post_shader_active": _post_shader_active,
		"combat_t": snappedf(_r36_combat_t, 0.001),
		"cinema_t": snappedf(_r36_cinema_t, 0.001),
		"r37_north_hills_repositioned": _r37_repositioned_north_hills,
		"r37_north_peaks_repositioned": _r37_repositioned_north_peaks,
		"r37_outer_wheat_filtered": _r37_filtered_outer_wheat_count,
		"r38_south_islands_repositioned": _r38_repositioned_south_islands,
		"r38_south_peaks_repositioned": _r38_repositioned_south_peaks,
		"r39_continental_plains_built": _r39_continental_plains_built,
		"r39_south_only_sea_built": _r39_south_only_sea_built,
		"r39_pushed_east_hills": _r39_pushed_east_hills,
		"r39_pushed_west_hills": _r39_pushed_west_hills,
		"r39_pushed_north_hills": _r39_pushed_north_hills,
		"r39_wheat_filtered": _r39_filtered_wheat_count,
		"r40_pushed_west_hills": _r40_pushed_west_hills,
		"r40_closest_west_hill_x": snappedf(_r40_closest_west_hill_x, 0.1),
		"r40_west_mill_clearance_ok": (_r40_closest_west_hill_x < R40_WEST_CLEARANCE_MAX_X),
		"r40_filtered_mill_wheat": _r40_filtered_mill_wheat,
	}

