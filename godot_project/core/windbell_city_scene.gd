extends Node3D
class_name WindbellCityScene

## Core Unified Windbell City Main Scene (flattened R33..R40).
## - Restores clean `play` boot flow: loads contract, builds city (batch-before-cull),
##   runs Frame0 shader prewarm, disposes prebind node immediately, and shows HUD + playable controls.
## - Zero RXX inheritance chains, zero `[R39 GATE FAIL]` or gate/capture showcase bloat.
## - Delegates world construction/wiring to `world_bootstrap.gd` and batching/culling to `scene_batching.gd`.

const WorldBootstrapScript = preload("res://core/world_bootstrap.gd")
const SceneBatchingScript = preload("res://core/scene_batching.gd")

const CONTRACT_PATH: String = "res://data/round33/r33_city_contract.json"
const R34_CONTRACT_PATH: String = "res://data/round34/r34_city_contract.json"

const MATS_SCRIPT_PATH: String = "res://core/materials.gd"
const RIG_SCRIPT_PATH: String = "res://core/lighting_rig.gd"
const TERRAIN_SCRIPT_PATH: String = "res://core/world/tiered_terrain_builder.gd"
const HARBOR_SCRIPT_PATH: String = "res://core/world/harbor_market_builder.gd"
const HIGHLANDS_SCRIPT_PATH: String = "res://core/world/highlands_builder.gd"
const SOUTH_BAY_SCRIPT_PATH: String = "res://core/world/south_bay_builder.gd"
const ROADS_SCRIPT_PATH: String = "res://core/world/world_roads_builder.gd"
const CH1_WORLD_SCRIPT_PATH: String = "res://core/ch1_world_builder.gd"
const MID_SCRIPT_PATH: String = "res://core/world/mid_interiors_builder.gd"
const UPPER_SCRIPT_PATH: String = "res://core/world/upper_interiors_builder.gd"
const KIT_SCRIPT_PATH: String = "res://core/world/building_kit_r33.gd"
const GATHER_SCRIPT_PATH: String = "res://core/gather_manager.gd"
const RPG_STATE_SCRIPT_PATH: String = "res://core/rpg_state.gd"
const UI_THEME_SCRIPT_PATH: String = "res://core/ui_theme.gd"
const PLAYER_SCRIPT_PATH: String = "res://core/player_controller.gd"
const HUD_SCRIPT_PATH: String = "res://core/ui_hud.gd"
const INTERACT_SCRIPT_PATH: String = "res://core/interaction_manager.gd"
const MONSTER_SCRIPT_PATH: String = "res://core/monster_manager.gd"
const AUDIO_SCRIPT_PATH: String = "res://core/combat_audio.gd"
const COMBAT_VFX_SCRIPT_PATH: String = "res://core/combat_vfx.gd"
const COMBAT_ENGINE_SCRIPT_PATH: String = "res://core/combat_engine.gd"
const GROWTH_SCRIPT_PATH: String = "res://core/growth_menu_ui.gd"
const SERVICES_SCRIPT_PATH: String = "res://core/town_services_ui.gd"
const QUEST_MARKERS_SCRIPT_PATH: String = "res://core/quest_npc_markers.gd"
const CH1_STORY_SCRIPT_PATH: String = "res://core/ch1_story_controller.gd"
const PartyVisualsHelper := preload("res://core/player_party_visuals.gd")

const R43_ATMO_MODES: Array[String] = ["day", "warm_night", "dawn_mist"]

const R34_SUPPORTED_ANCHOR_KINDS: Array[String] = [
	"tavern_inn_rest", "inn_rest", "tavern", "guild", "guild_lore",
	"chapel_lore", "summit_lore", "chapel_blessing", "cathedral_blessing", "bounty",
]
const R35_CHEST_ITEM_POOL: Array[String] = [
	"item_hi_potion",
	"item_flame_flask",
	"item_pouch_harbor_skewer",
	"item_mat_iron_ore",
	"item_gale_bomb",
	"item_sea_breeze_tea",
	"item_mat_wind_crystal",
	"item_gold_honey_elixir",
	"item_thunder_chime",
	"item_revive_bell",
]
const R35_CHEST_EQ_POOL: Array[String] = [
	"eq_acc_gale_feather",
	"eq_acc_ruby_brooch",
	"eq_wpn_windwatch_sword",
	"eq_off_windwatch_shield",
	"eq_acc_seabreeze_ring",
	"eq_hand_iron_vanguard",
	"eq_feet_steel_sabatons",
	"eq_acc_jade_windbell",
]
const R36_SHADER_PATHS: Array[String] = [
	"res://shaders/round36_battle_cinema/r36_hd2d_battle_sprite.gdshader",
	"res://shaders/round36_battle_cinema/r36_vfx_slash_arc.gdshader",
	"res://shaders/round36_battle_cinema/r36_vfx_energy_nova.gdshader",
	"res://shaders/round36_battle_cinema/r36_vfx_ground_rune.gdshader",
	"res://shaders/round36_battle_cinema/r36_vfx_tether_stream.gdshader",
	"res://shaders/round36_battle_cinema/r36_hd2d_battle_post_grade.gdshader",
]
const R37_HIGHLAND_SPECIES: Array[String] = ["mon_boar", "mon_wind_hawk", "mon_cliff_golem"]
const R38_HERO_KEYS: Array[String] = ["aren", "baron", "lina", "mia"]
const R38_SOUTH_MONSTER_KEYS: Array[String] = ["mon_coral_crab", "mon_tide_jelly", "mon_reef_siren", "mon_tide_leviathan"]

@onready var hero_cam: Camera3D = get_node_or_null("HeroCamera") as Camera3D

var mats: Object = null
var lighting_rig: Node3D = null
var terrain_builder: Node = null
var mid_builder: Node = null
var upper_builder: Node = null
var kit_script: GDScript = null
var player_ctrl: Node = null
var interaction_mgr: Node = null
var ui_hud: CanvasLayer = null
var hud: CanvasLayer = null

var harbor_market_builder: Node = null
var outskirts_builder: Node = null
var south_bay_builder: Node = null
var world_roads_builder: Node = null
var ch1_world_builder: Node = null
var ch1_builder: Node = null
var gather_mgr: Node = null
var monster_mgr: Node = null
var quest_markers: Node = null
var ch1_story_controller: Node = null

var rpg_state: Node = null
var ui_theme: RefCounted = null
var combat_vfx: Node3D = null
var _r41_seal_vfx_timer: float = 0.0
var _r41_last_area_ppos: Vector3 = Vector3(INF, INF, INF)
var _r41_last_door_active: int = -1
var _r41_last_door_text: String = ""
var _r43_last_story_prompt: String = ""
var _r43_atmo_cycle_idx: int = 0
var _r43_last_kai_follower_want: int = -1
var _r43_last_sil_suppressed: int = -1
var _r43_last_beacon_suppressed: int = -1
var combat_engine: Node = null
var combat_audio: Node = null
var growth_menu_ui: CanvasLayer = null
var growth_ui: CanvasLayer = null
var town_services_ui: CanvasLayer = null
var town_ui: CanvasLayer = null

var _bootstrap_helper: RefCounted = null
var _batching_helper: RefCounted = null

var _world_root: Node3D = null
var _exterior_root: Node3D = null
var _actors_root: Node3D = null
var _contract: Dictionary = {}
var _batch_stats: Dictionary = {}

var _buildings: Array[Dictionary] = []
var _buildings_by_id: Dictionary = {}
var _chests: Array[Dictionary] = []
var _chests_by_id: Dictionary = {}
var _chest_owner_by_id: Dictionary = {}
var _harbor_chest_ids: Array[String] = []
var _outskirts_chest_ids: Array[String] = []
var _r37_highlands_chest_ids: Array[String] = []
var _r38_south_bay_chest_ids: Array[String] = []
var _r40_chest_ids: Array[String] = []

var _npc_space_meta: Dictionary = {}
var _all_shop_anchors: Array[Dictionary] = []
var _all_extra_anchors: Array[Dictionary] = []
var _all_spawned_npcs_r34: Array[Dictionary] = []
var _vis_spawned_npcs_r34: Array[Dictionary] = []

var _active_building_id: String = ""
var _active_floor_idx: int = 0
var _active_floor_label: String = ""
var _on_rooftop_id: String = ""
var _last_sync_cam_mode: String = ""
var _near_chest: Dictionary = {}
var _near_monster: Dictionary = {}
var _r39_near_gather: Dictionary = {}

var _mode: String = "play"
var _playable_active: bool = false
var _pressed_keys: Dictionary = {}

var _minimap_vp: SubViewport = null
var _minimap_wrap_ref: Control = null
var _minimap_canvas_ref: Control = null
var _minimap_tex_rect: TextureRect = null
var _minimap_cache_t: float = 0.0
var _minimap_last_pos: Vector3 = Vector3(9999.0, 9999.0, 9999.0)
var _minimap_last_yaw: float = -9999.0
var _outskirts_minimap_tick: float = 0.0
var _last_minimap_outskirts: bool = false
var _last_minimap_vp_bid: String = ""
var _last_minimap_vp_outskirts: bool = false
var _r37_last_minimap_domain: int = -1
var _r38_last_minimap_domain: int = -1
var _r38_south_minimap_tick: float = 0.0
var _r39_last_minimap_domain: int = -1

var _ext_terrain_lights: Array[Dictionary] = []
var _last_step_phys_frame: int = -1
var _shadow_dist_indoor: bool = false
var _attached_skybridge_nodes: Dictionary = {}

var _elapsed_anim_t: float = 0.0
var _step_args_cache: Dictionary = {}
var _last_encounter_info: Dictionary = {}
var _encounter_events_count: int = 0

var _r35_prev_in_combat: bool = false
var _suppress_live_combat_triggers: bool = false
var _running_inherited_g1_gate: bool = false
var _last_combat_result: Dictionary = {}
var _combat_victory_modal_open: bool = false
var _r35_encounter_seq: int = 0
var _r36_cutin_signals_seen: int = 0
var _r36_cinema_state_seen: int = 0
var _r37_campfire_rest_count: int = 0
var _r38_last_bgm_zone: String = ""
var _r38_fine_occluder_count: int = 0
var _r38_south_campfire_rest_count: int = 0
var _r39_visited_gates: Dictionary = {}
var _r39_locked_npc_greeted: Dictionary = {}
var _r39_gather_count: int = 0
var _r39_quest_turnin_count: int = 0
var _r39_cull_accum: float = 0.0
var _r40_cull_accum: float = 0.10
var _r40_last_regen_hud_refresh_t: float = -10.0
var _r40_was_regen_hud_active: bool = false
var _r40_entered_west_mill_notified: bool = false


func _ready() -> void:
	_parse_args()
	_contract = _load_contract()
	DisplayServer.window_set_title(str(_contract.get("title_zh", "晨风镇物语")))

	_build_city()
	await _run_boot_frame0_prewarm()
	_set_playable_active(true, true)

	if _playable_active and ui_hud != null and ui_hud.has_method("show_toast"):
		ui_hud.call("show_toast", "【第四十轮 · 第一章】全员128px比例统一 / 零延迟对话 / 光明大字UI / 脱战自愈 / D1古磨坊遗迹已就绪！", 3.6)

func _parse_args() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--r39-mode="):
			_mode = a.split("=", true, 1)[1].strip_edges()
		elif a.begins_with("--r38-mode="):
			_mode = a.split("=", true, 1)[1].strip_edges()
		elif a.begins_with("--mode="):
			_mode = a.split("=", true, 1)[1].strip_edges()
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--r40-mode="):
			_mode = a.split("=", true, 1)[1].strip_edges()

func _load_contract() -> Dictionary:
	var c: Dictionary = {}
	for cand_p: String in [R34_CONTRACT_PATH, CONTRACT_PATH]:
		var abs_p: String = ProjectSettings.globalize_path(cand_p)
		var raw: String = ""
		if FileAccess.file_exists(abs_p):
			raw = FileAccess.get_file_as_string(abs_p)
		elif FileAccess.file_exists(cand_p):
			raw = FileAccess.get_file_as_string(cand_p)
		if not raw.is_empty():
			var parsed: Variant = JSON.parse_string(raw)
			if parsed is Dictionary:
				c = (parsed as Dictionary).duplicate(true)
				break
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


func _ensure_helpers() -> void:
	if _bootstrap_helper == null:
		_bootstrap_helper = WorldBootstrapScript.new(self)
	if _batching_helper == null:
		_batching_helper = SceneBatchingScript.new(self)

func _inst_script(res_path: String, node_name: String = "") -> Variant:
	_ensure_helpers()
	return _bootstrap_helper._inst_script(res_path, node_name)

func _build_city() -> void:
	_ensure_helpers()
	_bootstrap_helper._build_city()

func _run_boot_frame0_prewarm() -> void:
	_ensure_helpers()
	await _bootstrap_helper._run_boot_frame0_prewarm()

func _index_space_scoped_interactions() -> void:
	_ensure_helpers()
	_bootstrap_helper._index_space_scoped_interactions()

func _connect_combat_engine_signals() -> void:
	_ensure_helpers()
	_bootstrap_helper._connect_combat_engine_signals()

func _prepare_foliage_no_batch(root_node: Node) -> void:
	_ensure_helpers()
	_batching_helper._prepare_foliage_no_batch(root_node)

func _batch_static_foliage_to_multimesh(root_node: Node3D) -> void:
	_ensure_helpers()
	_batching_helper._batch_static_foliage_to_multimesh(root_node)

func _disable_tiny_interior_prop_shadows_in_buildings() -> void:
	_ensure_helpers()
	_batching_helper._disable_tiny_interior_prop_shadows_in_buildings()

func _batch_per_building_cutaway_groups() -> void:
	_ensure_helpers()
	_batching_helper._batch_per_building_cutaway_groups()

func _batch_attached_skybridges() -> void:
	_ensure_helpers()
	_batching_helper._batch_attached_skybridges()

func _enforce_zero_dither_culling(root_node: Node) -> void:
	_ensure_helpers()
	_batching_helper._enforce_zero_dither_culling(root_node)

func _disable_multimesh_interp(root_node: Node) -> void:
	_ensure_helpers()
	_batching_helper._disable_multimesh_interp(root_node)

func _setup_terrain_occlusion_culling() -> void:
	_ensure_helpers()
	_batching_helper._setup_terrain_occlusion_culling()

func _strengthen_actor_contact_shadows(root_node: Node) -> void:
	_ensure_helpers()
	_batching_helper._strengthen_actor_contact_shadows(root_node)

func _init_exterior_light_cache() -> void:
	_ensure_helpers()
	_batching_helper._init_exterior_light_cache()

func _update_exterior_light_culling(cam_pos: Vector3) -> void:
	_ensure_helpers()
	_batching_helper._update_exterior_light_culling(cam_pos)

func _sync_closed_building_interior_and_light_culling(active_bid: String, cur_floor_idx: int, cam_mode: String, cam_pos: Vector3) -> void:
	_ensure_helpers()
	_batching_helper._sync_closed_building_interior_and_light_culling(active_bid, cur_floor_idx, cam_mode, cam_pos)

func _sync_r34_exterior_zone_culling(inside_bid: String, _cur_cm: String, cam_pos: Vector3 = Vector3.ZERO) -> void:
	_ensure_helpers()
	_batching_helper._sync_r34_exterior_zone_culling(inside_bid, _cur_cm, cam_pos)

func _collect_unique_materials(root: Node, seen: Dictionary, out_mats: Array[Material], max_count: int) -> void:
	_ensure_helpers()
	_batching_helper._collect_unique_materials(root, seen, out_mats, max_count)

func _collect_unique_vfx_pipeline_materials(root: Node, out_mats: Array[Material]) -> void:
	_ensure_helpers()
	_batching_helper._collect_unique_vfx_pipeline_materials(root, out_mats)

func _collect_gpu_particle_emitters(root: Node, out_ps: Array[GPUParticles3D]) -> void:
	_ensure_helpers()
	_batching_helper._collect_gpu_particle_emitters(root, out_ps)

func _process(dt: float) -> void:
	_elapsed_anim_t += clampf(dt, 0.0, 0.05)
	var ppos: Vector3 = player_ctrl.player_body.global_position if (player_ctrl != null and player_ctrl.player_body != null) else Vector3.ZERO
	var cam_pos: Vector3 = _get_active_cam_pos(ppos)
	var in_combat: bool = _is_in_combat()
	var story_dlg_busy: bool = _is_story_dialogue_active()
	var modal_busy: bool = (interaction_mgr != null and interaction_mgr.is_modal_busy()) or _is_any_r35_modal_open() or story_dlg_busy

	# Intercept legacy TownShopUI during interactive play so TownServicesUI handles all town shops cleanly
	if not _running_inherited_g1_gate and interaction_mgr != null and interaction_mgr.shop_ui != null and interaction_mgr.shop_ui.is_menu_open():
		var legacy_svc: String = interaction_mgr.shop_ui.get_active_service()
		interaction_mgr.shop_ui.close_menu()
		interaction_mgr.shop_ui.visible = false
		var mapped_r35: String = _map_legacy_service_to_r35(legacy_svc)
		if not mapped_r35.is_empty():
			open_town_service(mapped_r35)
			modal_busy = true

	if in_combat:
		combat_engine.step(dt)
		if ui_hud != null and ui_hud.has_method("update_combat_hud") and combat_engine.is_in_combat():
			ui_hud.call("update_combat_hud", combat_engine.get_combat_hud_snapshot(), _get_active_camera3d())
	else:
		if rpg_state != null:
			rpg_state.tick_pouch_buffs(clampf(dt, 0.0, 0.1))
		if _r41_seal_vfx_timer > 0.0:
			_r41_seal_vfx_timer = maxf(0.0, _r41_seal_vfx_timer - dt)
			if combat_vfx != null:
				combat_vfx.visible = true
				if combat_vfx.has_method("step"):
					combat_vfx.call("step", dt)
				if _r41_seal_vfx_timer <= 0.0:
					combat_vfx.visible = false
		if _r35_prev_in_combat:
			_r35_prev_in_combat = false
			if ui_hud != null and ui_hud.has_method("update_combat_hud"):
				ui_hud.call("update_combat_hud", {"in_combat": false}, _get_active_camera3d())
	if lighting_rig != null and lighting_rig.has_method("sync_hd2d_camera_post_fx"):
		lighting_rig.call("sync_hd2d_camera_post_fx", _get_active_camera3d())

	_sync_r34_exterior_zone_culling(_active_building_id, _get_cam_mode(), cam_pos)
	var zn_hm_p: Node3D = _batching_helper._find_zone_node(["HarborMarket", "R34HarborMarket"])
	var zn_osk_p: Node3D = _batching_helper._find_zone_node(["NorthOutskirts", "R34NorthOutskirts"])
	var zn_sb_p: Node3D = _batching_helper._find_zone_node(["SouthBayArchipelago", "R38SouthBayArchipelago"])
	var zn_rd_p: Node3D = _batching_helper._find_zone_node(["WorldRoads", "R39WorldRoads"])
	var hm_vis: bool = (zn_hm_p == null) or zn_hm_p.visible
	var osk_vis: bool = (zn_osk_p == null) or zn_osk_p.visible
	var sb_vis: bool = (zn_sb_p == null) or zn_sb_p.visible
	var rd_vis: bool = (zn_rd_p == null) or zn_rd_p.visible

	for bld_n: Node in [terrain_builder, harbor_market_builder, outskirts_builder, mid_builder, upper_builder]:
		if bld_n == null or not bld_n.has_method("step_animations"):
			continue
		if bld_n == harbor_market_builder and not hm_vis:
			continue
		if bld_n == outskirts_builder and not osk_vis:
			continue
		var argc: int = int(_step_args_cache.get(bld_n.get_instance_id(), 1))
		if argc >= 2:
			bld_n.call("step_animations", dt, _elapsed_anim_t)
		else:
			bld_n.call("step_animations", dt)

	if _playable_active and monster_mgr != null and monster_mgr.has_method("step"):
		monster_mgr.call("step", dt, _elapsed_anim_t, ppos, modal_busy or in_combat)

	var cull_ref: Vector3 = cam_pos if (hero_cam != null and hero_cam.current) else ppos
	_update_exterior_light_culling(cam_pos)

	var in_outskirts: bool = ppos.z <= -105.0
	if in_outskirts != _last_minimap_outskirts:
		_last_minimap_outskirts = in_outskirts
		_outskirts_minimap_tick = 0.0
		if in_outskirts and ui_hud != null and ui_hud.has_method("set_monster_markers") and monster_mgr != null and monster_mgr.has_method("get_monster_markers"):
			ui_hud.call("set_monster_markers", monster_mgr.call("get_monster_markers"))
		_tick_minimap_viewport_cache(dt, true)
	elif in_outskirts and _playable_active:
		_outskirts_minimap_tick += clampf(dt, 0.0, 0.05)
		if _outskirts_minimap_tick >= 1.5:
			_outskirts_minimap_tick = 0.0
			if ui_hud != null and ui_hud.has_method("set_monster_markers") and monster_mgr != null and monster_mgr.has_method("get_monster_markers"):
				ui_hud.call("set_monster_markers", monster_mgr.call("get_monster_markers"))
			_tick_minimap_viewport_cache(dt, true)
		else:
			_tick_minimap_viewport_cache(dt)
	else:
		_tick_minimap_viewport_cache(dt)

	if interaction_mgr != null:
		if not _all_spawned_npcs_r34.is_empty():
			interaction_mgr.spawned_npcs = _vis_spawned_npcs_r34
		interaction_mgr.update(dt, _playable_active and not in_combat and not _is_any_r35_modal_open() and not story_dlg_busy)
		if not _all_spawned_npcs_r34.is_empty():
			interaction_mgr.spawned_npcs = _all_spawned_npcs_r34
	var mgr_modal_busy: bool = interaction_mgr != null and interaction_mgr.is_modal_busy()
	if story_dlg_busy:
		_sync_input_lock_state()
	_sync_r43_beacon_and_sil_states(story_dlg_busy, modal_busy, in_combat, mgr_modal_busy)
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
	if south_bay_builder != null and sb_vis:
		if south_bay_builder.has_method("step_animations"):
			south_bay_builder.call("step_animations", dt, _elapsed_anim_t)
	if combat_audio != null and combat_audio.has_method("step"):
		combat_audio.call("step", dt)
	_r39_cull_accum += dt
	var do_cull: bool = (not in_combat) and _r39_cull_accum >= 0.20
	if do_cull:
		_r39_cull_accum = 0.0
	if do_cull:
		if osk_vis and outskirts_builder != null and outskirts_builder.has_method("update_distance_culling"):
			outskirts_builder.call("update_distance_culling", cull_ref)
		if sb_vis and south_bay_builder != null and south_bay_builder.has_method("update_distance_culling"):
			south_bay_builder.call("update_distance_culling", cull_ref)

	if not in_combat:
		if world_roads_builder != null and rd_vis:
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

	# Chapter 1 Story Controller step & Kai exploration follower sync
	if _playable_active and ch1_story_controller != null and ch1_story_controller.has_method("step"):
		ch1_story_controller.call("step", dt, ppos)
	_sync_kai_exploration_follower(in_combat)

	var story_prompt: String = ""
	if _playable_active and not in_combat and not modal_busy and ch1_story_controller != null and ch1_story_controller.has_method("get_nearby_story_prompt"):
		story_prompt = str(ch1_story_controller.call("get_nearby_story_prompt", ppos)).strip_edges()
	if not story_prompt.is_empty():
		_r43_last_story_prompt = story_prompt
		if ui_hud != null and ui_hud.has_method("show_interact_prompt"):
			ui_hud.call("show_interact_prompt", story_prompt)
	elif not _r43_last_story_prompt.is_empty():
		_r43_last_story_prompt = ""
		if _near_chest.is_empty() and _near_monster.is_empty() and _r39_near_gather.is_empty():
			if ui_hud != null and ui_hud.has_method("hide_interact_prompt"):
				ui_hud.call("hide_interact_prompt")

	# Nearest gather prompt (only shown when no closer chest/monster/story/modal is active)
	_r39_near_gather = {}
	if _playable_active and not _is_in_combat() and not modal_busy and story_prompt.is_empty() and _near_chest.is_empty() and _near_monster.is_empty():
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

	# Fix #4 Live Out-of-Combat Auto-Recovery (Xenoblade-style fast regen to 100%)
	if _playable_active and rpg_state != null and rpg_state.has_method("step_out_of_combat_recovery"):
		var regen_snap: Dictionary = rpg_state.call("step_out_of_combat_recovery", dt, in_combat) as Dictionary
		var is_rec: bool = bool(regen_snap.get("recovering", false))
		var just_done: bool = bool(regen_snap.get("just_completed", false))
		var regen_ui_dirty: bool = is_rec or just_done or _r40_was_regen_hud_active
		_r40_was_regen_hud_active = is_rec or just_done
		if regen_ui_dirty and ui_hud != null and ui_hud.has_method("update_out_of_combat_regen_hud"):
			ui_hud.call("update_out_of_combat_regen_hud", regen_snap)
		var healed_tot: int = int(regen_snap.get("healed_total", 0))
		if just_done or (healed_tot > 0 and (_elapsed_anim_t - _r40_last_regen_hud_refresh_t) >= 0.20):
			_r40_last_regen_hud_refresh_t = _elapsed_anim_t
			if ui_hud != null and ui_hud.has_method("refresh_party_stats"):
				ui_hud.call("refresh_party_stats")

	# Chapter 1 World Builder animations + distance culling
	_r40_cull_accum += dt
	var do_cull_r40: bool = (not in_combat) and _r40_cull_accum >= 0.20
	if do_cull_r40:
		_r40_cull_accum = 0.0
	cull_ref = _get_active_cam_pos(ppos) if (hero_cam != null and hero_cam.current) else ppos

	if not in_combat and ch1_world_builder != null:
		if ch1_world_builder.has_method("step_animations"):
			ch1_world_builder.call("step_animations", dt, _elapsed_anim_t)
		if do_cull_r40 and ch1_world_builder.has_method("update_distance_culling"):
			ch1_world_builder.call("update_distance_culling", cull_ref)

	# Auto-discover West Mill & East Gate waystones when walking nearby
	if _playable_active and rpg_state != null and rpg_state.has_method("discover_waystone"):
		if ppos.x >= 106.0 and absf(ppos.z) <= 18.0:
			rpg_state.call("discover_waystone", "waystone_east_gate")
		if ppos.x <= -246.0 and absf(ppos.z) <= 28.0:
			rpg_state.call("discover_waystone", "waystone_west_mill")
			if not _r40_entered_west_mill_notified:
				_r40_entered_west_mill_notified = true
				if rpg_state.has_method("notify_quest_event"):
					rpg_state.call("notify_quest_event", "visit_zone", "zone_west_old_mill", 1)

func _input(event: InputEvent) -> void:
	if _is_story_dialogue_active():
		var vp_st: Viewport = get_viewport()
		if event is InputEventMouseButton:
			var mb_st: InputEventMouseButton = event as InputEventMouseButton
			if mb_st.pressed and mb_st.button_index == MOUSE_BUTTON_LEFT:
				var choice_open: bool = ui_hud != null and ui_hud.has_method("is_choice_menu_open") and bool(ui_hud.call("is_choice_menu_open"))
				if choice_open:
					return
				var dlg_wrap_v: Variant = ui_hud.get("_dlg_wrap") if ui_hud != null else null
				var in_dlg: bool = true
				if dlg_wrap_v is Control and (dlg_wrap_v as Control).visible:
					in_dlg = (dlg_wrap_v as Control).get_global_rect().has_point(mb_st.position)
				if in_dlg and ch1_story_controller != null and ch1_story_controller.has_method("handle_story_input"):
					ch1_story_controller.call("handle_story_input", KEY_E)
				if vp_st != null:
					vp_st.set_input_as_handled()
				return
			return
		if event is InputEventKey:
			var ke_st: InputEventKey = event as InputEventKey
			if ke_st.pressed and not ke_st.echo:
				var kc_st: Key = ke_st.physical_keycode if ke_st.physical_keycode != KEY_NONE else ke_st.keycode
				if kc_st in [KEY_1, KEY_2, KEY_3, KEY_UP, KEY_DOWN, KEY_W, KEY_S, KEY_E, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE]:
					if ch1_story_controller != null and ch1_story_controller.has_method("handle_story_input"):
						ch1_story_controller.call("handle_story_input", kc_st)
				if vp_st != null:
					vp_st.set_input_as_handled()
			return
		return

	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if ke.pressed and not ke.echo:
			var kc: Key = ke.physical_keycode if ke.physical_keycode != KEY_NONE else ke.keycode
			if kc == KEY_F and _playable_active and not _is_in_combat() and not _combat_victory_modal_open and not _is_any_r35_modal_open():
				if interaction_mgr == null or not interaction_mgr.is_modal_busy():
					_on_r40_fast_travel_menu_requested()
					var vp: Viewport = get_viewport()
					if vp != null:
						vp.set_input_as_handled()
					return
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
	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if ke.pressed and not ke.echo:
			var kc: Key = ke.physical_keycode if ke.physical_keycode != KEY_NONE else ke.keycode
			var vp: Viewport = get_viewport()
			# [Esc] manual combat retreat (outside chain attack & modals)
			if kc == KEY_ESCAPE and _playable_active and _is_in_combat() and not _combat_victory_modal_open:
				var snap: Dictionary = combat_engine.get_combat_hud_snapshot() if combat_engine != null else {}
				if not bool(snap.get("chain_attack_active", false)):
					_on_r38_retreat_requested()
					if vp != null:
						vp.set_input_as_handled()
					return
			# [M] quick audio mute toggle when no modal menu is open
			if kc == KEY_M and _playable_active and not _combat_victory_modal_open and not _is_growth_menu_open() and not _is_town_service_open():
				if interaction_mgr == null or not interaction_mgr.is_modal_busy():
					_on_r38_audio_mute_toggled()
					if vp != null:
						vp.set_input_as_handled()
					return
			# [F7] cycle Chapter 1 atmosphere (day / warm_night / dawn_mist)
			if kc == KEY_F7 and _playable_active and not _is_in_combat() and not _combat_victory_modal_open and not _is_any_r35_modal_open():
				if interaction_mgr == null or not interaction_mgr.is_modal_busy():
					_cycle_r43_story_atmosphere()
					if vp != null:
						vp.set_input_as_handled()
					return
			# [F8] toggle HD-2D post-processing (DoF + Color LUT + Warm Haze + Sunbeams)
			if kc == KEY_F8 and lighting_rig != null and lighting_rig.has_method("toggle_hd2d_post_fx"):
				var fx_on: bool = bool(lighting_rig.call("toggle_hd2d_post_fx", _get_active_camera3d()))
				if ui_hud != null and ui_hud.has_method("show_toast"):
					ui_hud.call("show_toast", "HD-2D 视觉增强：%s（F8 切换）" % ("开启" if fx_on else "关闭"), 2.2)
				if vp != null:
					vp.set_input_as_handled()
				return
	if not (event is InputEventKey):
		return
	var ke: InputEventKey = event as InputEventKey
	if not ke.pressed or ke.echo:
		return
	var kc: Key = ke.physical_keycode if ke.physical_keycode != KEY_NONE else ke.keycode
	var vp: Viewport = get_viewport()

	# 1. Victory/Defeat modal intercept
	if _combat_victory_modal_open:
		if kc in [KEY_E, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE]:
			_dismiss_victory_modal()
		if vp != null:
			vp.set_input_as_handled()
		return

	# 2. Growth Menu / Town Services modal intercept (blocks background 5..0 / V / I / U while letting 1..4 / Q / E / Esc work in Growth Menu)
	if _is_growth_menu_open():
		if kc in [KEY_TAB, KEY_M]:
			close_growth_menu()
			if vp != null:
				vp.set_input_as_handled()
			return
		if kc == KEY_B and growth_menu_ui != null and growth_menu_ui.has_method("get_active_tab") and str(growth_menu_ui.call("get_active_tab")) == "items":
			close_growth_menu()
			if vp != null:
				vp.set_input_as_handled()
			return
		if kc in [KEY_5, KEY_6, KEY_7, KEY_8, KEY_9, KEY_0, KEY_V, KEY_I, KEY_U, KEY_BACKSPACE, KEY_R, KEY_F1, KEY_F2, KEY_F3, KEY_F4]:
			if vp != null:
				vp.set_input_as_handled()
			return
		return

	if _is_town_service_open():
		if kc in [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9, KEY_0, KEY_V, KEY_I, KEY_U, KEY_BACKSPACE, KEY_R, KEY_TAB, KEY_M, KEY_B, KEY_F1, KEY_F2, KEY_F3, KEY_F4]:
			if vp != null:
				vp.set_input_as_handled()
			return
		return

	# 3. Legacy dialogue / elevator busy block
	if interaction_mgr != null and interaction_mgr.is_modal_busy():
		if kc in [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9, KEY_0, KEY_V, KEY_I, KEY_U, KEY_R, KEY_TAB, KEY_M, KEY_B, KEY_F1, KEY_F2, KEY_F3, KEY_F4]:
			if vp != null:
				vp.set_input_as_handled()
		return

	if not _playable_active:
		return

	# 4. Live Combat Controls (NON-FORCED camera — [V] passes through cleanly!)
	if _is_in_combat():
		var snap: Dictionary = combat_engine.get_combat_hud_snapshot()
		var in_chain: bool = bool(snap.get("chain_attack_active", false))
		if in_chain:
			match kc:
				KEY_J:
					combat_engine.select_chain_attack_art(0)
				KEY_K:
					combat_engine.select_chain_attack_art(1)
				KEY_L:
					combat_engine.select_chain_attack_art(2)
				KEY_U:
					combat_engine.select_chain_attack_art(3)
				KEY_I:
					combat_engine.select_chain_attack_art(4)
			if vp != null:
				vp.set_input_as_handled()
			return

		match kc:
			KEY_J:
				combat_engine.trigger_art(0)
				if vp != null:
					vp.set_input_as_handled()
			KEY_K:
				combat_engine.trigger_art(1)
				if vp != null:
					vp.set_input_as_handled()
			KEY_L:
				combat_engine.trigger_art(2)
				if vp != null:
					vp.set_input_as_handled()
			KEY_U:
				combat_engine.trigger_art(3)
				if vp != null:
					vp.set_input_as_handled()
			KEY_I:
				combat_engine.trigger_art(4)
				if vp != null:
					vp.set_input_as_handled()
			KEY_SPACE:
				combat_engine.trigger_dodge()
				if vp != null:
					vp.set_input_as_handled()
			KEY_F:
				if combat_engine.has_method("trigger_guard"):
					combat_engine.call("trigger_guard")
				if vp != null:
					vp.set_input_as_handled()
			KEY_Q:
				combat_engine.trigger_concert_chain_attack()
				if vp != null:
					vp.set_input_as_handled()
			KEY_Z:
				_trigger_assist_smart(1)
				if vp != null:
					vp.set_input_as_handled()
			KEY_X:
				_trigger_assist_smart(2)
				if vp != null:
					vp.set_input_as_handled()
			KEY_5:
				combat_engine.use_combat_quick_item(0)
				if vp != null:
					vp.set_input_as_handled()
			KEY_6:
				combat_engine.use_combat_quick_item(1)
				if vp != null:
					vp.set_input_as_handled()
			KEY_7:
				combat_engine.use_combat_quick_item(2)
				if vp != null:
					vp.set_input_as_handled()
			KEY_8:
				combat_engine.use_combat_quick_item(3)
				if vp != null:
					vp.set_input_as_handled()
			KEY_1:
				combat_engine.switch_leader_slot(0)
				if vp != null:
					vp.set_input_as_handled()
			KEY_2:
				combat_engine.switch_leader_slot(1)
				if vp != null:
					vp.set_input_as_handled()
			KEY_3:
				combat_engine.switch_leader_slot(2)
				if vp != null:
					vp.set_input_as_handled()
			KEY_TAB:
				combat_engine.cycle_target()
				if vp != null:
					vp.set_input_as_handled()
			KEY_4, KEY_9, KEY_0, KEY_R, KEY_B, KEY_M, KEY_E, KEY_BACKSPACE, KEY_F1, KEY_F2, KEY_F3, KEY_F4:
				if vp != null:
					vp.set_input_as_handled()
		return

	# 5. Exploration Hotkeys (only when NOT in combat & NOT in menu)
	match kc:
		KEY_TAB, KEY_M:
			open_growth_menu("overview")
			if vp != null:
				vp.set_input_as_handled()
		KEY_B:
			open_growth_menu("items")
			if vp != null:
				vp.set_input_as_handled()
		KEY_F1:
			_use_field_quick_item(0)
			if vp != null:
				vp.set_input_as_handled()
		KEY_F2:
			_use_field_quick_item(1)
			if vp != null:
				vp.set_input_as_handled()
		KEY_F3:
			_use_field_quick_item(2)
			if vp != null:
				vp.set_input_as_handled()
		KEY_F4:
			_use_field_quick_item(3)
			if vp != null:
				vp.set_input_as_handled()
		KEY_R:
			if not _suppress_live_combat_triggers and monster_mgr != null and monster_mgr.has_method("get_nearby_lockable_monster") and player_ctrl != null and player_ctrl.player_body != null:
				var ppos: Vector3 = player_ctrl.player_body.global_position
				var lock_m_v: Variant = monster_mgr.call("get_nearby_lockable_monster", ppos, 14.0)
				if lock_m_v is Dictionary and not (lock_m_v as Dictionary).is_empty():
					var lock_m: Dictionary = lock_m_v as Dictionary
					if _start_combat_from_info(lock_m):
						if vp != null:
							vp.set_input_as_handled()

func _on_scene_interact_pressed() -> void:
	if _combat_victory_modal_open:
		_dismiss_victory_modal()
		return
	if not _playable_active or _is_in_combat() or _is_any_r35_modal_open():
		return
	if _is_story_dialogue_active():
		if ch1_story_controller != null and ch1_story_controller.has_method("handle_story_input"):
			ch1_story_controller.call("handle_story_input", KEY_E)
		return
	if interaction_mgr != null:
		if interaction_mgr.has_method("is_sequence_active") and bool(interaction_mgr.call("is_sequence_active")):
			if interaction_mgr.has_method("request_advance_from_input"):
				interaction_mgr.call("request_advance_from_input", "scene_interact")
			return
		elif bool(interaction_mgr.get("_seq_active")):
			if interaction_mgr.has_method("request_advance_from_input"):
				interaction_mgr.call("request_advance_from_input", "scene_interact")
			return
	if interaction_mgr != null:
		if ui_hud != null and ui_hud.has_method("is_dialogue_visible") and bool(ui_hud.call("is_dialogue_visible")):
			if ui_hud.has_method("advance_resident_dialogue"):
				ui_hud.call("advance_resident_dialogue")
			elif ui_hud.has_method("hide_dialogue"):
				ui_hud.call("hide_dialogue")
			return
		if interaction_mgr.is_modal_busy():
			return

	var ppos: Vector3 = player_ctrl.player_body.global_position if (player_ctrl != null and player_ctrl.player_body != null) else Vector3.ZERO
	if ch1_story_controller != null and ch1_story_controller.has_method("try_interact_near_player"):
		if bool(ch1_story_controller.call("try_interact_near_player", ppos)):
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

	if not _near_monster.is_empty() and monster_mgr != null and monster_mgr.has_method("trigger_outskirts_encounter"):
		var mid: String = str(_near_monster.get("id", ""))
		if not mid.is_empty():
			monster_mgr.call("trigger_outskirts_encounter", mid, "interact")
			return

	if _try_intercept_r35_town_service_prompt():
		return

	if interaction_mgr != null:
		_call_mgr_interact_with_visible_npcs()

func _try_intercept_r35_town_service_prompt() -> bool:
	if interaction_mgr == null:
		return false
	var prompt_v: Variant = interaction_mgr.get("_active_prompt")
	if not (prompt_v is Dictionary):
		return false
	var prompt: Dictionary = prompt_v as Dictionary
	if prompt.is_empty():
		return false
	var kind: String = str(prompt.get("kind", ""))
	var pid: String = str(prompt.get("id", ""))
	var data: Dictionary = prompt.get("data", {}) as Dictionary
	var orig_kind: String = str(data.get("r34_kind", kind))

	# 1. D1 Ancient Organ Relief Stele (Wind Seal Inscription)
	if pid == "r40_orph_organ_relief" or orig_kind == "landmark" or orig_kind == "organ_relief":
		_show_r39_npc_dialogue("艾伦 · 古碑拓文", "aren", [
			"石碑顶部残留着古老风篆铭文，五道雕风音管正对着共鸣核心槽！",
			"有人用粗劣的铜质汲风管硬生生凿进了音管接口，强行抽取这片遗迹沉睡的风脉！",
			"难怪周遭的苔痕机关都狂躁起来——先停下那台失控汲风魔像，别让先民竖琴碑继续蒙尘！",
		])
		if rpg_state != null:
			if rpg_state.has_method("inspect_landmark"):
				rpg_state.call("inspect_landmark", "r40_orph_organ_relief")
			elif rpg_state.has_method("notify_quest_event"):
				rpg_state.call("notify_quest_event", "inspect_landmark", "r40_orph_organ_relief", 1)
			_push_r39_markers_to_hud()
		if ui_hud != null and ui_hud.has_method("show_toast"):
			ui_hud.call("show_toast", "已拓印【五管风琴古碑】：主线任务线索更新！", 3.0)
		return true

	# 2. East Road / West Old Mill Campfires -> Free full heal + Gather respawn + Inn/Campfire UI
	if pid == "r40_east_campfire" or pid == "r40_west_campfire" or orig_kind == "camp_rest":
		if rpg_state != null and rpg_state.has_method("full_restore_party"):
			rpg_state.call("full_restore_party")
		if gather_mgr != null and gather_mgr.has_method("respawn_all_nodes"):
			gather_mgr.call("respawn_all_nodes")
		if ui_hud != null and ui_hud.has_method("refresh_party_stats"):
			ui_hud.call("refresh_party_stats")
		var camp_title: String = "东境大道篝火 · 宿营整备" if pid == "r40_east_campfire" else "古磨坊遗迹营地 · 宿营整备"
		open_town_service("inn_rest", camp_title)
		if ui_hud != null and ui_hud.has_method("show_toast"):
			ui_hud.call("show_toast", "营地篝火驱散疲惫：全队状态恢复至全满，周边采集点已刷新！", 3.0)
		return true

	# 3. East Gate / West Old Mill Waystones -> Discover + Open Waystone Fast-Travel Tab
	if pid == "waystone_east_gate" or pid == "waystone_west_mill" or orig_kind == "waystone":
		if rpg_state != null and rpg_state.has_method("discover_waystone"):
			rpg_state.call("discover_waystone", pid)
		open_growth_menu("party_save")
		if ui_hud != null and ui_hud.has_method("show_toast"):
			ui_hud.call("show_toast", "风脉传送石已激活：可立即前往任意已解锁据点！", 2.6)
		return true

	# 4. NPC Talk Event (AFTER Morris & Mia's locked 8 first-greeting lines are respected!)
	if kind == "npc" and rpg_state != null:
		var ckey: String = str(data.get("char_key", ""))
		var npc_id: String = pid if not pid.is_empty() else str(data.get("id", ""))
		var is_locked_hero_npc: bool = (npc_id == "morris" or ckey == "morris" or npc_id == "mia" or ckey == "mia")
		if not is_locked_hero_npc or bool(_r39_locked_npc_greeted.get(npc_id, false)):
			if rpg_state.has_method("notify_quest_event"):
				rpg_state.call("notify_quest_event", "talk_npc", npc_id, 1)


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
				var npc_body_t: CharacterBody3D = data.get("body", null) as CharacterBody3D
				if npc_body_t != null and is_instance_valid(npc_body_t) and interaction_mgr != null and interaction_mgr.has_method("ensure_dialogue_standoff"):
					interaction_mgr.call("ensure_dialogue_standoff", npc_body_t.global_position, 1.80, 1.86)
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
				var npc_body_a: CharacterBody3D = data.get("body", null) as CharacterBody3D
				if npc_body_a != null and is_instance_valid(npc_body_a) and interaction_mgr != null and interaction_mgr.has_method("ensure_dialogue_standoff"):
					interaction_mgr.call("ensure_dialogue_standoff", npc_body_a.global_position, 1.80, 1.86)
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


	if pid == "south_bay_campfire_rest":
		_rest_at_south_bay_campfire()
		return true
	if pid == "highlands_campfire_rest" or kind == "camp_rest":
		_rest_at_highlands_campfire()
		return true
	if kind == "npc":
		var ckey: String = str(data.get("char_key", ""))
		# Preserve Morris [1,0,2,1] and Mia [1,0,2,3] locked 8 lines strictly!
		if ckey == "morris" or pid == "morris" or ckey == "mia" or pid == "mia":
			return false
		if ckey == "hawk" or str(data.get("service", "")) == "weapon_shop":
			open_town_service("weapon_shop", "霍克锻造工坊")
			return true
		if str(data.get("shop_id", "")) == "harbor_market":
			open_town_service("harbor_market", "海港拱廊大市集")
			return true
		if str(data.get("service", "")) == "item_shop":
			open_town_service("item_shop", "星露道具与炼金馆")
			return true
		if ckey == "marta" or str(data.get("service", "")) == "inn_rest":
			open_town_service("inn_rest", "晨风旅馆与大酒馆")
			return true
		if str(data.get("service", "")) == "guild_bounties":
			open_town_service("guild_bounties", "冒险者总行会")
			return true
		return false

	if kind == "shop":
		if pid == "mia_bakery" and not bool(interaction_mgr.get("_mia_greeted_once")):
			# First visit triggers Mia's locked 4 original lines [1,0,2,3]!
			return false
		var svc: String = str(data.get("service", ""))
		var mapped: String = _map_legacy_service_to_r35(svc, pid)
		if not mapped.is_empty():
			open_town_service(mapped, str(data.get("name", "")))
			return true
		return false

	if kind in R34_SUPPORTED_ANCHOR_KINDS:
		var r34_k: String = str(data.get("r34_kind", kind))
		var mapped_e: String = _map_legacy_service_to_r35(r34_k, pid)
		if not mapped_e.is_empty():
			open_town_service(mapped_e, str(data.get("name", "")))
			return true
	return false

func _on_r35_combat_ended_base(result: Dictionary) -> void:
	_r35_prev_in_combat = false
	if combat_vfx != null and _r41_seal_vfx_timer <= 0.0:
		combat_vfx.visible = false
	_last_combat_result = result.duplicate(true)
	var outcome: String = str(result.get("outcome", "victory"))
	var src_mid: String = str(result.get("source_monster_id", ""))

	if outcome == "victory":
		if not src_mid.is_empty() and monster_mgr != null:
			if monster_mgr.has_method("mark_monster_defeated"):
				monster_mgr.call("mark_monster_defeated", src_mid, 120.0)
			if ui_hud != null and ui_hud.has_method("set_monster_markers") and monster_mgr.has_method("get_monster_markers"):
				ui_hud.call("set_monster_markers", monster_mgr.call("get_monster_markers"))
		if "ruin_knight" in src_mid and town_services_ui != null and town_services_ui.has_method("record_bounty_progress"):
			town_services_ui.call("record_bounty_progress", "ruin_knight_defeated", 1)

	_combat_victory_modal_open = false
	if ui_hud != null:
		if ui_hud.has_method("clear_combat_callouts"):
			ui_hud.call("clear_combat_callouts")
		if ui_hud.has_method("update_combat_hud"):
			ui_hud.call("update_combat_hud", {"in_combat": false}, _get_active_camera3d())
		if ui_hud.has_method("refresh_party_stats"):
			ui_hud.call("refresh_party_stats")
		if ui_hud.has_method("show_victory_modal"):
			ui_hud.call("show_victory_modal", result)
	_sync_input_lock_state()

func _on_r35_combat_ended(result: Dictionary) -> void:
	_on_r35_combat_ended_base(result)
	var outcome: String = str(result.get("outcome", ""))
	var src_mid: String = str(result.get("source_monster_id", ""))
	if outcome == "victory" and "cliff_golem" in src_mid and ui_hud != null and ui_hud.has_method("show_toast"):
		ui_hud.call("show_toast", "讨伐云崖圣坛镇守者【云崖磐岩巨像 Lv.13】成功！", 3.2)
	if outcome == "escape":
		var reason_zh: String = str(result.get("reason", "已脱离战斗，敌人放弃追击"))
		if ui_hud != null and ui_hud.has_method("show_toast"):
			ui_hud.call("show_toast", reason_zh, 2.8)
		_r38_last_bgm_zone = ""
	elif outcome == "victory" and "leviathan" in src_mid and ui_hud != null and ui_hud.has_method("show_toast"):
		ui_hud.call("show_toast", "讨伐深礁圣殿霸主【深渊潮汐巨兽·阿奎拉 Lv.15】成功！", 3.4)
	if str(result.get("outcome", "")) == "victory" and rpg_state != null and rpg_state.has_method("record_monster_defeated"):
		var enemies_v: Variant = result.get("defeated_species", [])
		var recorded_any: bool = false
		if enemies_v is Array and not (enemies_v as Array).is_empty():
			for sp_v: Variant in (enemies_v as Array):
				rpg_state.call("record_monster_defeated", str(sp_v), 1)
				recorded_any = true
		if not recorded_any:
			src_mid = str(result.get("source_monster_id", ""))
			var guess_sp: String = _guess_species_from_world_id(src_mid)
			rpg_state.call("record_monster_defeated", guess_sp, 1)
	if rpg_state != null:
		if rpg_state.has_method("ensure_post_combat_revive"):
			rpg_state.call("ensure_post_combat_revive", 0.35)
		if ui_hud != null and ui_hud.has_method("refresh_party_stats"):
			ui_hud.call("refresh_party_stats")

	if str(result.get("outcome", "")) == "victory" and rpg_state != null:
		var def_list: Variant = result.get("defeated_species", [])
		src_mid = str(result.get("source_monster_id", "")).to_lower()
		var siphon_killed: bool = ("siphon_golem" in src_mid)
		if not siphon_killed and def_list is Array:
			for sp_v: Variant in (def_list as Array):
				if str(sp_v) == "mon_siphon_golem":
					siphon_killed = true
					break
		var defer_awakening: bool = (
			ch1_story_controller != null
			and ch1_story_controller.has_method("is_deferring_golem_awakening")
			and bool(ch1_story_controller.call("is_deferring_golem_awakening"))
		)
		if (not defer_awakening) and siphon_killed and rpg_state.has_method("get_wind_seal_stage") and int(rpg_state.call("get_wind_seal_stage")) < 1:
			if rpg_state.has_method("unlock_wind_seal_stage"):
				rpg_state.call("unlock_wind_seal_stage", 1)
		_push_r39_markers_to_hud()

	if ch1_story_controller != null and ch1_story_controller.has_method("on_combat_ended"):
		var story_enemy_ids: Array = []
		var def_sp_v: Variant = result.get("defeated_species", [])
		if def_sp_v is Array:
			for sp_it: Variant in (def_sp_v as Array):
				story_enemy_ids.append(str(sp_it))
		if not src_mid.is_empty() and not story_enemy_ids.has(src_mid):
			story_enemy_ids.append(src_mid)
		ch1_story_controller.call("on_combat_ended", outcome == "victory", story_enemy_ids)

	_sync_kai_exploration_follower(_is_in_combat())
	if quest_markers != null and quest_markers.has_method("refresh_all_markers"):
		quest_markers.call("refresh_all_markers")

func _on_monster_encounter_triggered(info: Dictionary) -> void:
	# MonsterManager handles resident dialogue / proximity toast + recoil;
	# scene tracks event cleanly without double-opening modal dialogue.
	_last_encounter_info = info.duplicate(true)
	_encounter_events_count += 1
	if _suppress_live_combat_triggers or _is_in_combat() or _is_any_r35_modal_open():
		return
	if _mode == "capture_showcase" or _mode == "verify_gate":
		# Only start when not inside unrelated capture/gate setups; explicit live starts call _start_combat_from_info directly too
		pass
	_start_combat_from_info(info)

func open_growth_menu(tab_id: String = "overview") -> void:
	if growth_menu_ui == null:
		return
	if ui_hud != null and ui_hud.has_method("hide_victory_modal"):
		ui_hud.call("hide_victory_modal")
	if _is_town_service_open() and town_services_ui != null and town_services_ui.has_method("close_service"):
		town_services_ui.call("close_service")
		town_services_ui.set_process(false)
	if player_ctrl != null and player_ctrl.has_method("set_input_locked"):
		player_ctrl.call("set_input_locked", true)
	growth_menu_ui.set_process(true)
	if growth_menu_ui.has_method("open_tab"):
		growth_menu_ui.call("open_tab", tab_id)
	if ui_hud != null and _is_growth_menu_open():
		ui_hud.set_hud_visible(false)

func close_growth_menu() -> void:
	if growth_menu_ui != null and growth_menu_ui.has_method("close_menu"):
		growth_menu_ui.call("close_menu")
	if growth_menu_ui != null:
		growth_menu_ui.set_process(false)
	_sync_input_lock_state()
	if ui_hud != null and not _is_any_r35_modal_open():
		ui_hud.set_hud_visible(true)

func open_town_service(service_id: String, title_zh: String = "") -> void:
	if town_services_ui == null:
		return
	if ui_hud != null and ui_hud.has_method("hide_victory_modal"):
		ui_hud.call("hide_victory_modal")
	if _is_growth_menu_open() and growth_menu_ui != null and growth_menu_ui.has_method("close_menu"):
		growth_menu_ui.call("close_menu")
		growth_menu_ui.set_process(false)
	if player_ctrl != null and player_ctrl.has_method("set_input_locked"):
		player_ctrl.call("set_input_locked", true)
	town_services_ui.set_process(true)
	if town_services_ui.has_method("open_service"):
		town_services_ui.call("open_service", service_id, title_zh)
	if ui_hud != null and _is_town_service_open():
		ui_hud.set_hud_visible(false)

func close_town_service() -> void:
	if town_services_ui != null and town_services_ui.has_method("close_service"):
		town_services_ui.call("close_service")
	if town_services_ui != null:
		town_services_ui.set_process(false)
	_sync_input_lock_state()
	if ui_hud != null and not _is_any_r35_modal_open():
		ui_hud.set_hud_visible(true)

func _on_r35_modal_closed() -> void:
	if growth_menu_ui != null and not _is_growth_menu_open():
		growth_menu_ui.set_process(false)
	if town_services_ui != null and not _is_town_service_open():
		town_services_ui.set_process(false)
	_sync_input_lock_state()
	if ui_hud != null and ui_hud.has_method("refresh_party_stats"):
		ui_hud.call("refresh_party_stats")
	if ui_hud != null and not _is_any_r35_modal_open():
		ui_hud.set_hud_visible(true)

func _rest_at_south_bay_campfire() -> void:
	_r38_south_campfire_rest_count += 1
	if rpg_state != null:
		rpg_state.full_restore_party()
	var gs: Node = get_node_or_null("/root/GameState")
	if gs != null and gs.has_method("rest_at_inn"):
		gs.call("rest_at_inn", 0)
	if ui_hud != null:
		if ui_hud.has_method("refresh_party_stats"):
			ui_hud.call("refresh_party_stats")
		if ui_hud.has_method("show_toast"):
			ui_hud.call("show_toast", "白沙湾营火整备完成：全队生命与灵韵已完全恢复！", 2.8)
	if interaction_mgr != null and interaction_mgr.has_method("_start_dialogue_sequence"):
		var camp_lines: Array[String] = ["咸润的海风与噼啪作响的白沙湾篝火让全队精神焕发——体力、状态与灵韵已完全恢复！"]
		var camp_exprs: Array[int] = [0]
		interaction_mgr.call(
			"_start_dialogue_sequence",
			"白沙湾海风篝火营地",
			"aren",
			camp_lines,
			camp_exprs
		)
	if gather_mgr != null and gather_mgr.has_method("respawn_all_nodes"):
		gather_mgr.call("respawn_all_nodes")
		_push_r39_markers_to_hud()

func _r39_compute_minimap_domain(ppos: Vector3) -> int:
	if ppos.x <= -242.0 and absf(ppos.z) <= 68.0:
		return 7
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

func _guess_species_from_world_id(mid: String) -> String:
	var low: String = mid.to_lower()
	if "siphon_golem" in low:
		return "mon_siphon_golem"
	if "bandit_boss" in low:
		return "mon_road_bandit_boss"
	if "bandit" in low:
		return "mon_road_bandit"
	if "stalker" in low:
		return "mon_moss_stalker"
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

func _open_chest_by_id_base(chest_id: String) -> Dictionary:
	if chest_id.is_empty() or not _chests_by_id.has(chest_id):
		return {"ok": false, "msg": "chest_not_found"}
	var c: Dictionary = _chests_by_id[chest_id] as Dictionary
	if bool(c.get("opened", false)):
		return {"ok": false, "already_opened": true}

	var owner_b: Node = _chest_owner_by_id.get(chest_id, terrain_builder) as Node
	if owner_b != null and owner_b.has_method("open_treasure_chest"):
		owner_b.call("open_treasure_chest", chest_id)
	elif terrain_builder != null and terrain_builder.has_method("open_treasure_chest"):
		terrain_builder.call("open_treasure_chest", chest_id)
	c["opened"] = true

	var reward_gold: int = int(c.get("reward_gold", c.get("gold", 80)))
	var resolved: Dictionary = _resolve_r35_chest_reward(chest_id, c)
	var item_id: String = str(resolved["item_id"])
	var eq_id: String = str(resolved["eq_id"])
	var item_name: String = str(resolved["item_label"])

	var r35_res: Dictionary = {}
	if rpg_state != null:
		r35_res = rpg_state.claim_chest_reward(chest_id, reward_gold, item_id, eq_id)

	var gs: Node = get_node_or_null("/root/GameState")
	var claim_res: Dictionary = {}
	if gs != null and gs.has_method("claim_treasure_chest"):
		var rv: Variant = gs.call("claim_treasure_chest", chest_id, reward_gold, str(c.get("reward_item_id", item_id)), item_name, 1)
		if rv is Dictionary:
			claim_res = rv as Dictionary

	var msg: String = "开启【%s】！获得 %dG 与【%s】" % [str(c.get("name_zh", chest_id)), reward_gold, item_name]
	if not eq_id.is_empty() and rpg_state != null:
		var eqdef: Dictionary = rpg_state.get_equipment_def(eq_id)
		if not eqdef.is_empty():
			msg += " + 【%s】" % str(eqdef.get("name_zh", eq_id))

	var opened_cnt: int = _count_opened_chests()
	var total_cnt: int = _chests.size()
	if ui_hud != null:
		if ui_hud.has_method("set_chest_progress"):
			ui_hud.call("set_chest_progress", opened_cnt, total_cnt)
		if ui_hud.has_method("set_chest_markers"):
			ui_hud.call("set_chest_markers", _chests)
		_tick_minimap_viewport_cache(0.0, true)
		if ui_hud.has_method("refresh_party_stats"):
			ui_hud.call("refresh_party_stats")
		if ui_hud.has_method("show_toast"):
			ui_hud.call("show_toast", msg, 2.8)
		if ui_hud.has_method("set_door_prompt"):
			ui_hud.call("set_door_prompt", false, "")

	return {
		"ok": true,
		"chest_id": chest_id,
		"reward_gold": reward_gold,
		"item_id": item_id,
		"eq_id": eq_id,
		"opened_count": opened_cnt,
		"total_count": total_cnt,
		"claim_res": claim_res,
		"r35_claim_res": r35_res,
		"msg": msg,
	}

func _open_chest_by_id(chest_id: String) -> Dictionary:
	var out: Dictionary = _open_chest_by_id_base(chest_id)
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

func _resolve_r35_chest_reward_base(chest_id: String, c: Dictionary) -> Dictionary:
	var raw_item: String = str(c.get("reward_item_id", "item_herb"))
	var raw_eq: String = str(c.get("reward_eq_id", ""))
	var item_id: String = ""
	var eq_id: String = ""

	if rpg_state != null:
		if not raw_item.is_empty():
			if not rpg_state.get_item_def(raw_item).is_empty() or not rpg_state.get_gem_def(raw_item).is_empty():
				item_id = raw_item
		if not raw_eq.is_empty() and not rpg_state.get_equipment_def(raw_eq).is_empty():
			eq_id = raw_eq

	match raw_item:
		"wheat_amulet":
			item_id = "item_pouch_saffron_bun"
			if eq_id.is_empty():
				eq_id = "eq_acc_lucky_charm"
		"brook_elixir":
			item_id = "item_gold_honey_elixir"
			if eq_id.is_empty():
				eq_id = "eq_acc_seabreeze_ring"
		"ancient_bell_shard":
			item_id = "gem_ruin_tempest"
			if eq_id.is_empty():
				eq_id = "eq_acc_jade_windbell"
		"healing_herb", "potion":
			item_id = "item_herb"

	var idx_hash: int = absi(chest_id.hash())
	if item_id.is_empty():
		item_id = R35_CHEST_ITEM_POOL[idx_hash % R35_CHEST_ITEM_POOL.size()]
	if eq_id.is_empty() and (idx_hash % 3 == 0 or "harbor" in chest_id or "outskirts" in chest_id):
		eq_id = R35_CHEST_EQ_POOL[idx_hash % R35_CHEST_EQ_POOL.size()]

	var item_label: String = str(c.get("reward_item_name", c.get("item", item_id)))
	if rpg_state != null:
		var idef: Dictionary = rpg_state.get_item_def(item_id)
		if not idef.is_empty():
			item_label = str(idef.get("name_zh", item_label))
		else:
			var gdef: Dictionary = rpg_state.get_gem_def(item_id)
			if not gdef.is_empty():
				item_label = str(gdef.get("name_zh", item_label))

	return {
		"item_id": item_id,
		"eq_id": eq_id,
		"item_label": item_label,
	}

func _resolve_r35_chest_reward(chest_id: String, c: Dictionary) -> Dictionary:
	var res: Dictionary = _resolve_r35_chest_reward_base(chest_id, c)
	if rpg_state != null and rpg_state.has_method("get_chest_reward_def"):
		var cdef: Dictionary = rpg_state.call("get_chest_reward_def", chest_id) as Dictionary
		if not cdef.is_empty():
			var gid: String = str(cdef.get("item_id", ""))
			if not gid.is_empty():
				res["item_id"] = gid
				res["item_label"] = str(cdef.get("item_label", res.get("item_label", "冒险补给")))
	return res

func _tick_minimap_viewport_cache(dt: float, force: bool = false) -> void:
	if _minimap_vp == null or _minimap_wrap_ref == null or _minimap_canvas_ref == null:
		return
	if ui_hud != null and (not ui_hud.visible or not _minimap_wrap_ref.visible):
		return
	var ppos_m: Vector3 = player_ctrl.player_body.global_position if (player_ctrl != null and player_ctrl.player_body != null) else Vector3.ZERO
	if ui_hud != null and ui_hud.get("_minimap_arrow_overlay") != null:
		var dom_id: int = _r39_compute_minimap_domain(ppos_m)
		var dom_changed: bool = (dom_id != _r39_last_minimap_domain)
		if dom_changed:
			_r39_last_minimap_domain = dom_id
		_minimap_cache_t += minf(dt, 0.033)
		var ws: Vector2 = _minimap_wrap_ref.size
		var target: Vector2i = Vector2i(maxi(64, int(round(ws.x))), maxi(64, int(round(ws.y))))
		var size_dirty: bool = (ws.x >= 32.0 and ws.y >= 32.0 and _minimap_vp.size != target)
		var in_osk: bool = ppos_m.z <= -105.0
		var domain_dirty: bool = dom_changed or (in_osk != _last_minimap_vp_outskirts) or (_active_building_id != _last_minimap_vp_bid)
		if force or size_dirty or domain_dirty or (in_osk and _minimap_cache_t >= 4.0):
			_minimap_cache_t = 0.0
			_last_minimap_vp_outskirts = in_osk
			_last_minimap_vp_bid = _active_building_id
			_minimap_last_pos = ppos_m
			if size_dirty:
				_minimap_vp.size = target
			_minimap_canvas_ref.position = Vector2.ZERO
			_minimap_canvas_ref.size = Vector2(_minimap_vp.size)
			_minimap_canvas_ref.queue_redraw()
			_minimap_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		return
	_minimap_cache_t += minf(dt, 0.033)
	if not force and _minimap_cache_t < 0.0:
		return
	var ws: Vector2 = _minimap_wrap_ref.size
	var target: Vector2i = Vector2i(maxi(64, int(round(ws.x))), maxi(64, int(round(ws.y))))
	var size_dirty: bool = (ws.x >= 32.0 and ws.y >= 32.0 and _minimap_vp.size != target)
	var ppos: Vector3 = player_ctrl.player_body.global_position if (player_ctrl != null and player_ctrl.player_body != null) else Vector3.ZERO
	var pyaw: float = float(player_ctrl.get("_last_facing_yaw_deg")) if player_ctrl != null else 0.0
	var dist_sq: float = ppos.distance_squared_to(_minimap_last_pos)
	var dyaw: float = absf(wrapf(pyaw - _minimap_last_yaw, -180.0, 180.0))
	var jumped: bool = dist_sq > 25.0 and _minimap_cache_t >= 0.30
	var moved: bool = dist_sq > 4.0 or dyaw > 60.0
	if force or size_dirty or jumped or (_minimap_cache_t >= 1.85 and moved) or _minimap_cache_t >= 3.5:
		_minimap_cache_t = 0.0
		_minimap_last_pos = ppos
		_minimap_last_yaw = pyaw
		if size_dirty:
			_minimap_vp.size = target
		_minimap_canvas_ref.position = Vector2.ZERO
		_minimap_canvas_ref.size = Vector2(_minimap_vp.size)
		_minimap_canvas_ref.queue_redraw()
		_minimap_vp.render_target_update_mode = SubViewport.UPDATE_ONCE

func _physics_process(dt: float) -> void:
	if not _playable_active and (hero_cam != null and hero_cam.current):
		return
	_step_seamless_buildings_and_chests(dt)

func _set_playable_active(active: bool, show_hud: bool) -> void:
	_playable_active = active
	if player_ctrl != null:
		player_ctrl.set_active(active)
		if active and player_ctrl.player_cam != null:
			player_ctrl.player_cam.current = true
	if ui_hud != null:
		ui_hud.set_hud_visible(show_hud)

func _wait_frames(n_proc: int = 4, n_phys: int = 3) -> void:
	for _i: int in range(n_phys):
		await get_tree().physics_frame
	for _i: int in range(n_proc):
		await get_tree().process_frame

func _get_active_cam_pos(fallback_ppos: Vector3) -> Vector3:
	if hero_cam != null and hero_cam.current:
		return hero_cam.global_position
	if player_ctrl != null and player_ctrl.player_cam != null:
		return player_ctrl.player_cam.global_position
	return fallback_ppos + Vector3(0.0, 14.0, 18.0)

func _get_active_camera3d() -> Camera3D:
	if hero_cam != null and hero_cam.current:
		return hero_cam
	if player_ctrl != null and player_ctrl.player_cam != null:
		return player_ctrl.player_cam
	return hero_cam

func _get_cam_mode() -> String:
	if player_ctrl != null and player_ctrl.has_method("get_camera_mode"):
		return str(player_ctrl.call("get_camera_mode"))
	return "overhead"

func _infer_anchor_space(a: Dictionary) -> String:
	var pos: Vector3 = a.get("pos", Vector3.ZERO) as Vector3
	for b: Dictionary in _buildings:
		var w2l: Variant = b.get("world_to_local", Callable())
		if w2l is Callable and (w2l as Callable).is_valid():
			var lp: Vector3 = (w2l as Callable).call(pos) as Vector3
			var hw: float = float(b.get("width", 20.0)) * 0.5
			var hd: float = float(b.get("depth", 16.0)) * 0.5
			var th: float = float(b.get("total_h", 9.0))
			if absf(lp.x) <= hw - 0.1 and absf(lp.z) <= hd - 0.1 and lp.y >= -5.0 and lp.y < th - 0.2:
				return str(b.get("id", "exterior"))
	return "exterior"

func _should_npc_be_visible(npc_sp: String, npc_fl: int, active_bid: String, cur_floor_idx: int, cam_mode: String) -> bool:
	if npc_sp.is_empty() or npc_sp == "exterior":
		return true
	if npc_fl >= 2:
		return not (npc_sp == active_bid and cam_mode != "free_3d")
	if npc_sp == active_bid:
		return (cam_mode == "free_3d") or (npc_fl <= cur_floor_idx)
	if cam_mode == "free_3d":
		return npc_fl >= 0
	return npc_fl == 0

func _sync_space_npc_visibility(active_bid: String, cur_floor_idx: int, cam_mode: String) -> Array[Dictionary]:
	var vis_npcs: Array[Dictionary] = []
	if interaction_mgr == null:
		return vis_npcs
	var src_npcs: Array[Dictionary] = _all_spawned_npcs_r34 if not _all_spawned_npcs_r34.is_empty() else interaction_mgr.spawned_npcs
	for nd: Dictionary in src_npcs:
		var nid: String = str(nd.get("id", ""))
		var meta: Dictionary = _npc_space_meta.get(nid, {}) as Dictionary
		var npc_sp: String = str(meta.get("space", "exterior"))
		var npc_fl: int = int(meta.get("floor_idx", 0))
		var active_npc: bool = _should_npc_be_visible(npc_sp, npc_fl, active_bid, cur_floor_idx, cam_mode)
		var nb: CharacterBody3D = nd.get("body", null) as CharacterBody3D
		if nb != null and is_instance_valid(nb):
			if not nd.has("_saved_kind"):
				nd["_saved_kind"] = str(nd.get("kind", "resident"))
			if not nd.has("_saved_pos") and nb.global_position.x < 5000.0 and nb.global_position.y > -200.0:
				nd["_saved_pos"] = nb.global_position
			if active_npc:
				nd["kind"] = str(nd["_saved_kind"])
				if not nb.visible:
					nb.visible = true
				if nb.collision_layer != 4:
					nb.collision_layer = 4
				vis_npcs.append(nd)
			else:
				# Leave hidden NPCs at home coords (visible=false, layer=0) and pass _vis_spawned_npcs_r34
				# to interaction_mgr.update() instead of teleporting 14km to (9999,-240,9999).
				nd["kind"] = "hidden_space"
				if nb.visible:
					nb.visible = false
				if nb.collision_layer != 0:
					nb.collision_layer = 0
	_vis_spawned_npcs_r34 = vis_npcs
	return vis_npcs

func _sync_space_anchors(active_bid: String) -> void:
	if interaction_mgr == null:
		return
	interaction_mgr.shop_anchors.clear()
	for sa: Dictionary in _all_shop_anchors:
		var sp: String = str(sa.get("space", "exterior"))
		if sp == "exterior" or (not active_bid.is_empty() and sp == active_bid):
			interaction_mgr.shop_anchors.append(sa)
	interaction_mgr.extra_anchors.clear()
	for ea: Dictionary in _all_extra_anchors:
		var sp_e: String = str(ea.get("space", "exterior"))
		if sp_e == "exterior" or (not active_bid.is_empty() and sp_e == active_bid):
			interaction_mgr.extra_anchors.append(ea)

func _step_seamless_buildings_and_chests(dt: float, force_sync: bool = false) -> void:
	if player_ctrl == null or player_ctrl.player_body == null or kit_script == null:
		return
	var cur_pf: int = Engine.get_physics_frames()
	if force_sync:
		_last_step_phys_frame = cur_pf
	elif _last_step_phys_frame == cur_pf:
		return
	_last_step_phys_frame = cur_pf

	var ppos: Vector3 = player_ctrl.player_body.global_position
	var party_pts: Array[Vector3] = player_ctrl.get_party_positions()
	var cam_pos: Vector3 = _get_active_cam_pos(ppos)
	var cam_mode: String = _get_cam_mode()

	var inside_bid: String = ""
	var inside_bname: String = ""
	var inside_fl_idx: int = 0
	var inside_fl_label: String = ""
	var inside_yaw_deg: float = NAN
	var inside_room_center: Vector3 = Vector3.ZERO
	var rooftop_bid: String = ""
	var rooftop_bname: String = ""
	var rooftop_label: String = ""

	for bld: Dictionary in _buildings:
		var st_v: Variant = kit_script.call("update_building_state", bld, cam_mode, ppos, party_pts, cam_pos, dt)
		var st: Dictionary = st_v as Dictionary if (st_v is Dictionary) else {}
		if bool(st.get("is_inside", false)) and inside_bid.is_empty():
			inside_bid = str(bld.get("id", ""))
			inside_bname = str(bld.get("name_zh", inside_bid))
			inside_fl_idx = int(st.get("floor_idx", bld.get("current_floor_idx", 0)))
			inside_fl_label = str(st.get("floor_label_zh", ""))
			var yaw_v: Variant = st.get("yaw_deg", NAN)
			inside_yaw_deg = float(yaw_v) if (yaw_v is float or yaw_v is int) else NAN
			var rc_v: Variant = st.get("room_center_world", Vector3.ZERO)
			inside_room_center = (rc_v as Vector3) if (rc_v is Vector3) else Vector3.ZERO
		elif bool(st.get("on_rooftop", false)) and rooftop_bid.is_empty():
			rooftop_bid = str(bld.get("id", ""))
			rooftop_bname = str(bld.get("name_zh", rooftop_bid))
			rooftop_label = str(bld.get("rooftop_label_zh", "顶楼空中花园"))

	var space_changed: bool = (
		_last_sync_cam_mode.is_empty()
		or inside_bid != _active_building_id
		or inside_fl_idx != _active_floor_idx
		or inside_fl_label != _active_floor_label
		or rooftop_bid != _on_rooftop_id
	)
	var state_changed: bool = force_sync or space_changed or (cam_mode != _last_sync_cam_mode)

	if state_changed:
		_active_building_id = inside_bid
		_active_floor_idx = inside_fl_idx
		_active_floor_label = inside_fl_label
		_on_rooftop_id = rooftop_bid
		_last_sync_cam_mode = cam_mode

		if not inside_bid.is_empty():
			_r41_last_area_ppos = Vector3(INF, INF, INF)
			if player_ctrl.has_method("set_seamless_building_state"):
				player_ctrl.call("set_seamless_building_state", inside_bid, inside_fl_idx, inside_fl_label, true, inside_yaw_deg, inside_room_center)
			if ui_hud != null:
				if ui_hud.has_method("set_space_floor_badge") and not inside_fl_label.is_empty():
					ui_hud.call("set_space_floor_badge", inside_bname, inside_fl_label)
				ui_hud.set_area_by_position(ppos, true, inside_bname, inside_fl_label)
		elif not rooftop_bid.is_empty():
			_r41_last_area_ppos = Vector3(INF, INF, INF)
			if player_ctrl.has_method("set_seamless_building_state"):
				player_ctrl.call("set_seamless_building_state", "", 0, rooftop_label, false, NAN, Vector3.ZERO)
			if ui_hud != null:
				if ui_hud.has_method("set_space_floor_badge"):
					ui_hud.call("set_space_floor_badge", rooftop_bname, rooftop_label)
				ui_hud.set_area_by_position(ppos, false, rooftop_bname + " · " + rooftop_label, rooftop_label)
		else:
			if player_ctrl.has_method("set_seamless_building_state"):
				player_ctrl.call("set_seamless_building_state", "", -1, "", false, NAN, Vector3.ZERO)
			if ui_hud != null:
				ui_hud.set("_has_explicit_space_floor", false)
				_r41_last_area_ppos = ppos
				ui_hud.set_area_by_position(ppos, false, "", "")

		if space_changed:
			_sync_space_anchors(inside_bid)
			_sync_kai_exploration_follower(_is_in_combat(), true)
		var vis_npcs: Array[Dictionary] = _sync_space_npc_visibility(inside_bid, inside_fl_idx, _get_cam_mode())
		if space_changed and ui_hud != null:
			ui_hud.sync_r26_markers(interaction_mgr.shop_anchors if interaction_mgr != null else [], vis_npcs)
	elif inside_bid.is_empty() and rooftop_bid.is_empty() and ui_hud != null:
		if ppos.distance_squared_to(_r41_last_area_ppos) >= 2.25:
			_r41_last_area_ppos = ppos
			ui_hud.set("_has_explicit_space_floor", false)
			ui_hud.set_area_by_position(ppos, false, "", "")

	var cur_cm: String = _get_cam_mode()
	_sync_closed_building_interior_and_light_culling(inside_bid, inside_fl_idx, cur_cm, cam_pos)
	if space_changed:
		_sync_r34_exterior_zone_culling(inside_bid, cur_cm, cam_pos)
	_sync_attached_chest_visibility(inside_bid, inside_fl_idx, cur_cm)
	_sync_building_skybridge_visibility(inside_bid, inside_fl_idx, cur_cm)
	if lighting_rig != null:
		var bird_rt: Node3D = lighting_rig.get("_bird_mmi") as Node3D
		if bird_rt != null and is_instance_valid(bird_rt):
			var want_birds: bool = inside_bid.is_empty() and absf(cam_pos.x) <= 195.0 and cam_pos.z >= -195.0 and cam_pos.z <= 235.0
			if bird_rt.visible != want_birds:
				bird_rt.visible = want_birds

	_near_chest = _find_nearest_unopened_chest(ppos)
	_near_monster = {}
	if monster_mgr != null and monster_mgr.has_method("find_nearest_interactable_monster"):
		var mv: Variant = monster_mgr.call("find_nearest_interactable_monster", ppos, 3.2)
		if mv is Dictionary:
			_near_monster = mv as Dictionary

	var mgr_modal_busy: bool = (interaction_mgr != null and interaction_mgr.is_modal_busy()) or _is_story_dialogue_active()
	if ui_hud != null and ui_hud.has_method("set_door_prompt"):
		var want_dp: bool = false
		var want_dp_txt: String = ""
		if not _r43_last_story_prompt.is_empty() and not mgr_modal_busy:
			want_dp = true
			want_dp_txt = _r43_last_story_prompt
		elif not _near_chest.is_empty() and not mgr_modal_busy:
			want_dp = true
			want_dp_txt = "[E] 开启 %s" % str(_near_chest.get("name_zh", "宝箱"))
		elif not _near_monster.is_empty() and not mgr_modal_busy:
			var m_name: String = str(_near_monster.get("name_zh", "郊外魔物"))
			var m_lv: int = int(_near_monster.get("level", 1))
			want_dp = true
			want_dp_txt = "[E] 迎战 Lv.%d %s" % [m_lv, m_name]
		var want_dp_i: int = 1 if want_dp else 0
		if want_dp_i != _r41_last_door_active or want_dp_txt != _r41_last_door_text:
			_r41_last_door_active = want_dp_i
			_r41_last_door_text = want_dp_txt
			ui_hud.call("set_door_prompt", want_dp, want_dp_txt)

	if space_changed:
		_update_exterior_light_culling(cam_pos)

func _resolve_chest_root(c: Dictionary) -> Node3D:
	var rn: Variant = c.get("root_node", c.get("node", null))
	if rn is Node3D and is_instance_valid(rn):
		return rn as Node3D
	var cid: String = str(c.get("id", ""))
	if cid.is_empty():
		return null
	var owner_b: Node = _chest_owner_by_id.get(cid, null) as Node
	for search_n: Node in [owner_b, _exterior_root, terrain_builder]:
		if search_n == null or not is_instance_valid(search_n):
			continue
		var found: Node = search_n.find_child(cid, true, false)
		if found is Node3D and is_instance_valid(found):
			c["root_node"] = found
			return found as Node3D
	return null

func _sync_attached_chest_visibility(active_bid: String, cur_floor_idx: int, cam_mode: String) -> void:
	for c: Dictionary in _chests:
		var root_n: Node3D = _resolve_chest_root(c)
		if root_n == null:
			continue
		var att_bid: String = str(c.get("attached_building_id", c.get("space", "exterior")))
		var att_fl: int = int(c.get("attached_floor_idx", c.get("floor_idx", 0)))
		var hide_for_cutaway: bool = (
			not active_bid.is_empty()
			and not att_bid.is_empty()
			and att_bid != "exterior"
			and att_bid == active_bid
			and cam_mode != "free_3d"
			and cur_floor_idx < att_fl
		)
		root_n.visible = not hide_for_cutaway

func _sync_building_skybridge_visibility(active_bid: String, cur_floor_idx: int, cam_mode: String) -> void:
	for bid: String in _attached_skybridge_nodes.keys():
		var hide_br: bool = false
		if cam_mode != "free_3d" and active_bid == bid:
			if bid == "mia_bakery" or bid == "alchemy_atelier":
				hide_br = (cur_floor_idx <= 1)
			elif bid == "grand_tavern":
				hide_br = (cur_floor_idx <= 0)
		for sn_v: Variant in (_attached_skybridge_nodes[bid] as Array):
			var sn: Node3D = sn_v as Node3D
			if sn != null and is_instance_valid(sn) and sn.visible == hide_br:
				sn.visible = not hide_br

func _find_nearest_unopened_chest(ppos: Vector3) -> Dictionary:
	var best: Dictionary = {}
	var best_d: float = 2.45
	for c: Dictionary in _chests:
		if bool(c.get("opened", false)):
			continue
		var cpos: Vector3 = c.get("pos", Vector3.ZERO) as Vector3
		if absf(ppos.y - cpos.y) > 1.65:
			continue
		var d: float = Vector2(ppos.x - cpos.x, ppos.z - cpos.z).length()
		if d <= best_d:
			best_d = d
			best = c
	return best

func _count_opened_chests() -> int:
	var n: int = 0
	for c: Dictionary in _chests:
		if bool(c.get("opened", false)):
			n += 1
	return n

func _setup_minimap_viewport_cache() -> void:
	if ui_hud == null:
		return
	var mc_v: Variant = ui_hud.get("_minimap_canvas")
	var mw_v: Variant = ui_hud.get("_minimap_wrap")
	if not (mc_v is Control) or not (mw_v is Control):
		return
	var mc: Control = mc_v as Control
	var mw: Control = mw_v as Control
	_minimap_wrap_ref = mw
	_minimap_canvas_ref = mc

	var vp: SubViewport = SubViewport.new()
	vp.name = "R33MinimapCacheViewport"
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.gui_disable_input = true
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var init_sz: Vector2i = Vector2i(maxi(192, int(round(mw.size.x))), maxi(192, int(round(mw.size.y))))
	vp.size = init_sz
	ui_hud.add_child(vp)
	_minimap_vp = vp

	if mc.get_parent() != null:
		mc.get_parent().remove_child(mc)
	vp.add_child(mc)
	mc.set_anchors_preset(Control.PRESET_TOP_LEFT)
	mc.position = Vector2.ZERO
	mc.size = Vector2(init_sz)

	var tr: TextureRect = TextureRect.new()
	tr.name = "MinimapCachedTex"
	tr.texture = vp.get_texture()
	tr.set_anchors_preset(Control.PRESET_FULL_RECT)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mw.add_child(tr)
	mw.move_child(tr, 0)
	_minimap_tex_rect = tr

	if not mw.resized.is_connected(_sync_minimap_vp_size):
		mw.resized.connect(_sync_minimap_vp_size)
	_sync_minimap_vp_size()

func _sync_minimap_vp_size() -> void:
	if _minimap_vp == null or _minimap_wrap_ref == null or _minimap_canvas_ref == null:
		return
	var ws: Vector2 = _minimap_wrap_ref.size
	if ws.x < 32.0 or ws.y < 32.0:
		return
	var target: Vector2i = Vector2i(int(round(ws.x)), int(round(ws.y)))
	if _minimap_vp.size != target:
		_minimap_vp.size = target
	_minimap_canvas_ref.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_minimap_canvas_ref.position = Vector2.ZERO
	_minimap_canvas_ref.size = Vector2(_minimap_vp.size)
	_minimap_canvas_ref.queue_redraw()
	_minimap_vp.render_target_update_mode = SubViewport.UPDATE_ONCE

func _is_in_combat() -> bool:
	return combat_engine != null and combat_engine.is_in_combat()

func _is_growth_menu_open() -> bool:
	return growth_menu_ui != null and growth_menu_ui.has_method("is_menu_open") and bool(growth_menu_ui.call("is_menu_open"))

func _is_town_service_open() -> bool:
	return town_services_ui != null and town_services_ui.has_method("is_service_open") and bool(town_services_ui.call("is_service_open"))

func _is_any_r35_modal_open() -> bool:
	return _is_growth_menu_open() or _is_town_service_open() or _combat_victory_modal_open

func _is_story_dialogue_active() -> bool:
	return ch1_story_controller != null and ch1_story_controller.has_method("is_story_dialogue_active") and bool(ch1_story_controller.call("is_story_dialogue_active"))

func _sync_input_lock_state() -> void:
	if player_ctrl == null or not player_ctrl.has_method("set_input_locked"):
		return
	var chain_locked: bool = false
	if _is_in_combat() and combat_engine != null:
		var snap: Dictionary = combat_engine.get_combat_hud_snapshot()
		chain_locked = bool(snap.get("chain_attack_active", false))
	var locked: bool = _is_growth_menu_open() or _is_town_service_open() or _combat_victory_modal_open or _is_story_dialogue_active() or chain_locked
	player_ctrl.call("set_input_locked", locked)

func _sync_party_visuals_from_state() -> void:
	if player_ctrl == null or rpg_state == null:
		return
	if not player_ctrl.has_method("sync_active_party_visuals"):
		return
	var squad: Array[String] = rpg_state.get_active_squad()
	var leader_id: String = rpg_state.get_leader_id()
	if not squad.has(leader_id) and not squad.is_empty():
		leader_id = squad[0]
		rpg_state.set_leader(leader_id)
	var comp_ids: Array[String] = []
	for hid: String in squad:
		if hid != leader_id:
			comp_ids.append(hid)
	player_ctrl.call("sync_active_party_visuals", leader_id, comp_ids)
	_r43_last_kai_follower_want = -1
	_sync_kai_exploration_follower(_is_in_combat(), true)

func _sync_kai_exploration_follower(in_combat_now: bool, force: bool = false) -> void:
	if player_ctrl == null or rpg_state == null:
		return
	var kai_on: bool = rpg_state.has_method("is_kai_companion_active") and bool(rpg_state.call("is_kai_companion_active"))
	var kai_staged: bool = false
	if ch1_story_controller != null and ch1_story_controller.has_method("is_actor_staged"):
		kai_staged = bool(ch1_story_controller.call("is_actor_staged", "kai"))
	var want_follower: bool = kai_on and (not in_combat_now) and _active_building_id.is_empty() and (not kai_staged)
	var want_i: int = 1 if want_follower else 0
	if not force and want_i == _r43_last_kai_follower_want:
		return
	_r43_last_kai_follower_want = want_i
	PartyVisualsHelper.set_guest_exploration_follower_active(player_ctrl, want_follower, "kai")

func _sync_r43_beacon_and_sil_states(
	story_dlg_busy: bool,
	modal_busy: bool,
	in_combat_now: bool,
	mgr_modal_busy: bool
) -> void:
	var want_sil_suppressed: bool = story_dlg_busy or mgr_modal_busy
	var want_sil_i: int = 1 if want_sil_suppressed else 0
	if want_sil_i != _r43_last_sil_suppressed:
		_r43_last_sil_suppressed = want_sil_i
		if player_ctrl != null:
			PartyVisualsHelper.set_party_silhouette_suppressed(player_ctrl, want_sil_suppressed)
	var in_showcase_cam: bool = (
		(hero_cam != null and hero_cam.current)
		or (not _playable_active)
		or (_mode == "capture_showcase")
		or (player_ctrl != null and (bool(player_ctrl.get("showcase_freeze_companions")) or (not bool(player_ctrl.get("_active")))))
		or (ui_hud != null and (not bool(ui_hud.get("_hud_visible"))))
	)
	var want_beacon_suppressed: bool = (
		in_showcase_cam
		or story_dlg_busy
		or modal_busy
		or mgr_modal_busy
		or in_combat_now
		or (not _active_building_id.is_empty())
	)
	var want_beacon_i: int = 1 if want_beacon_suppressed else 0
	if want_beacon_i != _r43_last_beacon_suppressed:
		_r43_last_beacon_suppressed = want_beacon_i
		if quest_markers != null and quest_markers.has_method("set_story_beacon_suppressed"):
			quest_markers.call("set_story_beacon_suppressed", want_beacon_suppressed)


func _cycle_r43_story_atmosphere() -> void:
	var cur_mode: String = "day"
	if lighting_rig != null and lighting_rig.has_method("get_story_atmosphere"):
		cur_mode = str(lighting_rig.call("get_story_atmosphere")).strip_edges().to_lower()
	elif rpg_state != null and rpg_state.has_method("get_ch1_atmosphere_override"):
		var saved_m: String = str(rpg_state.call("get_ch1_atmosphere_override")).strip_edges().to_lower()
		if not saved_m.is_empty():
			cur_mode = saved_m
	var cur_idx: int = R43_ATMO_MODES.find(cur_mode)
	if cur_idx < 0:
		cur_idx = _r43_atmo_cycle_idx
	_r43_atmo_cycle_idx = (cur_idx + 1) % R43_ATMO_MODES.size()
	var next_mode: String = R43_ATMO_MODES[_r43_atmo_cycle_idx]
	if lighting_rig != null and lighting_rig.has_method("set_story_atmosphere"):
		lighting_rig.call("set_story_atmosphere", next_mode, 0.7)
	if rpg_state != null and rpg_state.has_method("set_ch1_atmosphere_override"):
		rpg_state.call("set_ch1_atmosphere_override", next_mode)
	if ui_hud != null and ui_hud.has_method("show_toast"):
		var label_zh: String = "晴昼金晖"
		if next_mode == "warm_night":
			label_zh = "星月暖夜"
		elif next_mode == "dawn_mist":
			label_zh = "晨曦薄雾"
		ui_hud.call("show_toast", "天光氛围：%s（F7 切换）" % label_zh, 2.4)

func _on_r43_dialogue_advance_requested() -> void:
	if _is_story_dialogue_active() and ch1_story_controller != null and ch1_story_controller.has_method("handle_story_input"):
		ch1_story_controller.call("handle_story_input", KEY_E)

func _map_legacy_service_to_r35(svc: String, sid: String = "") -> String:
	var s_low: String = svc.strip_edges().to_lower()
	var id_low: String = sid.strip_edges().to_lower()
	if "harbor" in id_low or "harbor" in s_low:
		return "harbor_market"
	if "bakery" in id_low or "mia_bakery" in id_low:
		return "bakery"
	if "alchemy" in id_low or "alchemy" in s_low or "craft" in id_low:
		return "alchemy"
	if s_low == "weapon_shop" or "hawk" in id_low or "forge" in id_low:
		return "weapon_shop"
	if s_low in ["inn_rest", "inn_service", "tavern_inn_rest"] or "marta" in id_low or "inn" in id_low:
		return "inn_rest"
	if s_low == "guild_bounties" or "bounty" in id_low:
		return "guild_bounties"
	if s_low in ["cathedral_blessing", "cathedral_bless", "chapel_blessing"] or "blessing" in id_low:
		return "cathedral_bless"
	if s_low == "item_shop":
		return "item_shop"
	return ""

func _on_camera_mode_changed(mode_name: String, label_zh: String) -> void:
	_minimap_cache_t = -0.35
	if ui_hud != null and ui_hud.has_method("set_camera_mode_badge"):
		var cur_m: String = str(ui_hud.get("_cam_mode_name")).strip_edges().to_lower()
		var cur_l: String = str(ui_hud.get("_cam_mode_label_zh")).strip_edges()
		if cur_m != mode_name.strip_edges().to_lower() or cur_l != label_zh.strip_edges():
			ui_hud.call("set_camera_mode_badge", mode_name, label_zh)
	_step_seamless_buildings_and_chests(0.0, true)

func _call_mgr_interact_with_visible_npcs() -> void:
	if interaction_mgr == null:
		return
	if not _all_spawned_npcs_r34.is_empty():
		interaction_mgr.spawned_npcs = _vis_spawned_npcs_r34
	interaction_mgr._on_interact_pressed()
	if not _all_spawned_npcs_r34.is_empty():
		interaction_mgr.spawned_npcs = _all_spawned_npcs_r34

func _start_combat_from_info(info: Dictionary) -> bool:
	if combat_engine == null or _is_in_combat():
		return false
	var sp_id: String = str(info.get("kind", info.get("species_id", "mon_slime")))
	var mid: String = str(info.get("monster_id", info.get("id", "")))
	var lv: int = maxi(1, int(info.get("level", 2)))
	var pos: Vector3 = info.get("pos", Vector3.ZERO) as Vector3
	if pos == Vector3.ZERO and monster_mgr != null and monster_mgr.has_method("get_monster_node_pos") and not mid.is_empty():
		pos = monster_mgr.call("get_monster_node_pos", mid) as Vector3
	if pos == Vector3.ZERO and player_ctrl != null and player_ctrl.player_body != null:
		pos = player_ctrl.player_body.global_position + Vector3(0.0, 0.0, -3.0)

	var is_uniq: bool = bool(info.get("is_unique", sp_id == "mon_ruin_knight"))
	var spec: Dictionary = {
		"species_id": sp_id,
		"world_monster_id": mid,
		"level": lv,
		"pos": pos,
		"name_zh": str(info.get("name_zh", sp_id)),
		"is_unique": is_uniq,
	}
	var specs: Array[Dictionary] = [spec]
	if combat_engine.has_method("set_guest_ally_enabled"):
		var mid_low: String = mid.to_lower()
		var want_kai: bool = ("siphon_golem" in mid_low) or (sp_id == "mon_siphon_golem")
		if not want_kai and rpg_state != null and rpg_state.has_method("is_kai_companion_active") and bool(rpg_state.call("is_kai_companion_active")):
			if pos.x <= -220.0 or ("moss_stalker" in mid_low) or sp_id == "mon_moss_stalker" or ("lorne" in mid_low) or ("c1_" in mid_low):
				want_kai = true
		if want_kai:
			combat_engine.call("set_guest_ally_enabled", "kai", true)
	var ok: bool = combat_engine.start_encounter(specs, pos, mid)
	if ok:
		_r35_encounter_seq += 1
		_sync_kai_exploration_follower(true)
	return ok

func _on_r35_combat_started(snap: Dictionary) -> void:
	_combat_victory_modal_open = false
	_r35_prev_in_combat = true
	if combat_vfx != null:
		combat_vfx.visible = true
	if interaction_mgr != null:
		interaction_mgr.close_active_ui()
	if ui_hud != null:
		if ui_hud.has_method("hide_victory_modal"):
			ui_hud.call("hide_victory_modal")
		if ui_hud.has_method("clear_combat_callouts"):
			ui_hud.call("clear_combat_callouts")
		if ui_hud.has_method("hide_interact_prompt"):
			ui_hud.call("hide_interact_prompt")
		if ui_hud.has_method("update_combat_hud"):
			ui_hud.call("update_combat_hud", snap, _get_active_camera3d())

func _on_r35_toast_requested(text: String, _kind: String) -> void:
	if ui_hud != null and ui_hud.has_method("show_toast") and _playable_active:
		ui_hud.call("show_toast", text, 2.6)

func _on_r35_state_changed(section: String) -> void:
	if section in ["party", "squad", "save", "ch1", "ch1_story", "story", "reset"]:
		_sync_party_visuals_from_state()
	if section in ["ch1", "ch1_story", "story", "quests", "save", "reset"] and quest_markers != null and quest_markers.has_method("refresh_all_markers"):
		quest_markers.call("refresh_all_markers")
	if ui_hud != null:
		if ui_hud.has_method("refresh_party_stats"):
			ui_hud.call("refresh_party_stats")
		if ui_hud.has_method("refresh_r35_explore_hud"):
			ui_hud.call("refresh_r35_explore_hud")

func _on_r35_squad_changed() -> void:
	_sync_party_visuals_from_state()
	if ui_hud != null and ui_hud.has_method("refresh_party_stats"):
		ui_hud.call("refresh_party_stats")

func _on_r35_hero_leveled_up(hero_id: String, new_level: int, _gains: Dictionary) -> void:
	if rpg_state != null and ui_hud != null and ui_hud.has_method("show_toast") and _playable_active:
		var rec: Dictionary = rpg_state.get_hero_record(hero_id)
		var nm: String = str(rec.get("name_zh", hero_id))
		ui_hud.call("show_toast", "%s 升至 Lv.%d！" % [nm, new_level], 2.8)

func _on_r35_service_action_completed(_info: Dictionary) -> void:
	if ui_hud != null and ui_hud.has_method("refresh_party_stats"):
		ui_hud.call("refresh_party_stats")

func _on_r35_chain_attack_state_changed(_active: bool, _st: Dictionary) -> void:
	_sync_input_lock_state()
	if ui_hud != null and combat_engine != null and ui_hud.has_method("update_combat_hud"):
		ui_hud.call("update_combat_hud", combat_engine.get_combat_hud_snapshot(), _get_active_camera3d())

func _on_r35_combat_callout(ev: Dictionary) -> void:
	if ui_hud != null and ui_hud.has_method("push_combat_callout"):
		ui_hud.call("push_combat_callout", ev, _get_active_camera3d())

func _on_r35_save_loaded() -> void:
	_sync_party_visuals_from_state()
	if rpg_state != null:
		if lighting_rig != null and lighting_rig.has_method("set_story_atmosphere") and rpg_state.has_method("get_ch1_atmosphere_override"):
			var atmo_ovr: String = str(rpg_state.call("get_ch1_atmosphere_override")).strip_edges().to_lower()
			if not atmo_ovr.is_empty():
				lighting_rig.call("set_story_atmosphere", atmo_ovr, 0.15)
			else:
				lighting_rig.call("set_story_atmosphere", "day", 0.15)
		var opened_map: Dictionary = rpg_state.get_opened_chests()
		for cd: Dictionary in _chests:
			var cid: String = str(cd.get("id", ""))
			if bool(opened_map.get(cid, false)) and not bool(cd.get("opened", false)):
				cd["opened"] = true
				var owner_b: Node = _chest_owner_by_id.get(cid, terrain_builder) as Node
				if owner_b != null and owner_b.has_method("force_open_instant"):
					owner_b.call("force_open_instant", cid)
		if ui_hud != null:
			if ui_hud.has_method("set_chest_progress"):
				ui_hud.call("set_chest_progress", _count_opened_chests(), _chests.size())
			if ui_hud.has_method("set_chest_markers"):
				ui_hud.call("set_chest_markers", _chests)
			_tick_minimap_viewport_cache(0.0, true)
	if ch1_story_controller != null and ch1_story_controller.has_method("sync_from_state"):
		ch1_story_controller.call("sync_from_state")
	if quest_markers != null and quest_markers.has_method("refresh_all_markers"):
		quest_markers.call("refresh_all_markers")
	if ui_hud != null and ui_hud.has_method("refresh_party_stats"):
		ui_hud.call("refresh_party_stats")

func _on_r35_bag_pressed() -> void:
	if not _playable_active or _is_in_combat():
		return
	if _is_town_service_open():
		return
	if _is_growth_menu_open():
		close_growth_menu()
	else:
		open_growth_menu("items")

func _on_open_growth_menu_requested(tab_id: String = "overview") -> void:
	if not _playable_active or _is_in_combat():
		return
	open_growth_menu(tab_id)

func _on_hud_quick_item_triggered(slot_idx: int) -> void:
	if _is_in_combat() and combat_engine != null:
		combat_engine.use_combat_quick_item(slot_idx)
	else:
		_use_field_quick_item(slot_idx)

func _on_hud_combat_art_clicked(slot_idx: int) -> void:
	if _is_in_combat() and combat_engine != null:
		combat_engine.trigger_art(slot_idx)

func _on_hud_combat_dodge_clicked() -> void:
	if _is_in_combat() and combat_engine != null:
		combat_engine.trigger_dodge()

func _on_hud_combat_guard_clicked() -> void:
	if _is_in_combat() and combat_engine != null and combat_engine.has_method("trigger_guard"):
		combat_engine.call("trigger_guard")

func _on_hud_combat_concert_clicked() -> void:
	if _is_in_combat() and combat_engine != null:
		combat_engine.trigger_concert_chain_attack()

func _on_hud_combat_assist_clicked(ally_slot: int) -> void:
	if _is_in_combat() and combat_engine != null:
		combat_engine.trigger_assist_or_revive(ally_slot)

func _on_hud_combat_chain_art_selected(art_slot: int) -> void:
	if _is_in_combat() and combat_engine != null:
		combat_engine.select_chain_attack_art(art_slot)

func _on_hud_combat_leader_switch_clicked(slot_idx: int) -> void:
	if _is_in_combat() and combat_engine != null:
		combat_engine.switch_leader_slot(slot_idx)

func _on_hud_victory_dismissed() -> void:
	_combat_victory_modal_open = false
	_sync_input_lock_state()

func _on_r36_cinema_cutin_triggered(hero_id: String, art_name: String, step_idx: int, mult: float, elem_hex: String) -> void:
	_r36_cutin_signals_seen += 1
	if ui_hud != null and ui_hud.has_method("show_cinema_cutin"):
		ui_hud.call("show_cinema_cutin", hero_id, art_name, step_idx, mult, elem_hex)

func _on_r36_cinema_state_changed(active: bool, _focus_world_pos: Vector3) -> void:
	_r36_cinema_state_seen += 1
	if ui_hud != null and ui_hud.has_method("set_cinema_mode"):
		ui_hud.call("set_cinema_mode", active)

func _on_r38_retreat_requested() -> void:
	if _is_in_combat() and combat_engine != null and combat_engine.has_method("attempt_escape"):
		combat_engine.call("attempt_escape")

func _on_r38_audio_mute_toggled() -> void:
	if combat_audio == null or not combat_audio.has_method("toggle_mute"):
		return
	var muted_now: bool = bool(combat_audio.call("toggle_mute"))
	if ui_hud != null:
		if ui_hud.has_method("set_audio_muted"):
			ui_hud.call("set_audio_muted", muted_now)
		if ui_hud.has_method("show_toast"):
			ui_hud.call("show_toast", "游戏音效已静音" if muted_now else "游戏音效已开启", 1.8)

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

func _on_r40_fast_travel_menu_requested() -> void:
	if not _playable_active or _is_in_combat() or _combat_victory_modal_open:
		return
	if _is_town_service_open():
		close_town_service()
	open_growth_menu("party_save")

func _on_r40_fast_travel_requested(waystone_id: String) -> void:
	if rpg_state == null or player_ctrl == null or not rpg_state.has_method("get_waystones"):
		return
	var ws_list_v: Variant = rpg_state.call("get_waystones")
	if not (ws_list_v is Array):
		return
	var target_ws: Dictionary = {}
	for w_v: Variant in (ws_list_v as Array):
		if w_v is Dictionary and str((w_v as Dictionary).get("id", "")) == waystone_id:
			target_ws = w_v as Dictionary
			break
	if target_ws.is_empty():
		return

	var pos_arr: Array = target_ws.get("pos_xyz", [0.0, 18.0, 44.5]) as Array
	var dest_pos: Vector3 = Vector3(float(pos_arr[0]), float(pos_arr[1]), float(pos_arr[2])) if pos_arr.size() >= 3 else Vector3(0.0, 18.0, 44.5)
	var ws_name: String = str(target_ws.get("name_zh", waystone_id))

	if _is_growth_menu_open():
		close_growth_menu()
	if _is_town_service_open():
		close_town_service()

	if rpg_state.has_method("discover_waystone"):
		rpg_state.call("discover_waystone", waystone_id)

	if player_ctrl.has_method("teleport_clean_with_party"):
		player_ctrl.call("teleport_clean_with_party", dest_pos, 0.0, 0.0, true)
	for bld: Node in [outskirts_builder, south_bay_builder, world_roads_builder, ch1_world_builder, gather_mgr]:
		if bld != null and bld.has_method("update_distance_culling"):
			bld.call("update_distance_culling", dest_pos)

	if ui_hud != null:
		ui_hud.set_area_by_position(dest_pos, false, "", "")
		if ui_hud.has_method("show_toast"):
			ui_hud.call("show_toast", "风脉传送抵达【%s】！" % ws_name, 2.8)
	_tick_minimap_viewport_cache(0.05, true)

func _on_r40_wind_seal_awakened(_stage: int, info: Dictionary) -> void:
	if combat_vfx != null:
		var ppos: Vector3 = player_ctrl.player_body.global_position if (player_ctrl != null and player_ctrl.player_body != null) else Vector3.ZERO
		combat_vfx.visible = true
		if combat_vfx.has_method("spawn_wind_cancel_ring"):
			combat_vfx.call("spawn_wind_cancel_ring", ppos)
		if combat_vfx.has_method("spawn_aoe_nova"):
			combat_vfx.call("spawn_aoe_nova", ppos + Vector3(0.0, 0.12, 0.0), 4.6, Color(0.28, 0.96, 0.78), "wind")
		if combat_vfx.has_method("spawn_battle_light"):
			combat_vfx.call("spawn_battle_light", ppos + Vector3(0.0, 1.4, 0.0), Color(0.36, 0.96, 0.82), 2.8, 9.5, 0.85)
		_r41_seal_vfx_timer = 1.85
	if ui_hud == null:
		return
	var title_zh: String = str(info.get("title_zh", "源初风印 · 一阶觉醒：听风之纹"))
	var sub_zh: String = str(info.get("subtitle_zh", "艾伦永久暴击 +8% / 敏捷 +6 · 领悟新战技【朔风一闪】"))
	if ui_hud.has_method("show_wind_seal_awakening_banner"):
		ui_hud.call("show_wind_seal_awakening_banner", title_zh, sub_zh)
	if ui_hud.has_method("show_toast"):
		ui_hud.call("show_toast", "%s：%s" % [title_zh, sub_zh], 4.2)
	if ui_hud.has_method("refresh_party_stats"):
		ui_hud.call("refresh_party_stats")

func _use_field_quick_item(slot_idx: int) -> void:
	if rpg_state == null:
		return
	var qitems: Array[String] = rpg_state.get_quick_items()
	if slot_idx < 0 or slot_idx >= qitems.size():
		return
	var iid: String = qitems[slot_idx]
	if iid.is_empty():
		return
	var target_hid: String = rpg_state.get_leader_id()
	var lowest_ratio: float = 2.0
	for hid: String in rpg_state.get_active_squad():
		var st: Dictionary = rpg_state.get_hero_stats(hid)
		var r: float = float(st.get("hp", 1)) / maxf(1.0, float(st.get("max_hp", 1)))
		if r < lowest_ratio:
			lowest_ratio = r
			target_hid = hid
	var res: Dictionary = rpg_state.use_item(iid, target_hid, false)
	if ui_hud != null and ui_hud.has_method("show_toast"):
		if bool(res.get("ok", false)):
			var idef: Dictionary = rpg_state.get_item_def(iid)
			ui_hud.call("show_toast", "使用【%s】！" % str(idef.get("name_zh", iid)), 2.0)
		else:
			ui_hud.call("show_toast", "该快捷道具当前无法使用", 1.8)

func _trigger_assist_smart(default_slot: int) -> void:
	if combat_engine == null:
		return
	var snap: Dictionary = combat_engine.get_combat_hud_snapshot()
	var party: Array = snap.get("party", []) as Array
	for p_v: Variant in party:
		if p_v is Dictionary and not bool((p_v as Dictionary).get("alive", true)):
			combat_engine.trigger_assist_or_revive(int((p_v as Dictionary).get("slot", default_slot)))
			return
	var leader_slot: int = int(snap.get("leader_slot", 0))
	var chosen_slot: int = default_slot
	if chosen_slot == leader_slot:
		chosen_slot = (leader_slot + 1) % maxi(1, party.size())
	combat_engine.trigger_assist_or_revive(chosen_slot)

func _dismiss_victory_modal() -> void:
	_combat_victory_modal_open = false
	if ui_hud != null and ui_hud.has_method("hide_victory_modal"):
		ui_hud.call("hide_victory_modal")
	_sync_input_lock_state()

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

func _show_r39_npc_dialogue(speaker_zh: String, portrait_key: String, lines: Array) -> void:
	if interaction_mgr == null or not interaction_mgr.has_method("_start_dialogue_sequence"):
		return
	var typed_lines: Array[String] = _str_array_from(lines)
	var exprs: Array[int] = []
	for _i: int in range(typed_lines.size()):
		exprs.append(0)
	interaction_mgr.call("_start_dialogue_sequence", speaker_zh, portrait_key, typed_lines, exprs)

func _str_array_from(v: Variant) -> Array[String]:
	var out: Array[String] = []
	if v is Array:
		for it: Variant in (v as Array):
			out.append(str(it))
	return out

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


# ---------------------------------------------------------------------------
# Public Scene Controls & Read-Only Diagnostics (Task C.4 / Harness APIs)
# ---------------------------------------------------------------------------
func snap_player_and_camera(
	pos: Vector3,
	yaw_deg: float,
	cam_yaw: float,
	cam_pitch: float,
	cam_dist: float
) -> void:
	if player_ctrl == null:
		return
	player_ctrl.set_camera_mode("overhead", true)
	player_ctrl.snap_player_and_camera(pos, yaw_deg, cam_yaw, cam_pitch, cam_dist)
	for bld: Node in [outskirts_builder, south_bay_builder, world_roads_builder, ch1_world_builder, gather_mgr]:
		if bld != null and bld.has_method("update_distance_culling"):
			bld.call("update_distance_culling", pos)
	_step_seamless_buildings_and_chests(0.0, true)
	_sync_r43_beacon_and_sil_states(
		_is_story_dialogue_active(),
		_is_any_r35_modal_open(),
		_is_in_combat(),
		interaction_mgr != null and interaction_mgr.is_modal_busy()
	)
	_tick_minimap_viewport_cache(0.05, true)


func force_sync_location_and_minimap(ppos_override: Vector3 = Vector3(INF, INF, INF)) -> void:
	var sync_pos: Vector3 = Vector3.ZERO
	if player_ctrl != null and player_ctrl.player_body != null and is_instance_valid(player_ctrl.player_body):
		sync_pos = player_ctrl.player_body.global_position
	elif ppos_override.x < 1e8 and absf(ppos_override.x) < 1e6:
		sync_pos = ppos_override
	_r41_last_area_ppos = Vector3(INF, INF, INF)
	_last_minimap_vp_bid = "__force_sync__"
	_step_seamless_buildings_and_chests(0.0, true)
	_sync_r43_beacon_and_sil_states(
		_is_story_dialogue_active(),
		_is_any_r35_modal_open(),
		_is_in_combat(),
		interaction_mgr != null and interaction_mgr.is_modal_busy()
	)
	if ui_hud != null:
		var pyaw_v: Variant = player_ctrl.get("_last_facing_yaw_deg") if player_ctrl != null else null
		var cyaw_v: Variant = player_ctrl.get("_cam_yaw_deg") if player_ctrl != null else null
		var pyaw: float = float(pyaw_v) if (pyaw_v is float or pyaw_v is int) else 0.0
		var cyaw: float = float(cyaw_v) if (cyaw_v is float or cyaw_v is int) else 0.0
		if ui_hud.has_method("update_player_pose"):
			ui_hud.call("update_player_pose", sync_pos, pyaw, cyaw, not _active_building_id.is_empty())
		var mm_v: Variant = ui_hud.get("_mod_minimap")
		if mm_v is Object and (mm_v as Object).has_method("request_minimap_refresh"):
			(mm_v as Object).call("request_minimap_refresh")
	_tick_minimap_viewport_cache(0.0, true)


func place_trio(
	pos: Vector3,
	yaw_deg: float,
	cam_yaw: float,
	cam_pitch: float,
	cam_dist: float,
	right_v: Vector3 = Vector3.RIGHT,
	face_v: Vector3 = Vector3.BACK,
	sep: float = 1.45,
	back_off: float = 0.0
) -> void:
	if player_ctrl == null or _world_root == null:
		return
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
	for bld: Node in [outskirts_builder, south_bay_builder, world_roads_builder, ch1_world_builder, gather_mgr]:
		if bld != null and bld.has_method("update_distance_culling"):
			bld.call("update_distance_culling", p_ground)
	if player_ctrl.get("aren_actor") != null:
		var aa: Node3D = player_ctrl.get("aren_actor") as Node3D
		if aa.has_method("set_facing_dir"):
			aa.call("set_facing_dir", face_v)
	var comps_v: Variant = player_ctrl.get("companions")
	if comps_v is Array and (comps_v as Array).size() >= 2:
		var comps: Array = comps_v as Array
		var rn: Vector3 = right_v.normalized()
		var bk: Vector3 = (-face_v).normalized() * back_off
		var cb0: CharacterBody3D = comps[0]["body"] as CharacterBody3D
		var ca0: Node3D = comps[0]["actor"] as Node3D
		var cb1: CharacterBody3D = comps[1]["body"] as CharacterBody3D
		var ca1: Node3D = comps[1]["actor"] as Node3D
		cb0.global_position = snap_y.call(p_ground - rn * sep + bk)
		cb1.global_position = snap_y.call(p_ground + rn * sep + bk)
		cb0.reset_physics_interpolation()
		cb1.reset_physics_interpolation()
		if ca0.has_method("set_facing_dir"):
			ca0.call("set_facing_dir", face_v)
		if ca1.has_method("set_facing_dir"):
			ca1.call("set_facing_dir", face_v)
	_step_seamless_buildings_and_chests(0.0, true)
	_tick_minimap_viewport_cache(0.05, true)


func get_chests() -> Array[Dictionary]:
	return _chests.duplicate()


func get_buildings() -> Array[Dictionary]:
	return _buildings


func get_batch_stats() -> Dictionary:
	return _batch_stats.duplicate(true)


func get_active_building_id() -> String:
	return _active_building_id


func get_playable_active() -> bool:
	return _playable_active


func get_world_builders() -> Dictionary:
	return {
		"terrain": terrain_builder,
		"harbor_market": harbor_market_builder,
		"outskirts": outskirts_builder,
		"south_bay": south_bay_builder,
		"world_roads": world_roads_builder,
		"ch1_world": ch1_world_builder,
		"mid_interiors": mid_builder,
		"upper_interiors": upper_builder,
		"gather": gather_mgr,
	}


func get_ext_light_stats() -> Dictionary:
	var on_cnt: int = 0
	for e: Dictionary in _ext_terrain_lights:
		var ol: OmniLight3D = e.get("light", null) as OmniLight3D
		if ol != null and is_instance_valid(ol) and ol.visible:
			on_cnt += 1
	return {"total": _ext_terrain_lights.size(), "visible": on_cnt}


func get_scene_stats() -> Dictionary:
	return {
		"playable_active": _playable_active,
		"chests_total": _chests.size(),
		"chests_opened": _count_opened_chests(),
		"buildings": _buildings.size(),
		"active_building_id": _active_building_id,
		"ext_lights": get_ext_light_stats(),
		"batch_stats": _batch_stats.duplicate(true),
		"hd2d_visual": get_r41_visual_diagnostics(),
	}


func set_hd2d_post_fx_enabled(enabled: bool) -> bool:
	if lighting_rig != null and lighting_rig.has_method("set_hd2d_post_fx_enabled"):
		return bool(lighting_rig.call("set_hd2d_post_fx_enabled", enabled, _get_active_camera3d()))
	return false


func get_r41_visual_diagnostics() -> Dictionary:
	if lighting_rig != null and lighting_rig.has_method("get_r41_visual_diagnostics"):
		return lighting_rig.call("get_r41_visual_diagnostics", _get_active_camera3d()) as Dictionary
	return {}

