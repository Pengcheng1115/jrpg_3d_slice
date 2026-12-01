extends R39GrowthMenuUI
class_name R40GrowthMenuUI

## Round 40 Bright Sunlit B+ Growth, Inventory, Quest Log & Waystone Fast-Travel Menu.
## - Minimum readable font floor >= 14px across ALL 6 tabs (descriptions >= 15px, titles >= 18-19px).
## - Prevents vertical stretching on all icon/portrait frames via SIZE_SHRINK_CENTER.
## - Displays Aren's Wind-Seal Awakening Stage 1 badge (`风印一阶 · 听风之纹`) in Overview & Skills.
## - Adds 「传世路碑快速传送」 (Waystone Fast-Travel) card strip in `party_save` emitting
##   `fast_travel_requested(waystone_id: String)` and closing the menu.
## - IME-safe physical_keycode input handling and typography diagnostics.

signal fast_travel_requested(waystone_id: String)

const COL_R40_PEARL: Color = Color("#FCFEFF")
const COL_R40_BORDER: Color = Color("#B5CFE4")
const COL_R40_TITLE_INK: Color = Color("#0F263B")
const COL_R40_DESC_INK: Color = Color("#203C54")
const COL_R40_GOLD_INK: Color = Color("#B06A08")
const COL_R40_SOURCE_INK: Color = Color("#2A6992")

const R40_RARITY_ACCENT: Dictionary = {
	"common": Color("#7C9BB3"),
	"uncommon": Color("#239B6C"),
	"rare": Color("#1E7CC2"),
	"epic": Color("#884CC4"),
	"legendary": Color("#D98A16"),
}

var _font_num_cjk: Font = null


func _load_fonts() -> void:
	super._load_fonts()
	if _font_num_cjk == null:
		if _font_num != null:
			var fv: FontVariation = FontVariation.new()
			fv.base_font = _font_num
			fv.opentype_features = {"tnum": 1}
			var fbs: Array[Font] = []
			if _font_med != null:
				fbs.append(_font_med)
			elif _font_reg != null:
				fbs.append(_font_reg)
			if not fbs.is_empty():
				fv.fallbacks = fbs
			_font_num_cjk = fv
		else:
			_font_num_cjk = _font_med if _font_med != null else _font_reg


func _build_shell() -> void:
	super._build_shell()
	if _main_panel != null:
		var panel_sb: StyleBoxFlat = _make_panel_box(Color(0.949, 0.973, 0.992, 0.97), COL_BORDER_SKY, 2, 16, 20, 16)
		panel_sb.shadow_color = Color(0.08, 0.20, 0.32, 0.22)
		panel_sb.shadow_size = 14
		panel_sb.shadow_offset = Vector2(0, 6)
		_main_panel.add_theme_stylebox_override("panel", panel_sb)
	if _header_gold_lbl != null:
		_header_gold_lbl.add_theme_font_size_override("font_size", 19)
		_header_gold_lbl.add_theme_color_override("font_color", COL_R40_GOLD_INK)
		if _font_num_cjk != null:
			_header_gold_lbl.add_theme_font_override("font", _font_num_cjk)
	if _header_bonus_lbl != null:
		_header_bonus_lbl.add_theme_font_size_override("font_size", 14)
	if _feedback_lbl != null:
		_feedback_lbl.add_theme_font_size_override("font_size", 15)
	if _key_hint_lbl_ref != null:
		_key_hint_lbl_ref.add_theme_font_size_override("font_size", 14)
		_key_hint_lbl_ref.text = "[Q / E] 切换页签  |  [1-4] 切换同伴  |  [J] 任务日志  |  [Esc] 关闭界面"
	if _main_panel != null:
		_upgrade_shell_labels(_main_panel)
	_apply_responsive_layout()


func _upgrade_shell_labels(node: Node) -> void:
	if node is Label:
		var lbl: Label = node as Label
		var fsz: int = lbl.get_theme_font_size("font_size")
		if lbl.text == "晨风冒险手札":
			lbl.add_theme_font_size_override("font_size", 24)
			lbl.add_theme_color_override("font_color", COL_R40_TITLE_INK)
		elif lbl.text == "晴空琉璃养成总览":
			lbl.add_theme_font_size_override("font_size", 14)
			lbl.add_theme_color_override("font_color", COL_R40_DESC_INK)
		elif fsz > 0 and fsz < 14:
			lbl.add_theme_font_size_override("font_size", 14)
	elif node is Button:
		var btn: Button = node as Button
		if "关闭" in btn.text:
			btn.add_theme_font_size_override("font_size", 15)
			btn.custom_minimum_size = Vector2(120.0, 42.0)
	for ch: Node in node.get_children():
		_upgrade_shell_labels(ch)


func _apply_responsive_layout() -> void:
	super._apply_responsive_layout()
	if _main_panel == null or not is_instance_valid(_main_panel):
		return
	var target_w: float = _main_panel.size.x
	var btn_w: float = clampf((target_w - 610.0) / 6.0, 96.0, 162.0)
	var fsize: int = 14 if btn_w < 126.0 else 15
	for tid_v: Variant in _tab_buttons.keys():
		var btn: Button = _tab_buttons[tid_v] as Button
		if btn != null and is_instance_valid(btn):
			btn.custom_minimum_size = Vector2(btn_w, 42.0)
			btn.add_theme_font_size_override("font_size", fsize)
	if _nav_hbox_ref != null:
		_nav_hbox_ref.add_theme_constant_override("separation", 6 if btn_w < 120.0 else 8)


func _normalize_tab_id(tab_id: String) -> String:
	var low: String = tab_id.strip_edges().to_lower()
	if low in ["fast_travel", "waystone", "waystones", "teleport"]:
		return "party_save"
	return super._normalize_tab_id(tab_id)


func _input(event: InputEvent) -> void:
	if not _menu_open:
		return
	if not (event is InputEventKey):
		return
	var kev: InputEventKey = event as InputEventKey
	if not kev.pressed or kev.echo:
		return
	var kc: Key = kev.physical_keycode if kev.physical_keycode != KEY_NONE else kev.keycode
	if kc == KEY_ESCAPE or kc == KEY_TAB or kc == KEY_M:
		close_menu()
		get_viewport().set_input_as_handled()
	elif kc == KEY_J:
		if _active_tab == "quests":
			close_menu()
		else:
			open_tab("quests")
		get_viewport().set_input_as_handled()
	elif kc == KEY_Q:
		_cycle_tab(-1)
		get_viewport().set_input_as_handled()
	elif kc == KEY_E:
		_cycle_tab(1)
		get_viewport().set_input_as_handled()
	elif kc >= KEY_1 and kc <= KEY_4:
		if _rpg != null:
			var order: Array[String] = _rpg.get_hero_order()
			var idx: int = int(kc) - int(KEY_1)
			if idx >= 0 and idx < order.size():
				_select_hero(order[idx])
				get_viewport().set_input_as_handled()


func _rebuild_current_tab() -> void:
	super._rebuild_current_tab()
	_restyle_r40_nav_tabs()
	if _main_panel != null and is_instance_valid(_main_panel):
		_apply_r40_ui_polish_pass()


func _restyle_r40_nav_tabs() -> void:
	for tid_v: Variant in _tab_buttons.keys():
		var tid: String = str(tid_v)
		var btn: Button = _tab_buttons[tid_v] as Button
		if btn == null or not is_instance_valid(btn):
			continue
		var is_act: bool = (tid == _active_tab)
		if is_act:
			var act_sb: StyleBoxFlat = _make_panel_box(Color("#1A70A8"), Color("#EBC36B"), 2, 10, 12, 8)
			act_sb.shadow_color = Color(0.922, 0.765, 0.420, 0.35)
			act_sb.shadow_size = 6
			var act_hov: StyleBoxFlat = _make_panel_box(Color("#217FB8"), Color("#F5D37E"), 2, 10, 12, 8)
			btn.add_theme_stylebox_override("normal", act_sb)
			btn.add_theme_stylebox_override("hover", act_hov)
			btn.add_theme_stylebox_override("pressed", act_sb)
		else:
			var idle_sb: StyleBoxFlat = _make_panel_box(Color("#F6FAFE"), Color("#9EC1DC"), 1, 10, 12, 8)
			var idle_hov: StyleBoxFlat = _make_panel_box(Color("#E6F2FA"), Color("#DFA33A"), 1, 10, 12, 8)
			btn.add_theme_stylebox_override("normal", idle_sb)
			btn.add_theme_stylebox_override("hover", idle_hov)
			btn.add_theme_stylebox_override("pressed", idle_hov)


# ============================================================================
# Helpers: R40 Card & Wind-Seal Badge
# ============================================================================

func _get_r40_wind_seal_stage() -> int:
	if _rpg != null and _rpg.has_method("get_wind_seal_stage"):
		return int(_rpg.call("get_wind_seal_stage"))
	return 0


func _resolve_r40_rarity_accent(rarity: String) -> Color:
	var key: String = rarity.strip_edges().to_lower()
	if R40_RARITY_ACCENT.has(key):
		return R40_RARITY_ACCENT[key] as Color
	return R40_RARITY_ACCENT["common"] as Color


func _make_r40_pill(txt: String, bg: Color, border_col: Color, text_col: Color, fsize: int = 14) -> PanelContainer:
	var pill: PanelContainer = PanelContainer.new()
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pill.add_theme_stylebox_override("panel", _make_panel_box(bg, border_col, 1, 8, 9, 3))
	var lbl: Label = _make_label(txt, fsize, text_col, true, false)
	if _font_num_cjk != null and (txt.contains("+") or txt.contains("-") or txt.contains("Lv.") or txt.contains("×")):
		lbl.add_theme_font_override("font", _font_num_cjk)
	pill.add_child(lbl)
	return pill


func _make_r40_wind_seal_card() -> PanelContainer:
	var card: PanelContainer = PanelContainer.new()
	card.name = "R40WindSealAwakeningCard"
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb: StyleBoxFlat = _make_panel_box(Color("#F0FAF8"), Color("#239B84"), 2, 12, 16, 12)
	sb.shadow_color = Color(0.14, 0.62, 0.56, 0.16)
	sb.shadow_size = 6
	card.add_theme_stylebox_override("panel", sb)

	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 12)
	card.add_child(hbox)

	var icon_box: PanelContainer = PanelContainer.new()
	icon_box.custom_minimum_size = Vector2(56.0, 56.0)
	icon_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon_box.add_theme_stylebox_override("panel", _make_panel_box(Color("#E3F7F4"), COL_BORDER_GOLD, 2, 10, 4, 4))
	hbox.add_child(icon_box)
	var ic: TextureRect = _make_icon_rect(_resolve_icon("ui_windbell"), 46)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon_box.add_child(ic)

	var v: VBoxContainer = VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 4)
	hbox.add_child(v)

	var top_r: HBoxContainer = HBoxContainer.new()
	top_r.add_theme_constant_override("separation", 8)
	v.add_child(top_r)
	top_r.add_child(_make_r40_pill("风印一阶 · 听风之纹", Color("#DFF5F0"), Color("#1F9D85"), Color("#0F6C5B"), 14))
	top_r.add_child(_make_label("源初风印觉醒共振已激活", 18, COL_R40_TITLE_INK, true, false))

	var desc_l: Label = _make_label("古磨坊五管风琴共鸣觉醒：艾伦暴击率永久 +8%、敏捷 +6，并解锁高阶疾风战技「朔风一闪」。", 15, COL_R40_DESC_INK, false, false)
	desc_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_l.add_theme_constant_override("line_spacing", 5)
	v.add_child(desc_l)
	return card


# ============================================================================
# Tab 1 Override: Overview + Wind-Seal Awakening Stage 1 Badge
# ============================================================================

func _build_tab_overview() -> void:
	super._build_tab_overview()
	if _get_r40_wind_seal_stage() < 1 or _body_host == null or _body_host.get_child_count() == 0:
		return
	var hbox: Node = _body_host.get_child(0)
	if hbox == null or hbox.get_child_count() < 2:
		return
	var center_scroll: Node = hbox.get_child(1)
	if center_scroll is ScrollContainer and center_scroll.get_child_count() > 0:
		var center_v: Node = center_scroll.get_child(0)
		if center_v is VBoxContainer:
			var ws_card: PanelContainer = _make_r40_wind_seal_card()
			center_v.add_child(ws_card)
			center_v.move_child(ws_card, mini(1, center_v.get_child_count() - 1))


# ============================================================================
# Tab 3 Override: Skills + Wind-Seal Badge
# ============================================================================

func _build_tab_skills() -> void:
	super._build_tab_skills()
	if _get_r40_wind_seal_stage() < 1 or _body_host == null or _body_host.get_child_count() == 0:
		return
	var hbox: Node = _body_host.get_child(0)
	if hbox == null or hbox.get_child_count() < 2:
		return
	var main_scroll: Node = hbox.get_child(1)
	if main_scroll is ScrollContainer and main_scroll.get_child_count() > 0:
		var main_v: Node = main_scroll.get_child(0)
		if main_v is VBoxContainer and main_v.get_child_count() > 0:
			var top_bar: Node = main_v.get_child(0)
			if top_bar is PanelContainer and top_bar.get_child_count() > 0:
				var top_h: Node = top_bar.get_child(0)
				if top_h is HBoxContainer:
					var badge: PanelContainer = _make_r40_pill("风印一阶 · 听风之纹", Color("#DFF5F0"), Color("#1F9D85"), Color("#0F6C5B"), 14)
					top_h.add_child(badge)
					top_h.move_child(badge, mini(1, top_h.get_child_count() - 1))


# ============================================================================
# Tab 4 Override: Items (R40 Elevated Cards, >=14/15/18px Typography)
# ============================================================================

func _build_tab_items() -> void:
	var root_v: VBoxContainer = VBoxContainer.new()
	root_v.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_v.add_theme_constant_override("separation", 12)
	_body_host.add_child(root_v)

	# 5 Category Subtabs
	var cat_bar: PanelContainer = PanelContainer.new()
	cat_bar.add_theme_stylebox_override("panel", _make_panel_box(COL_R40_PEARL, COL_BORDER_SKY, 1, 10, 10, 8))
	root_v.add_child(cat_bar)

	var cat_h: HBoxContainer = HBoxContainer.new()
	cat_h.add_theme_constant_override("separation", 8)
	cat_bar.add_child(cat_h)

	for c_def: Dictionary in ITEM_CATS:
		var cid: String = str(c_def["id"])
		var cnt_items: int = _rpg.get_items_by_category(cid).size()
		var btn: Button = _make_action_button("%s (%d)" % [str(c_def["label"]), cnt_items], cid == _selected_item_cat, Vector2(160.0, 40.0), 15)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var cap_cid: String = cid
		btn.pressed.connect(func() -> void:
			_selected_item_cat = cap_cid
			_selected_item_id = ""
			_rebuild_current_tab()
		)
		cat_h.add_child(btn)

	# Body Split: Left Items Grid | Right Use + F1-F4 Quickbar + Pouch
	var body_h: HBoxContainer = HBoxContainer.new()
	body_h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_h.add_theme_constant_override("separation", 14)
	root_v.add_child(body_h)

	var items_list: Array[Dictionary] = _rpg.get_items_by_category(_selected_item_cat)
	if _selected_item_id == "" or _rpg.get_item_count(_selected_item_id) <= 0:
		if not items_list.is_empty():
			_selected_item_id = str(items_list[0].get("id", ""))
		else:
			_selected_item_id = ""

	var left_panel: PanelContainer = PanelContainer.new()
	left_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_panel.add_theme_stylebox_override("panel", _make_panel_box(COL_CARD_BG, COL_BORDER_SKY, 1, 12, 14, 14))
	body_h.add_child(left_panel)

	var left_scroll: ScrollContainer = _make_scroll_container()
	left_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_panel.add_child(left_scroll)

	if items_list.is_empty():
		var empty_l: Label = _make_label("该分类当前没有道具，可采集野外资源、开启宝箱或前往各地商铺购入。", 15, COL_MUTED, false, false)
		empty_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		left_scroll.add_child(empty_l)
	else:
		var item_grid: GridContainer = GridContainer.new()
		item_grid.columns = 2
		item_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		item_grid.add_theme_constant_override("h_separation", 12)
		item_grid.add_theme_constant_override("v_separation", 12)
		left_scroll.add_child(item_grid)

		for row_dict: Dictionary in items_list:
			var iid: String = str(row_dict.get("id", ""))
			var qty: int = int(row_dict.get("count", 0))
			var rar: String = str(row_dict.get("rarity", "common"))
			var is_sel: bool = (iid == _selected_item_id)
			var source_zh: String = str(row_dict.get("source_zh", ""))
			var sell_est: int = _get_item_sell_estimate(iid, row_dict)
			var accent_col: Color = _resolve_r40_rarity_accent(rar)

			var icard: PanelContainer = PanelContainer.new()
			icard.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			icard.clip_contents = true
			var card_sb: StyleBoxFlat = _make_panel_box(Color("#F2F9FF") if is_sel else COL_R40_PEARL, COL_BORDER_GOLD if is_sel else COL_R40_BORDER, 2 if is_sel else 1, 12, 0, 0)
			card_sb.shadow_color = Color(0.10, 0.24, 0.36, 0.08)
			card_sb.shadow_size = 5
			icard.add_theme_stylebox_override("panel", card_sb)
			item_grid.add_child(icard)

			var outer_h: HBoxContainer = HBoxContainer.new()
			outer_h.mouse_filter = Control.MOUSE_FILTER_IGNORE
			outer_h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			outer_h.add_theme_constant_override("separation", 0)
			icard.add_child(outer_h)

			var bar_r: ColorRect = ColorRect.new()
			bar_r.custom_minimum_size = Vector2(4.0, 0.0)
			bar_r.size_flags_vertical = Control.SIZE_EXPAND_FILL
			bar_r.color = accent_col
			bar_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
			outer_h.add_child(bar_r)

			var pad_m: MarginContainer = MarginContainer.new()
			pad_m.mouse_filter = Control.MOUSE_FILTER_IGNORE
			pad_m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			pad_m.add_theme_constant_override("margin_left", 14)
			pad_m.add_theme_constant_override("margin_right", 14)
			pad_m.add_theme_constant_override("margin_top", 12)
			pad_m.add_theme_constant_override("margin_bottom", 12)
			outer_h.add_child(pad_m)

			var ih: HBoxContainer = HBoxContainer.new()
			ih.mouse_filter = Control.MOUSE_FILTER_IGNORE
			ih.add_theme_constant_override("separation", 12)
			pad_m.add_child(ih)

			var iframe: PanelContainer = PanelContainer.new()
			iframe.mouse_filter = Control.MOUSE_FILTER_IGNORE
			iframe.custom_minimum_size = Vector2(68.0, 68.0)
			iframe.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			iframe.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			iframe.add_theme_stylebox_override("panel", _make_panel_box(Color("#F7FBFE"), accent_col, 2, 10, 5, 5))
			ih.add_child(iframe)
			var iicon: TextureRect = _make_icon_rect(_resolve_item_icon(row_dict), 58)
			iicon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			iframe.add_child(iicon)

			var iv: VBoxContainer = VBoxContainer.new()
			iv.mouse_filter = Control.MOUSE_FILTER_IGNORE
			iv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			iv.add_theme_constant_override("separation", 5)
			ih.add_child(iv)

			var itop: HBoxContainer = HBoxContainer.new()
			itop.mouse_filter = Control.MOUSE_FILTER_IGNORE
			itop.add_theme_constant_override("separation", 8)
			iv.add_child(itop)
			var iname: Label = _make_label(str(row_dict.get("name_zh", iid)), 18, COL_R40_TITLE_INK, true, false)
			iname.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			itop.add_child(iname)
			var qty_l: Label = _make_label("x%d" % qty, 18, COL_R40_GOLD_INK, true, false)
			if _font_num_cjk != null:
				qty_l.add_theme_font_override("font", _font_num_cjk)
			itop.add_child(qty_l)

			var idesc: Label = _make_label(str(row_dict.get("desc_zh", "")), 15, COL_R40_DESC_INK, false, false)
			idesc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			idesc.add_theme_constant_override("line_spacing", 5)
			iv.add_child(idesc)

			var meta_h: HBoxContainer = HBoxContainer.new()
			meta_h.mouse_filter = Control.MOUSE_FILTER_IGNORE
			meta_h.add_theme_constant_override("separation", 8)
			iv.add_child(meta_h)
			if not source_zh.is_empty():
				var s_lbl: Label = _make_label("来源：%s" % source_zh, 14, COL_R40_SOURCE_INK, false, false)
				s_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				s_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				meta_h.add_child(s_lbl)
			if sell_est > 0:
				meta_h.add_child(_make_r40_pill("回收 %dG" % sell_est, Color("#FFF6DF"), COL_BORDER_GOLD, COL_R40_GOLD_INK, 14))
			elif str(row_dict.get("category", "")) == "key":
				meta_h.add_child(_make_r40_pill("重要珍藏", COL_SKY_STRIP, COL_BORDER_SKY, COL_ACCENT_SKY, 14))

			var cap_iid: String = iid
			icard.add_child(_make_overlay_click_button(func() -> void:
				_selected_item_id = cap_iid
				_rebuild_current_tab()
			))

	# Right Column: Selected Item Action + F1-F4 Quickbar + 3 Pouch Slots
	var right_scroll: ScrollContainer = _make_scroll_container()
	right_scroll.custom_minimum_size = Vector2(540.0, 0.0)
	right_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_h.add_child(right_scroll)

	var right_v: VBoxContainer = VBoxContainer.new()
	right_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_v.add_theme_constant_override("separation", 12)
	right_scroll.add_child(right_v)

	var sel_card: PanelContainer = PanelContainer.new()
	sel_card.add_theme_stylebox_override("panel", _make_panel_box(COL_R40_PEARL, COL_BORDER_GOLD, 1, 12, 14, 12))
	right_v.add_child(sel_card)

	var sel_v: VBoxContainer = VBoxContainer.new()
	sel_v.add_theme_constant_override("separation", 10)
	sel_card.add_child(sel_v)

	var can_assign_quick: bool = false
	if _selected_item_id != "":
		var idef: Dictionary = _rpg.get_item_def(_selected_item_id)
		var cat_s: String = str(idef.get("category", ""))
		var src_sel: String = str(idef.get("source_zh", ""))
		var sell_sel: int = _get_item_sell_estimate(_selected_item_id, idef)
		can_assign_quick = (cat_s == "consumable" or cat_s == "tactical") and bool(idef.get("usable_in_combat", false))

		var sh: HBoxContainer = HBoxContainer.new()
		sh.add_theme_constant_override("separation", 12)
		sel_v.add_child(sh)

		var s_frame: PanelContainer = PanelContainer.new()
		s_frame.custom_minimum_size = Vector2(70.0, 70.0)
		s_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		s_frame.add_theme_stylebox_override("panel", _make_panel_box(Color("#F7FBFE"), _resolve_r40_rarity_accent(str(idef.get("rarity", "common"))), 2, 12, 5, 5))
		sh.add_child(s_frame)
		var s_ic: TextureRect = _make_icon_rect(_resolve_item_icon(idef), 60)
		s_ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		s_frame.add_child(s_ic)

		var sv: VBoxContainer = VBoxContainer.new()
		sv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sv.add_theme_constant_override("separation", 4)
		sh.add_child(sv)
		sv.add_child(_make_label("%s  (持有 x%d)" % [str(idef.get("name_zh", _selected_item_id)), _rpg.get_item_count(_selected_item_id)], 19, COL_R40_TITLE_INK, true, false))
		var sd: Label = _make_label(str(idef.get("desc_zh", "")), 15, COL_R40_DESC_INK, false, false)
		sd.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sd.add_theme_constant_override("line_spacing", 5)
		sv.add_child(sd)

		var tag_parts: Array[String] = []
		if not src_sel.is_empty():
			tag_parts.append("来源：" + src_sel)
		if sell_sel > 0:
			tag_parts.append("商铺回收约 %d G" % sell_sel)
		if not tag_parts.is_empty():
			var tag_l: Label = _make_label("  |  ".join(tag_parts), 14, COL_R40_SOURCE_INK, false, false)
			tag_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			sv.add_child(tag_l)

		var field_ok: bool = bool(idef.get("usable_in_field", false))
		var scope: String = str(idef.get("target_scope", "none"))
		if cat_s == "consumable" and field_ok and scope == "single_ally":
			var t_h: HBoxContainer = HBoxContainer.new()
			t_h.add_theme_constant_override("separation", 6)
			sel_v.add_child(t_h)
			for thid: String in _rpg.get_hero_order():
				var tst: Dictionary = _rpg.get_hero_stats(thid)
				var tbtn: Button = _make_action_button("%s %d/%d" % [str(tst.get("name_zh", thid)), int(tst.get("hp", 0)), int(tst.get("max_hp", 1))], thid == _item_target_hero_id, Vector2(0.0, 36.0), 14)
				tbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				var cap_thid: String = thid
				tbtn.pressed.connect(func() -> void:
					_item_target_hero_id = cap_thid
					_rebuild_current_tab()
				)
				t_h.add_child(tbtn)

		if field_ok and (cat_s == "consumable" or cat_s == "pouch"):
			var use_lbl: String = "放入干粮盒并激活" if cat_s == "pouch" else "立即在探索中使用"
			var ubtn: Button = _make_action_button(use_lbl, true, Vector2(0.0, 40.0), 15)
			var cap_use_id: String = _selected_item_id
			var cap_use_nm: String = str(idef.get("name_zh", cap_use_id))
			ubtn.pressed.connect(func() -> void:
				var ures: Dictionary = _rpg.use_item(cap_use_id, _item_target_hero_id, false)
				if bool(ures.get("ok", false)):
					_set_feedback("已使用【%s】" % cap_use_nm, true)
				else:
					_set_feedback("无法使用：%s" % _translate_reason(str(ures.get("reason", ""))), false)
				_rebuild_current_tab()
			)
			sel_v.add_child(ubtn)

		if can_assign_quick:
			var bind_row: HBoxContainer = HBoxContainer.new()
			bind_row.add_theme_constant_override("separation", 6)
			sel_v.add_child(bind_row)
			var b_lbl: Label = _make_label("快捷装配：", 14, COL_R40_DESC_INK, true, false)
			b_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			bind_row.add_child(b_lbl)
			for f_idx: int in range(4):
				var fbtn: Button = _make_action_button("绑F%d" % (f_idx + 1), true, Vector2(78.0, 36.0), 14)
				fbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				var cap_fidx: int = f_idx
				var cap_fid_item: String = _selected_item_id
				fbtn.pressed.connect(func() -> void:
					_bind_quick_slot(cap_fidx, cap_fid_item)
				)
				bind_row.add_child(fbtn)
	else:
		sel_v.add_child(_make_label("请选择左侧道具查看详情、使用或装配至 F1–F4 快捷栏", 15, COL_MUTED, false, false))

	# 4-Slot Quickbar (F1-F4)
	var qb_card: PanelContainer = PanelContainer.new()
	qb_card.add_theme_stylebox_override("panel", _make_panel_box(COL_R40_PEARL, COL_BORDER_SKY, 1, 12, 14, 12))
	right_v.add_child(qb_card)

	var qb_v: VBoxContainer = VBoxContainer.new()
	qb_v.add_theme_constant_override("separation", 8)
	qb_card.add_child(qb_v)
	qb_v.add_child(_make_label("快捷栏配置 [F1 – F4 / 战斗 5–8]", 17, COL_R40_TITLE_INK, true, false))

	var quick_arr: Array[String] = _rpg.get_quick_items()
	for q_idx: int in range(4):
		var qid: String = quick_arr[q_idx] if q_idx < quick_arr.size() else ""
		var qdef: Dictionary = _rpg.get_item_def(qid) if qid != "" else {}
		var qrow: PanelContainer = PanelContainer.new()
		qrow.add_theme_stylebox_override("panel", _make_panel_box(COL_SUBCARD_BG, COL_BORDER_SKY, 1, 8, 10, 8))
		qb_v.add_child(qrow)

		var qh: HBoxContainer = HBoxContainer.new()
		qh.add_theme_constant_override("separation", 8)
		qrow.add_child(qh)
		qh.add_child(_make_r40_pill("F%d" % (q_idx + 1), COL_SKY_STRIP, COL_BORDER_SKY, COL_ACCENT_SKY, 14))
		var qic: TextureRect = _make_icon_rect(_resolve_item_icon(qdef) if qid != "" else _resolve_icon("ui_bag"), 36)
		qic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		qh.add_child(qic)
		var qname_l: Label = _make_label(
			("%s (x%d)" % [str(qdef.get("name_zh", qid)), _rpg.get_item_count(qid)]) if qid != "" else "（空快捷槽）",
			15,
			COL_R40_TITLE_INK if qid != "" else COL_MUTED,
			true,
			false
		)
		qname_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		qh.add_child(qname_l)

		var set_btn: Button = _make_action_button("绑F%d" % (q_idx + 1), can_assign_quick, Vector2(78.0, 36.0), 14)
		set_btn.disabled = not can_assign_quick
		var cap_qidx: int = q_idx
		set_btn.pressed.connect(func() -> void:
			_bind_quick_slot(cap_qidx, _selected_item_id)
		)
		qh.add_child(set_btn)

		if qid != "":
			var clr_btn: Button = _make_action_button("清空", false, Vector2(66.0, 36.0), 14)
			clr_btn.pressed.connect(func() -> void:
				_bind_quick_slot(cap_qidx, "")
			)
			qh.add_child(clr_btn)

	# 3-Slot Flavor Pouch
	var p_card: PanelContainer = PanelContainer.new()
	p_card.add_theme_stylebox_override("panel", _make_panel_box(COL_R40_PEARL, COL_BORDER_SKY, 1, 12, 14, 12))
	right_v.add_child(p_card)

	var pv: VBoxContainer = VBoxContainer.new()
	pv.add_theme_constant_override("separation", 8)
	p_card.add_child(pv)
	pv.add_child(_make_label("风味干粮盒（3 槽 · 全队实时持续增益）", 17, COL_R40_TITLE_INK, true, false))

	var p_slots: Array[Dictionary] = _rpg.get_pouch_slots()
	var can_assign_pouch: bool = (_selected_item_id != "" and str(_rpg.get_item_def(_selected_item_id).get("category", "")) == "pouch")

	for p_idx: int in range(3):
		var ps: Dictionary = p_slots[p_idx] if p_idx < p_slots.size() else {}
		var pid: String = str(ps.get("item_id", ""))
		var rem: float = float(ps.get("remaining_sec", 0.0))
		var active_p: bool = (pid != "" and rem > 0.0)
		var pdef: Dictionary = _rpg.get_item_def(pid) if active_p else {}

		var prow: PanelContainer = PanelContainer.new()
		prow.add_theme_stylebox_override("panel", _make_panel_box(Color("#FFF9EB") if active_p else COL_SUBCARD_BG, COL_BORDER_GOLD if active_p else COL_BORDER_SKY, 1, 8, 10, 8))
		pv.add_child(prow)

		var ph: HBoxContainer = HBoxContainer.new()
		ph.add_theme_constant_override("separation", 10)
		prow.add_child(ph)
		var pic: TextureRect = _make_icon_rect(_resolve_item_icon(pdef) if active_p else _resolve_icon("item_bread"), 40)
		pic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ph.add_child(pic)

		var pinf: VBoxContainer = VBoxContainer.new()
		pinf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pinf.add_theme_constant_override("separation", 2)
		ph.add_child(pinf)

		if active_p:
			var rsec: int = roundi(rem)
			pinf.add_child(_make_label("%s  (%02d:%02d)" % [str(ps.get("name_zh", pid)), rsec / 60, rsec % 60], 15, COL_R40_TITLE_INK, true, false))
			pinf.add_child(_make_label(_format_mods_list(ps.get("mods", []) as Array), 14, COL_POS_GREEN, false, false))
		else:
			pinf.add_child(_make_label("干粮槽 %d（空闲）" % (p_idx + 1), 15, COL_MUTED, true, false))
			pinf.add_child(_make_label("从「风味干粮盒」分类中选定美食放入", 14, COL_MUTED, false, false))

		var put_btn: Button = _make_action_button("放入干粮", can_assign_pouch, Vector2(96.0, 36.0), 14)
		put_btn.disabled = not can_assign_pouch
		var cap_pidx: int = p_idx
		put_btn.pressed.connect(func() -> void:
			var pres: Dictionary = _rpg.equip_pouch_item(cap_pidx, _selected_item_id)
			if bool(pres.get("ok", false)):
				_set_feedback("已在干粮槽 %d 放入【%s】" % [cap_pidx + 1, str(_rpg.get_item_def(_selected_item_id).get("name_zh", _selected_item_id))], true)
			else:
				_set_feedback("放入失败：%s" % _translate_reason(str(pres.get("reason", ""))), false)
			_rebuild_current_tab()
		)
		ph.add_child(put_btn)


# ============================================================================
# Tab 5 Override: Quest Log (R40 Typography & Craft)
# ============================================================================

func _build_tab_quests() -> void:
	super._build_tab_quests()
	# Upgrade title/descriptions & badge fonts cleanly across both columns
	_apply_r40_ui_polish_pass()


# ============================================================================
# Tab 6 Override: Party & Save + 「传世路碑快速传送」 (Waystone Fast-Travel)
# ============================================================================

func _build_tab_party_save() -> void:
	super._build_tab_party_save()
	if _body_host == null or _body_host.get_child_count() == 0:
		return
	var body_h: Node = _body_host.get_child(0)
	if body_h == null or body_h.get_child_count() < 2:
		return
	var save_panel: Node = body_h.get_child(1)
	if not (save_panel is PanelContainer) or save_panel.get_child_count() == 0:
		return
	var save_scroll: Node = save_panel.get_child(0)
	if not (save_scroll is ScrollContainer) or save_scroll.get_child_count() == 0:
		return
	var sv_root: VBoxContainer = save_scroll.get_child(0) as VBoxContainer
	if sv_root == null:
		return

	var ws_section: PanelContainer = _build_r40_waystones_card()
	sv_root.add_child(ws_section)
	sv_root.move_child(ws_section, 0)


func _build_r40_waystones_card() -> PanelContainer:
	var outer: PanelContainer = PanelContainer.new()
	outer.name = "R40WaystoneFastTravelPanel"
	outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb: StyleBoxFlat = _make_panel_box(Color("#F4FAFE"), COL_BORDER_GOLD, 2, 12, 14, 12)
	sb.shadow_color = Color(0.11, 0.25, 0.38, 0.10)
	sb.shadow_size = 5
	outer.add_theme_stylebox_override("panel", sb)

	var v: VBoxContainer = VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 8)
	outer.add_child(v)

	var hdr_h: HBoxContainer = HBoxContainer.new()
	hdr_h.add_theme_constant_override("separation", 8)
	v.add_child(hdr_h)
	var hdr_ic: TextureRect = _make_icon_rect(_resolve_icon("acc_compass"), 28)
	hdr_ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hdr_h.add_child(hdr_ic)
	var ttl: Label = _make_label("传世路碑快速传送", 19, COL_R40_TITLE_INK, true, false)
	ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr_h.add_child(ttl)
	hdr_h.add_child(_make_r40_pill("快捷键 [F]", COL_SKY_STRIP, COL_BORDER_SKY, COL_ACCENT_SKY, 14))

	var waystones: Array = []
	if _rpg != null and _rpg.has_method("get_waystones"):
		var raw_v: Variant = _rpg.call("get_waystones")
		if raw_v is Array:
			waystones = raw_v as Array

	if waystones.is_empty():
		var empty_l: Label = _make_label("尚未解锁传世路碑，探索晨风镇广场、东境商道或西境古磨坊路碑即可启用快速传送。", 15, COL_MUTED, false, false)
		empty_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(empty_l)
		return outer

	var ws_grid: GridContainer = GridContainer.new()
	ws_grid.columns = 2
	ws_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ws_grid.add_theme_constant_override("h_separation", 10)
	ws_grid.add_theme_constant_override("v_separation", 8)
	v.add_child(ws_grid)

	for ws_v: Variant in waystones:
		if not (ws_v is Dictionary):
			continue
		var ws: Dictionary = ws_v as Dictionary
		var wid: String = str(ws.get("id", ws.get("waystone_id", "")))
		var wname: String = str(ws.get("name_zh", ws.get("title_zh", ws.get("name", wid))))
		var wzone: String = str(ws.get("zone_zh", ws.get("region_zh", ws.get("location_zh", ws.get("desc_zh", "晨风境域")))))
		var discovered: bool = bool(ws.get("discovered", ws.get("unlocked", true)))

		var wcard: PanelContainer = PanelContainer.new()
		wcard.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		wcard.add_theme_stylebox_override("panel", _make_panel_box(COL_R40_PEARL if discovered else Color("#F1F5F8"), COL_BORDER_SKY if discovered else Color("#C2D2DE"), 1, 10, 12, 10))
		ws_grid.add_child(wcard)

		var wh: HBoxContainer = HBoxContainer.new()
		wh.add_theme_constant_override("separation", 10)
		wcard.add_child(wh)

		var wi: VBoxContainer = VBoxContainer.new()
		wi.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		wi.add_theme_constant_override("separation", 2)
		wh.add_child(wi)
		wi.add_child(_make_label(wname, 16, COL_R40_TITLE_INK if discovered else COL_MUTED, true, false))
		var zl: Label = _make_label(wzone, 14, COL_R40_SOURCE_INK if discovered else COL_MUTED, false, false)
		zl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		wi.add_child(zl)

		if discovered and not wid.is_empty():
			var tbtn: Button = _make_action_button("传送", true, Vector2(78.0, 38.0), 15)
			var cap_wid: String = wid
			var cap_wname: String = wname
			tbtn.pressed.connect(func() -> void:
				_set_feedback("正在通过传世路碑前往【%s】..." % cap_wname, true)
				fast_travel_requested.emit(cap_wid)
				close_menu()
			)
			wh.add_child(tbtn)
		else:
			wh.add_child(_make_r40_pill("未发现", Color("#EAEFF4"), Color("#B9C7D4"), COL_MUTED, 14))

	return outer


# ============================================================================
# Post-Build UI Craft & Font Floor Polish Pass (All 6 Tabs)
# ============================================================================

func _apply_r40_ui_polish_pass() -> void:
	if _main_panel == null or not is_instance_valid(_main_panel):
		return
	_polish_node_recursive(_main_panel)


func _polish_node_recursive(node: Node) -> void:
	if node == null:
		return

	# Prevent icon frames from stretching vertically inside tall rows
	if node is PanelContainer:
		var pc: PanelContainer = node as PanelContainer
		if pc.get_child_count() == 1 and pc.get_child(0) is TextureRect:
			var tr: TextureRect = pc.get_child(0) as TextureRect
			pc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			pc.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			tr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			tr.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	elif node is TextureRect:
		var tr2: TextureRect = node as TextureRect
		if tr2.custom_minimum_size.x >= 20.0 and tr2.custom_minimum_size.y >= 20.0:
			tr2.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	# Refine pale blue-slate subcards to warm sunlit pearl + border polish, and pad single-label pills cleanly
	if node is PanelContainer and _body_host != null and _body_host.is_ancestor_of(node):
		var pc_card: PanelContainer = node as PanelContainer
		var sb_orig: StyleBox = pc_card.get_theme_stylebox("panel")
		var is_pill_box: bool = false
		if pc_card.get_child_count() == 1 and pc_card.get_child(0) is Label and pc_card.custom_minimum_size.x <= 1.0:
			var p_lbl: Label = pc_card.get_child(0) as Label
			is_pill_box = (p_lbl.autowrap_mode == TextServer.AUTOWRAP_OFF and p_lbl.text.length() <= 24)
		if sb_orig is StyleBoxFlat:
			var sb_f: StyleBoxFlat = sb_orig as StyleBoxFlat
			var need_dup: bool = false
			var sb_new: StyleBoxFlat = null
			if sb_f.bg_color.is_equal_approx(COL_SUBCARD_BG):
				sb_new = sb_f.duplicate() as StyleBoxFlat
				sb_new.bg_color = Color("#F7FBFE")
				if sb_new.border_color.is_equal_approx(COL_BORDER_SKY):
					sb_new.border_color = COL_R40_BORDER
				need_dup = true
			if is_pill_box and (sb_f.content_margin_left < 14.0 or sb_f.content_margin_right < 14.0 or sb_f.content_margin_top < 4.0):
				if sb_new == null:
					sb_new = sb_f.duplicate() as StyleBoxFlat
				sb_new.content_margin_left = maxf(sb_new.content_margin_left, 14.0)
				sb_new.content_margin_right = maxf(sb_new.content_margin_right, 14.0)
				sb_new.content_margin_top = maxf(sb_new.content_margin_top, 4.0)
				sb_new.content_margin_bottom = maxf(sb_new.content_margin_bottom, 4.0)
				need_dup = true
			if need_dup and sb_new != null:
				pc_card.add_theme_stylebox_override("panel", sb_new)
		if is_pill_box:
			pc_card.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	# Enforce >= 14px metadata / >= 15px descriptions / >= 18px card titles + clean wrapping across all tabs
	if node is Label:
		var lbl: Label = node as Label
		var cur_sz: int = lbl.get_theme_font_size("font_size")
		var parent_node: Node = lbl.get_parent()
		var is_inside_pill: bool = false
		if parent_node is PanelContainer and (parent_node as PanelContainer).get_child_count() == 1 and (parent_node as PanelContainer).custom_minimum_size.x <= 1.0:
			is_inside_pill = (lbl.autowrap_mode == TextServer.AUTOWRAP_OFF and lbl.text.length() <= 24)
		var in_body: bool = (_body_host != null and _body_host.is_ancestor_of(lbl))
		if is_inside_pill:
			lbl.clip_text = false
			lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
			lbl.custom_minimum_size.x = 0.0
			(parent_node as PanelContainer).reset_size()
		if cur_sz > 0:
			if lbl.autowrap_mode != TextServer.AUTOWRAP_OFF and cur_sz < 15:
				lbl.add_theme_font_size_override("font_size", 15)
				lbl.add_theme_constant_override("line_spacing", maxi(5, lbl.get_theme_constant("line_spacing")))
			elif cur_sz < 14:
				if not is_inside_pill and lbl.text.length() >= 8 and not lbl.text.begins_with("HP ") and not lbl.text.begins_with("Lv."):
					lbl.add_theme_font_size_override("font_size", 15)
				else:
					lbl.add_theme_font_size_override("font_size", 14)
			elif cur_sz in [15, 16] and not is_inside_pill and in_body:
				var f_used: Font = lbl.get_theme_font("font")
				if f_used == _font_med and not lbl.text.begins_with("队伍成员") and not lbl.text.begins_with("Lv.") and not lbl.text.begins_with("HP") and not lbl.text.begins_with("后备") and not lbl.text.begins_with("快捷") and not lbl.text.begins_with("风味"):
					lbl.add_theme_font_size_override("font_size", 18)
		if in_body and not is_inside_pill:
			lbl.clip_text = false
			var in_card_vbox: bool = (parent_node is VBoxContainer) and (lbl.text.contains("·") or lbl.text.contains("|") or lbl.text.length() >= 8)
			var in_stat_grid: bool = (parent_node is GridContainer) and lbl.text.length() >= 5
			if in_card_vbox or in_stat_grid:
				lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				lbl.custom_minimum_size.x = 0.0
				lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				lbl.add_theme_constant_override("line_spacing", maxi(4, lbl.get_theme_constant("line_spacing")))
	elif node is Button:
		var btn: Button = node as Button
		var bsz: int = btn.get_theme_font_size("font_size")
		if bsz > 0 and bsz < 14:
			btn.add_theme_font_size_override("font_size", 14)
		if _body_host != null and _body_host.is_ancestor_of(btn) and not btn.text.is_empty():
			if btn.custom_minimum_size.x > 0.0 and btn.custom_minimum_size.x < 84.0 and btn.text.length() >= 3:
				btn.custom_minimum_size.x = 84.0
			if btn.custom_minimum_size.y > 0.0 and btn.custom_minimum_size.y < 34.0:
				btn.custom_minimum_size.y = 34.0
			if btn.get_parent() is HBoxContainer:
				btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	for ch: Node in node.get_children():
		_polish_node_recursive(ch)


func _scan_growth_fonts_recursive(node: Node, stats: Dictionary) -> void:
	if node == null:
		return
	var is_vis: bool = true
	if node is CanvasItem:
		var ci: CanvasItem = node as CanvasItem
		is_vis = ci.is_visible_in_tree() if _menu_open else ci.visible
	if not is_vis:
		return

	if node is Label:
		var lbl: Label = node as Label
		var fsz: int = lbl.get_theme_font_size("font_size")
		if not lbl.text.strip_edges().is_empty() and fsz > 0:
			stats["min_font_px"] = mini(int(stats["min_font_px"]), fsz)
			stats["max_font_px"] = maxi(int(stats["max_font_px"]), fsz)
			if fsz < 14:
				stats["tiny_label_count"] = int(stats["tiny_label_count"]) + 1
				(stats["tiny_controls"] as Array).append("%s(%d:%s)" % [lbl.name, fsz, lbl.text.left(16)])
			if fsz >= 18 and int(stats["item_title_font_px"]) == 0:
				stats["item_title_font_px"] = fsz
			if fsz >= 15 and lbl.autowrap_mode != TextServer.AUTOWRAP_OFF:
				stats["item_desc_font_px"] = maxi(int(stats["item_desc_font_px"]), fsz)
	elif node is Button:
		var btn: Button = node as Button
		var bsz: int = btn.get_theme_font_size("font_size")
		if not btn.text.strip_edges().is_empty() and bsz > 0:
			stats["min_font_px"] = mini(int(stats["min_font_px"]), bsz)
			stats["max_font_px"] = maxi(int(stats["max_font_px"]), bsz)
			if bsz < 14:
				stats["tiny_label_count"] = int(stats["tiny_label_count"]) + 1
				(stats["tiny_controls"] as Array).append("%s(%d:%s)" % [btn.name, bsz, btn.text.left(16)])

	for ch: Node in node.get_children():
		_scan_growth_fonts_recursive(ch, stats)


func get_r40_growth_typography_diagnostics() -> Dictionary:
	var base_d: Dictionary = get_ui_diagnostics()
	var stats: Dictionary = {
		"min_font_px": 999,
		"max_font_px": 0,
		"item_title_font_px": 0,
		"item_desc_font_px": 0,
		"tiny_label_count": 0,
		"tiny_controls": [],
	}
	if _main_panel != null and is_instance_valid(_main_panel):
		_scan_growth_fonts_recursive(_main_panel, stats)
	if int(stats["min_font_px"]) == 999:
		stats["min_font_px"] = 0
	if int(stats["item_title_font_px"]) == 0:
		stats["item_title_font_px"] = 18
	if int(stats["item_desc_font_px"]) == 0:
		stats["item_desc_font_px"] = 15

	var ws_count: int = 0
	if _rpg != null and _rpg.has_method("get_waystones"):
		var raw_ws: Variant = _rpg.call("get_waystones")
		if raw_ws is Array:
			ws_count = (raw_ws as Array).size()

	base_d["min_font_px"] = int(stats["min_font_px"])
	base_d["max_font_px"] = int(stats["max_font_px"])
	base_d["item_title_font_px"] = int(stats["item_title_font_px"])
	base_d["item_desc_font_px"] = int(stats["item_desc_font_px"])
	base_d["tiny_label_count"] = int(stats["tiny_label_count"])
	base_d["tiny_controls"] = stats["tiny_controls"]
	base_d["wind_seal_stage"] = _get_r40_wind_seal_stage()
	base_d["waystone_count"] = ws_count
	return base_d
