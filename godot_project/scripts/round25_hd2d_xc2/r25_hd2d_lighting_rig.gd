extends Node3D
class_name R25HD2DLightingRig

## Round 25 HD-2D Golden-Hour Lighting Rig & Anti-Blur Post Pipeline
## - Strictly disables FXAA & TAA, enables crisp MSAA 4X so nearest-neighbor pixel art never blurs!
## - Golden-hour low sun (4 splits, 2048px shadows) + cool sky-indigo fill + sandstone bounce
## - Windbell golden-hour sky shader + distant teal-peach canyon horizon fog
## - ACES tonemapper + gentle lantern/hearth glow (hdr_threshold = 1.15, intensity = 0.28)
## - Floating golden dust motes & windbell petals MultiMeshInstance3D
## - CanvasLayer 0 extreme-edge tilt-shift bokeh toggleable via [T] + indoor 0.15x blend

const SKY_SHADER_PATH := "res://shaders/round20_stage3/golden_hour_sky_s3.gdshader"
const TILT_SHIFT_SHADER_PATH := "res://shaders/round25_hd2d_xc2/r25_hd2d_tilt_shift_dof.gdshader"

const SUN_RAY_DIR := Vector3(0.56, -0.44, -0.70)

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
var _tilt_shift_enabled: bool = true
var _indoor_blend: float = 0.0

var _dust_mmi: MultiMeshInstance3D = null
var _dust_data: Array[Dictionary] = []
var _petal_mmi: MultiMeshInstance3D = null
var _petal_data: Array[Dictionary] = []
var _anim_time: float = 0.0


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
	hero_cam.far = 520.0
	hero_cam.current = true

	var vp := get_viewport()
	if vp != null:
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
		vp.msaa_3d = Viewport.MSAA_4X
		vp.use_taa = false
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM)
	RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_LOW, true, 0.5, 2, 40.0, 220.0)

	_ensure_lights_and_env()
	_configure_golden_hour_lighting()
	_ensure_post_layer()
	_build_dust_and_petals()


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


func _configure_golden_hour_lighting() -> void:
	var sun_dir := SUN_RAY_DIR.normalized()
	sun_light.look_at_from_position(Vector3.ZERO, sun_dir, Vector3.UP)
	sun_light.light_color = Color("#FFDC9E")
	sun_light.light_energy = 1.98
	sun_light.shadow_enabled = true
	sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun_light.directional_shadow_max_distance = 135.0
	sun_light.directional_shadow_blend_splits = false
	sun_light.shadow_opacity = 0.92
	sun_light.shadow_bias = 0.025
	sun_light.shadow_normal_bias = 1.0
	sun_light.shadow_blur = 1.05

	fill_light.look_at_from_position(Vector3.ZERO, Vector3(-0.48, -0.58, 0.66).normalized(), Vector3.UP)
	fill_light.light_color = Color("#5484DA")
	fill_light.light_energy = 0.50
	fill_light.shadow_enabled = false

	bounce_light.look_at_from_position(Vector3.ZERO, Vector3(-0.35, 0.62, 0.70).normalized(), Vector3.UP)
	bounce_light.light_color = Color("#F8C478")
	bounce_light.light_energy = 0.25
	bounce_light.shadow_enabled = false

	_configure_golden_sky(env)

	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = Color("#5A78B4")
	env.ambient_light_sky_contribution = 0.54
	env.ambient_light_energy = 0.96

	env.sdfgi_enabled = false
	env.volumetric_fog_enabled = false

	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color("#C4DEE3")
	env.fog_light_energy = 0.96
	env.fog_sun_scatter = 0.24
	env.fog_depth_begin = 62.0
	env.fog_depth_end = 195.0
	env.fog_density = 0.28
	env.fog_sky_affect = 0.08

	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.98
	env.tonemap_white = 2.6
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.03
	env.adjustment_brightness = 1.00

	env.ssao_enabled = true
	env.ssao_intensity = 1.50
	env.ssao_radius = 0.72
	env.ssao_power = 1.35
	env.ssao_detail = 0.25
	env.ssao_horizon = 0.06
	env.ssao_sharpness = 0.94

	# Restrained glow so lanterns warm subtly without blowing out bakery/character highlights
	env.glow_enabled = true
	env.glow_hdr_threshold = 1.35
	env.glow_intensity = 0.16
	env.glow_bloom = 0.02
	env.glow_hdr_scale = 1.20


func _configure_golden_sky(target_env: Environment) -> void:
	if _golden_sky == null:
		var sh := load(SKY_SHADER_PATH) as Shader
		_golden_sky = Sky.new()
		var cam_fwd := Vector3(0.0, 0.0, -1.0)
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
			sky_mat.set_shader_parameter("cloud_coverage", 0.56)
			sky_mat.set_shader_parameter("cloud_drift_speed", 0.003)
			sky_mat.set_shader_parameter("sunbeam_strength", 0.14)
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

	target_env.background_mode = Environment.BG_SKY
	target_env.sky = _golden_sky


func _ensure_post_layer() -> void:
	if _post_layer != null and is_instance_valid(_post_layer):
		return
	_post_layer = get_node_or_null("R25PostLayer") as CanvasLayer
	if _post_layer == null:
		_post_layer = CanvasLayer.new()
		_post_layer.name = "R25PostLayer"
		# Strictly layer 0 (below HUD layers >= 10)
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

	var sh := load(TILT_SHIFT_SHADER_PATH) as Shader
	if sh != null:
		_post_mat = ShaderMaterial.new()
		_post_mat.shader = sh
		_post_rect.material = _post_mat
	_update_post_uniforms()


func _update_post_uniforms() -> void:
	if _post_mat == null:
		return
	_post_mat.set_shader_parameter("tilt_shift_enabled", 1.0 if _tilt_shift_enabled else 0.0)
	_post_mat.set_shader_parameter("grade_enabled", 1.0)
	_post_mat.set_shader_parameter("indoor_blend", clampf(_indoor_blend, 0.0, 1.0))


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
	_indoor_blend = clampf(b, 0.0, 1.0)
	_update_post_uniforms()
	if env != null:
		env.tonemap_exposure = lerpf(1.00, 1.04, _indoor_blend)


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
	hero_cam.near = 0.2
	hero_cam.far = 520.0
	hero_cam.look_at_from_position(pos, tgt, Vector3.UP)
	hero_cam.current = true
	sync_sky_camera_dir(pos, tgt)
	return {
		"preset": preset_label,
		"pos": [snappedf(pos.x, 0.01), snappedf(pos.y, 0.01), snappedf(pos.z, 0.01)],
		"target": [snappedf(tgt.x, 0.01), snappedf(tgt.y, 0.01), snappedf(tgt.z, 0.01)],
		"fov_deg": fov_deg,
	}


func _build_dust_and_petals() -> void:
	if _dust_mmi != null and is_instance_valid(_dust_mmi):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 25025

	# 1. Floating Golden Dust Motes (across Market Street, Fountain Plaza & Tavern Atrium)
	var dust_count := 130
	var dust_mm := MultiMesh.new()
	dust_mm.transform_format = MultiMesh.TRANSFORM_3D
	dust_mm.instance_count = dust_count
	var dust_mesh := BoxMesh.new()
	dust_mesh.size = Vector3(0.024, 0.024, 0.024)
	var dust_mat := StandardMaterial3D.new()
	dust_mat.albedo_color = Color("#FFE69C", 0.78)
	dust_mat.emission_enabled = true
	dust_mat.emission = Color("#FFD468")
	dust_mat.emission_energy_multiplier = 1.10
	dust_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dust_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dust_mesh.material = dust_mat
	dust_mm.mesh = dust_mesh

	_dust_mmi = MultiMeshInstance3D.new()
	_dust_mmi.name = "GoldenDustMotes"
	_dust_mmi.multimesh = dust_mm
	_dust_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dust_mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(_dust_mmi)

	_dust_data.clear()
	for i in range(dust_count):
		var p := Vector3(rng.randf_range(-20.0, 18.0), rng.randf_range(0.8, 9.2), rng.randf_range(-22.0, 29.0))
		_dust_data.append({
			"base": p,
			"phase": rng.randf_range(0.0, TAU),
			"speed": rng.randf_range(0.45, 0.95),
			"amp": rng.randf_range(0.24, 0.52),
			"scale": rng.randf_range(0.65, 1.15),
		})

	# 2. Floating Windbell Petals (delicate sunlit blossoms, bounded clear of South showcase lens)
	var petal_count := 40
	var petal_mm := MultiMesh.new()
	petal_mm.transform_format = MultiMesh.TRANSFORM_3D
	petal_mm.instance_count = petal_count
	var petal_mesh := QuadMesh.new()
	petal_mesh.size = Vector2(0.055, 0.036)
	var petal_mat := StandardMaterial3D.new()
	petal_mat.albedo_color = Color("#FFEAD6", 0.78)
	petal_mat.emission_enabled = true
	petal_mat.emission = Color("#FFCFAA")
	petal_mat.emission_energy_multiplier = 0.25
	petal_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	petal_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	petal_mesh.material = petal_mat
	petal_mm.mesh = petal_mesh

	_petal_mmi = MultiMeshInstance3D.new()
	_petal_mmi.name = "WindbellPetals"
	_petal_mmi.multimesh = petal_mm
	_petal_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_petal_mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(_petal_mmi)

	_petal_data.clear()
	for j in range(petal_count):
		var pp := Vector3(rng.randf_range(-22.0, 18.0), rng.randf_range(1.5, 9.5), rng.randf_range(-10.0, 29.0))
		_petal_data.append({
			"pos": pp,
			"phase": rng.randf_range(0.0, TAU),
			"vx": rng.randf_range(0.35, 0.85),
			"vy": rng.randf_range(-0.42, -0.20),
			"vz": rng.randf_range(-0.25, 0.25),
		})

	_step_particles(0.0)


func _process(dt: float) -> void:
	_step_particles(dt)


func step_particles(dt: float) -> void:
	_step_particles(dt)


func _step_particles(dt: float) -> void:
	_anim_time += dt
	if _dust_mmi != null and _dust_mmi.multimesh != null:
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
			var xf := Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * sc), pos)
			mm.set_instance_transform(i, xf)

	if _petal_mmi != null and _petal_mmi.multimesh != null:
		var pm := _petal_mmi.multimesh
		for j in range(_petal_data.size()):
			var pd := _petal_data[j]
			var pos: Vector3 = pd["pos"] as Vector3
			var ph := float(pd["phase"])
			pos.x += (float(pd["vx"]) + sin(_anim_time * 1.4 + ph) * 0.35) * dt
			pos.y += float(pd["vy"]) * dt
			pos.z += (float(pd["vz"]) + cos(_anim_time * 1.1 + ph) * 0.25) * dt
			if pos.y < 0.25:
				pos.y = 9.5
			if pos.x > 20.0:
				pos.x = -22.0
			pd["pos"] = pos
			var rot_b := Basis.from_euler(Vector3(
				_anim_time * 1.8 + ph,
				_anim_time * 1.2 + ph * 0.7,
				sin(_anim_time * 2.1 + ph) * 0.8
			))
			pm.set_instance_transform(j, Transform3D(rot_b, pos))


func get_lighting_summary() -> Dictionary:
	return {
		"sun_energy": sun_light.light_energy if sun_light != null else 0.0,
		"shadow_mode": "SHADOW_PARALLEL_4_SPLITS",
		"msaa": "MSAA_4X",
		"screen_space_aa": "DISABLED",
		"taa": false,
		"tilt_shift_enabled": _tilt_shift_enabled,
		"indoor_blend": snappedf(_indoor_blend, 0.01),
		"glow_hdr_threshold": env.glow_hdr_threshold if env != null else 0.0,
		"glow_intensity": env.glow_intensity if env != null else 0.0,
	}
