extends RefCounted

## Core City Scene Bootstrap, World Module Instantiation, Signal Wiring & Frame0 Shader Prebind.
## Owned by `WindbellCityScene` (`res://core/windbell_city_scene.gd`).
## NOTE: Intentionally omits `class_name` to prevent cyclic preload dependencies.

var _sc: Node3D = null


func _init(sc: Node3D = null) -> void:
	_sc = sc

func _inst_script(res_path: String, node_name: String = "") -> Variant:
	var scr: GDScript = ResourceLoader.load(res_path) as GDScript
	if scr == null:
		push_error("[CORE] Missing script: %s" % res_path)
		return null
	var obj: Variant = scr.new()
	if obj is Node and not node_name.is_empty():
		(obj as Node).name = node_name
	return obj


func _inst_script_with_fallback(primary_path: String, _fallback_path: String, label_name: String) -> Node:
	return _inst_script(primary_path, label_name) as Node

func _build_city() -> void:
	_sc.kit_script = ResourceLoader.load(_sc.KIT_SCRIPT_PATH) as GDScript

	var mats_scr: GDScript = ResourceLoader.load(_sc.MATS_SCRIPT_PATH) as GDScript if ResourceLoader.exists(_sc.MATS_SCRIPT_PATH) else null
	if mats_scr == null:
		mats_scr = ResourceLoader.load(_sc.MATS_SCRIPT_PATH) as GDScript
	if mats_scr == null:
		mats_scr = ResourceLoader.load(_sc.MATS_SCRIPT_PATH) as GDScript
	if mats_scr != null:
		_sc.mats = mats_scr.new()

	_sc.lighting_rig = _inst_script_with_fallback(_sc.RIG_SCRIPT_PATH, _sc.RIG_SCRIPT_PATH, "LightingRig") as Node3D
	if _sc.lighting_rig != null:
		_sc.add_child(_sc.lighting_rig)
		if _sc.lighting_rig.has_method("setup_rig"):
			_sc.lighting_rig.call("setup_rig", _sc.hero_cam, _sc.mats)
		_sc._disable_multimesh_interp(_sc.lighting_rig)
		var bird_init: Node3D = _sc.lighting_rig.get("_bird_mmi") as Node3D
		if bird_init != null and is_instance_valid(bird_init):
			bird_init.position.y += 16.0

	_sc._world_root = Node3D.new()
	_sc._world_root.name = "WorldRoot"
	_sc.add_child(_sc._world_root)

	_sc._exterior_root = Node3D.new()
	_sc._exterior_root.name = "ExteriorTownRoot"
	_sc._world_root.add_child(_sc._exterior_root)

	_sc._actors_root = Node3D.new()
	_sc._actors_root.name = "ActorsRoot"
	_sc.add_child(_sc._actors_root)

	var chunk_sz: float = maxf(120.0, float(_sc._contract.get("batch_chunk_size_m", 120.0)))
	if _sc.mats != null and _sc.mats.has_method("begin_batch"):
		_sc.mats.call("begin_batch", _sc._exterior_root, chunk_sz)

	# 1. R39 Three-Side Mainland Terrain
	_sc.terrain_builder = _inst_script_with_fallback(_sc.TERRAIN_SCRIPT_PATH, _sc.TERRAIN_SCRIPT_PATH, "TieredTerrainBuilder") as Node
	if _sc.terrain_builder != null:
		_sc._exterior_root.add_child(_sc.terrain_builder)
		if _sc.terrain_builder.has_method("setup"):
			_sc.terrain_builder.call("setup", _sc._exterior_root, _sc.mats, _sc._contract)
		if _sc.terrain_builder.has_method("build_all"):
			_sc.terrain_builder.call("build_all")
		elif _sc.terrain_builder.has_method("build"):
			_sc.terrain_builder.call("build", _sc._exterior_root, _sc.mats, _sc._contract)

	# 2. South Harbor Arcade Bazaar
	_sc.harbor_market_builder = _inst_script(_sc.HARBOR_SCRIPT_PATH, "HarborMarketBuilder") as Node
	if _sc.harbor_market_builder != null:
		_sc._exterior_root.add_child(_sc.harbor_market_builder)
		if _sc.harbor_market_builder.has_method("setup"):
			_sc.harbor_market_builder.call("setup", _sc._exterior_root, _sc.mats, _sc._contract)
		if _sc.harbor_market_builder.has_method("build_all"):
			_sc.harbor_market_builder.call("build_all")

	# 3. North Outskirts + Emerald Highlands
	_sc.outskirts_builder = _inst_script_with_fallback(_sc.HIGHLANDS_SCRIPT_PATH, _sc.HIGHLANDS_SCRIPT_PATH, "HighlandsBuilder") as Node
	if _sc.outskirts_builder != null:
		_sc._exterior_root.add_child(_sc.outskirts_builder)
		if _sc.outskirts_builder.has_method("setup"):
			_sc.outskirts_builder.call("setup", _sc._exterior_root, _sc.mats, _sc._contract)
		if _sc.outskirts_builder.has_method("build_all"):
			_sc.outskirts_builder.call("build_all")
		_remap_r39_caravan_shop_service()

	# 4. South Bay Archipelago
	if ResourceLoader.exists(_sc.SOUTH_BAY_SCRIPT_PATH):
		var sb_scr: GDScript = ResourceLoader.load(_sc.SOUTH_BAY_SCRIPT_PATH) as GDScript
		if sb_scr != null:
			_sc.south_bay_builder = sb_scr.new() as Node
			if _sc.south_bay_builder != null:
				_sc.south_bay_builder.name = "SouthBayBuilder"
				_sc._exterior_root.add_child(_sc.south_bay_builder)
				if _sc.south_bay_builder.has_method("setup"):
					_sc.south_bay_builder.call("setup", _sc._exterior_root, _sc.mats, _sc._contract)
				if _sc.south_bay_builder.has_method("build_all"):
					_sc.south_bay_builder.call("build_all")

	# 5. R39 East/West/North World Highways & World Gates
	if ResourceLoader.exists(_sc.ROADS_SCRIPT_PATH):
		var rd_scr: GDScript = ResourceLoader.load(_sc.ROADS_SCRIPT_PATH) as GDScript
		if rd_scr != null:
			_sc.world_roads_builder = rd_scr.new() as Node
			if _sc.world_roads_builder != null:
				_sc.world_roads_builder.name = "WorldRoadsBuilder"
				_sc._exterior_root.add_child(_sc.world_roads_builder)
				if _sc.world_roads_builder.has_method("setup"):
					_sc.world_roads_builder.call("setup", _sc._exterior_root, _sc.mats, _sc._contract)
				if _sc.world_roads_builder.has_method("build_all"):
					_sc.world_roads_builder.call("build_all")

	# 5b. R40 Chapter 1 World Builder: East Road Bandit Camp + Open West Gate -> D1 Old Windmill Ruins
	if ResourceLoader.exists(_sc.CH1_WORLD_SCRIPT_PATH):
		var ch1_scr: GDScript = ResourceLoader.load(_sc.CH1_WORLD_SCRIPT_PATH) as GDScript
		if ch1_scr != null:
			_sc.ch1_world_builder = ch1_scr.new() as Node
			_sc.ch1_builder = _sc.ch1_world_builder
			if _sc.ch1_world_builder != null:
				_sc.ch1_world_builder.name = "Ch1WorldBuilder"
				_sc._exterior_root.add_child(_sc.ch1_world_builder)
				if _sc.ch1_world_builder.has_method("setup"):
					_sc.ch1_world_builder.call("setup", _sc._exterior_root, _sc.mats, _sc._contract)
				if _sc.ch1_world_builder.has_method("build_all"):
					_sc.ch1_world_builder.call("build_all")
				if _sc.ch1_world_builder.has_method("open_west_gate_passage") and _sc.world_roads_builder != null:
					var opened_cnt: int = int(_sc.ch1_world_builder.call("open_west_gate_passage", _sc.world_roads_builder))
					print("[R40 CH1 WORLD] west_gate_opened_count=%d" % opened_cnt)

	# 6. Mid & Upper Flagship Seamless Buildings
	_sc.mid_builder = _inst_script(_sc.MID_SCRIPT_PATH, "MidInteriorsBuilder") as Node
	if _sc.mid_builder != null:
		_sc._exterior_root.add_child(_sc.mid_builder)
		if _sc.mid_builder.has_method("setup"):
			_sc.mid_builder.call("setup", _sc._exterior_root, _sc.mats, _sc._contract)
		if _sc.mid_builder.has_method("build_all"):
			_sc.mid_builder.call("build_all")

	_sc.upper_builder = _inst_script(_sc.UPPER_SCRIPT_PATH, "UpperInteriorsBuilder") as Node
	if _sc.upper_builder != null:
		_sc._exterior_root.add_child(_sc.upper_builder)
		if _sc.upper_builder.has_method("setup"):
			_sc.upper_builder.call("setup", _sc._exterior_root, _sc.mats, _sc._contract)
		if _sc.upper_builder.has_method("build_all"):
			_sc.upper_builder.call("build_all")

	_cache_step_animation_arg_counts()
	_index_buildings_and_chests()
	_index_and_prepare_attached_skybridges()
	_sc._prepare_foliage_no_batch(_sc._exterior_root)

	# Batch-before-cull guarantee: ensure all static world builders remain visible through flush_batch()
	for ext_bld: Node in [_sc.outskirts_builder, _sc.south_bay_builder, _sc.world_roads_builder, _sc.ch1_world_builder]:
		if ext_bld != null:
			for ch: Node in ext_bld.get_children():
				if ch is Node3D:
					(ch as Node3D).visible = true

	if _sc._batching_helper != null:
		_sc._batching_helper._optimize_small_shadow_casters(_sc._exterior_root, true)

	if _sc.mats != null and _sc.mats.has_method("flush_batch"):
		var fb: Variant = _sc.mats.call("flush_batch")
		if fb is Dictionary:
			_sc._batch_stats = fb as Dictionary
			print("[R40 BATCH] %s" % JSON.stringify(_sc._batch_stats))

	# 7. R40 Gather Manager: 44 Base + 6 Ch1 Extra Nodes = 50 Dynamic Nodes
	_sc.gather_mgr = _inst_script_with_fallback(_sc.GATHER_SCRIPT_PATH, _sc.GATHER_SCRIPT_PATH, "GatherManager") as Node
	if _sc.gather_mgr != null:
		_sc._exterior_root.add_child(_sc.gather_mgr)
		if _sc.gather_mgr.has_method("setup"):
			_sc.gather_mgr.call("setup", _sc._exterior_root, _sc.mats)
		if _sc.gather_mgr.has_method("build_all"):
			_sc.gather_mgr.call("build_all")
		if _sc.ch1_world_builder != null and _sc.ch1_world_builder.has_method("get_extra_gather_specs") and _sc.gather_mgr.has_method("add_extra_gather_specs"):
			var ex_specs_v: Variant = _sc.ch1_world_builder.call("get_extra_gather_specs")
			if ex_specs_v is Array:
				var typed_specs: Array[Dictionary] = []
				for sv: Variant in (ex_specs_v as Array):
					if sv is Dictionary:
						typed_specs.append(sv as Dictionary)
				var added_g: int = int(_sc.gather_mgr.call("add_extra_gather_specs", typed_specs))
				print("[R40 GATHER] extra_added=%d" % added_g)

	_sc._batch_static_foliage_to_multimesh(_sc._exterior_root)
	_sc._disable_tiny_interior_prop_shadows_in_buildings()
	_sc._batch_per_building_cutaway_groups()
	_sc._batch_attached_skybridges()
	if _sc._batching_helper != null:
		_sc._batching_helper._optimize_small_shadow_casters(_sc._world_root, false)
	_sc._enforce_zero_dither_culling(_sc._world_root)
	_sc._disable_multimesh_interp(_sc._world_root)
	_sc._setup_terrain_occlusion_culling()

	var spawn_ref: Vector3 = Vector3(2.8, 18.0, 44.5)
	for bld_rst: Node in [_sc.outskirts_builder, _sc.south_bay_builder, _sc.world_roads_builder, _sc.ch1_world_builder, _sc.gather_mgr]:
		if bld_rst != null and bld_rst.has_method("update_distance_culling"):
			bld_rst.call("update_distance_culling", spawn_ref)

	if not _sc._contract.has("default_spawn"):
		_sc._contract["default_spawn"] = {"pos": [2.8, 18.0, 44.5], "yaw": 180.0, "cam_yaw": 0.0}

	# 8. R40 Persistent RPG State (Ch1 Items/Equips/44 Chests/18 Quests/OOC Recovery/Wind Seal/7 Waystones)
	var rpg_scr: GDScript = ResourceLoader.load(_sc.RPG_STATE_SCRIPT_PATH) as GDScript if ResourceLoader.exists(_sc.RPG_STATE_SCRIPT_PATH) else null
	if rpg_scr == null:
		rpg_scr = ResourceLoader.load(_sc.RPG_STATE_SCRIPT_PATH) as GDScript
	if rpg_scr != null:
		_sc.rpg_state = rpg_scr.new() as Node
		if _sc.rpg_state != null:
			_sc.rpg_state.name = "RPGState"
			_sc.add_child(_sc.rpg_state)
			_sc.rpg_state.setup()

	var theme_scr: GDScript = ResourceLoader.load(_sc.UI_THEME_SCRIPT_PATH) as GDScript
	if theme_scr == null:
		theme_scr = ResourceLoader.load(_sc.UI_THEME_SCRIPT_PATH) as GDScript
	if theme_scr != null:
		var th_v: Variant = theme_scr.new()
		if th_v is RefCounted:
			_sc.ui_theme = th_v as RefCounted

	# 9. R40 Player Controller (West Bounds Extended to x >= -342.0 + Grounded Fallback)
	_sc.player_ctrl = _inst_script_with_fallback(_sc.PLAYER_SCRIPT_PATH, _sc.PLAYER_SCRIPT_PATH, "PlayerController") as Node
	if _sc.player_ctrl != null:
		_sc._actors_root.add_child(_sc.player_ctrl)
		_sc.player_ctrl.setup(_sc._actors_root, _sc.mats, _sc.lighting_rig, _sc._contract)
		_sc.player_ctrl.set("force_3d_on_combat", false)
		_sc._sync_party_visuals_from_state()
		if _sc.player_ctrl.has_method("register_fine_occluders_under"):
			_sc._r38_fine_occluder_count = int(_sc.player_ctrl.call("register_fine_occluders_under", _sc._exterior_root))

	# 10. R40 HUD (Zero-Alloc 24px Dialogue, OOC Regen Badge, Wind-Seal Banner, West Mill Minimap)
	_sc.ui_hud = _inst_script_with_fallback(_sc.HUD_SCRIPT_PATH, _sc.HUD_SCRIPT_PATH, "UIHud") as CanvasLayer
	_sc.hud = _sc.ui_hud
	if _sc.ui_hud != null:
		_sc.add_child(_sc.ui_hud)

	# 11. R40 Interaction Manager (13 Calibrated 128px NPCs on R39BattleSpriteActor + IME-Safe Zero-Lag Dialogue)
	_sc.interaction_mgr = _inst_script_with_fallback(_sc.INTERACT_SCRIPT_PATH, _sc.INTERACT_SCRIPT_PATH, "InteractionManager") as Node
	if _sc.interaction_mgr != null:
		_sc._actors_root.add_child(_sc.interaction_mgr)
		_sc.interaction_mgr.setup(_sc._actors_root, _sc.mats, _sc.player_ctrl, {
			"tier0": _sc.upper_builder,
			"tier1": _sc.harbor_market_builder,
			"tier2": _sc.terrain_builder,
			"tavern": _sc.mid_builder,
			"tier3": _sc.outskirts_builder,
		}, _sc.ui_hud)
		_sc.interaction_mgr.elevator_call_anchors.clear()
		_register_r39_extra_npcs_and_anchors(_sc.south_bay_builder)
		_register_r39_extra_npcs_and_anchors(_sc.world_roads_builder)
		_register_r39_extra_npcs_and_anchors(_sc.ch1_world_builder)
		_index_space_scoped_interactions()
		_register_npc_actors_for_r39_tilt()

	if _sc.player_ctrl != null:
		_sc.player_ctrl.bind_ui_hud(_sc.ui_hud)
		if _sc.interaction_mgr != null and _sc.player_ctrl.is_connected("interact_pressed", Callable(_sc.interaction_mgr, "_on_interact_pressed")):
			_sc.player_ctrl.disconnect("interact_pressed", Callable(_sc.interaction_mgr, "_on_interact_pressed"))
		if _sc.interaction_mgr != null and _sc.player_ctrl.is_connected("bag_pressed", Callable(_sc.interaction_mgr, "_on_bag_pressed")):
			_sc.player_ctrl.disconnect("bag_pressed", Callable(_sc.interaction_mgr, "_on_bag_pressed"))
		if not _sc.player_ctrl.is_connected("interact_pressed", Callable(_sc, "_on_scene_interact_pressed")):
			_sc.player_ctrl.connect("interact_pressed", Callable(_sc, "_on_scene_interact_pressed"))
		if not _sc.player_ctrl.is_connected("bag_pressed", Callable(_sc, "_on_r35_bag_pressed")):
			_sc.player_ctrl.connect("bag_pressed", Callable(_sc, "_on_r35_bag_pressed"))
		if _sc.player_ctrl.has_signal("camera_mode_changed") and not _sc.player_ctrl.is_connected("camera_mode_changed", Callable(_sc, "_on_camera_mode_changed")):
			_sc.player_ctrl.connect("camera_mode_changed", Callable(_sc, "_on_camera_mode_changed"))

	if _sc.ui_hud != null and _sc.interaction_mgr != null:
		if _sc.ui_hud.is_connected("bag_requested", Callable(_sc.interaction_mgr, "_on_bag_pressed")):
			_sc.ui_hud.disconnect("bag_requested", Callable(_sc.interaction_mgr, "_on_bag_pressed"))
		if _sc.ui_hud.has_signal("bag_requested") and not _sc.ui_hud.is_connected("bag_requested", Callable(_sc, "_on_r35_bag_pressed")):
			_sc.ui_hud.connect("bag_requested", Callable(_sc, "_on_r35_bag_pressed"))

	# 12. R40 Monster Manager (10 Ch1 Spawns + Lv.11 Elite Gray + Lv.12 Boss Siphon Golem), Audio, VFX, R40 Combat Engine
	_sc.monster_mgr = _inst_script_with_fallback(_sc.MONSTER_SCRIPT_PATH, _sc.MONSTER_SCRIPT_PATH, "MonsterManager") as Node
	if _sc.monster_mgr != null:
		_sc._actors_root.add_child(_sc.monster_mgr)
		_sc.monster_mgr.set("r35_live_combat_bridge", true)
		if _sc.monster_mgr.has_method("set_south_bay_builder") and _sc.south_bay_builder != null:
			_sc.monster_mgr.call("set_south_bay_builder", _sc.south_bay_builder)
		if _sc.monster_mgr.has_method("set_ch1_world_builder") and _sc.ch1_world_builder != null:
			_sc.monster_mgr.call("set_ch1_world_builder", _sc.ch1_world_builder)
		if _sc.monster_mgr.has_method("setup"):
			_sc.monster_mgr.call("setup", _sc._actors_root, _sc.mats, _sc.player_ctrl, _sc.outskirts_builder, _sc.ui_hud)
		if _sc.monster_mgr.has_signal("encounter_triggered") and not _sc.monster_mgr.is_connected("encounter_triggered", Callable(_sc, "_on_monster_encounter_triggered")):
			_sc.monster_mgr.connect("encounter_triggered", Callable(_sc, "_on_monster_encounter_triggered"))
	_apply_r42_actor_and_boss_polish()

	var audio_scr: GDScript = ResourceLoader.load(_sc.AUDIO_SCRIPT_PATH) as GDScript if ResourceLoader.exists(_sc.AUDIO_SCRIPT_PATH) else null
	if audio_scr != null:
		_sc.combat_audio = audio_scr.new() as Node
		if _sc.combat_audio != null:
			_sc.combat_audio.name = "CombatAudio"
			_sc.add_child(_sc.combat_audio)
			var is_hl: bool = (DisplayServer.get_name() == "headless")
			if _sc.combat_audio.has_method("setup"):
				_sc.combat_audio.call("setup", is_hl)
			if not is_hl and _sc.combat_audio.has_method("set_bgm_state"):
				_sc.combat_audio.call("set_bgm_state", "town")
				_sc._r38_last_bgm_zone = "town"

	var vfx_scr: GDScript = ResourceLoader.load(_sc.COMBAT_VFX_SCRIPT_PATH) as GDScript if ResourceLoader.exists(_sc.COMBAT_VFX_SCRIPT_PATH) else null
	if vfx_scr == null:
		vfx_scr = ResourceLoader.load(_sc.COMBAT_VFX_SCRIPT_PATH) as GDScript
	if vfx_scr != null:
		_sc.combat_vfx = vfx_scr.new() as Node3D
		if _sc.combat_vfx != null:
			_sc.combat_vfx.name = "CombatVfx"
			_sc.combat_vfx.setup(_sc._world_root)
			_polish_combat_target_diamond(_sc.combat_vfx)
			_sc.combat_vfx.visible = false

	var eng_scr: GDScript = ResourceLoader.load(_sc.COMBAT_ENGINE_SCRIPT_PATH) as GDScript if ResourceLoader.exists(_sc.COMBAT_ENGINE_SCRIPT_PATH) else null
	if eng_scr == null:
		eng_scr = ResourceLoader.load(_sc.COMBAT_ENGINE_SCRIPT_PATH) as GDScript
	if eng_scr != null:
		_sc.combat_engine = eng_scr.new() as Node
		if _sc.combat_engine != null:
			_sc.combat_engine.name = "CombatEngine"
			_sc.add_child(_sc.combat_engine)
			_sc.combat_engine.setup(_sc.rpg_state, _sc.player_ctrl, _sc.combat_vfx, _sc._world_root)
			if _sc.combat_engine.has_method("set_monster_manager") and _sc.monster_mgr != null:
				_sc.combat_engine.call("set_monster_manager", _sc.monster_mgr)
			if _sc.combat_engine.has_method("bind_combat_audio") and _sc.combat_audio != null:
				_sc.combat_engine.call("bind_combat_audio", _sc.combat_audio)
			_connect_combat_engine_signals()

	# 13. R40 Bright Sunlit Growth Menu (>=14px, Wind Seal + Waystone Fast Travel) & Town Services UI
	var gm_scr: GDScript = ResourceLoader.load(_sc.GROWTH_SCRIPT_PATH) as GDScript if ResourceLoader.exists(_sc.GROWTH_SCRIPT_PATH) else ResourceLoader.load(_sc.GROWTH_SCRIPT_PATH) as GDScript
	if gm_scr != null:
		_sc.growth_menu_ui = gm_scr.new() as CanvasLayer
		_sc.growth_ui = _sc.growth_menu_ui
		if _sc.growth_menu_ui != null:
			_sc.growth_menu_ui.name = "GrowthMenuUI"
			_sc.add_child(_sc.growth_menu_ui)
			if _sc.growth_menu_ui.has_method("setup"):
				_sc.growth_menu_ui.call("setup", _sc.rpg_state, _sc.ui_theme)
			_connect_growth_menu_signals()
			_sc.growth_menu_ui.set_process(false)

	var ts_scr: GDScript = ResourceLoader.load(_sc.SERVICES_SCRIPT_PATH) as GDScript if ResourceLoader.exists(_sc.SERVICES_SCRIPT_PATH) else ResourceLoader.load(_sc.SERVICES_SCRIPT_PATH) as GDScript
	if ts_scr != null:
		_sc.town_services_ui = ts_scr.new() as CanvasLayer
		_sc.town_ui = _sc.town_services_ui
		if _sc.town_services_ui != null:
			_sc.town_services_ui.name = "TownServicesUI"
			_sc.add_child(_sc.town_services_ui)
			if _sc.town_services_ui.has_method("setup"):
				_sc.town_services_ui.call("setup", _sc.rpg_state, _sc.ui_theme)
			_connect_town_services_signals()
			_sc.town_services_ui.set_process(false)

	# 14. Floating 3D NPC Quest Markers
	if ResourceLoader.exists(_sc.QUEST_MARKERS_SCRIPT_PATH):
		var qm_scr: GDScript = ResourceLoader.load(_sc.QUEST_MARKERS_SCRIPT_PATH) as GDScript
		if qm_scr != null:
			_sc.quest_markers = qm_scr.new() as Node
			if _sc.quest_markers != null:
				_sc.quest_markers.name = "QuestNpcMarkers"
				_sc._actors_root.add_child(_sc.quest_markers)
				if _sc.quest_markers.has_method("setup"):
					_sc.quest_markers.call("setup", _sc._actors_root, _sc.rpg_state)
				if _sc.quest_markers.has_method("sync_from_interaction_mgr"):
					_sc.quest_markers.call("sync_from_interaction_mgr", _sc.interaction_mgr)

	_connect_rpg_state_signals()
	_connect_r39_signals()
	_connect_r40_signals()
	_bind_r35_hud()
	_connect_r38_hud_signals()
	_sc._push_r39_markers_to_hud()

	# 15. R43 Chapter 1 Story Controller
	if ResourceLoader.exists(_sc.CH1_STORY_SCRIPT_PATH):
		var st_scr: GDScript = ResourceLoader.load(_sc.CH1_STORY_SCRIPT_PATH) as GDScript
		if st_scr != null:
			_sc.ch1_story_controller = st_scr.new() as Node
			if _sc.ch1_story_controller != null:
				_sc.ch1_story_controller.name = "Ch1StoryController"
				_sc.add_child(_sc.ch1_story_controller)
				if _sc.ch1_story_controller.has_method("setup"):
					_sc.ch1_story_controller.call(
						"setup",
						_sc,
						_sc.rpg_state,
						_sc.ui_hud,
						_sc.lighting_rig,
						_sc.combat_engine,
						_sc.interaction_mgr,
						_sc.player_ctrl
					)

	_connect_r43_story_signals()
	_sc._sync_party_visuals_from_state()
	if _sc.quest_markers != null and _sc.quest_markers.has_method("refresh_all_markers"):
		_sc.quest_markers.call("refresh_all_markers")

	_sc._strengthen_actor_contact_shadows(_sc._actors_root)
	_sc._setup_minimap_viewport_cache()
	_sc._init_exterior_light_cache()
	_sc._step_seamless_buildings_and_chests(0.0, true)
	_prebind_frame0_pipelines()

func _index_buildings_and_chests() -> void:
	_sc._buildings.clear()
	_sc._buildings_by_id.clear()
	for bld_src: Node in [_sc.mid_builder, _sc.upper_builder]:
		if bld_src == null or not bld_src.has_method("get_buildings"):
			continue
		var arr_v: Variant = bld_src.call("get_buildings")
		if not (arr_v is Array):
			continue
		for item: Variant in (arr_v as Array):
			if not (item is Dictionary):
				continue
			var b: Dictionary = item as Dictionary
			var bid: String = str(b.get("id", ""))
			var b_root: Node3D = b.get("root", null) as Node3D
			if b_root != null and is_instance_valid(b_root):
				b_root.set_meta(&"_r27_no_batch", true)
			_sc._buildings.append(b)
			if not bid.is_empty():
				_sc._buildings_by_id[bid] = b

	_sc._chests.clear()
	_sc._chests_by_id.clear()
	_sc._chest_owner_by_id.clear()
	_sc._harbor_chest_ids.clear()
	_sc._outskirts_chest_ids.clear()
	for ch_src: Node in [_sc.terrain_builder, _sc.harbor_market_builder, _sc.outskirts_builder, _sc.mid_builder, _sc.upper_builder]:
		if ch_src == null or not ch_src.has_method("get_treasure_chests"):
			continue
		var carr: Variant = ch_src.call("get_treasure_chests")
		if not (carr is Array):
			continue
		for cv: Variant in (carr as Array):
			if not (cv is Dictionary):
				continue
			var cd: Dictionary = cv as Dictionary
			var cid: String = str(cd.get("id", ""))
			if cid.is_empty() or _sc._chests_by_id.has(cid):
				continue
			_sc._chests.append(cd)
			_sc._chests_by_id[cid] = cd
			_sc._chest_owner_by_id[cid] = ch_src
			if ch_src == _sc.harbor_market_builder:
				_sc._harbor_chest_ids.append(cid)
			elif ch_src == _sc.outskirts_builder:
				_sc._outskirts_chest_ids.append(cid)
	_sc._r37_highlands_chest_ids.clear()
	var filtered_osk: Array[String] = []
	for cid: String in _sc._outskirts_chest_ids:
		if cid.begins_with("r37_chest_"):
			_sc._r37_highlands_chest_ids.append(cid)
		else:
			filtered_osk.append(cid)
	_sc._outskirts_chest_ids = filtered_osk
	_sc._r38_south_bay_chest_ids.clear()
	if _sc.south_bay_builder != null and _sc.south_bay_builder.has_method("get_treasure_chests"):
		var carr: Variant = _sc.south_bay_builder.call("get_treasure_chests")
		if carr is Array:
			for cv: Variant in (carr as Array):
				if not (cv is Dictionary):
					continue
				var cd: Dictionary = cv as Dictionary
				var cid: String = str(cd.get("id", ""))
				if cid.is_empty() or _sc._chests_by_id.has(cid):
					continue
				_sc._chests.append(cd)
				_sc._chests_by_id[cid] = cd
				_sc._chest_owner_by_id[cid] = _sc.south_bay_builder
				_sc._r38_south_bay_chest_ids.append(cid)
	_sc._r40_chest_ids.clear()
	if _sc.ch1_world_builder == null:
		return
	var carr: Variant = null
	if _sc.ch1_world_builder.has_method("get_chests"):
		carr = _sc.ch1_world_builder.call("get_chests")
	elif _sc.ch1_world_builder.has_method("get_treasure_chests"):
		carr = _sc.ch1_world_builder.call("get_treasure_chests")
	if carr is Array:
		for cv: Variant in (carr as Array):
			if not (cv is Dictionary):
				continue
			var cd: Dictionary = cv as Dictionary
			var cid: String = str(cd.get("id", ""))
			if cid.is_empty() or _sc._chests_by_id.has(cid):
				continue
			_sc._chests.append(cd)
			_sc._chests_by_id[cid] = cd
			_sc._chest_owner_by_id[cid] = _sc.ch1_world_builder
			_sc._r40_chest_ids.append(cid)

func _index_space_scoped_interactions() -> void:
	_sc._npc_space_meta.clear()
	for bld: Node in [_sc.terrain_builder, _sc.harbor_market_builder, _sc.outskirts_builder, _sc.mid_builder, _sc.upper_builder]:
		if bld != null and bld.has_method("get_npc_anchors"):
			var arr: Variant = bld.call("get_npc_anchors")
			if arr is Array:
				for a_v: Variant in (arr as Array):
					if a_v is Dictionary:
						var ad: Dictionary = a_v as Dictionary
						var nid: String = str(ad.get("id", ""))
						if not nid.is_empty():
							_sc._npc_space_meta[nid] = {
								"space": str(ad.get("space", "exterior")),
								"floor_idx": int(ad.get("floor_idx", 0)),
							}

	_sc._all_shop_anchors.clear()
	_sc._all_extra_anchors.clear()
	_sc._all_spawned_npcs_r34.clear()
	_sc._vis_spawned_npcs_r34.clear()
	if _sc.interaction_mgr != null:
		for nd: Dictionary in _sc.interaction_mgr.spawned_npcs:
			var nb: CharacterBody3D = nd.get("body", null) as CharacterBody3D
			if nb != null and is_instance_valid(nb):
				if not nd.has("_saved_kind"):
					nd["_saved_kind"] = str(nd.get("kind", "resident"))
				if not nd.has("_saved_pos") and nb.global_position.x < 5000.0 and nb.global_position.y > -200.0:
					nd["_saved_pos"] = nb.global_position
		_sc._all_spawned_npcs_r34 = _sc.interaction_mgr.spawned_npcs.duplicate()
		_sc._vis_spawned_npcs_r34 = _sc.interaction_mgr.spawned_npcs.duplicate()
		for sa: Dictionary in _sc.interaction_mgr.shop_anchors:
			var sdup: Dictionary = sa.duplicate(true)
			if not sdup.has("space"):
				sdup["space"] = _sc._infer_anchor_space(sdup)
			if str(sdup.get("line", "")).is_empty():
				var stxt: String = str(sdup.get("text", sdup.get("desc", sdup.get("dialogue", ""))))
				if not stxt.is_empty():
					sdup["line"] = stxt
			_sc._all_shop_anchors.append(sdup)
		for ea: Dictionary in _sc.interaction_mgr.extra_anchors:
			var edup: Dictionary = ea.duplicate(true)
			if not edup.has("space"):
				edup["space"] = _sc._infer_anchor_space(edup)
			if str(edup.get("line", "")).is_empty():
				var etxt: String = str(edup.get("text", edup.get("desc", edup.get("dialogue", ""))))
				if etxt.is_empty() and edup.get("lines") is Array and not (edup["lines"] as Array).is_empty():
					etxt = str((edup["lines"] as Array)[0])
				if not etxt.is_empty():
					edup["line"] = etxt
			var cur_k: String = str(edup.get("kind", "tavern"))
			if not (cur_k in _sc.R34_SUPPORTED_ANCHOR_KINDS):
				edup["r34_kind"] = cur_k
				edup["kind"] = "tavern"
			_sc._all_extra_anchors.append(edup)
	if _sc.south_bay_builder != null and _sc.south_bay_builder.has_method("get_npc_anchors"):
		var arr: Variant = _sc.south_bay_builder.call("get_npc_anchors")
		if arr is Array:
			for a_v: Variant in (arr as Array):
				if a_v is Dictionary:
					var ad: Dictionary = a_v as Dictionary
					var nid: String = str(ad.get("id", ""))
					if not nid.is_empty():
						_sc._npc_space_meta[nid] = {
							"space": str(ad.get("space", "exterior")),
							"floor_idx": int(ad.get("floor_idx", 0)),
						}
	if _sc.world_roads_builder != null and _sc.world_roads_builder.has_method("get_npc_anchors"):
		var arr: Variant = _sc.world_roads_builder.call("get_npc_anchors")
		if arr is Array:
			for a_v: Variant in (arr as Array):
				if a_v is Dictionary:
					var ad: Dictionary = a_v as Dictionary
					var nid: String = str(ad.get("id", ""))
					if not nid.is_empty():
						_sc._npc_space_meta[nid] = {
							"space": str(ad.get("space", "exterior")),
							"floor_idx": int(ad.get("floor_idx", 0)),
						}

func _connect_combat_engine_signals() -> void:
	if _sc.combat_engine == null:
		return
	if not _sc.combat_engine.is_connected("combat_started", Callable(_sc, "_on_r35_combat_started")):
		_sc.combat_engine.connect("combat_started", Callable(_sc, "_on_r35_combat_started"))
	if not _sc.combat_engine.is_connected("combat_ended", Callable(_sc, "_on_r35_combat_ended")):
		_sc.combat_engine.connect("combat_ended", Callable(_sc, "_on_r35_combat_ended"))
	if not _sc.combat_engine.is_connected("combat_callout", Callable(_sc, "_on_r35_combat_callout")):
		_sc.combat_engine.connect("combat_callout", Callable(_sc, "_on_r35_combat_callout"))
	if not _sc.combat_engine.is_connected("chain_attack_state_changed", Callable(_sc, "_on_r35_chain_attack_state_changed")):
		_sc.combat_engine.connect("chain_attack_state_changed", Callable(_sc, "_on_r35_chain_attack_state_changed"))
	if _sc.combat_engine == null:
		return
	if _sc.combat_engine.has_signal("cinema_cutin_triggered") and not _sc.combat_engine.is_connected("cinema_cutin_triggered", Callable(_sc, "_on_r36_cinema_cutin_triggered")):
		_sc.combat_engine.connect("cinema_cutin_triggered", Callable(_sc, "_on_r36_cinema_cutin_triggered"))
	if _sc.combat_engine.has_signal("cinema_state_changed") and not _sc.combat_engine.is_connected("cinema_state_changed", Callable(_sc, "_on_r36_cinema_state_changed")):
		_sc.combat_engine.connect("cinema_state_changed", Callable(_sc, "_on_r36_cinema_state_changed"))

func _prebind_frame0_pipelines() -> void:
	var pb: Node3D = Node3D.new()
	pb.name = "R33Frame0ShaderPrebind"
	pb.position = Vector3(0.0, 19.4, 38.0)
	_sc.add_child(pb)

	var dummy_omni: OmniLight3D = OmniLight3D.new()
	dummy_omni.name = "PrebindDummyOmni"
	dummy_omni.light_energy = 0.001
	dummy_omni.omni_range = 4.5
	dummy_omni.shadow_enabled = false
	pb.add_child(dummy_omni)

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
	var micro_tri: ArrayMesh = st.commit()

	var seen_mmi: Dictionary = {}
	var prebind_mmi_entries: Array[Dictionary] = []
	for src_root: Node in [_sc.lighting_rig, _sc._exterior_root]:
		if src_root == null:
			continue
		var mstack: Array[Node] = [src_root]
		while not mstack.is_empty():
			var mn: Node = mstack.pop_back() as Node
			for ch: Node in mn.get_children():
				mstack.append(ch)
			if mn is MultiMeshInstance3D:
				var mmi_n: MultiMeshInstance3D = mn as MultiMeshInstance3D
				var use_col: bool = mmi_n.multimesh != null and mmi_n.multimesh.use_colors
				var use_cust: bool = mmi_n.multimesh != null and mmi_n.multimesh.use_custom_data
				if mmi_n.material_override != null and not seen_mmi.has(mmi_n.material_override.get_rid().get_id()):
					seen_mmi[mmi_n.material_override.get_rid().get_id()] = true
					prebind_mmi_entries.append({"mat": mmi_n.material_override, "use_col": use_col, "use_cust": use_cust})
				if mmi_n.multimesh != null and mmi_n.multimesh.mesh != null:
					for msi: int in range(mmi_n.multimesh.mesh.get_surface_count()):
						var mm_mat: Material = mmi_n.multimesh.mesh.surface_get_material(msi)
						if mm_mat != null and not seen_mmi.has(mm_mat.get_rid().get_id()):
							seen_mmi[mm_mat.get_rid().get_id()] = true
							prebind_mmi_entries.append({"mat": mm_mat, "use_col": use_col, "use_cust": use_cust})

	for mi_idx: int in range(prebind_mmi_entries.size()):
		var ment: Dictionary = prebind_mmi_entries[mi_idx]
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = bool(ment.get("use_col", false))
		mm.use_custom_data = bool(ment.get("use_cust", false))
		mm.instance_count = 1
		var m_copy: ArrayMesh = micro_tri.duplicate() as ArrayMesh
		m_copy.surface_set_material(0, ment["mat"] as Material)
		mm.mesh = m_copy
		mm.set_instance_transform(0, Transform3D.IDENTITY)
		if mm.use_colors:
			mm.set_instance_color(0, Color.WHITE)
		if mm.use_custom_data:
			mm.set_instance_custom_data(0, Color.WHITE)
		var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
		mmi.name = "PrebindMMI_%d" % mi_idx
		mmi.multimesh = mm
		mmi.custom_aabb = AABB(Vector3(-0.5, -0.5, -0.5), Vector3(1.0, 1.0, 1.0))
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		pb.add_child(mmi)

	var seen_mesh_mats: Dictionary = {}
	var direct_mats: Array[Material] = []
	if _sc.mats != null and _sc.mats.has_method("get_cutcap_dark_mat"):
		var cc_m: Material = _sc.mats.call("get_cutcap_dark_mat") as Material
		if cc_m != null:
			seen_mesh_mats[cc_m.get_rid().get_id()] = true
			direct_mats.append(cc_m)
	_sc._collect_unique_materials(_sc.lighting_rig, seen_mesh_mats, direct_mats, 64)
	_sc._collect_unique_materials(_sc._exterior_root, seen_mesh_mats, direct_mats, 3072)
	_sc._collect_unique_materials(_sc._actors_root, seen_mesh_mats, direct_mats, 256)
	if not direct_mats.is_empty():
		var surf_arr: Array = micro_tri.surface_get_arrays(0)
		var i0: int = 0
		var chunk_idx: int = 0
		while i0 < direct_mats.size():
			var i1: int = mini(direct_mats.size(), i0 + 64)
			var combined: ArrayMesh = ArrayMesh.new()
			for di: int in range(i0, i1):
				combined.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surf_arr)
				combined.surface_set_material(di - i0, direct_mats[di])
			var dmi: MeshInstance3D = MeshInstance3D.new()
			dmi.name = "PrebindCombinedMesh_%d" % chunk_idx
			dmi.mesh = combined
			dmi.custom_aabb = AABB(Vector3(-0.5, -0.5, -0.5), Vector3(1.0, 1.0, 1.0))
			dmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			dmi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
			pb.add_child(dmi)

			var dmi_tr: MeshInstance3D = MeshInstance3D.new()
			dmi_tr.name = "PrebindTransCombinedMesh_%d" % chunk_idx
			dmi_tr.mesh = combined
			dmi_tr.custom_aabb = AABB(Vector3(-0.5, -0.5, -0.5), Vector3(1.0, 1.0, 1.0))
			dmi_tr.transparency = 0.35
			dmi_tr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			dmi_tr.gi_mode = GeometryInstance3D.GI_MODE_STATIC
			pb.add_child(dmi_tr)

			var dmi_dis: MeshInstance3D = MeshInstance3D.new()
			dmi_dis.name = "PrebindDisCombinedMesh_%d" % chunk_idx
			dmi_dis.mesh = combined
			dmi_dis.custom_aabb = AABB(Vector3(-0.5, -0.5, -0.5), Vector3(1.0, 1.0, 1.0))
			dmi_dis.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			dmi_dis.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			pb.add_child(dmi_dis)

			var dmi_dis_tr: MeshInstance3D = MeshInstance3D.new()
			dmi_dis_tr.name = "PrebindTransDisCombinedMesh_%d" % chunk_idx
			dmi_dis_tr.mesh = combined
			dmi_dis_tr.custom_aabb = AABB(Vector3(-0.5, -0.5, -0.5), Vector3(1.0, 1.0, 1.0))
			dmi_dis_tr.transparency = 0.35
			dmi_dis_tr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			dmi_dis_tr.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			pb.add_child(dmi_dis_tr)
			chunk_idx += 1
			i0 = i1
	_prebind_frame0_r35(pb)
	_prebind_frame0_r36(pb)
	_prebind_frame0_r37(pb)
	_prebind_frame0_r38(pb)
	_prebind_frame0_r41(pb)

func _prebind_frame0_r35(pb: Node3D) -> void:
	if pb == null:
		return
	var r35_mats: Array[Material] = []
	if _sc.combat_vfx != null:
		_sc._collect_unique_vfx_pipeline_materials(_sc.combat_vfx, r35_mats)
	if not r35_mats.is_empty():
		var st: SurfaceTool = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(0.0, 1.0))
		st.add_vertex(Vector3(-0.001, 0.0, 0.0))
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(1.0, 1.0))
		st.add_vertex(Vector3(0.001, 0.0, 0.0))
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(0.5, 0.0))
		st.add_vertex(Vector3(0.0, 0.002, 0.0))
		var micro: ArrayMesh = st.commit()
		var surf_arr: Array = micro.surface_get_arrays(0)
		var comb: ArrayMesh = ArrayMesh.new()
		for mi: int in range(r35_mats.size()):
			comb.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surf_arr)
			comb.surface_set_material(mi, r35_mats[mi])
		var vfx_mi: MeshInstance3D = MeshInstance3D.new()
		vfx_mi.name = "PrebindR35CombatVfx"
		vfx_mi.mesh = comb
		vfx_mi.custom_aabb = AABB(Vector3(-0.5, -0.5, -0.5), Vector3(1.0, 1.0, 1.0))
		vfx_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		vfx_mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		pb.add_child(vfx_mi)

	var l3d: Label3D = Label3D.new()
	l3d.name = "PrebindR35Label3D"
	l3d.text = "预"
	l3d.font_size = 24
	l3d.pixel_size = 0.0005
	l3d.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l3d.outline_size = 10
	l3d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if _sc.ui_theme != null:
		var fn: Font = _sc.ui_theme.get("font_ui") as Font
		if fn != null:
			l3d.font = fn
	pb.add_child(l3d)

func _prebind_frame0_r36(pb: Node3D) -> void:
	if pb == null:
		return

	# Explicitly prebind all R36 VFX & sprite shaders + Cut-in/decal textures so cold-cache hits produce 0 spikes > 33ms
	var r36_mats: Array[Material] = []
	var decal_tex: Texture2D = ResourceLoader.load("res://assets/round36_battle_cinema/textures/r36_scorch_crater_decal.png") as Texture2D if ResourceLoader.exists("res://assets/round36_battle_cinema/textures/r36_scorch_crater_decal.png") else null
	for sh_p: String in _sc.R36_SHADER_PATHS:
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

	if _sc.outskirts_builder != null:
		var ru_seen: Dictionary = {}
		for mat_item: Material in r36_mats:
			ru_seen[mat_item.get_rid().get_id()] = true
		for ob_node_name: String in [
			"ObeliskFloatingCrystal", "ObeliskAstrolabeGlow_Outer", "ObeliskAstrolabeGlow_Inner",
			"ObeliskRuneShardGlow_0", "BrazierFlame_0", "BrazierEmberGlow_0"
		]:
			var found_n: Node = _sc.outskirts_builder.find_child(ob_node_name, true, false)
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

	if _sc.combat_vfx != null:
		_sc.combat_vfx.visible = true
		var gpu_ps: Array[GPUParticles3D] = []
		_sc._collect_gpu_particle_emitters(_sc.combat_vfx, gpu_ps)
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
		if _sc.combat_vfx.has_method("prewarm_gpu_particles_frame0"):
			_sc.combat_vfx.call("prewarm_gpu_particles_frame0", pb.global_position + Vector3(0.0, 4.0, 0.0))

func _prebind_frame0_r37(pb: Node3D) -> void:
	if pb == null:
		return
	var r37_mats: Array[Material] = []
	for sp_k: String in _sc.R37_HIGHLAND_SPECIES:
		if _sc.mats.has_method("get_char_sheet_texture"):
			var stex: Texture2D = _sc.mats.call("get_char_sheet_texture", sp_k) as Texture2D
			if stex != null and _sc.mats.has_method("get_battle_sprite_mat"):
				var bmat: ShaderMaterial = _sc.mats.call("get_battle_sprite_mat", stex) as ShaderMaterial
				if bmat != null:
					r37_mats.append(bmat)
	if _sc.mats.has_method("get_highlands_flower_blades_3d_mat"):
		for v_name: String in ["amber", "sky", "meadow"]:
			var fm: ShaderMaterial = _sc.mats.call("get_highlands_flower_blades_3d_mat", v_name) as ShaderMaterial
			if fm != null:
				r37_mats.append(fm)
	if _sc.outskirts_builder != null:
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
			var zn: Node = _sc.outskirts_builder.find_child(zname, true, false)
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

func _prebind_frame0_r38(pb: Node3D) -> void:
	if pb == null:
		return
	var r38_mats: Array[Material] = []
	var prebind_keys: Array[String] = []
	prebind_keys.append_array(_sc.R38_HERO_KEYS)
	prebind_keys.append_array(_sc.R38_SOUTH_MONSTER_KEYS)
	for hk: String in prebind_keys:
		if _sc.mats.has_method("get_char_sheet_texture"):
			var htex: Texture2D = _sc.mats.call("get_char_sheet_texture", hk) as Texture2D
			if htex != null:
				if _sc.mats.has_method("get_battle_sprite_mat"):
					var bm: ShaderMaterial = _sc.mats.call("get_battle_sprite_mat", htex) as ShaderMaterial
					if bm != null:
						r38_mats.append(bm)
				if _sc.mats.has_method("get_occluded_silhouette_mat"):
					var sm: ShaderMaterial = _sc.mats.call("get_occluded_silhouette_mat", htex) as ShaderMaterial
					if sm != null:
						r38_mats.append(sm)
	if r38_mats.is_empty():
		return
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	st.set_uv(Vector2(0.0, 1.0))
	st.add_vertex(Vector3(-0.001, 0.0, 0.0))
	st.set_normal(Vector3.UP)
	st.set_uv(Vector2(1.0, 1.0))
	st.add_vertex(Vector3(0.001, 0.0, 0.0))
	st.set_normal(Vector3.UP)
	st.set_uv(Vector2(0.5, 0.0))
	st.add_vertex(Vector3(0.0, 0.002, 0.0))
	var micro: ArrayMesh = st.commit()
	var surf_arr: Array = micro.surface_get_arrays(0)
	var comb: ArrayMesh = ArrayMesh.new()
	for i: int in range(r38_mats.size()):
		comb.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surf_arr)
		comb.surface_set_material(i, r38_mats[i])
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "PrebindR38Assets"
	mi.mesh = comb
	mi.custom_aabb = AABB(Vector3(-0.5, -0.5, -0.5), Vector3(1.0, 1.0, 1.0))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	pb.add_child(mi)


func _prebind_frame0_r41(pb: Node3D) -> void:
	if pb == null:
		return
	var r41_mats: Array[Material] = []
	if ResourceLoader.exists("res://shaders/round41/r41_hd2d_sprite.gdshader"):
		var sh_sp: Shader = ResourceLoader.load("res://shaders/round41/r41_hd2d_sprite.gdshader") as Shader
		if sh_sp != null:
			var sm_sp: ShaderMaterial = ShaderMaterial.new()
			sm_sp.shader = sh_sp
			var sp_tex: Texture2D = _sc.mats.get_char_sheet_texture("aren") if (_sc.mats != null and _sc.mats.has_method("get_char_sheet_texture")) else null
			if sp_tex != null:
				sm_sp.set_shader_parameter("sprite_tex", sp_tex)
			sm_sp.set_shader_parameter("hframes", 8)
			sm_sp.set_shader_parameter("vframes", 4)
			sm_sp.set_shader_parameter("outline_unify_mode", 2)
			r41_mats.append(sm_sp)
	if ResourceLoader.exists("res://shaders/round41/r41_sunbeam_shaft.gdshader"):
		var sh_ray: Shader = ResourceLoader.load("res://shaders/round41/r41_sunbeam_shaft.gdshader") as Shader
		if sh_ray != null:
			var sm_ray: ShaderMaterial = ShaderMaterial.new()
			sm_ray.shader = sh_ray
			sm_ray.set_shader_parameter("ray_color", Color(1.0, 0.88, 0.64))
			sm_ray.set_shader_parameter("intensity", 0.14)
			sm_ray.set_shader_parameter("near_fade_start", 0.5)
			sm_ray.set_shader_parameter("near_fade_end", 1.0)
			r41_mats.append(sm_ray)
	if ResourceLoader.exists("res://shaders/round41/r41_wilderness_terrain_blend.gdshader"):
		var sh_ter: Shader = ResourceLoader.load("res://shaders/round41/r41_wilderness_terrain_blend.gdshader") as Shader
		if sh_ter != null:
			var sm_ter: ShaderMaterial = ShaderMaterial.new()
			sm_ter.shader = sh_ter
			var base_p: String = "res://assets/round36_battle_cinema/textures/r36_outskirts_"
			for slot: Array in [["grass", "meadow_grass"], ["dirt", "dirt_edge"], ["gravel", "cobble_road"], ["rock", "cliff_rock"]]:
				var u: String = str(slot[0])
				var f: String = str(slot[1])
				var a_p: String = base_p + f + ".png"
				var n_p: String = base_p + f + "_normal.png"
				var r_p: String = base_p + f + "_rough.png"
				if ResourceLoader.exists(a_p):
					sm_ter.set_shader_parameter("%s_albedo" % u, ResourceLoader.load(a_p) as Texture2D)
				if ResourceLoader.exists(n_p):
					sm_ter.set_shader_parameter("%s_normal" % u, ResourceLoader.load(n_p) as Texture2D)
				if ResourceLoader.exists(r_p):
					sm_ter.set_shader_parameter("%s_rough" % u, ResourceLoader.load(r_p) as Texture2D)
			sm_ter.set_shader_parameter("world_uv_scale", 0.20)
			sm_ter.set_shader_parameter("normal_strength", 0.70)
			sm_ter.set_shader_parameter("specular_strength", 0.07)
			sm_ter.set_shader_parameter("road_blend_enabled", 1.0)
			r41_mats.append(sm_ter)
	if _sc.mats != null and _sc.mats.has_method("get_emerald_water_mat"):
		var wm_pre: ShaderMaterial = _sc.mats.call("get_emerald_water_mat", false, Vector2(0.0, 1.0), 32.0, 0.03, 0.94) as ShaderMaterial
		if wm_pre != null:
			r41_mats.append(wm_pre)
	if _sc.lighting_rig != null:
		var bb: Variant = _sc.lighting_rig.get("_backdrop_builder")
		if bb != null and bb is RefCounted:
			var bbo: RefCounted = bb as RefCounted
			if bbo.has_method("_make_alpine_mountain_mat"):
				var mm_pre: Material = bbo.call("_make_alpine_mountain_mat", _sc.mats, 240.0, 640.0, 0.44, 34.0, 58.0) as Material
				if mm_pre != null:
					r41_mats.append(mm_pre)
			if bbo.has_method("_make_mediterranean_hill_mat"):
				var hm_pre: Material = bbo.call("_make_mediterranean_hill_mat", false, 0.16) as Material
				if hm_pre != null:
					r41_mats.append(hm_pre)

	if not r41_mats.is_empty():
		var st: SurfaceTool = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var q_verts: Array[Vector3] = [
			Vector3(-0.20, 0.0, -0.20),
			Vector3( 0.20, 0.0, -0.20),
			Vector3( 0.20, 0.0,  0.20),
			Vector3(-0.20, 0.0,  0.20),
		]
		var q_uvs: Array[Vector2] = [Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0)]
		for vi: int in [0, 1, 2, 0, 2, 3]:
			st.set_normal(Vector3.UP)
			st.set_tangent(Plane(1.0, 0.0, 0.0, 1.0))
			st.set_color(Color.WHITE)
			st.set_uv(q_uvs[vi])
			st.add_vertex(q_verts[vi])
		var micro: ArrayMesh = st.commit()
		var surf_arr: Array = micro.surface_get_arrays(0)
		var comb: ArrayMesh = ArrayMesh.new()
		for i: int in range(r41_mats.size()):
			comb.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surf_arr)
			comb.surface_set_material(i, r41_mats[i])
		var r41_mi: MeshInstance3D = MeshInstance3D.new()
		r41_mi.name = "PrebindR41Shaders"
		r41_mi.mesh = comb
		r41_mi.rotation_degrees = Vector3(55.0, 0.0, 0.0)
		r41_mi.custom_aabb = AABB(Vector3(-0.5, -0.5, -0.5), Vector3(1.0, 1.0, 1.0))
		r41_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		r41_mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		pb.add_child(r41_mi)

	var recv_mesh: PlaneMesh = PlaneMesh.new()
	recv_mesh.size = Vector2(0.55, 0.55)
	var recv_mat: StandardMaterial3D = StandardMaterial3D.new()
	recv_mat.albedo_color = Color(0.5, 0.5, 0.5, 1.0)
	var recv_mi: MeshInstance3D = MeshInstance3D.new()
	recv_mi.name = "PrebindR41DecalReceiver"
	recv_mi.mesh = recv_mesh
	recv_mi.rotation_degrees = Vector3(55.0, 0.0, 0.0)
	recv_mi.material_override = recv_mat
	recv_mi.layers = 1
	recv_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	recv_mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	pb.add_child(recv_mi)

	var pre_decal: Decal = Decal.new()
	pre_decal.name = "PrebindR41Decal"
	var ao_p: String = "res://assets/round41/textures/contact_shadow_ao.png"
	if ResourceLoader.exists(ao_p):
		pre_decal.texture_albedo = ResourceLoader.load(ao_p) as Texture2D
	elif _sc.mats != null and _sc.mats.has_method("get_world_texture"):
		pre_decal.texture_albedo = _sc.mats.call("get_world_texture", "cobble_street") as Texture2D
	pre_decal.modulate = Color(1.0, 1.0, 1.0, 0.88)
	pre_decal.albedo_mix = 0.85
	pre_decal.size = Vector3(0.55, 0.55, 0.55)
	pre_decal.cull_mask = 1
	pre_decal.position = Vector3(0.0, 0.08, 0.0)
	pb.add_child(pre_decal)

func _run_boot_frame0_prewarm() -> void:
	if _sc.ui_hud != null and _sc.ui_hud.has_method("prewarm_r38_combat_glyphs"):
		_sc.ui_hud.call("prewarm_r38_combat_glyphs")
	if _sc.combat_audio != null and _sc.combat_audio.has_method("prewarm_audio_streams"):
		_sc.combat_audio.call("prewarm_audio_streams")
	# Normal boot Frame 0-2 prewarm across ALL modes (including real play) so first combat
	# triggers zero shader, GPU-particle, dynamic-light, ghost, or Cut-in stutter.
	_sc._set_playable_active(true, false)
	var pb: Node3D = _sc.get_node_or_null("R33Frame0ShaderPrebind") as Node3D
	var warm_pos: Vector3 = Vector3(2.8, 18.0, 41.0)
	if _sc.player_ctrl != null and _sc.player_ctrl.player_cam != null:
		warm_pos = _sc.player_ctrl.player_cam.global_position - _sc.player_ctrl.player_cam.global_transform.basis.z * 3.5
	if pb != null and is_instance_valid(pb):
		pb.global_position = warm_pos
	if _sc.combat_vfx != null:
		_sc.combat_vfx.visible = true
		if _sc.combat_vfx.has_method("prewarm_gpu_particles_frame0"):
			_sc.combat_vfx.call("prewarm_gpu_particles_frame0", warm_pos + Vector3(0.0, 4.0, 0.0))
		_sc.combat_vfx.call("spawn_slash_arc", warm_pos - Vector3(0.35, 0.0, 0.0), warm_pos + Vector3(0.35, 0.0, 0.0), Color(0.4, 0.95, 1.0), 120.0, 0.35, true)
		_sc.combat_vfx.call("spawn_aoe_nova", warm_pos, 0.35, Color(1.0, 0.55, 0.2), "flame")
		_sc.combat_vfx.call("spawn_aoe_nova", warm_pos, 0.35, Color(0.95, 0.78, 0.32), "earth")
		_sc.combat_vfx.call("spawn_hit_burst", warm_pos, Color(0.55, 0.95, 1.0), 1.0)
		_sc.combat_vfx.call("spawn_guard_shield", warm_pos, Vector3(0.0, 0.0, 1.0), true)
		_sc.combat_vfx.call("spawn_heal_pulse", warm_pos)
		_sc.combat_vfx.call("spawn_pierce_lance", warm_pos, warm_pos + Vector3(0.5, 0.0, 0.0), Color(0.42, 0.96, 0.84), 0.9)
		_sc.combat_vfx.call("spawn_ground_scorch", warm_pos, 0.9, Color(0.4, 0.25, 0.15), 1.5)
		_sc.combat_vfx.call("spawn_cinema_burst", warm_pos, Color(0.5, 0.95, 0.8), 1.0)
		_sc.combat_vfx.call("update_enemy_telegraph", warm_pos, 0.9, 0.5, true)
		_sc.combat_vfx.call("update_aggro_tether", warm_pos, warm_pos + Vector3(0.3, 0.0, 0.2), true)
		_sc.combat_vfx.step(0.04)
	if _sc.lighting_rig != null and _sc.lighting_rig.has_method("set_combat_atmosphere"):
		_sc.lighting_rig.call("set_combat_atmosphere", 1.0, 1.0, Vector2(0.5, 0.52), 0.65, 1.0)
	if _sc.player_ctrl != null and _sc.player_ctrl.get("aren_actor") != null:
		var aa_warm: Object = _sc.player_ctrl.get("aren_actor") as Object
		if aa_warm.has_method("play_combat_action"):
			aa_warm.call("play_combat_action", "heavy_slash", Vector3(0.0, 0.0, -1.0), 0.12)
		if aa_warm.has_method("set_charge_aura"):
			aa_warm.call("set_charge_aura", true, Color(0.32, 0.95, 1.0), 1.0)
	var cl_node: Control = _sc.ui_hud.get("_cutin_layer") as Control if _sc.ui_hud != null else null
	var co_node: Control = _sc.ui_hud.get("_r35_callout_layer") as Control if _sc.ui_hud != null else null
	var ch_ov: Control = _sc.ui_hud.get("_cmb_chain_overlay") as Control if _sc.ui_hud != null else null
	if _sc.ui_hud != null:
		if cl_node != null:
			cl_node.modulate.a = 0.002
		if co_node != null:
			co_node.modulate.a = 0.002
		if _sc.ui_hud.has_method("push_combat_callout") and _sc.player_ctrl != null:
			_sc.ui_hud.call("push_combat_callout", {"text": "0123456789!+", "kind": "chain", "world_pos": warm_pos}, _sc.player_ctrl.player_cam)
			_sc.ui_hud.call("push_combat_callout", {"text": "0123456789", "kind": "damage", "world_pos": warm_pos + Vector3(0.4, 0.0, 0.0)}, _sc.player_ctrl.player_cam)
			_sc.ui_hud.call("push_combat_callout", {"text": "烈风斩破衡突刺炽旋刃震岳战吼铁盾倾击裂地重锤守护壁垒星辉群愈圣光枪澄愿庇佑疾穿羽箭", "kind": "skill", "world_pos": warm_pos + Vector3(-0.4, 0.2, 0.0)}, _sc.player_ctrl.player_cam)
			_sc.ui_hud.call("push_combat_callout", {"text": "⚠古碑狂岚断罪斩嘲讽护盾破衡完美弹反闪避反击侧击暴击", "kind": "combo", "world_pos": warm_pos + Vector3(0.2, -0.2, 0.0)}, _sc.player_ctrl.player_cam)
			_sc.ui_hud.call("push_combat_callout", {"text": "晨风合奏终曲!0123456789", "kind": "resonance", "world_pos": warm_pos + Vector3(0.0, 0.3, 0.0)}, _sc.player_ctrl.player_cam)
		if DisplayServer.get_name() != "headless" and _sc.ui_hud.has_method("show_cinema_cutin"):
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
				_sc.ui_hud.call("show_cinema_cutin", str(wc[0]), str(wc[1]), int(wc[2]), float(wc[3]), str(wc[4]))
				if ch_ov != null and _sc.ui_hud.has_method("_update_chain_attack_overlay"):
					_sc.ui_hud.call("_update_chain_attack_overlay", {
						"step_idx": mini(wc_idx, 2),
						"total_steps": 3,
						"current_hero_id": str(wc[0]),
						"total_damage": 1234 + wc_idx * 567,
					})
				await _sc._wait_frames(1, 0)
		else:
			if _sc.ui_hud.has_method("show_cinema_cutin"):
				_sc.ui_hud.call("show_cinema_cutin", "aren", "晨风连携", 1, 1.5, "#64F5C8")
			await _sc._wait_frames(2, 1)
	else:
		await _sc._wait_frames(3 if DisplayServer.get_name() != "headless" else 2, 1)

	if _sc.ui_hud != null:
		if ch_ov != null:
			ch_ov.visible = false
			ch_ov.modulate.a = 1.0
		_sc.ui_hud.set("_prev_chain_key", "")
		if cl_node != null:
			cl_node.modulate.a = 1.0
		if co_node != null:
			co_node.modulate.a = 1.0
		if _sc.ui_hud.has_method("hide_cinema_cutin"):
			_sc.ui_hud.call("hide_cinema_cutin")
		if _sc.ui_hud.has_method("clear_combat_callouts"):
			_sc.ui_hud.call("clear_combat_callouts")
	if _sc.combat_vfx != null:
		_sc.combat_vfx.clear_all()
	if _sc.lighting_rig != null and _sc.lighting_rig.has_method("set_combat_atmosphere"):
		_sc.lighting_rig.call("set_combat_atmosphere", 0.0, 0.0, Vector2(0.5, 0.52), 0.0, 2.0)
	if _sc.player_ctrl != null and _sc.player_ctrl.get("aren_actor") != null:
		var aa_warm2: Object = _sc.player_ctrl.get("aren_actor") as Object
		if aa_warm2.has_method("set_charge_aura"):
			aa_warm2.call("set_charge_aura", false)
		aa_warm2.call("_process", 0.25)
	if _sc.ui_hud != null and _sc.ui_hud.has_method("set_chest_progress"):
		_sc.ui_hud.call("set_chest_progress", _sc._count_opened_chests(), _sc._chests.size())
	# Dispose temporary prebind showcase rig immediately so 0 prebind draw calls leak into play mode
	var pb_done: Node3D = _sc.get_node_or_null("R33Frame0ShaderPrebind") as Node3D
	if pb_done != null and is_instance_valid(pb_done):
		pb_done.visible = false
		if pb_done.get_parent() != null:
			pb_done.get_parent().remove_child(pb_done)
		pb_done.queue_free()

func _index_and_prepare_attached_skybridges() -> void:
	_sc._attached_skybridge_nodes.clear()
	var search_root: Node = _sc._exterior_root if (_sc._exterior_root != null and is_instance_valid(_sc._exterior_root)) else _sc.terrain_builder
	if search_root == null or not is_instance_valid(search_root):
		return
	var spec_map: Dictionary = {
		"mia_bakery": ["Bridge_BakeryPlazaSky", "BakeryBridge_Landing_Deck", "BakeryBridge_LandRail_-1", "BakeryBridge_LandRail_1"],
		"alchemy_atelier": ["Bridge_AlchemyGuildSky", "AlchemyBridge_Landing_Deck", "AlchemyBridge_LandRail_-1", "AlchemyBridge_LandRail_1"],
		"grand_tavern": ["Bridge_TavernManorCliff"],
	}
	for bid: String in spec_map.keys():
		var arr: Array[Node3D] = []
		for nname: String in (spec_map[bid] as Array):
			var found: Node = search_root.find_child(nname, true, false)
			if found is Node3D and is_instance_valid(found):
				arr.append(found as Node3D)
				if _sc.mats != null and _sc.mats.has_method("mark_no_batch"):
					_sc.mats.call("mark_no_batch", found)
		_sc._attached_skybridge_nodes[bid] = arr

func _cache_step_animation_arg_counts() -> void:
	_sc._step_args_cache.clear()
	for bld_n: Node in [_sc.terrain_builder, _sc.harbor_market_builder, _sc.outskirts_builder, _sc.mid_builder, _sc.upper_builder]:
		if bld_n == null:
			continue
		var arg_cnt: int = 1
		for md: Dictionary in bld_n.get_method_list():
			if str(md.get("name", "")) == "step_animations":
				arg_cnt = (md.get("args", []) as Array).size()
				break
		_sc._step_args_cache[bld_n.get_instance_id()] = arg_cnt

func _remap_r39_caravan_shop_service() -> void:
	if _sc.outskirts_builder == null:
		return
	var shops_v: Variant = _sc.outskirts_builder.get("_shop_anchors")
	if shops_v is Array:
		for sv: Variant in (shops_v as Array):
			if sv is Dictionary:
				var sd: Dictionary = sv as Dictionary
				if str(sd.get("id", "")) == "outskirts_caravan_shop":
					sd["service"] = "caravan_trader"
					sd["label"] = "[E] 北郊商队行脚商 · 买卖野外装备、药水与晶石"
					sd["prompt"] = sd["label"]
	var npcs_v: Variant = _sc.outskirts_builder.get("_npc_anchors")
	if npcs_v is Array:
		for nv: Variant in (npcs_v as Array):
			if nv is Dictionary:
				var nd: Dictionary = nv as Dictionary
				if str(nd.get("id", "")) == "outskirts_caravan_master":
					nd["service"] = "caravan_trader"
					nd["shop_id"] = "caravan_trader"

func _register_r39_extra_npcs_and_anchors(builder: Node) -> void:
	if builder == null or _sc.interaction_mgr == null:
		return
	if builder.has_method("get_npc_anchors"):
		var extra_npcs: Array[Dictionary] = []
		for nv: Variant in (builder.call("get_npc_anchors") as Array):
			if nv is Dictionary:
				extra_npcs.append(nv as Dictionary)
		if not extra_npcs.is_empty() and _sc.interaction_mgr.has_method("_spawn_all_npcs"):
			_sc.interaction_mgr.call("_spawn_all_npcs", extra_npcs)
	if builder.has_method("get_shop_anchors"):
		var shop_arr_v: Variant = _sc.interaction_mgr.get("shop_anchors")
		if shop_arr_v is Array:
			for sv: Variant in (builder.call("get_shop_anchors") as Array):
				if sv is Dictionary and _sc.interaction_mgr.has_method("_normalize_anchor"):
					(shop_arr_v as Array).append(_sc.interaction_mgr.call("_normalize_anchor", sv as Dictionary, "tavern"))
	if builder.has_method("get_interact_anchors"):
		for iv: Variant in (builder.call("get_interact_anchors") as Array):
			if iv is Dictionary and _sc.interaction_mgr.has_method("_normalize_anchor"):
				_sc.interaction_mgr.extra_anchors.append(_sc.interaction_mgr.call("_normalize_anchor", iv as Dictionary, "tavern"))

func _register_npc_actors_for_r39_tilt() -> void:
	if _sc.player_ctrl == null or _sc.interaction_mgr == null or not _sc.player_ctrl.has_method("register_external_tilt_actor"):
		return
	var sn_v: Variant = _sc.interaction_mgr.get("spawned_npcs")
	if sn_v is Array:
		for nv: Variant in (sn_v as Array):
			if nv is Dictionary:
				var act_v: Variant = (nv as Dictionary).get("actor", null)
				if act_v is Node and is_instance_valid(act_v):
					_sc.player_ctrl.call("register_external_tilt_actor", act_v as Node)

func _connect_rpg_state_signals() -> void:
	if _sc.rpg_state == null:
		return
	if _sc.rpg_state.has_signal("toast_requested") and not _sc.rpg_state.is_connected("toast_requested", Callable(_sc, "_on_r35_toast_requested")):
		_sc.rpg_state.connect("toast_requested", Callable(_sc, "_on_r35_toast_requested"))
	if _sc.rpg_state.has_signal("state_changed") and not _sc.rpg_state.is_connected("state_changed", Callable(_sc, "_on_r35_state_changed")):
		_sc.rpg_state.connect("state_changed", Callable(_sc, "_on_r35_state_changed"))
	if _sc.rpg_state.has_signal("hero_leveled_up") and not _sc.rpg_state.is_connected("hero_leveled_up", Callable(_sc, "_on_r35_hero_leveled_up")):
		_sc.rpg_state.connect("hero_leveled_up", Callable(_sc, "_on_r35_hero_leveled_up"))

func _connect_hud_r35_signals() -> void:
	if _sc.ui_hud == null:
		return
	var sig_pairs: Array[Array] = [
		["open_growth_menu_requested", "_on_open_growth_menu_requested"],
		["quick_item_triggered", "_on_hud_quick_item_triggered"],
		["combat_art_clicked", "_on_hud_combat_art_clicked"],
		["combat_dodge_clicked", "_on_hud_combat_dodge_clicked"],
		["combat_guard_clicked", "_on_hud_combat_guard_clicked"],
		["combat_concert_clicked", "_on_hud_combat_concert_clicked"],
		["combat_assist_clicked", "_on_hud_combat_assist_clicked"],
		["combat_chain_art_selected", "_on_hud_combat_chain_art_selected"],
		["combat_leader_switch_clicked", "_on_hud_combat_leader_switch_clicked"],
		["victory_dismissed", "_on_hud_victory_dismissed"],
	]
	for sp: Array in sig_pairs:
		var sname: String = str(sp[0])
		var mname: String = str(sp[1])
		if _sc.ui_hud.has_signal(sname) and not _sc.ui_hud.is_connected(sname, Callable(_sc, mname)):
			_sc.ui_hud.connect(sname, Callable(_sc, mname))

func _connect_growth_menu_signals() -> void:
	if _sc.growth_menu_ui == null:
		return
	if _sc.growth_menu_ui.has_signal("menu_closed") and not _sc.growth_menu_ui.is_connected("menu_closed", Callable(_sc, "_on_r35_modal_closed")):
		_sc.growth_menu_ui.connect("menu_closed", Callable(_sc, "_on_r35_modal_closed"))
	if _sc.growth_menu_ui.has_signal("squad_changed") and not _sc.growth_menu_ui.is_connected("squad_changed", Callable(_sc, "_on_r35_squad_changed")):
		_sc.growth_menu_ui.connect("squad_changed", Callable(_sc, "_on_r35_squad_changed"))
	if _sc.growth_menu_ui.has_signal("save_loaded") and not _sc.growth_menu_ui.is_connected("save_loaded", Callable(_sc, "_on_r35_save_loaded")):
		_sc.growth_menu_ui.connect("save_loaded", Callable(_sc, "_on_r35_save_loaded"))

func _connect_town_services_signals() -> void:
	if _sc.town_services_ui == null:
		return
	if _sc.town_services_ui.has_signal("service_closed") and not _sc.town_services_ui.is_connected("service_closed", Callable(_sc, "_on_r35_modal_closed")):
		_sc.town_services_ui.connect("service_closed", Callable(_sc, "_on_r35_modal_closed"))
	if _sc.town_services_ui.has_signal("service_action_completed") and not _sc.town_services_ui.is_connected("service_action_completed", Callable(_sc, "_on_r35_service_action_completed")):
		_sc.town_services_ui.connect("service_action_completed", Callable(_sc, "_on_r35_service_action_completed"))

func _bind_r35_hud() -> void:
	if _sc.ui_hud == null:
		return
	if _sc.ui_hud.has_method("bind_r35_systems"):
		_sc.ui_hud.call("bind_r35_systems", _sc.rpg_state, _sc.combat_engine, _sc.ui_theme)
	if _sc.ui_hud.has_method("set_chest_progress"):
		_sc.ui_hud.call("set_chest_progress", _sc._count_opened_chests(), _sc._chests.size())
	if _sc.ui_hud.has_method("set_chest_markers"):
		_sc.ui_hud.call("set_chest_markers", _sc._chests)
	if _sc.ui_hud.has_method("set_monster_markers") and _sc.monster_mgr != null and _sc.monster_mgr.has_method("get_monster_markers"):
		_sc.ui_hud.call("set_monster_markers", _sc.monster_mgr.call("get_monster_markers"))
	if _sc.ui_hud.has_method("set_auto_3d_interior_badge") and _sc.player_ctrl != null and _sc.player_ctrl.has_method("is_auto_3d_interior"):
		_sc.ui_hud.call("set_auto_3d_interior_badge", bool(_sc.player_ctrl.call("is_auto_3d_interior")))
	_connect_hud_r35_signals()

func _connect_r38_hud_signals() -> void:
	if _sc.ui_hud == null:
		return
	if _sc.ui_hud.has_signal("combat_retreat_clicked") and not _sc.ui_hud.is_connected("combat_retreat_clicked", Callable(_sc, "_on_r38_retreat_requested")):
		_sc.ui_hud.connect("combat_retreat_clicked", Callable(_sc, "_on_r38_retreat_requested"))
	if _sc.ui_hud.has_signal("audio_mute_toggled") and not _sc.ui_hud.is_connected("audio_mute_toggled", Callable(_sc, "_on_r38_audio_mute_toggled")):
		_sc.ui_hud.connect("audio_mute_toggled", Callable(_sc, "_on_r38_audio_mute_toggled"))
	if _sc.combat_audio != null and _sc.ui_hud.has_method("set_audio_muted"):
		_sc.ui_hud.call("set_audio_muted", bool(_sc.combat_audio.call("is_muted")))

func _connect_r39_signals() -> void:
	if _sc.ui_hud != null and _sc.ui_hud.has_signal("open_quest_log_requested"):
		if not _sc.ui_hud.is_connected("open_quest_log_requested", Callable(_sc, "_on_r39_open_quest_log_requested")):
			_sc.ui_hud.connect("open_quest_log_requested", Callable(_sc, "_on_r39_open_quest_log_requested"))
	if _sc.gather_mgr != null and _sc.gather_mgr.has_signal("node_gathered"):
		if not _sc.gather_mgr.is_connected("node_gathered", Callable(_sc, "_on_r39_node_gathered")):
			_sc.gather_mgr.connect("node_gathered", Callable(_sc, "_on_r39_node_gathered"))
	if _sc.rpg_state != null:
		if _sc.rpg_state.has_signal("quest_updated") and not _sc.rpg_state.is_connected("quest_updated", Callable(_sc, "_on_r39_quest_updated")):
			_sc.rpg_state.connect("quest_updated", Callable(_sc, "_on_r39_quest_updated"))
		if _sc.rpg_state.has_signal("tracked_quest_changed") and not _sc.rpg_state.is_connected("tracked_quest_changed", Callable(_sc, "_on_r39_tracked_quest_changed")):
			_sc.rpg_state.connect("tracked_quest_changed", Callable(_sc, "_on_r39_tracked_quest_changed"))
	if _sc.town_services_ui != null and _sc.town_services_ui.has_signal("service_action_completed"):
		if not _sc.town_services_ui.is_connected("service_action_completed", Callable(_sc, "_on_r39_service_action_completed")):
			_sc.town_services_ui.connect("service_action_completed", Callable(_sc, "_on_r39_service_action_completed"))

func _connect_r40_signals() -> void:
	if _sc.growth_menu_ui != null and _sc.growth_menu_ui.has_signal("fast_travel_requested"):
		if not _sc.growth_menu_ui.is_connected("fast_travel_requested", Callable(_sc, "_on_r40_fast_travel_requested")):
			_sc.growth_menu_ui.connect("fast_travel_requested", Callable(_sc, "_on_r40_fast_travel_requested"))
	if _sc.ui_hud != null and _sc.ui_hud.has_signal("fast_travel_menu_requested"):
		if not _sc.ui_hud.is_connected("fast_travel_menu_requested", Callable(_sc, "_on_r40_fast_travel_menu_requested")):
			_sc.ui_hud.connect("fast_travel_menu_requested", Callable(_sc, "_on_r40_fast_travel_menu_requested"))
	if _sc.rpg_state != null and _sc.rpg_state.has_signal("wind_seal_awakened"):
		if not _sc.rpg_state.is_connected("wind_seal_awakened", Callable(_sc, "_on_r40_wind_seal_awakened")):
			_sc.rpg_state.connect("wind_seal_awakened", Callable(_sc, "_on_r40_wind_seal_awakened"))


func _connect_r43_story_signals() -> void:
	# Ch1StoryController connects dialogue_advance_requested natively in setup(); only bind fallback if absent.
	if _sc.ch1_story_controller != null:
		return
	if _sc.ui_hud != null and _sc.ui_hud.has_signal("dialogue_advance_requested"):
		if not _sc.ui_hud.is_connected("dialogue_advance_requested", Callable(_sc, "_on_r43_dialogue_advance_requested")):
			_sc.ui_hud.connect("dialogue_advance_requested", Callable(_sc, "_on_r43_dialogue_advance_requested"))


func _apply_r42_actor_and_boss_polish() -> void:
	if _sc._actors_root == null or not is_instance_valid(_sc._actors_root):
		return
	var r41_sh: Shader = null
	if ResourceLoader.exists("res://shaders/round41/r41_hd2d_sprite.gdshader"):
		r41_sh = ResourceLoader.load("res://shaders/round41/r41_hd2d_sprite.gdshader") as Shader

	# Crisp dark-walnut + bronze-framed pill backing for Boss/Elite [CrownBadge]
	var bw: int = 96
	var bh: int = 28
	var bimg: Image = Image.create(bw, bh, false, Image.FORMAT_RGBA8)
	for py: int in range(bh):
		for px: int in range(bw):
			var edge_x: int = mini(px, bw - 1 - px)
			var edge_y: int = mini(py, bh - 1 - py)
			if (edge_x == 0 and edge_y == 0):
				bimg.set_pixel(px, py, Color(0.0, 0.0, 0.0, 0.0))
			elif edge_x <= 1 or edge_y <= 1:
				bimg.set_pixel(px, py, Color(0.76, 0.60, 0.34, 0.94))
			else:
				var grad: float = float(py) / float(bh - 1)
				var base_c := Color(0.11, 0.08, 0.06, 0.86).lerp(Color(0.06, 0.04, 0.03, 0.88), grad)
				bimg.set_pixel(px, py, base_c)
	var badge_tex: ImageTexture = ImageTexture.create_from_image(bimg)
	var badge_mat: StandardMaterial3D = StandardMaterial3D.new()
	badge_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	badge_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	badge_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	badge_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	badge_mat.albedo_texture = badge_tex
	badge_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	badge_mat.render_priority = 2
	badge_mat.no_depth_test = false

	var stack: Array[Node] = [_sc._actors_root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back() as Node
		for ch: Node in cur.get_children():
			stack.append(ch)
		if cur is BattleSpriteActor:
			var actor: BattleSpriteActor = cur as BattleSpriteActor
			if r41_sh != null:
				var sm_v: Variant = actor.get("_mat")
				if sm_v is ShaderMaterial and (sm_v as ShaderMaterial).shader != r41_sh:
					(sm_v as ShaderMaterial).shader = r41_sh
			actor.set_outline_unify_mode(2)
		elif cur is Label3D and cur.name == "CrownBadge":
			var cb: Label3D = cur as Label3D
			if "[第一章首领]" in cb.text:
				cb.text = cb.text.replace("[第一章首领]", "[失控汲风魔像·零号试作]")
			cb.modulate = Color("#FFF2C2")
			cb.outline_modulate = Color(0.07, 0.04, 0.02, 0.98)
			cb.outline_size = 11
			cb.render_priority = 4
			cb.outline_render_priority = 3
			if cb.get_node_or_null("CrownBadgeBacking") == null:
				var qm := QuadMesh.new()
				var est_w: float = clampf(float(cb.text.length()) * 0.168 + 0.42, 1.45, 3.65)
				qm.size = Vector2(est_w, 0.40)
				var bg := MeshInstance3D.new()
				bg.name = "CrownBadgeBacking"
				bg.mesh = qm
				bg.material_override = badge_mat
				bg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				bg.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
				cb.add_child(bg)
		elif cur is Label3D and cur.name == "StatusBadge":
			var sb: Label3D = cur as Label3D
			if sb.position.y > 3.6:
				sb.position.y = clampf(sb.position.y - 0.24, 3.8, 4.72)


func _polish_combat_target_diamond(vfx_node: Node3D) -> void:
	if vfx_node == null:
		return
	var arrow: MeshInstance3D = vfx_node.get_node_or_null("TargetOverheadArrow") as MeshInstance3D
	if arrow == null:
		return
	# Shrink oversized plain beige diamond into a sleek compact beveled golden compass diamond
	var hw: float = 0.11
	var h_m: float = 0.28
	var mid_y: float = h_m * 0.54
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for rot_y: float in [0.0, PI * 0.5]:
		var right := Vector3(cos(rot_y), 0.0, sin(rot_y))
		var p_bot := Vector3(0.0, 0.0, 0.0)
		var p_l := -right * hw + Vector3(0.0, mid_y, 0.0)
		var p_top := Vector3(0.0, h_m, 0.0)
		var p_r := right * hw + Vector3(0.0, mid_y, 0.0)
		var nrm := Vector3(-sin(rot_y), 0.0, cos(rot_y)).normalized()
		st.set_normal(nrm); st.set_uv(Vector2(0.5, 0.0)); st.add_vertex(p_bot)
		st.set_normal(nrm); st.set_uv(Vector2(0.0, 0.54)); st.add_vertex(p_l)
		st.set_normal(nrm); st.set_uv(Vector2(0.5, 1.0)); st.add_vertex(p_top)
		st.set_normal(nrm); st.set_uv(Vector2(0.5, 0.0)); st.add_vertex(p_bot)
		st.set_normal(nrm); st.set_uv(Vector2(0.5, 1.0)); st.add_vertex(p_top)
		st.set_normal(nrm); st.set_uv(Vector2(1.0, 0.54)); st.add_vertex(p_r)
	var clean_mesh: ArrayMesh = st.commit()
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;
void fragment() {
	vec2 q = abs(UV - vec2(0.5, 0.52)) * vec2(2.0, 2.08);
	float d = q.x + q.y;
	float edge = smoothstep(0.68, 0.94, d);
	float inner = 1.0 - smoothstep(0.28, 0.52, d);
	vec3 bronze_rim = vec3(0.42, 0.24, 0.07);
	vec3 gold_body = vec3(0.95, 0.74, 0.24);
	vec3 jewel_core = vec3(1.0, 0.93, 0.58);
	vec3 col = mix(gold_body, jewel_core, inner);
	col = mix(col, bronze_rim, edge);
	ALBEDO = col;
	ALPHA = 0.94 * (1.0 - smoothstep(0.95, 1.02, d));
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	sm.render_priority = 7
	arrow.mesh = clean_mesh
	arrow.material_override = sm
