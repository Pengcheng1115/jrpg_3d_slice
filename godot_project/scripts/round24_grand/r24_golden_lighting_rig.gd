extends Node3D
class_name R24GoldenLightingRig

## Round 21 Frozen Golden-Hour Lighting Rig & Camera Director
## Preserves the exact calibrated golden-hour lighting from Stage 2.5/3 while adapting
## volumetric sunbeam volumes and horizon far-plane for the expanded 4-tier town.

const SKY_SHADER_PATH := "res://shaders/round20_stage3/golden_hour_sky_s3.gdshader"
const SHADER_TILT_SHIFT_GRADE := "res://shaders/round24_grand/r24_tilt_shift_grade.gdshader"

const SUN_RAY_DIR := Vector3(0.88, -0.36, -0.30)
const SUN_RAY_DIR_3B := Vector3(0.24, -0.38, -0.89)
const SUN_RAY_DIR_3C := Vector3(0.66, -0.42, -0.62)

const CAM_PRESETS := {
	"r21_aerial": {
		"pos": Vector3(-28.0, 48.0, 88.0),
		"tgt": Vector3(-3.0, 18.0, -6.0),
		"fov": 56.0,
	},
	"r21_plaza": {
		"pos": Vector3(-16.5, 32.0, 15.5),
		"tgt": Vector3(2.0, 29.5, -24.0),
		"fov": 54.0,
	},
	"r21_cliff": {
		"pos": Vector3(26.0, 24.5, 58.0),
		"tgt": Vector3(-4.0, 16.0, -4.0),
		"fov": 60.0,
	},
	"r21_bridge": {
		"pos": Vector3(-68.0, 22.0, 22.0),
		"tgt": Vector3(-8.0, 18.0, -14.0),
		"fov": 60.0,
	},
	"r21_harbor": {
		"pos": Vector3(-15.0, 24.0, 74.0),
		"tgt": Vector3(-8.0, 11.0, 6.0),
		"fov": 58.0,
	},
}

var sun_light: DirectionalLight3D = null
var fill_light: DirectionalLight3D = null
var bounce_light: DirectionalLight3D = null
var world_env: WorldEnvironment = null
var env: Environment = null
var sky_mat: ShaderMaterial = null
var _golden_sky: Sky = null
var _last_sky_cam_fwd: Vector3 = Vector3.ZERO
var hero_cam: Camera3D = null
var cam_attrs: CameraAttributesPractical = null
var sunbeam_root: Node3D = null
var _interior_lights_root: Node3D = null

var _active_mode: String = "s3_golden_hour_3c"
var _active_preset: String = "r21_aerial"

var _post_layer: CanvasLayer = null
var _post_rect: ColorRect = null
var _post_mat: ShaderMaterial = null
var _tilt_shift_enabled: bool = true
var _lookdev_r24_enabled: bool = true
var _indoor_blend: float = 0.0
var _living_world_mgr: Node = null


func setup_rig(p_cam: Camera3D = null) -> void:
	if p_cam != null:
		hero_cam = p_cam
	else:
		hero_cam = get_parent().get_node_or_null("HeroCamera") as Camera3D
	if hero_cam == null:
		hero_cam = Camera3D.new()
		hero_cam.name = "HeroCamera"
		add_child(hero_cam)

	hero_cam.near = 0.2
	hero_cam.far = 640.0
	hero_cam.current = true

	cam_attrs = CameraAttributesPractical.new()
	cam_attrs.dof_blur_far_enabled = false
	cam_attrs.dof_blur_near_enabled = false
	hero_cam.attributes = cam_attrs

	_ensure_lights_and_env()
	_ensure_sunbeam_fog_volumes()
	_ensure_post_grade_layer()
	apply_lighting_mode("s3_golden_hour_3c")
	apply_camera_preset("r21_aerial")


func _ensure_lights_and_env() -> void:
	sun_light = get_node_or_null("SunLight") as DirectionalLight3D
	if sun_light == null:
		sun_light = DirectionalLight3D.new()
		sun_light.name = "SunLight"
		add_child(sun_light)

	fill_light = get_node_or_null("SkyFillLight") as DirectionalLight3D
	if fill_light == null:
		fill_light = DirectionalLight3D.new()
		fill_light.name = "SkyFillLight"
		add_child(fill_light)

	bounce_light = get_node_or_null("GroundBounceLight") as DirectionalLight3D
	if bounce_light == null:
		bounce_light = DirectionalLight3D.new()
		bounce_light.name = "GroundBounceLight"
		add_child(bounce_light)

	world_env = get_node_or_null("WorldEnvironment") as WorldEnvironment
	if world_env == null:
		world_env = WorldEnvironment.new()
		world_env.name = "WorldEnvironment"
		add_child(world_env)

	env = Environment.new()
	world_env.environment = env

	var vp := get_viewport()
	if vp != null:
		vp.msaa_3d = Viewport.MSAA_2X
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
		vp.use_taa = false
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW)
	RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_LOW, true, 0.5, 2, 45.0, 260.0)


func _configure_golden_sky(target_env: Environment) -> void:
	if _golden_sky == null:
		var sh := load(SKY_SHADER_PATH) as Shader
		_golden_sky = Sky.new()
		var preset: Dictionary = CAM_PRESETS["r21_plaza"]
		var p_pos: Vector3 = preset["pos"] as Vector3
		var p_tgt: Vector3 = preset["tgt"] as Vector3
		var cam_fwd := Vector3(p_tgt.x - p_pos.x, 0.0, p_tgt.z - p_pos.z).normalized()
		if sh != null:
			sky_mat = ShaderMaterial.new()
			sky_mat.shader = sh
			sky_mat.set_shader_parameter("sky_zenith_color", Color("#0E66B5"))
			sky_mat.set_shader_parameter("sky_mid_color", Color("#47A6DB"))
			sky_mat.set_shader_parameter("sky_aqua_horizon", Color("#BCE5EA"))
			sky_mat.set_shader_parameter("sky_peach_mist", Color("#F2DEC0"))
			sky_mat.set_shader_parameter("ground_color", Color("#2C5660"))
			sky_mat.set_shader_parameter("cloud_lit_color", Color("#FFF9E4"))
			sky_mat.set_shader_parameter("cloud_mid_color", Color("#F3E2C5"))
			sky_mat.set_shader_parameter("cloud_shadow_color", Color("#8FA8C6"))
			sky_mat.set_shader_parameter("cloud_coverage", 0.0)
			sky_mat.set_shader_parameter("cloud_drift_speed", 0.003)
			sky_mat.set_shader_parameter("sunbeam_strength", 0.11)
			sky_mat.set_shader_parameter("sunbeam_source_dir", -SUN_RAY_DIR.normalized())
			sky_mat.set_shader_parameter("cam_forward_xz", cam_fwd)
			_last_sky_cam_fwd = cam_fwd
			_golden_sky.sky_material = sky_mat
		else:
			var psky := ProceduralSkyMaterial.new()
			psky.sky_top_color = Color("#0E66B5")
			psky.sky_horizon_color = Color("#BCE5EA")
			psky.ground_bottom_color = Color("#2C5660")
			psky.ground_horizon_color = Color("#F2DEC0")
			_golden_sky.sky_material = psky
		_golden_sky.radiance_size = Sky.RADIANCE_SIZE_32
		_golden_sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	if target_env.background_mode != Environment.BG_SKY:
		target_env.background_mode = Environment.BG_SKY
	if target_env.sky != _golden_sky:
		target_env.sky = _golden_sky


func _ensure_sunbeam_fog_volumes() -> void:
	sunbeam_root = get_node_or_null("SunbeamFogVolumes") as Node3D
	if sunbeam_root != null:
		return
	sunbeam_root = Node3D.new()
	sunbeam_root.name = "SunbeamFogVolumes"
	add_child(sunbeam_root)

	var ray_n := SUN_RAY_DIR.normalized()
	var beam_specs: Array[Dictionary] = [
		{"name": "SunbeamShaft_WestRim",  "pos": Vector3(-19.5, 31.8, -10.5), "size": Vector3(1.5, 1.4, 22.0), "density": 0.022},
		{"name": "SunbeamShaft_MidNorth", "pos": Vector3(-4.5,  34.6, -22.0), "size": Vector3(1.6, 1.5, 24.0), "density": 0.020},
		{"name": "SunbeamShaft_Windmill", "pos": Vector3(2.2,   39.5, -31.5), "size": Vector3(1.8, 1.6, 26.0), "density": 0.018},
	]
	for spec_v in beam_specs:
		var spec := spec_v as Dictionary
		var fv := FogVolume.new()
		fv.name = str(spec["name"])
		fv.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
		fv.size = spec["size"] as Vector3
		var pos: Vector3 = spec["pos"] as Vector3
		fv.look_at_from_position(pos, pos + ray_n, Vector3.UP)

		var fm := FogMaterial.new()
		fm.density = float(spec["density"])
		fm.albedo = Color("#FFE6BA")
		fm.emission = Color("#FFD482") * 0.12
		fm.edge_fade = 0.58
		fm.height_falloff = 0.18
		fv.material = fm
		sunbeam_root.add_child(fv)
	sunbeam_root.visible = true


func apply_lighting_mode(mode_name: String) -> void:
	_active_mode = mode_name
	if env == null or sun_light == null:
		return

	if mode_name == "interior_warm":
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color("#9C9183")
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color("#FFE4C2")
		env.ambient_light_energy = 0.65
		env.ambient_light_sky_contribution = 0.0
		env.volumetric_fog_enabled = false
		env.sdfgi_enabled = false
		env.fog_enabled = false
		env.ssao_enabled = true
		env.ssao_intensity = 1.20
		env.ssao_radius = 0.60
		env.glow_enabled = true
		env.glow_intensity = 0.22
		env.glow_hdr_threshold = 1.15
		env.tonemap_mode = Environment.TONE_MAPPER_ACES
		env.tonemap_exposure = 1.04
		env.tonemap_white = 2.2
		env.adjustment_enabled = true
		env.adjustment_contrast = 1.06
		env.adjustment_saturation = 1.04
		env.adjustment_brightness = 1.0

		sun_light.look_at_from_position(Vector3.ZERO, Vector3(-0.35, -0.75, -0.56).normalized(), Vector3.UP)
		sun_light.light_color = Color("#FFE3BE")
		sun_light.light_energy = 0.58
		sun_light.shadow_enabled = false

		fill_light.look_at_from_position(Vector3.ZERO, Vector3(0.45, -0.50, 0.72).normalized(), Vector3.UP)
		fill_light.light_color = Color("#C2D2E8")
		fill_light.light_energy = 0.35
		fill_light.shadow_enabled = false
		if bounce_light != null:
			bounce_light.light_energy = 0.0
			bounce_light.shadow_enabled = false
		if sunbeam_root != null:
			sunbeam_root.visible = false
		_update_post_grade_uniforms()
		return

	_configure_golden_sky(env)

	var is_3b := (mode_name == "s3_golden_hour_3b")
	var is_3c := (mode_name == "s3_golden_hour_3c")
	var is_3bc := is_3b or is_3c
	var raw_ray := SUN_RAY_DIR_3C if is_3c else (SUN_RAY_DIR_3B if is_3b else SUN_RAY_DIR)
	var ray_n := raw_ray.normalized()
	sun_light.look_at_from_position(Vector3.ZERO, ray_n, Vector3.UP)
	if _lookdev_r24_enabled:
		# C2_03 Honey-Gold Golden-Hour Calibration: warmer sunlit gold + richer cool-blue shadow fill
		sun_light.light_color = Color("#FFDC9E") if is_3bc else Color("#FFDFAA")
		sun_light.light_energy = 2.18 if is_3c else (2.14 if is_3b else 2.18)
	else:
		sun_light.light_color = Color("#FFE0B0") if is_3bc else Color("#FFE0B2")
		sun_light.light_energy = 2.08 if is_3c else (2.06 if is_3b else 2.12)
	sun_light.shadow_enabled = true
	sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun_light.directional_shadow_max_distance = 125.0
	sun_light.directional_shadow_blend_splits = false
	sun_light.shadow_opacity = 1.0
	sun_light.shadow_bias = 0.025
	sun_light.shadow_normal_bias = 1.0
	sun_light.shadow_blur = 1.10

	fill_light.look_at_from_position(Vector3.ZERO, Vector3(-0.55, -0.58, 0.60).normalized(), Vector3.UP)
	if _lookdev_r24_enabled:
		fill_light.light_color = Color("#4B7BD4") if is_3bc else Color("#5282D8")
		fill_light.light_energy = 0.48 if is_3bc else 0.50
	else:
		fill_light.light_color = Color("#5682D4") if is_3bc else Color("#5B88D6")
		fill_light.light_energy = 0.42 if is_3bc else 0.45
	fill_light.shadow_enabled = false

	if bounce_light != null:
		bounce_light.look_at_from_position(Vector3.ZERO, Vector3(-0.42, 0.58, 0.69).normalized(), Vector3.UP)
		bounce_light.light_color = Color("#F7C272") if _lookdev_r24_enabled else Color("#F5C57D")
		bounce_light.light_energy = 0.26 if _lookdev_r24_enabled else 0.24
		bounce_light.shadow_enabled = false

	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	if _lookdev_r24_enabled:
		env.ambient_light_color = Color("#4565A4") if is_3bc else Color("#46649E")
		env.ambient_light_sky_contribution = 0.54
	else:
		env.ambient_light_color = Color("#4B689E") if is_3bc else Color("#4B6496")
		env.ambient_light_sky_contribution = 0.52
	env.ambient_light_energy = 1.0

	# Disable dynamic SDFGI cascade rebuilds to eliminate RTX 3060 frame spikes and shadow shimmer;
	# GroundBounceLight + calibrated Ambient Sky preserves C2 golden-hour bounce warmth.
	env.sdfgi_enabled = false

	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color("#A8CAD4") if _lookdev_r24_enabled else Color("#9FC5D2")
	env.fog_light_energy = 0.94 if _lookdev_r24_enabled else 0.92
	env.fog_sun_scatter = 0.18 if _lookdev_r24_enabled else 0.16
	env.fog_depth_begin = 175.0
	env.fog_depth_end = 420.0
	env.fog_density = 0.07
	env.fog_sky_affect = 0.04

	env.volumetric_fog_enabled = false
	env.volumetric_fog_density = 0.0010
	env.volumetric_fog_albedo = Color("#FFE6BA")
	env.volumetric_fog_emission = Color("#000000")
	env.volumetric_fog_emission_energy = 0.0
	env.volumetric_fog_anisotropy = 0.78
	env.volumetric_fog_length = 95.0
	env.volumetric_fog_detail_spread = 2.0
	env.volumetric_fog_sky_affect = 0.02
	if sunbeam_root != null:
		sunbeam_root.visible = false

	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	if _lookdev_r24_enabled:
		env.tonemap_exposure = 0.98 if is_3bc else 0.99
		env.tonemap_white = 2.8
		env.adjustment_enabled = true
		env.adjustment_contrast = 1.12
		env.adjustment_saturation = 1.02
		env.adjustment_brightness = 1.01
	else:
		env.tonemap_exposure = 0.96 if is_3bc else 0.97
		env.tonemap_white = 2.5
		env.adjustment_enabled = true
		env.adjustment_contrast = 1.10
		env.adjustment_saturation = 0.94
		env.adjustment_brightness = 1.0

	env.ssao_enabled = true
	env.ssao_intensity = 2.10
	env.ssao_radius = 0.82
	env.ssao_power = 1.45
	env.ssao_detail = 0.25
	env.ssao_horizon = 0.06
	env.ssao_sharpness = 0.94

	env.glow_enabled = true
	if _lookdev_r24_enabled:
		env.glow_intensity = 0.22
		env.glow_bloom = 0.03
		env.glow_hdr_threshold = 1.18
	else:
		env.glow_intensity = 0.18
		env.glow_bloom = 0.02
		env.glow_hdr_threshold = 1.22
	env.glow_hdr_scale = 1.25
	_update_post_grade_uniforms()


func _ensure_post_grade_layer() -> void:
	if _post_layer != null and is_instance_valid(_post_layer):
		return
	_post_layer = get_node_or_null("R24LookdevPostLayer") as CanvasLayer
	if _post_layer == null:
		_post_layer = CanvasLayer.new()
		_post_layer.name = "R24LookdevPostLayer"
		# Strictly below UI Style A HUD layers (layer >= 10)
		_post_layer.layer = 0
		add_child(_post_layer)

	_post_rect = _post_layer.get_node_or_null("TiltShiftGradeRect") as ColorRect
	if _post_rect == null:
		_post_rect = ColorRect.new()
		_post_rect.name = "TiltShiftGradeRect"
		_post_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_post_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_post_rect.color = Color.WHITE
		_post_layer.add_child(_post_rect)

	var sh := load(SHADER_TILT_SHIFT_GRADE) as Shader
	if sh != null:
		_post_mat = ShaderMaterial.new()
		_post_mat.shader = sh
		_post_rect.material = _post_mat
	_update_post_grade_uniforms()


func _update_post_grade_uniforms() -> void:
	var eff_tilt := _tilt_shift_enabled and _lookdev_r24_enabled
	var eff_grade := _lookdev_r24_enabled
	var eff_indoor := 1.0 if _active_mode == "interior_warm" else _indoor_blend
	if _post_layer != null and is_instance_valid(_post_layer):
		_post_layer.visible = eff_tilt or eff_grade
	if _post_mat != null:
		_post_mat.set_shader_parameter("tilt_shift_enabled", 1.0 if eff_tilt else 0.0)
		_post_mat.set_shader_parameter("grade_enabled", 1.0 if eff_grade else 0.0)
		_post_mat.set_shader_parameter("indoor_blend", clampf(eff_indoor, 0.0, 1.0))


func set_tilt_shift_enabled(enabled: bool) -> void:
	_tilt_shift_enabled = enabled
	_update_post_grade_uniforms()


func is_tilt_shift_enabled() -> bool:
	return _tilt_shift_enabled


func toggle_tilt_shift() -> bool:
	_tilt_shift_enabled = not _tilt_shift_enabled
	_update_post_grade_uniforms()
	return _tilt_shift_enabled


func set_indoor_blend(b: float) -> void:
	_indoor_blend = clampf(b, 0.0, 1.0)
	_update_post_grade_uniforms()


func bind_living_world_manager(mgr: Node) -> void:
	_living_world_mgr = mgr
	if _living_world_mgr != null and is_instance_valid(_living_world_mgr) and _living_world_mgr.has_method("set_material_detail_enabled"):
		_living_world_mgr.call("set_material_detail_enabled", _lookdev_r24_enabled)


func set_lookdev_r24_enabled(enabled: bool) -> void:
	_lookdev_r24_enabled = enabled
	apply_lighting_mode(_active_mode)
	_update_post_grade_uniforms()
	if _living_world_mgr != null and is_instance_valid(_living_world_mgr) and _living_world_mgr.has_method("set_material_detail_enabled"):
		_living_world_mgr.call("set_material_detail_enabled", enabled)
	elif is_inside_tree() and get_tree() != null:
		for n in get_tree().get_nodes_in_group("r24_living_world_manager"):
			if n != null and is_instance_valid(n) and n.has_method("set_material_detail_enabled"):
				n.call("set_material_detail_enabled", enabled)


func is_lookdev_r24_enabled() -> bool:
	return _lookdev_r24_enabled


func set_sky_cloud_coverage(cov: float) -> void:
	if sky_mat != null:
		sky_mat.set_shader_parameter("cloud_coverage", cov)


func apply_camera_preset(preset_name: String = "r21_aerial") -> Dictionary:
	_active_preset = preset_name
	var d: Dictionary = CAM_PRESETS.get(preset_name, CAM_PRESETS["r21_aerial"]) as Dictionary
	var pos: Vector3 = d["pos"] as Vector3
	var tgt: Vector3 = d["tgt"] as Vector3
	var fov_deg: float = float(d["fov"])
	if sky_mat != null:
		sky_mat.set_shader_parameter("cloud_coverage", 0.0)
	return apply_hero_camera(pos, tgt, fov_deg, preset_name)


func apply_hero_camera(
	pos: Vector3,
	tgt: Vector3,
	fov_deg: float = 54.0,
	preset_label: String = "custom"
) -> Dictionary:
	if hero_cam == null:
		return {}
	hero_cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	hero_cam.fov = fov_deg
	hero_cam.near = 0.2
	hero_cam.far = 640.0
	hero_cam.look_at_from_position(pos, tgt, Vector3.UP)
	hero_cam.current = true
	sync_sky_camera_dir(pos, tgt)
	var diff := tgt - pos
	var horiz := Vector2(diff.x, diff.z).length()
	return {
		"preset": preset_label,
		"pos": [snappedf(pos.x, 0.01), snappedf(pos.y, 0.01), snappedf(pos.z, 0.01)],
		"target": [snappedf(tgt.x, 0.01), snappedf(tgt.y, 0.01), snappedf(tgt.z, 0.01)],
		"fov_deg": fov_deg,
		"tilt_deg": snappedf(rad_to_deg(atan2(diff.y, maxf(0.001, horiz))), 0.1),
		"yaw_deg": snappedf(rad_to_deg(atan2(-diff.x, -diff.z)), 0.1),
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


func detach_interior_lights_to(target: Node3D) -> void:
	if _interior_lights_root == null or not is_instance_valid(_interior_lights_root) or target == null:
		return
	var children := _interior_lights_root.get_children()
	for ch in children:
		_interior_lights_root.remove_child(ch)
		target.add_child(ch)


func _ensure_interior_lights_root() -> Node3D:
	if _interior_lights_root != null and is_instance_valid(_interior_lights_root):
		return _interior_lights_root
	_interior_lights_root = Node3D.new()
	_interior_lights_root.name = "InteriorDynamicLights"
	add_child(_interior_lights_root)
	return _interior_lights_root


func attach_interior_warm_light(
	world_pos: Vector3,
	light_color: Color = Color("#FFD694"),
	energy: float = 0.90,
	range_m: float = 9.5,
	node_name: String = "InteriorWarmLight"
) -> OmniLight3D:
	var root := _ensure_interior_lights_root()
	var ol := OmniLight3D.new()
	ol.name = node_name
	ol.position = world_pos
	ol.light_color = light_color
	ol.light_energy = energy
	ol.omni_range = range_m
	ol.omni_attenuation = 1.25
	ol.shadow_enabled = false
	root.add_child(ol)
	return ol


func attach_interior_hearth_fire(world_pos: Vector3, light_name: String, col: Color, energy: float, range_m: float) -> void:
	var root := _ensure_interior_lights_root()
	var ol := OmniLight3D.new()
	ol.name = light_name
	ol.position = world_pos + Vector3(0.0, 0.35, 0.0)
	ol.light_color = col
	ol.light_energy = energy
	ol.omni_range = range_m
	ol.omni_attenuation = 1.4
	ol.shadow_enabled = false
	root.add_child(ol)


func attach_interior_magic_aura(
	world_pos: Vector3,
	light_name: String = "InteriorArcaneAura",
	aura_color: Color = Color("#5CD8CC"),
	energy: float = 1.55,
	range_m: float = 7.2
) -> OmniLight3D:
	var root := _ensure_interior_lights_root()
	var ol := OmniLight3D.new()
	ol.name = light_name
	ol.position = world_pos + Vector3(0.0, 0.75, 0.0)
	ol.light_color = aura_color
	ol.light_energy = energy
	ol.omni_range = range_m
	ol.omni_attenuation = 1.4
	ol.shadow_enabled = false
	root.add_child(ol)
	return ol


func clear_interior_lights() -> void:
	if _interior_lights_root == null or not is_instance_valid(_interior_lights_root):
		return
	for ch in _interior_lights_root.get_children():
		_interior_lights_root.remove_child(ch)
		ch.queue_free()


func clear_interior_effects() -> void:
	clear_interior_lights()


func get_lighting_summary() -> Dictionary:
	if env == null or sun_light == null:
		return {}
	var active_sun := SUN_RAY_DIR_3C if _active_mode == "s3_golden_hour_3c" else (SUN_RAY_DIR_3B if _active_mode == "s3_golden_hour_3b" else SUN_RAY_DIR)
	return {
		"mode": _active_mode,
		"preset": _active_preset,
		"sun_dir": [snappedf(active_sun.x, 0.001), snappedf(active_sun.y, 0.001), snappedf(active_sun.z, 0.001)],
		"sun_color": sun_light.light_color.to_html(false),
		"sun_energy": sun_light.light_energy,
		"shadow_opacity": sun_light.shadow_opacity,
		"fill_color": fill_light.light_color.to_html(false) if fill_light != null else "",
		"fill_energy": fill_light.light_energy if fill_light != null else 0.0,
		"ambient_sky_contribution": env.ambient_light_sky_contribution,
		"sdfgi_enabled": env.sdfgi_enabled,
		"exposure": env.tonemap_exposure,
		"contrast": env.adjustment_contrast,
		"saturation": env.adjustment_saturation,
		"tilt_shift_enabled": _tilt_shift_enabled,
		"lookdev_r24_enabled": _lookdev_r24_enabled,
		"indoor_blend": snappedf(_indoor_blend, 0.001),
	}
