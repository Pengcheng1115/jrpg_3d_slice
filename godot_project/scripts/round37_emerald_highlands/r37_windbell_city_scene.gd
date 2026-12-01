extends R36WindbellCityScene
class_name R37WindbellCityScene

## Round 37 Windchime Emerald Valley & Cloudcliff Highlands Expansion Scene.
## Supported CLI user args (`-- <args>`):
##   --r37-mode=play              Interactive 4-tier city + harbor + R36 outskirts + R37 Emerald Highlands (default)
##   --r37-mode=capture_showcase  Capture 15 x 1920x1080 real-GPU R37 showcase panels (`11` composed in Python)
##   --r37-mode=verify_gate       Run strict R37 1080p RTX 3060 GPU hard gates (`real_play_gate_r37.json`)
##   --r37-mode=g4_only           Run R37 real-play + Highlands + heavy-VFX combat frame-time gate only

const R37_MATS_SCRIPT_PATH: String = "res://scripts/round37_emerald_highlands/r37_materials.gd"
const R37_RIG_SCRIPT_PATH: String = "res://scripts/round37_emerald_highlands/r37_lighting_rig.gd"
const R37_HIGHLANDS_SCRIPT_PATH: String = "res://scripts/round37_emerald_highlands/r37_highlands_builder.gd"
const R37_RPG_STATE_SCRIPT_PATH: String = "res://scripts/round37_emerald_highlands/r37_rpg_state.gd"
const R37_HUD_SCRIPT_PATH: String = "res://scripts/round37_emerald_highlands/r37_ui_hud.gd"
const R37_MONSTER_SCRIPT_PATH: String = "res://scripts/round37_emerald_highlands/r37_highlands_monster_manager.gd"
const R37_COMBAT_ENGINE_SCRIPT_PATH: String = "res://scripts/round37_emerald_highlands/r37_combat_engine.gd"

const R37_HIGHLAND_SPECIES: Array[String] = ["mon_boar", "mon_wind_hawk", "mon_cliff_golem"]

var _r37_highlands_chest_ids: Array[String] = []
var _r37_last_minimap_domain: int = -1
var _r37_campfire_rest_count: int = 0


func _ready() -> void:
	_parse_args()
	_contract = _load_contract()
	DisplayServer.window_set_title("晨风镇物语 · Round 37 风鸣翠谷与云崖高地扩展")

	if DisplayServer.get_name() != "headless":
		if _mode in ["capture_showcase", "verify_gate", "g4_only"]:
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_size(Vector2i(1920, 1080))
			DisplayServer.window_set_position(Vector2i(0, 0))
			get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
			get_window().size = Vector2i(1920, 1080)

	_build_city()
	await _run_r37_boot_frame0_prewarm()

	match _mode:
		"capture_showcase":
			await _run_capture_showcase()
		"verify_gate":
			await _run_verify_gate()
		"g4_only":
			await _run_g4_only()
		_:
			_set_playable_active(true, true)
			await _wait_frames(18, 6)
			var pb_play: Node3D = get_node_or_null("R33Frame0ShaderPrebind") as Node3D
			if pb_play != null and is_instance_valid(pb_play):
				pb_play.visible = false
				pb_play.queue_free()


func _parse_args() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--r37-mode="):
			_mode = a.split("=", true, 1)[1].strip_edges()
		elif a.begins_with("--r36-mode="):
			_mode = a.split("=", true, 1)[1].strip_edges()
		elif a.begins_with("--r35-mode="):
			_mode = a.split("=", true, 1)[1].strip_edges()
		elif a.begins_with("--r34-mode="):
			_mode = a.split("=", true, 1)[1].strip_edges()
		elif a.begins_with("--mode="):
			_mode = a.split("=", true, 1)[1].strip_edges()


func _load_contract() -> Dictionary:
	var c: Dictionary = super._load_contract().duplicate(true)
	c["world_bounds"] = {
		"min_x": -120.0,
		"max_x": 120.0,
		"min_z": -464.0,
		"max_z": 128.0,
	}
	var mb: Dictionary = (c.get("minimap_bounds", {}) as Dictionary).duplicate(true)
	mb["outskirts_min_z"] = -458.0
	c["minimap_bounds"] = mb
	return c


func _index_buildings_and_chests() -> void:
	super._index_buildings_and_chests()
	_r37_highlands_chest_ids.clear()
	var filtered_osk: Array[String] = []
	for cid: String in _outskirts_chest_ids:
		if cid.begins_with("r37_chest_"):
			_r37_highlands_chest_ids.append(cid)
		else:
			filtered_osk.append(cid)
	_outskirts_chest_ids = filtered_osk


func _build_city() -> void:
	kit_script = ResourceLoader.load(R34_KIT_SCRIPT_PATH) as GDScript
	var mats_scr: GDScript = ResourceLoader.load(R37_MATS_SCRIPT_PATH) as GDScript
	if mats_scr == null:
		mats_scr = ResourceLoader.load(R36_MATS_SCRIPT_PATH) as GDScript
	if mats_scr != null:
		mats = mats_scr.new()

	lighting_rig = _inst_script_with_fallback(R37_RIG_SCRIPT_PATH, R36_RIG_SCRIPT_PATH, "R37LightingRig") as Node3D
	if lighting_rig != null:
		add_child(lighting_rig)
		if lighting_rig.has_method("setup_rig"):
			lighting_rig.call("setup_rig", hero_cam, mats)
		_disable_multimesh_interp(lighting_rig)
		var bird_init: Node3D = lighting_rig.get("_bird_mmi") as Node3D
		if bird_init != null and is_instance_valid(bird_init):
			bird_init.position.y += 16.0

	_world_root = Node3D.new()
	_world_root.name = "WorldRoot"
	add_child(_world_root)

	_exterior_root = Node3D.new()
	_exterior_root.name = "ExteriorTownRoot"
	_world_root.add_child(_exterior_root)

	_actors_root = Node3D.new()
	_actors_root.name = "ActorsRoot"
	add_child(_actors_root)

	var chunk_sz: float = maxf(120.0, float(_contract.get("batch_chunk_size_m", 120.0)))
	if mats != null and mats.has_method("begin_batch"):
		mats.call("begin_batch", _exterior_root, chunk_sz)

	terrain_builder = _inst_script(R34_TERRAIN_SCRIPT_PATH, "R34TieredTerrainBuilder") as Node
	if terrain_builder != null:
		_exterior_root.add_child(terrain_builder)
		if terrain_builder.has_method("setup"):
			terrain_builder.call("setup", _exterior_root, mats, _contract)
		if terrain_builder.has_method("build_all"):
			terrain_builder.call("build_all")
		elif terrain_builder.has_method("build"):
			terrain_builder.call("build", _exterior_root, mats, _contract)

	harbor_market_builder = _inst_script(R34_HARBOR_SCRIPT_PATH, "R34HarborMarketBuilder") as Node
	if harbor_market_builder != null:
		_exterior_root.add_child(harbor_market_builder)
		if harbor_market_builder.has_method("setup"):
			harbor_market_builder.call("setup", _exterior_root, mats, _contract)
		if harbor_market_builder.has_method("build_all"):
			harbor_market_builder.call("build_all")

	outskirts_builder = _inst_script_with_fallback(R37_HIGHLANDS_SCRIPT_PATH, R36_OUTSKIRTS_SCRIPT_PATH, "R37HighlandsBuilder") as Node
	if outskirts_builder != null:
		_exterior_root.add_child(outskirts_builder)
		if outskirts_builder.has_method("setup"):
			outskirts_builder.call("setup", _exterior_root, mats, _contract)
		if outskirts_builder.has_method("build_all"):
			outskirts_builder.call("build_all")

	mid_builder = _inst_script(R34_MID_SCRIPT_PATH, "R33MidInteriorsBuilder") as Node
	if mid_builder != null:
		_exterior_root.add_child(mid_builder)
		if mid_builder.has_method("setup"):
			mid_builder.call("setup", _exterior_root, mats, _contract)
		if mid_builder.has_method("build_all"):
			mid_builder.call("build_all")

	upper_builder = _inst_script(R34_UPPER_SCRIPT_PATH, "R33UpperInteriorsBuilder") as Node
	if upper_builder != null:
		_exterior_root.add_child(upper_builder)
		if upper_builder.has_method("setup"):
			upper_builder.call("setup", _exterior_root, mats, _contract)
		if upper_builder.has_method("build_all"):
			upper_builder.call("build_all")

	_cache_step_animation_arg_counts()
	_index_buildings_and_chests()
	_index_and_prepare_attached_skybridges()
	_prepare_foliage_no_batch(_exterior_root)

	if _mode == "verify_gate":
		_set_all_buildings_full_visibility_for_audit(true)
		if outskirts_builder != null and outskirts_builder.has_method("update_distance_culling"):
			outskirts_builder.call("update_distance_culling", Vector3(0.0, 14.0, -340.0))
		_pre_batch_audit_items_cache = _collect_builder_audit_items()
		var pre_meshes: Array[Dictionary] = _collect_pre_batch_meshes(_world_root)
		_pre_batch_door_tex_hits = _scan_pre_batch_door_oak_arched(_world_root)
		_pre_batch_wall_stretch_hits = _scan_wall_stretch_nodes()
		_pre_batch_audit_cache = _run_pre_batch_stairs_and_zfight_v2(_world_root, pre_meshes)
		_pre_batch_col_cands = _build_collision_candidates(pre_meshes)

	if mats != null and mats.has_method("flush_batch"):
		var fb: Variant = mats.call("flush_batch")
		if fb is Dictionary:
			_batch_stats = fb as Dictionary
			print("[R37 BATCH] %s" % JSON.stringify(_batch_stats))

	_batch_static_foliage_to_multimesh(_exterior_root)
	_disable_tiny_interior_prop_shadows_in_buildings()
	_batch_per_building_cutaway_groups()
	_batch_attached_skybridges()
	_enforce_zero_dither_culling(_world_root)
	_disable_multimesh_interp(_world_root)
	_setup_terrain_occlusion_culling()

	if not _contract.has("default_spawn"):
		_contract["default_spawn"] = {"pos": [2.8, 18.0, 44.5], "yaw": 180.0, "cam_yaw": 0.0}

	var rpg_scr: GDScript = ResourceLoader.load(R37_RPG_STATE_SCRIPT_PATH) as GDScript
	if rpg_scr == null:
		rpg_scr = ResourceLoader.load(R35_RPG_STATE_SCRIPT_PATH) as GDScript
	if rpg_scr != null:
		rpg_state = rpg_scr.new() as R35RPGState
		if rpg_state != null:
			rpg_state.name = "R37RPGState"
			add_child(rpg_state)
			rpg_state.setup()

	var theme_scr: GDScript = ResourceLoader.load(R35_UI_THEME_SCRIPT_PATH) as GDScript
	if theme_scr != null:
		var th_v: Variant = theme_scr.new()
		if th_v is RefCounted:
			ui_theme = th_v as RefCounted

	player_ctrl = _inst_script_with_fallback(R36_PLAYER_SCRIPT_PATH, R35_PLAYER_SCRIPT_PATH, "R36PlayerController") as R30PlayerController
	if player_ctrl != null:
		_actors_root.add_child(player_ctrl)
		player_ctrl.setup(_actors_root, mats, lighting_rig, _contract)
		player_ctrl.set("force_3d_on_combat", false)
		_sync_party_visuals_from_state()

	ui_hud = _inst_script_with_fallback(R37_HUD_SCRIPT_PATH, R36_HUD_SCRIPT_PATH, "R37UIHud") as R30UIHud
	if ui_hud != null:
		add_child(ui_hud)

	interaction_mgr = R26InteractionManager.new()
	interaction_mgr.name = "R26InteractionManager"
	_actors_root.add_child(interaction_mgr)
	interaction_mgr.setup(_actors_root, mats, player_ctrl, {
		"tier0": upper_builder,
		"tier1": harbor_market_builder,
		"tier2": terrain_builder,
		"tavern": mid_builder,
		"tier3": outskirts_builder,
	}, ui_hud)
	interaction_mgr.elevator_call_anchors.clear()
	_index_space_scoped_interactions()

	if player_ctrl != null:
		player_ctrl.bind_ui_hud(ui_hud)
		if interaction_mgr != null and player_ctrl.is_connected("interact_pressed", Callable(interaction_mgr, "_on_interact_pressed")):
			player_ctrl.disconnect("interact_pressed", Callable(interaction_mgr, "_on_interact_pressed"))
		if interaction_mgr != null and player_ctrl.is_connected("bag_pressed", Callable(interaction_mgr, "_on_bag_pressed")):
			player_ctrl.disconnect("bag_pressed", Callable(interaction_mgr, "_on_bag_pressed"))
		if not player_ctrl.is_connected("interact_pressed", Callable(self, "_on_scene_interact_pressed")):
			player_ctrl.connect("interact_pressed", Callable(self, "_on_scene_interact_pressed"))
		if not player_ctrl.is_connected("bag_pressed", Callable(self, "_on_r35_bag_pressed")):
			player_ctrl.connect("bag_pressed", Callable(self, "_on_r35_bag_pressed"))
		if player_ctrl.has_signal("camera_mode_changed") and not player_ctrl.is_connected("camera_mode_changed", Callable(self, "_on_camera_mode_changed")):
			player_ctrl.connect("camera_mode_changed", Callable(self, "_on_camera_mode_changed"))

	if ui_hud != null and interaction_mgr != null:
		if ui_hud.is_connected("bag_requested", Callable(interaction_mgr, "_on_bag_pressed")):
			ui_hud.disconnect("bag_requested", Callable(interaction_mgr, "_on_bag_pressed"))
		if ui_hud.has_signal("bag_requested") and not ui_hud.is_connected("bag_requested", Callable(self, "_on_r35_bag_pressed")):
			ui_hud.connect("bag_requested", Callable(self, "_on_r35_bag_pressed"))

	monster_mgr = _inst_script_with_fallback(R37_MONSTER_SCRIPT_PATH, R36_MONSTER_SCRIPT_PATH, "R37HighlandsMonsterManager") as Node
	if monster_mgr != null:
		_actors_root.add_child(monster_mgr)
		monster_mgr.set("r35_live_combat_bridge", true)
		if monster_mgr.has_method("setup"):
			monster_mgr.call("setup", _actors_root, mats, player_ctrl, outskirts_builder, ui_hud)
		if monster_mgr.has_signal("encounter_triggered") and not monster_mgr.is_connected("encounter_triggered", Callable(self, "_on_monster_encounter_triggered")):
			monster_mgr.connect("encounter_triggered", Callable(self, "_on_monster_encounter_triggered"))

	var vfx_scr: GDScript = ResourceLoader.load(R36_COMBAT_VFX_SCRIPT_PATH) as GDScript if ResourceLoader.exists(R36_COMBAT_VFX_SCRIPT_PATH) else null
	if vfx_scr == null:
		vfx_scr = ResourceLoader.load(R35_COMBAT_VFX_SCRIPT_PATH) as GDScript
	if vfx_scr != null:
		combat_vfx = vfx_scr.new() as R35CombatVfx
		if combat_vfx != null:
			combat_vfx.name = "R37CombatVfx"
			combat_vfx.setup(_world_root)
			combat_vfx.visible = false

	var eng_scr: GDScript = ResourceLoader.load(R37_COMBAT_ENGINE_SCRIPT_PATH) as GDScript if ResourceLoader.exists(R37_COMBAT_ENGINE_SCRIPT_PATH) else null
	if eng_scr == null:
		eng_scr = ResourceLoader.load(R36_COMBAT_ENGINE_SCRIPT_PATH) as GDScript
	if eng_scr != null:
		combat_engine = eng_scr.new() as R35CombatEngine
		if combat_engine != null:
			combat_engine.name = "R37CombatEngine"
			add_child(combat_engine)
			combat_engine.setup(rpg_state, player_ctrl, combat_vfx, _world_root)
			if combat_engine.has_method("set_monster_manager") and monster_mgr != null:
				combat_engine.call("set_monster_manager", monster_mgr)
			_connect_combat_engine_signals()

	var gm_scr: GDScript = ResourceLoader.load(R35_GROWTH_MENU_SCRIPT_PATH) as GDScript
	if gm_scr != null:
		growth_menu_ui = gm_scr.new() as CanvasLayer
		if growth_menu_ui != null:
			growth_menu_ui.name = "R35GrowthMenuUI"
			add_child(growth_menu_ui)
			if growth_menu_ui.has_method("setup"):
				growth_menu_ui.call("setup", rpg_state, ui_theme)
			_connect_growth_menu_signals()
			growth_menu_ui.set_process(false)

	var ts_scr: GDScript = ResourceLoader.load(R35_TOWN_SERVICES_SCRIPT_PATH) as GDScript
	if ts_scr != null:
		town_services_ui = ts_scr.new() as CanvasLayer
		if town_services_ui != null:
			town_services_ui.name = "R35TownServicesUI"
			add_child(town_services_ui)
			if town_services_ui.has_method("setup"):
				town_services_ui.call("setup", rpg_state, ui_theme)
			_connect_town_services_signals()
			town_services_ui.set_process(false)

	_connect_rpg_state_signals()
	_bind_r35_hud()

	_strengthen_actor_contact_shadows(_actors_root)
	_setup_minimap_viewport_cache()
	_init_exterior_light_cache()
	_step_seamless_buildings_and_chests(0.0, true)
	_prebind_frame0_pipelines()


func _prebind_frame0_pipelines() -> void:
	super._prebind_frame0_pipelines()
	var pb: Node3D = get_node_or_null("R33Frame0ShaderPrebind") as Node3D
	if pb == null or mats == null:
		return
	var r37_mats: Array[Material] = []
	for sp_k: String in R37_HIGHLAND_SPECIES:
		if mats.has_method("get_char_sheet_texture"):
			var stex: Texture2D = mats.call("get_char_sheet_texture", sp_k) as Texture2D
			if stex != null and mats.has_method("get_battle_sprite_mat"):
				var bmat: ShaderMaterial = mats.call("get_battle_sprite_mat", stex) as ShaderMaterial
				if bmat != null:
					r37_mats.append(bmat)
	if mats.has_method("get_highlands_flower_blades_3d_mat"):
		for v_name: String in ["amber", "sky", "meadow"]:
			var fm: ShaderMaterial = mats.call("get_highlands_flower_blades_3d_mat", v_name) as ShaderMaterial
			if fm != null:
				r37_mats.append(fm)
	if outskirts_builder != null:
		var hl_seen: Dictionary = {}
		for rm: Material in r37_mats:
			hl_seen[rm.get_rid().get_id()] = true
		var hl_stack: Array[Node] = []
		for zname: String in [
			"Zone6_TwinCanyonAndOutpost",
			"Zone7_EmeraldCascadeAndPool",
			"Zone8_SunsetAmberTerracesAndWindmill",
			"Zone9_CloudcliffWindbellAltar",
		]:
			var zn: Node = outskirts_builder.find_child(zname, true, false)
			if zn != null:
				hl_stack.append(zn)
		while not hl_stack.is_empty():
			var cur_n: Node = hl_stack.pop_back() as Node
			for ch_n: Node in cur_n.get_children():
				hl_stack.append(ch_n)
			if cur_n is MeshInstance3D:
				var cmi: MeshInstance3D = cur_n as MeshInstance3D
				if cmi.material_override != null and not hl_seen.has(cmi.material_override.get_rid().get_id()):
					hl_seen[cmi.material_override.get_rid().get_id()] = true
					r37_mats.append(cmi.material_override)
				if cmi.mesh != null:
					for si_hl: int in range(cmi.mesh.get_surface_count()):
						var sm_hl: Material = cmi.mesh.surface_get_material(si_hl)
						if sm_hl != null and not hl_seen.has(sm_hl.get_rid().get_id()):
							hl_seen[sm_hl.get_rid().get_id()] = true
							r37_mats.append(sm_hl)
	if r37_mats.is_empty():
		return

	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	st.set_tangent(Plane(1.0, 0.0, 0.0, 1.0))
	st.set_color(Color.WHITE)
	st.set_uv(Vector2(0.0, 1.0))
	st.set_uv2(Vector2(0.0, 1.0))
	st.add_vertex(Vector3(-0.001, 0.0, 0.0))
	st.set_normal(Vector3.UP)
	st.set_tangent(Plane(1.0, 0.0, 0.0, 1.0))
	st.set_color(Color.WHITE)
	st.set_uv(Vector2(1.0, 1.0))
	st.set_uv2(Vector2(1.0, 1.0))
	st.add_vertex(Vector3(0.001, 0.0, 0.0))
	st.set_normal(Vector3.UP)
	st.set_tangent(Plane(1.0, 0.0, 0.0, 1.0))
	st.set_color(Color.WHITE)
	st.set_uv(Vector2(0.5, 0.0))
	st.set_uv2(Vector2(0.5, 0.0))
	st.add_vertex(Vector3(0.0, 0.002, 0.0))
	var micro: ArrayMesh = st.commit()
	var surf_arr: Array = micro.surface_get_arrays(0)

	var st_vnu: SurfaceTool = SurfaceTool.new()
	st_vnu.begin(Mesh.PRIMITIVE_TRIANGLES)
	st_vnu.set_normal(Vector3.UP)
	st_vnu.set_uv(Vector2(0.0, 1.0))
	st_vnu.add_vertex(Vector3(-0.001, 0.0, 0.0))
	st_vnu.set_normal(Vector3.UP)
	st_vnu.set_uv(Vector2(1.0, 1.0))
	st_vnu.add_vertex(Vector3(0.001, 0.0, 0.0))
	st_vnu.set_normal(Vector3.UP)
	st_vnu.set_uv(Vector2(0.5, 0.0))
	st_vnu.add_vertex(Vector3(0.0, 0.002, 0.0))
	var micro_vnu: ArrayMesh = st_vnu.commit()
	var vnu_arr: Array = micro_vnu.surface_get_arrays(0)

	var comb: ArrayMesh = ArrayMesh.new()
	var comb_vnu: ArrayMesh = ArrayMesh.new()
	for mi_i: int in range(r37_mats.size()):
		comb.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surf_arr)
		comb.surface_set_material(mi_i, r37_mats[mi_i])
		comb_vnu.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, vnu_arr)
		comb_vnu.surface_set_material(mi_i, r37_mats[mi_i])
	var r37_mi: MeshInstance3D = MeshInstance3D.new()
	r37_mi.name = "PrebindR37Assets"
	r37_mi.mesh = comb
	r37_mi.custom_aabb = AABB(Vector3(-0.5, -0.5, -0.5), Vector3(1.0, 1.0, 1.0))
	r37_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	r37_mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	pb.add_child(r37_mi)
	var r37_vnu_mi: MeshInstance3D = MeshInstance3D.new()
	r37_vnu_mi.name = "PrebindR37AssetsVNU"
	r37_vnu_mi.mesh = comb_vnu
	r37_vnu_mi.custom_aabb = AABB(Vector3(-0.5, -0.5, -0.5), Vector3(1.0, 1.0, 1.0))
	r37_vnu_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	r37_vnu_mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	pb.add_child(r37_vnu_mi)


func _run_r37_boot_frame0_prewarm() -> void:
	await _run_r36_boot_frame0_prewarm()
	if ui_hud != null and ui_hud.has_method("set_chest_progress"):
		ui_hud.call("set_chest_progress", _count_opened_chests(), _chests.size())


func _tick_minimap_viewport_cache(dt: float, force: bool = false) -> void:
	if ui_hud != null and ui_hud.get("_minimap_arrow_overlay") != null:
		if _minimap_vp != null and _minimap_wrap_ref != null and _minimap_canvas_ref != null:
			var ppos_m: Vector3 = player_ctrl.player_body.global_position if (player_ctrl != null and player_ctrl.player_body != null) else Vector3.ZERO
			var dom_id: int = 2 if ppos_m.z <= -290.5 else (1 if ppos_m.z <= -105.0 else 0)
			if dom_id != _r37_last_minimap_domain:
				_r37_last_minimap_domain = dom_id
				super._tick_minimap_viewport_cache(dt, true)
				return
	super._tick_minimap_viewport_cache(dt, force)


func _process(dt: float) -> void:
	super._process(dt)
	if player_ctrl != null and player_ctrl.player_body != null:
		var ppos: Vector3 = player_ctrl.player_body.global_position
		var dom_id: int = 2 if ppos.z <= -290.5 else (1 if ppos.z <= -105.0 else 0)
		if dom_id != _r37_last_minimap_domain:
			_r37_last_minimap_domain = dom_id
			if dom_id >= 1 and ui_hud != null and ui_hud.has_method("set_monster_markers") and monster_mgr != null and monster_mgr.has_method("get_monster_markers"):
				ui_hud.call("set_monster_markers", monster_mgr.call("get_monster_markers"))
			_tick_minimap_viewport_cache(dt, true)


func _resolve_r35_chest_reward(chest_id: String, c: Dictionary) -> Dictionary:
	var res: Dictionary = super._resolve_r35_chest_reward(chest_id, c)
	if rpg_state != null and rpg_state.has_method("get_chest_reward_def"):
		var cdef: Dictionary = rpg_state.call("get_chest_reward_def", chest_id) as Dictionary
		if not cdef.is_empty():
			var ceq: String = str(cdef.get("eq_id", ""))
			if not ceq.is_empty() and not rpg_state.get_equipment_def(ceq).is_empty():
				res["eq_id"] = ceq
			var cgem: String = str(cdef.get("gem_id", ""))
			if not cgem.is_empty() and not rpg_state.get_gem_def(cgem).is_empty():
				res["gem_id"] = cgem
	return res


func _open_chest_by_id(chest_id: String) -> Dictionary:
	var out: Dictionary = super._open_chest_by_id(chest_id)
	if bool(out.get("ok", false)) and rpg_state != null and rpg_state.has_method("get_chest_reward_def"):
		var cdef: Dictionary = rpg_state.call("get_chest_reward_def", chest_id) as Dictionary
		var gem_id: String = str(cdef.get("gem_id", ""))
		if not gem_id.is_empty():
			out["gem_id"] = gem_id
			var gdef: Dictionary = rpg_state.get_gem_def(gem_id)
			var gname: String = str(gdef.get("name_zh", gem_id))
			var base_msg: String = str(out.get("msg", ""))
			if not (gname in base_msg):
				var full_msg: String = base_msg + " + 【%s】" % gname
				out["msg"] = full_msg
				if ui_hud != null and ui_hud.has_method("show_toast"):
					ui_hud.call("show_toast", full_msg, 3.0)
	return out


func _try_intercept_r35_town_service_prompt() -> bool:
	if interaction_mgr != null:
		var prompt_v: Variant = interaction_mgr.get("_active_prompt")
		if prompt_v is Dictionary:
			var prompt: Dictionary = prompt_v as Dictionary
			var pid: String = str(prompt.get("id", ""))
			var pkind: String = str(prompt.get("kind", ""))
			if pid == "highlands_campfire_rest" or pkind == "camp_rest":
				_rest_at_highlands_campfire()
				return true
	return super._try_intercept_r35_town_service_prompt()


func _rest_at_highlands_campfire() -> void:
	_r37_campfire_rest_count += 1
	if rpg_state != null:
		rpg_state.full_restore_party()
	var gs: Node = get_node_or_null("/root/GameState")
	if gs != null and gs.has_method("rest_at_inn"):
		gs.call("rest_at_inn", 0)
	if ui_hud != null:
		if ui_hud.has_method("refresh_party_stats"):
			ui_hud.call("refresh_party_stats")
		if ui_hud.has_method("show_toast"):
			ui_hud.call("show_toast", "高地营火整备完成：全队生命与灵韵已完全恢复！", 2.8)
	if interaction_mgr != null and interaction_mgr.has_method("_start_dialogue_sequence"):
		var camp_lines: Array[String] = ["跃动的暖橙营火驱散了风鸣双峡的寒意——全队整理行装并休整片刻，生命与灵韵已完全恢复！"]
		var camp_exprs: Array[int] = [0]
		interaction_mgr.call(
			"_start_dialogue_sequence",
			"高地商旅营地篝火",
			"aren",
			camp_lines,
			camp_exprs
		)


func _on_r35_combat_ended(result: Dictionary) -> void:
	super._on_r35_combat_ended(result)
	if str(result.get("outcome", "")) == "victory":
		var src_mid: String = str(result.get("source_monster_id", ""))
		if "cliff_golem" in src_mid and ui_hud != null and ui_hud.has_method("show_toast"):
			ui_hud.call("show_toast", "讨伐云崖圣坛镇守者【云崖磐岩巨像 Lv.13】成功！", 3.2)


# ---------------------------------------------------------------------------
# Mode 1: 15 x 1920x1080 Real-GPU R37 Showcase Captures (`11` composed in Python)
# ---------------------------------------------------------------------------
func _assert_cam_los_clear(cam_pos: Vector3, tgt_pos: Vector3, label: String) -> bool:
	if _world_root == null or not _world_root.is_inside_tree():
		return true
	var w3d: World3D = _world_root.get_world_3d()
	if w3d == null or w3d.direct_space_state == null:
		return true
	var seg: Vector3 = tgt_pos - cam_pos
	var dist: float = seg.length()
	if dist <= 1.2:
		return true
	var end_pos: Vector3 = cam_pos + seg.normalized() * maxf(0.5, dist - 1.1)
	var exclude_rids: Array[RID] = []
	if player_ctrl != null and player_ctrl.player_body != null:
		exclude_rids.append(player_ctrl.player_body.get_rid())
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(cam_pos, end_pos, 0x7FFFFFFF, exclude_rids)
	q.collide_with_areas = false
	q.collide_with_bodies = true
	var hit: Dictionary = w3d.direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		var col_obj: Object = hit.get("collider", null) as Object
		var col_name: String = str(col_obj.get("name")) if col_obj != null else "unknown"
		var hit_pos: Vector3 = hit.get("position", Vector3.ZERO) as Vector3
		print("[R37 LOS WARN] %s blocked by '%s' at %s (cam=%s -> tgt=%s)" % [label, col_name, str(hit_pos), str(cam_pos), str(tgt_pos)])
		return false
	return true


func _set_showcase_world_monsters_visible(vis: bool, keep_ids: Array[String] = []) -> void:
	if monster_mgr == null:
		return
	var m_list_v: Variant = monster_mgr.get("_monsters")
	if not (m_list_v is Array):
		return
	for mv: Variant in (m_list_v as Array):
		if not (mv is Dictionary):
			continue
		var md: Dictionary = mv as Dictionary
		var mid: String = str(md.get("id", ""))
		if not keep_ids.is_empty() and keep_ids.has(mid):
			continue
		var holder: Node3D = md.get("node", md.get("root", md.get("holder", null))) as Node3D
		if holder != null and is_instance_valid(holder):
			if vis and bool(md.get("in_combat", false)):
				continue
			holder.visible = vis
		for bk: String in ["badge", "badge_node", "badge_lbl", "status_badge", "crown_badge"]:
			var b: Node3D = md.get(bk, null) as Node3D
			if b != null and is_instance_valid(b):
				if not vis:
					b.visible = false


func _run_capture_showcase() -> int:
	var out_dir: String = _project_root().path_join("deliverables/round37/showcase")
	_ensure_dir(out_dir)

	_suppress_live_combat_triggers = true
	_set_playable_active(false, false)
	if interaction_mgr != null:
		interaction_mgr.hide_all_interaction_ui()
	if ui_hud != null and ui_hud.has_method("set_indoor_focus_vignette"):
		ui_hud.call("set_indoor_focus_vignette", 0.0)
	await _wait_frames(8, 4)

	var pb_s: Node3D = get_node_or_null("R33Frame0ShaderPrebind") as Node3D
	if pb_s != null and is_instance_valid(pb_s):
		pb_s.visible = false
		pb_s.queue_free()

	var saved: int = 0
	if rpg_state != null:
		rpg_state.reset_new_game()
		_sync_party_visuals_from_state()

	# Helper closure via local camera/culling updates for scenic Highlands shots (01..04)
	if ui_hud != null:
		ui_hud.set_hud_visible(false)

	# 01. Zone 6 Opened North Pass -> Full Twin-Pillar Canyon Gate, Wayfarer Campfire & Highland Pines
	_set_playable_active(false, false)
	if monster_mgr != null and monster_mgr.has_method("set_all_badges_visible"):
		monster_mgr.call("set_all_badges_visible", false)
	var pass_party_y: float = _sample_outskirts_y(0.0, -295.0, 13.8)
	var cam01: Vector3 = Vector3(1.6, 16.4, -286.2)
	var tgt01: Vector3 = Vector3(-1.2, 17.0, -302.0)
	_set_party_closeup_lineup(
		Vector3(0.0, pass_party_y + 1.8, -286.5),
		Vector3(-0.35, pass_party_y, -295.2),
		Vector3(-1.65, _sample_outskirts_y(-1.65, -294.4, pass_party_y), -294.4),
		Vector3(1.05, _sample_outskirts_y(1.05, -294.4, pass_party_y), -294.4),
		"idle", Vector3.ZERO
	)
	if outskirts_builder != null:
		outskirts_builder.call("update_distance_culling", Vector3(0.0, 14.0, -308.0))
	_assert_cam_los_clear(cam01, tgt01, "01_r37_north_pass_canyon_gate")
	_apply_hero_cam(cam01, tgt01, 54.0, "01_r37_north_pass_canyon_gate")
	await _wait_frames(12, 6)
	if await _save_viewport_png(out_dir.path_join("01_r37_north_pass_canyon_gate.png")):
		saved += 1

	# 02. Zone 7 Emerald Waterfall (24m->11.4m), Sapphire Pool, Timber Bridge & Lakeside Pavilion
	_set_playable_active(false, false)
	if monster_mgr != null and monster_mgr.has_method("set_all_badges_visible"):
		monster_mgr.call("set_all_badges_visible", false)
	var cam02: Vector3 = Vector3(31.0, 21.8, -333.5)
	var tgt02: Vector3 = Vector3(54.5, 14.8, -368.0)
	if outskirts_builder != null:
		outskirts_builder.call("update_distance_culling", Vector3(52.0, 14.0, -366.0))
	_assert_cam_los_clear(cam02, tgt02, "02_r37_emerald_cascade_pavilion")
	_apply_hero_cam(cam02, tgt02, 46.0, "02_r37_emerald_cascade")
	await _wait_frames(12, 5)
	if await _save_viewport_png(out_dir.path_join("02_r37_emerald_cascade_pavilion.png")):
		saved += 1

	# 03. Zone 8 3-Step Sunset Amber & Sky-Blue Windbell Flower Terraces + Highland Stone Windmill
	var cam03: Vector3 = Vector3(-22.0, 27.5, -398.0)
	var tgt03: Vector3 = Vector3(-54.0, 20.5, -364.0)
	if outskirts_builder != null:
		outskirts_builder.call("update_distance_culling", Vector3(-54.0, 20.5, -368.0))
	_assert_cam_los_clear(cam03, tgt03, "03_r37_sunset_amber_terraces")
	_apply_hero_cam(cam03, tgt03, 46.0, "03_r37_amber_terraces")
	await _wait_frames(12, 5)
	if await _save_viewport_png(out_dir.path_join("03_r37_sunset_amber_terraces.png")):
		saved += 1

	# 04. Zone 9 +26m Cloudcliff Grand Stairway, Bronze Sacred Windbell Arch & South Valley Panorama
	var cam04: Vector3 = Vector3(-3.2, 30.6, -403.8)
	var tgt04: Vector3 = Vector3(0.4, 28.8, -440.0)
	if outskirts_builder != null:
		outskirts_builder.call("update_distance_culling", Vector3(0.0, 26.0, -430.0))
	_assert_cam_los_clear(cam04, tgt04, "04_r37_cloudcliff_windbell_altar")
	_apply_hero_cam(cam04, tgt04, 48.0, "04_r37_cloudcliff_altar")
	await _wait_frames(12, 5)
	if await _save_viewport_png(out_dir.path_join("04_r37_cloudcliff_windbell_altar.png")):
		saved += 1

	# 05. 1:1 Scale Lineup of Heroes + 3 New R37 Highlands Monsters (`boar 1.18m`, `hawk 1.32m`, `golem 2.45m`) on Sunlit Cloudcliff Plaza
	var base_y_ln: float = 26.0
	var z_ln: float = -426.0
	var cam05: Vector3 = Vector3(0.15, base_y_ln + 2.25, -412.5)
	var tgt05: Vector3 = Vector3(0.15, base_y_ln + 1.35, z_ln)
	var p_mia: Vector3 = Vector3(-4.05, base_y_ln, z_ln)
	var p_lina: Vector3 = Vector3(-2.80, base_y_ln, z_ln)
	var p_aren: Vector3 = Vector3(-1.55, base_y_ln, z_ln)
	var p_baron: Vector3 = Vector3(-0.25, base_y_ln, z_ln)
	_set_showcase_world_monsters_visible(false, ["boar_gate_1", "hawk_lake_west_1", "cliff_golem_boss_1"])
	_set_party_closeup_lineup(cam05, p_aren, p_baron, p_lina, "idle", Vector3.ZERO)
	var temp_mia05: R25HD2DSpriteActor = _spawn_temp_mia_actor_at(p_mia)
	for lm: Array in [
		["boar_gate_1", Vector3(1.15, base_y_ln, z_ln)],
		["hawk_lake_west_1", Vector3(2.60, base_y_ln, z_ln)],
		["cliff_golem_boss_1", Vector3(4.35, base_y_ln, z_ln)],
	]:
		_set_monster_showcase_pose(str(lm[0]), lm[1] as Vector3, false, Vector3(0.0, 0.0, 1.0))
	if monster_mgr != null and monster_mgr.has_method("set_all_badges_visible"):
		monster_mgr.call("set_all_badges_visible", false)
	if outskirts_builder != null:
		outskirts_builder.call("update_distance_culling", Vector3(0.0, base_y_ln, z_ln))
	_assert_cam_los_clear(cam05, tgt05, "05_r37_hero_monster_scale_lineup")
	_apply_hero_cam(cam05, tgt05, 38.0, "05_r37_scale_lineup")
	await _settle_cutaway_for_shot("", 0, "overhead", p_aren, cam05)
	await _wait_frames(10, 4)
	if await _save_viewport_png(out_dir.path_join("05_r37_hero_monster_scale_lineup.png")):
		saved += 1
	if is_instance_valid(temp_mia05):
		temp_mia05.queue_free()
	_set_showcase_world_monsters_visible(true)
	if monster_mgr != null and monster_mgr.has_method("restore_all_monsters"):
		monster_mgr.call("restore_all_monsters")
	if monster_mgr != null and monster_mgr.has_method("set_all_badges_visible"):
		monster_mgr.call("set_all_badges_visible", true)

	# 06. Live HD-2D Combat vs Wild Highland Boar (`mon_boar`, Zone 6): Col-6 Slash + Sparks + Highland HUD (Baron cleanly lateral)
	_prepare_lv9_showcase_party()
	_set_playable_active(true, true)
	if ui_hud != null:
		ui_hud.set_hud_visible(true)
	player_ctrl.call("set_camera_mode", "overhead", true)
	var boar_pos: Vector3 = Vector3(10.5, _sample_outskirts_y(10.5, -318.0, 14.0), -318.0)
	var aren06_pos: Vector3 = boar_pos + Vector3(-2.35, 0.0, 0.35)
	player_ctrl.call("teleport_clean_with_party", aren06_pos, -80.0, 0.0, true)
	if ui_hud != null:
		ui_hud.call("clear_combat_callouts")
		if ui_hud.has_method("clear_toast_instant"):
			ui_hud.call("clear_toast_instant")
		ui_hud.set_area_by_position(boar_pos, false, "", "")
	await _wait_frames(6, 4)
	combat_engine.start_encounter([{"species_id": "mon_boar", "world_monster_id": "boar_gate_1", "level": 8, "pos": boar_pos, "name_zh": "翠谷棘背岩猪"}], boar_pos, "boar_gate_1")
	if monster_mgr != null and monster_mgr.has_method("set_all_badges_visible"):
		monster_mgr.call("set_all_badges_visible", false)
	var en06: Variant = combat_engine.get("_enemies")
	if en06 is Array and not (en06 as Array).is_empty() and (en06 as Array)[0] is Dictionary:
		((en06 as Array)[0] as Dictionary)["forward"] = Vector3(-0.92, 0.0, 0.39).normalized()
	combat_engine.switch_leader_slot(0)
	combat_engine.set_leader_world_pos(aren06_pos)
	await _wait_frames(22, 6)
	var allies06: Variant = combat_engine.get("_allies")
	if allies06 is Array:
		for a06: Variant in (allies06 as Array):
			if a06 is Dictionary:
				var a06_d: Dictionary = a06 as Dictionary
				var s06: int = int(a06_d.get("slot", -1))
				if s06 == 1:
					var bp06: Vector3 = boar_pos + Vector3(2.35, 0.0, -0.85)
					bp06.y = _sample_outskirts_y(bp06.x, bp06.z, boar_pos.y)
					combat_engine.call("_move_ally_body_to", a06_d, bp06, boar_pos)
				elif s06 == 2:
					var lp06: Vector3 = boar_pos + Vector3(-4.60, 0.0, 0.90)
					lp06.y = _sample_outskirts_y(lp06.x, lp06.z, boar_pos.y)
					combat_engine.call("_move_ally_body_to", a06_d, lp06, boar_pos)
	if ui_hud != null and ui_hud.has_method("clear_combat_callouts"):
		ui_hud.call("clear_combat_callouts")
	combat_engine.trigger_art(0)
	await _wait_frames(4, 2)
	if await _save_viewport_png(out_dir.path_join("06_r37_combat_boar_slash.png")):
		saved += 1
	_force_combat_end_quiet()

	# 07. Free-3D Live Combat vs Gale Hawk (`mon_wind_hawk`, Zone 7): 3/4 Angle Mia Wind-Bow + Lina Cast (0 bleaching, 0 stray hawks)
	if monster_mgr != null and monster_mgr.has_method("restore_all_monsters"):
		monster_mgr.call("restore_all_monsters")
	if rpg_state != null:
		rpg_state.set_active_squad(["mia", "lina", "baron"])
		rpg_state.set_leader("mia")
		_sync_party_visuals_from_state()
	player_ctrl.call("set_camera_mode", "free_3d", true)
	var hk_pos: Vector3 = Vector3(16.5, _sample_outskirts_y(16.5, -356.0, 14.0), -356.0)
	var mia07_pos: Vector3 = hk_pos + Vector3(-2.6, 0.0, 2.2)
	var lina07_pos: Vector3 = hk_pos + Vector3(-3.8, 0.0, 0.4)
	var baron07_pos: Vector3 = hk_pos + Vector3(1.85, 0.0, 1.15)
	player_ctrl.call("teleport_clean_with_party", mia07_pos, -20.0, 0.0, true)
	await _wait_frames(6, 3)
	combat_engine.start_encounter([{"species_id": "mon_wind_hawk", "world_monster_id": "hawk_lake_west_1", "level": 9, "pos": hk_pos, "name_zh": "风铃岚羽隼"}], hk_pos, "hawk_lake_west_1")
	_set_showcase_world_monsters_visible(false)
	if monster_mgr != null and monster_mgr.has_method("set_all_badges_visible"):
		monster_mgr.call("set_all_badges_visible", false)
	var en07: Variant = combat_engine.get("_enemies")
	if en07 is Array and not (en07 as Array).is_empty() and (en07 as Array)[0] is Dictionary:
		((en07 as Array)[0] as Dictionary)["forward"] = Vector3(-0.75, 0.0, 0.66).normalized()
	player_ctrl.set("_cam_yaw_deg", -20.0)
	player_ctrl.set("_cam_yaw_target", -20.0)
	player_ctrl.call("_update_camera_transform", 1.0, true)
	await _wait_frames(18, 5)
	var allies07: Variant = combat_engine.get("_allies")
	if allies07 is Array:
		for a07: Variant in (allies07 as Array):
			if a07 is Dictionary:
				var a07_d: Dictionary = a07 as Dictionary
				var s07: int = int(a07_d.get("slot", -1))
				if s07 == 1:
					lina07_pos.y = _sample_outskirts_y(lina07_pos.x, lina07_pos.z, hk_pos.y)
					combat_engine.call("_move_ally_body_to", a07_d, lina07_pos, hk_pos)
				elif s07 == 2:
					baron07_pos.y = _sample_outskirts_y(baron07_pos.x, baron07_pos.z, hk_pos.y)
					combat_engine.call("_move_ally_body_to", a07_d, baron07_pos, hk_pos)
	if ui_hud != null and ui_hud.has_method("clear_combat_callouts"):
		ui_hud.call("clear_combat_callouts")
	combat_engine.switch_leader_slot(1)
	combat_engine.trigger_art(1)
	combat_engine.switch_leader_slot(0)
	combat_engine.trigger_art(0)
	if player_ctrl.has_method("get_party_actor_by_hero_id"):
		var mia_a07: Object = player_ctrl.call("get_party_actor_by_hero_id", "mia") as Object
		var lina_a07: Object = player_ctrl.call("get_party_actor_by_hero_id", "lina") as Object
		if mia_a07 != null and mia_a07.has_method("play_combat_action"):
			mia_a07.call("play_combat_action", "shoot", (hk_pos - mia07_pos).normalized(), 0.72)
		if lina_a07 != null and lina_a07.has_method("play_combat_action"):
			lina_a07.call("play_combat_action", "cast", (hk_pos - lina07_pos).normalized(), 0.72)
	if combat_vfx != null:
		combat_vfx.call("spawn_heal_pulse", lina07_pos)
		combat_vfx.call("spawn_aoe_nova", hk_pos, 2.0, Color(0.35, 0.95, 0.85), "wind")
	player_ctrl.set("_cam_yaw_deg", -20.0)
	player_ctrl.set("_cam_yaw_target", -20.0)
	player_ctrl.call("_update_camera_transform", 1.0, true)
	await _wait_frames(3, 1)
	if await _save_viewport_png(out_dir.path_join("07_r37_combat_wind_hawk_archery.png")):
		saved += 1
	_force_combat_end_quiet()
	_set_showcase_world_monsters_visible(true)

	# 08 & 09. Zone 9 Boss Lv.13 Cliff Golem (`2.45m`) Telegraph/Parry +「晨风合奏」Chain Cut-in (Baron laterally clear on right flank)
	if monster_mgr != null and monster_mgr.has_method("restore_all_monsters"):
		monster_mgr.call("restore_all_monsters")
	if monster_mgr != null and monster_mgr.has_method("set_all_badges_visible"):
		monster_mgr.call("set_all_badges_visible", true)
	_prepare_lv9_showcase_party()
	if rpg_state != null:
		rpg_state.set_active_squad(["aren", "baron", "lina"])
		rpg_state.set_leader("aren")
		_sync_party_visuals_from_state()
	player_ctrl.call("set_camera_mode", "overhead", true)
	var golem_pos: Vector3 = Vector3(0.0, 26.0, -430.0)
	var aren08_pos: Vector3 = golem_pos + Vector3(-2.55, 0.0, 0.75)
	player_ctrl.call("teleport_clean_with_party", aren08_pos, 118.0, 0.0, true)
	if outskirts_builder != null:
		outskirts_builder.call("update_distance_culling", golem_pos)
	if ui_hud != null:
		ui_hud.set_area_by_position(golem_pos, false, "", "")
		if ui_hud.has_method("clear_toast_instant"):
			ui_hud.call("clear_toast_instant")
	await _wait_frames(8, 4)
	combat_engine.start_encounter([{"species_id": "mon_cliff_golem", "world_monster_id": "cliff_golem_boss_1", "level": 13, "pos": golem_pos, "is_unique": true, "name_zh": "云崖磐岩巨像"}], golem_pos, "cliff_golem_boss_1")
	var en08: Variant = combat_engine.get("_enemies")
	if en08 is Array and not (en08 as Array).is_empty() and (en08 as Array)[0] is Dictionary:
		((en08 as Array)[0] as Dictionary)["forward"] = Vector3(0.0, 0.0, 1.0)
	await _wait_frames(18, 4)
	var allies08: Variant = combat_engine.get("_allies")
	if allies08 is Array:
		for a08: Variant in (allies08 as Array):
			if a08 is Dictionary:
				var a08_d: Dictionary = a08 as Dictionary
				var s08: int = int(a08_d.get("slot", -1))
				if s08 == 0:
					combat_engine.call("_move_ally_body_to", a08_d, aren08_pos, golem_pos)
				elif s08 == 1:
					combat_engine.call("_move_ally_body_to", a08_d, golem_pos + Vector3(2.45, 0.0, 0.55), golem_pos)
				elif s08 == 2:
					combat_engine.call("_move_ally_body_to", a08_d, golem_pos + Vector3(-4.20, 0.0, 2.25), golem_pos)
	combat_engine.switch_leader_slot(1)
	combat_engine.trigger_art(0) # Taunt silk tether on Baron (right flank)
	combat_engine.switch_leader_slot(0)
	if allies08 is Array:
		for a08b: Variant in (allies08 as Array):
			if a08b is Dictionary and int((a08b as Dictionary).get("slot", -1)) == 1:
				combat_engine.call("_move_ally_body_to", a08b as Dictionary, golem_pos + Vector3(2.45, 0.0, 0.55), golem_pos)
	for _i: int in range(900):
		await get_tree().process_frame
		var sn: Dictionary = combat_engine.get_combat_hud_snapshot()
		var t_prog: float = float((sn.get("target", {}) as Dictionary).get("telegraph_progress", 0.0))
		if t_prog >= 0.45:
			break
	if ui_hud != null and ui_hud.has_method("clear_combat_callouts"):
		ui_hud.call("clear_combat_callouts")
	await _wait_frames(3, 1)
	if await _save_viewport_png(out_dir.path_join("08_r37_combat_cliff_golem_boss_telegraph.png")):
		saved += 1

	# 09.「晨风合奏」Chain Cut-in vs Lv.13 Cliff Golem
	if ui_hud != null and ui_hud.has_method("clear_combat_callouts"):
		ui_hud.call("clear_combat_callouts")
	combat_engine.set("_concert_gauge", 300.0)
	combat_engine.trigger_concert_chain_attack()
	if ui_hud != null and ui_hud.has_method("set_cutin_showcase_pinned"):
		ui_hud.call("set_cutin_showcase_pinned", true)
	combat_engine.select_chain_attack_art(0)
	await _wait_frames(12, 3)
	if await _save_viewport_png(out_dir.path_join("09_r37_combat_golem_chain_cutin.png")):
		saved += 1
	if ui_hud != null and ui_hud.has_method("set_cutin_showcase_pinned"):
		ui_hud.call("set_cutin_showcase_pinned", false)
	_force_combat_end_quiet()

	# 10. Zone 8 Real-Play B+ Exploration HUD (Dense Amber/Sky Windbell Flowers, FULL Stone Windmill & Highlands Minimap)
	if monster_mgr != null and monster_mgr.has_method("restore_all_monsters"):
		monster_mgr.call("restore_all_monsters")
	if monster_mgr != null and monster_mgr.has_method("set_all_badges_visible"):
		monster_mgr.call("set_all_badges_visible", true)
	player_ctrl.call("set_camera_mode", "overhead", true)
	var exp10_pos: Vector3 = Vector3(-50.2, _sample_outskirts_y(-50.2, -370.0, 21.0), -370.0)
	player_ctrl.call("snap_player_and_camera", exp10_pos, -152.0, 28.0, -35.0, 18.0)
	if outskirts_builder != null:
		outskirts_builder.call("update_distance_culling", Vector3(-52.0, 21.0, -374.0))
	if ui_hud != null:
		ui_hud.set_hud_visible(true)
		ui_hud.set_controls_help_expanded(false)
		if ui_hud.has_method("set_settings_popover_open"):
			ui_hud.call("set_settings_popover_open", false)
		if ui_hud.has_method("clear_toast_instant"):
			ui_hud.call("clear_toast_instant")
		ui_hud.set_area_by_position(exp10_pos, false, "", "")
		if monster_mgr != null and monster_mgr.has_method("get_monster_markers"):
			ui_hud.call("set_monster_markers", monster_mgr.call("get_monster_markers"))
	_tick_minimap_viewport_cache(1.0, true)
	_set_playable_active(false, true)
	var cam10: Vector3 = Vector3(-39.5, 26.8, -351.0)
	var tgt10: Vector3 = Vector3(-54.5, 23.6, -378.0)
	_assert_cam_los_clear(cam10, tgt10, "10_r37_highlands_explore_minimap_hud")
	_apply_hero_cam(cam10, tgt10, 48.0, "10_r37_highlands_explore_minimap_hud")
	await _wait_frames(12, 5)
	if await _save_viewport_png(out_dir.path_join("10_r37_highlands_explore_minimap_hud.png")):
		saved += 1
	_set_playable_active(true, true)

	# 12. Regression: R36 Outskirts Ruins (Unobstructed Open Courtyard + All 3 Heroes + Alva + FULL Glowing Obelisk Crystal/Rings)
	player_ctrl.call("set_camera_mode", "free_3d", true)
	var ru12_pos: Vector3 = Vector3(-4.8, _sample_outskirts_y(-4.8, -253.8, 12.0), -253.8)
	player_ctrl.call("snap_player_and_camera", ru12_pos, 145.0, -42.0, 1.0, 10.5)
	if outskirts_builder != null:
		outskirts_builder.call("update_distance_culling", ru12_pos)
	_set_monster_showcase_pose("ruin_knight_boss_1", Vector3(4.2, _sample_outskirts_y(4.2, -253.5, 12.0), -253.5), false, Vector3(-0.75, 0.0, 0.66))
	if ui_hud != null:
		ui_hud.set_area_by_position(ru12_pos, false, "", "")
	_tick_minimap_viewport_cache(1.0, true)
	await _wait_frames(12, 5)
	var cam12_node: Camera3D = _get_active_camera3d()
	if cam12_node != null:
		_assert_cam_los_clear(cam12_node.global_position, Vector3(0.0, 15.2, -254.0), "12_r37_outskirts_ruins_regression")
	if await _save_viewport_png(out_dir.path_join("12_r37_outskirts_ruins_regression.png")):
		saved += 1
	if monster_mgr != null and monster_mgr.has_method("restore_all_monsters"):
		monster_mgr.call("restore_all_monsters")
	player_ctrl.call("set_camera_mode", "overhead", true)

	# 13. Regression: 0m Harbor Market exploration + bright B+ HUD
	var hb13_pos: Vector3 = Vector3(24.95, 0.0, 93.12)
	player_ctrl.call("teleport_clean_with_party", hb13_pos, -90.0, 12.0, true)
	if ui_hud != null:
		ui_hud.set_area_by_position(hb13_pos, false, "", "")
	_tick_minimap_viewport_cache(1.0, true)
	await _wait_frames(12, 5)
	if await _save_viewport_png(out_dir.path_join("13_r37_harbor_bazaar_regression.png")):
		saved += 1

	# 14 & 15. Growth Menu 8-Slot Highland Equipment (clean Lv.10+, 库存 1, distinct acc1/acc2) + Skills/Passive Tree
	if rpg_state != null:
		rpg_state.reset_new_game()
		rpg_state.add_battle_rewards(12000, 320, 800, 240, 1200, [], [
			"eq_wpn_cloudcliff_greatsword",
			"eq_off_emerald_bastion_shield",
			"eq_body_windbell_robe",
			"eq_wpn_galehawk_bow",
			"eq_acc_jade_windbell",
			"eq_acc_gale_feather",
		])
		rpg_state.claim_chest_reward("r37_chest_03", 0)
		rpg_state.claim_chest_reward("r37_chest_07", 0)
		rpg_state.equip_item("aren", "weapon", "eq_wpn_cloudcliff_greatsword")
		rpg_state.equip_item("aren", "offhand", "eq_off_emerald_bastion_shield")
		rpg_state.equip_item("aren", "acc1", "eq_acc_jade_windbell")
		rpg_state.equip_item("aren", "acc2", "eq_acc_gale_feather")
		rpg_state.socket_gem("aren", 0, "gem_emerald_resonance")
		rpg_state.socket_gem("aren", 1, "gem_cloudcliff_valor")
		_sync_party_visuals_from_state()
	player_ctrl.call("teleport_clean_with_party", Vector3(2.8, 18.0, 44.5), 180.0, 0.0, true)
	if ui_hud != null:
		ui_hud.set_area_by_position(Vector3(2.8, 18.0, 44.5), false, "", "")
	await _wait_frames(6, 2)
	for ms: Array in [
		["equipment", "14_r37_menu_equipment_highland_gear.png"],
		["skills", "15_r37_menu_skills_regression.png"],
	]:
		open_growth_menu(str(ms[0]))
		await _wait_frames(8, 2)
		if await _save_viewport_png(out_dir.path_join(str(ms[1]))):
			saved += 1
	close_growth_menu()

	# 16. Town Hawk Smithy + Forge regression
	open_town_service("weapon_shop", "霍克锻造工坊")
	if town_services_ui != null:
		if town_services_ui.has_method("set_subtab"):
			town_services_ui.call("set_subtab", "forge")
		elif town_services_ui.has_method("select_subtab"):
			town_services_ui.call("select_subtab", "forge")
	await _wait_frames(8, 2)
	if await _save_viewport_png(out_dir.path_join("16_r37_town_smithy_regression.png")):
		saved += 1
	close_town_service()

	_suppress_live_combat_triggers = false
	_set_playable_active(false, false)
	print("[R37 SHOWCASE] saved=%d/15 -> %s" % [saved, out_dir])
	get_tree().quit(0 if saved == 15 else 1)
	return 0 if saved == 15 else 1


# ---------------------------------------------------------------------------
# Mode 2: R37 1080p RTX 3060 GPU Hard Gates
# ---------------------------------------------------------------------------
func _run_verify_gate() -> int:
	var prev_vsync: DisplayServer.VSyncMode = DisplayServer.VSYNC_ENABLED
	if DisplayServer.get_name() != "headless":
		prev_vsync = DisplayServer.window_get_vsync_mode()
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		print("[R37] verify_gate VSync=%d (refresh=%.1fHz)" % [int(DisplayServer.window_get_vsync_mode()), DisplayServer.screen_get_refresh_rate()])

	var deliv_dir: String = _project_root().path_join("deliverables/round37")
	var burst_dir: String = _project_root().path_join("scratch/r37_gate_bursts")
	_ensure_dir(deliv_dir)
	_ensure_dir(deliv_dir.path_join("gate_interiors"))
	_ensure_dir(deliv_dir.path_join("qa"))
	_ensure_dir(burst_dir)

	player_ctrl.set_scripted_input(false)
	_set_playable_active(true, true)
	if ui_hud != null:
		ui_hud.set_controls_help_expanded(false)

	# 1. R37 Live Perf across Town + Harbor + Outskirts + Highlands + Boss Cliff Golem Cinema Combat
	_suppress_live_combat_triggers = true
	var g4: Dictionary = await _gate_g4_perf_r37(deliv_dir)
	_release_all_keys()
	print("[R37 GATE PROGRESS] G4=%s avg=%.1f" % [str(g4.get("pass")), float((g4.get("steady_state", {}) as Dictionary).get("avg_fps", 0.0))])

	# 2. Inherited R32..R36 world, interiors, Harbor, Outskirts & RPG gates
	_running_inherited_g1_gate = true
	var g1: Dictionary = await _gate_g1_seamless_inplace(deliv_dir)
	_running_inherited_g1_gate = false
	_release_all_keys()
	print("[R37 GATE PROGRESS] G1=%s" % str(g1.get("pass")))

	var g2: Dictionary = await _gate_g2_r4_wide_dual_camera_and_pan()
	_release_all_keys()
	var g_xc2: Dictionary = await _gate_xc2_verticality_bridges_rooftops_chests()
	_release_all_keys()
	var g_anti: Dictionary = await _gate_antistuck_smithy2f_and_ime()
	_release_all_keys()
	var g_anti_r33: Dictionary = await _gate_antistuck_r33()
	_release_all_keys()
	var g_facade_r33: Dictionary = await _gate_facade_and_cutaway_r33(deliv_dir)
	_release_all_keys()
	var g_terrain_r33: Dictionary = _gate_terrain_relief_r33()
	var g_harbor_r34: Dictionary = await _gate_harbor_market_r34()
	_release_all_keys()
	var g_outskirts_r35: Dictionary = await _gate_outskirts_bridge_mon_r35()
	_release_all_keys()
	var g3: Dictionary = await _gate_g3_anti_shimmer_v2(burst_dir)
	_release_all_keys()
	var g_zf: Dictionary = _gate_zfight_v2()
	var g_col: Dictionary = await _gate_collision_v2()
	var g_sf: Dictionary = await _gate_stairs_and_floating()
	var g_dm: Dictionary = _gate_sprite_mip0_and_doors()
	var g_nbv: Dictionary = _build_no_black_void_and_outdoor_vis_summary(g1)

	_suppress_live_combat_triggers = false
	var g_r35_ui: Dictionary = await _gate_r35_ui_bright_b_icons()
	_release_all_keys()
	var g_r35_cam_scale: Dictionary = await _gate_r35_scale_and_nonforced_cam()
	_release_all_keys()
	var g_r35_combat: Dictionary = await _gate_r35_live_combat_loop()
	_release_all_keys()
	var g_r35_growth: Dictionary = await _gate_r35_growth_shop_save()
	_release_all_keys()
	var g_r36_cinema: Dictionary = await _gate_r36_battle_cinema()
	_release_all_keys()

	# 3. R37 Dedicated Windchime Emerald Valley & Cloudcliff Highlands Hard Gate
	var g_r37_highlands: Dictionary = await _gate_r37_emerald_highlands()
	_release_all_keys()
	print("[R37 GATE PROGRESS] R37_EMERALD_HIGHLANDS=%s" % str(g_r37_highlands.get("pass")))

	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_vsync_mode(prev_vsync)

	var all_ok: bool = (
		bool(g1.get("pass", false))
		and bool(g2.get("pass", false))
		and bool(g3.get("pass", false))
		and bool(g_xc2.get("pass", false))
		and bool(g_anti.get("pass", false))
		and bool(g_anti_r33.get("pass", false))
		and bool(g_facade_r33.get("pass", false))
		and bool(g_terrain_r33.get("pass", false))
		and bool(g_zf.get("pass", false))
		and bool(g_col.get("pass", false))
		and bool(g_sf.get("pass", false))
		and bool(g_dm.get("pass", false))
		and bool(g_nbv.get("pass", false))
		and bool(g_harbor_r34.get("pass", false))
		and bool(g_outskirts_r35.get("pass", false))
		and bool(g4.get("pass", false))
		and bool(g_r35_ui.get("pass", false))
		and bool(g_r35_cam_scale.get("pass", false))
		and bool(g_r35_combat.get("pass", false))
		and bool(g_r35_growth.get("pass", false))
		and bool(g_r36_cinema.get("pass", false))
		and bool(g_r37_highlands.get("pass", false))
	)

	var report: Dictionary = {
		"gate_version": "r37_emerald_highlands_strict_v1",
		"timestamp_unix": Time.get_unix_time_from_system(),
		"all_pass": all_ok,
		"g1_seamless_inplace_7_buildings_15_floors": g1,
		"g2_r4_wide_dual_camera_and_pan": g2,
		"g3_anti_shimmer_v2": g3,
		"g_xc2_verticality_bridges_rooftops_chests": g_xc2,
		"g_antistuck_smithy2f_and_ime": g_anti,
		"g_antistuck_r33": g_anti_r33,
		"g_facade_and_cutaway_r33": g_facade_r33,
		"g_terrain_relief_r33": g_terrain_r33,
		"g_zfight_v2": g_zf,
		"g_collision_v2": g_col,
		"g_stairs_and_floating": g_sf,
		"g_sprite_mip0_and_doors": g_dm,
		"g_no_black_void_and_outdoor_vis": g_nbv,
		"g_harbor_market_r34": g_harbor_r34,
		"g_outskirts_bridge_mon_r35": g_outskirts_r35,
		"g4_real_play_perf": g4,
		"r35_ui_bright_b_icons": g_r35_ui,
		"r35_scale_and_nonforced_cam": g_r35_cam_scale,
		"r35_live_combat_loop": g_r35_combat,
		"r35_growth_shop_save": g_r35_growth,
		"r36_battle_cinema": g_r36_cinema,
		"r37_emerald_highlands": g_r37_highlands,
	}
	_write_json(deliv_dir.path_join("real_play_gate_r37.json"), report)
	print("[R37 VERIFY_GATE] all_pass=%s -> %s" % [str(all_ok), deliv_dir.path_join("real_play_gate_r37.json")])
	get_tree().quit(0 if all_ok else 1)
	return 0 if all_ok else 1


func _gate_sprite_mip0_and_doors() -> Dictionary:
	var res: Dictionary = super._gate_sprite_mip0_and_doors()
	var r37_samples: Array[String] = []
	var r37_ok: bool = true
	if mats != null and mats.has_method("get_char_sheet_texture"):
		for ck: String in R37_HIGHLAND_SPECIES:
			var t: Texture2D = mats.call("get_char_sheet_texture", ck) as Texture2D
			if t == null:
				r37_ok = false
				r37_samples.append("NULL:" + ck)
				continue
			var img: Image = t.get_image()
			if t.has_mipmaps() or (img != null and img.has_mipmaps()):
				r37_ok = false
				r37_samples.append("MIPMAP:" + ck)
			var tp: String = t.resource_path
			if tp.is_empty() and t.has_meta(R27HD2DMaterials.META_TEX_PATH):
				tp = str(t.get_meta(R27HD2DMaterials.META_TEX_PATH))
			if not ("round37_emerald_highlands" in tp):
				r37_ok = false
				r37_samples.append("PATH:%s=%s" % [ck, tp])
			if t.get_width() != 768 or t.get_height() != 384:
				r37_ok = false
				r37_samples.append("DIM:%s=%dx%d" % [ck, t.get_width(), t.get_height()])
	res["r37_8col_sheets_ok"] = r37_ok
	res["r37_samples"] = r37_samples
	res["pass"] = bool(res.get("pass", false)) and r37_ok
	return res


func _gate_xc2_verticality_bridges_rooftops_chests() -> Dictionary:
	if player_ctrl.has_method("set_camera_mode"):
		player_ctrl.call("set_camera_mode", "overhead", true)

	var bridges: Array = terrain_builder.call("get_xc2_bridges") as Array if (terrain_builder != null and terrain_builder.has_method("get_xc2_bridges")) else []
	var br_results: Array[Dictionary] = []
	var br_passed: int = 0
	for br_v: Variant in bridges:
		if not (br_v is Dictionary):
			continue
		var br: Dictionary = br_v as Dictionary
		var wps: Array = br.get("waypoints", []) as Array
		if wps.size() < 2:
			continue
		var p_start: Vector3 = wps[0] as Vector3
		var p_end: Vector3 = wps[wps.size() - 1] as Vector3
		var dir2: Vector2 = Vector2(p_end.x - p_start.x, p_end.z - p_start.z)
		var yaw: float = rad_to_deg(atan2(dir2.x, dir2.y))
		player_ctrl.call("teleport_clean_with_party", p_start + Vector3(0.0, 0.10, 0.0), yaw, 0.0, true)
		await _wait_frames(8, 6)
		var dropped: bool = false
		var min_exp_y: float = minf(p_start.y, p_end.y) - 1.6
		var ok_all: bool = true
		for wi: int in range(1, wps.size()):
			var wpt: Vector3 = wps[wi] as Vector3
			var ok_w: bool = await _walk_real_to(wpt + Vector3(0.0, 0.06, 0.0), 1.15, 280, true, 0.0)
			if player_ctrl.player_body.global_position.y < min_exp_y:
				dropped = true
			if not ok_w:
				ok_all = false
		var b_ok: bool = ok_all and not dropped
		if b_ok:
			br_passed += 1
		br_results.append({"id": str(br.get("id", "")), "pass": b_ok, "dropped": dropped})

	var roof_results: Array[Dictionary] = []
	var roof_passed: int = 0
	for bld: Dictionary in _buildings:
		if not bool(bld.get("has_rooftop_garden", false)):
			continue
		var bid: String = str(bld.get("id", ""))
		var l2w: Callable = bld["local_to_world"] as Callable
		var ry: float = float(bld.get("rooftop_y_local", float(bld.get("total_h", 8.8))))
		var r_spawn: Vector3 = l2w.call(Vector3(0.0, ry + 0.12, 1.0)) as Vector3
		var r_walk: Vector3 = l2w.call(Vector3(2.2, ry + 0.06, -1.5)) as Vector3
		player_ctrl.call("teleport_clean_with_party", r_spawn, 180.0, 0.0, true)
		await _wait_frames(12, 8)
		var walked_ok: bool = await _walk_real_to(r_walk, 0.90, 160, false, 0.0)
		await _wait_frames(8, 4)
		var on_roof: bool = bool(bld.get("on_rooftop", false)) and not bool(bld.get("is_inside", true))
		var rg: Node3D = bld.get("rooftop_grp", null) as Node3D
		var r_vis: bool = rg != null and rg.is_visible_in_tree()
		var r_ok: bool = walked_ok and on_roof and r_vis
		if r_ok:
			roof_passed += 1
		roof_results.append({"id": bid, "pass": r_ok, "on_rooftop": on_roof, "rooftop_visible": r_vis})

	var jump_height: float = 0.0
	var pk_route_ok: bool = false
	var pk_routes: Array = terrain_builder.call("get_parkour_routes") as Array if (terrain_builder != null and terrain_builder.has_method("get_parkour_routes")) else []
	if not pk_routes.is_empty() and pk_routes[0] is Dictionary:
		var r0: Dictionary = pk_routes[0] as Dictionary
		var s0: Vector3 = r0.get("start_pos", Vector3(0.0, 18.0, 44.5)) as Vector3
		var steps: Array = r0.get("step_tops", []) as Array
		var goal: Vector3 = r0.get("goal_pos", s0) as Vector3
		player_ctrl.call("teleport_clean_with_party", s0 + Vector3(0.0, 0.12, 0.0), 0.0, 0.0, true)
		await _wait_frames(8, 6)
		var base_y: float = player_ctrl.player_body.global_position.y
		_send_key(KEY_SPACE, true)
		for _jf: int in range(32):
			if _jf >= 4:
				_send_key(KEY_SPACE, false)
			Input.flush_buffered_events()
			await get_tree().physics_frame
			jump_height = maxf(jump_height, player_ctrl.player_body.global_position.y - base_y)
		_release_all_keys()

		var reached_steps: int = 0
		for si: int in range(steps.size()):
			var st_pt: Vector3 = steps[si] as Vector3
			var step_tol: float = 1.05 if (si == steps.size() - 1) else 0.52
			var ok_hop: bool = await _jump_walk_to(st_pt, step_tol, 210)
			if ok_hop:
				reached_steps += 1
		var p_after_steps: Vector3 = player_ctrl.player_body.global_position
		var ok_goal: bool = (
			player_ctrl.player_body.is_on_floor()
			and Vector2(goal.x - p_after_steps.x, goal.z - p_after_steps.z).length() <= 1.25
			and absf(goal.y - p_after_steps.y) <= 0.45
		)
		if not ok_goal:
			ok_goal = await _jump_walk_to(goal, 1.15, 210)
		pk_route_ok = ok_goal and reached_steps >= steps.size() and steps.size() > 0

	var town_chests_opened: int = 0
	var town_chests_total: int = 0
	var gs: Node = get_node_or_null("/root/GameState")
	for c: Dictionary in _chests:
		var cid: String = str(c.get("id", ""))
		if cid in _harbor_chest_ids or cid in _outskirts_chest_ids or cid in _r37_highlands_chest_ids:
			continue
		town_chests_total += 1
		if await _approach_and_open_chest(c, gs):
			town_chests_opened += 1

	var ok_all: bool = (
		br_passed >= 5 and bridges.size() >= 5
		and roof_passed >= 4
		and jump_height >= 1.05 and pk_route_ok
		and town_chests_opened == 15 and town_chests_total == 15 and _chests.size() == 28
	)
	return {
		"pass": ok_all,
		"bridges_total": bridges.size(),
		"bridges_passed": br_passed,
		"bridge_details": br_results,
		"rooftops_passed": roof_passed,
		"rooftop_details": roof_results,
		"parkour_jumped_height_m": snappedf(jump_height, 0.01),
		"parkour_route_ok": pk_route_ok,
		"chests_total": _chests.size(),
		"town_chests_total": town_chests_total,
		"chests_opened": town_chests_opened,
	}


func _gate_outskirts_bridge_mon_r35() -> Dictionary:
	# Verifies inherited R35 outskirts bridge, POIs, culling, and R35 10 monsters + 3 outskirts chests
	# cleanly while allowing R37's superset (17 total monsters, 28 total chests).
	if outskirts_builder == null or not outskirts_builder.has_method("get_outskirts_stats"):
		return {"pass": false, "error": "missing_outskirts_builder"}
	var stats: Dictionary = outskirts_builder.call("get_outskirts_stats") as Dictionary
	var b_len: float = float(stats.get("bridge_length_m", 0.0))
	var b_piers: int = int(stats.get("bridge_piers", 0))
	var w_tufts: int = int(stats.get("wheat_tufts", 0))
	var g_tufts: int = int(stats.get("grass_tufts", 0))
	var trees: int = int(stats.get("trees", 0))
	var onpcs: int = int(stats.get("outskirts_npcs", 0))
	var ochests: int = int(stats.get("outskirts_chests", 0))
	var has_npass: bool = bool(stats.get("has_north_pass_exit", false))

	if player_ctrl.has_method("set_camera_mode"):
		player_ctrl.call("set_camera_mode", "overhead", true)
	if player_ctrl.has_method("set_seamless_building_state"):
		player_ctrl.call("set_seamless_building_state", "", -1, "", false, NAN, Vector3.ZERO)

	var max_fade: float = _get_fade_alpha_now()
	var min_bridge_y: float = 999.0
	player_ctrl.call("teleport_clean_with_party", Vector3(0.0, 9.05, -84.0), 180.0, 0.0, true)
	await _wait_frames(8, 5)
	var b_wps: Array[Vector3] = [
		Vector3(0.0, 9.05, -91.5),
		Vector3(0.0, 9.88, -122.0),
		Vector3(0.0, 9.05, -158.0),
	]
	var bridge_walk_ok: bool = true
	for bw: Vector3 in b_wps:
		var ok_bw: bool = await _walk_real_to(bw, 1.20, 380, true, 0.0)
		max_fade = maxf(max_fade, _get_fade_alpha_now())
		min_bridge_y = minf(min_bridge_y, player_ctrl.player_body.global_position.y)
		if not ok_bw:
			bridge_walk_ok = false
	bridge_walk_ok = bridge_walk_ok and (max_fade == 0.0) and (min_bridge_y >= 8.5)

	var poi_specs: Array[Array] = [
		["caravan_camp", Vector3(16.0, _sample_outskirts_y(16.0, -173.0, 9.0), -173.0)],
		["wheat_mill", Vector3(-50.0, _sample_outskirts_y(-50.0, -204.0, 10.8), -204.0)],
		["brook_bridge", Vector3(52.0, _sample_outskirts_y(52.0, -196.0, 9.0) + 0.3, -196.0)],
		["vista_overlook", Vector3(58.0, _sample_outskirts_y(58.0, -158.0, 10.6), -158.0)],
		["ancient_ruins", Vector3(0.0, _sample_outskirts_y(0.0, -250.0, 12.0), -250.0)],
		["north_pass", Vector3(0.0, _sample_outskirts_y(0.0, -280.0, 12.5), -280.0)],
	]
	var pois_visited: int = 0
	for ps: Array in poi_specs:
		var p_base: Vector3 = ps[1] as Vector3
		player_ctrl.call("teleport_clean_with_party", p_base + Vector3(0.0, 0.08, 0.0), 180.0, 0.0, true)
		await _wait_frames(6, 3)
		var ok_poi: bool = await _walk_real_to(p_base + Vector3(1.4, 0.08, 0.0), 0.70, 140, false, 0.0)
		if ok_poi:
			pois_visited += 1

	var npass_res: Dictionary = interaction_mgr.interact_with_id("outskirts_north_pass_exit") if interaction_mgr != null else {}
	await _wait_frames(3, 1)
	if interaction_mgr != null:
		interaction_mgr.close_active_ui()
	var npass_interact_ok: bool = bool(npass_res.get("ok", false))

	var cull_town_hidden_ok: bool = true
	var cull_outskirts_vis_ok: bool = true
	if outskirts_builder.has_method("update_distance_culling"):
		outskirts_builder.call("update_distance_culling", Vector3(2.8, 18.0, 44.5))
		for mmi_c: MultiMeshInstance3D in _find_outskirts_foliage_mmis():
			if mmi_c.visible:
				cull_town_hidden_ok = false
		outskirts_builder.call("update_distance_culling", Vector3(0.0, 14.0, -340.0))
		for mmi_c2: MultiMeshInstance3D in _find_outskirts_foliage_mmis():
			if not mmi_c2.visible:
				cull_outskirts_vis_ok = false

	var diag_m: Dictionary = monster_mgr.call("get_monster_diagnostics") as Dictionary if (monster_mgr != null and monster_mgr.has_method("get_monster_diagnostics")) else {}
	var total_mon: int = int(diag_m.get("total_monsters", 0))
	var markers: Array = monster_mgr.call("get_monster_markers") as Array if (monster_mgr != null and monster_mgr.has_method("get_monster_markers")) else []
	var species_set: Dictionary = {}
	var target_mon_id: String = ""
	var target_mon_pos: Vector3 = Vector3.ZERO
	for mv: Variant in markers:
		if mv is Dictionary:
			var md: Dictionary = mv as Dictionary
			var mk: String = str(md.get("kind", ""))
			if not mk.is_empty():
				species_set[mk] = true
			if target_mon_id.is_empty() and mk in ["mon_slime", "mon_wolf", "mon_skeleton"]:
				target_mon_id = str(md.get("id", ""))
				target_mon_pos = md.get("pos", Vector3.ZERO) as Vector3
	var species_ok: bool = (
		species_set.has("mon_slime")
		and species_set.has("mon_wolf")
		and species_set.has("mon_skeleton")
		and species_set.has("mon_ruin_knight")
	)

	var alert_triggered_ok: bool = false
	var encounter_hook_ok: bool = false
	if not target_mon_id.is_empty() and monster_mgr != null:
		var chosen_p: Vector3 = target_mon_pos + Vector3(0.0, 0.0, 4.6)
		for off_m: Vector3 in [Vector3(0.0, 0.0, 4.6), Vector3(4.6, 0.0, 0.0), Vector3(-4.6, 0.0, 0.0), Vector3(0.0, 0.0, -4.6)]:
			var cand_m: Vector3 = target_mon_pos + off_m
			cand_m.y = _sample_outskirts_y(cand_m.x, cand_m.z, target_mon_pos.y) + 0.06
			if absf(cand_m.y - target_mon_pos.y) <= 0.8 and (not player_ctrl.has_method("_is_capsule_clear") or bool(player_ctrl.call("_is_capsule_clear", player_ctrl.player_body, cand_m))):
				chosen_p = cand_m
				break
		player_ctrl.call("teleport_clean_with_party", chosen_p, 180.0, 0.0, true)
		_set_playable_active(true, true)
		for _mf: int in range(90):
			await get_tree().process_frame
			var dm_now: Dictionary = monster_mgr.call("get_monster_diagnostics") as Dictionary
			if int(dm_now.get("alert_count", 0)) >= 1:
				alert_triggered_ok = true
				break
		var ev_before: int = _encounter_events_count
		var enc_res: Variant = monster_mgr.call("trigger_outskirts_encounter", target_mon_id, "interact")
		if enc_res is Dictionary:
			var ed: Dictionary = enc_res as Dictionary
			encounter_hook_ok = bool(ed.get("ok", false)) and bool(ed.get("battle_hook_ready", false)) and (_encounter_events_count > ev_before)
		await _wait_frames(4, 2)
		if interaction_mgr != null:
			interaction_mgr.close_active_ui()
		if ui_hud != null and ui_hud.has_method("hide_dialogue"):
			ui_hud.call("hide_dialogue")
		if ui_hud != null and ui_hud.has_method("clear_toast_instant"):
			ui_hud.call("clear_toast_instant")

	var gs: Node = get_node_or_null("/root/GameState")
	var out_chests_opened: int = 0
	for cid: String in _outskirts_chest_ids:
		if _chests_by_id.has(cid):
			if await _approach_and_open_chest(_chests_by_id[cid] as Dictionary, gs):
				out_chests_opened += 1
	var total_opened: int = _count_opened_chests()
	var r35_chests_opened: int = rpg_state.get_opened_chests().size() if rpg_state != null else 0

	var ok: bool = (
		b_len >= 60.0 and b_piers >= 4 and w_tufts >= 2500 and g_tufts >= 2000
		and trees >= 20 and onpcs >= 2 and ochests >= 3 and out_chests_opened == 3
		and has_npass and npass_interact_ok and bridge_walk_ok and pois_visited >= 6
		and cull_town_hidden_ok and cull_outskirts_vis_ok
		and total_mon >= 10 and markers.size() >= 10 and species_ok
		and alert_triggered_ok and encounter_hook_ok
		and total_opened >= 20 and _chests.size() >= 20 and r35_chests_opened >= 20
	)
	return {
		"pass": ok,
		"bridge_length_m": snappedf(b_len, 0.1),
		"bridge_piers": b_piers,
		"bridge_walk_ok": bridge_walk_ok,
		"wheat_tufts": w_tufts,
		"grass_tufts": g_tufts,
		"trees": trees,
		"outskirts_npcs": onpcs,
		"outskirts_chests_reported": ochests,
		"outskirts_chests_opened": out_chests_opened,
		"npass_interact_ok": npass_interact_ok,
		"pois_visited": pois_visited,
		"cull_town_hidden_ok": cull_town_hidden_ok,
		"cull_outskirts_vis_ok": cull_outskirts_vis_ok,
		"total_monsters": total_mon,
		"marker_count": markers.size(),
		"monster_species_ok": species_ok,
		"alert_triggered_ok": alert_triggered_ok,
		"encounter_hook_ok": encounter_hook_ok,
		"total_chests_opened": total_opened,
		"r35_chests_claimed": r35_chests_opened,
	}


func _gate_r37_emerald_highlands() -> Dictionary:
	_force_combat_end_quiet()
	if monster_mgr != null and monster_mgr.has_method("restore_all_monsters"):
		monster_mgr.call("restore_all_monsters")
	_prepare_lv9_showcase_party()
	_set_playable_active(true, true)
	player_ctrl.call("set_camera_mode", "overhead", true)

	if outskirts_builder == null or not outskirts_builder.has_method("get_outskirts_stats"):
		return {"pass": false, "error": "missing_r37_highlands_builder"}

	var stats: Dictionary = outskirts_builder.call("get_outskirts_stats") as Dictionary
	var zones_built: int = int(stats.get("zones_built", 0))
	var hl_chests_built: int = int(stats.get("highlands_chests", 0))
	var amber_fl: int = int(stats.get("highlands_amber_flowers", 0))
	var sky_fl: int = int(stats.get("highlands_sky_flowers", 0))
	var pass_opened: bool = bool(stats.get("north_pass_opened", false))

	# 1. Seamless walk straight through opened North Pass (`z = -282 -> -312`) into Zone 6
	var max_fade: float = _get_fade_alpha_now()
	player_ctrl.call("teleport_clean_with_party", Vector3(0.0, _sample_outskirts_y(0.0, -282.0, 12.5) + 0.08, -282.0), 180.0, 0.0, true)
	await _wait_frames(8, 4)
	var pass_walk_ok: bool = true
	for pw: Vector3 in [
		Vector3(0.0, _sample_outskirts_y(0.0, -293.0, 13.25) + 0.08, -293.0),
		Vector3(0.0, _sample_outskirts_y(0.0, -310.0, 14.0) + 0.08, -310.0),
	]:
		var w_ok: bool = await _walk_real_to(pw, 1.15, 360, true, 0.0)
		max_fade = maxf(max_fade, _get_fade_alpha_now())
		if not w_ok:
			pass_walk_ok = false
	pass_walk_ok = pass_walk_ok and (max_fade == 0.0) and player_ctrl.player_body.global_position.z <= -308.0

	# 2. Continuous Grand Stairway climb (`z=-380 -> -414`, Y 14 -> 26m) + Zones 6..9 POIs
	var poi_targets: Array[Array] = [
		["z6_campfire", Vector3(-10.5, _sample_outskirts_y(-10.5, -312.2, 14.0), -312.2)],
		["z7_timber_bridge", Vector3(35.0, _sample_outskirts_y(35.0, -364.0, 13.0), -364.0)],
		["z7_pavilion", Vector3(48.0, _sample_outskirts_y(48.0, -364.0, 12.6), -364.0)],
		["z8_windmill", Vector3(-52.0, _sample_outskirts_y(-52.0, -382.0, 21.0), -382.0)],
		["z9_altar", Vector3(0.0, _sample_outskirts_y(0.0, -442.0, 26.0), -442.0)],
	]
	var pois_reached: int = 0
	var zone_titles: Dictionary = {}
	for p_item: Array in poi_targets:
		var pt: Vector3 = p_item[1] as Vector3
		player_ctrl.call("teleport_clean_with_party", pt + Vector3(0.0, 0.08, 0.8), 180.0, 0.0, true)
		await _wait_frames(6, 3)
		if await _walk_real_to(pt + Vector3(0.0, 0.08, 0.0), 0.90, 160, false, 0.0):
			pois_reached += 1
		if ui_hud != null:
			ui_hud.set_area_by_position(pt, false, "", "")
			zone_titles[str(ui_hud.get("_current_area_key"))] = true

	var grand_stair_walk_ok: bool = true
	player_ctrl.call("teleport_clean_with_party", Vector3(0.0, _sample_outskirts_y(0.0, -380.0, 14.0) + 0.08, -380.0), 180.0, 0.0, true)
	await _wait_frames(6, 3)
	for sw: Vector3 in [
		Vector3(0.0, _sample_outskirts_y(0.0, -394.0, 22.0) + 0.08, -394.0),
		Vector3(0.0, _sample_outskirts_y(0.0, -412.0, 26.0) + 0.08, -412.0),
	]:
		if not await _walk_real_to(sw, 1.35, 360, true, 0.0):
			grand_stair_walk_ok = false
	grand_stair_walk_ok = grand_stair_walk_ok and player_ctrl.player_body.global_position.y >= 25.0

	# 3. Highlands Ranger NPC + Campfire Rest (full party heal) + Sacred Windbell Altar lore
	var ranger_ok: bool = false
	if interaction_mgr != null:
		var r_res: Dictionary = interaction_mgr.interact_with_id("npc_highlands_ranger")
		ranger_ok = bool(r_res.get("ok", false))
		interaction_mgr.close_active_ui()

	var altar_ok: bool = false
	if interaction_mgr != null:
		var a_res: Dictionary = interaction_mgr.interact_with_id("cloudcliff_windbell_altar")
		altar_ok = bool(a_res.get("ok", false))
		interaction_mgr.close_active_ui()

	var campfire_heal_ok: bool = false
	if rpg_state != null:
		rpg_state.set_hero_hp("aren", 12)
		var st_dmg: Dictionary = rpg_state.get_hero_stats("aren")
		var camp_p: Vector3 = Vector3(-11.2, _sample_outskirts_y(-11.2, -312.2, 14.0) + 0.08, -312.2)
		player_ctrl.call("teleport_clean_with_party", camp_p, 180.0, 0.0, true)
		await _wait_frames(10, 4)
		await _tap_key_async(KEY_E)
		await _wait_frames(6, 2)
		if interaction_mgr != null:
			interaction_mgr.close_active_ui()
		var st_healed: Dictionary = rpg_state.get_hero_stats("aren")
		campfire_heal_ok = (int(st_dmg.get("hp", 999)) < int(st_healed.get("max_hp", 100))) and (int(st_healed.get("hp", 0)) == int(st_healed.get("max_hp", 100))) and (_r37_campfire_rest_count >= 1)

	# 4. Sync previously opened town/harbor/outskirts chests into rpg_state (since
	# _gate_r35_growth_shop_save resets rpg_state), then open all 8 R37 Highlands chests -> 28/28
	if rpg_state != null:
		for c_prev: Dictionary in _chests:
			var cp_id: String = str(c_prev.get("id", ""))
			if bool(c_prev.get("opened", false)) and not (cp_id in _r37_highlands_chest_ids):
				if not rpg_state.get_opened_chests().has(cp_id):
					rpg_state.claim_chest_reward(cp_id, 0)
	var gs: Node = get_node_or_null("/root/GameState")
	var hl_chests_opened: int = 0
	for cid: String in _r37_highlands_chest_ids:
		if _chests_by_id.has(cid):
			if await _approach_and_open_chest(_chests_by_id[cid] as Dictionary, gs):
				hl_chests_opened += 1
	var total_opened: int = _count_opened_chests()
	var rpg_opened: int = rpg_state.get_opened_chests().size() if rpg_state != null else 0

	# 5. Monster roster (17 total, 7 highlands) & calibrated species heights + Boss Cliff Golem combat
	var diag_m: Dictionary = monster_mgr.call("get_monster_diagnostics") as Dictionary if (monster_mgr != null and monster_mgr.has_method("get_monster_diagnostics")) else {}
	var cal_h: Dictionary = monster_mgr.call("get_calibrated_heights") as Dictionary if (monster_mgr != null and monster_mgr.has_method("get_calibrated_heights")) else {}
	var sp_h: Dictionary = cal_h.get("measured_by_species", {}) as Dictionary
	var heights_ok: bool = (
		absf(float(sp_h.get("mon_boar", 0.0)) - 1.18) < 0.04
		and absf(float(sp_h.get("mon_wind_hawk", 0.0)) - 1.32) < 0.04
		and absf(float(sp_h.get("mon_cliff_golem", 0.0)) - 2.45) < 0.04
	)

	var g_pos: Vector3 = Vector3(0.0, 26.0, -430.0)
	player_ctrl.call("teleport_clean_with_party", g_pos + Vector3(-2.4, 0.0, 1.5), 118.0, 0.0, true)
	await _wait_frames(6, 3)
	var golem_start_ok: bool = combat_engine.start_encounter([{"species_id": "mon_cliff_golem", "world_monster_id": "cliff_golem_boss_1", "level": 13, "pos": g_pos, "is_unique": true}], g_pos, "cliff_golem_boss_1")
	await _wait_frames(10, 3)
	var golem_combat_h: float = 0.0
	var en_arr: Variant = combat_engine.get("_enemies")
	if en_arr is Array and not (en_arr as Array).is_empty() and (en_arr as Array)[0] is Dictionary:
		golem_combat_h = float(combat_engine.call("_get_enemy_visual_h", (en_arr as Array)[0]))
	combat_engine.trigger_art(0)
	await _wait_frames(4, 2)
	_force_combat_end_quiet()

	# 6. Minimap Highlands domain & HUD check
	player_ctrl.call("teleport_clean_with_party", Vector3(-12.0, 14.0, -340.0), 180.0, 0.0, true)
	if ui_hud != null:
		ui_hud.set_area_by_position(Vector3(-12.0, 14.0, -340.0), false, "", "")
	_tick_minimap_viewport_cache(1.0, true)
	await _wait_frames(6, 2)
	var hud_d: Dictionary = ui_hud.call("get_r37_hud_diagnostics") as Dictionary if (ui_hud != null and ui_hud.has_method("get_r37_hud_diagnostics")) else {}

	if ui_hud != null and ui_hud.has_method("clear_toast_instant"):
		ui_hud.call("clear_toast_instant")
	if interaction_mgr != null:
		interaction_mgr.close_active_ui()

	var ok: bool = (
		zones_built == 9 and pass_opened and pass_walk_ok
		and hl_chests_built == 8 and hl_chests_opened == 8
		and _chests.size() == 28 and total_opened == 28 and rpg_opened >= 28
		and amber_fl >= 300 and sky_fl >= 150
		and pois_reached == poi_targets.size() and zone_titles.size() >= 4
		and grand_stair_walk_ok and ranger_ok and altar_ok and campfire_heal_ok
		and int(diag_m.get("total_monsters", 0)) == 17
		and int(diag_m.get("highlands_monster_count", 0)) == 7
		and heights_ok and golem_start_ok and absf(golem_combat_h - 2.45) < 0.08
		and bool(hud_d.get("highlands_domain", false))
		and int(hud_d.get("offscreen_controls", 0)) == 0
	)
	return {
		"pass": ok,
		"zones_built": zones_built,
		"north_pass_opened": pass_opened,
		"pass_walk_ok": pass_walk_ok,
		"pois_reached": pois_reached,
		"zone_titles_count": zone_titles.size(),
		"grand_stair_walk_ok": grand_stair_walk_ok,
		"ranger_ok": ranger_ok,
		"altar_ok": altar_ok,
		"campfire_heal_ok": campfire_heal_ok,
		"highlands_chests_opened": hl_chests_opened,
		"total_chests": _chests.size(),
		"total_chests_opened": total_opened,
		"rpg_chests_claimed": rpg_opened,
		"total_monsters": int(diag_m.get("total_monsters", 0)),
		"highlands_monsters": int(diag_m.get("highlands_monster_count", 0)),
		"measured_heights": sp_h,
		"golem_combat_h_m": snappedf(golem_combat_h, 0.01),
		"hud_r37_diagnostics": hud_d,
	}


func _run_g4_only() -> int:
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var deliv_dir: String = _project_root().path_join("deliverables/round37")
	_ensure_dir(deliv_dir)
	player_ctrl.set_scripted_input(false)
	_set_playable_active(true, true)
	if ui_hud != null:
		ui_hud.set_controls_help_expanded(false)
	_suppress_live_combat_triggers = true
	var g4: Dictionary = await _gate_g4_perf_r37(deliv_dir)
	_release_all_keys()
	print("[R37 G4_ONLY] %s" % JSON.stringify(g4))
	get_tree().quit(0 if bool(g4.get("pass", false)) else 1)
	return 0 if bool(g4.get("pass", false)) else 1


func _gate_g4_perf_r37(deliv_dir: String) -> Dictionary:
	_prepare_lv9_showcase_party()
	if ui_hud != null and ui_hud.has_method("clear_toast_instant"):
		ui_hud.call("clear_toast_instant")
	var pb: Node3D = get_node_or_null("R33Frame0ShaderPrebind") as Node3D
	if pb != null and player_ctrl != null and player_ctrl.player_cam != null:
		pb.global_position = player_ctrl.player_cam.global_position - player_ctrl.player_cam.global_transform.basis.z * 3.5
	await _wait_frames(8, 3)

	player_ctrl.call("set_camera_mode", "overhead", true)
	if player_ctrl.has_method("reset_camera_user_state"):
		player_ctrl.call("reset_camera_user_state")
	await _wait_frames(8, 4)

	var frame_ms_list: Array[float] = []
	var dc_list: Array[int] = []
	var obj_list: Array[int] = []
	var prim_list: Array[int] = []
	var phases: Array[String] = []
	var gpu_ms_list: Array[float] = []
	var cpu_ms_list: Array[float] = []
	var vp_rid: RID = get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp_rid, true)

	await _tap_key_async(KEY_1)
	_step_seamless_buildings_and_chests(0.05, true)
	await _wait_frames(3, 2)
	var prev_us: int = Time.get_ticks_usec()
	_send_key(KEY_W, true)
	_send_key(KEY_Q, true)
	var t0: int = Time.get_ticks_usec()
	var ph0_frames: int = 0
	while float(Time.get_ticks_usec() - t0) / 1000000.0 < 1.65 or ph0_frames < 120:
		await get_tree().process_frame
		prev_us = _record_perf(prev_us, "ext_plaza_overhead", frame_ms_list, dc_list, obj_list, prim_list, phases)
		gpu_ms_list.append(RenderingServer.viewport_get_measured_render_time_gpu(vp_rid))
		cpu_ms_list.append(RenderingServer.viewport_get_measured_render_time_cpu(vp_rid))
		ph0_frames += 1
		if ph0_frames == 1:
			t0 = Time.get_ticks_usec()
			if pb != null and is_instance_valid(pb):
				pb.visible = false
				pb.queue_free()
				pb = null
	_send_key(KEY_Q, false)
	_send_key(KEY_W, false)

	await _tap_key_async(KEY_V)
	await _wait_frames(2, 2)
	for spot_pair: Array in [
		[KEY_6, "ext_harbor_arcade_free3d", 1.50, KEY_W, KEY_Q],
		[KEY_0, "ext_ancient_ruins_free3d", 1.50, KEY_D, KEY_Q],
	]:
		await _tap_key_async(int(spot_pair[0]) as Key)
		_step_seamless_buildings_and_chests(0.05, true)
		await _wait_frames(8, 4)
		prev_us = Time.get_ticks_usec()
		_send_key(int(spot_pair[3]) as Key, true)
		_send_key(int(spot_pair[4]) as Key, true)
		var ts: int = Time.get_ticks_usec()
		while float(Time.get_ticks_usec() - ts) / 1000000.0 < float(spot_pair[2]):
			await get_tree().process_frame
			prev_us = _record_perf(prev_us, str(spot_pair[1]), frame_ms_list, dc_list, obj_list, prim_list, phases)
			gpu_ms_list.append(RenderingServer.viewport_get_measured_render_time_gpu(vp_rid))
			cpu_ms_list.append(RenderingServer.viewport_get_measured_render_time_cpu(vp_rid))
		_send_key(int(spot_pair[3]) as Key, false)
		_send_key(int(spot_pair[4]) as Key, false)

	# Emerald Highlands Zone 6/7/8/9 Free3D travel phases
	for hl_spot: Array in [
		[Vector3(0.0, 14.08, -310.0), "hl_z6_canyon_free3d", 1.55, KEY_W, KEY_Q],
		[Vector3(24.0, 14.08, -354.0), "hl_z7_waterfall_free3d", 1.65, KEY_D, KEY_E],
		[Vector3(-42.0, 17.58, -356.0), "hl_z8_amber_terraces_free3d", 1.65, KEY_A, KEY_Q],
		[Vector3(0.0, 26.08, -418.0), "hl_z9_cloudcliff_altar_free3d", 1.65, KEY_W, KEY_E],
	]:
		player_ctrl.call("teleport_clean_with_party", hl_spot[0] as Vector3, 180.0, 0.0, true)
		if outskirts_builder != null:
			outskirts_builder.call("update_distance_culling", hl_spot[0] as Vector3)
		await _wait_frames(8, 4)
		prev_us = Time.get_ticks_usec()
		_send_key(int(hl_spot[3]) as Key, true)
		_send_key(int(hl_spot[4]) as Key, true)
		var thl: int = Time.get_ticks_usec()
		while float(Time.get_ticks_usec() - thl) / 1000000.0 < float(hl_spot[2]):
			await get_tree().process_frame
			prev_us = _record_perf(prev_us, str(hl_spot[1]), frame_ms_list, dc_list, obj_list, prim_list, phases)
			gpu_ms_list.append(RenderingServer.viewport_get_measured_render_time_gpu(vp_rid))
			cpu_ms_list.append(RenderingServer.viewport_get_measured_render_time_cpu(vp_rid))
		_send_key(int(hl_spot[3]) as Key, false)
		_send_key(int(hl_spot[4]) as Key, false)

	await _tap_key_async(KEY_V)
	for int_bid: String in ["mayor_manor", "guild_hall"]:
		if _buildings_by_id.has(int_bid):
			var b: Dictionary = _buildings_by_id[int_bid] as Dictionary
			var l2w: Callable = b["local_to_world"] as Callable
			player_ctrl.call("teleport_clean_with_party", l2w.call(Vector3(0.0, 0.06, 2.6)) as Vector3, 180.0, 0.0, true)
			_step_seamless_buildings_and_chests(0.45, true)
			await _wait_frames(8, 4)
			prev_us = Time.get_ticks_usec()
			_send_key(KEY_W, true)
			var ti: int = Time.get_ticks_usec()
			while float(Time.get_ticks_usec() - ti) / 1000000.0 < 1.45:
				await get_tree().process_frame
				prev_us = _record_perf(prev_us, "int_seamless_%s" % int_bid, frame_ms_list, dc_list, obj_list, prim_list, phases)
				gpu_ms_list.append(RenderingServer.viewport_get_measured_render_time_gpu(vp_rid))
				cpu_ms_list.append(RenderingServer.viewport_get_measured_render_time_cpu(vp_rid))
			_send_key(KEY_W, false)

	# R37 Live Heavy VFX Combat Phase on +26m Cloudcliff Altar vs Lv.13 Cliff Golem
	player_ctrl.call("set_camera_mode", "overhead", true)
	var c_pos: Vector3 = Vector3(0.0, 26.0, -430.0)
	player_ctrl.call("teleport_clean_with_party", c_pos + Vector3(0.0, 0.0, 2.6), 180.0, 0.0, true)
	if outskirts_builder != null:
		outskirts_builder.call("update_distance_culling", c_pos)
	_step_seamless_buildings_and_chests(0.05, true)
	await _wait_frames(6, 3)
	combat_engine.start_encounter([{"species_id": "mon_cliff_golem", "world_monster_id": "cliff_golem_boss_1", "level": 13, "pos": c_pos, "is_unique": true}], c_pos, "cliff_golem_boss_1")
	await _wait_frames(2, 1)
	prev_us = Time.get_ticks_usec()
	var tc1: int = Time.get_ticks_usec()
	var art_tick: int = 0
	var c1_frames: int = 0
	while (float(Time.get_ticks_usec() - tc1) / 1000000.0 < 1.85 or c1_frames < 200) and combat_engine.is_in_combat():
		await get_tree().process_frame
		prev_us = _record_perf(prev_us, "r37_combat_golem_hd2d", frame_ms_list, dc_list, obj_list, prim_list, phases)
		gpu_ms_list.append(RenderingServer.viewport_get_measured_render_time_gpu(vp_rid))
		cpu_ms_list.append(RenderingServer.viewport_get_measured_render_time_cpu(vp_rid))
		c1_frames += 1
		art_tick += 1
		if art_tick == 40:
			combat_engine.trigger_art(0)
		elif art_tick == 90:
			combat_engine.trigger_art(3)
		elif art_tick == 140:
			combat_engine.set("_concert_gauge", 300.0)
			combat_engine.trigger_concert_chain_attack()
		elif art_tick == 144 and bool(combat_engine.get_combat_hud_snapshot().get("chain_attack_active", false)):
			combat_engine.select_chain_attack_art(0)
		elif art_tick == 180 and bool(combat_engine.get_combat_hud_snapshot().get("chain_attack_active", false)):
			combat_engine.select_chain_attack_art(0)
	if bool(combat_engine.get_combat_hud_snapshot().get("chain_attack_active", false)):
		combat_engine.select_chain_attack_art(0)
	if combat_engine.is_in_combat():
		await _tap_key_async(KEY_V)
		await _wait_frames(2, 1)
		prev_us = Time.get_ticks_usec()
		var tc2: int = Time.get_ticks_usec()
		var c2_frames: int = 0
		while (float(Time.get_ticks_usec() - tc2) / 1000000.0 < 1.5 or c2_frames < 160 or frame_ms_list.size() < 1560) and combat_engine.is_in_combat():
			await get_tree().process_frame
			prev_us = _record_perf(prev_us, "r37_combat_golem_free3d", frame_ms_list, dc_list, obj_list, prim_list, phases)
			gpu_ms_list.append(RenderingServer.viewport_get_measured_render_time_gpu(vp_rid))
			cpu_ms_list.append(RenderingServer.viewport_get_measured_render_time_cpu(vp_rid))
			c2_frames += 1
			if c2_frames == 40:
				combat_engine.trigger_art(3)
	_force_combat_end_quiet()
	RenderingServer.viewport_set_measure_render_time(vp_rid, false)
	player_ctrl.call("set_camera_mode", "overhead", true)
	if monster_mgr != null and monster_mgr.has_method("restore_all_monsters"):
		monster_mgr.call("restore_all_monsters")
	if monster_mgr != null and monster_mgr.has_method("set_all_badges_visible"):
		monster_mgr.call("set_all_badges_visible", true)

	var ph_order: Array[String] = []
	var ph_stats: Dictionary = {}
	for i_p: int in range(frame_ms_list.size()):
		var pn: String = phases[i_p]
		if not ph_stats.has(pn):
			ph_order.append(pn)
			ph_stats[pn] = {"n": 0, "ms": 0.0, "max_ms": 0.0, "gpu": 0.0, "cpu": 0.0, "dc": 0}
		var ps: Dictionary = ph_stats[pn] as Dictionary
		var fms: float = frame_ms_list[i_p]
		ps["n"] = int(ps["n"]) + 1
		ps["ms"] = float(ps["ms"]) + fms
		ps["max_ms"] = maxf(float(ps["max_ms"]), fms)
		ps["gpu"] = float(ps["gpu"]) + (gpu_ms_list[i_p] if i_p < gpu_ms_list.size() else 0.0)
		ps["cpu"] = float(ps["cpu"]) + (cpu_ms_list[i_p] if i_p < cpu_ms_list.size() else 0.0)
		ps["dc"] = int(ps["dc"]) + dc_list[i_p]
		if i_p >= 60 and fms > 16.5:
			print("[R37 G4 SPIKE] f=%d phase=%s ms=%.2f gpu=%.2f cpu=%.2f dc=%d" % [
				i_p, pn, fms,
				gpu_ms_list[i_p] if i_p < gpu_ms_list.size() else 0.0,
				cpu_ms_list[i_p] if i_p < cpu_ms_list.size() else 0.0,
				dc_list[i_p]
			])
	for pn_out: String in ph_order:
		var ps2: Dictionary = ph_stats[pn_out] as Dictionary
		var cnt: float = maxf(1.0, float(ps2["n"]))
		print("[R37 G4 PHASE] %-28s n=%3d avg=%.2f max=%.2f gpu=%.2f cpu=%.2f dc=%d" % [
			pn_out, int(ps2["n"]), float(ps2["ms"]) / cnt, float(ps2["max_ms"]),
			float(ps2["gpu"]) / cnt, float(ps2["cpu"]) / cnt, int(round(float(ps2["dc"]) / cnt))
		])

	var csv_lines: Array[String] = ["frame,frame_ms,draw_calls,objects,primitives,phase"]
	for i: int in range(frame_ms_list.size()):
		csv_lines.append("%d,%.3f,%d,%d,%d,%s" % [i, frame_ms_list[i], dc_list[i], obj_list[i], prim_list[i], phases[i]])
	var f_csv: FileAccess = FileAccess.open(deliv_dir.path_join("real_play_frame_times_r37.csv"), FileAccess.WRITE)
	if f_csv != null:
		f_csv.store_string("\n".join(csv_lines) + "\n")
		f_csv.close()

	var all_st: Dictionary = _compute_stats(frame_ms_list)
	var cold_slice: Array[float] = []
	var steady_slice: Array[float] = []
	for i: int in range(frame_ms_list.size()):
		if i < 60:
			cold_slice.append(frame_ms_list[i])
		else:
			steady_slice.append(frame_ms_list[i])
	var cold_st: Dictionary = _compute_stats(cold_slice)
	var steady_st: Dictionary = _compute_stats(steady_slice)
	var cold_af1: Array[float] = []
	for i: int in range(2, cold_slice.size()):
		cold_af1.append(cold_slice[i])
	var cold_af1_st: Dictionary = _compute_stats(cold_af1)

	var dc_sum: int = 0
	var dc_max: int = 0
	for dcv: int in dc_list:
		dc_sum += dcv
		dc_max = maxi(dc_max, dcv)
	var n: int = maxi(1, dc_list.size())
	var post_f1_spikes: int = int(steady_st["spikes_over_33ms"]) + int(cold_af1_st["spikes_over_33ms"])
	var pass_ok: bool = (
		frame_ms_list.size() >= 1500
		and float(steady_st["avg_fps"]) >= 60.0
		and float(steady_st["low_1pct_fps"]) >= 55.0
		and float(steady_st["low_01pct_fps"]) >= 45.0
		and post_f1_spikes == 0
	)
	var perf_summary: Dictionary = {
		"pass": pass_ok,
		"frames": frame_ms_list.size(),
		"avg_fps": all_st["avg_fps"],
		"low_1pct_fps": all_st["low_1pct_fps"],
		"low_01pct_fps": all_st["low_01pct_fps"],
		"max_ms": all_st["max_ms"],
		"spikes_over_33ms": all_st["spikes_over_33ms"],
		"post_f1_spikes_over_33ms": post_f1_spikes,
		"cold_start": cold_st,
		"steady_state": steady_st,
		"draw_calls_avg": dc_sum / n,
		"draw_calls_max": dc_max,
	}
	var perf_samples: Dictionary = perf_summary.duplicate(true)
	perf_samples["frame_ms_samples"] = frame_ms_list
	perf_samples["draw_call_samples"] = dc_list
	perf_samples["phase_labels"] = phases
	_write_json(deliv_dir.path_join("perf_samples_r37.json"), perf_samples)
	return perf_summary
