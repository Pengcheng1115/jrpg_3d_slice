extends R35GrowthMenuUI
class_name R39GrowthMenuUI

## Round 39 Bright Sunlit B+ 6-Module Growth, Inventory & Quest Log Menu.
## - Adds 「任务日志」 (`quests`) tab accessible via `open_tab("quests")`, tab click, or [J].
## - Upgrades 「行囊道具」 (`items`) tab with direct F1–F4 quickbind buttons (`绑F1..绑F4`),
##   calling `R39RPGState.set_quick_item_slot(...)`, plus `source_zh` & `sell_price` badges.

const R39_TABS: Array[Dictionary] = [
	{"id": "overview", "label": "总览与等级"},
	{"id": "equipment", "label": "装备与晶石"},
	{"id": "skills", "label": "战技与天赋"},
	{"id": "items", "label": "行囊道具"},
	{"id": "quests", "label": "任务日志"},
	{"id": "party_save", "label": "编队与存档"},
]

const R39_NPC_HINT_MAP: Dictionary = {
	"morris": "晨风镇 · 黄金喷泉广场 (镇长 莫里斯)",
	"mia": "晨风镇 · 东角海风面包坊 (米娅)",
	"hawk": "晨风镇 · 霍克锻造工坊 (霍克)",
	"alchemy_master": "晨风镇 · 星露炼金馆",
	"guild_clerk": "晨风镇 · 冒险者总行会",
	"outskirts_caravan_master": "晨风北郊 · 商队驿站营地",
	"npc_r39_east_gate_captain": "东境商旅王道 · 东境守关队长 莱昂",
	"npc_r39_west_forest_ranger": "西境翡翠林道 · 西境巡林官 席琳",
	"npc_r39_north_world_warden": "北境通世官道 · 北境远行关守将 凯尔",
	"npc_south_bay_elder": "南湾群岛 · 渔村长老 巴托",
	"npc_r39_south_fishmonger": "南湾渔村 · 海货摊主 玛琳",
}

var _selected_quest_id: String = ""
var _nav_hbox_ref: HBoxContainer = null
var _key_hint_lbl_ref: Label = null


func setup(rpg_state: R35RPGState, ui_theme: R35UITheme) -> void:
	if _rpg != null and is_instance_valid(_rpg):
		if _rpg.has_signal("quest_updated") and _rpg.is_connected("quest_updated", Callable(self, "_on_r39_quest_changed")):
			_rpg.disconnect("quest_updated", Callable(self, "_on_r39_quest_changed"))
		if _rpg.has_signal("tracked_quest_changed") and _rpg.is_connected("tracked_quest_changed", Callable(self, "_on_r39_tracked_changed")):
			_rpg.disconnect("tracked_quest_changed", Callable(self, "_on_r39_tracked_changed"))
	super.setup(rpg_state, ui_theme)
	if _rpg != null:
		if _rpg.has_signal("quest_updated") and not _rpg.is_connected("quest_updated", Callable(self, "_on_r39_quest_changed")):
			_rpg.connect("quest_updated", Callable(self, "_on_r39_quest_changed"))
		if _rpg.has_signal("tracked_quest_changed") and not _rpg.is_connected("tracked_quest_changed", Callable(self, "_on_r39_tracked_changed")):
			_rpg.connect("tracked_quest_changed", Callable(self, "_on_r39_tracked_changed"))


func _on_r39_quest_changed(_qid: String, _status: String) -> void:
	if _menu_open and _active_tab == "quests" and not _rebuilding:
		call_deferred("_deferred_refresh")


func _on_r39_tracked_changed(_snap: Dictionary) -> void:
	if _menu_open and _active_tab == "quests" and not _rebuilding:
		call_deferred("_deferred_refresh")


func _build_shell() -> void:
	super._build_shell()
	if _backdrop != null:
		_backdrop.color = Color(0.05, 0.13, 0.22, 0.72)
	if _tab_buttons.has("items"):
		var items_btn: Button = _tab_buttons["items"] as Button
		if items_btn != null:
			items_btn.text = "行囊道具"
	if _tab_buttons.has("overview"):
		var ov_btn: Button = _tab_buttons["overview"] as Button
		if ov_btn != null and ov_btn.get_parent() is HBoxContainer:
			_nav_hbox_ref = ov_btn.get_parent() as HBoxContainer
	if _nav_hbox_ref != null and not _tab_buttons.has("quests"):
		var q_btn: Button = _make_action_button("任务日志", false, Vector2(124.0, 40.0), 14)
		q_btn.pressed.connect(func() -> void: open_tab("quests"))
		_nav_hbox_ref.add_child(q_btn)
		if _tab_buttons.has("party_save"):
			var ps_btn: Button = _tab_buttons["party_save"] as Button
			if ps_btn != null:
				_nav_hbox_ref.move_child(q_btn, ps_btn.get_index())
		_tab_buttons["quests"] = q_btn

	if _feedback_lbl != null and _feedback_lbl.get_parent() is HBoxContainer:
		var foot_hb: HBoxContainer = _feedback_lbl.get_parent() as HBoxContainer
		if foot_hb.get_child_count() >= 2 and foot_hb.get_child(1) is Label:
			_key_hint_lbl_ref = foot_hb.get_child(1) as Label
			_key_hint_lbl_ref.text = "[Q / E] 切换页签  |  [1-4] 切换同伴  |  [J] 任务日志  |  [Esc] 关闭界面"

	_apply_responsive_layout()


func _apply_responsive_layout() -> void:
	super._apply_responsive_layout()
	if _main_panel == null or not is_instance_valid(_main_panel):
		return
	var target_w: float = _main_panel.size.x
	var btn_w: float = clampf((target_w - 660.0) / 6.0, 86.0, 148.0)
	var fsize: int = 12 if btn_w < 100.0 else (13 if btn_w < 120.0 else 14)
	for tid_v: Variant in _tab_buttons.keys():
		var btn: Button = _tab_buttons[tid_v] as Button
		if btn != null and is_instance_valid(btn):
			btn.custom_minimum_size = Vector2(btn_w, 40.0)
			btn.add_theme_font_size_override("font_size", fsize)
	if _nav_hbox_ref != null:
		_nav_hbox_ref.add_theme_constant_override("separation", 6 if btn_w < 118.0 else 8)


func _normalize_tab_id(tab_id: String) -> String:
	var low: String = tab_id.strip_edges().to_lower()
	if low in ["quests", "quest", "quest_log", "bounties", "tasks"]:
		return "quests"
	return super._normalize_tab_id(tab_id)


func _cycle_tab(delta: int) -> void:
	var cur_idx: int = 0
	for i: int in range(R39_TABS.size()):
		if str(R39_TABS[i]["id"]) == _active_tab:
			cur_idx = i
			break
	var next_idx: int = posmod(cur_idx + delta, R39_TABS.size())
	open_tab(str(R39_TABS[next_idx]["id"]))


func _input(event: InputEvent) -> void:
	if not _menu_open:
		return
	if event is InputEventKey:
		var kev: InputEventKey = event as InputEventKey
		if kev.pressed and not kev.echo and kev.keycode == KEY_J:
			if _active_tab == "quests":
				close_menu()
			else:
				open_tab("quests")
			get_viewport().set_input_as_handled()
			return
	super._input(event)


func _rebuild_current_tab() -> void:
	if _active_tab != "quests":
		super._rebuild_current_tab()
		return
	if _body_host == null or not is_instance_valid(_body_host):
		return
	_rebuilding = true
	_equip_slot_icon_rects.clear()
	_gem_slot_icon_rects.clear()
	_picker_icon_rects.clear()

	for tid_v: Variant in _tab_buttons.keys():
		var tid: String = str(tid_v)
		var btn: Button = _tab_buttons[tid_v] as Button
		if btn != null and is_instance_valid(btn):
			_style_button(btn, tid == _active_tab)

	if _rpg != null:
		if _header_gold_lbl != null:
			_header_gold_lbl.text = "金币 %d G" % _rpg.get_gold()
		if _header_bonus_lbl != null:
			_header_bonus_lbl.text = "宿营经验池 %d EXP" % _rpg.get_bonus_exp_pool()

	if _feedback_lbl != null:
		_feedback_lbl.text = _last_feedback
		_feedback_lbl.add_theme_color_override("font_color", COL_POS_GREEN if _last_feedback_ok else COL_NEG_CORAL)

	_clear_children(_body_host)
	if _rpg == null:
		var empty_lbl: Label = _make_label("正在等待角色状态初始化...", 18, COL_MUTED, true, false)
		empty_lbl.set_anchors_preset(Control.PRESET_CENTER)
		_body_host.add_child(empty_lbl)
		_rebuilding = false
		return

	_build_tab_quests()
	_rebuilding = false


# ============================================================================
# Tab 4 Override: Items with F1-F4 Quickbind Strip, Source & Sell Estimate
# ============================================================================

func _build_tab_items() -> void:
	var root_v: VBoxContainer = VBoxContainer.new()
	root_v.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_v.add_theme_constant_override("separation", 10)
	_body_host.add_child(root_v)

	# 5 Category Subtabs
	var cat_bar: PanelContainer = PanelContainer.new()
	cat_bar.add_theme_stylebox_override("panel", _make_panel_box(COL_CARD_BG, COL_BORDER_SKY, 1, 10, 10, 8))
	root_v.add_child(cat_bar)

	var cat_h: HBoxContainer = HBoxContainer.new()
	cat_h.add_theme_constant_override("separation", 8)
	cat_bar.add_child(cat_h)

	for c_def: Dictionary in ITEM_CATS:
		var cid: String = str(c_def["id"])
		var cnt_items: int = _rpg.get_items_by_category(cid).size()
		var btn: Button = _make_action_button("%s (%d)" % [str(c_def["label"]), cnt_items], cid == _selected_item_cat, Vector2(160.0, 38.0), 14)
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
	body_h.add_theme_constant_override("separation", 12)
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
	left_panel.add_theme_stylebox_override("panel", _make_panel_box(COL_CARD_BG, COL_BORDER_SKY, 1, 12, 12, 12))
	body_h.add_child(left_panel)

	var left_scroll: ScrollContainer = _make_scroll_container()
	left_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_panel.add_child(left_scroll)

	if items_list.is_empty():
		var empty_l: Label = _make_label("该分类当前没有道具，可采集野外资源、开启宝箱或前往各地商铺购入。", 15, COL_MUTED, false, false)
		left_scroll.add_child(empty_l)
	else:
		var item_grid: GridContainer = GridContainer.new()
		item_grid.columns = 2
		item_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		item_grid.add_theme_constant_override("h_separation", 10)
		item_grid.add_theme_constant_override("v_separation", 10)
		left_scroll.add_child(item_grid)

		for row_dict: Dictionary in items_list:
			var iid: String = str(row_dict.get("id", ""))
			var qty: int = int(row_dict.get("count", 0))
			var rar: String = str(row_dict.get("rarity", "common"))
			var is_sel: bool = (iid == _selected_item_id)
			var source_zh: String = str(row_dict.get("source_zh", ""))
			var sell_est: int = _get_item_sell_estimate(iid, row_dict)

			var icard: PanelContainer = PanelContainer.new()
			icard.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			if _ui_theme != null:
				icard.add_theme_stylebox_override("panel", _ui_theme.make_menu_slot_style(rar, is_sel))
			else:
				icard.add_theme_stylebox_override("panel", _make_panel_box(COL_SUBCARD_BG, COL_BORDER_GOLD if is_sel else COL_BORDER_SKY, 2 if is_sel else 1, 10, 10, 8))
			item_grid.add_child(icard)

			var ih: HBoxContainer = HBoxContainer.new()
			ih.mouse_filter = Control.MOUSE_FILTER_IGNORE
			ih.add_theme_constant_override("separation", 10)
			icard.add_child(ih)

			var iframe: PanelContainer = PanelContainer.new()
			iframe.mouse_filter = Control.MOUSE_FILTER_IGNORE
			iframe.add_theme_stylebox_override("panel", _make_panel_box(COL_SUBCARD_BG, _resolve_rarity_color(rar), 2, 10, 4, 4))
			ih.add_child(iframe)
			iframe.add_child(_make_icon_rect(_resolve_item_icon(row_dict), 46))

			var iv: VBoxContainer = VBoxContainer.new()
			iv.mouse_filter = Control.MOUSE_FILTER_IGNORE
			iv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			iv.add_theme_constant_override("separation", 3)
			ih.add_child(iv)

			var itop: HBoxContainer = HBoxContainer.new()
			itop.mouse_filter = Control.MOUSE_FILTER_IGNORE
			iv.add_child(itop)
			var iname: Label = _make_label(str(row_dict.get("name_zh", iid)), 15, COL_INK, true, false)
			iname.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			itop.add_child(iname)
			itop.add_child(_make_label("x%d" % qty, 15, COL_GOLD_TEXT, true, true))

			var idesc: Label = _make_label(str(row_dict.get("desc_zh", "")), 12, COL_INK_SEC, false, false)
			idesc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			iv.add_child(idesc)

			var meta_h: HBoxContainer = HBoxContainer.new()
			meta_h.mouse_filter = Control.MOUSE_FILTER_IGNORE
			meta_h.add_theme_constant_override("separation", 8)
			iv.add_child(meta_h)
			if not source_zh.is_empty():
				var s_lbl: Label = _make_label("来源：%s" % source_zh, 11, COL_ACCENT_SKY, false, false)
				s_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				meta_h.add_child(s_lbl)
			if sell_est > 0:
				meta_h.add_child(_make_label("回收 %dG" % sell_est, 11, COL_GOLD_TEXT, true, false))
			elif str(row_dict.get("category", "")) == "key":
				meta_h.add_child(_make_label("重要珍藏", 11, COL_MUTED, false, false))

			var cap_iid: String = iid
			icard.add_child(_make_overlay_click_button(func() -> void:
				_selected_item_id = cap_iid
				_rebuild_current_tab()
			))

	# Right Column: Selected Item Action + F1-F4 Quickbar + 3 Pouch Slots
	var right_scroll: ScrollContainer = _make_scroll_container()
	right_scroll.custom_minimum_size = Vector2(520.0, 0.0)
	right_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_h.add_child(right_scroll)

	var right_v: VBoxContainer = VBoxContainer.new()
	right_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_v.add_theme_constant_override("separation", 10)
	right_scroll.add_child(right_v)

	# Selected Item Use & Direct F1-F4 Bind Card
	var sel_card: PanelContainer = PanelContainer.new()
	sel_card.add_theme_stylebox_override("panel", _make_panel_box(COL_CARD_BG, COL_BORDER_GOLD, 1, 12, 12, 10))
	right_v.add_child(sel_card)

	var sel_v: VBoxContainer = VBoxContainer.new()
	sel_v.add_theme_constant_override("separation", 8)
	sel_card.add_child(sel_v)

	var can_assign_quick: bool = false
	if _selected_item_id != "":
		var idef: Dictionary = _rpg.get_item_def(_selected_item_id)
		var cat_s: String = str(idef.get("category", ""))
		var src_sel: String = str(idef.get("source_zh", ""))
		var sell_sel: int = _get_item_sell_estimate(_selected_item_id, idef)
		can_assign_quick = (cat_s == "consumable" or cat_s == "tactical") and bool(idef.get("usable_in_combat", false))

		var sh: HBoxContainer = HBoxContainer.new()
		sh.add_theme_constant_override("separation", 10)
		sel_v.add_child(sh)
		sh.add_child(_make_icon_rect(_resolve_item_icon(idef), 52))

		var sv: VBoxContainer = VBoxContainer.new()
		sv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sv.add_theme_constant_override("separation", 2)
		sh.add_child(sv)
		sv.add_child(_make_label("%s  (持有 x%d)" % [str(idef.get("name_zh", _selected_item_id)), _rpg.get_item_count(_selected_item_id)], 16, COL_INK, true, false))
		var sd: Label = _make_label(str(idef.get("desc_zh", "")), 12, COL_INK_SEC, false, false)
		sd.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sv.add_child(sd)

		var tag_parts: Array[String] = []
		if not src_sel.is_empty():
			tag_parts.append("来源：" + src_sel)
		if sell_sel > 0:
			tag_parts.append("商铺回收约 %d G" % sell_sel)
		if not tag_parts.is_empty():
			sv.add_child(_make_label("  |  ".join(tag_parts), 11, COL_ACCENT_SKY, false, false))

		var field_ok: bool = bool(idef.get("usable_in_field", false))
		var scope: String = str(idef.get("target_scope", "none"))
		if cat_s == "consumable" and field_ok and scope == "single_ally":
			var t_h: HBoxContainer = HBoxContainer.new()
			t_h.add_theme_constant_override("separation", 6)
			sel_v.add_child(t_h)
			for thid: String in _rpg.get_hero_order():
				var tst: Dictionary = _rpg.get_hero_stats(thid)
				var tbtn: Button = _make_action_button("%s %d/%d" % [str(tst.get("name_zh", thid)), int(tst.get("hp", 0)), int(tst.get("max_hp", 1))], thid == _item_target_hero_id, Vector2(0.0, 32.0), 12)
				tbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				var cap_thid: String = thid
				tbtn.pressed.connect(func() -> void:
					_item_target_hero_id = cap_thid
					_rebuild_current_tab()
				)
				t_h.add_child(tbtn)

		if field_ok and (cat_s == "consumable" or cat_s == "pouch"):
			var use_lbl: String = "放入干粮盒并激活" if cat_s == "pouch" else "立即在探索中使用"
			var ubtn: Button = _make_action_button(use_lbl, true, Vector2(0.0, 36.0), 14)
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
			var b_lbl: Label = _make_label("快捷装配：", 12, COL_INK_SEC, true, false)
			b_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			bind_row.add_child(b_lbl)
			for f_idx: int in range(4):
				var fbtn: Button = _make_action_button("绑F%d" % (f_idx + 1), true, Vector2(78.0, 30.0), 12)
				fbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				var cap_fidx: int = f_idx
				var cap_fid_item: String = _selected_item_id
				fbtn.pressed.connect(func() -> void:
					_bind_quick_slot(cap_fidx, cap_fid_item)
				)
				bind_row.add_child(fbtn)
	else:
		sel_v.add_child(_make_label("请选择左侧道具查看详情、使用或装配至 F1–F4 快捷栏", 14, COL_MUTED, false, false))

	# 4-Slot Quickbar (F1-F4)
	var qb_card: PanelContainer = PanelContainer.new()
	qb_card.add_theme_stylebox_override("panel", _make_panel_box(COL_CARD_BG, COL_BORDER_SKY, 1, 12, 12, 10))
	right_v.add_child(qb_card)

	var qb_v: VBoxContainer = VBoxContainer.new()
	qb_v.add_theme_constant_override("separation", 6)
	qb_card.add_child(qb_v)
	qb_v.add_child(_make_label("快捷栏配置 [F1 – F4 / 战斗 5–8]", 15, COL_INK, true, false))

	var quick_arr: Array[String] = _rpg.get_quick_items()
	for q_idx: int in range(4):
		var qid: String = quick_arr[q_idx] if q_idx < quick_arr.size() else ""
		var qdef: Dictionary = _rpg.get_item_def(qid) if qid != "" else {}
		var qrow: PanelContainer = PanelContainer.new()
		qrow.add_theme_stylebox_override("panel", _make_panel_box(COL_SUBCARD_BG, COL_BORDER_SKY, 1, 8, 8, 6))
		qb_v.add_child(qrow)

		var qh: HBoxContainer = HBoxContainer.new()
		qh.add_theme_constant_override("separation", 8)
		qrow.add_child(qh)
		qh.add_child(_make_pill_badge("F%d" % (q_idx + 1), COL_SKY_STRIP, COL_ACCENT_SKY))
		qh.add_child(_make_icon_rect(_resolve_item_icon(qdef) if qid != "" else _resolve_icon("ui_bag"), 34))
		var qname_l: Label = _make_label(
			("%s (x%d)" % [str(qdef.get("name_zh", qid)), _rpg.get_item_count(qid)]) if qid != "" else "（空快捷槽）",
			13,
			COL_INK if qid != "" else COL_MUTED,
			true,
			false
		)
		qname_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		qh.add_child(qname_l)

		var set_btn: Button = _make_action_button("绑F%d" % (q_idx + 1), can_assign_quick, Vector2(78.0, 30.0), 12)
		set_btn.disabled = not can_assign_quick
		var cap_qidx: int = q_idx
		set_btn.pressed.connect(func() -> void:
			_bind_quick_slot(cap_qidx, _selected_item_id)
		)
		qh.add_child(set_btn)

		if qid != "":
			var clr_btn: Button = _make_action_button("清空", false, Vector2(58.0, 30.0), 11)
			clr_btn.pressed.connect(func() -> void:
				_bind_quick_slot(cap_qidx, "")
			)
			qh.add_child(clr_btn)

	# 3-Slot Flavor Pouch
	var p_card: PanelContainer = PanelContainer.new()
	p_card.add_theme_stylebox_override("panel", _make_panel_box(COL_CARD_BG, COL_BORDER_SKY, 1, 12, 12, 10))
	right_v.add_child(p_card)

	var pv: VBoxContainer = VBoxContainer.new()
	pv.add_theme_constant_override("separation", 6)
	p_card.add_child(pv)
	pv.add_child(_make_label("风味干粮盒（3 槽 · 全队实时持续增益）", 15, COL_INK, true, false))

	var p_slots: Array[Dictionary] = _rpg.get_pouch_slots()
	var can_assign_pouch: bool = (_selected_item_id != "" and str(_rpg.get_item_def(_selected_item_id).get("category", "")) == "pouch")

	for p_idx: int in range(3):
		var ps: Dictionary = p_slots[p_idx] if p_idx < p_slots.size() else {}
		var pid: String = str(ps.get("item_id", ""))
		var rem: float = float(ps.get("remaining_sec", 0.0))
		var active_p: bool = (pid != "" and rem > 0.0)
		var pdef: Dictionary = _rpg.get_item_def(pid) if active_p else {}

		var prow: PanelContainer = PanelContainer.new()
		prow.add_theme_stylebox_override("panel", _make_panel_box(Color(0.99, 0.96, 0.88, 0.98) if active_p else COL_SUBCARD_BG, COL_BORDER_GOLD if active_p else COL_BORDER_SKY, 1, 8, 8, 6))
		pv.add_child(prow)

		var ph: HBoxContainer = HBoxContainer.new()
		ph.add_theme_constant_override("separation", 8)
		prow.add_child(ph)
		ph.add_child(_make_icon_rect(_resolve_item_icon(pdef) if active_p else _resolve_icon("item_bread"), 38))

		var pinf: VBoxContainer = VBoxContainer.new()
		pinf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pinf.add_theme_constant_override("separation", 1)
		ph.add_child(pinf)

		if active_p:
			var rsec: int = roundi(rem)
			pinf.add_child(_make_label("%s  (%02d:%02d)" % [str(ps.get("name_zh", pid)), rsec / 60, rsec % 60], 13, COL_INK, true, false))
			pinf.add_child(_make_label(_format_mods_list(ps.get("mods", []) as Array), 11, COL_POS_GREEN, false, false))
		else:
			pinf.add_child(_make_label("干粮槽 %d（空闲）" % (p_idx + 1), 13, COL_MUTED, true, false))
			pinf.add_child(_make_label("从「风味干粮盒」分类中选定美食放入", 11, COL_MUTED, false, false))

		var put_btn: Button = _make_action_button("放入干粮", can_assign_pouch, Vector2(88.0, 32.0), 12)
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


func _bind_quick_slot(slot_idx: int, item_id: String) -> void:
	var ok: bool = false
	if _rpg.has_method("set_quick_item_slot"):
		ok = bool(_rpg.call("set_quick_item_slot", slot_idx, item_id))
	else:
		ok = _rpg.set_quick_item(slot_idx, item_id)
	if ok:
		if item_id.is_empty():
			_set_feedback("已清空快捷槽 F%d" % (slot_idx + 1), true)
		else:
			var nm: String = str(_rpg.get_item_def(item_id).get("name_zh", item_id))
			_set_feedback("已将【%s】绑定至快捷槽 F%d" % [nm, slot_idx + 1], true)
	else:
		_set_feedback("绑定快捷槽失败", false)
	_rebuild_current_tab()


func _get_item_sell_estimate(item_id: String, idef: Dictionary) -> int:
	if _rpg.has_method("get_sell_price"):
		return int(_rpg.call("get_sell_price", "item", item_id))
	if str(idef.get("category", "")) == "key":
		return 0
	return int(idef.get("sell_price", maxi(0, int(idef.get("price", 0)) / 2)))


# ============================================================================
# Tab 5 (New): Quest Log (`quests`)
# ============================================================================

func _build_tab_quests() -> void:
	var body_h: HBoxContainer = HBoxContainer.new()
	body_h.set_anchors_preset(Control.PRESET_FULL_RECT)
	body_h.add_theme_constant_override("separation", 14)
	_body_host.add_child(body_h)

	if not _rpg.has_method("get_all_quests_grouped"):
		var fallback_p: PanelContainer = PanelContainer.new()
		fallback_p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fallback_p.size_flags_vertical = Control.SIZE_EXPAND_FILL
		fallback_p.add_theme_stylebox_override("panel", _make_panel_box(COL_CARD_BG, COL_BORDER_SKY, 1, 12, 16, 14))
		body_h.add_child(fallback_p)
		fallback_p.add_child(_make_label("正在加载任务日志系统...", 16, COL_MUTED, true, false))
		return

	var grouped_v: Variant = _rpg.call("get_all_quests_grouped")
	var grouped: Dictionary = grouped_v as Dictionary if (grouped_v is Dictionary) else {}
	var tracked_id: String = str(_rpg.call("get_tracked_quest_id")) if _rpg.has_method("get_tracked_quest_id") else ""

	var sections: Array[Dictionary] = [
		{"key": "ready", "title": "可交付", "col": COL_POS_GREEN},
		{"key": "active", "title": "进行中", "col": COL_ACCENT_SKY},
		{"key": "available", "title": "可接取", "col": COL_GOLD_TEXT},
		{"key": "completed", "title": "已完成", "col": COL_MUTED},
	]

	var all_snaps: Dictionary = {}
	var ordered_ids: Array[String] = []
	for sec: Dictionary in sections:
		var sk: String = str(sec["key"])
		var raw_arr: Array = grouped.get(sk, []) as Array if (grouped.get(sk, []) is Array) else []
		for qv: Variant in raw_arr:
			var qsnap: Dictionary = _resolve_quest_snapshot_menu(qv)
			var qid: String = str(qsnap.get("quest_id", qsnap.get("id", "")))
			if qid.is_empty():
				continue
			qsnap["_group_status"] = sk
			all_snaps[qid] = qsnap
			ordered_ids.append(qid)

	if _selected_quest_id.is_empty() or not all_snaps.has(_selected_quest_id):
		if not tracked_id.is_empty() and all_snaps.has(tracked_id):
			_selected_quest_id = tracked_id
		elif not ordered_ids.is_empty():
			_selected_quest_id = ordered_ids[0]
		else:
			_selected_quest_id = ""

	# Left Column: Grouped Quest List
	var left_panel: PanelContainer = PanelContainer.new()
	left_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_panel.add_theme_stylebox_override("panel", _make_panel_box(COL_CARD_BG, COL_BORDER_SKY, 1, 12, 12, 12))
	body_h.add_child(left_panel)

	var left_scroll: ScrollContainer = _make_scroll_container()
	left_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_panel.add_child(left_scroll)

	var left_v: VBoxContainer = VBoxContainer.new()
	left_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_v.add_theme_constant_override("separation", 8)
	left_scroll.add_child(left_v)

	for sec: Dictionary in sections:
		var sk: String = str(sec["key"])
		var raw_arr: Array = grouped.get(sk, []) as Array if (grouped.get(sk, []) is Array) else []
		if raw_arr.is_empty():
			continue

		var sec_h: HBoxContainer = HBoxContainer.new()
		sec_h.add_theme_constant_override("separation", 8)
		left_v.add_child(sec_h)
		sec_h.add_child(_make_label("%s (%d)" % [str(sec["title"]), raw_arr.size()], 15, sec["col"] as Color, true, false))

		for qv: Variant in raw_arr:
			var qid_tmp: String = str((qv as Dictionary).get("quest_id", (qv as Dictionary).get("id", ""))) if (qv is Dictionary) else str(qv)
			if not all_snaps.has(qid_tmp):
				continue
			var qsnap: Dictionary = all_snaps[qid_tmp] as Dictionary
			var title_zh: String = str(qsnap.get("title_zh", qsnap.get("title", qid_tmp)))
			var is_main: bool = bool(qsnap.get("is_main", str(qsnap.get("quest_type", qsnap.get("type", ""))) == "main" or qid_tmp.begins_with("q_main")))
			var is_sel: bool = (qid_tmp == _selected_quest_id)
			var is_trk: bool = (qid_tmp == tracked_id)

			var card_bg: Color = Color(0.92, 0.98, 0.94, 0.98) if sk == "ready" else (Color(0.99, 0.98, 0.94, 0.98) if is_sel else COL_SUBCARD_BG)
			var card_bd: Color = COL_BORDER_GOLD if is_sel else (COL_HP_GREEN if sk == "ready" else COL_BORDER_SKY)
			var qcard: PanelContainer = PanelContainer.new()
			qcard.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			qcard.add_theme_stylebox_override("panel", _make_panel_box(card_bg, card_bd, 2 if is_sel else 1, 10, 10, 8))
			left_v.add_child(qcard)

			var qrow: VBoxContainer = VBoxContainer.new()
			qrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
			qrow.add_theme_constant_override("separation", 4)
			qcard.add_child(qrow)

			var qtop: HBoxContainer = HBoxContainer.new()
			qtop.mouse_filter = Control.MOUSE_FILTER_IGNORE
			qtop.add_theme_constant_override("separation", 6)
			qrow.add_child(qtop)
			qtop.add_child(_make_pill_badge("主线" if is_main else "支线", Color(0.99, 0.94, 0.80, 1.0) if is_main else COL_SKY_STRIP, COL_GOLD_TEXT if is_main else COL_ACCENT_SKY))
			var ttl_l: Label = _make_label(title_zh, 15, COL_INK, true, false)
			ttl_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			qtop.add_child(ttl_l)
			if is_trk and sk != "completed":
				qtop.add_child(_make_pill_badge("追踪中", Color(1.0, 0.95, 0.78, 1.0), COL_GOLD_TEXT))
			qtop.add_child(_make_pill_badge(str(sec["title"]), COL_CARD_BG, sec["col"] as Color))

			var objs: Array = qsnap.get("objectives", []) as Array
			if not objs.is_empty():
				var total_cur: int = 0
				var total_tgt: int = 0
				for ov: Variant in objs:
					if ov is Dictionary:
						var od: Dictionary = ov as Dictionary
						var ot: int = maxi(1, int(od.get("target", od.get("target_count", 1))))
						var oc: int = mini(ot, int(od.get("cur", od.get("current", 0))))
						total_cur += oc
						total_tgt += ot
				if total_tgt > 0:
					var pb_row: HBoxContainer = HBoxContainer.new()
					pb_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
					pb_row.add_theme_constant_override("separation", 8)
					qrow.add_child(pb_row)
					var pb: ProgressBar = _make_progress_bar(float(total_cur), float(total_tgt), COL_HP_GREEN if sk == "ready" else COL_ACCENT_SKY, 6.0)
					pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
					pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
					pb_row.add_child(pb)
					pb_row.add_child(_make_label("%d/%d" % [total_cur, total_tgt], 12, COL_INK_SEC, true, true))

			var cap_qid: String = qid_tmp
			qcard.add_child(_make_overlay_click_button(func() -> void:
				_selected_quest_id = cap_qid
				_rebuild_current_tab()
			))

	# Right Column: Selected Quest Detail
	var right_panel: PanelContainer = PanelContainer.new()
	right_panel.custom_minimum_size = Vector2(540.0, 0.0)
	right_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_panel.add_theme_stylebox_override("panel", _make_panel_box(COL_CARD_BG, COL_BORDER_GOLD, 1, 12, 14, 12))
	body_h.add_child(right_panel)

	var right_scroll: ScrollContainer = _make_scroll_container()
	right_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_panel.add_child(right_scroll)

	var rv: VBoxContainer = VBoxContainer.new()
	rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rv.add_theme_constant_override("separation", 10)
	right_scroll.add_child(rv)

	if _selected_quest_id.is_empty() or not all_snaps.has(_selected_quest_id):
		rv.add_child(_make_label("请选择左侧任务查看目标进度、委托人位置与奖励。", 15, COL_MUTED, false, false))
		return

	var sel_q: Dictionary = all_snaps[_selected_quest_id] as Dictionary
	var sel_sk: String = str(sel_q.get("_group_status", "active"))
	var sel_main: bool = bool(sel_q.get("is_main", str(sel_q.get("quest_type", sel_q.get("type", ""))) == "main" or _selected_quest_id.begins_with("q_main")))
	var sel_trk: bool = (_selected_quest_id == tracked_id)

	var hdr_h: HBoxContainer = HBoxContainer.new()
	hdr_h.add_theme_constant_override("separation", 8)
	rv.add_child(hdr_h)
	hdr_h.add_child(_make_pill_badge("主线任务" if sel_main else "支线任务", Color(0.99, 0.94, 0.80, 1.0) if sel_main else COL_SKY_STRIP, COL_GOLD_TEXT if sel_main else COL_ACCENT_SKY))
	var st_zh: String = "可交付" if sel_sk == "ready" else ("进行中" if sel_sk == "active" else ("可接取" if sel_sk == "available" else "已完成"))
	var st_col: Color = COL_POS_GREEN if sel_sk == "ready" else (COL_ACCENT_SKY if sel_sk == "active" else (COL_GOLD_TEXT if sel_sk == "available" else COL_MUTED))
	hdr_h.add_child(_make_pill_badge(st_zh, COL_SUBCARD_BG, st_col))
	if sel_trk and sel_sk != "completed":
		hdr_h.add_child(_make_pill_badge("当前HUD追踪", Color(1.0, 0.95, 0.78, 1.0), COL_GOLD_TEXT))

	rv.add_child(_make_label(str(sel_q.get("title_zh", sel_q.get("title", _selected_quest_id))), 20, COL_INK, true, false))

	var desc_lbl: Label = _make_label(str(sel_q.get("desc_zh", sel_q.get("desc", ""))), 14, COL_INK_SEC, false, false)
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rv.add_child(desc_lbl)

	# NPC Location Hints Card
	var giver_id: String = str(sel_q.get("giver_npc_id", sel_q.get("giver", "")))
	var turnin_id: String = str(sel_q.get("turnin_npc_id", sel_q.get("turnin", giver_id)))
	var giver_name: String = str(sel_q.get("giver_name_zh", ""))
	var turnin_name: String = str(sel_q.get("turnin_name_zh", ""))
	var loc_zh: String = str(sel_q.get("location_zh", ""))
	var giver_line: String = giver_name if not giver_name.is_empty() else str(R39_NPC_HINT_MAP.get(giver_id, giver_id))
	var turnin_line: String = turnin_name if not turnin_name.is_empty() else str(R39_NPC_HINT_MAP.get(turnin_id, turnin_id))
	var npc_box: PanelContainer = PanelContainer.new()
	npc_box.add_theme_stylebox_override("panel", _make_panel_box(COL_SKY_STRIP, COL_BORDER_SKY, 1, 10, 12, 8))
	rv.add_child(npc_box)
	var npc_v: VBoxContainer = VBoxContainer.new()
	npc_v.add_theme_constant_override("separation", 3)
	npc_box.add_child(npc_v)
	npc_v.add_child(_make_label("委托人：%s    |    交付人：%s" % [giver_line, turnin_line], 13, COL_INK, true, false))
	var hint_sub: String = ("所在区域：" + loc_zh) if not loc_zh.is_empty() else str(R39_NPC_HINT_MAP.get(turnin_id, ""))
	if not hint_sub.is_empty():
		npc_v.add_child(_make_label(hint_sub, 12, COL_INK_SEC, false, false))

	# Objectives Progress Bars
	var obj_box: PanelContainer = PanelContainer.new()
	obj_box.add_theme_stylebox_override("panel", _make_panel_box(COL_SUBCARD_BG, COL_BORDER_SKY, 1, 10, 12, 10))
	rv.add_child(obj_box)
	var obj_v: VBoxContainer = VBoxContainer.new()
	obj_v.add_theme_constant_override("separation", 8)
	obj_box.add_child(obj_v)
	obj_v.add_child(_make_label("任务目标进度", 15, COL_INK, true, false))

	var objs_arr: Array = sel_q.get("objectives", []) as Array
	if objs_arr.is_empty():
		obj_v.add_child(_make_label("暂无拆分目标", 13, COL_MUTED, false, false))
	else:
		for ov: Variant in objs_arr:
			if not (ov is Dictionary):
				continue
			var od: Dictionary = ov as Dictionary
			var cur: int = int(od.get("cur", od.get("current", 0)))
			var tgt: int = maxi(1, int(od.get("target", od.get("target_count", 1))))
			var done: bool = bool(od.get("done", cur >= tgt))
			var lbl_txt: String = str(od.get("label_zh", od.get("desc_zh", "完成目标")))

			var oh: HBoxContainer = HBoxContainer.new()
			oh.add_theme_constant_override("separation", 8)
			obj_v.add_child(oh)
			var ol: Label = _make_label(("[达成] " if done else "[进行] ") + lbl_txt, 13, COL_POS_GREEN if done else COL_INK, done, false)
			ol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			oh.add_child(ol)
			oh.add_child(_make_label("%d / %d" % [mini(cur, tgt), tgt], 13, COL_POS_GREEN if done else COL_GOLD_TEXT, true, true))

			obj_v.add_child(_make_progress_bar(float(mini(cur, tgt)), float(tgt), COL_HP_GREEN if done else COL_ACCENT_SKY, 8.0))

	# Rewards Preview Card
	var rew_box: PanelContainer = PanelContainer.new()
	rew_box.add_theme_stylebox_override("panel", _make_panel_box(Color(1.0, 0.99, 0.94, 0.98), COL_BORDER_GOLD, 1, 10, 12, 10))
	rv.add_child(rew_box)
	var rew_v: VBoxContainer = VBoxContainer.new()
	rew_v.add_theme_constant_override("separation", 6)
	rew_box.add_child(rew_v)
	rew_v.add_child(_make_label("完成任务报酬预览", 15, COL_GOLD_TEXT, true, false))
	_populate_quest_rewards_preview(rew_v, sel_q)

	# Action Buttons
	var btn_h: HBoxContainer = HBoxContainer.new()
	btn_h.add_theme_constant_override("separation", 10)
	rv.add_child(btn_h)

	var can_track: bool = (sel_sk != "completed") and not sel_trk
	var trk_btn: Button = _make_action_button("正在追踪此任务" if sel_trk else "追踪此任务", can_track, Vector2(180.0, 40.0), 14)
	trk_btn.disabled = not can_track
	var cap_sel_qid: String = _selected_quest_id
	var cap_sel_ttl: String = str(sel_q.get("title_zh", sel_q.get("title", _selected_quest_id)))
	trk_btn.pressed.connect(func() -> void:
		if _rpg.has_method("set_tracked_quest") and bool(_rpg.call("set_tracked_quest", cap_sel_qid)):
			_set_feedback("已将【%s】设为当前追踪目标，并已同步小地图路标！" % cap_sel_ttl, true)
			_rebuild_current_tab()
	)
	btn_h.add_child(trk_btn)

	if sel_sk == "ready":
		btn_h.add_child(_make_label("已达标！可前往【%s】处或冒险者行会交付。" % turnin_line, 12, COL_POS_GREEN, true, false))
	elif sel_sk == "available":
		btn_h.add_child(_make_label("可前往【%s】处对话或冒险者行会公告板接取。" % giver_line, 12, COL_GOLD_TEXT, true, false))


func _resolve_quest_snapshot_menu(raw_item: Variant) -> Dictionary:
	if raw_item is String:
		if _rpg.has_method("get_quest_progress"):
			var pv: Variant = _rpg.call("get_quest_progress", str(raw_item))
			return pv as Dictionary if (pv is Dictionary) else {}
		return {}
	if raw_item is Dictionary:
		var d: Dictionary = (raw_item as Dictionary).duplicate(true)
		var qid: String = str(d.get("quest_id", d.get("id", "")))
		if not d.has("objectives") and qid != "" and _rpg.has_method("get_quest_progress"):
			var pv2: Variant = _rpg.call("get_quest_progress", qid)
			if pv2 is Dictionary and not (pv2 as Dictionary).is_empty():
				return pv2 as Dictionary
		return d
	return {}


func _populate_quest_rewards_preview(parent: VBoxContainer, qsnap: Dictionary) -> void:
	var rew: Dictionary = qsnap.get("rewards", qsnap) as Dictionary
	var r_gold: int = int(rew.get("gold", rew.get("reward_gold", 0)))
	var r_bexp: int = int(rew.get("bonus_exp", rew.get("reward_bonus_exp", 0)))
	parent.add_child(_make_label("金币：%d G    |    宿营奖励经验：%d EXP" % [r_gold, r_bexp], 13, COL_INK, true, false))

	var items: Array = rew.get("items", rew.get("reward_items", [])) as Array
	var equips: Array = rew.get("equips", rew.get("equipment", rew.get("reward_equips", []))) as Array
	var gems: Array = rew.get("gems", rew.get("reward_gems", [])) as Array
	if items.is_empty() and equips.is_empty() and gems.is_empty():
		return

	var loot_h: HBoxContainer = HBoxContainer.new()
	loot_h.add_theme_constant_override("separation", 10)
	parent.add_child(loot_h)

	for ri_v: Variant in items:
		if not (ri_v is Dictionary):
			continue
		var ri: Dictionary = ri_v as Dictionary
		var iid: String = str(ri.get("item_id", ri.get("id", "")))
		var idef: Dictionary = _rpg.get_item_def(iid)
		var pill: HBoxContainer = HBoxContainer.new()
		pill.add_theme_constant_override("separation", 4)
		loot_h.add_child(pill)
		pill.add_child(_make_icon_rect(_resolve_item_icon(idef), 26))
		pill.add_child(_make_label("%s×%d" % [str(idef.get("name_zh", iid)), int(ri.get("qty", 1))], 12, COL_INK_SEC, true, false))

	for re_v: Variant in equips:
		var eq_id: String = str(re_v)
		var edef: Dictionary = _rpg.get_equipment_def(eq_id)
		var pill2: HBoxContainer = HBoxContainer.new()
		pill2.add_theme_constant_override("separation", 4)
		loot_h.add_child(pill2)
		pill2.add_child(_make_icon_rect(_resolve_slot_equipment_icon(str(edef.get("slot", "weapon")), edef), 26))
		pill2.add_child(_make_label(str(edef.get("name_zh", eq_id)), 12, COL_GOLD_TEXT, true, false))

	for rg_v: Variant in gems:
		var gem_id: String = str(rg_v)
		var gdef: Dictionary = _rpg.get_gem_def(gem_id)
		var pill3: HBoxContainer = HBoxContainer.new()
		pill3.add_theme_constant_override("separation", 4)
		loot_h.add_child(pill3)
		pill3.add_child(_make_icon_rect(_resolve_slot_gem_icon(gdef), 26))
		pill3.add_child(_make_label(str(gdef.get("name_zh", gem_id)), 12, COL_ACCENT_SKY, true, false))
