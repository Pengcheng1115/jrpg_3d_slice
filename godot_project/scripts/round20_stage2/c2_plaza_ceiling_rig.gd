extends Node3D
class_name C2PlazaCeilingRig

## Round 20 Stage 2 Lighting Ceiling Rig & Camera Director
## Implements 4 measurable lighting ceiling configs:
##   cfg1_base         - 19 deg oblique sun (~35% indigo shadows), 4-split 135m shadows, ACES + SSAO + Glow
##   cfg2_volfog       - cfg1 + VolumetricFog (anisotropy=0.82) + 4 slanted warm-gold FogVolume sunbeams
##   cfg3_sdfgi        - cfg1 + SDFGI (4 cascades, cell=0.38m, warm bounce feedback=0.68)
##   cfg4_full_ceiling - VolFog + FogVolumes + SDFGI + all 16 warm street-lamp OmniLights + full plaza density
## Also provides 5 locked C2 camera presets (aerial, cliff_walk, square, bridge_entry, section)
## and damped anti-motion-sickness FollowCamera tracking for walk_video.

const C2WhiteboxBuilderScript := preload("res://scripts/round20_stage2/c2_whitebox_builder.gd")
const SKY_SHADER_PATH := "res://shaders/ff9_cloud_sky.gdshader"

# ~19 degree low-angle oblique sun coming from West-South-West (-0.88, +0.326, +0.34)
# traveling toward (+0.88, -0.326, -0.34) so ~35% of the +24m plaza receives cool indigo shadows
const SUN_RAY_DIR := Vector3(0.88, -0.326, -0.34)

var sun_light: DirectionalLight3D = null
var fill_light: DirectionalLight3D = null
var world_env: WorldEnvironment = null
var env: Environment = null
var sky_mat: ShaderMaterial = null
var follow_cam: Camera3D = null
var cam_attrs: CameraAttributesPractical = null
var sunbeam_root: Node3D = null

var _town_builder: C2WhiteboxBuilderScript = null
var _active_cfg: String = "cfg1_base"
var _follow_pos: Vector3 = Vector3(-10.8, 26.6, 9.6)
var _follow_target: Vector3 = Vector3(1.2, 31.0, -11.5)
var _follow_fov: float = 56.0
var _follow_initialized: bool = false


func setup_rig(p_town_builder: C2WhiteboxBuilderScript, p_cam: Camera3D = null) -> void:
	_town_builder = p_town_builder

	if p_cam != null:
		follow_cam = p_cam
	else:
		follow_cam = get_parent().get_node_or_null("FollowCamera") as Camera3D
	if follow_cam == null:
		follow_cam = Camera3D.new()
		follow_cam.name = "FollowCamera"
		add_child(follow_cam)
	follow_cam.near = 0.2
	follow_cam.far = 420.0
	follow_cam.current = true

	cam_attrs = CameraAttributesPractical.new()
	cam_attrs.dof_blur_far_enabled = false
	cam_attrs.dof_blur_near_enabled = false
	follow_cam.attributes = cam_attrs

	_ensure_lights_and_env()
	_ensure_sunbeam_fog_volumes()
	apply_lighting_config("cfg1_base")


func _ensure_lights_and_env() -> void:
	sun_light = get_node_or_null("SunLight") as DirectionalLight3D
	if sun_light == null:
		sun_light = DirectionalLight3D.new()
		sun_light.name = "SunLight"
		add_child(sun_light)

	var ray_n := SUN_RAY_DIR.normalized()
	sun_light.look_at_from_position(Vector3.ZERO, ray_n, Vector3.UP)
	sun_light.light_color = Color("#FFE2B0")
	sun_light.light_energy = 1.48
	sun_light.shadow_enabled = true
	sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun_light.directional_shadow_max_distance = 135.0
	sun_light.directional_shadow_blend_splits = true
	sun_light.shadow_opacity = 0.74
	sun_light.shadow_bias = 0.03
	sun_light.shadow_normal_bias = 1.0
	sun_light.shadow_blur = 1.35

	fill_light = get_node_or_null("SkyFillLight") as DirectionalLight3D
	if fill_light == null:
		fill_light = DirectionalLight3D.new()
		fill_light.name = "SkyFillLight"
		add_child(fill_light)
	fill_light.look_at_from_position(Vector3.ZERO, Vector3(-0.65, -0.45, 0.60).normalized(), Vector3.UP)
	fill_light.light_color = Color("#6C94D8")
	fill_light.light_energy = 0.28
	fill_light.shadow_enabled = false

	world_env = get_node_or_null("WorldEnvironment") as WorldEnvironment
	if world_env == null:
		world_env = WorldEnvironment.new()
		world_env.name = "WorldEnvironment"
		add_child(world_env)

	env = Environment.new()
	_configure_azure_sky(env)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.36
	env.ambient_light_color = Color("#5A82C4")

	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.92
	env.tonemap_white = 1.35
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 1.07
	env.adjustment_brightness = 0.99

	env.ssao_enabled = true
	env.ssao_radius = 0.88
	env.ssao_intensity = 2.05
	env.ssao_power = 1.60
	env.ssao_detail = 0.55
	env.ssao_horizon = 0.06
	env.ssao_sharpness = 0.94

	env.glow_enabled = true
	env.glow_intensity = 0.18
	env.glow_bloom = 0.03
	env.glow_hdr_threshold = 1.24
	env.glow_hdr_scale = 1.30

	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color("#B8DCF2")
	env.fog_light_energy = 0.95
	env.fog_sun_scatter = 0.24
	env.fog_density = 0.16
	env.fog_depth_begin = 68.0
	env.fog_depth_end = 215.0
	env.fog_sky_affect = 0.08

	env.volumetric_fog_enabled = false
	env.sdfgi_enabled = false
	env.ssr_enabled = false
	world_env.environment = env

	var vp := get_viewport()
	if vp != null:
		vp.msaa_3d = Viewport.MSAA_4X
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
		vp.use_taa = false


func _configure_azure_sky(target_env: Environment) -> void:
	var sh := load(SKY_SHADER_PATH) as Shader
	var sky := Sky.new()
	if sh != null:
		sky_mat = ShaderMaterial.new()
		sky_mat.shader = sh
		sky_mat.set_shader_parameter("sky_zenith_color", Color("#195CB8"))
		sky_mat.set_shader_parameter("sky_mid_color", Color("#3488D8"))
		sky_mat.set_shader_parameter("sky_horizon_color", Color("#A4DAF2"))
		sky_mat.set_shader_parameter("sky_sun_glow_color", Color("#FFF0C0"))
		sky_mat.set_shader_parameter("ground_color", Color("#527C40"))
		sky_mat.set_shader_parameter("cloud_lit_color", Color("#FFFFFF"))
		sky_mat.set_shader_parameter("cloud_mid_color", Color("#F5ECE0"))
		sky_mat.set_shader_parameter("cloud_shadow_color", Color("#8EA8CA"))
		sky_mat.set_shader_parameter("cloud_coverage", 0.54)
		sky_mat.set_shader_parameter("cloud_drift_speed", 0.010)
		sky_mat.set_shader_parameter("sunbeam_strength", 0.14)
		sky_mat.set_shader_parameter("sunbeam_source_dir", -SUN_RAY_DIR.normalized())
		sky.sky_material = sky_mat
	else:
		var psky := ProceduralSkyMaterial.new()
		psky.sky_top_color = Color("#195CB8")
		psky.sky_horizon_color = Color("#A4DAF2")
		psky.ground_bottom_color = Color("#527C40")
		psky.ground_horizon_color = Color("#B8CEB0")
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
	# Sculpted narrow diagonal Tyndall sunbeam shafts along 19-deg sun vector (clear of central fountain & chapel window)
	var beam_specs := [
		{"name": "SunbeamShaft_WestEaves",  "pos": Vector3(-5.8, 30.2, -5.8),  "size": Vector3(1.5, 1.4, 16.0), "density": 0.052},
		{"name": "SunbeamShaft_MidRoof",    "pos": Vector3(-1.4, 33.4, -9.8),  "size": Vector3(1.6, 1.5, 17.0), "density": 0.048},
		{"name": "SunbeamShaft_Windmill",   "pos": Vector3(3.4,  36.2, -13.2), "size": Vector3(1.8, 1.6, 18.0), "density": 0.045},
	]
	for spec_v in beam_specs:
		var spec := spec_v as Dictionary
		var fv := FogVolume.new()
		fv.name = str(spec["name"])
		fv.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
		fv.size = spec["size"] as Vector3
		var pos := spec["pos"] as Vector3
		fv.look_at_from_position(pos, pos + ray_n, Vector3.UP)

		var fm := FogMaterial.new()
		fm.density = float(spec["density"])
		fm.albedo = Color("#FFE39C")
		fm.emission = Color("#FFCA62") * 0.25
		fm.edge_fade = 0.50
		fm.height_falloff = 0.18
		fv.material = fm
		sunbeam_root.add_child(fv)
	sunbeam_root.visible = false


func apply_lighting_config(cfg_name: String) -> void:
	_active_cfg = cfg_name
	if env == null or sun_light == null:
		return

	# Restore sunny outdoor default before applying mode specifics
	_configure_azure_sky(env)
	var ray_n := SUN_RAY_DIR.normalized()
	sun_light.look_at_from_position(Vector3.ZERO, ray_n, Vector3.UP)
	sun_light.light_color = Color("#FFE2B0")
	sun_light.light_energy = 1.48
	sun_light.shadow_enabled = true
	sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun_light.directional_shadow_max_distance = 135.0
	sun_light.shadow_opacity = 0.74
	fill_light.light_color = Color("#6C94D8")
	fill_light.light_energy = 0.28
	env.tonemap_exposure = 0.92
	env.ssao_enabled = true
	env.glow_enabled = true
	env.fog_enabled = true
	env.fog_depth_begin = 68.0
	env.fog_depth_end = 215.0

	match cfg_name:
		"cfg1_base":
			env.volumetric_fog_enabled = false
			env.sdfgi_enabled = false
			if sunbeam_root != null:
				sunbeam_root.visible = false
			if _town_builder != null:
				_town_builder.set_lamps_enabled(false)

		"cfg2_volfog":
			env.volumetric_fog_enabled = true
			env.volumetric_fog_density = 0.0022
			env.volumetric_fog_albedo = Color("#FFF0CC")
			env.volumetric_fog_emission = Color("#000000")
			env.volumetric_fog_emission_energy = 0.0
			env.volumetric_fog_anisotropy = 0.82
			env.volumetric_fog_length = 115.0
			env.volumetric_fog_detail_spread = 2.0
			env.volumetric_fog_sky_affect = 0.02
			env.sdfgi_enabled = false
			if sunbeam_root != null:
				sunbeam_root.visible = true
			if _town_builder != null:
				_town_builder.set_lamps_enabled(false)

		"cfg3_sdfgi":
			env.volumetric_fog_enabled = false
			if sunbeam_root != null:
				sunbeam_root.visible = false
			_enable_sdfgi_settings()
			if _town_builder != null:
				_town_builder.set_lamps_enabled(false)

		"cfg4_full_ceiling":
			env.volumetric_fog_enabled = true
			env.volumetric_fog_density = 0.0020
			env.volumetric_fog_albedo = Color("#FFF0CC")
			env.volumetric_fog_emission = Color("#000000")
			env.volumetric_fog_emission_energy = 0.0
			env.volumetric_fog_anisotropy = 0.82
			env.volumetric_fog_length = 115.0
			env.volumetric_fog_detail_spread = 2.0
			env.volumetric_fog_sky_affect = 0.02
			if sunbeam_root != null:
				sunbeam_root.visible = true
			_enable_sdfgi_settings()
			if _town_builder != null:
				_town_builder.set_detail_mode(true)
				_town_builder.set_lamps_enabled(true)

		"studio_neutral":
			env.background_mode = Environment.BG_COLOR
			env.background_color = Color("#EDE7DA")
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			env.ambient_light_color = Color("#F5EFE4")
			env.ambient_light_energy = 0.78
			env.volumetric_fog_enabled = false
			env.sdfgi_enabled = false
			env.fog_enabled = false
			env.tonemap_exposure = 1.00
			sun_light.rotation_degrees = Vector3(-38.0, 28.0, 0.0)
			sun_light.light_color = Color("#FFF4E2")
			sun_light.light_energy = 1.35
			sun_light.shadow_opacity = 0.44
			fill_light.light_color = Color("#DCE8FA")
			fill_light.light_energy = 0.62
			if sunbeam_root != null:
				sunbeam_root.visible = false
			if _town_builder != null:
				_town_builder.set_lamps_enabled(false)

		"section_ortho":
			env.background_mode = Environment.BG_COLOR
			env.background_color = Color("#C4D9E8")
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			env.ambient_light_color = Color("#D6E4F0")
			env.ambient_light_energy = 0.52
			env.volumetric_fog_enabled = false
			env.sdfgi_enabled = false
			env.fog_enabled = false
			env.tonemap_exposure = 0.96
			sun_light.look_at_from_position(Vector3.ZERO, Vector3(0.55, -0.45, -0.70).normalized(), Vector3.UP)
			sun_light.light_energy = 1.40
			sun_light.shadow_opacity = 0.62
			if sunbeam_root != null:
				sunbeam_root.visible = false


func _enable_sdfgi_settings() -> void:
	env.sdfgi_enabled = true
	env.sdfgi_cascades = 4
	env.sdfgi_min_cell_size = 0.38
	env.sdfgi_bounce_feedback = 0.68
	env.sdfgi_energy = 1.20
	env.sdfgi_normal_bias = 1.10
	env.sdfgi_probe_bias = 1.10
	env.sdfgi_use_occlusion = true
	env.sdfgi_read_sky_light = true
	env.sdfgi_y_scale = Environment.SDFGI_Y_SCALE_75_PERCENT


func apply_camera_preset(preset_name: String) -> Dictionary:
	if follow_cam == null:
		return {}

	var pos := Vector3(-10.8, 26.6, 9.6)
	var tgt := Vector3(1.2, 31.0, -11.5)
	var fov_deg := 56.0
	var use_ortho := false
	var ortho_size := 54.0

	match preset_name:
		"aerial":
			pos = Vector3(-26.0, 38.0, 68.0)
			tgt = Vector3(-2.0, 18.5, -2.0)
			fov_deg = 54.0
			if env != null:
				env.fog_depth_begin = 110.0
				env.fog_depth_end = 280.0
		"cliff_walk":
			pos = Vector3(22.5, 16.8, 25.5)
			tgt = Vector3(-2.5, 22.8, -4.5)
			fov_deg = 60.0
		"square":
			pos = Vector3(-10.2, 26.6, 9.6)
			tgt = Vector3(1.2, 31.2, -11.5)
			fov_deg = 56.0
		"bridge_entry":
			pos = Vector3(-39.0, 16.5, 4.5)
			tgt = Vector3(1.5, 25.5, -6.5)
			fov_deg = 58.0
		"section":
			pos = Vector3(-8.0, 22.5, 98.0)
			tgt = Vector3(-4.0, 21.5, -2.0)
			use_ortho = true
			ortho_size = 54.0

	if use_ortho:
		follow_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		follow_cam.size = ortho_size
		follow_cam.near = 1.0
		follow_cam.far = 260.0
	else:
		follow_cam.projection = Camera3D.PROJECTION_PERSPECTIVE
		follow_cam.fov = fov_deg
		follow_cam.near = 0.2
		follow_cam.far = 420.0

	follow_cam.look_at_from_position(pos, tgt, Vector3.UP)
	follow_cam.current = true

	var diff := tgt - pos
	var horiz := Vector2(diff.x, diff.z).length()
	var pitch_deg := rad_to_deg(atan2(diff.y, maxf(0.001, horiz)))
	var yaw_deg := rad_to_deg(atan2(-diff.x, -diff.z))

	return {
		"preset": preset_name,
		"projection": "orthogonal" if use_ortho else "perspective",
		"pos": [snappedf(pos.x, 0.01), snappedf(pos.y, 0.01), snappedf(pos.z, 0.01)],
		"target": [snappedf(tgt.x, 0.01), snappedf(tgt.y, 0.01), snappedf(tgt.z, 0.01)],
		"fov_deg": ortho_size if use_ortho else fov_deg,
		"tilt_deg": snappedf(pitch_deg, 0.1),
		"yaw_deg": snappedf(yaw_deg, 0.1),
	}


func init_follow_camera(pos: Vector3, target: Vector3, fov_deg: float = 56.0) -> void:
	_follow_pos = pos
	_follow_target = target
	_follow_fov = clampf(fov_deg, 50.0, 60.0)
	_follow_initialized = true
	if follow_cam != null:
		follow_cam.projection = Camera3D.PROJECTION_PERSPECTIVE
		follow_cam.fov = _follow_fov
		follow_cam.look_at_from_position(_follow_pos, _follow_target, Vector3.UP)
		follow_cam.current = true


func update_follow_camera(desired_pos: Vector3, desired_target: Vector3, desired_fov: float, dt: float) -> void:
	if follow_cam == null:
		return
	if not _follow_initialized:
		init_follow_camera(desired_pos, desired_target, desired_fov)
		return
	var a_pos := 1.0 - exp(-5.0 * dt)
	var a_tgt := 1.0 - exp(-4.2 * dt)
	var a_fov := 1.0 - exp(-3.5 * dt)
	_follow_pos = _follow_pos.lerp(desired_pos, a_pos)
	_follow_target = _follow_target.lerp(desired_target, a_tgt)
	_follow_fov = lerpf(_follow_fov, clampf(desired_fov, 50.0, 60.0), a_fov)
	follow_cam.fov = _follow_fov
	follow_cam.look_at_from_position(_follow_pos, _follow_target, Vector3.UP)
