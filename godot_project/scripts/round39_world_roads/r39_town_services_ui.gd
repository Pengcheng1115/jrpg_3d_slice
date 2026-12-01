extends R35TownServicesUI
class_name R39TownServicesUI

## Round 39 Bright Sunlit B+ Unified Town & World-Road Services UI.
## - Adds exterior shops `caravan_trader` (北郊商队行脚商) & `south_bay_stall` (南湾渔村海货珍品摊).
## - Adds `sell` (「出售回收」) sub-tab to ALL 6 shops (`weapon_shop`, `item_shop`, `bakery`,
##   `harbor_market`, `caravan_trader`, `south_bay_stall`) with category filter, single sell,
##   batch sell (`卖×5`), and one-click `一键清仓杂物`.
## - Adds live stat delta preview + `购买并装备` shortcut button for equipment in shop catalogs.
## - Upgrades `guild_bounties` to drive `R39RPGState` persistent quests (accept / track / turn-in).
## - Displays `source_zh` origin hints on shop goods and alchemy ingredients.

const R39_SERVICE_META: Dictionary = {
	"weapon_shop": {
		"title": "霍克锻造工坊",
		"subtitle": "选购晨风守望与古碑重装，使用精铁矿与风鸣原石锻造强化 (+0 → +5)，亦可回收闲置装备",
		"icon": "hammer_windbell",
	},
	"item_shop": {
		"title": "星露道具与炼金馆",
		"subtitle": "购置草药与战备炼金弹药、调和 16 种炼金配方，或出售多余物资",
		"icon": "item_hipotion",
	},
	"alchemy": {
		"title": "星露炼金合成台",
		"subtitle": "消耗野外采集的草药、矿石、作物与海味素材，调和实用补给、干粮与高阶晶石",
		"icon": "item_elixir",
	},
	"bakery": {
		"title": "米娅海风面包坊",
		"subtitle": "新鲜出炉的肉桂蜂蜜卷与番红花面包，放入干粮盒可持续强化全队战力",
		"icon": "item_bread",
	},
	"harbor_market": {
		"title": "海港拱廊大市集",
		"subtitle": "汇聚商旅轻甲、游侠弓匕、晶石与港湾美食的 0m 阳光商廊，支持即时穿戴与回收",
		"icon": "acc_compass",
	},
	"caravan_trader": {
		"title": "北郊商队行脚商",
		"subtitle": "扎营在北境官道驿站的远行商队，供应行旅补给、战备投掷物与随身装备",
		"icon": "acc_compass",
	},
	"south_bay_stall": {
		"title": "南湾渔村海货珍品摊",
		"subtitle": "南湾海滨的新鲜海味浓汤、珍珠茶点与海岸秘宝装备摊位，高价回收战利品",
		"icon": "item_skewer",
	},
	"inn_rest": {
		"title": "晨风旅馆 · 玛尔塔客栈",
		"subtitle": "30G 享热腾腾麦酒与软床全队满恢复，亦可在此结算宿营奖励经验立即升级",
		"icon": "ui_windbell",
	},
	"cathedral_bless": {
		"title": "晨风大圣堂 · 光之祈福",
		"subtitle": "风铃圣像免费庇护旅人恢复生命，并可免费重置已分配的潜能点数",
		"icon": "art_heal",
	},
	"guild_bounties": {
		"title": "冒险者总行会 · 任务委托板",
		"subtitle": "承接并追踪主线与各地支线委托，达标后可在此或对应委托人处交付领赏",
		"icon": "ui_shield_role",
	},
}

const R39_SELL_FILTERS: Array[Dictionary] = [
	{"id": "all", "label": "全部"},
	{"id": "equipment", "label": "装备"},
	{"id": "item", "label": "道具"},
	{"id": "gem", "label": "晶石"},
	{"id": "material", "label": "素材"},
]

const R39_NPC_NAMES_ZH: Dictionary = {
	"morris": "镇长 莫里斯",
	"mia": "面包坊主 米娅",
	"hawk": "铁匠 霍克",
	"alchemy_master": "星露炼金师",
	"guild_clerk": "行会接待员",
	"outskirts_caravan_master": "北郊商队首领",
	"npc_r39_east_gate_captain": "东境守关队长 莱昂",
	"npc_r39_west_forest_ranger": "西境巡林官 席琳",
	"npc_r39_north_world_warden": "北境远行关守将 凯尔",
	"npc_south_bay_elder": "南湾渔村长老 巴托",
	"npc_r39_south_fishmonger": "南湾海货摊主 玛琳",
}

var _sell_filter_cat: String = "all"


func _build_shell() -> void:
	super._build_shell()
	if _backdrop != null:
		_backdrop.color = Color(0.05, 0.13, 0.22, 0.72)


func setup(rpg_state: R35RPGState, ui_theme: R35UITheme) -> void:
	if _rpg != null and is_instance_valid(_rpg) and _rpg.has_signal("quest_updated") and _rpg.is_connected("quest_updated", Callable(self, "_on_r39_quest_updated")):
		_rpg.disconnect("quest_updated", Callable(self, "_on_r39_quest_updated"))
	super.setup(rpg_state, ui_theme)
	if _rpg != null and _rpg.has_signal("quest_updated") and not _rpg.is_connected("quest_updated", Callable(self, "_on_r39_quest_updated")):
		_rpg.connect("quest_updated", Callable(self, "_on_r39_quest_updated"))


func _on_r39_quest_updated(_quest_id: String, _new_status: String) -> void:
	if _service_open and _active_service == "guild_bounties" and not _rebuilding:
		call_deferred("_deferred_refresh")


func _normalize_service_id(raw: String) -> String:
	var s: String = raw.strip_edges().to_lower()
	match s:
		"caravan_trader", "caravan", "outskirts_caravan", "north_caravan":
			return "caravan_trader"
		"south_bay_stall", "south_stall", "fish_stall", "south_fishmonger", "npc_r39_south_fishmonger":
			return "south_bay_stall"
		_:
			return super._normalize_service_id(raw)


func open_service(service_id: String, title_zh: String = "") -> void:
	var norm: String = _normalize_service_id(service_id)
	_active_service = norm
	_custom_title_zh = title_zh.strip_edges()
	_service_open = true
	visible = true
	if _root != null:
		_root.visible = true
	_sell_filter_cat = "all"

	match norm:
		"weapon_shop", "bakery", "caravan_trader", "south_bay_stall":
			_subtab_id = "buy"
		"item_shop":
			_subtab_id = "shop"
		"alchemy":
			_subtab_id = "alchemy"
		"harbor_market":
			_subtab_id = "gear"
		_:
			_subtab_id = ""

	if _rpg != null:
		var order: Array[String] = _rpg.get_hero_order()
		if not order.is_empty() and not order.has(_selected_hero_id):
			_selected_hero_id = order[0]

	_apply_responsive_layout()
	_rebuild_service_content()


func _rebuild_service_content() -> void:
	if _content_vbox == null or not is_instance_valid(_content_vbox):
		return
	_rebuilding = true

	var meta: Dictionary = R39_SERVICE_META.get(_active_service, SERVICE_META.get(_active_service, R39_SERVICE_META["item_shop"])) as Dictionary
	if _title_lbl != null:
		_title_lbl.text = _custom_title_zh if _custom_title_zh != "" else str(meta.get("title", "晨风镇服务"))
	if _subtitle_lbl != null:
		_subtitle_lbl.text = str(meta.get("subtitle", ""))
	if _header_icon != null:
		_header_icon.texture = _resolve_icon(str(meta.get("icon", "ui_windbell")))

	if _rpg != null:
		if _gold_lbl != null:
			_gold_lbl.text = "金币 %d G" % _rpg.get_gold()
		if _bonus_lbl != null:
			_bonus_lbl.text = "宿营经验池 %d EXP" % _rpg.get_bonus_exp_pool()

	if _feedback_lbl != null:
		_feedback_lbl.text = _last_feedback
		_feedback_lbl.add_theme_color_override("font_color", COL_POS_GREEN if _last_feedback_ok else COL_NEG_CORAL)

	_clear_children(_subtab_bar)
	_clear_children(_hero_bar)
	_clear_children(_content_vbox)

	if _rpg == null:
		_content_vbox.add_child(_make_label("正在初始化商铺与养成系统...", 16, COL_MUTED, true, false))
		_rebuilding = false
		return

	_populate_subtabs()
	_populate_hero_bar()

	match _active_service:
		"weapon_shop":
			if _subtab_id == "forge":
				_build_forge_enhance_panel()
			elif _subtab_id == "sell":
				_build_sell_recycle_panel()
			else:
				_build_shop_catalog_panel("hawk_smithy", true)
		"item_shop", "alchemy":
			if _subtab_id == "alchemy":
				_build_alchemy_panel()
			elif _subtab_id == "sell":
				_build_sell_recycle_panel()
			else:
				_build_shop_catalog_panel("alchemy_atelier", false)
		"bakery":
			if _subtab_id == "sell":
				_build_sell_recycle_panel()
			else:
				_build_bakery_panel()
		"harbor_market":
			if _subtab_id == "sell":
				_build_sell_recycle_panel()
			else:
				_build_harbor_market_panel()
		"caravan_trader":
			if _subtab_id == "sell":
				_build_sell_recycle_panel()
			else:
				_build_shop_catalog_panel("caravan_trader", false)
		"south_bay_stall":
			if _subtab_id == "sell":
				_build_sell_recycle_panel()
			else:
				_build_shop_catalog_panel("south_bay_stall", false)
		"inn_rest":
			_build_inn_rest_panel()
		"cathedral_bless":
			_build_cathedral_bless_panel()
		"guild_bounties":
			_build_guild_bounties_panel()
		_:
			_build_shop_catalog_panel("alchemy_atelier", false)

	_rebuilding = false


func _populate_subtabs() -> void:
	var tabs: Array[Dictionary] = []
	var rec_count: int = _get_recipes_list().size()
	match _active_service:
		"weapon_shop":
			tabs = [
				{"id": "buy", "label": "购买装备与晶石"},
				{"id": "forge", "label": "锻造强化 (+0 → +5)"},
				{"id": "sell", "label": "出售回收"},
			]
		"item_shop", "alchemy":
			tabs = [
				{"id": "shop", "label": "星露补给与法袍商店"},
				{"id": "alchemy", "label": "炼金合成 (%d 配方)" % rec_count},
				{"id": "sell", "label": "出售回收"},
			]
		"bakery":
			tabs = [
				{"id": "buy", "label": "面包与干粮购买"},
				{"id": "sell", "label": "出售回收"},
			]
		"harbor_market":
			tabs = [
				{"id": "gear", "label": "海港装备与晶石"},
				{"id": "goods", "label": "风味干粮与航海战备"},
				{"id": "sell", "label": "出售回收"},
			]
		"caravan_trader":
			tabs = [
				{"id": "buy", "label": "商队补给与行旅装备"},
				{"id": "sell", "label": "出售回收"},
			]
		"south_bay_stall":
			tabs = [
				{"id": "buy", "label": "海货珍品与海岸装备"},
				{"id": "sell", "label": "出售回收"},
			]

	_subtab_bar.visible = not tabs.is_empty()
	for t: Dictionary in tabs:
		var tid: String = str(t["id"])
		var btn: Button = _make_action_button(str(t["label"]), _subtab_id == tid, Vector2(180.0, 38.0), 14)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(func() -> void:
			_subtab_id = tid
			_rebuild_service_content()
		)
		_subtab_bar.add_child(btn)


func _populate_hero_bar() -> void:
	var need_hero_bar: bool = (
		(_active_service == "weapon_shop" and _subtab_id == "buy")
		or (_active_service == "harbor_market" and _subtab_id == "gear")
		or ((_active_service == "item_shop" or _active_service == "alchemy") and _subtab_id == "shop")
		or (_active_service == "caravan_trader" and _subtab_id == "buy")
		or (_active_service == "south_bay_stall" and _subtab_id == "buy")
	)
	_hero_bar.visible = need_hero_bar
	if not need_hero_bar:
		return

	var lbl: Label = _make_label("属性对比与直接穿戴目标：", 14, COL_INK_SEC, true, false)
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hero_bar.add_child(lbl)

	for hid: String in _rpg.get_hero_order():
		var st: Dictionary = _rpg.get_hero_stats(hid)
		var is_sel: bool = (hid == _selected_hero_id)
		var btn: Button = _make_action_button("%s Lv.%d (攻%d/魔%d/防%d)" % [
			str(st.get("name_zh", hid)),
			int(st.get("level", 1)),
			int(st.get("atk", 0)),
			int(st.get("mag", 0)),
			int(st.get("def", 0)),
		], is_sel, Vector2(0.0, 36.0), 13)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var cap_hid: String = hid
		btn.pressed.connect(func() -> void:
			_selected_hero_id = cap_hid
			_rebuild_service_content()
		)
		_hero_bar.add_child(btn)


# ============================================================================
# 1. Shop Catalog with Live Delta, Buy-and-Equip & Origin Hints
# ============================================================================

func _build_shop_catalog_panel(shop_id: String, equip_first: bool, filter_mode: String = "all") -> void:
	var catalog: Array[Dictionary] = _rpg.get_shop_catalog(shop_id)
	var cur_gold: int = _rpg.get_gold()
	var owned_eq: Dictionary = _rpg.get_owned_equipment()
	var owned_gems: Dictionary = _rpg.get_owned_gems()
	var slot_labels: Dictionary = _rpg.get_equip_slot_labels()
	var target_st: Dictionary = _rpg.get_hero_stats(_selected_hero_id)
	var target_name: String = str(target_st.get("name_zh", _selected_hero_id))
	var target_lv: int = int(target_st.get("level", 1))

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
		_content_vbox.add_child(_make_label("当前货架暂无商品。", 15, COL_MUTED, false, false))
		return

	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	_content_vbox.add_child(grid)

	for entry: Dictionary in filtered:
		var eid: String = str(entry.get("id", ""))
		var etype: String = str(entry.get("entry_type", "item"))
		var ename: String = str(entry.get("name_zh", eid))
		var rar: String = str(entry.get("rarity", "common"))
		var price: int = int(entry.get("price", 0))
		var rar_col: Color = _resolve_rarity_color(rar)
		var source_zh: String = str(entry.get("source_zh", ""))

		var card: PanelContainer = PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", _make_panel_box(COL_SUBCARD_BG, COL_BORDER_SKY, 1, 10, 12, 10))
		grid.add_child(card)

		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		card.add_child(row)

		var icon_box: PanelContainer = PanelContainer.new()
		icon_box.add_theme_stylebox_override("panel", _make_panel_box(COL_CARD_BG, rar_col, 2, 10, 4, 4))
		row.add_child(icon_box)

		var icon_tex: Texture2D = null
		if etype == "equipment" and _ui_theme != null:
			icon_tex = _ui_theme.resolve_equipment_icon(entry)
		elif etype == "gem" and _ui_theme != null:
			icon_tex = _ui_theme.resolve_gem_icon(entry)
		elif _ui_theme != null:
			icon_tex = _ui_theme.resolve_item_icon(entry)
		icon_box.add_child(_make_icon_rect(icon_tex, 50))

		var info_v: VBoxContainer = VBoxContainer.new()
		info_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_v.add_theme_constant_override("separation", 2)
		row.add_child(info_v)

		var owned_cnt: int = 0
		if etype == "equipment":
			owned_cnt = int((owned_eq.get(eid, {}) as Dictionary).get("count", 0))
		elif etype == "gem":
			owned_cnt = int(owned_gems.get(eid, 0))
		else:
			owned_cnt = _rpg.get_item_count(eid)

		var top_h: HBoxContainer = HBoxContainer.new()
		top_h.add_theme_constant_override("separation", 6)
		info_v.add_child(top_h)
		var nm_lbl: Label = _make_label(ename, 15, COL_INK, true, false)
		nm_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top_h.add_child(nm_lbl)
		if etype == "equipment":
			var slot_s: String = str(entry.get("slot", ""))
			top_h.add_child(_make_pill_badge(str(slot_labels.get(slot_s, slot_s)), COL_SKY_STRIP, COL_ACCENT_SKY))
		top_h.add_child(_make_label("持有 %d" % owned_cnt, 12, COL_MUTED, true, false))

		var desc_lbl: Label = _make_label(str(entry.get("desc_zh", "")), 12, COL_INK_SEC, false, false)
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info_v.add_child(desc_lbl)

		if not source_zh.is_empty():
			var src_lbl: Label = _make_label("来源：%s" % source_zh, 11, COL_ACCENT_SKY, false, false)
			src_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			info_v.add_child(src_lbl)

		var can_use: bool = false
		var req_lv: int = 1
		var eq_slot: String = "weapon"
		if etype == "equipment":
			var usable: Array = entry.get("usable_by", []) as Array
			can_use = usable.is_empty() or usable.has(_selected_hero_id)
			req_lv = int(entry.get("level_req", 1))
			eq_slot = str(entry.get("slot", "weapon"))
			if eq_slot == "acc":
				eq_slot = "acc1"
			if can_use:
				var delta: Dictionary = _rpg.preview_equip_delta(_selected_hero_id, eq_slot, eid)
				var delta_txt: String = _format_delta_inline(delta)
				var delta_col: Color = COL_POS_GREEN if _is_delta_positive(delta) else (COL_NEG_CORAL if _is_delta_negative(delta) else COL_MUTED)
				var lv_hint: String = "" if target_lv >= req_lv else " [等级不足]"
				info_v.add_child(_make_label("对比 %s (需Lv.%d): %s%s" % [target_name, req_lv, delta_txt, lv_hint], 12, delta_col, true, false))
			else:
				info_v.add_child(_make_label("适用: %s (需Lv.%d)" % [_format_usable_heroes(usable), req_lv], 12, COL_MUTED, false, false))

		var act_v: VBoxContainer = VBoxContainer.new()
		act_v.add_theme_constant_override("separation", 5)
		act_v.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_child(act_v)

		var price_lbl: Label = _make_label("%d G" % price, 16, COL_GOLD_TEXT, true, true)
		price_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		act_v.add_child(price_lbl)

		var buy_btn: Button = _make_action_button("购买", cur_gold >= price, Vector2(108.0, 32.0), 13)
		buy_btn.disabled = (cur_gold < price)
		var cap_sid: String = shop_id
		var cap_eid: String = eid
		var cap_etype: String = etype
		var cap_ename: String = ename
		buy_btn.pressed.connect(func() -> void:
			var bres: Dictionary = _rpg.buy_from_shop(cap_sid, cap_eid, cap_etype)
			if bool(bres.get("ok", false)):
				_set_feedback("已购入【%s】(-%dG)" % [cap_ename, price], true)
				service_action_completed.emit({"kind": "buy", "entry_id": cap_eid, "price": price})
			else:
				_set_feedback("购买失败：金币不足", false)
			_rebuild_service_content()
		)
		act_v.add_child(buy_btn)

		if etype == "item" and str(entry.get("category", "")) != "key":
			var buy3_btn: Button = _make_action_button("购买 ×3", cur_gold >= price * 3, Vector2(108.0, 28.0), 12)
			buy3_btn.disabled = (cur_gold < price * 3)
			buy3_btn.pressed.connect(func() -> void:
				var ok_cnt: int = 0
				for _i: int in range(3):
					var r3: Dictionary = _rpg.buy_from_shop(cap_sid, cap_eid, cap_etype)
					if bool(r3.get("ok", false)):
						ok_cnt += 1
				_set_feedback("已购入【%s】×%d" % [cap_ename, ok_cnt], ok_cnt > 0)
				service_action_completed.emit({"kind": "buy_multi", "entry_id": cap_eid, "qty": ok_cnt})
				_rebuild_service_content()
			)
			act_v.add_child(buy3_btn)
		elif etype == "equipment" and can_use:
			var can_buy_eq: bool = (cur_gold >= price) and (target_lv >= req_lv)
			var cap_eqs: String = eq_slot
			var bne_btn: Button = _make_action_button("购买并装备", can_buy_eq, Vector2(108.0, 30.0), 12)
			bne_btn.disabled = not can_buy_eq
			if target_lv < req_lv:
				bne_btn.tooltip_text = "%s 当前 Lv.%d，需 Lv.%d 方可穿戴" % [target_name, target_lv, req_lv]
			bne_btn.pressed.connect(func() -> void:
				var bres2: Dictionary = _rpg.buy_from_shop(cap_sid, cap_eid, "equipment")
				if not bool(bres2.get("ok", false)):
					_set_feedback("购买失败：金币不足", false)
					_rebuild_service_content()
					return
				var eres2: Dictionary = _rpg.equip_item(_selected_hero_id, cap_eqs, cap_eid)
				if bool(eres2.get("ok", false)):
					_set_feedback("已购入【%s】(-%dG) 并直接为 %s 装备！" % [cap_ename, price, target_name], true)
				else:
					_set_feedback("已购入【%s】(-%dG)，但未能穿戴（请检查等级或部位）" % [cap_ename, price], true)
				service_action_completed.emit({"kind": "buy_and_equip", "entry_id": cap_eid, "hero_id": _selected_hero_id, "price": price})
				_rebuild_service_content()
			)
			act_v.add_child(bne_btn)

			if owned_cnt > 0:
				var eq_now_btn: Button = _make_action_button("给%s穿戴" % target_name, target_lv >= req_lv, Vector2(108.0, 28.0), 11)
				eq_now_btn.disabled = (target_lv < req_lv)
				eq_now_btn.pressed.connect(func() -> void:
					var eres: Dictionary = _rpg.equip_item(_selected_hero_id, cap_eqs, cap_eid)
					if bool(eres.get("ok", false)):
						_set_feedback("已为 %s 穿戴【%s】" % [target_name, cap_ename], true)
					else:
						_set_feedback("穿戴失败：等级不足或已全部被穿戴", false)
					_rebuild_service_content()
				)
				act_v.add_child(eq_now_btn)


func _build_bakery_panel() -> void:
	var cur_gold: int = _rpg.get_gold()
	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	_content_vbox.add_child(grid)

	for iid: String in BAKERY_ITEM_IDS:
		var idef: Dictionary = _rpg.get_item_def(iid)
		if idef.is_empty():
			continue
		var price: int = int(idef.get("price", 0))
		var have_cnt: int = _rpg.get_item_count(iid)
		var is_pouch: bool = (str(idef.get("category", "")) == "pouch")
		var source_zh: String = str(idef.get("source_zh", ""))

		var card: PanelContainer = PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", _make_panel_box(COL_SUBCARD_BG, COL_BORDER_GOLD if is_pouch else COL_BORDER_SKY, 1, 10, 12, 10))
		grid.add_child(card)

		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		card.add_child(row)

		var itex: Texture2D = _ui_theme.resolve_item_icon(idef) if _ui_theme != null else null
		row.add_child(_make_icon_rect(itex, 50))

		var iv: VBoxContainer = VBoxContainer.new()
		iv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		iv.add_theme_constant_override("separation", 2)
		row.add_child(iv)
		iv.add_child(_make_label("%s  (持有 %d)" % [str(idef.get("name_zh", iid)), have_cnt], 15, COL_INK, true, false))
		var idesc: Label = _make_label(str(idef.get("desc_zh", "")), 12, COL_INK_SEC, false, false)
		idesc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		iv.add_child(idesc)
		if not source_zh.is_empty():
			iv.add_child(_make_label("来源：%s" % source_zh, 11, COL_ACCENT_SKY, false, false))

		var av: VBoxContainer = VBoxContainer.new()
		av.add_theme_constant_override("separation", 5)
		row.add_child(av)
		av.add_child(_make_label("%d G" % price, 15, COL_GOLD_TEXT, true, true))

		var bbtn: Button = _make_action_button("购买", cur_gold >= price, Vector2(108.0, 32.0), 13)
		bbtn.disabled = (cur_gold < price)
		var cap_iid: String = iid
		var cap_nm: String = str(idef.get("name_zh", iid))
		bbtn.pressed.connect(func() -> void:
			var bres: Dictionary = _rpg.buy_from_shop("harbor_market", cap_iid, "item")
			if bool(bres.get("ok", false)):
				_set_feedback("从米娅面包坊购入【%s】(-%dG)" % [cap_nm, price], true)
				service_action_completed.emit({"kind": "bakery_buy", "item_id": cap_iid})
			else:
				_set_feedback("购买失败：金币不足", false)
			_rebuild_service_content()
		)
		av.add_child(bbtn)

		if is_pouch and have_cnt > 0:
			var use_p_btn: Button = _make_action_button("装入干粮盒", true, Vector2(108.0, 30.0), 12)
			use_p_btn.pressed.connect(func() -> void:
				var ures: Dictionary = _rpg.use_item(cap_iid, "", false)
				if bool(ures.get("ok", false)):
					_set_feedback("【%s】已装入随身干粮盒，全队增益生效！" % cap_nm, true)
				_rebuild_service_content()
			)
			av.add_child(use_p_btn)


# ============================================================================
# 2. Sell & Recycle Sub-Tab (All 6 Shops)
# ============================================================================

func _build_sell_recycle_panel() -> void:
	var bar_card: PanelContainer = PanelContainer.new()
	bar_card.add_theme_stylebox_override("panel", _make_panel_box(COL_SKY_STRIP, COL_BORDER_SKY, 1, 10, 12, 8))
	_content_vbox.add_child(bar_card)

	var bar_h: HBoxContainer = HBoxContainer.new()
	bar_h.add_theme_constant_override("separation", 8)
	bar_card.add_child(bar_h)

	for f_def: Dictionary in R39_SELL_FILTERS:
		var fid: String = str(f_def["id"])
		var fbtn: Button = _make_action_button(str(f_def["label"]), _sell_filter_cat == fid, Vector2(82.0, 34.0), 13)
		var cap_fid: String = fid
		fbtn.pressed.connect(func() -> void:
			_sell_filter_cat = cap_fid
			_rebuild_service_content()
		)
		bar_h.add_child(fbtn)

	var spacer: Control = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar_h.add_child(spacer)

	var has_sell_all: bool = _rpg.has_method("sell_all_surplus_loot")
	var surplus_btn: Button = _make_action_button("一键清仓杂物", has_sell_all, Vector2(152.0, 36.0), 13)
	surplus_btn.disabled = not has_sell_all
	surplus_btn.pressed.connect(func() -> void:
		if not _rpg.has_method("sell_all_surplus_loot"):
			_set_feedback("当前版本暂不支持一键清仓", false)
			return
		var res_v: Variant = _rpg.call("sell_all_surplus_loot")
		var res: Dictionary = res_v as Dictionary if (res_v is Dictionary) else {}
		var sold_cnt: int = int(res.get("sold_count", 0))
		var gold_earn: int = int(res.get("gold_earned", 0))
		if sold_cnt > 0:
			_set_feedback("一键清仓完成！售出 %d 件多余杂物与重复装备，获得 +%d G！" % [sold_cnt, gold_earn], true)
			service_action_completed.emit({"kind": "sell_surplus", "sold_count": sold_cnt, "gold_earned": gold_earn})
		else:
			_set_feedback("行囊很整洁，当前没有可安全清仓的多余杂物", true)
		_rebuild_service_content()
	)
	bar_h.add_child(surplus_btn)

	var entries: Array[Dictionary] = _fetch_sellable_entries(_sell_filter_cat)
	if entries.is_empty():
		var empty_card: PanelContainer = PanelContainer.new()
		empty_card.add_theme_stylebox_override("panel", _make_panel_box(COL_SUBCARD_BG, COL_BORDER_SKY, 1, 10, 14, 14))
		_content_vbox.add_child(empty_card)
		empty_card.add_child(_make_label("当前分类下没有可出售的未穿戴物品（已穿戴装备、已镶嵌晶石与重要珍藏受保护）。", 14, COL_MUTED, false, false))
		return

	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	_content_vbox.add_child(grid)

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

		var card: PanelContainer = PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", _make_panel_box(COL_SUBCARD_BG, COL_BORDER_SKY, 1, 10, 12, 10))
		grid.add_child(card)

		var hbox: HBoxContainer = HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 10)
		card.add_child(hbox)

		var icon_frame: PanelContainer = PanelContainer.new()
		icon_frame.add_theme_stylebox_override("panel", _make_panel_box(COL_CARD_BG, _resolve_rarity_color(rar), 2, 10, 4, 4))
		hbox.add_child(icon_frame)
		var icon_def: Dictionary = row_d.get("def", row_d) as Dictionary if (row_d.get("def", null) is Dictionary) else row_d
		icon_frame.add_child(_make_icon_rect(_resolve_entry_icon(etype, eid, icon_def), 48))

		var iv: VBoxContainer = VBoxContainer.new()
		iv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		iv.add_theme_constant_override("separation", 2)
		hbox.add_child(iv)

		var top_h: HBoxContainer = HBoxContainer.new()
		top_h.add_theme_constant_override("separation", 6)
		iv.add_child(top_h)
		var nm_l: Label = _make_label(ename, 15, COL_INK, true, false)
		nm_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top_h.add_child(nm_l)
		top_h.add_child(_make_pill_badge(cat_tag, COL_SKY_STRIP, COL_ACCENT_SKY))
		var qty_txt: String = "可售 ×%d" % sell_qty if locked_qty <= 0 else ("可售 ×%d (已装备 %d)" % [sell_qty, locked_qty])
		top_h.add_child(_make_label(qty_txt, 12, COL_POS_GREEN, true, false))

		var desc_s: String = str(row_d.get("desc_zh", ""))
		if not desc_s.is_empty():
			var d_lbl: Label = _make_label(desc_s, 12, COL_INK_SEC, false, false)
			d_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			iv.add_child(d_lbl)
		if not source_zh.is_empty():
			iv.add_child(_make_label("来源：%s" % source_zh, 11, COL_MUTED, false, false))

		var av: VBoxContainer = VBoxContainer.new()
		av.add_theme_constant_override("separation", 5)
		av.alignment = BoxContainer.ALIGNMENT_CENTER
		hbox.add_child(av)

		var pr_l: Label = _make_label("+%d G" % unit_price, 15, COL_GOLD_TEXT, true, true)
		pr_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		av.add_child(pr_l)

		var cap_etype: String = etype
		var cap_eid: String = eid
		var cap_ename: String = ename

		var sell1_btn: Button = _make_action_button("卖出", true, Vector2(96.0, 32.0), 13)
		sell1_btn.pressed.connect(func() -> void:
			_execute_sell(cap_etype, cap_eid, cap_ename, 1)
		)
		av.add_child(sell1_btn)

		var sell5_btn: Button = _make_action_button("卖×5", sell_qty >= 5, Vector2(96.0, 28.0), 12)
		sell5_btn.disabled = (sell_qty < 5)
		sell5_btn.pressed.connect(func() -> void:
			_execute_sell(cap_etype, cap_eid, cap_ename, 5)
		)
		av.add_child(sell5_btn)


func _execute_sell(etype: String, eid: String, ename: String, qty: int) -> void:
	if not _rpg.has_method("sell_entry"):
		_set_feedback("当前系统未启用出售接口", false)
		return
	var res_v: Variant = _rpg.call("sell_entry", etype, eid, qty)
	var res: Dictionary = res_v as Dictionary if (res_v is Dictionary) else {}
	if bool(res.get("ok", false)):
		var sold_q: int = int(res.get("sold_qty", res.get("qty", qty)))
		var gold_e: int = int(res.get("gold_earned", 0))
		_set_feedback("已出售【%s】×%d，获得 +%d G！" % [ename, sold_q, gold_e], true)
		service_action_completed.emit({"kind": "sell", "entry_type": etype, "entry_id": eid, "qty": sold_q, "gold_earned": gold_e})
	else:
		_set_feedback("出售失败：%s" % str(res.get("reason", "物品受保护或数量不足")), false)
	_rebuild_service_content()


func _fetch_sellable_entries(filter_cat: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _rpg.has_method("get_sellable_entries"):
		var raw_v: Variant = _rpg.call("get_sellable_entries", filter_cat)
		if raw_v is Array:
			for item_v: Variant in (raw_v as Array):
				if item_v is Dictionary:
					out.append((item_v as Dictionary).duplicate(true))
		return out

	# Fallback only if legacy R35RPGState is used
	if filter_cat == "all" or filter_cat == "item" or filter_cat == "material":
		var cats: Array[String] = ["material"] if filter_cat == "material" else ["consumable", "tactical", "pouch", "material"]
		for c: String in cats:
			for it: Dictionary in _rpg.get_items_by_category(c):
				var sp: int = int(it.get("sell_price", maxi(1, int(it.get("price", 0)) / 2)))
				if sp > 0:
					var d: Dictionary = it.duplicate(true)
					d["entry_type"] = "item"
					d["sellable_qty"] = int(it.get("count", 0))
					d["sell_price"] = sp
					out.append(d)
	return out


func _resolve_entry_icon(etype: String, _eid: String, def: Dictionary) -> Texture2D:
	if _ui_theme == null:
		return null
	if etype == "equipment":
		return _ui_theme.resolve_equipment_icon(def)
	if etype == "gem":
		return _ui_theme.resolve_gem_icon(def)
	return _ui_theme.resolve_item_icon(def)


# ============================================================================
# 3. Alchemy 16-Recipe Synthesis Panel with Ingredient Origin Hints
# ============================================================================

func _get_recipes_list() -> Array[Dictionary]:
	if _rpg == null:
		return []
	if _rpg.has_method("get_all_recipes"):
		var raw_v: Variant = _rpg.call("get_all_recipes")
		var out: Array[Dictionary] = []
		if raw_v is Array:
			for r_v: Variant in (raw_v as Array):
				if r_v is Dictionary:
					out.append((r_v as Dictionary).duplicate(true))
		return out
	return _rpg.get_alchemy_recipes()


func _build_alchemy_panel() -> void:
	var recipes: Array[Dictionary] = _get_recipes_list()
	var cur_gold: int = _rpg.get_gold()

	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	_content_vbox.add_child(grid)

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
		if out_type == "gem":
			var gdef: Dictionary = _rpg.get_gem_def(out_id)
			out_tex = _ui_theme.resolve_gem_icon(gdef) if _ui_theme != null else null
			have_out = int(_rpg.get_owned_gems().get(out_id, 0))
		elif out_type == "equipment":
			var edef: Dictionary = _rpg.get_equipment_def(out_id)
			out_tex = _ui_theme.resolve_equipment_icon(edef) if _ui_theme != null else null
			have_out = int((_rpg.get_owned_equipment().get(out_id, {}) as Dictionary).get("count", 0))
		else:
			var idef: Dictionary = _rpg.get_item_def(out_id)
			out_tex = _ui_theme.resolve_item_icon(idef) if _ui_theme != null else null
			have_out = _rpg.get_item_count(out_id)

		var all_ok: bool = (cur_gold >= g_cost)
		for ing_v: Variant in ings:
			var ing: Dictionary = ing_v as Dictionary
			var mid: String = str(ing.get("item_id", ing.get("id", "")))
			var need_q: int = int(ing.get("qty", 1))
			if _rpg.get_item_count(mid) < need_q:
				all_ok = false

		var card: PanelContainer = PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", _make_panel_box(COL_SUBCARD_BG, COL_BORDER_GOLD if all_ok else COL_BORDER_SKY, 1, 10, 12, 10))
		grid.add_child(card)

		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		card.add_child(row)

		var out_frame: PanelContainer = PanelContainer.new()
		out_frame.add_theme_stylebox_override("panel", _make_panel_box(COL_CARD_BG, COL_BORDER_GOLD, 2, 10, 4, 4))
		row.add_child(out_frame)
		out_frame.add_child(_make_icon_rect(out_tex, 52))

		var rv: VBoxContainer = VBoxContainer.new()
		rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rv.add_theme_constant_override("separation", 3)
		row.add_child(rv)

		rv.add_child(_make_label("%s ×%d  (已持有 %d)" % [rname, out_qty, have_out], 15, COL_INK, true, false))
		var rdesc: Label = _make_label(str(rec.get("desc_zh", "")), 12, COL_INK_SEC, false, false)
		rdesc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rv.add_child(rdesc)

		var ing_h: HBoxContainer = HBoxContainer.new()
		ing_h.add_theme_constant_override("separation", 10)
		rv.add_child(ing_h)

		var source_hints: Array[String] = []
		for ing_v: Variant in ings:
			var ing: Dictionary = ing_v as Dictionary
			var mid: String = str(ing.get("item_id", ing.get("id", "")))
			var need_q: int = int(ing.get("qty", 1))
			var have_q: int = _rpg.get_item_count(mid)
			var mdef: Dictionary = _rpg.get_item_def(mid)
			var mname: String = str(mdef.get("name_zh", mid))
			var msrc: String = str(mdef.get("source_zh", ""))
			if not msrc.is_empty():
				source_hints.append("%s：%s" % [mname, msrc])
			var mtex: Texture2D = _ui_theme.resolve_item_icon(mdef) if _ui_theme != null else null
			var one_ing_h: HBoxContainer = HBoxContainer.new()
			one_ing_h.add_theme_constant_override("separation", 4)
			ing_h.add_child(one_ing_h)
			one_ing_h.add_child(_make_icon_rect(mtex, 24))
			one_ing_h.add_child(_make_label("%s %d/%d" % [mname, have_q, need_q], 12, COL_POS_GREEN if have_q >= need_q else COL_NEG_CORAL, true, false))

		ing_h.add_child(_make_label("费用 %dG" % g_cost, 12, COL_GOLD_TEXT if cur_gold >= g_cost else COL_NEG_CORAL, true, false))

		if not source_hints.is_empty():
			var hint_lbl: Label = _make_label("素材出处：" + "  |  ".join(source_hints), 11, COL_ACCENT_SKY, false, false)
			hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			rv.add_child(hint_lbl)

		var synth_btn: Button = _make_action_button("炼金合成", all_ok, Vector2(106.0, 42.0), 13)
		synth_btn.disabled = not all_ok
		var cap_rid: String = rid
		var cap_rname: String = rname
		synth_btn.pressed.connect(func() -> void:
			var sres: Dictionary
			if _rpg.has_method("craft_alchemy_recipe"):
				sres = _rpg.call("craft_alchemy_recipe", cap_rid) as Dictionary
			else:
				sres = _rpg.synthesize_recipe(cap_rid)
			if bool(sres.get("ok", false)):
				record_bounty_progress("alchemy_synth", 1)
				_set_feedback("调和成功！获得【%s】×%d！" % [cap_rname, out_qty], true)
				service_action_completed.emit({"kind": "alchemy", "recipe_id": cap_rid, "result_id": out_id})
			else:
				_set_feedback("合成失败：素材或金币不足", false)
			_rebuild_service_content()
		)
		row.add_child(synth_btn)


# ============================================================================
# 4. Persistent Guild Bounties & Quest Board (`guild_bounties`)
# ============================================================================

func _build_guild_bounties_panel() -> void:
	if not _rpg.has_method("get_all_quests_grouped"):
		super._build_guild_bounties_panel()
		return

	var grouped_v: Variant = _rpg.call("get_all_quests_grouped")
	var grouped: Dictionary = grouped_v as Dictionary if (grouped_v is Dictionary) else {}
	var tracked_id: String = str(_rpg.call("get_tracked_quest_id")) if _rpg.has_method("get_tracked_quest_id") else ""

	var sections: Array[Dictionary] = [
		{"key": "ready", "title": "可交付领取奖励", "col": COL_POS_GREEN},
		{"key": "active", "title": "正在进行中的委托", "col": COL_ACCENT_SKY},
		{"key": "available", "title": "行会可接取委托", "col": COL_ACCENT_GOLD},
		{"key": "completed", "title": "已完成归档", "col": COL_MUTED},
	]

	var any_shown: bool = false
	for sec: Dictionary in sections:
		var skey: String = str(sec["key"])
		var list_v: Variant = grouped.get(skey, [])
		var arr: Array = list_v as Array if (list_v is Array) else []
		if arr.is_empty():
			continue
		any_shown = true

		var hdr: Label = _make_label("%s (%d)" % [str(sec["title"]), arr.size()], 16, sec["col"] as Color, true, false)
		_content_vbox.add_child(hdr)

		for q_item_v: Variant in arr:
			var qsnap: Dictionary = _resolve_quest_snapshot(q_item_v)
			if qsnap.is_empty():
				continue
			_append_guild_quest_card(qsnap, skey, tracked_id)

	if not any_shown:
		_content_vbox.add_child(_make_label("暂无任务数据。", 15, COL_MUTED, false, false))


func _resolve_quest_snapshot(raw_item: Variant) -> Dictionary:
	if raw_item is String:
		if _rpg.has_method("get_quest_progress"):
			var pv: Variant = _rpg.call("get_quest_progress", str(raw_item))
			return pv as Dictionary if (pv is Dictionary) else {}
		return {}
	if raw_item is Dictionary:
		var d: Dictionary = raw_item as Dictionary
		var qid: String = str(d.get("quest_id", d.get("id", "")))
		if not d.has("objectives") and qid != "" and _rpg.has_method("get_quest_progress"):
			var pv2: Variant = _rpg.call("get_quest_progress", qid)
			if pv2 is Dictionary and not (pv2 as Dictionary).is_empty():
				return pv2 as Dictionary
		return d
	return {}


func _append_guild_quest_card(qsnap: Dictionary, status_key: String, tracked_id: String) -> void:
	var qid: String = str(qsnap.get("quest_id", qsnap.get("id", "")))
	var title_zh: String = str(qsnap.get("title_zh", qsnap.get("title", qid)))
	var desc_zh: String = str(qsnap.get("desc_zh", qsnap.get("desc", "")))
	var is_main: bool = bool(qsnap.get("is_main", str(qsnap.get("quest_type", qsnap.get("type", ""))) == "main" or qid.begins_with("q_main")))
	var is_tracked: bool = (qid != "" and qid == tracked_id)
	var is_ready: bool = (status_key == "ready")
	var is_done: bool = (status_key == "completed")

	var bg: Color = Color(0.92, 0.99, 0.94, 0.98) if is_ready else (Color(0.96, 0.98, 1.0, 0.88) if is_done else COL_SUBCARD_BG)
	var bd: Color = COL_BORDER_GOLD if (is_ready or is_tracked) else COL_BORDER_SKY
	var card: PanelContainer = PanelContainer.new()
	card.add_theme_stylebox_override("panel", _make_panel_box(bg, bd, 2 if (is_ready or is_tracked) else 1, 10, 12, 10))
	_content_vbox.add_child(card)

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	card.add_child(row)

	row.add_child(_make_icon_rect(_resolve_quest_icon(qsnap), 50))

	var bv: VBoxContainer = VBoxContainer.new()
	bv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bv.add_theme_constant_override("separation", 4)
	row.add_child(bv)

	var top_h: HBoxContainer = HBoxContainer.new()
	top_h.add_theme_constant_override("separation", 8)
	bv.add_child(top_h)
	top_h.add_child(_make_pill_badge("主线" if is_main else "支线", Color(0.99, 0.94, 0.80, 1.0) if is_main else COL_SKY_STRIP, COL_GOLD_TEXT if is_main else COL_ACCENT_SKY))
	top_h.add_child(_make_label(title_zh, 16, COL_INK, true, false))

	var state_zh: String = "已完成" if is_done else ("可交付领赏" if is_ready else ("进行中" if status_key == "active" else "可接取"))
	var state_col: Color = COL_MUTED if is_done else (COL_POS_GREEN if is_ready else (COL_ACCENT_SKY if status_key == "active" else COL_GOLD_TEXT))
	top_h.add_child(_make_pill_badge(state_zh, COL_CARD_BG, state_col))
	if is_tracked and not is_done:
		top_h.add_child(_make_pill_badge("HUD追踪中", Color(1.0, 0.95, 0.78, 1.0), COL_GOLD_TEXT))

	if not desc_zh.is_empty():
		var d_lbl: Label = _make_label(desc_zh, 13, COL_INK_SEC, false, false)
		d_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		bv.add_child(d_lbl)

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
		oh.add_child(_make_label("%s %s" % [mark_s, o_lbl], 12, COL_POS_GREEN if o_done else COL_INK_SEC, o_done, false))
		var pb: ProgressBar = _make_progress_bar(float(mini(o_cur, o_tgt)), float(o_tgt), COL_HP_GREEN if o_done else COL_ACCENT_SKY, 6.0)
		pb.custom_minimum_size = Vector2(110.0, 6.0)
		pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		oh.add_child(pb)
		oh.add_child(_make_label("%d/%d" % [mini(o_cur, o_tgt), o_tgt], 12, COL_INK, true, true))

	var giver_id: String = str(qsnap.get("giver_npc_id", qsnap.get("giver", "")))
	var turnin_id: String = str(qsnap.get("turnin_npc_id", qsnap.get("turnin", giver_id)))
	var giver_zh: String = str(qsnap.get("giver_name_zh", ""))
	if giver_zh.is_empty():
		giver_zh = str(R39_NPC_NAMES_ZH.get(giver_id, giver_id))
	var turnin_zh: String = str(qsnap.get("turnin_name_zh", ""))
	if turnin_zh.is_empty():
		turnin_zh = str(R39_NPC_NAMES_ZH.get(turnin_id, turnin_id))
	var rew_txt: String = _format_quest_rewards(qsnap)
	bv.add_child(_make_label("委托人：%s  |  交付：%s  |  报酬：%s" % [giver_zh, turnin_zh, rew_txt], 12, COL_GOLD_TEXT, true, false))

	var act_v: VBoxContainer = VBoxContainer.new()
	act_v.add_theme_constant_override("separation", 6)
	act_v.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(act_v)

	var cap_qid: String = qid
	var cap_title: String = title_zh
	if status_key == "available":
		var acc_btn: Button = _make_action_button("接取委托", true, Vector2(124.0, 38.0), 13)
		acc_btn.pressed.connect(func() -> void:
			if _rpg.has_method("accept_quest"):
				var ares: Dictionary = _rpg.call("accept_quest", cap_qid) as Dictionary
				if bool(ares.get("ok", false)):
					_set_feedback("已接取委托【%s】！" % cap_title, true)
					service_action_completed.emit({"kind": "quest_accept", "quest_id": cap_qid})
				else:
					_set_feedback("接取失败：%s" % str(ares.get("reason", "")), false)
				_rebuild_service_content()
		)
		act_v.add_child(acc_btn)
	elif status_key == "ready":
		var turn_btn: Button = _make_action_button("交付领赏", true, Vector2(124.0, 38.0), 13)
		turn_btn.pressed.connect(func() -> void:
			if _rpg.has_method("turnin_quest"):
				var tres: Dictionary = _rpg.call("turnin_quest", cap_qid) as Dictionary
				if bool(tres.get("ok", false)):
					_set_feedback("已交付委托【%s】并领取全部报酬！" % cap_title, true)
					service_action_completed.emit({"kind": "quest_turnin", "quest_id": cap_qid})
				else:
					_set_feedback("交付失败：%s" % str(tres.get("reason", "")), false)
				_rebuild_service_content()
		)
		act_v.add_child(turn_btn)

	if status_key == "active" or status_key == "ready":
		var trk_btn: Button = _make_action_button("追踪中" if is_tracked else "追踪此任务", not is_tracked, Vector2(124.0, 30.0), 12)
		trk_btn.disabled = is_tracked
		trk_btn.pressed.connect(func() -> void:
			if _rpg.has_method("set_tracked_quest") and bool(_rpg.call("set_tracked_quest", cap_qid)):
				_set_feedback("已将【%s】设为 HUD 追踪目标" % cap_title, true)
				_rebuild_service_content()
		)
		act_v.add_child(trk_btn)
	elif status_key == "completed":
		var done_btn: Button = _make_action_button("已领赏", false, Vector2(124.0, 36.0), 13)
		done_btn.disabled = true
		act_v.add_child(done_btn)


func _format_quest_rewards(qsnap: Dictionary) -> String:
	var rew: Dictionary = qsnap.get("rewards", qsnap) as Dictionary
	var parts: Array[String] = []
	var rg: int = int(rew.get("gold", rew.get("reward_gold", 0)))
	var rexp: int = int(rew.get("bonus_exp", rew.get("reward_bonus_exp", 0)))
	if rg > 0:
		parts.append("%dG" % rg)
	if rexp > 0:
		parts.append("%d 宿营经验" % rexp)
	for ri_v: Variant in (rew.get("items", rew.get("reward_items", [])) as Array):
		if ri_v is Dictionary:
			var ri: Dictionary = ri_v as Dictionary
			var iid: String = str(ri.get("item_id", ri.get("id", "")))
			var idef: Dictionary = _rpg.get_item_def(iid)
			parts.append("%s×%d" % [str(idef.get("name_zh", iid)), int(ri.get("qty", 1))])
	for re_v: Variant in (rew.get("equips", rew.get("equipment", rew.get("reward_equips", []))) as Array):
		var eq_id: String = str(re_v)
		var edef: Dictionary = _rpg.get_equipment_def(eq_id)
		parts.append("【%s】" % str(edef.get("name_zh", eq_id)))
	for rgm_v: Variant in (rew.get("gems", rew.get("reward_gems", [])) as Array):
		var gm_id: String = str(rgm_v)
		var gdef: Dictionary = _rpg.get_gem_def(gm_id)
		parts.append("晶石【%s】" % str(gdef.get("name_zh", gm_id)))
	return " + ".join(parts) if not parts.is_empty() else "行会声望"


func _resolve_quest_icon(qsnap: Dictionary) -> Texture2D:
	if _ui_theme == null:
		return null
	var rew: Dictionary = qsnap.get("rewards", qsnap) as Dictionary
	var eqs: Array = rew.get("equips", rew.get("equipment", rew.get("reward_equips", []))) as Array
	if not eqs.is_empty():
		return _ui_theme.resolve_equipment_icon(_rpg.get_equipment_def(str(eqs[0])))
	var gms: Array = rew.get("gems", rew.get("reward_gems", [])) as Array
	if not gms.is_empty():
		return _ui_theme.resolve_gem_icon(_rpg.get_gem_def(str(gms[0])))
	var items: Array = rew.get("items", rew.get("reward_items", [])) as Array
	if not items.is_empty() and items[0] is Dictionary:
		var iid: String = str((items[0] as Dictionary).get("item_id", (items[0] as Dictionary).get("id", "")))
		return _ui_theme.resolve_item_icon(_rpg.get_item_def(iid))
	return _ui_theme.get_icon("ui_windbell" if bool(qsnap.get("is_main", false)) else "ui_shield_role")
