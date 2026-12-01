extends Node3D
class_name VoxelEnvironmentRig

## Voxel Miniature Lighting, Tilt-Shift DoF, Voxel Particle Atmosphere,
## Multi-Windmill (6x) & Waterwheel (3x) Rig, Blacksmith Forge Fire,
## Cascaded Shadow Adaptation (2 splits follow / 4 splits overview),
## and Chapter 4 "Day the Wind Stopped" Windmill/Waterwheel Stop + Ash-Snow Controller.

const WINDMILL_BASE_SPEED_DEG := 36.0
const WATERWHEEL_BASE_SPEED_DEG := 38.0

# Sunny Morningwind Palette
const SUNNY_SUN_COLOR := Color("#FFD79C")
const SUNNY_SUN_ENERGY := 1.02
const SUNNY_FILL_COLOR := Color("#7F9FD6")
const SUNNY_FILL_ENERGY := 0.18
const SUNNY_SKY_TOP := Color("#4E86C8")
const SUNNY_SKY_HORIZON := Color("#CBE4ED")
const SUNNY_GROUND_BOTTOM := Color("#5A783C")
const SUNNY_GROUND_HORIZON := Color("#B8CEB0")
const SUNNY_AMBIENT_CONTRIB := 0.26
const SUNNY_AMBIENT_COLOR := Color("#6B95C9")
const SUNNY_FOG_COLOR := Color("#C9DFE8")
const SUNNY_FOG_ENERGY := 0.92
const SUNNY_FOG_DENSITY := 0.20
const SUNNY_FOG_BEGIN := 52.0
const SUNNY_FOG_END := 172.0

# Golden Dusk Palette
const DUSK_SUN_COLOR := Color("#FF9452")
const DUSK_SUN_ENERGY := 0.88
const DUSK_FILL_COLOR := Color("#5D73B2")
const DUSK_FILL_ENERGY := 0.20
const DUSK_SKY_TOP := Color("#3B4D84")
const DUSK_SKY_HORIZON := Color("#E88B5A")
const DUSK_GROUND_BOTTOM := Color("#383234")
const DUSK_GROUND_HORIZON := Color("#8C6252")
const DUSK_AMBIENT_CONTRIB := 0.22
const DUSK_AMBIENT_COLOR := Color("#5A689C")
const DUSK_FOG_COLOR := Color("#B67B66")
const DUSK_FOG_ENERGY := 0.80
const DUSK_FOG_DENSITY := 0.24

# Moonlit Lantern Night Palette
const NIGHT_SUN_COLOR := Color("#799FE0")
const NIGHT_SUN_ENERGY := 0.44
const NIGHT_FILL_COLOR := Color("#2D4575")
const NIGHT_FILL_ENERGY := 0.18
const NIGHT_SKY_TOP := Color("#0E1A36")
const NIGHT_SKY_HORIZON := Color("#1F3761")
const NIGHT_GROUND_BOTTOM := Color("#121926")
const NIGHT_GROUND_HORIZON := Color("#1B2D48")
const NIGHT_AMBIENT_CONTRIB := 0.18
const NIGHT_AMBIENT_COLOR := Color("#2B3F6A")
const NIGHT_FOG_COLOR := Color("#1B2E52")
const NIGHT_FOG_ENERGY := 0.55
const NIGHT_FOG_DENSITY := 0.22

# Chapter 4 "Day the Wind Stopped" Cold Grey-Cyan Dusk Palette
const ASH_SUN_COLOR := Color("#9EB4C8")
const ASH_SUN_ENERGY := 0.62
const ASH_FILL_COLOR := Color("#6A7F96")
const ASH_FILL_ENERGY := 0.34
const ASH_SKY_TOP := Color("#334252")
const ASH_SKY_HORIZON := Color("#7F9099")
const ASH_GROUND_BOTTOM := Color("#3A4248")
const ASH_GROUND_HORIZON := Color("#5E6B72")
const ASH_AMBIENT_CONTRIB := 0.56
const ASH_AMBIENT_COLOR := Color("#748999")
const ASH_FOG_COLOR := Color("#7F9099")
const ASH_FOG_ENERGY := 0.85
const ASH_FOG_DENSITY := 0.52
const ASH_FOG_BEGIN := 26.0
const ASH_FOG_END := 112.0

# Round 18 Interior Architectural Warm Mist Palette
const INTERIOR_BG_COLOR := Color("#9C9183")
const INTERIOR_SUN_COLOR := Color("#FFE0B5")
const INTERIOR_SUN_ENERGY := 0.56
const INTERIOR_FILL_COLOR := Color("#96ACCE")
const INTERIOR_FILL_ENERGY := 0.28
const INTERIOR_AMBIENT_COLOR := Color("#ABA092")
const INTERIOR_AMBIENT_ENERGY := 0.48

var sun_light: DirectionalLight3D = null
var fill_light: DirectionalLight3D = null
var _player_fill_light: OmniLight3D = null
var world_env: WorldEnvironment = null
var env: Environment = null
var sky_mat: ProceduralSkyMaterial = null
var camera_attrs: CameraAttributesPractical = null

var _particles_root: Node3D = null
var _pollen_particles: CPUParticles3D = null
var _ash_snow_particles: CPUParticles3D = null
var _chimney_smokes: Array[CPUParticles3D] = []
var _fountain_effects: Array[Node3D] = []
var _waterfall_effects: Array[Node3D] = []
var _forge_effects: Array[Node3D] = []
var _forge_lights: Array[Dictionary] = []
var _interior_fx_root: Node3D = null
var _interior_effects: Array[Node3D] = []
var _interior_flicker_lights: Array[Dictionary] = []
var _interior_rotators: Array[Dictionary] = []

var _windmill_blades: Node3D = null # Primary windmill (#1) compatibility ref
var _windmill_blades_list: Array[Node3D] = []
var _windmill_speed_deg: float = WINDMILL_BASE_SPEED_DEG
var _windmill_stopped: bool = false
var _stop_seq_active: bool = false
var _stop_seq_elapsed: float = 0.0
var _stop_seq_duration: float = 3.2

var _waterwheels: Array[Dictionary] = []
var _waterwheel_speed_deg: float = WATERWHEEL_BASE_SPEED_DEG

var _ash_snow_mode: bool = false
var _ash_blend: float = 0.0
var _ash_target_blend: float = 0.0
var _ash_blend_speed: float = 0.45
var _last_dof_distance: float = 22.5
var _dof_enabled: bool = true
var _overview_mode: bool = false
var _interior_mode: bool = false
var _time_of_day: String = "day"
var _outdoor_mood_lights: Array[Dictionary] = []
var _lantern_glow_mats: Array[ShaderMaterial] = []
var _water_mood_mats: Array[ShaderMaterial] = []
var _pulse_clock: float = 0.0

var _pollen_mesh: BoxMesh = null
var _smoke_mesh: BoxMesh = null
var _splash_mesh: BoxMesh = null
var _ash_mesh: BoxMesh = null
var _spark_mesh: BoxMesh = null


func _ready() -> void:
	setup_environment()


func _exit_tree() -> void:
	_outdoor_mood_lights.clear()
	_lantern_glow_mats.clear()
	_water_mood_mats.clear()
	_forge_lights.clear()
	_windmill_blades_list.clear()
	_waterwheels.clear()
	_interior_flicker_lights.clear()
	_interior_rotators.clear()


func setup_environment() -> void:
	if sun_light == null:
		sun_light = get_node_or_null("SunLight") as DirectionalLight3D
	if sun_light == null:
		sun_light = DirectionalLight3D.new()
		sun_light.name = "SunLight"
		add_child(sun_light)

	sun_light.rotation_degrees = Vector3(-34.0, 34.0, 0.0)
	sun_light.light_color = SUNNY_SUN_COLOR
	sun_light.light_energy = SUNNY_SUN_ENERGY
	sun_light.shadow_enabled = true
	sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun_light.directional_shadow_max_distance = 115.0
	sun_light.directional_shadow_blend_splits = true
	sun_light.shadow_opacity = 0.64
	sun_light.shadow_bias = 0.04
	sun_light.shadow_normal_bias = 1.2
	sun_light.shadow_blur = 2.0

	if fill_light == null:
		fill_light = get_node_or_null("SkyFillLight") as DirectionalLight3D
	if fill_light == null:
		fill_light = DirectionalLight3D.new()
		fill_light.name = "SkyFillLight"
		add_child(fill_light)

	fill_light.rotation_degrees = Vector3(-28.0, -145.0, 0.0)
	fill_light.light_color = SUNNY_FILL_COLOR
	fill_light.light_energy = SUNNY_FILL_ENERGY
	fill_light.shadow_enabled = false

	if _player_fill_light == null:
		_player_fill_light = get_node_or_null("PlayerFollowFillLight") as OmniLight3D
	if _player_fill_light == null:
		_player_fill_light = OmniLight3D.new()
		_player_fill_light.name = "PlayerFollowFillLight"
		add_child(_player_fill_light)
	_player_fill_light.light_color = Color("#FFF0D6")
	_player_fill_light.light_energy = 0.14
	_player_fill_light.omni_range = 2.4
	_player_fill_light.omni_attenuation = 1.8
	_player_fill_light.shadow_enabled = false

	if world_env == null:
		world_env = get_node_or_null("WorldEnvironment") as WorldEnvironment
	if world_env == null:
		world_env = WorldEnvironment.new()
		world_env.name = "WorldEnvironment"
		add_child(world_env)

	if env == null:
		env = Environment.new()
	if sky_mat == null:
		sky_mat = ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = SUNNY_SKY_TOP
	sky_mat.sky_horizon_color = SUNNY_SKY_HORIZON
	sky_mat.sky_curve = 0.14
	sky_mat.ground_bottom_color = SUNNY_GROUND_BOTTOM
	sky_mat.ground_horizon_color = SUNNY_GROUND_HORIZON
	sky_mat.ground_curve = 0.12
	sky_mat.sun_angle_max = 28.0
	sky_mat.sun_curve = 0.12

	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = SUNNY_AMBIENT_CONTRIB
	env.ambient_light_color = SUNNY_AMBIENT_COLOR

	# ACES Tone Mapping + Cinematic Contrast Curve
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.78
	env.tonemap_white = 1.35
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.09
	env.adjustment_saturation = 1.04
	env.adjustment_brightness = 0.96

	# SSAO tuned for 0.04m miniature voxel reliefs
	env.ssao_enabled = true
	env.ssao_radius = 0.85
	env.ssao_intensity = 2.15
	env.ssao_power = 1.65
	env.ssao_detail = 0.50
	env.ssao_horizon = 0.06
	env.ssao_sharpness = 0.95

	# Moderate soft Glow (threshold above max voxel plaster luminance)
	env.glow_enabled = true
	env.glow_intensity = 0.24
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.18
	env.glow_hdr_scale = 1.45

	# Shallow distant depth fog
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = SUNNY_FOG_COLOR
	env.fog_light_energy = SUNNY_FOG_ENERGY
	env.fog_sun_scatter = 0.22
	env.fog_density = SUNNY_FOG_DENSITY
	env.fog_depth_curve = 1.2
	env.fog_depth_begin = SUNNY_FOG_BEGIN
	env.fog_depth_end = SUNNY_FOG_END
	env.fog_sky_affect = 0.14

	env.sdfgi_enabled = false
	env.ssr_enabled = false
	env.volumetric_fog_enabled = false
	world_env.environment = env

	# Tilt-Shift Miniature CameraAttributesPractical (gentle near DoF avoids foreground blob smearing)
	if camera_attrs == null:
		camera_attrs = CameraAttributesPractical.new()
	camera_attrs.dof_blur_far_enabled = true
	camera_attrs.dof_blur_far_distance = 34.0
	camera_attrs.dof_blur_far_transition = 10.0
	camera_attrs.dof_blur_near_enabled = true
	camera_attrs.dof_blur_near_distance = 14.5
	camera_attrs.dof_blur_near_transition = 4.2
	camera_attrs.dof_blur_amount = 0.045

	_ensure_particle_meshes()
	_ensure_global_particles()

	var vp := get_viewport()
	if vp != null:
		vp.msaa_3d = Viewport.MSAA_4X
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
		vp.use_taa = false


func clear_dynamic_registrations() -> void:
	_windmill_blades = null
	_windmill_blades_list.clear()
	_waterwheels.clear()
	_forge_lights.clear()
	_outdoor_mood_lights.clear()
	_lantern_glow_mats.clear()
	_water_mood_mats.clear()
	for s in _chimney_smokes:
		if is_instance_valid(s):
			s.queue_free()
	_chimney_smokes.clear()
	for f in _fountain_effects:
		if is_instance_valid(f):
			f.queue_free()
	_fountain_effects.clear()
	for wf in _waterfall_effects:
		if is_instance_valid(wf):
			wf.queue_free()
	_waterfall_effects.clear()
	for fg in _forge_effects:
		if is_instance_valid(fg):
			fg.queue_free()
	_forge_effects.clear()
	clear_interior_effects()


func clear_interior_effects() -> void:
	_interior_flicker_lights.clear()
	_interior_rotators.clear()
	for eff in _interior_effects:
		if is_instance_valid(eff):
			if eff.get_parent() != null:
				eff.get_parent().remove_child(eff)
			eff.queue_free()
	_interior_effects.clear()


func _ensure_interior_fx_root() -> void:
	if _interior_fx_root == null or not is_instance_valid(_interior_fx_root):
		_interior_fx_root = get_node_or_null("InteriorFxRoot") as Node3D
	if _interior_fx_root == null:
		_interior_fx_root = Node3D.new()
		_interior_fx_root.name = "InteriorFxRoot"
		add_child(_interior_fx_root)


func _ensure_particle_meshes() -> void:
	if _pollen_mesh == null:
		_pollen_mesh = BoxMesh.new()
		_pollen_mesh.size = Vector3(0.055, 0.055, 0.055)
		var p_mat := StandardMaterial3D.new()
		p_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		p_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		p_mat.vertex_color_use_as_albedo = true
		p_mat.albedo_color = Color.WHITE
		_pollen_mesh.material = p_mat

	if _smoke_mesh == null:
		_smoke_mesh = BoxMesh.new()
		_smoke_mesh.size = Vector3(0.11, 0.11, 0.11)
		var s_mat := StandardMaterial3D.new()
		s_mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
		s_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		s_mat.roughness = 0.94
		s_mat.metallic_specular = 0.05
		s_mat.vertex_color_use_as_albedo = true
		s_mat.albedo_color = Color.WHITE
		_smoke_mesh.material = s_mat

	if _splash_mesh == null:
		_splash_mesh = BoxMesh.new()
		_splash_mesh.size = Vector3(0.04, 0.04, 0.04)
		var w_mat := StandardMaterial3D.new()
		w_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		w_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		w_mat.vertex_color_use_as_albedo = true
		w_mat.albedo_color = Color.WHITE
		_splash_mesh.material = w_mat

	if _ash_mesh == null:
		_ash_mesh = BoxMesh.new()
		_ash_mesh.size = Vector3(0.082, 0.082, 0.082)
		var a_mat := StandardMaterial3D.new()
		a_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		a_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		a_mat.vertex_color_use_as_albedo = true
		a_mat.albedo_color = Color.WHITE
		_ash_mesh.material = a_mat

	if _spark_mesh == null:
		_spark_mesh = BoxMesh.new()
		_spark_mesh.size = Vector3(0.042, 0.042, 0.042)
		var sp_mat := StandardMaterial3D.new()
		sp_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sp_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sp_mat.vertex_color_use_as_albedo = true
		sp_mat.albedo_color = Color.WHITE
		_spark_mesh.material = sp_mat


func _ensure_global_particles() -> void:
	if _particles_root == null:
		_particles_root = get_node_or_null("VoxelParticlesRoot") as Node3D
	if _particles_root == null:
		_particles_root = Node3D.new()
		_particles_root.name = "VoxelParticlesRoot"
		add_child(_particles_root)

	if _pollen_particles == null:
		_pollen_particles = CPUParticles3D.new()
		_pollen_particles.name = "SunnyPollenParticles"
		_pollen_particles.position = Vector3(0.0, 4.5, 0.0)
		_pollen_particles.local_coords = false
		_pollen_particles.amount = 200
		_pollen_particles.lifetime = 6.0
		_pollen_particles.preprocess = 2.0
		_pollen_particles.mesh = _pollen_mesh
		_pollen_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_pollen_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		_pollen_particles.emission_box_extents = Vector3(24.0, 3.6, 24.0)
		_pollen_particles.direction = Vector3(0.6, 0.18, 0.15)
		_pollen_particles.spread = 35.0
		_pollen_particles.gravity = Vector3(0.08, -0.04, 0.02)
		_pollen_particles.initial_velocity_min = 0.25
		_pollen_particles.initial_velocity_max = 0.65
		_pollen_particles.angular_velocity_min = -45.0
		_pollen_particles.angular_velocity_max = 45.0
		_pollen_particles.scale_amount_min = 0.75
		_pollen_particles.scale_amount_max = 1.35

		var p_grad := Gradient.new()
		p_grad.set_color(0, Color("#FFE78C", 0.0))
		p_grad.add_point(0.18, Color("#FFE278", 0.90))
		p_grad.add_point(0.75, Color("#FFD25A", 0.80))
		p_grad.set_color(p_grad.get_point_count() - 1, Color("#FFD25A", 0.0))
		_pollen_particles.color_ramp = p_grad
		_pollen_particles.emitting = true
		_particles_root.add_child(_pollen_particles)

	if _ash_snow_particles == null:
		_ash_snow_particles = CPUParticles3D.new()
		_ash_snow_particles.name = "AshSnowParticles"
		_ash_snow_particles.position = Vector3(0.0, 6.2, -4.0)
		_ash_snow_particles.local_coords = false
		_ash_snow_particles.amount = 2600
		_ash_snow_particles.lifetime = 5.2
		_ash_snow_particles.preprocess = 0.8
		_ash_snow_particles.mesh = _ash_mesh
		_ash_snow_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_ash_snow_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		_ash_snow_particles.emission_box_extents = Vector3(28.0, 4.5, 32.0)
		_ash_snow_particles.direction = Vector3(-0.14, -1.0, 0.06)
		_ash_snow_particles.spread = 24.0
		_ash_snow_particles.gravity = Vector3(-0.28, -1.55, 0.10)
		_ash_snow_particles.initial_velocity_min = 0.45
		_ash_snow_particles.initial_velocity_max = 1.25
		_ash_snow_particles.angular_velocity_min = -75.0
		_ash_snow_particles.angular_velocity_max = 75.0
		_ash_snow_particles.scale_amount_min = 0.72
		_ash_snow_particles.scale_amount_max = 1.42

		var a_grad := Gradient.new()
		a_grad.set_color(0, Color(0.92, 0.95, 0.98, 0.0))
		a_grad.add_point(0.14, Color(0.93, 0.96, 0.99, 0.92))
		a_grad.add_point(0.80, Color(0.84, 0.89, 0.93, 0.84))
		a_grad.set_color(a_grad.get_point_count() - 1, Color(0.80, 0.85, 0.90, 0.0))
		_ash_snow_particles.color_ramp = a_grad
		_ash_snow_particles.emitting = false
		_ash_snow_particles.visible = false
		_particles_root.add_child(_ash_snow_particles)


func attach_chimney_smoke(world_pos: Vector3, node_name: String = "ChimneySmoke") -> CPUParticles3D:
	_ensure_particle_meshes()
	_ensure_global_particles()

	var smoke := CPUParticles3D.new()
	smoke.name = node_name
	smoke.position = world_pos + Vector3(0.0, 0.08, 0.0)
	smoke.amount = 24
	smoke.lifetime = 2.6
	smoke.preprocess = 1.6
	smoke.mesh = _smoke_mesh
	smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	smoke.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	smoke.emission_sphere_radius = 0.10
	smoke.direction = Vector3(0.16, 1.0, 0.06)
	smoke.spread = 14.0
	smoke.gravity = Vector3(0.08, 0.06, 0.02)
	smoke.initial_velocity_min = 0.48
	smoke.initial_velocity_max = 0.72
	smoke.angular_velocity_min = -32.0
	smoke.angular_velocity_max = 32.0
	smoke.scale_amount_min = 0.55
	smoke.scale_amount_max = 1.05

	var scale_curve := Curve.new()
	scale_curve.add_point(Vector2(0.0, 0.55))
	scale_curve.add_point(Vector2(0.45, 1.00))
	scale_curve.add_point(Vector2(1.0, 1.35))
	smoke.scale_amount_curve = scale_curve

	var s_grad := Gradient.new()
	s_grad.set_color(0, Color("#F6EFE2", 0.0))
	s_grad.add_point(0.15, Color("#F4ECE0", 0.82))
	s_grad.add_point(0.65, Color("#EAE2D6", 0.50))
	s_grad.set_color(s_grad.get_point_count() - 1, Color("#E6DDD0", 0.0))
	smoke.color_ramp = s_grad
	smoke.emitting = true

	_particles_root.add_child(smoke)
	_chimney_smokes.append(smoke)
	return smoke


func attach_fountain_splash(center_world_pos: Vector3, basin_radius: float = 1.12, top_jet_height: float = 2.05) -> Node3D:
	_ensure_particle_meshes()
	_ensure_global_particles()

	var root := Node3D.new()
	root.name = "FountainVoxelSplash"
	root.position = center_world_pos
	_particles_root.add_child(root)

	var ring_splash := CPUParticles3D.new()
	ring_splash.name = "BasinSplashRing"
	ring_splash.position = Vector3(0.0, 0.62, 0.0)
	ring_splash.amount = 38
	ring_splash.lifetime = 0.90
	ring_splash.preprocess = 1.0
	ring_splash.mesh = _splash_mesh
	ring_splash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring_splash.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	ring_splash.emission_ring_radius = basin_radius
	ring_splash.emission_ring_inner_radius = maxf(0.25, basin_radius * 0.62)
	ring_splash.emission_ring_height = 0.06
	ring_splash.emission_ring_axis = Vector3.UP
	ring_splash.direction = Vector3(0.0, 1.0, 0.0)
	ring_splash.spread = 38.0
	ring_splash.gravity = Vector3(0.0, -3.4, 0.0)
	ring_splash.initial_velocity_min = 0.65
	ring_splash.initial_velocity_max = 1.20
	ring_splash.scale_amount_min = 0.70
	ring_splash.scale_amount_max = 1.25

	var w_grad := Gradient.new()
	w_grad.set_color(0, Color("#D8FAF8", 0.0))
	w_grad.add_point(0.18, Color("#C4F6F2", 0.90))
	w_grad.add_point(0.75, Color("#7AD8D3", 0.75))
	w_grad.set_color(w_grad.get_point_count() - 1, Color("#7AD8D3", 0.0))
	ring_splash.color_ramp = w_grad
	ring_splash.emitting = true
	root.add_child(ring_splash)

	var top_jet := CPUParticles3D.new()
	top_jet.name = "UpperNozzleDroplets"
	top_jet.position = Vector3(0.0, top_jet_height, 0.0)
	top_jet.amount = 24
	top_jet.lifetime = 0.95
	top_jet.preprocess = 1.0
	top_jet.mesh = _splash_mesh
	top_jet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	top_jet.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	top_jet.emission_sphere_radius = 0.14
	top_jet.direction = Vector3(0.0, 1.0, 0.0)
	top_jet.spread = 46.0
	top_jet.gravity = Vector3(0.0, -4.2, 0.0)
	top_jet.initial_velocity_min = 0.90
	top_jet.initial_velocity_max = 1.55
	top_jet.scale_amount_min = 0.75
	top_jet.scale_amount_max = 1.20
	top_jet.color_ramp = w_grad
	top_jet.emitting = true
	root.add_child(top_jet)

	_fountain_effects.append(root)
	return root


func attach_waterfall_spray(world_pos: Vector3, node_name: String = "WestCascadeWaterfallSpray") -> Node3D:
	_ensure_particle_meshes()
	_ensure_global_particles()

	var root := Node3D.new()
	root.name = node_name
	root.position = world_pos
	_particles_root.add_child(root)

	var plunge_spray := CPUParticles3D.new()
	plunge_spray.name = "CascadePlungeSpray"
	plunge_spray.position = Vector3(0.0, 0.04, 0.0)
	plunge_spray.amount = 44
	plunge_spray.lifetime = 0.85
	plunge_spray.preprocess = 1.0
	plunge_spray.mesh = _splash_mesh
	plunge_spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	plunge_spray.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	plunge_spray.emission_box_extents = Vector3(0.45, 0.14, 0.85)
	plunge_spray.direction = Vector3(0.35, 1.0, 0.0)
	plunge_spray.spread = 42.0
	plunge_spray.gravity = Vector3(0.0, -3.6, 0.0)
	plunge_spray.initial_velocity_min = 0.65
	plunge_spray.initial_velocity_max = 1.35
	plunge_spray.scale_amount_min = 0.80
	plunge_spray.scale_amount_max = 1.40

	var w_grad := Gradient.new()
	w_grad.set_color(0, Color("#BBE8E5", 0.0))
	w_grad.add_point(0.16, Color("#9EDAD8", 0.68))
	w_grad.add_point(0.75, Color("#60B8BC", 0.48))
	w_grad.set_color(w_grad.get_point_count() - 1, Color("#60B8BC", 0.0))
	plunge_spray.color_ramp = w_grad
	plunge_spray.emitting = true
	root.add_child(plunge_spray)

	var upper_mist := CPUParticles3D.new()
	upper_mist.name = "CascadeUpperMist"
	upper_mist.position = Vector3(-0.90, 1.05, 0.0)
	upper_mist.amount = 24
	upper_mist.lifetime = 0.80
	upper_mist.preprocess = 0.8
	upper_mist.mesh = _splash_mesh
	upper_mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	upper_mist.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	upper_mist.emission_box_extents = Vector3(0.45, 0.40, 0.75)
	upper_mist.direction = Vector3(0.45, 0.65, 0.0)
	upper_mist.spread = 35.0
	upper_mist.gravity = Vector3(0.0, -2.4, 0.0)
	upper_mist.initial_velocity_min = 0.45
	upper_mist.initial_velocity_max = 0.95
	upper_mist.scale_amount_min = 0.70
	upper_mist.scale_amount_max = 1.25
	upper_mist.color_ramp = w_grad
	upper_mist.emitting = true
	root.add_child(upper_mist)

	_waterfall_effects.append(root)
	return root


func attach_forge_fire(world_pos: Vector3, node_name: String = "BlacksmithForgeFire") -> Node3D:
	_ensure_particle_meshes()
	_ensure_global_particles()

	var root := Node3D.new()
	root.name = node_name
	root.position = world_pos
	_particles_root.add_child(root)

	var glow := OmniLight3D.new()
	glow.name = "ForgeEmberLight"
	glow.position = Vector3(0.0, 0.25, 0.0)
	glow.light_color = Color("#FF6E24")
	glow.light_energy = 1.75
	glow.omni_range = 6.5
	glow.omni_attenuation = 1.4
	glow.shadow_enabled = false
	root.add_child(glow)
	_forge_lights.append({"light": glow, "base_energy": 1.75, "phase": float(_forge_lights.size()) * 1.37})

	var sparks := CPUParticles3D.new()
	sparks.name = "ForgeVoxelSparks"
	sparks.position = Vector3(0.0, 0.12, 0.0)
	sparks.amount = 28
	sparks.lifetime = 0.90
	sparks.preprocess = 0.8
	sparks.mesh = _spark_mesh
	sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	sparks.emission_sphere_radius = 0.22
	sparks.direction = Vector3(0.08, 1.0, 0.06)
	sparks.spread = 36.0
	sparks.gravity = Vector3(0.0, -3.2, 0.0)
	sparks.initial_velocity_min = 1.15
	sparks.initial_velocity_max = 2.25
	sparks.angular_velocity_min = -90.0
	sparks.angular_velocity_max = 90.0
	sparks.scale_amount_min = 0.55
	sparks.scale_amount_max = 1.15

	var sp_grad := Gradient.new()
	sp_grad.set_color(0, Color("#FFF3A6", 0.0))
	sp_grad.add_point(0.12, Color("#FFB338", 0.98))
	sp_grad.add_point(0.65, Color("#E85322", 0.85))
	sp_grad.set_color(sp_grad.get_point_count() - 1, Color("#8E2514", 0.0))
	sparks.color_ramp = sp_grad
	sparks.emitting = true
	root.add_child(sparks)

	_forge_effects.append(root)
	return root


func attach_interior_hearth_fire(
	world_pos: Vector3,
	node_name: String = "InteriorHearthFire",
	fire_color: Color = Color("#FF7A28"),
	energy: float = 1.85,
	range_m: float = 7.2
) -> Node3D:
	_ensure_particle_meshes()
	_ensure_interior_fx_root()

	var root := Node3D.new()
	root.name = node_name
	root.position = world_pos
	_interior_fx_root.add_child(root)

	var glow := OmniLight3D.new()
	glow.name = "InteriorHearthLight"
	glow.position = Vector3(0.0, 0.22, 0.0)
	glow.light_color = fire_color
	glow.light_energy = energy
	glow.omni_range = range_m
	glow.omni_attenuation = 1.35
	glow.shadow_enabled = false
	root.add_child(glow)
	_interior_flicker_lights.append({
		"light": glow,
		"base_energy": energy,
		"phase": float(_interior_flicker_lights.size()) * 1.63,
	})

	var sparks := CPUParticles3D.new()
	sparks.name = "InteriorHearthSparks"
	sparks.position = Vector3(0.0, 0.06, 0.0)
	sparks.amount = 20
	sparks.lifetime = 0.85
	sparks.preprocess = 0.6
	sparks.mesh = _spark_mesh
	sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	sparks.emission_sphere_radius = 0.16
	sparks.direction = Vector3(0.0, 1.0, 0.04)
	sparks.spread = 28.0
	sparks.gravity = Vector3(0.0, -2.4, 0.0)
	sparks.initial_velocity_min = 0.75
	sparks.initial_velocity_max = 1.55
	sparks.angular_velocity_min = -70.0
	sparks.angular_velocity_max = 70.0
	sparks.scale_amount_min = 0.45
	sparks.scale_amount_max = 0.92

	var sp_grad := Gradient.new()
	sp_grad.set_color(0, Color("#FFF3A6", 0.0))
	sp_grad.add_point(0.14, Color("#FFB338", 0.96))
	sp_grad.add_point(0.68, Color("#E85322", 0.82))
	sp_grad.set_color(sp_grad.get_point_count() - 1, Color("#8E2514", 0.0))
	sparks.color_ramp = sp_grad
	sparks.emitting = true
	root.add_child(sparks)

	_interior_effects.append(root)
	return root


func attach_interior_warm_light(
	world_pos: Vector3,
	light_color: Color = Color("#FFD694"),
	energy: float = 0.90,
	range_m: float = 9.5,
	node_name: String = "InteriorWarmLight"
) -> OmniLight3D:
	_ensure_interior_fx_root()
	var holder := Node3D.new()
	holder.name = node_name + "_Holder"
	holder.position = world_pos
	_interior_fx_root.add_child(holder)

	var lt := OmniLight3D.new()
	lt.name = node_name
	lt.light_color = light_color
	lt.light_energy = energy
	lt.omni_range = range_m
	lt.omni_attenuation = 1.25
	lt.shadow_enabled = false
	holder.add_child(lt)

	_interior_effects.append(holder)
	return lt


func attach_interior_magic_aura(
	world_pos: Vector3,
	node_name: String = "InteriorArcaneAura",
	aura_color: Color = Color("#68AEFF"),
	energy: float = 0.65,
	range_m: float = 6.2
) -> Node3D:
	_ensure_particle_meshes()
	_ensure_interior_fx_root()

	var root := Node3D.new()
	root.name = node_name
	root.position = world_pos
	_interior_fx_root.add_child(root)

	var glow := OmniLight3D.new()
	glow.name = "InteriorArcanePulseLight"
	glow.position = Vector3(0.0, 0.18, 0.0)
	glow.light_color = aura_color
	glow.light_energy = energy
	glow.omni_range = range_m
	glow.omni_attenuation = 1.35
	glow.shadow_enabled = false
	root.add_child(glow)
	_interior_flicker_lights.append({
		"light": glow,
		"base_energy": energy,
		"phase": float(_interior_flicker_lights.size()) * 1.91,
	})

	var motes := CPUParticles3D.new()
	motes.name = "InteriorArcaneMotes"
	motes.position = Vector3(0.0, 0.10, 0.0)
	motes.amount = 22
	motes.lifetime = 1.55
	motes.preprocess = 0.7
	motes.mesh = _splash_mesh
	motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	motes.emission_ring_radius = 0.56
	motes.emission_ring_inner_radius = 0.18
	motes.emission_ring_height = 0.24
	motes.emission_ring_axis = Vector3.UP
	motes.direction = Vector3(0.0, 1.0, 0.0)
	motes.spread = 22.0
	motes.gravity = Vector3(0.0, 0.24, 0.0)
	motes.initial_velocity_min = 0.28
	motes.initial_velocity_max = 0.62
	motes.angular_velocity_min = -65.0
	motes.angular_velocity_max = 65.0
	motes.scale_amount_min = 0.65
	motes.scale_amount_max = 1.25

	var m_grad := Gradient.new()
	m_grad.set_color(0, Color("#CBE4FF", 0.0))
	m_grad.add_point(0.18, Color("#78BEFF", 0.92))
	m_grad.add_point(0.72, Color("#4E94E6", 0.80))
	m_grad.set_color(m_grad.get_point_count() - 1, Color("#4E94E6", 0.0))
	motes.color_ramp = m_grad
	motes.emitting = true
	root.add_child(motes)

	_interior_effects.append(root)
	return root


func register_interior_rotators(rotators: Array) -> void:
	_interior_rotators.clear()
	for r_var in rotators:
		if not (r_var is Dictionary):
			continue
		var rd := r_var as Dictionary
		var node := rd.get("node", null) as Node3D
		if node == null or not is_instance_valid(node):
			continue
		var ax := _parse_axis(rd.get("axis", Vector3.BACK))
		var spd := float(rd.get("speed_deg", 24.0))
		_interior_rotators.append({
			"node": node,
			"axis": ax,
			"speed_deg": spd,
			"base_speed_deg": spd,
			"group_tag": str(rd.get("group_tag", "")),
			"accum_deg": 0.0,
		})


func set_interior_rotator_speed_multiplier(group_tag: String, mult: float) -> void:
	for entry in _interior_rotators:
		var gtag := str(entry.get("group_tag", ""))
		if group_tag.is_empty() or gtag == group_tag:
			entry["speed_deg"] = float(entry.get("base_speed_deg", 0.0)) * mult


func update_player_fill_light(player_world_pos: Vector3) -> void:
	if _player_fill_light != null and is_instance_valid(_player_fill_light):
		_player_fill_light.global_position = player_world_pos + Vector3(0.0, 1.35, 0.35)


func get_interior_rotators() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry in _interior_rotators:
		var n := entry.get("node", null) as Node3D
		if n != null and is_instance_valid(n):
			out.append({
				"node": n,
				"axis": entry.get("axis", Vector3.BACK),
				"speed_deg": float(entry.get("speed_deg", 0.0)),
				"accum_deg": float(entry.get("accum_deg", 0.0)),
				"rotation_degrees": n.rotation_degrees,
			})
	return out


func register_windmill_blades(blades_node: Node3D) -> void:
	if blades_node == null or not is_instance_valid(blades_node):
		return
	if _windmill_blades == null or not is_instance_valid(_windmill_blades):
		_windmill_blades = blades_node
	if not (blades_node in _windmill_blades_list):
		_windmill_blades_list.append(blades_node)
	if not _ash_snow_mode and not _stop_seq_active and not _windmill_stopped:
		_windmill_speed_deg = WINDMILL_BASE_SPEED_DEG
		_windmill_stopped = false


func register_waterwheel(wheel_node: Node3D, axis: Variant = Vector3.RIGHT) -> void:
	if wheel_node == null or not is_instance_valid(wheel_node):
		return
	var ax := _parse_axis(axis)
	for entry in _waterwheels:
		if entry.get("node") == wheel_node:
			entry["axis"] = ax
			return
	_waterwheels.append({"node": wheel_node, "axis": ax})


static func _parse_axis(axis: Variant) -> Vector3:
	if axis is Vector3:
		var v := (axis as Vector3)
		return v.normalized() if v.length_squared() > 0.0001 else Vector3.RIGHT
	if axis is Array and (axis as Array).size() >= 3:
		var arr := axis as Array
		var v := Vector3(float(arr[0]), float(arr[1]), float(arr[2]))
		return v.normalized() if v.length_squared() > 0.0001 else Vector3.RIGHT
	var s := str(axis).strip_edges().to_lower()
	match s:
		"-x", "neg_x":
			return Vector3.LEFT
		"y", "+y", "pos_y":
			return Vector3.UP
		"-y", "neg_y":
			return Vector3.DOWN
		"z", "+z", "pos_z":
			return Vector3.BACK
		"-z", "neg_z":
			return Vector3.FORWARD
		_:
			return Vector3.RIGHT


func set_camera_overview_mode(overview: bool) -> void:
	_overview_mode = overview
	if _interior_mode:
		return
	if sun_light != null:
		sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		sun_light.directional_shadow_max_distance = 320.0 if overview else 115.0
		sun_light.directional_shadow_blend_splits = true
		sun_light.shadow_opacity = 0.56 if _time_of_day == "night" else (0.62 if _time_of_day == "dusk" else 0.64)
		sun_light.shadow_bias = 0.04
		sun_light.shadow_normal_bias = 1.2
	_apply_atmosphere_blend(_ash_blend)


func register_outdoor_mood_light(light: Light3D, day_energy: float, dusk_energy: float, night_energy: float) -> void:
	if light == null or not is_instance_valid(light):
		return
	_outdoor_mood_lights.append({
		"light": light,
		"day_e": day_energy,
		"dusk_e": dusk_energy,
		"night_e": night_energy,
	})
	_apply_single_outdoor_mood_light(_outdoor_mood_lights[-1])


func register_lantern_glow_material(mat: ShaderMaterial) -> void:
	if mat == null:
		return
	if not _lantern_glow_mats.has(mat):
		_lantern_glow_mats.append(mat)
	_apply_shader_time_mood()


func register_water_mood_material(mat: ShaderMaterial) -> void:
	if mat == null:
		return
	if not _water_mood_mats.has(mat):
		_water_mood_mats.append(mat)
	_apply_shader_time_mood()


func get_time_of_day() -> String:
	return _time_of_day


func set_time_of_day(mode: String) -> void:
	var norm := mode.strip_edges().to_lower()
	if norm != "day" and norm != "dusk" and norm != "night":
		norm = "day"
	_time_of_day = norm
	if _interior_mode:
		return
	_apply_atmosphere_blend(_ash_blend)
	_apply_all_outdoor_mood_lights()
	_apply_shader_time_mood()


func _apply_single_outdoor_mood_light(entry: Dictionary) -> void:
	var lt := entry.get("light", null) as Light3D
	if lt == null or not is_instance_valid(lt):
		return
	match _time_of_day:
		"dusk":
			lt.light_energy = float(entry.get("dusk_e", 2.0))
		"night":
			lt.light_energy = float(entry.get("night_e", 3.2))
		_:
			lt.light_energy = float(entry.get("day_e", 1.6))


func _apply_all_outdoor_mood_lights() -> void:
	for i in range(_outdoor_mood_lights.size() - 1, -1, -1):
		var entry := _outdoor_mood_lights[i]
		var lt := entry.get("light", null) as Light3D
		if lt == null or not is_instance_valid(lt):
			_outdoor_mood_lights.remove_at(i)
			continue
		_apply_single_outdoor_mood_light(entry)


func _apply_shader_time_mood() -> void:
	var glow_val := 1.8
	var water_dim := 1.0
	match _time_of_day:
		"dusk":
			glow_val = 3.2
			water_dim = 0.65
		"night":
			glow_val = 5.2
			water_dim = 0.34
	for mat in _lantern_glow_mats:
		if mat != null:
			mat.set_shader_parameter("lantern_glow", glow_val)
	for wmat in _water_mood_mats:
		if wmat != null:
			wmat.set_shader_parameter("time_mood_dim", water_dim)


func set_interior_mode(active: bool, cfg: Dictionary = {}) -> void:
	_interior_mode = active
	if active:
		var env_cfg := cfg.get("env_cfg", {}) as Dictionary
		var use_warm_mist := bool(cfg.get("use_warm_mist_backdrop", env_cfg.get("use_warm_mist_backdrop", true)))
		var use_sky_windows := false if use_warm_mist else bool(cfg.get("use_sky_windows", env_cfg.get("use_sky_windows", false)))
		if env != null:
			env.tonemap_exposure = 0.98
			env.tonemap_white = 1.35
			env.adjustment_enabled = true
			env.adjustment_contrast = 1.01
			env.adjustment_saturation = 1.04
			env.adjustment_brightness = 1.01
			env.ssao_intensity = 1.35
			env.ssao_power = 1.35
			if use_sky_windows:
				if sky_mat != null:
					sky_mat.sky_top_color = SUNNY_SKY_TOP
					sky_mat.sky_horizon_color = SUNNY_SKY_HORIZON
					sky_mat.ground_bottom_color = SUNNY_GROUND_BOTTOM
					sky_mat.ground_horizon_color = SUNNY_GROUND_HORIZON
				env.background_mode = Environment.BG_SKY
				env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
				env.ambient_light_sky_contribution = 0.60
				var amb_sky: Variant = cfg.get("ambient_color", env_cfg.get("ambient_color", SUNNY_AMBIENT_COLOR))
				env.ambient_light_color = amb_sky as Color if amb_sky is Color else SUNNY_AMBIENT_COLOR
				env.ambient_light_energy = clampf(float(cfg.get("ambient_energy", env_cfg.get("ambient_energy", 0.42))), 0.22, 0.85)
				env.fog_enabled = false
			else:
				env.background_mode = Environment.BG_COLOR
				var bg_var: Variant = cfg.get("bg_color", env_cfg.get("bg_color", INTERIOR_BG_COLOR))
				var bg_col: Color = bg_var as Color if bg_var is Color else INTERIOR_BG_COLOR
				env.background_color = bg_col
				env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
				var amb_var: Variant = cfg.get("ambient_color", env_cfg.get("ambient_color", INTERIOR_AMBIENT_COLOR))
				env.ambient_light_color = amb_var as Color if amb_var is Color else INTERIOR_AMBIENT_COLOR
				env.ambient_light_energy = float(cfg.get("ambient_energy", env_cfg.get("ambient_energy", INTERIOR_AMBIENT_ENERGY)))
				if use_warm_mist:
					env.fog_enabled = true
					env.fog_mode = Environment.FOG_MODE_DEPTH
					env.fog_light_color = bg_col
					env.fog_light_energy = 0.72
					env.fog_sun_scatter = 0.0
					env.fog_density = 0.26
					env.fog_depth_curve = 1.1
					env.fog_depth_begin = 28.0
					env.fog_depth_end = 58.0
					env.fog_sky_affect = 0.0
				else:
					env.fog_enabled = false
		if _player_fill_light != null:
			_player_fill_light.light_energy = 0.20
			_player_fill_light.omni_range = 2.8
			_player_fill_light.omni_attenuation = 1.65
		if sun_light != null:
			sun_light.rotation_degrees = Vector3(-46.0, 24.0, 0.0) if use_sky_windows else Vector3(-48.0, 22.0, 0.0)
			var default_sun := SUNNY_SUN_COLOR if use_sky_windows else INTERIOR_SUN_COLOR
			var default_energy := 0.52 if use_sky_windows else INTERIOR_SUN_ENERGY
			var key_var: Variant = cfg.get("key_color", env_cfg.get("key_color", default_sun))
			sun_light.light_color = key_var as Color if key_var is Color else default_sun
			sun_light.light_energy = float(cfg.get("key_energy", env_cfg.get("key_energy", default_energy)))
			sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
			sun_light.directional_shadow_max_distance = 48.0
			sun_light.shadow_opacity = 0.56
		if fill_light != null:
			fill_light.light_color = SUNNY_FILL_COLOR if use_sky_windows else INTERIOR_FILL_COLOR
			fill_light.light_energy = 0.16 if use_sky_windows else INTERIOR_FILL_ENERGY
		if _particles_root != null:
			_particles_root.visible = false
		if _pollen_particles != null:
			_pollen_particles.emitting = false
			_pollen_particles.visible = false
		if _ash_snow_particles != null:
			_ash_snow_particles.emitting = false
			_ash_snow_particles.visible = false
		if _interior_fx_root != null:
			_interior_fx_root.visible = true
	else:
		clear_interior_effects()
		if _interior_fx_root != null:
			_interior_fx_root.visible = false
		if env != null:
			env.background_mode = Environment.BG_SKY
			env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
			env.ambient_light_energy = 1.0
			env.fog_enabled = true
			env.fog_mode = Environment.FOG_MODE_DEPTH
			env.fog_sun_scatter = 0.22
			env.fog_depth_curve = 1.2
			env.fog_sky_affect = 0.14
			env.ssao_intensity = 2.15
			env.ssao_power = 1.65
		if sun_light != null:
			sun_light.rotation_degrees = Vector3(-34.0, 34.0, 0.0)
			sun_light.shadow_opacity = 0.64
		_ash_blend = 1.0 if _ash_snow_mode else 0.0
		_ash_target_blend = _ash_blend
		_stop_seq_active = false
		_windmill_stopped = _ash_snow_mode
		_windmill_speed_deg = 0.0 if _ash_snow_mode else WINDMILL_BASE_SPEED_DEG
		_waterwheel_speed_deg = 0.0 if _ash_snow_mode else WATERWHEEL_BASE_SPEED_DEG
		set_camera_overview_mode(_overview_mode)
		_apply_all_outdoor_mood_lights()
		_apply_shader_time_mood()
		if _particles_root != null:
			_particles_root.visible = true
		_apply_particle_weather_state(_ash_snow_mode)
		_sync_audio_weather_state(_ash_snow_mode, false)


func is_interior_mode() -> bool:
	return _interior_mode


func set_dof_enabled(enabled: bool, cam: Camera3D = null) -> void:
	_dof_enabled = enabled
	if cam != null:
		cam.attributes = camera_attrs if enabled else null


## Dynamically locks Tilt-Shift DoF focus plane & scales particle emission box to cover follow or 112m overview.
func update_dof_focus(cam: Camera3D, target_world_pos: Vector3) -> void:
	if cam == null or camera_attrs == null:
		return
	if not _dof_enabled:
		if cam.attributes == camera_attrs:
			cam.attributes = null
		return
	if cam.attributes != camera_attrs:
		cam.attributes = camera_attrs

	var dist := clampf(cam.global_position.distance_to(target_world_pos), 4.0, 320.0)
	_last_dof_distance = dist

	if _interior_mode:
		camera_attrs.dof_blur_far_enabled = true
		camera_attrs.dof_blur_far_distance = dist + 28.0
		camera_attrs.dof_blur_far_transition = 16.0
		camera_attrs.dof_blur_near_enabled = true
		camera_attrs.dof_blur_near_distance = maxf(1.2, dist - 4.2)
		camera_attrs.dof_blur_near_transition = 3.2
		camera_attrs.dof_blur_amount = 0.035
	elif _overview_mode:
		camera_attrs.dof_blur_far_enabled = true
		camera_attrs.dof_blur_far_distance = dist + 140.0
		camera_attrs.dof_blur_far_transition = 55.0
		camera_attrs.dof_blur_near_enabled = true
		camera_attrs.dof_blur_near_distance = maxf(2.0, dist - 85.0)
		camera_attrs.dof_blur_near_transition = 24.0
		camera_attrs.dof_blur_amount = 0.025
		# Cover full Cider Lake, South Flower Shore (z<=+130) & North Farmsteads across 235m aerial overview
		if _ash_snow_particles != null:
			_ash_snow_particles.global_position = Vector3(0.0, 14.0, -4.0)
			_ash_snow_particles.emission_box_extents = Vector3(170.0, 12.0, 160.0)
			_ash_snow_particles.scale_amount_min = 1.65
			_ash_snow_particles.scale_amount_max = 2.65
		if _pollen_particles != null:
			_pollen_particles.global_position = Vector3(0.0, 10.0, -4.0)
			_pollen_particles.emission_box_extents = Vector3(170.0, 9.0, 160.0)
			_pollen_particles.scale_amount_min = 1.50
			_pollen_particles.scale_amount_max = 2.20
	else:
		var cam_forward := -cam.global_transform.basis.z
		var pitch_deg := rad_to_deg(asin(clampf(cam_forward.y, -1.0, 1.0)))
		var close_t := clampf((13.5 - dist) / 7.5, 0.0, 1.0)
		var upward_t := clampf((pitch_deg + 10.0) / 16.0, 0.0, 1.0)
		var soft_t := clampf(maxf(close_t, upward_t), 0.0, 1.0)
		camera_attrs.dof_blur_far_enabled = true
		camera_attrs.dof_blur_far_distance = lerpf(dist + 22.0, dist + 95.0, soft_t)
		camera_attrs.dof_blur_far_transition = lerpf(12.0, 38.0, soft_t)
		camera_attrs.dof_blur_near_enabled = true
		camera_attrs.dof_blur_near_distance = maxf(0.8, lerpf(dist - 7.0, maxf(0.8, dist - 3.6), soft_t))
		camera_attrs.dof_blur_near_transition = lerpf(4.6, 2.6, soft_t)
		camera_attrs.dof_blur_amount = lerpf(0.045, 0.020, soft_t)
		if _ash_snow_particles != null:
			_ash_snow_particles.global_position = Vector3(target_world_pos.x, 6.2, target_world_pos.z)
			_ash_snow_particles.emission_box_extents = Vector3(24.0, 4.2, 22.0)
			_ash_snow_particles.scale_amount_min = 0.72
			_ash_snow_particles.scale_amount_max = 1.42
		if _pollen_particles != null:
			_pollen_particles.global_position = Vector3(target_world_pos.x, 4.5, target_world_pos.z)
			_pollen_particles.emission_box_extents = Vector3(22.0, 3.6, 20.0)
			_pollen_particles.scale_amount_min = 0.75
			_pollen_particles.scale_amount_max = 1.35


func get_dof_focus_distance() -> float:
	return _last_dof_distance


func set_ash_snow_mode(enabled: bool) -> void:
	_ash_snow_mode = enabled
	_ash_target_blend = 1.0 if enabled else 0.0
	_ash_blend_speed = 1.4
	_apply_particle_weather_state(enabled)
	_sync_audio_weather_state(enabled, false)

	if enabled:
		_stop_seq_active = false
		_windmill_stopped = true
		_windmill_speed_deg = 0.0
		_waterwheel_speed_deg = 0.0
	else:
		_stop_seq_active = false
		_windmill_stopped = false
		_windmill_speed_deg = WINDMILL_BASE_SPEED_DEG


func play_windmill_stop_and_ash_snow(blades_node: Node3D = null, duration_sec: float = 3.2) -> void:
	if blades_node != null:
		register_windmill_blades(blades_node)
	var dur := maxf(1.2, duration_sec)
	_ash_snow_mode = true
	_ash_target_blend = 1.0
	_ash_blend_speed = 1.0 / maxf(0.4, dur * 0.85)

	_stop_seq_active = true
	_stop_seq_elapsed = 0.0
	_stop_seq_duration = dur
	_windmill_stopped = false
	_windmill_speed_deg = WINDMILL_BASE_SPEED_DEG

	_apply_particle_weather_state(true)
	_sync_audio_weather_state(true, true)


func is_ash_snow_mode() -> bool:
	return _ash_snow_mode


func get_windmill_angular_speed_deg() -> float:
	return _windmill_speed_deg


func get_waterwheel_angular_speed_deg() -> float:
	return _waterwheel_speed_deg


func is_windmill_stopped() -> bool:
	return _windmill_stopped


func _apply_particle_weather_state(ash_enabled: bool) -> void:
	if _interior_mode:
		if _pollen_particles != null:
			_pollen_particles.emitting = false
			_pollen_particles.visible = false
		if _ash_snow_particles != null:
			_ash_snow_particles.emitting = false
			_ash_snow_particles.visible = false
		return
	if _pollen_particles != null:
		_pollen_particles.emitting = not ash_enabled
		_pollen_particles.visible = not ash_enabled
	if _ash_snow_particles != null:
		_ash_snow_particles.visible = ash_enabled
		if ash_enabled and not _ash_snow_particles.emitting:
			_ash_snow_particles.restart()
			_ash_snow_particles.emitting = true
		elif not ash_enabled:
			_ash_snow_particles.emitting = false


func _sync_audio_weather_state(ash_enabled: bool, play_stop_sfx: bool) -> void:
	if _interior_mode:
		return
	var am := get_node_or_null("/root/AudioManager")
	if am == null:
		return
	if ash_enabled:
		if am.has_method("set_ambient_mode"):
			am.call("set_ambient_mode", "none", 1.6)
		if play_stop_sfx and am.has_method("play_sfx"):
			am.call("play_sfx", "block_clink", 0.02, -5.0)
	else:
		if am.has_method("set_ambient_mode"):
			am.call("set_ambient_mode", "town", 1.0)


func _process(delta: float) -> void:
	_pulse_clock += delta
	_update_weather_blend(delta)
	_update_windmill_motion(delta)
	_update_waterwheel_motion(delta)
	_update_interior_rotators(delta)
	_update_forge_lights()


func _update_weather_blend(delta: float) -> void:
	if not is_equal_approx(_ash_blend, _ash_target_blend):
		_ash_blend = move_toward(_ash_blend, _ash_target_blend, _ash_blend_speed * delta)
		_apply_atmosphere_blend(_ash_blend)


func _apply_atmosphere_blend(t: float) -> void:
	if _interior_mode:
		return
	var w := clampf(t, 0.0, 1.0)
	var base_sun_col := SUNNY_SUN_COLOR
	var base_sun_e := SUNNY_SUN_ENERGY
	var base_sun_rot := Vector3(-34.0, 34.0, 0.0)
	var base_shadow_op := 0.64
	var base_fill_col := SUNNY_FILL_COLOR
	var base_fill_e := SUNNY_FILL_ENERGY
	var base_sky_top := SUNNY_SKY_TOP
	var base_sky_hor := SUNNY_SKY_HORIZON
	var base_gnd_bot := SUNNY_GROUND_BOTTOM
	var base_gnd_hor := SUNNY_GROUND_HORIZON
	var base_amb_contrib := SUNNY_AMBIENT_CONTRIB
	var base_amb_col := SUNNY_AMBIENT_COLOR
	var base_fog_col := SUNNY_FOG_COLOR
	var base_fog_e := SUNNY_FOG_ENERGY
	var base_fog_dens := SUNNY_FOG_DENSITY
	var base_exposure := 0.78
	var base_contrast := 1.09
	var base_sat := 1.04
	var base_bright := 0.96
	var player_fill_e := 0.14

	if _time_of_day == "dusk":
		base_sun_col = DUSK_SUN_COLOR
		base_sun_e = DUSK_SUN_ENERGY
		base_sun_rot = Vector3(-16.0, 62.0, 0.0)
		base_shadow_op = 0.62
		base_fill_col = DUSK_FILL_COLOR
		base_fill_e = DUSK_FILL_ENERGY
		base_sky_top = DUSK_SKY_TOP
		base_sky_hor = DUSK_SKY_HORIZON
		base_gnd_bot = DUSK_GROUND_BOTTOM
		base_gnd_hor = DUSK_GROUND_HORIZON
		base_amb_contrib = DUSK_AMBIENT_CONTRIB
		base_amb_col = DUSK_AMBIENT_COLOR
		base_fog_col = DUSK_FOG_COLOR
		base_fog_e = DUSK_FOG_ENERGY
		base_fog_dens = DUSK_FOG_DENSITY
		base_exposure = 0.76
		base_contrast = 1.12
		base_sat = 1.08
		base_bright = 0.95
		player_fill_e = 0.18
	elif _time_of_day == "night":
		base_sun_col = NIGHT_SUN_COLOR
		base_sun_e = NIGHT_SUN_ENERGY
		base_sun_rot = Vector3(-40.0, -35.0, 0.0)
		base_shadow_op = 0.56
		base_fill_col = NIGHT_FILL_COLOR
		base_fill_e = NIGHT_FILL_ENERGY
		base_sky_top = NIGHT_SKY_TOP
		base_sky_hor = NIGHT_SKY_HORIZON
		base_gnd_bot = NIGHT_GROUND_BOTTOM
		base_gnd_hor = NIGHT_GROUND_HORIZON
		base_amb_contrib = NIGHT_AMBIENT_CONTRIB
		base_amb_col = NIGHT_AMBIENT_COLOR
		base_fog_col = NIGHT_FOG_COLOR
		base_fog_e = NIGHT_FOG_ENERGY
		base_fog_dens = NIGHT_FOG_DENSITY
		base_exposure = 0.86
		base_contrast = 1.10
		base_sat = 1.05
		base_bright = 0.96
		player_fill_e = 0.24

	if sun_light != null:
		sun_light.rotation_degrees = base_sun_rot.lerp(Vector3(-34.0, 34.0, 0.0), w)
		sun_light.light_color = base_sun_col.lerp(ASH_SUN_COLOR, w)
		sun_light.light_energy = lerpf(base_sun_e, ASH_SUN_ENERGY, w)
		sun_light.shadow_opacity = lerpf(base_shadow_op, 0.62, w)
	if fill_light != null:
		fill_light.light_color = base_fill_col.lerp(ASH_FILL_COLOR, w)
		fill_light.light_energy = lerpf(base_fill_e, ASH_FILL_ENERGY, w)
	if _player_fill_light != null:
		_player_fill_light.light_energy = lerpf(player_fill_e, 0.18, w)
		_player_fill_light.omni_range = 2.4
		_player_fill_light.omni_attenuation = 1.8
	if sky_mat != null:
		sky_mat.sky_top_color = base_sky_top.lerp(ASH_SKY_TOP, w)
		sky_mat.sky_horizon_color = base_sky_hor.lerp(ASH_SKY_HORIZON, w)
		sky_mat.ground_bottom_color = base_gnd_bot.lerp(ASH_GROUND_BOTTOM, w)
		sky_mat.ground_horizon_color = base_gnd_hor.lerp(ASH_GROUND_HORIZON, w)
	if env != null:
		env.tonemap_exposure = lerpf(base_exposure, 0.84, w)
		env.tonemap_white = 1.35
		env.adjustment_enabled = true
		env.adjustment_contrast = lerpf(base_contrast, 1.08, w)
		env.adjustment_saturation = lerpf(base_sat, 0.92, w)
		env.adjustment_brightness = lerpf(base_bright, 0.96, w)
		env.ambient_light_sky_contribution = lerpf(base_amb_contrib, ASH_AMBIENT_CONTRIB, w)
		env.ambient_light_color = base_amb_col.lerp(ASH_AMBIENT_COLOR, w)
		env.fog_light_color = base_fog_col.lerp(ASH_FOG_COLOR, w)
		env.fog_light_energy = lerpf(base_fog_e, ASH_FOG_ENERGY, w)
		env.fog_density = lerpf(base_fog_dens, ASH_FOG_DENSITY, w)
		var sunny_begin := 215.0 if _overview_mode else SUNNY_FOG_BEGIN
		var sunny_end := 430.0 if _overview_mode else SUNNY_FOG_END
		var ash_begin := 160.0 if _overview_mode else ASH_FOG_BEGIN
		var ash_end := 340.0 if _overview_mode else ASH_FOG_END
		env.fog_depth_begin = lerpf(sunny_begin, ash_begin, w)
		env.fog_depth_end = lerpf(sunny_end, ash_end, w)


func _update_windmill_motion(delta: float) -> void:
	if _stop_seq_active:
		_stop_seq_elapsed += delta
		var u := clampf(_stop_seq_elapsed / maxf(0.1, _stop_seq_duration), 0.0, 1.0)
		if u < 0.72:
			var decel_t := u / 0.72
			var ease_val := pow(1.0 - decel_t, 2.2)
			_windmill_speed_deg = WINDMILL_BASE_SPEED_DEG * ease_val
		elif u < 0.88:
			var r_t := (u - 0.72) / 0.16
			_windmill_speed_deg = -sin(r_t * PI) * 6.2
		elif u < 1.0:
			var s_t := (u - 0.88) / 0.12
			_windmill_speed_deg = sin(s_t * PI) * 2.0
		else:
			_windmill_speed_deg = 0.0
			_stop_seq_active = false
			_windmill_stopped = true
	elif _windmill_stopped:
		_windmill_speed_deg = 0.0
	else:
		_windmill_speed_deg = WINDMILL_BASE_SPEED_DEG

	if not is_zero_approx(_windmill_speed_deg):
		var rot_rad := deg_to_rad(-_windmill_speed_deg) * delta
		for i in range(_windmill_blades_list.size() - 1, -1, -1):
			var b := _windmill_blades_list[i]
			if b != null and is_instance_valid(b):
				b.rotate_z(rot_rad)
			else:
				_windmill_blades_list.remove_at(i)


func _update_waterwheel_motion(delta: float) -> void:
	var target_spd := 0.0 if _ash_snow_mode else WATERWHEEL_BASE_SPEED_DEG
	var accel_rate := 18.0 if _ash_snow_mode else 24.0
	_waterwheel_speed_deg = move_toward(_waterwheel_speed_deg, target_spd, accel_rate * delta)

	if not is_zero_approx(_waterwheel_speed_deg):
		var angle := deg_to_rad(_waterwheel_speed_deg) * delta
		for i in range(_waterwheels.size() - 1, -1, -1):
			var entry: Dictionary = _waterwheels[i]
			var w := entry.get("node") as Node3D
			if w != null and is_instance_valid(w):
				var ax: Vector3 = entry.get("axis", Vector3.RIGHT)
				w.rotate_object_local(ax, angle)
			else:
				_waterwheels.remove_at(i)


func _update_interior_rotators(delta: float) -> void:
	for i in range(_interior_rotators.size() - 1, -1, -1):
		var entry: Dictionary = _interior_rotators[i]
		var n := entry.get("node", null) as Node3D
		if n != null and is_instance_valid(n):
			var spd := float(entry.get("speed_deg", 0.0))
			if not is_zero_approx(spd):
				var ax: Vector3 = entry.get("axis", Vector3.BACK)
				n.rotate_object_local(ax.normalized(), deg_to_rad(spd) * delta)
				entry["accum_deg"] = float(entry.get("accum_deg", 0.0)) + spd * delta
		else:
			_interior_rotators.remove_at(i)


func _update_forge_lights() -> void:
	for i in range(_forge_lights.size() - 1, -1, -1):
		var entry: Dictionary = _forge_lights[i]
		var lt := entry.get("light") as OmniLight3D
		if lt == null or not is_instance_valid(lt):
			_forge_lights.remove_at(i)
			continue
		var base_e := float(entry.get("base_energy", 1.75))
		var ph := float(entry.get("phase", 0.0))
		var flicker := 0.28 * sin(_pulse_clock * 9.3 + ph) + 0.16 * sin(_pulse_clock * 17.7 + ph * 1.9)
		lt.light_energy = maxf(0.4, base_e + flicker)

	for i in range(_interior_flicker_lights.size() - 1, -1, -1):
		var entry: Dictionary = _interior_flicker_lights[i]
		var lt := entry.get("light") as OmniLight3D
		if lt == null or not is_instance_valid(lt):
			_interior_flicker_lights.remove_at(i)
			continue
		var base_e := float(entry.get("base_energy", 1.85))
		var ph := float(entry.get("phase", 0.0))
		var flicker := 0.24 * sin(_pulse_clock * 8.7 + ph) + 0.14 * sin(_pulse_clock * 16.3 + ph * 1.7)
		lt.light_energy = maxf(0.45, base_e + flicker)
