extends Node3D
class_name C3GoldenLightingRig

## Round 20 Stage 3 Golden-Hour Lighting Rig & Multi-Camera Director
## Calibrated directly from Stage 2.5 feedback:
##   - Cures over-saturated orange cast: sun #FFE0B2 (energy=2.15), sat=0.94, exp=0.94, white=2.5, contrast=1.09
##   - Preserves ~40%-45% crisp cool indigo long shadows (shadow_opacity=1.0, SkyFillLight #5B88D6 energy=0.34)
##   - Balanced sky contribution (0.44) + subtle atmospheric teal-mist depth fog keeping distant mountains rich
##   - Supports "3a_plaza" hero framing (and future 3b/3c/3d/3e presets)

const SKY_SHADER_PATH := "res://shaders/round20_stage3/golden_hour_sky_s3.gdshader"

# Light travels from (-0.88, +0.36, +0.30) toward (+0.88, -0.36, -0.30) (~21.2 deg elevation) for 3A Plaza
const SUN_RAY_DIR := Vector3(0.88, -0.36, -0.30)
# Dedicated 3B Cross-Angled Golden Sunset (~22.3 deg low elevation, ~42-45 deg side light for BOTH 3b_cliff & 3b_bridge -> ~40% cool indigo shadows!)
const SUN_RAY_DIR_3B := Vector3(0.24, -0.38, -0.89)
# Dedicated 3C SW Side-Raking Sunset (~24.8 deg elevation, ~43 deg left-front light matching C2_01_aerial & C2_05_section!)
const SUN_RAY_DIR_3C := Vector3(0.66, -0.42, -0.62)

# Calibrated 3A Hero Camera aligned to C2_03_square.png (Horizon ~47%, Windmill X=44..59% Y=6..55% unclipped, FOV=50.0)
const CAM_PRESETS := {
	"3a_plaza": {
		"pos": Vector3(-10.6, 30.4, 17.4),
		"tgt": Vector3(0.5, 29.4, -20.0),
		"fov": 50.0,
	},
	"3b_cliff": {
		"pos": Vector3(21.2, 22.4, 41.0),
		"tgt": Vector3(-3.2, 15.6, -6.5),
		"fov": 63.0,
	},
	"3b_bridge": {
		"pos": Vector3(-46.8, 18.8, 13.8),
		"tgt": Vector3(-0.5, 18.0, -13.2),
		"fov": 62.0,
	},
	"3c_harbor": {
		"pos": Vector3(-9.5, 22.0, 57.5),
		"tgt": Vector3(-5.0, 13.4, -2.0),
		"fov": 60.0,
	},
	"3c_harbor_closeup": {
		"pos": Vector3(-9.5, 7.6, 42.5),
		"tgt": Vector3(-5.5, 4.8, 12.0),
		"fov": 58.0,
	},
	"3d_summit_links": {
		"pos": Vector3(-9.0, 24.0, 62.5),
		"tgt": Vector3(-1.5, 18.0, -4.0),
		"fov": 58.0,
	},
	"3d_summit_closeup": {
		"pos": Vector3(22.5, 26.5, 45.0),
		"tgt": Vector3(9.0, 21.0, -11.0),
		"fov": 60.0,
	},
	"3d_lina_mia_anims": {
		"pos": Vector3(-0.2, 27.8, 11.4),
		"tgt": Vector3(-0.2, 24.5, 4.0),
		"fov": 60.0,
	},
	"3e_aerial": {
		"pos": Vector3(-17.5, 35.0, 62.5),
		"tgt": Vector3(-2.5, 16.5, -1.5),
		"fov": 57.5,
	},
}

var sun_light: DirectionalLight3D = null
var fill_light: DirectionalLight3D = null
var world_env: WorldEnvironment = null
var env: Environment = null
var sky_mat: ShaderMaterial = null
var hero_cam: Camera3D = null
var cam_attrs: CameraAttributesPractical = null
var sunbeam_root: Node3D = null
var _interior_lights_root: Node3D = null

var _active_mode: String = "s3_golden_hour"
var _active_preset: String = "3a_plaza"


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

	cam_attrs = CameraAttributesPractical.new()
	cam_attrs.dof_blur_far_enabled = false
	cam_attrs.dof_blur_near_enabled = false
	hero_cam.attributes = cam_attrs

	_ensure_lights_and_env()
	_ensure_sunbeam_fog_volumes()
	apply_lighting_mode("s3_golden_hour")
	apply_camera_preset("3a_plaza")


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
	var preset: Dictionary = CAM_PRESETS["3a_plaza"]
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
		sky_mat.set_shader_parameter("ground_color", Color("#2C4660"))
		sky_mat.set_shader_parameter("cloud_lit_color", Color("#FFF9E4"))
		sky_mat.set_shader_parameter("cloud_mid_color", Color("#F3E2C4"))
		sky_mat.set_shader_parameter("cloud_shadow_color", Color("#8FA8C6"))
		sky_mat.set_shader_parameter("cloud_coverage", 0.0)
		sky_mat.set_shader_parameter("cloud_drift_speed", 0.003)
		sky_mat.set_shader_parameter("sunbeam_strength", 0.11)
		sky_mat.set_shader_parameter("sunbeam_source_dir", -SUN_RAY_DIR.normalized())
		sky_mat.set_shader_parameter("cam_forward_xz", cam_fwd)
		sky.sky_material = sky_mat
	else:
		var psky := ProceduralSkyMaterial.new()
		psky.sky_top_color = Color("#0E66B5")
		psky.sky_horizon_color = Color("#BCE5EA")
		psky.ground_bottom_color = Color("#2C4660")
		psky.ground_horizon_color = Color("#F2DEC0")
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
	var beam_specs: Array[Dictionary] = [
		{"name": "SunbeamShaft_WestRim",  "pos": Vector3(-11.5, 30.8, -6.5),  "size": Vector3(1.3, 1.2, 16.0), "density": 0.026},
		{"name": "SunbeamShaft_MidNorth", "pos": Vector3(-2.5,  33.6, -15.5), "size": Vector3(1.4, 1.3, 18.0), "density": 0.024},
		{"name": "SunbeamShaft_Windmill", "pos": Vector3(4.2,   37.8, -21.5), "size": Vector3(1.6, 1.4, 20.0), "density": 0.022},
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
		env.background_color = Color("#2C241E")
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color("#FFE4C2")
		env.ambient_light_energy = 0.56
		env.ambient_light_sky_contribution = 0.0
		env.volumetric_fog_enabled = false
		env.sdfgi_enabled = false
		env.fog_enabled = false
		env.ssao_enabled = true
		env.ssao_intensity = 1.45
		env.ssao_radius = 0.65
		env.glow_enabled = true
		env.glow_intensity = 0.22
		env.glow_hdr_threshold = 1.15
		env.tonemap_mode = Environment.TONE_MAPPER_ACES
		env.tonemap_exposure = 1.02
		env.tonemap_white = 2.2
		env.adjustment_enabled = true
		env.adjustment_contrast = 1.06
		env.adjustment_saturation = 1.04
		env.adjustment_brightness = 1.0

		sun_light.look_at_from_position(Vector3.ZERO, Vector3(-0.35, -0.75, -0.56).normalized(), Vector3.UP)
		sun_light.light_color = Color("#FFE3BE")
		sun_light.light_energy = 0.22
		sun_light.shadow_enabled = false

		fill_light.look_at_from_position(Vector3.ZERO, Vector3(0.45, -0.50, 0.72).normalized(), Vector3.UP)
		fill_light.light_color = Color("#B8C8DF")
		fill_light.light_energy = 0.26
		fill_light.shadow_enabled = false

		if sunbeam_root != null:
			sunbeam_root.visible = false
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

	_configure_golden_sky(env)

	var is_3b := (mode_name == "s3_golden_hour_3b")
	var is_3c := (mode_name == "s3_golden_hour_3c")
	var is_3bc := is_3b or is_3c
	var raw_ray := SUN_RAY_DIR_3C if is_3c else (SUN_RAY_DIR_3B if is_3b else SUN_RAY_DIR)
	var ray_n := raw_ray.normalized()
	sun_light.look_at_from_position(Vector3.ZERO, ray_n, Vector3.UP)
	sun_light.light_color = Color("#FFE0B0") if is_3bc else Color("#FFE0B2")
	sun_light.light_energy = 2.12 if is_3c else (2.10 if is_3b else 2.15)
	sun_light.shadow_enabled = true
	sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun_light.directional_shadow_max_distance = 165.0 if is_3b else 140.0
	sun_light.directional_shadow_blend_splits = true
	sun_light.shadow_opacity = 1.0
	sun_light.shadow_bias = 0.025
	sun_light.shadow_normal_bias = 1.0
	sun_light.shadow_blur = 1.12

	# Cool indigo sky fill lifting shadows cleanly while preserving ~40% crisp cool side shadows
	fill_light.look_at_from_position(Vector3.ZERO, Vector3(-0.55, -0.58, 0.60).normalized(), Vector3.UP)
	fill_light.light_color = Color("#5682D4") if is_3bc else Color("#5B88D6")
	fill_light.light_energy = 0.32 if is_3bc else 0.39
	fill_light.shadow_enabled = false

	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = Color("#4B689E") if is_3bc else Color("#4B6496")
	env.ambient_light_energy = 1.0
	env.ambient_light_sky_contribution = 0.40 if is_3bc else 0.46

	# Balanced SDFGI warm diffuse bounce preserving crisp shadow contrast
	env.sdfgi_enabled = true
	env.sdfgi_energy = 0.48 if is_3bc else 0.52
	env.sdfgi_bounce_feedback = 0.40 if is_3bc else 0.42
	env.sdfgi_cascades = 4
	env.sdfgi_min_cell_size = 0.38
	env.sdfgi_normal_bias = 1.10
	env.sdfgi_probe_bias = 1.10
	env.sdfgi_use_occlusion = true
	env.sdfgi_read_sky_light = true
	env.sdfgi_y_scale = Environment.SDFGI_Y_SCALE_75_PERCENT

	# Cool-teal aerial perspective fog starting behind mid-town (3B/3C pushes begin >= 155m so mountains stay saturated!)
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color("#9FC4D2")
	env.fog_light_energy = 0.92
	env.fog_sun_scatter = 0.16
	env.fog_depth_begin = 155.0 if is_3bc else 68.0
	env.fog_depth_end = 360.0 if is_3bc else 250.0
	env.fog_density = 0.08 if is_3bc else 0.14
	env.fog_sky_affect = 0.04

	# Gentle volumetric fog + diagonal sun shafts
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.0011 if is_3bc else 0.0018
	env.volumetric_fog_albedo = Color("#FFE6BA")
	env.volumetric_fog_emission = Color("#000000")
	env.volumetric_fog_emission_energy = 0.0
	env.volumetric_fog_anisotropy = 0.78
	env.volumetric_fog_length = 110.0
	env.volumetric_fog_detail_spread = 2.0
	env.volumetric_fog_sky_affect = 0.02
	if sunbeam_root != null:
		sunbeam_root.visible = true

	# Calibrated ACES filmic grading (eliminates orange over-saturation & flat washed contrast)
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.91 if is_3c else (0.90 if is_3b else 0.94)
	env.tonemap_white = 2.5
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.12 if is_3bc else 1.09
	env.adjustment_saturation = 0.94
	env.adjustment_brightness = 1.0

	# Deep crevice contact AO + restrained specular glow
	env.ssao_enabled = true
	env.ssao_intensity = 2.35
	env.ssao_radius = 0.88
	env.ssao_power = 1.50
	env.ssao_detail = 0.55
	env.ssao_horizon = 0.06
	env.ssao_sharpness = 0.94

	env.glow_enabled = true
	env.glow_intensity = 0.18
	env.glow_bloom = 0.02
	env.glow_hdr_threshold = 1.22
	env.glow_hdr_scale = 1.25


func apply_camera_preset(preset_name: String = "3a_plaza") -> Dictionary:
	_active_preset = preset_name
	var d: Dictionary = CAM_PRESETS.get(preset_name, CAM_PRESETS["3a_plaza"]) as Dictionary
	var pos: Vector3 = d["pos"] as Vector3
	var tgt: Vector3 = d["tgt"] as Vector3
	var fov_deg: float = float(d["fov"])
	if sky_mat != null:
		var use_panorama_clouds := (preset_name == "3a_plaza" or preset_name.begins_with("3b_") or preset_name.begins_with("3c_") or preset_name.begins_with("3d_") or preset_name.begins_with("3e_"))
		sky_mat.set_shader_parameter("cloud_coverage", 0.0 if use_panorama_clouds else 0.56)
		var cam_fwd := Vector3(tgt.x - pos.x, 0.0, tgt.z - pos.z).normalized()
		sky_mat.set_shader_parameter("cam_forward_xz", cam_fwd)
	return apply_hero_camera(pos, tgt, fov_deg, preset_name)


func apply_hero_camera(
	pos: Vector3 = Vector3(-10.6, 30.4, 17.4),
	tgt: Vector3 = Vector3(0.5, 29.4, -20.0),
	fov_deg: float = 50.0,
	preset_label: String = "3a_plaza"
) -> Dictionary:
	if hero_cam == null:
		return {}
	hero_cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	hero_cam.fov = fov_deg
	hero_cam.near = 0.2
	hero_cam.far = 520.0
	hero_cam.look_at_from_position(pos, tgt, Vector3.UP)
	hero_cam.current = true

	if sky_mat != null:
		var cam_fwd := Vector3(tgt.x - pos.x, 0.0, tgt.z - pos.z).normalized()
		if cam_fwd.length_squared() > 0.001:
			sky_mat.set_shader_parameter("cam_forward_xz", cam_fwd)

	var diff := tgt - pos
	var horiz := Vector2(diff.x, diff.z).length()
	var pitch_deg := rad_to_deg(atan2(diff.y, maxf(0.001, horiz)))
	var yaw_deg := rad_to_deg(atan2(-diff.x, -diff.z))

	return {
		"preset": preset_label,
		"pos": [snappedf(pos.x, 0.01), snappedf(pos.y, 0.01), snappedf(pos.z, 0.01)],
		"target": [snappedf(tgt.x, 0.01), snappedf(tgt.y, 0.01), snappedf(tgt.z, 0.01)],
		"fov_deg": fov_deg,
		"tilt_deg": snappedf(pitch_deg, 0.1),
		"yaw_deg": snappedf(yaw_deg, 0.1),
	}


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
		"sdfgi_energy": env.sdfgi_energy,
		"sdfgi_bounce": env.sdfgi_bounce_feedback,
		"volumetric_fog": env.volumetric_fog_enabled,
		"exposure": env.tonemap_exposure,
		"tonemap_white": env.tonemap_white,
		"contrast": env.adjustment_contrast,
		"saturation": env.adjustment_saturation,
	}
