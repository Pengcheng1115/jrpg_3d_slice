extends Node3D
class_name R26HD2DLightingRig

## Round 26 Full 4-Tier Mountain City Lighting Rig, Anti-Blur Post Pipeline & 360 Horizon Backdrop.
## - Forces SCREEN_SPACE_AA_DISABLED, MSAA_4X, use_taa = false so nearest-neighbor pixel art stays sharp.
## - Directional sun with SHADOW_PARALLEL_4_SPLITS & directional_shadow_max_distance = 165.0
##   covering all 4 tiers (0m Harbor -> +12m Cliff -> +24m Plaza -> +34m Chapel -> +46m Windmill).
## - Soft depth fog (fog_depth_begin = 95.0, fog_density = 0.22), restrained bloom (1.35 / 0.16).
## - Floating golden dust motes & windbell petals across all 4 vertical tiers.
## - Full 360-degree pixel-textured horizon backdrop: extended valley floor, sunlit terraced wheat
##   hills on West canyon side, and 10 layered pixel-textured misty mountain ridges (zero void drops!).

const R26Mats := preload("res://scripts/round26_hd2d_full/r26_hd2d_materials.gd")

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

var _backdrop_root: Node3D = null


func setup_rig(p_cam: Camera3D = null, mats: Object = null) -> void:
	if p_cam != null:
		hero_cam = p_cam
	elif get_parent() != null:
		hero_cam = get_parent().get_node_or_null("HeroCamera") as Camera3D
	if hero_cam == null:
		hero_cam = Camera3D.new()
		hero_cam.name = "HeroCamera"
		add_child(hero_cam)

	hero_cam.near = 0.2
	hero_cam.far = 750.0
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
	_build_horizon_backdrop(mats)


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
	sun_light.directional_shadow_max_distance = 165.0
	sun_light.directional_shadow_blend_splits = false
	sun_light.shadow_opacity = 0.90
	sun_light.shadow_bias = 0.028
	sun_light.shadow_normal_bias = 1.15
	sun_light.shadow_blur = 1.05

	fill_light.look_at_from_position(Vector3.ZERO, Vector3(-0.48, -0.58, 0.66).normalized(), Vector3.UP)
	fill_light.light_color = Color("#5484DA")
	fill_light.light_energy = 0.52
	fill_light.shadow_enabled = false

	bounce_light.look_at_from_position(Vector3.ZERO, Vector3(-0.35, 0.62, 0.70).normalized(), Vector3.UP)
	bounce_light.light_color = Color("#F8C478")
	bounce_light.light_energy = 0.26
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
	env.fog_depth_begin = 95.0
	env.fog_depth_end = 275.0
	env.fog_density = 0.22
	env.fog_sky_affect = 0.08

	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.98
	env.tonemap_white = 2.6
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.03
	env.adjustment_brightness = 1.00

	env.ssao_enabled = true
	env.ssao_intensity = 1.45
	env.ssao_radius = 0.72
	env.ssao_power = 1.35
	env.ssao_detail = 0.25
	env.ssao_horizon = 0.06
	env.ssao_sharpness = 0.94

	# Restrained bloom so warm lanterns glow softly without blowing out characters/stucco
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
			sky_mat.set_shader_parameter("ground_color", Color("#325D64"))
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
			psky.ground_bottom_color = Color("#325D64")
			psky.ground_horizon_color = Color("#F2DEC0")
			_golden_sky.sky_material = psky
		_golden_sky.radiance_size = Sky.RADIANCE_SIZE_32
		_golden_sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL

	target_env.background_mode = Environment.BG_SKY
	target_env.sky = _golden_sky


func _ensure_post_layer() -> void:
	if _post_layer != null and is_instance_valid(_post_layer):
		return
	_post_layer = get_node_or_null("R26PostLayer") as CanvasLayer
	if _post_layer == null:
		_post_layer = CanvasLayer.new()
		_post_layer.name = "R26PostLayer"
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
		env.tonemap_exposure = lerpf(0.98, 1.04, _indoor_blend)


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
	hero_cam.far = 750.0
	hero_cam.look_at_from_position(pos, tgt, Vector3.UP)
	hero_cam.current = true
	sync_sky_camera_dir(pos, tgt)
	return {
		"preset": preset_label,
		"pos": [snappedf(pos.x, 0.01), snappedf(pos.y, 0.01), snappedf(pos.z, 0.01)],
		"target": [snappedf(tgt.x, 0.01), snappedf(tgt.y, 0.01), snappedf(tgt.z, 0.01)],
		"fov_deg": fov_deg,
	}


# ---------------------------------------------------------------------------
# Full 360-Degree Pixel-Textured Canyon, Wheat Hills & 10 Mountain Ridges
# ---------------------------------------------------------------------------
func _build_horizon_backdrop(mats_obj: Object) -> void:
	if _backdrop_root != null and is_instance_valid(_backdrop_root):
		return
	var mats: R26Mats = (mats_obj as R26Mats) if (mats_obj is R26Mats) else R26Mats.new()

	_backdrop_root = Node3D.new()
	_backdrop_root.name = "Horizon360Backdrop"
	add_child(_backdrop_root)

	# 1. Extended Pixel-Textured Valley Floor strictly below riverbed (-2.8m < water -0.55m)
	var vf := MeshInstance3D.new()
	vf.name = "ExtendedValleyFloor"
	var vf_mesh := PlaneMesh.new()
	vf_mesh.size = Vector2(1280.0, 1280.0)
	vf.mesh = vf_mesh
	vf.material_override = mats.get_world_mat("grass_terrace_wheat", Vector2(128.0, 128.0), Color("#4A756A"), false, false)
	vf.position = Vector3(0.0, -2.8, 0.0)
	vf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	vf.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	_backdrop_root.add_child(vf)
	mats.mark_no_batch(vf)

	# 2. Golden Sunlit Terraced Wheat Hills on West Canyon Side (visible from 7-Arch Bridge, Plaza & Summit!)
	for wi in range(6):
		var wy := 0.5 + float(wi) * 3.4
		var wx := -116.0 - float(wi) * 11.5
		var wz := -8.0 - float(wi) * 7.0
		var cliff := mats.add_rotated_textured_box(
			_backdrop_root, "WestWheatHillBase_%d" % wi,
			Vector3(wx, wy * 0.5 - 1.5, wz), Vector3(44.0, wy + 3.0, 26.0),
			12.0, "cliff_rock_strata", 10.0, Color("#C69C76"), false, 2, false, false
		)
		cliff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var top := mats.add_rotated_textured_box(
			_backdrop_root, "WestWheatHillCap_%d" % wi,
			Vector3(wx, wy + 0.25, wz), Vector3(43.2, 0.55, 25.2),
			12.0, "grass_terrace_wheat", 8.0, Color(1.08, 1.00, 0.84), false, 2, false, false
		)
		top.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Flanking East & North Mountain Foothills anchoring the 4-tier city into the range (clear of playable zones)
	var foothills := [
		[Vector3(68.0, 11.0, 8.0),   Vector3(46.0, 28.0, 52.0), -10.0],
		[Vector3(64.0, 16.0, -48.0), Vector3(50.0, 38.0, 56.0), 8.0],
		[Vector3(-68.0, 16.0, -68.0),Vector3(56.0, 38.0, 54.0), -14.0],
		[Vector3(0.0, 21.0, -132.0), Vector3(120.0, 54.0, 56.0), 4.0],
	]
	for fi in range(foothills.size()):
		var fh := foothills[fi] as Array
		var fp := fh[0] as Vector3
		var fsz := fh[1] as Vector3
		var fyaw := float(fh[2])
		var rock := mats.add_rotated_textured_box(
			_backdrop_root, "MountainFoothill_%d" % fi,
			fp, fsz, fyaw, "cliff_rock_strata", 12.0, Color("#A28876"), false, 2, false, false
		)
		rock.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var cap := mats.add_rotated_textured_box(
			_backdrop_root, "MountainFoothillCap_%d" % fi,
			Vector3(fp.x, fp.y + fsz.y * 0.5 + 0.3, fp.z), Vector3(fsz.x * 0.96, 0.65, fsz.z * 0.96),
			fyaw, "grass_terrace_wheat", 10.0, Color("#739778"), false, 2, false, false
		)
		cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# 3. 10 Layered Pixel-Textured Misty Mountain Ridges Surrounding 360 Degrees (ZERO void drops!)
	var ridge_specs := [
		[Vector3(-210.0, -4.2, -130.0), 175.0, 70.0, 96.0,  22.0,  Color("#6A95AA"), Color("#63948E")],
		[Vector3(-135.0, -4.2, -225.0), 195.0, 90.0, 102.0,-14.0,  Color("#5B869E"), Color("#578886")],
		[Vector3(-20.0,  -4.2, -255.0), 215.0, 98.0, 104.0,  6.0,  Color("#517C96"), Color("#4F8080")],
		[Vector3(105.0,  -4.2, -230.0), 195.0, 86.0, 100.0, 26.0,  Color("#5A859D"), Color("#568684")],
		[Vector3(205.0,  -4.2, -140.0), 180.0, 74.0, 98.0, -18.0,  Color("#6691A6"), Color("#608F8A")],
		[Vector3(225.0,  -4.2, -15.0),  175.0, 64.0, 102.0, -8.0,  Color("#6E98AC"), Color("#679590")],
		[Vector3(195.0,  -4.2, 130.0),  185.0, 56.0, 96.0,  18.0,  Color("#739CB0"), Color("#6A968F")],
		[Vector3(55.0,   -4.2, 235.0),  220.0, 52.0, 94.0,  -6.0,  Color("#6C95AA"), Color("#63928D")],
		[Vector3(-105.0, -4.2, 225.0),  210.0, 54.0, 96.0,  15.0,  Color("#6F99AE"), Color("#679590")],
		[Vector3(-225.0, -4.2, 55.0),   185.0, 62.0, 102.0, 10.0,  Color("#709AAE"), Color("#699792")],
	]
	for ri in range(ridge_specs.size()):
		var rs := ridge_specs[ri] as Array
		_add_terraced_pixel_mountain(
			mats, _backdrop_root, "PixelMountainRidge360_%d" % ri,
			rs[0] as Vector3, float(rs[1]), float(rs[2]), float(rs[3]), float(rs[4]),
			rs[5] as Color, rs[6] as Color
		)

	# Consolidate 80+ distant mountain/hill boxes into ~2 draw-call-free SHADOW_OFF meshes!
	mats.consolidate_rigid_group(_backdrop_root, [vf])


func _add_terraced_pixel_mountain(
	mats: R26Mats,
	parent: Node3D,
	mname: String,
	base_pos: Vector3,
	width_x: float,
	total_h: float,
	depth_z: float,
	yaw_deg: float,
	rock_tint: Color,
	cap_tint: Color
) -> void:
	var tiers := [
		[1.00, 0.42, 0.00],
		[0.68, 0.34, 0.40],
		[0.38, 0.26, 0.72],
	]
	for ti in range(tiers.size()):
		var td := tiers[ti] as Array
		var s_xz := float(td[0])
		var h_frac := float(td[1])
		var y_frac := float(td[2])
		var th := total_h * h_frac
		var ty := base_pos.y + total_h * y_frac + th * 0.5
		var w := width_x * s_xz
		var d := depth_z * s_xz
		var r_mi := mats.add_rotated_textured_box(
			parent, "%s_Tier_%d" % [mname, ti],
			Vector3(base_pos.x, ty, base_pos.z), Vector3(w, th, d),
			yaw_deg, "cliff_rock_strata", 16.0, rock_tint, false, 2, false, false
		)
		r_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var c_mi := mats.add_rotated_textured_box(
			parent, "%s_Cap_%d" % [mname, ti],
			Vector3(base_pos.x, ty + th * 0.5 + 0.30, base_pos.z), Vector3(w * 0.96, 0.65, d * 0.96),
			yaw_deg, "grass_terrace_wheat", 12.0, cap_tint, false, 2, false, false
		)
		c_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ---------------------------------------------------------------------------
# Floating Golden Dust Motes & Windbell Petals Across All 4 Vertical Tiers
# ---------------------------------------------------------------------------
func _build_dust_and_petals() -> void:
	if _dust_mmi != null and is_instance_valid(_dust_mmi):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 26026

	var tier_boxes := [
		[Vector3(-36.0, 1.0, 48.0),  Vector3(36.0, 8.5, 76.0)],   # Tier 0 Harbor
		[Vector3(-54.0, 13.0, 22.0), Vector3(36.0, 21.0, 46.0)],  # Tier 1 Cliff & 7-Arch Bridge
		[Vector3(-28.0, 25.0, -38.0),Vector3(28.0, 34.0, 20.0)],  # Tier 2 Market, Plaza & Tavern
		[Vector3(-18.0, 35.0, -88.0),Vector3(30.0, 56.0, -46.0)], # Tier 3 Chapel & Summit
	]

	var dust_count := 200
	var dust_mm := MultiMesh.new()
	dust_mm.transform_format = MultiMesh.TRANSFORM_3D
	dust_mm.instance_count = dust_count
	var dust_mesh := BoxMesh.new()
	dust_mesh.size = Vector3(0.026, 0.026, 0.026)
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
	_dust_mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_dust_mmi)

	_dust_data.clear()
	for i in range(dust_count):
		var tb := tier_boxes[i % tier_boxes.size()] as Array
		var bmin := tb[0] as Vector3
		var bmax := tb[1] as Vector3
		var p := Vector3(
			rng.randf_range(bmin.x, bmax.x),
			rng.randf_range(bmin.y, bmax.y),
			rng.randf_range(bmin.z, bmax.z)
		)
		_dust_data.append({
			"base": p,
			"phase": rng.randf_range(0.0, TAU),
			"speed": rng.randf_range(0.45, 0.95),
			"amp": rng.randf_range(0.24, 0.55),
			"scale": rng.randf_range(0.70, 1.20),
		})

	var petal_count := 68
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
	_petal_mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_petal_mmi)

	_petal_data.clear()
	for j in range(petal_count):
		var tb := tier_boxes[j % tier_boxes.size()] as Array
		var bmin := tb[0] as Vector3
		var bmax := tb[1] as Vector3
		var pp := Vector3(
			rng.randf_range(bmin.x, bmax.x),
			rng.randf_range(bmin.y + 1.0, bmax.y + 1.5),
			rng.randf_range(bmin.z, bmax.z)
		)
		_petal_data.append({
			"pos": pp,
			"min_y": bmin.y,
			"max_y": bmax.y + 1.5,
			"min_x": bmin.x,
			"max_x": bmax.x,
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
			mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * sc), pos))

	if _petal_mmi != null and _petal_mmi.multimesh != null:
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
		"shadow_max_distance": sun_light.directional_shadow_max_distance if sun_light != null else 0.0,
		"msaa": "MSAA_4X",
		"screen_space_aa": "DISABLED",
		"taa": false,
		"tilt_shift_enabled": _tilt_shift_enabled,
		"indoor_blend": snappedf(_indoor_blend, 0.01),
		"glow_hdr_threshold": env.glow_hdr_threshold if env != null else 0.0,
		"glow_intensity": env.glow_intensity if env != null else 0.0,
		"fog_depth_begin": env.fog_depth_begin if env != null else 0.0,
		"fog_density": env.fog_density if env != null else 0.0,
	}
