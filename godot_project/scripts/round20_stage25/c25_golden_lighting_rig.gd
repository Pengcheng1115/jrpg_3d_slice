extends Node3D
class_name C25GoldenLightingRig

## Round 20 Stage 2.5 C2_03 Golden-Hour Lighting Rig & Hero Camera Director
## Strictly tuned to C2_03_square.png:
##   - Low-angle (21.2 deg) left-rear golden sun (-0.88, +0.36, +0.30) -> (+0.88, -0.36, -0.30)
##   - Deep cool indigo shadows (~40%-45% ground coverage), shadow_opacity=1.0, zero shadow washout
##   - Balanced SDFGI (energy=0.56, bounce=0.44), subtle depth mist + VolumetricFog + diagonal FogVolumes
##   - ACES tone mapping (exposure=0.96, white=2.4, contrast=1.12, saturation=1.14) + SSAO + fine Glow
##   - 2nd-story SW balcony camera looking slightly down-horizontal (Horizon Y ~ 46.7%, FOV=48 deg)

const SKY_SHADER_PATH := "res://shaders/round20_stage25/golden_hour_sky_s25.gdshader"

# Light travels from (-0.88, +0.36, +0.30) toward (+0.88, -0.36, -0.30) (~21.2 deg elevation)
const SUN_RAY_DIR := Vector3(0.88, -0.36, -0.30)

# Exact 2nd-story SW terrace camera aligned to C2_03_square.png
const HERO_CAM_POS := Vector3(-9.6, 31.6, 15.6)
const HERO_CAM_TGT := Vector3(0.0, 29.2, -18.5)
const HERO_CAM_FOV := 48.0

var sun_light: DirectionalLight3D = null
var fill_light: DirectionalLight3D = null
var world_env: WorldEnvironment = null
var env: Environment = null
var sky_mat: ShaderMaterial = null
var hero_cam: Camera3D = null
var cam_attrs: CameraAttributesPractical = null
var sunbeam_root: Node3D = null

var _active_mode: String = "c25_golden_hour"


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
	hero_cam.far = 480.0
	hero_cam.current = true

	cam_attrs = CameraAttributesPractical.new()
	cam_attrs.dof_blur_far_enabled = false
	cam_attrs.dof_blur_near_enabled = false
	hero_cam.attributes = cam_attrs

	_ensure_lights_and_env()
	_ensure_sunbeam_fog_volumes()
	apply_lighting_mode("c25_golden_hour")
	apply_hero_camera()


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

	world_env = get_node_or_null("WorldEnvironment") as WorldEnvironment
	if world_env == null:
		world_env = WorldEnvironment.new()
		world_env.name = "WorldEnvironment"
		add_child(world_env)

	env = Environment.new()
	world_env.environment = env

	var vp := get_viewport()
	if vp != null:
		vp.msaa_3d = Viewport.MSAA_4X
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
		vp.use_taa = false


func _configure_golden_sky(target_env: Environment) -> void:
	var sh := load(SKY_SHADER_PATH) as Shader
	var sky := Sky.new()
	var cam_fwd := Vector3(HERO_CAM_TGT.x - HERO_CAM_POS.x, 0.0, HERO_CAM_TGT.z - HERO_CAM_POS.z).normalized()
	if sh != null:
		sky_mat = ShaderMaterial.new()
		sky_mat.shader = sh
		sky_mat.set_shader_parameter("sky_zenith_color", Color("#0C66B8"))
		sky_mat.set_shader_parameter("sky_mid_color", Color("#47A7DC"))
		sky_mat.set_shader_parameter("sky_aqua_horizon", Color("#BCE5EA"))
		sky_mat.set_shader_parameter("sky_peach_mist", Color("#F3DFB5"))
		sky_mat.set_shader_parameter("ground_color", Color("#2F4862"))
		sky_mat.set_shader_parameter("cloud_lit_color", Color("#FFF8DE"))
		sky_mat.set_shader_parameter("cloud_mid_color", Color("#F5E6C9"))
		sky_mat.set_shader_parameter("cloud_shadow_color", Color("#9DB3CC"))
		sky_mat.set_shader_parameter("cloud_coverage", 0.0)
		sky_mat.set_shader_parameter("cloud_drift_speed", 0.004)
		sky_mat.set_shader_parameter("sunbeam_strength", 0.14)
		sky_mat.set_shader_parameter("sunbeam_source_dir", -SUN_RAY_DIR.normalized())
		sky_mat.set_shader_parameter("cam_forward_xz", cam_fwd)
		sky.sky_material = sky_mat
	else:
		var psky := ProceduralSkyMaterial.new()
		psky.sky_top_color = Color("#0C66B8")
		psky.sky_horizon_color = Color("#BCE5EA")
		psky.ground_bottom_color = Color("#2F4862")
		psky.ground_horizon_color = Color("#F3DFB5")
		sky.sky_material = psky
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	target_env.background_mode = Environment.BG_SKY
	target_env.sky = sky


func _ensure_sunbeam_fog_volumes() -> void:
	sunbeam_root = get_node_or_null("SunbeamFogVolumes") as Node3D
	if sunbeam_root != null:
		return
	sunbeam_root = Node3D.new()
	sunbeam_root.name = "SunbeamFogVolumes"
	add_child(sunbeam_root)

	var ray_n := SUN_RAY_DIR.normalized()
	# Slender warm-gold diagonal light shafts grazing West canyon rim & upper windmill terrace
	var beam_specs: Array[Dictionary] = [
		{"name": "SunbeamShaft_WestRim",   "pos": Vector3(-11.5, 31.0, -7.5),  "size": Vector3(1.4, 1.3, 18.0), "density": 0.036},
		{"name": "SunbeamShaft_MidNorth",  "pos": Vector3(-3.0,  33.8, -14.5), "size": Vector3(1.5, 1.4, 18.0), "density": 0.034},
		{"name": "SunbeamShaft_Windmill",  "pos": Vector3(4.5,   37.2, -19.5), "size": Vector3(1.7, 1.5, 20.0), "density": 0.032},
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
		fm.albedo = Color("#FFE3AF")
		fm.emission = Color("#FFCA6A") * 0.16
		fm.edge_fade = 0.55
		fm.height_falloff = 0.16
		fv.material = fm
		sunbeam_root.add_child(fv)
	sunbeam_root.visible = true


func apply_lighting_mode(mode_name: String) -> void:
	_active_mode = mode_name
	if env == null or sun_light == null:
		return

	if mode_name == "studio_neutral":
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color("#EDE7DA")
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color("#F5EFE4")
		env.ambient_light_energy = 0.80
		env.ambient_light_sky_contribution = 0.0
		env.volumetric_fog_enabled = false
		env.sdfgi_enabled = false
		env.fog_enabled = false
		env.ssao_enabled = true
		env.ssao_intensity = 1.40
		env.ssao_radius = 0.70
		env.glow_enabled = false
		env.tonemap_mode = Environment.TONE_MAPPER_ACES
		env.tonemap_exposure = 1.00
		env.tonemap_white = 2.0
		env.adjustment_enabled = false

		sun_light.look_at_from_position(Vector3.ZERO, Vector3(-0.35, -0.68, -0.64).normalized(), Vector3.UP)
		sun_light.light_color = Color("#FFF4E2")
		sun_light.light_energy = 1.40
		sun_light.shadow_enabled = true
		sun_light.shadow_opacity = 0.42

		fill_light.look_at_from_position(Vector3.ZERO, Vector3(0.45, -0.50, -0.74).normalized(), Vector3.UP)
		fill_light.light_color = Color("#DCE8FA")
		fill_light.light_energy = 0.65
		fill_light.shadow_enabled = false

		if sunbeam_root != null:
			sunbeam_root.visible = false
		return

	# Default: "c25_golden_hour" aligned strictly with C2_03_square.png
	_configure_golden_sky(env)

	var ray_n := SUN_RAY_DIR.normalized()
	sun_light.look_at_from_position(Vector3.ZERO, ray_n, Vector3.UP)
	sun_light.light_color = Color("#FFC982")
	sun_light.light_energy = 2.45
	sun_light.shadow_enabled = true
	sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun_light.directional_shadow_max_distance = 135.0
	sun_light.directional_shadow_blend_splits = true
	sun_light.shadow_opacity = 1.0
	sun_light.shadow_bias = 0.025
	sun_light.shadow_normal_bias = 1.0
	sun_light.shadow_blur = 1.15

	# Cool indigo sky fill lifting shadows cleanly while preserving 40-45% long shadow contrast
	fill_light.look_at_from_position(Vector3.ZERO, Vector3(-0.55, -0.58, 0.60).normalized(), Vector3.UP)
	fill_light.light_color = Color("#5B88D6")
	fill_light.light_energy = 0.30
	fill_light.shadow_enabled = false

	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = Color("#4B6496")
	env.ambient_light_energy = 1.0
	env.ambient_light_sky_contribution = 0.42

	# Balanced SDFGI warm diffuse bounce preserving crisp shadow contrast
	env.sdfgi_enabled = true
	env.sdfgi_energy = 0.56
	env.sdfgi_bounce_feedback = 0.44
	env.sdfgi_cascades = 4
	env.sdfgi_min_cell_size = 0.38
	env.sdfgi_normal_bias = 1.10
	env.sdfgi_probe_bias = 1.10
	env.sdfgi_use_occlusion = true
	env.sdfgi_read_sky_light = true
	env.sdfgi_y_scale = Environment.SDFGI_Y_SCALE_75_PERCENT

	# Layered golden-hour depth fog
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color("#EED2A2")
	env.fog_light_energy = 1.0
	env.fog_sun_scatter = 0.28
	env.fog_depth_begin = 48.0
	env.fog_depth_end = 195.0
	env.fog_density = 0.20
	env.fog_sky_affect = 0.05

	# Volumetric fog + diagonal light shafts
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.0022
	env.volumetric_fog_albedo = Color("#FFE3AF")
	env.volumetric_fog_emission = Color("#000000")
	env.volumetric_fog_emission_energy = 0.0
	env.volumetric_fog_anisotropy = 0.80
	env.volumetric_fog_length = 110.0
	env.volumetric_fog_detail_spread = 2.0
	env.volumetric_fog_sky_affect = 0.02
	if sunbeam_root != null:
		sunbeam_root.visible = true

	# ACES filmic grading (restrained saturation to prevent neon-red roof clipping)
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.96
	env.tonemap_white = 2.4
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.12
	env.adjustment_saturation = 1.04
	env.adjustment_brightness = 1.0

	# Deep crevice contact AO + restrained specular glow
	env.ssao_enabled = true
	env.ssao_intensity = 2.45
	env.ssao_radius = 0.90
	env.ssao_power = 1.55
	env.ssao_detail = 0.55
	env.ssao_horizon = 0.06
	env.ssao_sharpness = 0.94

	env.glow_enabled = true
	env.glow_intensity = 0.22
	env.glow_bloom = 0.03
	env.glow_hdr_threshold = 1.18
	env.glow_hdr_scale = 1.30


func apply_hero_camera(pos: Vector3 = HERO_CAM_POS, tgt: Vector3 = HERO_CAM_TGT, fov_deg: float = HERO_CAM_FOV) -> Dictionary:
	if hero_cam == null:
		return {}
	hero_cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	hero_cam.fov = fov_deg
	hero_cam.near = 0.2
	hero_cam.far = 480.0
	hero_cam.look_at_from_position(pos, tgt, Vector3.UP)
	hero_cam.current = true

	var diff := tgt - pos
	var horiz := Vector2(diff.x, diff.z).length()
	var pitch_deg := rad_to_deg(atan2(diff.y, maxf(0.001, horiz)))
	var yaw_deg := rad_to_deg(atan2(-diff.x, -diff.z))

	return {
		"preset": "c2_03_hero",
		"pos": [snappedf(pos.x, 0.01), snappedf(pos.y, 0.01), snappedf(pos.z, 0.01)],
		"target": [snappedf(tgt.x, 0.01), snappedf(tgt.y, 0.01), snappedf(tgt.z, 0.01)],
		"fov_deg": fov_deg,
		"tilt_deg": snappedf(pitch_deg, 0.1),
		"yaw_deg": snappedf(yaw_deg, 0.1),
	}


func get_lighting_summary() -> Dictionary:
	if env == null or sun_light == null:
		return {}
	return {
		"mode": _active_mode,
		"sun_dir": [snappedf(SUN_RAY_DIR.x, 0.001), snappedf(SUN_RAY_DIR.y, 0.001), snappedf(SUN_RAY_DIR.z, 0.001)],
		"sun_color": sun_light.light_color.to_html(false),
		"sun_energy": sun_light.light_energy,
		"shadow_opacity": sun_light.shadow_opacity,
		"fill_energy": fill_light.light_energy if fill_light != null else 0.0,
		"sdfgi_enabled": env.sdfgi_enabled,
		"sdfgi_energy": env.sdfgi_energy,
		"sdfgi_bounce": env.sdfgi_bounce_feedback,
		"volumetric_fog": env.volumetric_fog_enabled,
		"exposure": env.tonemap_exposure,
		"contrast": env.adjustment_contrast,
		"saturation": env.adjustment_saturation,
	}
