extends RefCounted

## Helper building Tabs 4-6 (Items, Quests, Party/Save/Waystones) for GrowthMenuUI.
## Uses untyped host reference `m: GrowthMenuUI` to avoid cyclic preloads.


func build_tab_items(m) -> void:
	var root_v: VBoxContainer = VBoxContainer.new()
	root_v.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_v.add_theme_constant_override("separation", 12)
	m._body_host.add_child(root_v)

	# Level-2 Category Sub-pills (soft sea-celadon active style)
	var cat_bar: PanelContainer = PanelContainer.new()
	cat_bar.add_theme_stylebox_override("panel", m._make_panel_box(m.COL_SKY_STRIP, m.COL_BORDER_SKY, 1, 10, 10, 8))
	root_v.add_child(cat_bar)

	var cat_h: HBoxContainer = HBoxContainer.new()
	cat_h.add_theme_constant_override("separation", 8)
	cat_bar.add_child(cat_h)

	for c_def: Dictionary in m.ITEM_CATS:
		var cid: String = str(c_def["id"])
		var cnt_items: int = m._rpg.get_items_by_category(cid).size()
		var btn: Button = m._make_action_button("%s (%d)" % [str(c_def["label"]), cnt_items], cid == m._selected_item_cat, Vector2(160.0, 40.0), 15)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		m._style_subtab_pill_button(btn, cid == m._selected_item_cat)
		var cap_cid: String = cid
		btn.pressed.connect(func() -> void:
			m._selected_item_cat = cap_cid
			m._selected_item_id = ""
			m._rebuild_current_tab()
		)
		cat_h.add_child(btn)

	# Body Split: Left (Items Grid + Persistent Bottom 3-Slot Flavor Pouch Strip) | Right (Selected Detail + F1-F4 Quickbar)
	var body_h: HBoxContainer = HBoxContainer.new()
	body_h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_h.add_theme_constant_override("separation", 14)
	root_v.add_child(body_h)

	var items_list: Array[Dictionary] = m._rpg.get_items_by_category(m._selected_item_cat)
	if m._selected_item_id == "" or m._rpg.get_item_count(m._selected_item_id) <= 0:
		if not items_list.is_empty():
			m._selected_item_id = str(items_list[0].get("id", ""))
		else:
			m._selected_item_id = ""

	var left_col: VBoxContainer = VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_col.add_theme_constant_override("separation", 12)
	body_h.add_child(left_col)

	var left_panel: PanelContainer = PanelContainer.new()
	left_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_panel.add_theme_stylebox_override("panel", m._make_panel_box(m.COL_CARD_BG, m.COL_BORDER_SKY, 1, 12, 14, 14))
	left_col.add_child(left_panel)

	var left_inner_v: VBoxContainer = VBoxContainer.new()
	left_inner_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_inner_v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_inner_v.add_theme_constant_override("separation", 10)
	left_panel.add_child(left_inner_v)

	var left_scroll: ScrollContainer = m._make_scroll_container()
	left_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_inner_v.add_child(left_scroll)

	var cat_label_zh: String = "行囊物品"
	for c_meta: Dictionary in m.ITEM_CATS:
		if str(c_meta["id"]) == m._selected_item_cat:
			cat_label_zh = str(c_meta["label"])
			break
	var total_item_qty: int = 0
	for row_q: Dictionary in items_list:
		total_item_qty += int(row_q.get("count", 0))

	if items_list.is_empty():
		var empty_l: Label = m._make_label("该分类当前没有道具，可采集野外资源、开启宝箱或前往各地商铺购入。", 15, m.COL_MUTED, false, false)
		empty_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		left_scroll.add_child(empty_l)
	else:
		var item_grid: GridContainer = GridContainer.new()
		item_grid.columns = 2
		item_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		item_grid.add_theme_constant_override("h_separation", 14)
		item_grid.add_theme_constant_override("v_separation", 14)
		left_scroll.add_child(item_grid)

		for row_dict: Dictionary in items_list:
			var iid: String = str(row_dict.get("id", ""))
			var qty: int = int(row_dict.get("count", 0))
			var rar: String = str(row_dict.get("rarity", "common"))
			var is_sel: bool = (iid == m._selected_item_id)
			var source_zh: String = str(row_dict.get("source_zh", ""))
			var sell_est: int = _get_item_sell_estimate(m, iid, row_dict)
			var accent_col: Color = m._resolve_r40_rarity_accent(rar)

			var icard: PanelContainer = PanelContainer.new()
			icard.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			icard.custom_minimum_size = Vector2(0.0, 128.0 if items_list.size() <= 6 else 108.0)
			icard.clip_contents = true
			var card_sb: StyleBoxFlat = m._make_panel_box(m.COL_HONEY_SEL if is_sel else m.COL_R40_PEARL, m.COL_BORDER_GOLD if is_sel else m.COL_R40_BORDER, 2 if is_sel else 1, 12, 0, 0)
			card_sb.shadow_color = Color(0.22, 0.16, 0.10, 0.09)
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
			pad_m.add_theme_constant_override("margin_left", 16)
			pad_m.add_theme_constant_override("margin_right", 16)
			pad_m.add_theme_constant_override("margin_top", 15)
			pad_m.add_theme_constant_override("margin_bottom", 15)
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
			iframe.add_theme_stylebox_override("panel", m._make_panel_box(m.COL_SUBCARD_BG, accent_col, 2, 10, 5, 5))
			ih.add_child(iframe)
			var iicon: TextureRect = m._make_icon_rect(m._resolve_item_icon(row_dict), 58)
			iicon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			iframe.add_child(iicon)

			var iv: VBoxContainer = VBoxContainer.new()
			iv.mouse_filter = Control.MOUSE_FILTER_IGNORE
			iv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			iv.add_theme_constant_override("separation", 6)
			ih.add_child(iv)

			var itop: HBoxContainer = HBoxContainer.new()
			itop.mouse_filter = Control.MOUSE_FILTER_IGNORE
			itop.add_theme_constant_override("separation", 8)
			iv.add_child(itop)
			var iname: Label = m._make_label(str(row_dict.get("name_zh", iid)), 18, m.COL_R40_TITLE_INK, true, false)
			iname.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			itop.add_child(iname)
			var qty_l: Label = m._make_label("x%d" % qty, 18, m.COL_R40_GOLD_INK, true, false)
			if m._font_num_cjk != null:
				qty_l.add_theme_font_override("font", m._font_num_cjk)
			itop.add_child(qty_l)

			var idesc: Label = m._make_label(UITheme.sanitize_zh_display_text(str(row_dict.get("desc_zh", ""))), 15, m.COL_R40_DESC_INK, false, false)
			idesc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			idesc.add_theme_constant_override("line_spacing", 5)
			iv.add_child(idesc)

			var meta_h: HBoxContainer = HBoxContainer.new()
			meta_h.mouse_filter = Control.MOUSE_FILTER_IGNORE
			meta_h.add_theme_constant_override("separation", 8)
			iv.add_child(meta_h)
			if not source_zh.is_empty():
				var s_lbl: Label = m._make_label("来源：%s" % source_zh, 14, m.COL_R40_SOURCE_INK, false, false)
				s_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				s_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				meta_h.add_child(s_lbl)
			if sell_est > 0:
				meta_h.add_child(m._make_r40_pill("回收 %dG" % sell_est, Color("#FFF6DF"), m.COL_BORDER_GOLD, m.COL_R40_GOLD_INK, 14))
			elif str(row_dict.get("category", "")) == "key":
				meta_h.add_child(m._make_r40_pill("重要珍藏", m.COL_CELADON_BG, m.COL_CELADON_BORDER, m.COL_CELADON_INK, 14))

			var cap_iid: String = iid
			icard.add_child(m._make_overlay_click_button(func() -> void:
				m._selected_item_id = cap_iid
				m._rebuild_current_tab()
			))

	var cat_div: ColorRect = ColorRect.new()
	cat_div.custom_minimum_size = Vector2(0.0, 1.0)
	cat_div.color = Color(0.761, 0.651, 0.451, 0.35)
	left_inner_v.add_child(cat_div)

	var cat_foot: HBoxContainer = HBoxContainer.new()
	cat_foot.add_theme_constant_override("separation", 10)
	left_inner_v.add_child(cat_foot)

	var cat_summary_txt: String = "%s · 共 %d 种物品（累计 %d 件）· 点击查看详情并绑定快捷栏" % [cat_label_zh, items_list.size(), total_item_qty] if not items_list.is_empty() else "%s · 暂无库存 · 可在商铺选购或野外探索获取" % cat_label_zh
	var cat_summary_lbl: Label = m._make_label(cat_summary_txt, 14, m.COL_MUTED, false, false)
	cat_summary_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cat_foot.add_child(cat_summary_lbl)

	var quick_bound_cnt: int = 0
	for qk_id: String in m._rpg.get_quick_items():
		if qk_id != "":
			quick_bound_cnt += 1
	var p_slots_sum: Array[Dictionary] = m._rpg.get_pouch_slots()
	var active_pouch_cnt: int = 0
	for ps_sum: Dictionary in p_slots_sum:
		if str(ps_sum.get("item_id", "")) != "" and float(ps_sum.get("remaining_sec", 0.0)) > 0.0:
			active_pouch_cnt += 1
	if m._selected_item_cat == "pouch":
		cat_foot.add_child(m._make_r40_pill("干粮生效 %d / 3" % active_pouch_cnt, m.COL_CELADON_BG, m.COL_CELADON_BORDER, m.COL_CELADON_INK, 14))
	elif m._selected_item_cat == "consumable" or m._selected_item_cat == "tactical":
		cat_foot.add_child(m._make_r40_pill("快捷栏已配 %d / 4" % quick_bound_cnt, m.COL_CELADON_BG, m.COL_CELADON_BORDER, m.COL_CELADON_INK, 14))

	# Dedicated Persistent Bottom Strip in Left Column: 3-Slot Flavor Pouch (eliminates left empty void & right crowding)
	var p_card: PanelContainer = PanelContainer.new()
	p_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p_card.add_theme_stylebox_override("panel", m._make_panel_box(m.COL_R40_PEARL, m.COL_BORDER_GOLD, 1, 12, 14, 12))
	left_col.add_child(p_card)

	var pv: VBoxContainer = VBoxContainer.new()
	pv.add_theme_constant_override("separation", 10)
	p_card.add_child(pv)

	var p_hdr: HBoxContainer = HBoxContainer.new()
	p_hdr.add_theme_constant_override("separation", 10)
	pv.add_child(p_hdr)
	var p_ttl: Label = m._make_label("风味干粮盒（3 槽 · 全队实时持续增益）", 17, m.COL_R40_TITLE_INK, true, false)
	p_ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p_hdr.add_child(p_ttl)
	p_hdr.add_child(m._make_label("在「风味干粮盒」分类选中点心后点击放入", 14, m.COL_MUTED, false, false))

	var p_slots: Array[Dictionary] = m._rpg.get_pouch_slots()
	var can_assign_pouch: bool = (m._selected_item_id != "" and str(m._rpg.get_item_def(m._selected_item_id).get("category", "")) == "pouch")

	var pouch_grid: GridContainer = GridContainer.new()
	pouch_grid.columns = 3
	pouch_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pouch_grid.add_theme_constant_override("h_separation", 10)
	pv.add_child(pouch_grid)

	for p_idx: int in range(3):
		var ps: Dictionary = p_slots[p_idx] if p_idx < p_slots.size() else {}
		var pid: String = str(ps.get("item_id", ""))
		var rem: float = float(ps.get("remaining_sec", 0.0))
		var active_p: bool = (pid != "" and rem > 0.0)
		var pdef: Dictionary = m._rpg.get_item_def(pid) if active_p else {}

		var prow: PanelContainer = PanelContainer.new()
		prow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		prow.add_theme_stylebox_override("panel", m._make_panel_box(m.COL_HONEY_SEL if active_p else m.COL_SUBCARD_BG, m.COL_BORDER_GOLD if active_p else m.COL_BORDER_SKY, 1, 8, 10, 8))
		pouch_grid.add_child(prow)

		var ph: HBoxContainer = HBoxContainer.new()
		ph.add_theme_constant_override("separation", 8)
		prow.add_child(ph)
		var pic: TextureRect = m._make_icon_rect(m._resolve_item_icon(pdef) if active_p else m._resolve_icon("item_bread"), 38)
		pic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ph.add_child(pic)

		var pinf: VBoxContainer = VBoxContainer.new()
		pinf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pinf.add_theme_constant_override("separation", 2)
		ph.add_child(pinf)

		if active_p:
			var rsec: int = roundi(rem)
			pinf.add_child(m._make_label("%s (%02d:%02d)" % [str(ps.get("name_zh", pid)), rsec / 60, rsec % 60], 14, m.COL_R40_TITLE_INK, true, false))
			pinf.add_child(m._make_label(m._format_mods_list(ps.get("mods", []) as Array), 14, m.COL_POS_GREEN, false, false))
		else:
			pinf.add_child(m._make_label("干粮槽 %d（空闲）" % (p_idx + 1), 14, m.COL_MUTED, true, false))
			pinf.add_child(m._make_label("待放入烘焙美食", 14, m.COL_MUTED, false, false))

		var put_btn: Button = m._make_action_button("放入", can_assign_pouch, Vector2(72.0, 34.0), 14)
		put_btn.disabled = not can_assign_pouch
		var cap_pidx: int = p_idx
		put_btn.pressed.connect(func() -> void:
			var pres: Dictionary = m._rpg.equip_pouch_item(cap_pidx, m._selected_item_id)
			if bool(pres.get("ok", false)):
				m._set_feedback("已在干粮槽 %d 放入【%s】" % [cap_pidx + 1, str(m._rpg.get_item_def(m._selected_item_id).get("name_zh", m._selected_item_id))], true)
			else:
				m._set_feedback("放入失败：%s" % m._translate_reason(str(pres.get("reason", ""))), false)
			m._rebuild_current_tab()
		)
		ph.add_child(put_btn)

	# Right Column: Focused cleanly on Selected Item Action + F1-F4 Quickbar with comfortable breathing room
	var right_v: VBoxContainer = VBoxContainer.new()
	right_v.custom_minimum_size = Vector2(540.0, 0.0)
	right_v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_v.add_theme_constant_override("separation", 12)
	body_h.add_child(right_v)

	var sel_card: PanelContainer = PanelContainer.new()
	sel_card.add_theme_stylebox_override("panel", m._make_panel_box(m.COL_R40_PEARL, m.COL_BORDER_GOLD, 1, 12, 16, 14))
	right_v.add_child(sel_card)

	var sel_v: VBoxContainer = VBoxContainer.new()
	sel_v.add_theme_constant_override("separation", 10)
	sel_card.add_child(sel_v)

	var can_assign_quick: bool = false
	if m._selected_item_id != "":
		var idef: Dictionary = m._rpg.get_item_def(m._selected_item_id)
		var cat_s: String = str(idef.get("category", ""))
		var src_sel: String = str(idef.get("source_zh", ""))
		var sell_sel: int = _get_item_sell_estimate(m, m._selected_item_id, idef)
		can_assign_quick = (cat_s == "consumable" or cat_s == "tactical") and bool(idef.get("usable_in_combat", false))

		var sh: HBoxContainer = HBoxContainer.new()
		sh.add_theme_constant_override("separation", 12)
		sel_v.add_child(sh)

		var s_frame: PanelContainer = PanelContainer.new()
		s_frame.custom_minimum_size = Vector2(70.0, 70.0)
		s_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		s_frame.add_theme_stylebox_override("panel", m._make_panel_box(m.COL_SUBCARD_BG, m._resolve_r40_rarity_accent(str(idef.get("rarity", "common"))), 2, 12, 5, 5))
		sh.add_child(s_frame)
		var s_ic: TextureRect = m._make_icon_rect(m._resolve_item_icon(idef), 60)
		s_ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		s_frame.add_child(s_ic)

		var sv: VBoxContainer = VBoxContainer.new()
		sv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sv.add_theme_constant_override("separation", 4)
		sh.add_child(sv)
		sv.add_child(m._make_label("%s  (持有 x%d)" % [str(idef.get("name_zh", m._selected_item_id)), m._rpg.get_item_count(m._selected_item_id)], 19, m.COL_R40_TITLE_INK, true, false))
		var sd: Label = m._make_label(UITheme.sanitize_zh_display_text(str(idef.get("desc_zh", ""))), 15, m.COL_R40_DESC_INK, false, false)
		sd.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sd.add_theme_constant_override("line_spacing", 5)
		sv.add_child(sd)

		var tag_parts: Array[String] = []
		if not src_sel.is_empty():
			tag_parts.append("来源：" + src_sel)
		if sell_sel > 0:
			tag_parts.append("商铺回收约 %d G" % sell_sel)
		if not tag_parts.is_empty():
			var tag_l: Label = m._make_label("  ·  ".join(tag_parts), 14, m.COL_R40_SOURCE_INK, false, false)
			tag_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			sv.add_child(tag_l)

		var field_ok: bool = bool(idef.get("usable_in_field", false))
		var scope: String = str(idef.get("target_scope", "none"))
		if cat_s == "consumable" and field_ok and scope == "single_ally":
			var t_h: HBoxContainer = HBoxContainer.new()
			t_h.add_theme_constant_override("separation", 6)
			sel_v.add_child(t_h)
			for thid: String in m._rpg.get_hero_order():
				var tst: Dictionary = m._rpg.get_hero_stats(thid)
				var tbtn: Button = m._make_action_button("%s %d/%d" % [str(tst.get("name_zh", thid)), int(tst.get("hp", 0)), int(tst.get("max_hp", 1))], thid == m._item_target_hero_id, Vector2(0.0, 36.0), 14)
				tbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				var cap_thid: String = thid
				tbtn.pressed.connect(func() -> void:
					m._item_target_hero_id = cap_thid
					m._rebuild_current_tab()
				)
				t_h.add_child(tbtn)

		if field_ok and (cat_s == "consumable" or cat_s == "pouch"):
			var use_lbl: String = "放入干粮盒并激活" if cat_s == "pouch" else "立即在探索中使用"
			var ubtn: Button = m._make_action_button(use_lbl, true, Vector2(0.0, 42.0), 15)
			var cap_use_id: String = m._selected_item_id
			var cap_use_nm: String = str(idef.get("name_zh", cap_use_id))
			ubtn.pressed.connect(func() -> void:
				var ures: Dictionary = m._rpg.use_item(cap_use_id, m._item_target_hero_id, false)
				if bool(ures.get("ok", false)):
					m._set_feedback("已使用【%s】" % cap_use_nm, true)
				else:
					m._set_feedback("无法使用：%s" % m._translate_reason(str(ures.get("reason", ""))), false)
				m._rebuild_current_tab()
			)
			sel_v.add_child(ubtn)
	else:
		sel_v.add_child(m._make_label("请选择左侧道具查看详情、使用或装配至 F1–F4 快捷栏", 15, m.COL_MUTED, false, false))

	# 4-Slot Quickbar (F1-F4) with generous breathing room
	var qb_card: PanelContainer = PanelContainer.new()
	qb_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	qb_card.add_theme_stylebox_override("panel", m._make_panel_box(m.COL_R40_PEARL, m.COL_BORDER_SKY, 1, 12, 16, 14))
	right_v.add_child(qb_card)

	var qb_v: VBoxContainer = VBoxContainer.new()
	qb_v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	qb_v.add_theme_constant_override("separation", 10)
	qb_card.add_child(qb_v)
	qb_v.add_child(m._make_label("快捷栏配置 [F1 – F4 / 战斗 5–8]", 17, m.COL_R40_TITLE_INK, true, false))

	var quick_arr: Array[String] = m._rpg.get_quick_items()
	for q_idx: int in range(4):
		var qid: String = quick_arr[q_idx] if q_idx < quick_arr.size() else ""
		var qdef: Dictionary = m._rpg.get_item_def(qid) if qid != "" else {}
		var qrow: PanelContainer = PanelContainer.new()
		qrow.custom_minimum_size = Vector2(0.0, 62.0)
		qrow.add_theme_stylebox_override("panel", m._make_panel_box(m.COL_SUBCARD_BG, m.COL_BORDER_SKY, 1, 10, 12, 10))
		qb_v.add_child(qrow)

		var qh: HBoxContainer = HBoxContainer.new()
		qh.add_theme_constant_override("separation", 10)
		qrow.add_child(qh)
		qh.add_child(m._make_r40_pill("F%d" % (q_idx + 1), m.COL_CELADON_BG, m.COL_CELADON_BORDER, m.COL_CELADON_INK, 14))
		var qic: TextureRect = m._make_icon_rect(m._resolve_item_icon(qdef) if qid != "" else m._resolve_icon("ui_bag"), 38)
		qic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		qh.add_child(qic)
		var qname_l: Label = m._make_label(
			("%s (x%d)" % [str(qdef.get("name_zh", qid)), m._rpg.get_item_count(qid)]) if qid != "" else "（空快捷槽）",
			15,
			m.COL_R40_TITLE_INK if qid != "" else m.COL_MUTED,
			true,
			false
		)
		qname_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		qh.add_child(qname_l)

		var set_btn: Button = m._make_action_button("绑F%d" % (q_idx + 1), can_assign_quick, Vector2(78.0, 36.0), 14)
		set_btn.disabled = not can_assign_quick
		var cap_qidx: int = q_idx
		set_btn.pressed.connect(func() -> void:
			_bind_quick_slot(m, cap_qidx, m._selected_item_id)
		)
		qh.add_child(set_btn)

		if qid != "":
			var clr_btn: Button = m._make_action_button("清空", false, Vector2(68.0, 36.0), 14)
			clr_btn.pressed.connect(func() -> void:
				_bind_quick_slot(m, cap_qidx, "")
			)
			qh.add_child(clr_btn)

	var qb_spacer: Control = Control.new()
	qb_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	qb_v.add_child(qb_spacer)

	var qb_tip: Label = m._make_label("快捷提示：探索时按 [F1–F4] 即刻使用，战斗中按数字键 [5–8] 投掷或服药，不占队友行动回合。", 14, m.COL_MUTED, false, false)
	qb_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	qb_tip.add_theme_constant_override("line_spacing", 4)
	qb_v.add_child(qb_tip)


func _bind_quick_slot(m, slot_idx: int, item_id: String) -> void:
	var ok: bool = false
	if m._rpg.has_method("set_quick_item_slot"):
		ok = bool(m._rpg.call("set_quick_item_slot", slot_idx, item_id))
	else:
		ok = m._rpg.set_quick_item(slot_idx, item_id)
	if ok:
		if item_id.is_empty():
			m._set_feedback("已清空快捷槽 F%d" % (slot_idx + 1), true)
		else:
			var nm: String = str(m._rpg.get_item_def(item_id).get("name_zh", item_id))
			m._set_feedback("已将【%s】绑定至快捷槽 F%d" % [nm, slot_idx + 1], true)
	else:
		m._set_feedback("绑定快捷槽失败", false)
	m._rebuild_current_tab()


func _get_item_sell_estimate(m, item_id: String, idef: Dictionary) -> int:
	if m._rpg.has_method("get_sell_price"):
		return int(m._rpg.call("get_sell_price", "item", item_id))
	if str(idef.get("category", "")) == "key":
		return 0
	return int(idef.get("sell_price", maxi(0, int(idef.get("price", 0)) / 2)))


func build_tab_quests(m) -> void:
	var body_h: HBoxContainer = HBoxContainer.new()
	body_h.set_anchors_preset(Control.PRESET_FULL_RECT)
	body_h.add_theme_constant_override("separation", 14)
	m._body_host.add_child(body_h)

	if not m._rpg.has_method("get_all_quests_grouped"):
		var fallback_p: PanelContainer = PanelContainer.new()
		fallback_p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fallback_p.size_flags_vertical = Control.SIZE_EXPAND_FILL
		fallback_p.add_theme_stylebox_override("panel", m._make_panel_box(m.COL_CARD_BG, m.COL_BORDER_SKY, 1, 12, 16, 14))
		body_h.add_child(fallback_p)
		fallback_p.add_child(m._make_label("正在加载任务日志系统...", 16, m.COL_MUTED, true, false))
		return

	var grouped_v: Variant = m._rpg.call("get_all_quests_grouped")
	var grouped: Dictionary = grouped_v as Dictionary if (grouped_v is Dictionary) else {}
	var tracked_id: String = str(m._rpg.call("get_tracked_quest_id")) if m._rpg.has_method("get_tracked_quest_id") else ""

	var sections: Array[Dictionary] = [
		{"key": "ready", "title": "可交付", "col": m.COL_POS_GREEN},
		{"key": "active", "title": "进行中", "col": m.COL_ACCENT_SKY},
		{"key": "available", "title": "可接取", "col": m.COL_GOLD_TEXT},
		{"key": "completed", "title": "已完成", "col": m.COL_MUTED},
	]

	var all_snaps: Dictionary = {}
	var ordered_ids: Array[String] = []
	for sec: Dictionary in sections:
		var sk: String = str(sec["key"])
		var raw_arr: Array = grouped.get(sk, []) as Array if (grouped.get(sk, []) is Array) else []
		for qv: Variant in raw_arr:
			var qsnap: Dictionary = _resolve_quest_snapshot_menu(m, qv)
			var qid: String = str(qsnap.get("quest_id", qsnap.get("id", "")))
			if qid.is_empty():
				continue
			qsnap["_group_status"] = sk
			all_snaps[qid] = qsnap
			ordered_ids.append(qid)

	if m._selected_quest_id.is_empty() or not all_snaps.has(m._selected_quest_id):
		if not tracked_id.is_empty() and all_snaps.has(tracked_id):
			m._selected_quest_id = tracked_id
		elif not ordered_ids.is_empty():
			m._selected_quest_id = ordered_ids[0]
		else:
			m._selected_quest_id = ""

	# Left Column: Grouped Quest List
	var left_panel: PanelContainer = PanelContainer.new()
	left_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_panel.add_theme_stylebox_override("panel", m._make_panel_box(m.COL_CARD_BG, m.COL_BORDER_SKY, 1, 12, 12, 12))
	body_h.add_child(left_panel)

	var left_scroll: ScrollContainer = m._make_scroll_container()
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
		sec_h.add_child(m._make_label("%s (%d)" % [str(sec["title"]), raw_arr.size()], 15, sec["col"] as Color, true, false))

		for qv: Variant in raw_arr:
			var qid_tmp: String = str((qv as Dictionary).get("quest_id", (qv as Dictionary).get("id", ""))) if (qv is Dictionary) else str(qv)
			if not all_snaps.has(qid_tmp):
				continue
			var qsnap: Dictionary = all_snaps[qid_tmp] as Dictionary
			var title_zh: String = str(qsnap.get("title_zh", qsnap.get("title", qid_tmp)))
			var is_main: bool = bool(qsnap.get("is_main", str(qsnap.get("quest_type", qsnap.get("type", ""))) == "main" or qid_tmp.begins_with("q_main")))
			var is_sel: bool = (qid_tmp == m._selected_quest_id)
			var is_trk: bool = (qid_tmp == tracked_id)

			var card_bg: Color = Color(0.914, 0.969, 0.933, 0.98) if sk == "ready" else (m.COL_HONEY_SEL if is_sel else m.COL_SUBCARD_BG)
			var card_bd: Color = m.COL_BORDER_GOLD if is_sel else (m.COL_HP_GREEN if sk == "ready" else m.COL_BORDER_SKY)
			var qcard: PanelContainer = PanelContainer.new()
			qcard.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			qcard.add_theme_stylebox_override("panel", m._make_panel_box(card_bg, card_bd, 2 if is_sel else 1, 10, 10, 8))
			left_v.add_child(qcard)

			var qrow: VBoxContainer = VBoxContainer.new()
			qrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
			qrow.add_theme_constant_override("separation", 4)
			qcard.add_child(qrow)

			var qtop: HBoxContainer = HBoxContainer.new()
			qtop.mouse_filter = Control.MOUSE_FILTER_IGNORE
			qtop.add_theme_constant_override("separation", 6)
			qrow.add_child(qtop)
			qtop.add_child(m._make_pill_badge("主线" if is_main else "支线", Color(0.996, 0.957, 0.851, 1.0) if is_main else m.COL_CELADON_BG, m.COL_GOLD_TEXT if is_main else m.COL_CELADON_INK))
			var ttl_l: Label = m._make_label(title_zh, 15, m.COL_INK, true, false)
			ttl_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			qtop.add_child(ttl_l)
			if is_trk and sk != "completed":
				qtop.add_child(m._make_pill_badge("追踪中", Color(1.0, 0.957, 0.824, 1.0), m.COL_GOLD_TEXT))
			qtop.add_child(m._make_pill_badge(str(sec["title"]), m.COL_CARD_BG, sec["col"] as Color))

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
					var pb: ProgressBar = m._make_progress_bar(float(total_cur), float(total_tgt), m.COL_HP_GREEN if sk == "ready" else m.COL_ACCENT_SKY, 6.0)
					pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
					pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
					pb_row.add_child(pb)
					pb_row.add_child(m._make_label("%d/%d" % [total_cur, total_tgt], 12, m.COL_INK_SEC, true, true))

			var cap_qid: String = qid_tmp
			qcard.add_child(m._make_overlay_click_button(func() -> void:
				m._selected_quest_id = cap_qid
				m._rebuild_current_tab()
			))

	# Right Column: Selected Quest Detail
	var right_panel: PanelContainer = PanelContainer.new()
	right_panel.custom_minimum_size = Vector2(540.0, 0.0)
	right_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_panel.add_theme_stylebox_override("panel", m._make_panel_box(m.COL_CARD_BG, m.COL_BORDER_GOLD, 1, 12, 14, 12))
	body_h.add_child(right_panel)

	var right_scroll: ScrollContainer = m._make_scroll_container()
	right_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_panel.add_child(right_scroll)

	var rv: VBoxContainer = VBoxContainer.new()
	rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rv.add_theme_constant_override("separation", 10)
	right_scroll.add_child(rv)

	if m._selected_quest_id.is_empty() or not all_snaps.has(m._selected_quest_id):
		rv.add_child(m._make_label("请选择左侧任务查看目标进度、委托人位置与奖励。", 15, m.COL_MUTED, false, false))
		return

	var sel_q: Dictionary = all_snaps[m._selected_quest_id] as Dictionary
	var sel_sk: String = str(sel_q.get("_group_status", "active"))
	var sel_main: bool = bool(sel_q.get("is_main", str(sel_q.get("quest_type", sel_q.get("type", ""))) == "main" or m._selected_quest_id.begins_with("q_main")))
	var sel_trk: bool = (m._selected_quest_id == tracked_id)

	var hdr_h: HBoxContainer = HBoxContainer.new()
	hdr_h.add_theme_constant_override("separation", 8)
	rv.add_child(hdr_h)
	hdr_h.add_child(m._make_pill_badge("主线任务" if sel_main else "支线任务", Color(0.996, 0.957, 0.851, 1.0) if sel_main else m.COL_CELADON_BG, m.COL_GOLD_TEXT if sel_main else m.COL_CELADON_INK))
	var st_zh: String = "可交付" if sel_sk == "ready" else ("进行中" if sel_sk == "active" else ("可接取" if sel_sk == "available" else "已完成"))
	var st_col: Color = m.COL_POS_GREEN if sel_sk == "ready" else (m.COL_CELADON_INK if sel_sk == "active" else (m.COL_GOLD_TEXT if sel_sk == "available" else m.COL_MUTED))
	hdr_h.add_child(m._make_pill_badge(st_zh, m.COL_SUBCARD_BG, st_col))
	if sel_trk and sel_sk != "completed":
		hdr_h.add_child(m._make_pill_badge("当前HUD追踪", Color(1.0, 0.957, 0.824, 1.0), m.COL_GOLD_TEXT))

	rv.add_child(m._make_label(str(sel_q.get("title_zh", sel_q.get("title", m._selected_quest_id))), 20, m.COL_INK, true, false))

	var desc_lbl: Label = m._make_label(UITheme.sanitize_zh_display_text(str(sel_q.get("desc_zh", sel_q.get("desc", "")))), 14, m.COL_INK_SEC, false, false)
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rv.add_child(desc_lbl)

	# NPC Location Hints Card
	var giver_id: String = str(sel_q.get("giver_npc_id", sel_q.get("giver", "")))
	var turnin_id: String = str(sel_q.get("turnin_npc_id", sel_q.get("turnin", giver_id)))
	var giver_name: String = str(sel_q.get("giver_name_zh", ""))
	var turnin_name: String = str(sel_q.get("turnin_name_zh", ""))
	var loc_zh: String = str(sel_q.get("location_zh", ""))
	var giver_line: String = giver_name if not giver_name.is_empty() else str(m.R39_NPC_HINT_MAP.get(giver_id, giver_id))
	var turnin_line: String = turnin_name if not turnin_name.is_empty() else str(m.R39_NPC_HINT_MAP.get(turnin_id, turnin_id))
	var npc_box: PanelContainer = PanelContainer.new()
	npc_box.add_theme_stylebox_override("panel", m._make_panel_box(m.COL_SKY_STRIP, m.COL_BORDER_SKY, 1, 10, 12, 8))
	rv.add_child(npc_box)
	var npc_v: VBoxContainer = VBoxContainer.new()
	npc_v.add_theme_constant_override("separation", 3)
	npc_box.add_child(npc_v)
	npc_v.add_child(m._make_label("委托人：%s    |    交付人：%s" % [giver_line, turnin_line], 13, m.COL_INK, true, false))
	var hint_sub: String = ("所在区域：" + loc_zh) if not loc_zh.is_empty() else str(m.R39_NPC_HINT_MAP.get(turnin_id, ""))
	if not hint_sub.is_empty():
		npc_v.add_child(m._make_label(hint_sub, 12, m.COL_INK_SEC, false, false))

	# Objectives Progress Bars
	var obj_box: PanelContainer = PanelContainer.new()
	obj_box.add_theme_stylebox_override("panel", m._make_panel_box(m.COL_SUBCARD_BG, m.COL_BORDER_SKY, 1, 10, 12, 10))
	rv.add_child(obj_box)
	var obj_v: VBoxContainer = VBoxContainer.new()
	obj_v.add_theme_constant_override("separation", 8)
	obj_box.add_child(obj_v)
	obj_v.add_child(m._make_label("任务目标进度", 15, m.COL_INK, true, false))

	var objs_arr: Array = sel_q.get("objectives", []) as Array
	if objs_arr.is_empty():
		obj_v.add_child(m._make_label("暂无拆分目标", 13, m.COL_MUTED, false, false))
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
			var ol: Label = m._make_label(("[达成] " if done else "[进行] ") + lbl_txt, 13, m.COL_POS_GREEN if done else m.COL_INK, done, false)
			ol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			oh.add_child(ol)
			oh.add_child(m._make_label("%d / %d" % [mini(cur, tgt), tgt], 13, m.COL_POS_GREEN if done else m.COL_GOLD_TEXT, true, true))

			obj_v.add_child(m._make_progress_bar(float(mini(cur, tgt)), float(tgt), m.COL_HP_GREEN if done else m.COL_ACCENT_SKY, 8.0))

	# Rewards Preview Card
	var rew_box: PanelContainer = PanelContainer.new()
	rew_box.add_theme_stylebox_override("panel", m._make_panel_box(Color(1.0, 0.99, 0.94, 0.98), m.COL_BORDER_GOLD, 1, 10, 12, 10))
	rv.add_child(rew_box)
	var rew_v: VBoxContainer = VBoxContainer.new()
	rew_v.add_theme_constant_override("separation", 6)
	rew_box.add_child(rew_v)
	rew_v.add_child(m._make_label("完成任务报酬预览", 15, m.COL_GOLD_TEXT, true, false))
	_populate_quest_rewards_preview(m, rew_v, sel_q)

	# Action Buttons
	var btn_h: HBoxContainer = HBoxContainer.new()
	btn_h.add_theme_constant_override("separation", 10)
	rv.add_child(btn_h)

	var can_track: bool = (sel_sk != "completed") and not sel_trk
	var trk_btn: Button = m._make_action_button("正在追踪此任务" if sel_trk else "追踪此任务", can_track, Vector2(180.0, 40.0), 14)
	trk_btn.disabled = not can_track
	var cap_sel_qid: String = m._selected_quest_id
	var cap_sel_ttl: String = str(sel_q.get("title_zh", sel_q.get("title", m._selected_quest_id)))
	trk_btn.pressed.connect(func() -> void:
		if m._rpg.has_method("set_tracked_quest") and bool(m._rpg.call("set_tracked_quest", cap_sel_qid)):
			m._set_feedback("已将【%s】设为当前追踪目标，并已同步小地图路标！" % cap_sel_ttl, true)
			m._rebuild_current_tab()
	)
	btn_h.add_child(trk_btn)

	if sel_sk == "ready":
		btn_h.add_child(m._make_label("已达标！可前往【%s】处或冒险者行会交付。" % turnin_line, 12, m.COL_POS_GREEN, true, false))
	elif sel_sk == "available":
		btn_h.add_child(m._make_label("可前往【%s】处对话或冒险者行会公告板接取。" % giver_line, 12, m.COL_GOLD_TEXT, true, false))


func _resolve_quest_snapshot_menu(m, raw_item: Variant) -> Dictionary:
	if raw_item is String:
		if m._rpg.has_method("get_quest_progress"):
			var pv: Variant = m._rpg.call("get_quest_progress", str(raw_item))
			return pv as Dictionary if (pv is Dictionary) else {}
		return {}
	if raw_item is Dictionary:
		var d: Dictionary = (raw_item as Dictionary).duplicate(true)
		var qid: String = str(d.get("quest_id", d.get("id", "")))
		if not d.has("objectives") and qid != "" and m._rpg.has_method("get_quest_progress"):
			var pv2: Variant = m._rpg.call("get_quest_progress", qid)
			if pv2 is Dictionary and not (pv2 as Dictionary).is_empty():
				return pv2 as Dictionary
		return d
	return {}


func _populate_quest_rewards_preview(m, parent: VBoxContainer, qsnap: Dictionary) -> void:
	var rew: Dictionary = qsnap.get("rewards", qsnap) as Dictionary
	var r_gold: int = int(rew.get("gold", rew.get("reward_gold", 0)))
	var r_bexp: int = int(rew.get("bonus_exp", rew.get("reward_bonus_exp", 0)))
	parent.add_child(m._make_label("金币：%d G    |    宿营奖励经验：%d EXP" % [r_gold, r_bexp], 13, m.COL_INK, true, false))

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
		var idef: Dictionary = m._rpg.get_item_def(iid)
		var pill: HBoxContainer = HBoxContainer.new()
		pill.add_theme_constant_override("separation", 4)
		loot_h.add_child(pill)
		pill.add_child(m._make_icon_rect(m._resolve_item_icon(idef), 26))
		pill.add_child(m._make_label("%s×%d" % [str(idef.get("name_zh", iid)), int(ri.get("qty", 1))], 12, m.COL_INK_SEC, true, false))

	for re_v: Variant in equips:
		var eq_id: String = str(re_v)
		var edef: Dictionary = m._rpg.get_equipment_def(eq_id)
		var pill2: HBoxContainer = HBoxContainer.new()
		pill2.add_theme_constant_override("separation", 4)
		loot_h.add_child(pill2)
		pill2.add_child(m._make_icon_rect(m._resolve_slot_equipment_icon(str(edef.get("slot", "weapon")), edef), 26))
		pill2.add_child(m._make_label(str(edef.get("name_zh", eq_id)), 12, m.COL_GOLD_TEXT, true, false))

	for rg_v: Variant in gems:
		var gem_id: String = str(rg_v)
		var gdef: Dictionary = m._rpg.get_gem_def(gem_id)
		var pill3: HBoxContainer = HBoxContainer.new()
		pill3.add_theme_constant_override("separation", 4)
		loot_h.add_child(pill3)
		pill3.add_child(m._make_icon_rect(m._resolve_slot_gem_icon(gdef), 26))
		pill3.add_child(m._make_label(str(gdef.get("name_zh", gem_id)), 12, m.COL_ACCENT_SKY, true, false))


func build_tab_party_save(m) -> void:
	var body_h: HBoxContainer = HBoxContainer.new()
	body_h.set_anchors_preset(Control.PRESET_FULL_RECT)
	body_h.add_theme_constant_override("separation", 14)
	m._body_host.add_child(body_h)

	# Left: 4-Hero Roster Manager
	var party_panel: PanelContainer = PanelContainer.new()
	party_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	party_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	party_panel.add_theme_stylebox_override("panel", m._make_panel_box(m.COL_CARD_BG, m.COL_BORDER_SKY, 1, 14, 14, 12))
	body_h.add_child(party_panel)

	var party_scroll: ScrollContainer = m._make_scroll_container()
	party_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	party_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	party_panel.add_child(party_scroll)

	var pv: VBoxContainer = VBoxContainer.new()
	pv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pv.add_theme_constant_override("separation", 10)
	party_scroll.add_child(pv)

	pv.add_child(m._make_label("出战编队与领队调度（实时同步 3D 场景小队）", 18, m.COL_INK, true, false))

	var squad: Array[String] = m._rpg.get_active_squad()
	var reserve: Array[String] = m._rpg.get_reserve_heroes()
	var leader_id: String = m._rpg.get_leader_id()
	var reserve_first: String = reserve[0] if not reserve.is_empty() else ""

	for s_idx: int in range(squad.size()):
		var hid: String = squad[s_idx]
		var st: Dictionary = m._rpg.get_hero_stats(hid)
		var is_lead: bool = (hid == leader_id)

		var scard: PanelContainer = PanelContainer.new()
		scard.add_theme_stylebox_override("panel", m._make_panel_box(Color(1.0, 0.99, 0.94, 0.98) if is_lead else m.COL_SUBCARD_BG, m.COL_BORDER_GOLD if is_lead else m.COL_BORDER_SKY, 2 if is_lead else 1, 10, 12, 10))
		scard.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pv.add_child(scard)

		var sh: HBoxContainer = HBoxContainer.new()
		sh.add_theme_constant_override("separation", 12)
		scard.add_child(sh)

		sh.add_child(m._make_icon_rect(m._resolve_portrait(hid), 64))

		var sv: VBoxContainer = VBoxContainer.new()
		sv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sv.add_theme_constant_override("separation", 3)
		sh.add_child(sv)

		var sh_top: HBoxContainer = HBoxContainer.new()
		sh_top.add_theme_constant_override("separation", 8)
		sv.add_child(sh_top)
		sh_top.add_child(m._make_pill_badge("出战 %d 号位" % (s_idx + 1), m.COL_CELADON_BG, m.COL_CELADON_INK))
		sh_top.add_child(m._make_icon_rect(m._resolve_role_icon(str(st.get("role", "attacker"))), 20))
		sh_top.add_child(m._make_label(str(st.get("name_zh", hid)), 17, m.COL_INK, true, false))
		sh_top.add_child(m._make_label("Lv.%d" % int(st.get("level", 1)), 15, m.COL_CELADON_INK, true, true))
		if is_lead:
			sh_top.add_child(m._make_pill_badge("当前领队", Color(0.996, 0.945, 0.816, 1.0), m.COL_GOLD_TEXT))

		sv.add_child(m._make_label("HP %d/%d  |  攻击 %d  |  魔力 %d  |  防御 %d  |  敏捷 %d" % [
			int(st.get("hp", 0)), int(st.get("max_hp", 1)),
			int(st.get("atk", 0)), int(st.get("mag", 0)),
			int(st.get("def", 0)), int(st.get("agi", 0)),
		], 13, m.COL_INK_SEC, false, false))

		var btn_col: VBoxContainer = VBoxContainer.new()
		btn_col.add_theme_constant_override("separation", 5)
		sh.add_child(btn_col)

		var lead_btn: Button = m._make_action_button("领队中" if is_lead else "设为领队", not is_lead, Vector2(118.0, 32.0), 13)
		lead_btn.disabled = is_lead
		var cap_lhid: String = hid
		var cap_lname: String = str(st.get("name_zh", hid))
		lead_btn.pressed.connect(func() -> void:
			if m._rpg.set_leader(cap_lhid):
				m.squad_changed.emit()
				m._set_feedback("已将 %s 设为探索与战斗领队！" % cap_lname, true)
				m._rebuild_current_tab()
		)
		btn_col.add_child(lead_btn)

		if reserve_first != "":
			var rname: String = str(m._rpg.get_hero_stats(reserve_first).get("name_zh", reserve_first))
			var swap_btn: Button = m._make_action_button("换入 %s" % rname, true, Vector2(118.0, 32.0), 12)
			var cap_sidx: int = s_idx
			var cap_rfirst: String = reserve_first
			swap_btn.pressed.connect(func() -> void:
				if m._rpg.swap_squad_member(cap_sidx, cap_rfirst):
					m.squad_changed.emit()
					m._set_feedback("已将 %s 调入出战小队 %d 号位！" % [rname, cap_sidx + 1], true)
					m._rebuild_current_tab()
			)
			btn_col.add_child(swap_btn)

	pv.add_child(m._make_label("后备席同伴（可随时一键轮换入队）", 16, m.COL_INK_SEC, true, false))
	for rid: String in reserve:
		var rst: Dictionary = m._rpg.get_hero_stats(rid)
		var rcard: PanelContainer = PanelContainer.new()
		rcard.add_theme_stylebox_override("panel", m._make_panel_box(m.COL_CARD_BG, m.COL_BORDER_SKY, 1, 10, 12, 10))
		rcard.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pv.add_child(rcard)

		var rh: HBoxContainer = HBoxContainer.new()
		rh.add_theme_constant_override("separation", 12)
		rcard.add_child(rh)
		rh.add_child(m._make_icon_rect(m._resolve_portrait(rid), 58))

		var rv: VBoxContainer = VBoxContainer.new()
		rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rv.add_theme_constant_override("separation", 4)
		rh.add_child(rv)
		rv.add_child(m._make_label("%s  (%s)  Lv.%d" % [str(rst.get("name_zh", rid)), str(rst.get("role_zh", "")), int(rst.get("level", 1))], 16, m.COL_INK, true, false))
		rv.add_child(m._make_label("HP %d/%d  |  攻击 %d  |  魔力 %d  |  敏捷 %d" % [
			int(rst.get("hp", 0)), int(rst.get("max_hp", 1)),
			int(rst.get("atk", 0)), int(rst.get("mag", 0)), int(rst.get("agi", 0)),
		], 13, m.COL_MUTED, false, false))

		var swap_h: HBoxContainer = HBoxContainer.new()
		swap_h.add_theme_constant_override("separation", 6)
		rv.add_child(swap_h)
		for target_idx: int in range(squad.size()):
			var sb: Button = m._make_action_button("替换%d号位" % (target_idx + 1), true, Vector2(96.0, 30.0), 12)
			var cap_ti: int = target_idx
			var cap_rid: String = rid
			var cap_rnm: String = str(rst.get("name_zh", rid))
			sb.pressed.connect(func() -> void:
				if m._rpg.swap_squad_member(cap_ti, cap_rid):
					m.squad_changed.emit()
					m._set_feedback("已将 %s 调入出战 %d 号位！" % [cap_rnm, cap_ti + 1], true)
					m._rebuild_current_tab()
			)
			swap_h.add_child(sb)

	# Right: Waystone Fast-Travel Card + Save / Load Slots
	var save_panel: PanelContainer = PanelContainer.new()
	save_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	save_panel.add_theme_stylebox_override("panel", m._make_panel_box(m.COL_CARD_BG, m.COL_BORDER_SKY, 1, 14, 14, 12))
	body_h.add_child(save_panel)

	var save_scroll: ScrollContainer = m._make_scroll_container()
	save_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	save_panel.add_child(save_scroll)

	var sv_root: VBoxContainer = VBoxContainer.new()
	sv_root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sv_root.add_theme_constant_override("separation", 10)
	save_scroll.add_child(sv_root)

	sv_root.add_child(_build_waystones_card(m))
	sv_root.add_child(m._make_label("冒险档案管理", 18, m.COL_INK, true, false))

	for slot_cfg: Dictionary in m.SAVE_SLOTS:
		var spath: String = str(slot_cfg["path"])
		var is_manual: bool = bool(slot_cfg["manual"])
		var meta: Dictionary = m._peek_save_metadata(spath)
		var has_save: bool = not meta.is_empty()

		var card: PanelContainer = PanelContainer.new()
		card.add_theme_stylebox_override("panel", m._make_panel_box(m.COL_SUBCARD_BG if has_save else m.COL_CARD_BG, m.COL_BORDER_GOLD if has_save else m.COL_BORDER_SKY, 1, 10, 12, 10))
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sv_root.add_child(card)

		var ch: HBoxContainer = HBoxContainer.new()
		ch.add_theme_constant_override("separation", 10)
		card.add_child(ch)

		var lead_hid_meta: String = str(meta.get("leader_id", m._rpg.get_leader_id()))
		var icon_tex: Texture2D = m._resolve_portrait(lead_hid_meta) if has_save else m._resolve_icon("ui_windbell")
		var ic_r: TextureRect = m._make_icon_rect(icon_tex, 52)
		if not has_save:
			ic_r.modulate = Color(1.0, 1.0, 1.0, 0.45)
		ch.add_child(ic_r)

		var mv: VBoxContainer = VBoxContainer.new()
		mv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mv.add_theme_constant_override("separation", 3)
		ch.add_child(mv)

		mv.add_child(m._make_label(str(slot_cfg["label"]) + ("  [已存档]" if has_save else "  [空槽位]"), 16, m.COL_INK, true, false))
		if has_save:
			mv.add_child(m._make_label("领队 %s Lv.%d  |  金币 %dG  |  %s" % [
				str(meta.get("leader_name_zh", lead_hid_meta)),
				int(meta.get("leader_level", 1)),
				int(meta.get("gold", 0)),
				str(meta.get("time_str", "")),
			], 13, m.COL_INK_SEC, false, false))
		else:
			mv.add_child(m._make_label("尚未写入档案，可点击右侧按钮保存当前冒险进度", 13, m.COL_MUTED, false, false))

		var b_row: HBoxContainer = HBoxContainer.new()
		b_row.add_theme_constant_override("separation", 6)
		ch.add_child(b_row)

		if is_manual:
			var save_btn: Button = m._make_action_button("覆盖保存" if has_save else "保存进度", true, Vector2(98.0, 36.0), 13)
			var cap_spath: String = spath
			var cap_slbl: String = str(slot_cfg["label"])
			save_btn.pressed.connect(func() -> void:
				var err: Error = m._rpg.save_atomic(cap_spath)
				if err == OK:
					m._set_feedback("存档已保存【%s】！" % cap_slbl, true)
				else:
					m._set_feedback("保存失败（错误码 %d）" % int(err), false)
				m._rebuild_current_tab()
			)
			b_row.add_child(save_btn)

		var load_btn: Button = m._make_action_button("读取档案", has_save, Vector2(96.0, 36.0), 13)
		load_btn.disabled = not has_save
		var cap_lpath: String = spath
		var cap_llbl: String = str(slot_cfg["label"])
		load_btn.pressed.connect(func() -> void:
			var lres: Dictionary = m._rpg.load_save(cap_lpath)
			if bool(lres.get("ok", false)):
				m.squad_changed.emit()
				m.save_loaded.emit()
				m._set_feedback("已读取【%s】，角色与世界状态同步完成！" % cap_llbl, true)
				m._rebuild_current_tab()
			else:
				m._set_feedback("读取【%s】失败或档案已损坏" % cap_llbl, false)
		)
		b_row.add_child(load_btn)


func _build_waystones_card(m) -> PanelContainer:
	var outer: PanelContainer = PanelContainer.new()
	outer.name = "R40WaystoneFastTravelPanel"
	outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb: StyleBoxFlat = m._make_panel_box(Color("#FCF8EE"), m.COL_BORDER_GOLD, 2, 12, 14, 12)
	sb.shadow_color = Color(0.22, 0.16, 0.10, 0.10)
	sb.shadow_size = 5
	outer.add_theme_stylebox_override("panel", sb)

	var v: VBoxContainer = VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 8)
	outer.add_child(v)

	var hdr_h: HBoxContainer = HBoxContainer.new()
	hdr_h.add_theme_constant_override("separation", 8)
	v.add_child(hdr_h)
	var hdr_ic: TextureRect = m._make_icon_rect(m._resolve_icon("acc_compass"), 28)
	hdr_ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hdr_h.add_child(hdr_ic)
	var ttl: Label = m._make_label("传世路碑快速传送", 19, m.COL_R40_TITLE_INK, true, false)
	ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr_h.add_child(ttl)
	hdr_h.add_child(m._make_r40_pill("快捷键 [F]", m.COL_CELADON_BG, m.COL_CELADON_BORDER, m.COL_CELADON_INK, 14))

	var waystones: Array = []
	if m._rpg != null and m._rpg.has_method("get_waystones"):
		var raw_v: Variant = m._rpg.call("get_waystones")
		if raw_v is Array:
			waystones = raw_v as Array

	if waystones.is_empty():
		var empty_l: Label = m._make_label("尚未解锁传世路碑，探索晨风镇广场、东境商道或西境古磨坊路碑即可启用快速传送。", 15, m.COL_MUTED, false, false)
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
		wcard.add_theme_stylebox_override("panel", m._make_panel_box(m.COL_R40_PEARL if discovered else m.COL_SUBCARD_BG, m.COL_BORDER_SKY, 1, 10, 12, 10))
		ws_grid.add_child(wcard)

		var wh: HBoxContainer = HBoxContainer.new()
		wh.add_theme_constant_override("separation", 10)
		wcard.add_child(wh)

		var wi: VBoxContainer = VBoxContainer.new()
		wi.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		wi.add_theme_constant_override("separation", 2)
		wh.add_child(wi)
		wi.add_child(m._make_label(wname, 16, m.COL_R40_TITLE_INK if discovered else m.COL_MUTED, true, false))
		var zl: Label = m._make_label(wzone, 14, m.COL_R40_SOURCE_INK if discovered else m.COL_MUTED, false, false)
		zl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		wi.add_child(zl)

		if discovered and not wid.is_empty():
			var tbtn: Button = m._make_action_button("传送", true, Vector2(78.0, 38.0), 15)
			var cap_wid: String = wid
			var cap_wname: String = wname
			tbtn.pressed.connect(func() -> void:
				m._set_feedback("正在通过传世路碑前往【%s】..." % cap_wname, true)
				m.fast_travel_requested.emit(cap_wid)
				m.close_menu()
			)
			wh.add_child(tbtn)
		else:
			wh.add_child(m._make_r40_pill("未发现", Color("#EFE8D8"), m.COL_BORDER_SKY, m.COL_MUTED, 14))

	return outer


static func format_mods_list(mods: Array) -> String:
	var stat_names: Dictionary = {"max_hp": "生命", "atk": "攻击", "mag": "魔力", "def": "防御", "agi": "敏捷", "crit": "暴击"}
	var parts: Array[String] = []
	for m_v: Variant in mods:
		var mod_d: Dictionary = m_v as Dictionary
		var sk: String = str(mod_d.get("stat", ""))
		var sn: String = str(stat_names.get(sk, sk))
		var v: float = float(mod_d.get("value", 0.0))
		if str(mod_d.get("kind", "flat")) == "pct" or sk == "crit":
			parts.append("%s +%d%%" % [sn, roundi(v * 100.0)])
		else:
			parts.append("%s +%d" % [sn, roundi(v)])
	return "  ".join(parts)


static func format_combat_effects(ce: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var pct_labels: Dictionary = {
		"cancel_dmg": "风鸣接技伤害", "cancel_bonus": "风鸣接技伤害",
		"back_crit": "背击暴击", "flank_dmg": "侧击伤害",
		"break_rate": "破衡效率", "lifesteal": "攻击吸血",
		"heal_boost": "治疗加成", "dodge_cd_reduce": "闪避冷却缩短",
		"dmg_taken_reduce": "所受伤害减免", "gale_shatter_dmg": "暴风终结伤害",
	}
	var flat_labels: Dictionary = {"start_concert": "开局协奏充能", "regen_per_sec": "每秒生命回复"}
	var keys: Array[String] = []
	for k_v: Variant in ce.keys():
		keys.append(str(k_v))
	keys.sort()
	for k: String in keys:
		var val: Variant = ce[k]
		if not (val is float or val is int):
			continue
		var fval: float = float(val)
		if pct_labels.has(k):
			var pct_num: float = fval * 100.0 if absf(fval) <= 2.0 else fval
			out.append("%s +%d%%" % [str(pct_labels[k]), roundi(pct_num)])
		elif flat_labels.has(k):
			out.append("%s +%d" % [str(flat_labels[k]), roundi(fval)])
		elif k == "aggro_mult":
			out.append("仇恨倍率 +%d%%" % roundi(fval * 100.0) if fval <= 1.0 else "仇恨倍率 x%.2f" % fval)
		else:
			out.append("%s +%.0f%%" % [k, fval * 100.0] if absf(fval) <= 1.0 else "%s +%d" % [k, roundi(fval)])
	return out


static func format_art_tags(adef: Dictionary) -> String:
	var elem_zh: Dictionary = {"phys": "物理", "wind": "疾风", "flame": "烈焰", "holy": "圣光", "earth": "大地"}
	var combo_zh: Dictionary = {"break": "破衡", "topple": "倾覆", "gale_shatter": "暴风终结"}
	var pos_zh: Dictionary = {"flank": "侧击加成", "rear": "背击加成", "front": "正面迎敌"}
	var parts: Array[String] = [str(elem_zh.get(str(adef.get("element", "phys")), "物理"))]
	var cm: String = str(adef.get("combo_apply", ""))
	if combo_zh.has(cm):
		parts.append(str(combo_zh[cm]))
	var ps: String = str(adef.get("positional", "any"))
	if pos_zh.has(ps):
		parts.append(str(pos_zh[ps]))
	parts.append("威力x%.2f" % float(adef.get("power_mult", 1.0)))
	parts.append("CD %.1fs" % float(adef.get("cd_sec", 6.0)))
	return " · ".join(parts)


static func find_who_wears_equipment(rpg, eq_id: String, exclude_hid: String, exclude_slot: String) -> String:
	for hid: String in rpg.get_hero_order():
		var eq_map: Dictionary = rpg.get_equipped_map(hid)
		for s_v: Variant in eq_map.keys():
			if (hid == exclude_hid and str(s_v) == exclude_slot) or str(eq_map[s_v]) != eq_id:
				continue
			return str(rpg.get_hero_stats(hid).get("name_zh", hid))
	return ""


static func count_total_equipped_elsewhere(rpg, eq_id: String, exclude_hid: String, exclude_slot: String) -> int:
	var used: int = 0
	for hid: String in rpg.get_hero_order():
		var eq_map: Dictionary = rpg.get_equipped_map(hid)
		for s_v: Variant in eq_map.keys():
			if not (hid == exclude_hid and str(s_v) == exclude_slot) and str(eq_map[s_v]) == eq_id:
				used += 1
	return used


static func count_socketed_gems_elsewhere(rpg, gem_id: String, exclude_hid: String, exclude_slot: int) -> int:
	var used: int = 0
	for hid: String in rpg.get_hero_order():
		var gems: Array = rpg.get_hero_record(hid).get("gems", []) as Array
		for idx: int in range(mini(2, gems.size())):
			if not (hid == exclude_hid and idx == exclude_slot) and str(gems[idx]) == gem_id:
				used += 1
	return used


static func translate_reason(reason: String) -> String:
	match reason:
		"level_too_low": return "角色等级未达到穿戴要求"
		"all_copies_equipped": return "该装备或晶石已全部被其他同伴穿戴"
		"no_available_gem": return "没有空闲的同款风铃晶石"
		"insufficient_wp": return "武技点 WP 不足"
		"insufficient_sp": return "天赋点 SP 不足"
		"prerequisite_locked": return "请先解锁上一阶天赋节点"
		"target_ko": return "目标处于重伤状态，需使用苏生类道具"
		_: return reason if reason != "" else "条件未满足"


static func peek_save_metadata(rpg, path: String) -> Dictionary:
	for p: String in [path, path + ".bak"]:
		var abs_p: String = ProjectSettings.globalize_path(p)
		if not FileAccess.file_exists(abs_p):
			continue
		var raw: String = FileAccess.get_file_as_string(abs_p)
		if raw.is_empty():
			continue
		var j: JSON = JSON.new()
		if j.parse(raw) != OK or not (j.data is Dictionary):
			continue
		var data: Dictionary = j.data as Dictionary
		var lead_id: String = str(data.get("leader_id", "aren"))
		var lead_lv: int = int((data.get("heroes", {}) as Dictionary).get(lead_id, {}).get("level", 1))
		var unix_t: int = int(data.get("saved_at_unix", 0))
		var dt_dict: Dictionary = Time.get_datetime_dict_from_unix_time(unix_t) if unix_t > 0 else {}
		var time_str: String = "%04d-%02d-%02d %02d:%02d" % [
			int(dt_dict.get("year", 2026)), int(dt_dict.get("month", 1)), int(dt_dict.get("day", 1)),
			int(dt_dict.get("hour", 0)), int(dt_dict.get("minute", 0)),
		] if not dt_dict.is_empty() else "本地档案"
		var lead_name: String = str((rpg.get_database().get("heroes", {}) as Dictionary).get(lead_id, {}).get("name_zh", lead_id))
		return {"leader_id": lead_id, "leader_name_zh": lead_name, "leader_level": lead_lv, "gold": int(data.get("gold", 0)), "time_str": time_str}
	return {}


static func count_visible_icons(node: Node) -> int:
	var total: int = 0
	if node is TextureRect:
		var tr: TextureRect = node as TextureRect
		if tr.is_visible_in_tree() and tr.texture != null and tr.texture.get_width() > 0:
			total += 1
	for ch: Node in node.get_children():
		total += count_visible_icons(ch)
	return total


static func collect_offscreen_controls(node: Node, vp_rect: Rect2, out: Array[String], inside_scroll: bool) -> void:
	if node is Control:
		var ctrl: Control = node as Control
		if not ctrl.is_visible_in_tree():
			return
		if not inside_scroll and ctrl.size.x > 0.0 and ctrl.size.y > 0.0:
			var r: Rect2 = ctrl.get_global_rect()
			if r.position.x < -2.0 or r.position.y < -2.0 or r.end.x > vp_rect.size.x + 2.0 or r.end.y > vp_rect.size.y + 2.0:
				out.append("%s(%s)" % [ctrl.name, str(r)])
		var next_scroll: bool = inside_scroll or (node is ScrollContainer)
		for ch: Node in node.get_children():
			collect_offscreen_controls(ch, vp_rect, out, next_scroll)
	else:
		for ch: Node in node.get_children():
			collect_offscreen_controls(ch, vp_rect, out, inside_scroll)
