extends R37UIHud
class_name R38UIHud

## Round 38 Polish Combat HUD, Ally Skill Visibility, Unified Portrait Theme & Punchy Callouts:
## - Upgrade 1 (Left Party Cards): 4px Aggro Gauge micro-bar (cyan -> amber -> coral),
##   "降仇" decay pill & "锁仇 Xs" taunt lock pill, Live Ally Skill Banner strip
##   (`▶ 岩壁嘲讽 · 拉稳仇恨`) with smooth fade-out, and up to 3 Tactical Readiness Pills
##   + 2 active Buff micro-tags per hero.
## - Upgrade 2 (Left-Bottom Ally Tactical Feed): semi-transparent dark-azure glass card
##   showing latest 1-3 `recent_ally_events`, hidden when empty or during Chain Attack cinema.
## - Upgrade 3 (Top-Center Leash / Disengage Warning + `[Esc] 撤退` + Top-Right `[M] 音效:开/关`):
##   amber disengage warning strip with progress bar, clickable retreat button emitting
##   `combat_retreat_clicked`, and non-overlapping mute toggle emitting `audio_mute_toggled`.
## - Upgrade 4 (Bottom-Right Leader Arts Synergy Highlight): sunlit-gold pulsing border
##   glow + floating synergy tag (`接倾覆!` / `共鸣!` / `破衡!`) when ready & recommended.
## - Upgrade 5 (Punchy Bouncing Damage Callouts + Framed Ally Skill Bubbles):
##   26px normal (`1.26x -> 1.0x`), 30px flank/back/weakness (`1.34x -> 1.0x`),
##   38px crit/combo/resonance (`1.48x -> 1.02x` damped bounce), plus dedicated frosted
##   dark-marine element-bordered `"ally_skill"` bubbles lasting 1.85s above casting allies.

signal combat_retreat_clicked()
signal audio_mute_toggled()

const R38_MAX_READINESS_PILLS: int = 3
const R38_MAX_BUFF_PILLS: int = 2
const R38_MAX_FEED_LINES: int = 3
const R38_ALLY_BUBBLE_START_IDX: int = 20
const R38_ALLY_SKILL_DURATION_SEC: float = 1.85
const R38_BANNER_FADE_SEC: float = 0.60

const R38_SOUTH_BAY_SWITCH_Z: float = 125.0
const R38_SOUTH_BAY_VIEW_CENTER: Vector2 = Vector2(0.0, 228.0)
const R38_SOUTH_BAY_VIEW_RADIUS_M: float = 104.0

var _south_bay_static_vp: SubViewport = null
var _south_bay_static_canvas: _R38SouthBayStaticControl = null
var _south_bay_static_sz: Vector2i = Vector2i.ZERO
var _south_bay_static_drawn: bool = false


class _R38SouthBayStaticControl extends Control:
	var hud: R38UIHud = null

	func _draw() -> void:
		if hud != null:
			hud._draw_south_bay_static_drawn(self)

var _r38_styles_ready: bool = false
var _r38_pulse_accum: float = 0.0
var _audio_muted: bool = false

# Reusable StyleBoxes (allocated ONCE — zero per-frame GC allocations)
var _sb_r38_aggro_track: StyleBoxFlat = null
var _sb_r38_aggro_calm: StyleBoxFlat = null
var _sb_r38_aggro_warn: StyleBoxFlat = null
var _sb_r38_aggro_hot: StyleBoxFlat = null
var _sb_r38_decay_pill: StyleBoxFlat = null
var _sb_r38_taunt_pill: StyleBoxFlat = null

var _sb_r38_banner_map: Dictionary = {}
var _sb_r38_pill_tones: Dictionary = {}
var _sb_r38_pill_cd: StyleBoxFlat = null
var _sb_r38_pill_buff: StyleBoxFlat = null

var _sb_r38_feed_card: StyleBoxFlat = null
var _sb_r38_leash_panel: StyleBoxFlat = null
var _sb_r38_mute_off: StyleBoxFlat = null

var _sb_r38_art_synergy: StyleBoxFlat = null
var _sb_r38_synergy_glow: StyleBoxFlat = null
var _sb_r38_synergy_pill: StyleBoxFlat = null
var _sb_r38_bubble_map: Dictionary = {}

# Upgrade 1: Party card extension containers
var _r38_party_exts: Array[Dictionary] = []

# Upgrade 2: Left-bottom Compact Ally Tactical Feed
var _cmb_ally_feed_panel: PanelContainer = null
var _cmb_ally_feed_hdr_lbl: Label = null
var _cmb_ally_feed_hdr_dot: ColorRect = null
var _cmb_ally_feed_lines: Array[Label] = []
var _prev_feed_key: String = "__init__"
var _r38_feed_line_count: int = 0

# Upgrade 3: Top-center Leash Warning, [Esc] Retreat, Top-right [M] Audio Mute
var _cmb_leash_panel: PanelContainer = null
var _cmb_leash_lbl: Label = null
var _cmb_leash_timer_lbl: Label = null
var _cmb_leash_bar: ProgressBar = null
var _prev_leash_vis: int = -1
var _prev_leash_txt: String = ""
var _prev_leash_tstr: String = ""

var _cmb_retreat_btn: Button = null
var _audio_mute_btn: Button = null
var _prev_audio_muted_ui: int = -1

# Upgrade 4: Leader art synergy highlight references
var _r38_art_synergy_exts: Array[Dictionary] = []
var _cmb_talent_syn_pill: PanelContainer = null
var _cmb_talent_syn_lbl: Label = null
var _prev_talent_syn_key: String = "__init__"

# Upgrade 5: Framed Ally Skill Bubbles for callout pool slots 20..23
var _r38_bubbles_built: bool = false


func _ready() -> void:
	super._ready()
	_chests_total = 36
	set_chest_progress(_chests_opened, 36)
	refresh_r35_explore_hud()


func _ensure_theme() -> void:
	if _theme == null:
		_theme = R38UITheme.new()
	super._ensure_theme()


func bind_r35_systems(rpg_state: R35RPGState, combat_engine: R35CombatEngine, ui_theme: RefCounted = null) -> void:
	var use_theme: RefCounted = ui_theme
	if use_theme == null or not (use_theme is R38UITheme):
		use_theme = R38UITheme.new()
	super.bind_r35_systems(rpg_state, combat_engine, use_theme)
	_refresh_r38_all_portraits()


func _build_ui() -> void:
	super._build_ui()
	_init_r38_south_bay_static_vp()
	_init_r38_styleboxes()
	_build_r38_party_card_extensions()
	_build_r38_ally_feed()
	_build_r38_leash_retreat_and_mute()
	_build_r38_art_synergy_highlights()
	_build_r38_ally_skill_bubbles()
	_callout_bucket_scale = -1.0
	_configure_r36_callout_buckets(_scale_factor(_get_viewport_size_safe()))
	_refresh_r38_all_portraits()


func _refresh_r38_all_portraits() -> void:
	if _theme == null:
		return
	for card: Dictionary in _squad_cards:
		var prect: TextureRect = card.get("portrait", null) as TextureRect
		if prect != null:
			prect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			var hid: String = str(card.get("_hid", ""))
			if not hid.is_empty():
				prect.texture = _theme.resolve_portrait(hid)
	var def_ids: Array[String] = ["aren", "baron", "lina"]
	for pi: int in range(_cmb_party_cards.size()):
		var pcard: Dictionary = _cmb_party_cards[pi]
		var ptr: TextureRect = pcard.get("portrait", null) as TextureRect
		if ptr != null:
			ptr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			var hid: String = str(pcard.get("_hid", def_ids[pi] if pi < def_ids.size() else "aren"))
			ptr.texture = _theme.resolve_portrait(hid)
	if _cmb_chain_portrait != null:
		_cmb_chain_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func show_dialogue(
	speaker_name: String,
	portrait_id: String,
	expr_idx: int,
	text: String,
	page_hint: String = ""
) -> void:
	super.show_dialogue(speaker_name, portrait_id, expr_idx, text, page_hint)
	if _theme == null:
		_ensure_theme()
	if _dlg_portrait_rect != null and R38UITheme.is_r38_hero_portrait(portrait_id):
		var tex: Texture2D = null
		if _theme is R38UITheme:
			tex = (_theme as R38UITheme).resolve_portrait_variant(portrait_id, expr_idx)
		else:
			tex = _theme.resolve_portrait(portrait_id)
		if tex != null:
			_dlg_portrait_rect.texture = tex
			_dlg_portrait_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			_dlg_portrait_rect.visible = true
			if _dlg_emblem_wrap != null:
				_dlg_emblem_wrap.visible = false


# ---------------------------------------------------------------------------
# Pre-Cached R38 StyleBoxes (Zero Per-Frame Allocations)
# ---------------------------------------------------------------------------
func _init_r38_styleboxes() -> void:
	if _r38_styles_ready:
		return
	_r38_styles_ready = true

	_sb_r38_aggro_track = StyleBoxFlat.new()
	_sb_r38_aggro_track.bg_color = Color(0.035, 0.105, 0.180, 0.94)
	_sb_r38_aggro_track.border_color = Color(0.32, 0.60, 0.78, 0.78)
	_sb_r38_aggro_track.set_border_width_all(1)
	_sb_r38_aggro_track.set_corner_radius_all(3)

	_sb_r38_aggro_calm = StyleBoxFlat.new()
	_sb_r38_aggro_calm.bg_color = Color("#3EC8E8")
	_sb_r38_aggro_calm.set_corner_radius_all(2)

	_sb_r38_aggro_warn = StyleBoxFlat.new()
	_sb_r38_aggro_warn.bg_color = Color("#F5AD34")
	_sb_r38_aggro_warn.set_corner_radius_all(2)

	_sb_r38_aggro_hot = StyleBoxFlat.new()
	_sb_r38_aggro_hot.bg_color = Color("#FF6340")
	_sb_r38_aggro_hot.set_corner_radius_all(2)

	_sb_r38_decay_pill = _make_flat_box(Color(0.08, 0.26, 0.36, 0.94), Color("#6CE6FF"), 1, 4, 5.0, 1.0)
	_sb_r38_decay_pill.shadow_size = 0
	_sb_r38_taunt_pill = _make_flat_box(Color("#F0C24E"), Color("#FFF7CF"), 1, 4, 5.0, 1.0)
	_sb_r38_taunt_pill.shadow_size = 0

	var banner_specs: Dictionary = {
		"wind": [Color(0.06, 0.24, 0.28, 0.92), Color("#58ECC8")],
		"flame": [Color(0.28, 0.13, 0.08, 0.92), Color("#FF9148")],
		"holy": [Color(0.24, 0.22, 0.09, 0.92), Color("#FFE26E")],
		"earth": [Color(0.26, 0.19, 0.09, 0.92), Color("#F0B446")],
		"heal": [Color(0.07, 0.26, 0.20, 0.92), Color("#5CE8A6")],
		"taunt": [Color(0.30, 0.17, 0.07, 0.92), Color("#FFA43B")],
		"default": [Color(0.08, 0.22, 0.34, 0.92), Color("#6BD5F0")],
	}
	_sb_r38_banner_map.clear()
	for bk_v: Variant in banner_specs.keys():
		var bk: String = str(bk_v)
		var pair: Array = banner_specs[bk] as Array
		var bsb: StyleBoxFlat = _make_flat_box(pair[0] as Color, pair[1] as Color, 1, 5, 8.0, 2.0)
		bsb.border_width_left = 3
		bsb.shadow_size = 2
		_sb_r38_banner_map[bk] = bsb

	var pill_specs: Dictionary = {
		"topple": [Color(0.25, 0.20, 0.07, 0.92), Color("#F7CA52")],
		"break": [Color(0.07, 0.24, 0.32, 0.92), Color("#5EEBFF")],
		"shatter": [Color(0.18, 0.24, 0.34, 0.92), Color("#FFE278")],
		"taunt": [Color(0.29, 0.17, 0.07, 0.92), Color("#FFA63D")],
		"heal": [Color(0.07, 0.25, 0.18, 0.92), Color("#52E69E")],
		"buff": [Color(0.09, 0.24, 0.30, 0.92), Color("#7BE8D6")],
		"default": [Color(0.10, 0.24, 0.36, 0.92), Color("#6BD5F0")],
	}
	_sb_r38_pill_tones.clear()
	for pk_v: Variant in pill_specs.keys():
		var pk: String = str(pk_v)
		var pp: Array = pill_specs[pk] as Array
		var psb: StyleBoxFlat = _make_flat_box(pp[0] as Color, pp[1] as Color, 1, 4, 5.0, 1.0)
		psb.shadow_size = 0
		_sb_r38_pill_tones[pk] = psb

	_sb_r38_pill_cd = _make_flat_box(Color(0.06, 0.15, 0.23, 0.78), Color(0.32, 0.50, 0.64, 0.55), 1, 4, 5.0, 1.0)
	_sb_r38_pill_cd.shadow_size = 0

	_sb_r38_pill_buff = _make_flat_box(Color(0.07, 0.25, 0.22, 0.92), Color("#6CE6B8"), 1, 4, 5.0, 1.0)
	_sb_r38_pill_buff.shadow_size = 0

	_sb_r38_feed_card = _make_flat_box(
		Color(0.064, 0.168, 0.268, 0.80),
		Color(0.400, 0.769, 0.863, 0.80),
		1, 9, 10.0, 6.0
	)
	_sb_r38_leash_panel = _make_flat_box(
		Color(0.310, 0.192, 0.058, 0.90),
		Color("#FFBD4A"),
		2, 8, 12.0, 6.0
	)
	_sb_r38_mute_off = _make_flat_box(
		Color(0.240, 0.165, 0.145, 0.86),
		Color("#F2A858"),
		1, 9, 10.0, 6.0
	)

	_sb_r38_art_synergy = _make_flat_box(
		Color(0.180, 0.345, 0.480, 0.90),
		Color("#FFE066"),
		2, 9, 10.0, 6.0
	)
	_sb_r38_art_synergy.shadow_color = Color(1.0, 0.84, 0.30, 0.48)
	_sb_r38_art_synergy.shadow_size = 8

	_sb_r38_synergy_glow = StyleBoxFlat.new()
	_sb_r38_synergy_glow.draw_center = false
	_sb_r38_synergy_glow.border_color = Color("#FFF099")
	_sb_r38_synergy_glow.set_border_width_all(3)
	_sb_r38_synergy_glow.set_corner_radius_all(9)
	_sb_r38_synergy_glow.shadow_color = Color(1.0, 0.86, 0.32, 0.62)
	_sb_r38_synergy_glow.shadow_size = 8

	_sb_r38_synergy_pill = _make_flat_box(Color("#FFD55A"), Color("#FFF9DB"), 1, 5, 6.0, 1.0)
	_sb_r38_synergy_pill.shadow_color = Color(0.18, 0.11, 0.02, 0.38)
	_sb_r38_synergy_pill.shadow_size = 3

	var bubble_borders: Dictionary = {
		"wind": Color("#54ECC8"),
		"flame": Color("#FF9046"),
		"holy": Color("#FFE36E"),
		"earth": Color("#F0B848"),
		"heal": Color("#56E8A2"),
		"taunt": Color("#FFA43B"),
		"default": Color("#6AD6F2"),
	}
	_sb_r38_bubble_map.clear()
	for ek_v: Variant in bubble_borders.keys():
		var ek: String = str(ek_v)
		var b_sb: StyleBoxFlat = _make_flat_box(
			Color(0.052, 0.145, 0.242, 0.92),
			bubble_borders[ek] as Color,
			2, 10, 12.0, 5.0
		)
		b_sb.shadow_color = Color(0.02, 0.07, 0.14, 0.45)
		b_sb.shadow_size = 5
		_sb_r38_bubble_map[ek] = b_sb


# ---------------------------------------------------------------------------
# Upgrade 1: Party Card Extensions (Aggro Micro-Bar, Live Skill Banner, Pills)
# ---------------------------------------------------------------------------
func _build_r38_party_card_extensions() -> void:
	_r38_party_exts.clear()
	if _cmb_party_vbox == null or _cmb_party_cards.is_empty():
		return

	for pi: int in range(_cmb_party_cards.size()):
		var pcard: Dictionary = _cmb_party_cards[pi]
		var pbtn: Button = pcard.get("btn", null) as Button
		var phb: HBoxContainer = pcard.get("hbox", null) as HBoxContainer
		var nm_lbl: Label = pcard.get("name_lbl", null) as Label
		var hp_bar: ProgressBar = pcard.get("hp_bar", null) as ProgressBar
		if pbtn == null or phb == null or nm_lbl == null or hp_bar == null:
			continue

		var row1: HBoxContainer = nm_lbl.get_parent() as HBoxContainer
		var pvb: VBoxContainer = hp_bar.get_parent() as VBoxContainer

		# 1a. Aggro decay ("降仇") and Taunt Lock ("锁仇 Xs") micro-pills in row1
		var decay_pill: PanelContainer = PanelContainer.new()
		decay_pill.name = "AggroDecayPill_%d" % pi
		decay_pill.visible = false
		decay_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		decay_pill.add_theme_stylebox_override("panel", _sb_r38_decay_pill)
		var decay_lbl: Label = Label.new()
		decay_lbl.text = "降仇"
		decay_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		decay_pill.add_child(decay_lbl)

		var taunt_pill: PanelContainer = PanelContainer.new()
		taunt_pill.name = "TauntLockPill_%d" % pi
		taunt_pill.visible = false
		taunt_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		taunt_pill.add_theme_stylebox_override("panel", _sb_r38_taunt_pill)
		var taunt_lbl: Label = Label.new()
		taunt_lbl.text = "锁仇 4s"
		taunt_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		taunt_pill.add_child(taunt_lbl)

		if row1 != null:
			row1.add_child(decay_pill)
			row1.add_child(taunt_pill)
			var badge_pill: Control = pcard.get("badge_pill", null) as Control
			if badge_pill != null:
				row1.move_child(decay_pill, badge_pill.get_index())
				row1.move_child(taunt_pill, badge_pill.get_index())

		# 1b. Clear labeled 6.5px Aggro Gauge Row inside pvb right below row3
		var aggro_row: HBoxContainer = HBoxContainer.new()
		aggro_row.name = "AggroRow_%d" % pi
		aggro_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var aggro_lbl: Label = Label.new()
		aggro_lbl.name = "AggroLabel_%d" % pi
		aggro_lbl.text = "仇恨"
		aggro_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		aggro_row.add_child(aggro_lbl)

		var aggro_bar: ProgressBar = ProgressBar.new()
		aggro_bar.name = "AggroMicroBar_%d" % pi
		aggro_bar.show_percentage = false
		aggro_bar.min_value = 0.0
		aggro_bar.max_value = 1.0
		aggro_bar.value = 0.0
		aggro_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		aggro_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		aggro_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		aggro_bar.add_theme_stylebox_override("background", _sb_r38_aggro_track)
		aggro_bar.add_theme_stylebox_override("fill", _sb_r38_aggro_calm)
		aggro_row.add_child(aggro_bar)
		if pvb != null:
			pvb.add_child(aggro_row)

		# 1c. Attached sub-row container directly below pbtn inside _cmb_party_vbox
		var sub_wrap: VBoxContainer = VBoxContainer.new()
		sub_wrap.name = "CombatHeroSubRows_%d" % pi
		sub_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_cmb_party_vbox.add_child(sub_wrap)
		_cmb_party_vbox.move_child(sub_wrap, pbtn.get_index() + 1)

		# Live Ally Skill Banner Strip
		var skill_banner: PanelContainer = PanelContainer.new()
		skill_banner.name = "AllySkillBanner_%d" % pi
		skill_banner.visible = false
		skill_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		skill_banner.add_theme_stylebox_override("panel", _sb_r38_banner_map["default"] as StyleBoxFlat)
		sub_wrap.add_child(skill_banner)

		var skill_lbl: Label = Label.new()
		skill_lbl.text = ""
		skill_lbl.clip_text = true
		skill_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
		skill_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		skill_banner.add_child(skill_lbl)

		# Tactical Readiness Pills (up to 3) + Active Buff Micro-Tags (up to 2)
		var pills_hbox: HBoxContainer = HBoxContainer.new()
		pills_hbox.name = "AllyTacticalPills_%d" % pi
		pills_hbox.visible = false
		pills_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sub_wrap.add_child(pills_hbox)

		var r_pills: Array[Dictionary] = []
		for ri: int in range(R38_MAX_READINESS_PILLS):
			var rp: PanelContainer = PanelContainer.new()
			rp.name = "ReadinessPill_%d_%d" % [pi, ri]
			rp.visible = false
			rp.mouse_filter = Control.MOUSE_FILTER_IGNORE
			rp.add_theme_stylebox_override("panel", _sb_r38_pill_cd)
			var rl: Label = Label.new()
			rl.text = ""
			rl.autowrap_mode = TextServer.AUTOWRAP_OFF
			rl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			rp.add_child(rl)
			pills_hbox.add_child(rp)
			r_pills.append({"panel": rp, "lbl": rl, "_key": ""})

		var b_pills: Array[Dictionary] = []
		for bi: int in range(R38_MAX_BUFF_PILLS):
			var bp: PanelContainer = PanelContainer.new()
			bp.name = "BuffTag_%d_%d" % [pi, bi]
			bp.visible = false
			bp.mouse_filter = Control.MOUSE_FILTER_IGNORE
			bp.add_theme_stylebox_override("panel", _sb_r38_pill_buff)
			var bl: Label = Label.new()
			bl.text = ""
			bl.autowrap_mode = TextServer.AUTOWRAP_OFF
			bl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			bp.add_child(bl)
			pills_hbox.add_child(bp)
			b_pills.append({"panel": bp, "lbl": bl, "_txt": ""})

		_r38_party_exts.append({
			"slot": pi,
			"pbtn": pbtn,
			"pvb": pvb,
			"row1": row1,
			"decay_pill": decay_pill,
			"decay_lbl": decay_lbl,
			"taunt_pill": taunt_pill,
			"taunt_lbl": taunt_lbl,
			"aggro_row": aggro_row,
			"aggro_lbl": aggro_lbl,
			"aggro_bar": aggro_bar,
			"sub_wrap": sub_wrap,
			"skill_banner": skill_banner,
			"skill_lbl": skill_lbl,
			"pills_hbox": pills_hbox,
			"r_pills": r_pills,
			"b_pills": b_pills,
			"_aggro_tier": -1,
			"_decay_vis": -1,
			"_taunt_str": "__init__",
			"_banner_vis": -1,
			"_banner_txt": "",
			"_banner_tone": "",
			"_pills_vis": -1,
			"_sub_vis": -1,
		})


# ---------------------------------------------------------------------------
# Upgrade 2: Left-Bottom Compact Ally Tactical Feed (Max 3 Lines)
# ---------------------------------------------------------------------------
func _build_r38_ally_feed() -> void:
	if _r35_combat_root == null:
		return
	_cmb_ally_feed_panel = PanelContainer.new()
	_cmb_ally_feed_panel.name = "CombatAllyTacticalFeed"
	_cmb_ally_feed_panel.visible = false
	_cmb_ally_feed_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cmb_ally_feed_panel.add_theme_stylebox_override("panel", _sb_r38_feed_card)
	_r35_combat_root.add_child(_cmb_ally_feed_panel)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.name = "AllyFeedVBox"
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cmb_ally_feed_panel.add_child(vb)

	var hdr_hb: HBoxContainer = HBoxContainer.new()
	hdr_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(hdr_hb)

	_cmb_ally_feed_hdr_dot = ColorRect.new()
	_cmb_ally_feed_hdr_dot.color = Color("#FFE278")
	_cmb_ally_feed_hdr_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_cmb_ally_feed_hdr_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hdr_hb.add_child(_cmb_ally_feed_hdr_dot)

	_cmb_ally_feed_hdr_lbl = Label.new()
	_cmb_ally_feed_hdr_lbl.text = "队友战况"
	_cmb_ally_feed_hdr_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hdr_hb.add_child(_cmb_ally_feed_hdr_lbl)

	_cmb_ally_feed_lines.clear()
	for li: int in range(R38_MAX_FEED_LINES):
		var line_lbl: Label = Label.new()
		line_lbl.name = "AllyFeedLine_%d" % li
		line_lbl.text = ""
		line_lbl.visible = false
		line_lbl.clip_text = true
		line_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
		line_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(line_lbl)
		_cmb_ally_feed_lines.append(line_lbl)


# ---------------------------------------------------------------------------
# Upgrade 3: Leash / Disengage Warning, [Esc] 撤退 Button, [M] Audio Mute
# ---------------------------------------------------------------------------
func _build_r38_leash_retreat_and_mute() -> void:
	# 3a. Top-Center Leash / Disengage Warning Strip inside _cmb_enemy_wrap
	if _cmb_enemy_wrap != null:
		_cmb_leash_panel = PanelContainer.new()
		_cmb_leash_panel.name = "CombatLeashWarningStrip"
		_cmb_leash_panel.visible = false
		_cmb_leash_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_cmb_leash_panel.add_theme_stylebox_override("panel", _sb_r38_leash_panel)
		_cmb_enemy_wrap.add_child(_cmb_leash_panel)

		var lvb: VBoxContainer = VBoxContainer.new()
		lvb.name = "LeashVBox"
		lvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_cmb_leash_panel.add_child(lvb)

		var lhb: HBoxContainer = HBoxContainer.new()
		lhb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lvb.add_child(lhb)

		_cmb_leash_lbl = Label.new()
		_cmb_leash_lbl.text = "正在远离战场 · 继续移动将脱离战斗"
		_cmb_leash_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_cmb_leash_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lhb.add_child(_cmb_leash_lbl)

		_cmb_leash_timer_lbl = Label.new()
		_cmb_leash_timer_lbl.text = "0.0 / 3.0s"
		_cmb_leash_timer_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_cmb_leash_timer_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lhb.add_child(_cmb_leash_timer_lbl)

		_cmb_leash_bar = ProgressBar.new()
		_cmb_leash_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_style_bar(_cmb_leash_bar, Color(0.18, 0.11, 0.04, 0.92), Color("#FFB43B"), 3, Color("#FFE28A"))
		_cmb_leash_bar.max_value = 1.0
		_cmb_leash_bar.value = 0.0
		lvb.add_child(_cmb_leash_bar)

	# 3b. Top-Center Compact [Esc] 撤退 Button beside Enemy Plate
	if _r35_combat_root != null:
		_cmb_retreat_btn = Button.new()
		_cmb_retreat_btn.name = "CombatRetreatButton"
		_cmb_retreat_btn.text = "[Esc] 撤退"
		_style_btn_glass(_cmb_retreat_btn, false)
		_cmb_retreat_btn.pressed.connect(func() -> void: combat_retreat_clicked.emit())
		_r35_combat_root.add_child(_cmb_retreat_btn)

	# 3c. Top-Right Utility [M] 音效:开/关 Toggle Button (visible in Explore & Combat)
	if _root != null:
		_audio_mute_btn = Button.new()
		_audio_mute_btn.name = "R38AudioMuteButton"
		_audio_mute_btn.text = "[M] 音效:开"
		_audio_mute_btn.z_index = 4
		_style_btn_glass(_audio_mute_btn, false)
		_audio_mute_btn.pressed.connect(func() -> void: audio_mute_toggled.emit())
		_root.add_child(_audio_mute_btn)


func prewarm_r38_combat_glyphs() -> void:
	# Pre-rasterize all R38 combat CJK + digit glyphs at every HUD/callout font size on Frame-0
	# so first combat art, crit number, or ally banner never triggers a mid-combat FreeType stall.
	if _font_ui == null:
		return
	var vp: Vector2 = _get_viewport_size_safe()
	var s: float = _scale_factor(vp)
	var sample_str: String = "仇恨降锁就绪破衡倾覆暴风终结弱点背击侧击暴击队友战况释放撤退音效关防全回复护盾烈风斩星辉群愈震岳战吼连携接技超出警戒范围脱离战斗中主控艾伦巴隆莉娜米娅古钟神魔像赛菲尔南湾群岛珊瑚巨螯蟹潮汐星水母深礁海妖精深渊阿奎拉灯塔渔村沉船浅滩码头安全区海怪放弃追击赤礁裂螯剪脉冲碧涛三叉破浪海锚断海斩0123456789!%.·+▶[]/s"
	var sizes: Array[int] = [
		roundi(10.0 * s),
		roundi(10.5 * s),
		roundi(12.0 * s),
		roundi(12.5 * s),
		roundi(13.5 * s),
		roundi(16.5 * s),
		roundi(22.0 * s),
		roundi(26.0 * s),
		roundi(30.0 * s),
		roundi(38.0 * s),
	]
	for fs: int in sizes:
		if fs > 4:
			_font_ui.get_string_size(sample_str, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)


func set_audio_muted(muted: bool) -> void:
	_audio_muted = muted
	_sync_audio_mute_button()


func _sync_audio_mute_button() -> void:
	if _audio_mute_btn == null:
		return
	var mi: int = 1 if _audio_muted else 0
	if mi == _prev_audio_muted_ui:
		return
	_prev_audio_muted_ui = mi
	_audio_mute_btn.text = "[M] 音效:关" if _audio_muted else "[M] 音效:开"
	_audio_mute_btn.add_theme_stylebox_override("normal", _sb_r38_mute_off if _audio_muted else _sb_btn_glass_norm)
	_audio_mute_btn.add_theme_color_override("font_color", Color("#FFD5A6") if _audio_muted else R35UITheme.COL_INK_ON_DARK)


# ---------------------------------------------------------------------------
# Upgrade 4: Bottom-Right Leader Arts Synergy Highlight
# ---------------------------------------------------------------------------
func _build_r38_art_synergy_highlights() -> void:
	_r38_art_synergy_exts.clear()
	for ai: int in range(_cmb_art_cards.size()):
		var acard: Dictionary = _cmb_art_cards[ai]
		var arc_c: Control = acard.get("root", null) as Control
		if arc_c == null:
			continue

		var syn_glow: Panel = Panel.new()
		syn_glow.name = "ArtSynergyGlow_%d" % ai
		syn_glow.set_anchors_preset(Control.PRESET_FULL_RECT)
		syn_glow.visible = false
		syn_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		syn_glow.add_theme_stylebox_override("panel", _sb_r38_synergy_glow)
		arc_c.add_child(syn_glow)

		var syn_pill: PanelContainer = PanelContainer.new()
		syn_pill.name = "ArtSynergyTag_%d" % ai
		syn_pill.visible = false
		syn_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		syn_pill.add_theme_stylebox_override("panel", _sb_r38_synergy_pill)
		arc_c.add_child(syn_pill)

		var syn_lbl: Label = Label.new()
		syn_lbl.text = "连携!"
		syn_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
		syn_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		syn_pill.add_child(syn_lbl)

		_r38_art_synergy_exts.append({
			"idx": ai,
			"glow": syn_glow,
			"pill": syn_pill,
			"lbl": syn_lbl,
			"active": false,
			"_key": "__init__",
		})

	if _cmb_talent_btn != null:
		_cmb_talent_syn_pill = PanelContainer.new()
		_cmb_talent_syn_pill.name = "TalentSynergyTag"
		_cmb_talent_syn_pill.visible = false
		_cmb_talent_syn_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_cmb_talent_syn_pill.add_theme_stylebox_override("panel", _sb_r38_synergy_pill)
		_cmb_talent_btn.add_child(_cmb_talent_syn_pill)

		_cmb_talent_syn_lbl = Label.new()
		_cmb_talent_syn_lbl.text = "连携!"
		_cmb_talent_syn_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
		_cmb_talent_syn_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_cmb_talent_syn_pill.add_child(_cmb_talent_syn_lbl)


# ---------------------------------------------------------------------------
# Upgrade 5: Framed Ally Skill Bubbles + 5-Tier Punchy Callout Buckets
# ---------------------------------------------------------------------------
func _build_r38_ally_skill_bubbles() -> void:
	if _r38_bubbles_built or _r35_callout_layer == null or _callout_pool.is_empty():
		return
	_r38_bubbles_built = true
	for i: int in range(R38_ALLY_BUBBLE_START_IDX, _callout_pool.size()):
		var slot: Dictionary = _callout_pool[i] as Dictionary
		var bp: PanelContainer = PanelContainer.new()
		bp.name = "AllySkillBubble_%d" % i
		bp.visible = false
		bp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bp.add_theme_stylebox_override("panel", _sb_r38_bubble_map["default"] as StyleBoxFlat)
		_r35_callout_layer.add_child(bp)

		var bl: Label = Label.new()
		bl.text = ""
		bl.autowrap_mode = TextServer.AUTOWRAP_OFF
		bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		bl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		bl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bp.add_child(bl)

		slot["bubble_panel"] = bp
		slot["bubble_lbl"] = bl
		slot["_bubble_elem"] = "default"


func _configure_r36_callout_buckets(s: float) -> void:
	if _callout_pool.is_empty() or is_equal_approx(_callout_bucket_scale, s):
		return
	if not _r38_styles_ready:
		_init_r38_styleboxes()
	_callout_bucket_scale = s

	var fixed_sz: Vector2 = Vector2(roundf(420.0 * s), roundf(62.0 * s))
	var crit_font: Font = _font_callout_crit if _font_callout_crit != null else _font_ui
	var norm_font: Font = _font_callout_norm if _font_callout_norm != null else _font_ui

	for i: int in range(_callout_pool.size()):
		var slot: Dictionary = _callout_pool[i] as Dictionary
		var lbl: Label = slot.get("lbl", null) as Label
		if lbl == null:
			continue

		if i >= R38_ALLY_BUBBLE_START_IDX:
			lbl.visible = false
			lbl.modulate.a = 0.0
			slot["_bucket"] = "ally_skill"
			var bp: PanelContainer = slot.get("bubble_panel", null) as PanelContainer
			var bl: Label = slot.get("bubble_lbl", null) as Label
			if bl != null:
				_apply_lbl(bl, _font_ui, roundi(16.5 * s), Color("#FFFFFF"), true)
				bl.add_theme_color_override("font_outline_color", Color("#061320"))
				bl.add_theme_constant_override("outline_size", 2)
			if bp != null and not bool(slot.get("active", false)):
				bp.visible = false
				bp.modulate.a = 0.0
			slot["_style_col"] = Color("#FFFFFF")
			slot["_style_ocol"] = Color("#061320")
			slot["_est_sz"] = Vector2(180.0 * s, 34.0 * s)
			continue

		var b_name: String = "skill"
		var b_font: Font = _font_ui
		var b_size: int = roundi(22.0 * s)
		var b_osz: int = 5
		var b_col: Color = Color("#9AE9F5")
		var b_ocol: Color = Color(0.05, 0.14, 0.24, 0.94)
		if i < 5:
			b_name = "crit"
			b_font = crit_font
			b_size = roundi(38.0 * s)
			b_osz = 8
			b_col = Color("#FFE878")
			b_ocol = Color("#5A0F0A")
		elif i < 10:
			b_name = "bonus"
			b_font = crit_font
			b_size = roundi(30.0 * s)
			b_osz = 6
			b_col = Color("#7EF5FF")
			b_ocol = Color("#0B263B")
		elif i < 16:
			b_name = "norm"
			b_font = norm_font
			b_size = roundi(26.0 * s)
			b_osz = 5
			b_col = Color("#FFFDF4")
			b_ocol = Color("#0B1E30")

		lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.size = fixed_sz
		lbl.pivot_offset = fixed_sz * 0.5
		_apply_lbl(lbl, b_font, b_size, b_col, true)
		lbl.add_theme_color_override("font_outline_color", b_ocol)
		lbl.add_theme_constant_override("outline_size", b_osz)
		lbl.visible = true
		if not bool(slot.get("active", false)):
			lbl.modulate.a = 0.0
		slot["_bucket"] = b_name
		slot["_style_col"] = b_col
		slot["_style_ocol"] = b_ocol
		slot["_est_sz"] = Vector2(124.0 * s, float(b_size) * 1.40)


# ---------------------------------------------------------------------------
# Responsive Layout (1920x1080 & 2560x1440 — Zero Overlaps, Zero Offscreen)
# ---------------------------------------------------------------------------
func _apply_layout() -> void:
	super._apply_layout()
	var vp: Vector2 = _get_viewport_size_safe()
	var s: float = _scale_factor(vp)
	var margin: float = roundf(24.0 * s)
	var map_d: float = roundf(vp.y * 0.215)
	_layout_r38_audio_mute(vp, s, margin, map_d)


func _layout_r38_audio_mute(vp: Vector2, s: float, margin: float, map_d: float) -> void:
	if _audio_mute_btn == null:
		return
	var mw: float = roundf(122.0 * s)
	var mh: float = roundf(36.0 * s)
	_audio_mute_btn.add_theme_font_size_override("font_size", roundi(14.0 * s))
	_audio_mute_btn.custom_minimum_size = Vector2(mw, mh)
	_audio_mute_btn.size = Vector2(mw, mh)
	if _in_combat_hud:
		_audio_mute_btn.position = Vector2(vp.x - mw - margin, roundf(18.0 * s))
	else:
		var sbtn_w: float = roundf(112.0 * s)
		var sbtn_x: float = vp.x - sbtn_w - margin
		var sbtn_y: float = roundf(18.0 * s) + map_d + roundf(8.0 * s)
		_audio_mute_btn.position = Vector2(sbtn_x - mw - roundf(8.0 * s), sbtn_y)


func _layout_r35_combat(vp: Vector2, s: float, margin: float) -> void:
	super._layout_r35_combat(vp, s, margin)

	# 1. Top-Center Leash Strip & [Esc] 撤退 Button
	var ew: float = roundf(660.0 * s)
	if _cmb_leash_panel != null:
		var lvb: VBoxContainer = _cmb_leash_panel.get_node_or_null("LeashVBox") as VBoxContainer
		if lvb != null:
			lvb.add_theme_constant_override("separation", roundi(4.0 * s))
		_apply_lbl(_cmb_leash_lbl, _font_ui, roundi(13.5 * s), Color("#FFE89E"), true)
		_apply_lbl(_cmb_leash_timer_lbl, _font_ui, roundi(12.5 * s), Color("#FFF3C4"))
		if _cmb_leash_bar != null:
			_cmb_leash_bar.custom_minimum_size = Vector2(0.0, roundf(6.0 * s))
		if _cmb_enemy_wrap != null:
			_cmb_enemy_wrap.reset_size()
			var emin: Vector2 = _cmb_enemy_wrap.get_combined_minimum_size()
			_cmb_enemy_wrap.size = Vector2(ew, emin.y)
			_cmb_enemy_wrap.position = Vector2((vp.x - ew) * 0.5, roundf(18.0 * s))

	if _cmb_retreat_btn != null:
		var rw: float = roundf(106.0 * s)
		var rh: float = roundf(36.0 * s)
		_cmb_retreat_btn.add_theme_font_size_override("font_size", roundi(13.5 * s))
		_cmb_retreat_btn.custom_minimum_size = Vector2(rw, rh)
		_cmb_retreat_btn.size = Vector2(rw, rh)
		var ex: float = _cmb_enemy_wrap.position.x if _cmb_enemy_wrap != null else (vp.x - ew) * 0.5
		_cmb_retreat_btn.position = Vector2(ex + ew + roundf(10.0 * s), roundf(18.0 * s))

	# 2. Left Column Concert Gauge + Enhanced Party Cards (Aggro Bar + Skill Banner + Pills)
	if _cmb_left_vbox != null:
		var lw: float = roundf(292.0 * s)
		_cmb_left_vbox.add_theme_constant_override("separation", roundi(7.0 * s))
		if _cmb_concert_btn != null:
			_cmb_concert_btn.custom_minimum_size = Vector2(lw, roundf(82.0 * s))
		if _cmb_party_vbox != null:
			_cmb_party_vbox.add_theme_constant_override("separation", roundi(4.0 * s))

		var card_h: float = roundf(92.0 * s)
		for pi: int in range(_cmb_party_cards.size()):
			var pcard: Dictionary = _cmb_party_cards[pi]
			var pbtn: Button = pcard.get("btn", null) as Button
			if pbtn != null:
				pbtn.custom_minimum_size = Vector2(lw, card_h)
			var phb: HBoxContainer = pcard.get("hbox", null) as HBoxContainer
			if phb != null:
				phb.offset_left = 8.0 * s
				phb.offset_right = -8.0 * s
				phb.offset_top = 5.0 * s
				phb.offset_bottom = -5.0 * s
			(pcard["hp_bar"] as ProgressBar).custom_minimum_size = Vector2(0.0, roundf(8.0 * s))

			if pi < _r38_party_exts.size():
				var ext: Dictionary = _r38_party_exts[pi]
				var pvb: VBoxContainer = ext.get("pvb", null) as VBoxContainer
				if pvb != null:
					pvb.add_theme_constant_override("separation", roundi(2.0 * s))
				var row1: HBoxContainer = ext.get("row1", null) as HBoxContainer
				if row1 != null:
					row1.add_theme_constant_override("separation", roundi(4.0 * s))
				_apply_lbl(ext["decay_lbl"] as Label, _font_ui, roundi(10.5 * s), Color("#B8F2FF"))
				_apply_lbl(ext["taunt_lbl"] as Label, _font_ui, roundi(10.5 * s), Color("#142E46"))
				var arow: HBoxContainer = ext.get("aggro_row", null) as HBoxContainer
				if arow != null:
					arow.add_theme_constant_override("separation", roundi(5.0 * s))
				var albl: Label = ext.get("aggro_lbl", null) as Label
				if albl != null:
					_apply_lbl(albl, _font_ui, roundi(10.0 * s), Color("#B8E8FA"))
				var abar: ProgressBar = ext["aggro_bar"] as ProgressBar
				abar.custom_minimum_size = Vector2(0.0, maxf(6.0, roundf(6.5 * s)))

				var sw: VBoxContainer = ext["sub_wrap"] as VBoxContainer
				sw.add_theme_constant_override("separation", roundi(3.0 * s))
				sw.custom_minimum_size = Vector2(lw, 0.0)

				var sb_panel: PanelContainer = ext["skill_banner"] as PanelContainer
				sb_panel.custom_minimum_size = Vector2(lw, roundf(23.0 * s))
				_apply_lbl(ext["skill_lbl"] as Label, _font_ui, roundi(12.0 * s), Color("#FFFFFF"), true)

				var ph: HBoxContainer = ext["pills_hbox"] as HBoxContainer
				ph.add_theme_constant_override("separation", roundi(4.0 * s))
				for rp_v: Variant in (ext["r_pills"] as Array):
					var rp: Dictionary = rp_v as Dictionary
					_apply_lbl(rp["lbl"] as Label, _font_ui, roundi(10.5 * s), Color("#E8F6FF"))
					rp["_key"] = ""
				for bp_v: Variant in (ext["b_pills"] as Array):
					var bp: Dictionary = bp_v as Dictionary
					_apply_lbl(bp["lbl"] as Label, _font_ui, roundi(10.5 * s), Color("#DCFFF0"))

		_cmb_left_vbox.reset_size()
		var lmin: Vector2 = _cmb_left_vbox.get_combined_minimum_size()
		_cmb_left_vbox.size = Vector2(maxf(lw, lmin.x), lmin.y)
		_cmb_left_vbox.position = Vector2(margin, roundf(90.0 * s))

	# 3. Left-Bottom Compact Ally Tactical Feed (above safe bottom edge)
	_layout_r38_ally_feed(vp, s, margin)

	# 4. Bottom-Right Art Synergy Mini-Tags
	var art_w: float = roundf(92.0 * s)
	for ai: int in range(_r38_art_synergy_exts.size()):
		var sext: Dictionary = _r38_art_synergy_exts[ai]
		var sl: Label = sext["lbl"] as Label
		_apply_lbl(sl, _font_ui, roundi(10.5 * s), R35UITheme.COL_INK_PRIMARY)
		_reposition_art_synergy_pill(ai, art_w, s)

	if _cmb_talent_syn_pill != null and _cmb_talent_syn_lbl != null and _cmb_talent_btn != null:
		_apply_lbl(_cmb_talent_syn_lbl, _font_ui, roundi(10.5 * s), R35UITheme.COL_INK_PRIMARY)
		_cmb_talent_syn_pill.reset_size()
		var tsmin: Vector2 = _cmb_talent_syn_pill.get_combined_minimum_size()
		_cmb_talent_syn_pill.position = Vector2((_cmb_talent_btn.size.x - tsmin.x) * 0.5, -tsmin.y - roundf(3.0 * s))

	var map_d: float = roundf(vp.y * 0.215)
	_layout_r38_audio_mute(vp, s, margin, map_d)


func _layout_r38_ally_feed(vp: Vector2, s: float, margin: float) -> void:
	if _cmb_ally_feed_panel == null:
		return
	var fw: float = roundf(356.0 * s)
	var vb: VBoxContainer = _cmb_ally_feed_panel.get_node_or_null("AllyFeedVBox") as VBoxContainer
	if vb != null:
		vb.add_theme_constant_override("separation", roundi(3.0 * s))
	if _cmb_ally_feed_hdr_dot != null:
		_cmb_ally_feed_hdr_dot.custom_minimum_size = Vector2(roundf(4.0 * s), roundf(12.0 * s))
	if _cmb_ally_feed_hdr_lbl != null:
		_apply_lbl(_cmb_ally_feed_hdr_lbl, _font_ui, roundi(11.5 * s), Color("#9AE9F5"))
	for line_lbl: Label in _cmb_ally_feed_lines:
		_apply_lbl(line_lbl, _font_ui, roundi(12.5 * s), R35UITheme.COL_INK_ON_DARK)
		line_lbl.custom_minimum_size = Vector2(fw - roundf(22.0 * s), 0.0)
	_cmb_ally_feed_panel.custom_minimum_size = Vector2(fw, 0.0)
	_cmb_ally_feed_panel.reset_size()
	var fmin: Vector2 = _cmb_ally_feed_panel.get_combined_minimum_size()
	_cmb_ally_feed_panel.size = Vector2(fw, fmin.y)
	_cmb_ally_feed_panel.position = Vector2(margin, vp.y - fmin.y - margin)


func _reposition_art_synergy_pill(ai: int, art_w: float, s: float) -> void:
	if ai < 0 or ai >= _r38_art_synergy_exts.size() or ai >= _cmb_art_cards.size():
		return
	var sext: Dictionary = _r38_art_synergy_exts[ai]
	var sp: PanelContainer = sext["pill"] as PanelContainer
	var acard: Dictionary = _cmb_art_cards[ai]
	var wcp: PanelContainer = acard.get("wc_pill", null) as PanelContainer
	sp.reset_size()
	var smin: Vector2 = sp.get_combined_minimum_size()
	var py: float = roundf(-smin.y * 0.72 - 5.0 * s)
	if wcp != null and wcp.visible:
		py = wcp.position.y - smin.y - roundf(2.0 * s)
	sp.position = Vector2((art_w - smin.x) * 0.5, py)


# ---------------------------------------------------------------------------
# Visibility Synchronization (Respects Chain Attack Cinema & Showcase Mode)
# ---------------------------------------------------------------------------
func _sync_component_visibility() -> void:
	super._sync_component_visibility()
	var combat_live: bool = _hud_visible and _in_combat_hud and (not _cinema_mode_active)
	if _cmb_retreat_btn != null:
		_cmb_retreat_btn.modulate.a = 1.0 if combat_live else 0.0
		_cmb_retreat_btn.visible = combat_live
	if _cmb_ally_feed_panel != null:
		var feed_ok: bool = combat_live and (_r38_feed_line_count > 0)
		_cmb_ally_feed_panel.modulate.a = 1.0 if feed_ok else 0.0
		_cmb_ally_feed_panel.visible = feed_ok
	if _cmb_leash_panel != null:
		var leash_ok: bool = combat_live and (_prev_leash_vis == 1)
		_cmb_leash_panel.modulate.a = 1.0 if leash_ok else 0.0
		_cmb_leash_panel.visible = leash_ok
	if _audio_mute_btn != null:
		var mute_ok: bool = _hud_visible and (not _cinema_mode_active) and (not _showcase_preview)
		_audio_mute_btn.modulate.a = 1.0 if mute_ok else 0.0
		_audio_mute_btn.visible = mute_ok


func set_cinema_mode(active: bool) -> void:
	if active:
		clear_combat_callouts()
	super.set_cinema_mode(active)


# ---------------------------------------------------------------------------
# Dirty-Checked, Allocation-Free Combat HUD Snapshot Updater
# ---------------------------------------------------------------------------
func update_combat_hud(snapshot: Dictionary, cam_3d: Camera3D = null) -> void:
	if snapshot.has("audio_muted"):
		_audio_muted = bool(snapshot.get("audio_muted", false))
	_sync_audio_mute_button()

	var was_in_combat: bool = _in_combat_hud
	super.update_combat_hud(snapshot, cam_3d)
	if _in_combat_hud != was_in_combat:
		if _in_combat_hud:
			clear_combat_callouts()
		var vp0: Vector2 = _get_viewport_size_safe()
		var s0: float = _scale_factor(vp0)
		_layout_r38_audio_mute(vp0, s0, roundf(24.0 * s0), roundf(vp0.y * 0.215))

	if not _in_combat_hud:
		_clear_r38_combat_dynamic_state()
		return

	_update_r38_party_extensions(snapshot)
	_update_r38_ally_feed(snapshot)
	_update_r38_leash_warning(snapshot)
	_update_r38_art_synergy(snapshot)


func _clear_r38_combat_dynamic_state() -> void:
	if _prev_leash_vis != 0:
		_prev_leash_vis = 0
		if _cmb_leash_panel != null:
			_cmb_leash_panel.visible = false
	if _r38_feed_line_count != 0:
		_r38_feed_line_count = 0
		_prev_feed_key = "__init__"
		if _cmb_ally_feed_panel != null:
			_cmb_ally_feed_panel.visible = false


func _update_r38_party_extensions(snapshot: Dictionary) -> void:
	var party_arr: Array = snapshot.get("party", []) as Array
	var max_aggro: float = 0.01
	for pv: Variant in party_arr:
		if pv is Dictionary:
			max_aggro = maxf(max_aggro, float((pv as Dictionary).get("aggro", 0.0)))

	var left_layout_dirty: bool = false
	for pi: int in range(_r38_party_exts.size()):
		var ext: Dictionary = _r38_party_exts[pi]
		var sub_wrap: VBoxContainer = ext["sub_wrap"] as VBoxContainer
		var pvis_i: int = 1 if (pi < party_arr.size() and (party_arr[pi] is Dictionary)) else 0
		if int(ext.get("_sub_vis", -1)) != pvis_i:
			ext["_sub_vis"] = pvis_i
			sub_wrap.visible = (pvis_i == 1)
			left_layout_dirty = true
		if pvis_i == 0:
			continue

		var pinfo: Dictionary = party_arr[pi] as Dictionary
		var alive: bool = bool(pinfo.get("alive", true))
		var has_aggro: bool = bool(pinfo.get("has_aggro", false))

		# 1a. Aggro Gauge Micro-Bar (0..1)
		var aggro_ratio: float = 0.0
		if alive:
			if pinfo.has("aggro_ratio"):
				aggro_ratio = clampf(float(pinfo.get("aggro_ratio", 0.0)), 0.0, 1.0)
			else:
				var raw_ag: float = float(pinfo.get("aggro", 0.0))
				aggro_ratio = 1.0 if has_aggro else clampf(raw_ag / max_aggro, 0.0, 1.0)
		var abar: ProgressBar = ext["aggro_bar"] as ProgressBar
		if absf(aggro_ratio - abar.value) >= 0.015 or (aggro_ratio == 0.0 and abar.value != 0.0) or (aggro_ratio >= 0.995 and abar.value < 0.995):
			abar.value = aggro_ratio

		var tier: int = 2 if (has_aggro or aggro_ratio >= 0.90) else (1 if aggro_ratio >= 0.65 else 0)
		if int(ext.get("_aggro_tier", -1)) != tier:
			ext["_aggro_tier"] = tier
			abar.add_theme_stylebox_override(
				"fill",
				_sb_r38_aggro_hot if tier == 2 else (_sb_r38_aggro_warn if tier == 1 else _sb_r38_aggro_calm)
			)

		# 1b. "降仇" pill & "锁仇 Xs" gold pill
		var decay_vis: int = 1 if (alive and bool(pinfo.get("aggro_decaying", false))) else 0
		if int(ext.get("_decay_vis", -1)) != decay_vis:
			ext["_decay_vis"] = decay_vis
			(ext["decay_pill"] as PanelContainer).visible = (decay_vis == 1)

		var taunt_sec: float = float(pinfo.get("taunt_lock_timer", 0.0))
		var taunt_str: String = ("锁仇 %ds" % ceili(taunt_sec)) if (alive and taunt_sec > 0.05) else ""
		if str(ext.get("_taunt_str", "__init__")) != taunt_str:
			ext["_taunt_str"] = taunt_str
			var tpill: PanelContainer = ext["taunt_pill"] as PanelContainer
			tpill.visible = not taunt_str.is_empty()
			if not taunt_str.is_empty():
				(ext["taunt_lbl"] as Label).text = taunt_str

		# 1c. Live Ally Skill Banner Strip
		var last_art_v: Variant = pinfo.get("last_art", null)
		var la: Dictionary = (last_art_v as Dictionary) if (last_art_v is Dictionary) else {}
		var la_active: bool = alive and bool(la.get("active", false))
		var has_la_timer: bool = la.has("remaining_sec") or la.has("remaining") or la.has("timer")
		var la_rem: float = float(la.get("remaining_sec", la.get("remaining", la.get("timer", 0.0))))
		if la_active and has_la_timer and la_rem <= 0.01:
			la_active = false

		var b_vis: int = 1 if la_active else 0
		var sbanner: PanelContainer = ext["skill_banner"] as PanelContainer
		if int(ext.get("_banner_vis", -1)) != b_vis:
			ext["_banner_vis"] = b_vis
			sbanner.visible = la_active
			left_layout_dirty = true
			if not la_active:
				sbanner.modulate.a = 1.0

		if la_active:
			var art_nm: String = str(la.get("name_zh", la.get("art_name_zh", la.get("title", "战技")))).strip_edges()
			var eff_nm: String = str(la.get("effect_zh", la.get("summary_zh", la.get("detail_zh", la.get("tag_zh", ""))))).strip_edges()
			var b_txt: String = ("▶ %s · %s" % [art_nm, eff_nm]) if not eff_nm.is_empty() else ("▶ %s" % art_nm)
			if str(ext.get("_banner_txt", "")) != b_txt:
				ext["_banner_txt"] = b_txt
				(ext["skill_lbl"] as Label).text = b_txt
			var b_tone: String = _resolve_skill_tone(
				str(la.get("element", "")),
				str(la.get("kind", "")),
				b_txt
			)
			if str(ext.get("_banner_tone", "")) != b_tone:
				ext["_banner_tone"] = b_tone
				sbanner.add_theme_stylebox_override("panel", _sb_r38_banner_map.get(b_tone, _sb_r38_banner_map["default"]) as StyleBoxFlat)
			if has_la_timer:
				var alpha: float = clampf(la_rem / R38_BANNER_FADE_SEC, 0.0, 1.0) if la_rem < R38_BANNER_FADE_SEC else 1.0
				if absf(sbanner.modulate.a - alpha) >= 0.02:
					sbanner.modulate.a = alpha
			elif sbanner.modulate.a < 0.99:
				sbanner.modulate.a = 1.0

		# 1d. Tactical Readiness Pills (up to 3) + Active Buff Micro-Tags (up to 2)
		var any_pills: bool = _update_r38_hero_pills(ext, pinfo, alive)
		var pv_i: int = 1 if any_pills else 0
		if int(ext.get("_pills_vis", -1)) != pv_i:
			ext["_pills_vis"] = pv_i
			(ext["pills_hbox"] as HBoxContainer).visible = any_pills
			left_layout_dirty = true

	if left_layout_dirty and _cmb_left_vbox != null:
		_cmb_left_vbox.reset_size()


func _update_r38_hero_pills(ext: Dictionary, pinfo: Dictionary, alive: bool) -> bool:
	var r_pills: Array = ext["r_pills"] as Array
	var b_pills: Array = ext["b_pills"] as Array
	var any_visible: bool = false

	if not alive:
		for rp_v: Variant in r_pills:
			var rp: Dictionary = rp_v as Dictionary
			if str(rp.get("_key", "")) != "":
				rp["_key"] = ""
				(rp["panel"] as PanelContainer).visible = false
		for bp_v: Variant in b_pills:
			var bp: Dictionary = bp_v as Dictionary
			if str(bp.get("_txt", "")) != "":
				bp["_txt"] = ""
				(bp["panel"] as PanelContainer).visible = false
		return false

	# Resolve readiness pills source (explicit R38 `tactical_readiness` array or derived fallback)
	var raw_arts: Array = []
	for key_cand: String in ["tactical_readiness", "tactical_arts", "readiness_pills", "ready_pills", "arts_status", "arts"]:
		var av: Variant = pinfo.get(key_cand, null)
		if av is Array and not (av as Array).is_empty():
			raw_arts = av as Array
			break

	var used_r: int = 0
	if not raw_arts.is_empty():
		for item_v: Variant in raw_arts:
			if used_r >= R38_MAX_READINESS_PILLS:
				break
			var txt: String = ""
			var tone: String = "default"
			var is_ready: bool = true
			if item_v is String:
				txt = (item_v as String).strip_edges()
				is_ready = txt.contains("就绪")
				tone = _resolve_pill_tone("", "", txt)
			elif item_v is Dictionary:
				var it: Dictionary = item_v as Dictionary
				var lbl_base: String = str(it.get("short_zh", it.get("tag_zh", it.get("label_zh", it.get("name_zh", ""))))).strip_edges()
				if lbl_base.is_empty():
					continue
				var cd_r: float = float(it.get("cd_sec", it.get("cd_remaining", it.get("cd", 0.0))))
				is_ready = bool(it.get("ready", cd_r <= 0.05)) and cd_r <= 0.05
				if lbl_base.contains("·") or lbl_base.ends_with("s"):
					txt = lbl_base
				elif is_ready:
					txt = "%s·就绪" % lbl_base
				else:
					txt = "%s %ds" % [lbl_base, ceili(cd_r)]
				var role_k: String = str(it.get("role_key", ""))
				tone = _resolve_pill_tone(
					str(it.get("combo_apply", role_k if not role_k.is_empty() else str(it.get("tone", "")))),
					str(it.get("kind", role_k if not role_k.is_empty() else str(it.get("category", "")))),
					lbl_base
				)
			if txt.is_empty():
				continue
			_apply_readiness_pill_slot(r_pills[used_r] as Dictionary, txt, is_ready, tone)
			used_r += 1
			any_visible = true
	elif _rpg_state != null:
		var hid: String = str(pinfo.get("hero_id", ""))
		var cds_v: Variant = pinfo.get("art_cds", [])
		var cds: Array = (cds_v as Array) if (cds_v is Array) else []
		var astate: Dictionary = _rpg_state.get_hero_arts_state(hid)
		var slots_arr: Array = astate.get("active_slots", []) as Array
		for si: int in range(slots_arr.size()):
			if used_r >= R38_MAX_READINESS_PILLS:
				break
			var aid: String = str(slots_arr[si])
			if aid.is_empty():
				continue
			var adef: Dictionary = _rpg_state.get_art_def(aid)
			var combo_a: String = str(adef.get("combo_apply", ""))
			var kind_a: String = str(adef.get("kind", "attack"))
			var tag_short: String = ""
			if combo_a == "break":
				tag_short = "破衡"
			elif combo_a == "topple":
				tag_short = "倾覆"
			elif combo_a == "gale_shatter":
				tag_short = "终结"
			elif kind_a == "taunt":
				tag_short = "嘲讽"
			elif kind_a == "heal":
				tag_short = "治疗"
			elif kind_a == "buff":
				tag_short = "增益"
			else:
				continue
			var cd_val: float = float(cds[si]) if si < cds.size() else 0.0
			var ready_now: bool = cd_val <= 0.05
			var p_txt: String = ("%s·就绪" % tag_short) if ready_now else ("%s %ds" % [tag_short, ceili(cd_val)])
			var tone_d: String = _resolve_pill_tone(combo_a, kind_a, tag_short)
			_apply_readiness_pill_slot(r_pills[used_r] as Dictionary, p_txt, ready_now, tone_d)
			used_r += 1
			any_visible = true

	for rem_i: int in range(used_r, r_pills.size()):
		var rp_off: Dictionary = r_pills[rem_i] as Dictionary
		if str(rp_off.get("_key", "")) != "":
			rp_off["_key"] = ""
			(rp_off["panel"] as PanelContainer).visible = false

	# Active Buff Micro-Tags (up to 2)
	var raw_buffs: Array = []
	for bk: String in ["active_buffs", "buffs"]:
		var bv: Variant = pinfo.get(bk, null)
		if bv is Array and not (bv as Array).is_empty():
			raw_buffs = bv as Array
			break

	var used_b: int = 0
	for b_v: Variant in raw_buffs:
		if used_b >= R38_MAX_BUFF_PILLS:
			break
		var b_txt: String = _format_buff_tag(b_v)
		if b_txt.is_empty():
			continue
		var bp: Dictionary = b_pills[used_b] as Dictionary
		if str(bp.get("_txt", "")) != b_txt:
			bp["_txt"] = b_txt
			(bp["lbl"] as Label).text = b_txt
			(bp["panel"] as PanelContainer).visible = true
		used_b += 1
		any_visible = true

	for rem_b: int in range(used_b, b_pills.size()):
		var bp_off: Dictionary = b_pills[rem_b] as Dictionary
		if str(bp_off.get("_txt", "")) != "":
			bp_off["_txt"] = ""
			(bp_off["panel"] as PanelContainer).visible = false

	return any_visible


func _apply_readiness_pill_slot(slot_d: Dictionary, txt: String, is_ready: bool, tone: String) -> void:
	var key: String = "%s|%d|%s" % [txt, 1 if is_ready else 0, tone]
	if str(slot_d.get("_key", "")) == key:
		return
	slot_d["_key"] = key
	var panel: PanelContainer = slot_d["panel"] as PanelContainer
	var lbl: Label = slot_d["lbl"] as Label
	panel.visible = true
	lbl.text = txt
	if is_ready:
		panel.add_theme_stylebox_override("panel", _sb_r38_pill_tones.get(tone, _sb_r38_pill_tones["default"]) as StyleBoxFlat)
		var txt_col: Color = Color("#FFF4BE")
		match tone:
			"break":
				txt_col = Color("#D8FBFF")
			"taunt":
				txt_col = Color("#FFE6B8")
			"heal":
				txt_col = Color("#D8FFE9")
			"buff":
				txt_col = Color("#DCFFF4")
			_:
				txt_col = Color("#FFF4BE")
		lbl.add_theme_color_override("font_color", txt_col)
	else:
		panel.add_theme_stylebox_override("panel", _sb_r38_pill_cd)
		lbl.add_theme_color_override("font_color", Color("#93B3C8"))


func _format_buff_tag(entry: Variant) -> String:
	if entry is String:
		return (entry as String).strip_edges()
	if entry is Dictionary:
		var d: Dictionary = entry as Dictionary
		var direct: String = str(d.get("label_zh", d.get("tag_zh", d.get("short_zh", d.get("name_zh", ""))))).strip_edges()
		if not direct.is_empty():
			return direct
		var stat: String = str(d.get("stat", d.get("type", ""))).to_lower()
		var pct: int = int(round(float(d.get("pct", d.get("value_pct", float(d.get("value", 0.0)) * 100.0)))))
		match stat:
			"atk", "attack":
				return "攻+%d%%" % pct if pct > 0 else "攻强化"
			"def", "defense":
				return "防+%d%%" % pct if pct > 0 else "防强化"
			"spd", "speed", "haste":
				return "速+%d%%" % pct if pct > 0 else "加速"
			"crit":
				return "暴+%d%%" % pct if pct > 0 else "暴击"
			"shield":
				return "护盾"
			"regen":
				return "缓回"
	return ""


static func _resolve_pill_tone(combo_s: String, kind_s: String, text_s: String) -> String:
	var c: String = combo_s.to_lower()
	var k: String = kind_s.to_lower()
	if c == "topple" or text_s.contains("倾覆"):
		return "topple"
	if c == "break" or text_s.contains("破衡"):
		return "break"
	if c == "gale_shatter" or text_s.contains("终结"):
		return "shatter"
	if k == "taunt" or text_s.contains("嘲讽"):
		return "taunt"
	if k == "heal" or text_s.contains("治疗") or text_s.contains("祈祷"):
		return "heal"
	if k == "buff" or text_s.contains("增益") or text_s.contains("护盾"):
		return "buff"
	return "default"


static func _resolve_skill_tone(elem_s: String, kind_s: String, text_s: String) -> String:
	var e: String = elem_s.to_lower()
	var k: String = kind_s.to_lower()
	if k == "taunt" or text_s.contains("嘲讽") or text_s.contains("岩壁"):
		return "taunt"
	if k == "heal" or text_s.contains("祈祷") or text_s.contains("治疗") or text_s.contains("全队+"):
		return "heal"
	if e in ["wind", "flame", "holy", "earth"]:
		return e
	if text_s.contains("风"):
		return "wind"
	if text_s.contains("火") or text_s.contains("炎"):
		return "flame"
	if text_s.contains("圣") or text_s.contains("光"):
		return "holy"
	return "default"


# ---------------------------------------------------------------------------
# Upgrade 2 Updater: Compact Ally Tactical Feed
# ---------------------------------------------------------------------------
func _update_r38_ally_feed(snapshot: Dictionary) -> void:
	if _cmb_ally_feed_panel == null:
		return
	var ev_v: Variant = snapshot.get("recent_ally_events", null)
	var ev_arr: Array = (ev_v as Array) if (ev_v is Array) else []
	var formatted: Array[String] = []
	var tones: Array[String] = []

	# `r38_combat_engine` stores newest event first (index 0); display top 1..3 cleanly
	var take_n: int = mini(R38_MAX_FEED_LINES, ev_arr.size())
	for i: int in range(take_n):
		var item: Variant = ev_arr[i]
		var line_txt: String = ""
		var tone: String = "default"
		if item is String:
			line_txt = (item as String).strip_edges()
			tone = _resolve_skill_tone("", "", line_txt)
		elif item is Dictionary:
			var ed: Dictionary = item as Dictionary
			line_txt = str(ed.get("text", ed.get("summary_zh", ed.get("message_zh", "")))).strip_edges()
			if line_txt.is_empty():
				var h_id: String = str(ed.get("hero_id", ""))
				var h_nm: String = _resolve_hero_zh(h_id, str(ed.get("hero_name_zh", h_id)))
				var a_nm: String = str(ed.get("art_name_zh", ed.get("name_zh", "战技"))).strip_edges()
				var ef: String = str(ed.get("effect_zh", ed.get("detail_zh", ""))).strip_edges()
				line_txt = ("%s 释放【%s】· %s" % [h_nm, a_nm, ef]) if not ef.is_empty() else ("%s 释放【%s】" % [h_nm, a_nm])
			tone = _resolve_skill_tone(str(ed.get("element", "")), str(ed.get("kind", "")), line_txt)
		if not line_txt.is_empty():
			formatted.append(line_txt)
			tones.append(tone)

	var feed_key: String = "|".join(formatted)
	if feed_key == _prev_feed_key:
		var want_vis: bool = _hud_visible and _in_combat_hud and (not _cinema_mode_active) and (_r38_feed_line_count > 0)
		_cmb_ally_feed_panel.modulate.a = 1.0 if want_vis else 0.0
		if _cmb_ally_feed_panel.visible != want_vis:
			_cmb_ally_feed_panel.visible = want_vis
		return

	var prev_n: int = _r38_feed_line_count
	_prev_feed_key = feed_key
	_r38_feed_line_count = formatted.size()
	var n: int = formatted.size()
	for li: int in range(_cmb_ally_feed_lines.size()):
		var lbl: Label = _cmb_ally_feed_lines[li]
		if li < n:
			lbl.text = formatted[li]
			lbl.visible = true
			var is_latest: bool = (li == 0)
			var base_col: Color = _tone_text_color(tones[li])
			lbl.add_theme_color_override("font_color", base_col if is_latest else base_col.lerp(R35UITheme.COL_INK_ON_DARK_MUTED, 0.35))
			lbl.modulate.a = 1.0 if is_latest else (0.86 if li == 1 else 0.72)
		else:
			lbl.visible = false

	var show_now: bool = _hud_visible and _in_combat_hud and (not _cinema_mode_active) and (n > 0)
	_cmb_ally_feed_panel.modulate.a = 1.0 if show_now else 0.0
	_cmb_ally_feed_panel.visible = show_now
	if show_now and n != prev_n:
		var vp: Vector2 = _get_viewport_size_safe()
		var s: float = _scale_factor(vp)
		_layout_r38_ally_feed(vp, s, roundf(24.0 * s))


static func _tone_text_color(tone: String) -> Color:
	match tone:
		"taunt", "earth":
			return Color("#FFE294")
		"heal":
			return Color("#92F5C6")
		"wind":
			return Color("#9CF7E4")
		"flame":
			return Color("#FFB882")
		"holy":
			return Color("#FFF1A6")
		_:
			return Color("#F2FAFF")


# ---------------------------------------------------------------------------
# Upgrade 3 Updater: Leash / Disengage Warning Strip
# ---------------------------------------------------------------------------
func _update_r38_leash_warning(snapshot: Dictionary) -> void:
	if _cmb_leash_panel == null:
		return
	var lv: Variant = snapshot.get("leash", null)
	var leash: Dictionary = (lv as Dictionary) if (lv is Dictionary) else {}
	var in_safe: bool = bool(leash.get("in_safe_zone", false))
	var warn: bool = bool(leash.get("warning", leash.get("in_warning", leash.get("active", false)))) or in_safe
	var out_timer: float = maxf(0.0, float(leash.get("disengage_timer", leash.get("out_timer", leash.get("timer", 0.0)))))
	var out_max: float = maxf(0.1, float(leash.get("disengage_sec", leash.get("out_max_sec", leash.get("max_sec", leash.get("duration", 2.0))))))
	var sz_timer: float = maxf(0.0, float(leash.get("safe_zone_timer", 0.0)))
	var sz_max: float = maxf(0.1, float(leash.get("safe_zone_max_sec", 0.85)))
	var d_timer: float = sz_timer if (in_safe and sz_timer > 0.0) else out_timer
	var d_sec: float = sz_max if (in_safe and sz_timer > 0.0) else out_max
	var show_strip: bool = (warn or d_timer > 0.01) and (not _cinema_mode_active)
	var vis_i: int = 1 if show_strip else 0

	if vis_i != _prev_leash_vis:
		_prev_leash_vis = vis_i
		_cmb_leash_panel.modulate.a = 1.0 if show_strip else 0.0
		_cmb_leash_panel.visible = show_strip
		if not show_strip:
			_cmb_leash_panel.modulate = Color.WHITE
		if _cmb_enemy_wrap != null:
			_cmb_enemy_wrap.reset_size()
	elif show_strip and _cmb_leash_panel.modulate.a < 0.99:
		_cmb_leash_panel.modulate.a = 1.0

	if not show_strip:
		return

	var msg: String = str(leash.get("status_zh", leash.get("message_zh", ""))).strip_edges()
	if msg.is_empty():
		msg = "正在远离战场 · 继续移动将脱离战斗"
	if msg != _prev_leash_txt:
		_prev_leash_txt = msg
		if _cmb_leash_lbl != null:
			_cmb_leash_lbl.text = msg

	var ratio: float = clampf(d_timer / d_sec, 0.0, 1.0)
	if leash.has("progress"):
		ratio = maxf(ratio, clampf(float(leash.get("progress", 0.0)), 0.0, 1.0))
	if ratio <= 0.005 and leash.has("dist_m") and leash.has("radius_m"):
		var dm: float = float(leash.get("dist_m", 0.0))
		var rm: float = maxf(1.0, float(leash.get("radius_m", 22.0)))
		ratio = clampf((dm / rm - 0.80) / 0.20, 0.0, 1.0)
	if _cmb_leash_bar != null and absf(ratio - _cmb_leash_bar.value) >= 0.008:
		_cmb_leash_bar.value = ratio

	var tstr: String = ""
	if d_timer > 0.01:
		tstr = "%.1f / %.1fs" % [d_timer, d_sec]
	elif leash.has("dist_m") and leash.has("radius_m"):
		tstr = "%.0f / %.0fm" % [float(leash.get("dist_m", 0.0)), float(leash.get("radius_m", 22.0))]
	else:
		tstr = "0.0 / %.1fs" % d_sec
	if tstr != _prev_leash_tstr:
		_prev_leash_tstr = tstr
		if _cmb_leash_timer_lbl != null:
			_cmb_leash_timer_lbl.text = tstr


# ---------------------------------------------------------------------------
# Upgrade 4 Updater: Bottom-Right Leader Arts Synergy Highlight
# ---------------------------------------------------------------------------
func _update_r38_art_synergy(snapshot: Dictionary) -> void:
	var l_arts: Array = snapshot.get("leader_arts", []) as Array
	var vp: Vector2 = _get_viewport_size_safe()
	var s: float = _scale_factor(vp)
	var art_w: float = roundf(92.0 * s)

	for ai: int in range(_r38_art_synergy_exts.size()):
		if ai >= _cmb_art_cards.size():
			break
		var sext: Dictionary = _r38_art_synergy_exts[ai]
		var acard: Dictionary = _cmb_art_cards[ai]
		var abtn: Button = acard["btn"] as Button

		var syn_active: bool = false
		var syn_tag: String = ""
		var wc_lit: bool = bool(acard.get("wind_lit", false))
		if ai < l_arts.size() and (l_arts[ai] is Dictionary):
			var ad: Dictionary = l_arts[ai] as Dictionary
			var on_cd: bool = float(ad.get("cd_remaining", 0.0)) > 0.05
			if bool(ad.get("synergy_recommended", false)) and (not on_cd):
				syn_active = true
				syn_tag = str(ad.get("synergy_tag", "")).strip_edges()
				if syn_tag.is_empty():
					syn_tag = "连携!"

		sext["active"] = syn_active
		var syn_key: String = "%d|%s|%d" % [1 if syn_active else 0, syn_tag, 1 if wc_lit else 0]
		if str(sext.get("_key", "__init__")) == syn_key:
			continue
		sext["_key"] = syn_key

		var sglow: Panel = sext["glow"] as Panel
		var spill: PanelContainer = sext["pill"] as PanelContainer
		var slbl: Label = sext["lbl"] as Label
		sglow.visible = syn_active
		spill.visible = syn_active
		if syn_active:
			slbl.text = syn_tag
			_reposition_art_synergy_pill(ai, art_w, s)
			abtn.add_theme_stylebox_override("normal", _sb_r38_art_synergy)
		else:
			sglow.modulate.a = 1.0
			spill.modulate = Color.WHITE
			abtn.add_theme_stylebox_override("normal", _sb_glass_gold if wc_lit else _sb_btn_glass_norm)

	# Optional synergy highlight on Talent Art ([I], slot 4)
	if _cmb_talent_syn_pill != null and _cmb_talent_syn_lbl != null:
		var t_syn: bool = false
		var t_tag: String = ""
		if l_arts.size() >= 5 and (l_arts[4] is Dictionary):
			var td: Dictionary = l_arts[4] as Dictionary
			var t_ready: bool = bool(td.get("ready", float(td.get("cd_remaining", 100.0)) <= 0.1))
			if bool(td.get("synergy_recommended", false)) and t_ready:
				t_syn = true
				t_tag = str(td.get("synergy_tag", "")).strip_edges()
				if t_tag.is_empty():
					t_tag = "绝技连携!"
		var t_key: String = "%d|%s" % [1 if t_syn else 0, t_tag]
		if t_key != _prev_talent_syn_key:
			_prev_talent_syn_key = t_key
			_cmb_talent_syn_pill.visible = t_syn
			if t_syn:
				_cmb_talent_syn_lbl.text = t_tag
				_cmb_talent_syn_pill.reset_size()
				if _cmb_talent_btn != null:
					var tsmin: Vector2 = _cmb_talent_syn_pill.get_combined_minimum_size()
					_cmb_talent_syn_pill.position = Vector2((_cmb_talent_btn.size.x - tsmin.x) * 0.5, -tsmin.y - roundf(3.0 * s))


# ---------------------------------------------------------------------------
# Upgrade 5: Punchy Bouncing Damage Callouts + Framed Ally Skill Bubbles
# ---------------------------------------------------------------------------
func push_combat_callout(event: Dictionary, cam_3d: Camera3D = null) -> void:
	if _r35_callout_layer == null or _callout_pool.is_empty():
		return
	if cam_3d != null:
		_cam_3d_ref = cam_3d
	var txt: String = str(event.get("text", "")).strip_edges()
	var kind: String = str(event.get("kind", "damage")).to_lower()
	if txt.is_empty() or txt.begins_with("切换主控"):
		return
	if _cinema_mode_active and (kind == "skill" or kind == "ally_skill"):
		return

	var vp: Vector2 = _get_viewport_size_safe()
	var s: float = _scale_factor(vp)
	if not is_equal_approx(_callout_bucket_scale, s):
		_configure_r36_callout_buckets(s)
	if not _r38_bubbles_built:
		_build_r38_ally_skill_bubbles()

	var is_bonus_hit: bool = (
		kind in ["flank", "back", "rear", "weakness", "weak", "positional", "cancel", "dodge"]
		or bool(event.get("is_flank", false))
		or bool(event.get("is_back", false))
		or bool(event.get("is_rear", false))
		or bool(event.get("is_weakness", false))
		or bool(event.get("weakness", false))
		or str(event.get("sector", "")) in ["flank", "rear"]
		or txt.contains("侧击")
		or txt.contains("背击")
		or txt.contains("弱点")
	)

	var want_bucket: String = "norm"
	if kind == "ally_skill":
		want_bucket = "ally_skill"
	elif kind in ["crit", "chain", "parry", "combo", "resonance"]:
		want_bucket = "crit"
	elif is_bonus_hit:
		want_bucket = "bonus"
	elif kind == "skill" or txt.begins_with("⚠"):
		want_bucket = "skill"
	else:
		want_bucket = "norm"

	var bucket_slots: Array[Dictionary] = []
	var slot: Dictionary = {}
	for cand: Dictionary in _callout_pool:
		if str(cand.get("_bucket", "")) == want_bucket:
			bucket_slots.append(cand)
			if slot.is_empty() and not bool(cand["active"]):
				slot = cand
	if slot.is_empty():
		if not bucket_slots.is_empty():
			slot = bucket_slots[_callout_next_idx % bucket_slots.size()]
		else:
			slot = _callout_pool[_callout_next_idx % _callout_pool.size()]

	var hex_str: String = str(event.get("color_hex", ""))
	var has_custom_hex: bool = hex_str.begins_with("#") and (hex_str.length() == 7 or hex_str.length() == 9)
	var custom_col: Color = Color(hex_str) if has_custom_hex else Color("#FFFDF4")

	var col: Color = Color("#FFFDF4")
	var outline_col: Color = Color("#0B1E30")
	var fsize: int = roundi(26.0 * s)
	var dur: float = 1.00
	var rise: float = 44.0 * s
	var pop_peak: float = 1.26
	var settle_scale: float = 1.0
	var bounce_mode: int = 0  # 0 = crisp pop, 1 = punchy crit bounce
	var hold_ratio: float = 0.72

	if want_bucket == "ally_skill":
		fsize = roundi(16.5 * s)
		dur = R38_ALLY_SKILL_DURATION_SEC
		rise = 34.0 * s
		pop_peak = 1.16
		settle_scale = 1.0
		hold_ratio = 0.78
		var elem_key: String = _resolve_skill_tone(str(event.get("element", "")), str(event.get("skill_kind", "")), txt)
		col = custom_col.lerp(Color.WHITE, 0.42) if has_custom_hex else _tone_text_color(elem_key)
		var bp: PanelContainer = slot.get("bubble_panel", null) as PanelContainer
		var bl: Label = slot.get("bubble_lbl", null) as Label
		if bp != null and bl != null:
			if str(slot.get("_bubble_elem", "")) != elem_key:
				slot["_bubble_elem"] = elem_key
				bp.add_theme_stylebox_override("panel", _sb_r38_bubble_map.get(elem_key, _sb_r38_bubble_map["default"]) as StyleBoxFlat)
			bl.text = txt
			if slot.get("_style_col", Color.TRANSPARENT) != col:
				slot["_style_col"] = col
				bl.add_theme_color_override("font_color", col)
			bp.reset_size()
			var bmin: Vector2 = bp.get_combined_minimum_size()
			bp.size = bmin
			bp.pivot_offset = bmin * 0.5
			slot["_est_sz"] = bmin
	else:
		match want_bucket:
			"crit":
				fsize = roundi(38.0 * s)
				dur = 1.32
				rise = 56.0 * s
				pop_peak = 1.48
				settle_scale = 1.02
				bounce_mode = 1
				hold_ratio = 0.74
				if kind == "resonance":
					col = Color("#74F5FF")
					outline_col = Color("#12264D")
				elif kind == "combo":
					col = Color("#FFB84D")
					outline_col = Color("#541008")
				else:
					col = Color("#FFE878") if not has_custom_hex else custom_col.lerp(Color("#FFF09E"), 0.35)
					outline_col = Color("#5A0F0A")
			"bonus":
				fsize = roundi(30.0 * s)
				dur = 1.18
				rise = 50.0 * s
				pop_peak = 1.34
				settle_scale = 1.0
				hold_ratio = 0.74
				if kind == "cancel" or kind == "back" or kind == "rear" or txt.contains("背击"):
					col = Color("#FFE270")
					outline_col = Color("#3D1E04")
				elif kind == "dodge":
					col = Color("#7EF5FF")
					outline_col = Color("#08273C")
				else:
					col = Color("#7EF5FF") if not has_custom_hex else custom_col.lerp(Color("#D8FCFF"), 0.18)
					outline_col = Color("#0B263B")
			"skill":
				fsize = roundi(22.0 * s)
				dur = 2.05 if txt.begins_with("⚠") else 1.18
				rise = 48.0 * s
				pop_peak = 1.20
				hold_ratio = 0.85 if txt.begins_with("⚠") else 0.74
				if txt.begins_with("⚠"):
					col = Color("#FFE47A")
					outline_col = Color("#2A0804")
				else:
					col = custom_col.lerp(Color.WHITE, 0.22) if has_custom_hex else Color("#9AE9F5")
					outline_col = Color("#0A1D30")
			_:
				fsize = roundi(26.0 * s)
				dur = 1.00
				rise = 44.0 * s
				pop_peak = 1.26
				if kind == "heal":
					col = Color("#56E6A8")
					outline_col = Color("#092B1E")
				else:
					col = custom_col if has_custom_hex else Color("#FFFDF4")
					outline_col = Color("#0B1E30")

		var lbl: Label = slot["lbl"] as Label
		lbl.text = txt
		if slot.get("_style_col", Color.TRANSPARENT) != col:
			slot["_style_col"] = col
			lbl.add_theme_color_override("font_color", col)
		if slot.get("_style_ocol", Color.TRANSPARENT) != outline_col:
			slot["_style_ocol"] = outline_col
			lbl.add_theme_color_override("font_outline_color", outline_col)
		var char_w: float = float(fsize) * (0.94 if txt.length() > 3 else 0.72)
		slot["_est_sz"] = Vector2(clampf(float(txt.length()) * char_w, 66.0 * s, 390.0 * s), float(fsize) * 1.40)

	var est_sz: Vector2 = slot.get("_est_sz", Vector2(120.0 * s, 36.0 * s)) as Vector2
	var wp_v: Variant = event.get("world_pos", null)
	var has_wp: bool = wp_v is Vector3
	var wp: Vector3 = (wp_v as Vector3) if has_wp else Vector3.ZERO
	var base_pt: Vector2 = Vector2(vp.x * 0.50, vp.y * 0.45)
	if has_wp and _cam_3d_ref != null and is_instance_valid(_cam_3d_ref):
		if not _cam_3d_ref.is_position_behind(wp):
			base_pt = _cam_3d_ref.unproject_position(wp)

	var min_cx: float = ((180.0 * s) if _cinema_mode_active else (326.0 * s)) + est_sz.x * 0.5
	var max_cx: float = maxf(min_cx, vp.x - ((180.0 * s) if _cinema_mode_active else (350.0 * s)) - est_sz.x * 0.5)
	var min_cy: float = (roundf(vp.y * 0.258) if (_cinema_mode_active and _cutin_active) else (92.0 * s)) + est_sz.y * 0.5
	var max_cy: float = maxf(min_cy, vp.y - 236.0 * s - est_sz.y * 0.5)

	var lane_sign: float = -1.0 if ((_callout_next_idx % 2) == 0) else 1.0
	var lane_xs: Array[float] = []
	var row_ys: Array[float] = []
	if want_bucket == "ally_skill":
		lane_xs = [0.0, -110.0 * s, 110.0 * s, -196.0 * s, 196.0 * s]
		row_ys = [-108.0 * s, -148.0 * s, -72.0 * s, -184.0 * s]
	elif want_bucket == "skill":
		lane_xs = [0.0, -96.0 * s, 96.0 * s, -184.0 * s, 184.0 * s]
		row_ys = [-82.0 * s, -122.0 * s, -162.0 * s, -44.0 * s]
	elif want_bucket == "bonus":
		lane_xs = [118.0 * s * lane_sign, -118.0 * s * lane_sign, 196.0 * s * lane_sign, -196.0 * s * lane_sign, 0.0]
		row_ys = [-24.0 * s, -68.0 * s, 26.0 * s, -108.0 * s, 68.0 * s]
	elif want_bucket == "crit":
		if _cinema_mode_active:
			lane_xs = [110.0 * s, -110.0 * s, 175.0 * s, 0.0, -175.0 * s]
			row_ys = [-24.0 * s, 28.0 * s, -72.0 * s, 78.0 * s]
		else:
			lane_xs = [48.0 * s, -68.0 * s, 122.0 * s, -140.0 * s, 0.0]
			row_ys = [-36.0 * s, -82.0 * s, 28.0 * s, 76.0 * s]
	else:
		lane_xs = [56.0 * s, -66.0 * s, 120.0 * s, -128.0 * s, 0.0]
		row_ys = [-26.0 * s, 44.0 * s, -68.0 * s, 88.0 * s, 124.0 * s]

	var best_offset: Vector2 = Vector2(lane_xs[0], row_ys[0])
	var best_score: float = -1e9
	var found_clear: bool = false
	for dy: float in row_ys:
		if found_clear:
			break
		for dx: float in lane_xs:
			var cx_mid: float = clampf(base_pt.x + dx, min_cx, max_cx)
			var cy_mid: float = clampf(base_pt.y + dy, min_cy, max_cy)
			var has_hit: bool = false
			var min_clear_dist: float = 1e6
			for other: Dictionary in _callout_pool:
				if other == slot or not bool(other["active"]):
					continue
				var octrl: Control = (other.get("bubble_panel", null) as Control) if str(other.get("_bucket", "")) == "ally_skill" else (other.get("lbl", null) as Control)
				if octrl == null:
					continue
				var osz: Vector2 = other.get("_est_sz", octrl.size) as Vector2
				var ox_mid: float = octrl.position.x + octrl.size.x * 0.5
				var oy_mid: float = octrl.position.y + octrl.size.y * 0.5
				var req_x: float = (est_sz.x + osz.x) * 0.5 + 16.0 * s
				var req_y: float = maxf(52.0 * s if want_bucket == "crit" else 40.0 * s, (est_sz.y + osz.y) * 0.5 + 12.0 * s)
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
	slot["hold_ratio"] = hold_ratio
	slot["pop_peak"] = pop_peak
	slot["settle_scale"] = settle_scale
	slot["bounce_mode"] = bounce_mode

	var show_vis: bool = _hud_visible and _in_combat_hud and (not _victory_open)
	if want_bucket == "ally_skill":
		var bp_show: PanelContainer = slot.get("bubble_panel", null) as PanelContainer
		if bp_show != null:
			bp_show.visible = show_vis
			bp_show.modulate.a = 1.0 if show_vis else 0.0
		var lbl_hide: Label = slot.get("lbl", null) as Label
		if lbl_hide != null:
			lbl_hide.visible = false
			lbl_hide.modulate.a = 0.0
	else:
		var lbl_show: Label = slot["lbl"] as Label
		lbl_show.visible = true
		lbl_show.modulate.a = 1.0 if show_vis else 0.0
	_position_callout_slot(slot, 0.0)
	if not show_vis:
		if want_bucket == "ally_skill":
			var bp_dim: PanelContainer = slot.get("bubble_panel", null) as PanelContainer
			if bp_dim != null:
				bp_dim.modulate.a = 0.0
		else:
			(slot["lbl"] as Label).modulate.a = 0.0


func _position_callout_slot(slot: Dictionary, age: float) -> void:
	var is_bubble: bool = (str(slot.get("_bucket", "")) == "ally_skill")
	var ctrl: Control = (slot.get("bubble_panel", null) as Control) if is_bubble else (slot.get("lbl", null) as Control)
	if ctrl == null:
		return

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

	var sz: Vector2 = ctrl.size
	var est_sz: Vector2 = slot.get("_est_sz", sz) as Vector2
	var min_cx: float = ((180.0 * s) if _cinema_mode_active else (326.0 * s)) + est_sz.x * 0.5
	var max_cx: float = maxf(min_cx, vp.x - ((180.0 * s) if _cinema_mode_active else (350.0 * s)) - est_sz.x * 0.5)
	var min_cy: float = (roundf(vp.y * 0.258) if (_cinema_mode_active and _cutin_active) else (92.0 * s)) + est_sz.y * 0.5
	var bottom_guard_px: float = (330.0 * s) if _cinema_mode_active else (246.0 * s)
	var max_cy: float = maxf(min_cy, vp.y - bottom_guard_px - est_sz.y * 0.5)
	var pos_x: float = clampf(base_pt.x, min_cx, max_cx) - sz.x * 0.5
	var pos_y: float = clampf(base_pt.y, min_cy, max_cy) - sz.y * 0.5
	ctrl.position = Vector2(pos_x, pos_y)

	var hold_ratio: float = float(slot.get("hold_ratio", 0.74))
	var alpha: float = 1.0
	if t > hold_ratio:
		alpha = clampf((1.0 - t) / maxf(0.05, 1.0 - hold_ratio), 0.0, 1.0)
	ctrl.modulate.a = alpha

	var peak: float = float(slot.get("pop_peak", 1.26))
	var settle: float = float(slot.get("settle_scale", 1.0))
	var bmode: int = int(slot.get("bounce_mode", 0))
	var pop_s: float = settle
	if bmode == 1:
		# Punchy crit/combo/resonance bounce: snap up -> peak (1.48x) -> slight dip -> settle (1.02x)
		if t < 0.07:
			var u0: float = t / 0.07
			pop_s = lerpf(0.86, peak, 1.0 - pow(1.0 - u0, 2.0))
		elif t < 0.20:
			var u1: float = (t - 0.07) / 0.13
			pop_s = lerpf(peak, settle - 0.06, 1.0 - pow(1.0 - u1, 2.0))
		elif t < 0.30:
			var u2: float = (t - 0.20) / 0.10
			pop_s = lerpf(settle - 0.06, settle, u2)
	else:
		# Crisp pop-in scale: peak (1.26x / 1.34x / 1.16x) -> settle (1.0x)
		if t < 0.055:
			var u0: float = t / 0.055
			pop_s = lerpf(0.90, peak, u0)
		elif t < 0.175:
			var u1: float = (t - 0.055) / 0.12
			pop_s = lerpf(peak, settle, 1.0 - pow(1.0 - u1, 2.2))
	ctrl.scale = Vector2(pop_s, pop_s)


func _step_callout_pool(dt: float) -> void:
	for slot: Dictionary in _callout_pool:
		if not bool(slot["active"]):
			continue
		var age: float = float(slot["age"]) + dt
		var dur: float = float(slot["duration"])
		var is_bubble: bool = (str(slot.get("_bucket", "")) == "ally_skill")
		if age >= dur:
			slot["active"] = false
			if is_bubble:
				var bp: PanelContainer = slot.get("bubble_panel", null) as PanelContainer
				if bp != null:
					bp.visible = false
					bp.modulate.a = 0.0
			else:
				var lbl: Label = slot.get("lbl", null) as Label
				if lbl != null:
					lbl.modulate.a = 0.0
		else:
			slot["age"] = age
			_position_callout_slot(slot, age)


func clear_combat_callouts() -> void:
	super.clear_combat_callouts()
	for slot: Dictionary in _callout_pool:
		var bp: PanelContainer = slot.get("bubble_panel", null) as PanelContainer
		if bp != null:
			bp.visible = false
			bp.modulate.a = 0.0
			bp.scale = Vector2.ONE


# ---------------------------------------------------------------------------
# Low-Overhead Pulse Loop (Synergy Glow & Leash Amber Warning)
# ---------------------------------------------------------------------------
func _process(delta: float) -> void:
	super._process(delta)
	if not _hud_visible or not _in_combat_hud or _cinema_mode_active:
		return
	_r38_pulse_accum += delta
	if _r38_pulse_accum < 0.066:
		return
	_r38_pulse_accum = 0.0

	var pulse_v: float = 0.5 + 0.5 * sin(_pulse_clock * 7.5)
	for sext: Dictionary in _r38_art_synergy_exts:
		if bool(sext.get("active", false)):
			var sglow: Panel = sext["glow"] as Panel
			sglow.modulate.a = 0.48 + 0.52 * pulse_v
			var spill: PanelContainer = sext["pill"] as PanelContainer
			spill.modulate = Color(1.0, 0.96 + 0.04 * pulse_v, 0.80 + 0.20 * pulse_v, 1.0)
	if _cmb_talent_syn_pill != null and _cmb_talent_syn_pill.visible:
		_cmb_talent_syn_pill.modulate = Color(1.0, 0.96 + 0.04 * pulse_v, 0.80 + 0.20 * pulse_v, 1.0)
	if _cmb_leash_panel != null and _cmb_leash_panel.visible:
		_cmb_leash_panel.modulate = Color(1.0, 0.90 + 0.10 * pulse_v, 0.82 + 0.18 * pulse_v, 1.0)


# ---------------------------------------------------------------------------
# Phase 3: 4th Cached Minimap Domain — South Bay Archipelago (z >= +125m)
# ---------------------------------------------------------------------------
func _init_r38_south_bay_static_vp() -> void:
	if _south_bay_static_vp != null:
		return
	_south_bay_static_vp = SubViewport.new()
	_south_bay_static_vp.name = "R38MinimapSouthBayStaticVP"
	_south_bay_static_vp.transparent_bg = true
	_south_bay_static_vp.disable_3d = true
	_south_bay_static_vp.gui_disable_input = true
	_south_bay_static_vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR
	_south_bay_static_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_south_bay_static_vp.size = Vector2i(256, 256)
	add_child(_south_bay_static_vp)

	_south_bay_static_canvas = _R38SouthBayStaticControl.new()
	_south_bay_static_canvas.name = "SouthBayStaticBaseCanvas"
	_south_bay_static_canvas.hud = self
	_south_bay_static_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_south_bay_static_canvas.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_south_bay_static_canvas.position = Vector2.ZERO
	_south_bay_static_canvas.size = Vector2(256.0, 256.0)
	_south_bay_static_vp.add_child(_south_bay_static_canvas)


func _get_minimap_domain(z_pos: float) -> int:
	if z_pos >= R38_SOUTH_BAY_SWITCH_Z:
		return 3
	return super._get_minimap_domain(z_pos)


func _draw_south_bay_static_drawn(canvas: Control) -> void:
	var sz: Vector2 = canvas.size
	if sz.x <= 4.0 or sz.y <= 4.0:
		return
	_south_bay_static_drawn = true
	_draw_south_bay_static_base(canvas)


func _sync_static_minimap_caches(force_sz: Vector2i = Vector2i.ZERO) -> void:
	super._sync_static_minimap_caches(force_sz)
	var target_sz: Vector2i = force_sz
	if target_sz.x < 32 or target_sz.y < 32:
		if _minimap_wrap != null and _minimap_wrap.size.x >= 32.0 and _minimap_wrap.size.y >= 32.0:
			target_sz = Vector2i(int(round(_minimap_wrap.size.x)), int(round(_minimap_wrap.size.y)))
		else:
			return
	if _south_bay_static_vp != null and _south_bay_static_canvas != null and _south_bay_static_sz != target_sz:
		_south_bay_static_sz = target_sz
		_south_bay_static_drawn = false
		_south_bay_static_vp.size = target_sz
		_south_bay_static_canvas.set_anchors_preset(Control.PRESET_TOP_LEFT)
		_south_bay_static_canvas.position = Vector2.ZERO
		_south_bay_static_canvas.size = Vector2(target_sz)
		_south_bay_static_canvas.queue_redraw()
		_south_bay_static_vp.render_target_update_mode = SubViewport.UPDATE_ONCE


func set_area_by_position(
	world_pos: Vector3,
	in_interior: bool = false,
	interior_title: String = "",
	floor_tag: String = ""
) -> void:
	var is_explicit_ext_floor: bool = (not interior_title.is_empty() and ("顶楼" in interior_title or "露台" in interior_title or "花园" in interior_title or "茶园" in interior_title))
	if (not in_interior) and (not is_explicit_ext_floor) and world_pos.z >= R38_SOUTH_BAY_SWITCH_Z:
		_in_isolated_pocket = false
		var key: String = ""
		var display: String = ""
		var pill_space: String = "南湾群岛"
		var pill_floor: String = ""
		if world_pos.z >= 254.0 and absf(world_pos.x) <= 40.0:
			key = "r38_south_sanctum"
			display = "南湾群岛 · 深礁潮汐圣殿环"
			pill_floor = "+2.4m 深礁潮汐圣殿"
		elif world_pos.x <= -38.0 and world_pos.z >= 192.0:
			key = "r38_south_village"
			display = "南湾群岛 · 翠屿渔村与观海栈台"
			pill_floor = "翠屿渔村观海台"
		elif world_pos.x >= 38.0 and world_pos.z >= 192.0:
			key = "r38_south_lighthouse"
			display = "南湾群岛 · 珊瑚礁崖与海神灯塔堡"
			pill_floor = "+12m 海神灯塔堡"
		else:
			key = "r38_south_cove"
			display = "南湾群岛 · 潮汐白沙湾与沉船浅滩"
			pill_floor = "潮汐白沙沉船湾"

		_in_interior = false
		_interior_title = ""
		if key != _current_area_key:
			var should_anim: bool = not _current_area_key.is_empty()
			_current_area_key = key
			show_area_banner(display, should_anim)
		if not _has_explicit_space_floor and _space_floor_lbl != null:
			_space_title_text = pill_space
			_floor_label_text = pill_floor
			var next_txt: String = "%s · %s" % [pill_space, pill_floor]
			if _space_floor_lbl.text != next_txt:
				_space_floor_lbl.text = next_txt
				var vp: Vector2 = _get_viewport_size_safe()
				var s: float = _scale_factor(vp)
				_layout_r31_pills(s, roundf(24.0 * s))
				_sync_component_visibility()
		if _space_floor_panel != null and _space_floor_panel.visible:
			_space_floor_panel.visible = false
		if _banner_panel != null and _banner_panel.visible:
			_banner_panel.visible = false
		if _banner_lbl != null:
			_sync_zone_ribbon_from_banner(display)
		_update_objective_label()
		if _minimap_wrap != null and _minimap_wrap.visible != (_hud_visible and (not _in_combat_hud) and (not _cinema_mode_active)):
			_minimap_wrap.visible = _hud_visible and (not _in_combat_hud) and (not _cinema_mode_active)
		return
	super.set_area_by_position(world_pos, in_interior, interior_title, floor_tag)


func _update_objective_label() -> void:
	if _obj_lbl == null:
		return
	if _objective_override.is_empty():
		if _player_pos.z >= 254.0:
			var san_txt: String = "目标 · 挑战深渊潮汐巨兽 Lv.15 · 开启圣殿秘宝"
			if san_txt != _prev_obj_txt:
				_prev_obj_txt = san_txt
				_obj_lbl.text = san_txt
			return
		elif _player_pos.z >= R38_SOUTH_BAY_SWITCH_Z:
			var sb_txt: String = "目标 · 探索南湾群岛 · 登海神灯塔与深礁圣殿"
			if sb_txt != _prev_obj_txt:
				_prev_obj_txt = sb_txt
				_obj_lbl.text = sb_txt
			return
	super._update_objective_label()


func _draw_minimap_arrow_overlay(canvas: Control) -> void:
	if _player_pos.z >= R38_SOUTH_BAY_SWITCH_Z:
		var sz: Vector2 = canvas.size
		if sz.x <= 4.0 or sz.y <= 4.0:
			return
		var center: Vector2 = sz * 0.5
		var r_inner: float = sz.x * 0.362
		var px_per_m: float = r_inner / R38_SOUTH_BAY_VIEW_RADIUS_M
		_draw_player_arrow(canvas, R38_SOUTH_BAY_VIEW_CENTER, center, r_inner, px_per_m, sz)
		return
	super._draw_minimap_arrow_overlay(canvas)


func _draw_minimap_contents(canvas: Control) -> void:
	var sz: Vector2 = canvas.size
	if sz.x <= 4.0 or sz.y <= 4.0:
		return
	if _player_pos.z >= R38_SOUTH_BAY_SWITCH_Z:
		_draw_south_bay_minimap(canvas)
		return
	super._draw_minimap_contents(canvas)


func _draw_south_bay_minimap(canvas: Control) -> void:
	var sz: Vector2 = canvas.size
	var center: Vector2 = sz * 0.5
	var r_inner: float = sz.x * 0.362
	var map_wc: Vector2 = R38_SOUTH_BAY_VIEW_CENTER
	var px_per_m: float = r_inner / R38_SOUTH_BAY_VIEW_RADIUS_M
	var target_sz: Vector2i = Vector2i(maxi(64, int(round(sz.x))), maxi(64, int(round(sz.y))))

	if _south_bay_static_sz != target_sz:
		_sync_static_minimap_caches(target_sz)

	if _south_bay_static_vp != null and _south_bay_static_drawn and _south_bay_static_sz == target_sz and _south_bay_static_vp.render_target_update_mode == SubViewport.UPDATE_DISABLED:
		canvas.draw_texture_rect(_south_bay_static_vp.get_texture(), Rect2(Vector2.ZERO, sz), false)
	else:
		_draw_south_bay_static_base(canvas)

	_draw_chest_dots(canvas, map_wc, center, r_inner, px_per_m)
	_draw_npc_dots(canvas, map_wc, center, r_inner, px_per_m)
	_draw_monster_blips(canvas, map_wc, center, r_inner, px_per_m)
	if not _uses_arrow_overlay():
		_draw_player_arrow(canvas, map_wc, center, r_inner, px_per_m, sz)


func _draw_south_bay_static_base(canvas: Control) -> void:
	var sz: Vector2 = canvas.size
	var center: Vector2 = sz * 0.5
	var r_inner: float = sz.x * 0.362
	var map_wc: Vector2 = R38_SOUTH_BAY_VIEW_CENTER
	var px_per_m: float = r_inner / R38_SOUTH_BAY_VIEW_RADIUS_M

	# 1. Deep turquoise South Bay ocean & coastal reef shallow glow
	canvas.draw_circle(center, r_inner, Color("#1D6E8A"))
	var reef_c: Vector2 = center + (Vector2(0.0, 224.0) - map_wc) * px_per_m
	canvas.draw_circle(reef_c, minf(r_inner - 2.0, 88.0 * px_per_m), Color("#2D8CA6"))

	# 2. South Harbor edge at North Rim + Two Seamless Sea Arteries
	var harb_p: PackedVector2Array = _rect_xz_to_screen_poly(-64.0, 64.0, 108.0, 127.0, map_wc, center, px_per_m)
	var harb_c: PackedVector2Array = _clip_poly_to_circle(harb_p, center, r_inner - 1.2)
	if harb_c.size() >= 3:
		canvas.draw_colored_polygon(harb_c, Color("#C6B28D"))
		_draw_poly_outline(canvas, harb_c, Color("#5E4831"), 1.0)

	var br_poly: PackedVector2Array = _segment_box_to_screen_poly(Vector2(-13.3, 126.3), Vector2(-4.0, 167.0), 6.2, map_wc, center, px_per_m)
	var br_c: PackedVector2Array = _clip_poly_to_circle(br_poly, center, r_inner - 1.2)
	if br_c.size() >= 3:
		canvas.draw_colored_polygon(br_c, Color("#EAE0C8"))
		_draw_poly_outline(canvas, br_c, Color("#6D5337"), 1.1)

	var sb_poly: PackedVector2Array = _segment_box_to_screen_poly(Vector2(32.5, 121.2), Vector2(35.0, 171.0), 6.6, map_wc, center, px_per_m)
	var sb_c: PackedVector2Array = _clip_poly_to_circle(sb_poly, center, r_inner - 1.2)
	if sb_c.size() >= 3:
		canvas.draw_colored_polygon(sb_c, Color("#E7CFA0"))
		_draw_poly_outline(canvas, sb_c, Color("#88673D"), 1.0)

	# 3. Zone S1: White-Sand Shipwreck Cove (`x=-46..46, z=166..214`)
	var s1_p: PackedVector2Array = _rect_xz_to_screen_poly(-46.0, 46.0, 166.0, 214.0, map_wc, center, px_per_m)
	var s1_c: PackedVector2Array = _clip_poly_to_circle(s1_p, center, r_inner - 1.2)
	if s1_c.size() >= 3:
		canvas.draw_colored_polygon(s1_c, Color("#EFE0B6"))
		_draw_poly_outline(canvas, s1_c, Color("#967A4F"), 1.1)

	# 4. Zone S2: Emerald Fishing Village & Sea-Overlook (`x=-88..-44, z=194..254`)
	var s2_p: PackedVector2Array = _rect_xz_to_screen_poly(-88.0, -44.0, 194.0, 254.0, map_wc, center, px_per_m)
	var s2_c: PackedVector2Array = _clip_poly_to_circle(s2_p, center, r_inner - 1.2)
	if s2_c.size() >= 3:
		canvas.draw_colored_polygon(s2_c, Color("#8EB876"))
		_draw_poly_outline(canvas, s2_c, Color("#4D6C3E"), 1.1)

	# 5. Zone S3: Coral Reef Cliff & Sea-God Lighthouse (`x=44..88, z=194..258`)
	var s3_p: PackedVector2Array = _rect_xz_to_screen_poly(44.0, 88.0, 194.0, 258.0, map_wc, center, px_per_m)
	var s3_c: PackedVector2Array = _clip_poly_to_circle(s3_p, center, r_inner - 1.2)
	if s3_c.size() >= 3:
		canvas.draw_colored_polygon(s3_c, Color("#DE9D76"))
		_draw_poly_outline(canvas, s3_c, Color("#7F4932"), 1.1)

	# 6. Causeway & Flanking Loop Paths into Zone S4
	for seg_d: Array in [
		[Vector2(0.0, 212.0), Vector2(0.0, 260.0), 10.5],
		[Vector2(-46.0, 242.0), Vector2(-22.0, 268.0), 6.0],
		[Vector2(46.0, 232.0), Vector2(22.0, 268.0), 6.0],
	]:
		var sp_p: PackedVector2Array = _segment_box_to_screen_poly(seg_d[0] as Vector2, seg_d[1] as Vector2, float(seg_d[2]), map_wc, center, px_per_m)
		var sp_c: PackedVector2Array = _clip_poly_to_circle(sp_p, center, r_inner - 1.2)
		if sp_c.size() >= 3:
			canvas.draw_colored_polygon(sp_c, Color("#E4D4B4"))
			_draw_poly_outline(canvas, sp_c, Color("#755B3D"), 0.9)

	# 7. Zone S4: Deep-Reef Tidal Sanctum Circular Boss Arena (`(0, 284), r=26.5`)
	var san_c: Vector2 = center + (Vector2(0.0, 284.0) - map_wc) * px_per_m
	var san_r: float = 26.5 * px_per_m
	if san_c.distance_to(center) - san_r <= r_inner:
		canvas.draw_circle(san_c, san_r, Color("#E8DAC0"))
		canvas.draw_arc(san_c, san_r, 0.0, TAU, 28, Color("#6C5236"), 1.3, true)
		canvas.draw_arc(san_c, san_r * 0.56, 0.0, TAU, 20, Color("#3AD7E8"), 1.1, true)

	# 8. Landmarks: Campfire (-15, 177.5), Lighthouse (+74, 247), Tidal Arch Boss (0, 284)
	var camp_pt: Vector2 = center + (Vector2(-15.0, 177.5) - map_wc) * px_per_m
	if camp_pt.distance_to(center) <= r_inner - 3.0:
		canvas.draw_circle(camp_pt, 3.2, Color("#4A2210"))
		canvas.draw_circle(camp_pt, 2.2, Color("#FF8826"))
		canvas.draw_circle(camp_pt, 1.0, Color("#FFE875"))

	var lh_pt: Vector2 = center + (Vector2(74.0, 247.0) - map_wc) * px_per_m
	if lh_pt.distance_to(center) <= r_inner - 3.0:
		_draw_star_marker(canvas, lh_pt, clampf(5.0 * px_per_m, 4.4, 6.8), Color("#FFF0A6"), Color("#7A3214"), Color("#FF9E3D"))

	var boss_pt: Vector2 = center + (Vector2(0.0, 284.0) - map_wc) * px_per_m
	if boss_pt.distance_to(center) <= r_inner - 3.0:
		_draw_star_marker(canvas, boss_pt, clampf(5.4 * px_per_m, 4.8, 7.2), Color("#6AF4FF"), Color("#18324B"), Color("#FFE169"))


# ---------------------------------------------------------------------------
# Diagnostics Gate Helper
# ---------------------------------------------------------------------------
func get_r38_hud_diagnostics() -> Dictionary:
	var d: Dictionary = get_r37_hud_diagnostics()
	d["south_bay_domain"] = (_player_pos.z >= R38_SOUTH_BAY_SWITCH_Z)
	d["south_bay_static_drawn"] = _south_bay_static_drawn
	var vis_banners: int = 0
	var vis_pills: int = 0
	var vis_buffs: int = 0
	for ext: Dictionary in _r38_party_exts:
		var sb: PanelContainer = ext.get("skill_banner", null) as PanelContainer
		if sb != null and sb.visible:
			vis_banners += 1
		var ph: HBoxContainer = ext.get("pills_hbox", null) as HBoxContainer
		if ph != null and ph.visible:
			for rp_v: Variant in (ext.get("r_pills", []) as Array):
				var rp_p: PanelContainer = (rp_v as Dictionary).get("panel", null) as PanelContainer
				if rp_p != null and rp_p.visible:
					vis_pills += 1
			for bp_v: Variant in (ext.get("b_pills", []) as Array):
				var bp_p: PanelContainer = (bp_v as Dictionary).get("panel", null) as PanelContainer
				if bp_p != null and bp_p.visible:
					vis_buffs += 1

	var syn_active_cnt: int = 0
	for sext: Dictionary in _r38_art_synergy_exts:
		if bool(sext.get("active", false)):
			syn_active_cnt += 1
	if _cmb_talent_syn_pill != null and _cmb_talent_syn_pill.visible:
		syn_active_cnt += 1

	var active_bubbles: int = 0
	for i: int in range(R38_ALLY_BUBBLE_START_IDX, _callout_pool.size()):
		if bool((_callout_pool[i] as Dictionary).get("active", false)):
			active_bubbles += 1

	# Also verify top-right audio mute button stays cleanly inside viewport bounds
	if _audio_mute_btn != null and _audio_mute_btn.visible:
		var vp: Vector2 = _get_viewport_size_safe()
		var bounds: Rect2 = Rect2(Vector2(-2.0, -2.0), vp + Vector2(4.0, 4.0))
		var mr: Rect2 = _audio_mute_btn.get_global_rect()
		if mr.position.x < bounds.position.x or mr.position.y < bounds.position.y or mr.end.x > bounds.end.x or mr.end.y > bounds.end.y:
			var offs: Array = d.get("offscreen_details", []) as Array
			offs.append("%s(%s)" % [_audio_mute_btn.name, str(mr)])
			d["offscreen_details"] = offs
			d["offscreen_controls"] = offs.size()

	d["r38_theme_active"] = (_theme is R38UITheme)
	d["party_card_upgrade_count"] = _r38_party_exts.size()
	d["visible_ally_banners"] = vis_banners
	d["readiness_pills_count"] = vis_pills
	d["buff_tags_count"] = vis_buffs
	d["ally_feed_visible"] = (_cmb_ally_feed_panel != null and _cmb_ally_feed_panel.visible)
	d["ally_feed_line_count"] = _r38_feed_line_count
	d["synergy_highlights_active"] = syn_active_cnt
	d["leash_banner_visible"] = (_cmb_leash_panel != null and _cmb_leash_panel.visible)
	d["retreat_button_visible"] = (_cmb_retreat_btn != null and _cmb_retreat_btn.visible)
	d["mute_button_visible"] = (_audio_mute_btn != null and _audio_mute_btn.visible)
	d["audio_muted"] = _audio_muted
	d["active_ally_skill_bubbles"] = active_bubbles
	return d
