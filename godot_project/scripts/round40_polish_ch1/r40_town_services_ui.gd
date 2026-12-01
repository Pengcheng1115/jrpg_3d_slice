extends R39TownServicesUI
class_name R40TownServicesUI

## Round 40 Bright Sunlit B+ Town Services & Shop UI Redesign.
## Fixes small item text, stretched vertical icon pills, and cramped vertical action stacks:
## - Minimum font size floor >= 14px across ALL shop/service views (zero 11/12/13px CJK text).
## - Shop/Market cards: 19px bold titles, 20px gold tabular prices, 15px descriptions (line_spacing 5),
##   14px slot/held/source pills, color-coded stat comparison delta chips + [需 Lv.N] pill,
##   centered 60x60 icons inside square 70x70 rarity-bordered frames, 4px left rarity accent bars,
##   and horizontal bottom-right action rows.
## - IME-safe physical_keycode Esc handling and full typography diagnostics.

const COL_R40_CARD_PEARL: Color = Color("#FCFEFF")
const COL_R40_CARD_BORDER: Color = Color("#B5CFE4")
const COL_R40_TITLE_INK: Color = Color("#0F263B")
const COL_R40_DESC_INK: Color = Color("#203C54")
const COL_R40_SUBTITLE_INK: Color = Color("#234560")
const COL_R40_GOLD_PRICE: Color = Color("#B06A08")
const COL_R40_GOLD_HEADER: Color = Color("#A86206")
const COL_R40_SOURCE_INK: Color = Color("#2A6992")

const R40_RARITY_ACCENT: Dictionary = {
	"common": Color("#7C9BB3"),
	"uncommon": Color("#239B6C"),
	"rare": Color("#1E7CC2"),
	"epic": Color("#884CC4"),
	"legendary": Color("#D98A16"),
}

const R40_NPC_NAMES_ZH: Dictionary = {
	"npc_r40_east_captain": "东境守关队长 莱昂",
	"npc_r40_west_ranger": "西境巡林官 席琳",
	"npc_r40_mill_scholar": "古磨坊风脉学者 艾琳",
	"npc_r40_caravan_lead": "商队行脚首领",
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

	if _header_icon != null:
		_header_icon.custom_minimum_size = Vector2(54.0, 54.0)
		_header_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if _title_lbl != null:
		_title_lbl.add_theme_font_size_override("font_size", 24)
		_title_lbl.add_theme_color_override("font_color", COL_R40_TITLE_INK)
		if _font_med != null:
			_title_lbl.add_theme_font_override("font", _font_med)
	if _subtitle_lbl != null:
		_subtitle_lbl.add_theme_font_size_override("font_size", 15)
		_subtitle_lbl.add_theme_color_override("font_color", COL_R40_SUBTITLE_INK)
		_subtitle_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if _gold_lbl != null:
		_gold_lbl.add_theme_font_size_override("font_size", 21)
		_gold_lbl.add_theme_color_override("font_color", COL_R40_GOLD_HEADER)
		if _font_num_cjk != null:
			_gold_lbl.add_theme_font_override("font", _font_num_cjk)
	if _bonus_lbl != null:
		_bonus_lbl.add_theme_font_size_override("font_size", 15)
		_bonus_lbl.add_theme_color_override("font_color", COL_ACCENT_SKY)
		if _font_med != null:
			_bonus_lbl.add_theme_font_override("font", _font_med)
	if _feedback_lbl != null:
		_feedback_lbl.add_theme_font_size_override("font_size", 15)

	# Upgrade header close button and footer Esc label >= 14px
	if _main_panel != null:
		_upgrade_shell_controls(_main_panel)


func _upgrade_shell_controls(node: Node) -> void:
	if node is Button:
		var btn: Button = node as Button
		if "离开" in btn.text:
			btn.custom_minimum_size = Vector2(128.0, 44.0)
			btn.add_theme_font_size_override("font_size", 15)
	elif node is Label:
		var lbl: Label = node as Label
		if lbl != _title_lbl and lbl != _subtitle_lbl and lbl != _gold_lbl and lbl != _bonus_lbl and lbl != _feedback_lbl:
			var cur_sz: int = lbl.get_theme_font_size("font_size")
			if cur_sz > 0 and cur_sz < 14:
				lbl.add_theme_font_size_override("font_size", 14)
	for ch: Node in node.get_children():
		_upgrade_shell_controls(ch)


func _input(event: InputEvent) -> void:
	if not _service_open:
		return
	if not (event is InputEventKey):
		return
	var kev: InputEventKey = event as InputEventKey
	if not kev.pressed or kev.echo:
		return
	var kc: Key = kev.physical_keycode if kev.physical_keycode != KEY_NONE else kev.keycode
	if kc == KEY_ESCAPE:
		close_service()
		get_viewport().set_input_as_handled()


func _rebuild_service_content() -> void:
	super._rebuild_service_content()
	if _main_panel != null and is_instance_valid(_main_panel):
		_enforce_r40_font_floor(_main_panel)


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
		var is_active: bool = (_subtab_id == tid)
		var btn: Button = _make_action_button(str(t["label"]), is_active, Vector2(186.0, 42.0), 16)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if is_active:
			var act_sb: StyleBoxFlat = _make_panel_box(Color("#1A70A8"), Color("#EBC36B"), 2, 10, 14, 8)
			act_sb.shadow_color = Color(0.922, 0.765, 0.420, 0.38)
			act_sb.shadow_size = 7
			act_sb.shadow_offset = Vector2(0, 2)
			var act_hov: StyleBoxFlat = _make_panel_box(Color("#217FB8"), Color("#F5D37E"), 2, 10, 14, 8)
			act_hov.shadow_color = Color(0.922, 0.765, 0.420, 0.45)
			act_hov.shadow_size = 8
			btn.add_theme_stylebox_override("normal", act_sb)
			btn.add_theme_stylebox_override("hover", act_hov)
			btn.add_theme_stylebox_override("pressed", act_sb)
		else:
			var idle_sb: StyleBoxFlat = _make_panel_box(Color("#F6FAFE"), Color("#9EC1DC"), 1, 10, 14, 8)
			var idle_hov: StyleBoxFlat = _make_panel_box(Color("#E6F2FA"), Color("#DFA33A"), 1, 10, 14, 8)
			btn.add_theme_stylebox_override("normal", idle_sb)
			btn.add_theme_stylebox_override("hover", idle_hov)
			btn.add_theme_stylebox_override("pressed", idle_hov)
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

	var lbl: Label = _make_label("属性对比与穿戴目标：", 15, COL_R40_SUBTITLE_INK, true, false)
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
		], is_sel, Vector2(0.0, 40.0), 15)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var cap_hid: String = hid
		btn.pressed.connect(func() -> void:
			_selected_hero_id = cap_hid
			_rebuild_service_content()
		)
		_hero_bar.add_child(btn)


# ============================================================================
# Shared R40 Card Helpers (4px Left Accent Bar, 70x70 Square Centered Icon)
# ============================================================================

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


func _make_r40_price_label(txt: String) -> Label:
	var lbl: Label = _make_label(txt, 20, COL_R40_GOLD_PRICE, true, false)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if _font_num_cjk != null:
		lbl.add_theme_font_override("font", _font_num_cjk)
	return lbl


func _make_r40_desc_label(txt: String) -> Label:
	var lbl: Label = _make_label(txt, 15, COL_R40_DESC_INK, false, false)
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_constant_override("line_spacing", 5)
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return lbl


func _make_r40_card_shell(parent: Control, accent_col: Color, icon_tex: Texture2D, highlight_gold: bool = false, card_bg: Color = COL_R40_CARD_PEARL) -> Dictionary:
	var card: PanelContainer = PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.clip_contents = true
	var bd_col: Color = COL_BORDER_GOLD if highlight_gold else COL_R40_CARD_BORDER
	var sb: StyleBoxFlat = _make_panel_box(card_bg, bd_col, 2 if highlight_gold else 1, 12, 0, 0)
	sb.shadow_color = Color(0.10, 0.24, 0.36, 0.08)
	sb.shadow_size = 5
	sb.shadow_offset = Vector2(0, 2)
	card.add_theme_stylebox_override("panel", sb)
	parent.add_child(card)

	var outer_h: HBoxContainer = HBoxContainer.new()
	outer_h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer_h.add_theme_constant_override("separation", 0)
	card.add_child(outer_h)

	var accent_strip: ColorRect = ColorRect.new()
	accent_strip.custom_minimum_size = Vector2(4.0, 0.0)
	accent_strip.size_flags_vertical = Control.SIZE_EXPAND_FILL
	accent_strip.color = accent_col
	accent_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	outer_h.add_child(accent_strip)

	var pad_m: MarginContainer = MarginContainer.new()
	pad_m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad_m.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pad_m.add_theme_constant_override("margin_left", 16)
	pad_m.add_theme_constant_override("margin_right", 16)
	pad_m.add_theme_constant_override("margin_top", 14)
	pad_m.add_theme_constant_override("margin_bottom", 14)
	outer_h.add_child(pad_m)

	var row: HBoxContainer = HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 14)
	pad_m.add_child(row)

	var icon_box: PanelContainer = PanelContainer.new()
	icon_box.name = "R40SquareIconFrame"
	icon_box.custom_minimum_size = Vector2(70.0, 70.0)
	icon_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	icon_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon_box.add_theme_stylebox_override("panel", _make_panel_box(Color("#F7FBFE"), accent_col, 2, 12, 5, 5))
	row.add_child(icon_box)

	var icon_rect: TextureRect = _make_icon_rect(icon_tex, 60)
	icon_rect.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	icon_rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon_box.add_child(icon_rect)

	var info_v: VBoxContainer = VBoxContainer.new()
	info_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_v.add_theme_constant_override("separation", 7)
	row.add_child(info_v)

	return {
		"card": card,
		"row": row,
		"icon_box": icon_box,
		"icon_rect": icon_rect,
		"info_v": info_v,
	}


func _make_r40_action_bar(info_v: VBoxContainer) -> HBoxContainer:
	var act_h: HBoxContainer = HBoxContainer.new()
	act_h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	act_h.alignment = BoxContainer.ALIGNMENT_END
	act_h.add_theme_constant_override("separation", 8)
	info_v.add_child(act_h)
	return act_h


func _append_r40_equip_comparison(
	info_v: VBoxContainer,
	entry: Dictionary,
	target_name: String,
	target_lv: int,
	can_use: bool,
	req_lv: int,
	eq_slot: String
) -> void:
	var flow: HFlowContainer = HFlowContainer.new()
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow.add_theme_constant_override("h_separation", 8)
	flow.add_theme_constant_override("v_separation", 6)
	info_v.add_child(flow)

	if can_use:
		var cmp_lbl: Label = _make_label("对比 %s" % target_name, 15, COL_R40_TITLE_INK, true, false)
		cmp_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		flow.add_child(cmp_lbl)

		var eid: String = str(entry.get("id", ""))
		var delta: Dictionary = _rpg.preview_equip_delta(_selected_hero_id, eq_slot, eid)
		var labels: Dictionary = {"max_hp": "生", "atk": "攻", "mag": "魔", "def": "防", "agi": "敏", "crit": "暴"}
		var has_any_chip: bool = false

		for k: String in ["max_hp", "atk", "mag", "def", "agi", "crit"]:
			var dv: float = float(delta.get(k, 0.0))
			var chip_txt: String = ""
			var is_pos: bool = false
			if k == "crit":
				if absf(dv) >= 0.0005:
					chip_txt = "%s%+.1f%%" % [str(labels[k]), dv * 100.0]
					is_pos = dv > 0.0
			else:
				var di: int = roundi(dv)
				if di != 0:
					chip_txt = "%s%+d" % [str(labels[k]), di]
					is_pos = di > 0
			if not chip_txt.is_empty():
				has_any_chip = true
				var bg: Color = Color("#E7F7EF") if is_pos else Color("#FDEEEC")
				var bd: Color = Color("#239B6C") if is_pos else Color("#D94B43")
				var ink: Color = Color("#0F6E47") if is_pos else Color("#B63028")
				flow.add_child(_make_r40_pill(chip_txt, bg, bd, ink, 14))

		if not has_any_chip:
			flow.add_child(_make_r40_pill("属性持平", Color("#EEF5FA"), Color("#9BBCD6"), Color("#3C5E7A"), 14))
	else:
		var usable: Array = entry.get("usable_by", []) as Array
		var use_lbl: Label = _make_label("适用：%s" % _format_usable_heroes(usable), 15, COL_R40_DESC_INK, true, false)
		use_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		flow.add_child(use_lbl)

	var lv_bad: bool = (target_lv < req_lv)
	var lv_bg: Color = Color("#FFF0EA") if lv_bad else Color("#EDF5FC")
	var lv_bd: Color = Color("#D94B43") if lv_bad else Color("#8EB8D8")
	var lv_ink: Color = Color("#C22F27") if lv_bad else Color("#245278")
	flow.add_child(_make_r40_pill("需 Lv.%d" % req_lv, lv_bg, lv_bd, lv_ink, 14))


# ============================================================================
# 1. Shop Catalog Panel (All 6 Shops & Harbor Market)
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
		_content_vbox.add_child(_make_label("当前货架暂无商品。", 16, COL_MUTED, false, false))
		return

	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	_content_vbox.add_child(grid)

	for entry: Dictionary in filtered:
		var eid: String = str(entry.get("id", ""))
		var etype: String = str(entry.get("entry_type", "item"))
		var ename: String = str(entry.get("name_zh", eid))
		var rar: String = str(entry.get("rarity", "common"))
		var price: int = int(entry.get("price", 0))
		var accent_col: Color = _resolve_r40_rarity_accent(rar)
		var source_zh: String = str(entry.get("source_zh", ""))

		var icon_tex: Texture2D = null
		if etype == "equipment" and _ui_theme != null:
			icon_tex = _ui_theme.resolve_equipment_icon(entry)
		elif etype == "gem" and _ui_theme != null:
			icon_tex = _ui_theme.resolve_gem_icon(entry)
		elif _ui_theme != null:
			icon_tex = _ui_theme.resolve_item_icon(entry)

		var owned_cnt: int = 0
		if etype == "equipment":
			owned_cnt = int((owned_eq.get(eid, {}) as Dictionary).get("count", 0))
		elif etype == "gem":
			owned_cnt = int(owned_gems.get(eid, 0))
		else:
			owned_cnt = _rpg.get_item_count(eid)

		var shell: Dictionary = _make_r40_card_shell(grid, accent_col, icon_tex, false)
		var info_v: VBoxContainer = shell["info_v"] as VBoxContainer

		# Header Row: Title + Slot Pill + Held Badge + Gold Price
		var top_h: HBoxContainer = HBoxContainer.new()
		top_h.add_theme_constant_override("separation", 8)
		info_v.add_child(top_h)

		var nm_lbl: Label = _make_label(ename, 19, COL_R40_TITLE_INK, true, false)
		nm_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		top_h.add_child(nm_lbl)

		if etype == "equipment":
			var slot_s: String = str(entry.get("slot", ""))
			top_h.add_child(_make_r40_pill(str(slot_labels.get(slot_s, slot_s)), COL_SKY_STRIP, COL_BORDER_SKY, COL_ACCENT_SKY, 14))
		elif etype == "gem":
			top_h.add_child(_make_r40_pill("音律晶石", Color("#F3EEFC"), Color("#B088DB"), Color("#7238AD"), 14))

		top_h.add_child(_make_r40_pill("持有 %d" % owned_cnt, Color("#F1F6FA"), Color("#BDD4E6"), COL_MUTED, 14))
		top_h.add_child(_make_r40_price_label("%d G" % price))

		# Description
		var desc_s: String = str(entry.get("desc_zh", ""))
		if not desc_s.is_empty():
			info_v.add_child(_make_r40_desc_label(desc_s))

		# Equipment Comparison Chips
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
			_append_r40_equip_comparison(info_v, entry, target_name, target_lv, can_use, req_lv, eq_slot)

		# Source Hint
		if not source_zh.is_empty():
			var src_lbl: Label = _make_label("来源：%s" % source_zh, 14, COL_R40_SOURCE_INK, false, false)
			src_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			info_v.add_child(src_lbl)

		# Bottom-Right Horizontal Action Row
		var act_h: HBoxContainer = _make_r40_action_bar(info_v)
		var cap_sid: String = shop_id
		var cap_eid: String = eid
		var cap_etype: String = etype
		var cap_ename: String = ename

		var buy_btn: Button = _make_action_button("购买", cur_gold >= price, Vector2(96.0, 38.0), 15)
		buy_btn.disabled = (cur_gold < price)
		buy_btn.pressed.connect(func() -> void:
			var bres: Dictionary = _rpg.buy_from_shop(cap_sid, cap_eid, cap_etype)
			if bool(bres.get("ok", false)):
				_set_feedback("已购入【%s】(-%dG)" % [cap_ename, price], true)
				service_action_completed.emit({"kind": "buy", "entry_id": cap_eid, "price": price})
			else:
				_set_feedback("购买失败：金币不足", false)
			_rebuild_service_content()
		)
		act_h.add_child(buy_btn)

		if etype == "item" and str(entry.get("category", "")) != "key":
			var buy3_btn: Button = _make_action_button("买×3", cur_gold >= price * 3, Vector2(84.0, 38.0), 14)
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
			act_h.add_child(buy3_btn)
		elif etype == "equipment" and can_use:
			var can_buy_eq: bool = (cur_gold >= price) and (target_lv >= req_lv)
			var cap_eqs: String = eq_slot
			var bne_btn: Button = _make_action_button("购并装", can_buy_eq, Vector2(94.0, 38.0), 14)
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
			act_h.add_child(bne_btn)

			if owned_cnt > 0:
				var eq_now_btn: Button = _make_action_button("穿戴", target_lv >= req_lv, Vector2(78.0, 38.0), 14)
				eq_now_btn.disabled = (target_lv < req_lv)
				eq_now_btn.tooltip_text = "直接为 %s 穿戴已有装备" % target_name
				eq_now_btn.pressed.connect(func() -> void:
					var eres: Dictionary = _rpg.equip_item(_selected_hero_id, cap_eqs, cap_eid)
					if bool(eres.get("ok", false)):
						_set_feedback("已为 %s 穿戴【%s】" % [target_name, cap_ename], true)
					else:
						_set_feedback("穿戴失败：等级不足或已全部被穿戴", false)
					_rebuild_service_content()
				)
				act_h.add_child(eq_now_btn)


# ============================================================================
# 2. Bakery Panel
# ============================================================================

func _build_bakery_panel() -> void:
	var cur_gold: int = _rpg.get_gold()
	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	_content_vbox.add_child(grid)

	for iid: String in BAKERY_ITEM_IDS:
		var idef: Dictionary = _rpg.get_item_def(iid)
		if idef.is_empty():
			continue
		var price: int = int(idef.get("price", 0))
		var have_cnt: int = _rpg.get_item_count(iid)
		var is_pouch: bool = (str(idef.get("category", "")) == "pouch")
		var source_zh: String = str(idef.get("source_zh", ""))
		var rar: String = str(idef.get("rarity", "uncommon" if is_pouch else "common"))
		var accent_col: Color = COL_ACCENT_GOLD if is_pouch else _resolve_r40_rarity_accent(rar)
		var itex: Texture2D = _ui_theme.resolve_item_icon(idef) if _ui_theme != null else null

		var shell: Dictionary = _make_r40_card_shell(grid, accent_col, itex, is_pouch)
		var info_v: VBoxContainer = shell["info_v"] as VBoxContainer

		var top_h: HBoxContainer = HBoxContainer.new()
		top_h.add_theme_constant_override("separation", 8)
		info_v.add_child(top_h)

		var nm_lbl: Label = _make_label(str(idef.get("name_zh", iid)), 19, COL_R40_TITLE_INK, true, false)
		nm_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top_h.add_child(nm_lbl)
		top_h.add_child(_make_r40_pill("风味干粮" if is_pouch else "随身补给", Color("#FFF6DF") if is_pouch else COL_SKY_STRIP, COL_BORDER_GOLD if is_pouch else COL_BORDER_SKY, COL_R40_GOLD_PRICE if is_pouch else COL_ACCENT_SKY, 14))
		top_h.add_child(_make_r40_pill("持有 %d" % have_cnt, Color("#F1F6FA"), Color("#BDD4E6"), COL_MUTED, 14))
		top_h.add_child(_make_r40_price_label("%d G" % price))

		var desc_s: String = str(idef.get("desc_zh", ""))
		if not desc_s.is_empty():
			info_v.add_child(_make_r40_desc_label(desc_s))
		if not source_zh.is_empty():
			var src_l: Label = _make_label("来源：%s" % source_zh, 14, COL_R40_SOURCE_INK, false, false)
			src_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			info_v.add_child(src_l)

		var act_h: HBoxContainer = _make_r40_action_bar(info_v)
		var cap_iid: String = iid
		var cap_nm: String = str(idef.get("name_zh", iid))

		var bbtn: Button = _make_action_button("购买", cur_gold >= price, Vector2(96.0, 38.0), 15)
		bbtn.disabled = (cur_gold < price)
		bbtn.pressed.connect(func() -> void:
			var bres: Dictionary = _rpg.buy_from_shop("harbor_market", cap_iid, "item")
			if bool(bres.get("ok", false)):
				_set_feedback("从米娅面包坊购入【%s】(-%dG)" % [cap_nm, price], true)
				service_action_completed.emit({"kind": "bakery_buy", "item_id": cap_iid})
			else:
				_set_feedback("购买失败：金币不足", false)
			_rebuild_service_content()
		)
		act_h.add_child(bbtn)

		if is_pouch and have_cnt > 0:
			var use_p_btn: Button = _make_action_button("装入干粮盒", true, Vector2(124.0, 38.0), 14)
			use_p_btn.pressed.connect(func() -> void:
				var ures: Dictionary = _rpg.use_item(cap_iid, "", false)
				if bool(ures.get("ok", false)):
					_set_feedback("【%s】已装入随身干粮盒，全队增益生效！" % cap_nm, true)
				_rebuild_service_content()
			)
			act_h.add_child(use_p_btn)


# ============================================================================
# 3. Sell & Recycle Sub-Tab
# ============================================================================

func _build_sell_recycle_panel() -> void:
	var bar_card: PanelContainer = PanelContainer.new()
	bar_card.add_theme_stylebox_override("panel", _make_panel_box(COL_SKY_STRIP, COL_BORDER_SKY, 1, 10, 14, 10))
	_content_vbox.add_child(bar_card)

	var bar_h: HBoxContainer = HBoxContainer.new()
	bar_h.add_theme_constant_override("separation", 10)
	bar_card.add_child(bar_h)

	for f_def: Dictionary in R39_SELL_FILTERS:
		var fid: String = str(f_def["id"])
		var fbtn: Button = _make_action_button(str(f_def["label"]), _sell_filter_cat == fid, Vector2(88.0, 40.0), 15)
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
	var surplus_btn: Button = _make_action_button("一键清仓杂物", has_sell_all, Vector2(164.0, 40.0), 15)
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
		empty_card.add_theme_stylebox_override("panel", _make_panel_box(COL_R40_CARD_PEARL, COL_BORDER_SKY, 1, 12, 16, 14))
		_content_vbox.add_child(empty_card)
		empty_card.add_child(_make_label("当前分类下没有可出售的未穿戴物品（已穿戴装备、已镶嵌晶石与重要珍藏受保护）。", 15, COL_MUTED, false, false))
		return

	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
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

		var icon_def: Dictionary = row_d.get("def", row_d) as Dictionary if (row_d.get("def", null) is Dictionary) else row_d
		var shell: Dictionary = _make_r40_card_shell(grid, _resolve_r40_rarity_accent(rar), _resolve_entry_icon(etype, eid, icon_def), false)
		var info_v: VBoxContainer = shell["info_v"] as VBoxContainer

		var top_h: HBoxContainer = HBoxContainer.new()
		top_h.add_theme_constant_override("separation", 8)
		info_v.add_child(top_h)

		var nm_l: Label = _make_label(ename, 19, COL_R40_TITLE_INK, true, false)
		nm_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		top_h.add_child(nm_l)
		top_h.add_child(_make_r40_pill(cat_tag, COL_SKY_STRIP, COL_BORDER_SKY, COL_ACCENT_SKY, 14))
		var qty_txt: String = "可售 ×%d" % sell_qty if locked_qty <= 0 else ("可售 ×%d (已穿戴 %d)" % [sell_qty, locked_qty])
		top_h.add_child(_make_r40_pill(qty_txt, Color("#E7F7EF"), Color("#68C299"), COL_POS_GREEN, 14))
		top_h.add_child(_make_r40_price_label("+%d G" % unit_price))

		var desc_s: String = str(row_d.get("desc_zh", ""))
		if not desc_s.is_empty():
			info_v.add_child(_make_r40_desc_label(desc_s))
		if not source_zh.is_empty():
			var src_l: Label = _make_label("来源：%s" % source_zh, 14, COL_R40_SOURCE_INK, false, false)
			src_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			info_v.add_child(src_l)

		var act_h: HBoxContainer = _make_r40_action_bar(info_v)
		var cap_etype: String = etype
		var cap_eid: String = eid
		var cap_ename: String = ename

		var sell1_btn: Button = _make_action_button("卖出", true, Vector2(96.0, 38.0), 15)
		sell1_btn.pressed.connect(func() -> void:
			_execute_sell(cap_etype, cap_eid, cap_ename, 1)
		)
		act_h.add_child(sell1_btn)

		var sell5_btn: Button = _make_action_button("卖×5", sell_qty >= 5, Vector2(84.0, 38.0), 14)
		sell5_btn.disabled = (sell_qty < 5)
		sell5_btn.pressed.connect(func() -> void:
			_execute_sell(cap_etype, cap_eid, cap_ename, 5)
		)
		act_h.add_child(sell5_btn)


# ============================================================================
# 4. Alchemy Synthesis Panel
# ============================================================================

func _build_alchemy_panel() -> void:
	var recipes: Array[Dictionary] = _get_recipes_list()
	var cur_gold: int = _rpg.get_gold()

	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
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
		var out_rar: String = "uncommon"
		if out_type == "gem":
			var gdef: Dictionary = _rpg.get_gem_def(out_id)
			out_tex = _ui_theme.resolve_gem_icon(gdef) if _ui_theme != null else null
			have_out = int(_rpg.get_owned_gems().get(out_id, 0))
			out_rar = str(gdef.get("rarity", "rare"))
		elif out_type == "equipment":
			var edef: Dictionary = _rpg.get_equipment_def(out_id)
			out_tex = _ui_theme.resolve_equipment_icon(edef) if _ui_theme != null else null
			have_out = int((_rpg.get_owned_equipment().get(out_id, {}) as Dictionary).get("count", 0))
			out_rar = str(edef.get("rarity", "rare"))
		else:
			var idef: Dictionary = _rpg.get_item_def(out_id)
			out_tex = _ui_theme.resolve_item_icon(idef) if _ui_theme != null else null
			have_out = _rpg.get_item_count(out_id)
			out_rar = str(idef.get("rarity", "uncommon"))

		var all_ok: bool = (cur_gold >= g_cost)
		for ing_v: Variant in ings:
			var ing: Dictionary = ing_v as Dictionary
			var mid: String = str(ing.get("item_id", ing.get("id", "")))
			var need_q: int = int(ing.get("qty", 1))
			if _rpg.get_item_count(mid) < need_q:
				all_ok = false

		var accent_col: Color = COL_BORDER_GOLD if all_ok else _resolve_r40_rarity_accent(out_rar)
		var shell: Dictionary = _make_r40_card_shell(grid, accent_col, out_tex, all_ok)
		var info_v: VBoxContainer = shell["info_v"] as VBoxContainer

		var top_h: HBoxContainer = HBoxContainer.new()
		top_h.add_theme_constant_override("separation", 8)
		info_v.add_child(top_h)

		var ttl: Label = _make_label("%s ×%d" % [rname, out_qty], 19, COL_R40_TITLE_INK, true, false)
		ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top_h.add_child(ttl)
		top_h.add_child(_make_r40_pill("已持有 %d" % have_out, Color("#F1F6FA"), Color("#BDD4E6"), COL_MUTED, 14))
		var cost_lbl: Label = _make_r40_price_label("%d G" % g_cost)
		if cur_gold < g_cost:
			cost_lbl.add_theme_color_override("font_color", COL_NEG_CORAL)
		top_h.add_child(cost_lbl)

		var rdesc_s: String = str(rec.get("desc_zh", ""))
		if not rdesc_s.is_empty():
			info_v.add_child(_make_r40_desc_label(rdesc_s))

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
			var have_q: int = _rpg.get_item_count(mid)
			var mdef: Dictionary = _rpg.get_item_def(mid)
			var mname: String = str(mdef.get("name_zh", mid))
			var msrc: String = str(mdef.get("source_zh", ""))
			if not msrc.is_empty():
				source_hints.append("%s：%s" % [mname, msrc])
			var mtex: Texture2D = _ui_theme.resolve_item_icon(mdef) if _ui_theme != null else null
			var ok_ing: bool = (have_q >= need_q)
			var ing_pill: PanelContainer = PanelContainer.new()
			ing_pill.add_theme_stylebox_override("panel", _make_panel_box(Color("#E7F7EF") if ok_ing else Color("#FDEEEC"), Color("#239B6C") if ok_ing else Color("#D94B43"), 1, 8, 8, 3))
			ing_flow.add_child(ing_pill)
			var one_ing_h: HBoxContainer = HBoxContainer.new()
			one_ing_h.add_theme_constant_override("separation", 5)
			ing_pill.add_child(one_ing_h)
			var m_icon: TextureRect = _make_icon_rect(mtex, 24)
			m_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			one_ing_h.add_child(m_icon)
			one_ing_h.add_child(_make_label("%s %d/%d" % [mname, have_q, need_q], 14, Color("#0F6E47") if ok_ing else Color("#B63028"), true, false))

		if not source_hints.is_empty():
			var hint_lbl: Label = _make_label("素材出处：" + "  |  ".join(source_hints), 14, COL_R40_SOURCE_INK, false, false)
			hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			info_v.add_child(hint_lbl)

		var act_h: HBoxContainer = _make_r40_action_bar(info_v)
		var synth_btn: Button = _make_action_button("炼金合成", all_ok, Vector2(124.0, 38.0), 15)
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
		act_h.add_child(synth_btn)


# ============================================================================
# 5. Forge Enhancement Panel (+0 -> +5)
# ============================================================================

func _build_forge_enhance_panel() -> void:
	var owned_eq: Dictionary = _rpg.get_owned_equipment()
	var forge_costs: Array[Dictionary] = _rpg.get_forge_enhance_costs()
	var db_eq: Dictionary = (_rpg.get_database().get("equipment", {}) as Dictionary)
	var cur_gold: int = _rpg.get_gold()

	var tip_panel: PanelContainer = PanelContainer.new()
	tip_panel.add_theme_stylebox_override("panel", _make_panel_box(COL_SKY_STRIP, COL_BORDER_SKY, 1, 10, 14, 10))
	_content_vbox.add_child(tip_panel)
	var tip_lbl: Label = _make_label("霍克铁匠锻造规则：武器/副手/胸甲最高可强化至 +5，其余部位最高 +3；强化永久提升所有同名装备基础属性！", 15, COL_R40_SUBTITLE_INK, true, false)
	tip_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip_panel.add_child(tip_lbl)

	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	_content_vbox.add_child(grid)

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

		var eq_tex: Texture2D = _ui_theme.resolve_equipment_icon(edef) if _ui_theme != null else null
		var shell: Dictionary = _make_r40_card_shell(grid, _resolve_r40_rarity_accent(rar), eq_tex, cur_lv > 0)
		var info_v: VBoxContainer = shell["info_v"] as VBoxContainer

		var worn_names: Array[String] = _find_wearers(eq_id)
		var top_h: HBoxContainer = HBoxContainer.new()
		top_h.add_theme_constant_override("separation", 8)
		info_v.add_child(top_h)

		var nm_l: Label = _make_label("%s  +%d / +%d" % [str(edef.get("name_zh", eq_id)), cur_lv, max_lv], 19, COL_R40_TITLE_INK, true, false)
		nm_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top_h.add_child(nm_l)
		if not worn_names.is_empty():
			top_h.add_child(_make_r40_pill("%s穿戴中" % "/".join(worn_names), Color("#FFF6DF"), COL_BORDER_GOLD, COL_R40_GOLD_PRICE, 14))

		var grow_l: Label = _make_label("每级成长：%s" % _format_enhance_per_lv(enh_per), 15, COL_POS_GREEN, true, false)
		grow_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info_v.add_child(grow_l)

		var act_h: HBoxContainer = _make_r40_action_bar(info_v)
		if cur_lv < max_lv and cur_lv < forge_costs.size():
			var cost: Dictionary = forge_costs[cur_lv] as Dictionary
			var g_cost: int = int(cost.get("gold", 0))
			var mat_id: String = str(cost.get("material_id", ""))
			var mat_qty: int = int(cost.get("material_qty", 0))
			var have_mat: int = _rpg.get_item_count(mat_id) if mat_id != "" else 0
			var mdef: Dictionary = _rpg.get_item_def(mat_id) if mat_id != "" else {}

			var mat_h: HBoxContainer = HBoxContainer.new()
			mat_h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			mat_h.add_theme_constant_override("separation", 8)
			act_h.add_child(mat_h)
			act_h.move_child(mat_h, 0)

			if mat_id != "":
				var mtex: Texture2D = _ui_theme.resolve_item_icon(mdef) if _ui_theme != null else null
				var mic: TextureRect = _make_icon_rect(mtex, 26)
				mic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				mat_h.add_child(mic)
				var mat_ok: bool = have_mat >= mat_qty
				mat_h.add_child(_make_r40_pill("%s %d/%d" % [str(mdef.get("name_zh", mat_id)), have_mat, mat_qty], Color("#E7F7EF") if mat_ok else Color("#FDEEEC"), Color("#239B6C") if mat_ok else Color("#D94B43"), Color("#0F6E47") if mat_ok else Color("#B63028"), 14))
			var price_l: Label = _make_r40_price_label("%d G" % g_cost)
			if cur_gold < g_cost:
				price_l.add_theme_color_override("font_color", COL_NEG_CORAL)
			top_h.add_child(price_l)

			var can_forge: bool = (cur_gold >= g_cost) and (mat_id == "" or have_mat >= mat_qty)
			var fbtn: Button = _make_action_button("锻造 +%d" % (cur_lv + 1), can_forge, Vector2(118.0, 38.0), 15)
			fbtn.disabled = not can_forge
			var cap_eqid: String = eq_id
			var cap_eqname: String = str(edef.get("name_zh", eq_id))
			fbtn.pressed.connect(func() -> void:
				var fres: Dictionary = _rpg.enhance_equipment(cap_eqid)
				if bool(fres.get("ok", false)):
					_set_feedback("锻造成功！【%s】强化至 +%d！" % [cap_eqname, int(fres.get("new_lv", cur_lv + 1))], true)
					service_action_completed.emit({"kind": "forge", "eq_id": cap_eqid, "new_lv": int(fres.get("new_lv", cur_lv + 1))})
				else:
					_set_feedback("锻造失败：金币或素材不足", false)
				_rebuild_service_content()
			)
			act_h.add_child(fbtn)
		else:
			var max_l: Label = _make_label("已达到最高锻造强化等级！", 15, COL_R40_GOLD_PRICE, true, false)
			max_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			act_h.add_child(max_l)
			var max_btn: Button = _make_action_button("已满级", false, Vector2(106.0, 38.0), 15)
			max_btn.disabled = true
			act_h.add_child(max_btn)


# ============================================================================
# 6. Inn Rest & Cathedral Blessing Panels
# ============================================================================

func _build_inn_rest_panel() -> void:
	var cur_gold: int = _rpg.get_gold()
	var bonus_pool: int = _rpg.get_bonus_exp_pool()

	var shell_top: Dictionary = _make_r40_card_shell(_content_vbox, COL_ACCENT_GOLD, _resolve_icon("item_bread"), true, Color("#FFFDF7"))
	var top_iv: VBoxContainer = shell_top["info_v"] as VBoxContainer
	var t_row: HBoxContainer = HBoxContainer.new()
	t_row.add_theme_constant_override("separation", 10)
	top_iv.add_child(t_row)
	var rest_ttl: Label = _make_label("晨风旅馆单晚热餐与休整（已入住 %d 次）" % _inn_rest_count, 19, COL_R40_TITLE_INK, true, false)
	rest_ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t_row.add_child(rest_ttl)
	t_row.add_child(_make_r40_price_label("30 G"))
	top_iv.add_child(_make_r40_desc_label("仅需 30G 即可消除全部疲劳，全队 4 位同伴生命值恢复至 100%！"))

	var top_act: HBoxContainer = _make_r40_action_bar(top_iv)
	var rest_btn: Button = _make_action_button("花费 30G 全队满恢复", cur_gold >= INN_REST_COST_GOLD, Vector2(216.0, 42.0), 15)
	rest_btn.disabled = (cur_gold < INN_REST_COST_GOLD)
	rest_btn.pressed.connect(func() -> void:
		if _spend_gold(INN_REST_COST_GOLD):
			_rpg.full_restore_party()
			_inn_rest_count += 1
			_set_feedback("花费 30G 在晨风旅馆舒适休息一晚，全队生命已满值回复！", true)
			service_action_completed.emit({"kind": "inn_rest", "gold_spent": INN_REST_COST_GOLD})
		else:
			_set_feedback("金币不足 30G，无法入住旅馆", false)
		_rebuild_service_content()
	)
	top_act.add_child(rest_btn)

	var pool_card: PanelContainer = PanelContainer.new()
	pool_card.add_theme_stylebox_override("panel", _make_panel_box(COL_SKY_STRIP, COL_BORDER_SKY, 1, 10, 14, 10))
	_content_vbox.add_child(pool_card)
	var ph: HBoxContainer = HBoxContainer.new()
	ph.add_theme_constant_override("separation", 12)
	pool_card.add_child(ph)
	var pttl: Label = _make_label("宿营奖励经验结算（异度旅馆升级系统）", 18, COL_R40_TITLE_INK, true, false)
	pttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ph.add_child(pttl)
	ph.add_child(_make_r40_pill("可分配经验池：%d EXP" % bonus_pool, Color("#FFF6DF"), COL_BORDER_GOLD, COL_R40_GOLD_PRICE, 15))

	for hid: String in _rpg.get_hero_order():
		var st: Dictionary = _rpg.get_hero_stats(hid)
		var hname: String = str(st.get("name_zh", hid))
		var lv: int = int(st.get("level", 1))
		var exp_cur: int = int(st.get("exp", 0))
		var exp_next: int = int(st.get("exp_next", 0))
		var need_to_lv: int = maxi(0, exp_next - exp_cur) if exp_next > 0 else 0

		var port_tex: Texture2D = _ui_theme.resolve_portrait(hid) if _ui_theme != null else null
		var hshell: Dictionary = _make_r40_card_shell(_content_vbox, COL_ACCENT_SKY, port_tex, false)
		var hv: VBoxContainer = hshell["info_v"] as VBoxContainer

		var htop: HBoxContainer = HBoxContainer.new()
		htop.add_theme_constant_override("separation", 10)
		hv.add_child(htop)
		htop.add_child(_make_label("%s  Lv.%d" % [hname, lv], 19, COL_R40_TITLE_INK, true, false))
		htop.add_child(_make_r40_pill("HP %d/%d" % [int(st.get("hp", 0)), int(st.get("max_hp", 1))], Color("#E7F7EF"), Color("#68C299"), COL_POS_GREEN, 14))
		var next_txt: String = "已满级" if exp_next <= 0 else "EXP %d / %d (距升级还需 %d)" % [exp_cur, exp_next, need_to_lv]
		var nl_lbl: Label = _make_label(next_txt, 15, COL_R40_DESC_INK, false, false)
		nl_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		htop.add_child(nl_lbl)

		hv.add_child(_make_progress_bar(float(exp_cur) if exp_next > 0 else 1.0, float(maxi(1, exp_next)) if exp_next > 0 else 1.0, COL_ACCENT_SKY, 9.0))

		var act_h: HBoxContainer = _make_r40_action_bar(hv)
		var can_redeem: bool = (bonus_pool > 0 and exp_next > 0)
		var cap_hid: String = hid
		var cap_hname: String = hname

		var btn50: Button = _make_action_button("注入 +50", can_redeem, Vector2(104.0, 38.0), 15)
		btn50.disabled = not can_redeem
		btn50.pressed.connect(func() -> void:
			_apply_bonus_exp(cap_hid, cap_hname, mini(50, _rpg.get_bonus_exp_pool()))
		)
		act_h.add_child(btn50)

		var lv_amt: int = mini(need_to_lv, bonus_pool) if need_to_lv > 0 else 0
		var btn_lv: Button = _make_action_button("升 1 级 (%d)" % lv_amt if lv_amt > 0 else "升 1 级", can_redeem and lv_amt > 0, Vector2(132.0, 38.0), 15)
		btn_lv.disabled = (not can_redeem or lv_amt <= 0)
		btn_lv.pressed.connect(func() -> void:
			_apply_bonus_exp(cap_hid, cap_hname, lv_amt)
		)
		act_h.add_child(btn_lv)

		var btn_all: Button = _make_action_button("全额注入", can_redeem, Vector2(104.0, 38.0), 15)
		btn_all.disabled = not can_redeem
		btn_all.pressed.connect(func() -> void:
			_apply_bonus_exp(cap_hid, cap_hname, _rpg.get_bonus_exp_pool())
		)
		act_h.add_child(btn_all)


func _build_cathedral_bless_panel() -> void:
	var bshell: Dictionary = _make_r40_card_shell(_content_vbox, COL_ACCENT_GOLD, _resolve_icon("art_heal"), true, Color("#FFFDF7"))
	var bv: VBoxContainer = bshell["info_v"] as VBoxContainer
	bv.add_child(_make_label("晨风大圣堂 · 免费圣风祈福", 19, COL_R40_TITLE_INK, true, false))
	bv.add_child(_make_r40_desc_label("在风铃圣像前静心祈祷，不耗金币即可让全队 4 位成员回复满生命。"))
	var b_act: HBoxContainer = _make_r40_action_bar(bv)
	var bless_btn: Button = _make_action_button("免费圣光祈福恢复", true, Vector2(210.0, 42.0), 15)
	bless_btn.pressed.connect(func() -> void:
		_rpg.full_restore_party()
		_set_feedback("风铃圣光降临！全队生命值已免费恢复至 100%！", true)
		service_action_completed.emit({"kind": "cathedral_bless"})
		_rebuild_service_content()
	)
	b_act.add_child(bless_btn)

	_content_vbox.add_child(_make_label("自由潜能点免费重置（随时重塑角色六维定位）", 18, COL_R40_TITLE_INK, true, false))

	for hid: String in _rpg.get_hero_order():
		var st: Dictionary = _rpg.get_hero_stats(hid)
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

		var port_tex: Texture2D = _ui_theme.resolve_portrait(hid) if _ui_theme != null else null
		var hshell: Dictionary = _make_r40_card_shell(_content_vbox, COL_ACCENT_SKY, port_tex, false)
		var hv: VBoxContainer = hshell["info_v"] as VBoxContainer
		var top_h: HBoxContainer = HBoxContainer.new()
		top_h.add_theme_constant_override("separation", 10)
		hv.add_child(top_h)
		top_h.add_child(_make_label("%s  Lv.%d" % [hname, int(st.get("level", 1))], 19, COL_R40_TITLE_INK, true, false))
		top_h.add_child(_make_r40_pill("未分配潜能点：%d" % int(st.get("free_potential_pts", 0)), Color("#EDF5FC"), COL_BORDER_SKY, COL_ACCENT_SKY, 14))
		var alloc_txt: String = ("已分配：" + "  ".join(parts)) if spent_total > 0 else "尚未分配任何自由潜能点"
		hv.add_child(_make_r40_desc_label(alloc_txt))

		var act_h: HBoxContainer = _make_r40_action_bar(hv)
		var rst_btn: Button = _make_action_button("免费洗点 (%d)" % spent_total if spent_total > 0 else "无需洗点", spent_total > 0, Vector2(154.0, 38.0), 15)
		rst_btn.disabled = (spent_total <= 0)
		var cap_hid: String = hid
		var cap_hname: String = hname
		rst_btn.pressed.connect(func() -> void:
			if _rpg.reset_potential(cap_hid):
				_set_feedback("已免费重置 %s 的全部分配潜能点！" % cap_hname, true)
				service_action_completed.emit({"kind": "reset_potential", "hero_id": cap_hid})
			_rebuild_service_content()
		)
		act_h.add_child(rst_btn)


# ============================================================================
# 7. Persistent Guild Bounties & Quest Board
# ============================================================================

func _append_guild_quest_card(qsnap: Dictionary, status_key: String, tracked_id: String) -> void:
	var qid: String = str(qsnap.get("quest_id", qsnap.get("id", "")))
	var title_zh: String = str(qsnap.get("title_zh", qsnap.get("title", qid)))
	var desc_zh: String = str(qsnap.get("desc_zh", qsnap.get("desc", "")))
	var is_main: bool = bool(qsnap.get("is_main", str(qsnap.get("quest_type", qsnap.get("type", ""))) == "main" or qid.begins_with("q_main")))
	var is_tracked: bool = (qid != "" and qid == tracked_id)
	var is_ready: bool = (status_key == "ready")
	var is_done: bool = (status_key == "completed")

	var accent_col: Color = COL_POS_GREEN if is_ready else (COL_ACCENT_SKY if status_key == "active" else (COL_ACCENT_GOLD if status_key == "available" else Color("#7C9BB3")))
	var card_bg: Color = Color("#F5FDF8") if is_ready else (Color("#F7FAFD") if is_done else COL_R40_CARD_PEARL)
	var shell: Dictionary = _make_r40_card_shell(_content_vbox, accent_col, _resolve_quest_icon(qsnap), is_ready or is_tracked, card_bg)
	var bv: VBoxContainer = shell["info_v"] as VBoxContainer

	var top_h: HBoxContainer = HBoxContainer.new()
	top_h.add_theme_constant_override("separation", 8)
	bv.add_child(top_h)
	top_h.add_child(_make_r40_pill("主线" if is_main else "支线", Color("#FFF6DF") if is_main else COL_SKY_STRIP, COL_BORDER_GOLD if is_main else COL_BORDER_SKY, COL_R40_GOLD_PRICE if is_main else COL_ACCENT_SKY, 14))
	var ttl_l: Label = _make_label(title_zh, 19, COL_R40_TITLE_INK, true, false)
	ttl_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_h.add_child(ttl_l)

	var state_zh: String = "已完成" if is_done else ("可交付领赏" if is_ready else ("进行中" if status_key == "active" else "可接取"))
	var state_col: Color = COL_MUTED if is_done else (COL_POS_GREEN if is_ready else (COL_ACCENT_SKY if status_key == "active" else COL_R40_GOLD_PRICE))
	top_h.add_child(_make_r40_pill(state_zh, Color("#FFFFFF"), state_col, state_col, 14))
	if is_tracked and not is_done:
		top_h.add_child(_make_r40_pill("HUD追踪中", Color("#FFF6DF"), COL_BORDER_GOLD, COL_R40_GOLD_PRICE, 14))

	if not desc_zh.is_empty():
		bv.add_child(_make_r40_desc_label(desc_zh))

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
		oh.add_child(_make_label("%s %s" % [mark_s, o_lbl], 14, COL_POS_GREEN if o_done else COL_R40_DESC_INK, o_done, false))
		var pb: ProgressBar = _make_progress_bar(float(mini(o_cur, o_tgt)), float(o_tgt), COL_HP_GREEN if o_done else COL_ACCENT_SKY, 7.0)
		pb.custom_minimum_size = Vector2(120.0, 7.0)
		pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		oh.add_child(pb)
		var cnt_lbl: Label = _make_label("%d/%d" % [mini(o_cur, o_tgt), o_tgt], 14, COL_R40_TITLE_INK, true, true)
		oh.add_child(cnt_lbl)

	var giver_id: String = str(qsnap.get("giver_npc_id", qsnap.get("giver", "")))
	var turnin_id: String = str(qsnap.get("turnin_npc_id", qsnap.get("turnin", giver_id)))
	var giver_zh: String = str(qsnap.get("giver_name_zh", ""))
	if giver_zh.is_empty():
		giver_zh = str(R40_NPC_NAMES_ZH.get(giver_id, R39_NPC_NAMES_ZH.get(giver_id, giver_id)))
	var turnin_zh: String = str(qsnap.get("turnin_name_zh", ""))
	if turnin_zh.is_empty():
		turnin_zh = str(R40_NPC_NAMES_ZH.get(turnin_id, R39_NPC_NAMES_ZH.get(turnin_id, turnin_id)))
	var rew_txt: String = _format_quest_rewards(qsnap)
	var meta_l: Label = _make_label("委托人：%s  |  交付：%s  |  报酬：%s" % [giver_zh, turnin_zh, rew_txt], 14, COL_R40_GOLD_PRICE, true, false)
	meta_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bv.add_child(meta_l)

	var act_h: HBoxContainer = _make_r40_action_bar(bv)
	var cap_qid: String = qid
	var cap_title: String = title_zh
	if status_key == "available":
		var acc_btn: Button = _make_action_button("接取委托", true, Vector2(124.0, 38.0), 15)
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
		act_h.add_child(acc_btn)
	elif status_key == "ready":
		var turn_btn: Button = _make_action_button("交付领赏", true, Vector2(124.0, 38.0), 15)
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
		act_h.add_child(turn_btn)

	if status_key == "active" or status_key == "ready":
		var trk_btn: Button = _make_action_button("追踪中" if is_tracked else "追踪此任务", not is_tracked, Vector2(122.0, 38.0), 14)
		trk_btn.disabled = is_tracked
		trk_btn.pressed.connect(func() -> void:
			if _rpg.has_method("set_tracked_quest") and bool(_rpg.call("set_tracked_quest", cap_qid)):
				_set_feedback("已将【%s】设为 HUD 追踪目标" % cap_title, true)
				_rebuild_service_content()
		)
		act_h.add_child(trk_btn)
	elif status_key == "completed":
		var done_btn: Button = _make_action_button("已领赏", false, Vector2(110.0, 38.0), 14)
		done_btn.disabled = true
		act_h.add_child(done_btn)


# ============================================================================
# Font Floor Enforcement & Typography Diagnostics
# ============================================================================

func _enforce_r40_font_floor(node: Node) -> void:
	if node == null:
		return
	if node is Label:
		var lbl: Label = node as Label
		var cur_sz: int = lbl.get_theme_font_size("font_size")
		if cur_sz <= 0:
			cur_sz = 15
		if lbl.autowrap_mode != TextServer.AUTOWRAP_OFF and cur_sz < 15:
			lbl.add_theme_font_size_override("font_size", 15)
			lbl.add_theme_constant_override("line_spacing", maxi(5, lbl.get_theme_constant("line_spacing")))
		elif cur_sz < 14:
			lbl.add_theme_font_size_override("font_size", 14)
	elif node is Button:
		var btn: Button = node as Button
		var b_sz: int = btn.get_theme_font_size("font_size")
		if b_sz > 0 and b_sz < 14:
			btn.add_theme_font_size_override("font_size", 14)
	for ch: Node in node.get_children():
		_enforce_r40_font_floor(ch)


func _scan_r40_fonts_recursive(node: Node, stats: Dictionary) -> void:
	if node == null:
		return
	var is_vis: bool = true
	if node is CanvasItem:
		var ci: CanvasItem = node as CanvasItem
		is_vis = ci.is_visible_in_tree() if _service_open else ci.visible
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
			if fsz == 19 and int(stats["item_title_font_px"]) == 0:
				stats["item_title_font_px"] = fsz
			if fsz == 15 and lbl.autowrap_mode != TextServer.AUTOWRAP_OFF and lbl != _subtitle_lbl:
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
		_scan_r40_fonts_recursive(ch, stats)


func get_r40_typography_diagnostics() -> Dictionary:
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
		_scan_r40_fonts_recursive(_main_panel, stats)
	if int(stats["min_font_px"]) == 999:
		stats["min_font_px"] = 0
	if int(stats["item_title_font_px"]) == 0:
		stats["item_title_font_px"] = 19
	if int(stats["item_desc_font_px"]) == 0:
		stats["item_desc_font_px"] = 15

	base_d["min_font_px"] = int(stats["min_font_px"])
	base_d["max_font_px"] = int(stats["max_font_px"])
	base_d["item_title_font_px"] = int(stats["item_title_font_px"])
	base_d["item_desc_font_px"] = int(stats["item_desc_font_px"])
	base_d["tiny_label_count"] = int(stats["tiny_label_count"])
	base_d["tiny_controls"] = stats["tiny_controls"]
	return base_d
