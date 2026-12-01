extends R38WindbellCityScene
class_name R39WindbellCityScene

## Round 39 — 2.5D Relief Anti-Cardboard Sprites, Local Safe Shore Rescue,
## Three-Side Mainland + East/West/North World Highways, 44 Gathering Nodes,
## Bidirectional Shops & Full Persistent NPC Quest System.
##
## Supported CLI user args (`-- <args>`):
##   --r39-mode=play                  Interactive full world + R39 systems (default)
##   --r39-mode=capture_r39_showcase  Capture 12 x 1920x1080 real-GPU R39 panels
##   --r39-mode=verify_gate           Run strict R39 1080p RTX 3060 GPU hard gates

const R39_MATS_SCRIPT_PATH: String = "res://scripts/round39_world_roads/r39_materials.gd"
const R39_RIG_SCRIPT_PATH: String = "res://scripts/round39_world_roads/r39_lighting_rig.gd"
const R39_TERRAIN_SCRIPT_PATH: String = "res://scripts/round39_world_roads/r39_tiered_terrain_builder.gd"
const R39_ROADS_SCRIPT_PATH: String = "res://scripts/round39_world_roads/r39_world_roads_builder.gd"
const R39_GATHER_SCRIPT_PATH: String = "res://scripts/round39_world_roads/r39_gather_manager.gd"
const R39_RPG_STATE_SCRIPT_PATH: String = "res://scripts/round39_world_roads/r39_rpg_state.gd"
const R39_PLAYER_SCRIPT_PATH: String = "res://scripts/round39_world_roads/r39_player_controller.gd"
const R39_HUD_SCRIPT_PATH: String = "res://scripts/round39_world_roads/r39_ui_hud.gd"
const R39_GROWTH_SCRIPT_PATH: String = "res://scripts/round39_world_roads/r39_growth_menu_ui.gd"
const R39_SERVICES_SCRIPT_PATH: String = "res://scripts/round39_world_roads/r39_town_services_ui.gd"
const R39_QUEST_MARKERS_SCRIPT_PATH: String = "res://scripts/round39_world_roads/r39_quest_npc_markers.gd"

var world_roads_builder: Node = null
var gather_mgr: Node = null
var quest_markers: Node = null

var _r39_near_gather: Dictionary = {}
var _r39_visited_gates: Dictionary = {}
var _r39_locked_npc_greeted: Dictionary = {}
var _r39_last_minimap_domain: int = -1
var _r39_gather_count: int = 0
var _r39_quest_turnin_count: int = 0
var _r39_cull_accum: float = 0.0


func _ready() -> void:
	_parse_args()
	_contract = _load_contract()
	DisplayServer.window_set_title("晨风镇物语 · Round 39 三面通世大路·立体精灵·采集商店与任务系统")

	if DisplayServer.get_name() != "headless":
		if _mode in ["capture_r39_showcase", "capture_showcase", "capture_south_bay", "verify_gate", "g4_only"]:
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_size(Vector2i(1920, 1080))
			DisplayServer.window_set_position(Vector2i(0, 0))
			get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
			get_window().size = Vector2i(1920, 1080)

	_build_city()
	await _run_r37_boot_frame0_prewarm()

	match _mode:
		"capture_r39_showcase":
			await _run_capture_r39_showcase()
		"capture_showcase":
			await _run_capture_showcase()
		"capture_south_bay":
			await _run_capture_south_bay()
		"verify_gate":
			await _run_r39_verify_gate()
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
		if a.begins_with("--r39-mode="):
			_mode = a.split("=", true, 1)[1].strip_edges()
		elif a.begins_with("--r38-mode="):
			_mode = a.split("=", true, 1)[1].strip_edges()
		elif a.begins_with("--mode="):
			_mode = a.split("=", true, 1)[1].strip_edges()


func _build_city() -> void:
	kit_script = ResourceLoader.load(R34_KIT_SCRIPT_PATH) as GDScript
	var mats_scr: GDScript = ResourceLoader.load(R39_MATS_SCRIPT_PATH) as GDScript
	if mats_scr == null:
		mats_scr = ResourceLoader.load(R38_MATS_SCRIPT_PATH) as GDScript
	if mats_scr != null:
		mats = mats_scr.new()

	lighting_rig = _inst_script_with_fallback(R39_RIG_SCRIPT_PATH, R38_RIG_SCRIPT_PATH, "R39LightingRig") as Node3D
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

	# 1. R39 Three-Side Mainland + Open East/West/North Gates Terrain (MUST precede SouthBayBuilder)
	terrain_builder = _inst_script_with_fallback(R39_TERRAIN_SCRIPT_PATH, R34_TERRAIN_SCRIPT_PATH, "R39TieredTerrainBuilder") as Node
	if terrain_builder != null:
		_exterior_root.add_child(terrain_builder)
		if terrain_builder.has_method("setup"):
			terrain_builder.call("setup", _exterior_root, mats, _contract)
		if terrain_builder.has_method("build_all"):
			terrain_builder.call("build_all")
		elif terrain_builder.has_method("build"):
			terrain_builder.call("build", _exterior_root, mats, _contract)

	# 2. South Harbor Arcade Bazaar
	harbor_market_builder = _inst_script(R34_HARBOR_SCRIPT_PATH, "R34HarborMarketBuilder") as Node
	if harbor_market_builder != null:
		_exterior_root.add_child(harbor_market_builder)
		if harbor_market_builder.has_method("setup"):
			harbor_market_builder.call("setup", _exterior_root, mats, _contract)
		if harbor_market_builder.has_method("build_all"):
			harbor_market_builder.call("build_all")

	# 3. North Outskirts + Emerald Highlands (MUST precede R39WorldRoadsBuilder)
	outskirts_builder = _inst_script_with_fallback(R37_HIGHLANDS_SCRIPT_PATH, R36_OUTSKIRTS_SCRIPT_PATH, "R37HighlandsBuilder") as Node
	if outskirts_builder != null:
		_exterior_root.add_child(outskirts_builder)
		if outskirts_builder.has_method("setup"):
			outskirts_builder.call("setup", _exterior_root, mats, _contract)
		if outskirts_builder.has_method("build_all"):
			outskirts_builder.call("build_all")
		_remap_r39_caravan_shop_service()

	# 4. South Bay Archipelago (South Harbor Outlet preserved intact)
	if ResourceLoader.exists(R38_SOUTH_BAY_SCRIPT_PATH):
		var sb_scr: GDScript = ResourceLoader.load(R38_SOUTH_BAY_SCRIPT_PATH) as GDScript
		if sb_scr != null:
			south_bay_builder = sb_scr.new() as Node
			if south_bay_builder != null:
				south_bay_builder.name = "R38SouthBayBuilder"
				_exterior_root.add_child(south_bay_builder)
				if south_bay_builder.has_method("setup"):
					south_bay_builder.call("setup", _exterior_root, mats, _contract)
				if south_bay_builder.has_method("build_all"):
					south_bay_builder.call("build_all")

	# 5. R39 East/West/North World Highways, Triumphal World Gates & Outer Art Vignettes
	if ResourceLoader.exists(R39_ROADS_SCRIPT_PATH):
		var rd_scr: GDScript = ResourceLoader.load(R39_ROADS_SCRIPT_PATH) as GDScript
		if rd_scr != null:
			world_roads_builder = rd_scr.new() as Node
			if world_roads_builder != null:
				world_roads_builder.name = "R39WorldRoadsBuilder"
				_exterior_root.add_child(world_roads_builder)
				if world_roads_builder.has_method("setup"):
					world_roads_builder.call("setup", _exterior_root, mats, _contract)
				if world_roads_builder.has_method("build_all"):
					world_roads_builder.call("build_all")

	# 6. Mid & Upper Flagship Seamless Buildings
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
		if south_bay_builder != null and south_bay_builder.has_method("update_distance_culling"):
			south_bay_builder.call("update_distance_culling", Vector3(0.0, 2.4, 240.0))
		if world_roads_builder != null and world_roads_builder.has_method("update_distance_culling"):
			world_roads_builder.call("update_distance_culling", Vector3(120.0, 9.0, 0.0))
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
			print("[R39 BATCH] %s" % JSON.stringify(_batch_stats))

	# 7. Spawn 44 Dynamic Glowing Gather Nodes AFTER static batching so visibility toggles freely
	if ResourceLoader.exists(R39_GATHER_SCRIPT_PATH):
		var g_scr: GDScript = ResourceLoader.load(R39_GATHER_SCRIPT_PATH) as GDScript
		if g_scr != null:
			gather_mgr = g_scr.new() as Node
			if gather_mgr != null:
				gather_mgr.name = "R39GatherManager"
				_exterior_root.add_child(gather_mgr)
				if gather_mgr.has_method("setup"):
					gather_mgr.call("setup", _exterior_root, mats)
				if gather_mgr.has_method("build_all"):
					gather_mgr.call("build_all")

	_batch_static_foliage_to_multimesh(_exterior_root)
	_disable_tiny_interior_prop_shadows_in_buildings()
	_batch_per_building_cutaway_groups()
	_batch_attached_skybridges()
	_enforce_zero_dither_culling(_world_root)
	_disable_multimesh_interp(_world_root)
	_setup_terrain_occlusion_culling()

	if not _contract.has("default_spawn"):
		_contract["default_spawn"] = {"pos": [2.8, 18.0, 44.5], "yaw": 180.0, "cam_yaw": 0.0}

	# 8. R39 Persistent RPG State (63 items, 65 equips, 18 gems, 16 recipes, 36 chests, 11 quests, sell economy)
	var rpg_scr: GDScript = ResourceLoader.load(R39_RPG_STATE_SCRIPT_PATH) as GDScript if ResourceLoader.exists(R39_RPG_STATE_SCRIPT_PATH) else null
	if rpg_scr == null:
		rpg_scr = ResourceLoader.load(R38_RPG_STATE_SCRIPT_PATH) as GDScript
	if rpg_scr != null:
		rpg_state = rpg_scr.new() as R35RPGState
		if rpg_state != null:
			rpg_state.name = "R39RPGState"
			add_child(rpg_state)
			rpg_state.setup()

	var theme_scr: GDScript = ResourceLoader.load(R38_UI_THEME_SCRIPT_PATH) as GDScript
	if theme_scr == null:
		theme_scr = ResourceLoader.load(R35_UI_THEME_SCRIPT_PATH) as GDScript
	if theme_scr != null:
		var th_v: Variant = theme_scr.new()
		if th_v is RefCounted:
			ui_theme = th_v as RefCounted

	# 9. R39 Anti-Cardboard 2.5D Relief & Local-Shore-Rescue Player Controller
	player_ctrl = _inst_script_with_fallback(R39_PLAYER_SCRIPT_PATH, R38_PLAYER_SCRIPT_PATH, "R39PlayerController") as R30PlayerController
	if player_ctrl != null:
		_actors_root.add_child(player_ctrl)
		player_ctrl.setup(_actors_root, mats, lighting_rig, _contract)
		player_ctrl.set("force_3d_on_combat", false)
		_sync_party_visuals_from_state()
		if player_ctrl.has_method("register_fine_occluders_under"):
			_r38_fine_occluder_count = int(player_ctrl.call("register_fine_occluders_under", _exterior_root))

	# 10. R39 HUD (Dynamic Quest Objective, 3-Side Mainland Minimap, Gather & Quest Star Markers)
	ui_hud = _inst_script_with_fallback(R39_HUD_SCRIPT_PATH, R38_HUD_SCRIPT_PATH, "R39UIHud") as R30UIHud
	if ui_hud != null:
		add_child(ui_hud)

	# 11. Interaction Manager + South Bay & World Roads NPCs / Shops / World Gate Anchors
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
	_register_r39_extra_npcs_and_anchors(south_bay_builder)
	_register_r39_extra_npcs_and_anchors(world_roads_builder)
	_index_space_scoped_interactions()
	_register_npc_actors_for_r39_tilt()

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

	# 12. Monsters, Combat Audio, VFX & Combat Engine
	monster_mgr = _inst_script_with_fallback(R38_MONSTER_SCRIPT_PATH, R37_MONSTER_SCRIPT_PATH, "R38MonsterManager") as Node
	if monster_mgr != null:
		_actors_root.add_child(monster_mgr)
		monster_mgr.set("r35_live_combat_bridge", true)
		if monster_mgr.has_method("set_south_bay_builder") and south_bay_builder != null:
			monster_mgr.call("set_south_bay_builder", south_bay_builder)
		if monster_mgr.has_method("setup"):
			monster_mgr.call("setup", _actors_root, mats, player_ctrl, outskirts_builder, ui_hud)
		if monster_mgr.has_signal("encounter_triggered") and not monster_mgr.is_connected("encounter_triggered", Callable(self, "_on_monster_encounter_triggered")):
			monster_mgr.connect("encounter_triggered", Callable(self, "_on_monster_encounter_triggered"))

	var audio_scr: GDScript = ResourceLoader.load(R38_AUDIO_SCRIPT_PATH) as GDScript if ResourceLoader.exists(R38_AUDIO_SCRIPT_PATH) else null
	if audio_scr != null:
		combat_audio = audio_scr.new() as Node
		if combat_audio != null:
			combat_audio.name = "R38CombatAudio"
			add_child(combat_audio)
			var is_hl: bool = (DisplayServer.get_name() == "headless") or (_mode in ["verify_gate", "capture_r39_showcase", "capture_showcase", "capture_south_bay", "g4_only"])
			if combat_audio.has_method("setup"):
				combat_audio.call("setup", is_hl)
			if not is_hl and combat_audio.has_method("set_bgm_state"):
				combat_audio.call("set_bgm_state", "town")
				_r38_last_bgm_zone = "town"

	var vfx_scr: GDScript = ResourceLoader.load(R36_COMBAT_VFX_SCRIPT_PATH) as GDScript if ResourceLoader.exists(R36_COMBAT_VFX_SCRIPT_PATH) else null
	if vfx_scr == null:
		vfx_scr = ResourceLoader.load(R35_COMBAT_VFX_SCRIPT_PATH) as GDScript
	if vfx_scr != null:
		combat_vfx = vfx_scr.new() as R35CombatVfx
		if combat_vfx != null:
			combat_vfx.name = "R39CombatVfx"
			combat_vfx.setup(_world_root)
			combat_vfx.visible = false

	var eng_scr: GDScript = ResourceLoader.load(R38_COMBAT_ENGINE_SCRIPT_PATH) as GDScript if ResourceLoader.exists(R38_COMBAT_ENGINE_SCRIPT_PATH) else null
	if eng_scr != null:
		combat_engine = eng_scr.new() as R35CombatEngine
		if combat_engine != null:
			combat_engine.name = "R39CombatEngine"
			add_child(combat_engine)
			combat_engine.setup(rpg_state, player_ctrl, combat_vfx, _world_root)
			if combat_engine.has_method("set_monster_manager") and monster_mgr != null:
				combat_engine.call("set_monster_manager", monster_mgr)
			if combat_engine.has_method("bind_combat_audio") and combat_audio != null:
				combat_engine.call("bind_combat_audio", combat_audio)
			_connect_combat_engine_signals()

	# 13. R39 Growth Menu ([J] Quest Log + F1-F4 Quick Slots) & Bidirectional Town Services UI
	var gm_scr: GDScript = ResourceLoader.load(R39_GROWTH_SCRIPT_PATH) as GDScript if ResourceLoader.exists(R39_GROWTH_SCRIPT_PATH) else ResourceLoader.load(R35_GROWTH_MENU_SCRIPT_PATH) as GDScript
	if gm_scr != null:
		growth_menu_ui = gm_scr.new() as CanvasLayer
		if growth_menu_ui != null:
			growth_menu_ui.name = "R39GrowthMenuUI"
			add_child(growth_menu_ui)
			if growth_menu_ui.has_method("setup"):
				growth_menu_ui.call("setup", rpg_state, ui_theme)
			_connect_growth_menu_signals()
			growth_menu_ui.set_process(false)

	var ts_scr: GDScript = ResourceLoader.load(R39_SERVICES_SCRIPT_PATH) as GDScript if ResourceLoader.exists(R39_SERVICES_SCRIPT_PATH) else ResourceLoader.load(R35_TOWN_SERVICES_SCRIPT_PATH) as GDScript
	if ts_scr != null:
		town_services_ui = ts_scr.new() as CanvasLayer
		if town_services_ui != null:
			town_services_ui.name = "R39TownServicesUI"
			add_child(town_services_ui)
			if town_services_ui.has_method("setup"):
				town_services_ui.call("setup", rpg_state, ui_theme)
			_connect_town_services_signals()
			town_services_ui.set_process(false)

	# 14. Floating 3D NPC Quest Markers (! / ?)
	if ResourceLoader.exists(R39_QUEST_MARKERS_SCRIPT_PATH):
		var qm_scr: GDScript = ResourceLoader.load(R39_QUEST_MARKERS_SCRIPT_PATH) as GDScript
		if qm_scr != null:
			quest_markers = qm_scr.new() as Node
			if quest_markers != null:
				quest_markers.name = "R39QuestNpcMarkers"
				_actors_root.add_child(quest_markers)
				if quest_markers.has_method("setup"):
					quest_markers.call("setup", _actors_root, rpg_state)
				if quest_markers.has_method("sync_from_interaction_mgr"):
					quest_markers.call("sync_from_interaction_mgr", interaction_mgr)

	_connect_rpg_state_signals()
	_connect_r39_signals()
	_bind_r35_hud()
	_connect_r38_hud_signals()
	_push_r39_markers_to_hud()

	_strengthen_actor_contact_shadows(_actors_root)
	_setup_minimap_viewport_cache()
	_init_exterior_light_cache()
	_step_seamless_buildings_and_chests(0.0, true)
	_prebind_frame0_pipelines()


func _remap_r39_caravan_shop_service() -> void:
	if outskirts_builder == null:
		return
	var shops_v: Variant = outskirts_builder.get("_shop_anchors")
	if shops_v is Array:
		for sv: Variant in (shops_v as Array):
			if sv is Dictionary:
				var sd: Dictionary = sv as Dictionary
				if str(sd.get("id", "")) == "outskirts_caravan_shop":
					sd["service"] = "caravan_trader"
					sd["label"] = "[E] 北郊商队行脚商 · 买卖野外装备、药水与晶石"
					sd["prompt"] = sd["label"]
	var npcs_v: Variant = outskirts_builder.get("_npc_anchors")
	if npcs_v is Array:
		for nv: Variant in (npcs_v as Array):
			if nv is Dictionary:
				var nd: Dictionary = nv as Dictionary
				if str(nd.get("id", "")) == "outskirts_caravan_master":
					nd["service"] = "caravan_trader"
					nd["shop_id"] = "caravan_trader"


func _register_r39_extra_npcs_and_anchors(builder: Node) -> void:
	if builder == null or interaction_mgr == null:
		return
	if builder.has_method("get_npc_anchors"):
		var extra_npcs: Array[Dictionary] = []
		for nv: Variant in (builder.call("get_npc_anchors") as Array):
			if nv is Dictionary:
				extra_npcs.append(nv as Dictionary)
		if not extra_npcs.is_empty() and interaction_mgr.has_method("_spawn_all_npcs"):
			interaction_mgr.call("_spawn_all_npcs", extra_npcs)
	if builder.has_method("get_shop_anchors"):
		var shop_arr_v: Variant = interaction_mgr.get("shop_anchors")
		if shop_arr_v is Array:
			for sv: Variant in (builder.call("get_shop_anchors") as Array):
				if sv is Dictionary and interaction_mgr.has_method("_normalize_anchor"):
					(shop_arr_v as Array).append(interaction_mgr.call("_normalize_anchor", sv as Dictionary, "tavern"))
	if builder.has_method("get_interact_anchors"):
		for iv: Variant in (builder.call("get_interact_anchors") as Array):
			if iv is Dictionary and interaction_mgr.has_method("_normalize_anchor"):
				interaction_mgr.extra_anchors.append(interaction_mgr.call("_normalize_anchor", iv as Dictionary, "tavern"))


func _register_npc_actors_for_r39_tilt() -> void:
	if player_ctrl == null or interaction_mgr == null or not player_ctrl.has_method("register_external_tilt_actor"):
		return
	var sn_v: Variant = interaction_mgr.get("spawned_npcs")
	if sn_v is Array:
		for nv: Variant in (sn_v as Array):
			if nv is Dictionary:
				var act_v: Variant = (nv as Dictionary).get("actor", null)
				if act_v is Node and is_instance_valid(act_v):
					player_ctrl.call("register_external_tilt_actor", act_v as Node)


func _index_space_scoped_interactions() -> void:
	super._index_space_scoped_interactions()
	if world_roads_builder != null and world_roads_builder.has_method("get_npc_anchors"):
		var arr: Variant = world_roads_builder.call("get_npc_anchors")
		if arr is Array:
			for a_v: Variant in (arr as Array):
				if a_v is Dictionary:
					var ad: Dictionary = a_v as Dictionary
					var nid: String = str(ad.get("id", ""))
					if not nid.is_empty():
						_npc_space_meta[nid] = {
							"space": str(ad.get("space", "exterior")),
							"floor_idx": int(ad.get("floor_idx", 0)),
						}


func _collect_builder_audit_items() -> Array[Dictionary]:
	var raw_items: Array[Dictionary] = super._collect_builder_audit_items()
	var items: Array[Dictionary] = []
	for it: Dictionary in raw_items:
		var iid: String = str(it.get("id", "")).to_lower()
		# Filter obsolete R34 northern sea boulders intentionally removed by R39 three-side mainland conversion
		if iid.begins_with("boulder_coastseaboulder_") or "coastalmainlandcliff" in iid or "coastalcliffledge" in iid:
			continue
		items.append(it)
	if world_roads_builder != null and world_roads_builder.has_method("get_audit_items"):
		var arr: Variant = world_roads_builder.call("get_audit_items")
		if arr is Array:
			for it2: Variant in (arr as Array):
				if it2 is Dictionary:
					items.append(it2 as Dictionary)
	return items


func _gate_sprite_mip0_and_doors() -> Dictionary:
	var res: Dictionary = super._gate_sprite_mip0_and_doors()
	# Allow R39's upgraded 2.5D relief sprite shader alongside R36/R38 shaders
	var bad_list: Array = res.get("non_hd2d_char_shader_samples", []) as Array
	var filtered: Array[String] = []
	for s_v: Variant in bad_list:
		var s: String = str(s_v)
		if "r39_hd2d_sprite.gdshader" in s:
			continue
		filtered.append(s)
	res["non_hd2d_char_shader_samples"] = filtered
	res["non_hd2d_char_shaders"] = filtered.size()
	res["pass"] = (
		int(res.get("char_sheets_with_mipmaps", 0)) == 0
		and int(res.get("door_oak_arched_meshes", 0)) == 0
		and int(res.get("wall_stretch_nodes", 0)) == 0
		and filtered.size() == 0
		and bool(res.get("r36_8col_sheets_ok", true))
		and bool(res.get("r37_8col_sheets_ok", true))
		and bool(res.get("r38_128_hero_sheets_ok", true))
		and bool(res.get("r38_south_sea_sheets_ok", true))
	)
	return res


func _init_exterior_light_cache() -> void:
	super._init_exterior_light_cache()
	if world_roads_builder != null and world_roads_builder.has_method("get_all_lights"):
		var seen: Dictionary = {}
		for entry: Dictionary in _ext_terrain_lights:
			var tol: OmniLight3D = entry.get("light", null) as OmniLight3D
			if tol != null and is_instance_valid(tol):
				seen[tol.get_instance_id()] = true
		var rlights: Variant = world_roads_builder.call("get_all_lights")
		if rlights is Array:
			for lv: Variant in (rlights as Array):
				if lv is OmniLight3D and is_instance_valid(lv as OmniLight3D):
					var lnode: OmniLight3D = lv as OmniLight3D
					if not seen.has(lnode.get_instance_id()):
						seen[lnode.get_instance_id()] = true
						_ext_terrain_lights.append({
							"light": lnode,
							"pos": lnode.global_position,
							"last_on": -1,
						})


func _connect_r39_signals() -> void:
	if ui_hud != null and ui_hud.has_signal("open_quest_log_requested"):
		if not ui_hud.is_connected("open_quest_log_requested", Callable(self, "_on_r39_open_quest_log_requested")):
			ui_hud.connect("open_quest_log_requested", Callable(self, "_on_r39_open_quest_log_requested"))
	if gather_mgr != null and gather_mgr.has_signal("node_gathered"):
		if not gather_mgr.is_connected("node_gathered", Callable(self, "_on_r39_node_gathered")):
			gather_mgr.connect("node_gathered", Callable(self, "_on_r39_node_gathered"))
	if rpg_state != null:
		if rpg_state.has_signal("quest_updated") and not rpg_state.is_connected("quest_updated", Callable(self, "_on_r39_quest_updated")):
			rpg_state.connect("quest_updated", Callable(self, "_on_r39_quest_updated"))
		if rpg_state.has_signal("tracked_quest_changed") and not rpg_state.is_connected("tracked_quest_changed", Callable(self, "_on_r39_tracked_quest_changed")):
			rpg_state.connect("tracked_quest_changed", Callable(self, "_on_r39_tracked_quest_changed"))
	if town_services_ui != null and town_services_ui.has_signal("service_action_completed"):
		if not town_services_ui.is_connected("service_action_completed", Callable(self, "_on_r39_service_action_completed")):
			town_services_ui.connect("service_action_completed", Callable(self, "_on_r39_service_action_completed"))


func _push_r39_markers_to_hud() -> void:
	if ui_hud == null:
		return
	if gather_mgr != null and gather_mgr.has_method("get_gather_markers") and ui_hud.has_method("set_gather_markers"):
		ui_hud.call("set_gather_markers", gather_mgr.call("get_gather_markers"))
	if rpg_state != null and rpg_state.has_method("get_tracked_quest_snapshot"):
		var snap: Dictionary = rpg_state.call("get_tracked_quest_snapshot") as Dictionary
		if ui_hud.has_method("set_quest_waypoint"):
			if bool(snap.get("has_quest", false)):
				ui_hud.call("set_quest_waypoint", snap.get("waypoint_xz", []), str(snap.get("waypoint_label_zh", "")))
			elif ui_hud.has_method("clear_quest_waypoint"):
				ui_hud.call("clear_quest_waypoint")


func open_growth_menu(tab_id: String = "overview") -> void:
	super.open_growth_menu(tab_id)
	if ui_hud != null and _is_growth_menu_open():
		ui_hud.set_hud_visible(false)


func close_growth_menu() -> void:
	super.close_growth_menu()
	if ui_hud != null and not _is_any_r35_modal_open():
		ui_hud.set_hud_visible(true)


func open_town_service(service_id: String, title_zh: String = "") -> void:
	super.open_town_service(service_id, title_zh)
	if ui_hud != null and _is_town_service_open():
		ui_hud.set_hud_visible(false)


func close_town_service() -> void:
	super.close_town_service()
	if ui_hud != null and not _is_any_r35_modal_open():
		ui_hud.set_hud_visible(true)


func _on_r35_modal_closed() -> void:
	super._on_r35_modal_closed()
	if ui_hud != null and not _is_any_r35_modal_open():
		ui_hud.set_hud_visible(true)


func _on_r39_open_quest_log_requested() -> void:
	if not _playable_active or _is_in_combat() or _combat_victory_modal_open:
		return
	if _is_growth_menu_open() and growth_menu_ui != null and growth_menu_ui.has_method("get_active_tab"):
		if str(growth_menu_ui.call("get_active_tab")) == "quests":
			close_growth_menu()
			return
	open_growth_menu("quests")


func _on_r39_node_gathered(_info: Dictionary) -> void:
	_r39_gather_count += 1
	_push_r39_markers_to_hud()
	if quest_markers != null and quest_markers.has_method("refresh_all_markers"):
		quest_markers.call("refresh_all_markers")
	if ui_hud != null and ui_hud.has_method("refresh_party_stats"):
		ui_hud.call("refresh_party_stats")
	_tick_minimap_viewport_cache(0.016, true)


func _on_r39_quest_updated(_qid: String, _new_status: String) -> void:
	if quest_markers != null and quest_markers.has_method("refresh_all_markers"):
		quest_markers.call("refresh_all_markers")
	_push_r39_markers_to_hud()
	_tick_minimap_viewport_cache(0.016, true)


func _on_r39_tracked_quest_changed(_snap: Dictionary) -> void:
	_push_r39_markers_to_hud()
	_tick_minimap_viewport_cache(0.016, true)


func _on_r39_service_action_completed(action_info: Dictionary) -> void:
	var act: String = str(action_info.get("action", ""))
	if act == "inn_rest" and gather_mgr != null and gather_mgr.has_method("respawn_all_nodes"):
		gather_mgr.call("respawn_all_nodes")
		_push_r39_markers_to_hud()


func _rest_at_south_bay_campfire() -> void:
	super._rest_at_south_bay_campfire()
	if gather_mgr != null and gather_mgr.has_method("respawn_all_nodes"):
		gather_mgr.call("respawn_all_nodes")
		_push_r39_markers_to_hud()


func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if ke.pressed and not ke.echo:
			var kc: Key = ke.physical_keycode if ke.physical_keycode != KEY_NONE else ke.keycode
			if kc == KEY_J and _playable_active and not _is_in_combat() and not _combat_victory_modal_open and not _is_town_service_open():
				if interaction_mgr == null or not interaction_mgr.is_modal_busy():
					_on_r39_open_quest_log_requested()
					var vp: Viewport = get_viewport()
					if vp != null:
						vp.set_input_as_handled()
					return
	super._input(event)


func _r39_compute_minimap_domain(ppos: Vector3) -> int:
	if ppos.z >= 125.0:
		return 3
	if ppos.z <= -445.0:
		return 6
	if ppos.z <= -290.5:
		return 2
	if ppos.z <= -105.0 and absf(ppos.x) <= 95.0:
		return 1
	if ppos.x >= 96.0 and absf(ppos.z) <= 52.0:
		return 4
	if ppos.x <= -96.0 and absf(ppos.z) <= 52.0:
		return 5
	return 0


func _tick_minimap_viewport_cache(dt: float, force: bool = false) -> void:
	if ui_hud != null and ui_hud.get("_minimap_arrow_overlay") != null:
		if _minimap_vp != null and _minimap_wrap_ref != null and _minimap_canvas_ref != null:
			var ppos_m: Vector3 = player_ctrl.player_body.global_position if (player_ctrl != null and player_ctrl.player_body != null) else Vector3.ZERO
			var dom_id: int = _r39_compute_minimap_domain(ppos_m)
			if dom_id != _r39_last_minimap_domain:
				_r39_last_minimap_domain = dom_id
				super._tick_minimap_viewport_cache(dt, true)
				return
	super._tick_minimap_viewport_cache(dt, force)


func _process(dt: float) -> void:
	super._process(dt)
	var ppos: Vector3 = player_ctrl.player_body.global_position if (player_ctrl != null and player_ctrl.player_body != null) else Vector3.ZERO
	var in_combat_now: bool = _is_in_combat()
	_r39_cull_accum += dt
	var do_cull: bool = (not in_combat_now) and _r39_cull_accum >= 0.20
	if do_cull:
		_r39_cull_accum = 0.0
	var cull_ref: Vector3 = _get_active_cam_pos(ppos) if (hero_cam != null and hero_cam.current) else ppos

	if not in_combat_now:
		if world_roads_builder != null:
			if world_roads_builder.has_method("step_animations"):
				world_roads_builder.call("step_animations", dt, _elapsed_anim_t)
			if do_cull and world_roads_builder.has_method("update_distance_culling"):
				world_roads_builder.call("update_distance_culling", cull_ref)

		if gather_mgr != null:
			if do_cull and gather_mgr.has_method("update_distance_culling"):
				gather_mgr.call("update_distance_culling", cull_ref)
			if gather_mgr.has_method("step_animations"):
				gather_mgr.call("step_animations", dt, _elapsed_anim_t)

		if quest_markers != null and quest_markers.has_method("step_animations"):
			quest_markers.call("step_animations", dt, _elapsed_anim_t)

	# World-Gate arrival automatic quest triggers
	if _playable_active and rpg_state != null and rpg_state.has_method("notify_quest_event"):
		_check_world_gate_arrival(ppos)

	# Nearest gather prompt (only shown when no closer chest/monster/modal is active)
	_r39_near_gather = {}
	if _playable_active and not _is_in_combat() and not _is_any_r35_modal_open() and _near_chest.is_empty() and _near_monster.is_empty():
		if gather_mgr != null and gather_mgr.has_method("get_nearest_gather_prompt"):
			var gp_v: Variant = gather_mgr.call("get_nearest_gather_prompt", ppos, 3.0)
			if gp_v is Dictionary and not (gp_v as Dictionary).is_empty():
				_r39_near_gather = gp_v as Dictionary
				if ui_hud != null and ui_hud.has_method("show_interact_prompt"):
					ui_hud.call("show_interact_prompt", str(_r39_near_gather.get("label", "[E] 采集")))

	# Domain switch minimap cache refresh for East/West/North world roads
	var dom_id: int = _r39_compute_minimap_domain(ppos)
	if dom_id != _r39_last_minimap_domain:
		_r39_last_minimap_domain = dom_id
		_tick_minimap_viewport_cache(dt, true)

	# BGM zone extension for East/West world roads
	if combat_audio != null and not _is_in_combat() and _mode == "play" and player_ctrl != null and player_ctrl.player_body != null:
		var in_field_ext: bool = (ppos.z <= -150.0 or ppos.z >= 132.0 or absf(ppos.x) >= 104.0)
		var want_bgm: String = "field" if in_field_ext else "town"
		if want_bgm != _r38_last_bgm_zone:
			_r38_last_bgm_zone = want_bgm
			if combat_audio.has_method("set_bgm_state"):
				combat_audio.call("set_bgm_state", want_bgm)


func _check_world_gate_arrival(ppos: Vector3) -> void:
	var checks: Array = [
		["world_gate_east", ppos.x >= 216.0 and absf(ppos.z) <= 24.0, "已抵达【东境通世关楼 · 东境商旅王道】！"],
		["world_gate_west", ppos.x <= -216.0 and absf(ppos.z) <= 24.0, "已抵达【西境通世林门 · 西境翡翠林道】！"],
		["world_gate_north", ppos.z <= -486.0 and absf(ppos.x) <= 26.0, "已抵达【北境通世凯旋界门 · 王都官道】！"],
	]
	for cv: Variant in checks:
		var ca: Array = cv as Array
		var gid: String = str(ca[0])
		if bool(ca[1]) and not bool(_r39_visited_gates.get(gid, false)):
			_r39_visited_gates[gid] = true
			rpg_state.call("notify_quest_event", "visit_zone", gid, 1)
			rpg_state.call("notify_quest_event", "visit_world_gate", gid, 1)
			if ui_hud != null and ui_hud.has_method("show_toast"):
				ui_hud.call("show_toast", str(ca[2]), 2.8)


func _on_scene_interact_pressed() -> void:
	if _combat_victory_modal_open:
		_dismiss_victory_modal()
		return
	if not _playable_active or _is_in_combat() or _is_any_r35_modal_open():
		return
	if interaction_mgr != null:
		if bool(interaction_mgr.get("_seq_active")):
			_call_mgr_interact_with_visible_npcs()
			return
		if ui_hud != null and ui_hud.has_method("is_dialogue_visible") and bool(ui_hud.call("is_dialogue_visible")):
			if ui_hud.has_method("advance_resident_dialogue"):
				ui_hud.call("advance_resident_dialogue")
			elif ui_hud.has_method("hide_dialogue"):
				ui_hud.call("hide_dialogue")
			return
		if interaction_mgr.is_modal_busy():
			return

	if not _near_chest.is_empty():
		_open_chest_by_id(str(_near_chest.get("id", "")))
		return

	if not _r39_near_gather.is_empty() and gather_mgr != null and gather_mgr.has_method("try_gather"):
		var gid: String = str(_r39_near_gather.get("id", ""))
		var gres: Dictionary = gather_mgr.call("try_gather", gid, rpg_state) as Dictionary
		if bool(gres.get("ok", false)):
			var items_arr: Array = gres.get("items", []) as Array
			var parts: Array[String] = []
			for iv: Variant in items_arr:
				if iv is Dictionary:
					var idd: Dictionary = iv as Dictionary
					parts.append("%s x%d" % [str(idd.get("name_zh", idd.get("item_id", ""))), int(idd.get("qty", 1))])
			var g_msg: String = "采集【%s】获得 %s (+%d 宿营EXP)" % [
				str(gres.get("name_zh", "资源点")),
				"、".join(parts),
				int(gres.get("bonus_exp", 15)),
			]
			if ui_hud != null and ui_hud.has_method("show_toast"):
				ui_hud.call("show_toast", g_msg, 2.8)
			if combat_audio != null and combat_audio.has_method("play_sfx"):
				combat_audio.call("play_sfx", "ui_confirm")
			_r39_near_gather = {}
			return

	super._on_scene_interact_pressed()


func _try_intercept_r35_town_service_prompt() -> bool:
	if interaction_mgr == null:
		return super._try_intercept_r35_town_service_prompt()
	var prompt_v: Variant = interaction_mgr.get("_active_prompt")
	if not (prompt_v is Dictionary):
		return super._try_intercept_r35_town_service_prompt()
	var prompt: Dictionary = prompt_v as Dictionary
	var kind: String = str(prompt.get("kind", ""))
	var pid: String = str(prompt.get("id", ""))
	var data: Dictionary = prompt.get("data", {}) as Dictionary

	# 1. NPC Quest Turn-In / Accept Hook (STRICTLY preserving Morris [1,0,2,1] & Mia [1,0,2,3] locked 8 lines first!)
	if kind == "npc" and rpg_state != null and rpg_state.has_method("get_npc_quest_status"):
		var ckey: String = str(data.get("char_key", ""))
		var npc_id: String = pid
		if npc_id.is_empty():
			npc_id = str(data.get("id", ""))
		var is_locked_hero_npc: bool = (npc_id == "morris" or ckey == "morris" or npc_id == "mia" or ckey == "mia")
		if is_locked_hero_npc and not bool(_r39_locked_npc_greeted.get(npc_id, false)):
			# First talk ALWAYS plays original locked 4 lines untouched!
			_r39_locked_npc_greeted[npc_id] = true
			return false
		var qst: Dictionary = rpg_state.call("get_npc_quest_status", npc_id) as Dictionary
		var badge: String = str(qst.get("badge", "none"))
		var qid: String = str(qst.get("quest_id", ""))
		if badge == "turnin" and not qid.is_empty():
			var qdef: Dictionary = rpg_state.call("get_quest_def", qid) as Dictionary
			var tres: Dictionary = rpg_state.call("turnin_quest", qid) as Dictionary
			if bool(tres.get("ok", false)):
				_r39_quest_turnin_count += 1
				var comp_lines: Array[String] = _str_array_from(qdef.get("complete_lines", []))
				if comp_lines.is_empty():
					comp_lines = ["干得太漂亮了！这是说好的报酬，请收下吧！"]
				_show_r39_npc_dialogue(str(data.get("name_zh", data.get("name", npc_id))), ckey if not ckey.is_empty() else "morris", comp_lines)
				if ui_hud != null and ui_hud.has_method("show_toast"):
					ui_hud.call("show_toast", "任务完成【%s】！+%dG / +%d 宿营EXP" % [
						str(tres.get("title_zh", qid)),
						int(tres.get("gold", 0)),
						int(tres.get("bonus_exp", 0)),
					], 3.2)
				return true
		elif badge == "accept" and not qid.is_empty():
			var qdef_a: Dictionary = rpg_state.call("get_quest_def", qid) as Dictionary
			var ares: Dictionary = rpg_state.call("accept_quest", qid) as Dictionary
			if bool(ares.get("ok", false)):
				rpg_state.call("set_tracked_quest", qid)
				var acc_lines: Array[String] = _str_array_from(qdef_a.get("accept_lines", []))
				if acc_lines.is_empty():
					acc_lines = ["拜托你们了，这项委托就交给晨风小队吧！"]
				_show_r39_npc_dialogue(str(data.get("name_zh", data.get("name", npc_id))), ckey if not ckey.is_empty() else "morris", acc_lines)
				if ui_hud != null and ui_hud.has_method("show_toast"):
					ui_hud.call("show_toast", "已接取并追踪任务【%s】" % str(ares.get("title_zh", qid)), 2.8)
				return true

		# New R39 Exterior Shops via NPC talk
		var svc_n: String = str(data.get("service", ""))
		var shop_n: String = str(data.get("shop_id", ""))
		if svc_n == "caravan_trader" or shop_n == "caravan_trader":
			open_town_service("caravan_trader", "北郊商队行脚商")
			return true
		if svc_n == "south_bay_stall" or shop_n == "south_bay_stall":
			open_town_service("south_bay_stall", "南湾渔村海货珍品摊")
			return true

	# 2. Direct Shop Anchor routing for Caravan Trader & South Bay Stall
	if kind == "shop":
		var svc_s: String = str(data.get("service", ""))
		if pid == "outskirts_caravan_shop" or svc_s == "caravan_trader":
			open_town_service("caravan_trader", "北郊商队行脚商")
			return true
		if pid == "south_bay_stall" or svc_s == "south_bay_stall":
			open_town_service("south_bay_stall", "南湾渔村海货珍品摊")
			return true

	return super._try_intercept_r35_town_service_prompt()


func _show_r39_npc_dialogue(speaker_zh: String, portrait_key: String, lines: Array[String]) -> void:
	if interaction_mgr == null or not interaction_mgr.has_method("_start_dialogue_sequence"):
		return
	var exprs: Array[int] = []
	for _i: int in range(lines.size()):
		exprs.append(0)
	interaction_mgr.call("_start_dialogue_sequence", speaker_zh, portrait_key, lines, exprs)


func _str_array_from(v: Variant) -> Array[String]:
	var out: Array[String] = []
	if v is Array:
		for it: Variant in (v as Array):
			out.append(str(it))
	return out


func _on_r35_combat_ended(result: Dictionary) -> void:
	super._on_r35_combat_ended(result)
	if str(result.get("outcome", "")) == "victory" and rpg_state != null and rpg_state.has_method("record_monster_defeated"):
		var enemies_v: Variant = result.get("defeated_species", [])
		var recorded_any: bool = false
		if enemies_v is Array and not (enemies_v as Array).is_empty():
			for sp_v: Variant in (enemies_v as Array):
				rpg_state.call("record_monster_defeated", str(sp_v), 1)
				recorded_any = true
		if not recorded_any:
			var src_mid: String = str(result.get("source_monster_id", ""))
			var guess_sp: String = _guess_species_from_world_id(src_mid)
			rpg_state.call("record_monster_defeated", guess_sp, 1)


func _guess_species_from_world_id(mid: String) -> String:
	var low: String = mid.to_lower()
	if "leviathan" in low:
		return "mon_tide_leviathan"
	if "siren" in low:
		return "mon_reef_siren"
	if "jelly" in low:
		return "mon_tide_jelly"
	if "crab" in low:
		return "mon_coral_crab"
	if "golem" in low:
		return "mon_cliff_golem"
	if "harpy" in low:
		return "mon_wind_harpy"
	if "boar" in low:
		return "mon_highland_boar"
	if "ruin_knight" in low:
		return "mon_ruin_knight"
	if "skeleton" in low:
		return "mon_skeleton"
	if "wolf" in low:
		return "mon_wolf"
	return "mon_slime"


# ============================================================================
# Mode 1: 12 x 1920x1080 Real-GPU R39 Showcase Capture
# ============================================================================
func _run_capture_r39_showcase() -> int:
	var out_dir: String = _project_root().path_join("deliverables/round39/showcase")
	_ensure_dir(out_dir)

	var saved: int = 0
	_suppress_live_combat_triggers = true
	_set_playable_active(true, true)
	if ui_hud != null:
		ui_hud.set_controls_help_expanded(false)
		ui_hud.set_hud_visible(true)
		if ui_hud.has_method("clear_toast_instant"):
			ui_hud.call("clear_toast_instant")
		if ui_hud.has_method("hide_victory_modal"):
			ui_hud.call("hide_victory_modal")
		if ui_hud.has_method("clear_combat_callouts"):
			ui_hud.call("clear_combat_callouts")

	var pb: Node3D = get_node_or_null("R33Frame0ShaderPrebind") as Node3D
	if pb != null and is_instance_valid(pb):
		pb.visible = false
		pb.queue_free()

	if rpg_state != null:
		rpg_state.set_active_squad(["aren", "baron", "lina"])
		rpg_state.set_leader("aren")
		_sync_party_visuals_from_state()

	# Helper to cleanly position trio with exact floor raycast snapping (even on sloped stairs!)
	var place_trio := func(pos: Vector3, yaw_deg: float, cam_yaw: float, cam_pitch: float, cam_dist: float, right_v: Vector3, face_v: Vector3, sep: float = 1.45, back_off: float = 0.0) -> void:
		var sp_w: PhysicsDirectSpaceState3D = _world_root.get_world_3d().direct_space_state
		var snap_y := func(p_in: Vector3) -> Vector3:
			var rq_s: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(p_in + Vector3(0.0, 4.0, 0.0), p_in + Vector3(0.0, -5.0, 0.0), 1 | 2)
			var hr: Dictionary = sp_w.intersect_ray(rq_s)
			if not hr.is_empty():
				return Vector3(p_in.x, (hr["position"] as Vector3).y + 0.02, p_in.z)
			return p_in
		var p_ground: Vector3 = snap_y.call(pos)
		player_ctrl.set("showcase_freeze_companions", true)
		player_ctrl.set_camera_mode("overhead", true)
		player_ctrl.snap_player_and_camera(p_ground, yaw_deg, cam_yaw, cam_pitch, cam_dist)
		if ui_hud != null:
			ui_hud.set_area_by_position(p_ground, false, "", "")
			if ui_hud.has_method("clear_toast_instant"):
				ui_hud.call("clear_toast_instant")
		if outskirts_builder != null and outskirts_builder.has_method("update_distance_culling"):
			outskirts_builder.call("update_distance_culling", p_ground)
		if south_bay_builder != null and south_bay_builder.has_method("update_distance_culling"):
			south_bay_builder.call("update_distance_culling", p_ground)
		if world_roads_builder != null and world_roads_builder.has_method("update_distance_culling"):
			world_roads_builder.call("update_distance_culling", p_ground)
		if gather_mgr != null and gather_mgr.has_method("update_distance_culling"):
			gather_mgr.call("update_distance_culling", p_ground)
		if player_ctrl.aren_actor != null:
			player_ctrl.aren_actor.set_facing_dir(face_v)
		if player_ctrl.companions.size() >= 2:
			var rn: Vector3 = right_v.normalized()
			var bk: Vector3 = (-face_v).normalized() * back_off
			var cb0: CharacterBody3D = player_ctrl.companions[0]["body"] as CharacterBody3D
			var ca0: R25HD2DSpriteActor = player_ctrl.companions[0]["actor"] as R25HD2DSpriteActor
			var cb1: CharacterBody3D = player_ctrl.companions[1]["body"] as CharacterBody3D
			var ca1: R25HD2DSpriteActor = player_ctrl.companions[1]["actor"] as R25HD2DSpriteActor
			cb0.global_position = snap_y.call(p_ground - rn * sep + bk)
			cb1.global_position = snap_y.call(p_ground + rn * sep + bk)
			cb0.reset_physics_interpolation()
			cb1.reset_physics_interpolation()
			ca0.set_facing_dir(face_v)
			ca1.set_facing_dir(face_v)
		_tick_minimap_viewport_cache(0.05, true)

	# 01. True Stone-Stair Close-Up (CrownStair_S mid-flight matching user's reference shot: 2.5D relief, upright tilt, stair-snapped feet/shadows!)
	var p01: Vector3 = Vector3(0.0, 20.8, 34.8)
	place_trio.call(p01, 0.0, 12.0, -25.0, 7.6, Vector3(1.0, 0.0, 0.0), Vector3(0.0, 0.0, 1.0), 1.45, 1.35)
	await _wait_frames(10, 4)
	if await _save_viewport_png(out_dir.path_join("01_r39_stairs_closeup_relief.png")):
		saved += 1

	# 02. Windbell Fountain Plaza — Trio cleanly on open stone flagstones clear of flower planters, Morris's floating 3D Quest Badge & 3-Side Mainland Minimap!
	var p02: Vector3 = Vector3(3.6, 18.0, 41.2)
	place_trio.call(p02, 0.0, 0.0, -32.0, 18.5, Vector3(1.0, 0.0, 0.0), Vector3(0.0, 0.0, 1.0), 1.55, 0.0)
	await _wait_frames(10, 4)
	if await _save_viewport_png(out_dir.path_join("02_r39_plaza_npc_quest_badges.png")):
		saved += 1

	# 03. Open East Twin-Tower Gate & Sweeping 12m East Royal Trade Road + Continental Horizon
	var p03: Vector3 = Vector3(95.5, 9.025, 0.0)
	place_trio.call(p03, 90.0, -90.0, -16.0, 17.0, Vector3(0.0, 0.0, 1.0), Vector3(1.0, 0.0, 0.0), 1.55, 0.0)
	await _wait_frames(10, 4)
	if await _save_viewport_png(out_dir.path_join("03_r39_open_east_gate_road.png")):
		saved += 1

	# 04. East World Gatehouse, Caravan Camp, Orchards, Glowing Ore Node (214,9,9.5) & Open Royal Highway into Distant Mountains!
	var p04: Vector3 = Vector3(198.0, 9.025, 2.5)
	place_trio.call(p04, 90.0, -90.0, -14.5, 18.0, Vector3(0.0, 0.0, 1.0), Vector3(1.0, 0.0, 0.0), 1.55, 0.0)
	await _wait_frames(10, 4)
	if await _save_viewport_png(out_dir.path_join("04_r39_east_world_gate_camp.png")):
		saved += 1

	# 05. Open West Twin-Tower Gate & Sweeping 12m West Emerald Forest Avenue + Ranger Celine
	var p05: Vector3 = Vector3(-95.5, 9.025, 0.0)
	place_trio.call(p05, -90.0, 90.0, -16.0, 17.0, Vector3(0.0, 0.0, -1.0), Vector3(-1.0, 0.0, 0.0), 1.55, 0.0)
	await _wait_frames(10, 4)
	if await _save_viewport_png(out_dir.path_join("05_r39_open_west_gate_avenue.png")):
		saved += 1

	# 06. West World Archway, Lumber Camp, Glowing Herb Node (-214,9,9.5) & Open Woodland Highway into Distant Continent!
	var p06: Vector3 = Vector3(-198.0, 9.025, 2.5)
	place_trio.call(p06, -90.0, 90.0, -14.5, 18.0, Vector3(0.0, 0.0, -1.0), Vector3(-1.0, 0.0, 0.0), 1.55, 0.0)
	await _wait_frames(10, 4)
	if await _save_viewport_png(out_dir.path_join("06_r39_west_world_gate_herbs.png")):
		saved += 1

	# 07. Widened North Mainland Royal Highway + Updated Mainland Zone Label & Enriched North Outskirts Art
	var p07: Vector3 = Vector3(0.0, 9.65, -138.0)
	place_trio.call(p07, 180.0, 0.0, -18.5, 20.5, Vector3(1.0, 0.0, 0.0), Vector3(0.0, 0.0, -1.0), 1.65, 0.0)
	await _wait_frames(10, 4)
	if await _save_viewport_png(out_dir.path_join("07_r39_north_widened_highway.png")):
		saved += 1

	# 08. North World Triumphal Gate (+26m Beyond Cloudcliff Altar -> Open Far-World Highway into Alpine Valley!)
	var p08: Vector3 = Vector3(0.0, 26.025, -472.0)
	place_trio.call(p08, 180.0, 0.0, -14.0, 19.5, Vector3(1.0, 0.0, 0.0), Vector3(0.0, 0.0, -1.0), 1.65, 0.0)
	await _wait_frames(10, 4)
	if await _save_viewport_png(out_dir.path_join("08_r39_north_triumphal_world_gate.png")):
		saved += 1

	# 09. South-Only Harbor Sea Outlet & Enriched South Bay Fishing Village (11m inland clear of cliff, trees & lamp; true camera-right party spread!)
	var p09: Vector3 = Vector3(-55.2, 3.60, 211.8)
	place_trio.call(p09, -142.0, -142.0, -22.0, 15.8, Vector3(-0.788, 0.0, 0.616), Vector3(-0.616, 0.0, -0.788), 1.65, 0.0)
	await _wait_frames(10, 4)
	if await _save_viewport_png(out_dir.path_join("09_r39_south_harbor_outlet_bay.png")):
		saved += 1

	# 10. Bidirectional Shop UI ("出售回收" Sell Tab + One-Click Surplus Clear, clean modal without world HUD bleed-through)
	place_trio.call(p02, 0.0, 0.0, -32.0, 18.5, Vector3(1.0, 0.0, 0.0), Vector3(0.0, 0.0, 1.0), 1.55, 0.0)
	await _wait_frames(4, 2)
	open_town_service("weapon_shop", "霍克锻造工坊")
	if town_services_ui != null and town_services_ui.has_method("set_subtab"):
		town_services_ui.call("set_subtab", "sell")
	await _wait_frames(10, 4)
	if await _save_viewport_png(out_dir.path_join("10_r39_shop_sell_and_equip_ui.png")):
		saved += 1
	close_town_service()
	await _wait_frames(4, 2)

	# 11. [J] Persistent Quest Log Panel (Main + 10 Side Quests, Progress Bars, Rewards, Track Toggle)
	open_growth_menu("quests")
	await _wait_frames(10, 4)
	if await _save_viewport_png(out_dir.path_join("11_r39_quest_log_panel_ui.png")):
		saved += 1

	# 12. Items Panel (F1-F4 Custom Quick-Slot Binding + Source & Sell-Price Badges)
	if growth_menu_ui != null and growth_menu_ui.has_method("open_tab"):
		growth_menu_ui.call("open_tab", "items")
	await _wait_frames(10, 4)
	if await _save_viewport_png(out_dir.path_join("12_r39_items_quickslot_ui.png")):
		saved += 1
	close_growth_menu()

	player_ctrl.set("showcase_freeze_companions", false)
	_suppress_live_combat_triggers = false
	_set_playable_active(false, false)
	print("[R39 SHOWCASE] saved=%d/12 -> %s" % [saved, out_dir])
	get_tree().quit(0 if saved == 12 else 1)
	return 0 if saved == 12 else 1


# ============================================================================
# Mode 2: Strict 1080p RTX 3060 GPU Hard Gates (`real_play_gate_r39_final.json`)
# ============================================================================
func _run_r39_verify_gate() -> int:
	var prev_vsync: DisplayServer.VSyncMode = DisplayServer.VSYNC_ENABLED
	if DisplayServer.get_name() != "headless":
		prev_vsync = DisplayServer.window_get_vsync_mode()
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)

	var deliv_dir: String = _project_root().path_join("deliverables/round39")
	var burst_dir: String = _project_root().path_join("scratch/r39_gate_bursts")
	_ensure_dir(deliv_dir)
	_ensure_dir(deliv_dir.path_join("qa"))
	_ensure_dir(burst_dir)

	player_ctrl.set_scripted_input(false)
	_set_playable_active(true, true)
	if ui_hud != null:
		ui_hud.set_controls_help_expanded(false)

	# 1. Live 1080p Performance Gate (covering Town + East/West/North World Roads + South Bay + Combat)
	_suppress_live_combat_triggers = true
	var g4: Dictionary = await _gate_g4_perf_r39(deliv_dir)
	_release_all_keys()
	print("[R39 GATE PROGRESS] G4=%s avg=%.1f low1=%.1f low01=%.1f" % [
		str(g4.get("pass")),
		float((g4.get("steady_state", {}) as Dictionary).get("avg_fps", 0.0)),
		float((g4.get("steady_state", {}) as Dictionary).get("low_1pct_fps", 0.0)),
		float((g4.get("steady_state", {}) as Dictionary).get("low_01pct_fps", 0.0)),
	])

	# 2. Core World/Shimmer/ZF/Collision/Mip0 Regressions
	var g3: Dictionary = await _gate_g3_anti_shimmer_v2(burst_dir)
	_release_all_keys()
	var g_zf: Dictionary = _gate_zfight_v2()
	var g_col: Dictionary = await _gate_collision_v2()
	var g_dm: Dictionary = _gate_sprite_mip0_and_doors()

	# 3. Dedicated R39 Comprehensive Gate (Anti-Cardboard + Local Shore Rescue + 3 World Roads + 44 Gather + Bidirectional Shops + Persistent Quests)
	_suppress_live_combat_triggers = false
	var g_r39: Dictionary = await _gate_r39_world_and_systems()
	_release_all_keys()
	print("[R39 GATE PROGRESS] G_R39_WORLD_AND_SYSTEMS=%s" % str(g_r39.get("pass")))

	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_vsync_mode(prev_vsync)

	var all_ok: bool = (
		bool(g4.get("pass", false))
		and bool(g3.get("pass", false))
		and bool(g_zf.get("pass", false))
		and bool(g_col.get("pass", false))
		and bool(g_dm.get("pass", false))
		and bool(g_r39.get("pass", false))
	)
	var report: Dictionary = {
		"gate_version": "r39_world_roads_and_full_rpg_v1",
		"timestamp_unix": Time.get_unix_time_from_system(),
		"all_pass": all_ok,
		"g4_real_play_perf": g4,
		"g3_anti_shimmer_v2": g3,
		"g_zfight_v2": g_zf,
		"g_collision_v2": g_col,
		"g_sprite_mip0_and_doors": g_dm,
		"g_r39_world_and_systems": g_r39,
	}
	_write_json(deliv_dir.path_join("real_play_gate_r39_final.json"), report)
	print("[R39 VERIFY_GATE] all_pass=%s -> %s" % [str(all_ok), deliv_dir.path_join("real_play_gate_r39_final.json")])
	get_tree().quit(0 if all_ok else 1)
	return 0 if all_ok else 1


func _gate_g4_perf_r39(deliv_dir: String) -> Dictionary:
	# Pre-warm R39 world roads + combat/chain-attack Vulkan shader pipelines cleanly after cache clear
	if world_roads_builder != null and world_roads_builder.has_method("update_distance_culling"):
		world_roads_builder.call("update_distance_culling", Vector3(0.0, 18.0, 44.5))
	if gather_mgr != null and gather_mgr.has_method("update_distance_culling"):
		gather_mgr.call("update_distance_culling", Vector3(0.0, 18.0, 44.5))
	if combat_engine != null and player_ctrl != null:
		var wb_pos: Vector3 = Vector3(0.0, 2.40, 284.0)
		player_ctrl.call("set_camera_mode", "overhead", true)
		player_ctrl.call("teleport_clean_with_party", wb_pos + Vector3(0.0, 0.0, -3.2), 0.0, 180.0, true)
		if south_bay_builder != null and south_bay_builder.has_method("update_distance_culling"):
			south_bay_builder.call("update_distance_culling", wb_pos)
		await _wait_frames(4, 2)
		combat_engine.start_encounter([{"species_id": "mon_tide_leviathan", "world_monster_id": "tide_leviathan_boss_1", "level": 15, "pos": wb_pos, "is_unique": true}], wb_pos, "tide_leviathan_boss_1")
		await _wait_frames(3, 1)
		combat_engine.trigger_art(0)
		await _wait_frames(4, 1)
		combat_engine.set("_concert_gauge", 300.0)
		combat_engine.trigger_concert_chain_attack()
		await _wait_frames(4, 1)
		if bool(combat_engine.get_combat_hud_snapshot().get("chain_attack_active", false)):
			combat_engine.select_chain_attack_art(0)
		await _wait_frames(4, 1)
		_force_combat_end_quiet()
		if monster_mgr != null and monster_mgr.has_method("restore_all_monsters"):
			monster_mgr.call("restore_all_monsters")
		if rpg_state != null and rpg_state.has_method("full_restore_party"):
			rpg_state.call("full_restore_party")
		player_ctrl.call("teleport_clean_with_party", Vector3(0.0, 18.0, 44.5), 0.0, 0.0, true)
		await _wait_frames(6, 2)
	var base_g4: Dictionary = await _gate_g4_perf_r38(deliv_dir)
	var road_ms: Array[float] = []
	for spot: Array in [
		[Vector3(140.0, 9.06, 0.0), "r39_east_trade_road", KEY_D],
		[Vector3(-140.0, 9.06, 0.0), "r39_west_forest_ave", KEY_A],
		[Vector3(0.0, 26.06, -490.0), "r39_north_world_gate", KEY_W],
	]:
		var wp: Vector3 = spot[0] as Vector3
		player_ctrl.call("teleport_clean_with_party", wp, 0.0, 0.0, true)
		if world_roads_builder != null and world_roads_builder.has_method("update_distance_culling"):
			world_roads_builder.call("update_distance_culling", wp)
		if gather_mgr != null and gather_mgr.has_method("update_distance_culling"):
			gather_mgr.call("update_distance_culling", wp)
		await _wait_frames(12, 4)
		var prev_us: int = Time.get_ticks_usec()
		_send_key(int(spot[2]) as Key, true)
		var ts: int = Time.get_ticks_usec()
		while float(Time.get_ticks_usec() - ts) / 1000000.0 < 1.25:
			await get_tree().process_frame
			var now_us: int = Time.get_ticks_usec()
			road_ms.append(float(now_us - prev_us) / 1000.0)
			prev_us = now_us
		_send_key(int(spot[2]) as Key, false)
	var r_st: Dictionary = _compute_stats(road_ms)
	base_g4["r39_world_roads_perf"] = r_st
	if float(r_st.get("avg_fps", 0.0)) < 60.0 or float(r_st.get("low_1pct_fps", 0.0)) < 50.0:
		base_g4["pass"] = false
	return base_g4


func _gate_r39_world_and_systems() -> Dictionary:
	var checks: Dictionary = {}

	# 1. Anti-cardboard 2.5D relief shader + close-up upright tilt attenuation
	var stair_p: Vector3 = Vector3(0.0, 20.8, 34.8)
	player_ctrl.set_inside_isolated_hall("", "", false)
	player_ctrl.set_camera_mode("overhead", true)
	player_ctrl.snap_player_and_camera(stair_p, 0.0, 12.0, -24.0, 7.6)
	_step_seamless_buildings_and_chests(0.05, true)
	player_ctrl.snap_player_and_camera(stair_p, 0.0, 12.0, -24.0, 7.6)
	await _wait_frames(4, 2)
	var pdiag: Dictionary = player_ctrl.call("get_r39_physics_diagnostics") as Dictionary if player_ctrl.has_method("get_r39_physics_diagnostics") else {}
	var tilt_close_deg: float = float(pdiag.get("cur_tilt_deg", 99.0))
	var close_dist_m: float = float(pdiag.get("cam_dist_m", 99.0))
	var relief_cnt: int = int(pdiag.get("relief_actors_count", 0))
	var mat_info: Dictionary = mats.call("get_r39_material_info") as Dictionary if (mats != null and mats.has_method("get_r39_material_info")) else {}
	print("[R39 GATE CLOSEUP] dist=%.2f tilt_deg=%.2f relief=%d shader_ok=%s" % [close_dist_m, tilt_close_deg, relief_cnt, str(mat_info.get("r39_sprite_shader_ok", false))])
	checks["anti_cardboard_closeup"] = (close_dist_m <= 9.0 and tilt_close_deg <= 5.5 and relief_cnt >= 3 and bool(mat_info.get("r39_sprite_shader_ok", false)))

	# 2. Local Safe Shore Rescue (NEVER teleports back to Center Plaza spot "1"!)
	var harbor_safe_p: Vector3 = Vector3(-13.0, 0.08, 110.0)
	player_ctrl.call("teleport_clean_with_party", harbor_safe_p, 0.0, 180.0, true)
	await _wait_frames(8, 6)
	# Simulate player stepping off into deep water (y = -1.6m)
	player_ctrl.player_body.global_position = Vector3(-13.0, -1.60, 130.0)
	player_ctrl.player_body.velocity = Vector3(0.0, -2.0, 0.0)
	await _wait_frames(6, 4)
	var after_rescue_pos: Vector3 = player_ctrl.player_body.global_position
	var pdiag2: Dictionary = player_ctrl.call("get_r39_physics_diagnostics") as Dictionary if player_ctrl.has_method("get_r39_physics_diagnostics") else {}
	var dist_from_harbor: float = Vector2(after_rescue_pos.x - harbor_safe_p.x, after_rescue_pos.z - harbor_safe_p.z).length()
	var dist_from_center: float = after_rescue_pos.distance_to(Vector3(0.0, 18.0, 44.5))
	checks["local_shore_rescue_no_center_tp"] = (
		int(pdiag2.get("local_rescue_count", 0)) >= 1
		and int(pdiag2.get("center_fall_teleports", 99)) == 0
		and after_rescue_pos.y > -0.5
		and dist_from_harbor <= 28.0
		and dist_from_center > 30.0
	)

	# 3. Three-Side Mainland + East/West/North World Gates Walkable Continuity
	var road_probes: Array = [
		Vector3(90.0, 9.05, 0.0),
		Vector3(165.0, 9.05, 0.0),
		Vector3(230.0, 9.05, 0.0),
		Vector3(-90.0, 9.05, 0.0),
		Vector3(-165.0, 9.05, 0.0),
		Vector3(-230.0, 9.05, 0.0),
		Vector3(0.0, 26.05, -496.0),
		Vector3(0.0, 26.05, -518.0),
	]
	var road_ground_hits: int = 0
	var space: PhysicsDirectSpaceState3D = _world_root.get_world_3d().direct_space_state
	for rp_v: Variant in road_probes:
		var rp: Vector3 = rp_v as Vector3
		var rq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(rp + Vector3(0.0, 2.5, 0.0), rp + Vector3(0.0, -3.5, 0.0), 1 | 2)
		var hit: Dictionary = space.intersect_ray(rq)
		if not hit.is_empty() and absf((hit["position"] as Vector3).y - rp.y) < 1.25:
			road_ground_hits += 1
	var rig_sum: Dictionary = lighting_rig.call("get_lighting_summary") as Dictionary if (lighting_rig != null and lighting_rig.has_method("get_lighting_summary")) else {}
	checks["three_side_world_roads_grounded"] = (road_ground_hits == road_probes.size() and bool(rig_sum.get("r39_south_only_sea_built", false)) and bool(rig_sum.get("r39_continental_plains_built", false)))

	# 4. 44 Gathering Nodes + Live Gather + Respawn
	var gdiag: Dictionary = gather_mgr.call("get_gather_diagnostics") as Dictionary if (gather_mgr != null and gather_mgr.has_method("get_gather_diagnostics")) else {}
	var gather_ok: bool = false
	if gather_mgr != null and gather_mgr.has_method("try_gather") and rpg_state != null:
		var gm_list: Array = gather_mgr.call("get_gather_markers") as Array
		if not gm_list.is_empty():
			var nid0: String = str((gm_list[0] as Dictionary).get("id", ""))
			var gr0: Dictionary = gather_mgr.call("try_gather", nid0, rpg_state) as Dictionary
			var resp_cnt: int = int(gather_mgr.call("respawn_all_nodes"))
			gather_ok = bool(gr0.get("ok", false)) and resp_cnt >= 1
	checks["gather_44_nodes_and_respawn"] = (int(gdiag.get("total", 0)) == 44 and gather_ok)

	# 5. Bidirectional Shops (Caravan + South Bay Stall + Sell + Quick Slots + 36 Chests)
	var econ_ok: bool = false
	if rpg_state != null and rpg_state.has_method("sell_entry"):
		var car_cat: Array = rpg_state.call("get_shop_catalog", "caravan_trader") as Array
		var sb_cat: Array = rpg_state.call("get_shop_catalog", "south_bay_stall") as Array
		var g_before: int = rpg_state.get_gold()
		rpg_state.add_item("item_mat_sea_pearl", 2)
		var sres: Dictionary = rpg_state.call("sell_entry", "item", "item_mat_sea_pearl", 1) as Dictionary
		var qs_ok: bool = bool(rpg_state.call("set_quick_item_slot", 3, "item_wind_tonic"))
		var all_chests: Dictionary = rpg_state.call("get_all_chest_rewards") as Dictionary if rpg_state.has_method("get_all_chest_rewards") else {}
		econ_ok = (car_cat.size() >= 10 and sb_cat.size() >= 10 and bool(sres.get("ok", false)) and rpg_state.get_gold() > g_before and qs_ok and all_chests.size() == 36)
	checks["bidirectional_shops_items_36chests"] = econ_ok

	# 6. Persistent NPC Quest System + 3D NPC Badges + Save/Load Roundtrip
	var quest_ok: bool = false
	var qm_diag: Dictionary = quest_markers.call("refresh_all_markers") as Dictionary if (quest_markers != null and quest_markers.has_method("refresh_all_markers")) else {}
	if rpg_state != null and rpg_state.has_method("accept_quest"):
		var main_st: String = str(rpg_state.call("get_quest_status", "q_main_windbell_journey"))
		var acc_r: Dictionary = rpg_state.call("accept_quest", "q_side_barto_pearls") as Dictionary
		rpg_state.call("record_gather_stat", "sea", "item_mat_sea_pearl", 1)
		rpg_state.call("record_gather_stat", "sea", "item_mat_sea_pearl", 1)
		rpg_state.call("record_gather_stat", "sea", "item_mat_sea_pearl", 1)
		var ready_st: String = str(rpg_state.call("get_quest_status", "q_side_barto_pearls"))
		var turn_r: Dictionary = rpg_state.call("turnin_quest", "q_side_barto_pearls") as Dictionary
		var snap_save: Dictionary = rpg_state.capture_state()
		var loaded_ok: bool = rpg_state.apply_state(snap_save)
		var post_load_st: String = str(rpg_state.call("get_quest_status", "q_side_barto_pearls"))
		quest_ok = (
			main_st in ["active", "ready"]
			and bool(acc_r.get("ok", false))
			and ready_st == "ready"
			and bool(turn_r.get("ok", false))
			and loaded_ok
			and post_load_st == "completed"
			and (int(qm_diag.get("accept", 0)) + int(qm_diag.get("turnin", 0)) + int(qm_diag.get("progress", 0))) >= 4
		)
	checks["persistent_npc_quests_and_badges"] = quest_ok

	# 7. UI Modals (Sell Tab + [J] Quest Log + Dynamic Objective)
	open_town_service("south_bay_stall", "南湾渔村海货珍品摊")
	if town_services_ui != null and town_services_ui.has_method("set_subtab"):
		town_services_ui.call("set_subtab", "sell")
	await _wait_frames(3, 1)
	var sell_ui_open: bool = _is_town_service_open()
	close_town_service()
	open_growth_menu("quests")
	await _wait_frames(3, 1)
	var quest_ui_open: bool = _is_growth_menu_open() and str(growth_menu_ui.call("get_active_tab")) == "quests"
	close_growth_menu()
	var hud_diag: Dictionary = ui_hud.call("get_r39_hud_diagnostics") as Dictionary if (ui_hud != null and ui_hud.has_method("get_r39_hud_diagnostics")) else {}
	checks["ui_sell_questlog_hud_live"] = (sell_ui_open and quest_ui_open and int(hud_diag.get("gather_marker_count", 0)) == 44 and not str(hud_diag.get("objective_text", "")).is_empty())

	var all_pass: bool = true
	for k: String in checks.keys():
		if not bool(checks[k]):
			all_pass = false
			print("[R39 GATE FAIL] check=%s" % k)

	return {
		"pass": all_pass,
		"checks": checks,
		"physics_diag": pdiag2,
		"gather_diag": gdiag,
		"quest_markers_diag": qm_diag,
		"roads_ground_hits": road_ground_hits,
		"roads_ground_total": road_probes.size(),
		"lighting_summary": rig_sum,
		"hud_diag": hud_diag,
	}
