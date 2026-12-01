extends RefCounted
class_name BattleVisualUpgrader

const CLOUD_SKY_SHADER_PATH := "res://shaders/ff9_cloud_sky.gdshader"
const PANORAMA_BG_PATH := "res://assets/backgrounds/battle/grassland_panorama_bg.png"
const OPTION_A_GRASS_SHADER_PATH := "res://shaders/battle_grass_option_a.gdshader"
const OPTION_B_TERRAIN_SHADER_PATH := "res://shaders/battle_terrain_painted.gdshader"
const FF9_GRASS_TILE_PATH := "res://assets/textures/battle_r7/ff9_grass_tile.png"
const FF9_FLOWER_TILE_PATH := "res://assets/textures/battle_r7/ff9_flower_tile.png"
const FF9_DIRT_TILE_PATH := "res://assets/textures/battle_r7/ff9_dirt_tile.png"
const DEFAULT_BATTLE_GRASS_MODE := "option_b"

const BUSH_PATHS := [
	"res://assets/kaykit_library/forest_nature/Bush_1_A_Color1.glb",
	"res://assets/kaykit_library/forest_nature/Bush_2_A_Color1.glb",
	"res://assets/kaykit_library/forest_nature/Bush_4_A_Color1.glb",
]

static var _battle_textures: Dictionary = {}
static var _ff9_painted_textures: Dictionary = {}
static var _cached_battle_splat: ImageTexture = null
static var _outline_shader: Shader = null
static var _moss_rock_shader: Shader = null
static var _panorama_shader: Shader = null
static var _flower_shader: Shader = null
static var _shrub_shader: Shader = null
static var _option_a_grass_shader: Shader = null
static var _option_b_terrain_shader: Shader = null
static var _runtime_grass_mode_override: String = ""


static func get_battle_grass_mode() -> String:
	if not _runtime_grass_mode_override.is_empty():
		return _runtime_grass_mode_override
	var args := PackedStringArray()
	args.append_array(OS.get_cmdline_args())
	args.append_array(OS.get_cmdline_user_args())
	for a in args:
		if a.begins_with("--battle-grass="):
			var v := a.substr("--battle-grass=".length()).strip_edges().to_lower()
			if v in ["option_a", "option_b", "legacy"]:
				return v
	return DEFAULT_BATTLE_GRASS_MODE


## Main Phase-1 & Phase-2 visual upgrade entry point called right after BattleScene construction.
static func apply_battle_visual_upgrade(battle: BattleController) -> void:
	if battle == null or not is_instance_valid(battle):
		return
	var existing := battle.get_node_or_null("BattleVisualUpgrades")
	if existing != null:
		existing.queue_free()

	var root := Node3D.new()
	root.name = "BattleVisualUpgrades"
	battle.add_child(root)

	var grass_mode := get_battle_grass_mode()
	_enforce_aa_and_camera_attributes(battle)
	_upgrade_sky_lighting_and_volumetric_fog(battle, grass_mode != "legacy")
	_remove_blocky_trees_and_restyle_scenery(battle, grass_mode != "legacy")
	_mount_distant_panorama_dome(battle, root)
	_upgrade_terrain_and_grass_palette(battle, root, grass_mode)
	_spawn_foreground_boulders_shrubs_and_pebbles(battle, root, grass_mode != "legacy")
	_spawn_wildflower_clusters_multimesh(battle, root, grass_mode)
	_spawn_sunlit_pollen_motes(root)
	_unify_combatant_shadow_tint(battle)
	_maybe_run_capture_modes(battle)


static func _maybe_run_capture_modes(battle: BattleController) -> void:
	var args := PackedStringArray()
	args.append_array(OS.get_cmdline_args())
	args.append_array(OS.get_cmdline_user_args())
	var do_battle := "--capture-r4-p2-battle" in args
	var do_lineup := "--capture-r4-p2-lineup" in args
	if "--capture-r7-before" in args:
		_run_r7_before_capture_and_profile(battle)
		return
	if "--capture-r7-preview" in args:
		_run_r7_preview_suite(battle)
		return
	if not do_battle and not do_lineup:
		return

	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
		DisplayServer.window_set_position(Vector2i(0, 0))
		DisplayServer.window_set_size(Vector2i(1920, 1080))
	battle.get_viewport().size = Vector2i(1920, 1080)

	var deliv_dir := ProjectSettings.globalize_path("res://../deliverables/round4_part2")
	var scratch_dir := ProjectSettings.globalize_path("res://../scratch/battle_p2_final")
	DirAccess.make_dir_recursive_absolute(deliv_dir)
	DirAccess.make_dir_recursive_absolute(scratch_dir)

	if do_battle:
		battle.get_tree().create_timer(0.80).timeout.connect(func():
			await RenderingServer.frame_post_draw
			var img := battle.get_viewport().get_texture().get_image()
			if img != null:
				var out_p := deliv_dir.path_join("r4_p2_battle_ingame.png")
				img.save_png(out_p)
				print("[R4-P2-CAPTURE] Saved ", out_p, " (", img.get_width(), "x", img.get_height(), ")")

			# Also capture live 4-monster + 3-ally showcase with silver-grey v3_wolf_ai.glb
			var wolf_res: Dictionary = battle.spawn_candidate_v3_monster("wolf", Vector3(-1.88, 0.0, 0.35), -90.0)
			if not wolf_res.is_empty():
				battle.get_tree().create_timer(0.45).timeout.connect(func():
					await RenderingServer.frame_post_draw
					var wimg := battle.get_viewport().get_texture().get_image()
					if wimg != null:
						var wp := scratch_dir.path_join("battle_with_wolf.png")
						wimg.save_png(wp)
						print("[R4-P2-CAPTURE] Saved ", wp)
					battle.get_tree().quit(0)
				)
			else:
				battle.get_tree().quit(0)
		)
	elif do_lineup:
		_setup_and_capture_9_lineup(battle, scratch_dir)


static func _setup_and_capture_9_lineup(battle: BattleController, scratch_dir: String) -> void:
	# Trim foreground grass lightly along the lineup display strip so all 9 characters' feet stay visible
	var grass_mgr := battle.get_node_or_null("BattleGrassSea") as GrassFieldManager
	if grass_mgr != null:
		for mmi in grass_mgr._chunks:
			if not is_instance_valid(mmi) or mmi.multimesh == null:
				continue
			var mm := mmi.multimesh
			for idx in range(mm.instance_count):
				var xf := mm.get_instance_transform(idx)
				if absf(xf.origin.z + 1.15) < 1.15 and absf(xf.origin.x) < 6.4:
					xf.basis = xf.basis.scaled(Vector3(0.75, 0.42, 0.75))
					mm.set_instance_transform(idx, xf)

	# Frame all 9 models cleanly across the sunlit meadow
	var cam := battle.battle_cam
	if cam != null:
		cam.fov = 42.0
		cam.global_position = Vector3(0.0, 2.08, 10.25)
		cam.look_at(Vector3(0.0, 0.90, -1.1), Vector3.UP)
		if cam.attributes is CameraAttributesPractical:
			(cam.attributes as CameraAttributesPractical).dof_blur_far_distance = 28.0

	var lineup_root := Node3D.new()
	lineup_root.name = "All9LineupRoot"
	battle.add_child(lineup_root)

	var lineup_specs := [
		{"id": "aren", "cn": "艾伦", "en": "Aren", "path": "res://assets/chars_v3/v3_aren_ai.glb", "x": -5.55, "z": -0.95, "yaw": 12.0, "hum": true, "th": 1.74},
		{"id": "lina", "cn": "莉娜", "en": "Lina", "path": "res://assets/chars_v3/v3_lina_ai.glb", "x": -4.20, "z": -1.15, "yaw": 9.0, "hum": true, "th": 1.69},
		{"id": "baron", "cn": "巴隆", "en": "Baron", "path": "res://assets/chars_v3/v3_baron_ai.glb", "x": -2.80, "z": -1.25, "yaw": 6.0, "hum": true, "th": 1.81},
		{"id": "morris", "cn": "莫里斯", "en": "Morris", "path": "res://assets/chars_v3/v3_morris_ai.glb", "x": -1.42, "z": -1.30, "yaw": 3.0, "hum": true, "th": 1.72},
		{"id": "mia", "cn": "米娅", "en": "Mia", "path": "res://assets/chars_v3/v3_mia_ai.glb", "x": -0.10, "z": -1.30, "yaw": 0.0, "hum": true, "th": 1.67},
		{"id": "slime", "cn": "史莱姆", "en": "Slime", "path": "res://assets/monsters_v3/v3_slime_ai.glb", "x": 1.18, "z": -1.15, "yaw": -6.0, "hum": false, "th": 0.90},
		{"id": "wolf", "cn": "荒原狼", "en": "Wolf", "path": "res://assets/monsters_v3/v3_wolf_ai.glb", "x": 2.58, "z": -1.05, "yaw": -38.0, "hum": false, "th": 1.02},
		{"id": "skeleton_warrior", "cn": "骷髅战士", "en": "Skeleton Warrior", "path": "res://assets/monsters_v3/v3_skeleton_warrior_ai.glb", "x": 4.12, "z": -1.10, "yaw": -10.0, "hum": true, "th": 1.76},
		{"id": "skeleton_mage", "cn": "骷髅法师", "en": "Skeleton Mage", "path": "res://assets/monsters_v3/v3_skeleton_mage_ai.glb", "x": 5.52, "z": -0.90, "yaw": -14.0, "hum": true, "th": 1.79},
	]

	var label_meta: Array[Dictionary] = []
	for spec in lineup_specs:
		var mpath: String = spec["path"]
		if not ResourceLoader.exists(mpath):
			push_warning("[R4-P2-LINEUP] Missing model: " + mpath)
			continue
		var packed := ResourceLoader.load(mpath) as PackedScene
		if packed == null:
			continue
		var unit := Node3D.new()
		unit.name = "Lineup_" + spec["id"]
		var pos := Vector3(float(spec["x"]), battle.get_terrain_height(float(spec["x"]), float(spec["z"])), float(spec["z"]))
		unit.position = pos
		# Models face +Z natively -> yaw directly faces camera +Z with slight inward angle
		unit.rotation_degrees.y = float(spec["yaw"])
		lineup_root.add_child(unit)

		var inst := packed.instantiate() as Node3D
		unit.add_child(inst)
		var aabb := battle._compute_body_mesh_aabb(inst)
		var is_hum := bool(spec["hum"])
		var s := 1.0
		if is_hum:
			s = 0.74 if aabb.size.y > 1.95 else 1.0
		elif aabb.size.y > 0.15:
			s = clampf(float(spec["th"]) / aabb.size.y, 0.35, 2.2)
		inst.scale = Vector3.ONE * s
		inst.position.y = -aabb.position.y * s

		MaterialStylizer.stylize_node(inst, "character", true)
		MaterialStylizer.enable_face_atlas(inst, false)
		var ap := MaterialStylizer.setup_character_animations(inst, is_hum)
		MaterialStylizer.play_anim(ap, "idle")

		var foot_screen := cam.unproject_position(pos) if cam != null else Vector2(960, 750)
		var head_screen := cam.unproject_position(pos + Vector3(0.0, aabb.size.y * s, 0.0)) if cam != null else Vector2(960, 400)
		label_meta.append({
			"id": spec["id"],
			"cn": spec["cn"],
			"en": spec["en"],
			"world_h_m": snappedf(aabb.size.y * s, 0.01),
			"foot_xy": [snappedf(foot_screen.x, 0.1), snappedf(foot_screen.y, 0.1)],
			"head_xy": [snappedf(head_screen.x, 0.1), snappedf(head_screen.y, 0.1)],
		})

	_unify_combatant_shadow_tint(battle)
	var stack: Array[Node] = [lineup_root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			for i in range(mi.get_surface_override_material_count()):
				var mat := mi.get_surface_override_material(i)
				if mat is ShaderMaterial:
					(mat as ShaderMaterial).set_shader_parameter("shadow_tint", Color("#6A5A82"))
					(mat as ShaderMaterial).set_shader_parameter("shadow_tint_mix", 0.26)
		for ch in cur.get_children():
			stack.append(ch)

	var f := FileAccess.open(scratch_dir.path_join("lineup_meta.json"), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(label_meta, "\t"))
		f.close()

	battle.get_tree().create_timer(0.15).timeout.connect(func():
		# Hide HUD, target marker & battle combatants after BattleController._ready() finishes creating them
		battle.awaiting_player_input = false
		var hud := battle.get_node_or_null("BattleHUD")
		if hud != null:
			hud.visible = false
		var tgt := battle.get_node_or_null("TargetIndicator")
		if tgt != null:
			tgt.queue_free()
		var units_root := battle.get_node_or_null("CombatantsRoot")
		if units_root != null:
			units_root.visible = false
		battle.get_tree().create_timer(0.65).timeout.connect(func():
			await RenderingServer.frame_post_draw
			var img := battle.get_viewport().get_texture().get_image()
			if img != null:
				var raw_p := scratch_dir.path_join("r4_p2_all_9_lineup_raw.png")
				img.save_png(raw_p)
				print("[R4-P2-LINEUP] Saved ", raw_p)
			battle.get_tree().quit(0)
		)
	)


static func _enforce_aa_and_camera_attributes(battle: BattleController) -> void:
	var vp := battle.get_viewport()
	if vp != null:
		vp.msaa_3d = Viewport.MSAA_4X
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
		vp.use_taa = false

	var cam := battle.battle_cam
	if cam != null:
		var attrs := CameraAttributesPractical.new()
		attrs.dof_blur_far_enabled = true
		attrs.dof_blur_far_distance = 22.0
		attrs.dof_blur_far_transition = 18.0
		attrs.dof_blur_amount = 0.045
		attrs.dof_blur_near_enabled = false
		cam.attributes = attrs


static func _upgrade_sky_lighting_and_volumetric_fog(battle: BattleController, optimize_shadows: bool = true) -> void:
	var sun := battle.get_node_or_null("SunLight") as DirectionalLight3D
	if sun != null:
		sun.light_color = Color("#FFE5B8")
		sun.light_energy = 1.15
		sun.rotation_degrees = Vector3(-45.0, -18.0, 0.0)
		sun.shadow_enabled = true
		sun.shadow_bias = 0.025
		sun.shadow_normal_bias = 1.0
		sun.shadow_blur = 1.6
		if optimize_shadows:
			sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
			sun.directional_shadow_max_distance = 32.0

	var world_env := battle.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if world_env == null or world_env.environment == null:
		return
	var env := world_env.environment

	if ResourceLoader.exists(CLOUD_SKY_SHADER_PATH):
		var sky_sh := ResourceLoader.load(CLOUD_SKY_SHADER_PATH) as Shader
		if sky_sh != null:
			var sky_mat := ShaderMaterial.new()
			sky_mat.shader = sky_sh
			var sky := Sky.new()
			sky.sky_material = sky_mat
			sky.radiance_size = Sky.RADIANCE_SIZE_128
			env.background_mode = Environment.BG_SKY
			env.sky = sky

	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.48
	env.ambient_light_color = Color("#8D80AD")

	# ACES & subtle glow
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.01
	env.tonemap_white = 1.25
	env.glow_enabled = true
	env.glow_intensity = 0.22
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.15

	# Forward+ Volumetric Fog (soft warm morning light #EFE4BF, keeping sky turquoise clear)
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.015
	env.volumetric_fog_albedo = Color("#EFE4BF")
	env.volumetric_fog_emission = Color("#EFE4BF")
	env.volumetric_fog_emission_energy = 0.05
	env.volumetric_fog_anisotropy = 0.45
	env.volumetric_fog_length = 48.0 if optimize_shadows else 72.0
	env.volumetric_fog_detail_spread = 2.0
	env.volumetric_fog_sky_affect = 0.03

	# Gentle distant depth fog harmonizing far Terrain3D edge with panorama hills
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color("#E6DFB5")
	env.fog_light_energy = 0.90
	env.fog_sun_scatter = 0.25
	env.fog_density = 0.18
	env.fog_depth_begin = 28.0
	env.fog_depth_end = 90.0
	env.fog_sky_affect = 0.02


static func _remove_blocky_trees_and_restyle_scenery(battle: BattleController, hide_legacy_flowers: bool = true) -> void:
	var scenery := battle.get_node_or_null("GrasslandScenery")
	if scenery == null:
		return

	var to_remove: Array[Node] = []
	for ch in scenery.get_children():
		var fpath := ch.scene_file_path
		var cname := ch.name
		# Remove blocky KayKit trees, brick Rock_1_A, angular Rock_3_A (replaced by sculpted mossy boulders), mushroom-cap Bush_3_A, and legacy blocky KayKit flowers
		if "Tree_" in fpath or "park_tree" in fpath or "Tree_" in cname or "park_tree" in cname:
			to_remove.append(ch)
		elif "Rock_" in fpath or "Rock_" in cname or "Bush_3_A" in fpath or "Bush_3_A" in cname:
			to_remove.append(ch)
		elif hide_legacy_flowers and ("flax_flower" in fpath or "park_flower" in fpath or "flax_flower" in cname or "park_flower" in cname):
			to_remove.append(ch)
		elif "Bush_" in fpath or "Bush_" in cname:
			_apply_soft_bush_style(ch)
		elif ("park_flower" in fpath or "park_flower" in cname) and ch is Node3D:
			(ch as Node3D).scale *= 0.62

	for rem in to_remove:
		rem.queue_free()


static func _mount_distant_panorama_dome(battle: BattleController, parent: Node3D) -> void:
	var pano_tex := _load_panorama_texture()
	if pano_tex == null:
		push_warning("[BattleVisualUpgrader] Failed to load panorama texture: " + PANORAMA_BG_PATH)
		return

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Curved half-surround arc positioned at z = 8 - 58 = -50m (squarely in -46..-85m, ahead of far Terrain3D ridge)
	var center := Vector3(0.0, 0.0, 8.0)
	var radius := 58.0
	var min_deg := -76.0
	var max_deg := 76.0
	var seg_x := 64
	var seg_y := 16
	# Lower top height so turquoise sky + cumulus clouds fill ~15% top of screen while windmill & road sit cleanly above Terrain3D
	var y_bottom := -2.8
	var y_top := 11.8

	var verts: Array[Array] = []
	for iy in range(seg_y + 1):
		var ty := float(iy) / float(seg_y)
		var wy := lerpf(y_bottom, y_top, ty)
		var v_coord := lerpf(0.80, 0.14, ty)
		var row: Array = []
		for ix in range(seg_x + 1):
			var tx := float(ix) / float(seg_x)
			var ang_deg := lerpf(min_deg, max_deg, tx)
			var ang_rad := deg_to_rad(ang_deg)
			var wx := center.x + sin(ang_rad) * radius
			var wz := center.z - cos(ang_rad) * radius
			var u_raw := (ang_deg + 46.0) / 92.0
			var normal := Vector3(-sin(ang_rad), 0.0, cos(ang_rad))
			row.append({"pos": Vector3(wx, wy, wz), "uv": Vector2(u_raw, v_coord), "n": normal})
		verts.append(row)

	for iy in range(seg_y):
		for ix in range(seg_x):
			var a: Dictionary = verts[iy][ix]
			var b: Dictionary = verts[iy][ix + 1]
			var c: Dictionary = verts[iy + 1][ix + 1]
			var d: Dictionary = verts[iy + 1][ix]

			st.set_normal(a["n"])
			st.set_uv(a["uv"])
			st.add_vertex(a["pos"])
			st.set_normal(b["n"])
			st.set_uv(b["uv"])
			st.add_vertex(b["pos"])
			st.set_normal(c["n"])
			st.set_uv(c["uv"])
			st.add_vertex(c["pos"])

			st.set_normal(a["n"])
			st.set_uv(a["uv"])
			st.add_vertex(a["pos"])
			st.set_normal(c["n"])
			st.set_uv(c["uv"])
			st.add_vertex(c["pos"])
			st.set_normal(d["n"])
			st.set_uv(d["uv"])
			st.add_vertex(d["pos"])

	var pmat := ShaderMaterial.new()
	pmat.shader = _get_panorama_shader()
	pmat.set_shader_parameter("pano_tex", pano_tex)
	pmat.set_shader_parameter("mist_color", Color("#C5DC9E"))
	pmat.set_shader_parameter("aces_comp_mix", 0.72)

	var dome_mesh := st.commit()
	dome_mesh.surface_set_material(0, pmat)

	var mi := MeshInstance3D.new()
	mi.name = "DistantPanoramaDome"
	mi.mesh = dome_mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


static func _load_panorama_texture() -> Texture2D:
	var abs_path := ProjectSettings.globalize_path(PANORAMA_BG_PATH)
	if FileAccess.file_exists(abs_path):
		var img := Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			if img.get_format() != Image.FORMAT_RGBA8:
				img.convert(Image.FORMAT_RGBA8)
			return ImageTexture.create_from_image(img)
	if ResourceLoader.exists(PANORAMA_BG_PATH):
		return ResourceLoader.load(PANORAMA_BG_PATH) as Texture2D
	return null


static func _upgrade_terrain_and_grass_palette(battle: BattleController, root: Node3D, grass_mode: String) -> void:
	if _cached_battle_splat == null:
		_cached_battle_splat = _build_battle_splat_texture()
	var battle_splat := _cached_battle_splat

	var t_res: Dictionary = battle.get_meta("terrain_data") if battle.has_meta("terrain_data") else {}
	var t3d := t_res.get("terrain", null) as Node3D
	if t3d != null:
		if grass_mode != "legacy":
			t3d.set("mesh_lods", 4)
		var tmat := t3d.get("material") as Resource
		if tmat != null:
			if grass_mode == "option_b":
				var painted := _ensure_ff9_painted_textures()
				var psh := _get_option_b_terrain_shader()
				if psh != null:
					tmat.set("shader_override", psh)
					tmat.set("shader_override_enabled", true)
				tmat.call("set_shader_param", &"ground_level", 0.0)
				tmat.call("set_shader_param", &"world_span", TerrainBuilder.MAP_SPAN)
				tmat.call("set_shader_param", &"splat_map", battle_splat)
				tmat.call("set_shader_param", &"tex_painted_grass", painted["grass"])
				tmat.call("set_shader_param", &"tex_painted_flower", painted["flower"])
				tmat.call("set_shader_param", &"tex_painted_dirt", painted["dirt"])
				tmat.call("set_shader_param", &"tile_uv_scale", 0.40)
				tmat.call("set_shader_param", &"dirt_uv_scale", 0.38)
				tmat.call("set_shader_param", &"shadow_tint", Color("#6A5A82"))
				tmat.call("set_shader_param", &"shadow_tint_mix", 0.26)
				tmat.call("set_shader_param", &"shadow_min_brightness", 0.58)
				tmat.call("update", 0)
			else:
				var texs := _ensure_battle_textures(grass_mode == "option_a")
				tmat.call("set_shader_param", &"splat_map", battle_splat)
				tmat.call("set_shader_param", &"tex_grass", texs["grass"])
				tmat.call("set_shader_param", &"tex_dirt", texs["dirt"])
				tmat.call("set_shader_param", &"tex_flower", texs["flower"])
				tmat.call("set_shader_param", &"shadow_tint", Color("#6A5A82"))
				tmat.call("set_shader_param", &"shadow_tint_mix", 0.26 if grass_mode == "option_a" else 0.28)
				tmat.call("set_shader_param", &"shadow_min_brightness", 0.56 if grass_mode == "option_a" else 0.58)
				tmat.call("update", 0)

	var grass_mgr := battle.get_node_or_null("BattleGrassSea") as GrassFieldManager
	if grass_mode == "option_a":
		if grass_mgr != null:
			grass_mgr.set_process(false)
			for ch in grass_mgr._chunks:
				if is_instance_valid(ch):
					ch.queue_free()
			grass_mgr._chunks.clear()
		_build_option_a_grass(battle, root)
		return
	elif grass_mode == "option_b":
		if grass_mgr != null:
			grass_mgr.set_process(false)
			for ch in grass_mgr._chunks:
				if is_instance_valid(ch):
					ch.queue_free()
			grass_mgr._chunks.clear()
		_build_option_b_sparse_grass(battle, root)
		return

	# Legacy path (only if --battle-grass=legacy explicitly requested)
	var legacy_texs := _ensure_battle_textures(false)
	if grass_mgr != null:
		if grass_mgr._grass_mat != null:
			grass_mgr._grass_mat.set_shader_parameter("tex_grass", legacy_texs["grass"])
			grass_mgr._grass_mat.set_shader_parameter("tex_flower", legacy_texs["flower"])
			grass_mgr._grass_mat.set_shader_parameter("splat_map", battle_splat)
			grass_mgr._grass_mat.set_shader_parameter("tip_tint", Color("#A8DB4B"))
			grass_mgr._grass_mat.set_shader_parameter("wind_strength", 0.16)
			grass_mgr._grass_mat.set_shader_parameter("wind_speed", 2.05)
			grass_mgr._grass_mat.set_shader_parameter("shadow_tint", Color("#6A5A82"))
			grass_mgr._grass_mat.set_shader_parameter("shadow_tint_mix", 0.30)
			grass_mgr._grass_mat.set_shader_parameter("shadow_min_brightness", 0.58)
			grass_mgr._grass_mat.set_shader_parameter("fade_start", 20.5)
			grass_mgr._grass_mat.set_shader_parameter("fade_end", 27.5)

		for mmi in grass_mgr._chunks:
			if not is_instance_valid(mmi) or mmi.multimesh == null:
				continue
			var mm := mmi.multimesh
			for idx in range(mm.instance_count):
				var xf := mm.get_instance_transform(idx)
				var p := xf.origin
				var scale_factor := _battle_grass_clearing_factor(p.x, p.z, p.y)
				if scale_factor < 0.99:
					if scale_factor <= 0.05:
						xf.basis = Basis.IDENTITY.scaled(Vector3(0.0001, 0.0001, 0.0001))
						xf.origin.y -= 10.0
					else:
						xf.basis = xf.basis.scaled(Vector3(lerpf(0.65, 1.0, scale_factor), scale_factor, lerpf(0.65, 1.0, scale_factor)))
					mm.set_instance_transform(idx, xf)


static func _battle_grass_clearing_factor(x: float, z: float, y: float = 0.0) -> float:
	# 1. Enemy trampled earth oval around (-3.55, -0.15)
	var de := Vector2((x + 3.55) / 2.25, (z + 0.15) / 1.85).length()
	if de < 0.72:
		return 0.0
	var base_factor := 1.0
	if de < 1.05:
		base_factor = smoothstep_gd(0.72, 1.05, de) * 0.75

	# 2. Ally light trampled clearing around (+3.75, +0.10)
	var da := Vector2((x - 3.75) / 1.75, (z - 0.10) / 1.85).length()
	if da < 0.60:
		return 0.0
	if da < 0.95:
		base_factor = minf(base_factor, smoothstep_gd(0.60, 0.95, da) * 0.80)

	# 3. Winding northward country path connecting battlefield center toward panorama road
	if z < -0.5 and z > -32.0:
		var path_cx := sin((z + 1.0) * 0.14) * 1.45 - 0.35
		var dp := absf(x - path_cx)
		var path_half_w := lerpf(1.12, 0.78, clampf(-z / 30.0, 0.0, 1.0))
		if dp < path_half_w * 0.70:
			return 0.0
		if dp < path_half_w * 1.22:
			base_factor = minf(base_factor, smoothstep_gd(path_half_w * 0.70, path_half_w * 1.22, dp))

	# 4. Smoothly taper & hide stray isolated grass blades on upper flanking hill crests / distant ridges
	var ridge_h_fade := 1.0 - smoothstep_gd(0.45, 1.15, y)
	var flank_fade := 1.0 - smoothstep_gd(9.5, 13.5, absf(x))
	var back_fade := smoothstep_gd(-13.5, -7.0, z)
	return base_factor * ridge_h_fade * flank_fade * back_fade


static func _build_battle_splat_texture() -> ImageTexture:
	var res := TerrainBuilder.SPLAT_RES
	var spacing := TerrainBuilder.VERTEX_SPACING
	var img := Image.create(res, res, false, Image.FORMAT_RGBA8)

	for py in range(res):
		var wz := (float(py) - 256.0) * spacing
		for px in range(res):
			var wx := (float(px) - 256.0) * spacing
			var road_z := -0.4 + sin(wx * 0.16) * 0.95
			var d_road := absf(wz - road_z)
			var road_fade := 1.0 - smoothstep_gd(11.0, 24.0, absf(wx))
			var r_dirt := (1.0 - smoothstep_gd(1.10, 2.15, d_road)) * road_fade

			# Winding northward path gently fading out between z=-22 and -36 so it merges smoothly into the sunlit hill
			if wz < 0.5 and wz > -36.0:
				var path_cx := sin((wz + 1.0) * 0.14) * 1.45 - 0.35
				var dp := absf(wx - path_cx)
				var path_w := lerpf(1.22, 0.82, clampf(-wz / 32.0, 0.0, 1.0))
				var north_fade := 1.0 - smoothstep_gd(-21.0, -35.0, wz)
				var p_dirt := (1.0 - smoothstep_gd(path_w * 0.55, path_w * 1.42, dp)) * north_fade
				r_dirt = maxf(r_dirt, p_dirt)

			var de := Vector2((wx + 3.55) / 2.35, (wz + 0.15) / 1.95).length()
			r_dirt = maxf(r_dirt, 1.0 - smoothstep_gd(0.65, 1.20, de))
			var da := Vector2((wx - 3.75) / 1.85, (wz - 0.10) / 1.95).length()
			r_dirt = maxf(r_dirt, (1.0 - smoothstep_gd(0.55, 1.10, da)) * 0.88)

			var patch_n := sin(wx * 0.44 + wz * 0.39) * 0.5 + 0.5
			var g_stone := clampf((1.0 - smoothstep_gd(0.85, 1.45, de)) * _step_band(r_dirt, 0.15, 0.65) * patch_n * 0.75, 0.0, 1.0)

			var fl_wave := sin(wx * 0.19 - 0.5) * cos(wz * 0.17 + 0.8) * 0.5 + 0.5
			var b_flower := clampf(smoothstep_gd(0.34, 0.72, fl_wave), 0.0, 1.0) * (1.0 - clampf(r_dirt + g_stone, 0.0, 1.0))

			img.set_pixel(px, py, Color(clampf(r_dirt, 0.0, 1.0), g_stone, b_flower, 1.0))

	return ImageTexture.create_from_image(img)


static func _step_band(val: float, low: float, high: float) -> float:
	return smoothstep_gd(low, (low + high) * 0.5, val) * (1.0 - smoothstep_gd((low + high) * 0.5, high, val))


static func _spawn_foreground_boulders_shrubs_and_pebbles(battle: BattleController, parent: Node3D, optimize_far_shadows: bool = true) -> void:
	# Organic sculpted mossy boulders placed cleanly outside HUD boxes and combatant dash corridor
	var boulder_specs := [
		# Left foreground/mid-flank mossy boulder cluster (matching r4_target_02 left boulders)
		{"x": -5.55, "z": 2.05, "rx": 0.68, "ry": 0.42, "rz": 0.55, "yaw": 24.0, "seed": 11},
		{"x": -6.20, "z": 1.45, "rx": 0.45, "ry": 0.28, "rz": 0.40, "yaw": 112.0, "seed": 12},
		{"x": -6.55, "z": -1.85, "rx": 0.78, "ry": 0.48, "rz": 0.62, "yaw": 48.0, "seed": 13},
		{"x": -7.35, "z": -5.20, "rx": 0.85, "ry": 0.54, "rz": 0.72, "yaw": 170.0, "seed": 14},
		# Right foreground/mid-flank mossy boulder cluster
		{"x": 5.65, "z": 2.10, "rx": 0.64, "ry": 0.39, "rz": 0.52, "yaw": 142.0, "seed": 21},
		{"x": 6.30, "z": 1.40, "rx": 0.42, "ry": 0.26, "rz": 0.38, "yaw": 58.0, "seed": 22},
		{"x": 6.60, "z": -1.65, "rx": 0.76, "ry": 0.46, "rz": 0.60, "yaw": 230.0, "seed": 23},
		{"x": 7.45, "z": -5.40, "rx": 0.84, "ry": 0.52, "rz": 0.68, "yaw": 305.0, "seed": 24},
	]

	var boulder_mat := _make_moss_rock_material(null, 0.0032)
	if optimize_far_shadows:
		boulder_mat.set_shader_parameter("rock_tint", Color("#877B62"))
		boulder_mat.set_shader_parameter("moss_color", Color("#5A7127"))
	for idx in range(boulder_specs.size()):
		var bs: Dictionary = boulder_specs[idx]
		var bmesh := _create_organic_boulder_mesh(bs["rx"], bs["ry"], bs["rz"], bs["seed"])
		bmesh.surface_set_material(0, boulder_mat)
		var mi := MeshInstance3D.new()
		mi.name = "MossyBoulder_%d" % idx
		mi.mesh = bmesh
		var py := battle.get_terrain_height(bs["x"], bs["z"])
		mi.position = Vector3(bs["x"], py - 0.06, bs["z"])
		mi.rotation_degrees.y = float(bs["yaw"])
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		parent.add_child(mi)

	# Organic storybook shrubs along mid-far flanks (placed cleanly off steep z=-8 edge so none float)
	var shrub_specs := [
		{"x": -8.2, "z": -8.6, "s": 1.05, "seed": 31},
		{"x": -9.8, "z": -10.5, "s": 1.22, "seed": 32},
		{"x": -11.8, "z": -12.8, "s": 1.38, "seed": 33},
		{"x": -13.6, "z": -15.8, "s": 1.50, "seed": 34},
		{"x": 8.4, "z": -8.8, "s": 1.05, "seed": 41},
		{"x": 10.0, "z": -10.8, "s": 1.22, "seed": 42},
		{"x": 12.2, "z": -13.0, "s": 1.35, "seed": 43},
		{"x": 14.0, "z": -16.2, "s": 1.48, "seed": 44},
		{"x": -2.4, "z": -7.2, "s": 0.85, "seed": 51},
		{"x": 4.1, "z": -7.8, "s": 0.92, "seed": 52},
	]
	var shrub_mat := _make_storybook_shrub_material(0.0032)
	if optimize_far_shadows:
		shrub_mat.set_shader_parameter("foliage_base", Color("#3B4E22"))
		shrub_mat.set_shader_parameter("foliage_top", Color("#6B822E"))
	for idx in range(shrub_specs.size()):
		var ss: Dictionary = shrub_specs[idx]
		var smesh := _create_storybook_shrub_mesh(ss["s"], ss["seed"])
		smesh.surface_set_material(0, shrub_mat)
		var mi := MeshInstance3D.new()
		mi.name = "MeadowShrub_%d" % idx
		mi.mesh = smesh
		var py := minf(battle.get_terrain_height(ss["x"], ss["z"]), battle.get_terrain_height(ss["x"], ss["z"] - 0.6))
		mi.position = Vector3(ss["x"], py - 0.14, ss["z"])
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if (optimize_far_shadows and float(ss["z"]) <= -7.2) else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		parent.add_child(mi)

	# Scattered small mossy pebble stones in a single MultiMesh draw call
	var pebble_mat := _make_moss_rock_material(null, 0.0)
	if optimize_far_shadows:
		pebble_mat.set_shader_parameter("rock_tint", Color("#877B62"))
		pebble_mat.set_shader_parameter("moss_color", Color("#5A7127"))
	var pebble_mesh := _create_organic_boulder_mesh(0.50, 0.34, 0.44, 99)
	pebble_mesh.surface_set_material(0, pebble_mat)

	var rng := RandomNumberGenerator.new()
	rng.seed = 4042026
	var transforms: Array[Transform3D] = []
	for _i in range(64):
		var rx := rng.randf_range(-7.2, 7.2)
		var rz := rng.randf_range(-6.0, 4.4)
		if absf(rx) < 5.0 and absf(rz) < 2.2:
			if rng.randf() < 0.72:
				continue
		var ry := battle.get_terrain_height(rx, rz)
		var yaw := rng.randf_range(0.0, TAU)
		var sc := rng.randf_range(0.14, 0.30)
		var b := Basis(Vector3.UP, yaw).scaled(Vector3(sc * rng.randf_range(0.9, 1.3), sc * 0.75, sc))
		transforms.append(Transform3D(b, Vector3(rx, ry - 0.01, rz)))
		if transforms.size() >= 42:
			break

	if not transforms.is_empty():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = pebble_mesh
		mm.instance_count = transforms.size()
		for i in range(transforms.size()):
			mm.set_instance_transform(i, transforms[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "BattleMossyPebbles"
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mmi)


static func _spawn_wildflower_clusters_multimesh(battle: BattleController, parent: Node3D, grass_mode: String = "option_a") -> void:
	var fmat := ShaderMaterial.new()
	fmat.shader = _get_wildflower_shader()

	var is_opt_b := (grass_mode == "option_b")
	var flower_mesh := _create_wildflower_tuft_mesh(grass_mode != "legacy")
	flower_mesh.surface_set_material(0, fmat)

	var rng := RandomNumberGenerator.new()
	rng.seed = 88202611

	var xf_list: Array[Transform3D] = []
	var col_list: Array[Color] = []

	var blossom_palette := [
		Color("#F6EFE0"),
		Color("#F6EFE0"),
		Color("#F2C94C"),
		Color("#E89238"),
		Color("#7EC2E8"),
	]

	if grass_mode == "legacy":
		for _attempt in range(560):
			if xf_list.size() >= 210:
				break
			var in_fg := rng.randf() < 0.56
			var wx := rng.randf_range(-6.6, 6.6) if in_fg else rng.randf_range(-10.5, 10.5)
			var wz := rng.randf_range(2.1, 4.75) if in_fg else rng.randf_range(-8.5, 2.1)
			if _battle_grass_clearing_factor(wx, wz) < 0.75:
				continue
			var road_z := -0.4 + sin(wx * 0.16) * 0.95
			if absf(wz - road_z) < 1.35:
				continue
			var wy := battle.get_terrain_height(wx, wz)
			var yaw := rng.randf_range(0.0, TAU)
			var sc := rng.randf_range(0.68, 1.06)
			var basis := Basis(Vector3.UP, yaw).scaled(Vector3(sc, sc * rng.randf_range(0.85, 1.18), sc))
			xf_list.append(Transform3D(basis, Vector3(wx, wy, wz)))
			col_list.append(blossom_palette[rng.randi() % blossom_palette.size()])
	elif is_opt_b:
		# Option B: only a few small stemmed accents tucked beside flank boulders & trail edges
		var accent_anchors := [
			Vector2(-4.85, 2.35), Vector2(-5.25, 1.45), Vector2(4.95, 2.40), Vector2(5.45, 1.45),
			Vector2(-5.90, -1.35), Vector2(5.95, -1.25), Vector2(-1.60, 2.55), Vector2(2.15, 2.85),
			Vector2(-6.45, 2.65), Vector2(6.50, 2.60), Vector2(-3.10, -3.45), Vector2(2.85, -3.60),
		]
		for anchor: Vector2 in accent_anchors:
			var sub_cnt := rng.randi_range(2, 3)
			for _k in range(sub_cnt):
				var wx := anchor.x + rng.randf_range(-0.42, 0.42)
				var wz := anchor.y + rng.randf_range(-0.42, 0.42)
				if _nearest_unit_dist(battle, wx, wz) < 1.20:
					continue
				var wy := battle.get_terrain_height(wx, wz)
				var yaw := rng.randf_range(0.0, TAU)
				var sc := rng.randf_range(0.65, 0.92)
				var basis := Basis(Vector3.UP, yaw).scaled(Vector3(sc, sc * rng.randf_range(0.85, 1.10), sc))
				xf_list.append(Transform3D(basis, Vector3(wx, wy, wz)))
				col_list.append(blossom_palette[rng.randi() % blossom_palette.size()])
	else:
		# Option A: Clustered bouquets of stemmed wildflowers keeping unit feet & dirt road clear, shorter near camera
		var cluster_count := 48
		for _c in range(cluster_count * 3):
			if xf_list.size() >= 195:
				break
			var in_fg := rng.randf() < 0.55
			var cx := rng.randf_range(-7.2, 7.2) if in_fg else rng.randf_range(-10.5, 10.5)
			var cz := rng.randf_range(1.65, 5.2) if in_fg else rng.randf_range(-7.5, 1.65)
			if _battle_grass_clearing_factor(cx, cz) < 0.72:
				continue
			if _nearest_unit_dist(battle, cx, cz) < 1.18:
				continue
			var road_z := -0.4 + sin(cx * 0.16) * 0.95
			if absf(cz - road_z) < 1.25:
				continue
			var near_boulder := false
			for bp in [Vector2(-5.55, 2.05), Vector2(5.65, 2.10), Vector2(-6.55, -1.85), Vector2(6.60, -1.65)]:
				if Vector2(cx, cz).distance_to(bp) < 0.90:
					near_boulder = true
					break
			if near_boulder:
				continue

			var cluster_col: Color = blossom_palette[rng.randi() % blossom_palette.size()]
			var stems_in_cluster := rng.randi_range(3, 5)
			for _k in range(stems_in_cluster):
				var ang := rng.randf_range(0.0, TAU)
				var rr := rng.randf_range(0.06, 0.34)
				var wx := cx + cos(ang) * rr
				var wz := cz + sin(ang) * rr
				if _nearest_unit_dist(battle, wx, wz) < 1.05:
					continue
				var wy := battle.get_terrain_height(wx, wz)
				var fg_trim := lerpf(1.0, 0.58, smoothstep_gd(1.8, 5.2, wz))
				var sc_xz := rng.randf_range(0.75, 1.10)
				var sc_y := rng.randf_range(0.78, 1.15) * fg_trim
				var yaw := rng.randf_range(0.0, TAU)
				var basis := Basis(Vector3.UP, yaw).scaled(Vector3(sc_xz, sc_y, sc_xz))
				xf_list.append(Transform3D(basis, Vector3(wx, wy, wz)))
				var col_pick: Color = cluster_col if rng.randf() < 0.78 else blossom_palette[rng.randi() % blossom_palette.size()]
				col_list.append(col_pick)

	if xf_list.is_empty():
		return

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = flower_mesh
	mm.instance_count = xf_list.size()
	for i in range(xf_list.size()):
		mm.set_instance_transform(i, xf_list[i])
		mm.set_instance_custom_data(i, col_list[i].srgb_to_linear())

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "BattleWildflowerClusters"
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)


static func _spawn_sunlit_pollen_motes(parent: Node3D) -> void:
	var particles := GPUParticles3D.new()
	particles.name = "SunlitMeadowMotes"
	particles.amount = 32
	particles.lifetime = 5.5
	particles.preprocess = 2.0
	particles.position = Vector3(0.0, 1.4, -0.5)

	var pmat := ParticleProcessMaterial.new()
	pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pmat.emission_box_extents = Vector3(8.5, 1.4, 5.0)
	pmat.direction = Vector3(0.45, 0.25, 0.0)
	pmat.spread = 35.0
	pmat.initial_velocity_min = 0.12
	pmat.initial_velocity_max = 0.34
	pmat.gravity = Vector3(0.0, 0.04, 0.0)
	pmat.scale_min = 0.024
	pmat.scale_max = 0.048
	pmat.color = Color(1.0, 0.95, 0.72, 0.72)
	particles.process_material = pmat

	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color("#FFF4C2")
	smat.emission_enabled = true
	smat.emission = Color("#FFEBA0")
	smat.emission_energy_multiplier = 1.15
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	var sphere := SphereMesh.new()
	sphere.radius = 0.5
	sphere.height = 1.0
	sphere.radial_segments = 6
	sphere.rings = 3
	sphere.material = smat
	particles.draw_pass_1 = sphere
	particles.material_override = smat
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(particles)


static func _unify_combatant_shadow_tint(battle: BattleController) -> void:
	var units_root := battle.get_node_or_null("CombatantsRoot")
	if units_root == null:
		return
	var stack: Array[Node] = [units_root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			for i in range(mi.get_surface_override_material_count()):
				var mat := mi.get_surface_override_material(i)
				if mat is ShaderMaterial:
					var sm := mat as ShaderMaterial
					sm.set_shader_parameter("shadow_tint", Color("#6A5A82"))
					sm.set_shader_parameter("shadow_tint_mix", 0.26)
		for ch in cur.get_children():
			stack.append(ch)


static func _apply_mossy_boulder_style(root: Node, outline_width: float) -> void:
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if mi.mesh != null:
				for s_idx in range(mi.mesh.get_surface_count()):
					var orig_mat := mi.get_active_material(s_idx)
					if orig_mat == null:
						orig_mat = mi.mesh.surface_get_material(s_idx)
					var tex: Texture2D = null
					if orig_mat is ShaderMaterial:
						tex = (orig_mat as ShaderMaterial).get_shader_parameter("albedo_tex")
					elif orig_mat is BaseMaterial3D:
						tex = (orig_mat as BaseMaterial3D).albedo_texture
					mi.set_surface_override_material(s_idx, _make_moss_rock_material(tex, outline_width))
		for ch in cur.get_children():
			stack.append(ch)


static func _apply_soft_bush_style(root: Node) -> void:
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			for i in range(mi.get_surface_override_material_count()):
				var mat := mi.get_surface_override_material(i)
				if mat is ShaderMaterial:
					var sm := mat as ShaderMaterial
					sm.set_shader_parameter("tone_tint", Color("#B9DA6E"))
					sm.set_shader_parameter("shadow_tint", Color("#6A5A82"))
					sm.set_shader_parameter("shadow_tint_mix", 0.28)
					if sm.next_pass is ShaderMaterial:
						(sm.next_pass as ShaderMaterial).set_shader_parameter("outline_width", 0.0035)
		for ch in cur.get_children():
			stack.append(ch)


static func _make_moss_rock_material(albedo_tex: Texture2D, outline_width: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = _get_moss_rock_shader()
	if albedo_tex != null:
		mat.set_shader_parameter("albedo_tex", albedo_tex)
	if outline_width > 0.0005:
		if _outline_shader == null:
			_outline_shader = ResourceLoader.load("res://shaders/jrpg_outline.gdshader") as Shader
		if _outline_shader != null:
			var om := ShaderMaterial.new()
			om.shader = _outline_shader
			om.set_shader_parameter("outline_color", Color("#2A1E1B"))
			om.set_shader_parameter("outline_width", outline_width)
			om.set_shader_parameter("use_vertex_color_normals", false)
			mat.next_pass = om
	return mat


static func _make_storybook_shrub_material(outline_width: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = _get_shrub_shader()
	if outline_width > 0.0005:
		if _outline_shader == null:
			_outline_shader = ResourceLoader.load("res://shaders/jrpg_outline.gdshader") as Shader
		if _outline_shader != null:
			var om := ShaderMaterial.new()
			om.shader = _outline_shader
			om.set_shader_parameter("outline_color", Color("#2A1E1B"))
			om.set_shader_parameter("outline_width", outline_width)
			om.set_shader_parameter("use_vertex_color_normals", false)
			mat.next_pass = om
	return mat


static func _create_organic_boulder_mesh(rx: float, ry: float, rz: float, seed_val: int) -> ArrayMesh:
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 16
	sm.rings = 10
	var arrays := sm.get_mesh_arrays()
	var verts := arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
	var indices := arrays[Mesh.ARRAY_INDEX] as PackedInt32Array
	var uvs := arrays[Mesh.ARRAY_TEX_UV] as PackedVector2Array

	var phase := float(seed_val) * 1.73
	for i in range(verts.size()):
		var v := verts[i]
		var n := sin(v.x * 3.1 + phase) * cos(v.z * 2.7 - phase * 0.6) * 0.14
		var n2 := sin((v.y + v.x) * 5.2 - phase * 1.3) * 0.06
		var disp := 1.0 + n + n2
		var p := Vector3(v.x * rx * disp, v.y * ry * disp, v.z * rz * disp)
		if p.y < 0.0:
			p.y *= 0.42
		p.y += ry * 0.42
		verts[i] = p

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for tri_i in range(0, indices.size(), 3):
		for k in range(3):
			var vi := indices[tri_i + k]
			st.set_uv(uvs[vi])
			st.add_vertex(verts[vi])
	st.generate_normals()
	return st.commit()


static func _create_storybook_shrub_mesh(scl: float, seed_val: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val * 97 + 13
	var lobes := [
		{"off": Vector3(0.0, 0.34, 0.0), "r": 0.48},
		{"off": Vector3(-0.34, 0.24, 0.12), "r": 0.36},
		{"off": Vector3(0.35, 0.26, -0.08), "r": 0.38},
		{"off": Vector3(0.08, 0.25, 0.32), "r": 0.34},
		{"off": Vector3(-0.12, 0.28, -0.30), "r": 0.35},
	]
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 12
	sm.rings = 7
	var base_arrays := sm.get_mesh_arrays()
	var base_v := base_arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
	var base_idx := base_arrays[Mesh.ARRAY_INDEX] as PackedInt32Array

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for li in range(lobes.size()):
		var lobe: Dictionary = lobes[li]
		var off: Vector3 = lobe["off"] * scl
		var r: float = float(lobe["r"]) * scl
		var ph := float(seed_val + li * 7)
		var lverts := PackedVector3Array()
		lverts.resize(base_v.size())
		for i in range(base_v.size()):
			var v := base_v[i]
			var bump := 1.0 + sin(v.x * 4.1 + ph) * cos(v.z * 3.7 - ph) * 0.12
			var p := off + Vector3(v.x * r * bump, v.y * r * 0.86 * bump, v.z * r * bump)
			lverts[i] = p
		for i in range(base_idx.size()):
			var vi := base_idx[i]
			var height_t := clampf(lverts[vi].y / maxf(0.85 * scl, 0.1), 0.0, 1.0)
			st.set_color(Color(height_t, 0.0, 0.0, 1.0))
			st.add_vertex(lverts[vi])
	st.generate_normals()
	return st.commit()


static func _push_tri_uv(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, c0: Color, c1: Color, c2: Color, n: Vector3) -> void:
	st.set_normal(n)
	st.set_color(c0)
	st.add_vertex(p0)
	st.set_normal(n)
	st.set_color(c1)
	st.add_vertex(p1)
	st.set_normal(n)
	st.set_color(c2)
	st.add_vertex(p2)


static func _create_wildflower_tuft_mesh(clustered: bool = true) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	if not clustered:
		var old_stems := [
			{"ox": 0.00, "oz": 0.00, "h": 0.22, "r": 0.064, "tilt": Vector2(0.02, 0.01)},
			{"ox": -0.08, "oz": 0.05, "h": 0.16, "r": 0.052, "tilt": Vector2(-0.04, 0.03)},
			{"ox": 0.07, "oz": -0.05, "h": 0.18, "r": 0.056, "tilt": Vector2(0.04, -0.02)},
		]
		for s in old_stems:
			var ox: float = s["ox"]
			var oz: float = s["oz"]
			var h: float = s["h"]
			var r: float = s["r"]
			var tilt: Vector2 = s["tilt"]
			var top := Vector3(ox + tilt.x, h, oz + tilt.y)
			var b0 := Vector3(ox - 0.010, -0.01, oz)
			var b1 := Vector3(ox + 0.010, -0.01, oz)
			var t0 := top + Vector3(-0.007, 0.0, 0.0)
			var t1 := top + Vector3(0.007, 0.0, 0.0)
			_push_tri_uv(st, b0, b1, t1, Color(0.0, 0.0, 0.0, 1.0), Color(0.0, 0.0, 0.0, 1.0), Color(0.0, 1.0, 0.0, 1.0), Vector3.UP)
			_push_tri_uv(st, b0, t1, t0, Color(0.0, 0.0, 0.0, 1.0), Color(0.0, 1.0, 0.0, 1.0), Color(0.0, 1.0, 0.0, 1.0), Vector3.UP)
			var n := Vector3(tilt.x * 0.4, 1.0, tilt.y * 0.4 + 0.22).normalized()
			for k in range(5):
				var a0 := float(k) * TAU / 5.0
				var a1 := float(k + 1) * TAU / 5.0
				var p1 := top + Vector3(cos(a0) * r, 0.014, sin(a0) * r)
				var p2 := top + Vector3(cos(a1) * r, 0.014, sin(a1) * r)
				_push_tri_uv(st, top, p1, p2, Color(0.5, 1.0, 0.0, 1.0), Color(1.0, 1.0, 0.0, 1.0), Color(1.0, 1.0, 0.0, 1.0), n)
		return st.commit()

	# Clustered bouquet: basal leafy blades + 5 arched slender 2-segment stems + cupped 5-petal flowers
	var basal_leaves := [
		{"ang": 0.3, "len": 0.085, "w": 0.016, "h": 0.042},
		{"ang": 1.9, "len": 0.075, "w": 0.014, "h": 0.036},
		{"ang": 3.5, "len": 0.088, "w": 0.016, "h": 0.044},
		{"ang": 5.0, "len": 0.078, "w": 0.015, "h": 0.038},
	]
	for bl in basal_leaves:
		var ang: float = bl["ang"]
		var dx := cos(ang)
		var dz := sin(ang)
		var px := -dz
		var pz := dx
		var hw: float = float(bl["w"]) * 0.5
		var p_root_l := Vector3(-px * hw, -0.01, -pz * hw)
		var p_root_r := Vector3(px * hw, -0.01, pz * hw)
		var p_tip := Vector3(dx * float(bl["len"]), float(bl["h"]), dz * float(bl["len"]))
		var ln := Vector3(dx * 0.35, 1.0, dz * 0.35).normalized()
		_push_tri_uv(st, p_root_l, p_root_r, p_tip, Color(0.0, 0.0, 0.0, 1.0), Color(0.0, 0.0, 0.0, 1.0), Color(0.0, 0.35, 0.0, 1.0), ln)

	var stems := [
		{"ox": 0.00, "oz": 0.00, "h": 0.145, "r": 0.040, "tilt": Vector2(0.018, 0.012)},
		{"ox": -0.038, "oz": 0.026, "h": 0.118, "r": 0.034, "tilt": Vector2(-0.042, 0.032)},
		{"ox": 0.040, "oz": -0.022, "h": 0.128, "r": 0.036, "tilt": Vector2(0.044, -0.028)},
		{"ox": -0.022, "oz": -0.040, "h": 0.102, "r": 0.031, "tilt": Vector2(-0.028, -0.040)},
		{"ox": 0.026, "oz": 0.038, "h": 0.092, "r": 0.029, "tilt": Vector2(0.032, 0.042)},
	]
	for s in stems:
		var ox: float = s["ox"] * 0.45
		var oz: float = s["oz"] * 0.45
		var h: float = s["h"]
		var r: float = s["r"]
		var tilt: Vector2 = s["tilt"]
		var mid := Vector3(ox + tilt.x * 0.36, h * 0.54, oz + tilt.y * 0.36)
		var top := Vector3(ox + tilt.x, h, oz + tilt.y)

		var b_dir := Vector2(-tilt.y, tilt.x)
		if b_dir.length_squared() < 0.0001:
			b_dir = Vector2(1.0, 0.0)
		b_dir = b_dir.normalized()

		for cross_ang in [0.0, PI * 0.5]:
			var ax := Vector3(cos(cross_ang), 0.0, sin(cross_ang))
			var b0 := Vector3(ox, -0.01, oz) - ax * 0.0065
			var b1 := Vector3(ox, -0.01, oz) + ax * 0.0065
			var m0 := mid - ax * 0.0052
			var m1 := mid + ax * 0.0052
			var t0 := top - ax * 0.0040
			var t1 := top + ax * 0.0040
			_push_tri_uv(st, b0, b1, m1, Color(0.0, 0.0, 0.0, 1.0), Color(0.0, 0.0, 0.0, 1.0), Color(0.0, 0.55, 0.0, 1.0), Vector3.UP)
			_push_tri_uv(st, b0, m1, m0, Color(0.0, 0.0, 0.0, 1.0), Color(0.0, 0.55, 0.0, 1.0), Color(0.0, 0.55, 0.0, 1.0), Vector3.UP)
			_push_tri_uv(st, m0, m1, t1, Color(0.0, 0.55, 0.0, 1.0), Color(0.0, 0.55, 0.0, 1.0), Color(0.0, 1.0, 0.0, 1.0), Vector3.UP)
			_push_tri_uv(st, m0, t1, t0, Color(0.0, 0.55, 0.0, 1.0), Color(0.0, 1.0, 0.0, 1.0), Color(0.0, 1.0, 0.0, 1.0), Vector3.UP)

		var n := Vector3(tilt.x * 1.4, 1.0, tilt.y * 1.4).normalized()
		var petal_count := 5
		for k in range(petal_count):
			var a0 := float(k) * TAU / float(petal_count) - 0.14
			var a1 := float(k + 1) * TAU / float(petal_count) + 0.14
			var a_mid := 0.5 * (a0 + a1)
			var rim1 := top + Vector3(cos(a0) * r * 0.68, 0.009, sin(a0) * r * 0.68)
			var rim2 := top + Vector3(cos(a1) * r * 0.68, 0.009, sin(a1) * r * 0.68)
			var tip_p := top + Vector3(cos(a_mid) * r, 0.015, sin(a_mid) * r)
			var c_center := Color(0.5, 1.0, 0.0, 1.0)
			var c_petal := Color(1.0, 1.0, 0.0, 1.0)
			_push_tri_uv(st, top, rim1, tip_p, c_center, c_petal, c_petal, n)
			_push_tri_uv(st, top, tip_p, rim2, c_center, c_petal, c_petal, n)

	return st.commit()


static func _ensure_battle_textures(harmonized_option_a: bool = false) -> Dictionary:
	var cache_key := "opt_a" if harmonized_option_a else "legacy"
	if _battle_textures.has(cache_key):
		return _battle_textures[cache_key]
	var texs := {
		"grass": _gen_battle_grass_tex(harmonized_option_a),
		"dirt": _gen_battle_dirt_tex(harmonized_option_a),
		"flower": _gen_battle_flower_tex(harmonized_option_a),
	}
	_battle_textures[cache_key] = texs
	return texs


static func _ensure_ff9_painted_textures() -> Dictionary:
	if not _ff9_painted_textures.is_empty():
		return _ff9_painted_textures
	_ff9_painted_textures = {
		"grass": _load_or_fallback_tex(FF9_GRASS_TILE_PATH, "grass"),
		"flower": _load_or_fallback_tex(FF9_FLOWER_TILE_PATH, "flower"),
		"dirt": _load_or_fallback_tex(FF9_DIRT_TILE_PATH, "dirt"),
	}
	return _ff9_painted_textures


static func _load_or_fallback_tex(res_path: String, fallback_key: String) -> Texture2D:
	var abs_p := ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_p):
		var img := Image.load_from_file(abs_p)
		if img != null and not img.is_empty():
			if img.get_format() != Image.FORMAT_RGBA8:
				img.convert(Image.FORMAT_RGBA8)
			img.generate_mipmaps()
			return ImageTexture.create_from_image(img)
	if ResourceLoader.exists(res_path):
		var t := ResourceLoader.load(res_path) as Texture2D
		if t != null:
			return t
	return _ensure_battle_textures(true).get(fallback_key)


static func _gen_battle_grass_tex(harmonized_option_a: bool = false) -> ImageTexture:
	var sz := 512
	var img := Image.create(sz, sz, true, Image.FORMAT_RGBA8)
	var base := Color("#4B6023") if harmonized_option_a else Color("#74B242")
	var dark := Color("#334419") if harmonized_option_a else Color("#5D9738")
	var light := Color("#6D8230") if harmonized_option_a else Color("#91C84E")
	var sun_tip := Color("#8C9D3F") if harmonized_option_a else Color("#A8D758")
	for y in range(sz):
		var v := float(y) / float(sz)
		for x in range(sz):
			var u := float(x) / float(sz)
			var n1 := TerrainBuilder._periodic_noise(u, v, 4)
			var n2 := TerrainBuilder._periodic_noise(u + 0.37, v + 0.61, 10)
			var n3 := TerrainBuilder._periodic_noise(u + 0.19, v + 0.83, 20)
			var col := base.lerp(dark, n1 * 0.34).lerp(light, n2 * 0.30)
			if harmonized_option_a:
				col = col.lerp(sun_tip, smoothstep_gd(0.45, 0.88, n3) * 0.28)
			elif n3 > 0.66:
				col = col.lerp(sun_tip, (n3 - 0.66) * 1.45)
			img.set_pixel(x, y, col)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func _gen_battle_dirt_tex(harmonized_option_a: bool = false) -> ImageTexture:
	var sz := 512
	var img := Image.create(sz, sz, true, Image.FORMAT_RGBA8)
	var base := Color("#BC9259") if harmonized_option_a else Color("#C9A26B")
	var dark := Color("#9A7243") if harmonized_option_a else Color("#A67D4F")
	var light := Color("#CFA76E") if harmonized_option_a else Color("#DAB883")
	var moss_speck := Color("#889B4C")
	for y in range(sz):
		var v := float(y) / float(sz)
		for x in range(sz):
			var u := float(x) / float(sz)
			var n1 := TerrainBuilder._periodic_noise(u, v, 5)
			var n2 := TerrainBuilder._periodic_noise(u + 0.41, v + 0.19, 12)
			var n3 := TerrainBuilder._periodic_noise(u + 0.73, v + 0.51, 24)
			var col := base.lerp(dark, n1 * 0.28).lerp(light, n2 * 0.24)
			if harmonized_option_a:
				col = col.lerp(dark, smoothstep_gd(0.55, 0.90, n3) * 0.14)
			else:
				if n3 > 0.80:
					col = col.lerp(moss_speck, 0.38)
				elif n3 < 0.20:
					col = col.lerp(dark, 0.28)
			img.set_pixel(x, y, col)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func _gen_battle_flower_tex(harmonized_option_a: bool = false) -> ImageTexture:
	if harmonized_option_a:
		# For Option A, keep flowers as real 3D stemmed clusters instead of painting dot specks onto soil
		var sz_a := 512
		var img_a := Image.create(sz_a, sz_a, true, Image.FORMAT_RGBA8)
		var base_a := Color("#63792F")
		var alt_a := Color("#4B6023")
		var warm_a := Color("#88993C")
		for y in range(sz_a):
			var v := float(y) / float(sz_a)
			for x in range(sz_a):
				var u := float(x) / float(sz_a)
				var n1 := TerrainBuilder._periodic_noise(u + 0.11, v + 0.23, 8)
				var n2 := TerrainBuilder._periodic_noise(u + 0.53, v + 0.41, 18)
				img_a.set_pixel(x, y, base_a.lerp(alt_a, n1 * 0.42).lerp(warm_a, n2 * 0.34))
		img_a.generate_mipmaps()
		return ImageTexture.create_from_image(img_a)
	var sz := 512
	var img := Image.create(sz, sz, true, Image.FORMAT_RGBA8)
	var base := Color("#7DB948")
	var alt := Color("#67A23B")
	var blossom_cols := [
		Color("#F7DD68"),
		Color("#FFF8E6"),
		Color("#F39F42"),
		Color("#84CCEE"),
	]
	for y in range(sz):
		var v := float(y) / float(sz)
		for x in range(sz):
			var u := float(x) / float(sz)
			var n1 := sin(u * TAU * 4.0) * cos(v * TAU * 4.0) * 0.5 + 0.5
			img.set_pixel(x, y, base.lerp(alt, n1 * 0.35))
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261119
	for _i in range(240):
		var cx := rng.randi_range(6, sz - 7)
		var cy := rng.randi_range(6, sz - 7)
		var bcol: Color = blossom_cols[rng.randi() % blossom_cols.size()]
		var rad := rng.randi_range(2, 4)
		for dy in range(-rad, rad + 1):
			for dx in range(-rad, rad + 1):
				if dx * dx + dy * dy <= rad * rad:
					var px := (cx + dx + sz) % sz
					var py := (cy + dy + sz) % sz
					var center_mix := 1.0 if (dx * dx + dy * dy > 1) else 0.7
					img.set_pixel(px, py, bcol.lerp(Color("#F6C042"), 1.0 - center_mix))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func _get_panorama_shader() -> Shader:
	if _panorama_shader != null:
		return _panorama_shader
	_panorama_shader = Shader.new()
	_panorama_shader.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, fog_disabled;

uniform sampler2D pano_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 mist_color : source_color = vec3(0.773, 0.863, 0.620);
uniform float aces_comp_mix : hint_range(0.0, 1.0) = 0.72;

vec3 invert_godot_aces(vec3 target_linear) {
	const float kA = 0.0245786;
	const float kB = 0.000090537;
	const float kC = 0.983729;
	const float kD = 0.4329510;
	const float kE = 0.238081;
	const float vw = 1.25 * 1.8;
	const float ws = (vw * (vw + kA) - kB) / (vw * (kC * vw + kD) + kE);
	mat3 m2_inv = mat3(
		vec3(0.643038, 0.059269, 0.005962),
		vec3(0.311187, 0.931436, 0.063929),
		vec3(0.045775, 0.009295, 0.930118)
	);
	mat3 m1_inv = mat3(
		vec3(1.764741, -0.147028, -0.036337),
		vec3(-0.675778, 1.160252, -0.162436),
		vec3(-0.088963, -0.013224, 1.198773)
	);
	vec3 t = clamp(target_linear, vec3(0.0), vec3(0.996));
	vec3 u = clamp(m2_inv * (t * ws), vec3(-0.0002), vec3(1.0 / kC - 0.001));
	vec3 qa = vec3(1.0) - kC * u;
	vec3 qb = vec3(kA) - kD * u;
	vec3 qc = -(vec3(kB) + kE * u);
	vec3 disc = max(qb * qb - 4.0 * qa * qc, vec3(0.0));
	vec3 v = (-qb + sqrt(disc)) / (2.0 * qa);
	return max((m1_inv * v) / 1.8, vec3(0.0));
}

void fragment() {
	float u_raw = UV.x;
	float u_mir = u_raw;
	if (u_mir < 0.0) {
		u_mir = -u_mir;
	} else if (u_mir > 1.0) {
		u_mir = 2.0 - u_mir;
	}
	u_mir = clamp(u_mir, 0.004, 0.996);
	float v = clamp(UV.y, 0.004, 0.996);

	vec3 tex_lin = texture(pano_tex, vec2(u_mir, v)).rgb;

	float side_tree_mask = (1.0 - smoothstep(0.08, 0.17, u_mir)) + smoothstep(0.83, 0.92, u_mir);
	side_tree_mask = clamp(side_tree_mask, 0.0, 1.0);
	float ridge_v = mix(0.415, 0.255, side_tree_mask);

	// Smoothly dissolve sky & static painted clouds above ridge into live ff9_cloud_sky dome
	float top_alpha = smoothstep(ridge_v - 0.055, ridge_v + 0.012, v);

	// Softly blend distant valley foothills into warm sunlit meadow mist at bottom seam
	float bottom_mist = smoothstep(0.59, 0.74, v);
	vec3 col_lin = mix(tex_lin, mist_color, bottom_mist * 0.44);

	float wing_fade = 1.0 - smoothstep(1.22, 1.32, abs(u_raw - 0.5) * 2.0);
	float alpha = clamp(top_alpha * wing_fade, 0.0, 1.0);

	ALBEDO = mix(col_lin, invert_godot_aces(col_lin), aces_comp_mix);
	ALPHA = alpha;
}
"""
	return _panorama_shader


static func _get_moss_rock_shader() -> Shader:
	if _moss_rock_shader != null:
		return _moss_rock_shader
	_moss_rock_shader = Shader.new()
	_moss_rock_shader.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, ambient_light_disabled;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, hint_default_white;
uniform vec3 rock_tint : source_color = vec3(0.60, 0.56, 0.45);
uniform vec3 moss_color : source_color = vec3(0.50, 0.72, 0.24);
uniform vec4 shadow_tint : source_color = vec4(0.4157, 0.3529, 0.5098, 1.0); // #6A5A82
uniform float shadow_tint_mix : hint_range(0.0, 0.5) = 0.28;
uniform float shadow_min_brightness : hint_range(0.4, 0.85) = 0.58;

varying vec3 v_world_normal;
varying vec3 v_world_pos;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 tex_c = texture(albedo_tex, UV).rgb;
	vec3 warm_rock = mix(tex_c, rock_tint, 0.76);
	float n_rock = sin(v_world_pos.x * 4.7 + v_world_pos.z * 3.9) * cos(v_world_pos.y * 5.1) * 0.16;
	warm_rock *= (0.94 + n_rock * 0.35);
	float moss_noise = sin(v_world_pos.x * 3.3 + v_world_pos.z * 2.9) * 0.18 + cos(v_world_pos.x * 7.1 - v_world_pos.z * 6.3) * 0.08;
	float moss_mask = smoothstep(0.24, 0.64, v_world_normal.y + moss_noise);
	ALBEDO = mix(warm_rock, moss_color, moss_mask * 0.90);
	ROUGHNESS = 0.92;
	METALLIC = 0.0;
	SPECULAR = 0.05;
}

void light() {
	float ndotl = dot(NORMAL, LIGHT);
	float mid_step = smoothstep(-0.02, 0.10, ndotl) * ATTENUATION;
	float lit_step = smoothstep(0.28, 0.42, ndotl) * ATTENUATION;
	vec3 light_col = (LIGHT_COLOR / PI) * 1.26;
	if (LIGHT_IS_DIRECTIONAL) {
		vec3 dark_shade = mix(vec3(1.0), shadow_tint.rgb * 2.45, shadow_tint_mix) * shadow_min_brightness;
		vec3 mid_shade = mix(dark_shade, light_col, 0.56);
		vec3 shade = mix(dark_shade, mid_shade, mid_step);
		shade = mix(shade, light_col, lit_step);
		DIFFUSE_LIGHT += ALBEDO * shade;
	} else {
		DIFFUSE_LIGHT += ALBEDO * smoothstep(0.0, 0.25, ndotl) * ATTENUATION * light_col * 0.45;
	}
}
"""
	return _moss_rock_shader


static func _get_shrub_shader() -> Shader:
	if _shrub_shader != null:
		return _shrub_shader
	_shrub_shader = Shader.new()
	_shrub_shader.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, ambient_light_disabled;

uniform vec3 foliage_base : source_color = vec3(0.35, 0.62, 0.22);
uniform vec3 foliage_top : source_color = vec3(0.56, 0.78, 0.27);
uniform vec4 shadow_tint : source_color = vec4(0.4157, 0.3529, 0.5098, 1.0);
uniform float shadow_tint_mix : hint_range(0.0, 0.5) = 0.28;
uniform float shadow_min_brightness : hint_range(0.4, 0.85) = 0.58;

varying float v_height_t;

void vertex() {
	v_height_t = clamp(COLOR.r, 0.0, 1.0);
	vec3 inst_world = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 world_v = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float sway = sin(TIME * 1.7 + inst_world.x * 0.4 + inst_world.z * 0.3) * 0.03 * v_height_t;
	world_v.x += sway;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(world_v, 1.0)).xyz;
}

void fragment() {
	ALBEDO = mix(foliage_base, foliage_top, smoothstep(0.15, 0.88, v_height_t));
	ROUGHNESS = 0.90;
	METALLIC = 0.0;
	SPECULAR = 0.04;
}

void light() {
	float ndotl = dot(NORMAL, LIGHT);
	float toon_lit = smoothstep(0.00, 0.18, ndotl) * ATTENUATION;
	vec3 light_col = (LIGHT_COLOR / PI) * 1.26;
	if (LIGHT_IS_DIRECTIONAL) {
		vec3 dark_shade = mix(vec3(1.0), shadow_tint.rgb * 2.45, shadow_tint_mix) * shadow_min_brightness;
		DIFFUSE_LIGHT += ALBEDO * mix(dark_shade, light_col, toon_lit);
	}
}
"""
	return _shrub_shader


static func _get_wildflower_shader() -> Shader:
	if _flower_shader != null:
		return _flower_shader
	_flower_shader = Shader.new()
	_flower_shader.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, ambient_light_disabled, skip_vertex_transform;

uniform vec3 stem_root_color : source_color = vec3(0.20, 0.32, 0.12);
uniform vec3 stem_color : source_color = vec3(0.36, 0.54, 0.19);
uniform vec3 eye_color : source_color = vec3(0.95, 0.74, 0.20);
uniform vec4 shadow_tint : source_color = vec4(0.4157, 0.3529, 0.5098, 1.0);
uniform float shadow_tint_mix : hint_range(0.0, 0.5) = 0.28;
uniform float shadow_min_brightness : hint_range(0.4, 0.85) = 0.60;

varying vec4 v_vert_col;
varying vec3 v_inst_col;

void vertex() {
	v_vert_col = COLOR;
	v_inst_col = INSTANCE_CUSTOM.rgb;
	if (length(v_inst_col) < 0.01) {
		v_inst_col = vec3(0.92, 0.88, 0.78);
	}
	vec3 inst_world = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 world_v = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h_t = clamp(COLOR.g, 0.0, 1.0);
	float sway = sin(TIME * 2.05 + inst_world.x * 0.45 + inst_world.z * 0.35) * 0.036 * (h_t * h_t);
	world_v.x += sway;
	world_v.z += sway * 0.5;
	VERTEX = (VIEW_MATRIX * vec4(world_v, 1.0)).xyz;
	vec3 wn = normalize(mix(vec3(0.0, 1.0, 0.0), mat3(MODEL_MATRIX) * NORMAL, 0.35));
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
}

void fragment() {
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	float part = v_vert_col.r;
	float h_t = clamp(v_vert_col.g, 0.0, 1.0);
	vec3 col = mix(stem_root_color, stem_color, smoothstep(0.0, 0.65, h_t));
	if (part > 0.75) {
		col = v_inst_col;
	} else if (part > 0.25) {
		col = eye_color;
	}
	ALBEDO = col;
	ROUGHNESS = 0.88;
	METALLIC = 0.0;
	SPECULAR = 0.05;
}

void light() {
	float ndotl = dot(NORMAL, LIGHT);
	float toon_lit = smoothstep(0.02, 0.14, ndotl) * ATTENUATION;
	vec3 light_col = (LIGHT_COLOR / PI) * 1.26;
	if (LIGHT_IS_DIRECTIONAL) {
		vec3 dark_shade = mix(vec3(1.0), shadow_tint.rgb * 2.45, shadow_tint_mix) * shadow_min_brightness;
		DIFFUSE_LIGHT += ALBEDO * mix(dark_shade, light_col, toon_lit);
	}
}
"""
	return _flower_shader


static func _get_option_a_grass_shader() -> Shader:
	if _option_a_grass_shader == null and ResourceLoader.exists(OPTION_A_GRASS_SHADER_PATH):
		_option_a_grass_shader = ResourceLoader.load(OPTION_A_GRASS_SHADER_PATH) as Shader
	return _option_a_grass_shader


static func _get_option_b_terrain_shader() -> Shader:
	if _option_b_terrain_shader == null and ResourceLoader.exists(OPTION_B_TERRAIN_SHADER_PATH):
		_option_b_terrain_shader = ResourceLoader.load(OPTION_B_TERRAIN_SHADER_PATH) as Shader
	return _option_b_terrain_shader


class _BattleGrassActorTracker extends Node:
	var grass_mat: ShaderMaterial = null
	var actors: Array[Node3D] = []
	var _prev_positions: Array[Vector3] = []

	func _process(_delta: float) -> void:
		if grass_mat == null:
			return
		var packed: Array[Vector3] = []
		var changed := false
		for idx in range(actors.size()):
			var a := actors[idx]
			if is_instance_valid(a):
				var p := a.global_position
				packed.append(p)
				if idx >= _prev_positions.size() or _prev_positions[idx].distance_squared_to(p) > 0.000025:
					changed = true
				if packed.size() >= 12:
					break
		if not changed and _prev_positions.size() == packed.size():
			return
		_prev_positions = packed.duplicate()
		grass_mat.set_shader_parameter("player_pos_count", packed.size())
		if not packed.is_empty():
			var pad := packed.duplicate()
			while pad.size() < 12:
				pad.append(Vector3(9999.0, -9999.0, 9999.0))
			grass_mat.set_shader_parameter("player_positions", pad)


static func _nearest_unit_dist(battle: BattleController, wx: float, wz: float) -> float:
	var best_d := 9999.0
	var p := Vector2(wx, wz)
	var units: Array[Dictionary] = []
	units.append_array(battle.allies)
	units.append_array(battle.enemies)
	if units.is_empty():
		for pt in [
			Vector2(3.3, -1.6), Vector2(3.8, 0.1), Vector2(4.3, 1.8),
			Vector2(-2.45, -1.85), Vector2(-4.85, -0.15), Vector2(-3.35, 1.45)
		]:
			best_d = minf(best_d, p.distance_to(pt))
		return best_d
	for u in units:
		var hp_pos := Vector3(u.get("home_pos", Vector3.ZERO))
		best_d = minf(best_d, p.distance_to(Vector2(hp_pos.x, hp_pos.z)))
	return best_d


static func _create_option_a_grass_clump_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# 10 thinner, curved 3-segment blades (~45% of old 0.23..0.40m height -> ~0.105..0.185m)
	var blade_specs := [
		{"ang": 0.00, "r": 0.014, "h": 0.175, "w": 0.015, "bend": 0.072},
		{"ang": 0.64, "r": 0.036, "h": 0.132, "w": 0.013, "bend": 0.068},
		{"ang": 1.28, "r": 0.022, "h": 0.184, "w": 0.015, "bend": 0.088},
		{"ang": 1.92, "r": 0.044, "h": 0.112, "w": 0.012, "bend": 0.056},
		{"ang": 2.55, "r": 0.026, "h": 0.156, "w": 0.014, "bend": 0.076},
		{"ang": 3.18, "r": 0.046, "h": 0.124, "w": 0.013, "bend": 0.064},
		{"ang": 3.82, "r": 0.020, "h": 0.168, "w": 0.015, "bend": 0.084},
		{"ang": 4.46, "r": 0.040, "h": 0.108, "w": 0.012, "bend": 0.054},
		{"ang": 5.10, "r": 0.030, "h": 0.146, "w": 0.014, "bend": 0.072},
		{"ang": 5.72, "r": 0.048, "h": 0.138, "w": 0.013, "bend": 0.070},
	]
	for sp in blade_specs:
		var ang: float = sp["ang"]
		var off_r: float = sp["r"]
		var ox := cos(ang) * off_r
		var oz := sin(ang) * off_r
		var rot := ang + 0.58
		var dir_x := cos(rot)
		var dir_z := sin(rot)
		# Curve outward/sideways gracefully
		var arch_x := cos(ang)
		var arch_z := sin(ang)
		var bend: float = sp["bend"]

		var w0: float = sp["w"]
		var w1 := w0 * 0.72
		var w2 := w0 * 0.36
		var h3: float = sp["h"]
		var h1 := h3 * 0.36
		var h2 := h3 * 0.72

		var b1_off := 0.18 * bend
		var b2_off := 0.62 * bend
		var b3_off := 1.16 * bend

		var p0_l := Vector3(ox - dir_x * w0, -0.015, oz - dir_z * w0)
		var p0_r := Vector3(ox + dir_x * w0, -0.015, oz + dir_z * w0)
		var p1_l := Vector3(ox - dir_x * w1 + arch_x * b1_off, h1, oz - dir_z * w1 + arch_z * b1_off)
		var p1_r := Vector3(ox + dir_x * w1 + arch_x * b1_off, h1, oz + dir_z * w1 + arch_z * b1_off)
		var p2_l := Vector3(ox - dir_x * w2 + arch_x * b2_off, h2, oz - dir_z * w2 + arch_z * b2_off)
		var p2_r := Vector3(ox + dir_x * w2 + arch_x * b2_off, h2, oz + dir_z * w2 + arch_z * b2_off)
		var p3_tip := Vector3(ox + arch_x * b3_off, h3, oz + arch_z * b3_off)

		var n_base := Vector3(arch_x * 0.25, 1.0, arch_z * 0.25).normalized()
		var n_tip := Vector3(arch_x * 0.55, 0.85, arch_z * 0.55).normalized()
		_push_tri_uv(st, p0_l, p0_r, p1_r, Color(0.0, 0, 0, 1), Color(0.0, 0, 0, 1), Color(0.36, 0, 0, 1), n_base)
		_push_tri_uv(st, p0_l, p1_r, p1_l, Color(0.0, 0, 0, 1), Color(0.36, 0, 0, 1), Color(0.36, 0, 0, 1), n_base)
		_push_tri_uv(st, p1_l, p1_r, p2_r, Color(0.36, 0, 0, 1), Color(0.36, 0, 0, 1), Color(0.72, 0, 0, 1), n_base)
		_push_tri_uv(st, p1_l, p2_r, p2_l, Color(0.36, 0, 0, 1), Color(0.72, 0, 0, 1), Color(0.72, 0, 0, 1), n_base)
		_push_tri_uv(st, p2_l, p2_r, p3_tip, Color(0.72, 0, 0, 1), Color(0.72, 0, 0, 1), Color(1.0, 0, 0, 1), n_tip)

	return st.commit()


static func _make_option_a_grass_material() -> ShaderMaterial:
	var gmat := ShaderMaterial.new()
	gmat.shader = _get_option_a_grass_shader()
	gmat.set_shader_parameter("shade_dark", Color("#394B23"))
	gmat.set_shader_parameter("shade_moss", Color("#596D2B"))
	gmat.set_shader_parameter("shade_meadow", Color("#819439"))
	gmat.set_shader_parameter("shade_yellow_green", Color("#B2BA56"))
	gmat.set_shader_parameter("tip_bright_tint", Color("#D2DA77"))
	gmat.set_shader_parameter("root_shadow_tint", Color("#263416"))
	gmat.set_shader_parameter("wind_strength", 0.085)
	gmat.set_shader_parameter("wind_speed", 2.05)
	gmat.set_shader_parameter("crush_radius", 0.90)
	gmat.set_shader_parameter("fade_start", 17.5)
	gmat.set_shader_parameter("fade_end", 24.5)
	gmat.set_shader_parameter("backlit_strength", 0.68)
	return gmat


static func _attach_grass_actor_tracker(battle: BattleController, parent: Node3D, gmat: ShaderMaterial) -> void:
	var tracker := _BattleGrassActorTracker.new()
	tracker.name = "BattleGrassActorTracker"
	tracker.grass_mat = gmat
	for a in battle.allies:
		var n := a.get("node") as Node3D
		if n != null:
			tracker.actors.append(n)
	for e in battle.enemies:
		var n := e.get("node") as Node3D
		if n != null:
			tracker.actors.append(n)
	parent.add_child(tracker)


static func _build_option_a_grass(battle: BattleController, parent: Node3D) -> void:
	var gmat := _make_option_a_grass_material()
	var tuft_mesh := _create_option_a_grass_clump_mesh()
	var grid_n := 4
	var min_x := -13.6
	var max_x := 13.6
	var min_z := -12.6
	var max_z := 9.2
	var span_x := max_x - min_x
	var span_z := max_z - min_z

	var buckets_xf: Array[Array] = []
	var buckets_cd: Array[Array] = []
	for _i in range(grid_n * grid_n):
		buckets_xf.append([])
		buckets_cd.append([])

	var rng := RandomNumberGenerator.new()
	rng.seed = 20261120

	# Organic grass clumps with varying height tiers across visible meadow
	var step_m := 0.58
	var cols := int(span_x / step_m)
	var rows := int(span_z / step_m)
	var total_tufts := 0

	for rz in range(rows):
		for rx in range(cols):
			var cx := min_x + (float(rx) + 0.5) * step_m + rng.randf_range(-0.24, 0.24)
			var cz := min_z + (float(rz) + 0.5) * step_m + rng.randf_range(-0.24, 0.24)
			var road_z := -0.4 + sin(cx * 0.16) * 0.95
			if absf(cz - road_z) < 0.72:
				continue
			if cz < -0.5:
				var path_cx := sin((cz + 1.0) * 0.14) * 1.45 - 0.35
				if absf(cx - path_cx) < 0.75:
					continue

			var cy := battle.get_terrain_height(cx, cz)
			if cy > 1.25:
				continue

			# Macro clump height tier (tall/medium/low clump clusters)
			var tier_r := rng.randf()
			var clump_h_tier := 0.62 if tier_r < 0.26 else (0.90 if tier_r < 0.70 else 1.24)
			var clump_shade_bias := rng.randf()
			var in_core_meadow := absf(cx) < 9.5 and cz > -7.0 and cz < 6.4
			var sub_count := rng.randi_range(7, 10) if in_core_meadow else rng.randi_range(4, 6)

			for s_i in range(sub_count):
				var rad := rng.randf_range(0.02, 0.28) if s_i > 0 else 0.0
				var ang := rng.randf_range(0.0, TAU)
				var wx := cx + cos(ang) * rad
				var wz := cz + sin(ang) * rad
				if wx < min_x or wx > max_x or wz < min_z or wz > max_z:
					continue

				# Keep center dirt spine open; shoulder tapers naturally
				var rz_loc := -0.4 + sin(wx * 0.16) * 0.95
				var d_road := absf(wz - rz_loc)
				var road_scale := 1.0
				if d_road < 0.64:
					continue
				elif d_road < 1.20:
					road_scale = smoothstep_gd(0.64, 1.20, d_road)
					if rng.randf() > lerpf(0.28, 1.0, road_scale):
						continue

				var wy := battle.get_terrain_height(wx, wz)
				if wy > 1.18:
					continue

				# Short grass around all 6 combatants' standing positions so boots/feet never disappear!
				var u_dist := _nearest_unit_dist(battle, wx, wz)
				var stand_scale := 1.0
				if u_dist < 0.88:
					stand_scale = 0.22
				elif u_dist < 1.65:
					stand_scale = lerpf(0.22, 1.0, smoothstep_gd(0.88, 1.65, u_dist))

				# Shorten foreground grass in front of battle camera (z > 1.8 toward CAM_HOME_POS.z=11.25)
				var fg_scale := lerpf(1.0, 0.42, smoothstep_gd(1.6, 5.2, wz))
				var ridge_scale := 1.0 - smoothstep_gd(0.55, 1.18, wy)

				var h_final := clump_h_tier * rng.randf_range(0.72, 1.12) * road_scale * stand_scale * fg_scale * ridge_scale
				if h_final < 0.14:
					continue
				var sc_xz := rng.randf_range(0.76, 1.18) * lerpf(0.75, 1.0, stand_scale)
				var yaw := rng.randf_range(0.0, TAU)
				var basis := Basis(Vector3.UP, yaw).scaled(Vector3(sc_xz, h_final, sc_xz))

				var b_x := clampi(int((wx - min_x) / span_x * float(grid_n)), 0, grid_n - 1)
				var b_z := clampi(int((wz - min_z) / span_z * float(grid_n)), 0, grid_n - 1)
				var b_idx := b_z * grid_n + b_x
				buckets_xf[b_idx].append(Transform3D(basis, Vector3(wx, wy, wz)))
				var rand_tint := clampf(clump_shade_bias * 0.72 + rng.randf() * 0.28, 0.0, 1.0)
				buckets_cd[b_idx].append(Color(rand_tint, rng.randf(), h_final, 1.0))
				total_tufts += 1

	var grass_root := Node3D.new()
	grass_root.name = "BattleGrassOptionA"
	parent.add_child(grass_root)
	for b_idx in range(buckets_xf.size()):
		var list_xf: Array = buckets_xf[b_idx]
		var list_cd: Array = buckets_cd[b_idx]
		if list_xf.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = tuft_mesh
		mm.instance_count = list_xf.size()
		for i in range(list_xf.size()):
			mm.set_instance_transform(i, list_xf[i])
			mm.set_instance_custom_data(i, list_cd[i])

		var mmi := MultiMeshInstance3D.new()
		mmi.name = "OptionAChunk_%d" % b_idx
		mmi.multimesh = mm
		mmi.material_override = gmat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		grass_root.add_child(mmi)

	_attach_grass_actor_tracker(battle, grass_root, gmat)
	battle.set_meta(&"grass_tufts", total_tufts)


static func _build_option_b_sparse_grass(battle: BattleController, parent: Node3D) -> void:
	# FF9-style: painterly AI ground + only a few sparse small 3D tufts tucked beside boulders, trail edges & meadow pockets
	var gmat := _make_option_a_grass_material()
	var tuft_mesh := _create_option_a_grass_clump_mesh()

	var anchors := [
		Vector2(-4.85, 2.25), Vector2(-5.45, 1.35), Vector2(-6.05, 2.55),
		Vector2(4.95, 2.20), Vector2(5.55, 1.30), Vector2(6.05, 2.55),
		Vector2(-5.85, -1.35), Vector2(-6.90, -2.30),
		Vector2(5.85, -1.25), Vector2(6.95, -2.20),
		Vector2(-1.45, 2.45), Vector2(1.95, 2.75), Vector2(0.15, 2.95),
		Vector2(-3.20, 3.35), Vector2(3.10, 3.25),
		Vector2(-2.90, -3.55), Vector2(2.65, -3.75), Vector2(0.25, -4.15),
		Vector2(-6.80, -4.45), Vector2(6.85, -4.55),
		Vector2(-1.80, -1.75), Vector2(1.55, -1.45),
		Vector2(-4.40, 3.85), Vector2(4.50, 3.85),
		Vector2(2.25, 1.65), Vector2(2.85, 1.95),
		Vector2(3.35, 1.55), Vector2(-2.35, 1.75),
	]

	var rng := RandomNumberGenerator.new()
	rng.seed = 9092026
	var xf_list: Array[Transform3D] = []
	var cd_list: Array[Color] = []

	for a: Vector2 in anchors:
		var cluster_sz := rng.randi_range(6, 10)
		for _i in range(cluster_sz):
			var wx := a.x + rng.randf_range(-0.48, 0.48)
			var wz := a.y + rng.randf_range(-0.42, 0.42)
			if _nearest_unit_dist(battle, wx, wz) < 1.05:
				continue
			var wy := battle.get_terrain_height(wx, wz)
			var sc_xz := rng.randf_range(0.60, 0.90)
			var sc_y := rng.randf_range(0.45, 0.72)
			var yaw := rng.randf_range(0.0, TAU)
			xf_list.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(sc_xz, sc_y, sc_xz)), Vector3(wx, wy, wz)))
			cd_list.append(Color(rng.randf(), rng.randf(), sc_y, 1.0))

	if not xf_list.is_empty():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = tuft_mesh
		mm.instance_count = xf_list.size()
		for i in range(xf_list.size()):
			mm.set_instance_transform(i, xf_list[i])
			mm.set_instance_custom_data(i, cd_list[i])

		var mmi := MultiMeshInstance3D.new()
		mmi.name = "BattleGrassOptionBSparse"
		mmi.multimesh = mm
		mmi.material_override = gmat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mmi)

	_attach_grass_actor_tracker(battle, parent, gmat)
	battle.set_meta(&"grass_tufts", xf_list.size())


static func smoothstep_gd(e0: float, e1: float, x: float) -> float:
	var t := clampf((x - e0) / maxf(e1 - e0, 0.0001), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


static func _run_r7_preview_suite(battle: BattleController) -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
		DisplayServer.window_set_position(Vector2i(0, 0))
		DisplayServer.window_set_size(Vector2i(1920, 1080))
	battle.get_viewport().size = Vector2i(1920, 1080)

	var grass_mode := get_battle_grass_mode()
	var out_dir := ProjectSettings.globalize_path("res://../deliverables/round7_grass_options")
	var sc_dir := ProjectSettings.globalize_path("res://../scratch/battle_visual_fix")
	DirAccess.make_dir_recursive_absolute(out_dir)
	DirAccess.make_dir_recursive_absolute(sc_dir)
	_co_r7_preview(battle, grass_mode, out_dir, sc_dir)


static func _co_r7_preview(battle: BattleController, grass_mode: String, out_dir: String, sc_dir: String) -> void:
	for _i in range(20):
		await battle.get_tree().process_frame
	if battle.battle_cam != null:
		battle.battle_cam.fov = 44.5
		battle.battle_cam.global_position = Vector3(0.0, 2.85, 11.25)
		battle.battle_cam.look_at(Vector3(0.0, 0.10, 0.25), Vector3.UP)
	for _i in range(8):
		await battle.get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img_hud := battle.get_viewport().get_texture().get_image()
	if img_hud != null:
		img_hud.save_png(out_dir.path_join(grass_mode + "_battle_view.png"))
		if grass_mode == DEFAULT_BATTLE_GRASS_MODE:
			img_hud.save_png(out_dir.path_join("after_battle_view.png"))

	battle._set_combat_hud_panels_visible(false)
	for _i in range(6):
		await battle.get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img_nohud := battle.get_viewport().get_texture().get_image()
	if img_nohud != null:
		img_nohud.save_png(out_dir.path_join(grass_mode + "_battle_view_nohud.png"))
		if grass_mode == DEFAULT_BATTLE_GRASS_MODE:
			img_nohud.save_png(out_dir.path_join("after_battle_view_nohud.png"))

	if battle.battle_cam != null:
		battle.battle_cam.fov = 38.0
		battle.battle_cam.global_position = Vector3(1.95, 0.72, 3.25)
		battle.battle_cam.look_at(Vector3(2.95, 0.14, 0.35), Vector3.UP)
	for _i in range(10):
		await battle.get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img_close := battle.get_viewport().get_texture().get_image()
	if img_close != null:
		img_close.save_png(out_dir.path_join(grass_mode + "_grass_closeup.png"))
		if grass_mode == DEFAULT_BATTLE_GRASS_MODE:
			img_close.save_png(out_dir.path_join("after_grass_closeup.png"))

	# Reset camera home & HUD
	battle._set_combat_hud_panels_visible(true)
	if battle._cam_director != null:
		battle._cam_director.return_home(0.0)
	for _i in range(10):
		await battle.get_tree().process_frame

	# If default mode (now option_b) or option_a pass, also capture staggered multi-hit + "暴击" & 1.42x elemental normal battle view previews
	if grass_mode == "option_a" or grass_mode == DEFAULT_BATTLE_GRASS_MODE:
		battle._set_combat_hud_panels_visible(false)
		var sk_w: Dictionary = battle.enemies[2]
		var e_pos := (sk_w["node"] as Node3D).global_position
		battle.spawn_showcase_number(e_pos, "damage_enemy", 28, 0.0, 0)
		await battle.get_tree().create_timer(0.11).timeout
		battle.spawn_showcase_number(e_pos, "damage_enemy", 34, 0.0, 1)
		await battle.get_tree().create_timer(0.11).timeout
		battle.spawn_showcase_number(e_pos, "crit", 175, 0.0, 2)
		await battle.get_tree().create_timer(0.12).timeout
		await RenderingServer.frame_post_draw
		var img_num := battle.get_viewport().get_texture().get_image()
		if img_num != null:
			if grass_mode == "option_a":
				img_num.save_png(out_dir.path_join("preview_03_staggered_multihit_and_crit.png"))
			if grass_mode == DEFAULT_BATTLE_GRASS_MODE:
				img_num.save_png(out_dir.path_join("after_staggered_multihit_and_crit.png"))

		battle.clear_showcase_state()
		battle._set_combat_hud_panels_visible(false)
		for _i in range(4):
			await battle.get_tree().process_frame
		if battle._vfx_mgr != null:
			battle._vfx_mgr.spawn_magic_circle((battle.enemies[0]["node"] as Node3D).global_position, "wind", 1.15, 1.15)
			battle._vfx_mgr.spawn_elemental_hit("wind", (battle.enemies[0]["node"] as Node3D).global_position)
			battle._vfx_mgr.spawn_magic_circle((battle.enemies[2]["node"] as Node3D).global_position, "fire", 1.15, 1.15)
			battle._vfx_mgr.spawn_elemental_hit("fire", (battle.enemies[2]["node"] as Node3D).global_position)
			battle._vfx_mgr.spawn_elemental_hit("lightning", (battle.enemies[1]["node"] as Node3D).global_position)
		await battle.get_tree().create_timer(0.24).timeout
		await RenderingServer.frame_post_draw
		var img_vfx := battle.get_viewport().get_texture().get_image()
		if img_vfx != null:
			if grass_mode == "option_a":
				img_vfx.save_png(out_dir.path_join("preview_04_elemental_vfx_142x.png"))
			if grass_mode == DEFAULT_BATTLE_GRASS_MODE:
				img_vfx.save_png(out_dir.path_join("after_elemental_vfx_142x.png"))

		battle.clear_showcase_state()
		battle._set_combat_hud_panels_visible(true)
		for _i in range(6):
			await battle.get_tree().process_frame

	var perf := {}
	perf["grass_tufts"] = int(battle.get_meta(&"grass_tufts", 0))
	perf["idle"] = await _profile_window(battle, "idle", 2.5, Callable())
	perf["aren_attack"] = await _profile_combat_call(battle, "aren", "attack", 2)
	perf["aren_skill"] = await _profile_combat_call(battle, "aren", "skill", 1)
	perf["baron_skill"] = await _profile_combat_call(battle, "baron", "skill", 2)
	perf["lina_heal"] = await _profile_combat_call(battle, "lina", "skill", 0)
	perf["limit_break"] = await _profile_combat_call(battle, "aren", "limit", 0)

	var perf_str := JSON.stringify(perf, "\t")
	var f := FileAccess.open(sc_dir.path_join("perf_%s.json" % grass_mode), FileAccess.WRITE)
	if f != null:
		f.store_string(perf_str)
		f.close()
	if grass_mode == DEFAULT_BATTLE_GRASS_MODE:
		var fa := FileAccess.open(sc_dir.path_join("perf_final_after.json"), FileAccess.WRITE)
		if fa != null:
			fa.store_string(perf_str)
			fa.close()
	print("[R7-PREVIEW-PERF-", grass_mode.to_upper(), "] ", JSON.stringify(perf))
	battle.get_tree().quit(0)


static func _run_r7_before_capture_and_profile(battle: BattleController) -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
		DisplayServer.window_set_position(Vector2i(0, 0))
		DisplayServer.window_set_size(Vector2i(1920, 1080))
	battle.get_viewport().size = Vector2i(1920, 1080)

	var out_dir := ProjectSettings.globalize_path("res://../deliverables/round7_grass_options")
	var sc_dir := ProjectSettings.globalize_path("res://../scratch/battle_visual_fix")
	DirAccess.make_dir_recursive_absolute(out_dir)
	DirAccess.make_dir_recursive_absolute(sc_dir)

	var runner := Node.new()
	runner.name = "R7BeforeRunner"
	battle.add_child(runner)
	_co_r7_before(battle, out_dir, sc_dir)


static func _co_r7_before(battle: BattleController, out_dir: String, sc_dir: String) -> void:
	for _i in range(18):
		await battle.get_tree().process_frame
	if battle.battle_cam != null:
		battle.battle_cam.fov = 44.5
		battle.battle_cam.global_position = Vector3(0.0, 2.85, 11.25)
		battle.battle_cam.look_at(Vector3(0.0, 0.10, 0.25), Vector3.UP)
	for _i in range(8):
		await battle.get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img_hud := battle.get_viewport().get_texture().get_image()
	if img_hud != null:
		img_hud.save_png(out_dir.path_join("before_battle_view.png"))

	battle._set_combat_hud_panels_visible(false)
	for _i in range(6):
		await battle.get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img_nohud := battle.get_viewport().get_texture().get_image()
	if img_nohud != null:
		img_nohud.save_png(out_dir.path_join("before_battle_view_nohud.png"))

	if battle.battle_cam != null:
		battle.battle_cam.fov = 38.0
		battle.battle_cam.global_position = Vector3(1.95, 0.72, 3.25)
		battle.battle_cam.look_at(Vector3(2.95, 0.14, 0.35), Vector3.UP)
	for _i in range(10):
		await battle.get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img_close := battle.get_viewport().get_texture().get_image()
	if img_close != null:
		img_close.save_png(out_dir.path_join("before_grass_closeup.png"))

	# Reset camera home and restore HUD for real combat profiling
	battle._set_combat_hud_panels_visible(true)
	if battle._cam_director != null:
		battle._cam_director.return_home(0.0)
	for _i in range(10):
		await battle.get_tree().process_frame

	var perf := {}
	perf["idle"] = await _profile_window(battle, "idle", 2.5, Callable())
	perf["aren_attack"] = await _profile_combat_call(battle, "aren", "attack", 2)
	perf["aren_skill"] = await _profile_combat_call(battle, "aren", "skill", 1)
	perf["baron_skill"] = await _profile_combat_call(battle, "baron", "skill", 2)
	perf["lina_heal"] = await _profile_combat_call(battle, "lina", "skill", 0)
	perf["limit_break"] = await _profile_combat_call(battle, "aren", "limit", 0)

	var f := FileAccess.open(sc_dir.path_join("perf_before.json"), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(perf, "\t"))
		f.close()
	print("[R7-BEFORE-PERF] ", JSON.stringify(perf))
	battle.get_tree().quit(0)


static func _profile_window(battle: BattleController, _label: String, dur_sec: float, _cb: Callable) -> Dictionary:
	var min_fps := 99999.0
	var max_fps := 0.0
	var max_dt_ms := 0.0
	var frames := 0
	var sum_dc := 0.0
	var sum_pr := 0.0
	var t0 := Time.get_ticks_usec()
	var prev := t0
	while float(Time.get_ticks_usec() - t0) < dur_sec * 1_000_000.0:
		await battle.get_tree().process_frame
		var now := Time.get_ticks_usec()
		var dt := float(now - prev) / 1_000_000.0
		prev = now
		if frames > 1 and dt > 0.0001 and Engine.time_scale > 0.9:
			var inst := 1.0 / dt
			min_fps = minf(min_fps, inst)
			max_fps = maxf(max_fps, inst)
			max_dt_ms = maxf(max_dt_ms, dt * 1000.0)
		frames += 1
		sum_dc += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		sum_pr += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	var tot_s := maxf(0.01, float(Time.get_ticks_usec() - t0) / 1_000_000.0)
	return {
		"min_fps": snappedf(min_fps if min_fps < 90000.0 else 0.0, 0.1),
		"avg_fps": snappedf(float(frames) / tot_s, 0.1),
		"max_fps": snappedf(max_fps, 0.1),
		"max_dt_ms": snappedf(max_dt_ms, 0.2),
		"frames": frames,
		"draw_calls": int(round(sum_dc / max(1, frames))),
		"primitives": int(round(sum_pr / max(1, frames))),
	}


static func _profile_combat_call(battle: BattleController, uid: String, kind: String, enemy_idx: int) -> Dictionary:
	var hero := battle._find_ally_by_uid(uid)
	for e in battle.enemies:
		e["hp"] = maxi(int(e["hp"]), 400) if kind != "limit" else 120
	for a in battle.allies:
		a["hp"] = int(a["max_hp"]) - 20
		a["mp"] = int(a["max_mp"])
	battle.active_unit = hero
	battle.action_busy = false
	battle.battle_over = false
	battle.awaiting_player_input = true
	if kind == "limit":
		var gs := battle.get_node_or_null("/root/GameState")
		if gs != null:
			gs.set("limit_gauge", 100.0)
		battle.execute_limit_break()
	elif kind == "skill":
		battle.execute_ally_skill(enemy_idx)
	else:
		battle.execute_ally_attack(enemy_idx)

	var vp := battle.get_viewport()
	var debug_spikes := "--debug-perf-spikes" in OS.get_cmdline_user_args()
	if debug_spikes and vp != null:
		RenderingServer.viewport_set_measure_render_time(vp.get_viewport_rid(), true)
	var min_fps := 99999.0
	var min_raw_fps := 99999.0
	var max_dt_ms := 0.0
	var frames := 0
	var sum_dc := 0.0
	var sum_pr := 0.0
	var t0 := Time.get_ticks_usec()
	var prev := t0
	var saw_busy := false
	while float(Time.get_ticks_usec() - t0) < 6.0 * 1_000_000.0:
		await battle.get_tree().process_frame
		var now := Time.get_ticks_usec()
		var dt := float(now - prev) / 1_000_000.0
		prev = now
		if battle.action_busy:
			saw_busy = true
		if frames > 1 and dt > 0.0001:
			var inst := 1.0 / dt
			min_raw_fps = minf(min_raw_fps, inst)
			if debug_spikes and dt > 0.0085:
				var cpu_ms := snappedf(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, 0.2)
				var r_cpu := snappedf(RenderingServer.viewport_get_measured_render_time_cpu(vp.get_viewport_rid()), 0.2) if vp != null else -1.0
				var r_gpu := snappedf(RenderingServer.viewport_get_measured_render_time_gpu(vp.get_viewport_rid()), 0.2) if vp != null else -1.0
				print("[PERF-SPIKE] ", uid, "_", kind, " f=", frames, " t_ms=", snappedf(float(now - t0) * 0.001, 0.1), " dt_ms=", snappedf(dt * 1000.0, 0.2), " cpu_ms=", cpu_ms, " r_cpu=", r_cpu, " r_gpu=", r_gpu, " ts=", Engine.time_scale, " busy=", battle.action_busy, " active=", str(battle.active_unit.get("uid", "")))
			if Engine.time_scale > 0.9:
				min_fps = minf(min_fps, inst)
				max_dt_ms = maxf(max_dt_ms, dt * 1000.0)
		frames += 1
		sum_dc += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		sum_pr += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
		if saw_busy and not battle.action_busy and battle._dissolve_pending_count == 0 and Engine.time_scale > 0.9:
			break
	var tot_s := maxf(0.01, float(Time.get_ticks_usec() - t0) / 1_000_000.0)
	return {
		"min_fps": snappedf(min_fps if min_fps < 90000.0 else 0.0, 0.1),
		"min_raw_fps": snappedf(min_raw_fps if min_raw_fps < 90000.0 else 0.0, 0.1),
		"avg_fps": snappedf(float(frames) / tot_s, 0.1),
		"max_dt_ms": snappedf(max_dt_ms, 0.2),
		"frames": frames,
		"draw_calls": int(round(sum_dc / max(1, frames))),
		"primitives": int(round(sum_pr / max(1, frames))),
	}
