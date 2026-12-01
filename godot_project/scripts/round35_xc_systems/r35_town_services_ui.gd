extends CanvasLayer
class_name R35TownServicesUI

## Round 35 Bright Sunlit B+ ("晴空海风琉璃 · 明亮版") Unified Town Services UI.
##
## Connects all Morningwind Town & Harbor services to R35RPGState:
##   - weapon_shop     : 霍克锻造工坊 (购买装备与晶石 + 锻造强化 +0->+5)
##   - item_shop       : 星露道具与炼金馆 (补给商店 + 8配方炼金合成)
##   - alchemy         : 星露炼金合成工坊 (直达 8配方炼金合成页签)
##   - bakery          : 米娅面包坊 (风味干粮盒点心购买与快速装载)
##   - harbor_market   : 海港拱廊大市集 (商旅装备、晶石、点心与海雾战备弹药)
##   - inn_rest        : 晨风旅馆 (30G 全队满恢复 + 宿营奖励经验结算 redeem_bonus_exp)
##   - cathedral_bless : 晨风大圣堂 (免费圣光祈福 + 免费潜能点洗点 reset_potential)
##   - guild_bounties  : 冒险者总行会 (接取/交还赏金委托，赢取金币、宿营经验与珍稀装备)

signal service_closed
signal service_action_completed(action_info: Dictionary)

const FONT_REG_PATH: String = "res://assets/fonts/round5_ui/LXGWWenKaiGB-Regular.ttf"
const FONT_MED_PATH: String = "res://assets/fonts/round5_ui/LXGWWenKaiGB-Medium.ttf"
const FONT_NUM_PATH: String = "res://assets/fonts/round5_ui/Bitter-Bold.ttf"

const SERVICE_META: Dictionary = {
	"weapon_shop": {
		"title": "霍克锻造工坊",
		"subtitle": "选购晨风守望与古碑重装，使用精铁矿与风鸣原石锻造强化 (+0 → +5)",
		"icon": "hammer_windbell",
	},
	"item_shop": {
		"title": "星露道具与炼金馆",
		"subtitle": "购置草药与战备炼金弹药，或调和星露药剂与高阶音律晶石",
		"icon": "item_hipotion",
	},
	"alchemy": {
		"title": "星露炼金合成台",
		"subtitle": "消耗野外采集的魔物素材与晨风草药，调和 8 种实用补给、美食与晶石",
		"icon": "item_elixir",
	},
	"bakery": {
		"title": "米娅海风面包坊",
		"subtitle": "新鲜出炉的肉桂蜂蜜卷与番红花面包，放入干粮盒可持续强化全队战力",
		"icon": "item_bread",
	},
	"harbor_market": {
		"title": "海港拱廊大市集",
		"subtitle": "汇聚商旅轻甲、游侠弓匕、晶石与港湾美食的 0m 阳光商廊",
		"icon": "acc_compass",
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
		"title": "冒险者总行会 · 委托公告板",
		"subtitle": "承接北郊魔物讨伐与主城寻宝委托，领取丰厚金币、宿营经验与稀有装备",
		"icon": "ui_shield_role",
	},
}

const BAKERY_ITEM_IDS: Array[String] = [
	"item_honey_bread",
	"item_sea_breeze_tea",
	"item_pouch_cinnamon_roll",
	"item_pouch_saffron_bun",
	"item_pouch_herb_cheese",
	"item_pouch_roasted_chestnut",
	"item_mat_sun_wheat",
]

const R35_BOUNTIES: Array[Dictionary] = [
	{
		"id": "bounty_r35_slime_gel",
		"title": "北郊初探 · 翠芽凝胶征集",
		"desc": "前往北郊草原收集或行囊保有至少 3 份【翠芽凝胶】以供炼金工坊研究。",
		"track_kind": "item_count",
		"track_key": "item_mat_slime_gel",
		"target": 3,
		"reward_gold": 120,
		"reward_bonus_exp": 140,
		"reward_items": [{"item_id": "item_hi_potion", "qty": 2}],
		"reward_equips": [],
	},
	{
		"id": "bounty_r35_chests",
		"title": "四层主城与海港寻宝",
		"desc": "探索晨风镇四层平台、海港市集或北郊，累计开启 2 只秘藏宝箱。",
		"track_kind": "opened_chests",
		"track_key": "opened_chests",
		"target": 2,
		"reward_gold": 180,
		"reward_bonus_exp": 180,
		"reward_items": [{"item_id": "item_pouch_starlight_tart", "qty": 1}],
		"reward_equips": [],
	},
	{
		"id": "bounty_r35_alchemy",
		"title": "星露工坊调和委托",
		"desc": "在星露炼金馆完成至少 1 次炼金配方合成。",
		"track_kind": "event_count",
		"track_key": "alchemy_synth",
		"target": 1,
		"reward_gold": 140,
		"reward_bonus_exp": 160,
		"reward_items": [{"item_id": "item_gale_bomb", "qty": 2}],
		"reward_equips": [],
	},
	{
		"id": "bounty_r35_wolves",
		"title": "护商剿狼 · 灰鬃利齿",
		"desc": "清理北郊翠溪林地巡猎野狼，收集 2 份【灰鬃利齿】交予商队。",
		"track_kind": "item_count",
		"track_key": "item_mat_wolf_fang",
		"target": 2,
		"reward_gold": 220,
		"reward_bonus_exp": 240,
		"reward_items": [],
		"reward_equips": ["eq_hand_linen_wraps"],
	},
	{
		"id": "bounty_r35_ruin_knight",
		"title": "【冠名精英讨伐】古碑疾风骑士 · 阿尔瓦",
		"desc": "前往北郊古代遗迹石环挑战 Lv.9 精英阿尔瓦，取得【疾风石碑核心】凯旋报捷。",
		"track_kind": "item_or_event",
		"track_key": "item_mat_ruin_core",
		"event_key": "ruin_knight_defeated",
		"target": 1,
		"reward_gold": 500,
		"reward_bonus_exp": 480,
		"reward_items": [{"item_id": "item_pouch_captain_feast", "qty": 1}],
		"reward_equips": ["eq_acc_sentinel_seal"],
	},
]

const INN_REST_COST_GOLD: int = 30

# Bright Sunlit B+ Palette
const COL_BACKDROP: Color = Color(0.06, 0.16, 0.27, 0.42)
const COL_PANEL_BG: Color = Color(0.945, 0.969, 0.988, 0.96)
const COL_CARD_BG: Color = Color(1.0, 1.0, 1.0, 0.97)
const COL_SUBCARD_BG: Color = Color(0.894, 0.941, 0.973, 0.96)
const COL_SKY_STRIP: Color = Color(0.847, 0.918, 0.965, 0.96)
const COL_BORDER_SKY: Color = Color(0.541, 0.714, 0.839, 0.92)
const COL_BORDER_GOLD: Color = Color(0.875, 0.639, 0.227, 0.95)
const COL_INK: Color = Color(0.078, 0.180, 0.275, 1.0)
const COL_INK_SEC: Color = Color(0.173, 0.306, 0.427, 1.0)
const COL_MUTED: Color = Color(0.286, 0.416, 0.522, 1.0)
const COL_ACCENT_SKY: Color = Color(0.153, 0.522, 0.741, 1.0)
const COL_ACCENT_GOLD: Color = Color(0.847, 0.600, 0.180, 1.0)
const COL_GOLD_TEXT: Color = Color(0.686, 0.439, 0.075, 1.0)
const COL_HP_GREEN: Color = Color(0.145, 0.659, 0.455, 1.0)
const COL_POS_GREEN: Color = Color(0.098, 0.529, 0.345, 1.0)
const COL_NEG_CORAL: Color = Color(0.769, 0.235, 0.180, 1.0)
const COL_TEAL: Color = Color(0.122, 0.651, 0.788, 1.0)
const COL_TRACK_BG: Color = Color(0.820, 0.890, 0.941, 1.0)

var _rpg: R35RPGState = null
var _ui_theme: R35UITheme = null

var _font_reg: Font = null
var _font_med: Font = null
var _font_num: Font = null

var _root: Control = null
var _backdrop: ColorRect = null
var _main_panel: PanelContainer = null
var _header_icon: TextureRect = null
var _title_lbl: Label = null
var _subtitle_lbl: Label = null
var _gold_lbl: Label = null
var _bonus_lbl: Label = null
var _subtab_bar: HBoxContainer = null
var _hero_bar: HBoxContainer = null
var _content_scroll: ScrollContainer = null
var _content_vbox: VBoxContainer = null
var _feedback_lbl: Label = null

var _service_open: bool = false
var _active_service: String = ""
var _custom_title_zh: String = ""
var _subtab_id: String = "buy"
var _selected_hero_id: String = "aren"
var _last_feedback: String = "点击右侧按钮即可购买、锻造、合成或结算宿营奖励经验"
var _last_feedback_ok: bool = true
var _rebuilding: bool = false

# Guild Bounties session state
var _accepted_bounties: Array[String] = []
var _completed_bounties: Array[String] = []
var _bounty_events: Dictionary = {}
var _inn_rest_count: int = 0


func _init() -> void:
	layer = 31
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false


func _ready() -> void:
	_load_fonts()
	_build_shell()
	if get_viewport() != null and not get_viewport().size_changed.is_connected(_apply_responsive_layout):
		get_viewport().size_changed.connect(_apply_responsive_layout)
	_apply_responsive_layout()


func setup(rpg_state: R35RPGState, ui_theme: R35UITheme) -> void:
	if _rpg != null and is_instance_valid(_rpg) and _rpg.is_connected("state_changed", Callable(self, "_on_rpg_state_changed")):
		_rpg.disconnect("state_changed", Callable(self, "_on_rpg_state_changed"))
	_rpg = rpg_state
	_ui_theme = ui_theme
	_load_fonts()
	if _root != null and _ui_theme != null:
		_ui_theme.apply_global_theme(_root)
	if _rpg != null:
		if not _rpg.is_connected("state_changed", Callable(self, "_on_rpg_state_changed")):
			_rpg.connect("state_changed", Callable(self, "_on_rpg_state_changed"))
		var order: Array[String] = _rpg.get_hero_order()
		if not order.is_empty() and not order.has(_selected_hero_id):
			_selected_hero_id = order[0]
	if _service_open:
		_rebuild_service_content()


func open_service(service_id: String, title_zh: String = "") -> void:
	var norm: String = _normalize_service_id(service_id)
	_active_service = norm
	_custom_title_zh = title_zh.strip_edges()
	_service_open = true
	visible = true
	if _root != null:
		_root.visible = true

	match norm:
		"weapon_shop":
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


func close_service() -> void:
	if not _service_open and not visible:
		return
	_service_open = false
	visible = false
	if _root != null:
		_root.visible = false
	service_closed.emit()


func is_service_open() -> bool:
	return _service_open


func get_active_service() -> String:
	return _active_service


func get_active_subtab() -> String:
	return _subtab_id


func set_subtab(subtab_id: String) -> void:
	_subtab_id = subtab_id
	if _service_open:
		_rebuild_service_content()


func record_bounty_progress(event_key: String, amount: int = 1) -> void:
	var k: String = event_key.strip_edges()
	if k.is_empty() or amount <= 0:
		return
	_bounty_events[k] = int(_bounty_events.get(k, 0)) + amount
	if _service_open and _active_service == "guild_bounties":
		_rebuild_service_content()


func get_bounties_state() -> Dictionary:
	return {
		"accepted": _accepted_bounties.duplicate(),
		"completed": _completed_bounties.duplicate(),
		"events": _bounty_events.duplicate(true),
		"inn_rest_count": _inn_rest_count,
	}


func apply_bounties_state(data: Dictionary) -> void:
	_accepted_bounties.clear()
	for a_v: Variant in (data.get("accepted", []) as Array):
		_accepted_bounties.append(str(a_v))
	_completed_bounties.clear()
	for c_v: Variant in (data.get("completed", []) as Array):
		_completed_bounties.append(str(c_v))
	_bounty_events = (data.get("events", {}) as Dictionary).duplicate(true)
	_inn_rest_count = int(data.get("inn_rest_count", 0))


func get_ui_diagnostics() -> Dictionary:
	var vp_rect: Rect2 = get_viewport().get_visible_rect() if get_viewport() != null else Rect2(0.0, 0.0, 1920.0, 1080.0)
	if vp_rect.size.x <= 1.0 or vp_rect.size.y <= 1.0:
		vp_rect = Rect2(0.0, 0.0, 1920.0, 1080.0)
	var vis_icons: int = _count_visible_icons(_main_panel) if (_main_panel != null and is_instance_valid(_main_panel)) else 0
	var offscreen: Array[String] = []
	if _service_open and _main_panel != null and is_instance_valid(_main_panel):
		_collect_offscreen_controls(_main_panel, vp_rect, offscreen, false)
	return {
		"is_open": _service_open,
		"active_service": _active_service,
		"subtab_id": _subtab_id,
		"visible_icon_count": vis_icons,
		"offscreen_controls": offscreen,
		"offscreen_count": offscreen.size(),
	}


func _input(event: InputEvent) -> void:
	if not _service_open:
		return
	if not (event is InputEventKey):
		return
	var kev: InputEventKey = event as InputEventKey
	if not kev.pressed or kev.echo:
		return
	if kev.keycode == KEY_ESCAPE:
		close_service()
		get_viewport().set_input_as_handled()


func _normalize_service_id(raw: String) -> String:
	var s: String = raw.strip_edges().to_lower()
	match s:
		"weapon_shop", "hawk_smithy", "hawk_forge", "smithy":
			return "weapon_shop"
		"item_shop", "alchemy_atelier":
			return "item_shop"
		"alchemy", "alchemy_synth":
			return "alchemy"
		"bakery", "mia_bakery":
			return "bakery"
		"harbor_market", "harbor":
			return "harbor_market"
		"inn_rest", "inn_service", "inn", "tavern_inn_rest":
			return "inn_rest"
		"cathedral_bless", "cathedral_blessing", "chapel_blessing":
			return "cathedral_bless"
		"guild_bounties", "bounty":
			return "guild_bounties"
		_:
			return "item_shop"


func _on_rpg_state_changed(_section: String) -> void:
	if _service_open and not _rebuilding:
		call_deferred("_deferred_refresh")


func _deferred_refresh() -> void:
	if _service_open and not _rebuilding:
		_rebuild_service_content()


func _load_fonts() -> void:
	if _font_reg == null and ResourceLoader.exists(FONT_REG_PATH):
		_font_reg = ResourceLoader.load(FONT_REG_PATH) as Font
	if _font_med == null and ResourceLoader.exists(FONT_MED_PATH):
		_font_med = ResourceLoader.load(FONT_MED_PATH) as Font
	if _font_num == null and ResourceLoader.exists(FONT_NUM_PATH):
		_font_num = ResourceLoader.load(FONT_NUM_PATH) as Font
	if _font_med == null:
		_font_med = _font_reg
	if _font_reg == null:
		_font_reg = _font_med


func _build_shell() -> void:
	_root = Control.new()
	_root.name = "R35TownServicesRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.visible = false
	add_child(_root)

	if _ui_theme != null:
		_ui_theme.apply_global_theme(_root)

	_backdrop = ColorRect.new()
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.color = COL_BACKDROP
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_backdrop)

	_main_panel = PanelContainer.new()
	_main_panel.name = "TownServiceMainPanel"
	_main_panel.add_theme_stylebox_override("panel", _make_panel_box(COL_PANEL_BG, COL_BORDER_SKY, 2, 16, 18, 14))
	_root.add_child(_main_panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 10)
	_main_panel.add_child(vbox)

	# Header Card
	var head_panel: PanelContainer = PanelContainer.new()
	head_panel.add_theme_stylebox_override("panel", _make_panel_box(COL_SKY_STRIP, COL_BORDER_SKY, 1, 12, 14, 10))
	vbox.add_child(head_panel)

	var head_h: HBoxContainer = HBoxContainer.new()
	head_h.add_theme_constant_override("separation", 12)
	head_panel.add_child(head_h)

	_header_icon = _make_icon_rect(_resolve_icon("ui_windbell"), 46)
	head_h.add_child(_header_icon)

	var title_v: VBoxContainer = VBoxContainer.new()
	title_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_v.add_theme_constant_override("separation", 2)
	head_h.add_child(title_v)

	_title_lbl = _make_label("晨风镇服务", 23, COL_INK, true, false)
	title_v.add_child(_title_lbl)
	_subtitle_lbl = _make_label("", 13, COL_INK_SEC, false, false)
	title_v.add_child(_subtitle_lbl)

	var econ_v: VBoxContainer = VBoxContainer.new()
	econ_v.add_theme_constant_override("separation", 2)
	econ_v.alignment = BoxContainer.ALIGNMENT_CENTER
	head_h.add_child(econ_v)

	_gold_lbl = _make_label("金币 680 G", 17, COL_GOLD_TEXT, true, false)
	_gold_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	econ_v.add_child(_gold_lbl)

	_bonus_lbl = _make_label("宿营经验池 160 EXP", 12, COL_ACCENT_SKY, true, false)
	_bonus_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	econ_v.add_child(_bonus_lbl)

	var close_btn: Button = _make_action_button("离开 [Esc]", false, Vector2(116.0, 42.0), 14)
	close_btn.pressed.connect(close_service)
	head_h.add_child(close_btn)

	# Sub-tab Bar
	_subtab_bar = HBoxContainer.new()
	_subtab_bar.add_theme_constant_override("separation", 10)
	_subtab_bar.visible = false
	vbox.add_child(_subtab_bar)

	# Hero Preview Selector Bar
	_hero_bar = HBoxContainer.new()
	_hero_bar.add_theme_constant_override("separation", 8)
	_hero_bar.visible = false
	vbox.add_child(_hero_bar)

	# Main Scroll Content
	var body_panel: PanelContainer = PanelContainer.new()
	body_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_panel.add_theme_stylebox_override("panel", _make_panel_box(COL_CARD_BG, COL_BORDER_SKY, 1, 12, 12, 12))
	vbox.add_child(body_panel)

	_content_scroll = _make_scroll_container()
	_content_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_panel.add_child(_content_scroll)

	_content_vbox = VBoxContainer.new()
	_content_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_vbox.add_theme_constant_override("separation", 10)
	_content_scroll.add_child(_content_vbox)

	# Bottom Feedback Bar
	var foot_panel: PanelContainer = PanelContainer.new()
	foot_panel.add_theme_stylebox_override("panel", _make_panel_box(COL_SUBCARD_BG, COL_BORDER_SKY, 1, 8, 12, 6))
	vbox.add_child(foot_panel)

	var foot_h: HBoxContainer = HBoxContainer.new()
	foot_h.add_theme_constant_override("separation", 12)
	foot_panel.add_child(foot_h)

	_feedback_lbl = _make_label(_last_feedback, 14, COL_INK_SEC, true, false)
	_feedback_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot_h.add_child(_feedback_lbl)
	foot_h.add_child(_make_label("按 [Esc] 退出当前设施", 13, COL_MUTED, false, false))


func _apply_responsive_layout() -> void:
	if _main_panel == null or not is_instance_valid(_main_panel):
		return
	var vp_sz: Vector2 = get_viewport().get_visible_rect().size if get_viewport() != null else Vector2(1920.0, 1080.0)
	if vp_sz.x <= 1.0 or vp_sz.y <= 1.0:
		vp_sz = Vector2(1920.0, 1080.0)
	var target_w: float = clampf(vp_sz.x - 160.0, minf(1120.0, vp_sz.x - 24.0), 1980.0)
	var target_h: float = clampf(vp_sz.y - 96.0, minf(700.0, vp_sz.y - 24.0), 1200.0)
	_main_panel.position = Vector2(roundf((vp_sz.x - target_w) * 0.5), roundf((vp_sz.y - target_h) * 0.5))
	_main_panel.size = Vector2(target_w, target_h)


func _set_feedback(msg: String, ok: bool = true) -> void:
	_last_feedback = msg
	_last_feedback_ok = ok
	if _feedback_lbl != null and is_instance_valid(_feedback_lbl):
		_feedback_lbl.text = msg
		_feedback_lbl.add_theme_color_override("font_color", COL_POS_GREEN if ok else COL_NEG_CORAL)


func _rebuild_service_content() -> void:
	if _content_vbox == null or not is_instance_valid(_content_vbox):
		return
	_rebuilding = true

	var meta: Dictionary = SERVICE_META.get(_active_service, SERVICE_META["item_shop"]) as Dictionary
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
			else:
				_build_shop_catalog_panel("hawk_smithy", true)
		"item_shop", "alchemy":
			if _subtab_id == "alchemy":
				_build_alchemy_panel()
			else:
				_build_shop_catalog_panel("alchemy_atelier", false)
		"bakery":
			_build_bakery_panel()
		"harbor_market":
			_build_harbor_market_panel()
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
	if _active_service == "weapon_shop":
		tabs = [
			{"id": "buy", "label": "购买装备与晶石"},
			{"id": "forge", "label": "锻造强化 (+0 → +5)"},
		]
	elif _active_service == "item_shop" or _active_service == "alchemy":
		tabs = [
			{"id": "shop", "label": "星露补给与法袍商店"},
			{"id": "alchemy", "label": "炼金合成 (8 配方)"},
		]
	elif _active_service == "harbor_market":
		tabs = [
			{"id": "gear", "label": "海港装备与晶石"},
			{"id": "goods", "label": "风味干粮与航海战备"},
		]

	_subtab_bar.visible = not tabs.is_empty()
	for t: Dictionary in tabs:
		var tid: String = str(t["id"])
		var btn: Button = _make_action_button(str(t["label"]), _subtab_id == tid, Vector2(220.0, 38.0), 14)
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
		or (_active_service == "item_shop" and _subtab_id == "shop")
	)
	_hero_bar.visible = need_hero_bar
	if not need_hero_bar:
		return

	var lbl: Label = _make_label("属性对比目标：", 14, COL_INK_SEC, true, false)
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
# 1. Generic & Gear Shop Catalog Panel (Hawk Smithy / Alchemy / Harbor)
# ============================================================================

func _build_shop_catalog_panel(shop_id: String, equip_first: bool, filter_mode: String = "all") -> void:
	var catalog: Array[Dictionary] = _rpg.get_shop_catalog(shop_id)
	var cur_gold: int = _rpg.get_gold()
	var owned_eq: Dictionary = _rpg.get_owned_equipment()
	var owned_gems: Dictionary = _rpg.get_owned_gems()
	var slot_labels: Dictionary = _rpg.get_equip_slot_labels()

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

		# Live Stat Delta Comparison if Equipment
		if etype == "equipment":
			var usable: Array = entry.get("usable_by", []) as Array
			var can_use: bool = usable.is_empty() or usable.has(_selected_hero_id)
			var req_lv: int = int(entry.get("level_req", 1))
			var target_name: String = str(_rpg.get_hero_stats(_selected_hero_id).get("name_zh", _selected_hero_id))
			if can_use:
				var d_slot: String = str(entry.get("slot", "weapon"))
				if d_slot == "acc":
					d_slot = "acc1"
				var delta: Dictionary = _rpg.preview_equip_delta(_selected_hero_id, d_slot, eid)
				var delta_txt: String = _format_delta_inline(delta)
				var delta_col: Color = COL_POS_GREEN if _is_delta_positive(delta) else (COL_NEG_CORAL if _is_delta_negative(delta) else COL_MUTED)
				info_v.add_child(_make_label("对比 %s (需Lv.%d): %s" % [target_name, req_lv, delta_txt], 12, delta_col, true, false))
			else:
				info_v.add_child(_make_label("适用: %s (需Lv.%d)" % [_format_usable_heroes(usable), req_lv], 12, COL_MUTED, false, false))

		var act_v: VBoxContainer = VBoxContainer.new()
		act_v.add_theme_constant_override("separation", 5)
		act_v.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_child(act_v)

		var price_lbl: Label = _make_label("%d G" % price, 16, COL_GOLD_TEXT, true, true)
		price_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		act_v.add_child(price_lbl)

		var buy_btn: Button = _make_action_button("购买", cur_gold >= price, Vector2(96.0, 34.0), 13)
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
			var buy3_btn: Button = _make_action_button("购买 ×3", cur_gold >= price * 3, Vector2(96.0, 30.0), 12)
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
		elif etype == "equipment" and owned_cnt > 0:
			var usable2: Array = entry.get("usable_by", []) as Array
			var can_eq: bool = usable2.is_empty() or usable2.has(_selected_hero_id)
			if can_eq:
				var eq_slot: String = str(entry.get("slot", "weapon"))
				if eq_slot == "acc":
					eq_slot = "acc1"
				var eq_now_btn: Button = _make_action_button("给%s穿戴" % str(_rpg.get_hero_stats(_selected_hero_id).get("name_zh", "")), true, Vector2(96.0, 30.0), 11)
				var cap_eqs: String = eq_slot
				eq_now_btn.pressed.connect(func() -> void:
					var eres: Dictionary = _rpg.equip_item(_selected_hero_id, cap_eqs, cap_eid)
					if bool(eres.get("ok", false)):
						_set_feedback("已为 %s 穿戴【%s】" % [str(_rpg.get_hero_stats(_selected_hero_id).get("name_zh", "")), cap_ename], true)
					else:
						_set_feedback("穿戴失败：等级不足或已全部被穿戴", false)
					_rebuild_service_content()
				)
				act_v.add_child(eq_now_btn)


# ============================================================================
# 2. Hawk Smithy Forge Enhancement (+0 -> +5)
# ============================================================================

func _build_forge_enhance_panel() -> void:
	var owned_eq: Dictionary = _rpg.get_owned_equipment()
	var forge_costs: Array[Dictionary] = _rpg.get_forge_enhance_costs()
	var db_eq: Dictionary = (_rpg.get_database().get("equipment", {}) as Dictionary)
	var cur_gold: int = _rpg.get_gold()

	var tip_panel: PanelContainer = PanelContainer.new()
	tip_panel.add_theme_stylebox_override("panel", _make_panel_box(COL_SKY_STRIP, COL_BORDER_SKY, 1, 10, 12, 8))
	_content_vbox.add_child(tip_panel)
	tip_panel.add_child(_make_label("霍克铁匠锻造规则：武器/副手/胸甲最高可强化至 +5，其余部位最高 +3；强化永久提升所有同名装备基础属性！", 14, COL_INK_SEC, true, false))

	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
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

		var card: PanelContainer = PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", _make_panel_box(COL_SUBCARD_BG, COL_BORDER_GOLD if cur_lv > 0 else COL_BORDER_SKY, 1, 10, 12, 10))
		grid.add_child(card)

		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		card.add_child(row)

		var icon_frame: PanelContainer = PanelContainer.new()
		icon_frame.add_theme_stylebox_override("panel", _make_panel_box(COL_CARD_BG, _resolve_rarity_color(rar), 2, 10, 4, 4))
		row.add_child(icon_frame)
		var eq_tex: Texture2D = _ui_theme.resolve_equipment_icon(edef) if _ui_theme != null else null
		icon_frame.add_child(_make_icon_rect(eq_tex, 50))

		var info_v: VBoxContainer = VBoxContainer.new()
		info_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_v.add_theme_constant_override("separation", 3)
		row.add_child(info_v)

		var worn_names: Array[String] = _find_wearers(eq_id)
		var worn_tag: String = (" [%s穿戴中]" % "/".join(worn_names)) if not worn_names.is_empty() else ""
		info_v.add_child(_make_label("%s  +%d / +%d%s" % [str(edef.get("name_zh", eq_id)), cur_lv, max_lv, worn_tag], 15, COL_INK, true, false))
		info_v.add_child(_make_label("每级成长：%s" % _format_enhance_per_lv(enh_per), 12, COL_POS_GREEN, true, false))

		if cur_lv < max_lv and cur_lv < forge_costs.size():
			var cost: Dictionary = forge_costs[cur_lv] as Dictionary
			var g_cost: int = int(cost.get("gold", 0))
			var mat_id: String = str(cost.get("material_id", ""))
			var mat_qty: int = int(cost.get("material_qty", 0))
			var have_mat: int = _rpg.get_item_count(mat_id) if mat_id != "" else 0
			var mdef: Dictionary = _rpg.get_item_def(mat_id) if mat_id != "" else {}

			var mat_row: HBoxContainer = HBoxContainer.new()
			mat_row.add_theme_constant_override("separation", 6)
			info_v.add_child(mat_row)
			if mat_id != "":
				var mtex: Texture2D = _ui_theme.resolve_item_icon(mdef) if _ui_theme != null else null
				mat_row.add_child(_make_icon_rect(mtex, 24))
				var mat_ok: bool = have_mat >= mat_qty
				mat_row.add_child(_make_label("%s %d/%d  |  %dG" % [str(mdef.get("name_zh", mat_id)), have_mat, mat_qty, g_cost], 12, COL_INK_SEC if (mat_ok and cur_gold >= g_cost) else COL_NEG_CORAL, true, false))
			else:
				mat_row.add_child(_make_label("锻造费 %dG" % g_cost, 12, COL_GOLD_TEXT, true, false))

			var can_forge: bool = (cur_gold >= g_cost) and (mat_id == "" or have_mat >= mat_qty)
			var fbtn: Button = _make_action_button("锻造 +%d" % (cur_lv + 1), can_forge, Vector2(106.0, 42.0), 13)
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
			row.add_child(fbtn)
		else:
			info_v.add_child(_make_label("已达到最高锻造强化等级！", 12, COL_GOLD_TEXT, true, false))
			var max_btn: Button = _make_action_button("已满级", false, Vector2(106.0, 38.0), 13)
			max_btn.disabled = true
			row.add_child(max_btn)


# ============================================================================
# 3. Alchemy 8-Recipe Synthesis Panel
# ============================================================================

func _build_alchemy_panel() -> void:
	var recipes: Array[Dictionary] = _rpg.get_alchemy_recipes()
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

		for ing_v: Variant in ings:
			var ing: Dictionary = ing_v as Dictionary
			var mid: String = str(ing.get("item_id", ing.get("id", "")))
			var need_q: int = int(ing.get("qty", 1))
			var have_q: int = _rpg.get_item_count(mid)
			var mdef: Dictionary = _rpg.get_item_def(mid)
			var mtex: Texture2D = _ui_theme.resolve_item_icon(mdef) if _ui_theme != null else null
			var one_ing_h: HBoxContainer = HBoxContainer.new()
			one_ing_h.add_theme_constant_override("separation", 4)
			ing_h.add_child(one_ing_h)
			one_ing_h.add_child(_make_icon_rect(mtex, 26))
			one_ing_h.add_child(_make_label("%s %d/%d" % [str(mdef.get("name_zh", mid)), have_q, need_q], 12, COL_POS_GREEN if have_q >= need_q else COL_NEG_CORAL, true, false))

		ing_h.add_child(_make_label("费用 %dG" % g_cost, 12, COL_GOLD_TEXT if cur_gold >= g_cost else COL_NEG_CORAL, true, false))

		var synth_btn: Button = _make_action_button("炼金合成", all_ok, Vector2(106.0, 42.0), 13)
		synth_btn.disabled = not all_ok
		var cap_rid: String = rid
		var cap_rname: String = rname
		synth_btn.pressed.connect(func() -> void:
			var sres: Dictionary = _rpg.synthesize_recipe(cap_rid)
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
# 4. Mia Bakery & Harbor Market
# ============================================================================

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

		var av: VBoxContainer = VBoxContainer.new()
		av.add_theme_constant_override("separation", 5)
		row.add_child(av)
		av.add_child(_make_label("%d G" % price, 15, COL_GOLD_TEXT, true, true))

		var bbtn: Button = _make_action_button("购买", cur_gold >= price, Vector2(106.0, 32.0), 13)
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
			var use_p_btn: Button = _make_action_button("装入干粮盒", true, Vector2(106.0, 30.0), 12)
			use_p_btn.pressed.connect(func() -> void:
				var ures: Dictionary = _rpg.use_item(cap_iid, "", false)
				if bool(ures.get("ok", false)):
					_set_feedback("【%s】已装入随身干粮盒，全队增益生效！" % cap_nm, true)
				_rebuild_service_content()
			)
			av.add_child(use_p_btn)


func _build_harbor_market_panel() -> void:
	if _subtab_id == "goods":
		_build_shop_catalog_panel("harbor_market", false, "items_only")
	else:
		_build_shop_catalog_panel("harbor_market", true, "gear_only")


# ============================================================================
# 5. Inn Rest (30G) & Bonus EXP Redemption (`redeem_bonus_exp`)
# ============================================================================

func _build_inn_rest_panel() -> void:
	var cur_gold: int = _rpg.get_gold()
	var bonus_pool: int = _rpg.get_bonus_exp_pool()

	# Top Card: 30G Full Party Restore
	var rest_card: PanelContainer = PanelContainer.new()
	rest_card.add_theme_stylebox_override("panel", _make_panel_box(Color(1.0, 0.985, 0.935, 0.98), COL_BORDER_GOLD, 2, 12, 14, 12))
	_content_vbox.add_child(rest_card)

	var rh: HBoxContainer = HBoxContainer.new()
	rh.add_theme_constant_override("separation", 14)
	rest_card.add_child(rh)

	rh.add_child(_make_icon_rect(_resolve_icon("item_bread"), 52))
	var rv: VBoxContainer = VBoxContainer.new()
	rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rv.add_theme_constant_override("separation", 3)
	rh.add_child(rv)
	rv.add_child(_make_label("晨风旅馆单晚热餐与休整（已入住 %d 次）" % _inn_rest_count, 17, COL_INK, true, false))
	rv.add_child(_make_label("仅需 30G 即可消除全部疲劳，全队 4 位同伴生命值恢复至 100%！", 13, COL_INK_SEC, false, false))

	var rest_btn: Button = _make_action_button("花费 30G 全队满恢复", cur_gold >= INN_REST_COST_GOLD, Vector2(210.0, 46.0), 15)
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
	rh.add_child(rest_btn)

	# Bonus EXP Redemption Header
	var pool_card: PanelContainer = PanelContainer.new()
	pool_card.add_theme_stylebox_override("panel", _make_panel_box(COL_SKY_STRIP, COL_BORDER_SKY, 1, 10, 14, 10))
	_content_vbox.add_child(pool_card)

	var ph: HBoxContainer = HBoxContainer.new()
	ph.add_theme_constant_override("separation", 12)
	pool_card.add_child(ph)
	var pttl: Label = _make_label("宿营奖励经验结算（异度旅馆升级系统）", 17, COL_INK, true, false)
	pttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ph.add_child(pttl)
	ph.add_child(_make_pill_badge("当前可分配经验池: %d EXP" % bonus_pool, Color(0.99, 0.94, 0.80, 1.0), COL_GOLD_TEXT))

	# 4-Hero Bonus EXP Rows
	for hid: String in _rpg.get_hero_order():
		var st: Dictionary = _rpg.get_hero_stats(hid)
		var hname: String = str(st.get("name_zh", hid))
		var lv: int = int(st.get("level", 1))
		var exp_cur: int = int(st.get("exp", 0))
		var exp_next: int = int(st.get("exp_next", 0))
		var need_to_lv: int = maxi(0, exp_next - exp_cur) if exp_next > 0 else 0

		var hcard: PanelContainer = PanelContainer.new()
		hcard.add_theme_stylebox_override("panel", _make_panel_box(COL_SUBCARD_BG, COL_BORDER_SKY, 1, 10, 12, 10))
		_content_vbox.add_child(hcard)

		var hh: HBoxContainer = HBoxContainer.new()
		hh.add_theme_constant_override("separation", 12)
		hcard.add_child(hh)

		var port_tex: Texture2D = _ui_theme.resolve_portrait(hid) if _ui_theme != null else null
		hh.add_child(_make_icon_rect(port_tex, 54))

		var hv: VBoxContainer = VBoxContainer.new()
		hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hv.add_theme_constant_override("separation", 4)
		hh.add_child(hv)

		var htop: HBoxContainer = HBoxContainer.new()
		htop.add_theme_constant_override("separation", 10)
		hv.add_child(htop)
		htop.add_child(_make_label("%s  Lv.%d" % [hname, lv], 16, COL_INK, true, false))
		htop.add_child(_make_label("HP %d/%d" % [int(st.get("hp", 0)), int(st.get("max_hp", 1))], 13, COL_POS_GREEN, true, false))
		var next_txt: String = "已满级" if exp_next <= 0 else "EXP %d / %d (距升级还需 %d)" % [exp_cur, exp_next, need_to_lv]
		htop.add_child(_make_label(next_txt, 13, COL_INK_SEC, false, false))

		hv.add_child(_make_progress_bar(float(exp_cur) if exp_next > 0 else 1.0, float(maxi(1, exp_next)) if exp_next > 0 else 1.0, COL_ACCENT_SKY, 8.0))

		var btn_h: HBoxContainer = HBoxContainer.new()
		btn_h.add_theme_constant_override("separation", 8)
		hh.add_child(btn_h)

		var can_redeem: bool = (bonus_pool > 0 and exp_next > 0)
		var cap_hid: String = hid
		var cap_hname: String = hname

		var btn50: Button = _make_action_button("注入 +50", can_redeem, Vector2(96.0, 38.0), 13)
		btn50.disabled = not can_redeem
		btn50.pressed.connect(func() -> void:
			_apply_bonus_exp(cap_hid, cap_hname, mini(50, _rpg.get_bonus_exp_pool()))
		)
		btn_h.add_child(btn50)

		var lv_amt: int = mini(need_to_lv, bonus_pool) if need_to_lv > 0 else 0
		var btn_lv: Button = _make_action_button("升 1 级 (%d)" % lv_amt if lv_amt > 0 else "升 1 级", can_redeem and lv_amt > 0, Vector2(124.0, 38.0), 13)
		btn_lv.disabled = (not can_redeem or lv_amt <= 0)
		btn_lv.pressed.connect(func() -> void:
			_apply_bonus_exp(cap_hid, cap_hname, lv_amt)
		)
		btn_h.add_child(btn_lv)

		var btn_all: Button = _make_action_button("全额注入", can_redeem, Vector2(96.0, 38.0), 13)
		btn_all.disabled = not can_redeem
		btn_all.pressed.connect(func() -> void:
			_apply_bonus_exp(cap_hid, cap_hname, _rpg.get_bonus_exp_pool())
		)
		btn_h.add_child(btn_all)


func _apply_bonus_exp(hid: String, hname: String, amount: int) -> void:
	if amount <= 0:
		return
	var rres: Dictionary = _rpg.redeem_bonus_exp(hid, amount)
	if bool(rres.get("ok", false)):
		var old_lv: int = int(rres.get("old_level", 1))
		var new_lv: int = int(rres.get("new_level", old_lv))
		if new_lv > old_lv:
			_set_feedback("%s 结算 %d 奖励经验，升至 Lv.%d！(获得 2 点潜能点)" % [hname, int(rres.get("used_exp", amount)), new_lv], true)
		else:
			_set_feedback("%s 获得了 %d 宿营奖励经验！" % [hname, int(rres.get("used_exp", amount))], true)
		service_action_completed.emit({"kind": "redeem_bonus_exp", "hero_id": hid, "used_exp": int(rres.get("used_exp", amount)), "new_level": new_lv})
	else:
		_set_feedback("无法结算奖励经验", false)
	_rebuild_service_content()


# ============================================================================
# 6. Cathedral Blessing & Free SP Reset
# ============================================================================

func _build_cathedral_bless_panel() -> void:
	var bless_card: PanelContainer = PanelContainer.new()
	bless_card.add_theme_stylebox_override("panel", _make_panel_box(Color(1.0, 0.99, 0.94, 0.98), COL_BORDER_GOLD, 2, 12, 14, 12))
	_content_vbox.add_child(bless_card)

	var bh: HBoxContainer = HBoxContainer.new()
	bh.add_theme_constant_override("separation", 14)
	bless_card.add_child(bh)

	bh.add_child(_make_icon_rect(_resolve_icon("art_heal"), 52))
	var bv: VBoxContainer = VBoxContainer.new()
	bv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bv.add_theme_constant_override("separation", 3)
	bh.add_child(bv)
	bv.add_child(_make_label("晨风大圣堂 · 免费圣风祈福", 17, COL_INK, true, false))
	bv.add_child(_make_label("在风铃圣像前静心祈祷，不耗金币即可让全队 4 位成员回复满生命。", 13, COL_INK_SEC, false, false))

	var bless_btn: Button = _make_action_button("免费圣光祈福恢复", true, Vector2(200.0, 44.0), 15)
	bless_btn.pressed.connect(func() -> void:
		_rpg.full_restore_party()
		_set_feedback("风铃圣光降临！全队生命值已免费恢复至 100%！", true)
		service_action_completed.emit({"kind": "cathedral_bless"})
		_rebuild_service_content()
	)
	bh.add_child(bless_btn)

	_content_vbox.add_child(_make_label("自由潜能点免费重置（随时重塑角色六维定位）", 16, COL_INK, true, false))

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

		var hcard: PanelContainer = PanelContainer.new()
		hcard.add_theme_stylebox_override("panel", _make_panel_box(COL_SUBCARD_BG, COL_BORDER_SKY, 1, 10, 12, 10))
		_content_vbox.add_child(hcard)

		var hh: HBoxContainer = HBoxContainer.new()
		hh.add_theme_constant_override("separation", 12)
		hcard.add_child(hh)
		hh.add_child(_make_icon_rect(_ui_theme.resolve_portrait(hid) if _ui_theme != null else null, 50))

		var hv: VBoxContainer = VBoxContainer.new()
		hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hv.add_theme_constant_override("separation", 3)
		hh.add_child(hv)
		hv.add_child(_make_label("%s  Lv.%d  |  未分配潜能点: %d" % [hname, int(st.get("level", 1)), int(st.get("free_potential_pts", 0))], 15, COL_INK, true, false))
		var alloc_txt: String = ("已分配：" + "  ".join(parts)) if spent_total > 0 else "尚未分配任何自由潜能点"
		hv.add_child(_make_label(alloc_txt, 13, COL_INK_SEC if spent_total > 0 else COL_MUTED, false, false))

		var rst_btn: Button = _make_action_button("免费洗点 (%d)" % spent_total if spent_total > 0 else "无需洗点", spent_total > 0, Vector2(148.0, 38.0), 13)
		rst_btn.disabled = (spent_total <= 0)
		var cap_hid: String = hid
		var cap_hname: String = hname
		rst_btn.pressed.connect(func() -> void:
			if _rpg.reset_potential(cap_hid):
				_set_feedback("已免费重置 %s 的全部分配潜能点！" % cap_hname, true)
				service_action_completed.emit({"kind": "reset_potential", "hero_id": cap_hid})
			_rebuild_service_content()
		)
		hh.add_child(rst_btn)


# ============================================================================
# 7. Adventurer Guild Bounties
# ============================================================================

func _build_guild_bounties_panel() -> void:
	for bdef: Dictionary in R35_BOUNTIES:
		var bid: String = str(bdef["id"])
		var target: int = maxi(1, int(bdef.get("target", 1)))
		var prog: int = _compute_bounty_progress(bdef)
		var is_done: bool = _completed_bounties.has(bid)
		var is_acc: bool = _accepted_bounties.has(bid)
		var is_ready: bool = (not is_done) and is_acc and (prog >= target)

		var state_zh: String = "已完成" if is_done else ("已达标 · 可领赏" if is_ready else ("进行中" if is_acc else "可接取"))
		var state_col: Color = COL_MUTED if is_done else (COL_POS_GREEN if is_ready else (COL_GOLD_TEXT if is_acc else COL_ACCENT_SKY))

		var card: PanelContainer = PanelContainer.new()
		card.add_theme_stylebox_override("panel", _make_panel_box(Color(0.92, 0.99, 0.94, 0.98) if is_ready else COL_SUBCARD_BG, COL_BORDER_GOLD if is_ready else COL_BORDER_SKY, 2 if is_ready else 1, 10, 12, 10))
		_content_vbox.add_child(card)

		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		card.add_child(row)

		var badge_icon: Texture2D = _resolve_bounty_icon(bdef)
		row.add_child(_make_icon_rect(badge_icon, 50))

		var bv: VBoxContainer = VBoxContainer.new()
		bv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bv.add_theme_constant_override("separation", 3)
		row.add_child(bv)

		var top_h: HBoxContainer = HBoxContainer.new()
		top_h.add_theme_constant_override("separation", 8)
		bv.add_child(top_h)
		top_h.add_child(_make_label(str(bdef.get("title", bid)), 16, COL_INK, true, false))
		top_h.add_child(_make_pill_badge(state_zh, COL_CARD_BG, state_col))

		bv.add_child(_make_label(str(bdef.get("desc", "")), 13, COL_INK_SEC, false, false))

		var rew_parts: Array[String] = [
			"%dG" % int(bdef.get("reward_gold", 0)),
			"%d 宿营经验" % int(bdef.get("reward_bonus_exp", 0)),
		]
		for ri_v: Variant in (bdef.get("reward_items", []) as Array):
			var ri: Dictionary = ri_v as Dictionary
			var idef: Dictionary = _rpg.get_item_def(str(ri.get("item_id", "")))
			rew_parts.append("%s ×%d" % [str(idef.get("name_zh", ri.get("item_id", ""))), int(ri.get("qty", 1))])
		for re_v: Variant in (bdef.get("reward_equips", []) as Array):
			var edef: Dictionary = _rpg.get_equipment_def(str(re_v))
			rew_parts.append("【%s】" % str(edef.get("name_zh", str(re_v))))

		bv.add_child(_make_label("进度：%d / %d   |   赏金：%s" % [mini(prog, target), target, " + ".join(rew_parts)], 13, COL_GOLD_TEXT, true, false))

		var btn_txt: String = "已领赏" if is_done else ("领取赏金" if is_ready else ("进行中" if is_acc else "接取委托"))
		var can_act: bool = (not is_done) and (not is_acc or is_ready)
		var btn: Button = _make_action_button(btn_txt, is_ready or not is_acc, Vector2(126.0, 42.0), 14)
		btn.disabled = not can_act
		var cap_bdef: Dictionary = bdef
		btn.pressed.connect(func() -> void:
			_handle_bounty_click(cap_bdef)
		)
		row.add_child(btn)


func _compute_bounty_progress(bdef: Dictionary) -> int:
	var kind: String = str(bdef.get("track_kind", "item_count"))
	var key: String = str(bdef.get("track_key", ""))
	match kind:
		"item_count":
			return _rpg.get_item_count(key)
		"opened_chests":
			return _rpg.get_opened_chests().size()
		"event_count":
			return int(_bounty_events.get(key, 0))
		"item_or_event":
			var ev_key: String = str(bdef.get("event_key", ""))
			return maxi(_rpg.get_item_count(key), int(_bounty_events.get(ev_key, 0)))
		_:
			return 0


func _handle_bounty_click(bdef: Dictionary) -> void:
	var bid: String = str(bdef["id"])
	if _completed_bounties.has(bid):
		return
	if not _accepted_bounties.has(bid):
		_accepted_bounties.append(bid)
		_set_feedback("已接取行会委托【%s】！" % str(bdef.get("title", bid)), true)
		service_action_completed.emit({"kind": "bounty_accept", "bounty_id": bid})
		_rebuild_service_content()
		return

	var target: int = maxi(1, int(bdef.get("target", 1)))
	if _compute_bounty_progress(bdef) < target:
		_set_feedback("委托条件尚未达成", false)
		return

	var r_gold: int = int(bdef.get("reward_gold", 0))
	var r_bexp: int = int(bdef.get("reward_bonus_exp", 0))
	var loot: Array[Dictionary] = []
	for ri_v: Variant in (bdef.get("reward_items", []) as Array):
		loot.append(ri_v as Dictionary)
	var eqs: Array[String] = []
	for re_v: Variant in (bdef.get("reward_equips", []) as Array):
		eqs.append(str(re_v))

	_rpg.add_battle_rewards(0, r_bexp, 0, 0, r_gold, loot, eqs)
	_accepted_bounties.erase(bid)
	_completed_bounties.append(bid)
	_set_feedback("委托【%s】完成！获得 %dG 与 %d 宿营奖励经验！" % [str(bdef.get("title", bid)), r_gold, r_bexp], true)
	service_action_completed.emit({"kind": "bounty_complete", "bounty_id": bid, "gold": r_gold, "bonus_exp": r_bexp})
	_rebuild_service_content()


func _resolve_bounty_icon(bdef: Dictionary) -> Texture2D:
	if _ui_theme == null:
		return null
	var eqs: Array = bdef.get("reward_equips", []) as Array
	if not eqs.is_empty():
		return _ui_theme.resolve_equipment_icon(_rpg.get_equipment_def(str(eqs[0])))
	var items: Array = bdef.get("reward_items", []) as Array
	if not items.is_empty():
		var iid: String = str((items[0] as Dictionary).get("item_id", ""))
		return _ui_theme.resolve_item_icon(_rpg.get_item_def(iid))
	return _ui_theme.get_icon("ui_shield_role")


# ============================================================================
# Helpers
# ============================================================================

func _spend_gold(amount: int) -> bool:
	if _rpg == null or amount <= 0:
		return false
	var cur: int = _rpg.get_gold()
	if cur < amount:
		return false
	_rpg.set("_gold", cur - amount)
	_rpg.state_changed.emit("economy")
	return true


func _resolve_icon(icon_key: String) -> Texture2D:
	if _ui_theme != null:
		return _ui_theme.get_icon(icon_key)
	return null


func _resolve_rarity_color(rarity: String) -> Color:
	if _ui_theme != null:
		return _ui_theme.get_rarity_color(rarity)
	match rarity:
		"uncommon":
			return Color(0.18, 0.68, 0.48, 1.0)
		"rare":
			return COL_ACCENT_SKY
		"epic":
			return COL_ACCENT_GOLD
		_:
			return COL_BORDER_SKY


func _find_wearers(eq_id: String) -> Array[String]:
	var out: Array[String] = []
	for hid: String in _rpg.get_hero_order():
		var eq_map: Dictionary = _rpg.get_equipped_map(hid)
		for s_v: Variant in eq_map.keys():
			if str(eq_map[s_v]) == eq_id:
				out.append(str(_rpg.get_hero_stats(hid).get("name_zh", hid)))
				break
	return out


func _format_usable_heroes(usable: Array) -> String:
	if usable.is_empty():
		return "全员通用"
	var names: Array[String] = []
	for u_v: Variant in usable:
		names.append(str(_rpg.get_hero_stats(str(u_v)).get("name_zh", str(u_v))))
	return "/".join(names)


func _format_enhance_per_lv(enh_per: Dictionary) -> String:
	var labels: Dictionary = {"max_hp": "生命", "atk": "攻击", "mag": "以太", "def": "防御", "agi": "敏捷", "crit": "暴击"}
	var parts: Array[String] = []
	for k_v: Variant in enh_per.keys():
		var k: String = str(k_v)
		parts.append("%s +%s" % [str(labels.get(k, k)), str(roundi(float(enh_per[k_v])))])
	return "  ".join(parts)


func _format_delta_inline(delta: Dictionary) -> String:
	var labels: Dictionary = {"max_hp": "生", "atk": "攻", "mag": "魔", "def": "防", "agi": "敏", "crit": "暴"}
	var parts: Array[String] = []
	for k: String in ["max_hp", "atk", "mag", "def", "agi", "crit"]:
		var dv: float = float(delta.get(k, 0.0))
		if k == "crit":
			if absf(dv) >= 0.0005:
				parts.append("%s%+.1f%%" % [str(labels[k]), dv * 100.0])
		else:
			var di: int = roundi(dv)
			if di != 0:
				parts.append("%s%+d" % [str(labels[k]), di])
	return " ".join(parts) if not parts.is_empty() else "属性无变化"


func _is_delta_positive(delta: Dictionary) -> bool:
	var score: float = float(delta.get("atk", 0.0)) + float(delta.get("mag", 0.0)) + float(delta.get("def", 0.0)) + float(delta.get("agi", 0.0)) + float(delta.get("max_hp", 0.0)) * 0.1 + float(delta.get("crit", 0.0)) * 100.0
	return score > 0.05


func _is_delta_negative(delta: Dictionary) -> bool:
	var score: float = float(delta.get("atk", 0.0)) + float(delta.get("mag", 0.0)) + float(delta.get("def", 0.0)) + float(delta.get("agi", 0.0)) + float(delta.get("max_hp", 0.0)) * 0.1 + float(delta.get("crit", 0.0)) * 100.0
	return score < -0.05


func _make_panel_box(bg: Color, border: Color, bw: int, radius: int, pad_x: int, pad_y: int) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = float(pad_x)
	sb.content_margin_right = float(pad_x)
	sb.content_margin_top = float(pad_y)
	sb.content_margin_bottom = float(pad_y)
	return sb


func _make_label(txt: String, fsize: int, col: Color, medium: bool = false, numeric_only: bool = false) -> Label:
	var lbl: Label = Label.new()
	lbl.text = txt
	lbl.add_theme_font_size_override("font_size", fsize)
	lbl.add_theme_color_override("font_color", col)
	if numeric_only and _font_num != null:
		lbl.add_theme_font_override("font", _font_num)
	elif medium and _font_med != null:
		lbl.add_theme_font_override("font", _font_med)
	elif _font_reg != null:
		lbl.add_theme_font_override("font", _font_reg)
	return lbl


func _make_pill_badge(txt: String, bg: Color, text_col: Color) -> PanelContainer:
	var pill: PanelContainer = PanelContainer.new()
	pill.add_theme_stylebox_override("panel", _make_panel_box(bg, text_col.lerp(COL_BORDER_SKY, 0.4), 1, 9, 8, 2))
	pill.add_child(_make_label(txt, 11, text_col, true, false))
	return pill


func _make_icon_rect(tex: Texture2D, sz: int) -> TextureRect:
	var tr: TextureRect = TextureRect.new()
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.custom_minimum_size = Vector2(float(sz), float(sz))
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.texture = tex
	return tr


func _make_progress_bar(val: float, max_val: float, fill_col: Color, h: float = 8.0) -> ProgressBar:
	var pb: ProgressBar = ProgressBar.new()
	pb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pb.show_percentage = false
	pb.min_value = 0.0
	pb.max_value = maxf(1.0, max_val)
	pb.value = clampf(val, 0.0, pb.max_value)
	pb.custom_minimum_size = Vector2(0.0, h)
	var bg_sb: StyleBoxFlat = StyleBoxFlat.new()
	bg_sb.bg_color = COL_TRACK_BG
	bg_sb.set_corner_radius_all(int(h * 0.5))
	var fill_sb: StyleBoxFlat = StyleBoxFlat.new()
	fill_sb.bg_color = fill_col
	fill_sb.set_corner_radius_all(int(h * 0.5))
	pb.add_theme_stylebox_override("background", bg_sb)
	pb.add_theme_stylebox_override("fill", fill_sb)
	return pb


func _make_action_button(txt: String, primary: bool, min_sz: Vector2, fsize: int = 14) -> Button:
	var btn: Button = Button.new()
	btn.text = txt
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if min_sz != Vector2.ZERO:
		btn.custom_minimum_size = min_sz
	btn.add_theme_font_size_override("font_size", fsize)
	if _font_med != null:
		btn.add_theme_font_override("font", _font_med)
	if _ui_theme != null:
		btn.add_theme_stylebox_override("normal", _ui_theme.make_button_style(primary, false, false))
		btn.add_theme_stylebox_override("hover", _ui_theme.make_button_style(primary, true, false))
		btn.add_theme_stylebox_override("pressed", _ui_theme.make_button_style(primary, false, true))
	else:
		btn.add_theme_stylebox_override("normal", _make_panel_box(COL_ACCENT_SKY if primary else COL_CARD_BG, COL_BORDER_GOLD if primary else COL_BORDER_SKY, 1, 9, 10, 6))
		btn.add_theme_stylebox_override("hover", _make_panel_box(Color(0.20, 0.58, 0.80, 1.0) if primary else COL_SKY_STRIP, COL_BORDER_GOLD, 1, 9, 10, 6))
		btn.add_theme_stylebox_override("pressed", _make_panel_box(Color(0.12, 0.44, 0.65, 1.0) if primary else COL_SUBCARD_BG, COL_BORDER_GOLD, 1, 9, 10, 6))
	var dis_sb: StyleBoxFlat = _make_panel_box(Color(0.88, 0.92, 0.95, 0.65), Color(0.70, 0.78, 0.85, 0.70), 1, 9, 10, 6)
	btn.add_theme_stylebox_override("disabled", dis_sb)
	btn.add_theme_color_override("font_color", Color.WHITE if primary else COL_INK)
	btn.add_theme_color_override("font_hover_color", Color.WHITE if primary else COL_INK)
	btn.add_theme_color_override("font_pressed_color", Color.WHITE if primary else COL_INK)
	btn.add_theme_color_override("font_disabled_color", COL_MUTED)
	return btn


func _make_scroll_container() -> ScrollContainer:
	var sc: ScrollContainer = ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	sc.clip_contents = true
	var vbar: VScrollBar = sc.get_v_scroll_bar()
	if vbar != null:
		var track_sb: StyleBoxFlat = StyleBoxFlat.new()
		track_sb.bg_color = Color(0.86, 0.92, 0.96, 0.70)
		track_sb.set_corner_radius_all(4)
		var grab_sb: StyleBoxFlat = StyleBoxFlat.new()
		grab_sb.bg_color = Color(0.45, 0.67, 0.82, 0.85)
		grab_sb.set_corner_radius_all(4)
		vbar.add_theme_stylebox_override("scroll", track_sb)
		vbar.add_theme_stylebox_override("grabber", grab_sb)
		vbar.add_theme_stylebox_override("grabber_highlight", grab_sb)
		vbar.add_theme_stylebox_override("grabber_pressed", grab_sb)
	return sc


func _clear_children(node: Node) -> void:
	for ch: Node in node.get_children():
		node.remove_child(ch)
		ch.queue_free()


func _count_visible_icons(node: Node) -> int:
	var total: int = 0
	if node is TextureRect:
		var tr: TextureRect = node as TextureRect
		if tr.is_visible_in_tree() and tr.texture != null and tr.texture.get_width() > 0:
			total += 1
	for ch: Node in node.get_children():
		total += _count_visible_icons(ch)
	return total


func _collect_offscreen_controls(node: Node, vp_rect: Rect2, out: Array[String], inside_scroll: bool) -> void:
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
			_collect_offscreen_controls(ch, vp_rect, out, next_scroll)
	else:
		for ch: Node in node.get_children():
			_collect_offscreen_controls(ch, vp_rect, out, inside_scroll)
