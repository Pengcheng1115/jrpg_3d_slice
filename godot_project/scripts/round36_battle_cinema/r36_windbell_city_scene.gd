extends R35WindbellCityScene
class_name R36WindbellCityScene

## Round 36 Battle Arena Remodel, Combat Shaders/Particles/Lighting,
## Tactical Framing, Movie-Grade Cut-in HUD & 1080p GPU Gate Scene.
## Supported CLI user args (`-- <args>`):
##   --r36-mode=play              Interactive 4-tier city + harbor + R36 outskirts & cinema combat (default)
##   --r36-mode=capture_showcase  Capture 15 x 1920x1080 real GPU showcase panels (`11` composed in Python)
##   --r36-mode=verify_gate       Run strict R36 1080p RTX 3060 GPU hard gates (`real_play_gate_r36.json`)
##   --r36-mode=g4_only           Run R36 real-play + heavy-VFX combat frame-time gate only

const R36_MATS_SCRIPT_PATH: String = "res://scripts/round36_battle_cinema/r36_materials.gd"
const R36_RIG_SCRIPT_PATH: String = "res://scripts/round36_battle_cinema/r36_lighting_rig.gd"
const R36_OUTSKIRTS_SCRIPT_PATH: String = "res://scripts/round36_battle_cinema/r36_outskirts_builder.gd"
const R36_PLAYER_SCRIPT_PATH: String = "res://scripts/round36_battle_cinema/r36_player_controller.gd"
const R36_HUD_SCRIPT_PATH: String = "res://scripts/round36_battle_cinema/r36_ui_hud.gd"
const R36_MONSTER_SCRIPT_PATH: String = "res://scripts/round36_battle_cinema/r36_outskirts_monster_manager.gd"
const R36_COMBAT_VFX_SCRIPT_PATH: String = "res://scripts/round36_battle_cinema/r36_combat_vfx.gd"
const R36_COMBAT_ENGINE_SCRIPT_PATH: String = "res://scripts/round36_battle_cinema/r36_combat_engine.gd"

const R36_SHADER_PATHS: Array[String] = [
	"res://shaders/round36_battle_cinema/r36_hd2d_battle_sprite.gdshader",
	"res://shaders/round36_battle_cinema/r36_vfx_slash_arc.gdshader",
	"res://shaders/round36_battle_cinema/r36_vfx_energy_nova.gdshader",
	"res://shaders/round36_battle_cinema/r36_vfx_ground_rune.gdshader",
	"res://shaders/round36_battle_cinema/r36_vfx_tether_stream.gdshader",
	"res://shaders/round36_battle_cinema/r36_hd2d_battle_post_grade.gdshader",
]

var _r36_cutin_signals_seen: int = 0
var _r36_cinema_state_seen: int = 0


func _ready() -> void:
	_parse_args()
	_contract = _load_contract()
	DisplayServer.window_set_title("晨风镇物语 · Round 36 北郊战境重塑与电影级连携战斗")

	if DisplayServer.get_name() != "headless":
		if _mode in ["capture_showcase", "verify_gate", "g4_only"]:
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_size(Vector2i(1920, 1080))
			DisplayServer.window_set_position(Vector2i(0, 0))
			get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
			get_window().size = Vector2i(1920, 1080)

	_build_city()
	await _run_r36_boot_frame0_prewarm()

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


func _run_r36_boot_frame0_prewarm() -> void:
	# Normal boot Frame 0-2 prewarm across ALL modes (including real play) so first combat
	# triggers zero shader, GPU-particle, dynamic-light, ghost, or Cut-in stutter.
	_set_playable_active(true, false)
	var pb: Node3D = get_node_or_null("R33Frame0ShaderPrebind") as Node3D
	var warm_pos: Vector3 = Vector3(2.8, 18.0, 41.0)
	if player_ctrl != null and player_ctrl.player_cam != null:
		warm_pos = player_ctrl.player_cam.global_position - player_ctrl.player_cam.global_transform.basis.z * 3.5
	if pb != null and is_instance_valid(pb):
		pb.global_position = warm_pos
	if combat_vfx != null:
		combat_vfx.visible = true
		if combat_vfx.has_method("prewarm_gpu_particles_frame0"):
			combat_vfx.call("prewarm_gpu_particles_frame0", warm_pos + Vector3(0.0, 4.0, 0.0))
		combat_vfx.call("spawn_slash_arc", warm_pos - Vector3(0.35, 0.0, 0.0), warm_pos + Vector3(0.35, 0.0, 0.0), Color(0.4, 0.95, 1.0), 120.0, 0.35, true)
		combat_vfx.call("spawn_aoe_nova", warm_pos, 0.35, Color(1.0, 0.55, 0.2), "flame")
		combat_vfx.call("spawn_aoe_nova", warm_pos, 0.35, Color(0.95, 0.78, 0.32), "earth")
		combat_vfx.call("spawn_hit_burst", warm_pos, Color(0.55, 0.95, 1.0), 1.0)
		combat_vfx.call("spawn_guard_shield", warm_pos, Vector3(0.0, 0.0, 1.0), true)
		combat_vfx.call("spawn_heal_pulse", warm_pos)
		combat_vfx.call("spawn_pierce_lance", warm_pos, warm_pos + Vector3(0.5, 0.0, 0.0), Color(0.42, 0.96, 0.84), 0.9)
		combat_vfx.call("spawn_ground_scorch", warm_pos, 0.9, Color(0.4, 0.25, 0.15), 1.5)
		combat_vfx.call("spawn_cinema_burst", warm_pos, Color(0.5, 0.95, 0.8), 1.0)
		combat_vfx.call("update_enemy_telegraph", warm_pos, 0.9, 0.5, true)
		combat_vfx.call("update_aggro_tether", warm_pos, warm_pos + Vector3(0.3, 0.0, 0.2), true)
		combat_vfx.step(0.04)
	if lighting_rig != null and lighting_rig.has_method("set_combat_atmosphere"):
		lighting_rig.call("set_combat_atmosphere", 1.0, 1.0, Vector2(0.5, 0.52), 0.65, 1.0)
	if player_ctrl != null and player_ctrl.get("aren_actor") != null:
		var aa_warm: Object = player_ctrl.get("aren_actor") as Object
		if aa_warm.has_method("play_combat_action"):
			aa_warm.call("play_combat_action", "heavy_slash", Vector3(0.0, 0.0, -1.0), 0.12)
		if aa_warm.has_method("set_charge_aura"):
			aa_warm.call("set_charge_aura", true, Color(0.32, 0.95, 1.0), 1.0)
	var cl_node: Control = ui_hud.get("_cutin_layer") as Control if ui_hud != null else null
	var co_node: Control = ui_hud.get("_r35_callout_layer") as Control if ui_hud != null else null
	var ch_ov: Control = ui_hud.get("_cmb_chain_overlay") as Control if ui_hud != null else null
	if ui_hud != null:
		if cl_node != null:
			cl_node.modulate.a = 0.002
		if co_node != null:
			co_node.modulate.a = 0.002
		if ui_hud.has_method("push_combat_callout") and player_ctrl != null:
			ui_hud.call("push_combat_callout", {"text": "0123456789!+", "kind": "chain", "world_pos": warm_pos}, player_ctrl.player_cam)
			ui_hud.call("push_combat_callout", {"text": "0123456789", "kind": "damage", "world_pos": warm_pos + Vector3(0.4, 0.0, 0.0)}, player_ctrl.player_cam)
			ui_hud.call("push_combat_callout", {"text": "烈风斩破衡突刺炽旋刃震岳战吼铁盾倾击裂地重锤守护壁垒星辉群愈圣光枪澄愿庇佑疾穿羽箭", "kind": "skill", "world_pos": warm_pos + Vector3(-0.4, 0.2, 0.0)}, player_ctrl.player_cam)
			ui_hud.call("push_combat_callout", {"text": "⚠古碑狂岚断罪斩嘲讽护盾破衡完美弹反闪避反击侧击暴击", "kind": "combo", "world_pos": warm_pos + Vector3(0.2, -0.2, 0.0)}, player_ctrl.player_cam)
			ui_hud.call("push_combat_callout", {"text": "晨风合奏终曲!0123456789", "kind": "resonance", "world_pos": warm_pos + Vector3(0.0, 0.3, 0.0)}, player_ctrl.player_cam)
		if DisplayServer.get_name() != "headless" and ui_hud.has_method("show_cinema_cutin"):
			if ch_ov != null:
				ch_ov.modulate.a = 0.002
				ch_ov.visible = true
			var warm_cutins: Array[Array] = [
				["aren", "烈风斩破衡突刺炽风旋刃", 1, 1.5, "#64F5C8"],
				["baron", "震岳战吼铁盾倾击裂地重锤壁垒", 2, 2.3, "#F5B841"],
				["lina", "星辉群愈圣光星枪澄风祈愿庇佑", 3, 3.4, "#78E8FF"],
				["mia", "疾风穿羽箭雨碎岩破甲0123456789", 4, 4.5, "#92F57E"],
			]
			for wc_idx: int in range(warm_cutins.size()):
				var wc: Array = warm_cutins[wc_idx]
				ui_hud.call("show_cinema_cutin", str(wc[0]), str(wc[1]), int(wc[2]), float(wc[3]), str(wc[4]))
				if ch_ov != null and ui_hud.has_method("_update_chain_attack_overlay"):
					ui_hud.call("_update_chain_attack_overlay", {
						"step_idx": mini(wc_idx, 2),
						"total_steps": 3,
						"current_hero_id": str(wc[0]),
						"total_damage": 1234 + wc_idx * 567,
					})
				await _wait_frames(1, 0)
		else:
			if ui_hud.has_method("show_cinema_cutin"):
				ui_hud.call("show_cinema_cutin", "aren", "晨风连携", 1, 1.5, "#64F5C8")
			await _wait_frames(2, 1)
	else:
		await _wait_frames(3 if DisplayServer.get_name() != "headless" else 2, 1)

	if ui_hud != null:
		if ch_ov != null:
			ch_ov.visible = false
			ch_ov.modulate.a = 1.0
		ui_hud.set("_prev_chain_key", "")
		if cl_node != null:
			cl_node.modulate.a = 1.0
		if co_node != null:
			co_node.modulate.a = 1.0
		if ui_hud.has_method("hide_cinema_cutin"):
			ui_hud.call("hide_cinema_cutin")
		if ui_hud.has_method("clear_combat_callouts"):
			ui_hud.call("clear_combat_callouts")
	if combat_vfx != null:
		combat_vfx.clear_all()
	if lighting_rig != null and lighting_rig.has_method("set_combat_atmosphere"):
		lighting_rig.call("set_combat_atmosphere", 0.0, 0.0, Vector2(0.5, 0.52), 0.0, 2.0)
	if player_ctrl != null and player_ctrl.get("aren_actor") != null:
		var aa_warm2: Object = player_ctrl.get("aren_actor") as Object
		if aa_warm2.has_method("set_charge_aura"):
			aa_warm2.call("set_charge_aura", false)
		aa_warm2.call("_process", 0.25)


func _parse_args() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--r36-mode="):
			_mode = a.split("=", true, 1)[1].strip_edges()
		elif a.begins_with("--r35-mode="):
			_mode = a.split("=", true, 1)[1].strip_edges()
		elif a.begins_with("--r34-mode="):
			_mode = a.split("=", true, 1)[1].strip_edges()
		elif a.begins_with("--r33-mode="):
			_mode = a.split("=", true, 1)[1].strip_edges()
		elif a.begins_with("--mode="):
			_mode = a.split("=", true, 1)[1].strip_edges()


func _inst_script_with_fallback(primary_path: String, fallback_path: String, label_name: String) -> Node:
	if ResourceLoader.exists(primary_path):
		var obj: Node = _inst_script(primary_path, label_name)
		if obj != null:
			return obj
	return _inst_script(fallback_path, label_name)


func _build_city() -> void:
	kit_script = ResourceLoader.load(R34_KIT_SCRIPT_PATH) as GDScript
	var mats_scr: GDScript = ResourceLoader.load(R36_MATS_SCRIPT_PATH) as GDScript if ResourceLoader.exists(R36_MATS_SCRIPT_PATH) else null
	if mats_scr == null:
		mats_scr = ResourceLoader.load(R35_MATS_SCRIPT_PATH) as GDScript
	if mats_scr == null:
		mats_scr = ResourceLoader.load(R34_MATS_SCRIPT_PATH) as GDScript
	if mats_scr != null:
		mats = mats_scr.new()

	lighting_rig = _inst_script_with_fallback(R36_RIG_SCRIPT_PATH, R34_RIG_SCRIPT_PATH, "R36LightingRig") as Node3D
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

	outskirts_builder = _inst_script_with_fallback(R36_OUTSKIRTS_SCRIPT_PATH, R34_OUTSKIRTS_SCRIPT_PATH, "R36OutskirtsBuilder") as Node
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
			outskirts_builder.call("update_distance_culling", Vector3(0.0, 9.0, -180.0))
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
			print("[R36 BATCH] %s" % JSON.stringify(_batch_stats))

	_batch_static_foliage_to_multimesh(_exterior_root)
	_disable_tiny_interior_prop_shadows_in_buildings()
	_batch_per_building_cutaway_groups()
	_batch_attached_skybridges()
	_enforce_zero_dither_culling(_world_root)
	_disable_multimesh_interp(_world_root)
	_setup_terrain_occlusion_culling()

	if not _contract.has("default_spawn"):
		_contract["default_spawn"] = {"pos": [2.8, 18.0, 44.5], "yaw": 180.0, "cam_yaw": 0.0}

	var rpg_scr: GDScript = ResourceLoader.load(R35_RPG_STATE_SCRIPT_PATH) as GDScript
	if rpg_scr != null:
		rpg_state = rpg_scr.new() as R35RPGState
		if rpg_state != null:
			rpg_state.name = "R35RPGState"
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

	ui_hud = _inst_script_with_fallback(R36_HUD_SCRIPT_PATH, R35_HUD_SCRIPT_PATH, "R36UIHud") as R30UIHud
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

	monster_mgr = _inst_script_with_fallback(R36_MONSTER_SCRIPT_PATH, R35_MONSTER_SCRIPT_PATH, "R36OutskirtsMonsterManager") as Node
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
			combat_vfx.name = "R36CombatVfx"
			combat_vfx.setup(_world_root)
			combat_vfx.visible = false

	var eng_scr: GDScript = ResourceLoader.load(R36_COMBAT_ENGINE_SCRIPT_PATH) as GDScript if ResourceLoader.exists(R36_COMBAT_ENGINE_SCRIPT_PATH) else null
	if eng_scr == null:
		eng_scr = ResourceLoader.load(R35_COMBAT_ENGINE_SCRIPT_PATH) as GDScript
	if eng_scr != null:
		combat_engine = eng_scr.new() as R35CombatEngine
		if combat_engine != null:
			combat_engine.name = "R36CombatEngine"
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


func _collect_pre_batch_meshes(root: Node) -> Array[Dictionary]:
	var out: Array[Dictionary] = super._collect_pre_batch_meshes(root)
	for m: Dictionary in out:
		var nm: String = String(m.get("name", ""))
		var path_s: String = String(m.get("path", ""))
		if not bool(m.get("is_soft_fx", false)):
			for tok: String in [
				"BrazierFlame", "EmberGlow", "AstrolabeGlow", "AstrolabeHalo",
				"RuneShard", "Crystal", "ObeliskFloatingCrystal", "Wildflower", "MossPatch"
			]:
				if tok in nm or tok in path_s:
					m["is_soft_fx"] = true
					break
	return out


func _collect_animated_skip_nodes(skip: Dictionary) -> void:
	super._collect_animated_skip_nodes(skip)
	if outskirts_builder != null:
		for prop_k: String in ["_astrolabe_halos", "_orbiting_shards", "_rune_shards", "_brazier_flames", "_r36_animated_nodes"]:
			var arr_v: Variant = outskirts_builder.get(prop_k)
			if arr_v is Array:
				for item: Variant in (arr_v as Array):
					if item is Node and is_instance_valid(item as Node):
						skip[item] = true
					elif item is Dictionary:
						var dn: Variant = (item as Dictionary).get("node", null)
						if dn is Node and is_instance_valid(dn as Node):
							skip[dn] = true
		for sk: String in ["_astrolabe_halo", "_astrolabe_outer", "_astrolabe_inner", "_obelisk_diamond"]:
			var sn: Variant = outskirts_builder.get(sk)
			if sn is Node and is_instance_valid(sn as Node):
				skip[sn] = true


func _collect_gpu_particle_emitters(root: Node, out_ps: Array[GPUParticles3D]) -> void:
	if root == null:
		return
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back() as Node
		for ch: Node in cur.get_children():
			stack.append(ch)
		if cur is GPUParticles3D:
			out_ps.append(cur as GPUParticles3D)


func _prebind_frame0_pipelines() -> void:
	super._prebind_frame0_pipelines()
	var pb: Node3D = get_node_or_null("R33Frame0ShaderPrebind") as Node3D
	if pb == null:
		return

	# Explicitly prebind all R36 VFX & sprite shaders + Cut-in/decal textures so cold-cache hits produce 0 spikes > 33ms
	var r36_mats: Array[Material] = []
	var decal_tex: Texture2D = ResourceLoader.load("res://assets/round36_battle_cinema/textures/r36_scorch_crater_decal.png") as Texture2D if ResourceLoader.exists("res://assets/round36_battle_cinema/textures/r36_scorch_crater_decal.png") else null
	for sh_p: String in R36_SHADER_PATHS:
		if sh_p.ends_with("post_grade.gdshader") or not ResourceLoader.exists(sh_p):
			continue
		var sh: Shader = ResourceLoader.load(sh_p) as Shader
		if sh != null:
			var sm: ShaderMaterial = ShaderMaterial.new()
			sm.shader = sh
			if sh_p.ends_with("battle_sprite.gdshader"):
				sm.set_shader_parameter("hit_flash", 0.75)
				sm.set_shader_parameter("aura_rim_strength", 1.0)
			elif sh_p.ends_with("ground_rune.gdshader") and decal_tex != null:
				sm.set_shader_parameter("mode", 3)
				sm.set_shader_parameter("use_decal_tex", true)
				sm.set_shader_parameter("decal_tex", decal_tex)
			r36_mats.append(sm)
			if sh_p.ends_with("slash_arc.gdshader"):
				var sm_b: ShaderMaterial = ShaderMaterial.new()
				sm_b.shader = sh
				sm_b.set_shader_parameter("blend_mode", 1.0)
				r36_mats.append(sm_b)

	for hid_pre: String in ["aren", "baron", "lina", "mia"]:
		var cp_pre: String = "res://assets/round36_battle_cinema/cutins/cutin_%s.png" % hid_pre
		if ResourceLoader.exists(cp_pre):
			var ctex: Texture2D = ResourceLoader.load(cp_pre) as Texture2D
			if ctex != null:
				var cmat: StandardMaterial3D = StandardMaterial3D.new()
				cmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				cmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				cmat.albedo_texture = ctex
				r36_mats.append(cmat)

	if outskirts_builder != null:
		var ru_seen: Dictionary = {}
		for mat_item: Material in r36_mats:
			ru_seen[mat_item.get_rid().get_id()] = true
		for ob_node_name: String in [
			"ObeliskFloatingCrystal", "ObeliskAstrolabeGlow_Outer", "ObeliskAstrolabeGlow_Inner",
			"ObeliskRuneShardGlow_0", "BrazierFlame_0", "BrazierEmberGlow_0"
		]:
			var found_n: Node = outskirts_builder.find_child(ob_node_name, true, false)
			if found_n is MeshInstance3D:
				var fmi: MeshInstance3D = found_n as MeshInstance3D
				if fmi.material_override != null and not ru_seen.has(fmi.material_override.get_rid().get_id()):
					ru_seen[fmi.material_override.get_rid().get_id()] = true
					r36_mats.append(fmi.material_override)
				if fmi.mesh != null:
					for fsi: int in range(fmi.mesh.get_surface_count()):
						var fm_s: Material = fmi.mesh.surface_get_material(fsi)
						if fm_s != null and not ru_seen.has(fm_s.get_rid().get_id()):
							ru_seen[fm_s.get_rid().get_id()] = true
							r36_mats.append(fm_s)

	if not r36_mats.is_empty():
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
		for mi: int in range(r36_mats.size()):
			comb.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surf_arr)
			comb.surface_set_material(mi, r36_mats[mi])
			comb_vnu.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, vnu_arr)
			comb_vnu.surface_set_material(mi, r36_mats[mi])
		var r36_mi: MeshInstance3D = MeshInstance3D.new()
		r36_mi.name = "PrebindR36Shaders"
		r36_mi.mesh = comb
		r36_mi.custom_aabb = AABB(Vector3(-0.5, -0.5, -0.5), Vector3(1.0, 1.0, 1.0))
		r36_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		r36_mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		pb.add_child(r36_mi)
		var r36_vnu_mi: MeshInstance3D = MeshInstance3D.new()
		r36_vnu_mi.name = "PrebindR36ShadersVNU"
		r36_vnu_mi.mesh = comb_vnu
		r36_vnu_mi.custom_aabb = AABB(Vector3(-0.5, -0.5, -0.5), Vector3(1.0, 1.0, 1.0))
		r36_vnu_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		r36_vnu_mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		pb.add_child(r36_vnu_mi)

	# Prewarm GPUParticles3D compute + draw pipelines + OmniLight3D from R36CombatVfx at Frame 0
	var r36_omni: OmniLight3D = OmniLight3D.new()
	r36_omni.name = "PrebindR36Omni"
	r36_omni.light_energy = 0.001
	r36_omni.omni_range = 8.5
	r36_omni.shadow_enabled = false
	pb.add_child(r36_omni)

	if combat_vfx != null:
		combat_vfx.visible = true
		var gpu_ps: Array[GPUParticles3D] = []
		_collect_gpu_particle_emitters(combat_vfx, gpu_ps)
		for gi: int in range(gpu_ps.size()):
			var src_p: GPUParticles3D = gpu_ps[gi]
			if src_p.process_material == null or src_p.draw_pass_1 == null:
				continue
			var pre_p: GPUParticles3D = GPUParticles3D.new()
			pre_p.name = "PrebindR36GPUP_%d" % gi
			pre_p.amount = 1
			pre_p.lifetime = 0.06
			pre_p.one_shot = false
			pre_p.emitting = true
			pre_p.process_material = src_p.process_material
			pre_p.draw_pass_1 = src_p.draw_pass_1
			pre_p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			pre_p.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			pre_p.scale = Vector3(0.005, 0.005, 0.005)
			pb.add_child(pre_p)
		if combat_vfx.has_method("prewarm_gpu_particles_frame0"):
			combat_vfx.call("prewarm_gpu_particles_frame0", pb.global_position + Vector3(0.0, 4.0, 0.0))


func _connect_combat_engine_signals() -> void:
	super._connect_combat_engine_signals()
	if combat_engine == null:
		return
	if combat_engine.has_signal("cinema_cutin_triggered") and not combat_engine.is_connected("cinema_cutin_triggered", Callable(self, "_on_r36_cinema_cutin_triggered")):
		combat_engine.connect("cinema_cutin_triggered", Callable(self, "_on_r36_cinema_cutin_triggered"))
	if combat_engine.has_signal("cinema_state_changed") and not combat_engine.is_connected("cinema_state_changed", Callable(self, "_on_r36_cinema_state_changed")):
		combat_engine.connect("cinema_state_changed", Callable(self, "_on_r36_cinema_state_changed"))


func _on_r36_cinema_cutin_triggered(hero_id: String, art_name: String, step_idx: int, mult: float, elem_hex: String) -> void:
	_r36_cutin_signals_seen += 1
	if ui_hud != null and ui_hud.has_method("show_cinema_cutin"):
		ui_hud.call("show_cinema_cutin", hero_id, art_name, step_idx, mult, elem_hex)


func _on_r36_cinema_state_changed(active: bool, _focus_world_pos: Vector3) -> void:
	_r36_cinema_state_seen += 1
	if ui_hud != null and ui_hud.has_method("set_cinema_mode"):
		ui_hud.call("set_cinema_mode", active)


func _process(dt: float) -> void:
	super._process(dt)
	if combat_engine != null and combat_engine.is_in_combat():
		if interaction_mgr != null:
			interaction_mgr.set("_active_prompt", {})
		if ui_hud != null and ui_hud.has_method("hide_interact_prompt"):
			ui_hud.call("hide_interact_prompt")
	if lighting_rig != null and lighting_rig.has_method("set_combat_atmosphere"):
		var atmo: Dictionary = {"combat_t": 0.0, "cinema_t": 0.0, "focus_world_pos": Vector3.ZERO, "impact_flash": 0.0}
		if combat_engine != null and combat_engine.has_method("get_atmosphere_targets"):
			atmo = combat_engine.call("get_atmosphere_targets") as Dictionary
		var cinema_t: float = float(atmo.get("cinema_t", 0.0))
		var focus_uv: Vector2 = Vector2(0.5, 0.52)
		if cinema_t > 0.01 and player_ctrl != null and player_ctrl.has_method("project_world_to_uv"):
			focus_uv = player_ctrl.call("project_world_to_uv", atmo.get("focus_world_pos", Vector3.ZERO) as Vector3) as Vector2
		lighting_rig.call(
			"set_combat_atmosphere",
			float(atmo.get("combat_t", 0.0)),
			cinema_t,
			focus_uv,
			float(atmo.get("impact_flash", 0.0)),
			dt
		)


func _force_combat_end_quiet() -> void:
	if ui_hud != null and ui_hud.has_method("set_cutin_showcase_pinned"):
		ui_hud.call("set_cutin_showcase_pinned", false)
	if ui_hud != null and ui_hud.has_method("hide_cinema_cutin"):
		ui_hud.call("hide_cinema_cutin")
	if ui_hud != null and ui_hud.has_method("set_cinema_mode"):
		ui_hud.call("set_cinema_mode", false)
	super._force_combat_end_quiet()
	if lighting_rig != null and lighting_rig.has_method("set_combat_atmosphere"):
		lighting_rig.call("set_combat_atmosphere", 0.0, 0.0, Vector2(0.5, 0.52), 0.0, 1.0)


# ---------------------------------------------------------------------------
# Mode 1: 15 x 1920x1080 Real-GPU R36 Showcase Captures (`11` composed in Python)
# ---------------------------------------------------------------------------
func _run_capture_showcase() -> int:
	var out_dir: String = _project_root().path_join("deliverables/round36/showcase")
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

	# 01. Outskirts meadow & highway PBR + 3D grass edge transitions
	_set_playable_active(true, true)
	if ui_hud != null:
		ui_hud.set_hud_visible(false)
	player_ctrl.call("set_camera_mode", "overhead", true)
	player_ctrl.call("teleport_clean_with_party", Vector3(-4.0, _sample_outskirts_y(-4.0, -182.0, 9.0), -182.0), 180.0, 0.0, true)
	if outskirts_builder != null and outskirts_builder.has_method("update_distance_culling"):
		outskirts_builder.call("update_distance_culling", Vector3(0.0, 10.0, -190.0))
	await _wait_frames(12, 6)
	if await _save_viewport_png(out_dir.path_join("01_r36_outskirts_meadow_pbr_grass.png")):
		saved += 1

	# 02. Ancient Ruins Courtyard + weathered flagstones + sculpted diamond Obelisk + braziers
	_set_playable_active(false, false)
	if monster_mgr != null and monster_mgr.has_method("set_all_badges_visible"):
		monster_mgr.call("set_all_badges_visible", false)
	var ru_y: float = _sample_outskirts_y(0.0, -254.0, 12.0)
	var cam02: Vector3 = Vector3(-7.5, ru_y + 3.4, -244.5)
	_apply_hero_cam(cam02, Vector3(0.0, ru_y + 2.8, -254.5), 44.0, "02_r36_ruins_arena")
	await _wait_frames(12, 5)
	if await _save_viewport_png(out_dir.path_join("02_r36_ancient_ruins_arena.png")):
		saved += 1

	# 03. 1:1 Hero + Redrawn Warm HD-2D Monster scale & style cohesion lineup
	if ui_hud != null:
		ui_hud.set_hud_visible(false)
	var base_y_ln: float = _sample_outskirts_y(0.0, -190.0, 9.0)
	var cam03: Vector3 = Vector3(-0.1, base_y_ln + 2.35, -178.5)
	var p_mia: Vector3 = Vector3(-4.2, _sample_outskirts_y(-4.2, -190.0, base_y_ln), -190.0)
	var p_lina: Vector3 = Vector3(-3.1, _sample_outskirts_y(-3.1, -190.0, base_y_ln), -190.0)
	var p_aren: Vector3 = Vector3(-2.0, _sample_outskirts_y(-2.0, -190.0, base_y_ln), -190.0)
	var p_baron: Vector3 = Vector3(-0.8, _sample_outskirts_y(-0.8, -190.0, base_y_ln), -190.0)
	_set_party_closeup_lineup(cam03, p_aren, p_baron, p_lina, "idle", Vector3.ZERO)
	var temp_mia: R25HD2DSpriteActor = _spawn_temp_mia_actor_at(p_mia)
	var lineup_mons: Array[Array] = [
		["slime_west_2", Vector3(0.5, _sample_outskirts_y(0.5, -190.0, base_y_ln), -190.0)],
		["wolf_east_1", Vector3(1.6, _sample_outskirts_y(1.6, -190.0, base_y_ln), -190.0)],
		["skeleton_ruin_1", Vector3(2.7, _sample_outskirts_y(2.7, -190.0, base_y_ln), -190.0)],
		["ruin_knight_boss_1", Vector3(3.9, _sample_outskirts_y(3.9, -190.0, base_y_ln), -190.0)],
	]
	for lm: Array in lineup_mons:
		_set_monster_showcase_pose(str(lm[0]), lm[1] as Vector3, false, Vector3(0.0, 0.0, 1.0))
	_apply_hero_cam(cam03, Vector3(-0.1, base_y_ln + 1.0, -190.0), 34.0, "03_r36_scale_lineup")
	await _settle_cutaway_for_shot("", 0, "overhead", p_aren, cam03)
	await _wait_frames(10, 4)
	if await _save_viewport_png(out_dir.path_join("03_r36_hero_monster_lineup.png")):
		saved += 1
	if is_instance_valid(temp_mia):
		temp_mia.queue_free()
	if monster_mgr != null and monster_mgr.has_method("restore_all_monsters"):
		monster_mgr.call("restore_all_monsters")
	if monster_mgr != null and monster_mgr.has_method("set_all_badges_visible"):
		monster_mgr.call("set_all_badges_visible", true)

	# 04. Heroic HD-2D live Wolf combat: Aren Col-6 sword slash + crescent shader + GPU sparks + hit-flash
	_set_playable_active(true, true)
	if ui_hud != null:
		ui_hud.set_hud_visible(true)
	if rpg_state != null:
		rpg_state.set_active_squad(["aren", "baron", "lina"])
		rpg_state.set_leader("aren")
		_sync_party_visuals_from_state()
	player_ctrl.call("set_camera_mode", "overhead", true)
	var wf_pos: Vector3 = Vector3(38.0, _sample_outskirts_y(38.0, -192.0, 9.0), -192.0)
	var aren_04_pos: Vector3 = wf_pos + Vector3(-2.35, 0.0, 0.35)
	player_ctrl.call("teleport_clean_with_party", aren_04_pos, -80.0, 0.0, true)
	if ui_hud != null:
		ui_hud.call("clear_combat_callouts")
		if ui_hud.has_method("clear_toast_instant"):
			ui_hud.call("clear_toast_instant")
		ui_hud.set_area_by_position(wf_pos, false, "", "")
	await _wait_frames(6, 4)
	combat_engine.start_encounter([{"species_id": "mon_wolf", "world_monster_id": "wolf_east_1", "level": 4, "pos": wf_pos, "name_zh": "晨风灰鬃野狼"}], wf_pos, "wolf_east_1")
	var en04: Variant = combat_engine.get("_enemies")
	if en04 is Array and not (en04 as Array).is_empty() and (en04 as Array)[0] is Dictionary:
		((en04 as Array)[0] as Dictionary)["forward"] = Vector3(-0.92, 0.0, 0.39).normalized()
	combat_engine.switch_leader_slot(0)
	combat_engine.set_leader_world_pos(aren_04_pos)
	await _wait_frames(28, 8)
	var allies04: Variant = combat_engine.get("_allies")
	if allies04 is Array:
		for a04: Variant in (allies04 as Array):
			if a04 is Dictionary:
				var a04_d: Dictionary = a04 as Dictionary
				var s04: int = int(a04_d.get("slot", -1))
				if s04 == 1:
					var bp04: Vector3 = wf_pos + Vector3(2.35, 0.0, 0.65)
					bp04.y = _sample_outskirts_y(bp04.x, bp04.z, wf_pos.y)
					combat_engine.call("_move_ally_body_to", a04_d, bp04, wf_pos)
				elif s04 == 2:
					var lp04: Vector3 = wf_pos + Vector3(-5.10, 0.0, 1.85)
					lp04.y = _sample_outskirts_y(lp04.x, lp04.z, wf_pos.y)
					combat_engine.call("_move_ally_body_to", a04_d, lp04, wf_pos)
	if ui_hud != null and ui_hud.has_method("clear_combat_callouts"):
		ui_hud.call("clear_combat_callouts")
	combat_engine.trigger_art(0) # Aren Col-6 gale slash + crescent shader + GPU sparks + Wolf hit-flash
	await _wait_frames(4, 2)
	if await _save_viewport_png(out_dir.path_join("04_r36_combat_wolf_slash_hd2d.png")):
		saved += 1
	_force_combat_end_quiet()

	# 05. Baron [F] Perfect Parry & Shield Brace (Col-7) with golden spark burst & counter-flash
	_prepare_lv9_showcase_party()
	if ui_hud != null and ui_hud.has_method("clear_toast_instant"):
		ui_hud.call("clear_toast_instant")
	if monster_mgr != null and monster_mgr.has_method("restore_all_monsters"):
		monster_mgr.call("restore_all_monsters")
	if monster_mgr != null and monster_mgr.has_method("set_all_badges_visible"):
		monster_mgr.call("set_all_badges_visible", true)
	player_ctrl.call("set_camera_mode", "overhead", true)
	var sk05_pos: Vector3 = Vector3(-13.2, _sample_outskirts_y(-13.2, -252.0, 12.0), -252.0)
	var baron_05_pos: Vector3 = sk05_pos + Vector3(-0.55, 0.0, 1.95)
	player_ctrl.call("teleport_clean_with_party", baron_05_pos, 152.0, 38.0, true)
	if ui_hud != null:
		ui_hud.set_area_by_position(sk05_pos, false, "", "")
	await _wait_frames(6, 3)
	combat_engine.start_encounter([{"species_id": "mon_skeleton", "world_monster_id": "skeleton_ruin_1", "level": 6, "pos": sk05_pos, "name_zh": "古遗迹哨兵骷髅"}], sk05_pos, "skeleton_ruin_1")
	var en05_init: Variant = combat_engine.get("_enemies")
	if en05_init is Array and not (en05_init as Array).is_empty() and (en05_init as Array)[0] is Dictionary:
		((en05_init as Array)[0] as Dictionary)["forward"] = (baron_05_pos - sk05_pos).normalized()
	combat_engine.switch_leader_slot(1) # Baron
	combat_engine.set_leader_world_pos(baron_05_pos)
	player_ctrl.set("_cam_yaw_deg", 38.0)
	player_ctrl.set("_cam_yaw_target", 38.0)
	player_ctrl.call("_update_camera_transform", 1.0, true)
	await _wait_frames(22, 6)
	if ui_hud != null and ui_hud.has_method("clear_combat_callouts"):
		ui_hud.call("clear_combat_callouts")
	combat_engine.trigger_guard()
	var enemies05: Variant = combat_engine.get("_enemies")
	var allies05: Variant = combat_engine.get("_allies")
	if enemies05 is Array and not (enemies05 as Array).is_empty() and allies05 is Array and (allies05 as Array).size() > 1:
		combat_engine.call("_execute_enemy_normal_hit", (enemies05 as Array)[0], (allies05 as Array)[1])
	player_ctrl.set("_cam_yaw_deg", 38.0)
	player_ctrl.set("_cam_yaw_target", 38.0)
	player_ctrl.call("_update_camera_transform", 1.0, true)
	await _wait_frames(4, 2)
	if await _save_viewport_png(out_dir.path_join("05_r36_combat_baron_perfect_parry.png")):
		saved += 1
	_force_combat_end_quiet()

	# 06. Lv.9 Elite Ruin Knight raised-sword Col-6 charge + wind aura + translucent rune + silk tether
	if monster_mgr != null and monster_mgr.has_method("restore_all_monsters"):
		monster_mgr.call("restore_all_monsters")
	if monster_mgr != null and monster_mgr.has_method("set_all_badges_visible"):
		monster_mgr.call("set_all_badges_visible", true)
	player_ctrl.call("set_camera_mode", "overhead", true)
	var rk_pos: Vector3 = Vector3(4.8, _sample_outskirts_y(4.8, -262.0, 12.0), -262.0)
	player_ctrl.call("teleport_clean_with_party", rk_pos + Vector3(-2.4, 0.0, 0.5), 110.0, 0.0, true)
	if ui_hud != null:
		ui_hud.set_area_by_position(rk_pos, false, "", "")
		if ui_hud.has_method("clear_toast_instant"):
			ui_hud.call("clear_toast_instant")
	await _wait_frames(6, 4)
	combat_engine.start_encounter([{"species_id": "mon_ruin_knight", "world_monster_id": "ruin_knight_boss_1", "level": 9, "pos": rk_pos, "is_unique": true, "name_zh": "古碑疾风骑士 · 阿尔瓦"}], rk_pos, "ruin_knight_boss_1")
	combat_engine.switch_leader_slot(1) # Baron
	combat_engine.trigger_art(0) # Taunt -> silk aggro tether on Baron
	combat_engine.switch_leader_slot(0) # Back to Aren
	for _i: int in range(900):
		await get_tree().process_frame
		var sn: Dictionary = combat_engine.get_combat_hud_snapshot()
		var t_prog: float = float((sn.get("target", {}) as Dictionary).get("telegraph_progress", 0.0))
		if t_prog >= 0.48:
			break
	for a_rec: Variant in (combat_engine.get("_allies") as Array):
		if a_rec is Dictionary and int((a_rec as Dictionary).get("slot", -1)) == 0:
			(a_rec as Dictionary)["wind_cancel_timer"] = 0.40
	if ui_hud != null and ui_hud.has_method("clear_combat_callouts"):
		ui_hud.call("clear_combat_callouts")
	await _wait_frames(3, 1)
	if await _save_viewport_png(out_dir.path_join("06_r36_combat_elite_telegraph_rune.png")):
		saved += 1

	# 07. Movie-Grade「晨风合奏」Chain Attack: spotlight + close-up + Cut-in + ZERO ground rings + vortex + 680!
	if ui_hud != null and ui_hud.has_method("clear_combat_callouts"):
		ui_hud.call("clear_combat_callouts")
	combat_engine.set("_concert_gauge", 300.0)
	combat_engine.trigger_concert_chain_attack()
	if ui_hud != null and ui_hud.has_method("set_cutin_showcase_pinned"):
		ui_hud.call("set_cutin_showcase_pinned", true)
	combat_engine.select_chain_attack_art(0)
	await _wait_frames(12, 3)
	if await _save_viewport_png(out_dir.path_join("07_r36_combat_cinema_chain_cutin.png")):
		saved += 1
	if ui_hud != null and ui_hud.has_method("set_cutin_showcase_pinned"):
		ui_hud.call("set_cutin_showcase_pinned", false)
	if ui_hud != null and ui_hud.has_method("hide_cinema_cutin"):
		ui_hud.call("hide_cinema_cutin")

	# 16. Live Boss Finale Burst (finish Chain Attack / Gale-Shatter!) before victory
	combat_engine.select_chain_attack_art(0)
	await _wait_frames(4, 1)
	if combat_engine.is_in_combat():
		combat_engine.select_chain_attack_art(0)
	await _wait_frames(12, 4)
	if await _save_viewport_png(out_dir.path_join("16_r36_combat_boss_finale.png")):
		saved += 1

	# 10. Auto-fading bright victory reward banner (post-battle clean return to exploration)
	for _i: int in range(2400):
		if not combat_engine.is_in_combat():
			break
		await get_tree().process_frame
		var sn_kill: Dictionary = combat_engine.get_combat_hud_snapshot()
		if bool(sn_kill.get("chain_attack_active", false)):
			combat_engine.select_chain_attack_art(0)
			continue
		if int(sn_kill.get("concert_bars", 0)) >= 3:
			combat_engine.trigger_concert_chain_attack()
			continue
		if _i % 40 == 39:
			combat_engine.switch_leader_slot((_i / 40) % 3)
		for si: int in range(5):
			combat_engine.trigger_art(si)
	await _wait_frames(6, 2)
	if ui_hud != null and ui_hud.has_method("clear_combat_callouts"):
		ui_hud.call("clear_combat_callouts")
	await _wait_frames(2, 1)
	if await _save_viewport_png(out_dir.path_join("10_r36_combat_victory_rewards.png")):
		saved += 1
	_dismiss_victory_modal()

	# 08. Free-3D ([V]) live combat: spaced 3-hero formation + swirling Flame Nova + embers + scorch decal
	if ui_hud != null and ui_hud.has_method("clear_combat_callouts"):
		ui_hud.call("clear_combat_callouts")
	if monster_mgr != null and monster_mgr.has_method("restore_all_monsters"):
		monster_mgr.call("restore_all_monsters")
	if monster_mgr != null and monster_mgr.has_method("set_all_badges_visible"):
		monster_mgr.call("set_all_badges_visible", true)
	if rpg_state != null:
		rpg_state.set_active_squad(["aren", "baron", "lina"])
		rpg_state.set_leader("aren")
		_sync_party_visuals_from_state()
	player_ctrl.call("set_camera_mode", "overhead", true)
	var sk_pos: Vector3 = Vector3(-11.0, _sample_outskirts_y(-11.0, -254.0, 12.0), -254.0)
	var aren_08_pos: Vector3 = sk_pos + Vector3(-2.35, 0.0, 2.05)
	player_ctrl.call("teleport_clean_with_party", aren_08_pos, 140.0, 0.0, true)
	await _wait_frames(6, 4)
	combat_engine.start_encounter([{"species_id": "mon_skeleton", "world_monster_id": "skeleton_ruin_1", "level": 6, "pos": sk_pos, "name_zh": "古遗迹哨兵骷髅"}], sk_pos, "skeleton_ruin_1")
	combat_engine.switch_leader_slot(0)
	combat_engine.set_leader_world_pos(aren_08_pos)
	await _tap_key_async(KEY_V)
	await _wait_frames(24, 8)
	if ui_hud != null and ui_hud.has_method("clear_toast_instant"):
		ui_hud.call("clear_toast_instant")
	combat_engine.set_leader_world_pos(aren_08_pos)
	combat_engine.trigger_art(3) # Aren Flame Nova AoE + GPU embers + ground scorch + firelight
	await _wait_frames(5, 2)
	if ui_hud != null and ui_hud.has_method("clear_toast_instant"):
		ui_hud.call("clear_toast_instant")
	if await _save_viewport_png(out_dir.path_join("08_r36_combat_free3d_spacing_nova.png")):
		saved += 1
	_force_combat_end_quiet()

	# 09. Lina Staff Cast (Col-6) & Mia Wind-Bow Shot (Col-6) combat action showcase
	if monster_mgr != null and monster_mgr.has_method("restore_all_monsters"):
		monster_mgr.call("restore_all_monsters")
	if monster_mgr != null and monster_mgr.has_method("set_all_badges_visible"):
		monster_mgr.call("set_all_badges_visible", true)
	if rpg_state != null:
		rpg_state.set_active_squad(["lina", "mia", "baron"])
		rpg_state.set_leader("lina")
		_sync_party_visuals_from_state()
	if ui_hud != null and ui_hud.has_method("clear_toast_instant"):
		ui_hud.call("clear_toast_instant")
	player_ctrl.call("set_camera_mode", "free_3d", true)
	var ru_y09: float = _sample_outskirts_y(0.4, -250.5, 12.0)
	var sk09_pos: Vector3 = Vector3(0.4, ru_y09, -250.5)
	var lina09_pos: Vector3 = Vector3(-1.95, _sample_outskirts_y(-1.95, -251.3, ru_y09), -251.3)
	var mia09_pos: Vector3 = Vector3(0.75, _sample_outskirts_y(0.75, -247.6, ru_y09), -247.6)
	var baron09_pos: Vector3 = Vector3(-1.35, _sample_outskirts_y(-1.35, -253.2, ru_y09), -253.2)
	player_ctrl.call("teleport_clean_with_party", lina09_pos, 138.0, 0.0, true)
	await _wait_frames(6, 3)
	combat_engine.start_encounter([{"species_id": "mon_skeleton", "world_monster_id": "skeleton_ruin_2", "level": 6, "pos": sk09_pos, "name_zh": "古遗迹哨兵骷髅"}], sk09_pos, "skeleton_ruin_2")
	if monster_mgr != null and monster_mgr.has_method("set_all_badges_visible"):
		monster_mgr.call("set_all_badges_visible", false)
	var en09_init: Variant = combat_engine.get("_enemies")
	if en09_init is Array and not (en09_init as Array).is_empty() and (en09_init as Array)[0] is Dictionary:
		((en09_init as Array)[0] as Dictionary)["forward"] = Vector3(-0.75, 0.0, 0.66).normalized()
	player_ctrl.set("_cam_yaw_deg", -56.0)
	player_ctrl.set("_cam_yaw_target", -56.0)
	player_ctrl.call("_update_camera_transform", 1.0, true)
	await _wait_frames(18, 5)
	var allies09: Variant = combat_engine.get("_allies")
	if allies09 is Array:
		for a09: Variant in (allies09 as Array):
			if a09 is Dictionary:
				var a09_d: Dictionary = a09 as Dictionary
				var s09: int = int(a09_d.get("slot", -1))
				if s09 == 0:
					combat_engine.call("_move_ally_body_to", a09_d, lina09_pos, sk09_pos)
				elif s09 == 1:
					combat_engine.call("_move_ally_body_to", a09_d, mia09_pos, sk09_pos)
				elif s09 == 2:
					combat_engine.call("_move_ally_body_to", a09_d, baron09_pos, sk09_pos)
	if ui_hud != null and ui_hud.has_method("clear_combat_callouts"):
		ui_hud.call("clear_combat_callouts")
	combat_engine.switch_leader_slot(1) # Mia Wind-Bow Shot
	combat_engine.trigger_art(0)
	combat_engine.switch_leader_slot(0) # Lina Staff Cast
	combat_engine.trigger_art(1)
	if player_ctrl.has_method("get_party_actor_by_hero_id"):
		var lina_a09: Object = player_ctrl.call("get_party_actor_by_hero_id", "lina") as Object
		var mia_a09: Object = player_ctrl.call("get_party_actor_by_hero_id", "mia") as Object
		if lina_a09 != null and lina_a09.has_method("play_combat_action"):
			lina_a09.call("play_combat_action", "cast", (sk09_pos - lina09_pos).normalized(), 0.72)
		if mia_a09 != null and mia_a09.has_method("play_combat_action"):
			mia_a09.call("play_combat_action", "shoot", (sk09_pos - mia09_pos).normalized(), 0.72)
	if combat_vfx != null:
		combat_vfx.call("spawn_heal_pulse", lina09_pos)
		combat_vfx.call("spawn_pierce_lance", mia09_pos, sk09_pos, Color(0.42, 0.96, 0.84), 1.05)
	player_ctrl.set("_cam_yaw_deg", -56.0)
	player_ctrl.set("_cam_yaw_target", -56.0)
	player_ctrl.call("_update_camera_transform", 1.0, true)
	await _wait_frames(2, 1)
	if interaction_mgr != null:
		interaction_mgr.hide_all_interaction_ui()
	if ui_hud != null and ui_hud.has_method("clear_toast_instant"):
		ui_hud.call("clear_toast_instant")
	if await _save_viewport_png(out_dir.path_join("09_r36_combat_lina_mia_actions.png")):
		saved += 1
	_force_combat_end_quiet()
	if monster_mgr != null and monster_mgr.has_method("set_all_badges_visible"):
		monster_mgr.call("set_all_badges_visible", true)
	player_ctrl.call("set_camera_mode", "overhead", true)

	# Restore default squad for regression captures
	if rpg_state != null:
		rpg_state.set_active_squad(["aren", "baron", "lina"])
		rpg_state.set_leader("aren")
		_sync_party_visuals_from_state()
	player_ctrl.call("set_camera_mode", "overhead", true)

	# 12. Harbor Market exploration + bright B+ HUD regression check
	if ui_hud != null:
		ui_hud.set_hud_visible(true)
		ui_hud.set_controls_help_expanded(false)
		if ui_hud.has_method("set_settings_popover_open"):
			ui_hud.call("set_settings_popover_open", false)
		if ui_hud.has_method("clear_toast_instant"):
			ui_hud.call("clear_toast_instant")
		ui_hud.set_area_by_position(Vector3(24.95, 0.0, 93.12), false, "", "")
	player_ctrl.call("teleport_clean_with_party", Vector3(24.95, 0.0, 93.12), -90.0, 12.0, true)
	_tick_minimap_viewport_cache(1.0, true)
	await _wait_frames(12, 5)
	if await _save_viewport_png(out_dir.path_join("12_r36_harbor_explore_regression.png")):
		saved += 1

	# 13 & 14. Growth Menu Equipment 8-slot + Skills/Passive Tree regressions
	player_ctrl.call("teleport_clean_with_party", Vector3(2.8, 18.0, 44.5), 180.0, 0.0, true)
	if ui_hud != null:
		ui_hud.set_area_by_position(Vector3(2.8, 18.0, 44.5), false, "", "")
	await _wait_frames(6, 2)
	for ms: Array in [
		["equipment", "13_r36_menu_equipment_regression.png"],
		["skills", "14_r36_menu_skills_regression.png"],
	]:
		open_growth_menu(str(ms[0]))
		await _wait_frames(8, 2)
		if await _save_viewport_png(out_dir.path_join(str(ms[1]))):
			saved += 1
	close_growth_menu()

	# 15. Town Hawk Smithy + Forge services regression
	open_town_service("weapon_shop", "霍克锻造工坊")
	if town_services_ui != null:
		if town_services_ui.has_method("set_subtab"):
			town_services_ui.call("set_subtab", "forge")
		elif town_services_ui.has_method("select_subtab"):
			town_services_ui.call("select_subtab", "forge")
	await _wait_frames(8, 2)
	if await _save_viewport_png(out_dir.path_join("15_r36_town_smithy_regression.png")):
		saved += 1
	close_town_service()

	_suppress_live_combat_triggers = false
	_set_playable_active(false, false)
	print("[R36 SHOWCASE] saved=%d/15 -> %s" % [saved, out_dir])
	get_tree().quit(0 if saved == 15 else 1)
	return 0 if saved == 15 else 1


# ---------------------------------------------------------------------------
# Mode 2: R36 1080p RTX 3060 GPU Hard Gates
# ---------------------------------------------------------------------------
func _run_verify_gate() -> int:
	var prev_vsync: DisplayServer.VSyncMode = DisplayServer.VSYNC_ENABLED
	if DisplayServer.get_name() != "headless":
		prev_vsync = DisplayServer.window_get_vsync_mode()
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		print("[R36] verify_gate VSync=%d (refresh=%.1fHz)" % [int(DisplayServer.window_get_vsync_mode()), DisplayServer.screen_get_refresh_rate()])

	var deliv_dir: String = _project_root().path_join("deliverables/round36")
	var burst_dir: String = _project_root().path_join("scratch/r36_gate_bursts")
	_ensure_dir(deliv_dir)
	_ensure_dir(deliv_dir.path_join("gate_interiors"))
	_ensure_dir(deliv_dir.path_join("qa"))
	_ensure_dir(burst_dir)

	player_ctrl.set_scripted_input(false)
	_set_playable_active(true, true)
	if ui_hud != null:
		ui_hud.set_controls_help_expanded(false)

	# 1. R36 Live Perf WITH Bright B+ HUD + Heavy R36 VFX/Shaders/Particles/Lights Combat
	_suppress_live_combat_triggers = true
	var g4: Dictionary = await _gate_g4_perf_r36(deliv_dir)
	_release_all_keys()
	print("[R36 GATE PROGRESS] G4=%s avg=%.1f" % [str(g4.get("pass")), float((g4.get("steady_state", {}) as Dictionary).get("avg_fps", 0.0))])

	# 2. Inherited world + Harbor + Outskirts + R35 RPG gates
	_running_inherited_g1_gate = true
	var g1: Dictionary = await _gate_g1_seamless_inplace(deliv_dir)
	_running_inherited_g1_gate = false
	_release_all_keys()
	print("[R36 GATE PROGRESS] G1=%s" % str(g1.get("pass")))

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

	# 3. R36 Dedicated Cinema, Action, VFX, Spacing & Atmosphere Hard Gate
	var g_r36_cinema: Dictionary = await _gate_r36_battle_cinema()
	_release_all_keys()
	print("[R36 GATE PROGRESS] R36_BATTLE_CINEMA=%s" % str(g_r36_cinema.get("pass")))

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
	)

	var report: Dictionary = {
		"gate_version": "r36_battle_cinema_strict_v1",
		"timestamp_unix": Time.get_unix_time_from_system(),
		"all_pass": all_ok,
		"batch_stats": _batch_stats,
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
		"burst_dir": burst_dir,
	}
	var out_json: String = deliv_dir.path_join("real_play_gate_r36.json")
	_write_json(out_json, report)
	print("[R36 GATE] ALL_PASS=%s -> %s" % [str(all_ok), out_json])
	get_tree().quit(0 if all_ok else 1)
	return 0 if all_ok else 1


func _gate_sprite_mip0_and_doors() -> Dictionary:
	var door_hits: Array[String] = _pre_batch_door_tex_hits.duplicate()
	_set_all_buildings_full_visibility_for_audit(true)
	var post_hits: Array[String] = _scan_pre_batch_door_oak_arched(_world_root)
	for ph: String in post_hits:
		if ph not in door_hits:
			door_hits.append(ph)
	if mats != null:
		for map_k: String in ["_world_layer_map", "_prop_layer_map"]:
			var mv: Variant = mats.get(map_k)
			if mv is Dictionary:
				for k: Variant in (mv as Dictionary).keys():
					if "door_oak_arched" in str(k):
						door_hits.append("%s:%s" % [map_k, str(k)])

	var all_char_keys: Array[String] = [
		"aren", "baron", "lina", "mia", "morris", "marta", "hawk", "merchant",
		"bard", "villager_f", "patron_a", "patron_b", "owen", "clara",
		"guard_rain", "harold", "pigeon",
		"mon_slime", "mon_wolf", "mon_skeleton", "mon_ruin_knight",
	]
	var r36_keys: Array[String] = ["aren", "baron", "lina", "mia", "mon_slime", "mon_wolf", "mon_skeleton", "mon_ruin_knight"]
	var mip_samples: Array[String] = []
	var r36_samples: Array[String] = []
	var checked: int = 0
	var r36_sheets_ok: bool = true

	if mats != null and mats.has_method("get_char_sheet_texture"):
		for ck: String in all_char_keys:
			var t: Texture2D = mats.call("get_char_sheet_texture", ck) as Texture2D
			checked += 1
			if t == null:
				mip_samples.append("NULL:" + ck)
				if ck in r36_keys:
					r36_sheets_ok = false
					r36_samples.append("NULL:" + ck)
				continue
			var img: Image = t.get_image()
			if t.has_mipmaps() or (img != null and img.has_mipmaps()):
				mip_samples.append("CHAR_TEX_MIP:" + ck)
				if ck in r36_keys:
					r36_sheets_ok = false
					r36_samples.append("MIPMAP:" + ck)
			if ck in r36_keys:
				var tp: String = t.resource_path
				if tp.is_empty() and t.has_meta(R27HD2DMaterials.META_TEX_PATH):
					tp = str(t.get_meta(R27HD2DMaterials.META_TEX_PATH))
				if not ("round36_battle_cinema" in tp):
					r36_sheets_ok = false
					r36_samples.append("PATH:" + ck + "=" + tp)
				if t.get_width() != 768 or t.get_height() != 384:
					r36_sheets_ok = false
					r36_samples.append("DIM:%s=%dx%d" % [ck, t.get_width(), t.get_height()])

	var non_hd2d_shaders: int = 0
	var shader_samples: Array[String] = []
	if _actors_root != null:
		var stack: Array[Node] = [_actors_root]
		while not stack.is_empty():
			var cur: Node = stack.pop_back() as Node
			for ch: Node in cur.get_children():
				stack.append(ch)
			if cur is R25HD2DSpriteActor:
				var act: R25HD2DSpriteActor = cur as R25HD2DSpriteActor
				var smesh: MeshInstance3D = act.get("_sprite_mesh") as MeshInstance3D
				if smesh != null and smesh.material_override is ShaderMaterial:
					var smat: ShaderMaterial = smesh.material_override as ShaderMaterial
					var sh_path: String = smat.shader.resource_path if smat.shader != null else ""
					var valid_sh: bool = (
						"r36_hd2d_battle_sprite" in sh_path
						or "r30_hd2d_sprite" in sh_path
						or "r31_hd2d_sprite" in sh_path
						or "r32_hd2d_sprite" in sh_path
						or "r33_hd2d_sprite" in sh_path
						or "r34_hd2d_sprite" in sh_path
					)
					if not valid_sh:
						non_hd2d_shaders += 1
						shader_samples.append("%s:%s" % [act.name, sh_path if not sh_path.is_empty() else "null"])
					var stex: Texture2D = smat.get_shader_parameter("sprite_tex") as Texture2D
					if stex != null:
						var smip: bool = stex.has_mipmaps()
						var simg: Image = stex.get_image()
						if simg != null and simg.has_mipmaps():
							smip = true
						if smip:
							mip_samples.append("ACTOR_MIP:" + act.name)

	var ok: bool = (
		door_hits.is_empty()
		and mip_samples.is_empty()
		and r36_sheets_ok
		and non_hd2d_shaders == 0
		and _pre_batch_wall_stretch_hits.is_empty()
	)
	return {
		"pass": ok,
		"door_oak_arched_meshes": door_hits.size(),
		"door_oak_arched_samples": door_hits.slice(0, 20),
		"char_sheets_checked": checked,
		"char_sheets_with_mipmaps": mip_samples.size(),
		"char_mipmap_samples": mip_samples.slice(0, 20),
		"r36_8col_sheets_ok": r36_sheets_ok,
		"r36_samples": r36_samples,
		"non_hd2d_char_shaders": non_hd2d_shaders,
		"non_hd2d_char_shader_samples": shader_samples.slice(0, 10),
		"wall_stretch_nodes": _pre_batch_wall_stretch_hits.size(),
		"wall_stretch_samples": _pre_batch_wall_stretch_hits.slice(0, 10),
	}


func _gate_r36_battle_cinema() -> Dictionary:
	_force_combat_end_quiet()
	if monster_mgr != null and monster_mgr.has_method("restore_all_monsters"):
		monster_mgr.call("restore_all_monsters")
	if monster_mgr != null and monster_mgr.has_method("set_all_badges_visible"):
		monster_mgr.call("set_all_badges_visible", true)
	_prepare_lv9_showcase_party()
	_set_playable_active(true, true)
	player_ctrl.call("set_camera_mode", "overhead", true)

	var vfx_diag: Dictionary = combat_vfx.call("get_r36_vfx_diagnostics") as Dictionary if (combat_vfx != null and combat_vfx.has_method("get_r36_vfx_diagnostics")) else {}
	var atmo_rest: Dictionary = lighting_rig.call("get_r36_atmosphere_state") as Dictionary if (lighting_rig != null and lighting_rig.has_method("get_r36_atmosphere_state")) else {}
	var shaders_ok: bool = int(vfx_diag.get("custom_shader_material_count", 0)) >= 4 and int(vfx_diag.get("gpu_particle_pool_count", 0)) >= 4 and int(vfx_diag.get("dynamic_battle_light_count", 0)) >= 3
	var post_grade_ok: bool = bool(atmo_rest.get("post_shader_active", false))

	var rk_pos: Vector3 = Vector3(4.8, _sample_outskirts_y(4.8, -262.0, 12.0), -262.0)
	player_ctrl.call("teleport_clean_with_party", rk_pos + Vector3(-1.2, 0.0, 2.6), 180.0, 0.0, true)
	await _wait_frames(6, 3)

	var started: bool = combat_engine.start_encounter([{"species_id": "mon_ruin_knight", "world_monster_id": "ruin_knight_boss_1", "level": 9, "pos": rk_pos, "is_unique": true}], rk_pos, "ruin_knight_boss_1")
	await _wait_frames(18, 5)

	var cam_metrics_oh: Dictionary = player_ctrl.call("get_combat_camera_metrics") as Dictionary if player_ctrl.has_method("get_combat_camera_metrics") else {}
	var oh_pitch: float = float(cam_metrics_oh.get("effective_pitch_deg", -40.0))
	var oh_dist: float = float(cam_metrics_oh.get("effective_dist_m", 16.0))
	var tactical_cam_ok: bool = (
		str(cam_metrics_oh.get("mode", "")) == "overhead"
		and oh_pitch >= -34.0 and oh_pitch <= -25.0
		and oh_dist >= 11.0 and oh_dist <= 13.8
	)

	# Trigger Aren action & verify Col 6/7 + spacing >= 1.5m
	combat_engine.trigger_art(0)
	var aa: Variant = player_ctrl.get("aren_actor")
	var action_state: Dictionary = (aa as Object).call("get_combat_action_state") as Dictionary if (aa is Object and (aa as Object).has_method("get_combat_action_state")) else {}
	var action_col_ok: bool = bool(action_state.get("action_active", false)) and int(action_state.get("frame_col", -1)) in [6, 7]

	var min_sep_m: float = float(combat_engine.call("get_ally_min_separation_m")) if combat_engine.has_method("get_ally_min_separation_m") else 0.0
	var spacing_ok: bool = min_sep_m >= 1.50

	# Chain Attack Cinema + Clean Ground + Cut-in + Atmosphere check
	var cutin_before: int = _r36_cutin_signals_seen
	combat_engine.set("_concert_gauge", 300.0)
	var chain_ok: bool = bool(combat_engine.trigger_concert_chain_attack().get("ok", false))
	await _wait_frames(4, 2)
	var vfx_clean_d: Dictionary = combat_vfx.call("get_r36_vfx_diagnostics") as Dictionary if (combat_vfx != null and combat_vfx.has_method("get_r36_vfx_diagnostics")) else {}
	var clean_ground_ok: bool = bool(vfx_clean_d.get("cinema_clean_ground", false))

	combat_engine.select_chain_attack_art(0)
	await _wait_frames(12, 3)
	var cutin_vis_ok: bool = (_r36_cutin_signals_seen > cutin_before) and (ui_hud != null and ui_hud.has_method("is_cinema_cutin_visible") and bool(ui_hud.call("is_cinema_cutin_visible")))
	var cam_metrics_cin: Dictionary = player_ctrl.call("get_combat_camera_metrics") as Dictionary if player_ctrl.has_method("get_combat_camera_metrics") else {}
	var cinema_cam_ok: bool = (
		bool(cam_metrics_cin.get("cinema_active", false))
		and float(cam_metrics_cin.get("effective_dist_m", 99.0)) <= 8.5
		and float(cam_metrics_cin.get("effective_pitch_deg", -40.0)) >= -23.0
	)
	var atmo_cin: Dictionary = lighting_rig.call("get_r36_atmosphere_state") as Dictionary if (lighting_rig != null and lighting_rig.has_method("get_r36_atmosphere_state")) else {}
	var atmo_cinema_ok: bool = float(atmo_cin.get("cinema_t", 0.0)) >= 0.45
	var hud_cin_diag: Dictionary = ui_hud.call("get_r36_hud_diagnostics") as Dictionary if (ui_hud != null and ui_hud.has_method("get_r36_hud_diagnostics")) else {}
	var cin_offscreen_ok: bool = int(hud_cin_diag.get("offscreen_controls", 0)) == 0

	# Finish Chain Attack and verify clean restore
	for _ca: int in range(6):
		if not bool(combat_engine.get_combat_hud_snapshot().get("chain_attack_active", false)):
			break
		combat_engine.select_chain_attack_art(0)
		await _wait_frames(3, 1)
	_force_combat_end_quiet()
	await _wait_frames(4, 2)
	var atmo_post: Dictionary = lighting_rig.call("get_r36_atmosphere_state") as Dictionary if (lighting_rig != null and lighting_rig.has_method("get_r36_atmosphere_state")) else {}
	var restore_ok: bool = (
		is_equal_approx(Engine.time_scale, 1.0)
		and str(player_ctrl.call("get_camera_mode")) == "overhead"
		and float(atmo_post.get("cinema_t", 1.0)) <= 0.05
	)

	var ok: bool = (
		started and shaders_ok and post_grade_ok and tactical_cam_ok
		and action_col_ok and spacing_ok and chain_ok and clean_ground_ok
		and cutin_vis_ok and cinema_cam_ok and atmo_cinema_ok and cin_offscreen_ok and restore_ok
	)
	return {
		"pass": ok,
		"vfx_diagnostics": vfx_diag,
		"shaders_ok": shaders_ok,
		"post_grade_ok": post_grade_ok,
		"cam_metrics_overhead": cam_metrics_oh,
		"tactical_cam_ok": tactical_cam_ok,
		"action_state": action_state,
		"action_col_ok": action_col_ok,
		"min_ally_sep_m": snappedf(min_sep_m, 0.001),
		"spacing_ok": spacing_ok,
		"clean_ground_ok": clean_ground_ok,
		"cutin_vis_ok": cutin_vis_ok,
		"cam_metrics_cinema": cam_metrics_cin,
		"cinema_cam_ok": cinema_cam_ok,
		"atmo_cinema": atmo_cin,
		"atmo_cinema_ok": atmo_cinema_ok,
		"cin_offscreen_ok": cin_offscreen_ok,
		"restore_ok": restore_ok,
	}


func _gate_harbor_market_r34() -> Dictionary:
	# Reset patrolling harbor_stroller_1 deterministically onto the far side of wp[4]
	# heading toward 88 deg so arbitrary elapsed-time gate duration never stalls wp[4] head-on.
	if interaction_mgr != null:
		for nd: Dictionary in interaction_mgr.spawned_npcs:
			if str(nd.get("id", "")) == "harbor_stroller_1":
				var pwps: Variant = nd.get("patrol", [])
				if pwps is Array and (pwps as Array).size() >= 5:
					var start_idx: int = 3
					nd["patrol_idx"] = 4
					var nb: CharacterBody3D = nd.get("body", null) as CharacterBody3D
					if nb != null and is_instance_valid(nb):
						nb.velocity = Vector3.ZERO
						nb.global_position = (pwps as Array)[start_idx] as Vector3
						nb.reset_physics_interpolation()
				break
	return await super._gate_harbor_market_r34()


func _pause_patrol_npcs_for_g3() -> Array[Dictionary]:
	# _sync_space_npc_visibility restores nd["kind"] from nd["_saved_kind"] every frame,
	# so both keys must be overridden while G3 static anti-shimmer bursts are sampled.
	var saved: Array[Dictionary] = []
	var seen: Dictionary = {}
	var pools: Array[Array] = [_all_spawned_npcs_r34, _vis_spawned_npcs_r34]
	if interaction_mgr != null:
		pools.append(interaction_mgr.spawned_npcs)
	for pool: Array in pools:
		for item in pool:
			if not (item is Dictionary):
				continue
			var nd: Dictionary = item as Dictionary
			var nid: String = str(nd.get("id", ""))
			if seen.has(nid):
				continue
			var cur_kind: String = str(nd.get("kind", ""))
			var saved_kind: String = str(nd.get("_saved_kind", cur_kind))
			if cur_kind == "patrol" or saved_kind == "patrol":
				seen[nid] = true
				saved.append({
					"nd": nd,
					"kind": cur_kind,
					"has_saved": nd.has("_saved_kind"),
					"saved_kind": saved_kind,
				})
				nd["kind"] = "resident"
				if nd.has("_saved_kind"):
					nd["_saved_kind"] = "resident"
				var nb: CharacterBody3D = nd.get("body", null) as CharacterBody3D
				if nb != null and is_instance_valid(nb):
					nb.velocity = Vector3.ZERO
				var actor: Node = nd.get("actor", null) as Node
				if actor != null and is_instance_valid(actor) and actor.has_method("set_motion_state"):
					actor.call("set_motion_state", "idle", Vector3.ZERO)
	return saved


func _restore_patrol_npcs_from_g3(saved: Array[Dictionary]) -> void:
	for entry: Dictionary in saved:
		var nd: Dictionary = entry.get("nd", {}) as Dictionary
		if nd.is_empty():
			continue
		nd["kind"] = str(entry.get("kind", "patrol"))
		if bool(entry.get("has_saved", false)):
			nd["_saved_kind"] = str(entry.get("saved_kind", "patrol"))


func _gate_g3_anti_shimmer_v2(burst_dir: String) -> Dictionary:
	# Pause patrolling NPCs during G3 static anti-shimmer bursts so an NPC walking across
	# vp05_ext_harbor_arcade_f3_static doesn't register as world/material shimmer.
	var paused_npcs: Array[Dictionary] = _pause_patrol_npcs_for_g3()
	var res: Dictionary = await super._gate_g3_anti_shimmer_v2(burst_dir)
	_restore_patrol_npcs_from_g3(paused_npcs)
	return res


func _run_g4_only() -> int:
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var deliv_dir: String = _project_root().path_join("deliverables/round36")
	_ensure_dir(deliv_dir)
	player_ctrl.set_scripted_input(false)
	_set_playable_active(true, true)
	if ui_hud != null:
		ui_hud.set_controls_help_expanded(false)
	_suppress_live_combat_triggers = true
	var g4: Dictionary = await _gate_g4_perf_r36(deliv_dir)
	_release_all_keys()
	print("[R36 G4_ONLY] %s" % JSON.stringify(g4))
	get_tree().quit(0 if bool(g4.get("pass", false)) else 1)
	return 0 if bool(g4.get("pass", false)) else 1


func _gate_g4_perf_r36(deliv_dir: String) -> Dictionary:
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
	while float(Time.get_ticks_usec() - t0) / 1000000.0 < 1.75 or ph0_frames < 130:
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
		[KEY_6, "ext_harbor_arcade_free3d", 1.65, KEY_W, KEY_Q],
		[KEY_8, "ext_north_bridge_free3d", 1.65, KEY_W, KEY_Q],
		[KEY_9, "ext_outskirts_meadow_free3d", 1.55, KEY_W, KEY_Q],
		[KEY_0, "ext_ancient_ruins_free3d", 1.70, KEY_D, KEY_Q],
	]:
		await _tap_key_async(int(spot_pair[0]) as Key)
		if str(spot_pair[1]) == "ext_outskirts_meadow_free3d" and player_ctrl != null:
			player_ctrl.set("_cam_yaw_deg", 15.0)
			player_ctrl.set("_cam_yaw_target", 15.0)
			player_ctrl.call("_update_camera_transform", 1.0, true)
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
			while float(Time.get_ticks_usec() - ti) / 1000000.0 < 1.60:
				await get_tree().process_frame
				prev_us = _record_perf(prev_us, "int_seamless_%s" % int_bid, frame_ms_list, dc_list, obj_list, prim_list, phases)
				gpu_ms_list.append(RenderingServer.viewport_get_measured_render_time_gpu(vp_rid))
				cpu_ms_list.append(RenderingServer.viewport_get_measured_render_time_cpu(vp_rid))
			_send_key(KEY_W, false)

	# R36 Live Heavy VFX Combat Phase (HD-2D + Free3D + Chain Cinema + Flame Nova + GPU Particles)
	player_ctrl.call("set_camera_mode", "overhead", true)
	var c_pos: Vector3 = Vector3(4.8, _sample_outskirts_y(4.8, -262.0, 12.0), -262.0)
	player_ctrl.call("teleport_clean_with_party", c_pos + Vector3(0.0, 0.0, 2.5), 180.0, 0.0, true)
	_step_seamless_buildings_and_chests(0.05, true)
	await _wait_frames(6, 3)
	combat_engine.start_encounter([{"species_id": "mon_ruin_knight", "world_monster_id": "ruin_knight_boss_1", "level": 9, "pos": c_pos, "is_unique": true}], c_pos, "ruin_knight_boss_1")
	await _wait_frames(2, 1)
	prev_us = Time.get_ticks_usec()
	var tc1: int = Time.get_ticks_usec()
	var art_tick: int = 0
	var c1_frames: int = 0
	while (float(Time.get_ticks_usec() - tc1) / 1000000.0 < 2.0 or c1_frames < 220) and combat_engine.is_in_combat():
		await get_tree().process_frame
		prev_us = _record_perf(prev_us, "r36_combat_vfx_hd2d", frame_ms_list, dc_list, obj_list, prim_list, phases)
		gpu_ms_list.append(RenderingServer.viewport_get_measured_render_time_gpu(vp_rid))
		cpu_ms_list.append(RenderingServer.viewport_get_measured_render_time_cpu(vp_rid))
		c1_frames += 1
		art_tick += 1
		if art_tick == 40:
			combat_engine.trigger_art(0)
		elif art_tick == 95:
			combat_engine.trigger_art(3)
		elif art_tick == 145:
			combat_engine.set("_concert_gauge", 300.0)
			combat_engine.trigger_concert_chain_attack()
		elif art_tick == 148 and bool(combat_engine.get_combat_hud_snapshot().get("chain_attack_active", false)):
			combat_engine.select_chain_attack_art(0)
		elif art_tick == 192 and bool(combat_engine.get_combat_hud_snapshot().get("chain_attack_active", false)):
			combat_engine.select_chain_attack_art(0)
	if bool(combat_engine.get_combat_hud_snapshot().get("chain_attack_active", false)):
		combat_engine.select_chain_attack_art(0)
	if combat_engine.is_in_combat():
		await _tap_key_async(KEY_V)
		await _wait_frames(2, 1)
		prev_us = Time.get_ticks_usec()
		var tc2: int = Time.get_ticks_usec()
		var c2_frames: int = 0
		while (float(Time.get_ticks_usec() - tc2) / 1000000.0 < 1.6 or c2_frames < 180 or frame_ms_list.size() < 1620) and combat_engine.is_in_combat():
			await get_tree().process_frame
			prev_us = _record_perf(prev_us, "r36_combat_vfx_free3d", frame_ms_list, dc_list, obj_list, prim_list, phases)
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
			print("[R36 G4 SPIKE] f=%d phase=%s ms=%.2f gpu=%.2f cpu=%.2f dc=%d" % [
				i_p, pn, fms,
				gpu_ms_list[i_p] if i_p < gpu_ms_list.size() else 0.0,
				cpu_ms_list[i_p] if i_p < cpu_ms_list.size() else 0.0,
				dc_list[i_p]
			])
	for pn_out: String in ph_order:
		var ps2: Dictionary = ph_stats[pn_out] as Dictionary
		var cnt: float = maxf(1.0, float(ps2["n"]))
		print("[R36 G4 PHASE] %-26s n=%3d avg=%.2f max=%.2f gpu=%.2f cpu=%.2f dc=%d" % [
			pn_out, int(ps2["n"]), float(ps2["ms"]) / cnt, float(ps2["max_ms"]),
			float(ps2["gpu"]) / cnt, float(ps2["cpu"]) / cnt, int(round(float(ps2["dc"]) / cnt))
		])

	var csv_lines: Array[String] = ["frame,frame_ms,draw_calls,objects,primitives,phase"]
	for i: int in range(frame_ms_list.size()):
		csv_lines.append("%d,%.3f,%d,%d,%d,%s" % [i, frame_ms_list[i], dc_list[i], obj_list[i], prim_list[i], phases[i]])
	var f_csv: FileAccess = FileAccess.open(deliv_dir.path_join("real_play_frame_times_r36.csv"), FileAccess.WRITE)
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
	_write_json(deliv_dir.path_join("perf_samples_r36.json"), perf_samples)
	return perf_summary
