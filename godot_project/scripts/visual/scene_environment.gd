extends RefCounted
class_name SceneEnvironmentHelper


## Applies unified DirectionalLight3D and WorldEnvironment per Style Guide v2.0:
## Enables SSAO, Glow, ACES Tone Mapping, and Depth Fog (plus Battle DoF helper).
static func configure_lighting_and_sky(root: Node3D, is_battle: bool = false) -> void:
	var vp := root.get_viewport()
	if vp != null:
		vp.msaa_3d = Viewport.MSAA_4X
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
		vp.use_taa = false

	var sun := root.get_node_or_null("SunLight") as DirectionalLight3D
	if sun == null:
		sun = DirectionalLight3D.new()
		sun.name = "SunLight"
		root.add_child(sun)

	sun.rotation_degrees = Vector3(-46.0, 32.0, 0.0)
	sun.light_color = Color("#FFF4DE")
	sun.light_energy = 1.08
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 75.0
	sun.shadow_bias = 0.025
	sun.shadow_normal_bias = 1.0
	sun.shadow_blur = 1.5

	var world_env := root.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if world_env == null:
		world_env = WorldEnvironment.new()
		world_env.name = "WorldEnvironment"
		root.add_child(world_env)

	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#74BCE6")
	sky_mat.sky_horizon_color = Color("#E7F3F8")
	sky_mat.sky_curve = 0.14
	sky_mat.ground_bottom_color = Color("#6AA54C")
	sky_mat.ground_horizon_color = Color("#D6EAD8")
	sky_mat.ground_curve = 0.12
	sky.sky_material = sky_mat

	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.45
	env.ambient_light_color = Color("#7EC4E8")

	# ACES Tone Mapping (Round 2 visual upgrade)
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.00
	env.tonemap_white = 1.25

	# SSAO enabled for grounded buildings, benches, trees, and characters
	env.ssao_enabled = true
	env.ssao_radius = 1.15
	env.ssao_intensity = 1.35
	env.ssao_power = 1.45
	env.ssao_detail = 0.45
	env.ssao_horizon = 0.08
	env.ssao_sharpness = 0.96

	# Subtle Glow for sunlit highlights, fountain, lanterns, and battle VFX (threshold > 1.10 prevents white wall bloom)
	env.glow_enabled = true
	env.glow_intensity = 0.26
	env.glow_bloom = 0.05
	env.glow_hdr_threshold = 1.12
	env.glow_hdr_scale = 1.5

	# Distant Depth Fog for soft storybook atmospheric depth (keeps town buildings & North Gate crisp)
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color("#D6EEF9")
	env.fog_light_energy = 1.0
	env.fog_sun_scatter = 0.20
	env.fog_density = 0.44 if is_battle else 0.40
	env.fog_depth_curve = 1.2
	env.fog_depth_begin = 32.0 if is_battle else 68.0
	env.fog_depth_end = 115.0 if is_battle else 185.0
	env.fog_sky_affect = 0.12

	env.sdfgi_enabled = false
	env.ssr_enabled = false
	env.volumetric_fog_enabled = false

	world_env.environment = env


## Configures subtle far-distance Depth of Field on the battle camera so combatants pop against rolling grassland hills.
static func apply_battle_camera_attributes(cam: Camera3D) -> void:
	if cam == null:
		return
	var attrs := CameraAttributesPractical.new()
	attrs.dof_blur_far_enabled = true
	attrs.dof_blur_far_distance = 19.0
	attrs.dof_blur_far_transition = 14.0
	attrs.dof_blur_amount = 0.065
	attrs.dof_blur_near_enabled = false
	cam.attributes = attrs


## Generates a crisp stylized sandstone block texture matching town walls and trims.
static func create_sandstone_brick_texture() -> ImageTexture:
	var w := 256
	var h := 256
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var base := Color("#DECBB1")
	var alt1 := Color("#D4BFA2")
	var alt2 := Color("#E5D5BE")
	var mortar := Color("#9E8D78")

	var rows := 8
	var cols := 4
	var rh := h / rows
	var cw := w / cols

	img.fill(base)
	for r in range(rows):
		var offset := (cw / 2) if (r % 2 == 1) else 0
		for y in range(r * rh, (r + 1) * rh):
			for x in range(w):
				var lx := (x + offset) % w
				var cx := lx / cw
				var in_cx := lx % cw
				var in_cy := y % rh
				if in_cy < 2 or in_cx < 2:
					img.set_pixel(x, y, mortar)
				else:
					var pick := (r * 7 + cx * 13) % 3
					img.set_pixel(x, y, base if pick == 0 else (alt1 if pick == 1 else alt2))
	return ImageTexture.create_from_image(img)
