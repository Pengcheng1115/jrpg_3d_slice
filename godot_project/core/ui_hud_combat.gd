extends RefCounted

## Seamless live Combat HUD for UIHud (R35..R38):
## - Top-center enemy plate, 3-stage combo track, weakness/stance, telegraph, leash strip, [Esc] retreat
## - Left-edge 3-segment Windbell Concert gauge & 3-hero cards w/ R38 aggro bar, skill banner, readiness/buff pills
## - Bottom-right positional banner, sculpted arc art cluster ([J/K/L/U]) w/ R38 synergy tags,
##   central circular Talent Art core ([I]), [F] guard & [Space] dodge pills, [5/6/7/8] combat items

const ART_KEY_LABELS: Array[String] = ["J", "K", "L", "U"]
const R38_MAX_READINESS_PILLS: int = 3
const R38_MAX_BUFF_PILLS: int = 2
const R38_BANNER_FADE_SEC: float = 0.15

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
		var bg_col: Color = Color(1.0, 0.945, 0.788, 0.97) if is_ready else Color(0.922, 0.878, 0.788, 0.97)
		draw_circle(c, rad, bg_col)
		if not is_ready:
			# Brushed muted celadon compass field so uncharged 0% medallion looks intentional & deep
			draw_circle(c, rad * 0.78, Color(0.824, 0.855, 0.820, 0.94))
			draw_arc(c, rad * 0.78, 0.0, TAU, 42, Color(0.60, 0.54, 0.42, 0.65), 1.3, true)
		draw_arc(c, rad - 2.0, 0.0, TAU, 48, Color(0.76, 0.69, 0.56, 0.94), 6.0, true)

		# Deepen center medallion socket behind the pale burst sword icon so 0% reads crisply
		var icon_center: Vector2 = Vector2(sz.x * 0.5, sz.y * 0.395)
		var icon_rad: float = rad * 0.44
		var socket_col: Color = Color(0.329, 0.227, 0.098, 0.96) if is_ready else Color(0.114, 0.275, 0.341, 0.96)
		var socket_rim: Color = Color(0.92, 0.74, 0.34, 0.98) if is_ready else Color(0.42, 0.66, 0.72, 0.94)
		draw_circle(icon_center, icon_rad, socket_col)
		draw_arc(icon_center, icon_rad, 0.0, TAU, 36, socket_rim, 1.8, true)

		var arc_col: Color = Color(0.224, 0.651, 0.722, 1.0)
		if is_ready:
			var glow: float = 0.5 + 0.5 * sin(pulse_t * 6.5)
			arc_col = Color("#D8AD5A").lerp(Color("#F4CE72"), glow * 0.65)
		elif wind_lit:
			arc_col = Color("#E0A832")

		if charge_ratio > 0.005:
			var span: float = TAU * clampf(charge_ratio, 0.0, 1.0)
			draw_arc(c, rad - 2.0, -PI * 0.5, -PI * 0.5 + span, 48, arc_col, 5.5, true)

		var rim_col: Color = Color("#D8AD5A") if (is_ready or wind_lit) else Color("#5EAAB6")
		draw_arc(c, rad, 0.0, TAU, 48, rim_col, 2.2 if (is_ready or wind_lit) else 1.6, true)


var hud: UIHud = null
var _sb_enemy_std: StyleBoxFlat = null
var _sb_enemy_gold: StyleBoxFlat = null
var _sb_combo_bar: StyleBoxFlat = null
var _sb_combo_idle: StyleBoxFlat = null
var _sb_cmb_st_break: StyleBoxFlat = null
var _sb_cmb_st_topple: StyleBoxFlat = null
var _sb_cmb_st_shatter: StyleBoxFlat = null
var _sb_enemy_elite: StyleBoxFlat = null
var _sb_enemy_aggro: StyleBoxFlat = null
var _sb_enemy_weakness: StyleBoxFlat = null
var _sb_enemy_prime: StyleBoxFlat = null
var _cmb_prime_pill: PanelContainer = null
var _lock_marker_mode: String = "head"


func _init(owner_hud: UIHud = null) -> void:
	hud = owner_hud


func _ensure_combat_slim_styles() -> void:
	if _sb_enemy_std != null:
		return
	_sb_enemy_std = UIHud._make_flat_box(UIHud.COL_PARCHMENT_BG, UIHud.COL_BORDER_CHAMPAGNE, 2, 10, 12.0, 2.5)
	_sb_enemy_std.shadow_color = Color(0.22, 0.16, 0.10, 0.14)
	_sb_enemy_std.shadow_size = 5
	_sb_enemy_std.shadow_offset = Vector2(0.0, 2.0)

	_sb_enemy_gold = UIHud._make_flat_box(UIHud.COL_PARCHMENT_ELEV, UIHud.COL_BORDER_GOLD, 2, 10, 12.0, 2.5)
	_sb_enemy_gold.shadow_color = Color(0.75, 0.56, 0.22, 0.18)
	_sb_enemy_gold.shadow_size = 5
	_sb_enemy_gold.shadow_offset = Vector2(0.0, 2.0)

	_sb_combo_bar = UIHud._make_flat_box(UIHud.COL_PARCHMENT_SUB, UIHud.COL_BORDER_CHAMPAGNE, 1, 8, 10.0, 1.5)
	_sb_combo_idle = UIHud._make_flat_box(UIHud.COL_TAG_PARCHMENT, UIHud.COL_BORDER_CHAMPAGNE, 1, 5, 7.0, 0.5)
	_sb_cmb_st_break = UIHud._make_flat_box(UIHud.COL_CELADON_FILL, UIHud.COL_CELADON_BORDER, 1, 5, 7.0, 0.5)
	_sb_cmb_st_topple = UIHud._make_flat_box(Color(0.992, 0.941, 0.816, 0.96), UIHud.COL_BORDER_GOLD, 1, 5, 7.0, 0.5)
	_sb_cmb_st_shatter = UIHud._make_flat_box(UIHud.COL_DANGER_CRIMSON_LIGHT, Color("#FFE09E"), 1, 5, 7.0, 0.5)
	_sb_enemy_elite = UIHud._make_flat_box(Color("#EBC36B"), Color("#FFF3BA"), 1, 5, 6.0, 0.5)
	_sb_enemy_aggro = UIHud._make_flat_box(Color(0.992, 0.941, 0.816, 0.96), UIHud.COL_BORDER_GOLD, 1, 5, 7.0, 0.5)
	_sb_enemy_weakness = UIHud._make_flat_box(UIHud.COL_CELADON_FILL, UIHud.COL_CELADON_BORDER, 1, 5, 7.0, 0.5)
	_sb_enemy_prime = UIHud._make_flat_box(Color(0.74, 0.22, 0.14, 0.96), Color(0.98, 0.80, 0.42, 0.96), 1, 5, 8.0, 0.5)


# ---------------------------------------------------------------------------
# Combat HUD Construction
# ---------------------------------------------------------------------------
func build_combat_hud() -> void:
	_ensure_combat_slim_styles()
	hud._r35_combat_root = Control.new()
	hud._r35_combat_root.name = "R35CombatHUD"
	hud._r35_combat_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud._r35_combat_root.visible = false
	hud._r35_combat_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._r35_combat_root.z_index = 2
	hud._root.add_child(hud._r35_combat_root)

	# 0. Projected 2D Target Lock Marker (D.5 combat clarity; auto-flanks tall Bosses)
	hud._sb_cmb_lock_marker = UIHud._make_flat_box(Color(0.992, 0.976, 0.933, 0.93), UIHud.COL_BORDER_GOLD, 2, 10, 10.0, 2.5)
	hud._sb_cmb_lock_marker.shadow_color = Color(0.18, 0.13, 0.08, 0.22)
	hud._sb_cmb_lock_marker.shadow_size = 4
	hud._cmb_lock_marker = PanelContainer.new()
	hud._cmb_lock_marker.name = "CombatTargetLockMarker"
	hud._cmb_lock_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._cmb_lock_marker.visible = false
	hud._cmb_lock_marker.z_index = 1
	hud._cmb_lock_marker.add_theme_stylebox_override("panel", hud._sb_cmb_lock_marker)
	hud._r35_combat_root.add_child(hud._cmb_lock_marker)

	hud._cmb_lock_lbl = Label.new()
	hud._cmb_lock_lbl.text = "▼ 锁定目标"
	hud._cmb_lock_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud._cmb_lock_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._cmb_lock_marker.add_child(hud._cmb_lock_lbl)

	# 1. Top-Center Slim Enemy Plate + Combo Track + Telegraph Bar
	hud._cmb_enemy_wrap = VBoxContainer.new()
	hud._cmb_enemy_wrap.name = "CombatEnemyPlateWrap"
	hud._cmb_enemy_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._r35_combat_root.add_child(hud._cmb_enemy_wrap)

	hud._cmb_enemy_card = PanelContainer.new()
	hud._cmb_enemy_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._cmb_enemy_card.add_theme_stylebox_override("panel", _sb_enemy_std)
	hud._cmb_enemy_wrap.add_child(hud._cmb_enemy_card)

	var ec_vb: VBoxContainer = VBoxContainer.new()
	ec_vb.name = "EnemyCardVBox"
	ec_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._cmb_enemy_card.add_child(ec_vb)

	var ec_top: HBoxContainer = HBoxContainer.new()
	ec_top.name = "EnemyHeaderRow"
	ec_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ec_vb.add_child(ec_top)

	hud._cmb_elite_pill = PanelContainer.new()
	hud._cmb_elite_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._cmb_elite_pill.visible = false
	hud._cmb_elite_pill.add_theme_stylebox_override("panel", _sb_enemy_elite)
	ec_top.add_child(hud._cmb_elite_pill)

	hud._cmb_elite_lbl = Label.new()
	hud._cmb_elite_lbl.text = "冠名精英"
	hud._cmb_elite_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._cmb_elite_pill.add_child(hud._cmb_elite_lbl)

	hud._cmb_enemy_name_lbl = Label.new()
	hud._cmb_enemy_name_lbl.text = "晨风灰鬃野狼"
	hud._cmb_enemy_name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ec_top.add_child(hud._cmb_enemy_name_lbl)

	hud._cmb_enemy_lv_lbl = Label.new()
	hud._cmb_enemy_lv_lbl.text = "Lv.4"
	hud._cmb_enemy_lv_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ec_top.add_child(hud._cmb_enemy_lv_lbl)

	var ec_sp: Control = Control.new()
	ec_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ec_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ec_top.add_child(ec_sp)

	hud._cmb_weakness_pill = PanelContainer.new()
	hud._cmb_weakness_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._cmb_weakness_pill.add_theme_stylebox_override("panel", _sb_enemy_weakness)
	ec_top.add_child(hud._cmb_weakness_pill)

	hud._cmb_weakness_lbl = Label.new()
	hud._cmb_weakness_lbl.text = "风系弱点"
	hud._cmb_weakness_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._cmb_weakness_pill.add_child(hud._cmb_weakness_lbl)

	hud._cmb_aggro_pill = PanelContainer.new()
	hud._cmb_aggro_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._cmb_aggro_pill.add_theme_stylebox_override("panel", _sb_enemy_aggro)
	ec_top.add_child(hud._cmb_aggro_pill)

	hud._cmb_aggro_lbl = Label.new()
	hud._cmb_aggro_lbl.text = "仇恨锁定：艾伦"
	hud._cmb_aggro_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._cmb_aggro_pill.add_child(hud._cmb_aggro_lbl)

	var ec_hp_hb: HBoxContainer = HBoxContainer.new()
	ec_hp_hb.name = "EnemyHpRow"
	ec_hp_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ec_vb.add_child(ec_hp_hb)

	hud._cmb_enemy_hp_bar = ProgressBar.new()
	hud._cmb_enemy_hp_bar.show_percentage = false
	hud._cmb_enemy_hp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud._cmb_enemy_hp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hud._cmb_enemy_hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._style_bar(hud._cmb_enemy_hp_bar, UIHud.COL_HP_TRACK_LIGHT, UIHud.COL_DANGER_CRIMSON_LIGHT, 4)
	hud._cmb_enemy_hp_bar.max_value = 680.0
	hud._cmb_enemy_hp_bar.value = 680.0
	ec_hp_hb.add_child(hud._cmb_enemy_hp_bar)

	hud._cmb_enemy_hp_lbl = Label.new()
	hud._cmb_enemy_hp_lbl.text = "680 / 680"
	hud._cmb_enemy_hp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hud._cmb_enemy_hp_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ec_hp_hb.add_child(hud._cmb_enemy_hp_lbl)

	hud._cmb_combo_panel = PanelContainer.new()
	hud._cmb_combo_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._cmb_combo_panel.add_theme_stylebox_override("panel", _sb_combo_bar)
	hud._cmb_enemy_wrap.add_child(hud._cmb_combo_panel)

	var cmb_vb: VBoxContainer = VBoxContainer.new()
	cmb_vb.name = "ComboTrackVBox"
	cmb_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._cmb_combo_panel.add_child(cmb_vb)

	var cmb_hb: HBoxContainer = HBoxContainer.new()
	cmb_hb.name = "ComboStagesRow"
	cmb_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cmb_vb.add_child(cmb_hb)

	hud._cmb_combo_pills.clear()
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
			hud._apply_lbl(arr_lbl, hud._font_ui, 12, UIHud.COL_INK_WALNUT_MUTED)
			cmb_hb.add_child(arr_lbl)
		var st_pill: PanelContainer = PanelContainer.new()
		st_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		st_pill.add_theme_stylebox_override("panel", _sb_combo_idle)
		cmb_hb.add_child(st_pill)
		var st_lbl: Label = Label.new()
		st_lbl.text = str(stages[si][1])
		st_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		st_pill.add_child(st_lbl)
		hud._cmb_combo_pills.append({
			"stage": str(stages[si][0]),
			"title": str(stages[si][1]),
			"pill": st_pill,
			"lbl": st_lbl,
		})

	var cmb_sp: Control = Control.new()
	cmb_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cmb_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cmb_hb.add_child(cmb_sp)

	hud._cmb_guard_stance_pill = PanelContainer.new()
	hud._cmb_guard_stance_pill.visible = false
	hud._cmb_guard_stance_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._cmb_guard_stance_pill.add_theme_stylebox_override("panel", hud._sb_stance_iron)
	cmb_hb.add_child(hud._cmb_guard_stance_pill)

	hud._cmb_guard_stance_lbl = Label.new()
	hud._cmb_guard_stance_lbl.text = "铁壁架势 · 绕背/破衡击碎"
	hud._cmb_guard_stance_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._cmb_guard_stance_pill.add_child(hud._cmb_guard_stance_lbl)

	hud._cmb_vuln_pill = PanelContainer.new()
	hud._cmb_vuln_pill.visible = false
	hud._cmb_vuln_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._cmb_vuln_pill.add_theme_stylebox_override("panel", hud._sb_vuln_coral)
	cmb_hb.add_child(hud._cmb_vuln_pill)

	hud._cmb_vuln_lbl = Label.new()
	hud._cmb_vuln_lbl.text = "破防易伤 +40%"
	hud._cmb_vuln_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._cmb_vuln_pill.add_child(hud._cmb_vuln_lbl)

	_cmb_prime_pill = PanelContainer.new()
	_cmb_prime_pill.visible = false
	_cmb_prime_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cmb_prime_pill.add_theme_stylebox_override("panel", _sb_enemy_prime)
	cmb_hb.add_child(_cmb_prime_pill)

	hud._cmb_prime_lbl = Label.new()
	hud._cmb_prime_lbl.text = ""
	hud._cmb_prime_lbl.visible = false
	hud._cmb_prime_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cmb_prime_pill.add_child(hud._cmb_prime_lbl)

	hud._cmb_combo_timer_bar = ProgressBar.new()
	hud._cmb_combo_timer_bar.show_percentage = false
	hud._cmb_combo_timer_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._style_bar(hud._cmb_combo_timer_bar, UIHud.COL_HP_TRACK_LIGHT, UIHud.COL_BREAK_CORAL_LIGHT, 2)
	hud._cmb_combo_timer_bar.max_value = 1.0
	hud._cmb_combo_timer_bar.value = 0.0
	cmb_vb.add_child(hud._cmb_combo_timer_bar)

	hud._cmb_telegraph_panel = PanelContainer.new()
	hud._cmb_telegraph_panel.visible = false
	hud._cmb_telegraph_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._cmb_telegraph_panel.add_theme_stylebox_override("panel", hud._sb_glass_danger)
	hud._cmb_enemy_wrap.add_child(hud._cmb_telegraph_panel)

	var tel_hb: HBoxContainer = HBoxContainer.new()
	tel_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._cmb_telegraph_panel.add_child(tel_hb)

	hud._cmb_telegraph_name_lbl = Label.new()
	hud._cmb_telegraph_name_lbl.text = "警戒 · 狂风扑袭"
	hud._cmb_telegraph_name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tel_hb.add_child(hud._cmb_telegraph_name_lbl)

	hud._cmb_telegraph_bar = ProgressBar.new()
	hud._cmb_telegraph_bar.show_percentage = false
	hud._cmb_telegraph_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud._cmb_telegraph_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hud._cmb_telegraph_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._style_bar(hud._cmb_telegraph_bar, Color(0.24, 0.08, 0.07, 0.92), Color("#FF9D3B"), 4, Color("#FFD768"))
	hud._cmb_telegraph_bar.max_value = 1.0
	hud._cmb_telegraph_bar.value = 0.0
	tel_hb.add_child(hud._cmb_telegraph_bar)

	hud._cmb_telegraph_hint_lbl = Label.new()
	hud._cmb_telegraph_hint_lbl.text = "[F]弹反 / [Space]闪避 / [破衡]打断"
	hud._cmb_telegraph_hint_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tel_hb.add_child(hud._cmb_telegraph_hint_lbl)

	# R38 Top-Center Leash Strip & [Esc] Retreat
	hud._cmb_leash_panel = PanelContainer.new()
	hud._cmb_leash_panel.name = "CombatLeashWarningStrip"
	hud._cmb_leash_panel.visible = false
	hud._cmb_leash_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._cmb_leash_panel.add_theme_stylebox_override("panel", hud._sb_r38_leash_panel)
	hud._cmb_enemy_wrap.add_child(hud._cmb_leash_panel)

	var lvb: VBoxContainer = VBoxContainer.new()
	lvb.name = "LeashVBox"
	lvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._cmb_leash_panel.add_child(lvb)

	var lhb: HBoxContainer = HBoxContainer.new()
	lhb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lvb.add_child(lhb)

	hud._cmb_leash_lbl = Label.new()
	hud._cmb_leash_lbl.text = "正在远离战场 · 继续移动将脱离战斗"
	hud._cmb_leash_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud._cmb_leash_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lhb.add_child(hud._cmb_leash_lbl)

	hud._cmb_leash_timer_lbl = Label.new()
	hud._cmb_leash_timer_lbl.text = "0.0 / 3.0s"
	hud._cmb_leash_timer_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hud._cmb_leash_timer_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lhb.add_child(hud._cmb_leash_timer_lbl)

	hud._cmb_leash_bar = ProgressBar.new()
	hud._cmb_leash_bar.show_percentage = false
	hud._cmb_leash_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._style_bar(hud._cmb_leash_bar, UIHud.COL_HP_TRACK_LIGHT, UIHud.COL_BREAK_CORAL_LIGHT, 3)
	hud._cmb_leash_bar.max_value = 1.0
	hud._cmb_leash_bar.value = 0.0
	lvb.add_child(hud._cmb_leash_bar)

	hud._cmb_retreat_btn = Button.new()
	hud._cmb_retreat_btn.name = "CombatRetreatButton"
	hud._cmb_retreat_btn.text = "[Esc] 撤退"
	hud._style_btn_glass(hud._cmb_retreat_btn, false)
	hud._cmb_retreat_btn.pressed.connect(func() -> void: hud.combat_retreat_clicked.emit())
	hud._r35_combat_root.add_child(hud._cmb_retreat_btn)

	# 2. Left Edge: 3-Segment Windbell Concert Gauge + 3-Hero Live Cards
	hud._cmb_left_vbox = VBoxContainer.new()
	hud._cmb_left_vbox.name = "CombatLeftSquadAndConcert"
	hud._cmb_left_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._r35_combat_root.add_child(hud._cmb_left_vbox)

	hud._cmb_concert_btn = Button.new()
	hud._cmb_concert_btn.name = "WindbellConcertGaugeBtn"
	hud._style_btn_glass(hud._cmb_concert_btn, false)
	hud._cmb_concert_btn.pressed.connect(func() -> void: hud.combat_concert_clicked.emit())
	hud._cmb_left_vbox.add_child(hud._cmb_concert_btn)

	var c_vb: VBoxContainer = VBoxContainer.new()
	c_vb.name = "ConcertInnerVBox"
	c_vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	c_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._cmb_concert_btn.add_child(c_vb)

	var c_top: HBoxContainer = HBoxContainer.new()
	c_top.name = "ConcertTopRow"
	c_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c_vb.add_child(c_top)

	hud._cmb_concert_icon = TextureRect.new()
	hud._cmb_concert_icon.texture = hud._theme.get_icon("ui_windbell")
	hud._cmb_concert_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hud._cmb_concert_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hud._cmb_concert_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hud._cmb_concert_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c_top.add_child(hud._cmb_concert_icon)

	hud._cmb_concert_title_lbl = Label.new()
	hud._cmb_concert_title_lbl.text = "风鸣协奏"
	hud._cmb_concert_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud._cmb_concert_title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c_top.add_child(hud._cmb_concert_title_lbl)

	hud._cmb_concert_val_lbl = Label.new()
	hud._cmb_concert_val_lbl.text = "0.0 / 3"
	hud._cmb_concert_val_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	hud._cmb_concert_val_lbl.size_flags_horizontal = Control.SIZE_SHRINK_END
	hud._cmb_concert_val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hud._cmb_concert_val_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c_top.add_child(hud._cmb_concert_val_lbl)

	var seg_hb: HBoxContainer = HBoxContainer.new()
	seg_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c_vb.add_child(seg_hb)

	hud._cmb_concert_segs.clear()
	for _si: int in range(3):
		var seg_bar: ProgressBar = ProgressBar.new()
		seg_bar.show_percentage = false
		seg_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		seg_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hud._style_bar(seg_bar, UIHud.COL_HP_TRACK_LIGHT, UIHud.COL_RESONANCE_TEAL_LIGHT, 4)
		seg_bar.max_value = 100.0
		seg_bar.value = 0.0
		seg_hb.add_child(seg_bar)
		hud._cmb_concert_segs.append(seg_bar)

	hud._cmb_concert_hint_lbl = Label.new()
	hud._cmb_concert_hint_lbl.text = "蓄满 3 格按 [Q] 晨风合奏"
	hud._cmb_concert_hint_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c_vb.add_child(hud._cmb_concert_hint_lbl)

	hud._cmb_party_vbox = VBoxContainer.new()
	hud._cmb_party_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._cmb_left_vbox.add_child(hud._cmb_party_vbox)

	hud._cmb_party_cards.clear()
	var def_ids: Array[String] = ["aren", "baron", "lina"]
	var def_names: Array[String] = ["艾伦", "巴隆", "莉娜"]
	var def_roles: Array[String] = ["attacker", "defender", "healer"]
	for pi: int in range(3):
		var pbtn: Button = Button.new()
		pbtn.name = "CombatHeroCard_%d" % pi
		hud._style_btn_glass(pbtn, pi == 0)
		var cap_p: int = pi
		pbtn.pressed.connect(func() -> void: on_combat_party_card_clicked(cap_p))
		hud._cmb_party_vbox.add_child(pbtn)

		var phb: HBoxContainer = HBoxContainer.new()
		phb.set_anchors_preset(Control.PRESET_FULL_RECT)
		phb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pbtn.add_child(phb)

		var port_box: Control = Control.new()
		port_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		phb.add_child(port_box)

		var port_tr: TextureRect = TextureRect.new()
		port_tr.texture = hud._theme.resolve_portrait(def_ids[pi])
		port_tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		port_tr.set_anchors_preset(Control.PRESET_FULL_RECT)
		port_tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		port_tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		port_tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		port_box.add_child(port_tr)

		var role_tr: TextureRect = TextureRect.new()
		role_tr.texture = hud._theme.resolve_role_icon(def_roles[pi])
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
		badge_pill.add_theme_stylebox_override("panel", hud._sb_keycap)
		row1.add_child(badge_pill)

		var badge_lbl: Label = Label.new()
		badge_lbl.text = "[%d]" % [pi + 1]
		badge_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge_pill.add_child(badge_lbl)

		var hp_bar: ProgressBar = ProgressBar.new()
		hp_bar.show_percentage = false
		hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hud._style_bar(hp_bar, UIHud.COL_HP_TRACK_LIGHT, UIHud.COL_HP_EMERALD_LIGHT, 4)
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

		hud._cmb_party_cards.append({
			"btn": pbtn, "hbox": phb, "port_box": port_box, "portrait": port_tr,
			"role_icon": role_tr, "name_lbl": nm_lbl, "badge_pill": badge_pill,
			"badge_lbl": badge_lbl, "hp_bar": hp_bar, "hp_lbl": hp_lbl, "tal_lbl": tal_lbl,
		})

	_build_r38_party_card_extensions()
	hud._mod_overlays.build_ally_feed()
	if hud._cmb_ally_feed_panel != null:
		hud._cmb_ally_feed_panel.visible = false

	# 3. Bottom-Right Positional Banner + Arc Art Cluster + Talent + Defense + Quickbar
	hud._cmb_pos_banner = PanelContainer.new()
	hud._cmb_pos_banner.name = "CombatPositionalBanner"
	hud._cmb_pos_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._cmb_pos_banner.add_theme_stylebox_override("panel", hud._sb_glass_std)
	hud._r35_combat_root.add_child(hud._cmb_pos_banner)

	hud._cmb_pos_lbl = Label.new()
	hud._cmb_pos_lbl.text = "正面交锋 · 绕至侧背增伤"
	hud._cmb_pos_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud._cmb_pos_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hud._cmb_pos_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._cmb_pos_banner.add_child(hud._cmb_pos_lbl)

	hud._cmb_art_cluster = Control.new()
	hud._cmb_art_cluster.name = "CombatArcArtCluster"
	hud._cmb_art_cluster.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud._cmb_art_cluster.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._r35_combat_root.add_child(hud._cmb_art_cluster)

	hud._cmb_art_cards.clear()
	for ai: int in range(4):
		var abtn: Button = Button.new()
		abtn.name = "CombatArtCard_%s" % ART_KEY_LABELS[ai]
		hud._style_btn_glass(abtn, false)
		var cap_a: int = ai
		abtn.pressed.connect(func() -> void: hud.combat_art_clicked.emit(cap_a))
		hud._cmb_art_cluster.add_child(abtn)

		var arc_c: Control = Control.new()
		arc_c.set_anchors_preset(Control.PRESET_FULL_RECT)
		arc_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		abtn.add_child(arc_c)

		var a_icon: TextureRect = TextureRect.new()
		a_icon.texture = hud._theme.get_icon("art_slash")
		a_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		a_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		a_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		arc_c.add_child(a_icon)

		var cd_fill: ColorRect = ColorRect.new()
		cd_fill.color = Color(0.16, 0.12, 0.09, 0.58)
		cd_fill.visible = false
		cd_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		arc_c.add_child(cd_fill)

		var cd_scrim: PanelContainer = PanelContainer.new()
		cd_scrim.visible = false
		cd_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cd_scrim.add_theme_stylebox_override("panel", UIHud._make_flat_box(Color(0.14, 0.10, 0.07, 0.90), UIHud.COL_BORDER_GOLD, 1, 6, 6.0, 2.0))
		arc_c.add_child(cd_scrim)

		var cd_lbl: Label = Label.new()
		cd_lbl.text = "0.0s"
		cd_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cd_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cd_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cd_scrim.add_child(cd_lbl)

		var key_pill: PanelContainer = PanelContainer.new()
		key_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		key_pill.add_theme_stylebox_override("panel", hud._sb_keycap)
		arc_c.add_child(key_pill)

		var key_lbl: Label = Label.new()
		key_lbl.text = ART_KEY_LABELS[ai]
		key_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		key_pill.add_child(key_lbl)

		var tag_pill: PanelContainer = PanelContainer.new()
		tag_pill.visible = false
		tag_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tag_pill.add_theme_stylebox_override("panel", hud._sb_tag_pos)
		arc_c.add_child(tag_pill)

		var tag_lbl: Label = Label.new()
		tag_lbl.text = ""
		tag_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tag_pill.add_child(tag_lbl)

		var wc_pill: PanelContainer = PanelContainer.new()
		wc_pill.visible = false
		wc_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		wc_pill.add_theme_stylebox_override("panel", UIHud._make_flat_box(Color("#EBC36B"), Color("#FFF4BF"), 1, 5, 5.0, 1.0))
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

		hud._cmb_art_cards.append({
			"btn": abtn, "root": arc_c, "icon": a_icon,
			"cd_fill": cd_fill, "cd_scrim": cd_scrim, "cd_lbl": cd_lbl,
			"key_pill": key_pill, "key_lbl": key_lbl,
			"tag_pill": tag_pill, "tag_lbl": tag_lbl,
			"wc_pill": wc_pill, "wc_lbl": wc_lbl,
			"name_lbl": name_lbl, "wind_lit": false,
		})

	# Central Circular Talent Art Core ([I])
	hud._cmb_talent_btn = Button.new()
	hud._cmb_talent_btn.name = "CombatTalentCoreBtn"
	hud._cmb_talent_btn.focus_mode = Control.FOCUS_NONE
	hud._cmb_talent_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var sb_empty: StyleBoxEmpty = StyleBoxEmpty.new()
	hud._cmb_talent_btn.add_theme_stylebox_override("normal", sb_empty)
	hud._cmb_talent_btn.add_theme_stylebox_override("hover", sb_empty)
	hud._cmb_talent_btn.add_theme_stylebox_override("pressed", sb_empty)
	hud._cmb_talent_btn.add_theme_stylebox_override("focus", sb_empty)
	hud._cmb_talent_btn.pressed.connect(func() -> void: hud.combat_art_clicked.emit(4))
	hud._cmb_art_cluster.add_child(hud._cmb_talent_btn)

	var tring: _R35TalentRingControl = _R35TalentRingControl.new()
	tring.set_anchors_preset(Control.PRESET_FULL_RECT)
	tring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._cmb_talent_btn.add_child(tring)
	hud._cmb_talent_ring = tring

	hud._cmb_talent_icon = TextureRect.new()
	hud._cmb_talent_icon.texture = hud._theme.get_icon("art_burst")
	hud._cmb_talent_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hud._cmb_talent_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hud._cmb_talent_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._cmb_talent_btn.add_child(hud._cmb_talent_icon)

	var t_key_pill: PanelContainer = PanelContainer.new()
	t_key_pill.name = "TalentKeyPill"
	t_key_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t_key_pill.add_theme_stylebox_override("panel", hud._sb_keycap)
	hud._cmb_talent_btn.add_child(t_key_pill)

	hud._cmb_talent_key_lbl = Label.new()
	hud._cmb_talent_key_lbl.text = "I"
	hud._cmb_talent_key_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t_key_pill.add_child(hud._cmb_talent_key_lbl)

	hud._cmb_talent_name_lbl = Label.new()
	hud._cmb_talent_name_lbl.text = "苍风绝鸣"
	hud._cmb_talent_name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud._cmb_talent_name_lbl.clip_text = true
	hud._cmb_talent_name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._cmb_talent_btn.add_child(hud._cmb_talent_name_lbl)

	hud._cmb_talent_pct_lbl = Label.new()
	hud._cmb_talent_pct_lbl.text = "0%"
	hud._cmb_talent_pct_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud._cmb_talent_pct_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._cmb_talent_btn.add_child(hud._cmb_talent_pct_lbl)

	_build_r38_art_synergy_highlights()

	var guard_parts: Dictionary = _create_defense_pill("CombatGuardPillBtn", "F", "格挡弹反", "格挡就绪", func() -> void: hud.combat_guard_clicked.emit())
	hud._cmb_guard_btn = guard_parts["btn"] as Button
	hud._cmb_guard_key_lbl = guard_parts["key_lbl"] as Label
	hud._cmb_guard_title_lbl = guard_parts["title_lbl"] as Label
	hud._cmb_guard_sub_lbl = guard_parts["sub_lbl"] as Label
	hud._cmb_guard_scrim = guard_parts["scrim"] as ColorRect

	var dodge_parts: Dictionary = _create_defense_pill("CombatDodgePillBtn", "Space", "闪避反击", "闪避就绪", func() -> void: hud.combat_dodge_clicked.emit())
	hud._cmb_dodge_btn = dodge_parts["btn"] as Button
	hud._cmb_dodge_key_lbl = dodge_parts["key_lbl"] as Label
	hud._cmb_dodge_title_lbl = dodge_parts["title_lbl"] as Label
	hud._cmb_dodge_sub_lbl = dodge_parts["sub_lbl"] as Label
	hud._cmb_dodge_scrim = dodge_parts["scrim"] as ColorRect

	hud._cmb_quick_panel = PanelContainer.new()
	hud._cmb_quick_panel.name = "CombatQuickItemsBar"
	hud._cmb_quick_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._cmb_quick_panel.add_theme_stylebox_override("panel", hud._sb_glass_std)
	hud._r35_combat_root.add_child(hud._cmb_quick_panel)

	var cq_hb: HBoxContainer = HBoxContainer.new()
	cq_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._cmb_quick_panel.add_child(cq_hb)

	hud._cmb_quick_slots.clear()
	for cqi: int in range(4):
		var cq_slot: Dictionary = hud._mod_explore.create_quick_item_slot_button(cqi, str(5 + cqi))
		cq_hb.add_child(cq_slot["btn"] as Button)
		hud._cmb_quick_slots.append(cq_slot)

	hud._mod_overlays.build_chain_overlay()


func _create_defense_pill(btn_name: String, key_text: String, title_text: String, sub_text: String, on_pressed: Callable) -> Dictionary:
	var btn: Button = Button.new()
	btn.name = btn_name
	hud._style_btn_glass(btn, false)
	btn.pressed.connect(on_pressed)
	hud._r35_combat_root.add_child(btn)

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
	key_pill.add_theme_stylebox_override("panel", hud._sb_keycap)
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
	scrim.color = Color(0.24, 0.19, 0.14, 0.44)
	scrim.visible = false
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(scrim)

	return {"btn": btn, "key_lbl": key_lbl, "title_lbl": title_lbl, "sub_lbl": sub_lbl, "scrim": scrim}


func _build_r38_party_card_extensions() -> void:
	hud._r38_party_exts.clear()
	if hud._cmb_party_vbox == null or hud._cmb_party_cards.is_empty():
		return

	for pi: int in range(hud._cmb_party_cards.size()):
		var pcard: Dictionary = hud._cmb_party_cards[pi]
		var pbtn: Button = pcard.get("btn", null) as Button
		var phb: HBoxContainer = pcard.get("hbox", null) as HBoxContainer
		var nm_lbl: Label = pcard.get("name_lbl", null) as Label
		var hp_bar: ProgressBar = pcard.get("hp_bar", null) as ProgressBar
		if pbtn == null or phb == null or nm_lbl == null or hp_bar == null:
			continue

		var row1: HBoxContainer = nm_lbl.get_parent() as HBoxContainer
		var pvb: VBoxContainer = hp_bar.get_parent() as VBoxContainer

		var decay_pill: PanelContainer = PanelContainer.new()
		decay_pill.name = "AggroDecayPill_%d" % pi
		decay_pill.visible = false
		decay_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		decay_pill.add_theme_stylebox_override("panel", hud._sb_r38_decay_pill)
		var decay_lbl: Label = Label.new()
		decay_lbl.text = "降仇"
		decay_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		decay_pill.add_child(decay_lbl)

		var taunt_pill: PanelContainer = PanelContainer.new()
		taunt_pill.name = "TauntLockPill_%d" % pi
		taunt_pill.visible = false
		taunt_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		taunt_pill.add_theme_stylebox_override("panel", hud._sb_r38_taunt_pill)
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
		aggro_bar.add_theme_stylebox_override("background", hud._sb_r38_aggro_track)
		aggro_bar.add_theme_stylebox_override("fill", hud._sb_r38_aggro_calm)
		aggro_row.add_child(aggro_bar)
		if pvb != null:
			pvb.add_child(aggro_row)

		var sub_wrap: VBoxContainer = VBoxContainer.new()
		sub_wrap.name = "CombatHeroSubRows_%d" % pi
		sub_wrap.clip_contents = true
		sub_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hud._cmb_party_vbox.add_child(sub_wrap)
		hud._cmb_party_vbox.move_child(sub_wrap, pbtn.get_index() + 1)

		var skill_banner: PanelContainer = PanelContainer.new()
		skill_banner.name = "AllySkillBanner_%d" % pi
		skill_banner.visible = false
		skill_banner.clip_contents = true
		skill_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		skill_banner.add_theme_stylebox_override("panel", hud._sb_r38_banner_map["default"] as StyleBoxFlat)
		sub_wrap.add_child(skill_banner)

		var skill_lbl: Label = Label.new()
		skill_lbl.text = ""
		skill_lbl.clip_text = true
		skill_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
		skill_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		skill_banner.add_child(skill_lbl)

		var pills_hbox: HBoxContainer = HBoxContainer.new()
		pills_hbox.name = "AllyTacticalPills_%d" % pi
		pills_hbox.visible = false
		pills_hbox.clip_contents = true
		pills_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sub_wrap.add_child(pills_hbox)

		var r_pills: Array[Dictionary] = []
		for ri: int in range(R38_MAX_READINESS_PILLS):
			var rp: PanelContainer = PanelContainer.new()
			rp.name = "ReadinessPill_%d_%d" % [pi, ri]
			rp.visible = false
			rp.mouse_filter = Control.MOUSE_FILTER_IGNORE
			rp.add_theme_stylebox_override("panel", hud._sb_r38_pill_cd)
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
			bp.add_theme_stylebox_override("panel", hud._sb_r38_pill_buff)
			var bl: Label = Label.new()
			bl.text = ""
			bl.autowrap_mode = TextServer.AUTOWRAP_OFF
			bl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			bp.add_child(bl)
			pills_hbox.add_child(bp)
			b_pills.append({"panel": bp, "lbl": bl, "_txt": ""})

		hud._r38_party_exts.append({
			"slot": pi, "pbtn": pbtn, "pvb": pvb, "row1": row1,
			"decay_pill": decay_pill, "decay_lbl": decay_lbl,
			"taunt_pill": taunt_pill, "taunt_lbl": taunt_lbl,
			"aggro_row": aggro_row, "aggro_lbl": aggro_lbl, "aggro_bar": aggro_bar,
			"sub_wrap": sub_wrap, "skill_banner": skill_banner, "skill_lbl": skill_lbl,
			"pills_hbox": pills_hbox, "r_pills": r_pills, "b_pills": b_pills,
			"_aggro_tier": -1, "_decay_vis": -1, "_taunt_str": "__init__",
			"_banner_vis": -1, "_banner_txt": "", "_banner_tone": "",
			"_pills_vis": -1, "_sub_vis": -1,
		})


func _build_r38_art_synergy_highlights() -> void:
	hud._r38_art_synergy_exts.clear()
	for ai: int in range(hud._cmb_art_cards.size()):
		var acard: Dictionary = hud._cmb_art_cards[ai]
		var arc_c: Control = acard.get("root", null) as Control
		if arc_c == null:
			continue

		var syn_glow: Panel = Panel.new()
		syn_glow.name = "ArtSynergyGlow_%d" % ai
		syn_glow.set_anchors_preset(Control.PRESET_FULL_RECT)
		syn_glow.visible = false
		syn_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		syn_glow.add_theme_stylebox_override("panel", hud._sb_r38_synergy_glow)
		arc_c.add_child(syn_glow)

		var syn_pill: PanelContainer = PanelContainer.new()
		syn_pill.name = "ArtSynergyTag_%d" % ai
		syn_pill.visible = false
		syn_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		syn_pill.add_theme_stylebox_override("panel", hud._sb_r38_synergy_pill)
		arc_c.add_child(syn_pill)

		var syn_lbl: Label = Label.new()
		syn_lbl.text = "连携!"
		syn_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
		syn_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		syn_pill.add_child(syn_lbl)

		hud._r38_art_synergy_exts.append({
			"idx": ai, "glow": syn_glow, "pill": syn_pill, "lbl": syn_lbl,
			"active": false, "_key": "__init__",
		})

	if hud._cmb_talent_btn != null:
		hud._cmb_talent_syn_pill = PanelContainer.new()
		hud._cmb_talent_syn_pill.name = "TalentSynergyTag"
		hud._cmb_talent_syn_pill.visible = false
		hud._cmb_talent_syn_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hud._cmb_talent_syn_pill.add_theme_stylebox_override("panel", hud._sb_r38_synergy_pill)
		hud._cmb_talent_btn.add_child(hud._cmb_talent_syn_pill)

		hud._cmb_talent_syn_lbl = Label.new()
		hud._cmb_talent_syn_lbl.text = "连携!"
		hud._cmb_talent_syn_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
		hud._cmb_talent_syn_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hud._cmb_talent_syn_pill.add_child(hud._cmb_talent_syn_lbl)


# ---------------------------------------------------------------------------
# Snapshot Updater (R35 + R36 Deferred Explore Sync + R38 Upgrades)
# ---------------------------------------------------------------------------
func update_combat_hud(snapshot: Dictionary, cam_3d: Camera3D = null) -> void:
	if snapshot.has("audio_muted"):
		hud._audio_muted = bool(snapshot.get("audio_muted", false))
	hud.sync_audio_mute_button()

	if cam_3d != null:
		hud._cam_3d_ref = cam_3d
	var was_in_combat: bool = hud._in_combat_hud
	var next_in_combat: bool = bool(snapshot.get("in_combat", false))
	var mode_switched: bool = (next_in_combat != hud._in_combat_hud)
	hud._in_combat_hud = next_in_combat
	hud._last_combat_snap = snapshot

	if mode_switched:
		hud._mod_overlays.clear_combat_callouts()
		if hud._in_combat_hud:
			hud._settings_open = false
			hud._mod_overlays.hide_battle_result_banner()
		hud._sync_component_visibility()
		hud._apply_layout()

	if not hud._in_combat_hud and hud._deferred_explore_refresh:
		hud._deferred_explore_refresh = false
		hud._mod_explore.refresh_explore_hud()

	var chain_now: bool = next_in_combat and bool(snapshot.get("chain_attack_active", false))
	if chain_now != hud._cinema_mode_active:
		hud._cinema_mode_active = chain_now
		hud._sync_component_visibility()
	if hud._cinema_mode_active and hud._cmb_telegraph_panel != null:
		hud._cmb_telegraph_panel.visible = false

	if not hud._in_combat_hud:
		clear_dynamic_state()
		return

	hud._ensure_theme()

	# 1. Enemy Plate & Projected Overhead Lock-On Marker
	var target: Dictionary = snapshot.get("target", {}) as Dictionary
	_update_target_lock_marker(target, snapshot)
	var is_unique: bool = bool(target.get("is_unique", false))
	var uniq_i: int = 1 if is_unique else 0
	if uniq_i != hud._prev_enemy_unique:
		hud._prev_enemy_unique = uniq_i
		if hud._cmb_enemy_card != null:
			hud._cmb_enemy_card.add_theme_stylebox_override("panel", _sb_enemy_gold if is_unique else _sb_enemy_std)
		if hud._cmb_elite_pill != null:
			hud._cmb_elite_pill.visible = is_unique

	var e_name: String = str(target.get("name_zh", "北郊魔物"))
	if e_name != hud._prev_enemy_name:
		hud._prev_enemy_name = e_name
		if hud._cmb_enemy_name_lbl != null:
			hud._cmb_enemy_name_lbl.text = e_name

	var e_lv: int = int(target.get("level", 1))
	if e_lv != hud._prev_enemy_lv:
		hud._prev_enemy_lv = e_lv
		if hud._cmb_enemy_lv_lbl != null:
			hud._cmb_enemy_lv_lbl.text = "Lv.%d" % e_lv

	var ag_raw: String = str(target.get("aggro_holder_name_zh", "艾伦"))
	var ag_id: String = str(target.get("aggro_holder_id", ag_raw))
	var ag_name: String = hud._resolve_hero_zh(ag_id, ag_raw) if not ag_raw.is_empty() else "未锁定"
	var ag_txt: String = "仇恨锁定：%s" % ag_name
	if ag_txt != hud._prev_aggro_txt:
		hud._prev_aggro_txt = ag_txt
		if hud._cmb_aggro_lbl != null:
			hud._cmb_aggro_lbl.text = ag_txt

	if hud._cmb_enemy_hp_bar != null and hud._cmb_enemy_hp_lbl != null:
		var e_hp: int = int(target.get("hp", 0))
		var e_max: int = maxi(1, int(target.get("max_hp", 1)))
		if e_hp != hud._prev_enemy_hp or e_max != hud._prev_enemy_mhp:
			hud._prev_enemy_hp = e_hp
			hud._prev_enemy_mhp = e_max
			hud._cmb_enemy_hp_bar.max_value = float(e_max)
			hud._cmb_enemy_hp_bar.value = clampf(float(e_hp), 0.0, float(e_max))
			hud._cmb_enemy_hp_lbl.text = "%d / %d" % [e_hp, e_max]

	# Combo Track & Weakness
	var c_stage: String = str(target.get("combo_stage", ""))
	var c_timer: float = float(target.get("combo_timer", 0.0))
	var c_max: float = maxf(0.1, float(target.get("combo_max_timer", 1.0)))
	var c_t_str: String = "%.1f" % c_timer if c_timer > 0.0 else ""
	if c_stage != hud._prev_combo_stage or c_t_str != hud._prev_combo_timer_str:
		hud._prev_combo_stage = c_stage
		hud._prev_combo_timer_str = c_t_str
		for cp: Dictionary in hud._cmb_combo_pills:
			var st_id: String = str(cp["stage"])
			var pill: PanelContainer = cp["pill"] as PanelContainer
			var lbl: Label = cp["lbl"] as Label
			var active_st: bool = (st_id == c_stage and c_timer > 0.0)
			var act_i: int = 1 if active_st else 0
			if int(cp.get("_active", -1)) != act_i:
				cp["_active"] = act_i
				if active_st:
					var sb_st: StyleBoxFlat = _sb_cmb_st_break if st_id == "break" else (_sb_cmb_st_topple if st_id == "topple" else _sb_cmb_st_shatter)
					var st_ink: Color = UIHud.COL_INK_ON_DEEP if st_id == "gale_shatter" else (UIHud.COL_CELADON_INK if st_id == "break" else UIHud.COL_INK_WALNUT)
					pill.add_theme_stylebox_override("panel", sb_st)
					lbl.add_theme_color_override("font_color", st_ink)
				else:
					pill.add_theme_stylebox_override("panel", _sb_combo_idle)
					lbl.add_theme_color_override("font_color", UIHud.COL_INK_WALNUT_MUTED)
			var next_cp_txt: String = ("%s %ss" % [str(cp["title"]), c_t_str]) if active_st else str(cp["title"])
			if str(cp.get("_txt", "")) != next_cp_txt:
				cp["_txt"] = next_cp_txt
				lbl.text = next_cp_txt

	if hud._cmb_combo_timer_bar != null:
		var next_cbar: float = clampf(c_timer / c_max, 0.0, 1.0) if not c_stage.is_empty() else 0.0
		if absf(next_cbar - hud._cmb_combo_timer_bar.value) >= 0.005:
			hud._cmb_combo_timer_bar.value = next_cbar

	var guard_stance_i: int = 1 if bool(target.get("guard_stance_active", false)) else 0
	if guard_stance_i != hud._prev_guard_stance:
		hud._prev_guard_stance = guard_stance_i
		if hud._cmb_guard_stance_pill != null:
			hud._cmb_guard_stance_pill.visible = (guard_stance_i == 1)

	var vuln_i: int = 1 if bool(target.get("vuln_active", false)) else 0
	if vuln_i != hud._prev_vuln_active:
		hud._prev_vuln_active = vuln_i
		if hud._cmb_vuln_pill != null:
			hud._cmb_vuln_pill.visible = (vuln_i == 1)

	if hud._cmb_weakness_lbl != null:
		var weak_txt: String = str(target.get("weakness_zh", "风系弱点"))
		if weak_txt != hud._prev_weakness_txt:
			hud._prev_weakness_txt = weak_txt
			hud._cmb_weakness_lbl.text = weak_txt

	var res_dict: Dictionary = snapshot.get("resonance", {}) as Dictionary
	var prime_elem: String = str(res_dict.get("active_prime", target.get("element_prime", "")))
	var last_burst: String = str(res_dict.get("last_burst_zh", ""))
	if hud._cmb_prime_lbl != null:
		var prime_txt: String = ""
		if not prime_elem.is_empty():
			prime_txt = "%s鸣蓄能" % str(ELEMENT_LABELS_ZH.get(prime_elem, "风"))
		elif not last_burst.is_empty():
			prime_txt = last_burst
		if prime_txt != hud._prev_prime_txt:
			hud._prev_prime_txt = prime_txt
			var show_prime: bool = not prime_txt.is_empty()
			if _cmb_prime_pill != null:
				_cmb_prime_pill.visible = show_prime
			hud._cmb_prime_lbl.visible = show_prime
			if show_prime:
				hud._cmb_prime_lbl.text = prime_txt
				hud._cmb_prime_lbl.add_theme_color_override("font_color", Color(1.0, 0.98, 0.93, 1.0))
				hud._cmb_prime_lbl.add_theme_color_override("font_outline_color", Color(0.16, 0.08, 0.04, 0.95))
				hud._cmb_prime_lbl.add_theme_constant_override("outline_size", 1)

	var tel_active: bool = bool(target.get("telegraph_active", false))
	var tel_i: int = 1 if tel_active else 0
	if hud._cmb_telegraph_panel != null:
		if tel_i != hud._prev_tel_active:
			hud._prev_tel_active = tel_i
			hud._cmb_telegraph_panel.visible = tel_active and (not hud._cinema_mode_active)
			if not tel_active:
				hud._cmb_telegraph_panel.modulate = Color.WHITE
		if tel_active and not hud._cinema_mode_active:
			var t_name: String = "警戒 · %s" % str(target.get("telegraph_name_zh", "强袭蓄力"))
			if t_name != hud._prev_tel_name:
				hud._prev_tel_name = t_name
				hud._cmb_telegraph_name_lbl.text = t_name
			var tel_prog: float = clampf(float(target.get("telegraph_progress", 0.0)), 0.0, 1.0)
			if absf(tel_prog - hud._cmb_telegraph_bar.value) >= 0.008:
				hud._cmb_telegraph_bar.value = tel_prog
			var t_hint: String = "[F]弹反 / [Space]闪避 / [破衡]打断"
			if t_hint != hud._prev_tel_hint:
				hud._prev_tel_hint = t_hint
				if hud._cmb_telegraph_hint_lbl != null:
					hud._cmb_telegraph_hint_lbl.text = t_hint

	# 2. Left Edge: Concert Gauge + Party Cards
	var gauge: float = clampf(float(snapshot.get("concert_gauge", 0.0)), 0.0, 300.0)
	var bars: int = int(snapshot.get("concert_bars", int(floor(gauge / 100.0))))
	var c_str: String = "%.1f / 3" % (gauge / 100.0)
	if c_str != hud._prev_concert_str:
		hud._prev_concert_str = c_str
		if hud._cmb_concert_val_lbl != null:
			hud._cmb_concert_val_lbl.text = c_str
	for si: int in range(hud._cmb_concert_segs.size()):
		var sbar: ProgressBar = hud._cmb_concert_segs[si]
		var seg_val: float = clampf(gauge - float(si) * 100.0, 0.0, 100.0)
		if absf(seg_val - sbar.value) >= 0.25 or (seg_val == 0.0 and sbar.value != 0.0) or (seg_val >= 99.9 and sbar.value < 99.9):
			sbar.value = seg_val
		var seg_state: int = 2 if bars >= 3 else (1 if seg_val >= 99.9 else 0)
		if seg_state != hud._cmb_concert_seg_states[si]:
			hud._cmb_concert_seg_states[si] = seg_state
			sbar.add_theme_stylebox_override("fill", hud._sb_bar_fill_gold if seg_state == 2 else (hud._sb_bar_fill_sky if seg_state == 1 else hud._sb_bar_fill_teal))

	var bars_bucket: int = 2 if bars >= 3 else (1 if bars >= 1 else 0)
	if bars_bucket != hud._prev_concert_bars_bucket:
		hud._prev_concert_bars_bucket = bars_bucket
		if hud._cmb_concert_btn != null:
			hud._cmb_concert_btn.add_theme_stylebox_override("normal", hud._sb_glass_gold if bars_bucket == 2 else hud._sb_btn_glass_norm)
		if hud._cmb_concert_hint_lbl != null:
			if bars_bucket == 2:
				hud._cmb_concert_hint_lbl.text = "[Q] 晨风合奏就绪！点击或按键发动"
				hud._cmb_concert_hint_lbl.add_theme_color_override("font_color", UIHud.COL_GOLD_INK_LIGHT)
			elif bars_bucket == 1:
				hud._cmb_concert_hint_lbl.text = "[Z/X] 消耗 1 格援护 / 拉起队友"
				hud._cmb_concert_hint_lbl.add_theme_color_override("font_color", UIHud.COL_CELADON_INK)
			else:
				hud._cmb_concert_hint_lbl.text = "普攻与接技积攒协奏共鸣"
				hud._cmb_concert_hint_lbl.add_theme_color_override("font_color", UIHud.COL_INK_WALNUT_MUTED)

	var party_arr: Array = snapshot.get("party", []) as Array
	for pi: int in range(hud._cmb_party_cards.size()):
		var pcard: Dictionary = hud._cmb_party_cards[pi]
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
				pbtn.add_theme_stylebox_override("normal", hud._sb_glass_danger)
				(pcard["name_lbl"] as Label).add_theme_color_override("font_color", UIHud.COL_INK_ON_DEEP)
				(pcard["hp_lbl"] as Label).add_theme_color_override("font_color", UIHud.COL_INK_ON_DEEP)
				(pcard["tal_lbl"] as Label).add_theme_color_override("font_color", Color("#FFE894"))
			else:
				if style_key == 2:
					pbtn.add_theme_stylebox_override("normal", hud._sb_party_aggro)
				elif style_key == 1:
					pbtn.add_theme_stylebox_override("normal", hud._sb_glass_gold)
				else:
					pbtn.add_theme_stylebox_override("normal", hud._sb_btn_glass_norm)
				(pcard["name_lbl"] as Label).add_theme_color_override("font_color", UIHud.COL_INK_WALNUT)
				(pcard["hp_lbl"] as Label).add_theme_color_override("font_color", UIHud.COL_INK_WALNUT)
				(pcard["tal_lbl"] as Label).add_theme_color_override("font_color", UIHud.COL_CELADON_INK)

		var role_str: String = str(pinfo.get("role", "attacker"))
		var p_name: String = hud._resolve_hero_zh(hid, str(pinfo.get("name_zh", hid)))
		var alive_i: int = 1 if alive else 0
		if str(pcard.get("_hid", "")) != hid or str(pcard.get("_role", "")) != role_str:
			pcard["_hid"] = hid
			pcard["_role"] = role_str
			(pcard["portrait"] as TextureRect).texture = hud._theme.resolve_portrait(hid)
			(pcard["role_icon"] as TextureRect).texture = hud._theme.resolve_role_icon(role_str)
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
				bpill.add_theme_stylebox_override("panel", hud._sb_glass_danger)
				blbl.add_theme_color_override("font_color", UIHud.COL_INK_ON_DEEP)
			elif badge_key == 3:
				blbl.text = "倒下"
				bpill.add_theme_stylebox_override("panel", hud._sb_glass_danger)
				blbl.add_theme_color_override("font_color", UIHud.COL_INK_ON_DEEP)
			elif badge_key == 2:
				blbl.text = "仇恨"
				bpill.add_theme_stylebox_override("panel", hud._sb_badge_aggro)
				blbl.add_theme_color_override("font_color", UIHud.COL_INK_ON_DEEP)
			elif badge_key == 1:
				blbl.text = "主控"
				bpill.add_theme_stylebox_override("panel", hud._sb_badge_leader)
				blbl.add_theme_color_override("font_color", UIHud.COL_INK_WALNUT)
			else:
				blbl.text = "[%d]" % [pi + 1]
				bpill.add_theme_stylebox_override("panel", hud._sb_keycap)
				blbl.add_theme_color_override("font_color", UIHud.COL_INK_WALNUT)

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

	# 3. Positional Banner & Bottom-Right Arc Arts
	var sector: String = str(snapshot.get("leader_sector", snapshot.get("player_sector", "front")))
	if sector != hud._prev_pos_sector:
		hud._prev_pos_sector = sector
		if hud._cmb_pos_banner != null and hud._cmb_pos_lbl != null:
			if sector == "rear":
				hud._cmb_pos_lbl.text = "◀ 背击方位有效 · 伤害 +35%"
				hud._cmb_pos_banner.add_theme_stylebox_override("panel", hud._sb_glass_gold)
				hud._cmb_pos_lbl.add_theme_color_override("font_color", UIHud.COL_GOLD_INK_LIGHT)
			elif sector == "flank":
				hud._cmb_pos_lbl.text = "◀ 侧击方位有效 · 伤害 +25%"
				hud._cmb_pos_banner.add_theme_stylebox_override("panel", hud._sb_tag_pos)
				hud._cmb_pos_lbl.add_theme_color_override("font_color", UIHud.COL_CELADON_INK)
			else:
				hud._cmb_pos_lbl.text = "正面交锋 · 移动绕至侧背可增伤"
				hud._cmb_pos_banner.add_theme_stylebox_override("panel", hud._sb_glass_std)
				hud._cmb_pos_lbl.add_theme_color_override("font_color", UIHud.COL_INK_WALNUT_MUTED)

	var l_arts: Array = snapshot.get("leader_arts", []) as Array
	for ai: int in range(hud._cmb_art_cards.size()):
		var acard: Dictionary = hud._cmb_art_cards[ai]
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
			var adef_full: Dictionary = hud._rpg_state.get_art_def(aid) if (hud._rpg_state != null and not aid.is_empty()) else ad
			(acard["icon"] as TextureRect).texture = hud._theme.resolve_art_icon(adef_full if not adef_full.is_empty() else ad)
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
			abtn.add_theme_stylebox_override("normal", hud._sb_glass_gold if wc_lit else hud._sb_btn_glass_norm)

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
				var tag_lbl: Label = acard["tag_lbl"] as Label
				tag_lbl.text = tag_txt
				if tag_style_mode == 2:
					tag_pill.add_theme_stylebox_override("panel", hud._sb_tag_pos)
					tag_lbl.add_theme_color_override("font_color", UIHud.COL_CELADON_INK)
				elif tag_style_mode == 1:
					tag_pill.add_theme_stylebox_override("panel", hud._sb_tag_combo)
					tag_lbl.add_theme_color_override("font_color", UIHud.COL_GOLD_INK_LIGHT)
				else:
					tag_pill.add_theme_stylebox_override("panel", hud._sb_keycap)
					tag_lbl.add_theme_color_override("font_color", UIHud.COL_INK_WALNUT)
				var s_card: float = abtn.size.x / 96.0 if abtn.size.x > 10.0 else 1.0
				tag_pill.reset_size()
				var t_sz: Vector2 = tag_pill.get_combined_minimum_size()
				tag_pill.position = Vector2(abtn.size.x - t_sz.x - 7.0 * s_card, 7.0 * s_card)

	if l_arts.size() >= 5 and l_arts[4] is Dictionary:
		var td: Dictionary = l_arts[4] as Dictionary
		var tid: String = str(td.get("art_id", ""))
		if tid != hud._prev_talent_aid:
			hud._prev_talent_aid = tid
			if hud._cmb_talent_icon != null:
				var tdef_full: Dictionary = hud._rpg_state.get_art_def(tid) if (hud._rpg_state != null and not tid.is_empty()) else td
				hud._cmb_talent_icon.texture = hud._theme.resolve_art_icon(tdef_full if not tdef_full.is_empty() else td)
		var t_name: String = str(td.get("name_zh", "苍风绝鸣"))
		if t_name != hud._prev_talent_name:
			hud._prev_talent_name = t_name
			if hud._cmb_talent_name_lbl != null:
				hud._cmb_talent_name_lbl.text = t_name
		var t_ready: bool = bool(td.get("ready", false))
		var t_rem: float = float(td.get("cd_remaining", 100.0))
		var t_pct: float = clampf(100.0 - t_rem, 0.0, 100.0)
		var t_pct_txt: String = "绝技就绪!" if t_ready else "%d%%" % int(round(t_pct))
		if t_pct_txt != hud._prev_talent_pct_txt:
			hud._prev_talent_pct_txt = t_pct_txt
			if hud._cmb_talent_pct_lbl != null:
				hud._cmb_talent_pct_lbl.text = t_pct_txt
		var tring: _R35TalentRingControl = hud._cmb_talent_ring as _R35TalentRingControl
		if tring != null:
			var t_ratio: float = t_pct / 100.0
			var tr_i: int = 1 if t_ready else 0
			var twc_i: int = 1 if bool(td.get("wind_cancel_lit", false)) else 0
			if absf(t_ratio - hud._prev_talent_ratio) >= 0.01 or tr_i != hud._prev_talent_ready or twc_i != hud._prev_talent_wc:
				hud._prev_talent_ratio = t_ratio
				hud._prev_talent_ready = tr_i
				hud._prev_talent_wc = twc_i
				tring.charge_ratio = t_ratio
				tring.is_ready = t_ready
				tring.wind_lit = (twc_i == 1)
				tring.queue_redraw()

	var normal_windup: bool = bool(target.get("normal_windup_active", false))
	var threat_active: bool = tel_active or normal_windup

	var guard_cd: float = float(snapshot.get("guard_cd", 0.0))
	var guard_active: bool = bool(snapshot.get("guard_active", false))
	var guard_ready: bool = bool(snapshot.get("guard_ready", guard_cd <= 0.05))
	var guard_gold_i: int = 1 if (guard_active or (threat_active and guard_ready)) else 0
	var guard_ready_i: int = 1 if (guard_ready or guard_active) else 0
	var guard_sub_txt: String = "格挡中!" if guard_active else (("%.1fs" % guard_cd) if not guard_ready else ("看招弹反!" if threat_active else "格挡就绪"))
	var guard_col_mode: int = 2 if guard_active else (0 if not guard_ready else (3 if threat_active else 1))
	_update_defense_pill_visual(
		hud._cmb_guard_btn, hud._cmb_guard_scrim, hud._cmb_guard_sub_lbl,
		guard_gold_i, guard_ready_i, guard_sub_txt, guard_col_mode,
		hud._prev_guard_gold, hud._prev_guard_ready, hud._prev_guard_sub, hud._prev_guard_sub_col_mode
	)
	hud._prev_guard_gold = guard_gold_i
	hud._prev_guard_ready = guard_ready_i
	hud._prev_guard_active = 1 if guard_active else 0
	hud._prev_guard_sub = guard_sub_txt
	hud._prev_guard_sub_col_mode = guard_col_mode

	var dodge_cd: float = float(snapshot.get("dodge_cd", 0.0))
	var dodge_ready: bool = bool(snapshot.get("dodge_ready", dodge_cd <= 0.05))
	var dodge_gold_i: int = 1 if (threat_active and dodge_ready) else 0
	var dodge_ready_i: int = 1 if dodge_ready else 0
	var dodge_sub_txt: String = ("%.1fs" % dodge_cd) if not dodge_ready else ("抓准时机反击！" if threat_active else "闪避就绪")
	var dodge_col_mode: int = 0 if not dodge_ready else (3 if threat_active else 1)
	_update_defense_pill_visual(
		hud._cmb_dodge_btn, hud._cmb_dodge_scrim, hud._cmb_dodge_sub_lbl,
		dodge_gold_i, dodge_ready_i, dodge_sub_txt, dodge_col_mode,
		hud._prev_dodge_gold, hud._prev_dodge_ready, hud._prev_dodge_sub, hud._prev_dodge_sub_col_mode
	)
	hud._prev_dodge_gold = dodge_gold_i
	hud._prev_dodge_ready = dodge_ready_i
	hud._prev_dodge_sub = dodge_sub_txt
	hud._prev_dodge_sub_col_mode = dodge_col_mode

	var q_snap_arr: Array = snapshot.get("quick_items", []) as Array
	var q_ids_live: Array[String] = []
	for q_entry_v: Variant in q_snap_arr:
		if q_entry_v is Dictionary:
			q_ids_live.append(str((q_entry_v as Dictionary).get("item_id", "")))
	if q_ids_live.is_empty() and hud._rpg_state != null:
		q_ids_live = hud._rpg_state.get_quick_items()
	hud._mod_explore.populate_quick_slots(hud._cmb_quick_slots, q_ids_live)

	var in_chain: bool = bool(snapshot.get("chain_attack_active", false))
	var in_chain_i: int = 1 if in_chain else 0
	if in_chain_i != hud._prev_in_chain:
		hud._prev_in_chain = in_chain_i
		for ctrl_hide: Control in [hud._cmb_pos_banner, hud._cmb_art_cluster, hud._cmb_guard_btn, hud._cmb_dodge_btn, hud._cmb_quick_panel]:
			if ctrl_hide != null:
				ctrl_hide.visible = not in_chain
		if hud._cmb_chain_overlay != null:
			hud._cmb_chain_overlay.visible = in_chain
	if in_chain and hud._cmb_chain_overlay != null:
		hud._mod_overlays.update_chain_attack_overlay(snapshot.get("chain_attack", {}) as Dictionary)

	# R38 Combat Extensions (redundant bottom-left ally action feed hidden; party cards carry status)
	_update_r38_party_extensions(snapshot)
	if hud._cmb_ally_feed_panel != null and hud._cmb_ally_feed_panel.visible:
		hud._cmb_ally_feed_panel.visible = false
	_update_r38_leash_warning(snapshot)
	_update_r38_art_synergy(snapshot)


func _update_defense_pill_visual(
	btn: Button, scrim: ColorRect, sub_lbl: Label,
	gold_i: int, ready_i: int, sub_txt: String, col_mode: int,
	prev_gold_i: int, prev_ready_i: int, prev_sub: String, prev_col_mode: int
) -> void:
	if gold_i != prev_gold_i and btn != null:
		btn.add_theme_stylebox_override("normal", hud._sb_glass_gold if gold_i == 1 else hud._sb_btn_glass_norm)
	if ready_i != prev_ready_i and scrim != null:
		scrim.visible = (ready_i == 0)
	if sub_txt != prev_sub and sub_lbl != null:
		sub_lbl.text = sub_txt
	if col_mode != prev_col_mode and sub_lbl != null:
		var col: Color = UIHud.COL_GOLD_INK_LIGHT
		if col_mode == 2:
			col = UIHud.COL_CELADON_INK
		elif col_mode == 3:
			col = UIHud.COL_DANGER_CRIMSON_LIGHT
		elif col_mode == 0:
			col = UIHud.COL_INK_WALNUT_MUTED
		sub_lbl.add_theme_color_override("font_color", col)


func _update_target_lock_marker(target: Dictionary, snapshot: Dictionary) -> void:
	if hud._cmb_lock_marker == null:
		return
	if not hud._in_combat_hud or hud._cinema_mode_active or bool(snapshot.get("in_chain_attack", false)) or bool(snapshot.get("cinema_active", false)):
		hud._cmb_lock_marker.visible = false
		return
	if hud._cam_3d_ref == null or not is_instance_valid(hud._cam_3d_ref):
		hud._cmb_lock_marker.visible = false
		return
	var wp_v: Variant = target.get("pos", null)
	if not (wp_v is Vector3):
		hud._cmb_lock_marker.visible = false
		return
	var epos: Vector3 = wp_v as Vector3
	var vis_h: float = maxf(1.25, float(target.get("visual_height", 1.85)))
	var is_boss_like: bool = vis_h >= 2.55 or bool(target.get("is_unique", false))
	var head_pt: Vector3 = Vector3(epos.x, epos.y + vis_h + 0.94, epos.z)
	var chest_pt: Vector3 = Vector3(epos.x, epos.y + vis_h * 0.60, epos.z)
	if hud._cam_3d_ref.is_position_behind(chest_pt):
		hud._cmb_lock_marker.visible = false
		return

	var vp: Vector2 = hud._get_viewport_size_safe()
	var s: float = hud._scale_factor(vp)
	var sp_chest: Vector2 = hud._cam_3d_ref.unproject_position(chest_pt)
	var head_behind: bool = hud._cam_3d_ref.is_position_behind(head_pt)
	var sp_head: Vector2 = sp_chest if head_behind else hud._cam_3d_ref.unproject_position(head_pt)

	var plate_x0: float = 460.0 * s
	var plate_x1: float = 1460.0 * s
	var plate_min_y: float = 96.0 * s
	if hud._cmb_enemy_wrap != null and hud._cmb_enemy_wrap.visible and hud._cmb_enemy_wrap.size.x > 10.0:
		plate_x0 = hud._cmb_enemy_wrap.position.x - 16.0 * s
		plate_x1 = hud._cmb_enemy_wrap.position.x + hud._cmb_enemy_wrap.size.x + 16.0 * s
		plate_min_y = hud._cmb_enemy_wrap.position.y + hud._cmb_enemy_wrap.size.y + 10.0 * s

	var cur_sz: Vector2 = hud._cmb_lock_marker.size
	var est_h: float = maxf(cur_sz.y, 28.0 * s)
	var est_w: float = maxf(cur_sz.x, 96.0 * s)
	var head_hits_plate: bool = head_behind or ((sp_head.x + est_w * 0.5) > plate_x0 and (sp_head.x - est_w * 0.5) < plate_x1 and (sp_head.y - est_h) < plate_min_y + 18.0 * s)

	var use_flank: bool = is_boss_like or head_hits_plate
	var px: float = 0.0
	var py: float = 0.0
	if use_flank:
		if sp_chest.x < -120.0 or sp_chest.x > vp.x + 120.0 or sp_chest.y < -120.0 or sp_chest.y > vp.y + 120.0:
			hud._cmb_lock_marker.visible = false
			return
		var flank_dx: float = clampf(vis_h * 34.0 * s, 96.0 * s, 165.0 * s)
		var place_right: bool = (sp_chest.x + flank_dx + est_w) <= (vp.x - 315.0 * s) or (sp_chest.x - flank_dx - est_w) < 270.0 * s
		var want_mode: String = "flank_r" if place_right else "flank_l"
		if _lock_marker_mode != want_mode and hud._cmb_lock_lbl != null:
			_lock_marker_mode = want_mode
			hud._cmb_lock_lbl.text = "◀ 锁定目标" if place_right else "锁定目标 ▶"
			hud._cmb_lock_marker.reset_size()
			hud._cmb_lock_marker.size = hud._cmb_lock_marker.get_combined_minimum_size()
		var msz: Vector2 = hud._cmb_lock_marker.size
		if msz.x < 10.0 or msz.y < 10.0:
			hud._cmb_lock_marker.reset_size()
			msz = hud._cmb_lock_marker.get_combined_minimum_size()
			hud._cmb_lock_marker.size = msz
		var raw_px: float = (sp_chest.x + flank_dx) if place_right else (sp_chest.x - flank_dx - msz.x)
		px = clampf(raw_px, 14.0 * s, maxf(14.0 * s, vp.x - msz.x - 14.0 * s))
		py = clampf(sp_chest.y - msz.y * 0.5, plate_min_y + 22.0 * s, maxf(plate_min_y + 22.0 * s, vp.y * 0.64 - msz.y))
	else:
		if sp_head.x < -80.0 or sp_head.x > vp.x + 80.0 or sp_head.y < -80.0 or sp_head.y > vp.y + 80.0:
			hud._cmb_lock_marker.visible = false
			return
		if _lock_marker_mode != "head" and hud._cmb_lock_lbl != null:
			_lock_marker_mode = "head"
			hud._cmb_lock_lbl.text = "▼ 锁定目标"
			hud._cmb_lock_marker.reset_size()
			hud._cmb_lock_marker.size = hud._cmb_lock_marker.get_combined_minimum_size()
		var msz: Vector2 = hud._cmb_lock_marker.size
		if msz.x < 10.0 or msz.y < 10.0:
			hud._cmb_lock_marker.reset_size()
			msz = hud._cmb_lock_marker.get_combined_minimum_size()
			hud._cmb_lock_marker.size = msz
		px = clampf(sp_head.x - msz.x * 0.5, 12.0 * s, maxf(12.0 * s, vp.x - msz.x - 12.0 * s))
		py = clampf(sp_head.y - msz.y, 10.0 * s, maxf(10.0 * s, vp.y - msz.y - 10.0 * s))
		if (px + msz.x) > plate_x0 and px < plate_x1:
			py = clampf(maxf(py, plate_min_y + 8.0 * s), 10.0 * s, maxf(10.0 * s, vp.y - msz.y - 10.0 * s))

	hud._cmb_lock_marker.position = Vector2(roundf(px), roundf(py))
	hud._cmb_lock_marker.visible = true


func clear_dynamic_state() -> void:
	if hud._cmb_lock_marker != null:
		hud._cmb_lock_marker.visible = false
	if hud._prev_leash_vis != 0:
		hud._prev_leash_vis = 0
		if hud._cmb_leash_panel != null:
			hud._cmb_leash_panel.visible = false
	if hud._r38_feed_line_count != 0:
		hud._r38_feed_line_count = 0
		hud._prev_feed_key = "__init__"
		if hud._cmb_ally_feed_panel != null:
			hud._cmb_ally_feed_panel.visible = false


func _update_r38_party_extensions(snapshot: Dictionary) -> void:
	var party_arr: Array = snapshot.get("party", []) as Array
	var max_aggro: float = 0.01
	for pv: Variant in party_arr:
		if pv is Dictionary:
			max_aggro = maxf(max_aggro, float((pv as Dictionary).get("aggro", 0.0)))

	var left_layout_dirty: bool = false
	for pi: int in range(hud._r38_party_exts.size()):
		var ext: Dictionary = hud._r38_party_exts[pi]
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

		var aggro_ratio: float = 0.0
		if alive:
			if pinfo.has("aggro_ratio"):
				aggro_ratio = clampf(float(pinfo.get("aggro_ratio", 0.0)), 0.0, 1.0)
			else:
				aggro_ratio = 1.0 if has_aggro else clampf(float(pinfo.get("aggro", 0.0)) / max_aggro, 0.0, 1.0)
		var abar: ProgressBar = ext["aggro_bar"] as ProgressBar
		if absf(aggro_ratio - abar.value) >= 0.015 or (aggro_ratio == 0.0 and abar.value != 0.0) or (aggro_ratio >= 0.995 and abar.value < 0.995):
			abar.value = aggro_ratio

		var tier: int = 2 if (has_aggro or aggro_ratio >= 0.90) else (1 if aggro_ratio >= 0.65 else 0)
		if int(ext.get("_aggro_tier", -1)) != tier:
			ext["_aggro_tier"] = tier
			abar.add_theme_stylebox_override("fill", hud._sb_r38_aggro_hot if tier == 2 else (hud._sb_r38_aggro_warn if tier == 1 else hud._sb_r38_aggro_calm))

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
			var b_tone: String = UIHud._resolve_skill_tone(str(la.get("element", "")), str(la.get("kind", "")), b_txt)
			if str(ext.get("_banner_tone", "")) != b_tone:
				ext["_banner_tone"] = b_tone
				sbanner.add_theme_stylebox_override("panel", hud._sb_r38_banner_map.get(b_tone, hud._sb_r38_banner_map["default"]) as StyleBoxFlat)
				var b_ink: Color = Color(0.20, 0.14, 0.09, 1.0) if (b_tone == "default" or b_tone == "white") else UIHud._tone_text_color(b_tone)
				(ext["skill_lbl"] as Label).add_theme_color_override("font_color", b_ink)
			if has_la_timer:
				var alpha: float = clampf(la_rem / R38_BANNER_FADE_SEC, 0.0, 1.0) if la_rem < R38_BANNER_FADE_SEC else 1.0
				if absf(sbanner.modulate.a - alpha) >= 0.02:
					sbanner.modulate.a = alpha
			elif sbanner.modulate.a < 0.99:
				sbanner.modulate.a = 1.0

		var any_pills: bool = _update_hero_pills(ext, pinfo, alive)
		var pv_i: int = 1 if any_pills else 0
		if int(ext.get("_pills_vis", -1)) != pv_i:
			ext["_pills_vis"] = pv_i
			(ext["pills_hbox"] as HBoxContainer).visible = any_pills
			left_layout_dirty = true

	if left_layout_dirty and hud._cmb_left_vbox != null:
		hud._cmb_left_vbox.reset_size()


func _update_hero_pills(ext: Dictionary, pinfo: Dictionary, alive: bool) -> bool:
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

	var raw_arts: Array = []
	for key_cand: String in ["tactical_readiness", "tactical_arts", "readiness_pills", "ready_pills", "arts_status", "arts"]:
		var av: Variant = pinfo.get(key_cand, null)
		if av is Array and not (av as Array).is_empty():
			raw_arts = av as Array
			break

	var r_cands: Array[Dictionary] = []
	if not raw_arts.is_empty():
		for item_v: Variant in raw_arts:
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
			r_cands.append({"txt": txt, "ready": is_ready, "tone": tone})
	elif hud._rpg_state != null:
		var hid: String = str(pinfo.get("hero_id", ""))
		var cds_v: Variant = pinfo.get("art_cds", [])
		var cds: Array = (cds_v as Array) if (cds_v is Array) else []
		var astate: Dictionary = hud._rpg_state.get_hero_arts_state(hid)
		var slots_arr: Array = astate.get("active_slots", []) as Array
		for si: int in range(slots_arr.size()):
			var aid: String = str(slots_arr[si])
			if aid.is_empty():
				continue
			var adef: Dictionary = hud._rpg_state.get_art_def(aid)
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
			r_cands.append({"txt": p_txt, "ready": ready_now, "tone": _resolve_pill_tone(combo_a, kind_a, tag_short)})

	var raw_buffs: Array = []
	for bk: String in ["active_buffs", "buffs"]:
		var bv: Variant = pinfo.get(bk, null)
		if bv is Array and not (bv as Array).is_empty():
			raw_buffs = bv as Array
			break

	var b_cands: Array[String] = _merge_paired_buff_tags(raw_buffs)

	# Cap inline pills strictly to 3 total per hero card; overflow shown with explicit buff labels
	var max_inline: int = 3
	var total_cands: int = r_cands.size() + b_cands.size()
	var keep_r: int = mini(r_pills.size(), r_cands.size())
	var keep_b: int = mini(b_pills.size(), b_cands.size())
	var overflow_tags: Array[String] = []
	if total_cands > max_inline:
		keep_r = mini(2 if b_cands.is_empty() else 1, mini(r_pills.size(), r_cands.size()))
		keep_b = mini(2 - keep_r, mini(maxi(0, b_pills.size() - 1), b_cands.size()))
		for oi: int in range(keep_b, b_cands.size()):
			overflow_tags.append(b_cands[oi])
	elif keep_r + keep_b > max_inline:
		keep_b = maxi(0, max_inline - keep_r)

	var used_r: int = 0
	for ri: int in range(keep_r):
		var rc: Dictionary = r_cands[ri]
		_apply_readiness_pill_slot(r_pills[ri] as Dictionary, str(rc["txt"]), bool(rc["ready"]), str(rc["tone"]))
		used_r += 1
		any_visible = true

	for rem_i: int in range(used_r, r_pills.size()):
		var rp_off: Dictionary = r_pills[rem_i] as Dictionary
		if str(rp_off.get("_key", "")) != "":
			rp_off["_key"] = ""
			(rp_off["panel"] as PanelContainer).visible = false

	var used_b: int = 0
	for bi: int in range(keep_b):
		var bp: Dictionary = b_pills[bi] as Dictionary
		var b_txt: String = b_cands[bi]
		var b_key: String = "b|%s" % b_txt
		if str(bp.get("_txt", "")) != b_key:
			bp["_txt"] = b_key
			(bp["panel"] as PanelContainer).add_theme_stylebox_override("panel", hud._sb_r38_pill_buff)
			(bp["lbl"] as Label).text = b_txt
			(bp["lbl"] as Label).add_theme_color_override("font_color", UIHud.COL_CELADON_INK)
			(bp["panel"] as PanelContainer).visible = true
		used_b += 1
		any_visible = true

	if not overflow_tags.is_empty() and used_b < b_pills.size():
		var ov_bp: Dictionary = b_pills[used_b] as Dictionary
		var ov_txt: String = _summarize_overflow_buffs(overflow_tags)
		var ov_key: String = "o|%s" % ov_txt
		if str(ov_bp.get("_txt", "")) != ov_key:
			ov_bp["_txt"] = ov_key
			(ov_bp["panel"] as PanelContainer).add_theme_stylebox_override("panel", hud._sb_r38_pill_tones["gold"] as StyleBoxFlat)
			(ov_bp["lbl"] as Label).text = ov_txt
			(ov_bp["lbl"] as Label).add_theme_color_override("font_color", UIHud.COL_GOLD_INK_LIGHT)
			(ov_bp["panel"] as PanelContainer).visible = true
		used_b += 1
		any_visible = true

	for rem_b: int in range(used_b, b_pills.size()):
		var bp_off: Dictionary = b_pills[rem_b] as Dictionary
		if str(bp_off.get("_txt", "")) != "":
			bp_off["_txt"] = ""
			(bp_off["panel"] as PanelContainer).visible = false

	return any_visible


static func _merge_paired_buff_tags(raw_buffs: Array) -> Array[String]:
	var tags: Array[String] = []
	for b_v: Variant in raw_buffs:
		var bt: String = _format_buff_tag(b_v)
		if not bt.is_empty():
			tags.append(bt)
	# Compact matching-percentage atk/def pair (e.g. "+21%攻" + "+21%防" -> "+21%攻防")
	var atk_pct_map: Dictionary = {}
	var def_pct_map: Dictionary = {}
	for ti: int in range(tags.size()):
		var t: String = tags[ti]
		if t.ends_with("攻") and t.contains("%"):
			atk_pct_map[t.substr(0, t.length() - 1)] = ti
		elif t.ends_with("防") and t.contains("%"):
			def_pct_map[t.substr(0, t.length() - 1)] = ti
	var skip_idx: Dictionary = {}
	var replace_idx: Dictionary = {}
	for pk: String in atk_pct_map.keys():
		if def_pct_map.has(pk):
			var ai: int = int(atk_pct_map[pk])
			var di: int = int(def_pct_map[pk])
			replace_idx[ai] = pk + "攻防"
			skip_idx[di] = true
	var out: Array[String] = []
	for ti: int in range(tags.size()):
		if skip_idx.has(ti):
			continue
		out.append(str(replace_idx.get(ti, tags[ti])))
	return out


static func _summarize_overflow_buffs(hidden_tags: Array[String]) -> String:
	var short_kinds: Array[String] = []
	for t: String in hidden_tags:
		var lbl: String = ""
		if t.contains("攻防"):
			lbl = "攻防↑"
		elif t.contains("攻"):
			lbl = "攻↑"
		elif t.contains("防"):
			lbl = "防↑"
		elif t.contains("护盾") or t.contains("盾"):
			lbl = "护盾"
		elif t.contains("速"):
			lbl = "速↑"
		elif t.contains("暴"):
			lbl = "暴↑"
		elif t.contains("回"):
			lbl = "缓回"
		elif t.contains("仇") or t.contains("嘲"):
			lbl = "锁仇"
		else:
			lbl = t
		if not lbl.is_empty() and not short_kinds.has(lbl):
			short_kinds.append(lbl)
	if short_kinds.is_empty():
		return "%d项强化" % hidden_tags.size()
	if short_kinds.size() == 1:
		return short_kinds[0] if hidden_tags.size() == 1 else ("%s+%d" % [short_kinds[0], hidden_tags.size()])
	var joined: String = "%s/%s" % [short_kinds[0], short_kinds[1]]
	if hidden_tags.size() > 2 and short_kinds.size() > 2:
		joined += "+"
	return joined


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
		panel.add_theme_stylebox_override("panel", hud._sb_r38_pill_tones.get(tone, hud._sb_r38_pill_tones["default"]) as StyleBoxFlat)
		var txt_col: Color = UIHud.COL_INK_WALNUT
		match tone:
			"break", "buff", "default":
				txt_col = UIHud.COL_CELADON_INK
			"taunt", "shatter":
				txt_col = Color("#8A2E14")
			"heal":
				txt_col = Color("#175237")
			"gold", "topple":
				txt_col = UIHud.COL_GOLD_INK_LIGHT
		lbl.add_theme_color_override("font_color", txt_col)
		lbl.add_theme_constant_override("outline_size", 0)
	else:
		panel.add_theme_stylebox_override("panel", hud._sb_r38_pill_cd)
		var cd_col: Color = Color("#9B4229") if tone == "taunt" else UIHud.COL_INK_WALNUT_MUTED
		lbl.add_theme_color_override("font_color", cd_col)
		lbl.add_theme_constant_override("outline_size", 0)


static func _format_buff_tag(entry: Variant) -> String:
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


func _update_r38_leash_warning(snapshot: Dictionary) -> void:
	if hud._cmb_leash_panel == null:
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
	var show_strip: bool = (warn or d_timer > 0.01) and (not hud._cinema_mode_active)
	var vis_i: int = 1 if show_strip else 0

	if vis_i != hud._prev_leash_vis:
		hud._prev_leash_vis = vis_i
		hud._cmb_leash_panel.modulate.a = 1.0 if show_strip else 0.0
		hud._cmb_leash_panel.visible = show_strip
		if not show_strip:
			hud._cmb_leash_panel.modulate = Color.WHITE
		if hud._cmb_enemy_wrap != null:
			hud._cmb_enemy_wrap.reset_size()
	elif show_strip and hud._cmb_leash_panel.modulate.a < 0.99:
		hud._cmb_leash_panel.modulate.a = 1.0

	if not show_strip:
		return

	var msg: String = str(leash.get("status_zh", leash.get("message_zh", ""))).strip_edges()
	if msg.is_empty():
		msg = "正在远离战场 · 继续移动将脱离战斗"
	if msg != hud._prev_leash_txt:
		hud._prev_leash_txt = msg
		if hud._cmb_leash_lbl != null:
			hud._cmb_leash_lbl.text = msg

	var ratio: float = clampf(d_timer / d_sec, 0.0, 1.0)
	if leash.has("progress"):
		ratio = maxf(ratio, clampf(float(leash.get("progress", 0.0)), 0.0, 1.0))
	if ratio <= 0.005 and leash.has("dist_m") and leash.has("radius_m"):
		var dm: float = float(leash.get("dist_m", 0.0))
		var rm: float = maxf(1.0, float(leash.get("radius_m", 22.0)))
		ratio = clampf((dm / rm - 0.80) / 0.20, 0.0, 1.0)
	if hud._cmb_leash_bar != null and absf(ratio - hud._cmb_leash_bar.value) >= 0.008:
		hud._cmb_leash_bar.value = ratio

	var tstr: String = ""
	if d_timer > 0.01:
		tstr = "%.1f / %.1fs" % [d_timer, d_sec]
	elif leash.has("dist_m") and leash.has("radius_m"):
		tstr = "%.0f / %.0fm" % [float(leash.get("dist_m", 0.0)), float(leash.get("radius_m", 22.0))]
	else:
		tstr = "0.0 / %.1fs" % d_sec
	if tstr != hud._prev_leash_tstr:
		hud._prev_leash_tstr = tstr
		if hud._cmb_leash_timer_lbl != null:
			hud._cmb_leash_timer_lbl.text = tstr


func _update_r38_art_synergy(snapshot: Dictionary) -> void:
	var l_arts: Array = snapshot.get("leader_arts", []) as Array
	var vp: Vector2 = hud._get_viewport_size_safe()
	var s: float = hud._scale_factor(vp)
	var art_w: float = roundf(92.0 * s)

	for ai: int in range(hud._r38_art_synergy_exts.size()):
		if ai >= hud._cmb_art_cards.size():
			break
		var sext: Dictionary = hud._r38_art_synergy_exts[ai]
		var acard: Dictionary = hud._cmb_art_cards[ai]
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
			reposition_art_synergy_pill(ai, art_w, s)
			abtn.add_theme_stylebox_override("normal", hud._sb_r38_art_synergy)
		else:
			sglow.modulate.a = 1.0
			spill.modulate = Color.WHITE
			abtn.add_theme_stylebox_override("normal", hud._sb_glass_gold if wc_lit else hud._sb_btn_glass_norm)

	if hud._cmb_talent_syn_pill != null and hud._cmb_talent_syn_lbl != null:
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
		if t_key != hud._prev_talent_syn_key:
			hud._prev_talent_syn_key = t_key
			hud._cmb_talent_syn_pill.visible = t_syn
			if t_syn:
				hud._cmb_talent_syn_lbl.text = t_tag
				hud._cmb_talent_syn_pill.reset_size()
				if hud._cmb_talent_btn != null:
					var tsmin: Vector2 = hud._cmb_talent_syn_pill.get_combined_minimum_size()
					hud._cmb_talent_syn_pill.position = Vector2((hud._cmb_talent_btn.size.x - tsmin.x) * 0.5, -tsmin.y - roundf(3.0 * s))


func on_combat_party_card_clicked(slot_idx: int) -> void:
	var party: Array = hud._last_combat_snap.get("party", []) as Array
	if slot_idx >= 0 and slot_idx < party.size() and party[slot_idx] is Dictionary:
		if not bool((party[slot_idx] as Dictionary).get("alive", true)):
			hud.combat_assist_clicked.emit(slot_idx)
			return
	hud.combat_leader_switch_clicked.emit(slot_idx)


func prewarm_r38_combat_glyphs() -> void:
	if hud._font_ui == null:
		return
	var s: float = hud._scale_factor(hud._get_viewport_size_safe())
	var sample_str: String = "仇恨降锁就绪破衡倾覆暴风终结弱点背击侧击暴击增益攻防↑护盾速缓回项强化释放撤退音效关防全回复护盾烈风斩星辉群愈震岳战吼连携接技超出警戒范围脱离战斗中主控艾伦巴隆莉娜米娅古钟神魔像赛菲尔南湾群岛珊瑚巨螯蟹潮汐星水母深礁海妖精深渊阿奎拉灯塔渔村沉船浅滩码头安全区海怪放弃追击赤礁裂螯剪脉冲碧涛三叉破浪海锚断海斩0123456789!%.·+/▶[]/s"
	for fs: int in [
		roundi(10.0 * s), roundi(10.5 * s), roundi(12.0 * s), roundi(12.5 * s), roundi(13.5 * s),
		roundi(16.5 * s), roundi(22.0 * s), roundi(26.0 * s), roundi(30.0 * s), roundi(38.0 * s),
	]:
		if fs > 4:
			hud._font_ui.get_string_size(sample_str, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)


# ---------------------------------------------------------------------------
# Responsive Combat Layout & Pulse Animation
# ---------------------------------------------------------------------------
func layout_combat(vp: Vector2, s: float, margin: float) -> void:
	if hud._r35_combat_root == null:
		return

	# 1. Top-Center Slim Enemy Plate + Leash Strip & Top-Right Retreat Pair
	var ew: float = roundf(600.0 * s)
	if hud._cmb_enemy_wrap != null:
		hud._cmb_enemy_wrap.add_theme_constant_override("separation", roundi(2.0 * s))
		var ec_vb: VBoxContainer = hud._cmb_enemy_card.get_node_or_null("EnemyCardVBox") as VBoxContainer
		if ec_vb != null:
			ec_vb.add_theme_constant_override("separation", roundi(2.0 * s))
		var ec_top: HBoxContainer = ec_vb.get_node_or_null("EnemyHeaderRow") as HBoxContainer if ec_vb != null else null
		if ec_top != null:
			ec_top.add_theme_constant_override("separation", roundi(6.0 * s))
		var cmb_vb: VBoxContainer = hud._cmb_combo_panel.get_node_or_null("ComboTrackVBox") as VBoxContainer if hud._cmb_combo_panel != null else null
		if cmb_vb != null:
			cmb_vb.add_theme_constant_override("separation", roundi(2.0 * s))
		var cmb_hb: HBoxContainer = cmb_vb.get_node_or_null("ComboStagesRow") as HBoxContainer if cmb_vb != null else null
		if cmb_hb != null:
			cmb_hb.add_theme_constant_override("separation", roundi(4.0 * s))
		hud._apply_lbl(hud._cmb_elite_lbl, hud._font_ui, roundi(11.0 * s), UIHud.COL_INK_WALNUT)
		hud._apply_lbl(hud._cmb_enemy_name_lbl, hud._font_ui, roundi(16.0 * s), UIHud.COL_INK_WALNUT)
		hud._apply_lbl(hud._cmb_enemy_lv_lbl, hud._font_num, roundi(13.5 * s), UIHud.COL_GOLD_INK_LIGHT)
		hud._apply_lbl(hud._cmb_aggro_lbl, hud._font_ui, roundi(11.5 * s), UIHud.COL_GOLD_INK_LIGHT)
		hud._cmb_enemy_hp_bar.custom_minimum_size = Vector2(0.0, roundf(8.5 * s))
		hud._apply_lbl(hud._cmb_enemy_hp_lbl, hud._font_num, roundi(12.5 * s), UIHud.COL_INK_WALNUT)
		hud._cmb_enemy_hp_lbl.custom_minimum_size = Vector2(96.0 * s, 0.0)
		hud._apply_lbl(hud._cmb_weakness_lbl, hud._font_ui, roundi(11.5 * s), UIHud.COL_CELADON_INK)
		hud._apply_lbl(hud._cmb_prime_lbl, hud._font_ui, roundi(11.5 * s), Color(1.0, 0.98, 0.93, 1.0), true)
		hud._cmb_prime_lbl.add_theme_color_override("font_outline_color", Color(0.16, 0.08, 0.04, 0.95))
		hud._cmb_prime_lbl.add_theme_constant_override("outline_size", 1)
		hud._apply_lbl(hud._cmb_guard_stance_lbl, hud._font_ui, roundi(11.0 * s), UIHud.COL_INK_WALNUT)
		hud._apply_lbl(hud._cmb_vuln_lbl, hud._font_ui, roundi(11.0 * s), UIHud.COL_INK_ON_DEEP)
		for cp: Dictionary in hud._cmb_combo_pills:
			hud._apply_lbl(cp["lbl"] as Label, hud._font_ui, roundi(11.5 * s), UIHud.COL_INK_WALNUT_MUTED)
			cp["_active"] = -1
		hud._cmb_combo_timer_bar.custom_minimum_size = Vector2(0.0, roundf(3.0 * s))
		hud._apply_lbl(hud._cmb_telegraph_name_lbl, hud._font_ui, roundi(13.0 * s), UIHud.COL_INK_ON_DEEP)
		hud._cmb_telegraph_bar.custom_minimum_size = Vector2(0.0, roundf(9.0 * s))
		hud._apply_lbl(hud._cmb_telegraph_hint_lbl, hud._font_ui, roundi(11.5 * s), Color("#FFF4C2"))

		if hud._cmb_leash_panel != null:
			var lvb: VBoxContainer = hud._cmb_leash_panel.get_node_or_null("LeashVBox") as VBoxContainer
			if lvb != null:
				lvb.add_theme_constant_override("separation", roundi(3.0 * s))
			hud._apply_lbl(hud._cmb_leash_lbl, hud._font_ui, roundi(12.5 * s), Color("#8A2E14"))
			hud._apply_lbl(hud._cmb_leash_timer_lbl, hud._font_ui, roundi(12.0 * s), UIHud.COL_INK_WALNUT)
			if hud._cmb_leash_bar != null:
				hud._cmb_leash_bar.custom_minimum_size = Vector2(0.0, roundf(5.0 * s))

		hud._cmb_enemy_wrap.custom_minimum_size = Vector2(ew, 0.0)
		hud._cmb_enemy_wrap.reset_size()
		var emin: Vector2 = hud._cmb_enemy_wrap.get_combined_minimum_size()
		hud._cmb_enemy_wrap.size = Vector2(ew, emin.y)
		hud._cmb_enemy_wrap.position = Vector2((vp.x - ew) * 0.5, roundf(8.0 * s))

	if hud._cmb_lock_marker != null and hud._cmb_lock_lbl != null:
		hud._apply_lbl(hud._cmb_lock_lbl, hud._font_ui, roundi(13.0 * s), UIHud.COL_INK_WALNUT)
		hud._cmb_lock_marker.reset_size()
		hud._cmb_lock_marker.size = hud._cmb_lock_marker.get_combined_minimum_size()

	if hud._cmb_retreat_btn != null:
		var rw: float = roundf(98.0 * s)
		var mute_h: float = hud._audio_mute_btn.size.y if (hud._audio_mute_btn != null and hud._audio_mute_btn.size.y > 10.0) else roundf(32.0 * s)
		var rh: float = mute_h
		hud._cmb_retreat_btn.add_theme_font_size_override("font_size", roundi(13.0 * s))
		hud._cmb_retreat_btn.custom_minimum_size = Vector2(rw, rh)
		hud._cmb_retreat_btn.size = Vector2(rw, rh)
		var mute_w: float = hud._audio_mute_btn.size.x if (hud._audio_mute_btn != null and hud._audio_mute_btn.size.x > 10.0) else roundf(108.0 * s)
		var mute_x: float = hud._audio_mute_btn.position.x if (hud._audio_mute_btn != null and hud._audio_mute_btn.position.x > vp.x * 0.5) else (vp.x - mute_w - margin)
		hud._cmb_retreat_btn.position = Vector2(mute_x - rw - roundf(8.0 * s), roundf(8.0 * s))

	# 2. Left Edge Concert Gauge + Slim Party Cards (sunlit vellum glass)
	if hud._cmb_left_vbox != null:
		var lw: float = roundf(242.0 * s)
		hud._cmb_left_vbox.add_theme_constant_override("separation", roundi(5.0 * s))
		hud._cmb_concert_btn.custom_minimum_size = Vector2(lw, roundf(66.0 * s))
		var c_vb_lay: VBoxContainer = hud._cmb_concert_btn.get_node_or_null("ConcertInnerVBox") as VBoxContainer
		if c_vb_lay != null:
			c_vb_lay.offset_left = roundf(10.0 * s)
			c_vb_lay.offset_right = -roundf(10.0 * s)
			c_vb_lay.offset_top = roundf(4.0 * s)
			c_vb_lay.offset_bottom = -roundf(4.0 * s)
			c_vb_lay.add_theme_constant_override("separation", roundi(2.5 * s))
		var c_top_lay: HBoxContainer = c_vb_lay.get_node_or_null("ConcertTopRow") as HBoxContainer if c_vb_lay != null else null
		if c_top_lay != null:
			c_top_lay.add_theme_constant_override("separation", roundi(5.0 * s))
		hud._cmb_concert_icon.custom_minimum_size = Vector2(20.0 * s, 20.0 * s)
		hud._apply_lbl(hud._cmb_concert_title_lbl, hud._font_ui, roundi(14.5 * s), UIHud.COL_INK_WALNUT)
		hud._apply_lbl(hud._cmb_concert_val_lbl, hud._font_num, roundi(14.5 * s), UIHud.COL_GOLD_INK_LIGHT)
		hud._apply_lbl(hud._cmb_concert_hint_lbl, hud._font_ui, roundi(11.5 * s), UIHud.COL_INK_WALNUT_MUTED)
		hud._prev_concert_bars_bucket = -1
		for sbar: ProgressBar in hud._cmb_concert_segs:
			sbar.custom_minimum_size = Vector2(0.0, roundf(8.0 * s))

		hud._cmb_party_vbox.add_theme_constant_override("separation", roundi(3.0 * s))
		var ch: float = roundf(74.0 * s)
		for pi: int in range(hud._cmb_party_cards.size()):
			var pcard: Dictionary = hud._cmb_party_cards[pi]
			var pbtn: Button = pcard["btn"] as Button
			pbtn.custom_minimum_size = Vector2(lw, ch)
			pcard["_style_key"] = -1
			pcard["_badge_key"] = -1
			var phb: HBoxContainer = pcard["hbox"] as HBoxContainer
			phb.add_theme_constant_override("separation", roundi(7.0 * s))
			phb.offset_left = 7.0 * s
			phb.offset_right = -7.0 * s
			phb.offset_top = 3.0 * s
			phb.offset_bottom = -3.0 * s
			var pbox: Control = pcard["port_box"] as Control
			pbox.custom_minimum_size = Vector2(42.0 * s, 42.0 * s)
			var ri: TextureRect = pcard["role_icon"] as TextureRect
			ri.size = Vector2(15.0 * s, 15.0 * s)
			ri.position = Vector2(28.0 * s, 29.0 * s)
			hud._apply_lbl(pcard["name_lbl"] as Label, hud._font_ui, roundi(14.0 * s), UIHud.COL_INK_WALNUT)
			hud._apply_lbl(pcard["badge_lbl"] as Label, hud._font_num, roundi(11.0 * s), UIHud.COL_INK_WALNUT)
			(pcard["hp_bar"] as ProgressBar).custom_minimum_size = Vector2(0.0, roundf(6.5 * s))
			hud._apply_lbl(pcard["hp_lbl"] as Label, hud._font_num, roundi(12.0 * s), UIHud.COL_INK_WALNUT)
			hud._apply_lbl(pcard["tal_lbl"] as Label, hud._font_num, roundi(11.0 * s), UIHud.COL_CELADON_INK)

			if pi < hud._r38_party_exts.size():
				var ext: Dictionary = hud._r38_party_exts[pi]
				var pvb: VBoxContainer = ext.get("pvb", null) as VBoxContainer
				if pvb != null:
					pvb.add_theme_constant_override("separation", roundi(1.5 * s))
				var row1: HBoxContainer = ext.get("row1", null) as HBoxContainer
				if row1 != null:
					row1.add_theme_constant_override("separation", roundi(4.0 * s))
				hud._apply_lbl(ext["decay_lbl"] as Label, hud._font_ui, roundi(10.0 * s), UIHud.COL_GOLD_INK_LIGHT)
				hud._apply_lbl(ext["taunt_lbl"] as Label, hud._font_ui, roundi(10.0 * s), UIHud.COL_INK_ON_DEEP)
				var arow: HBoxContainer = ext.get("aggro_row", null) as HBoxContainer
				if arow != null:
					arow.add_theme_constant_override("separation", roundi(4.0 * s))
				hud._apply_lbl(ext["aggro_lbl"] as Label, hud._font_ui, roundi(10.0 * s), UIHud.COL_INK_WALNUT_MUTED)
				(ext["aggro_bar"] as ProgressBar).custom_minimum_size = Vector2(0.0, maxf(5.0, roundf(5.5 * s)))
				var sw: VBoxContainer = ext["sub_wrap"] as VBoxContainer
				sw.add_theme_constant_override("separation", roundi(2.5 * s))
				sw.custom_minimum_size = Vector2(lw, 0.0)
				(ext["skill_banner"] as PanelContainer).custom_minimum_size = Vector2(lw, roundf(20.0 * s))
				var b_tone_cur: String = str(ext.get("_banner_tone", "default"))
				var b_ink_cur: Color = Color(0.20, 0.14, 0.09, 1.0) if (b_tone_cur == "default" or b_tone_cur == "white") else UIHud._tone_text_color(b_tone_cur)
				hud._apply_lbl(ext["skill_lbl"] as Label, hud._font_ui, roundi(11.5 * s), b_ink_cur)
				(ext["pills_hbox"] as HBoxContainer).add_theme_constant_override("separation", roundi(4.0 * s))
				for rp_v: Variant in (ext["r_pills"] as Array):
					var rp: Dictionary = rp_v as Dictionary
					var rl_rp: Label = rp["lbl"] as Label
					hud._apply_lbl(rl_rp, hud._font_ui, roundi(10.5 * s), UIHud.COL_INK_WALNUT)
					rp["_key"] = ""
				for bp_v: Variant in (ext["b_pills"] as Array):
					var bp: Dictionary = bp_v as Dictionary
					var bl_bp: Label = bp["lbl"] as Label
					hud._apply_lbl(bl_bp, hud._font_ui, roundi(10.5 * s), UIHud.COL_CELADON_INK)
					bp["_txt"] = ""

		hud._cmb_left_vbox.reset_size()
		var lmin: Vector2 = hud._cmb_left_vbox.get_combined_minimum_size()
		hud._cmb_left_vbox.size = Vector2(maxf(lw, lmin.x), lmin.y)
		hud._cmb_left_vbox.position = Vector2(margin, roundf(12.0 * s))

	if hud._cmb_ally_feed_panel != null:
		hud._cmb_ally_feed_panel.visible = false

	# 3. Bottom-Right Positional Banner + Arc Art Cluster + Defense + Quickbar
	if hud._cmb_pos_banner != null and hud._cmb_pos_lbl != null:
		hud._apply_lbl(hud._cmb_pos_lbl, hud._font_ui, roundi(13.5 * s), UIHud.COL_INK_WALNUT_MUTED)
		var pb_w: float = roundf(274.0 * s)
		var pb_h: float = roundf(30.0 * s)
		hud._cmb_pos_banner.size = Vector2(pb_w, pb_h)
		hud._cmb_pos_banner.position = Vector2(vp.x - pb_w - margin, vp.y - roundf(402.0 * s))
		hud._prev_pos_sector = "__init__"

	var art_w: float = roundf(96.0 * s)
	var art_h: float = roundf(100.0 * s)
	var art_offsets: Array[Vector2] = [
		Vector2(-224.0 * s, -326.0 * s),
		Vector2(-302.0 * s, -214.0 * s),
		Vector2(-264.0 * s, -100.0 * s),
		Vector2(-118.0 * s, -352.0 * s),
	]
	for ai: int in range(hud._cmb_art_cards.size()):
		var acard: Dictionary = hud._cmb_art_cards[ai]
		var abtn: Button = acard["btn"] as Button
		var cur_h: float = roundf(92.0 * s) if ai == 2 else art_h
		abtn.size = Vector2(art_w, cur_h)
		abtn.position = vp + art_offsets[ai]

		var ic: TextureRect = acard["icon"] as TextureRect
		var ic_sz: float = roundf(40.0 * s)
		ic.size = Vector2(ic_sz, ic_sz)
		ic.position = Vector2((art_w - ic_sz) * 0.5, roundf(28.0 * s))

		var kp: PanelContainer = acard["key_pill"] as PanelContainer
		hud._apply_lbl(acard["key_lbl"] as Label, hud._font_num, roundi(12.5 * s), UIHud.COL_INK_WALNUT)
		kp.reset_size()
		kp.position = Vector2(7.0 * s, 7.0 * s)

		var tp: PanelContainer = acard["tag_pill"] as PanelContainer
		hud._apply_lbl(acard["tag_lbl"] as Label, hud._font_ui, roundi(10.5 * s), UIHud.COL_CELADON_INK)
		tp.reset_size()
		tp.position = Vector2(art_w - tp.get_combined_minimum_size().x - 7.0 * s, 7.0 * s)
		acard["_tag_key"] = "__init__"

		var wcp: PanelContainer = acard["wc_pill"] as PanelContainer
		hud._apply_lbl(acard["wc_lbl"] as Label, hud._font_ui, roundi(10.5 * s), UIHud.COL_INK_WALNUT)
		wcp.reset_size()
		var wc_min: Vector2 = wcp.get_combined_minimum_size()
		wcp.position = Vector2((art_w - wc_min.x) * 0.5, roundf(-wc_min.y * 0.6 - 7.0 * s))

		var nl: Label = acard["name_lbl"] as Label
		hud._apply_lbl(nl, hud._font_ui, roundi(12.0 * s), UIHud.COL_INK_WALNUT)
		nl.position = Vector2(5.0 * s, cur_h - roundf(23.0 * s))
		nl.size = Vector2(art_w - 10.0 * s, roundf(18.0 * s))

		var cds: PanelContainer = acard["cd_scrim"] as PanelContainer
		hud._apply_lbl(acard["cd_lbl"] as Label, hud._font_num_extra_r35, roundi(16.0 * s), UIHud.COL_INK_ON_DEEP)
		cds.reset_size()
		var cds_min: Vector2 = cds.get_combined_minimum_size()
		cds.position = Vector2((art_w - cds_min.x) * 0.5, (cur_h - cds_min.y) * 0.5 - 4.0 * s)

	for ai: int in range(hud._r38_art_synergy_exts.size()):
		hud._apply_lbl((hud._r38_art_synergy_exts[ai] as Dictionary)["lbl"] as Label, hud._font_ui, roundi(10.5 * s), UIHud.COL_INK_WALNUT)
		reposition_art_synergy_pill(ai, art_w, s)

	if hud._cmb_talent_btn != null:
		var tsz: float = roundf(114.0 * s)
		hud._cmb_talent_btn.size = Vector2(tsz, tsz)
		hud._cmb_talent_btn.position = vp + Vector2(-146.0 * s, -174.0 * s)
		if hud._cmb_talent_ring != null:
			hud._cmb_talent_ring.queue_redraw()
		if hud._cmb_talent_icon != null:
			var ti_sz: float = roundf(34.0 * s)
			hud._cmb_talent_icon.size = Vector2(ti_sz, ti_sz)
			hud._cmb_talent_icon.position = Vector2((tsz - ti_sz) * 0.5, roundf(30.0 * s))
		var tkp: PanelContainer = hud._cmb_talent_btn.get_node_or_null("TalentKeyPill") as PanelContainer
		if tkp != null:
			hud._apply_lbl(hud._cmb_talent_key_lbl, hud._font_num, roundi(12.5 * s), UIHud.COL_INK_WALNUT)
			tkp.reset_size()
			tkp.position = Vector2((tsz - tkp.get_combined_minimum_size().x) * 0.5, roundf(7.0 * s))
		if hud._cmb_talent_name_lbl != null:
			hud._apply_lbl(hud._cmb_talent_name_lbl, hud._font_ui, roundi(11.0 * s), UIHud.COL_INK_WALNUT)
			hud._cmb_talent_name_lbl.position = Vector2(10.0 * s, tsz - roundf(45.0 * s))
			hud._cmb_talent_name_lbl.size = Vector2(tsz - 20.0 * s, roundf(17.0 * s))
		if hud._cmb_talent_pct_lbl != null:
			hud._apply_lbl(hud._cmb_talent_pct_lbl, hud._font_num, roundi(12.5 * s), UIHud.COL_GOLD_INK_LIGHT)
			hud._cmb_talent_pct_lbl.position = Vector2(12.0 * s, tsz - roundf(26.0 * s))
			hud._cmb_talent_pct_lbl.size = Vector2(tsz - 24.0 * s, roundf(17.0 * s))
		if hud._cmb_talent_syn_pill != null and hud._cmb_talent_syn_lbl != null:
			hud._apply_lbl(hud._cmb_talent_syn_lbl, hud._font_ui, roundi(10.5 * s), UIHud.COL_INK_WALNUT)
			hud._cmb_talent_syn_pill.reset_size()
			var tsmin: Vector2 = hud._cmb_talent_syn_pill.get_combined_minimum_size()
			hud._cmb_talent_syn_pill.position = Vector2((tsz - tsmin.x) * 0.5, -tsmin.y - roundf(3.0 * s))

	var cq_w: float = roundf(328.0 * s)
	var cq_h: float = roundf(74.0 * s)
	var cq_x: float = vp.x - roundf(332.0 * s) - cq_w
	var cq_y: float = vp.y - cq_h - margin
	if hud._cmb_quick_panel != null:
		hud._mod_explore.layout_quick_slot_list(hud._cmb_quick_slots, 72.0 * s, 58.0 * s, s)
		hud._cmb_quick_panel.reset_size()
		var qmin: Vector2 = hud._cmb_quick_panel.get_combined_minimum_size()
		hud._cmb_quick_panel.size = Vector2(qmin.x, qmin.y)
		cq_x = vp.x - roundf(332.0 * s) - qmin.x
		cq_y = vp.y - qmin.y - margin
		hud._cmb_quick_panel.position = Vector2(cq_x, cq_y)

	var dh: float = hud._cmb_quick_panel.size.y if hud._cmb_quick_panel != null else cq_h
	var dgap: float = roundf(10.0 * s)
	var dw: float = roundf(152.0 * s)
	var gw: float = roundf(146.0 * s)
	if hud._cmb_dodge_btn != null:
		_layout_defense_pill(hud._cmb_dodge_btn, hud._cmb_dodge_key_lbl, hud._cmb_dodge_title_lbl, hud._cmb_dodge_sub_lbl, dw, dh, s)
		hud._cmb_dodge_btn.position = Vector2(cq_x - dw - dgap, cq_y)
		hud._prev_dodge_sub_col_mode = -1
	if hud._cmb_guard_btn != null:
		_layout_defense_pill(hud._cmb_guard_btn, hud._cmb_guard_key_lbl, hud._cmb_guard_title_lbl, hud._cmb_guard_sub_lbl, gw, dh, s)
		var dodge_left: float = hud._cmb_dodge_btn.position.x if hud._cmb_dodge_btn != null else cq_x
		hud._cmb_guard_btn.position = Vector2(dodge_left - gw - dgap, cq_y)
		hud._prev_guard_sub_col_mode = -1

	if hud._cmb_chain_overlay != null:
		var cpw: float = roundf(680.0 * s)
		var cph: float = roundf(154.0 * s)
		hud._cmb_chain_portrait.custom_minimum_size = Vector2(86.0 * s, 86.0 * s)
		hud._apply_lbl(hud._cmb_chain_actor_lbl, hud._font_ui, roundi(15.0 * s), UIHud.COL_INK_WALNUT)
		hud._apply_lbl(hud._cmb_chain_step_lbl, hud._font_num, roundi(13.0 * s), UIHud.COL_GOLD_INK_LIGHT)
		for bdict: Dictionary in hud._cmb_chain_art_btns:
			(bdict["btn"] as Button).custom_minimum_size = Vector2(124.0 * s, 126.0 * s)
			hud._apply_lbl(bdict["key_lbl"] as Label, hud._font_num, roundi(13.0 * s), UIHud.COL_GOLD_INK_LIGHT)
			(bdict["icon"] as TextureRect).custom_minimum_size = Vector2(46.0 * s, 46.0 * s)
			hud._apply_lbl(bdict["name_lbl"] as Label, hud._font_ui, roundi(13.5 * s), UIHud.COL_INK_WALNUT)
			hud._apply_lbl(bdict["tag_lbl"] as Label, hud._font_ui, roundi(11.5 * s), UIHud.COL_CELADON_INK)
		hud._cmb_chain_picker_panel.size = Vector2(cpw, cph)
		hud._cmb_chain_picker_panel.position = Vector2((vp.x - cpw) * 0.5, vp.y - cph - roundf(28.0 * s))

		# R36 Chain progress bar sits cleanly above picker so upper-mid Cut-in stays unobstructed
		var ctw: float = roundf(680.0 * s)
		hud._apply_lbl(hud._cmb_chain_title_lbl, hud._font_ui, roundi(20.0 * s), UIHud.COL_GOLD_INK_LIGHT)
		for mp: Dictionary in hud._cmb_chain_mult_pills:
			hud._apply_lbl(mp["lbl"] as Label, hud._font_num, roundi(15.5 * s), UIHud.COL_INK_WALNUT_MUTED)
			mp["_state"] = -1
		hud._apply_lbl(hud._cmb_chain_dmg_lbl, hud._font_num_extra_r35, roundi(20.0 * s), UIHud.COL_INK_WALNUT)
		hud._cmb_chain_top_panel.custom_minimum_size = Vector2(ctw, 0.0)
		hud._cmb_chain_top_panel.reset_size()
		var ct_min: Vector2 = hud._cmb_chain_top_panel.get_combined_minimum_size()
		hud._cmb_chain_top_panel.size = Vector2(ctw, ct_min.y)
		hud._cmb_chain_top_panel.position = Vector2((vp.x - ctw) * 0.5, hud._cmb_chain_picker_panel.position.y - ct_min.y - roundf(10.0 * s))

	hud._mod_overlays.layout_cutin(vp, s)
	hud._prev_combo_stage = "__init__"
	hud._prev_chain_key = ""


func _layout_defense_pill(btn: Button, key_lbl: Label, title_lbl: Label, sub_lbl: Label, w: float, h: float, s: float) -> void:
	hud._apply_lbl(key_lbl, hud._font_num, roundi(13.0 * s), UIHud.COL_INK_WALNUT)
	hud._apply_lbl(title_lbl, hud._font_ui, roundi(14.5 * s), UIHud.COL_INK_WALNUT)
	hud._apply_lbl(sub_lbl, hud._font_ui, roundi(12.0 * s), UIHud.COL_GOLD_INK_LIGHT)
	btn.custom_minimum_size = Vector2(w, h)
	btn.size = Vector2(w, h)


func reposition_art_synergy_pill(ai: int, art_w: float, s: float) -> void:
	if ai < 0 or ai >= hud._r38_art_synergy_exts.size() or ai >= hud._cmb_art_cards.size():
		return
	var sext: Dictionary = hud._r38_art_synergy_exts[ai]
	var sp: PanelContainer = sext["pill"] as PanelContainer
	var acard: Dictionary = hud._cmb_art_cards[ai]
	var wcp: PanelContainer = acard.get("wc_pill", null) as PanelContainer
	sp.reset_size()
	var smin: Vector2 = sp.get_combined_minimum_size()
	var py: float = roundf(-smin.y * 0.72 - 5.0 * s)
	if wcp != null and wcp.visible:
		py = wcp.position.y - smin.y - roundf(2.0 * s)
	sp.position = Vector2((art_w - smin.x) * 0.5, py)


func step_combat_pulse(delta: float) -> void:
	if not hud._hud_visible or not hud._in_combat_hud:
		return

	hud._ring_pulse_accum += delta
	if hud._ring_pulse_accum >= 0.066:
		hud._ring_pulse_accum = 0.0
		var pulse_v: float = 0.5 + 0.5 * sin(hud._pulse_clock * 7.0)
		for acard: Dictionary in hud._cmb_art_cards:
			if bool(acard.get("wind_lit", false)):
				(acard["wc_pill"] as PanelContainer).modulate = Color(1.0, 0.94 + 0.06 * pulse_v, 0.80 + 0.20 * pulse_v, 1.0)
		if hud._cmb_telegraph_panel != null and hud._cmb_telegraph_panel.visible:
			hud._cmb_telegraph_panel.modulate = Color(1.0, 0.88 + 0.12 * pulse_v, 0.88 + 0.12 * pulse_v, 1.0)
		var tring: _R35TalentRingControl = hud._cmb_talent_ring as _R35TalentRingControl
		if tring != null and (tring.is_ready or tring.wind_lit):
			tring.pulse_t = hud._pulse_clock
			tring.queue_redraw()

	if not hud._cinema_mode_active:
		hud._r38_pulse_accum += delta
		if hud._r38_pulse_accum >= 0.066:
			hud._r38_pulse_accum = 0.0
			var pulse_r38: float = 0.5 + 0.5 * sin(hud._pulse_clock * 7.5)
			for sext: Dictionary in hud._r38_art_synergy_exts:
				if bool(sext.get("active", false)):
					(sext["glow"] as Panel).modulate.a = 0.48 + 0.52 * pulse_r38
					(sext["pill"] as PanelContainer).modulate = Color(1.0, 0.96 + 0.04 * pulse_r38, 0.80 + 0.20 * pulse_r38, 1.0)
			if hud._cmb_talent_syn_pill != null and hud._cmb_talent_syn_pill.visible:
				hud._cmb_talent_syn_pill.modulate = Color(1.0, 0.96 + 0.04 * pulse_r38, 0.80 + 0.20 * pulse_r38, 1.0)
			if hud._cmb_leash_panel != null and hud._cmb_leash_panel.visible:
				hud._cmb_leash_panel.modulate = Color(1.0, 0.90 + 0.10 * pulse_r38, 0.82 + 0.18 * pulse_r38, 1.0)
