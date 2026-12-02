extends RefCounted

## Helper building all 9 Town Service content panels for TownServicesUI.
## Uses untyped host reference `u: TownServicesUI` to avoid cyclic preloads.


func build_shop_catalog_panel(u, shop_id: String, equip_first: bool, filter_mode: String = "all") -> void:
	var catalog: Array[Dictionary] = u._rpg.get_shop_catalog(shop_id)
	var cur_gold: int = u._rpg.get_gold()
	var owned_eq: Dictionary = u._rpg.get_owned_equipment()
	var owned_gems: Dictionary = u._rpg.get_owned_gems()
	var slot_labels: Dictionary = u._rpg.get_equip_slot_labels()
	var target_st: Dictionary = u._rpg.get_hero_stats(u._selected_hero_id)
	var target_name: String = str(target_st.get("name_zh", u._selected_hero_id))
	var target_lv: int = int(target_st.get("level", 1))
	var th = u._ensure_ui_theme()

	var filtered: Array[Dictionary] = []
	for entry: Dictionary in catalog:
		var etype: String = str(entry.get("entry_type", "item"))
		if filter_mode == "gear_only" and etype == "item":
			continue
		if filter_mode == "items_only" and etype != "item":
			continue
		filtered.append(entry)

	if not equip_first:
		filtered.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			var ta: int = 0 if str(a.get("entry_type", "")) == "item" else (1 if str(a.get("entry_type", "")) == "gem" else 2)
			var tb: int = 0 if str(b.get("entry_type", "")) == "item" else (1 if str(b.get("entry_type", "")) == "gem" else 2)
			if ta != tb:
				return ta < tb
			return int(a.get("price", 0)) < int(b.get("price", 0))
		)

	if filtered.is_empty():
		u._content_vbox.add_child(u._make_label("当前货架暂无商品。", 16, u.COL_MUTED, false, false))
		return

	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	u._content_vbox.add_child(grid)

	var use_paged_card_h: bool = (filtered.size() > 6)
	if use_paged_card_h:
		u.set_scroll_hint(true, "▼ 向下滚动查看更多商品（共 %d 件）" % filtered.size())

	var item_cat_zh: Dictionary = {
		"consumable": "回复药剂",
		"tactical": "战备投掷",
		"pouch": "风味干粮",
		"material": "锻造素材",
		"key": "重要珍藏",
	}

	for entry: Dictionary in filtered:
		var eid: String = str(entry.get("id", ""))
		var etype: String = str(entry.get("entry_type", "item"))
		var ename: String = str(entry.get("name_zh", eid))
		var rar: String = str(entry.get("rarity", "common"))
		var price: int = int(entry.get("price", 0))
		var accent_col: Color = u._resolve_r40_rarity_accent(rar)
		var source_zh: String = _format_shop_card_source(shop_id, str(entry.get("source_zh", "")))

		var icon_tex: Texture2D = null
		if etype == "equipment":
			icon_tex = th.resolve_equipment_icon(entry)
		elif etype == "gem":
			icon_tex = th.resolve_gem_icon(entry)
		else:
			icon_tex = th.resolve_item_icon(entry)

		var owned_cnt: int = 0
		var tag_label: String = "随身补给"
		if etype == "equipment":
			owned_cnt = int((owned_eq.get(eid, {}) as Dictionary).get("count", 0))
			var slot_s: String = str(entry.get("slot", ""))
			tag_label = str(slot_labels.get(slot_s, slot_s))
		elif etype == "gem":
			owned_cnt = int(owned_gems.get(eid, 0))
			tag_label = "音律晶石"
		else:
			owned_cnt = u._rpg.get_item_count(eid)
			tag_label = str(item_cat_zh.get(str(entry.get("category", "")), "随身补给"))

		var shell: Dictionary = u._make_r40_card_shell(grid, accent_col, icon_tex, false)
		var card_panel: PanelContainer = shell["card"] as PanelContainer
		if use_paged_card_h and card_panel != null:
			card_panel.custom_minimum_size = Vector2(0.0, 206.0)
		var info_v: VBoxContainer = shell["info_v"] as VBoxContainer

		# Row 1: Clean Title + Price
		var top_h: HBoxContainer = HBoxContainer.new()
		top_h.add_theme_constant_override("separation", 10)
		info_v.add_child(top_h)

		var nm_lbl: Label = u._make_label(ename, 19, u.COL_R40_TITLE_INK, true, false)
		nm_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		top_h.add_child(nm_lbl)
		top_h.add_child(u._make_r40_price_label("%d G" % price))

		# Row 2: Merged Muted Subheader Line (slot/category + owned count)
		info_v.add_child(u._make_label("%s · 持有 %d" % [tag_label, owned_cnt], 14, u.COL_MUTED, false, false))

		# Row 3: Description
		var desc_s: String = str(entry.get("desc_zh", ""))
		if not desc_s.is_empty():
			info_v.add_child(u._make_r40_desc_label(desc_s))

		# Row 4: Stat Deltas (single horizontal colored line)
		var can_use: bool = false
		var req_lv: int = 1
		var eq_slot: String = "weapon"
		if etype == "equipment":
			var usable: Array = entry.get("usable_by", []) as Array
			can_use = usable.is_empty() or usable.has(u._selected_hero_id)
			req_lv = int(entry.get("level_req", 1))
			eq_slot = str(entry.get("slot", "weapon"))
			if eq_slot == "acc":
				eq_slot = "acc1"
			u._append_r40_equip_comparison(info_v, entry, target_name, target_lv, can_use, req_lv, eq_slot)

		var card_spacer: Control = Control.new()
		card_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
		info_v.add_child(card_spacer)

		# Row 5: Alternate source (when non-redundant) left + Max 2 Action Buttons right (separation = 10)
		var bot_h: HBoxContainer = HBoxContainer.new()
		bot_h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bot_h.add_theme_constant_override("separation", 10)
		info_v.add_child(bot_h)

		var src_lbl: Label = u._make_label(("另见：%s" % source_zh) if not source_zh.is_empty() else "", 14, u.COL_R40_SOURCE_INK, false, false)
		src_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		src_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		src_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		bot_h.add_child(src_lbl)

		var act_h: HBoxContainer = HBoxContainer.new()
		act_h.alignment = BoxContainer.ALIGNMENT_END
		act_h.add_theme_constant_override("separation", 10)
		bot_h.add_child(act_h)

		var cap_sid: String = shop_id
		var cap_eid: String = eid
		var cap_etype: String = etype
		var cap_ename: String = ename

		var buy_btn: Button = u._make_action_button("购买", cur_gold >= price, Vector2(92.0, 38.0), 15)
		buy_btn.disabled = (cur_gold < price)
		buy_btn.pressed.connect(func() -> void:
			var bres: Dictionary = u._rpg.buy_from_shop(cap_sid, cap_eid, cap_etype)
			if bool(bres.get("ok", false)):
				u._set_feedback("已购入【%s】(-%dG)" % [cap_ename, price], true)
				u.service_action_completed.emit({"kind": "buy", "entry_id": cap_eid, "price": price})
			else:
				u._set_feedback("购买失败：金币不足", false)
			u._rebuild_service_content()
		)
		act_h.add_child(buy_btn)

		if etype == "item" and str(entry.get("category", "")) != "key":
			var buy3_btn: Button = u._make_action_button("买×3", cur_gold >= price * 3, Vector2(88.0, 38.0), 14)
			buy3_btn.disabled = (cur_gold < price * 3)
			buy3_btn.pressed.connect(func() -> void:
				var ok_cnt: int = 0
				for _i: int in range(3):
					var r3: Dictionary = u._rpg.buy_from_shop(cap_sid, cap_eid, cap_etype)
					if bool(r3.get("ok", false)):
						ok_cnt += 1
				u._set_feedback("已购入【%s】×%d" % [cap_ename, ok_cnt], ok_cnt > 0)
				u.service_action_completed.emit({"kind": "buy_multi", "entry_id": cap_eid, "qty": ok_cnt})
				u._rebuild_service_content()
			)
			act_h.add_child(buy3_btn)
		elif etype == "equipment" and can_use:
			var cap_eqs: String = eq_slot
			if owned_cnt > 0:
				var eq_now_btn: Button = u._make_action_button("穿戴", target_lv >= req_lv, Vector2(92.0, 38.0), 15)
				eq_now_btn.disabled = (target_lv < req_lv)
				eq_now_btn.tooltip_text = "直接为 %s 穿戴已有装备" % target_name
				eq_now_btn.pressed.connect(func() -> void:
					var eres: Dictionary = u._rpg.equip_item(u._selected_hero_id, cap_eqs, cap_eid)
					if bool(eres.get("ok", false)):
						u._set_feedback("已为 %s 穿戴【%s】" % [target_name, cap_ename], true)
					else:
						u._set_feedback("穿戴失败：等级不足或已全部被穿戴", false)
					u._rebuild_service_content()
				)
				act_h.add_child(eq_now_btn)
			else:
				var can_buy_eq: bool = (cur_gold >= price) and (target_lv >= req_lv)
				var bne_btn: Button = u._make_action_button("买并装", can_buy_eq, Vector2(98.0, 38.0), 14)
				bne_btn.disabled = not can_buy_eq
				if target_lv < req_lv:
					bne_btn.tooltip_text = "%s 当前 Lv.%d，需 Lv.%d 方可穿戴" % [target_name, target_lv, req_lv]
				bne_btn.pressed.connect(func() -> void:
					var bres2: Dictionary = u._rpg.buy_from_shop(cap_sid, cap_eid, "equipment")
					if not bool(bres2.get("ok", false)):
						u._set_feedback("购买失败：金币不足", false)
						u._rebuild_service_content()
						return
					var eres2: Dictionary = u._rpg.equip_item(u._selected_hero_id, cap_eqs, cap_eid)
					if bool(eres2.get("ok", false)):
						u._set_feedback("已购入【%s】(-%dG) 并直接为 %s 装备！" % [cap_ename, price, target_name], true)
					else:
						u._set_feedback("已购入【%s】(-%dG)，但未能穿戴（请检查等级或部位）" % [cap_ename, price], true)
					u.service_action_completed.emit({"kind": "buy_and_equip", "entry_id": cap_eid, "hero_id": u._selected_hero_id, "price": price})
					u._rebuild_service_content()
				)
				act_h.add_child(bne_btn)


func build_bakery_panel(u) -> void:
	var cur_gold: int = u._rpg.get_gold()
	var th = u._ensure_ui_theme()
	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	u._content_vbox.add_child(grid)

	for iid: String in u.BAKERY_ITEM_IDS:
		var idef: Dictionary = u._rpg.get_item_def(iid)
		if idef.is_empty():
			continue
		var price: int = int(idef.get("price", 0))
		var have_cnt: int = u._rpg.get_item_count(iid)
		var is_pouch: bool = (str(idef.get("category", "")) == "pouch")
		var source_zh: String = _format_shop_card_source("bakery", str(idef.get("source_zh", "")))
		var rar: String = str(idef.get("rarity", "uncommon" if is_pouch else "common"))
		var accent_col: Color = u.COL_ACCENT_GOLD if is_pouch else u._resolve_r40_rarity_accent(rar)
		var itex: Texture2D = th.resolve_item_icon(idef)

		var shell: Dictionary = u._make_r40_card_shell(grid, accent_col, itex, is_pouch)
		var info_v: VBoxContainer = shell["info_v"] as VBoxContainer

		var top_h: HBoxContainer = HBoxContainer.new()
		top_h.add_theme_constant_override("separation", 10)
		info_v.add_child(top_h)

		var nm_lbl: Label = u._make_label(str(idef.get("name_zh", iid)), 19, u.COL_R40_TITLE_INK, true, false)
		nm_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top_h.add_child(nm_lbl)
		top_h.add_child(u._make_r40_price_label("%d G" % price))

		info_v.add_child(u._make_label("%s · 持有 %d" % ["风味干粮" if is_pouch else "随身补给", have_cnt], 14, u.COL_MUTED, false, false))

		var desc_s: String = str(idef.get("desc_zh", ""))
		if not desc_s.is_empty():
			info_v.add_child(u._make_r40_desc_label(desc_s))

		var bot_h: HBoxContainer = HBoxContainer.new()
		bot_h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bot_h.add_theme_constant_override("separation", 10)
		info_v.add_child(bot_h)

		var src_l: Label = u._make_label(("来源：%s" % source_zh) if not source_zh.is_empty() else "", 14, u.COL_R40_SOURCE_INK, false, false)
		src_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		src_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		src_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		bot_h.add_child(src_l)

		var act_h: HBoxContainer = HBoxContainer.new()
		act_h.alignment = BoxContainer.ALIGNMENT_END
		act_h.add_theme_constant_override("separation", 10)
		bot_h.add_child(act_h)
		var cap_iid: String = iid
		var cap_nm: String = str(idef.get("name_zh", iid))

		var bbtn: Button = u._make_action_button("购买", cur_gold >= price, Vector2(92.0, 38.0), 15)
		bbtn.disabled = (cur_gold < price)
		bbtn.pressed.connect(func() -> void:
			var bres: Dictionary = u._rpg.buy_from_shop("harbor_market", cap_iid, "item")
			if bool(bres.get("ok", false)):
				u._set_feedback("从米娅面包坊购入【%s】(-%dG)" % [cap_nm, price], true)
				u.service_action_completed.emit({"kind": "bakery_buy", "item_id": cap_iid})
			else:
				u._set_feedback("购买失败：金币不足", false)
			u._rebuild_service_content()
		)
		act_h.add_child(bbtn)

		if is_pouch and have_cnt > 0:
			var use_p_btn: Button = u._make_action_button("装入干粮盒", true, Vector2(124.0, 38.0), 14)
			use_p_btn.pressed.connect(func() -> void:
				var ures: Dictionary = u._rpg.use_item(cap_iid, "", false)
				if bool(ures.get("ok", false)):
					u._set_feedback("【%s】已装入随身干粮盒，全队增益生效！" % cap_nm, true)
				u._rebuild_service_content()
			)
			act_h.add_child(use_p_btn)


func build_harbor_market_panel(u) -> void:
	if u._subtab_id == "goods":
		build_shop_catalog_panel(u, "harbor_market", false, "items_only")
	else:
		build_shop_catalog_panel(u, "harbor_market", true, "gear_only")


func build_sell_recycle_panel(u) -> void:
	var bar_card: PanelContainer = PanelContainer.new()
	bar_card.add_theme_stylebox_override("panel", u._make_panel_box(u.COL_SKY_STRIP, u.COL_BORDER_SKY, 1, 10, 14, 10))
	u._content_vbox.add_child(bar_card)

	var bar_h: HBoxContainer = HBoxContainer.new()
	bar_h.add_theme_constant_override("separation", 10)
	bar_card.add_child(bar_h)

	for f_def: Dictionary in u.R39_SELL_FILTERS:
		var fid: String = str(f_def["id"])
		var fbtn: Button = u._make_action_button(str(f_def["label"]), u._sell_filter_cat == fid, Vector2(88.0, 40.0), 15)
		var cap_fid: String = fid
		fbtn.pressed.connect(func() -> void:
			u._sell_filter_cat = cap_fid
			u._rebuild_service_content()
		)
		bar_h.add_child(fbtn)

	var spacer: Control = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar_h.add_child(spacer)

	var has_sell_all: bool = u._rpg.has_method("sell_all_surplus_loot")
	var surplus_btn: Button = u._make_action_button("一键清仓杂物", has_sell_all, Vector2(164.0, 40.0), 15)
	surplus_btn.disabled = not has_sell_all
	surplus_btn.pressed.connect(func() -> void:
		if not u._rpg.has_method("sell_all_surplus_loot"):
			u._set_feedback("当前版本暂不支持一键清仓", false)
			return
		var res_v: Variant = u._rpg.call("sell_all_surplus_loot")
		var res: Dictionary = res_v as Dictionary if (res_v is Dictionary) else {}
		var sold_cnt: int = int(res.get("sold_count", 0))
		var gold_earn: int = int(res.get("gold_earned", 0))
		if sold_cnt > 0:
			u._set_feedback("一键清仓完成！售出 %d 件多余杂物与重复装备，获得 +%d G！" % [sold_cnt, gold_earn], true)
			u.service_action_completed.emit({"kind": "sell_surplus", "sold_count": sold_cnt, "gold_earned": gold_earn})
		else:
			u._set_feedback("行囊很整洁，当前没有可安全清仓的多余杂物", true)
		u._rebuild_service_content()
	)
	bar_h.add_child(surplus_btn)

	var entries: Array[Dictionary] = u._fetch_sellable_entries(u._sell_filter_cat)
	if entries.is_empty():
		var empty_card: PanelContainer = PanelContainer.new()
		empty_card.add_theme_stylebox_override("panel", u._make_panel_box(u.COL_R40_CARD_PEARL, u.COL_BORDER_SKY, 1, 12, 16, 14))
		u._content_vbox.add_child(empty_card)
		empty_card.add_child(u._make_label("当前分类下没有可出售的未穿戴物品（已穿戴装备、已镶嵌晶石与重要珍藏受保护）。", 15, u.COL_MUTED, false, false))
		return

	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	u._content_vbox.add_child(grid)

	var cat_zh_map: Dictionary = {
		"equipment": "装备",
		"gem": "晶石",
		"material": "素材",
		"consumable": "药剂",
		"tactical": "投掷",
		"pouch": "干粮",
		"item": "道具",
	}

	for row_d: Dictionary in entries:
		var etype: String = str(row_d.get("entry_type", row_d.get("type", "item")))
		var eid: String = str(row_d.get("id", row_d.get("entry_id", "")))
		var ename: String = str(row_d.get("name_zh", eid))
		var enh_lv: int = int(row_d.get("enhance_lv", 0))
		if etype == "equipment" and enh_lv > 0:
			ename = "%s +%d" % [ename, enh_lv]
		var rar: String = str(row_d.get("rarity", "common"))
		var sell_qty: int = int(row_d.get("sellable_qty", row_d.get("qty", row_d.get("count", 0))))
		var locked_qty: int = int(row_d.get("locked_qty", 0))
		var unit_price: int = int(row_d.get("sell_price", row_d.get("unit_price", 0)))
		var source_zh: String = str(row_d.get("source_zh", ""))
		var cat_tag: String = str(cat_zh_map.get(str(row_d.get("category", etype)), "物品"))
		if sell_qty <= 0 or unit_price <= 0:
			continue

		var icon_def: Dictionary = row_d.get("def", row_d) as Dictionary if (row_d.get("def", null) is Dictionary) else row_d
		var shell: Dictionary = u._make_r40_card_shell(grid, u._resolve_r40_rarity_accent(rar), u._resolve_entry_icon(etype, eid, icon_def), false)
		var info_v: VBoxContainer = shell["info_v"] as VBoxContainer

		var top_h: HBoxContainer = HBoxContainer.new()
		top_h.add_theme_constant_override("separation", 10)
		info_v.add_child(top_h)

		var nm_l: Label = u._make_label(ename, 19, u.COL_R40_TITLE_INK, true, false)
		nm_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		top_h.add_child(nm_l)
		top_h.add_child(u._make_r40_price_label("+%d G" % unit_price))

		var qty_txt: String = "%s · 可售 ×%d" % [cat_tag, sell_qty] if locked_qty <= 0 else ("%s · 可售 ×%d（已穿戴 %d）" % [cat_tag, sell_qty, locked_qty])
		info_v.add_child(u._make_label(qty_txt, 14, u.COL_MUTED, false, false))

		var desc_s: String = str(row_d.get("desc_zh", ""))
		if not desc_s.is_empty():
			info_v.add_child(u._make_r40_desc_label(desc_s))

		var bot_h: HBoxContainer = HBoxContainer.new()
		bot_h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bot_h.add_theme_constant_override("separation", 10)
		info_v.add_child(bot_h)

		var src_l: Label = u._make_label(("来源：%s" % source_zh) if not source_zh.is_empty() else "", 14, u.COL_R40_SOURCE_INK, false, false)
		src_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		src_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		src_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		bot_h.add_child(src_l)

		var act_h: HBoxContainer = HBoxContainer.new()
		act_h.alignment = BoxContainer.ALIGNMENT_END
		act_h.add_theme_constant_override("separation", 10)
		bot_h.add_child(act_h)
		var cap_etype: String = etype
		var cap_eid: String = eid
		var cap_ename: String = ename

		var sell1_btn: Button = u._make_action_button("卖出", true, Vector2(92.0, 38.0), 15)
		sell1_btn.pressed.connect(func() -> void:
			u._execute_sell(cap_etype, cap_eid, cap_ename, 1)
		)
		act_h.add_child(sell1_btn)

		var sell5_btn: Button = u._make_action_button("卖×5", sell_qty >= 5, Vector2(84.0, 38.0), 14)
		sell5_btn.disabled = (sell_qty < 5)
		sell5_btn.pressed.connect(func() -> void:
			u._execute_sell(cap_etype, cap_eid, cap_ename, 5)
		)
		act_h.add_child(sell5_btn)


func build_alchemy_panel(u) -> void:
	var recipes: Array[Dictionary] = u._get_recipes_list()
	var cur_gold: int = u._rpg.get_gold()
	var th = u._ensure_ui_theme()

	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	u._content_vbox.add_child(grid)

	for rec: Dictionary in recipes:
		var rid: String = str(rec.get("id", ""))
		var rname: String = str(rec.get("name_zh", rid))
		var out_type: String = str(rec.get("result_type", "item"))
		var out_id: String = str(rec.get("result_id", rec.get("output_id", "")))
		var out_qty: int = maxi(1, int(rec.get("result_qty", 1)))
		var g_cost: int = int(rec.get("gold_cost", rec.get("gold", 0)))
		var ings: Array = rec.get("ingredients", []) as Array

		var out_tex: Texture2D = null
		var have_out: int = 0
		var out_rar: String = "uncommon"
		if out_type == "gem":
			var gdef: Dictionary = u._rpg.get_gem_def(out_id)
			out_tex = th.resolve_gem_icon(gdef)
			have_out = int(u._rpg.get_owned_gems().get(out_id, 0))
			out_rar = str(gdef.get("rarity", "rare"))
		elif out_type == "equipment":
			var edef: Dictionary = u._rpg.get_equipment_def(out_id)
			out_tex = th.resolve_equipment_icon(edef)
			have_out = int((u._rpg.get_owned_equipment().get(out_id, {}) as Dictionary).get("count", 0))
			out_rar = str(edef.get("rarity", "rare"))
		else:
			var idef: Dictionary = u._rpg.get_item_def(out_id)
			out_tex = th.resolve_item_icon(idef)
			have_out = u._rpg.get_item_count(out_id)
			out_rar = str(idef.get("rarity", "uncommon"))

		var all_ok: bool = (cur_gold >= g_cost)
		for ing_v: Variant in ings:
			var ing: Dictionary = ing_v as Dictionary
			var mid: String = str(ing.get("item_id", ing.get("id", "")))
			var need_q: int = int(ing.get("qty", 1))
			if u._rpg.get_item_count(mid) < need_q:
				all_ok = false

		var accent_col: Color = u.COL_BORDER_GOLD if all_ok else u._resolve_r40_rarity_accent(out_rar)
		var shell: Dictionary = u._make_r40_card_shell(grid, accent_col, out_tex, all_ok)
		var info_v: VBoxContainer = shell["info_v"] as VBoxContainer

		var top_h: HBoxContainer = HBoxContainer.new()
		top_h.add_theme_constant_override("separation", 8)
		info_v.add_child(top_h)

		var ttl: Label = u._make_label("%s ×%d" % [rname, out_qty], 19, u.COL_R40_TITLE_INK, true, false)
		ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top_h.add_child(ttl)
		top_h.add_child(u._make_r40_pill("已持有 %d" % have_out, u.COL_SKY_STRIP, u.COL_BORDER_SKY, u.COL_MUTED, 14))
		var cost_lbl: Label = u._make_r40_price_label("%d G" % g_cost)
		if cur_gold < g_cost:
			cost_lbl.add_theme_color_override("font_color", u.COL_NEG_CORAL)
		top_h.add_child(cost_lbl)

		var rdesc_s: String = str(rec.get("desc_zh", ""))
		if not rdesc_s.is_empty():
			info_v.add_child(u._make_r40_desc_label(rdesc_s))

		var ing_flow: HFlowContainer = HFlowContainer.new()
		ing_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ing_flow.add_theme_constant_override("h_separation", 8)
		ing_flow.add_theme_constant_override("v_separation", 6)
		info_v.add_child(ing_flow)

		var source_hints: Array[String] = []
		for ing_v: Variant in ings:
			var ing: Dictionary = ing_v as Dictionary
			var mid: String = str(ing.get("item_id", ing.get("id", "")))
			var need_q: int = int(ing.get("qty", 1))
			var have_q: int = u._rpg.get_item_count(mid)
			var mdef: Dictionary = u._rpg.get_item_def(mid)
			var mname: String = str(mdef.get("name_zh", mid))
			var msrc: String = str(mdef.get("source_zh", ""))
			if not msrc.is_empty():
				source_hints.append("%s：%s" % [mname, msrc])
			var mtex: Texture2D = th.resolve_item_icon(mdef)
			var ok_ing: bool = (have_q >= need_q)
			var ing_pill: PanelContainer = PanelContainer.new()
			ing_pill.add_theme_stylebox_override("panel", u._make_panel_box(Color("#E9F6EE") if ok_ing else Color("#FDEEEC"), Color("#38A272") if ok_ing else Color("#C44740"), 1, 8, 8, 3))
			ing_flow.add_child(ing_pill)
			var one_ing_h: HBoxContainer = HBoxContainer.new()
			one_ing_h.add_theme_constant_override("separation", 5)
			ing_pill.add_child(one_ing_h)
			var m_icon: TextureRect = u._make_icon_rect(mtex, 24)
			m_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			one_ing_h.add_child(m_icon)
			one_ing_h.add_child(u._make_label("%s %d/%d" % [mname, have_q, need_q], 14, u.COL_POS_GREEN if ok_ing else u.COL_NEG_CORAL, true, false))

		if not source_hints.is_empty():
			var hint_lbl: Label = u._make_label("素材出处：" + "  |  ".join(source_hints), 14, u.COL_R40_SOURCE_INK, false, false)
			hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			info_v.add_child(hint_lbl)

		var act_h: HBoxContainer = u._make_r40_action_bar(info_v)
		var synth_btn: Button = u._make_action_button("炼金合成", all_ok, Vector2(124.0, 38.0), 15)
		synth_btn.disabled = not all_ok
		var cap_rid: String = rid
		var cap_rname: String = rname
		synth_btn.pressed.connect(func() -> void:
			var sres: Dictionary
			if u._rpg.has_method("craft_alchemy_recipe"):
				sres = u._rpg.call("craft_alchemy_recipe", cap_rid) as Dictionary
			else:
				sres = u._rpg.synthesize_recipe(cap_rid)
			if bool(sres.get("ok", false)):
				u.record_bounty_progress("alchemy_synth", 1)
				u._set_feedback("调和成功！获得【%s】×%d！" % [cap_rname, out_qty], true)
				u.service_action_completed.emit({"kind": "alchemy", "recipe_id": cap_rid, "result_id": out_id})
			else:
				u._set_feedback("合成失败：素材或金币不足", false)
			u._rebuild_service_content()
		)
		act_h.add_child(synth_btn)


func build_forge_enhance_panel(u) -> void:
	var owned_eq: Dictionary = u._rpg.get_owned_equipment()
	var forge_costs: Array[Dictionary] = u._rpg.get_forge_enhance_costs()
	var db_eq: Dictionary = (u._rpg.get_database().get("equipment", {}) as Dictionary)
	var cur_gold: int = u._rpg.get_gold()
	var th = u._ensure_ui_theme()

	var tip_panel: PanelContainer = PanelContainer.new()
	tip_panel.add_theme_stylebox_override("panel", u._make_panel_box(u.COL_SKY_STRIP, u.COL_BORDER_SKY, 1, 10, 14, 10))
	u._content_vbox.add_child(tip_panel)
	var tip_lbl: Label = u._make_label("霍克铁匠锻造规则：武器/副手/胸甲最高可强化至 +5，其余部位最高 +3；强化永久提升所有同名装备基础属性！", 15, u.COL_R40_SUBTITLE_INK, true, false)
	tip_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip_panel.add_child(tip_lbl)

	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	u._content_vbox.add_child(grid)

	var eq_keys: Array[String] = []
	for k_v: Variant in owned_eq.keys():
		var k: String = str(k_v)
		if int((owned_eq[k_v] as Dictionary).get("count", 0)) > 0 and db_eq.has(k):
			eq_keys.append(k)
	eq_keys.sort()

	for eq_id: String in eq_keys:
		var edef: Dictionary = db_eq[eq_id] as Dictionary
		var own_entry: Dictionary = owned_eq[eq_id] as Dictionary
		var cur_lv: int = int(own_entry.get("enhance_lv", 0))
		var max_lv: int = int(edef.get("max_enhance", 5))
		var rar: String = str(edef.get("rarity", "common"))
		var enh_per: Dictionary = edef.get("enhance_per_level", {}) as Dictionary
		if max_lv <= 0 or enh_per.is_empty():
			continue

		var eq_tex: Texture2D = th.resolve_equipment_icon(edef)
		var shell: Dictionary = u._make_r40_card_shell(grid, u._resolve_r40_rarity_accent(rar), eq_tex, cur_lv > 0)
		var info_v: VBoxContainer = shell["info_v"] as VBoxContainer

		var worn_names: Array[String] = u._find_wearers(eq_id)
		var top_h: HBoxContainer = HBoxContainer.new()
		top_h.add_theme_constant_override("separation", 8)
		info_v.add_child(top_h)

		var nm_l: Label = u._make_label("%s  +%d / +%d" % [str(edef.get("name_zh", eq_id)), cur_lv, max_lv], 19, u.COL_R40_TITLE_INK, true, false)
		nm_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top_h.add_child(nm_l)
		if not worn_names.is_empty():
			top_h.add_child(u._make_r40_pill("%s穿戴中" % "/".join(worn_names), Color("#FFF6DF"), u.COL_BORDER_GOLD, u.COL_R40_GOLD_PRICE, 14))

		var grow_l: Label = u._make_label("每级成长：%s" % u._format_enhance_per_lv(enh_per), 15, u.COL_POS_GREEN, true, false)
		grow_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info_v.add_child(grow_l)

		var act_h: HBoxContainer = u._make_r40_action_bar(info_v)
		if cur_lv < max_lv and cur_lv < forge_costs.size():
			var cost: Dictionary = forge_costs[cur_lv] as Dictionary
			var g_cost: int = int(cost.get("gold", 0))
			var mat_id: String = str(cost.get("material_id", ""))
			var mat_qty: int = int(cost.get("material_qty", 0))
			var have_mat: int = u._rpg.get_item_count(mat_id) if mat_id != "" else 0
			var mdef: Dictionary = u._rpg.get_item_def(mat_id) if mat_id != "" else {}

			var mat_h: HBoxContainer = HBoxContainer.new()
			mat_h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			mat_h.add_theme_constant_override("separation", 8)
			act_h.add_child(mat_h)
			act_h.move_child(mat_h, 0)

			if mat_id != "":
				var mtex: Texture2D = th.resolve_item_icon(mdef)
				var mic: TextureRect = u._make_icon_rect(mtex, 26)
				mic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				mat_h.add_child(mic)
				var mat_ok: bool = have_mat >= mat_qty
				mat_h.add_child(u._make_r40_pill("%s %d/%d" % [str(mdef.get("name_zh", mat_id)), have_mat, mat_qty], Color("#E9F6EE") if mat_ok else Color("#FDEEEC"), Color("#38A272") if mat_ok else Color("#C44740"), u.COL_POS_GREEN if mat_ok else u.COL_NEG_CORAL, 14))
			var price_l: Label = u._make_r40_price_label("%d G" % g_cost)
			if cur_gold < g_cost:
				price_l.add_theme_color_override("font_color", u.COL_NEG_CORAL)
			top_h.add_child(price_l)

			var can_forge: bool = (cur_gold >= g_cost) and (mat_id == "" or have_mat >= mat_qty)
			var fbtn: Button = u._make_action_button("锻造 +%d" % (cur_lv + 1), can_forge, Vector2(118.0, 38.0), 15)
			fbtn.disabled = not can_forge
			var cap_eqid: String = eq_id
			var cap_eqname: String = str(edef.get("name_zh", eq_id))
			fbtn.pressed.connect(func() -> void:
				var fres: Dictionary = u._rpg.enhance_equipment(cap_eqid)
				if bool(fres.get("ok", false)):
					u._set_feedback("锻造成功！【%s】强化至 +%d！" % [cap_eqname, int(fres.get("new_lv", cur_lv + 1))], true)
					u.service_action_completed.emit({"kind": "forge", "eq_id": cap_eqid, "new_lv": int(fres.get("new_lv", cur_lv + 1))})
				else:
					u._set_feedback("锻造失败：金币或素材不足", false)
				u._rebuild_service_content()
			)
			act_h.add_child(fbtn)
		else:
			var max_l: Label = u._make_label("已达到最高锻造强化等级！", 15, u.COL_R40_GOLD_PRICE, true, false)
			max_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			act_h.add_child(max_l)
			var max_btn: Button = u._make_action_button("已满级", false, Vector2(106.0, 38.0), 15)
			max_btn.disabled = true
			act_h.add_child(max_btn)


func build_inn_rest_panel(u) -> void:
	var cur_gold: int = u._rpg.get_gold()
	var bonus_pool: int = u._rpg.get_bonus_exp_pool()
	var th = u._ensure_ui_theme()

	var shell_top: Dictionary = u._make_r40_card_shell(u._content_vbox, u.COL_ACCENT_GOLD, u._resolve_icon("item_bread"), true, Color("#FFFDF7"))
	var top_iv: VBoxContainer = shell_top["info_v"] as VBoxContainer
	var t_row: HBoxContainer = HBoxContainer.new()
	t_row.add_theme_constant_override("separation", 10)
	top_iv.add_child(t_row)
	var rest_ttl: Label = u._make_label("晨风旅馆单晚热餐与休整（已入住 %d 次）" % u._inn_rest_count, 19, u.COL_R40_TITLE_INK, true, false)
	rest_ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t_row.add_child(rest_ttl)
	t_row.add_child(u._make_r40_price_label("30 G"))
	top_iv.add_child(u._make_r40_desc_label("仅需 30G 即可消除全部疲劳，全队 4 位同伴生命值恢复至 100%！"))

	var top_act: HBoxContainer = u._make_r40_action_bar(top_iv)
	var rest_btn: Button = u._make_action_button("花费 30G 全队满恢复", cur_gold >= u.INN_REST_COST_GOLD, Vector2(216.0, 42.0), 15)
	rest_btn.disabled = (cur_gold < u.INN_REST_COST_GOLD)
	rest_btn.pressed.connect(func() -> void:
		if u._spend_gold(u.INN_REST_COST_GOLD):
			u._rpg.full_restore_party()
			u._inn_rest_count += 1
			u._set_feedback("花费 30G 在晨风旅馆舒适休息一晚，全队生命已满值回复！", true)
			u.service_action_completed.emit({"kind": "inn_rest", "gold_spent": u.INN_REST_COST_GOLD})
		else:
			u._set_feedback("金币不足 30G，无法入住旅馆", false)
		u._rebuild_service_content()
	)
	top_act.add_child(rest_btn)

	var pool_card: PanelContainer = PanelContainer.new()
	pool_card.add_theme_stylebox_override("panel", u._make_panel_box(u.COL_SKY_STRIP, u.COL_BORDER_SKY, 1, 10, 14, 10))
	u._content_vbox.add_child(pool_card)
	var ph: HBoxContainer = HBoxContainer.new()
	ph.add_theme_constant_override("separation", 12)
	pool_card.add_child(ph)
	var pttl: Label = u._make_label("宿营奖励经验结算（异度旅馆升级系统）", 18, u.COL_R40_TITLE_INK, true, false)
	pttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ph.add_child(pttl)
	ph.add_child(u._make_r40_pill("可分配经验池：%d EXP" % bonus_pool, Color("#FFF6DF"), u.COL_BORDER_GOLD, u.COL_R40_GOLD_PRICE, 15))

	for hid: String in u._rpg.get_hero_order():
		var st: Dictionary = u._rpg.get_hero_stats(hid)
		var hname: String = str(st.get("name_zh", hid))
		var lv: int = int(st.get("level", 1))
		var exp_cur: int = int(st.get("exp", 0))
		var exp_next: int = int(st.get("exp_next", 0))
		var need_to_lv: int = maxi(0, exp_next - exp_cur) if exp_next > 0 else 0

		var port_tex: Texture2D = th.resolve_portrait(hid)
		var hshell: Dictionary = u._make_r40_card_shell(u._content_vbox, u.COL_ACCENT_SKY, port_tex, false)
		var hv: VBoxContainer = hshell["info_v"] as VBoxContainer

		var htop: HBoxContainer = HBoxContainer.new()
		htop.add_theme_constant_override("separation", 10)
		hv.add_child(htop)
		htop.add_child(u._make_label("%s  Lv.%d" % [hname, lv], 19, u.COL_R40_TITLE_INK, true, false))
		htop.add_child(u._make_r40_pill("HP %d/%d" % [int(st.get("hp", 0)), int(st.get("max_hp", 1))], Color("#E9F6EE"), Color("#38A272"), u.COL_POS_GREEN, 14))
		var next_txt: String = "已满级" if exp_next <= 0 else "EXP %d / %d (距升级还需 %d)" % [exp_cur, exp_next, need_to_lv]
		var nl_lbl: Label = u._make_label(next_txt, 15, u.COL_R40_DESC_INK, false, false)
		nl_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		htop.add_child(nl_lbl)

		hv.add_child(u._make_progress_bar(float(exp_cur) if exp_next > 0 else 1.0, float(maxi(1, exp_next)) if exp_next > 0 else 1.0, u.COL_ACCENT_SKY, 9.0))

		var act_h: HBoxContainer = u._make_r40_action_bar(hv)
		var can_redeem: bool = (bonus_pool > 0 and exp_next > 0)
		var cap_hid: String = hid
		var cap_hname: String = hname

		var btn50: Button = u._make_action_button("注入 +50", can_redeem, Vector2(104.0, 38.0), 15)
		btn50.disabled = not can_redeem
		btn50.pressed.connect(func() -> void:
			u._apply_bonus_exp(cap_hid, cap_hname, mini(50, u._rpg.get_bonus_exp_pool()))
		)
		act_h.add_child(btn50)

		var lv_amt: int = mini(need_to_lv, bonus_pool) if need_to_lv > 0 else 0
		var btn_lv: Button = u._make_action_button("升 1 级 (%d)" % lv_amt if lv_amt > 0 else "升 1 级", can_redeem and lv_amt > 0, Vector2(132.0, 38.0), 15)
		btn_lv.disabled = (not can_redeem or lv_amt <= 0)
		btn_lv.pressed.connect(func() -> void:
			u._apply_bonus_exp(cap_hid, cap_hname, lv_amt)
		)
		act_h.add_child(btn_lv)

		var btn_all: Button = u._make_action_button("全额注入", can_redeem, Vector2(104.0, 38.0), 15)
		btn_all.disabled = not can_redeem
		btn_all.pressed.connect(func() -> void:
			u._apply_bonus_exp(cap_hid, cap_hname, u._rpg.get_bonus_exp_pool())
		)
		act_h.add_child(btn_all)


func build_cathedral_bless_panel(u) -> void:
	var th = u._ensure_ui_theme()
	var bshell: Dictionary = u._make_r40_card_shell(u._content_vbox, u.COL_ACCENT_GOLD, u._resolve_icon("art_heal"), true, Color("#FFFDF7"))
	var bv: VBoxContainer = bshell["info_v"] as VBoxContainer
	bv.add_child(u._make_label("晨风大圣堂 · 免费圣风祈福", 19, u.COL_R40_TITLE_INK, true, false))
	bv.add_child(u._make_r40_desc_label("在风铃圣像前静心祈祷，不耗金币即可让全队 4 位成员回复满生命。"))
	var b_act: HBoxContainer = u._make_r40_action_bar(bv)
	var bless_btn: Button = u._make_action_button("免费圣光祈福恢复", true, Vector2(210.0, 42.0), 15)
	bless_btn.pressed.connect(func() -> void:
		u._rpg.full_restore_party()
		u._set_feedback("风铃圣光降临！全队生命值已免费恢复至 100%！", true)
		u.service_action_completed.emit({"kind": "cathedral_bless"})
		u._rebuild_service_content()
	)
	b_act.add_child(bless_btn)

	u._content_vbox.add_child(u._make_label("自由潜能点免费重置（随时重塑角色六维定位）", 18, u.COL_R40_TITLE_INK, true, false))

	for hid: String in u._rpg.get_hero_order():
		var st: Dictionary = u._rpg.get_hero_stats(hid)
		var hname: String = str(st.get("name_zh", hid))
		var alloc: Dictionary = st.get("allocated_potential", {}) as Dictionary
		var spent_total: int = 0
		var parts: Array[String] = []
		var labels: Dictionary = {"max_hp": "生命", "atk": "攻击", "mag": "以太", "def": "防御", "agi": "敏捷"}
		for k_v: Variant in alloc.keys():
			var k: String = str(k_v)
			var pts: int = int(alloc[k_v])
			if pts > 0:
				spent_total += pts
				parts.append("%s+%d" % [str(labels.get(k, k)), pts])

		var port_tex: Texture2D = th.resolve_portrait(hid)
		var hshell: Dictionary = u._make_r40_card_shell(u._content_vbox, u.COL_ACCENT_SKY, port_tex, false)
		var hv: VBoxContainer = hshell["info_v"] as VBoxContainer
		var top_h: HBoxContainer = HBoxContainer.new()
		top_h.add_theme_constant_override("separation", 10)
		hv.add_child(top_h)
		top_h.add_child(u._make_label("%s  Lv.%d" % [hname, int(st.get("level", 1))], 19, u.COL_R40_TITLE_INK, true, false))
		top_h.add_child(u._make_r40_pill("未分配潜能点：%d" % int(st.get("free_potential_pts", 0)), u.COL_CELADON_BG, u.COL_CELADON_BORDER, u.COL_CELADON_INK, 14))
		var alloc_txt: String = ("已分配：" + "  ".join(parts)) if spent_total > 0 else "尚未分配任何自由潜能点"
		hv.add_child(u._make_r40_desc_label(alloc_txt))

		var act_h: HBoxContainer = u._make_r40_action_bar(hv)
		var rst_btn: Button = u._make_action_button("免费洗点 (%d)" % spent_total if spent_total > 0 else "无需洗点", spent_total > 0, Vector2(154.0, 38.0), 15)
		rst_btn.disabled = (spent_total <= 0)
		var cap_hid: String = hid
		var cap_hname: String = hname
		rst_btn.pressed.connect(func() -> void:
			if u._rpg.reset_potential(cap_hid):
				u._set_feedback("已免费重置 %s 的全部分配潜能点！" % cap_hname, true)
				u.service_action_completed.emit({"kind": "reset_potential", "hero_id": cap_hid})
			u._rebuild_service_content()
		)
		act_h.add_child(rst_btn)


func build_guild_bounties_panel(u) -> void:
	if not u._rpg.has_method("get_all_quests_grouped"):
		_build_legacy_bounties_panel(u)
		return

	var grouped_v: Variant = u._rpg.call("get_all_quests_grouped")
	var grouped: Dictionary = grouped_v as Dictionary if (grouped_v is Dictionary) else {}
	var tracked_id: String = str(u._rpg.call("get_tracked_quest_id")) if u._rpg.has_method("get_tracked_quest_id") else ""

	var sections: Array[Dictionary] = [
		{"key": "ready", "title": "可交付领取奖励", "col": u.COL_POS_GREEN},
		{"key": "active", "title": "正在进行中的委托", "col": u.COL_ACCENT_SKY},
		{"key": "available", "title": "行会可接取委托", "col": u.COL_ACCENT_GOLD},
		{"key": "completed", "title": "已完成归档", "col": u.COL_MUTED},
	]

	var any_shown: bool = false
	for sec: Dictionary in sections:
		var skey: String = str(sec["key"])
		var list_v: Variant = grouped.get(skey, [])
		var arr: Array = list_v as Array if (list_v is Array) else []
		if arr.is_empty():
			continue
		any_shown = true

		var hdr: Label = u._make_label("%s (%d)" % [str(sec["title"]), arr.size()], 16, sec["col"] as Color, true, false)
		u._content_vbox.add_child(hdr)

		for q_item_v: Variant in arr:
			var qsnap: Dictionary = u._resolve_quest_snapshot(q_item_v)
			if qsnap.is_empty():
				continue
			append_guild_quest_card(u, qsnap, skey, tracked_id)

	if not any_shown:
		u._content_vbox.add_child(u._make_label("暂无任务数据。", 15, u.COL_MUTED, false, false))


func append_guild_quest_card(u, qsnap: Dictionary, status_key: String, tracked_id: String) -> void:
	var qid: String = str(qsnap.get("quest_id", qsnap.get("id", "")))
	var title_zh: String = str(qsnap.get("title_zh", qsnap.get("title", qid)))
	var desc_zh: String = str(qsnap.get("desc_zh", qsnap.get("desc", "")))
	var is_main: bool = bool(qsnap.get("is_main", str(qsnap.get("quest_type", qsnap.get("type", ""))) == "main" or qid.begins_with("q_main")))
	var is_tracked: bool = (qid != "" and qid == tracked_id)
	var is_ready: bool = (status_key == "ready")
	var is_done: bool = (status_key == "completed")

	var accent_col: Color = u.COL_POS_GREEN if is_ready else (u.COL_ACCENT_SKY if status_key == "active" else (u.COL_ACCENT_GOLD if status_key == "available" else Color("#A79374")))
	var card_bg: Color = Color("#F2FAF4") if is_ready else (u.COL_SUBCARD_BG if is_done else u.COL_R40_CARD_PEARL)
	var shell: Dictionary = u._make_r40_card_shell(u._content_vbox, accent_col, u._resolve_quest_icon(qsnap), is_ready or is_tracked, card_bg)
	var bv: VBoxContainer = shell["info_v"] as VBoxContainer

	var top_h: HBoxContainer = HBoxContainer.new()
	top_h.add_theme_constant_override("separation", 8)
	bv.add_child(top_h)
	top_h.add_child(u._make_r40_pill("主线" if is_main else "支线", Color("#FFF6DF") if is_main else u.COL_CELADON_BG, u.COL_BORDER_GOLD if is_main else u.COL_CELADON_BORDER, u.COL_R40_GOLD_PRICE if is_main else u.COL_CELADON_INK, 14))
	var ttl_l: Label = u._make_label(title_zh, 19, u.COL_R40_TITLE_INK, true, false)
	ttl_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_h.add_child(ttl_l)

	var state_zh: String = "已完成" if is_done else ("可交付领赏" if is_ready else ("进行中" if status_key == "active" else "可接取"))
	var state_col: Color = u.COL_MUTED if is_done else (u.COL_POS_GREEN if is_ready else (u.COL_CELADON_INK if status_key == "active" else u.COL_R40_GOLD_PRICE))
	top_h.add_child(u._make_r40_pill(state_zh, u.COL_CARD_BG, state_col, state_col, 14))
	if is_tracked and not is_done:
		top_h.add_child(u._make_r40_pill("HUD追踪中", Color("#FFF6DF"), u.COL_BORDER_GOLD, u.COL_R40_GOLD_PRICE, 14))

	if not desc_zh.is_empty():
		bv.add_child(u._make_r40_desc_label(desc_zh))

	var objectives: Array = qsnap.get("objectives", []) as Array
	for obj_v: Variant in objectives:
		if not (obj_v is Dictionary):
			continue
		var obj: Dictionary = obj_v as Dictionary
		var o_cur: int = int(obj.get("cur", obj.get("current", 0)))
		var o_tgt: int = maxi(1, int(obj.get("target", obj.get("target_count", 1))))
		var o_done: bool = bool(obj.get("done", o_cur >= o_tgt))
		var o_lbl: String = str(obj.get("label_zh", obj.get("desc_zh", "任务目标")))

		var oh: HBoxContainer = HBoxContainer.new()
		oh.add_theme_constant_override("separation", 8)
		bv.add_child(oh)
		var mark_s: String = "[完成]" if o_done else "[进行]"
		oh.add_child(u._make_label("%s %s" % [mark_s, o_lbl], 14, u.COL_POS_GREEN if o_done else u.COL_R40_DESC_INK, o_done, false))
		var pb: ProgressBar = u._make_progress_bar(float(mini(o_cur, o_tgt)), float(o_tgt), u.COL_HP_GREEN if o_done else u.COL_ACCENT_SKY, 7.0)
		pb.custom_minimum_size = Vector2(120.0, 7.0)
		pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		oh.add_child(pb)
		var cnt_lbl: Label = u._make_label("%d/%d" % [mini(o_cur, o_tgt), o_tgt], 14, u.COL_R40_TITLE_INK, true, true)
		oh.add_child(cnt_lbl)

	var giver_id: String = str(qsnap.get("giver_npc_id", qsnap.get("giver", "")))
	var turnin_id: String = str(qsnap.get("turnin_npc_id", qsnap.get("turnin", giver_id)))
	var giver_zh: String = str(qsnap.get("giver_name_zh", ""))
	if giver_zh.is_empty():
		giver_zh = str(u.R40_NPC_NAMES_ZH.get(giver_id, u.R39_NPC_NAMES_ZH.get(giver_id, giver_id)))
	var turnin_zh: String = str(qsnap.get("turnin_name_zh", ""))
	if turnin_zh.is_empty():
		turnin_zh = str(u.R40_NPC_NAMES_ZH.get(turnin_id, u.R39_NPC_NAMES_ZH.get(turnin_id, turnin_id)))
	var rew_txt: String = u._format_quest_rewards(qsnap)
	var meta_l: Label = u._make_label("委托人：%s  |  交付：%s  |  报酬：%s" % [giver_zh, turnin_zh, rew_txt], 14, u.COL_R40_GOLD_PRICE, true, false)
	meta_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bv.add_child(meta_l)

	var act_h: HBoxContainer = u._make_r40_action_bar(bv)
	var cap_qid: String = qid
	var cap_title: String = title_zh
	if status_key == "available":
		var acc_btn: Button = u._make_action_button("接取委托", true, Vector2(124.0, 38.0), 15)
		acc_btn.pressed.connect(func() -> void:
			if u._rpg.has_method("accept_quest"):
				var ares: Dictionary = u._rpg.call("accept_quest", cap_qid) as Dictionary
				if bool(ares.get("ok", false)):
					u._set_feedback("已接取委托【%s】！" % cap_title, true)
					u.service_action_completed.emit({"kind": "quest_accept", "quest_id": cap_qid})
				else:
					u._set_feedback("接取失败：%s" % str(ares.get("reason", "")), false)
				u._rebuild_service_content()
		)
		act_h.add_child(acc_btn)
	elif status_key == "ready":
		var turn_btn: Button = u._make_action_button("交付领赏", true, Vector2(124.0, 38.0), 15)
		turn_btn.pressed.connect(func() -> void:
			if u._rpg.has_method("turnin_quest"):
				var tres: Dictionary = u._rpg.call("turnin_quest", cap_qid) as Dictionary
				if bool(tres.get("ok", false)):
					u._set_feedback("已交付委托【%s】并领取全部报酬！" % cap_title, true)
					u.service_action_completed.emit({"kind": "quest_turnin", "quest_id": cap_qid})
				else:
					u._set_feedback("交付失败：%s" % str(tres.get("reason", "")), false)
				u._rebuild_service_content()
		)
		act_h.add_child(turn_btn)

	if status_key == "active" or status_key == "ready":
		var trk_btn: Button = u._make_action_button("追踪中" if is_tracked else "追踪此任务", not is_tracked, Vector2(122.0, 38.0), 14)
		trk_btn.disabled = is_tracked
		trk_btn.pressed.connect(func() -> void:
			if u._rpg.has_method("set_tracked_quest") and bool(u._rpg.call("set_tracked_quest", cap_qid)):
				u._set_feedback("已将【%s】设为 HUD 追踪目标" % cap_title, true)
				u._rebuild_service_content()
		)
		act_h.add_child(trk_btn)
	elif status_key == "completed":
		var done_btn: Button = u._make_action_button("已领赏", false, Vector2(110.0, 38.0), 14)
		done_btn.disabled = true
		act_h.add_child(done_btn)


func _build_legacy_bounties_panel(u) -> void:
	for bdef: Dictionary in u.R35_BOUNTIES:
		var bid: String = str(bdef["id"])
		var target: int = maxi(1, int(bdef.get("target", 1)))
		var prog: int = u._compute_bounty_progress(bdef)
		var is_done: bool = u._completed_bounties.has(bid)
		var is_acc: bool = u._accepted_bounties.has(bid)
		var is_ready: bool = (not is_done) and is_acc and (prog >= target)

		var state_zh: String = "已完成" if is_done else ("已达标 · 可领赏" if is_ready else ("进行中" if is_acc else "可接取"))
		var state_col: Color = u.COL_MUTED if is_done else (u.COL_POS_GREEN if is_ready else (u.COL_GOLD_TEXT if is_acc else u.COL_ACCENT_SKY))

		var shell: Dictionary = u._make_r40_card_shell(u._content_vbox, state_col, u._resolve_bounty_icon(bdef), is_ready)
		var bv: VBoxContainer = shell["info_v"] as VBoxContainer

		var top_h: HBoxContainer = HBoxContainer.new()
		top_h.add_theme_constant_override("separation", 8)
		bv.add_child(top_h)
		var ttl: Label = u._make_label(str(bdef.get("title", bid)), 19, u.COL_R40_TITLE_INK, true, false)
		ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top_h.add_child(ttl)
		top_h.add_child(u._make_r40_pill(state_zh, u.COL_CARD_BG, state_col, state_col, 14))

		bv.add_child(u._make_r40_desc_label(str(bdef.get("desc", ""))))

		var rew_parts: Array[String] = [
			"%dG" % int(bdef.get("reward_gold", 0)),
			"%d 宿营经验" % int(bdef.get("reward_bonus_exp", 0)),
		]
		for ri_v: Variant in (bdef.get("reward_items", []) as Array):
			var ri: Dictionary = ri_v as Dictionary
			var idef: Dictionary = u._rpg.get_item_def(str(ri.get("item_id", "")))
			rew_parts.append("%s ×%d" % [str(idef.get("name_zh", ri.get("item_id", ""))), int(ri.get("qty", 1))])
		for re_v: Variant in (bdef.get("reward_equips", []) as Array):
			var edef: Dictionary = u._rpg.get_equipment_def(str(re_v))
			rew_parts.append("【%s】" % str(edef.get("name_zh", str(re_v))))

		bv.add_child(u._make_label("进度：%d / %d   |   赏金：%s" % [mini(prog, target), target, " + ".join(rew_parts)], 14, u.COL_R40_GOLD_PRICE, true, false))

		var act_h: HBoxContainer = u._make_r40_action_bar(bv)
		var btn_txt: String = "已领赏" if is_done else ("领取赏金" if is_ready else ("进行中" if is_acc else "接取委托"))
		var can_act: bool = (not is_done) and (not is_acc or is_ready)
		var btn: Button = u._make_action_button(btn_txt, is_ready or not is_acc, Vector2(126.0, 40.0), 15)
		btn.disabled = not can_act
		var cap_bdef: Dictionary = bdef
		btn.pressed.connect(func() -> void:
			u._handle_bounty_click(cap_bdef)
		)
		act_h.add_child(btn)


func _format_shop_card_source(shop_id: String, raw_source: String) -> String:
	var s: String = raw_source.strip_edges()
	if s.is_empty():
		return ""
	var skip_tokens: Array[String] = []
	match shop_id:
		"harbor_market":
			skip_tokens = ["海港大市集", "海港市集"]
		"weapon_shop", "hawk_smithy":
			skip_tokens = ["霍克锻造工坊", "霍克工坊"]
		"item_shop", "alchemy_atelier":
			skip_tokens = ["星露炼金馆"]
		"bakery":
			skip_tokens = ["米娅面包坊"]
		"caravan_trader":
			skip_tokens = ["北郊行脚商"]
		"south_bay_stall":
			skip_tokens = ["南湾海货摊"]
	if skip_tokens.is_empty():
		return s
	var kept: Array[String] = []
	for part: String in s.split("/"):
		var clean_p: String = part.strip_edges()
		if clean_p.is_empty():
			continue
		var is_cur_shop: bool = false
		for tok: String in skip_tokens:
			if clean_p.contains(tok):
				is_cur_shop = true
				break
		if not is_cur_shop:
			kept.append(clean_p)
	return " / ".join(kept)
