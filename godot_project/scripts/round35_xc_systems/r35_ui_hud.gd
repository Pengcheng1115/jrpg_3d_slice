extends R34UIHud
class_name R35UIHud

## Round 35 Bright Sunlit B+ ("晴空海风琉璃 · 明亮版") Live Exploration & Seamless Combat HUD.
## - Eliminates all 4 R34 UI flaws: explicitly hides legacy top-left area/location/debug pills,
##   old 1-person bottom-left status card, and old bottom-right help pill.
## - Exploration HUD:
##     * Top-Left: Bright sunlit azure-glass zone ribbon + slim objective & graphical chest counter
##     * Top-Right: R34 cached dual-domain minimap (sky-gold bezel) + collapsible [设置] gear popover
##     * Bottom-Left: 3-Hero Active Squad Strip (portraits, role icons, Lv, emerald HP, leader, pouch + gold)
##     * Bottom-Right: 4-Slot Graphical Quick-Item Tray ([F1-F4]) + [Tab]养成 / [B]行囊 / [R]锁敌开战
## - Seamless Live Combat HUD (`update_combat_hud(snapshot, cam_3d)`):
##     * Top-Center Enemy Plate (name, Lv, elite badge, HP, 3-stage combo track, weakness, aggro, telegraph)
##     * Left Edge 3-Segment Windbell Concert Gauge + 3-Hero Live Combat Cards ([1/2/3])
##     * Bottom-Right Bright Sunlit B+ Arc Art Cluster ([J/K/L/U], central Talent [I], [Space] Dodge, [5-8] items)
##     * Pooled 3D-Projected Floating Callouts (`push_combat_callout`)
##     * Time-Stop 「晨风合奏」 Chain Attack Overlay + Battle Victory/Defeat Summary Modal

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

const R35_HELP_ROWS: Array[Array] = [
	["WASD / Shift", "移动 / 冲刺（战斗自由绕侧背）"],
	["[J / K / L / U]", "施放战技 I-IV（普攻后触发风鸣接技）"],
	["[F]", "格挡/精准弹反（看招弹反破衡）"],
	["[I] / [Space]", "释放天赋绝技 / 闪避反击"],
	["战术破局", "破衡打断蓄力/绕背破铁壁"],
	["[Q] / [Z / X]", "3格晨风合奏 / 1格援护拉人"],
	["[1 / 2 / 3]", "战斗中实时切换主控角色"],
	["[5 / 6 / 7 / 8]", "战斗快捷药水与投掷道具"],
	["[R] / [Tab / M]", "锁敌开战 / 养成界面"],
	["[B] / [F1-F4]", "五类行囊 / 探索快捷道具"],
	["[V] / [I] / [U]", "视角切换 / 自动3D / 脱困"],
	["[E] / [H]", "交互对话 / 收起帮助"],
]

const POSITIONAL_BADGE_MAP: Dictionary = {
	"rear": "背+35%",
	"flank": "侧+25%",
	"front": "正面",
}

const COMBO_STAGE_BADGE_MAP: Dictionary = {
	"break": "破衡",
	"topple": "倾覆",
	"gale_shatter": "终结",
}

const ELEMENT_LABELS_ZH: Dictionary = {
	"wind": "风",
	"flame": "火",
	"holy": "圣",
	"earth": "岩",
	"phys": "斩",
}

const ART_KEY_LABELS: Array[String] = ["J", "K", "L", "U"]
const CALLOUT_POOL_SIZE: int = 24
const RESULT_BANNER_NORMAL_SEC: float = 4.5
const RESULT_BANNER_SPECIAL_SEC: float = 5.8
const RESULT_BANNER_FADE_SEC: float = 0.55


class _R35TalentRingControl extends Control:
	var charge_ratio: float = 0.0
	var is_ready: bool = false
	var wind_lit: bool = false
	var pulse_t: float = 0.0

	func _draw() -> void:
		var sz: Vector2 = size
		if sz.x < 8.0 or sz.y < 8.0:
			return
		var c: Vector2 = sz * 0.5
		var rad: float = minf(sz.x, sz.y) * 0.5 - 4.0
		var bg_col: Color = Color(0.141, 0.325, 0.482, 0.90) if is_ready else Color(0.106, 0.255, 0.380, 0.86)
		draw_circle(c, rad, bg_col)
		draw_arc(c, rad - 2.0, 0.0, TAU, 48, Color(0.075, 0.192, 0.294, 0.92), 6.0, true)

		var arc_col: Color = Color(0.122, 0.651, 0.788, 1.0)
		if is_ready:
			var glow: float = 0.5 + 0.5 * sin(pulse_t * 6.5)
			arc_col = Color("#EBC36B").lerp(Color("#FFF0A6"), glow * 0.65)
		elif wind_lit:
			arc_col = Color("#FFD768")

		if charge_ratio > 0.005:
			var span: float = TAU * clampf(charge_ratio, 0.0, 1.0)
			draw_arc(c, rad - 2.0, -PI * 0.5, -PI * 0.5 + span, 48, arc_col, 5.5, true)

		var rim_col: Color = Color("#FFD768") if (is_ready or wind_lit) else Color(0.400, 0.769, 0.863, 0.88)
		draw_arc(c, rad, 0.0, TAU, 48, rim_col, 2.0 if (is_ready or wind_lit) else 1.4, true)


var _rpg_state: R35RPGState = null
var _combat_engine: R35CombatEngine = null
var _theme: R35UITheme = null
var _cam_3d_ref: Camera3D = null

var _font_num_extra_r35: Font = null
var _sky_gold_bezel_tex: ImageTexture = null
var _gold_coin_tex: ImageTexture = null

var _in_combat_hud: bool = false
var _settings_open: bool = false
var _victory_open: bool = false
var _result_banner_visible: bool = false
var _result_banner_elapsed: float = 0.0
var _result_banner_duration: float = RESULT_BANNER_NORMAL_SEC
var _last_combat_snap: Dictionary = {}
var _objective_override: String = ""
var _current_zone_name: String = "黄金主广场"
var _current_zone_tag: String = "晨风镇 · +18m"
var _pulse_clock: float = 0.0

# Shared Bright Sunlit B+ styles
var _sb_glass_std: StyleBoxFlat = null
var _sb_glass_elev: StyleBoxFlat = null
var _sb_glass_gold: StyleBoxFlat = null
var _sb_glass_danger: StyleBoxFlat = null
var _sb_glass_sub: StyleBoxFlat = null
var _sb_keycap: StyleBoxFlat = null
var _sb_menu_card_bright: StyleBoxFlat = null
var _sb_btn_bright_norm: StyleBoxFlat = null
var _sb_btn_bright_hover: StyleBoxFlat = null
var _sb_btn_bright_press: StyleBoxFlat = null
var _sb_btn_primary_norm: StyleBoxFlat = null
var _sb_btn_primary_hover: StyleBoxFlat = null
var _sb_btn_glass_norm: StyleBoxFlat = null
var _sb_btn_glass_hover: StyleBoxFlat = null
var _sb_btn_glass_press: StyleBoxFlat = null
var _sb_combo_break: StyleBoxFlat = null
var _sb_combo_topple: StyleBoxFlat = null
var _sb_combo_shatter: StyleBoxFlat = null
var _sb_stance_iron: StyleBoxFlat = null
var _sb_vuln_coral: StyleBoxFlat = null
var _sb_party_aggro: StyleBoxFlat = null
var _sb_badge_aggro: StyleBoxFlat = null
var _sb_badge_leader: StyleBoxFlat = null
var _sb_tag_pos: StyleBoxFlat = null
var _sb_tag_combo: StyleBoxFlat = null
var _sb_chain_cur: StyleBoxFlat = null
var _sb_chain_done: StyleBoxFlat = null
var _sb_bar_fill_teal: StyleBoxFlat = null
var _sb_bar_fill_sky: StyleBoxFlat = null
var _sb_bar_fill_gold: StyleBoxFlat = null
var _sb_banner_bright_victory: StyleBoxFlat = null
var _sb_banner_bright_retreat: StyleBoxFlat = null
var _sb_banner_badge_bright: StyleBoxFlat = null
var _sb_banner_timer_bg: StyleBoxFlat = null
var _sb_banner_timer_fill: StyleBoxFlat = null
var _sb_loot_rarity_cache: Dictionary = {}

const HERO_FALLBACK_ZH: Dictionary = {
	"aren": "艾伦",
	"baron": "巴隆",
	"lina": "莉娜",
	"mia": "米娅",
}

# Dirty-tracking caches (avoid per-frame StyleBoxFlat allocations & theme invalidations)
var _prev_banner_clean: String = ""
var _prev_obj_txt: String = ""
var _prev_chest_txt: String = ""
var _prev_gold_val: int = -1
var _prev_pouch_pid: String = "__init__"
var _prev_pouch_txt: String = ""

var _prev_enemy_unique: int = -1
var _prev_enemy_name: String = ""
var _prev_enemy_lv: int = -1
var _prev_aggro_txt: String = ""
var _prev_enemy_hp: int = -1
var _prev_enemy_mhp: int = -1
var _prev_combo_stage: String = "__init__"
var _prev_combo_timer_str: String = ""
var _prev_weakness_txt: String = ""
var _prev_prime_txt: String = "__init__"
var _prev_guard_stance: int = -1
var _prev_vuln_active: int = -1
var _prev_tel_active: int = -1
var _prev_tel_name: String = ""
var _prev_tel_hint: String = ""
var _prev_concert_str: String = ""
var _prev_concert_bars_bucket: int = -1
var _cmb_concert_seg_states: Array[int] = [-1, -1, -1]
var _prev_pos_sector: String = ""
var _prev_talent_aid: String = ""
var _prev_talent_name: String = ""
var _prev_talent_pct_txt: String = ""
var _prev_talent_ratio: float = -1.0
var _prev_talent_ready: int = -1
var _prev_talent_wc: int = -1
var _prev_guard_gold: int = -1
var _prev_guard_ready: int = -1
var _prev_guard_active: int = -1
var _prev_guard_sub: String = ""
var _prev_guard_sub_col_mode: int = -1
var _prev_dodge_gold: int = -1
var _prev_dodge_ready: int = -1
var _prev_dodge_sub: String = ""
var _prev_dodge_sub_col_mode: int = -1
var _prev_in_chain: int = -1
var _prev_chain_key: String = ""
var _ring_pulse_accum: float = 0.0

# Exploration HUD nodes
var _r35_explore_root: Control = null
var _exp_top_left_vbox: VBoxContainer = null
var _zone_ribbon_panel: PanelContainer = null
var _zone_bell_icon: TextureRect = null
var _zone_name_lbl: Label = null
var _zone_tag_pill: PanelContainer = null
var _zone_tag_lbl: Label = null

var _obj_chest_panel: PanelContainer = null
var _obj_lbl: Label = null
var _obj_sep: ColorRect = null
var _exp_chest_icon: TextureRect = null
var _exp_chest_lbl: Label = null

var _settings_btn: Button = null
var _settings_btn_icon: TextureRect = null
var _settings_btn_lbl: Label = null
var _settings_popover: PanelContainer = null
var _set_cam_btn: Button = null
var _set_auto3d_btn: Button = null
var _set_unstuck_btn: Button = null
var _set_help_btn: Button = null

var _squad_wrap: VBoxContainer = null
var _squad_meta_panel: PanelContainer = null
var _squad_gold_icon: TextureRect = null
var _squad_gold_lbl: Label = null
var _squad_meta_sep: ColorRect = null
var _squad_pouch_icon: TextureRect = null
var _squad_pouch_lbl: Label = null
var _squad_cards_hbox: HBoxContainer = null
var _squad_cards: Array[Dictionary] = []

var _exp_quick_wrap: VBoxContainer = null
var _exp_quick_hbox: HBoxContainer = null
var _exp_quick_slots: Array[Dictionary] = []
var _exp_actions_hbox: HBoxContainer = null
var _exp_growth_btn: Button = null
var _exp_bag_btn: Button = null
var _exp_engage_btn: Button = null

# Combat HUD nodes
var _r35_combat_root: Control = null
var _cmb_enemy_wrap: VBoxContainer = null
var _cmb_enemy_card: PanelContainer = null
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
var _cmb_combo_timer_bar: ProgressBar = null
var _cmb_guard_stance_pill: PanelContainer = null
var _cmb_guard_stance_lbl: Label = null
var _cmb_vuln_pill: PanelContainer = null
var _cmb_vuln_lbl: Label = null
var _cmb_weakness_pill: PanelContainer = null
var _cmb_weakness_lbl: Label = null
var _cmb_prime_lbl: Label = null

var _cmb_telegraph_panel: PanelContainer = null
var _cmb_telegraph_name_lbl: Label = null
var _cmb_telegraph_bar: ProgressBar = null
var _cmb_telegraph_hint_lbl: Label = null

var _cmb_left_vbox: VBoxContainer = null
var _cmb_concert_btn: Button = null
var _cmb_concert_icon: TextureRect = null
var _cmb_concert_title_lbl: Label = null
var _cmb_concert_val_lbl: Label = null
var _cmb_concert_segs: Array[ProgressBar] = []
var _cmb_concert_hint_lbl: Label = null
var _cmb_party_vbox: VBoxContainer = null
var _cmb_party_cards: Array[Dictionary] = []

var _cmb_pos_banner: PanelContainer = null
var _cmb_pos_lbl: Label = null
var _cmb_art_cluster: Control = null
var _cmb_art_cards: Array[Dictionary] = []
var _cmb_talent_btn: Button = null
var _cmb_talent_ring: _R35TalentRingControl = null
var _cmb_talent_icon: TextureRect = null
var _cmb_talent_key_lbl: Label = null
var _cmb_talent_name_lbl: Label = null
var _cmb_talent_pct_lbl: Label = null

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

# Time-stop Concert Chain Attack Overlay
var _cmb_chain_overlay: Control = null
var _cmb_chain_top_panel: PanelContainer = null
var _cmb_chain_title_lbl: Label = null
var _cmb_chain_mult_pills: Array[Dictionary] = []
var _cmb_chain_dmg_lbl: Label = null
var _cmb_chain_picker_panel: PanelContainer = null
var _cmb_chain_portrait: TextureRect = null
var _cmb_chain_actor_lbl: Label = null
var _cmb_chain_step_lbl: Label = null
var _cmb_chain_art_btns: Array[Dictionary] = []

# Pooled 3D-projected floating callouts
var _r35_callout_layer: Control = null
var _callout_pool: Array[Dictionary] = []
var _callout_next_idx: int = 0

# Non-blocking Auto-Fading Result Banner (top-center)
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


func _ready() -> void:
	_chests_total = 20
	handle_hotkeys_internally = false
	_ensure_theme()
	super._ready()
	_refresh_r35_help_rows()
	_apply_r35_bright_restyle()
	_apply_layout()
	_sync_component_visibility()
	refresh_r35_explore_hud()


func _ensure_theme() -> void:
	if _theme == null:
		_theme = R35UITheme.new()
	if _font_num_extra_r35 == null:
		var eb: Font = _theme.get_font_num_extrabold()
		var wk: Font = _theme.get_font_medium()
		if eb != null and eb != ThemeDB.fallback_font:
			var fv: FontVariation = FontVariation.new()
			fv.base_font = eb
			fv.opentype_features = {"tnum": 1}
			if wk != null:
				fv.fallbacks = [wk]
			_font_num_extra_r35 = fv
		else:
			_font_num_extra_r35 = _font_num
	if _sky_gold_bezel_tex == null:
		_sky_gold_bezel_tex = _build_r35_sky_gold_bezel_texture()
	if _gold_coin_tex == null:
		_gold_coin_tex = _build_r35_gold_coin_texture()


func _build_ui() -> void:
	_ensure_theme()
	super._build_ui()
	if _vignette_rect != null:
		_vignette_rect.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_init_r35_styleboxes()
	_build_r35_explore_hud()
	_build_r35_callout_pool()
	_build_r35_combat_hud()
	_build_r35_victory_modal()
	if _r35_callout_layer != null:
		_r35_callout_layer.z_index = 0
	if _r35_combat_root != null:
		_r35_combat_root.z_index = 2
	if _minimap_wrap != null:
		_minimap_wrap.z_index = 3
	if _r35_victory_backdrop != null:
		_r35_victory_backdrop.z_index = 10
	if _r35_victory_panel != null:
		_r35_victory_panel.z_index = 11


func _init_r35_styleboxes() -> void:
	_sb_glass_std = _make_flat_box(
		Color(0.106, 0.255, 0.380, 0.80),
		Color(0.400, 0.769, 0.863, 0.90),
		1, 10, 12.0, 8.0
	)
	_sb_glass_elev = _make_flat_box(
		Color(0.141, 0.325, 0.482, 0.86),
		Color(0.400, 0.769, 0.863, 0.95),
		1, 10, 12.0, 8.0
	)
	_sb_glass_gold = _make_flat_box(
		Color(0.141, 0.325, 0.482, 0.88),
		Color(0.922, 0.765, 0.420, 0.96),
		2, 10, 12.0, 8.0
	)
	_sb_glass_danger = _make_flat_box(
		Color(0.322, 0.125, 0.145, 0.88),
		Color(0.941, 0.455, 0.294, 0.96),
		2, 10, 12.0, 8.0
	)
	_sb_glass_sub = _make_flat_box(
		Color(0.075, 0.192, 0.294, 0.86),
		Color(0.400, 0.769, 0.863, 0.65),
		1, 6, 8.0, 4.0
	)
	_sb_keycap = _make_flat_box(
		Color(0.055, 0.145, 0.228, 0.94),
		Color(0.400, 0.769, 0.863, 0.92),
		1, 5, 5.0, 2.0
	)
	_sb_menu_card_bright = _theme.make_menu_card_style(14, true)
	_sb_btn_bright_norm = _theme.make_button_style(false, false, false)
	_sb_btn_bright_hover = _theme.make_button_style(false, true, false)
	_sb_btn_bright_press = _theme.make_button_style(false, false, true)
	_sb_btn_primary_norm = _theme.make_button_style(true, false, false)
	_sb_btn_primary_hover = _theme.make_button_style(true, true, false)

	_sb_btn_glass_norm = _make_flat_box(
		Color(0.118, 0.282, 0.420, 0.82),
		Color(0.400, 0.769, 0.863, 0.88),
		1, 9, 10.0, 6.0
	)
	_sb_btn_glass_hover = _make_flat_box(
		Color(0.165, 0.373, 0.545, 0.90),
		Color(0.922, 0.765, 0.420, 0.96),
		1, 9, 10.0, 6.0
	)
	_sb_btn_glass_press = _make_flat_box(
		Color(0.090, 0.224, 0.341, 0.92),
		Color(0.922, 0.765, 0.420, 1.0),
		2, 9, 10.0, 6.0
	)
	_sb_combo_break = _make_flat_box(R35UITheme.COL_BREAK_CORAL, Color("#FFF3BA"), 1, 5, 8.0, 2.0)
	_sb_combo_topple = _make_flat_box(R35UITheme.COL_ACCENT_GOLD, Color("#FFF3BA"), 1, 5, 8.0, 2.0)
	_sb_combo_shatter = _make_flat_box(R35UITheme.COL_RESONANCE_TEAL, Color("#FFF3BA"), 1, 5, 8.0, 2.0)
	_sb_stance_iron = _make_flat_box(Color(0.878, 0.612, 0.165, 0.96), Color("#FFF3BA"), 1, 5, 8.0, 2.0)
	_sb_vuln_coral = _make_flat_box(Color(0.855, 0.325, 0.267, 0.96), Color("#7CEEFF"), 1, 5, 8.0, 2.0)
	_sb_party_aggro = _make_flat_box(Color(0.16, 0.34, 0.48, 0.88), Color("#FF9F38"), 2, 10, 10.0, 7.0)
	_sb_badge_aggro = _make_flat_box(Color("#FF9F38"), Color("#FFF3BA"), 1, 4, 5.0, 1.0)
	_sb_badge_leader = _make_flat_box(Color("#EBC36B"), Color("#FFFFFF"), 1, 4, 5.0, 1.0)
	_sb_tag_pos = _make_flat_box(Color("#25A874"), Color("#FFFFFF"), 1, 4, 4.0, 1.0)
	_sb_tag_combo = _make_flat_box(Color("#D8992E"), Color("#FFFFFF"), 1, 4, 4.0, 1.0)
	_sb_chain_cur = _make_flat_box(Color("#EBC36B"), Color("#FFFFFF"), 2, 7, 10.0, 4.0)
	_sb_chain_done = _make_flat_box(Color("#25A874"), Color("#9AE9F5"), 1, 7, 10.0, 4.0)

	_sb_bar_fill_teal = StyleBoxFlat.new()
	_sb_bar_fill_teal.bg_color = R35UITheme.COL_RESONANCE_TEAL
	_sb_bar_fill_teal.set_corner_radius_all(4)

	_sb_bar_fill_sky = StyleBoxFlat.new()
	_sb_bar_fill_sky.bg_color = Color("#66C4DC")
	_sb_bar_fill_sky.set_corner_radius_all(4)

	_sb_bar_fill_gold = StyleBoxFlat.new()
	_sb_bar_fill_gold.bg_color = Color("#EBC36B")
	_sb_bar_fill_gold.set_corner_radius_all(4)

	_sb_banner_bright_victory = _make_flat_box(
		Color(0.957, 0.976, 0.992, 0.96),
		Color(0.875, 0.639, 0.227, 1.0),
		2, 12, 16.0, 10.0
	)
	_sb_banner_bright_retreat = _make_flat_box(
		Color(0.992, 0.965, 0.961, 0.96),
		Color(0.851, 0.388, 0.302, 1.0),
		2, 12, 16.0, 10.0
	)
	_sb_banner_badge_bright = _make_flat_box(
		R35UITheme.COL_MENU_SECONDARY,
		R35UITheme.COL_MENU_BORDER_AZURE,
		1, 8, 8.0, 4.0
	)
	_sb_banner_badge_bright.shadow_size = 0

	_sb_banner_timer_bg = StyleBoxFlat.new()
	_sb_banner_timer_bg.bg_color = Color(0.820, 0.894, 0.945, 0.90)
	_sb_banner_timer_bg.set_corner_radius_all(2)

	_sb_banner_timer_fill = StyleBoxFlat.new()
	_sb_banner_timer_fill.bg_color = Color("#DFA33A")
	_sb_banner_timer_fill.set_corner_radius_all(2)

	_sb_loot_rarity_cache.clear()
	for rkey: String in ["common", "uncommon", "rare", "epic", "legendary"]:
		var rsb: StyleBoxFlat = _theme.make_menu_slot_style(rkey, false)
		rsb.content_margin_left = 7.0
		rsb.content_margin_right = 7.0
		rsb.content_margin_top = 3.0
		rsb.content_margin_bottom = 3.0
		_sb_loot_rarity_cache[rkey] = rsb


static func _make_flat_box(
	bg: Color,
	border: Color,
	border_w: int,
	radius: int,
	pad_x: float,
	pad_y: float
) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(maxi(0, border_w))
	sb.set_corner_radius_all(maxi(0, radius))
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	sb.shadow_color = Color(0.05, 0.14, 0.24, 0.24)
	sb.shadow_size = 4
	sb.shadow_offset = Vector2(0.0, 2.0)
	return sb


func _style_btn_glass(btn: Button, gold_rim: bool = false) -> void:
	if btn == null:
		return
	var norm: StyleBoxFlat = _sb_glass_gold if gold_rim else _sb_btn_glass_norm
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_stylebox_override("normal", norm)
	btn.add_theme_stylebox_override("hover", _sb_btn_glass_hover)
	btn.add_theme_stylebox_override("pressed", _sb_btn_glass_press)
	btn.add_theme_stylebox_override("focus", _sb_btn_glass_hover)
	btn.add_theme_stylebox_override("disabled", _sb_glass_sub)
	btn.add_theme_font_override("font", _font_ui)
	btn.add_theme_color_override("font_color", R35UITheme.COL_INK_ON_DARK)
	btn.add_theme_color_override("font_hover_color", Color("#FFE89E"))
	btn.add_theme_color_override("font_pressed_color", Color("#FFFFFF"))
	btn.add_theme_color_override("font_disabled_color", R35UITheme.COL_INK_ON_DARK_MUTED)


func _style_btn_bright(btn: Button, primary: bool = false) -> void:
	if btn == null:
		return
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_stylebox_override("normal", _sb_btn_primary_norm if primary else _sb_btn_bright_norm)
	btn.add_theme_stylebox_override("hover", _sb_btn_primary_hover if primary else _sb_btn_bright_hover)
	btn.add_theme_stylebox_override("pressed", _sb_btn_bright_press)
	btn.add_theme_stylebox_override("focus", _sb_btn_primary_hover if primary else _sb_btn_bright_hover)
	btn.add_theme_font_override("font", _font_ui)
	var txt_col: Color = R35UITheme.COL_INK_ON_DARK if primary else R35UITheme.COL_INK_PRIMARY
	btn.add_theme_color_override("font_color", txt_col)
	btn.add_theme_color_override("font_hover_color", txt_col)
	btn.add_theme_color_override("font_pressed_color", R35UITheme.COL_INK_PRIMARY)


func _style_bar(bar: ProgressBar, track_col: Color, fill_col: Color, radius: int = 5, border_col: Color = Color(0.40, 0.77, 0.86, 0.45)) -> void:
	if bar == null:
		return
	bar.show_percentage = false
	var sb_bg: StyleBoxFlat = StyleBoxFlat.new()
	sb_bg.bg_color = track_col
	sb_bg.border_color = border_col
	sb_bg.set_border_width_all(1)
	sb_bg.set_corner_radius_all(radius)
	var sb_fill: StyleBoxFlat = StyleBoxFlat.new()
	sb_fill.bg_color = fill_col
	sb_fill.set_corner_radius_all(radius)
	bar.add_theme_stylebox_override("background", sb_bg)
	bar.add_theme_stylebox_override("fill", sb_fill)


func _apply_lbl(lbl: Label, font_res: Font, fsize: int, col: Color, outline: bool = false) -> void:
	if lbl == null:
		return
	if font_res != null:
		lbl.add_theme_font_override("font", font_res)
	lbl.add_theme_font_size_override("font_size", fsize)
	lbl.add_theme_color_override("font_color", col)
	if outline:
		lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.14, 0.24, 0.92))
		lbl.add_theme_constant_override("outline_size", 2)
	else:
		lbl.add_theme_constant_override("outline_size", 0)


func _build_r35_sky_gold_bezel_texture() -> ImageTexture:
	var sz: int = 512
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var c: float = float(sz) * 0.5
	var r_inner: float = float(sz) * 0.360
	var r_gold_in: float = float(sz) * 0.368
	var r_ring_mid: float = float(sz) * 0.414
	var r_outer: float = float(sz) * 0.436
	var col_navy: Color = Color(0.118, 0.278, 0.416, 0.92)
	var col_azure: Color = Color(0.290, 0.710, 0.855, 0.96)
	var col_gold: Color = Color(0.922, 0.765, 0.420, 1.0)
	var col_gold_hi: Color = Color(1.0, 0.933, 0.710, 1.0)

	for y: int in range(sz):
		for x: int in range(sz):
			var dx: float = float(x) + 0.5 - c
			var dy: float = float(y) + 0.5 - c
			var d: float = sqrt(dx * dx + dy * dy)
			if d < r_inner - 1.5 or d > r_outer + 2.0:
				continue
			var ang: float = atan2(dy, dx)
			var is_cardinal: bool = (
				absf(absf(dx) - 0.0) <= 3.2 and d >= r_gold_in and d <= r_outer - 1.0
			) or (
				absf(absf(dy) - 0.0) <= 3.2 and d >= r_gold_in and d <= r_outer - 1.0
			)
			var alpha: float = 1.0
			if d < r_inner:
				alpha = clampf(1.0 - (r_inner - d) / 1.5, 0.0, 1.0)
			elif d > r_outer:
				alpha = clampf(1.0 - (d - r_outer) / 2.0, 0.0, 1.0)

			var col: Color = col_navy
			if d <= r_gold_in:
				col = col_gold
			elif d >= r_ring_mid:
				col = col_azure if sin(ang * 2.0) >= -0.99 else col_gold
				if d >= r_outer - 3.5:
					col = col_gold_hi
			elif is_cardinal:
				col = col_gold_hi
			else:
				var grad: float = clampf((d - r_gold_in) / maxf(1.0, r_ring_mid - r_gold_in), 0.0, 1.0)
				col = col_navy.lerp(Color(0.169, 0.424, 0.620, 0.94), grad)

			col.a *= alpha
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)


func _build_r35_gold_coin_texture() -> ImageTexture:
	var sz: int = 64
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var c: Vector2 = Vector2(32.0, 32.0)
	for y: int in range(sz):
		for x: int in range(sz):
			var p: Vector2 = Vector2(float(x) + 0.5, float(y) + 0.5)
			var d: float = p.distance_to(c)
			if d > 27.0:
				continue
			var col: Color = Color("#F5C74F")
			if d > 23.0:
				col = Color("#8C5A14")
			elif d > 19.0:
				col = Color("#FCE186")
			elif absf(p.x - 32.0) < 3.5 and absf(p.y - 32.0) < 11.0:
				col = Color("#FFF4BF")
			else:
				var hi: float = clampf(1.0 - p.distance_to(Vector2(24.0, 22.0)) / 30.0, 0.0, 1.0)
				col = Color("#D8992E").lerp(Color("#FFE88A"), hi)
			if d > 25.5:
				col.a = clampf(1.0 - (d - 25.5) / 1.5, 0.0, 1.0)
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)


# ---------------------------------------------------------------------------
# Bright Sunlit B+ Restyling of Inherited Dialogue / Prompt / Toast / Help
# ---------------------------------------------------------------------------
func _apply_r35_bright_restyle() -> void:
	if _vignette_rect != null:
		_vignette_rect.set_anchors_preset(Control.PRESET_TOP_LEFT)
	if _minimap_bezel != null and _sky_gold_bezel_tex != null:
		_minimap_bezel.texture = _sky_gold_bezel_tex

	if _dlg_card != null:
		var sb_dlg: StyleBoxFlat = _make_flat_box(
			Color(0.957, 0.980, 0.996, 0.96),
			Color(0.541, 0.714, 0.839, 1.0),
			2, 14, 34.0, 26.0
		)
		_dlg_card.add_theme_stylebox_override("panel", sb_dlg)
	if _dlg_portrait_frame != null:
		var sb_pf: StyleBoxFlat = _make_flat_box(
			Color(0.894, 0.941, 0.973, 0.98),
			Color(0.875, 0.639, 0.227, 1.0),
			2, 14, 10.0, 10.0
		)
		_dlg_portrait_frame.add_theme_stylebox_override("panel", sb_pf)
	if _dlg_nameplate != null:
		var sb_np: StyleBoxFlat = _make_flat_box(
			Color(0.106, 0.255, 0.380, 0.94),
			Color(0.922, 0.765, 0.420, 1.0),
			2, 10, 18.0, 6.0
		)
		_dlg_nameplate.add_theme_stylebox_override("panel", sb_np)
	if _dlg_emblem_icon != null and _theme != null:
		_dlg_emblem_icon.texture = _theme.get_icon("ui_windbell")

	if _prompt_panel != null:
		var sb_pr: StyleBoxFlat = _make_flat_box(
			Color(0.106, 0.255, 0.380, 0.88),
			Color(0.922, 0.765, 0.420, 0.96),
			2, 18, 22.0, 8.0
		)
		_prompt_panel.add_theme_stylebox_override("panel", sb_pr)

	if _r32_toast_panel != null:
		var sb_tst: StyleBoxFlat = _make_flat_box(
			Color(0.957, 0.980, 0.996, 0.96),
			Color(0.875, 0.639, 0.227, 1.0),
			2, 12, 22.0, 9.0
		)
		_r32_toast_panel.add_theme_stylebox_override("panel", sb_tst)

	if _help_expanded_panel != null:
		var sb_hlp: StyleBoxFlat = _make_flat_box(
			Color(0.953, 0.976, 0.996, 0.96),
			Color(0.541, 0.714, 0.839, 1.0),
			2, 14, 16.0, 14.0
		)
		_help_expanded_panel.add_theme_stylebox_override("panel", sb_hlp)
	if _help_header_btn != null:
		_style_btn_bright(_help_header_btn, true)

	if _elev_panel != null:
		_elev_panel.add_theme_stylebox_override("panel", _sb_menu_card_bright)


# ---------------------------------------------------------------------------
# Exploration HUD Construction
# ---------------------------------------------------------------------------
func _build_r35_explore_hud() -> void:
	_r35_explore_root = Control.new()
	_r35_explore_root.name = "R35ExploreHUD"
	_r35_explore_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_r35_explore_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_r35_explore_root)

	# 1. Top-Left Zone Ribbon + Objective/Chest Row
	_exp_top_left_vbox = VBoxContainer.new()
	_exp_top_left_vbox.name = "TopLeftZoneObjective"
	_exp_top_left_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_r35_explore_root.add_child(_exp_top_left_vbox)

	_zone_ribbon_panel = PanelContainer.new()
	_zone_ribbon_panel.name = "ZoneRibbon"
	_zone_ribbon_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_zone_ribbon_panel.add_theme_stylebox_override("panel", _sb_glass_std)
	_exp_top_left_vbox.add_child(_zone_ribbon_panel)

	var zr_hb: HBoxContainer = HBoxContainer.new()
	zr_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_zone_ribbon_panel.add_child(zr_hb)

	_zone_bell_icon = TextureRect.new()
	_zone_bell_icon.texture = _theme.get_icon("ui_windbell")
	_zone_bell_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_zone_bell_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_zone_bell_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_zone_bell_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	zr_hb.add_child(_zone_bell_icon)

	_zone_name_lbl = Label.new()
	_zone_name_lbl.text = _current_zone_name
	_zone_name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_zone_name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	zr_hb.add_child(_zone_name_lbl)

	_zone_tag_pill = PanelContainer.new()
	_zone_tag_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_zone_tag_pill.add_theme_stylebox_override("panel", _sb_glass_sub)
	zr_hb.add_child(_zone_tag_pill)

	_zone_tag_lbl = Label.new()
	_zone_tag_lbl.text = _current_zone_tag
	_zone_tag_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_zone_tag_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_zone_tag_pill.add_child(_zone_tag_lbl)

	_obj_chest_panel = PanelContainer.new()
	_obj_chest_panel.name = "ObjectiveChestRow"
	_obj_chest_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_obj_chest_panel.add_theme_stylebox_override("panel", _sb_glass_std)
	_exp_top_left_vbox.add_child(_obj_chest_panel)

	var oc_hb: HBoxContainer = HBoxContainer.new()
	oc_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_obj_chest_panel.add_child(oc_hb)

	_obj_lbl = Label.new()
	_obj_lbl.text = "目标 · 巡查晨风北郊与古遗迹"
	_obj_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_obj_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	oc_hb.add_child(_obj_lbl)

	_obj_sep = ColorRect.new()
	_obj_sep.color = Color(0.400, 0.769, 0.863, 0.45)
	_obj_sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	oc_hb.add_child(_obj_sep)

	_exp_chest_icon = TextureRect.new()
	_exp_chest_icon.texture = _theme.get_icon("ui_chest")
	_exp_chest_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_exp_chest_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_exp_chest_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_exp_chest_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	oc_hb.add_child(_exp_chest_icon)

	_exp_chest_lbl = Label.new()
	_exp_chest_lbl.text = "宝箱 %d/%d" % [_chests_opened, _chests_total]
	_exp_chest_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_exp_chest_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	oc_hb.add_child(_exp_chest_lbl)

	# 2. Top-Right Collapsible [设置] Gear Button & Popover
	_settings_btn = Button.new()
	_settings_btn.name = "R35SettingsButton"
	_style_btn_glass(_settings_btn, false)
	_settings_btn.pressed.connect(func() -> void: set_settings_popover_open(not _settings_open))
	_r35_explore_root.add_child(_settings_btn)

	var sb_hb: HBoxContainer = HBoxContainer.new()
	sb_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	sb_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sb_hb.set_anchors_preset(Control.PRESET_FULL_RECT)
	_settings_btn.add_child(sb_hb)

	_settings_btn_icon = TextureRect.new()
	_settings_btn_icon.texture = _theme.get_icon("ui_gear_cog")
	_settings_btn_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_settings_btn_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_settings_btn_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_settings_btn_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sb_hb.add_child(_settings_btn_icon)

	_settings_btn_lbl = Label.new()
	_settings_btn_lbl.text = "设置"
	_settings_btn_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_settings_btn_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sb_hb.add_child(_settings_btn_lbl)

	_settings_popover = PanelContainer.new()
	_settings_popover.name = "R35SettingsPopover"
	_settings_popover.visible = false
	_settings_popover.mouse_filter = Control.MOUSE_FILTER_STOP
	_settings_popover.add_theme_stylebox_override("panel", _sb_glass_elev)
	_r35_explore_root.add_child(_settings_popover)

	var sp_vb: VBoxContainer = VBoxContainer.new()
	_settings_popover.add_child(sp_vb)

	_set_cam_btn = Button.new()
	_set_cam_btn.text = "[V] 切换 HD-2D / 自由3D"
	_style_btn_glass(_set_cam_btn, false)
	_set_cam_btn.pressed.connect(_on_settings_cam_pressed)
	sp_vb.add_child(_set_cam_btn)

	_set_auto3d_btn = Button.new()
	_set_auto3d_btn.text = "[I] 进门自动3D：关"
	_style_btn_glass(_set_auto3d_btn, false)
	_set_auto3d_btn.pressed.connect(_on_settings_auto3d_pressed)
	sp_vb.add_child(_set_auto3d_btn)

	_set_unstuck_btn = Button.new()
	_set_unstuck_btn.text = "[U] 一键脱困"
	_style_btn_glass(_set_unstuck_btn, false)
	_set_unstuck_btn.pressed.connect(_on_settings_unstuck_pressed)
	sp_vb.add_child(_set_unstuck_btn)

	_set_help_btn = Button.new()
	_set_help_btn.text = "[H] 按键一览"
	_style_btn_glass(_set_help_btn, true)
	_set_help_btn.pressed.connect(_on_settings_help_pressed)
	sp_vb.add_child(_set_help_btn)

	# 3. Bottom-Left 3-Hero Active Squad Strip
	_squad_wrap = VBoxContainer.new()
	_squad_wrap.name = "BottomLeftSquadStrip"
	_squad_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_r35_explore_root.add_child(_squad_wrap)

	_squad_meta_panel = PanelContainer.new()
	_squad_meta_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_squad_meta_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_squad_meta_panel.add_theme_stylebox_override("panel", _sb_glass_std)
	_squad_wrap.add_child(_squad_meta_panel)

	var sm_hb: HBoxContainer = HBoxContainer.new()
	sm_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_squad_meta_panel.add_child(sm_hb)

	_squad_gold_icon = TextureRect.new()
	_squad_gold_icon.texture = _gold_coin_tex
	_squad_gold_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_squad_gold_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_squad_gold_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_squad_gold_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sm_hb.add_child(_squad_gold_icon)

	_squad_gold_lbl = Label.new()
	_squad_gold_lbl.text = "680G"
	_squad_gold_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_squad_gold_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sm_hb.add_child(_squad_gold_lbl)

	_squad_meta_sep = ColorRect.new()
	_squad_meta_sep.color = Color(0.400, 0.769, 0.863, 0.45)
	_squad_meta_sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sm_hb.add_child(_squad_meta_sep)

	_squad_pouch_icon = TextureRect.new()
	_squad_pouch_icon.texture = _theme.get_icon("item_bread")
	_squad_pouch_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_squad_pouch_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_squad_pouch_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_squad_pouch_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sm_hb.add_child(_squad_pouch_icon)

	_squad_pouch_lbl = Label.new()
	_squad_pouch_lbl.text = "干粮盒空闲"
	_squad_pouch_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_squad_pouch_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sm_hb.add_child(_squad_pouch_lbl)

	_squad_cards_hbox = HBoxContainer.new()
	_squad_cards_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_squad_wrap.add_child(_squad_cards_hbox)

	_squad_cards.clear()
	var default_ids: Array[String] = ["aren", "baron", "lina"]
	var default_names: Array[String] = ["艾伦", "巴隆", "莉娜"]
	var default_roles: Array[String] = ["attacker", "defender", "healer"]
	for i: int in range(3):
		var cbtn: Button = Button.new()
		cbtn.name = "SquadHeroCard_%d" % i
		_style_btn_glass(cbtn, i == 0)
		cbtn.pressed.connect(func() -> void: open_growth_menu_requested.emit("overview"))
		_squad_cards_hbox.add_child(cbtn)

		var chb: HBoxContainer = HBoxContainer.new()
		chb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chb.set_anchors_preset(Control.PRESET_FULL_RECT)
		cbtn.add_child(chb)

		var pwrap: Control = Control.new()
		pwrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chb.add_child(pwrap)

		var prect: TextureRect = TextureRect.new()
		prect.texture = _theme.resolve_portrait(default_ids[i])
		prect.set_anchors_preset(Control.PRESET_FULL_RECT)
		prect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		prect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		prect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pwrap.add_child(prect)

		var lead_pill: PanelContainer = PanelContainer.new()
		lead_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lead_pill.add_theme_stylebox_override("panel", _make_flat_box(Color("#EBC36B"), Color("#FFFFFF"), 1, 4, 4.0, 1.0))
		lead_pill.visible = (i == 0)
		pwrap.add_child(lead_pill)

		var lead_lbl: Label = Label.new()
		lead_lbl.text = "队长"
		lead_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lead_pill.add_child(lead_lbl)

		var rvb: VBoxContainer = VBoxContainer.new()
		rvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rvb.alignment = BoxContainer.ALIGNMENT_CENTER
		rvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chb.add_child(rvb)

		var top_r: HBoxContainer = HBoxContainer.new()
		top_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rvb.add_child(top_r)

		var r_icon: TextureRect = TextureRect.new()
		r_icon.texture = _theme.resolve_role_icon(default_roles[i])
		r_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		r_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		r_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_r.add_child(r_icon)

		var nm_lbl: Label = Label.new()
		nm_lbl.text = default_names[i]
		nm_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_r.add_child(nm_lbl)

		var lv_lbl: Label = Label.new()
		lv_lbl.text = "Lv.1"
		lv_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		lv_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_r.add_child(lv_lbl)

		var hp_bar: ProgressBar = ProgressBar.new()
		hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_style_bar(hp_bar, R35UITheme.COL_HP_TRACK, R35UITheme.COL_HP_EMERALD, 4)
		hp_bar.max_value = 180.0
		hp_bar.value = 180.0
		rvb.add_child(hp_bar)

		var hp_lbl: Label = Label.new()
		hp_lbl.text = "180 / 180"
		hp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		hp_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rvb.add_child(hp_lbl)

		_squad_cards.append({
			"btn": cbtn, "hbox": chb, "pwrap": pwrap, "portrait": prect,
			"leader_pill": lead_pill, "leader_lbl": lead_lbl,
			"role_icon": r_icon, "name_lbl": nm_lbl, "lv_lbl": lv_lbl,
			"hp_bar": hp_bar, "hp_lbl": hp_lbl,
		})

	# 4. Bottom-Right 4-Slot Graphical Quick-Item Tray + Shortcut Pills
	_exp_quick_wrap = VBoxContainer.new()
	_exp_quick_wrap.name = "BottomRightQuickTray"
	_exp_quick_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_r35_explore_root.add_child(_exp_quick_wrap)

	_exp_quick_hbox = HBoxContainer.new()
	_exp_quick_hbox.alignment = BoxContainer.ALIGNMENT_END
	_exp_quick_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_exp_quick_wrap.add_child(_exp_quick_hbox)

	_exp_quick_slots.clear()
	for qi: int in range(4):
		var qslot: Dictionary = _create_quick_item_slot_button(qi, "F%d" % [qi + 1])
		(_exp_quick_hbox as HBoxContainer).add_child(qslot["btn"] as Button)
		_exp_quick_slots.append(qslot)

	_exp_actions_hbox = HBoxContainer.new()
	_exp_actions_hbox.alignment = BoxContainer.ALIGNMENT_END
	_exp_actions_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_exp_quick_wrap.add_child(_exp_actions_hbox)

	_exp_growth_btn = Button.new()
	_exp_growth_btn.text = "[Tab] 养成"
	_style_btn_glass(_exp_growth_btn, false)
	_exp_growth_btn.pressed.connect(func() -> void: open_growth_menu_requested.emit("overview"))
	_exp_actions_hbox.add_child(_exp_growth_btn)

	_exp_bag_btn = Button.new()
	_exp_bag_btn.text = "[B] 行囊"
	_style_btn_glass(_exp_bag_btn, false)
	_exp_bag_btn.pressed.connect(func() -> void: open_growth_menu_requested.emit("items"))
	_exp_actions_hbox.add_child(_exp_bag_btn)

	_exp_engage_btn = Button.new()
	_exp_engage_btn.text = "[R] 锁敌开战"
	_style_btn_glass(_exp_engage_btn, true)
	_exp_engage_btn.pressed.connect(_on_engage_button_pressed)
	_exp_actions_hbox.add_child(_exp_engage_btn)


func _create_quick_item_slot_button(slot_idx: int, key_text: String) -> Dictionary:
	var btn: Button = Button.new()
	btn.name = "QuickSlot_%s" % key_text
	_style_btn_glass(btn, false)
	var cap_idx: int = slot_idx
	btn.pressed.connect(func() -> void: quick_item_triggered.emit(cap_idx))

	var root_c: Control = Control.new()
	root_c.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(root_c)

	var icon_tr: TextureRect = TextureRect.new()
	icon_tr.texture = _theme.get_icon("ui_bag")
	icon_tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon_tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_c.add_child(icon_tr)

	var key_pill: PanelContainer = PanelContainer.new()
	key_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	key_pill.add_theme_stylebox_override("panel", _sb_keycap)
	root_c.add_child(key_pill)

	var key_lbl: Label = Label.new()
	key_lbl.text = key_text
	key_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	key_pill.add_child(key_lbl)

	var cnt_pill: PanelContainer = PanelContainer.new()
	cnt_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cnt_pill.add_theme_stylebox_override("panel", _sb_keycap)
	root_c.add_child(cnt_pill)

	var cnt_lbl: Label = Label.new()
	cnt_lbl.text = "x0"
	cnt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	cnt_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cnt_pill.add_child(cnt_lbl)

	return {
		"btn": btn,
		"root": root_c,
		"icon": icon_tr,
		"key_pill": key_pill,
		"key_lbl": key_lbl,
		"cnt_pill": cnt_pill,
		"cnt_lbl": cnt_lbl,
	}


# ---------------------------------------------------------------------------
# Seamless Combat HUD Construction
# ---------------------------------------------------------------------------
func _build_r35_combat_hud() -> void:
	_r35_combat_root = Control.new()
	_r35_combat_root.name = "R35CombatHUD"
	_r35_combat_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_r35_combat_root.visible = false
	_r35_combat_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_r35_combat_root)

	# 1. Top-Center Enemy Plate + 3-Stage Combo Track + Telegraph Bar
	_cmb_enemy_wrap = VBoxContainer.new()
	_cmb_enemy_wrap.name = "CombatEnemyPlateWrap"
	_cmb_enemy_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_r35_combat_root.add_child(_cmb_enemy_wrap)

	_cmb_enemy_card = PanelContainer.new()
	_cmb_enemy_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cmb_enemy_card.add_theme_stylebox_override("panel", _sb_glass_std)
	_cmb_enemy_wrap.add_child(_cmb_enemy_card)

	var ec_vb: VBoxContainer = VBoxContainer.new()
	ec_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cmb_enemy_card.add_child(ec_vb)

	var ec_top: HBoxContainer = HBoxContainer.new()
	ec_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ec_vb.add_child(ec_top)

	_cmb_elite_pill = PanelContainer.new()
	_cmb_elite_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cmb_elite_pill.visible = false
	_cmb_elite_pill.add_theme_stylebox_override("panel", _make_flat_box(Color("#EBC36B"), Color("#FFF3BA"), 1, 5, 7.0, 2.0))
	ec_top.add_child(_cmb_elite_pill)

	_cmb_elite_lbl = Label.new()
	_cmb_elite_lbl.text = "冠名精英"
	_cmb_elite_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cmb_elite_pill.add_child(_cmb_elite_lbl)

	_cmb_enemy_name_lbl = Label.new()
	_cmb_enemy_name_lbl.text = "晨风灰鬃野狼"
	_cmb_enemy_name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ec_top.add_child(_cmb_enemy_name_lbl)

	_cmb_enemy_lv_lbl = Label.new()
	_cmb_enemy_lv_lbl.text = "Lv.4"
	_cmb_enemy_lv_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ec_top.add_child(_cmb_enemy_lv_lbl)

	var ec_sp: Control = Control.new()
	ec_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ec_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ec_top.add_child(ec_sp)

	_cmb_aggro_pill = PanelContainer.new()
	_cmb_aggro_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cmb_aggro_pill.add_theme_stylebox_override("panel", _make_flat_box(Color(0.14, 0.30, 0.44, 0.90), Color("#EBC36B"), 1, 6, 9.0, 2.0))
	ec_top.add_child(_cmb_aggro_pill)

	_cmb_aggro_lbl = Label.new()
	_cmb_aggro_lbl.text = "仇恨锁定：艾伦"
	_cmb_aggro_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cmb_aggro_pill.add_child(_cmb_aggro_lbl)

	var ec_hp_hb: HBoxContainer = HBoxContainer.new()
	ec_hp_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ec_vb.add_child(ec_hp_hb)

	_cmb_enemy_hp_bar = ProgressBar.new()
	_cmb_enemy_hp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cmb_enemy_hp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_cmb_enemy_hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_bar(_cmb_enemy_hp_bar, R35UITheme.COL_HP_TRACK, Color("#E85555"), 5)
	_cmb_enemy_hp_bar.max_value = 680.0
	_cmb_enemy_hp_bar.value = 680.0
	ec_hp_hb.add_child(_cmb_enemy_hp_bar)

	_cmb_enemy_hp_lbl = Label.new()
	_cmb_enemy_hp_lbl.text = "680 / 680"
	_cmb_enemy_hp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_cmb_enemy_hp_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ec_hp_hb.add_child(_cmb_enemy_hp_lbl)

	# 3-Stage Combo Track & Weakness Bar
	_cmb_combo_panel = PanelContainer.new()
	_cmb_combo_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cmb_combo_panel.add_theme_stylebox_override("panel", _sb_glass_std)
	_cmb_enemy_wrap.add_child(_cmb_combo_panel)

	var cmb_vb: VBoxContainer = VBoxContainer.new()
	cmb_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cmb_combo_panel.add_child(cmb_vb)

	var cmb_hb: HBoxContainer = HBoxContainer.new()
	cmb_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cmb_vb.add_child(cmb_hb)

	_cmb_combo_pills.clear()
	var stages: Array[Array] = [
		["break", "破衡"],
		["topple", "倾覆"],
		["gale_shatter", "暴风终结"],
	]
	for si: int in range(stages.size()):
		if si > 0:
			var arr_lbl: Label = Label.new()
			arr_lbl.text = "→"
			arr_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_apply_lbl(arr_lbl, _font_ui, 13, R35UITheme.COL_INK_ON_DARK_MUTED)
			cmb_hb.add_child(arr_lbl)
		var st_pill: PanelContainer = PanelContainer.new()
		st_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		st_pill.add_theme_stylebox_override("panel", _sb_glass_sub)
		cmb_hb.add_child(st_pill)
		var st_lbl: Label = Label.new()
		st_lbl.text = str(stages[si][1])
		st_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		st_pill.add_child(st_lbl)
		_cmb_combo_pills.append({
			"stage": str(stages[si][0]),
			"title": str(stages[si][1]),
			"pill": st_pill,
			"lbl": st_lbl,
		})

	var cmb_sp: Control = Control.new()
	cmb_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cmb_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cmb_hb.add_child(cmb_sp)

	_cmb_guard_stance_pill = PanelContainer.new()
	_cmb_guard_stance_pill.visible = false
	_cmb_guard_stance_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cmb_guard_stance_pill.add_theme_stylebox_override("panel", _sb_stance_iron)
	cmb_hb.add_child(_cmb_guard_stance_pill)

	_cmb_guard_stance_lbl = Label.new()
	_cmb_guard_stance_lbl.text = "铁壁架势 · 绕背/破衡击碎"
	_cmb_guard_stance_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cmb_guard_stance_pill.add_child(_cmb_guard_stance_lbl)

	_cmb_vuln_pill = PanelContainer.new()
	_cmb_vuln_pill.visible = false
	_cmb_vuln_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cmb_vuln_pill.add_theme_stylebox_override("panel", _sb_vuln_coral)
	cmb_hb.add_child(_cmb_vuln_pill)

	_cmb_vuln_lbl = Label.new()
	_cmb_vuln_lbl.text = "破防易伤 +40%"
	_cmb_vuln_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cmb_vuln_pill.add_child(_cmb_vuln_lbl)

	_cmb_prime_lbl = Label.new()
	_cmb_prime_lbl.text = ""
	_cmb_prime_lbl.visible = false
	_cmb_prime_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cmb_hb.add_child(_cmb_prime_lbl)

	_cmb_weakness_pill = PanelContainer.new()
	_cmb_weakness_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cmb_weakness_pill.add_theme_stylebox_override("panel", _sb_glass_sub)
	cmb_hb.add_child(_cmb_weakness_pill)

	_cmb_weakness_lbl = Label.new()
	_cmb_weakness_lbl.text = "风系弱点"
	_cmb_weakness_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cmb_weakness_pill.add_child(_cmb_weakness_lbl)

	_cmb_combo_timer_bar = ProgressBar.new()
	_cmb_combo_timer_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_bar(_cmb_combo_timer_bar, R35UITheme.COL_HP_TRACK, R35UITheme.COL_BREAK_CORAL, 3)
	_cmb_combo_timer_bar.max_value = 1.0
	_cmb_combo_timer_bar.value = 0.0
	cmb_vb.add_child(_cmb_combo_timer_bar)

	# Enemy Telegraph Cast Warning Bar
	_cmb_telegraph_panel = PanelContainer.new()
	_cmb_telegraph_panel.visible = false
	_cmb_telegraph_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cmb_telegraph_panel.add_theme_stylebox_override("panel", _sb_glass_danger)
	_cmb_enemy_wrap.add_child(_cmb_telegraph_panel)

	var tel_hb: HBoxContainer = HBoxContainer.new()
	tel_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cmb_telegraph_panel.add_child(tel_hb)

	_cmb_telegraph_name_lbl = Label.new()
	_cmb_telegraph_name_lbl.text = "警戒 · 狂风扑袭"
	_cmb_telegraph_name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tel_hb.add_child(_cmb_telegraph_name_lbl)

	_cmb_telegraph_bar = ProgressBar.new()
	_cmb_telegraph_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cmb_telegraph_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_cmb_telegraph_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_bar(_cmb_telegraph_bar, Color(0.18, 0.06, 0.08, 0.92), Color("#FF9D3B"), 4, Color("#FFD768"))
	_cmb_telegraph_bar.max_value = 1.0
	_cmb_telegraph_bar.value = 0.0
	tel_hb.add_child(_cmb_telegraph_bar)

	_cmb_telegraph_hint_lbl = Label.new()
	_cmb_telegraph_hint_lbl.text = "[F]弹反 / [Space]闪避 / [破衡]打断"
	_cmb_telegraph_hint_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tel_hb.add_child(_cmb_telegraph_hint_lbl)

	# 2. Left Edge: 3-Segment Windbell Concert Gauge + 3-Hero Live Combat Cards
	_cmb_left_vbox = VBoxContainer.new()
	_cmb_left_vbox.name = "CombatLeftSquadAndConcert"
	_cmb_left_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_r35_combat_root.add_child(_cmb_left_vbox)

	_cmb_concert_btn = Button.new()
	_cmb_concert_btn.name = "WindbellConcertGaugeBtn"
	_style_btn_glass(_cmb_concert_btn, false)
	_cmb_concert_btn.pressed.connect(func() -> void: combat_concert_clicked.emit())
	_cmb_left_vbox.add_child(_cmb_concert_btn)

	var c_vb: VBoxContainer = VBoxContainer.new()
	c_vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	c_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cmb_concert_btn.add_child(c_vb)

	var c_top: HBoxContainer = HBoxContainer.new()
	c_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c_vb.add_child(c_top)

	_cmb_concert_icon = TextureRect.new()
	_cmb_concert_icon.texture = _theme.get_icon("ui_windbell")
	_cmb_concert_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_cmb_concert_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_cmb_concert_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_cmb_concert_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c_top.add_child(_cmb_concert_icon)

	_cmb_concert_title_lbl = Label.new()
	_cmb_concert_title_lbl.text = "风鸣协奏"
	_cmb_concert_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cmb_concert_title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c_top.add_child(_cmb_concert_title_lbl)

	_cmb_concert_val_lbl = Label.new()
	_cmb_concert_val_lbl.text = "0.0 / 3"
	_cmb_concert_val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_cmb_concert_val_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c_top.add_child(_cmb_concert_val_lbl)

	var seg_hb: HBoxContainer = HBoxContainer.new()
	seg_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c_vb.add_child(seg_hb)

	_cmb_concert_segs.clear()
	for _si: int in range(3):
		var seg_bar: ProgressBar = ProgressBar.new()
		seg_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		seg_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_style_bar(seg_bar, R35UITheme.COL_HP_TRACK, R35UITheme.COL_RESONANCE_TEAL, 4)
		seg_bar.max_value = 100.0
		seg_bar.value = 0.0
		seg_hb.add_child(seg_bar)
		_cmb_concert_segs.append(seg_bar)

	_cmb_concert_hint_lbl = Label.new()
	_cmb_concert_hint_lbl.text = "蓄满 3 格按 [Q] 晨风合奏"
	_cmb_concert_hint_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c_vb.add_child(_cmb_concert_hint_lbl)

	_cmb_party_vbox = VBoxContainer.new()
	_cmb_party_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cmb_left_vbox.add_child(_cmb_party_vbox)

	_cmb_party_cards.clear()
	var def_ids: Array[String] = ["aren", "baron", "lina"]
	var def_names: Array[String] = ["艾伦", "巴隆", "莉娜"]
	var def_roles: Array[String] = ["attacker", "defender", "healer"]
	for pi: int in range(3):
		var pbtn: Button = Button.new()
		pbtn.name = "CombatHeroCard_%d" % pi
		_style_btn_glass(pbtn, pi == 0)
		var cap_p: int = pi
		pbtn.pressed.connect(func() -> void: _on_combat_party_card_clicked(cap_p))
		_cmb_party_vbox.add_child(pbtn)

		var phb: HBoxContainer = HBoxContainer.new()
		phb.set_anchors_preset(Control.PRESET_FULL_RECT)
		phb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pbtn.add_child(phb)

		var port_box: Control = Control.new()
		port_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		phb.add_child(port_box)

		var port_tr: TextureRect = TextureRect.new()
		port_tr.texture = _theme.resolve_portrait(def_ids[pi])
		port_tr.set_anchors_preset(Control.PRESET_FULL_RECT)
		port_tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		port_tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		port_tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		port_box.add_child(port_tr)

		var role_tr: TextureRect = TextureRect.new()
		role_tr.texture = _theme.resolve_role_icon(def_roles[pi])
		role_tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		role_tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		role_tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		port_box.add_child(role_tr)

		var pvb: VBoxContainer = VBoxContainer.new()
		pvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pvb.alignment = BoxContainer.ALIGNMENT_CENTER
		pvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		phb.add_child(pvb)

		var row1: HBoxContainer = HBoxContainer.new()
		row1.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pvb.add_child(row1)

		var nm_lbl: Label = Label.new()
		nm_lbl.text = def_names[pi]
		nm_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row1.add_child(nm_lbl)

		var badge_pill: PanelContainer = PanelContainer.new()
		badge_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge_pill.add_theme_stylebox_override("panel", _sb_keycap)
		row1.add_child(badge_pill)

		var badge_lbl: Label = Label.new()
		badge_lbl.text = "[%d]" % [pi + 1]
		badge_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge_pill.add_child(badge_lbl)

		var hp_bar: ProgressBar = ProgressBar.new()
		hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_style_bar(hp_bar, R35UITheme.COL_HP_TRACK, R35UITheme.COL_HP_EMERALD, 4)
		hp_bar.max_value = 180.0
		hp_bar.value = 180.0
		pvb.add_child(hp_bar)

		var row3: HBoxContainer = HBoxContainer.new()
		row3.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pvb.add_child(row3)

		var hp_lbl: Label = Label.new()
		hp_lbl.text = "180 / 180"
		hp_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hp_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row3.add_child(hp_lbl)

		var tal_lbl: Label = Label.new()
		tal_lbl.text = "绝技 0%"
		tal_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		tal_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row3.add_child(tal_lbl)

		_cmb_party_cards.append({
			"btn": pbtn, "hbox": phb, "port_box": port_box, "portrait": port_tr,
			"role_icon": role_tr, "name_lbl": nm_lbl, "badge_pill": badge_pill,
			"badge_lbl": badge_lbl, "hp_bar": hp_bar, "hp_lbl": hp_lbl, "tal_lbl": tal_lbl,
		})

	# 3. Bottom-Right Positional Banner + Bright Sunlit B+ Arc Art Cluster + Dodge + Combat Quickbar
	_cmb_pos_banner = PanelContainer.new()
	_cmb_pos_banner.name = "CombatPositionalBanner"
	_cmb_pos_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cmb_pos_banner.add_theme_stylebox_override("panel", _sb_glass_std)
	_r35_combat_root.add_child(_cmb_pos_banner)

	_cmb_pos_lbl = Label.new()
	_cmb_pos_lbl.text = "正面交锋 · 绕至侧背增伤"
	_cmb_pos_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cmb_pos_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_cmb_pos_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cmb_pos_banner.add_child(_cmb_pos_lbl)

	_cmb_art_cluster = Control.new()
	_cmb_art_cluster.name = "CombatArcArtCluster"
	_cmb_art_cluster.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cmb_art_cluster.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_r35_combat_root.add_child(_cmb_art_cluster)

	_cmb_art_cards.clear()
	for ai: int in range(4):
		var abtn: Button = Button.new()
		abtn.name = "CombatArtCard_%s" % ART_KEY_LABELS[ai]
		_style_btn_glass(abtn, false)
		var cap_a: int = ai
		abtn.pressed.connect(func() -> void: combat_art_clicked.emit(cap_a))
		_cmb_art_cluster.add_child(abtn)

		var arc_c: Control = Control.new()
		arc_c.set_anchors_preset(Control.PRESET_FULL_RECT)
		arc_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		abtn.add_child(arc_c)

		var a_icon: TextureRect = TextureRect.new()
		a_icon.texture = _theme.get_icon("art_slash")
		a_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		a_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		a_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		arc_c.add_child(a_icon)

		var cd_fill: ColorRect = ColorRect.new()
		cd_fill.color = Color(0.04, 0.12, 0.20, 0.72)
		cd_fill.visible = false
		cd_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		arc_c.add_child(cd_fill)

		var cd_scrim: PanelContainer = PanelContainer.new()
		cd_scrim.visible = false
		cd_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cd_scrim.add_theme_stylebox_override("panel", _make_flat_box(Color(0.05, 0.14, 0.24, 0.92), Color("#66C4DC"), 1, 6, 6.0, 2.0))
		arc_c.add_child(cd_scrim)

		var cd_lbl: Label = Label.new()
		cd_lbl.text = "0.0s"
		cd_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cd_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cd_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cd_scrim.add_child(cd_lbl)

		var key_pill: PanelContainer = PanelContainer.new()
		key_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		key_pill.add_theme_stylebox_override("panel", _sb_keycap)
		arc_c.add_child(key_pill)

		var key_lbl: Label = Label.new()
		key_lbl.text = ART_KEY_LABELS[ai]
		key_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		key_pill.add_child(key_lbl)

		var tag_pill: PanelContainer = PanelContainer.new()
		tag_pill.visible = false
		tag_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tag_pill.add_theme_stylebox_override("panel", _make_flat_box(Color(0.08, 0.22, 0.34, 0.92), Color("#66C4DC"), 1, 4, 4.0, 1.0))
		arc_c.add_child(tag_pill)

		var tag_lbl: Label = Label.new()
		tag_lbl.text = ""
		tag_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tag_pill.add_child(tag_lbl)

		var wc_pill: PanelContainer = PanelContainer.new()
		wc_pill.visible = false
		wc_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		wc_pill.add_theme_stylebox_override("panel", _make_flat_box(Color("#EBC36B"), Color("#FFF4BF"), 1, 5, 5.0, 1.0))
		arc_c.add_child(wc_pill)

		var wc_lbl: Label = Label.new()
		wc_lbl.text = "风鸣接技!"
		wc_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		wc_pill.add_child(wc_lbl)

		var name_lbl: Label = Label.new()
		name_lbl.text = "烈风斩"
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_lbl.clip_text = true
		name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		arc_c.add_child(name_lbl)

		_cmb_art_cards.append({
			"btn": abtn, "root": arc_c, "icon": a_icon,
			"cd_fill": cd_fill, "cd_scrim": cd_scrim, "cd_lbl": cd_lbl,
			"key_pill": key_pill, "key_lbl": key_lbl,
			"tag_pill": tag_pill, "tag_lbl": tag_lbl,
			"wc_pill": wc_pill, "wc_lbl": wc_lbl,
			"name_lbl": name_lbl, "wind_lit": false,
		})

	# Central Circular Talent Art Core ([I])
	_cmb_talent_btn = Button.new()
	_cmb_talent_btn.name = "CombatTalentCoreBtn"
	_cmb_talent_btn.focus_mode = Control.FOCUS_NONE
	_cmb_talent_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var sb_empty: StyleBoxEmpty = StyleBoxEmpty.new()
	_cmb_talent_btn.add_theme_stylebox_override("normal", sb_empty)
	_cmb_talent_btn.add_theme_stylebox_override("hover", sb_empty)
	_cmb_talent_btn.add_theme_stylebox_override("pressed", sb_empty)
	_cmb_talent_btn.add_theme_stylebox_override("focus", sb_empty)
	_cmb_talent_btn.pressed.connect(func() -> void: combat_art_clicked.emit(4))
	_cmb_art_cluster.add_child(_cmb_talent_btn)

	_cmb_talent_ring = _R35TalentRingControl.new()
	_cmb_talent_ring.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cmb_talent_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cmb_talent_btn.add_child(_cmb_talent_ring)

	_cmb_talent_icon = TextureRect.new()
	_cmb_talent_icon.texture = _theme.get_icon("art_burst")
	_cmb_talent_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_cmb_talent_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_cmb_talent_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cmb_talent_btn.add_child(_cmb_talent_icon)

	var t_key_pill: PanelContainer = PanelContainer.new()
	t_key_pill.name = "TalentKeyPill"
	t_key_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t_key_pill.add_theme_stylebox_override("panel", _sb_keycap)
	_cmb_talent_btn.add_child(t_key_pill)

	_cmb_talent_key_lbl = Label.new()
	_cmb_talent_key_lbl.text = "I"
	_cmb_talent_key_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t_key_pill.add_child(_cmb_talent_key_lbl)

	_cmb_talent_name_lbl = Label.new()
	_cmb_talent_name_lbl.text = "苍风绝鸣"
	_cmb_talent_name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cmb_talent_name_lbl.clip_text = true
	_cmb_talent_name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cmb_talent_btn.add_child(_cmb_talent_name_lbl)

	_cmb_talent_pct_lbl = Label.new()
	_cmb_talent_pct_lbl.text = "0%"
	_cmb_talent_pct_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cmb_talent_pct_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cmb_talent_btn.add_child(_cmb_talent_pct_lbl)

	# [F] Guard / Parry Pill + [Space] Dodge-Counter Pill
	var guard_parts: Dictionary = _create_combat_defense_pill(
		"CombatGuardPillBtn", "F", "格挡弹反", "格挡就绪",
		func() -> void: combat_guard_clicked.emit()
	)
	_cmb_guard_btn = guard_parts["btn"] as Button
	_cmb_guard_key_lbl = guard_parts["key_lbl"] as Label
	_cmb_guard_title_lbl = guard_parts["title_lbl"] as Label
	_cmb_guard_sub_lbl = guard_parts["sub_lbl"] as Label
	_cmb_guard_scrim = guard_parts["scrim"] as ColorRect

	var dodge_parts: Dictionary = _create_combat_defense_pill(
		"CombatDodgePillBtn", "Space", "闪避反击", "闪避就绪",
		func() -> void: combat_dodge_clicked.emit()
	)
	_cmb_dodge_btn = dodge_parts["btn"] as Button
	_cmb_dodge_key_lbl = dodge_parts["key_lbl"] as Label
	_cmb_dodge_title_lbl = dodge_parts["title_lbl"] as Label
	_cmb_dodge_sub_lbl = dodge_parts["sub_lbl"] as Label
	_cmb_dodge_scrim = dodge_parts["scrim"] as ColorRect

	# 4-Slot Graphical Combat Quick-Items ([5/6/7/8])
	_cmb_quick_panel = PanelContainer.new()
	_cmb_quick_panel.name = "CombatQuickItemsBar"
	_cmb_quick_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cmb_quick_panel.add_theme_stylebox_override("panel", _sb_glass_std)
	_r35_combat_root.add_child(_cmb_quick_panel)

	var cq_hb: HBoxContainer = HBoxContainer.new()
	cq_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cmb_quick_panel.add_child(cq_hb)

	_cmb_quick_slots.clear()
	for cqi: int in range(4):
		var cq_slot: Dictionary = _create_quick_item_slot_button(cqi, str(5 + cqi))
		cq_hb.add_child(cq_slot["btn"] as Button)
		_cmb_quick_slots.append(cq_slot)

	# 4. Time-Stop 「晨风合奏」 Chain Attack Overlay
	_build_r35_chain_overlay()


func _create_combat_defense_pill(
	btn_name: String,
	key_text: String,
	title_text: String,
	sub_text: String,
	on_pressed: Callable
) -> Dictionary:
	var btn: Button = Button.new()
	btn.name = btn_name
	_style_btn_glass(btn, false)
	btn.pressed.connect(on_pressed)
	_r35_combat_root.add_child(btn)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(vb)

	var top: HBoxContainer = HBoxContainer.new()
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(top)

	var key_pill: PanelContainer = PanelContainer.new()
	key_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	key_pill.add_theme_stylebox_override("panel", _sb_keycap)
	top.add_child(key_pill)

	var key_lbl: Label = Label.new()
	key_lbl.text = key_text
	key_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	key_pill.add_child(key_lbl)

	var title_lbl: Label = Label.new()
	title_lbl.text = title_text
	title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(title_lbl)

	var sub_lbl: Label = Label.new()
	sub_lbl.text = sub_text
	sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(sub_lbl)

	var scrim: ColorRect = ColorRect.new()
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.color = Color(0.05, 0.14, 0.22, 0.56)
	scrim.visible = false
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(scrim)

	return {
		"btn": btn,
		"key_lbl": key_lbl,
		"title_lbl": title_lbl,
		"sub_lbl": sub_lbl,
		"scrim": scrim,
	}


func _build_r35_chain_overlay() -> void:
	_cmb_chain_overlay = Control.new()
	_cmb_chain_overlay.name = "ConcertChainAttackOverlay"
	_cmb_chain_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cmb_chain_overlay.visible = false
	_cmb_chain_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_r35_combat_root.add_child(_cmb_chain_overlay)

	_cmb_chain_top_panel = PanelContainer.new()
	_cmb_chain_top_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cmb_chain_top_panel.add_theme_stylebox_override("panel", _sb_glass_gold)
	_cmb_chain_overlay.add_child(_cmb_chain_top_panel)

	var ct_vb: VBoxContainer = VBoxContainer.new()
	ct_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cmb_chain_top_panel.add_child(ct_vb)

	var ct_top: HBoxContainer = HBoxContainer.new()
	ct_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ct_vb.add_child(ct_top)

	_cmb_chain_title_lbl = Label.new()
	_cmb_chain_title_lbl.text = "晨风合奏 · 时停连携爆发"
	_cmb_chain_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cmb_chain_title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ct_top.add_child(_cmb_chain_title_lbl)

	_cmb_chain_dmg_lbl = Label.new()
	_cmb_chain_dmg_lbl.text = "累计伤害 0"
	_cmb_chain_dmg_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_cmb_chain_dmg_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ct_top.add_child(_cmb_chain_dmg_lbl)

	var mult_hb: HBoxContainer = HBoxContainer.new()
	mult_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	mult_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ct_vb.add_child(mult_hb)

	_cmb_chain_mult_pills.clear()
	var mult_texts: Array[String] = ["第 1 奏  1.5x", "第 2 奏  2.3x", "第 3 奏  3.4x"]
	for mi: int in range(3):
		if mi > 0:
			var sep_l: Label = Label.new()
			sep_l.text = "→"
			sep_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_apply_lbl(sep_l, _font_ui, 15, R35UITheme.COL_ACCENT_GOLD_BRIGHT)
			mult_hb.add_child(sep_l)
		var mp: PanelContainer = PanelContainer.new()
		mp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mp.add_theme_stylebox_override("panel", _sb_glass_sub)
		mult_hb.add_child(mp)
		var ml: Label = Label.new()
		ml.text = mult_texts[mi]
		ml.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mp.add_child(ml)
		_cmb_chain_mult_pills.append({"pill": mp, "lbl": ml, "text": mult_texts[mi]})

	_cmb_chain_picker_panel = PanelContainer.new()
	_cmb_chain_picker_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_cmb_chain_picker_panel.add_theme_stylebox_override("panel", _sb_glass_gold)
	_cmb_chain_overlay.add_child(_cmb_chain_picker_panel)

	var cp_hb: HBoxContainer = HBoxContainer.new()
	cp_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cmb_chain_picker_panel.add_child(cp_hb)

	var hero_vb: VBoxContainer = VBoxContainer.new()
	hero_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	hero_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cp_hb.add_child(hero_vb)

	_cmb_chain_portrait = TextureRect.new()
	_cmb_chain_portrait.texture = _theme.resolve_portrait("aren")
	_cmb_chain_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_cmb_chain_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_cmb_chain_portrait.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_cmb_chain_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero_vb.add_child(_cmb_chain_portrait)

	_cmb_chain_actor_lbl = Label.new()
	_cmb_chain_actor_lbl.text = "艾伦"
	_cmb_chain_actor_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cmb_chain_actor_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero_vb.add_child(_cmb_chain_actor_lbl)

	_cmb_chain_step_lbl = Label.new()
	_cmb_chain_step_lbl.text = "选择战技出招"
	_cmb_chain_step_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cmb_chain_step_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero_vb.add_child(_cmb_chain_step_lbl)

	var pick_hb: HBoxContainer = HBoxContainer.new()
	pick_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pick_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	pick_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cp_hb.add_child(pick_hb)

	_cmb_chain_art_btns.clear()
	for ci: int in range(4):
		var cbtn: Button = Button.new()
		cbtn.name = "ChainArtBtn_%d" % ci
		_style_btn_glass(cbtn, false)
		var cap_c: int = ci
		cbtn.pressed.connect(func() -> void: combat_chain_art_selected.emit(cap_c))
		pick_hb.add_child(cbtn)

		var cvb: VBoxContainer = VBoxContainer.new()
		cvb.set_anchors_preset(Control.PRESET_FULL_RECT)
		cvb.alignment = BoxContainer.ALIGNMENT_CENTER
		cvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cbtn.add_child(cvb)

		var k_lbl: Label = Label.new()
		k_lbl.text = "[%s]" % ART_KEY_LABELS[ci]
		k_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		k_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cvb.add_child(k_lbl)

		var ic: TextureRect = TextureRect.new()
		ic.texture = _theme.get_icon("art_slash")
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cvb.add_child(ic)

		var nm: Label = Label.new()
		nm.text = "战技"
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nm.clip_text = true
		nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cvb.add_child(nm)

		var tg: Label = Label.new()
		tg.text = "连携"
		tg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cvb.add_child(tg)

		_cmb_chain_art_btns.append({
			"btn": cbtn, "key_lbl": k_lbl, "icon": ic, "name_lbl": nm, "tag_lbl": tg,
		})


# ---------------------------------------------------------------------------
# Pooled 3D-Projected Floating Callouts
# ---------------------------------------------------------------------------
func _build_r35_callout_pool() -> void:
	_r35_callout_layer = Control.new()
	_r35_callout_layer.name = "R35FloatingCalloutsLayer"
	_r35_callout_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_r35_callout_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_r35_callout_layer)

	_callout_pool.clear()
	for _i: int in range(CALLOUT_POOL_SIZE):
		var lbl: Label = Label.new()
		lbl.visible = false
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_r35_callout_layer.add_child(lbl)
		_callout_pool.append({
			"lbl": lbl,
			"active": false,
			"world_pos": Vector3.ZERO,
			"has_world_pos": false,
			"base_screen": Vector2(960.0, 420.0),
			"offset_xy": Vector2.ZERO,
			"age": 0.0,
			"duration": 1.15,
			"rise_px": 54.0,
		})


func push_combat_callout(event: Dictionary, cam_3d: Camera3D = null) -> void:
	if _r35_callout_layer == null or _callout_pool.is_empty():
		return
	if cam_3d != null:
		_cam_3d_ref = cam_3d
	var txt: String = str(event.get("text", "")).strip_edges()
	if txt.is_empty():
		return

	var slot: Dictionary = {}
	for cand: Dictionary in _callout_pool:
		if not bool(cand["active"]):
			slot = cand
			break
	if slot.is_empty():
		slot = _callout_pool[_callout_next_idx % _callout_pool.size()]

	var kind: String = str(event.get("kind", "damage")).to_lower()
	var hex_str: String = str(event.get("color_hex", "#F8FCFF"))
	var vp: Vector2 = _get_viewport_size_safe()
	var s: float = _scale_factor(vp)

	var col: Color = Color(hex_str) if (hex_str.begins_with("#") and (hex_str.length() == 7 or hex_str.length() == 9)) else Color.WHITE
	var fsize: int = roundi(22.0 * s)
	var use_font: Font = _font_num
	var dur: float = 0.95
	var rise: float = 46.0 * s

	match kind:
		"crit":
			fsize = roundi(28.0 * s)
			use_font = _font_num_extra_r35
			col = Color("#FFE074")
			dur = 1.15
			rise = 54.0 * s
		"heal":
			fsize = roundi(22.0 * s)
			col = Color("#56D9A3")
			dur = 0.95
		"cancel":
			fsize = roundi(22.5 * s)
			use_font = _font_ui
			col = Color("#FFE270")
			dur = 1.15
			rise = 52.0 * s
		"dodge":
			fsize = roundi(24.0 * s)
			use_font = _font_ui
			col = Color("#7CEEFF")
			dur = 1.15
			rise = 54.0 * s
		"combo":
			fsize = roundi(23.5 * s)
			use_font = _font_ui
			col = Color("#FF9F4A")
			dur = 1.25
			rise = 56.0 * s
		"resonance":
			fsize = roundi(26.0 * s)
			use_font = _font_ui
			col = Color("#66F0FF")
			dur = 1.25
			rise = 58.0 * s
		"skill":
			fsize = roundi(25.0 * s)
			use_font = _font_ui
			if not event.has("color_hex") or hex_str.is_empty() or hex_str == "#F8FCFF":
				col = Color("#9AE9F5")
			else:
				col = col.lerp(Color.WHITE, 0.20)
			dur = 1.12
			rise = 56.0 * s
		_:
			fsize = roundi(21.0 * s)

	var is_enemy_warn: bool = txt.begins_with("⚠")
	var outline_sz: int = 4
	if is_enemy_warn:
		col = Color("#FFE47A")
		fsize = roundi(25.0 * s)
		use_font = _font_ui
		dur = 2.25
		outline_sz = 7

	var lbl: Label = slot["lbl"] as Label
	lbl.text = txt
	_apply_lbl(lbl, use_font, fsize, col, true)
	if is_enemy_warn:
		lbl.add_theme_color_override("font_outline_color", Color("#240804"))
	lbl.add_theme_constant_override("outline_size", outline_sz)
	lbl.reset_size()
	var min_sz: Vector2 = lbl.get_combined_minimum_size()
	lbl.size = min_sz
	lbl.pivot_offset = min_sz * 0.5

	var wp_v: Variant = event.get("world_pos", null)
	var has_wp: bool = wp_v is Vector3
	var wp: Vector3 = (wp_v as Vector3) if has_wp else Vector3.ZERO
	var base_pt: Vector2 = Vector2(vp.x * 0.50, vp.y * 0.45)
	if has_wp and _cam_3d_ref != null and is_instance_valid(_cam_3d_ref):
		if not _cam_3d_ref.is_position_behind(wp):
			base_pt = _cam_3d_ref.unproject_position(wp)

	# 2D anti-overlap staggering: keep active callouts >= 34*s px apart vertically or +/-72*s lanes
	var min_x: float = 320.0 * s
	var max_x: float = maxf(min_x, vp.x - 360.0 * s - min_sz.x)
	var min_y: float = 205.0 * s
	var max_y: float = maxf(min_y, vp.y - 245.0 * s - min_sz.y)

	var lane_sign: float = -1.0 if ((_callout_next_idx % 2) == 0) else 1.0
	var lane_xs: Array[float] = []
	if kind == "combo" or kind == "resonance" or kind == "skill":
		lane_xs.append(0.0)
		lane_xs.append(72.0 * s * lane_sign)
		lane_xs.append(-72.0 * s * lane_sign)
		lane_xs.append(144.0 * s * lane_sign)
		lane_xs.append(-144.0 * s * lane_sign)
	else:
		lane_xs.append(72.0 * s * lane_sign)
		lane_xs.append(-72.0 * s * lane_sign)
		lane_xs.append(0.0)
		lane_xs.append(144.0 * s * lane_sign)
		lane_xs.append(-144.0 * s * lane_sign)
	var row_ys: Array[float] = []
	if kind == "skill":
		row_ys = [-62.0 * s, -100.0 * s, -24.0 * s, 16.0 * s, -138.0 * s, 54.0 * s]
	else:
		row_ys = [0.0, 38.0 * s, -38.0 * s, 76.0 * s, -76.0 * s, 114.0 * s, -114.0 * s]

	var best_offset: Vector2 = Vector2(lane_xs[0], row_ys[0])
	var best_score: float = -1e9
	var found_clear: bool = false
	for dy: float in row_ys:
		if found_clear:
			break
		for dx: float in lane_xs:
			var cx: float = clampf(base_pt.x + dx - min_sz.x * 0.5, min_x, max_x)
			var cy: float = clampf(base_pt.y + dy - min_sz.y * 0.5, min_y, max_y)
			var cx_mid: float = cx + min_sz.x * 0.5
			var cy_mid: float = cy + min_sz.y * 0.5
			var has_hit: bool = false
			var min_clear_dist: float = 1e6
			for other: Dictionary in _callout_pool:
				if other == slot or not bool(other["active"]):
					continue
				var olbl: Label = other["lbl"] as Label
				var ox_mid: float = olbl.position.x + olbl.size.x * 0.5
				var oy_mid: float = olbl.position.y + olbl.size.y * 0.5
				var req_x: float = (min_sz.x + olbl.size.x) * 0.5 + 12.0 * s
				var req_y: float = maxf(34.0 * s, (min_sz.y + olbl.size.y) * 0.5 + 6.0 * s)
				var ddx: float = absf(cx_mid - ox_mid)
				var ddy: float = absf(cy_mid - oy_mid)
				if ddx < req_x and ddy < req_y:
					has_hit = true
					min_clear_dist = minf(min_clear_dist, ddy - req_y)
				else:
					min_clear_dist = minf(min_clear_dist, maxf(ddx - req_x, ddy - req_y))
			if not has_hit:
				best_offset = Vector2(dx, dy)
				found_clear = true
				break
			if min_clear_dist > best_score:
				best_score = min_clear_dist
				best_offset = Vector2(dx, dy)

	_callout_next_idx = (_callout_next_idx + 1) % _callout_pool.size()

	slot["active"] = true
	slot["world_pos"] = wp
	slot["has_world_pos"] = has_wp
	slot["base_screen"] = base_pt
	slot["offset_xy"] = best_offset
	slot["age"] = 0.0
	slot["duration"] = dur
	slot["rise_px"] = rise
	slot["hold_ratio"] = 0.86 if is_enemy_warn else 0.70
	_position_callout_slot(slot, 0.0)
	lbl.visible = _hud_visible and _in_combat_hud and (not _victory_open)


func _position_callout_slot(slot: Dictionary, age: float) -> void:
	var lbl: Label = slot["lbl"] as Label
	var vp: Vector2 = _get_viewport_size_safe()
	var s: float = _scale_factor(vp)
	var dur: float = maxf(0.2, float(slot["duration"]))
	var t: float = clampf(age / dur, 0.0, 1.0)

	var base_pt: Vector2 = slot["base_screen"] as Vector2
	if bool(slot["has_world_pos"]) and _cam_3d_ref != null and is_instance_valid(_cam_3d_ref):
		var wp: Vector3 = slot["world_pos"] as Vector3
		if not _cam_3d_ref.is_position_behind(wp):
			base_pt = _cam_3d_ref.unproject_position(wp)
	base_pt += slot["offset_xy"] as Vector2
	base_pt.y -= float(slot["rise_px"]) * (1.0 - pow(1.0 - t, 2.0))

	var sz: Vector2 = lbl.size
	var min_x: float = 320.0 * s
	var max_x: float = maxf(min_x, vp.x - 360.0 * s - sz.x)
	var min_y: float = 205.0 * s
	var max_y: float = maxf(min_y, vp.y - 245.0 * s - sz.y)
	var pos_x: float = clampf(base_pt.x - sz.x * 0.5, min_x, max_x)
	var pos_y: float = clampf(base_pt.y - sz.y * 0.5, min_y, max_y)
	lbl.position = Vector2(pos_x, pos_y)

	var hold_ratio: float = float(slot.get("hold_ratio", 0.70))
	var alpha: float = 1.0
	if t > hold_ratio:
		alpha = clampf((1.0 - t) / maxf(0.05, 1.0 - hold_ratio), 0.0, 1.0)
	lbl.modulate.a = alpha

	var pop_s: float = 1.0
	if t < 0.14:
		pop_s = lerpf(1.22, 1.0, t / 0.14)
	lbl.scale = Vector2(pop_s, pop_s)


func _step_callout_pool(dt: float) -> void:
	for slot: Dictionary in _callout_pool:
		if not bool(slot["active"]):
			continue
		var age: float = float(slot["age"]) + dt
		var dur: float = float(slot["duration"])
		if age >= dur:
			slot["active"] = false
			(slot["lbl"] as Label).visible = false
		else:
			slot["age"] = age
			_position_callout_slot(slot, age)


func clear_combat_callouts() -> void:
	for slot: Dictionary in _callout_pool:
		slot["active"] = false
		var lbl: Label = slot.get("lbl", null) as Label
		if lbl != null:
			lbl.visible = false
			lbl.modulate.a = 1.0
			lbl.scale = Vector2.ONE


func _clear_callouts() -> void:
	clear_combat_callouts()


# ---------------------------------------------------------------------------
# Non-Blocking Auto-Fading Battle Result Banner (Top-Center)
# ---------------------------------------------------------------------------
func _set_mouse_ignore_recursive(root_node: Node) -> void:
	if root_node == null:
		return
	if root_node is Control:
		(root_node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for ch: Node in root_node.get_children():
		_set_mouse_ignore_recursive(ch)


func _build_r35_victory_modal() -> void:
	_r35_victory_backdrop = ColorRect.new()
	_r35_victory_backdrop.name = "R35VictoryBackdrop"
	_r35_victory_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_r35_victory_backdrop.color = Color(0.847, 0.925, 0.980, 0.0)
	_r35_victory_backdrop.visible = false
	_r35_victory_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_r35_victory_backdrop)

	_r35_victory_panel = PanelContainer.new()
	_r35_victory_panel.name = "R35VictoryResultBanner"
	_r35_victory_panel.visible = false
	_r35_victory_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_r35_victory_panel.add_theme_stylebox_override("panel", _sb_banner_bright_victory)
	_root.add_child(_r35_victory_panel)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.name = "ResultBannerVBox"
	_r35_victory_panel.add_child(vb)

	# 1. Top Header Row: Title + lightweight status text
	var top_hb: HBoxContainer = HBoxContainer.new()
	top_hb.name = "ResultHeaderRow"
	vb.add_child(top_hb)

	_vic_title_lbl = Label.new()
	_vic_title_lbl.name = "ResultTitleLabel"
	_vic_title_lbl.text = "战斗胜利 · 晨风凯旋"
	top_hb.add_child(_vic_title_lbl)

	var hdr_sp: Control = Control.new()
	hdr_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_hb.add_child(hdr_sp)

	_vic_sub_lbl = Label.new()
	_vic_sub_lbl.name = "ResultStatusLabel"
	_vic_sub_lbl.text = "奖励已自动入账"
	_vic_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top_hb.add_child(_vic_sub_lbl)

	# 2. Middle Row: 5 compact numeric badges (EXP, 宿营, WP, SP, +G)
	var stats_hb: HBoxContainer = HBoxContainer.new()
	stats_hb.name = "ResultStatBadgesRow"
	stats_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(stats_hb)

	_vic_stat_prefixes.clear()
	_vic_stat_vals.clear()
	var stat_prefixes: Array[String] = ["EXP", "宿营", "WP", "SP", ""]
	for bi: int in range(stat_prefixes.size()):
		var card: PanelContainer = PanelContainer.new()
		card.name = "ResultBadge_%d" % bi
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", _sb_banner_badge_bright)
		stats_hb.add_child(card)

		var chb: HBoxContainer = HBoxContainer.new()
		chb.alignment = BoxContainer.ALIGNMENT_CENTER
		card.add_child(chb)

		var plbl: Label = Label.new()
		plbl.text = stat_prefixes[bi]
		plbl.visible = not stat_prefixes[bi].is_empty()
		chb.add_child(plbl)
		_vic_stat_prefixes.append(plbl)

		var vlbl: Label = Label.new()
		vlbl.text = "+0 G" if bi == 4 else "+0"
		chb.add_child(vlbl)
		_vic_stat_vals.append(vlbl)

	# 3. Level-up Row (only visible when level ups occur)
	_vic_levelup_lbl = Label.new()
	_vic_levelup_lbl.name = "ResultLevelUpLabel"
	_vic_levelup_lbl.text = ""
	_vic_levelup_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_vic_levelup_lbl.clip_text = true
	_vic_levelup_lbl.visible = false
	vb.add_child(_vic_levelup_lbl)

	# 4. Loot Row (only visible when items/equipment drop)
	_vic_loot_hbox = HBoxContainer.new()
	_vic_loot_hbox.name = "ResultLootRow"
	_vic_loot_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_vic_loot_hbox.visible = false
	vb.add_child(_vic_loot_hbox)

	_vic_loot_slots.clear()
	for _li: int in range(6):
		var lpanel: PanelContainer = PanelContainer.new()
		lpanel.name = "ResultLootPill_%d" % _li
		lpanel.visible = false
		lpanel.add_theme_stylebox_override("panel", _sb_loot_rarity_cache.get("rare", _sb_banner_badge_bright) as StyleBoxFlat)
		_vic_loot_hbox.add_child(lpanel)

		var lhb: HBoxContainer = HBoxContainer.new()
		lhb.alignment = BoxContainer.ALIGNMENT_CENTER
		lpanel.add_child(lhb)

		var lic: TextureRect = TextureRect.new()
		lic.texture = _theme.get_icon("ui_bag")
		lic.custom_minimum_size = Vector2(32.0, 32.0)
		lic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		lic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		lic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		lhb.add_child(lic)

		var lnm: Label = Label.new()
		lnm.text = ""
		lhb.add_child(lnm)
		_vic_loot_slots.append({"panel": lpanel, "hbox": lhb, "icon": lic, "lbl": lnm})

	# 5. Bottom 3px sky-gold auto-fade countdown progress bar
	_vic_timer_bar = ProgressBar.new()
	_vic_timer_bar.name = "ResultCountdownBar"
	_vic_timer_bar.show_percentage = false
	_vic_timer_bar.max_value = 1.0
	_vic_timer_bar.value = 1.0
	_vic_timer_bar.custom_minimum_size = Vector2(0.0, 3.0)
	_vic_timer_bar.add_theme_stylebox_override("background", _sb_banner_timer_bg)
	_vic_timer_bar.add_theme_stylebox_override("fill", _sb_banner_timer_fill)
	vb.add_child(_vic_timer_bar)

	_set_mouse_ignore_recursive(_r35_victory_panel)


func show_battle_result_banner(result: Dictionary) -> void:
	if _r35_victory_panel == null:
		return
	clear_combat_callouts()
	var outcome: String = str(result.get("outcome", "victory")).to_lower()
	var is_vic: bool = (outcome == "victory")
	var is_escape: bool = (outcome in ["escape", "fled", "flee"])
	_victory_open = false
	_result_banner_visible = true
	_result_banner_elapsed = 0.0

	_r35_victory_panel.add_theme_stylebox_override(
		"panel",
		_sb_banner_bright_victory if is_vic else _sb_banner_bright_retreat
	)
	_r35_victory_panel.modulate = Color(1.0, 1.0, 1.0, 1.0)

	var s: float = _scale_factor(_get_viewport_size_safe())
	if _vic_title_lbl != null:
		if is_vic:
			_vic_title_lbl.text = "战斗胜利 · 晨风凯旋"
			_apply_lbl(_vic_title_lbl, _font_ui, roundi(18.0 * s), R35UITheme.COL_ACCENT_SKY)
		elif is_escape:
			_vic_title_lbl.text = "脱离战斗"
			_apply_lbl(_vic_title_lbl, _font_ui, roundi(18.0 * s), R35UITheme.COL_INK_SECONDARY)
		else:
			_vic_title_lbl.text = "战线撤退 · 重整旗鼓"
			_apply_lbl(_vic_title_lbl, _font_ui, roundi(18.0 * s), R35UITheme.COL_DANGER_CRIMSON)
	if _vic_sub_lbl != null:
		if is_vic:
			_vic_sub_lbl.text = "奖励已自动入账"
		elif is_escape:
			_vic_sub_lbl.text = "已脱离当前遭遇"
		else:
			_vic_sub_lbl.text = "全员已安全整备"

	var vals: Array[String] = [
		"+%d" % int(result.get("exp", 0)),
		"+%d" % int(result.get("bonus_exp", 0)),
		"+%d" % int(result.get("wp", 0)),
		"+%d" % int(result.get("sp", 0)),
		"+%d G" % int(result.get("gold", 0)),
	]
	for vi: int in range(mini(vals.size(), _vic_stat_vals.size())):
		_vic_stat_vals[vi].text = vals[vi]

	var lv_ups_v: Variant = result.get("level_ups", [])
	var lv_texts: Array[String] = []
	if lv_ups_v is Array:
		for luv: Variant in (lv_ups_v as Array):
			if luv is Dictionary:
				var lud: Dictionary = luv as Dictionary
				var hid: String = str(lud.get("hero_id", ""))
				var hnm: String = str(lud.get("name_zh", hid))
				if hnm.is_empty() and _rpg_state != null:
					hnm = str(_rpg_state.get_hero_record(hid).get("name_zh", hid))
				lv_texts.append("%s 升级至 Lv.%d" % [hnm, int(lud.get("new_level", lud.get("level", 2)))])
	if _vic_levelup_lbl != null:
		_vic_levelup_lbl.visible = not lv_texts.is_empty()
		_vic_levelup_lbl.text = "等级提升：" + "  ·  ".join(lv_texts)

	var entries: Array[Dictionary] = []
	var has_equip_drop: bool = false
	var eqs_v: Variant = result.get("equip_ids", [])
	if eqs_v is Array:
		for eq_v: Variant in (eqs_v as Array):
			var eq_id: String = str(eq_v)
			if eq_id.is_empty():
				continue
			has_equip_drop = true
			var eq_def: Dictionary = _rpg_state.get_equipment_def(eq_id) if _rpg_state != null else {"id": eq_id, "name_zh": eq_id}
			entries.append({
				"tex": _theme.resolve_equipment_icon(eq_def),
				"text": str(eq_def.get("name_zh", eq_id)),
				"rarity": str(eq_def.get("rarity", "rare")),
			})
	var loot_v: Variant = result.get("loot_items", [])
	if loot_v is Array:
		for lv_item: Variant in (loot_v as Array):
			if lv_item is Dictionary:
				var ld: Dictionary = lv_item as Dictionary
				var iid: String = str(ld.get("item_id", ""))
				if iid.is_empty():
					continue
				var idef: Dictionary = _rpg_state.get_item_def(iid) if _rpg_state != null else {"id": iid, "name_zh": iid}
				var qty: int = maxi(1, int(ld.get("qty", 1)))
				entries.append({
					"tex": _theme.resolve_item_icon(idef),
					"text": "%s x%d" % [str(idef.get("name_zh", iid)), qty],
					"rarity": str(idef.get("rarity", "common")),
				})

	for si: int in range(_vic_loot_slots.size()):
		var slot: Dictionary = _vic_loot_slots[si]
		var lp: PanelContainer = slot["panel"] as PanelContainer
		if si < entries.size():
			var ent: Dictionary = entries[si]
			var rkey: String = str(ent["rarity"]).to_lower()
			var r_sb: StyleBoxFlat = _sb_loot_rarity_cache.get(rkey, null) as StyleBoxFlat
			if r_sb == null:
				r_sb = _theme.make_menu_slot_style(rkey, false)
				r_sb.content_margin_left = 7.0
				r_sb.content_margin_right = 7.0
				r_sb.content_margin_top = 3.0
				r_sb.content_margin_bottom = 3.0
				_sb_loot_rarity_cache[rkey] = r_sb
			lp.visible = true
			lp.add_theme_stylebox_override("panel", r_sb)
			(slot["icon"] as TextureRect).texture = ent["tex"] as Texture2D
			(slot["lbl"] as Label).text = str(ent["text"])
		else:
			lp.visible = false

	if _vic_loot_hbox != null:
		_vic_loot_hbox.visible = not entries.is_empty()

	_result_banner_duration = RESULT_BANNER_SPECIAL_SEC if (not lv_texts.is_empty() or has_equip_drop) else RESULT_BANNER_NORMAL_SEC
	if _vic_timer_bar != null:
		_vic_timer_bar.value = 1.0

	_set_mouse_ignore_recursive(_r35_victory_panel)
	_apply_layout()
	_sync_component_visibility()


func hide_battle_result_banner() -> void:
	_victory_open = false
	_result_banner_visible = false
	_result_banner_elapsed = 0.0
	if _r35_victory_panel != null:
		_r35_victory_panel.modulate = Color(1.0, 1.0, 1.0, 1.0)
	_sync_component_visibility()


func is_result_banner_visible() -> bool:
	return _result_banner_visible


func show_victory_modal(result: Dictionary) -> void:
	show_battle_result_banner(result)


func hide_victory_modal() -> void:
	hide_battle_result_banner()


# ---------------------------------------------------------------------------
# Public Integration API
# ---------------------------------------------------------------------------
func bind_r35_systems(rpg_state: R35RPGState, combat_engine: R35CombatEngine, ui_theme: RefCounted = null) -> void:
	_rpg_state = rpg_state
	_combat_engine = combat_engine
	if ui_theme is R35UITheme:
		_theme = ui_theme as R35UITheme
	else:
		_ensure_theme()
	_apply_r35_bright_restyle()
	refresh_r35_explore_hud()
	refresh_party_stats()


func set_objective_text(text: String) -> void:
	_objective_override = text.strip_edges()
	_update_objective_label()


func set_settings_popover_open(open: bool) -> void:
	_settings_open = open
	if _settings_open:
		_refresh_settings_button_labels()
	_sync_component_visibility()
	_apply_layout()


func is_settings_popover_open() -> bool:
	return _settings_open


func _resolve_hero_zh(hid: String, raw_name: String = "") -> String:
	var clean: String = raw_name.strip_edges()
	if not clean.is_empty() and clean != hid and not HERO_FALLBACK_ZH.has(clean.to_lower()):
		return clean
	if _rpg_state != null:
		var rec: Dictionary = _rpg_state.get_hero_record(hid)
		var rname: String = str(rec.get("name_zh", "")).strip_edges()
		if not rname.is_empty() and rname != hid:
			return rname
	return str(HERO_FALLBACK_ZH.get(hid.to_lower(), clean if not clean.is_empty() else hid))


func refresh_r35_explore_hud() -> void:
	if _r35_explore_root == null:
		return
	_ensure_theme()
	_update_objective_label()
	if _exp_chest_lbl != null:
		var chest_txt: String = "宝箱 %d/%d" % [_chests_opened, _chests_total]
		if chest_txt != _prev_chest_txt:
			_prev_chest_txt = chest_txt
			_exp_chest_lbl.text = chest_txt

	if _rpg_state == null:
		return

	if _squad_gold_lbl != null:
		var gold_val: int = _rpg_state.get_gold()
		if gold_val != _prev_gold_val:
			_prev_gold_val = gold_val
			_squad_gold_lbl.text = "%dG" % gold_val

	# Pouch active buff readout
	var pouch_slots: Array[Dictionary] = _rpg_state.get_pouch_slots()
	var active_pouch: Dictionary = {}
	for ps: Dictionary in pouch_slots:
		if not str(ps.get("item_id", "")).is_empty() and float(ps.get("remaining_sec", 0.0)) > 0.0:
			active_pouch = ps
			break
	if _squad_pouch_icon != null and _squad_pouch_lbl != null:
		if not active_pouch.is_empty():
			var pid: String = str(active_pouch.get("item_id", ""))
			if pid != _prev_pouch_pid:
				_prev_pouch_pid = pid
				var pdef: Dictionary = _rpg_state.get_item_def(pid)
				_squad_pouch_icon.texture = _theme.resolve_item_icon(pdef)
				_squad_pouch_icon.modulate.a = 1.0
			var rem: int = int(ceil(float(active_pouch.get("remaining_sec", 0.0))))
			var mins: int = int(rem / 60)
			var secs: int = rem % 60
			var pouch_txt: String = "%s %02d:%02d" % [str(active_pouch.get("name_zh", pid)), mins, secs]
			if pouch_txt != _prev_pouch_txt:
				_prev_pouch_txt = pouch_txt
				_squad_pouch_lbl.text = pouch_txt
		else:
			if not _prev_pouch_pid.is_empty():
				_prev_pouch_pid = ""
				_squad_pouch_icon.texture = _theme.get_icon("item_bread")
				_squad_pouch_icon.modulate.a = 0.55
			if _prev_pouch_txt != "干粮盒空闲":
				_prev_pouch_txt = "干粮盒空闲"
				_squad_pouch_lbl.text = "干粮盒空闲"

	# 3-Hero Active Squad Strip
	var squad: Array[String] = _rpg_state.get_active_squad()
	var leader_id: String = _rpg_state.get_leader_id()
	for i: int in range(_squad_cards.size()):
		var card: Dictionary = _squad_cards[i]
		var btn: Button = card["btn"] as Button
		var vis_i: int = 1 if i < squad.size() else 0
		if int(card.get("_vis", -1)) != vis_i:
			card["_vis"] = vis_i
			btn.visible = (vis_i == 1)
		if vis_i == 0:
			continue
		var hid: String = squad[i]
		var st: Dictionary = _rpg_state.get_hero_stats(hid)
		var is_lead: bool = (hid == leader_id)
		var lead_i: int = 1 if is_lead else 0
		if int(card.get("_lead", -1)) != lead_i:
			card["_lead"] = lead_i
			btn.add_theme_stylebox_override("normal", _sb_glass_gold if is_lead else _sb_btn_glass_norm)
			(card["leader_pill"] as PanelContainer).visible = is_lead
		var role_str: String = str(st.get("role", "attacker"))
		var name_zh: String = _resolve_hero_zh(hid, str(st.get("name_zh", hid)))
		if str(card.get("_hid", "")) != hid or str(card.get("_role", "")) != role_str or str(card.get("_name", "")) != name_zh:
			card["_hid"] = hid
			card["_role"] = role_str
			card["_name"] = name_zh
			(card["portrait"] as TextureRect).texture = _theme.resolve_portrait(hid)
			(card["role_icon"] as TextureRect).texture = _theme.resolve_role_icon(role_str)
			(card["name_lbl"] as Label).text = name_zh
		var lv_val: int = int(st.get("level", 1))
		if int(card.get("_lv", -1)) != lv_val:
			card["_lv"] = lv_val
			(card["lv_lbl"] as Label).text = "Lv.%d" % lv_val
		var hp_val: int = int(st.get("hp", 100))
		var max_hp: int = maxi(1, int(st.get("max_hp", 100)))
		if int(card.get("_hp", -1)) != hp_val or int(card.get("_mhp", -1)) != max_hp:
			card["_hp"] = hp_val
			card["_mhp"] = max_hp
			var hp_bar: ProgressBar = card["hp_bar"] as ProgressBar
			hp_bar.max_value = float(max_hp)
			hp_bar.value = clampf(float(hp_val), 0.0, float(max_hp))
			(card["hp_lbl"] as Label).text = "%d / %d" % [hp_val, max_hp]

	# 4-Slot Quick-Item Tray
	var q_ids: Array[String] = _rpg_state.get_quick_items()
	_populate_quick_slots(_exp_quick_slots, q_ids)


func _populate_quick_slots(slots_ui: Array[Dictionary], q_ids: Array[String]) -> void:
	for qi: int in range(slots_ui.size()):
		var sl: Dictionary = slots_ui[qi]
		var qid: String = q_ids[qi] if qi < q_ids.size() else ""
		var is_empty_slot: bool = qid.is_empty() or _rpg_state == null
		var cnt: int = -1 if is_empty_slot else _rpg_state.get_item_count(qid)
		if str(sl.get("_qid", "__init__")) == qid and int(sl.get("_cnt", -2)) == cnt:
			continue
		sl["_qid"] = qid
		sl["_cnt"] = cnt

		var btn: Button = sl["btn"] as Button
		var ic: TextureRect = sl["icon"] as TextureRect
		var cnt_lbl: Label = sl["cnt_lbl"] as Label
		if is_empty_slot:
			ic.texture = _theme.get_icon("ui_bag")
			ic.modulate = Color(0.75, 0.88, 0.96, 0.38)
			cnt_lbl.text = "--"
			btn.tooltip_text = "空快捷栏"
		else:
			var idef: Dictionary = _rpg_state.get_item_def(qid)
			ic.texture = _theme.resolve_item_icon(idef)
			ic.modulate = Color.WHITE if cnt > 0 else Color(0.70, 0.82, 0.90, 0.45)
			cnt_lbl.text = "x%d" % cnt
			btn.tooltip_text = "%s (剩余 %d)" % [str(idef.get("name_zh", qid)), cnt]


func refresh_party_stats() -> void:
	super.refresh_party_stats()
	refresh_r35_explore_hud()


func set_chest_progress(opened: int, total: int) -> void:
	super.set_chest_progress(opened, total)
	if _chest_progress_panel != null and _chest_progress_panel.visible:
		_chest_progress_panel.visible = false
	if _exp_chest_lbl != null:
		var chest_txt: String = "宝箱 %d/%d" % [_chests_opened, _chests_total]
		_prev_chest_txt = chest_txt
		_exp_chest_lbl.text = chest_txt


func show_area_banner(area_text: String, animate: bool = true) -> void:
	super.show_area_banner(area_text, animate)
	if _banner_panel != null and _banner_panel.visible:
		_banner_panel.visible = false
	_sync_zone_ribbon_from_banner(_sanitize_town_banner(area_text))


func set_area_by_position(
	world_pos: Vector3,
	in_interior: bool = false,
	interior_title: String = "",
	floor_tag: String = ""
) -> void:
	super.set_area_by_position(world_pos, in_interior, interior_title, floor_tag)
	if _space_floor_panel != null and _space_floor_panel.visible:
		_space_floor_panel.visible = false
	if _banner_panel != null and _banner_panel.visible:
		_banner_panel.visible = false
	if _banner_lbl != null:
		_sync_zone_ribbon_from_banner(_banner_lbl.text)
	_update_objective_label()


func _sync_zone_ribbon_from_banner(banner_txt: String) -> void:
	var clean: String = banner_txt.strip_edges()
	if clean.is_empty() or clean == _prev_banner_clean:
		return
	_prev_banner_clean = clean
	var parts: PackedStringArray = clean.split(" · ", false)
	var zone_name: String = clean
	var tag_parts: Array[String] = []
	if parts.size() >= 2:
		var region: String = parts[0].strip_edges()
		var rest: String = parts[1].strip_edges()
		var elev: String = ""
		for pref: String in ["+24m ", "+18m ", "+12m ", "+9m ", "0m "]:
			if rest.begins_with(pref):
				elev = pref.strip_edges()
				rest = rest.substr(pref.length()).strip_edges()
				break
		if parts.size() >= 3:
			var extra: String = parts[2].strip_edges()
			if not extra.is_empty():
				elev = extra if elev.is_empty() else ("%s %s" % [elev, extra])
		if not region.is_empty():
			tag_parts.append(region)
		if not elev.is_empty():
			tag_parts.append(elev)
		zone_name = rest if not rest.is_empty() else region
	_current_zone_name = zone_name
	_current_zone_tag = " · ".join(tag_parts) if not tag_parts.is_empty() else "晨风镇"

	if _zone_name_lbl != null:
		_zone_name_lbl.text = _current_zone_name
	if _zone_tag_lbl != null:
		_zone_tag_lbl.text = _current_zone_tag
	if _zone_tag_pill != null:
		_zone_tag_pill.visible = not _current_zone_tag.is_empty()


func _update_objective_label() -> void:
	if _obj_lbl == null:
		return
	var next_txt: String
	if not _objective_override.is_empty():
		next_txt = _objective_override
	elif _player_pos.z <= -224.0:
		next_txt = "目标 · 挑战古碑疾风骑士 [R]"
	elif _player_pos.z <= -105.0:
		next_txt = "目标 · 巡查晨风北郊与古遗迹"
	else:
		next_txt = "目标 · 整备行装 · 北行出城讨伐"
	if next_txt != _prev_obj_txt:
		_prev_obj_txt = next_txt
		_obj_lbl.text = next_txt


func set_camera_mode_badge(mode_name: String, label_zh: String) -> void:
	super.set_camera_mode_badge(mode_name, label_zh)
	_refresh_settings_button_labels()
	_sync_component_visibility()


func set_auto_3d_interior_badge(enabled: bool) -> void:
	super.set_auto_3d_interior_badge(enabled)
	_refresh_settings_button_labels()
	_sync_component_visibility()


func _refresh_settings_button_labels() -> void:
	if _set_cam_btn != null:
		var mode_tag: String = "自由3D" if _cam_mode_name == "free_3d" else "HD-2D"
		_set_cam_btn.text = "[V] 切换视角（当前：%s）" % mode_tag
	if _set_auto3d_btn != null:
		var st_tag: String = "开" if _auto_3d_interior_enabled else "关"
		_set_auto3d_btn.text = "[I] 进门自动3D：%s" % st_tag


func show_dialogue(
	speaker_name: String,
	portrait_id: String,
	expr_idx: int,
	text: String,
	page_hint: String = ""
) -> void:
	super.show_dialogue(speaker_name, portrait_id, expr_idx, text, page_hint)
	_apply_r35_bright_restyle()


# ---------------------------------------------------------------------------
# Combat HUD Snapshot Updater
# ---------------------------------------------------------------------------
func update_combat_hud(snapshot: Dictionary, cam_3d: Camera3D = null) -> void:
	if cam_3d != null:
		_cam_3d_ref = cam_3d
	var next_in_combat: bool = bool(snapshot.get("in_combat", false))
	var mode_switched: bool = (next_in_combat != _in_combat_hud)
	_in_combat_hud = next_in_combat
	_last_combat_snap = snapshot

	if mode_switched:
		clear_combat_callouts()
		if _in_combat_hud:
			_settings_open = false
			hide_battle_result_banner()
		_sync_component_visibility()
		_apply_layout()

	if not _in_combat_hud:
		return

	_ensure_theme()

	# 1. Enemy Plate
	var target: Dictionary = snapshot.get("target", {}) as Dictionary
	var is_unique: bool = bool(target.get("is_unique", false))
	var uniq_i: int = 1 if is_unique else 0
	if uniq_i != _prev_enemy_unique:
		_prev_enemy_unique = uniq_i
		if _cmb_enemy_card != null:
			_cmb_enemy_card.add_theme_stylebox_override("panel", _sb_glass_gold if is_unique else _sb_glass_std)
		if _cmb_elite_pill != null:
			_cmb_elite_pill.visible = is_unique

	var e_name: String = str(target.get("name_zh", "北郊魔物"))
	if e_name != _prev_enemy_name:
		_prev_enemy_name = e_name
		if _cmb_enemy_name_lbl != null:
			_cmb_enemy_name_lbl.text = e_name

	var e_lv: int = int(target.get("level", 1))
	if e_lv != _prev_enemy_lv:
		_prev_enemy_lv = e_lv
		if _cmb_enemy_lv_lbl != null:
			_cmb_enemy_lv_lbl.text = "Lv.%d" % e_lv

	var ag_raw: String = str(target.get("aggro_holder_name_zh", "艾伦"))
	var ag_id: String = str(target.get("aggro_holder_id", ag_raw))
	var ag_name: String = _resolve_hero_zh(ag_id, ag_raw) if not ag_raw.is_empty() else "未锁定"
	var ag_txt: String = "仇恨锁定：%s" % ag_name
	if ag_txt != _prev_aggro_txt:
		_prev_aggro_txt = ag_txt
		if _cmb_aggro_lbl != null:
			_cmb_aggro_lbl.text = ag_txt

	if _cmb_enemy_hp_bar != null and _cmb_enemy_hp_lbl != null:
		var e_hp: int = int(target.get("hp", 0))
		var e_max: int = maxi(1, int(target.get("max_hp", 1)))
		if e_hp != _prev_enemy_hp or e_max != _prev_enemy_mhp:
			_prev_enemy_hp = e_hp
			_prev_enemy_mhp = e_max
			_cmb_enemy_hp_bar.max_value = float(e_max)
			_cmb_enemy_hp_bar.value = clampf(float(e_hp), 0.0, float(e_max))
			_cmb_enemy_hp_lbl.text = "%d / %d" % [e_hp, e_max]

	# 3-Stage Combo Track & Weakness
	var c_stage: String = str(target.get("combo_stage", ""))
	var c_timer: float = float(target.get("combo_timer", 0.0))
	var c_max: float = maxf(0.1, float(target.get("combo_max_timer", 1.0)))
	var c_t_str: String = "%.1f" % c_timer if c_timer > 0.0 else ""
	if c_stage != _prev_combo_stage or c_t_str != _prev_combo_timer_str:
		_prev_combo_stage = c_stage
		_prev_combo_timer_str = c_t_str
		for cp: Dictionary in _cmb_combo_pills:
			var st_id: String = str(cp["stage"])
			var pill: PanelContainer = cp["pill"] as PanelContainer
			var lbl: Label = cp["lbl"] as Label
			var active_st: bool = (st_id == c_stage and c_timer > 0.0)
			var act_i: int = 1 if active_st else 0
			if int(cp.get("_active", -1)) != act_i:
				cp["_active"] = act_i
				if active_st:
					var sb_st: StyleBoxFlat = _sb_combo_break if st_id == "break" else (_sb_combo_topple if st_id == "topple" else _sb_combo_shatter)
					pill.add_theme_stylebox_override("panel", sb_st)
					lbl.add_theme_color_override("font_color", Color("#142E46"))
				else:
					pill.add_theme_stylebox_override("panel", _sb_glass_sub)
					lbl.add_theme_color_override("font_color", R35UITheme.COL_INK_ON_DARK_MUTED)
			var next_cp_txt: String = ("%s %ss" % [str(cp["title"]), c_t_str]) if active_st else str(cp["title"])
			if str(cp.get("_txt", "")) != next_cp_txt:
				cp["_txt"] = next_cp_txt
				lbl.text = next_cp_txt

	if _cmb_combo_timer_bar != null:
		var next_cbar: float = clampf(c_timer / c_max, 0.0, 1.0) if not c_stage.is_empty() else 0.0
		if absf(next_cbar - _cmb_combo_timer_bar.value) >= 0.005:
			_cmb_combo_timer_bar.value = next_cbar

	var guard_stance_i: int = 1 if bool(target.get("guard_stance_active", false)) else 0
	if guard_stance_i != _prev_guard_stance:
		_prev_guard_stance = guard_stance_i
		if _cmb_guard_stance_pill != null:
			_cmb_guard_stance_pill.visible = (guard_stance_i == 1)

	var vuln_i: int = 1 if bool(target.get("vuln_active", false)) else 0
	if vuln_i != _prev_vuln_active:
		_prev_vuln_active = vuln_i
		if _cmb_vuln_pill != null:
			_cmb_vuln_pill.visible = (vuln_i == 1)

	if _cmb_weakness_lbl != null:
		var weak_txt: String = str(target.get("weakness_zh", "风系弱点"))
		if weak_txt != _prev_weakness_txt:
			_prev_weakness_txt = weak_txt
			_cmb_weakness_lbl.text = weak_txt

	var res_dict: Dictionary = snapshot.get("resonance", {}) as Dictionary
	var prime_elem: String = str(res_dict.get("active_prime", target.get("element_prime", "")))
	var last_burst: String = str(res_dict.get("last_burst_zh", ""))
	if _cmb_prime_lbl != null:
		var prime_txt: String = ""
		if not prime_elem.is_empty():
			prime_txt = "%s鸣蓄能" % str(ELEMENT_LABELS_ZH.get(prime_elem, "风"))
		elif not last_burst.is_empty():
			prime_txt = last_burst
		if prime_txt != _prev_prime_txt:
			_prev_prime_txt = prime_txt
			_cmb_prime_lbl.visible = not prime_txt.is_empty()
			if not prime_txt.is_empty():
				_cmb_prime_lbl.text = prime_txt

	# Enemy Telegraph Bar
	var tel_active: bool = bool(target.get("telegraph_active", false))
	var tel_i: int = 1 if tel_active else 0
	if _cmb_telegraph_panel != null:
		if tel_i != _prev_tel_active:
			_prev_tel_active = tel_i
			_cmb_telegraph_panel.visible = tel_active
			if not tel_active:
				_cmb_telegraph_panel.modulate = Color.WHITE
		if tel_active:
			var t_name: String = "警戒 · %s" % str(target.get("telegraph_name_zh", "强袭蓄力"))
			if t_name != _prev_tel_name:
				_prev_tel_name = t_name
				_cmb_telegraph_name_lbl.text = t_name
			var tel_prog: float = clampf(float(target.get("telegraph_progress", 0.0)), 0.0, 1.0)
			if absf(tel_prog - _cmb_telegraph_bar.value) >= 0.008:
				_cmb_telegraph_bar.value = tel_prog
			var t_hint: String = "[F]弹反 / [Space]闪避 / [破衡]打断"
			if t_hint != _prev_tel_hint:
				_prev_tel_hint = t_hint
				if _cmb_telegraph_hint_lbl != null:
					_cmb_telegraph_hint_lbl.text = t_hint

	# 2. Left Edge: Windbell Concert Gauge + 3-Hero Live Cards
	var gauge: float = clampf(float(snapshot.get("concert_gauge", 0.0)), 0.0, 300.0)
	var bars: int = int(snapshot.get("concert_bars", int(floor(gauge / 100.0))))
	var c_str: String = "%.1f / 3" % (gauge / 100.0)
	if c_str != _prev_concert_str:
		_prev_concert_str = c_str
		if _cmb_concert_val_lbl != null:
			_cmb_concert_val_lbl.text = c_str
	for si: int in range(_cmb_concert_segs.size()):
		var sbar: ProgressBar = _cmb_concert_segs[si]
		var seg_val: float = clampf(gauge - float(si) * 100.0, 0.0, 100.0)
		if absf(seg_val - sbar.value) >= 0.25 or (seg_val == 0.0 and sbar.value != 0.0) or (seg_val >= 99.9 and sbar.value < 99.9):
			sbar.value = seg_val
		var seg_state: int = 2 if bars >= 3 else (1 if seg_val >= 99.9 else 0)
		if seg_state != _cmb_concert_seg_states[si]:
			_cmb_concert_seg_states[si] = seg_state
			sbar.add_theme_stylebox_override(
				"fill",
				_sb_bar_fill_gold if seg_state == 2 else (_sb_bar_fill_sky if seg_state == 1 else _sb_bar_fill_teal)
			)

	var bars_bucket: int = 2 if bars >= 3 else (1 if bars >= 1 else 0)
	if bars_bucket != _prev_concert_bars_bucket:
		_prev_concert_bars_bucket = bars_bucket
		if _cmb_concert_btn != null:
			_cmb_concert_btn.add_theme_stylebox_override("normal", _sb_glass_gold if bars_bucket == 2 else _sb_btn_glass_norm)
		if _cmb_concert_hint_lbl != null:
			if bars_bucket == 2:
				_cmb_concert_hint_lbl.text = "[Q] 晨风合奏就绪！点击或按键发动"
				_cmb_concert_hint_lbl.add_theme_color_override("font_color", Color("#FFE89E"))
			elif bars_bucket == 1:
				_cmb_concert_hint_lbl.text = "[Z/X] 消耗 1 格援护 / 拉起队友"
				_cmb_concert_hint_lbl.add_theme_color_override("font_color", Color("#9AE9F5"))
			else:
				_cmb_concert_hint_lbl.text = "普攻与接技积攒协奏共鸣"
				_cmb_concert_hint_lbl.add_theme_color_override("font_color", R35UITheme.COL_INK_ON_DARK_MUTED)

	var party_arr: Array = snapshot.get("party", []) as Array
	for pi: int in range(_cmb_party_cards.size()):
		var pcard: Dictionary = _cmb_party_cards[pi]
		var pbtn: Button = pcard["btn"] as Button
		var pvis_i: int = 1 if (pi < party_arr.size() and (party_arr[pi] is Dictionary)) else 0
		if int(pcard.get("_vis", -1)) != pvis_i:
			pcard["_vis"] = pvis_i
			pbtn.visible = (pvis_i == 1)
		if pvis_i == 0:
			continue

		var pinfo: Dictionary = party_arr[pi] as Dictionary
		var hid: String = str(pinfo.get("hero_id", "aren"))
		var is_lead: bool = bool(pinfo.get("is_leader", false))
		var has_aggro: bool = bool(pinfo.get("has_aggro", false))
		var alive: bool = bool(pinfo.get("alive", true))

		var style_key: int = 3 if not alive else (2 if has_aggro else (1 if is_lead else 0))
		if int(pcard.get("_style_key", -1)) != style_key:
			pcard["_style_key"] = style_key
			if style_key == 3:
				pbtn.add_theme_stylebox_override("normal", _sb_glass_danger)
			elif style_key == 2:
				pbtn.add_theme_stylebox_override("normal", _sb_party_aggro)
			elif style_key == 1:
				pbtn.add_theme_stylebox_override("normal", _sb_glass_gold)
			else:
				pbtn.add_theme_stylebox_override("normal", _sb_btn_glass_norm)

		var role_str: String = str(pinfo.get("role", "attacker"))
		var p_name: String = _resolve_hero_zh(hid, str(pinfo.get("name_zh", hid)))
		var alive_i: int = 1 if alive else 0
		if str(pcard.get("_hid", "")) != hid or str(pcard.get("_role", "")) != role_str:
			pcard["_hid"] = hid
			pcard["_role"] = role_str
			(pcard["portrait"] as TextureRect).texture = _theme.resolve_portrait(hid)
			(pcard["role_icon"] as TextureRect).texture = _theme.resolve_role_icon(role_str)
		if int(pcard.get("_alive", -1)) != alive_i:
			pcard["_alive"] = alive_i
			(pcard["portrait"] as TextureRect).modulate = Color.WHITE if alive else Color(0.55, 0.55, 0.62, 0.85)
		if str(pcard.get("_name", "")) != p_name:
			pcard["_name"] = p_name
			(pcard["name_lbl"] as Label).text = p_name

		var badge_key: int = (4 if bars >= 1 else 3) if not alive else (2 if has_aggro else (1 if is_lead else 0))
		if int(pcard.get("_badge_key", -1)) != badge_key:
			pcard["_badge_key"] = badge_key
			var blbl: Label = pcard["badge_lbl"] as Label
			var bpill: PanelContainer = pcard["badge_pill"] as PanelContainer
			if badge_key == 4:
				blbl.text = "[Z/X] 拉起"
				bpill.add_theme_stylebox_override("panel", _sb_glass_danger)
				blbl.add_theme_color_override("font_color", R35UITheme.COL_INK_ON_DARK)
			elif badge_key == 3:
				blbl.text = "倒下"
				bpill.add_theme_stylebox_override("panel", _sb_glass_danger)
				blbl.add_theme_color_override("font_color", R35UITheme.COL_INK_ON_DARK)
			elif badge_key == 2:
				blbl.text = "仇恨"
				bpill.add_theme_stylebox_override("panel", _sb_badge_aggro)
				blbl.add_theme_color_override("font_color", Color("#142E46"))
			elif badge_key == 1:
				blbl.text = "主控"
				bpill.add_theme_stylebox_override("panel", _sb_badge_leader)
				blbl.add_theme_color_override("font_color", Color("#142E46"))
			else:
				blbl.text = "[%d]" % [pi + 1]
				bpill.add_theme_stylebox_override("panel", _sb_keycap)
				blbl.add_theme_color_override("font_color", R35UITheme.COL_INK_ON_DARK)

		var hp_val: int = int(pinfo.get("hp", 0))
		var max_hp: int = maxi(1, int(pinfo.get("max_hp", 1)))
		if int(pcard.get("_hp", -1)) != hp_val or int(pcard.get("_mhp", -1)) != max_hp:
			pcard["_hp"] = hp_val
			pcard["_mhp"] = max_hp
			var hp_bar: ProgressBar = pcard["hp_bar"] as ProgressBar
			hp_bar.max_value = float(max_hp)
			hp_bar.value = clampf(float(hp_val), 0.0, float(max_hp))
			(pcard["hp_lbl"] as Label).text = "%d / %d" % [hp_val, max_hp]
		var tal_pct_i: int = int(round(float(pinfo.get("talent_charge", 0.0))))
		if int(pcard.get("_tal_i", -1)) != tal_pct_i:
			pcard["_tal_i"] = tal_pct_i
			(pcard["tal_lbl"] as Label).text = "绝技 %d%%" % tal_pct_i

	# 3. Positional Banner & Bottom-Right Arc Art Cluster
	var sector: String = str(snapshot.get("leader_sector", snapshot.get("player_sector", "front")))
	if sector != _prev_pos_sector:
		_prev_pos_sector = sector
		if _cmb_pos_banner != null and _cmb_pos_lbl != null:
			if sector == "rear":
				_cmb_pos_lbl.text = "背击方位有效 · 伤害 +35%"
				_cmb_pos_banner.add_theme_stylebox_override("panel", _sb_glass_gold)
			elif sector == "flank":
				_cmb_pos_lbl.text = "侧击方位有效 · 伤害 +25%"
				_cmb_pos_banner.add_theme_stylebox_override("panel", _sb_glass_elev)
			else:
				_cmb_pos_lbl.text = "正面交锋 · 移动绕至侧背可增伤"
				_cmb_pos_banner.add_theme_stylebox_override("panel", _sb_glass_std)

	var l_arts: Array = snapshot.get("leader_arts", []) as Array
	for ai: int in range(_cmb_art_cards.size()):
		var acard: Dictionary = _cmb_art_cards[ai]
		var abtn: Button = acard["btn"] as Button
		var avis_i: int = 1 if (ai < l_arts.size() and (l_arts[ai] is Dictionary)) else 0
		if int(acard.get("_vis", -1)) != avis_i:
			acard["_vis"] = avis_i
			abtn.visible = (avis_i == 1)
		if avis_i == 0:
			continue

		var ad: Dictionary = l_arts[ai] as Dictionary
		var aid: String = str(ad.get("art_id", ""))
		var art_name_zh: String = str(ad.get("name_zh", "战技"))
		if str(acard.get("_aid", "")) != aid or str(acard.get("_aname", "")) != art_name_zh:
			acard["_aid"] = aid
			acard["_aname"] = art_name_zh
			var adef_full: Dictionary = _rpg_state.get_art_def(aid) if (_rpg_state != null and not aid.is_empty()) else ad
			(acard["icon"] as TextureRect).texture = _theme.resolve_art_icon(adef_full if not adef_full.is_empty() else ad)
			(acard["name_lbl"] as Label).text = art_name_zh

		var cd_r: float = float(ad.get("cd_remaining", 0.0))
		var cd_m: float = maxf(0.1, float(ad.get("cd_max", 1.0)))
		var on_cd: bool = cd_r > 0.05
		var on_cd_i: int = 1 if on_cd else 0
		var wc_lit: bool = bool(ad.get("wind_cancel_lit", false)) and not on_cd
		var wc_i: int = 1 if wc_lit else 0
		acard["wind_lit"] = wc_lit

		if int(acard.get("_on_cd", -1)) != on_cd_i:
			acard["_on_cd"] = on_cd_i
			(acard["cd_fill"] as ColorRect).visible = on_cd
			(acard["cd_scrim"] as PanelContainer).visible = on_cd
			if not on_cd:
				acard["_cd_ratio"] = -1.0
				acard["_cd_str"] = ""
		if on_cd:
			var ratio: float = clampf(cd_r / cd_m, 0.0, 1.0)
			if absf(ratio - float(acard.get("_cd_ratio", -1.0))) >= 0.015:
				acard["_cd_ratio"] = ratio
				var cd_fill: ColorRect = acard["cd_fill"] as ColorRect
				var btn_sz: Vector2 = abtn.size
				cd_fill.position = Vector2(0.0, btn_sz.y * (1.0 - ratio))
				cd_fill.size = Vector2(btn_sz.x, btn_sz.y * ratio)
			var cd_str: String = "%.1fs" % cd_r
			if str(acard.get("_cd_str", "")) != cd_str:
				acard["_cd_str"] = cd_str
				(acard["cd_lbl"] as Label).text = cd_str

		if int(acard.get("_wc_lit", -1)) != wc_i:
			acard["_wc_lit"] = wc_i
			var wcp: PanelContainer = acard["wc_pill"] as PanelContainer
			wcp.visible = wc_lit
			if not wc_lit:
				wcp.modulate = Color.WHITE
			abtn.add_theme_stylebox_override("normal", _sb_glass_gold if wc_lit else _sb_btn_glass_norm)

		var pos_req: String = str(ad.get("positional", "any"))
		var pos_match: bool = bool(ad.get("positional_match", false))
		var combo_ap: String = str(ad.get("combo_apply", ""))
		var tag_txt: String = ""
		if not combo_ap.is_empty():
			tag_txt = str(COMBO_STAGE_BADGE_MAP.get(combo_ap, ""))
		elif pos_req != "any":
			tag_txt = str(POSITIONAL_BADGE_MAP.get(pos_req, ""))
		var tag_style_mode: int = 2 if pos_match else (1 if not combo_ap.is_empty() else 0)
		var tag_key: String = "%s|%d" % [tag_txt, tag_style_mode]
		if str(acard.get("_tag_key", "__init__")) != tag_key:
			acard["_tag_key"] = tag_key
			var tag_pill: PanelContainer = acard["tag_pill"] as PanelContainer
			tag_pill.visible = not tag_txt.is_empty()
			if not tag_txt.is_empty():
				(acard["tag_lbl"] as Label).text = tag_txt
				if tag_style_mode == 2:
					tag_pill.add_theme_stylebox_override("panel", _sb_tag_pos)
				elif tag_style_mode == 1:
					tag_pill.add_theme_stylebox_override("panel", _sb_tag_combo)
				else:
					tag_pill.add_theme_stylebox_override("panel", _sb_keycap)

	# Talent Art Core ([I])
	if l_arts.size() >= 5 and l_arts[4] is Dictionary:
		var td: Dictionary = l_arts[4] as Dictionary
		var tid: String = str(td.get("art_id", ""))
		if tid != _prev_talent_aid:
			_prev_talent_aid = tid
			if _cmb_talent_icon != null:
				var tdef_full: Dictionary = _rpg_state.get_art_def(tid) if (_rpg_state != null and not tid.is_empty()) else td
				_cmb_talent_icon.texture = _theme.resolve_art_icon(tdef_full if not tdef_full.is_empty() else td)
		var t_name: String = str(td.get("name_zh", "苍风绝鸣"))
		if t_name != _prev_talent_name:
			_prev_talent_name = t_name
			if _cmb_talent_name_lbl != null:
				_cmb_talent_name_lbl.text = t_name
		var t_ready: bool = bool(td.get("ready", false))
		var t_rem: float = float(td.get("cd_remaining", 100.0))
		var t_pct: float = clampf(100.0 - t_rem, 0.0, 100.0)
		var t_pct_txt: String = "绝技就绪!" if t_ready else "%d%%" % int(round(t_pct))
		if t_pct_txt != _prev_talent_pct_txt:
			_prev_talent_pct_txt = t_pct_txt
			if _cmb_talent_pct_lbl != null:
				_cmb_talent_pct_lbl.text = t_pct_txt
		if _cmb_talent_ring != null:
			var t_ratio: float = t_pct / 100.0
			var tr_i: int = 1 if t_ready else 0
			var twc_i: int = 1 if bool(td.get("wind_cancel_lit", false)) else 0
			if absf(t_ratio - _prev_talent_ratio) >= 0.01 or tr_i != _prev_talent_ready or twc_i != _prev_talent_wc:
				_prev_talent_ratio = t_ratio
				_prev_talent_ready = tr_i
				_prev_talent_wc = twc_i
				_cmb_talent_ring.charge_ratio = t_ratio
				_cmb_talent_ring.is_ready = t_ready
				_cmb_talent_ring.wind_lit = (twc_i == 1)
				_cmb_talent_ring.queue_redraw()

	var normal_windup: bool = bool(target.get("normal_windup_active", false))
	var threat_active: bool = tel_active or normal_windup

	# [F] Guard / Parry Pill
	var guard_cd: float = float(snapshot.get("guard_cd", 0.0))
	var guard_active: bool = bool(snapshot.get("guard_active", false))
	var guard_ready: bool = bool(snapshot.get("guard_ready", guard_cd <= 0.05))
	var guard_gold_i: int = 1 if (guard_active or (threat_active and guard_ready)) else 0
	var guard_ready_i: int = 1 if (guard_ready or guard_active) else 0
	var guard_sub_txt: String = "格挡中!" if guard_active else (("%.1fs" % guard_cd) if not guard_ready else ("看招弹反!" if threat_active else "格挡就绪"))
	var guard_col_mode: int = 2 if guard_active else (0 if not guard_ready else (3 if threat_active else 1))
	_update_defense_pill_visual(
		_cmb_guard_btn, _cmb_guard_scrim, _cmb_guard_sub_lbl,
		guard_gold_i, guard_ready_i, guard_sub_txt, guard_col_mode,
		_prev_guard_gold, _prev_guard_ready, _prev_guard_sub, _prev_guard_sub_col_mode
	)
	_prev_guard_gold = guard_gold_i
	_prev_guard_ready = guard_ready_i
	_prev_guard_active = 1 if guard_active else 0
	_prev_guard_sub = guard_sub_txt
	_prev_guard_sub_col_mode = guard_col_mode

	# [Space] Dodge Pill
	var dodge_cd: float = float(snapshot.get("dodge_cd", 0.0))
	var dodge_ready: bool = bool(snapshot.get("dodge_ready", dodge_cd <= 0.05))
	var dodge_gold_i: int = 1 if (threat_active and dodge_ready) else 0
	var dodge_ready_i: int = 1 if dodge_ready else 0
	var dodge_sub_txt: String = ("%.1fs" % dodge_cd) if not dodge_ready else ("抓准时机反击！" if threat_active else "闪避就绪")
	var dodge_col_mode: int = 0 if not dodge_ready else (3 if threat_active else 1)
	_update_defense_pill_visual(
		_cmb_dodge_btn, _cmb_dodge_scrim, _cmb_dodge_sub_lbl,
		dodge_gold_i, dodge_ready_i, dodge_sub_txt, dodge_col_mode,
		_prev_dodge_gold, _prev_dodge_ready, _prev_dodge_sub, _prev_dodge_sub_col_mode
	)
	_prev_dodge_gold = dodge_gold_i
	_prev_dodge_ready = dodge_ready_i
	_prev_dodge_sub = dodge_sub_txt
	_prev_dodge_sub_col_mode = dodge_col_mode

	# Combat 4-Slot Quick-Items ([5/6/7/8])
	var q_snap_arr: Array = snapshot.get("quick_items", []) as Array
	var q_ids_live: Array[String] = []
	for q_entry_v: Variant in q_snap_arr:
		if q_entry_v is Dictionary:
			q_ids_live.append(str((q_entry_v as Dictionary).get("item_id", "")))
	if q_ids_live.is_empty() and _rpg_state != null:
		q_ids_live = _rpg_state.get_quick_items()
	_populate_quick_slots(_cmb_quick_slots, q_ids_live)

	# 4. Time-Stop Chain Attack Overlay
	var in_chain: bool = bool(snapshot.get("chain_attack_active", false))
	var in_chain_i: int = 1 if in_chain else 0
	if in_chain_i != _prev_in_chain:
		_prev_in_chain = in_chain_i
		for ctrl_hide: Control in [_cmb_pos_banner, _cmb_art_cluster, _cmb_guard_btn, _cmb_dodge_btn, _cmb_quick_panel]:
			if ctrl_hide != null:
				ctrl_hide.visible = not in_chain
		if _cmb_chain_overlay != null:
			_cmb_chain_overlay.visible = in_chain
	if in_chain and _cmb_chain_overlay != null:
		_update_chain_attack_overlay(snapshot.get("chain_attack", {}) as Dictionary)


func _update_defense_pill_visual(
	btn: Button,
	scrim: ColorRect,
	sub_lbl: Label,
	gold_i: int,
	ready_i: int,
	sub_txt: String,
	col_mode: int,
	prev_gold_i: int,
	prev_ready_i: int,
	prev_sub: String,
	prev_col_mode: int
) -> void:
	if gold_i != prev_gold_i and btn != null:
		btn.add_theme_stylebox_override("normal", _sb_glass_gold if gold_i == 1 else _sb_btn_glass_norm)
	if ready_i != prev_ready_i and scrim != null:
		scrim.visible = (ready_i == 0)
	if sub_txt != prev_sub and sub_lbl != null:
		sub_lbl.text = sub_txt
	if col_mode != prev_col_mode and sub_lbl != null:
		var col: Color = Color("#FFE294")
		if col_mode == 2:
			col = Color("#7CEEFF")
		elif col_mode == 3:
			col = Color("#FFE89E")
		elif col_mode == 0:
			col = R35UITheme.COL_INK_ON_DARK_MUTED
		sub_lbl.add_theme_color_override("font_color", col)


func _update_chain_attack_overlay(chain: Dictionary) -> void:
	var step_idx: int = int(chain.get("step_idx", 0))
	var total_steps: int = maxi(1, int(chain.get("total_steps", 3)))
	var cur_hid: String = str(chain.get("current_hero_id", "aren"))
	var total_dmg: int = int(chain.get("total_damage", 0))
	var chain_key: String = "%d|%d|%s|%d" % [step_idx, total_steps, cur_hid, total_dmg]
	if chain_key == _prev_chain_key:
		return
	_prev_chain_key = chain_key

	if _cmb_chain_dmg_lbl != null:
		_cmb_chain_dmg_lbl.text = "连携累计 %d" % total_dmg
	if _cmb_chain_portrait != null:
		_cmb_chain_portrait.texture = _theme.resolve_portrait(cur_hid)
	if _cmb_chain_actor_lbl != null:
		_cmb_chain_actor_lbl.text = _resolve_hero_zh(cur_hid)
	if _cmb_chain_step_lbl != null:
		_cmb_chain_step_lbl.text = "第 %d / %d 奏" % [mini(step_idx + 1, total_steps), total_steps]

	for mi: int in range(_cmb_chain_mult_pills.size()):
		var mp: Dictionary = _cmb_chain_mult_pills[mi]
		var pill: PanelContainer = mp["pill"] as PanelContainer
		var lbl: Label = mp["lbl"] as Label
		var mstate: int = 2 if mi == step_idx else (1 if mi < step_idx else 0)
		if int(mp.get("_state", -1)) != mstate:
			mp["_state"] = mstate
			if mstate == 2:
				pill.add_theme_stylebox_override("panel", _sb_chain_cur)
				lbl.add_theme_color_override("font_color", Color("#142E46"))
			elif mstate == 1:
				pill.add_theme_stylebox_override("panel", _sb_chain_done)
				lbl.add_theme_color_override("font_color", Color("#FFFFFF"))
			else:
				pill.add_theme_stylebox_override("panel", _sb_glass_sub)
				lbl.add_theme_color_override("font_color", R35UITheme.COL_INK_ON_DARK_MUTED)

	if _rpg_state != null:
		var arts_st: Dictionary = _rpg_state.get_hero_arts_state(cur_hid)
		var active_slots: Array = arts_st.get("active_slots", []) as Array
		for bi: int in range(_cmb_chain_art_btns.size()):
			var bdict: Dictionary = _cmb_chain_art_btns[bi]
			var btn: Button = bdict["btn"] as Button
			if bi >= active_slots.size():
				btn.visible = false
				continue
			btn.visible = true
			var aid: String = str(active_slots[bi])
			var c_key: String = "%s|%s" % [cur_hid, aid]
			if str(bdict.get("_ckey", "")) == c_key:
				continue
			bdict["_ckey"] = c_key
			var adef: Dictionary = _rpg_state.get_art_effective_data(cur_hid, aid)
			(bdict["icon"] as TextureRect).texture = _theme.resolve_art_icon(adef)
			(bdict["name_lbl"] as Label).text = str(adef.get("name_zh", aid))
			var combo_t: String = str(adef.get("combo_apply", ""))
			var elem_t: String = str(ELEMENT_LABELS_ZH.get(str(adef.get("element", "phys")), "斩"))
			(bdict["tag_lbl"] as Label).text = str(COMBO_STAGE_BADGE_MAP.get(combo_t, elem_t + "系"))


# ---------------------------------------------------------------------------
# Process, Input & Interactions
# ---------------------------------------------------------------------------
func _process(delta: float) -> void:
	super._process(delta)
	_pulse_clock += delta
	_step_callout_pool(delta)
	if _result_banner_visible and _r35_victory_panel != null:
		_result_banner_elapsed += maxf(0.0, delta)
		var rem: float = maxf(0.0, _result_banner_duration - _result_banner_elapsed)
		if _vic_timer_bar != null:
			_vic_timer_bar.value = clampf(rem / maxf(0.1, _result_banner_duration), 0.0, 1.0)
		if rem <= RESULT_BANNER_FADE_SEC:
			_r35_victory_panel.modulate.a = clampf(rem / RESULT_BANNER_FADE_SEC, 0.0, 1.0)
		else:
			_r35_victory_panel.modulate.a = 1.0
		if _result_banner_elapsed >= _result_banner_duration:
			hide_battle_result_banner()

	if not _hud_visible or not _in_combat_hud:
		return

	_ring_pulse_accum += delta
	if _ring_pulse_accum < 0.066:
		return
	_ring_pulse_accum = 0.0

	var pulse_v: float = 0.5 + 0.5 * sin(_pulse_clock * 7.0)
	for acard: Dictionary in _cmb_art_cards:
		if bool(acard.get("wind_lit", false)):
			var wcp: PanelContainer = acard["wc_pill"] as PanelContainer
			wcp.modulate = Color(1.0, 0.94 + 0.06 * pulse_v, 0.80 + 0.20 * pulse_v, 1.0)
	if _cmb_telegraph_panel != null and _cmb_telegraph_panel.visible:
		_cmb_telegraph_panel.modulate = Color(1.0, 0.88 + 0.12 * pulse_v, 0.88 + 0.12 * pulse_v, 1.0)
	if _cmb_talent_ring != null and (_cmb_talent_ring.is_ready or _cmb_talent_ring.wind_lit):
		_cmb_talent_ring.pulse_t = _pulse_clock
		_cmb_talent_ring.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not _hud_visible or _showcase_preview:
		return
	if event is InputEventKey:
		var kev: InputEventKey = event as InputEventKey
		if kev.pressed and not kev.echo:
			var kc: Key = kev.physical_keycode if kev.physical_keycode != KEY_NONE else kev.keycode
			if not _elev_open and not _dlg_open:
				if kc == KEY_H:
					set_settings_popover_open(false)
					toggle_controls_help()
					get_viewport().set_input_as_handled()
					return
				if kc == KEY_B and not _in_combat_hud:
					hide_battle_result_banner()
					open_growth_menu_requested.emit("items")
					get_viewport().set_input_as_handled()
					return
	super._unhandled_input(event)


func _on_combat_party_card_clicked(slot_idx: int) -> void:
	var party: Array = _last_combat_snap.get("party", []) as Array
	if slot_idx >= 0 and slot_idx < party.size() and party[slot_idx] is Dictionary:
		var alive: bool = bool((party[slot_idx] as Dictionary).get("alive", true))
		if not alive:
			combat_assist_clicked.emit(slot_idx)
			return
	combat_leader_switch_clicked.emit(slot_idx)


func _on_settings_cam_pressed() -> void:
	if _player_ctrl_ref == null or not is_instance_valid(_player_ctrl_ref):
		return
	if _player_ctrl_ref.has_method("toggle_camera_mode"):
		_player_ctrl_ref.call("toggle_camera_mode")
	elif _player_ctrl_ref.has_method("set_camera_mode"):
		var next_mode: String = "overhead" if _cam_mode_name == "free_3d" else "free_3d"
		_player_ctrl_ref.call("set_camera_mode", next_mode, false)
	_refresh_settings_button_labels()


func _on_settings_auto3d_pressed() -> void:
	if _player_ctrl_ref != null and is_instance_valid(_player_ctrl_ref) and _player_ctrl_ref.has_method("toggle_auto_3d_interior"):
		_player_ctrl_ref.call("toggle_auto_3d_interior")
	_refresh_settings_button_labels()


func _on_settings_unstuck_pressed() -> void:
	set_settings_popover_open(false)
	if _player_ctrl_ref != null and is_instance_valid(_player_ctrl_ref) and _player_ctrl_ref.has_method("trigger_manual_unstuck"):
		_player_ctrl_ref.call("trigger_manual_unstuck")


func _on_settings_help_pressed() -> void:
	set_settings_popover_open(false)
	toggle_controls_help()


func _on_engage_button_pressed() -> void:
	var kev: InputEventKey = InputEventKey.new()
	kev.keycode = KEY_R
	kev.physical_keycode = KEY_R
	kev.pressed = true
	Input.parse_input_event(kev)


# ---------------------------------------------------------------------------
# Visibility & Legacy Flaw Suppression
# ---------------------------------------------------------------------------
func set_hud_visible(vis: bool) -> void:
	if not vis:
		_settings_open = false
		_clear_callouts()
	super.set_hud_visible(vis)


func set_showcase_preview(enabled: bool) -> void:
	super.set_showcase_preview(enabled)
	if enabled:
		_elev_open = false
	_sync_component_visibility()
	_apply_layout()


func _sync_component_visibility() -> void:
	super._sync_component_visibility()
	# Strictly HIDE all R34 redundant / cluttered widgets
	for legacy_ctrl: Control in [
		_banner_panel,
		_space_floor_panel,
		_cam_mode_panel,
		_auto_3d_panel,
		_status_panel,
		_help_collapsed_btn,
		_chest_progress_panel,
	]:
		if legacy_ctrl != null:
			legacy_ctrl.visible = false

	if _minimap_wrap != null:
		_minimap_wrap.visible = _hud_visible and (not _in_combat_hud)
	if _r35_explore_root != null:
		_r35_explore_root.visible = _hud_visible and (not _in_combat_hud)
	if _settings_popover != null:
		_settings_popover.visible = _hud_visible and (not _in_combat_hud) and _settings_open
	if _r35_combat_root != null:
		_r35_combat_root.visible = _hud_visible and _in_combat_hud
	if _r35_callout_layer != null:
		_r35_callout_layer.visible = _hud_visible and _in_combat_hud
	if _r35_victory_backdrop != null:
		_r35_victory_backdrop.visible = false
	if _r35_victory_panel != null:
		_r35_victory_panel.visible = _hud_visible and _result_banner_visible


func _refresh_r35_help_rows() -> void:
	if _help_rows_vbox != null:
		while _help_row_pairs.size() < R35_HELP_ROWS.size():
			var hb: HBoxContainer = HBoxContainer.new()
			hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_help_rows_vbox.add_child(hb)

			var k_lbl: Label = Label.new()
			k_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			hb.add_child(k_lbl)

			var d_lbl: Label = Label.new()
			d_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			d_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			d_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			hb.add_child(d_lbl)

			_help_row_pairs.append({"hbox": hb, "key_lbl": k_lbl, "desc_lbl": d_lbl})

	for i: int in range(R35_HELP_ROWS.size()):
		var pair: Dictionary = _help_row_pairs[i] as Dictionary
		var hbox: Control = pair.get("hbox", null) as Control
		if hbox != null:
			hbox.visible = true
		(pair["key_lbl"] as Label).text = str(R35_HELP_ROWS[i][0])
		(pair["desc_lbl"] as Label).text = str(R35_HELP_ROWS[i][1])

	for j: int in range(R35_HELP_ROWS.size(), _help_row_pairs.size()):
		var extra_pair: Dictionary = _help_row_pairs[j] as Dictionary
		var hbox: Control = extra_pair.get("hbox", null) as Control
		if hbox != null:
			hbox.visible = false


# ---------------------------------------------------------------------------
# Responsive Layout (1920x1080 & 2560x1440, Zero Overlaps)
# ---------------------------------------------------------------------------
func _apply_layout() -> void:
	super._apply_layout()
	if _root == null:
		return
	var vp: Vector2 = _get_viewport_size_safe()
	var s: float = _scale_factor(vp)
	var margin: float = roundf(24.0 * s)

	# Minimap compact bright sky-gold bezel
	var map_d: float = roundf(vp.y * 0.215)
	if _minimap_wrap != null:
		_minimap_wrap.size = Vector2(map_d, map_d)
		_minimap_wrap.position = Vector2(vp.x - map_d - margin, roundf(18.0 * s))
		_sync_static_minimap_caches()
		_ensure_minimap_arrow_overlay_order()
		if _minimap_arrow_overlay != null:
			_minimap_arrow_overlay.queue_redraw()

	_layout_r35_explore(vp, s, margin, map_d)
	_layout_r35_combat(vp, s, margin)
	_layout_r35_victory_and_overlays(vp, s, margin)


func _layout_r35_explore(vp: Vector2, s: float, margin: float, map_d: float) -> void:
	if _r35_explore_root == null:
		return

	# Top-Left Zone & Objective
	if _exp_top_left_vbox != null:
		_exp_top_left_vbox.add_theme_constant_override("separation", roundi(6.0 * s))
		if _zone_bell_icon != null:
			_zone_bell_icon.custom_minimum_size = Vector2(24.0 * s, 24.0 * s)
		if _zone_name_lbl != null:
			_apply_lbl(_zone_name_lbl, _font_ui, roundi(20.0 * s), R35UITheme.COL_INK_ON_DARK, true)
		if _zone_tag_lbl != null:
			_apply_lbl(_zone_tag_lbl, _font_ui, roundi(13.0 * s), Color("#FFE89E"))
		if _obj_lbl != null:
			_apply_lbl(_obj_lbl, _font_ui, roundi(14.0 * s), R35UITheme.COL_INK_ON_DARK_MUTED)
		if _obj_sep != null:
			_obj_sep.custom_minimum_size = Vector2(maxf(1.0, 1.5 * s), roundf(16.0 * s))
		if _exp_chest_icon != null:
			_exp_chest_icon.custom_minimum_size = Vector2(20.0 * s, 20.0 * s)
		if _exp_chest_lbl != null:
			_apply_lbl(_exp_chest_lbl, _font_num, roundi(14.0 * s), Color("#FFE294"))
		_exp_top_left_vbox.position = Vector2(margin, roundf(20.0 * s))
		_exp_top_left_vbox.reset_size()

	# Top-Right Settings Gear Button & Popover
	if _settings_btn != null:
		var sbtn_w: float = roundf(112.0 * s)
		var sbtn_h: float = roundf(36.0 * s)
		if _settings_btn_icon != null:
			_settings_btn_icon.custom_minimum_size = Vector2(18.0 * s, 18.0 * s)
		if _settings_btn_lbl != null:
			_apply_lbl(_settings_btn_lbl, _font_ui, roundi(15.0 * s), R35UITheme.COL_INK_ON_DARK)
		_settings_btn.size = Vector2(sbtn_w, sbtn_h)
		var sbtn_x: float = vp.x - sbtn_w - margin
		var sbtn_y: float = roundf(18.0 * s) + map_d + roundf(8.0 * s)
		_settings_btn.position = Vector2(sbtn_x, sbtn_y)

		if _settings_popover != null:
			var pop_w: float = roundf(290.0 * s)
			for b: Button in [_set_cam_btn, _set_auto3d_btn, _set_unstuck_btn, _set_help_btn]:
				if b != null:
					b.add_theme_font_size_override("font_size", roundi(14.0 * s))
					b.custom_minimum_size = Vector2(pop_w - 24.0 * s, roundf(36.0 * s))
			_settings_popover.custom_minimum_size = Vector2(pop_w, 0.0)
			_settings_popover.reset_size()
			var pmin: Vector2 = _settings_popover.get_combined_minimum_size()
			_settings_popover.size = Vector2(maxf(pop_w, pmin.x), pmin.y)
			_settings_popover.position = Vector2(vp.x - _settings_popover.size.x - margin, sbtn_y + sbtn_h + roundf(6.0 * s))

	# Bottom-Left 3-Hero Active Squad Strip
	if _squad_wrap != null:
		_squad_wrap.add_theme_constant_override("separation", roundi(6.0 * s))
		if _squad_gold_icon != null:
			_squad_gold_icon.custom_minimum_size = Vector2(20.0 * s, 20.0 * s)
		if _squad_gold_lbl != null:
			_apply_lbl(_squad_gold_lbl, _font_num, roundi(16.0 * s), Color("#FFE294"))
		if _squad_meta_sep != null:
			_squad_meta_sep.custom_minimum_size = Vector2(maxf(1.0, 1.5 * s), roundf(16.0 * s))
		if _squad_pouch_icon != null:
			_squad_pouch_icon.custom_minimum_size = Vector2(20.0 * s, 20.0 * s)
		if _squad_pouch_lbl != null:
			_apply_lbl(_squad_pouch_lbl, _font_ui, roundi(13.5 * s), R35UITheme.COL_INK_ON_DARK)

		if _squad_cards_hbox != null:
			_squad_cards_hbox.add_theme_constant_override("separation", roundi(8.0 * s))
		var card_w: float = roundf(184.0 * s)
		var card_h: float = roundf(86.0 * s)
		for card: Dictionary in _squad_cards:
			var btn: Button = card["btn"] as Button
			btn.custom_minimum_size = Vector2(card_w, card_h)
			btn.size = Vector2(card_w, card_h)
			var chb: HBoxContainer = card["hbox"] as HBoxContainer
			chb.add_theme_constant_override("separation", roundi(8.0 * s))
			chb.offset_left = 8.0 * s
			chb.offset_right = -8.0 * s
			chb.offset_top = 6.0 * s
			chb.offset_bottom = -6.0 * s
			var pw: Control = card["pwrap"] as Control
			pw.custom_minimum_size = Vector2(54.0 * s, 54.0 * s)
			var lpill: PanelContainer = card["leader_pill"] as PanelContainer
			lpill.position = Vector2(-2.0 * s, -2.0 * s)
			_apply_lbl(card["leader_lbl"] as Label, _font_ui, roundi(10.0 * s), R35UITheme.COL_INK_PRIMARY)
			(card["role_icon"] as TextureRect).custom_minimum_size = Vector2(18.0 * s, 18.0 * s)
			_apply_lbl(card["name_lbl"] as Label, _font_ui, roundi(15.0 * s), R35UITheme.COL_INK_ON_DARK)
			_apply_lbl(card["lv_lbl"] as Label, _font_num, roundi(13.0 * s), Color("#FFE294"))
			(card["hp_bar"] as ProgressBar).custom_minimum_size = Vector2(0.0, roundf(9.0 * s))
			_apply_lbl(card["hp_lbl"] as Label, _font_num, roundi(13.0 * s), R35UITheme.COL_INK_ON_DARK)

		_squad_wrap.reset_size()
		var sw_min: Vector2 = _squad_wrap.get_combined_minimum_size()
		_squad_wrap.size = sw_min
		_squad_wrap.position = Vector2(margin, vp.y - sw_min.y - margin)

	# Bottom-Right Quick-Item Tray & Shortcut Pills
	if _exp_quick_wrap != null:
		_exp_quick_wrap.add_theme_constant_override("separation", roundi(6.0 * s))
		_exp_quick_hbox.add_theme_constant_override("separation", roundi(8.0 * s))
		_layout_quick_slot_list(_exp_quick_slots, 76.0 * s, 68.0 * s, s)
		_exp_actions_hbox.add_theme_constant_override("separation", roundi(8.0 * s))
		for abtn: Button in [_exp_growth_btn, _exp_bag_btn, _exp_engage_btn]:
			if abtn != null:
				abtn.add_theme_font_size_override("font_size", roundi(13.5 * s))
				abtn.custom_minimum_size = Vector2(roundf(100.0 * s), roundf(34.0 * s))
		_exp_quick_wrap.reset_size()
		var qw_min: Vector2 = _exp_quick_wrap.get_combined_minimum_size()
		_exp_quick_wrap.size = qw_min
		_exp_quick_wrap.position = Vector2(vp.x - qw_min.x - margin, vp.y - qw_min.y - margin)


func _layout_quick_slot_list(slots_ui: Array[Dictionary], w: float, h: float, s: float) -> void:
	for sl: Dictionary in slots_ui:
		var btn: Button = sl["btn"] as Button
		btn.custom_minimum_size = Vector2(w, h)
		btn.size = Vector2(w, h)
		var ic: TextureRect = sl["icon"] as TextureRect
		var ic_sz: float = minf(w, h) * 0.62
		ic.position = Vector2((w - ic_sz) * 0.5, (h - ic_sz) * 0.5)
		ic.size = Vector2(ic_sz, ic_sz)
		var kp: PanelContainer = sl["key_pill"] as PanelContainer
		kp.position = Vector2(3.0 * s, 3.0 * s)
		_apply_lbl(sl["key_lbl"] as Label, _font_num, roundi(11.0 * s), R35UITheme.COL_INK_ON_DARK)
		var cp: PanelContainer = sl["cnt_pill"] as PanelContainer
		_apply_lbl(sl["cnt_lbl"] as Label, _font_num, roundi(11.5 * s), Color("#FFE294"))
		cp.reset_size()
		var cmin: Vector2 = cp.get_combined_minimum_size()
		cp.position = Vector2(w - cmin.x - 3.0 * s, h - cmin.y - 3.0 * s)


func _layout_r35_combat(vp: Vector2, s: float, margin: float) -> void:
	if _r35_combat_root == null:
		return

	# 1. Top-Center Enemy Plate
	if _cmb_enemy_wrap != null:
		var ew: float = roundf(660.0 * s)
		_cmb_enemy_wrap.add_theme_constant_override("separation", roundi(5.0 * s))
		_apply_lbl(_cmb_elite_lbl, _font_ui, roundi(12.0 * s), R35UITheme.COL_INK_PRIMARY)
		_apply_lbl(_cmb_enemy_name_lbl, _font_ui, roundi(20.0 * s), R35UITheme.COL_INK_ON_DARK, true)
		_apply_lbl(_cmb_enemy_lv_lbl, _font_num, roundi(16.0 * s), Color("#FFE294"))
		_apply_lbl(_cmb_aggro_lbl, _font_ui, roundi(13.0 * s), Color("#FFE294"))
		_cmb_enemy_hp_bar.custom_minimum_size = Vector2(0.0, roundf(14.0 * s))
		_apply_lbl(_cmb_enemy_hp_lbl, _font_num, roundi(14.0 * s), R35UITheme.COL_INK_ON_DARK)
		_cmb_enemy_hp_lbl.custom_minimum_size = Vector2(106.0 * s, 0.0)
		_apply_lbl(_cmb_weakness_lbl, _font_ui, roundi(13.0 * s), Color("#9AE9F5"))
		_apply_lbl(_cmb_prime_lbl, _font_ui, roundi(13.0 * s), Color("#FFE294"))
		_apply_lbl(_cmb_guard_stance_lbl, _font_ui, roundi(11.5 * s), Color("#142E46"))
		_apply_lbl(_cmb_vuln_lbl, _font_ui, roundi(11.5 * s), Color("#FFFFFF"))
		for cp: Dictionary in _cmb_combo_pills:
			_apply_lbl(cp["lbl"] as Label, _font_ui, roundi(13.0 * s), R35UITheme.COL_INK_ON_DARK_MUTED)
			cp["_active"] = -1
		_cmb_combo_timer_bar.custom_minimum_size = Vector2(0.0, roundf(5.0 * s))
		_apply_lbl(_cmb_telegraph_name_lbl, _font_ui, roundi(14.0 * s), Color("#FFE294"))
		_cmb_telegraph_bar.custom_minimum_size = Vector2(0.0, roundf(10.0 * s))
		_apply_lbl(_cmb_telegraph_hint_lbl, _font_ui, roundi(12.5 * s), Color("#FFF3BA"))

		_cmb_enemy_wrap.custom_minimum_size = Vector2(ew, 0.0)
		_cmb_enemy_wrap.reset_size()
		var emin: Vector2 = _cmb_enemy_wrap.get_combined_minimum_size()
		_cmb_enemy_wrap.size = Vector2(ew, emin.y)
		_cmb_enemy_wrap.position = Vector2((vp.x - ew) * 0.5, roundf(18.0 * s))

	# 2. Left Edge Concert Gauge + 3-Hero Live Combat Cards
	if _cmb_left_vbox != null:
		var lw: float = roundf(276.0 * s)
		_cmb_left_vbox.add_theme_constant_override("separation", roundi(8.0 * s))
		_cmb_concert_btn.custom_minimum_size = Vector2(lw, roundf(88.0 * s))
		_cmb_concert_icon.custom_minimum_size = Vector2(22.0 * s, 22.0 * s)
		_apply_lbl(_cmb_concert_title_lbl, _font_ui, roundi(16.0 * s), R35UITheme.COL_INK_ON_DARK)
		_apply_lbl(_cmb_concert_val_lbl, _font_num, roundi(16.0 * s), Color("#FFE294"))
		_apply_lbl(_cmb_concert_hint_lbl, _font_ui, roundi(12.5 * s), R35UITheme.COL_INK_ON_DARK_MUTED)
		_prev_concert_bars_bucket = -1
		for sbar: ProgressBar in _cmb_concert_segs:
			sbar.custom_minimum_size = Vector2(0.0, roundf(11.0 * s))

		_cmb_party_vbox.add_theme_constant_override("separation", roundi(7.0 * s))
		var ch: float = roundf(84.0 * s)
		for pcard: Dictionary in _cmb_party_cards:
			var pbtn: Button = pcard["btn"] as Button
			pbtn.custom_minimum_size = Vector2(lw, ch)
			var phb: HBoxContainer = pcard["hbox"] as HBoxContainer
			phb.add_theme_constant_override("separation", roundi(8.0 * s))
			phb.offset_left = 8.0 * s
			phb.offset_right = -8.0 * s
			phb.offset_top = 6.0 * s
			phb.offset_bottom = -6.0 * s
			var pbox: Control = pcard["port_box"] as Control
			pbox.custom_minimum_size = Vector2(48.0 * s, 48.0 * s)
			var ri: TextureRect = pcard["role_icon"] as TextureRect
			ri.size = Vector2(18.0 * s, 18.0 * s)
			ri.position = Vector2(32.0 * s, 34.0 * s)
			_apply_lbl(pcard["name_lbl"] as Label, _font_ui, roundi(15.0 * s), R35UITheme.COL_INK_ON_DARK)
			_apply_lbl(pcard["badge_lbl"] as Label, _font_num, roundi(11.5 * s), R35UITheme.COL_INK_ON_DARK)
			(pcard["hp_bar"] as ProgressBar).custom_minimum_size = Vector2(0.0, roundf(9.0 * s))
			_apply_lbl(pcard["hp_lbl"] as Label, _font_num, roundi(13.0 * s), R35UITheme.COL_INK_ON_DARK)
			_apply_lbl(pcard["tal_lbl"] as Label, _font_num, roundi(12.0 * s), Color("#9AE9F5"))

		_cmb_left_vbox.reset_size()
		var lmin: Vector2 = _cmb_left_vbox.get_combined_minimum_size()
		_cmb_left_vbox.size = lmin
		_cmb_left_vbox.position = Vector2(margin, roundf(200.0 * s))

	# 3. Bottom-Right Arc Art Cluster + Dodge + Combat Quickbar
	if _cmb_pos_banner != null and _cmb_pos_lbl != null:
		_apply_lbl(_cmb_pos_lbl, _font_ui, roundi(14.0 * s), R35UITheme.COL_INK_ON_DARK)
		var pb_w: float = roundf(276.0 * s)
		var pb_h: float = roundf(32.0 * s)
		_cmb_pos_banner.size = Vector2(pb_w, pb_h)
		_cmb_pos_banner.position = Vector2(vp.x - pb_w - margin, vp.y - roundf(424.0 * s))

	var art_w: float = roundf(92.0 * s)
	var art_h: float = roundf(96.0 * s)
	# Sculpted non-overlapping arc offsets from bottom-right viewport corner:
	# [J]=slot0, [K]=slot1, [L]=slot2, [U]=slot3
	var art_offsets: Array[Vector2] = [
		Vector2(-222.0 * s, -324.0 * s), # [J] upper-left arc
		Vector2(-298.0 * s, -212.0 * s), # [K] mid-left arc
		Vector2(-260.0 * s, -98.0 * s),  # [L] lower-left arc
		Vector2(-116.0 * s, -348.0 * s), # [U] top arc
	]
	for ai: int in range(_cmb_art_cards.size()):
		var acard: Dictionary = _cmb_art_cards[ai]
		var abtn: Button = acard["btn"] as Button
		var cur_h: float = roundf(88.0 * s) if ai == 2 else art_h
		abtn.size = Vector2(art_w, cur_h)
		abtn.position = vp + art_offsets[ai]

		var ic: TextureRect = acard["icon"] as TextureRect
		var ic_sz: float = roundf(44.0 * s)
		ic.size = Vector2(ic_sz, ic_sz)
		ic.position = Vector2((art_w - ic_sz) * 0.5, roundf(20.0 * s))

		(acard["key_pill"] as PanelContainer).position = Vector2(4.0 * s, 4.0 * s)
		_apply_lbl(acard["key_lbl"] as Label, _font_num, roundi(11.5 * s), R35UITheme.COL_INK_ON_DARK)

		var tp: PanelContainer = acard["tag_pill"] as PanelContainer
		_apply_lbl(acard["tag_lbl"] as Label, _font_ui, roundi(10.5 * s), R35UITheme.COL_INK_ON_DARK)
		tp.reset_size()
		var tmin: Vector2 = tp.get_combined_minimum_size()
		tp.position = Vector2(art_w - tmin.x - 4.0 * s, 5.0 * s)

		var wcp: PanelContainer = acard["wc_pill"] as PanelContainer
		_apply_lbl(acard["wc_lbl"] as Label, _font_ui, roundi(10.5 * s), R35UITheme.COL_INK_PRIMARY)
		wcp.reset_size()
		var wc_min: Vector2 = wcp.get_combined_minimum_size()
		wcp.position = Vector2((art_w - wc_min.x) * 0.5, roundf(-wc_min.y * 0.6 - 7.0 * s))

		var nl: Label = acard["name_lbl"] as Label
		_apply_lbl(nl, _font_ui, roundi(12.0 * s), R35UITheme.COL_INK_ON_DARK, true)
		nl.position = Vector2(4.0 * s, cur_h - roundf(22.0 * s))
		nl.size = Vector2(art_w - 8.0 * s, roundf(18.0 * s))

		var cds: PanelContainer = acard["cd_scrim"] as PanelContainer
		_apply_lbl(acard["cd_lbl"] as Label, _font_num_extra_r35, roundi(16.0 * s), Color.WHITE)
		cds.reset_size()
		var cds_min: Vector2 = cds.get_combined_minimum_size()
		cds.position = Vector2((art_w - cds_min.x) * 0.5, (cur_h - cds_min.y) * 0.5 - 4.0 * s)

	# Central Talent Art Core ([I])
	if _cmb_talent_btn != null:
		var tsz: float = roundf(114.0 * s)
		_cmb_talent_btn.size = Vector2(tsz, tsz)
		_cmb_talent_btn.position = vp + Vector2(-146.0 * s, -174.0 * s)
		if _cmb_talent_icon != null:
			var ti_sz: float = roundf(40.0 * s)
			_cmb_talent_icon.size = Vector2(ti_sz, ti_sz)
			_cmb_talent_icon.position = Vector2((tsz - ti_sz) * 0.5, roundf(22.0 * s))
		var tkp: PanelContainer = _cmb_talent_btn.get_node_or_null("TalentKeyPill") as PanelContainer
		if tkp != null:
			_apply_lbl(_cmb_talent_key_lbl, _font_num, roundi(11.5 * s), R35UITheme.COL_INK_ON_DARK)
			tkp.reset_size()
			var tk_min: Vector2 = tkp.get_combined_minimum_size()
			tkp.position = Vector2((tsz - tk_min.x) * 0.5, roundf(4.0 * s))
		if _cmb_talent_name_lbl != null:
			_apply_lbl(_cmb_talent_name_lbl, _font_ui, roundi(11.0 * s), R35UITheme.COL_INK_ON_DARK, true)
			_cmb_talent_name_lbl.position = Vector2(10.0 * s, tsz - roundf(45.0 * s))
			_cmb_talent_name_lbl.size = Vector2(tsz - 20.0 * s, roundf(17.0 * s))
		if _cmb_talent_pct_lbl != null:
			_apply_lbl(_cmb_talent_pct_lbl, _font_num, roundi(12.5 * s), Color("#FFE294"), true)
			_cmb_talent_pct_lbl.position = Vector2(12.0 * s, tsz - roundf(26.0 * s))
			_cmb_talent_pct_lbl.size = Vector2(tsz - 24.0 * s, roundf(17.0 * s))

	# Combat Quick-Items ([5/6/7/8]) & [Space] Dodge Pill (left of [K]/[L])
	var cq_w: float = roundf(328.0 * s)
	var cq_h: float = roundf(74.0 * s)
	var cq_x: float = vp.x - roundf(332.0 * s) - cq_w
	var cq_y: float = vp.y - cq_h - margin
	if _cmb_quick_panel != null:
		_layout_quick_slot_list(_cmb_quick_slots, 72.0 * s, 58.0 * s, s)
		_cmb_quick_panel.reset_size()
		var qmin: Vector2 = _cmb_quick_panel.get_combined_minimum_size()
		_cmb_quick_panel.size = Vector2(qmin.x, qmin.y)
		cq_x = vp.x - roundf(332.0 * s) - qmin.x
		cq_y = vp.y - qmin.y - margin
		_cmb_quick_panel.position = Vector2(cq_x, cq_y)

	var dh: float = _cmb_quick_panel.size.y if _cmb_quick_panel != null else cq_h
	var dgap: float = roundf(10.0 * s)
	var dw: float = roundf(152.0 * s)
	var gw: float = roundf(146.0 * s)
	if _cmb_dodge_btn != null:
		_layout_defense_pill(_cmb_dodge_btn, _cmb_dodge_key_lbl, _cmb_dodge_title_lbl, _cmb_dodge_sub_lbl, dw, dh, s)
		_cmb_dodge_btn.position = Vector2(cq_x - dw - dgap, cq_y)
	if _cmb_guard_btn != null:
		_layout_defense_pill(_cmb_guard_btn, _cmb_guard_key_lbl, _cmb_guard_title_lbl, _cmb_guard_sub_lbl, gw, dh, s)
		var dodge_left: float = _cmb_dodge_btn.position.x if _cmb_dodge_btn != null else cq_x
		_cmb_guard_btn.position = Vector2(dodge_left - gw - dgap, cq_y)

	# Time-Stop Chain Attack Overlay
	if _cmb_chain_overlay != null:
		var ctw: float = roundf(660.0 * s)
		_apply_lbl(_cmb_chain_title_lbl, _font_ui, roundi(20.0 * s), Color("#FFE89E"))
		for mp: Dictionary in _cmb_chain_mult_pills:
			_apply_lbl(mp["lbl"] as Label, _font_num, roundi(15.5 * s), R35UITheme.COL_INK_ON_DARK_MUTED)
			mp["_state"] = -1
		_apply_lbl(_cmb_chain_dmg_lbl, _font_num_extra_r35, roundi(20.0 * s), R35UITheme.COL_INK_ON_DARK)
		_cmb_chain_top_panel.custom_minimum_size = Vector2(ctw, 0.0)
		_cmb_chain_top_panel.reset_size()
		var ct_min: Vector2 = _cmb_chain_top_panel.get_combined_minimum_size()
		_cmb_chain_top_panel.size = Vector2(ctw, ct_min.y)
		var enemy_bot: float = (_cmb_enemy_wrap.position.y + _cmb_enemy_wrap.size.y + 12.0 * s) if _cmb_enemy_wrap != null else roundf(188.0 * s)
		_cmb_chain_top_panel.position = Vector2((vp.x - ctw) * 0.5, maxf(roundf(188.0 * s), enemy_bot))

		var cpw: float = roundf(680.0 * s)
		var cph: float = roundf(154.0 * s)
		_cmb_chain_portrait.custom_minimum_size = Vector2(86.0 * s, 86.0 * s)
		_apply_lbl(_cmb_chain_actor_lbl, _font_ui, roundi(15.0 * s), R35UITheme.COL_INK_ON_DARK)
		_apply_lbl(_cmb_chain_step_lbl, _font_num, roundi(13.0 * s), Color("#FFE294"))
		for bdict: Dictionary in _cmb_chain_art_btns:
			var b: Button = bdict["btn"] as Button
			b.custom_minimum_size = Vector2(124.0 * s, 126.0 * s)
			_apply_lbl(bdict["key_lbl"] as Label, _font_num, roundi(13.0 * s), Color("#FFE294"))
			(bdict["icon"] as TextureRect).custom_minimum_size = Vector2(46.0 * s, 46.0 * s)
			_apply_lbl(bdict["name_lbl"] as Label, _font_ui, roundi(13.5 * s), R35UITheme.COL_INK_ON_DARK)
			_apply_lbl(bdict["tag_lbl"] as Label, _font_ui, roundi(11.5 * s), Color("#9AE9F5"))
		_cmb_chain_picker_panel.size = Vector2(cpw, cph)
		_cmb_chain_picker_panel.position = Vector2((vp.x - cpw) * 0.5, vp.y - cph - roundf(28.0 * s))
	_prev_combo_stage = "__init__"
	_prev_chain_key = ""


func _layout_defense_pill(
	btn: Button,
	key_lbl: Label,
	title_lbl: Label,
	sub_lbl: Label,
	w: float,
	h: float,
	s: float
) -> void:
	_apply_lbl(key_lbl, _font_num, roundi(11.5 * s), R35UITheme.COL_INK_ON_DARK)
	_apply_lbl(title_lbl, _font_ui, roundi(14.5 * s), R35UITheme.COL_INK_ON_DARK)
	_apply_lbl(sub_lbl, _font_ui, roundi(12.0 * s), Color("#FFE294"))
	btn.custom_minimum_size = Vector2(w, h)
	btn.size = Vector2(w, h)


func _layout_r35_victory_and_overlays(vp: Vector2, s: float, margin: float) -> void:
	if _r35_victory_panel != null:
		var vw: float = roundf(660.0 * s)
		var vb: VBoxContainer = _r35_victory_panel.get_node_or_null("ResultBannerVBox") as VBoxContainer
		if vb != null:
			vb.add_theme_constant_override("separation", roundi(6.0 * s))
			var stats_hb: HBoxContainer = vb.get_node_or_null("ResultStatBadgesRow") as HBoxContainer
			if stats_hb != null:
				stats_hb.add_theme_constant_override("separation", roundi(8.0 * s))
		if _vic_title_lbl != null:
			if _font_ui != null:
				_vic_title_lbl.add_theme_font_override("font", _font_ui)
			_vic_title_lbl.add_theme_font_size_override("font_size", roundi(18.0 * s))
			if not _vic_title_lbl.has_theme_color_override("font_color"):
				_vic_title_lbl.add_theme_color_override("font_color", R35UITheme.COL_ACCENT_SKY)
		_apply_lbl(_vic_sub_lbl, _font_ui, roundi(12.5 * s), R35UITheme.COL_INK_MUTED)
		for bi: int in range(_vic_stat_vals.size()):
			if bi < _vic_stat_prefixes.size():
				_apply_lbl(_vic_stat_prefixes[bi], _font_ui, roundi(12.0 * s), R35UITheme.COL_INK_MUTED)
			var val_col: Color = Color("#B87314") if bi == 4 else R35UITheme.COL_ACCENT_SKY
			_apply_lbl(_vic_stat_vals[bi], _font_num_extra_r35, roundi(15.0 * s), val_col)
			var chb: HBoxContainer = _vic_stat_vals[bi].get_parent() as HBoxContainer
			if chb != null:
				chb.add_theme_constant_override("separation", roundi(4.0 * s))
		_apply_lbl(_vic_levelup_lbl, _font_ui, roundi(13.0 * s), Color("#1A8E5F"))
		if _vic_loot_hbox != null:
			_vic_loot_hbox.add_theme_constant_override("separation", roundi(8.0 * s))
		for slot: Dictionary in _vic_loot_slots:
			(slot["icon"] as TextureRect).custom_minimum_size = Vector2(roundf(32.0 * s), roundf(32.0 * s))
			(slot["hbox"] as HBoxContainer).add_theme_constant_override("separation", roundi(5.0 * s))
			_apply_lbl(slot["lbl"] as Label, _font_ui, roundi(12.5 * s), R35UITheme.COL_INK_PRIMARY)
		if _vic_timer_bar != null:
			_vic_timer_bar.custom_minimum_size = Vector2(0.0, maxf(3.0, roundf(3.0 * s)))
		_r35_victory_panel.custom_minimum_size = Vector2(vw, roundf(122.0 * s))
		_r35_victory_panel.reset_size()
		var vmin: Vector2 = _r35_victory_panel.get_combined_minimum_size()
		var bw: float = clampf(maxf(vw, vmin.x), vw, vp.x - margin * 2.0)
		_r35_victory_panel.size = Vector2(bw, maxf(vmin.y, roundf(122.0 * s)))
		_r35_victory_panel.position = Vector2(roundf((vp.x - _r35_victory_panel.size.x) * 0.5), roundf(22.0 * s))

	if _help_expanded_panel != null:
		var hw: float = roundf(480.0 * s)
		for pair_v: Variant in _help_row_pairs:
			var pair: Dictionary = pair_v as Dictionary
			var kl: Label = pair.get("key_lbl", null) as Label
			var dl: Label = pair.get("desc_lbl", null) as Label
			if kl != null:
				_apply_lbl(kl, _font_num, roundi(14.5 * s), R35UITheme.COL_ACCENT_SKY)
			if dl != null:
				_apply_lbl(dl, _font_ui, roundi(14.5 * s), R35UITheme.COL_INK_PRIMARY)
		_help_expanded_panel.custom_minimum_size = Vector2(hw, 0.0)
		_help_expanded_panel.reset_size()
		var hmin: Vector2 = _help_expanded_panel.get_combined_minimum_size()
		_help_expanded_panel.size = Vector2(maxf(hw, hmin.x), hmin.y)
		var bot_clear: float = roundf(148.0 * s)
		_help_expanded_panel.position = Vector2(vp.x - _help_expanded_panel.size.x - margin, vp.y - _help_expanded_panel.size.y - bot_clear)

	_layout_r32_toast_for_vp(vp, s)

	if _dlg_body_lbl != null:
		_apply_lbl(_dlg_body_lbl, _font_body, roundi(21.0 * s), R35UITheme.COL_INK_PRIMARY)
	if _dlg_hint_lbl != null:
		_apply_lbl(_dlg_hint_lbl, _font_ui, roundi(14.5 * s), R35UITheme.COL_INK_MUTED)


func _layout_r32_toast() -> void:
	var vp: Vector2 = _get_viewport_size_safe()
	_layout_r32_toast_for_vp(vp, _scale_factor(vp))


func _layout_r32_toast_for_vp(vp: Vector2, s: float) -> void:
	if _r32_toast_panel == null or _r32_toast_lbl == null:
		return
	_r32_toast_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_apply_lbl(_r32_toast_lbl, _font_ui, roundi(16.0 * s), R35UITheme.COL_INK_PRIMARY)
	_r32_toast_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	_r32_toast_lbl.custom_minimum_size = Vector2.ZERO
	_r32_toast_panel.custom_minimum_size = Vector2(roundf(180.0 * s), roundf(38.0 * s))
	_r32_toast_panel.reset_size()

	var max_w: float = roundf(vp.x * 0.46)
	var tmin: Vector2 = _r32_toast_panel.get_combined_minimum_size()
	if tmin.x > max_w:
		_r32_toast_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_r32_toast_lbl.custom_minimum_size = Vector2(max_w - 48.0 * s, 0.0)
		_r32_toast_panel.reset_size()
		tmin = _r32_toast_panel.get_combined_minimum_size()

	var tw: float = clampf(tmin.x, roundf(180.0 * s), max_w)
	var th: float = maxf(tmin.y, roundf(38.0 * s))
	_r32_toast_panel.size = Vector2(tw, th)
	var ty: float = roundf(24.0 * s)
	if _in_combat_hud:
		ty = roundf(192.0 * s)
		if _cmb_enemy_wrap != null and _cmb_enemy_wrap.visible and _cmb_enemy_wrap.size.y > 10.0:
			ty = maxf(ty, _cmb_enemy_wrap.position.y + _cmb_enemy_wrap.size.y + roundf(10.0 * s))
	elif _result_banner_visible and _r35_victory_panel != null and _r35_victory_panel.visible and _r35_victory_panel.size.y > 10.0:
		ty = maxf(ty, _r35_victory_panel.position.y + _r35_victory_panel.size.y + roundf(10.0 * s))
	_r32_toast_panel.position = Vector2((vp.x - tw) * 0.5, ty)


# ---------------------------------------------------------------------------
# Diagnostics Gate Helper
# ---------------------------------------------------------------------------
func get_r35_hud_diagnostics() -> Dictionary:
	var vp: Vector2 = _get_viewport_size_safe()
	var legacy_hidden: bool = true
	for lctrl: Control in [
		_banner_panel, _space_floor_panel, _cam_mode_panel,
		_auto_3d_panel, _status_panel, _help_collapsed_btn, _chest_progress_panel
	]:
		if lctrl != null and lctrl.visible:
			legacy_hidden = false
			break

	var explore_icons: int = _count_non_null_icons(_r35_explore_root, false)
	var combat_icons: int = _count_non_null_icons(_r35_combat_root, false)
	var active_icons: int = combat_icons if _in_combat_hud else explore_icons

	var offscreen: Array[String] = []
	var bounds: Rect2 = Rect2(Vector2(-2.0, -2.0), vp + Vector2(4.0, 4.0))
	var check_roots: Array[Control] = []
	if _in_combat_hud:
		if _r35_combat_root != null:
			check_roots.append(_r35_combat_root)
	else:
		if _r35_explore_root != null:
			check_roots.append(_r35_explore_root)
		if _minimap_wrap != null:
			check_roots.append(_minimap_wrap)
	if _result_banner_visible and _r35_victory_panel != null:
		check_roots.append(_r35_victory_panel)
	if _controls_expanded and _help_expanded_panel != null:
		check_roots.append(_help_expanded_panel)
	for cr: Control in check_roots:
		_collect_offscreen_controls(cr, bounds, offscreen)

	return {
		"mode": "combat" if _in_combat_hud else "explore",
		"visible_mode": "combat" if _in_combat_hud else "explore",
		"active_icons": active_icons,
		"explore_icons_non_null": explore_icons,
		"combat_icons_non_null": combat_icons,
		"legacy_clutter_hidden": legacy_hidden,
		"offscreen_controls": offscreen.size(),
		"offscreen_details": offscreen,
		"settings_popover_open": _settings_open,
		"victory_modal_open": false,
		"result_banner_visible": _result_banner_visible,
		"result_banner_nonblocking": true,
		"viewport_size": [int(vp.x), int(vp.y)],
	}


func _count_non_null_icons(root_ctrl: Control, require_visible: bool) -> int:
	if root_ctrl == null:
		return 0
	var cnt: int = 0
	var stack: Array[Node] = [root_ctrl]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is Control and require_visible and not (cur as Control).visible:
			continue
		if cur is TextureRect:
			if (cur as TextureRect).texture != null:
				cnt += 1
		for ch: Node in cur.get_children():
			stack.append(ch)
	return cnt


func _collect_offscreen_controls(root_ctrl: Control, bounds: Rect2, out_names: Array[String]) -> void:
	if root_ctrl == null or not root_ctrl.visible:
		return
	var stack: Array[Control] = [root_ctrl]
	while not stack.is_empty():
		var cur: Control = stack.pop_back()
		if not cur.visible:
			continue
		var skip_rect: bool = cur in [_r35_explore_root, _r35_combat_root, _r35_callout_layer, _cmb_art_cluster, _cmb_chain_overlay]
		if not skip_rect and cur.size.x >= 4.0 and cur.size.y >= 4.0:
			var r: Rect2 = cur.get_global_rect()
			if r.position.x < bounds.position.x or r.position.y < bounds.position.y or r.end.x > bounds.end.x or r.end.y > bounds.end.y:
				out_names.append("%s(%s)" % [cur.name, str(r)])
		for ch: Node in cur.get_children():
			if ch is Control:
				stack.append(ch as Control)
