class_name UIHud
extends CanvasLayer

## Flattened Unified HUD Coordinator (consolidates R24..R40 layers with zero RXX inheritance).
## Delegates visual domains to 5 focused helper modules:
##   ui_hud_dialogue.gd, ui_hud_minimap.gd, ui_hud_explore.gd,
##   ui_hud_combat.gd, ui_hud_combat_overlays.gd.

const MOD_DIALOGUE = preload("res://core/ui_hud_dialogue.gd")
const MOD_MINIMAP = preload("res://core/ui_hud_minimap.gd")
const MOD_EXPLORE = preload("res://core/ui_hud_explore.gd")
const MOD_COMBAT = preload("res://core/ui_hud_combat.gd")
const MOD_OVERLAYS = preload("res://core/ui_hud_combat_overlays.gd")

const FONT_WENKAI_MED_PATH := "res://assets/fonts/round5_ui/LXGWWenKaiGB-Medium.ttf"
const FONT_WENKAI_REG_PATH := "res://assets/fonts/round5_ui/LXGWWenKaiGB-Regular.ttf"
const FONT_BITTER_BOLD_PATH := "res://assets/fonts/round5_ui/Bitter-Bold.ttf"
const FONT_BITTER_EXTRABOLD_PATH := "res://assets/fonts/round5_ui/Bitter-ExtraBold.ttf"
const GOLD_COIN_ICON_PATH := "res://assets/round22_ui/icon_gold_coin.png"

const COL_INK_DARK := Color("#332012")
const COL_INK_MUTED := Color("#6B4C32")
const COL_CREAM_TEXT := Color("#FFF6E3")
const COL_CREAM_OUTLINE := Color(0.16, 0.08, 0.03, 0.90)
const COL_DIVIDER := Color("#8C6846")
const COL_GOLD_ACCENT := Color("#D9A84E")
const R32_COL_ESPRESSO := Color("#3B2414")
const SEPIA_FADE_COLOR := Color(0.082, 0.055, 0.036, 0.0)

# Lightened Proposal A ("风铃金箔手札 · 晴日浅光版") Unified HUD Palette
const COL_PARCHMENT_BG := Color(0.984, 0.965, 0.918, 0.88)        # #FBF6EA @ 0.88
const COL_PARCHMENT_ELEV := Color(0.996, 0.984, 0.953, 0.94)      # #FEFBF3 @ 0.94
const COL_PARCHMENT_SUB := Color(0.961, 0.933, 0.875, 0.90)       # #F5EEDF @ 0.90
const COL_TAG_PARCHMENT := Color(0.969, 0.945, 0.890, 0.96)       # #F7F1E3
const COL_BORDER_CHAMPAGNE := Color(0.761, 0.651, 0.451, 0.90)    # #C2A673
const COL_BORDER_GOLD := Color(0.847, 0.678, 0.353, 1.0)          # #D8AD5A
const COL_INK_WALNUT := Color(0.227, 0.169, 0.122, 1.0)           # #3A2B1F
const COL_INK_WALNUT_MUTED := Color(0.439, 0.345, 0.259, 1.0)     # #705842
const COL_CELADON_FILL := Color(0.867, 0.949, 0.957, 0.95)        # #DDF2F4
const COL_CELADON_HOVER := Color(0.796, 0.918, 0.937, 0.98)       # #CBEAEF
const COL_CELADON_BORDER := Color(0.369, 0.667, 0.714, 0.95)      # #5EAAB6
const COL_CELADON_INK := Color(0.106, 0.290, 0.329, 1.0)          # #1B4A54
const COL_INK_ON_DEEP := Color(0.992, 0.976, 0.937, 1.0)          # #FDF9EF
const COL_HP_TRACK_LIGHT := Color(0.882, 0.843, 0.765, 0.94)      # #E1D7C3
const COL_HP_EMERALD_LIGHT := Color(0.220, 0.635, 0.447, 1.0)     # #38A272
const COL_RESONANCE_TEAL_LIGHT := Color(0.224, 0.651, 0.722, 1.0) # #39A6B8
const COL_BREAK_CORAL_LIGHT := Color(0.847, 0.412, 0.251, 1.0)    # #D86940
const COL_DANGER_CRIMSON_LIGHT := Color(0.776, 0.286, 0.259, 1.0) # #C64942
const COL_GOLD_INK_LIGHT := Color(0.561, 0.373, 0.086, 1.0)       # #8F5F16

const R34_OUTSKIRTS_SWITCH_Z := -105.0
const R37_HIGHLANDS_SWITCH_Z := -290.5
const R38_SOUTH_BAY_SWITCH_Z := 125.0
const R38_ALLY_BUBBLE_START_IDX := 20

const HERO_FALLBACK_ZH := {
	"aren": "艾伦",
	"baron": "巴隆",
	"lina": "莉娜",
	"mia": "米娅",
}

signal elevator_floor_selected(stop_idx: int)
signal elevator_menu_closed()
signal dialogue_advance_requested()
signal bag_requested()
signal controls_help_toggled(expanded: bool)
signal open_growth_menu_requested(tab_id: String)
signal quick_item_triggered(slot_idx: int)
signal combat_art_clicked(slot_idx: int)
signal combat_dodge_clicked()
signal combat_guard_clicked()
signal combat_concert_clicked()
signal combat_assist_clicked(ally_slot: int)
signal combat_chain_art_selected(art_slot: int)
signal combat_leader_switch_clicked(slot_idx: int)
signal victory_dismissed()
signal combat_retreat_clicked()
signal audio_mute_toggled()
signal open_quest_log_requested()
signal fast_travel_menu_requested()

var _mod_dialogue = null
var _mod_minimap = null
var _mod_explore = null
var _mod_combat = null
var _mod_overlays = null

var _theme: UITheme = null
var _rpg_state = null
var _r35_rpg_state = null
var _r35_combat_engine = null
var _active_town_refs: Dictionary = {}
var _player_ctrl_ref: Node = null
var _links_builder_ref: Node = null
var _interaction_mgr_ref: Node = null
var _shop_ui_ref: Node = null
var _dialogue_runner_ref: Node = null
var _story_ctrl_ref: Node = null
var _gs_ref: Node = null
var _cam_3d_ref: Camera3D = null

var _base_res_w: int = 1600
var _base_res_h: int = 900
var _last_vp: Vector2 = Vector2.ZERO
var handle_hotkeys_internally: bool = false

var _hud_visible: bool = true
var _cinema_mode_active: bool = false
var _showcase_preview: bool = false
var _showcase_all_mode: bool = false
var _in_combat_hud: bool = false
var _deferred_explore_refresh: bool = false
var _last_combat_snap: Dictionary = {}
var _in_isolated_pocket: bool = false
var _in_interior: bool = false
var _has_explicit_space_floor: bool = false
var _space_title_text: String = "室外"
var _interior_title: String = ""
var _floor_label_text: String = ""
var _cam_mode_name: String = "hd2d"
var _cam_mode_label_zh: String = "HD-2D 广域俯视角"
var _auto_3d_interior_enabled: bool = false
var _door_prompt_active: bool = false
var _door_prompt_text: String = ""

var _font_ui: Font = null
var _font_body: Font = null
var _font_num: Font = null
var _font_num_extra_r35: Font = null
var _font_callout_norm: Font = null
var _font_callout_crit: Font = null
var _font_loaded: bool = false

var _gold_coin_tex: Texture2D = null
var _sky_gold_bezel_tex: Texture2D = null
var _portrait_cache: Dictionary = {}
var _r40_portrait_tex_cache: Dictionary = {}
var _cutin_tex_cache: Dictionary = {}

var _root: Control = null
var _vignette_mat: ShaderMaterial = null
var _vignette_rect: ColorRect = null
var _fade_layer: CanvasLayer = null
var _fade_rect: ColorRect = null
var _fade_tween: Tween = null
var _fade_alpha: float = 0.0

# Legacy R24 panels stay unbuilt (null) in R35+ Bright Sunlit HUD.
var _banner_panel: Control = null
var _banner_lbl: Label = null
var _space_floor_panel: Control = null
var _space_floor_lbl: Label = null
var _cam_mode_panel: Control = null
var _cam_mode_lbl: Label = null
var _auto_3d_panel: Control = null
var _auto_3d_lbl: Label = null
var _status_panel: Control = null
var _status_lbl: Label = null
var _help_collapsed_btn: Button = null
var _chest_progress_panel: Control = null
var _chest_progress_lbl: Label = null

# ---- Minimap & R34+ Contract Fields ----
var _spec: Dictionary = {}
var _map_decks: Array = []
var _map_bridges: Array = []
var _map_stairs: Array = []
var _map_buildings: Array = []
var _map_doors: Array = []
var _map_shops: Array = []
var _map_npcs_static: Array = []
var _map_npcs_live: Array = []
var _chest_markers: Array = []
var _monster_markers: Array = []
var _gather_markers: Array = []

var _r30_bound_r: float = 118.0
var _r30_crown_r: float = 29.0
var _r30_upper_r1: float = 60.0
var _r30_mid_r1: float = 92.0
var _r30_harbor_r1: float = 112.0
var _fountain_xz: Vector2 = Vector2(0.0, 50.5)
var _windmill_xz: Vector2 = Vector2(18.5, -14.0)
var _r30_north_gate_xz: Vector2 = Vector2(0.0, -89.5)
var _r30_east_arena_xz: Vector2 = Vector2(73.0, -26.0)
var _r30_waterwheel_xz: Vector2 = Vector2(50.0, 88.0)
var _r30_lighthouse_xz: Vector2 = Vector2(-54.0, 86.0)
var _r30_wf_spring_xz: Vector2 = Vector2(-18.5, 16.5)
var _r30_wf_plunge_xz: Vector2 = Vector2(-74.0, 66.5)
var _r34_harbor_bazaar_xz: Vector2 = Vector2(16.5, 95.5)
var _r34_north_sea_bridge_xz: Vector2 = Vector2(0.0, -122.6)
var _r34_outskirts_caravan_xz: Vector2 = Vector2(18.5, -173.0)
var _r34_outskirts_wheat_mill_xz: Vector2 = Vector2(-58.0, -208.0)
var _r34_outskirts_vista_xz: Vector2 = Vector2(58.0, -158.0)
var _r34_outskirts_ruins_xz: Vector2 = Vector2(0.0, -254.0)
var _r34_outskirts_north_pass_xz: Vector2 = Vector2(0.0, -284.0)
var _r34_arcade_r_inner: float = 92.5
var _r34_arcade_r_outer: float = 95.4
var _r34_sea_voyage_xz: Vector2 = Vector2(-12.9, 123.3)
var _r34_arcade_east_angles: Array[float] = []
var _r34_arcade_west_angles: Array[float] = []
var _r34_land_x_min: float = -88.0
var _r34_land_x_max: float = 88.0
var _r34_land_z_south: float = -153.5
var _r34_land_z_north: float = -290.0
var _r34_outskirts_brook_bridge_xz: Vector2 = Vector2(52.0, -196.0)

var _minimap_wrap: Control = null
var _minimap_canvas: Control = null
var _minimap_arrow_overlay: Control = null
var _minimap_bezel: TextureRect = null
var _minimap_domain: String = "town"
var _minimap_domain_id: int = 0
var _last_drawn_r39_domain: int = -1
var _town_static_drawn: bool = false
var _outskirts_static_drawn: bool = false
var _highlands_static_drawn: bool = false
var _south_bay_static_drawn: bool = false
var _east_static_drawn: bool = false
var _west_static_drawn: bool = false
var _north_world_static_drawn: bool = false
var _r34_npc_markers_dirty: bool = false
var _minimap_pulse_t: float = 0.0
var _player_pos: Vector3 = Vector3.ZERO
var _player_yaw_deg: float = 0.0
var _cam_yaw_deg: float = 0.0
var _current_area_key: String = "town_center"
var _quest_waypoint_active: bool = false
var _quest_waypoint_pos: Vector3 = Vector3.ZERO
var _quest_waypoint_label: String = ""

# ---- Explore HUD Fields ----
var _r35_explore_root: Control = null
var _exp_top_left_vbox: VBoxContainer = null
var _zone_ribbon_panel: PanelContainer = null
var _zone_bell_icon: TextureRect = null
var _zone_name_lbl: Label = null
var _zone_tag_pill: PanelContainer = null
var _zone_tag_lbl: Label = null
var _current_zone_name: String = "晨风镇"
var _current_zone_tag: String = "晨风镇"

var _obj_chest_panel: PanelContainer = null
var _obj_lbl: Label = null
var _obj_sep: ColorRect = null
var _exp_chest_icon: TextureRect = null
var _exp_chest_lbl: Label = null
var _obj_click_btn: Button = null
var _objective_override: String = ""
var _tracked_quest_obj_text: String = ""
var _cached_area_banner: String = ""
var _cached_objective_text: String = "在风铃镇自由探索，按 [E] 与镇民对话或开启宝箱"
var _chests_opened: int = 0
var _chests_total: int = 36
var _party_stats_override: Array = []

var _settings_btn: Button = null
var _settings_btn_icon: TextureRect = null
var _settings_btn_lbl: Label = null
var _settings_popover: PanelContainer = null
var _set_cam_btn: Button = null
var _set_auto3d_btn: Button = null
var _set_unstuck_btn: Button = null
var _set_help_btn: Button = null
var _settings_open: bool = false

var _audio_mute_btn: Button = null
var _audio_muted: bool = false
var _prev_audio_muted_ui: int = -1

var _squad_wrap: VBoxContainer = null
var _r40_meta_row: HBoxContainer = null
var _squad_meta_panel: PanelContainer = null
var _squad_gold_icon: TextureRect = null
var _squad_gold_lbl: Label = null
var _squad_meta_sep: ColorRect = null
var _squad_pouch_icon: TextureRect = null
var _squad_pouch_lbl: Label = null
var _exp_regen_badge: PanelContainer = null
var _exp_regen_dot: ColorRect = null
var _exp_regen_lbl: Label = null
var _squad_cards_hbox: HBoxContainer = null
var _squad_cards: Array[Dictionary] = []

var _exp_quick_wrap: VBoxContainer = null
var _exp_quick_hbox: HBoxContainer = null
var _exp_quick_slots: Array[Dictionary] = []
var _exp_actions_hbox: HBoxContainer = null
var _exp_growth_btn: Button = null
var _exp_bag_btn: Button = null
var _exp_quest_btn: Button = null
var _exp_fast_travel_btn: Button = null
var _exp_engage_btn: Button = null

var _r40_was_recovering: bool = false
var _r40_regen_flash_timer: float = 0.0
var _r40_regen_pulse_t: float = 0.0
var _r40_seal_banner: PanelContainer = null
var _r40_seal_icon: TextureRect = null
var _r40_seal_title_lbl: Label = null
var _r40_seal_sub_lbl: Label = null
var _r40_seal_banner_timer: float = 0.0
var _r40_seal_cached_title: String = ""
var _r40_seal_cached_sub: String = ""
var _r41_seal_cutscene_layer: Control = null
var _r41_seal_cutscene_bg: ColorRect = null
var _r41_seal_cutscene_fx: Control = null
var _r41_seal_cutscene_info_vbox: VBoxContainer = null
var _r41_seal_cutscene_portrait_panel: PanelContainer = null
var _r41_seal_cutscene_portrait: TextureRect = null
var _r41_seal_cutscene_kicker_lbl: Label = null
var _r41_seal_cutscene_title_lbl: Label = null
var _r41_seal_cutscene_emblem_lbl: Label = null
var _r41_seal_cutscene_divider: ColorRect = null
var _r41_seal_cutscene_sub_lbl: Label = null
var _r41_seal_cutscene_badge_lbl: Label = null
var _r41_seal_cutscene_skip_btn: Button = null
var _r41_seal_cutscene_active: bool = false
var _r41_seal_cutscene_timer: float = 0.0
var _r41_seal_cutscene_duration: float = 3.5

var _r39_last_quest_id: String = ""
var _r39_last_quest_title: String = ""
var _r39_last_quest_progress: String = ""
var _r39_last_quest_done: int = -1
var _r39_last_quest_req: int = -1

var _r32_toast_panel: PanelContainer = null
var _r32_toast_lbl: Label = null
var _r32_toast_tween: Tween = null
var _r32_toast_token: int = 0

var _help_expanded_panel: PanelContainer = null
var _help_header_btn: Button = null
var _help_rows_margin: MarginContainer = null
var _help_rows_vbox: VBoxContainer = null
var _help_row_pairs: Array[Dictionary] = []
var _controls_help_expanded: bool = true

var _elev_panel: PanelContainer = null
var _elev_vbox: VBoxContainer = null
var _elev_title_lbl: Label = null
var _elev_sep: ColorRect = null
var _elev_rows: Array[Dictionary] = []
var _elev_open: bool = false
var _elev_current_stop: int = 0
var _elev_focus_row: int = 0

var _prev_banner_clean: String = ""
var _prev_obj_txt: String = ""
var _prev_chest_txt: String = ""
var _prev_gold_val: int = -1
var _prev_pouch_pid: String = "__init__"
var _prev_pouch_txt: String = ""

# ---- Dialogue & Prompt Fields ----
var _prompt_panel: PanelContainer = null
var _prompt_lbl: Label = null
var _prompt_open: bool = false

var _dlg_wrap: Control = null
var _dlg_card: PanelContainer = null
var _dlg_body_vbox: VBoxContainer = null
var _dlg_body_lbl: Label = null
var _dlg_footer_hbox: HBoxContainer = null
var _dlg_continue_pill: PanelContainer = null
var _dlg_hint_lbl: Label = null
var _dlg_esc_pill: PanelContainer = null
var _dlg_esc_lbl: Label = null
var _dlg_portrait_frame: PanelContainer = null
var _dlg_portrait_clip: Control = null
var _dlg_portrait_rect: TextureRect = null
var _dlg_emblem_wrap: CenterContainer = null
var _dlg_emblem_vbox: VBoxContainer = null
var _dlg_emblem_icon: TextureRect = null
var _dlg_emblem_lbl: Label = null
var _dlg_nameplate: PanelContainer = null
var _dlg_name_lbl: Label = null
var _dlg_click_catcher: Control = null
var _dlg_open: bool = false
var _dlg_opened_frame: int = 0
var _r40_last_dlg_advance_ms: int = -1
var _resident_hide_timer: float = 0.0
var _resident_pages: Array[String] = []
var _resident_page_idx: int = 0
var _resident_page_npc_id: String = ""
var _resident_page_name: String = ""
var _dlg_choices_vbox: VBoxContainer = null
var _dlg_choice_open: bool = false
var _dlg_choice_focus_idx: int = 0
var _dlg_choice_items: Array = []
var _dlg_choice_btns: Array[Button] = []
var _dlg_choice_callback: Callable = Callable()

# ---- Live Combat & Overlays Fields ----
var _r35_combat_root: Control = null
var _cmb_enemy_wrap: VBoxContainer = null
var _cmb_enemy_card: PanelContainer = null
var _cmb_lock_marker: PanelContainer = null
var _cmb_lock_lbl: Label = null
var _sb_cmb_lock_marker: StyleBoxFlat = null
var _cmb_elite_pill: PanelContainer = null
var _cmb_elite_lbl: Label = null
var _cmb_enemy_name_lbl: Label = null
var _cmb_enemy_lv_lbl: Label = null
var _cmb_aggro_pill: PanelContainer = null
var _cmb_aggro_lbl: Label = null
var _cmb_enemy_hp_bar: ProgressBar = null
var _cmb_enemy_hp_lbl: Label = null
var _cmb_combo_panel: PanelContainer = null
var _cmb_combo_pills: Array[Dictionary] = []
var _cmb_guard_stance_pill: PanelContainer = null
var _cmb_guard_stance_lbl: Label = null
var _cmb_vuln_pill: PanelContainer = null
var _cmb_vuln_lbl: Label = null
var _cmb_prime_lbl: Label = null
var _cmb_weakness_pill: PanelContainer = null
var _cmb_weakness_lbl: Label = null
var _cmb_combo_timer_bar: ProgressBar = null
var _cmb_telegraph_panel: PanelContainer = null
var _cmb_telegraph_name_lbl: Label = null
var _cmb_telegraph_bar: ProgressBar = null
var _cmb_telegraph_hint_lbl: Label = null
var _cmb_leash_panel: PanelContainer = null
var _cmb_leash_lbl: Label = null
var _cmb_leash_timer_lbl: Label = null
var _cmb_leash_bar: ProgressBar = null
var _cmb_retreat_btn: Button = null

var _cmb_left_vbox: VBoxContainer = null
var _cmb_concert_btn: Button = null
var _cmb_concert_icon: TextureRect = null
var _cmb_concert_title_lbl: Label = null
var _cmb_concert_val_lbl: Label = null
var _cmb_concert_segs: Array[ProgressBar] = []
var _cmb_concert_seg_states: Array[int] = [0, 0, 0]
var _cmb_concert_hint_lbl: Label = null
var _cmb_party_vbox: VBoxContainer = null
var _cmb_party_cards: Array[Dictionary] = []

var _cmb_pos_banner: PanelContainer = null
var _cmb_pos_lbl: Label = null
var _cmb_art_cluster: Control = null
var _cmb_art_cards: Array[Dictionary] = []
var _cmb_talent_btn: Button = null
var _cmb_talent_ring: Control = null
var _cmb_talent_icon: TextureRect = null
var _cmb_talent_key_lbl: Label = null
var _cmb_talent_name_lbl: Label = null
var _cmb_talent_pct_lbl: Label = null
var _cmb_talent_syn_pill: PanelContainer = null
var _cmb_talent_syn_lbl: Label = null
var _cmb_guard_btn: Button = null
var _cmb_guard_key_lbl: Label = null
var _cmb_guard_title_lbl: Label = null
var _cmb_guard_sub_lbl: Label = null
var _cmb_guard_scrim: ColorRect = null
var _cmb_dodge_btn: Button = null
var _cmb_dodge_key_lbl: Label = null
var _cmb_dodge_title_lbl: Label = null
var _cmb_dodge_sub_lbl: Label = null
var _cmb_dodge_scrim: ColorRect = null
var _cmb_quick_panel: PanelContainer = null
var _cmb_quick_slots: Array[Dictionary] = []

var _r38_party_exts: Array[Dictionary] = []
var _r38_art_synergy_exts: Array[Dictionary] = []
var _r38_combat_glyph_prewarmed: bool = false
var _r38_pulse_accum: float = 0.0
var _ring_pulse_accum: float = 0.0
var _pulse_clock: float = 0.0

var _prev_enemy_name: String = ""
var _prev_enemy_lv: int = -1
var _prev_enemy_unique: int = -1
var _prev_enemy_hp: int = -1
var _prev_enemy_mhp: int = -1
var _prev_aggro_txt: String = ""
var _prev_combo_stage: String = ""
var _prev_combo_timer_str: String = ""
var _prev_guard_stance: int = -1
var _prev_vuln_active: int = -1
var _prev_prime_txt: String = ""
var _prev_weakness_txt: String = ""
var _prev_tel_active: int = -1
var _prev_tel_name: String = ""
var _prev_tel_hint: String = ""
var _prev_leash_vis: int = -1
var _prev_leash_txt: String = ""
var _prev_leash_tstr: String = ""
var _prev_concert_str: String = ""
var _prev_concert_bars_bucket: int = -1
var _prev_pos_sector: String = ""
var _prev_talent_aid: String = ""
var _prev_talent_name: String = ""
var _prev_talent_pct_txt: String = ""
var _prev_talent_ratio: float = -1.0
var _prev_talent_ready: int = -1
var _prev_talent_wc: int = -1
var _prev_talent_syn_key: String = ""
var _prev_guard_active: int = -1
var _prev_guard_gold: int = -1
var _prev_guard_ready: int = -1
var _prev_guard_sub: String = ""
var _prev_guard_sub_col_mode: int = -1
var _prev_dodge_gold: int = -1
var _prev_dodge_ready: int = -1
var _prev_dodge_sub: String = ""
var _prev_dodge_sub_col_mode: int = -1
var _prev_in_chain: int = -1

var _r35_callout_layer: Control = null
var _callout_pool: Array[Dictionary] = []
var _callout_next_idx: int = 0
var _callout_bucket_scale: float = 1.0
var _r38_bubbles_built: bool = false

var _cmb_ally_feed_panel: PanelContainer = null
var _cmb_ally_feed_hdr_dot: ColorRect = null
var _cmb_ally_feed_hdr_lbl: Label = null
var _cmb_ally_feed_lines: Array[Label] = []
var _r38_feed_line_count: int = 0
var _prev_feed_key: String = ""

var _cmb_chain_overlay: Control = null
var _cmb_chain_top_panel: PanelContainer = null
var _cmb_chain_title_lbl: Label = null
var _cmb_chain_dmg_lbl: Label = null
var _cmb_chain_mult_pills: Array[Dictionary] = []
var _cmb_chain_picker_panel: PanelContainer = null
var _cmb_chain_portrait: TextureRect = null
var _cmb_chain_actor_lbl: Label = null
var _cmb_chain_step_lbl: Label = null
var _cmb_chain_art_btns: Array[Dictionary] = []
var _cmb_chain_hint_lbl: Label = null
var _prev_chain_key: String = ""

var _cutin_layer: Control = null
var _cutin_panel: Control = null
var _cutin_art_rect: TextureRect = null
var _cutin_art_rects: Dictionary = {}
var _cutin_step_pill: PanelContainer = null
var _cutin_step_lbl: Label = null
var _cutin_hero_lbl: Label = null
var _cutin_art_lbl: Label = null
var _cutin_accent_bar: ColorRect = null
var _cutin_active: bool = false
var _cutin_last_hero: String = ""
var _cutin_last_art: String = ""
var _cutin_elapsed: float = 0.0
var _cutin_duration: float = 1.41
var _cutin_layout_scale: float = -1.0
var _cutin_showcase_pinned: bool = false

var _r35_victory_backdrop: ColorRect = null
var _r35_victory_panel: PanelContainer = null
var _vic_title_lbl: Label = null
var _vic_sub_lbl: Label = null
var _vic_stat_prefixes: Array[Label] = []
var _vic_stat_vals: Array[Label] = []
var _vic_levelup_lbl: Label = null
var _vic_loot_hbox: HBoxContainer = null
var _vic_loot_slots: Array[Dictionary] = []
var _vic_timer_bar: ProgressBar = null
var _victory_open: bool = false
var _result_banner_visible: bool = false
var _result_banner_elapsed: float = 0.0
var _result_banner_duration: float = 4.5

# ---- Cached StyleBoxes (R35 / R38 / R40) ----
var _sb_glass_std: StyleBoxFlat = null
var _sb_glass_sub: StyleBoxFlat = null
var _sb_glass_gold: StyleBoxFlat = null
var _sb_glass_elev: StyleBoxFlat = null
var _sb_glass_danger: StyleBoxFlat = null
var _sb_btn_glass_norm: StyleBoxFlat = null
var _sb_keycap: StyleBoxFlat = null
var _sb_badge_leader: StyleBoxFlat = null
var _sb_badge_aggro: StyleBoxFlat = null
var _sb_party_aggro: StyleBoxFlat = null
var _sb_combo_break: StyleBoxFlat = null
var _sb_combo_topple: StyleBoxFlat = null
var _sb_combo_shatter: StyleBoxFlat = null
var _sb_stance_iron: StyleBoxFlat = null
var _sb_vuln_coral: StyleBoxFlat = null
var _sb_tag_pos: StyleBoxFlat = null
var _sb_tag_combo: StyleBoxFlat = null
var _sb_bar_fill_gold: StyleBoxFlat = null
var _sb_bar_fill_sky: StyleBoxFlat = null
var _sb_bar_fill_teal: StyleBoxFlat = null
var _sb_chain_cur: StyleBoxFlat = null
var _sb_chain_done: StyleBoxFlat = null
var _sb_menu_card_bright: StyleBoxFlat = null
var _sb_banner_bright_victory: StyleBoxFlat = null
var _sb_banner_bright_retreat: StyleBoxFlat = null
var _sb_banner_badge_bright: StyleBoxFlat = null
var _sb_banner_timer_bg: StyleBoxFlat = null
var _sb_banner_timer_fill: StyleBoxFlat = null
var _sb_loot_rarity_cache: Dictionary = {}
var _sb_elev_active: StyleBoxFlat = null
var _sb_elev_hover: StyleBoxFlat = null
var _sb_elev_idle: StyleBox = null

var _r38_styles_ready: bool = false
var _sb_r38_leash_panel: StyleBoxFlat = null
var _sb_r38_decay_pill: StyleBoxFlat = null
var _sb_r38_taunt_pill: StyleBoxFlat = null
var _sb_r38_aggro_track: StyleBoxFlat = null
var _sb_r38_aggro_calm: StyleBoxFlat = null
var _sb_r38_aggro_warn: StyleBoxFlat = null
var _sb_r38_aggro_hot: StyleBoxFlat = null
var _sb_r38_banner_map: Dictionary = {}
var _sb_r38_pill_cd: StyleBoxFlat = null
var _sb_r38_pill_buff: StyleBoxFlat = null
var _sb_r38_pill_tones: Dictionary = {}
var _sb_r38_art_synergy: StyleBoxFlat = null
var _sb_r38_synergy_glow: StyleBoxFlat = null
var _sb_r38_synergy_pill: StyleBoxFlat = null
var _sb_r38_feed_card: StyleBoxFlat = null
var _sb_r38_bubble_map: Dictionary = {}

var _r40_dlg_styles_ready: bool = false
var _sb_r40_dlg_card: StyleBoxFlat = null
var _sb_r40_dlg_portrait: StyleBoxFlat = null
var _sb_r40_dlg_nameplate: StyleBoxFlat = null
var _sb_r40_dlg_continue_pill: StyleBoxFlat = null
var _sb_r40_dlg_esc_pill: StyleBoxFlat = null
var _sb_r40_prompt: StyleBoxFlat = null
var _sb_r40_toast: StyleBoxFlat = null
var _sb_r40_help: StyleBoxFlat = null
var _sb_r40_regen_badge: StyleBoxFlat = null
var _sb_r40_regen_done_badge: StyleBoxFlat = null
var _sb_r40_seal_banner: StyleBoxFlat = null
var _sb_r43_choice_idle: StyleBoxFlat = null
var _sb_r43_choice_focus: StyleBoxFlat = null
var _sb_r43_choice_hover: StyleBoxFlat = null


func _ensure_modules() -> void:
	if _mod_dialogue == null:
		_mod_dialogue = MOD_DIALOGUE.new(self)
	if _mod_minimap == null:
		_mod_minimap = MOD_MINIMAP.new(self)
	if _mod_explore == null:
		_mod_explore = MOD_EXPLORE.new(self)
	if _mod_combat == null:
		_mod_combat = MOD_COMBAT.new(self)
	if _mod_overlays == null:
		_mod_overlays = MOD_OVERLAYS.new(self)


func _ensure_theme() -> void:
	if _theme == null:
		_theme = UITheme.new()


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	handle_hotkeys_internally = false
	_chests_total = 36
	_ensure_theme()
	_ensure_modules()
	_mod_minimap.load_layout_spec()
	_load_fonts()
	_load_hud_textures()
	_init_r35_styleboxes()
	_init_r38_styleboxes()
	_mod_dialogue.init_r40_styles()
	_build_ui()
	_connect_gamestate()
	_apply_layout()
	_sync_component_visibility()
	get_tree().get_root().size_changed.connect(_on_viewport_resized)
	_mod_combat.prewarm_r38_combat_glyphs()


func _exit_tree() -> void:
	if _fade_tween != null and is_instance_valid(_fade_tween):
		_fade_tween.kill()
		_fade_tween = null
	if _r32_toast_tween != null and is_instance_valid(_r32_toast_tween):
		_r32_toast_tween.kill()
		_r32_toast_tween = null
	if _gs_ref != null and is_instance_valid(_gs_ref):
		if _gs_ref.has_signal("opened_chests_changed") and _gs_ref.opened_chests_changed.is_connected(_on_gs_chests_changed):
			_gs_ref.opened_chests_changed.disconnect(_on_gs_chests_changed)
		if _gs_ref.has_signal("party_changed") and _gs_ref.party_changed.is_connected(_on_gs_party_changed):
			_gs_ref.party_changed.disconnect(_on_gs_party_changed)
		if _gs_ref.has_signal("stats_changed") and _gs_ref.stats_changed.is_connected(_on_gs_stats_changed):
			_gs_ref.stats_changed.disconnect(_on_gs_stats_changed)
		if _gs_ref.has_signal("quest_state_changed") and _gs_ref.quest_state_changed.is_connected(_on_gs_quest_state_changed):
			_gs_ref.quest_state_changed.disconnect(_on_gs_quest_state_changed)
		_gs_ref = null
	if _dialogue_runner_ref != null and is_instance_valid(_dialogue_runner_ref):
		if _dialogue_runner_ref.has_signal("node_displayed") and _dialogue_runner_ref.is_connected("node_displayed", Callable(self, "_on_runner_node_displayed")):
			_dialogue_runner_ref.disconnect("node_displayed", Callable(self, "_on_runner_node_displayed"))
		for sig_name: String in ["dialogue_ended", "ended", "finished"]:
			if _dialogue_runner_ref.has_signal(sig_name) and _dialogue_runner_ref.is_connected(sig_name, Callable(self, "_on_runner_ended")):
				_dialogue_runner_ref.disconnect(sig_name, Callable(self, "_on_runner_ended"))
		_dialogue_runner_ref = null
	if _rpg_state != null and is_instance_valid(_rpg_state):
		if _rpg_state.has_signal("tracked_quest_changed") and _rpg_state.is_connected("tracked_quest_changed", Callable(self, "_on_r43_rpg_tracked_quest_changed")):
			_rpg_state.disconnect("tracked_quest_changed", Callable(self, "_on_r43_rpg_tracked_quest_changed"))
		if _rpg_state.has_signal("state_changed") and _rpg_state.is_connected("state_changed", Callable(self, "_on_r43_rpg_state_changed")):
			_rpg_state.disconnect("state_changed", Callable(self, "_on_r43_rpg_state_changed"))
	_story_ctrl_ref = null


func _load_fonts() -> void:
	if _font_loaded:
		return
	_font_loaded = true
	if ResourceLoader.exists(FONT_WENKAI_MED_PATH):
		_font_ui = ResourceLoader.load(FONT_WENKAI_MED_PATH, "Font")
	if ResourceLoader.exists(FONT_WENKAI_REG_PATH):
		_font_body = ResourceLoader.load(FONT_WENKAI_REG_PATH, "Font")
	if _font_body == null:
		_font_body = _font_ui
	if _font_ui == null:
		_font_ui = _font_body
	if ResourceLoader.exists(FONT_BITTER_BOLD_PATH):
		_font_num = ResourceLoader.load(FONT_BITTER_BOLD_PATH, "Font")
	if _font_num == null:
		_font_num = _font_ui
	if ResourceLoader.exists(FONT_BITTER_EXTRABOLD_PATH):
		_font_num_extra_r35 = ResourceLoader.load(FONT_BITTER_EXTRABOLD_PATH, "Font")
	if _font_num_extra_r35 == null:
		_font_num_extra_r35 = _font_num
	_mod_overlays.init_callout_fonts()


func _load_hud_textures() -> void:
	if ResourceLoader.exists(GOLD_COIN_ICON_PATH):
		var loaded: Resource = ResourceLoader.load(GOLD_COIN_ICON_PATH)
		if loaded is Texture2D:
			_gold_coin_tex = loaded as Texture2D
	if _gold_coin_tex == null:
		_gold_coin_tex = _theme.get_icon("ui_bag")
	if _sky_gold_bezel_tex == null:
		_sky_gold_bezel_tex = _build_sky_gold_bezel_texture()


static func _build_sky_gold_bezel_texture() -> Texture2D:
	var sz: int = 256
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var center: float = (float(sz) - 1.0) * 0.5
	var r_outer: float = float(sz) * 0.492
	var r_gold_in: float = float(sz) * 0.460
	var r_parch_in: float = float(sz) * 0.364
	var r_hair_in: float = float(sz) * 0.354
	for y: int in range(sz):
		for x: int in range(sz):
			var dx: float = float(x) - center
			var dy: float = float(y) - center
			var dist: float = sqrt(dx * dx + dy * dy)
			if dist > r_outer + 1.4 or dist < r_hair_in - 1.2:
				img.set_pixel(x, y, Color(0.0, 0.0, 0.0, 0.0))
			elif dist >= r_gold_in:
				var rim_t: float = clampf(1.0 - absf(dist - (r_outer + r_gold_in) * 0.5) / maxf(1.0, (r_outer - r_gold_in) * 0.60), 0.0, 1.0)
				var col: Color = Color(0.761, 0.616, 0.345, 0.98).lerp(Color(0.953, 0.855, 0.569, 1.0), rim_t * 0.78)
				if dist > r_outer:
					col.a *= clampf(1.0 - (dist - r_outer) / 1.4, 0.0, 1.0)
				img.set_pixel(x, y, col)
			elif dist >= r_parch_in:
				var band_t: float = clampf((dist - r_parch_in) / maxf(1.0, r_gold_in - r_parch_in), 0.0, 1.0)
				var col_p: Color = Color(0.984, 0.965, 0.918, 0.96).lerp(Color(0.945, 0.902, 0.808, 0.96), band_t)
				# Subtle champagne-gold compass ticks at N/E/S/W
				var on_tick: bool = (absf(dx) < 2.2 or absf(dy) < 2.2) and band_t > 0.28 and band_t < 0.82
				if on_tick:
					col_p = Color(0.761, 0.651, 0.451, 0.95)
				img.set_pixel(x, y, col_p)
			else:
				var col_h: Color = Color(0.761, 0.651, 0.451, 0.96)
				if dist < r_hair_in:
					col_h.a *= clampf(1.0 - (r_hair_in - dist) / 1.2, 0.0, 1.0)
				img.set_pixel(x, y, col_h)
	return ImageTexture.create_from_image(img)


func _init_r35_styleboxes() -> void:
	_sb_glass_std = _make_flat_box(COL_PARCHMENT_BG, COL_BORDER_CHAMPAGNE, 2, 11, 12.0, 7.0)
	_sb_glass_std.shadow_color = Color(0.22, 0.16, 0.10, 0.16)
	_sb_glass_std.shadow_size = 6
	_sb_glass_std.shadow_offset = Vector2(0.0, 2.0)

	_sb_glass_sub = _make_flat_box(COL_PARCHMENT_SUB, COL_BORDER_CHAMPAGNE, 1, 8, 8.0, 3.0)
	_sb_glass_gold = _make_flat_box(COL_PARCHMENT_ELEV, COL_BORDER_GOLD, 2, 11, 10.0, 6.0)
	_sb_glass_gold.shadow_color = Color(0.75, 0.56, 0.22, 0.22)
	_sb_glass_gold.shadow_size = 6
	_sb_glass_gold.shadow_offset = Vector2(0.0, 2.0)

	_sb_glass_elev = _make_flat_box(COL_PARCHMENT_ELEV, COL_BORDER_GOLD, 2, 12, 12.0, 8.0)
	_sb_glass_elev.shadow_color = Color(0.22, 0.16, 0.10, 0.18)
	_sb_glass_elev.shadow_size = 7
	_sb_glass_danger = _make_flat_box(Color(0.776, 0.286, 0.259, 0.95), Color("#FFE0B8"), 2, 10, 12.0, 6.0)
	_sb_btn_glass_norm = _make_flat_box(COL_PARCHMENT_ELEV, COL_BORDER_CHAMPAGNE, 2, 10, 10.0, 6.0)
	_sb_keycap = _make_flat_box(Color(1.0, 0.976, 0.906, 0.98), COL_BORDER_GOLD, 2, 7, 7.0, 2.5)

	_sb_badge_leader = _make_flat_box(Color("#EBC36B"), Color("#FFF4C2"), 1, 6, 6.0, 1.5)
	_sb_badge_aggro = _make_flat_box(COL_DANGER_CRIMSON_LIGHT, Color("#FFD6B8"), 1, 6, 6.0, 1.5)
	_sb_party_aggro = _make_flat_box(Color(0.996, 0.949, 0.929, 0.94), COL_DANGER_CRIMSON_LIGHT, 2, 10, 10.0, 6.0)

	_sb_combo_break = _make_flat_box(COL_CELADON_FILL, COL_CELADON_BORDER, 2, 7, 8.0, 2.0)
	_sb_combo_topple = _make_flat_box(Color(0.992, 0.941, 0.816, 0.96), COL_BORDER_GOLD, 2, 7, 8.0, 2.0)
	_sb_combo_shatter = _make_flat_box(COL_DANGER_CRIMSON_LIGHT, Color("#FFE09E"), 2, 7, 8.0, 2.0)
	_sb_stance_iron = _make_flat_box(Color(0.929, 0.910, 0.871, 0.95), Color(0.541, 0.502, 0.439, 0.95), 1, 7, 8.0, 2.0)
	_sb_vuln_coral = _make_flat_box(COL_BREAK_CORAL_LIGHT, Color("#FFE2C4"), 1, 7, 8.0, 2.0)

	_sb_tag_pos = _make_flat_box(COL_CELADON_FILL, COL_CELADON_BORDER, 1, 6, 6.0, 1.5)
	_sb_tag_combo = _make_flat_box(Color(0.992, 0.941, 0.816, 0.96), COL_BORDER_GOLD, 1, 6, 6.0, 1.5)

	_sb_bar_fill_gold = StyleBoxFlat.new()
	_sb_bar_fill_gold.bg_color = COL_BORDER_GOLD
	_sb_bar_fill_gold.set_corner_radius_all(3)
	_sb_bar_fill_sky = StyleBoxFlat.new()
	_sb_bar_fill_sky.bg_color = COL_RESONANCE_TEAL_LIGHT
	_sb_bar_fill_sky.set_corner_radius_all(3)
	_sb_bar_fill_teal = StyleBoxFlat.new()
	_sb_bar_fill_teal.bg_color = Color(0.68, 0.62, 0.52, 0.72)
	_sb_bar_fill_teal.set_corner_radius_all(3)

	_sb_chain_cur = _make_flat_box(Color(0.992, 0.941, 0.816, 0.96), COL_BORDER_GOLD, 2, 8, 10.0, 4.0)
	_sb_chain_done = _make_flat_box(COL_CELADON_FILL, COL_CELADON_BORDER, 1, 8, 10.0, 4.0)

	_ensure_theme()
	_sb_menu_card_bright = _theme.make_menu_card_style(14, true)
	_sb_banner_bright_victory = _make_flat_box(COL_PARCHMENT_ELEV, COL_BORDER_GOLD, 3, 18, 28.0, 18.0)
	_sb_banner_bright_victory.shadow_color = Color(0.22, 0.16, 0.10, 0.22)
	_sb_banner_bright_victory.shadow_size = 16
	_sb_banner_bright_retreat = _make_flat_box(COL_PARCHMENT_BG, COL_CELADON_BORDER, 3, 18, 28.0, 18.0)
	_sb_banner_badge_bright = _make_flat_box(COL_TAG_PARCHMENT, COL_BORDER_CHAMPAGNE, 1, 10, 12.0, 6.0)

	_sb_banner_timer_bg = StyleBoxFlat.new()
	_sb_banner_timer_bg.bg_color = COL_HP_TRACK_LIGHT
	_sb_banner_timer_bg.set_corner_radius_all(3)
	_sb_banner_timer_fill = StyleBoxFlat.new()
	_sb_banner_timer_fill.bg_color = COL_RESONANCE_TEAL_LIGHT
	_sb_banner_timer_fill.set_corner_radius_all(3)

	_sb_elev_active = _make_flat_box(Color(0.988, 0.929, 0.776, 0.96), COL_BORDER_GOLD, 2, 8, 14.0, 6.0)
	_sb_elev_hover = _make_flat_box(COL_CELADON_FILL, COL_CELADON_BORDER, 1, 8, 14.0, 6.0)
	_sb_elev_idle = StyleBoxEmpty.new()


func _init_r38_styleboxes() -> void:
	if _r38_styles_ready:
		return
	_r38_styles_ready = true

	_sb_r38_leash_panel = _make_flat_box(Color(0.996, 0.945, 0.847, 0.95), COL_BREAK_CORAL_LIGHT, 2, 10, 12.0, 5.0)
	_sb_r38_decay_pill = _make_flat_box(Color(0.992, 0.941, 0.816, 0.96), COL_BORDER_CHAMPAGNE, 1, 6, 7.0, 2.0)
	_sb_r38_taunt_pill = _make_flat_box(COL_DANGER_CRIMSON_LIGHT, Color("#FFD6B8"), 2, 6, 7.0, 2.0)

	_sb_r38_aggro_track = StyleBoxFlat.new()
	_sb_r38_aggro_track.bg_color = COL_HP_TRACK_LIGHT
	_sb_r38_aggro_track.set_corner_radius_all(3)
	_sb_r38_aggro_calm = StyleBoxFlat.new()
	_sb_r38_aggro_calm.bg_color = COL_RESONANCE_TEAL_LIGHT
	_sb_r38_aggro_calm.set_corner_radius_all(3)
	_sb_r38_aggro_warn = StyleBoxFlat.new()
	_sb_r38_aggro_warn.bg_color = Color("#E09B32")
	_sb_r38_aggro_warn.set_corner_radius_all(3)
	_sb_r38_aggro_hot = StyleBoxFlat.new()
	_sb_r38_aggro_hot.bg_color = COL_DANGER_CRIMSON_LIGHT
	_sb_r38_aggro_hot.set_corner_radius_all(3)

	_sb_r38_pill_cd = _make_flat_box(COL_PARCHMENT_SUB, COL_BORDER_CHAMPAGNE, 1, 8, 8.0, 2.5)
	_sb_r38_pill_buff = _make_flat_box(COL_CELADON_FILL, COL_CELADON_BORDER, 1, 8, 8.0, 2.5)

	_sb_r38_pill_tones = {
		"default": _make_flat_box(COL_CELADON_FILL, COL_CELADON_BORDER, 1, 8, 8.0, 2.5),
		"break": _make_flat_box(COL_CELADON_FILL, COL_CELADON_BORDER, 1, 8, 8.0, 2.5),
		"taunt": _make_flat_box(Color(0.988, 0.906, 0.875, 0.96), COL_BREAK_CORAL_LIGHT, 1, 8, 8.0, 2.5),
		"heal": _make_flat_box(Color(0.886, 0.957, 0.918, 0.96), COL_HP_EMERALD_LIGHT, 1, 8, 8.0, 2.5),
		"buff": _make_flat_box(COL_CELADON_FILL, COL_CELADON_BORDER, 1, 8, 8.0, 2.5),
		"gold": _make_flat_box(Color(0.992, 0.941, 0.816, 0.96), COL_BORDER_GOLD, 1, 8, 8.0, 2.5),
		"topple": _make_flat_box(Color(0.992, 0.941, 0.816, 0.96), COL_BORDER_GOLD, 1, 8, 8.0, 2.5),
		"shatter": _make_flat_box(Color(0.988, 0.906, 0.875, 0.96), COL_DANGER_CRIMSON_LIGHT, 1, 8, 8.0, 2.5),
	}

	_sb_r38_banner_map = {
		"default": _make_flat_box(COL_PARCHMENT_BG, COL_BORDER_CHAMPAGNE, 1, 8, 9.0, 2.5),
		"wind": _make_flat_box(COL_CELADON_FILL, COL_CELADON_BORDER, 1, 8, 9.0, 2.5),
		"fire": _make_flat_box(Color(0.988, 0.914, 0.882, 0.95), COL_BREAK_CORAL_LIGHT, 1, 8, 9.0, 2.5),
		"ice": _make_flat_box(COL_CELADON_FILL, COL_CELADON_BORDER, 1, 8, 9.0, 2.5),
		"heal": _make_flat_box(Color(0.886, 0.957, 0.918, 0.95), COL_HP_EMERALD_LIGHT, 1, 8, 9.0, 2.5),
		"gold": _make_flat_box(Color(0.992, 0.941, 0.816, 0.95), COL_BORDER_GOLD, 1, 8, 9.0, 2.5),
		"white": _make_flat_box(COL_PARCHMENT_ELEV, COL_BORDER_CHAMPAGNE, 1, 8, 9.0, 2.5),
	}

	_sb_r38_bubble_map = {
		"default": _make_flat_box(Color(0.988, 0.969, 0.922, 0.95), COL_BORDER_CHAMPAGNE, 2, 9, 10.0, 4.0),
		"wind": _make_flat_box(Color(0.988, 0.969, 0.922, 0.95), COL_BORDER_CHAMPAGNE, 2, 9, 10.0, 4.0),
		"fire": _make_flat_box(Color(0.988, 0.969, 0.922, 0.95), COL_BORDER_CHAMPAGNE, 2, 9, 10.0, 4.0),
		"ice": _make_flat_box(Color(0.988, 0.969, 0.922, 0.95), COL_BORDER_CHAMPAGNE, 2, 9, 10.0, 4.0),
		"heal": _make_flat_box(Color(0.988, 0.969, 0.922, 0.95), COL_BORDER_CHAMPAGNE, 2, 9, 10.0, 4.0),
		"gold": _make_flat_box(Color(0.988, 0.969, 0.922, 0.95), COL_BORDER_CHAMPAGNE, 2, 9, 10.0, 4.0),
		"white": _make_flat_box(Color(0.988, 0.969, 0.922, 0.95), COL_BORDER_CHAMPAGNE, 2, 9, 10.0, 4.0),
	}
	for b_sb: Variant in _sb_r38_bubble_map.values():
		if b_sb is StyleBoxFlat:
			var sbf: StyleBoxFlat = b_sb as StyleBoxFlat
			sbf.shadow_color = Color(0.22, 0.16, 0.10, 0.14)
			sbf.shadow_size = 4
			sbf.shadow_offset = Vector2(0.0, 1.5)

	_sb_r38_art_synergy = _make_flat_box(Color(0.996, 0.965, 0.875, 0.96), COL_BORDER_GOLD, 2, 10, 10.0, 6.0)
	_sb_r38_synergy_glow = _make_flat_box(Color(0.95, 0.78, 0.32, 0.18), COL_BORDER_GOLD, 2, 12, 0.0, 0.0)
	_sb_r38_synergy_pill = _make_flat_box(Color("#EBC36B"), Color("#FFF4C2"), 1, 6, 6.0, 1.0)
	_sb_r38_feed_card = _make_flat_box(COL_PARCHMENT_BG, COL_BORDER_CHAMPAGNE, 2, 10, 12.0, 8.0)
	_sb_r38_feed_card.shadow_color = Color(0.22, 0.16, 0.10, 0.15)
	_sb_r38_feed_card.shadow_size = 5


static func _make_flat_box(
	bg_col: Color,
	border_col: Color,
	border_w: int = 1,
	radius: int = 10,
	pad_h: float = 10.0,
	pad_v: float = 6.0
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.border_color = border_col
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	return sb


func _style_label(lbl: Label, font_res: Font, fsize: int, col: Color, with_dark_outline: bool = false) -> void:
	if lbl == null:
		return
	if font_res != null:
		lbl.add_theme_font_override("font", font_res)
	lbl.add_theme_font_size_override("font_size", fsize)
	lbl.add_theme_color_override("font_color", col)
	if with_dark_outline:
		lbl.add_theme_color_override("font_outline_color", Color(0.16, 0.11, 0.07, 0.94))
		lbl.add_theme_constant_override("outline_size", 3)
	else:
		lbl.add_theme_constant_override("outline_size", 0)


func _apply_lbl(lbl: Label, font_res: Font, fsize: int, col: Color, outline: bool = false) -> void:
	_style_label(lbl, font_res, fsize, col, outline)


func _style_btn_glass(btn: Button, gold_rim: bool = false) -> void:
	if btn == null:
		return
	if _font_ui != null:
		btn.add_theme_font_override("font", _font_ui)
	var base: StyleBoxFlat = _sb_glass_gold if gold_rim else _sb_btn_glass_norm
	var hov := base.duplicate() as StyleBoxFlat
	hov.bg_color = Color(0.996, 0.969, 0.894, 0.97)
	hov.border_color = COL_BORDER_GOLD
	var prs := base.duplicate() as StyleBoxFlat
	prs.bg_color = Color(0.949, 0.902, 0.800, 0.97)
	prs.border_color = Color(0.722, 0.541, 0.220, 1.0)
	btn.add_theme_stylebox_override("normal", base)
	btn.add_theme_stylebox_override("hover", hov)
	btn.add_theme_stylebox_override("pressed", prs)
	btn.add_theme_stylebox_override("focus", hov)
	btn.add_theme_color_override("font_color", COL_INK_WALNUT)
	btn.add_theme_color_override("font_hover_color", COL_INK_WALNUT)
	btn.add_theme_color_override("font_pressed_color", COL_INK_WALNUT)


func _style_btn_bright(btn: Button, primary: bool = false) -> void:
	if btn == null:
		return
	if _font_ui != null:
		btn.add_theme_font_override("font", _font_ui)
	var base: StyleBoxFlat = _make_flat_box(
		COL_CELADON_FILL if primary else COL_PARCHMENT_ELEV,
		COL_CELADON_BORDER if primary else COL_BORDER_CHAMPAGNE,
		1, 9, 12.0, 6.0
	)
	var hov := base.duplicate() as StyleBoxFlat
	hov.bg_color = COL_CELADON_HOVER if primary else Color(0.984, 0.941, 0.851, 0.98)
	hov.border_color = COL_BORDER_GOLD
	var prs := base.duplicate() as StyleBoxFlat
	prs.bg_color = Color(0.714, 0.878, 0.906, 0.98) if primary else Color(0.949, 0.886, 0.745, 0.98)
	btn.add_theme_stylebox_override("normal", base)
	btn.add_theme_stylebox_override("hover", hov)
	btn.add_theme_stylebox_override("pressed", prs)
	btn.add_theme_stylebox_override("focus", hov)
	var col: Color = COL_CELADON_INK if primary else COL_INK_WALNUT
	btn.add_theme_color_override("font_color", col)
	btn.add_theme_color_override("font_hover_color", col)
	btn.add_theme_color_override("font_pressed_color", col)


func _style_bar(
	bar: ProgressBar,
	track_col: Color,
	fill_col: Color,
	radius: int = 5,
	border_col: Color = Color(0.761, 0.651, 0.451, 0.75)
) -> void:
	if bar == null:
		return
	var sb_bg := StyleBoxFlat.new()
	sb_bg.bg_color = track_col
	sb_bg.border_color = border_col
	sb_bg.set_border_width_all(1)
	sb_bg.set_corner_radius_all(radius)
	var sb_fill := StyleBoxFlat.new()
	sb_fill.bg_color = fill_col
	sb_fill.set_corner_radius_all(max(1, radius - 1))
	bar.add_theme_stylebox_override("background", sb_bg)
	bar.add_theme_stylebox_override("fill", sb_fill)


static func _tone_text_color(tone: String) -> Color:
	match tone:
		"gold":
			return Color("#8F5F16")
		"wind", "teal":
			return Color("#1B4A54")
		"fire":
			return Color("#A83E1B")
		"ice":
			return Color("#1B527A")
		"heal":
			return Color("#17593B")
		"red":
			return Color("#9E2924")
		"purple":
			return Color("#593385")
		_:
			return Color("#3A2B1F")


static func _resolve_skill_tone(elem_s: String, kind_s: String, text_s: String) -> String:
	var el := elem_s.to_lower()
	if el == "wind" or el == "anemo":
		return "wind"
	if el == "fire" or el == "flame":
		return "fire"
	if el == "ice" or el == "water":
		return "ice"
	if el == "heal" or el == "holy":
		return "heal"
	if kind_s == "heal" or text_s.find("治疗") >= 0 or text_s.find("治愈") >= 0:
		return "heal"
	if text_s.find("破防") >= 0 or text_s.find("浮空") >= 0 or text_s.find("猛击") >= 0 or text_s.find("风") >= 0:
		return "gold"
	return "white"


func _get_viewport_size_safe() -> Vector2:
	var tree := get_tree()
	if tree != null:
		var r := tree.get_root()
		if r != null and r.size.x > 0 and r.size.y > 0:
			return Vector2(r.size)
	return Vector2(1600.0, 900.0)


func _scale_factor(vp: Vector2) -> float:
	var sx := vp.x / float(max(1, _base_res_w))
	var sy := vp.y / float(max(1, _base_res_h))
	return clampf(minf(sx, sy), 0.72, 1.35)


func _build_ui() -> void:
	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	_mod_explore.build_vignette_and_fade()
	_mod_minimap.build_minimap()
	_mod_explore.build_explore_hud()
	_mod_dialogue.build_dialogue_and_prompt()
	_mod_explore.build_overlays_help_and_elevator()
	_mod_combat.build_combat_hud()
	_mod_overlays.build_callout_pool()
	_mod_overlays.build_ally_feed()
	_mod_overlays.build_chain_overlay()
	_mod_overlays.build_cutin_banner()
	_mod_overlays.build_victory_modal()
	_mod_dialogue.apply_bright_restyle()


func _on_viewport_resized() -> void:
	_apply_layout()


func _apply_layout() -> void:
	if _root == null:
		return
	var vp := _get_viewport_size_safe()
	var s := _scale_factor(vp)
	var margin := roundf(18.0 * s)
	var map_d := roundf(float(_spec.get("minimap_size_px", 174)) * s)
	_last_vp = vp

	if _vignette_rect != null:
		_vignette_rect.position = Vector2.ZERO
		_vignette_rect.size = vp
	if _fade_rect != null:
		_fade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	if _minimap_wrap != null:
		_minimap_wrap.position = Vector2(vp.x - margin - map_d, roundf(12.0 * s))
		_minimap_wrap.size = Vector2(map_d, map_d)
	if _minimap_canvas != null:
		_minimap_canvas.set_anchors_preset(Control.PRESET_TOP_LEFT)
		_minimap_canvas.position = Vector2.ZERO
		_minimap_canvas.size = Vector2(map_d, map_d)
	if _minimap_arrow_overlay != null:
		_minimap_arrow_overlay.set_anchors_preset(Control.PRESET_TOP_LEFT)
		_minimap_arrow_overlay.position = Vector2.ZERO
		_minimap_arrow_overlay.size = Vector2(map_d, map_d)
	var map_i := int(roundf(map_d))
	_mod_minimap.sync_static_minimap_caches(Vector2i(map_i, map_i))
	_mod_minimap.ensure_arrow_overlay_order()
	_mod_minimap.layout_compass_badge(map_d, s)

	_mod_explore.layout_explore(vp, s, margin, map_d)
	_mod_dialogue.layout_dialogue_and_prompt()
	_mod_explore.layout_help_and_elevator(vp, s, margin)
	_mod_combat.layout_combat(vp, s, margin)
	_mod_overlays.configure_callout_buckets(s)
	_mod_overlays.layout_ally_feed(vp, s, margin)
	_mod_overlays.layout_cutin(vp, s)
	_mod_overlays.layout_victory_banner(vp, s, margin)


func _sync_component_visibility() -> void:
	if _root != null:
		_root.visible = _hud_visible
	var hide_for_seal := _r41_seal_cutscene_active
	var show_explore := _hud_visible and (not _in_combat_hud) and (not _cinema_mode_active) and (not hide_for_seal)
	var show_combat := _hud_visible and _in_combat_hud and (not _cinema_mode_active) and (not hide_for_seal)

	if _minimap_wrap != null:
		_minimap_wrap.visible = show_explore and (not _in_isolated_pocket)
	if _r35_explore_root != null:
		_r35_explore_root.visible = show_explore
	if _squad_wrap != null:
		_squad_wrap.visible = show_explore and (not _dlg_open)
	if _settings_popover != null:
		_settings_popover.visible = show_explore and _settings_open and (not _dlg_open)
	if _exp_quick_wrap != null:
		_exp_quick_wrap.visible = show_explore and (not _dlg_open)
	if _settings_btn != null:
		_settings_btn.visible = show_explore and (not _dlg_open)
	if _help_expanded_panel != null:
		_help_expanded_panel.visible = show_explore and (not _dlg_open)
	if _audio_mute_btn != null:
		_audio_mute_btn.visible = _hud_visible and (not _cinema_mode_active) and (not hide_for_seal) and (not _dlg_open)
	if _cutin_layer != null and hide_for_seal:
		_cutin_layer.visible = false
		_cutin_layer.modulate.a = 0.0
	if _cmb_chain_overlay != null and hide_for_seal:
		_cmb_chain_overlay.visible = false

	if _r35_combat_root != null:
		_r35_combat_root.visible = show_combat
	if _cmb_ally_feed_panel != null:
		_cmb_ally_feed_panel.visible = show_combat and (_r38_feed_line_count > 0)
	if _r35_callout_layer != null:
		_r35_callout_layer.visible = _hud_visible and (not hide_for_seal) and (_in_combat_hud or _showcase_preview)

	if _dlg_wrap != null:
		_dlg_wrap.visible = _hud_visible and (not hide_for_seal) and (_dlg_open or _showcase_preview)
	if _dlg_click_catcher != null:
		_dlg_click_catcher.visible = _hud_visible and (not hide_for_seal) and (_dlg_open or _showcase_preview) and (not _dlg_choice_open)
		_dlg_click_catcher.mouse_filter = Control.MOUSE_FILTER_IGNORE if _dlg_choice_open else Control.MOUSE_FILTER_STOP
	if _dlg_open and (not hide_for_seal):
		_mod_dialogue.layout_prompt_position()
	elif _prompt_panel != null:
		_prompt_panel.visible = show_explore and _prompt_open and (not _elev_open)

	if _elev_panel != null:
		_elev_panel.visible = show_explore and _elev_open
	if _r35_victory_panel != null:
		_r35_victory_panel.visible = _hud_visible and (not hide_for_seal) and (_victory_open or _result_banner_visible)
	if _r35_victory_backdrop != null:
		_r35_victory_backdrop.visible = _hud_visible and (not hide_for_seal) and _victory_open
	if _r32_toast_panel != null and not show_explore:
		_r32_toast_panel.visible = false
	if _r41_seal_cutscene_layer != null:
		_r41_seal_cutscene_layer.visible = _hud_visible and _r41_seal_cutscene_active


func _process(delta: float) -> void:
	_mod_explore.step_explore_process(delta)
	_mod_overlays.step_callout_pool(delta)
	_mod_overlays.step_result_banner(delta)
	_mod_overlays.update_cutin_anim(delta)
	_mod_combat.step_combat_pulse(delta)

	if _resident_hide_timer > 0.0 and _dlg_open:
		_resident_hide_timer -= delta
		if _resident_hide_timer <= 0.0:
			hide_dialogue()

	if _minimap_wrap != null and _minimap_wrap.visible and _minimap_canvas != null:
		_minimap_pulse_t += delta * 2.2
		if (_quest_waypoint_active or _gather_markers.size() > 0) and not (_minimap_canvas.get_parent() is SubViewport):
			_minimap_canvas.queue_redraw()
		if _minimap_arrow_overlay != null:
			_minimap_arrow_overlay.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var kev := event as InputEventKey
	if not kev.pressed or kev.echo:
		return
	var pk := kev.physical_keycode
	var kc := kev.keycode
	if _r41_seal_cutscene_active:
		if pk == KEY_ESCAPE or kc == KEY_ESCAPE or pk == KEY_SPACE or kc == KEY_SPACE or pk == KEY_ENTER or pk == KEY_KP_ENTER or kc == KEY_ENTER:
			dismiss_wind_seal_cutscene()
			get_viewport().set_input_as_handled()
			return
	if _elev_open:
		if pk == KEY_UP or pk == KEY_W or kc == KEY_UP:
			_mod_explore.move_elevator_focus(-1)
			get_viewport().set_input_as_handled()
		elif pk == KEY_DOWN or pk == KEY_S or kc == KEY_DOWN:
			_mod_explore.move_elevator_focus(1)
			get_viewport().set_input_as_handled()
		elif pk == KEY_ENTER or pk == KEY_KP_ENTER or pk == KEY_SPACE or pk == KEY_E or kc == KEY_ENTER:
			_mod_explore.confirm_elevator_stop(_elev_focus_row)
			get_viewport().set_input_as_handled()
		elif pk == KEY_ESCAPE or kc == KEY_ESCAPE:
			close_elevator_menu()
			get_viewport().set_input_as_handled()
		return

	if not handle_hotkeys_internally:
		return

	if _dlg_open:
		if _mod_dialogue.is_choice_menu_open():
			if _mod_dialogue.handle_choice_key_input(pk):
				get_viewport().set_input_as_handled()
				return
		if pk == KEY_E or pk == KEY_SPACE or pk == KEY_ENTER or pk == KEY_KP_ENTER:
			if _story_ctrl_ref != null and is_instance_valid(_story_ctrl_ref) and _story_ctrl_ref.has_method("is_story_dialogue_active") and bool(_story_ctrl_ref.call("is_story_dialogue_active")):
				if _story_ctrl_ref.has_method("handle_story_input") and bool(_story_ctrl_ref.call("handle_story_input", pk)):
					get_viewport().set_input_as_handled()
					return
			if _dialogue_runner_ref != null and is_instance_valid(_dialogue_runner_ref) and _dialogue_runner_ref.has_method("advance"):
				_dialogue_runner_ref.advance()
			elif _resident_pages.size() > 0:
				advance_resident_dialogue()
			else:
				dialogue_advance_requested.emit()
			get_viewport().set_input_as_handled()
			return

	if pk == KEY_TAB or kc == KEY_TAB:
		set_settings_popover_open(not _settings_open)
		get_viewport().set_input_as_handled()
	elif pk == KEY_M:
		audio_mute_toggled.emit()
		get_viewport().set_input_as_handled()
	elif pk == KEY_J:
		if not _in_combat_hud:
			open_quest_log_requested.emit()
			get_viewport().set_input_as_handled()
	elif pk == KEY_F:
		if not _in_combat_hud and not _dlg_open and not _elev_open:
			fast_travel_menu_requested.emit()
			get_viewport().set_input_as_handled()
	elif pk == KEY_H:
		toggle_controls_help()
		get_viewport().set_input_as_handled()


func bind_r35_systems(rpg_state, combat_engine, _ui_theme: RefCounted = null) -> void:
	if _rpg_state != null and is_instance_valid(_rpg_state) and _rpg_state != rpg_state:
		if _rpg_state.has_signal("tracked_quest_changed") and _rpg_state.is_connected("tracked_quest_changed", Callable(self, "_on_r43_rpg_tracked_quest_changed")):
			_rpg_state.disconnect("tracked_quest_changed", Callable(self, "_on_r43_rpg_tracked_quest_changed"))
		if _rpg_state.has_signal("state_changed") and _rpg_state.is_connected("state_changed", Callable(self, "_on_r43_rpg_state_changed")):
			_rpg_state.disconnect("state_changed", Callable(self, "_on_r43_rpg_state_changed"))
	_rpg_state = rpg_state
	_r35_rpg_state = rpg_state
	_r35_combat_engine = combat_engine
	if _rpg_state != null and is_instance_valid(_rpg_state):
		if _rpg_state.has_signal("tracked_quest_changed") and not _rpg_state.is_connected("tracked_quest_changed", Callable(self, "_on_r43_rpg_tracked_quest_changed")):
			_rpg_state.connect("tracked_quest_changed", Callable(self, "_on_r43_rpg_tracked_quest_changed"))
		if _rpg_state.has_signal("state_changed") and not _rpg_state.is_connected("state_changed", Callable(self, "_on_r43_rpg_state_changed")):
			_rpg_state.connect("state_changed", Callable(self, "_on_r43_rpg_state_changed"))
	if not _in_combat_hud:
		_mod_explore.refresh_explore_hud()
		_mod_explore.refresh_tracked_quest_from_rpg()


func _on_r43_rpg_tracked_quest_changed(snap: Dictionary) -> void:
	_mod_explore.apply_tracked_quest_snapshot(snap)


func _on_r43_rpg_state_changed(section: String) -> void:
	if section in ["ch1_story", "quests", "save", "reset"]:
		_mod_explore.refresh_tracked_quest_from_rpg()


func set_active_town_refs(refs: Dictionary) -> void:
	_active_town_refs = refs
	if refs.has("player_ctrl"):
		_player_ctrl_ref = refs.get("player_ctrl", null) as Node
	elif refs.has("player"):
		_player_ctrl_ref = refs.get("player", null) as Node
	if refs.has("links_builder"):
		_links_builder_ref = refs.get("links_builder", null) as Node
	elif refs.has("elevator_links"):
		_links_builder_ref = refs.get("elevator_links", null) as Node
	if refs.has("interaction_mgr"):
		_interaction_mgr_ref = refs.get("interaction_mgr", null) as Node
	elif refs.has("interaction_manager"):
		_interaction_mgr_ref = refs.get("interaction_manager", null) as Node
	if refs.has("shop_ui"):
		_shop_ui_ref = refs.get("shop_ui", null) as Node
	elif refs.has("town_services_ui"):
		_shop_ui_ref = refs.get("town_services_ui", null) as Node
	if refs.has("dialogue_runner"):
		bind_dialogue_runner(refs.get("dialogue_runner", null) as Node)
	if not _in_combat_hud:
		_mod_explore.refresh_explore_hud()


func _connect_gamestate() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return
	_gs_ref = gs
	if gs.has_signal("opened_chests_changed") and not gs.opened_chests_changed.is_connected(_on_gs_chests_changed):
		gs.opened_chests_changed.connect(_on_gs_chests_changed)
	if gs.has_signal("party_changed") and not gs.party_changed.is_connected(_on_gs_party_changed):
		gs.party_changed.connect(_on_gs_party_changed)
	if gs.has_signal("stats_changed") and not gs.stats_changed.is_connected(_on_gs_stats_changed):
		gs.stats_changed.connect(_on_gs_stats_changed)
	if gs.has_signal("quest_state_changed") and not gs.quest_state_changed.is_connected(_on_gs_quest_state_changed):
		gs.quest_state_changed.connect(_on_gs_quest_state_changed)
	if gs.has_method("get_opened_chest_count"):
		set_chest_progress(int(gs.get_opened_chest_count()), _chests_total)
	refresh_party_stats()
	_mod_explore.refresh_tracked_quest_from_rpg()


func _on_gs_chests_changed(_id: String = "") -> void:
	if _gs_ref != null and is_instance_valid(_gs_ref) and _gs_ref.has_method("get_opened_chest_count"):
		set_chest_progress(int(_gs_ref.get_opened_chest_count()), _chests_total)


func _on_gs_party_changed(_arg = null) -> void:
	refresh_party_stats()


func _on_gs_stats_changed() -> void:
	refresh_party_stats()


func _on_gs_quest_state_changed(_qid: String = "") -> void:
	_mod_explore.refresh_tracked_quest_from_rpg()


func _resolve_hero_zh(hid: String, raw_name: String = "") -> String:
	var n := raw_name.strip_edges()
	if n != "" and n.find("?") < 0:
		return n
	return str(HERO_FALLBACK_ZH.get(hid.to_lower(), "艾伦"))


func _sanitize_town_banner(text: String) -> String:
	var s := text.strip_edges()
	s = s.replace("R26 ", "").replace("R28 ", "").replace("R30 ", "").replace("R31 ", "")
	s = s.replace("R32 ", "").replace("R33 ", "").replace("R34 ", "").replace("R35 ", "")
	s = s.replace("R37 ", "").replace("R38 ", "").replace("R39 ", "").replace("R40 ", "")
	return s


func _sync_zone_ribbon_from_banner(txt: String) -> void:
	_mod_explore.sync_zone_ribbon_from_banner(txt)


var _r43_obj_sync_guard: bool = false


func _update_objective_label() -> void:
	if not _r43_obj_sync_guard and _tracked_quest_obj_text.is_empty() and _rpg_state != null and is_instance_valid(_rpg_state):
		_r43_obj_sync_guard = true
		_mod_explore.refresh_tracked_quest_from_rpg()
		_r43_obj_sync_guard = false
		return
	_mod_explore.update_objective_label()


# ---- Visibility, Vignette & Fade Layer ----

func set_hud_visible(vis: bool) -> void:
	_hud_visible = vis
	_sync_component_visibility()


func is_hud_visible() -> bool:
	return _hud_visible


func set_interior_vignette_strength(strength: float) -> void:
	if _vignette_mat != null:
		_vignette_mat.set_shader_parameter("strength", clampf(strength, 0.0, 1.0))
	if _vignette_rect != null:
		_vignette_rect.visible = strength > 0.01


func set_fade_alpha_instant(_alpha: float) -> void:
	_fade_alpha = 0.0
	if _fade_tween != null and is_instance_valid(_fade_tween):
		_fade_tween.kill()
		_fade_tween = null
	if _fade_rect != null:
		_fade_rect.color = Color(0.082, 0.055, 0.036, 0.0)
		_fade_rect.visible = false
	if _fade_layer != null:
		_fade_layer.visible = false


func fade_to_dark(_duration: float = 0.14) -> void:
	set_fade_alpha_instant(0.0)


func fade_to_clear(_duration: float = 0.16) -> void:
	set_fade_alpha_instant(0.0)


func play_fade_transition(on_mid: Callable, _fade_out_dur: float = 0.14, _fade_in_dur: float = 0.16) -> void:
	set_fade_alpha_instant(0.0)
	if on_mid.is_valid():
		on_mid.call()


func get_fade_alpha() -> float:
	return _fade_alpha


# ---- Minimap & Area Routing ----

func set_area_by_position(
	world_pos: Vector3,
	in_interior: bool = false,
	interior_title: String = "",
	floor_tag: String = ""
) -> void:
	_mod_minimap.set_area_by_position(world_pos, in_interior, interior_title, floor_tag)


func update_player_pose(
	world_pos: Vector3,
	player_yaw_deg: float,
	cam_yaw_deg: float = 0.0,
	in_interior: bool = false
) -> void:
	_mod_minimap.update_player_pose(world_pos, player_yaw_deg, cam_yaw_deg, in_interior)


func get_minimap_domain() -> String:
	return _mod_minimap.get_minimap_domain()


func set_npc_markers(npcs: Array) -> void:
	_mod_minimap.set_npc_markers(npcs)


func set_chest_markers(chests: Array) -> void:
	_mod_minimap.set_chest_markers(chests)


func set_monster_markers(markers: Array[Dictionary]) -> void:
	_mod_minimap.set_monster_markers(markers)


func set_gather_markers(markers: Array) -> void:
	_mod_minimap.set_gather_markers(markers)


func set_quest_waypoint(pos: Variant, label: String = "") -> void:
	_mod_minimap.set_quest_waypoint(pos, label)


func clear_quest_waypoint() -> void:
	_mod_minimap.clear_quest_waypoint()


func sync_r26_markers(npcs: Array, chests: Array, monsters: Array[Dictionary] = [], gathers: Array = []) -> void:
	set_npc_markers(npcs)
	set_chest_markers(chests)
	if monsters.size() > 0:
		set_monster_markers(monsters)
	if gathers.size() > 0:
		set_gather_markers(gathers)


# ---- Explore HUD Forwarders ----

func show_area_banner(area_text: String, _animate: bool = true) -> void:
	_cached_area_banner = _sanitize_town_banner(area_text)
	_sync_zone_ribbon_from_banner(_cached_area_banner)
	if _banner_lbl != null:
		_banner_lbl.text = _cached_area_banner


func set_objective_text(text: String) -> void:
	_objective_override = text.strip_edges()
	_cached_objective_text = _objective_override
	_update_objective_label()


func set_chest_progress(opened: int, total: int = 36) -> void:
	_chests_opened = max(0, opened)
	_chests_total = max(1, total)
	if _exp_chest_lbl != null:
		var t: String = "宝箱 %d/%d" % [_chests_opened, _chests_total]
		_prev_chest_txt = t
		_exp_chest_lbl.text = t


func get_chest_progress() -> Dictionary:
	return {"opened": _chests_opened, "total": _chests_total}


func refresh_party_stats() -> void:
	if _in_combat_hud:
		_deferred_explore_refresh = true
		return
	_mod_explore.refresh_explore_hud()


func set_party_stats_override(members: Array) -> void:
	_party_stats_override = members.duplicate(true)
	if not _in_combat_hud:
		_mod_explore.refresh_explore_hud()


func clear_party_stats_override() -> void:
	_party_stats_override.clear()
	if not _in_combat_hud:
		_mod_explore.refresh_explore_hud()


func refresh_r35_explore_hud() -> void:
	if _in_combat_hud:
		_deferred_explore_refresh = true
		return
	_mod_explore.refresh_explore_hud()
	_mod_explore.refresh_tracked_quest_from_rpg()


func refresh_tracked_quest_from_rpg() -> void:
	_mod_explore.refresh_tracked_quest_from_rpg()


func apply_tracked_quest_snapshot(snap: Dictionary) -> void:
	_mod_explore.apply_tracked_quest_snapshot(snap)


func update_out_of_combat_regen_hud(regen_snap: Dictionary) -> void:
	_mod_explore.update_out_of_combat_regen_hud(regen_snap)


func show_wind_seal_awakening_banner(title_zh: String = "风印已唤醒", subtitle_zh: String = "战后回气与风钟加护已激活") -> void:
	_mod_explore.show_wind_seal_awakening_banner(title_zh, subtitle_zh)


func dismiss_wind_seal_cutscene() -> void:
	_mod_explore.dismiss_wind_seal_cutscene()


func hide_wind_seal_banner() -> void:
	if _r41_seal_cutscene_active:
		_mod_explore.dismiss_wind_seal_cutscene()
	_r40_seal_banner_timer = 0.0
	if _r40_seal_banner != null:
		_r40_seal_banner.visible = false
		_r40_seal_banner.modulate.a = 1.0
		_r40_seal_banner.z_index = 0


func is_wind_seal_cutscene_active() -> bool:
	return _r41_seal_cutscene_active


func set_settings_popover_open(open: bool) -> void:
	_settings_open = open
	if open:
		_mod_explore.refresh_settings_button_labels()
	_sync_component_visibility()
	_apply_layout()


func is_settings_popover_open() -> bool:
	return _settings_open


func set_controls_help_expanded(expanded: bool) -> void:
	_controls_help_expanded = expanded
	if _help_rows_margin != null:
		_help_rows_margin.visible = expanded
	if _help_rows_vbox != null:
		_help_rows_vbox.visible = expanded
	if _help_header_btn != null:
		_help_header_btn.text = "操作指南 [H] [-]" if expanded else "操作指南 [H] [+]"
	_apply_layout()
	controls_help_toggled.emit(expanded)


func toggle_controls_help() -> void:
	set_controls_help_expanded(not _controls_help_expanded)


func is_controls_help_expanded() -> bool:
	return _controls_help_expanded


func get_bottom_right_reserved_height() -> float:
	if _help_expanded_panel != null and _help_expanded_panel.visible:
		return _help_expanded_panel.size.y + 36.0
	return 60.0


func set_camera_mode_badge(mode_name: String, label_zh: String = "") -> void:
	var m_norm: String = mode_name.strip_edges().to_lower()
	if m_norm.is_empty():
		m_norm = "overhead"
	_cam_mode_name = "free_3d" if ("free" in m_norm or "自由" in m_norm) else m_norm
	var clean_lbl: String = label_zh.strip_edges()
	if clean_lbl.is_empty():
		clean_lbl = "自由 3D（大仰俯角）" if _cam_mode_name == "free_3d" else "HD-2D 广域俯视角"
	_cam_mode_label_zh = clean_lbl
	if _cam_mode_lbl != null:
		_cam_mode_lbl.text = "视角 [V]：%s" % _cam_mode_label_zh
	_mod_explore.refresh_settings_button_labels()
	_sync_component_visibility()


func set_space_floor_badge(space_title: String, floor_label: String = "") -> void:
	_space_title_text = space_title.strip_edges()
	_floor_label_text = floor_label.strip_edges()
	_has_explicit_space_floor = (not _space_title_text.is_empty()) or (not _floor_label_text.is_empty())
	var text: String = ""
	if not _space_title_text.is_empty() and not _floor_label_text.is_empty():
		if _floor_label_text in _space_title_text:
			text = _space_title_text
		else:
			text = "%s · %s" % [_space_title_text, _floor_label_text]
	elif not _space_title_text.is_empty():
		text = _space_title_text
	else:
		text = _floor_label_text
	if _space_floor_lbl != null:
		_space_floor_lbl.text = text


func set_auto_3d_interior_badge(enabled: bool) -> void:
	_auto_3d_interior_enabled = enabled
	if _auto_3d_lbl != null:
		_auto_3d_lbl.text = "进门自动3D [I]：%s" % ("开" if _auto_3d_interior_enabled else "关")
	_mod_explore.refresh_settings_button_labels()
	_sync_component_visibility()


func set_isolated_pocket_mode(active: bool, _pocket_name: String = "") -> void:
	_in_isolated_pocket = active
	_sync_component_visibility()


func set_door_prompt(visible_flag: bool, text: String = "") -> void:
	_door_prompt_active = visible_flag
	_door_prompt_text = text.strip_edges()
	if _door_prompt_active and not _door_prompt_text.is_empty():
		if not _elev_open and not _dlg_open:
			show_interact_prompt(_door_prompt_text)
	else:
		var has_mgr_prompt: bool = false
		if _interaction_mgr_ref != null and is_instance_valid(_interaction_mgr_ref):
			var ap_v: Variant = _interaction_mgr_ref.get("_active_prompt")
			if ap_v is Dictionary and not (ap_v as Dictionary).is_empty():
				has_mgr_prompt = true
		if not has_mgr_prompt and not _showcase_preview:
			hide_interact_prompt()
	_update_objective_label()


func set_audio_muted(muted: bool) -> void:
	_audio_muted = muted
	sync_audio_mute_button()


func sync_audio_mute_button() -> void:
	var mute_i := 1 if _audio_muted else 0
	if mute_i == _prev_audio_muted_ui:
		return
	_prev_audio_muted_ui = mute_i
	if _audio_mute_btn != null:
		_audio_mute_btn.text = "[M] 音效:关" if _audio_muted else "[M] 音效:开"


func show_toast(msg: String, dur: float = 2.6) -> void:
	_mod_explore.show_toast(msg, dur)


func clear_toast_instant() -> void:
	_mod_explore.clear_toast_instant()


func open_elevator_menu(stop_idx: int = 2) -> void:
	_mod_explore.open_elevator_menu(stop_idx)


func close_elevator_menu() -> void:
	if not _elev_open:
		return
	_elev_open = false
	_sync_component_visibility()
	elevator_menu_closed.emit()


func is_elevator_menu_open() -> bool:
	return _elev_open


func set_elevator_current_stop(stop_idx: int) -> void:
	_elev_current_stop = clampi(stop_idx, 0, 2)
	if _elev_open:
		_mod_explore.refresh_elevator_rows()


# ---- Dialogue & Interact Prompt Forwarders ----

func show_interact_prompt(label_text: String) -> void:
	_mod_dialogue.show_interact_prompt(label_text)


func hide_interact_prompt() -> void:
	_mod_dialogue.hide_interact_prompt()


func is_interact_prompt_visible() -> bool:
	return _prompt_open


func show_dialogue(speaker_name: String, portrait_id: String, expr_idx: int, text: String, page_hint: String = "") -> void:
	_mod_dialogue.show_dialogue(speaker_name, portrait_id, expr_idx, text, page_hint)


func hide_dialogue() -> void:
	_mod_dialogue.hide_dialogue()


func is_dialogue_visible() -> bool:
	return _dlg_open


func show_resident_dialogue(npc_id: String, speaker_name: String, text: String, auto_hide_sec: float = 3.2) -> void:
	_mod_dialogue.show_resident_dialogue(npc_id, speaker_name, text, auto_hide_sec)


func show_resident_dialogue_pages(npc_id: String, speaker_name: String, pages: Array, auto_hide_sec: float = 0.0) -> void:
	_mod_dialogue.show_resident_dialogue_pages(npc_id, speaker_name, pages, auto_hide_sec)


func advance_resident_dialogue() -> void:
	_mod_dialogue.advance_resident_dialogue()


func bind_dialogue_runner(runner: Node) -> void:
	_mod_dialogue.bind_dialogue_runner(runner)


func bind_story_controller(ctrl: Node) -> void:
	_story_ctrl_ref = ctrl


func show_dialogue_choices(prompt_text: String, speaker_name: String, portrait_id: String, expr_idx: int, choices: Array, on_selected: Callable) -> void:
	_mod_dialogue.show_dialogue_choices(prompt_text, speaker_name, portrait_id, expr_idx, choices, on_selected)


func hide_dialogue_choices() -> void:
	_mod_dialogue.hide_dialogue_choices()


func is_choice_menu_open() -> bool:
	return _mod_dialogue.is_choice_menu_open()


func handle_choice_key_input(physical_keycode: int) -> bool:
	return _mod_dialogue.handle_choice_key_input(physical_keycode)


func get_dialogue_choice_diagnostics() -> Dictionary:
	return {
		"choice_menu_open": is_choice_menu_open(),
		"choice_count": _dlg_choice_items.size(),
		"choice_focus_idx": _dlg_choice_focus_idx,
		"click_catcher_visible": _dlg_click_catcher != null and _dlg_click_catcher.visible,
	}


func _on_runner_node_displayed(sid, nd) -> void:
	if nd is Dictionary:
		var d: Dictionary = nd as Dictionary
		var spk: String = str(d.get("speaker", d.get("name_zh", "晨风镇居民")))
		var pid: String = str(d.get("portrait_id", d.get("speaker_id", sid)))
		var expr: int = int(d.get("expr", d.get("expression", 0)))
		var txt: String = str(d.get("text", d.get("line", "")))
		var hint: String = str(d.get("hint", ""))
		show_dialogue(spk, pid, expr, txt, hint)


func _on_runner_ended(_a = null, _b = null, _c = null) -> void:
	hide_dialogue()


# ---- Combat & Overlay Forwarders ----

func update_combat_hud(snap: Dictionary, cam_3d: Camera3D = null) -> void:
	var was_in_combat := _in_combat_hud
	_mod_combat.update_combat_hud(snap, cam_3d)
	if was_in_combat and not _in_combat_hud and _deferred_explore_refresh:
		_deferred_explore_refresh = false
		_mod_explore.refresh_explore_hud()


func _update_chain_attack_overlay(chain: Dictionary) -> void:
	_mod_overlays.update_chain_attack_overlay(chain)


func push_combat_callout(event: Dictionary, cam_3d: Camera3D = null) -> void:
	_mod_overlays.push_combat_callout(event, cam_3d)


func clear_combat_callouts() -> void:
	_mod_overlays.clear_combat_callouts()


func prewarm_r38_combat_glyphs() -> void:
	_mod_combat.prewarm_r38_combat_glyphs()


func show_cinema_cutin(hero_id: String, art_name: String, step_idx: int = 1, mult: float = 1.0, elem_hex: String = "#64F5C8") -> void:
	_mod_overlays.show_cinema_cutin(hero_id, art_name, step_idx, mult, elem_hex)


func hide_cinema_cutin() -> void:
	_mod_overlays.hide_cinema_cutin()


func set_cutin_showcase_pinned(pinned: bool) -> void:
	_cutin_showcase_pinned = pinned
	if not pinned:
		hide_cinema_cutin()


func is_cinema_cutin_visible() -> bool:
	return _cutin_active or (_cutin_layer != null and _cutin_layer.visible and _cutin_layer.modulate.a > 0.05)


func set_cinema_mode(active: bool) -> void:
	_cinema_mode_active = active
	_sync_component_visibility()


func show_battle_result_banner(result: Dictionary) -> void:
	_mod_overlays.show_battle_result_banner(result)


func hide_battle_result_banner() -> void:
	_mod_overlays.hide_battle_result_banner()


func is_result_banner_visible() -> bool:
	return _result_banner_visible


func show_victory_modal(summary: Dictionary) -> void:
	var res := summary.duplicate(true)
	if not res.has("outcome"):
		res["outcome"] = "victory"
	show_battle_result_banner(res)


func hide_victory_modal() -> void:
	hide_battle_result_banner()


# ---- Showcase Preview Modes ----

func set_showcase_preview(active: bool) -> void:
	_showcase_preview = active
	_sync_component_visibility()
	_apply_layout()


func set_showcase_all_mode(active: bool) -> void:
	_showcase_all_mode = active
	_showcase_preview = active
	_sync_component_visibility()
	_apply_layout()


func is_showcase_preview() -> bool:
	return _showcase_preview


# ---- Diagnostics (R35..R40 Parity) ----

func get_r35_hud_diagnostics() -> Dictionary:
	var quick_pos: Vector2 = _exp_quick_wrap.position if _exp_quick_wrap != null else Vector2.ZERO
	var help_pos: Vector2 = _help_expanded_panel.position if _help_expanded_panel != null else Vector2.ZERO
	var legacy_hidden := true
	for p in [_banner_panel, _space_floor_panel, _cam_mode_panel, _auto_3d_panel, _status_panel, _chest_progress_panel, _help_collapsed_btn]:
		if p != null and p.visible:
			legacy_hidden = false
	var sq_rect := _squad_wrap.get_global_rect() if _squad_wrap != null else Rect2()
	var dlg_rect := _dlg_wrap.get_global_rect() if _dlg_wrap != null else Rect2()
	var overlaps_dlg := false
	if _dlg_wrap != null and _dlg_wrap.visible and _squad_wrap != null and _squad_wrap.visible:
		overlaps_dlg = sq_rect.intersects(dlg_rect)
	var minimap_arrow_top := false
	if _minimap_arrow_overlay != null and _minimap_wrap != null and _minimap_arrow_overlay.get_parent() == _minimap_wrap:
		if _minimap_bezel != null and _minimap_bezel.get_parent() == _minimap_wrap:
			minimap_arrow_top = _minimap_arrow_overlay.get_index() == (_minimap_bezel.get_index() - 1)
		else:
			minimap_arrow_top = _minimap_arrow_overlay.get_index() == (_minimap_wrap.get_child_count() - 1)
	return {
		"in_combat": _in_combat_hud,
		"legacy_clutter_hidden": legacy_hidden,
		"zone_ribbon_visible": _zone_ribbon_panel != null and _zone_ribbon_panel.visible,
		"obj_pill_visible": _obj_chest_panel != null and _obj_chest_panel.visible,
		"chest_pill_visible": _exp_chest_lbl != null and _exp_chest_lbl.is_visible_in_tree(),
		"squad_strip_visible": _squad_wrap != null and _squad_wrap.visible,
		"squad_rows": _squad_cards.size(),
		"quick_bar_visible": _exp_quick_wrap != null and _exp_quick_wrap.visible,
		"quick_bar_pos": [quick_pos.x, quick_pos.y],
		"help_panel_pos": [help_pos.x, help_pos.y],
		"help_rows_count": _help_row_pairs.size(),
		"help_rows_complete": _help_row_pairs.size() >= 6,
		"minimap_arrow_on_top": minimap_arrow_top,
		"minimap_domain_id": _minimap_domain_id,
		"squad_overlaps_dialogue": overlaps_dlg,
		"combat_root_visible": _r35_combat_root != null and _r35_combat_root.visible,
		"enemy_plate_visible": _cmb_enemy_card != null and _cmb_enemy_card.is_visible_in_tree(),
		"art_cluster_visible": _cmb_art_cluster != null and _cmb_art_cluster.is_visible_in_tree(),
		"talent_wrap_visible": _cmb_talent_btn != null and _cmb_talent_btn.is_visible_in_tree(),
		"callout_pool_size": _callout_pool.size(),
	}


func get_r36_combat_hud_diagnostics() -> Dictionary:
	var cutin_vis := is_cinema_cutin_visible()
	var res_vis := _result_banner_visible or _victory_open
	var non_empty_arts := 0
	for c in _cmb_art_cards:
		var lbl: Label = c.get("name_lbl", null) as Label
		if lbl != null and not lbl.text.strip_edges().is_empty():
			non_empty_arts += 1
	return {
		"in_combat_hud": _in_combat_hud,
		"cinema_mode": _cinema_mode_active,
		"cutin_visible": cutin_vis,
		"cutin_pinned": _cutin_showcase_pinned,
		"cutin_title": _cutin_hero_lbl.text if _cutin_hero_lbl != null else "",
		"result_banner_visible": res_vis,
		"result_banner_title": _vic_title_lbl.text if _vic_title_lbl != null else "",
		"result_banner_timer": _result_banner_elapsed,
		"art_cards_total": _cmb_art_cards.size(),
		"art_cards_populated": non_empty_arts,
		"concert_visible": _cmb_concert_btn != null and _cmb_concert_btn.is_visible_in_tree(),
		"skill_banner_visible": _cmb_pos_banner != null and _cmb_pos_banner.is_visible_in_tree(),
		"skill_banner_text": _cmb_pos_lbl.text if _cmb_pos_lbl != null else "",
	}


func get_r38_ui_diagnostics() -> Dictionary:
	var vp := _get_viewport_size_safe()
	var ally_feed_rect := _cmb_ally_feed_panel.get_global_rect() if _cmb_ally_feed_panel != null and _cmb_ally_feed_panel.visible else Rect2()
	var party_col_rect := _cmb_party_vbox.get_global_rect() if _cmb_party_vbox != null and _cmb_party_vbox.visible else Rect2()
	var art_rect := _cmb_art_cluster.get_global_rect() if _cmb_art_cluster != null and _cmb_art_cluster.visible else Rect2()
	var qbar_rect := _cmb_quick_panel.get_global_rect() if _cmb_quick_panel != null and _cmb_quick_panel.visible else Rect2()
	var ribbon_rect := _zone_ribbon_panel.get_global_rect() if _zone_ribbon_panel != null and _zone_ribbon_panel.visible else Rect2()
	var minimap_rect := _minimap_wrap.get_global_rect() if _minimap_wrap != null and _minimap_wrap.visible else Rect2()
	var mute_rect := _audio_mute_btn.get_global_rect() if _audio_mute_btn != null and _audio_mute_btn.visible else Rect2()
	var active_bubbles := 0
	for i in range(R38_ALLY_BUBBLE_START_IDX, _callout_pool.size()):
		if bool(_callout_pool[i].get("active", false)):
			active_bubbles += 1
	return {
		"r38_frosted_theme_ready": _r38_styles_ready,
		"viewport_size": [vp.x, vp.y],
		"audio_muted": _audio_muted,
		"mute_btn_visible": _audio_mute_btn != null and _audio_mute_btn.visible,
		"mute_btn_rect": [mute_rect.position.x, mute_rect.position.y, mute_rect.size.x, mute_rect.size.y],
		"mute_overlaps_ribbon": mute_rect.size.x > 0.0 and ribbon_rect.size.x > 0.0 and mute_rect.intersects(ribbon_rect),
		"mute_overlaps_minimap": mute_rect.size.x > 0.0 and minimap_rect.size.x > 0.0 and mute_rect.intersects(minimap_rect),
		"leash_pill_visible": _cmb_leash_panel != null and _cmb_leash_panel.visible,
		"leash_text": _cmb_leash_lbl.text if _cmb_leash_lbl != null else "",
		"retreat_btn_visible": _cmb_retreat_btn != null and _cmb_retreat_btn.visible,
		"ally_feed_visible": _cmb_ally_feed_panel != null and _cmb_ally_feed_panel.visible,
		"ally_feed_entries": _r38_feed_line_count,
		"ally_feed_overlaps_party": ally_feed_rect.size.x > 0.0 and party_col_rect.size.x > 0.0 and ally_feed_rect.intersects(party_col_rect),
		"ally_feed_overlaps_arts": ally_feed_rect.size.x > 0.0 and art_rect.size.x > 0.0 and ally_feed_rect.intersects(art_rect),
		"ally_feed_overlaps_qbar": ally_feed_rect.size.x > 0.0 and qbar_rect.size.x > 0.0 and ally_feed_rect.intersects(qbar_rect),
		"ally_bubble_slots": max(0, _callout_pool.size() - R38_ALLY_BUBBLE_START_IDX),
		"active_ally_bubbles": active_bubbles,
		"prewarm_glyphs_done": _r38_combat_glyph_prewarmed,
		"minimap_domain": _minimap_domain,
		"minimap_domain_id": _minimap_domain_id,
	}


func get_r39_hud_diagnostics() -> Dictionary:
	var vp := _get_viewport_size_safe()
	var s := _scale_factor(vp)
	var quest_rect := _exp_quest_btn.get_global_rect() if _exp_quest_btn != null and _exp_quest_btn.visible else Rect2()
	var obj_rect := _obj_chest_panel.get_global_rect() if _obj_chest_panel != null and _obj_chest_panel.visible else Rect2()
	var mute_rect := _audio_mute_btn.get_global_rect() if _audio_mute_btn != null and _audio_mute_btn.visible else Rect2()
	var mmap_rect := _minimap_wrap.get_global_rect() if _minimap_wrap != null and _minimap_wrap.visible else Rect2()
	return {
		"r39_active": true,
		"quest_btn_visible": _exp_quest_btn != null and _exp_quest_btn.visible,
		"quest_btn_text": _exp_quest_btn.text if _exp_quest_btn != null else "",
		"quest_btn_rect": [quest_rect.position.x, quest_rect.position.y, quest_rect.size.x, quest_rect.size.y],
		"quest_overlaps_obj": quest_rect.size.x > 0.0 and obj_rect.size.x > 0.0 and quest_rect.intersects(obj_rect),
		"quest_overlaps_mute": quest_rect.size.x > 0.0 and mute_rect.size.x > 0.0 and quest_rect.intersects(mute_rect),
		"quest_overlaps_minimap": quest_rect.size.x > 0.0 and mmap_rect.size.x > 0.0 and quest_rect.intersects(mmap_rect),
		"obj_click_btn_ready": _obj_click_btn != null and _obj_click_btn.mouse_filter == Control.MOUSE_FILTER_STOP,
		"obj_pill_text": _obj_lbl.text if _obj_lbl != null else "",
		"tracked_quest_id": _r39_last_quest_id,
		"tracked_quest_title": _r39_last_quest_title,
		"tracked_quest_progress": _r39_last_quest_progress,
		"minimap_domain": _minimap_domain,
		"minimap_domain_id": _minimap_domain_id,
		"hud_scale": s,
	}


func get_r40_explore_hud_diagnostics() -> Dictionary:
	var vp := _get_viewport_size_safe()
	var ft_rect := _exp_fast_travel_btn.get_global_rect() if _exp_fast_travel_btn != null and _exp_fast_travel_btn.visible else Rect2()
	var quest_rect := _exp_quest_btn.get_global_rect() if _exp_quest_btn != null and _exp_quest_btn.visible else Rect2()
	var obj_rect := _obj_chest_panel.get_global_rect() if _obj_chest_panel != null and _obj_chest_panel.visible else Rect2()
	var regen_rect := _exp_regen_badge.get_global_rect() if _exp_regen_badge != null and _exp_regen_badge.visible else Rect2()
	var ribbon_rect := _zone_ribbon_panel.get_global_rect() if _zone_ribbon_panel != null and _zone_ribbon_panel.visible else Rect2()
	var seal_rect := _r40_seal_banner.get_global_rect() if _r40_seal_banner != null and _r40_seal_banner.visible else Rect2()
	return {
		"viewport_size": [vp.x, vp.y],
		"fast_travel_btn_visible": _exp_fast_travel_btn != null and _exp_fast_travel_btn.visible,
		"fast_travel_btn_text": _exp_fast_travel_btn.text if _exp_fast_travel_btn != null else "",
		"fast_travel_btn_rect": [ft_rect.position.x, ft_rect.position.y, ft_rect.size.x, ft_rect.size.y],
		"ft_overlaps_quest": ft_rect.size.x > 0.0 and quest_rect.size.x > 0.0 and ft_rect.intersects(quest_rect),
		"ft_overlaps_obj": ft_rect.size.x > 0.0 and obj_rect.size.x > 0.0 and ft_rect.intersects(obj_rect),
		"regen_pill_visible": _exp_regen_badge != null and _exp_regen_badge.visible,
		"regen_pill_text": _exp_regen_lbl.text if _exp_regen_lbl != null else "",
		"regen_pill_rect": [regen_rect.position.x, regen_rect.position.y, regen_rect.size.x, regen_rect.size.y],
		"regen_overlaps_ribbon": regen_rect.size.x > 0.0 and ribbon_rect.size.x > 0.0 and regen_rect.intersects(ribbon_rect),
		"seal_banner_visible": _r40_seal_banner != null and _r40_seal_banner.visible,
		"seal_banner_title": _r40_seal_title_lbl.text if _r40_seal_title_lbl != null else "",
		"seal_banner_rect": [seal_rect.position.x, seal_rect.position.y, seal_rect.size.x, seal_rect.size.y],
		"r41_seal_cutscene_active": _r41_seal_cutscene_active,
		"minimap_domain": _minimap_domain,
		"minimap_domain_id": _minimap_domain_id,
	}


func get_r40_dialogue_ui_diagnostics() -> Dictionary:
	var vp := _get_viewport_size_safe()
	var s := _scale_factor(vp)
	var dlg_rect := _dlg_card.get_global_rect() if _dlg_card != null else Rect2()
	var sq_rect := _squad_wrap.get_global_rect() if _squad_wrap != null and _squad_wrap.visible else Rect2()
	var txt_size := _dlg_body_lbl.get_theme_font_size("font_size") if _dlg_body_lbl != null else 0
	var spk_size := _dlg_name_lbl.get_theme_font_size("font_size") if _dlg_name_lbl != null else 0
	var line_count := _dlg_body_lbl.get_line_count() if _dlg_body_lbl != null else 0
	var line_vis := _dlg_body_lbl.get_visible_line_count() if _dlg_body_lbl != null else 0
	return {
		"r40_dialogue_active": true,
		"dialogue_visible": _dlg_open,
		"speaker_text": _dlg_name_lbl.text if _dlg_name_lbl != null else "",
		"continue_text": _dlg_hint_lbl.text if _dlg_hint_lbl != null else "",
		"esc_text": _dlg_esc_lbl.text if _dlg_esc_lbl != null else "",
		"dialogue_font_size": txt_size,
		"speaker_font_size": spk_size,
		"dialogue_line_count": line_count,
		"dialogue_visible_lines": line_vis,
		"dialogue_rect": [dlg_rect.position.x, dlg_rect.position.y, dlg_rect.size.x, dlg_rect.size.y],
		"dialogue_overlaps_squad": _dlg_open and sq_rect.size.x > 0.0 and dlg_rect.intersects(sq_rect),
		"prompt_visible": _prompt_open,
		"prompt_text": _prompt_lbl.text if _prompt_lbl != null else "",
		"portrait_cache_entries": _r40_portrait_tex_cache.size(),
		"click_catcher_filter": _dlg_click_catcher.mouse_filter if _dlg_click_catcher != null else -1,
		"hud_scale": s,
	}
