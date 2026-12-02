extends CanvasLayer
class_name TownServicesUI

## Flattened Proposal A Lightened ("风铃金箔手札 · 晴日浅光版") Unified Town & World-Road Services UI.
## Consolidates forge, shop, appraisal, inn, and alchemy services with zero legacy inheritance.
## Delegates service panels to `core/town_services_panels.gd`.

signal service_closed
signal service_action_completed(action_info: Dictionary)

const TownServicesPanelsScript = preload("res://core/town_services_panels.gd")

const FONT_REG_PATH: String = "res://assets/fonts/round5_ui/LXGWWenKaiGB-Regular.ttf"
const FONT_MED_PATH: String = "res://assets/fonts/round5_ui/LXGWWenKaiGB-Medium.ttf"
const FONT_NUM_PATH: String = "res://assets/fonts/round5_ui/Bitter-Bold.ttf"

const SERVICE_META: Dictionary = {
	"weapon_shop": {
		"title": "霍克锻造工坊",
		"subtitle": "选购晨风守望与古碑重装，以精铁矿与风鸣原石千锤百炼，亦可折价回收闲置武装",
		"icon": "hammer_windbell",
		"footer_tip": "点击右侧按钮即可购入武装、立即穿戴，或切换至锻造强化与回收",
	},
	"item_shop": {
		"title": "星露道具与炼金馆",
		"subtitle": "购置草药与战备炼金弹药，调和秘传配方，或出售多余行囊物资",
		"icon": "item_hipotion",
		"footer_tip": "点击右侧按钮即可购入补给、炼金合成，或切换出售回收",
	},
	"alchemy": {
		"title": "星露炼金合成台",
		"subtitle": "以旅途采集的草药、矿石、作物与海味素材，调和实用补给、干粮与高阶晶石",
		"icon": "item_elixir",
		"footer_tip": "点击配方右侧按钮即可消耗素材进行炼金调和",
	},
	"bakery": {
		"title": "米娅海风面包坊",
		"subtitle": "新鲜出炉的肉桂蜂蜜卷与番红花面包，放入干粮盒可持续强化全队战力",
		"icon": "item_bread",
		"footer_tip": "点击右侧按钮即可购入烘焙点心，或切换出售回收",
	},
	"harbor_market": {
		"title": "海港拱廊大市集",
		"subtitle": "海风轻拂的阳光拱廊市集，汇集旅人精工装备、晶石与远航补给",
		"icon": "acc_compass",
		"footer_tip": "点击右侧按钮即可购买、立即穿戴或切换出售回收",
	},
	"caravan_trader": {
		"title": "北郊商队行脚商",
		"subtitle": "扎营在北境官道驿站的远行商队，供应行旅补给、战备投掷物与随身装备",
		"icon": "acc_compass",
		"footer_tip": "点击右侧按钮即可购买行旅补给与装备，或切换出售回收",
	},
	"south_bay_stall": {
		"title": "南湾渔村海货珍品摊",
		"subtitle": "南湾海滨的新鲜海味浓汤、珍珠茶点与海岸秘宝装备摊位，高价回收战利品",
		"icon": "item_skewer",
		"footer_tip": "点击右侧按钮即可选购海味珍品与装备，或切换出售回收",
	},
	"inn_rest": {
		"title": "晨风旅馆 · 玛尔塔客栈",
		"subtitle": "30G 享热腾腾麦酒与软床全队满恢复，亦可在此结算宿营奖励经验立即升级",
		"icon": "ui_windbell",
		"footer_tip": "点击右侧按钮即可住宿恢复全队，或结算宿营奖励经验立即升级",
	},
	"cathedral_bless": {
		"title": "晨风大圣堂 · 光之祈福",
		"subtitle": "风铃圣像免费庇护旅人恢复生命，并可免费重置已分配的潜能点数",
		"icon": "art_heal",
		"footer_tip": "点击右侧按钮即可免费恢复全队状态，或重置同伴潜能点数",
	},
	"guild_bounties": {
		"title": "冒险者总行会 · 任务委托板",
		"subtitle": "承接并追踪主线与各地支线委托，达标后可在此或对应委托人处交付领赏",
		"icon": "ui_shield_role",
		"footer_tip": "点击右侧按钮即可承接悬赏委托，达标后在此交付领赏",
	},
}
const R39_SERVICE_META: Dictionary = SERVICE_META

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

const R40_NPC_NAMES_ZH: Dictionary = {
	"npc_r40_east_captain": "东境守关队长 莱昂",
	"npc_r40_west_ranger": "西境巡林官 席琳",
	"npc_r40_mill_scholar": "古磨坊风脉学者 艾琳",
	"npc_r40_caravan_lead": "商队行脚首领",
}

const INN_REST_COST_GOLD: int = 30

# Proposal A Lightened ("风铃金箔手札 · 晴日浅光版") Palette
const COL_BACKDROP: Color = Color(0.14, 0.10, 0.06, 0.64)
const COL_PANEL_BG: Color = Color(0.988, 0.973, 0.933, 0.97)     # #FCF8EE
const COL_CARD_BG: Color = Color(1.0, 0.992, 0.973, 0.98)        # #FFFDF8
const COL_SUBCARD_BG: Color = Color(0.961, 0.933, 0.875, 0.96)   # #F5EEDF
const COL_SKY_STRIP: Color = Color(0.969, 0.945, 0.890, 0.96)    # #F7F1E3 warm vellum strip
const COL_BORDER_SKY: Color = Color(0.761, 0.651, 0.451, 0.88)   # #C2A673 champagne gold hairline
const COL_BORDER_GOLD: Color = Color(0.847, 0.678, 0.353, 1.0)   # #D8AD5A luminous warm gold
const COL_INK: Color = Color(0.227, 0.169, 0.122, 1.0)           # #3A2B1F warm walnut
const COL_INK_SEC: Color = Color(0.420, 0.325, 0.239, 1.0)       # #6B533D
const COL_MUTED: Color = Color(0.561, 0.459, 0.365, 1.0)         # #8F755D
const COL_ACCENT_SKY: Color = Color(0.247, 0.616, 0.671, 1.0)    # #3F9DAB sea-celadon
const COL_ACCENT_GOLD: Color = Color(0.769, 0.565, 0.235, 1.0)   # #C4903C
const COL_GOLD_TEXT: Color = Color(0.620, 0.412, 0.114, 1.0)     # #9E691D
const COL_HP_GREEN: Color = Color(0.220, 0.635, 0.447, 1.0)      # #38A272
const COL_POS_GREEN: Color = Color(0.145, 0.525, 0.345, 1.0)     # #258658
const COL_NEG_CORAL: Color = Color(0.769, 0.278, 0.251, 1.0)     # #C44740
const COL_TEAL: Color = Color(0.106, 0.290, 0.329, 1.0)          # #1B4A54
const COL_TRACK_BG: Color = Color(0.882, 0.843, 0.765, 0.94)     # #E1D7C3

const COL_CELADON_BG: Color = Color(0.867, 0.949, 0.957, 0.96)     # #DDF2F4
const COL_CELADON_BORDER: Color = Color(0.369, 0.667, 0.714, 0.95) # #5EAAB6
const COL_CELADON_INK: Color = Color(0.106, 0.290, 0.329, 1.0)     # #1B4A54
const COL_HONEY_SEL: Color = Color(1.0, 0.969, 0.875, 0.98)        # #FFF7DF

const COL_R40_CARD_PEARL: Color = Color("#FFFDF8")
const COL_R40_CARD_BORDER: Color = Color("#C2A673")
const COL_R40_TITLE_INK: Color = Color("#3A2B1F")
const COL_R40_DESC_INK: Color = Color("#5C4633")
const COL_R40_SUBTITLE_INK: Color = Color("#6B533D")
const COL_R40_GOLD_PRICE: Color = Color("#9E691D")
const COL_R40_GOLD_HEADER: Color = Color("#9E691D")
const COL_R40_SOURCE_INK: Color = Color("#2C6E79")

const R40_RARITY_ACCENT: Dictionary = {
	"common": Color("#A79374"),
	"uncommon": Color("#38A272"),
	"rare": Color("#3F9DAB"),
	"epic": Color("#8C5AB8"),
	"legendary": Color("#D88A22"),
}

var _rpg: RPGState = null
var _ui_theme: UITheme = null
var _panels_helper: RefCounted = null

var _font_reg: Font = null
var _font_med: Font = null
var _font_num: Font = null
var _font_num_cjk: Font = null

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
var _scroll_hint_bar: HBoxContainer = null
var _scroll_hint_lbl: Label = null
var _feedback_lbl: Label = null

var _service_open: bool = false
var _active_service: String = ""
var _custom_title_zh: String = ""
var _subtab_id: String = "buy"
var _selected_hero_id: String = "aren"
var _sell_filter_cat: String = "all"
var _last_feedback: String = "点击右侧按钮即可进行购入、穿戴或回收操作"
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
	_panels_helper = TownServicesPanelsScript.new()


func _ready() -> void:
	_load_fonts()
	_ensure_ui_theme()
	_build_shell()
	if get_viewport() != null and not get_viewport().size_changed.is_connected(_apply_responsive_layout):
		get_viewport().size_changed.connect(_apply_responsive_layout)
	_apply_responsive_layout()


func _ensure_ui_theme() -> UITheme:
	if _ui_theme == null:
		_ui_theme = UITheme.new()
	return _ui_theme


func setup(rpg_state: RPGState, ui_theme: UITheme) -> void:
	if _rpg != null and is_instance_valid(_rpg):
		if _rpg.is_connected("state_changed", Callable(self, "_on_rpg_state_changed")):
			_rpg.disconnect("state_changed", Callable(self, "_on_rpg_state_changed"))
		if _rpg.has_signal("quest_updated") and _rpg.is_connected("quest_updated", Callable(self, "_on_quest_updated")):
			_rpg.disconnect("quest_updated", Callable(self, "_on_quest_updated"))
	_rpg = rpg_state
	_ui_theme = ui_theme if ui_theme != null else _ensure_ui_theme()
	_load_fonts()
	if _root != null and _ui_theme != null:
		_ui_theme.apply_global_theme(_root)
	if _rpg != null:
		if not _rpg.is_connected("state_changed", Callable(self, "_on_rpg_state_changed")):
			_rpg.connect("state_changed", Callable(self, "_on_rpg_state_changed"))
		if _rpg.has_signal("quest_updated") and not _rpg.is_connected("quest_updated", Callable(self, "_on_quest_updated")):
			_rpg.connect("quest_updated", Callable(self, "_on_quest_updated"))
		var order: Array[String] = _rpg.get_hero_order()
		if not order.is_empty() and not order.has(_selected_hero_id):
			_selected_hero_id = order[0]
	if _service_open:
		_rebuild_service_content()


func _get_default_footer_tip(service_id: String) -> String:
	var meta: Dictionary = SERVICE_META.get(service_id, SERVICE_META.get("item_shop", {})) as Dictionary
	return str(meta.get("footer_tip", "点击右侧按钮即可进行购入、穿戴或回收操作"))


func open_service(service_id: String, title_zh: String = "") -> void:
	_ensure_ui_theme()
	var norm: String = _normalize_service_id(service_id)
	_active_service = norm
	_custom_title_zh = title_zh.strip_edges()
	_service_open = true
	visible = true
	if _root != null:
		_root.visible = true
	_sell_filter_cat = "all"
	_last_feedback = _get_default_footer_tip(norm)
	_last_feedback_ok = true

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


func select_subtab(subtab_id: String) -> void:
	set_subtab(subtab_id)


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


func _normalize_service_id(raw: String) -> String:
	var s: String = raw.strip_edges().to_lower()
	match s:
		"caravan_trader", "caravan", "outskirts_caravan", "north_caravan":
			return "caravan_trader"
		"south_bay_stall", "south_stall", "fish_stall", "south_fishmonger", "npc_r39_south_fishmonger":
			return "south_bay_stall"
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


func _on_quest_updated(_quest_id: String, _new_status: String) -> void:
	if _service_open and _active_service == "guild_bounties" and not _rebuilding:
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
	_root = Control.new()
	_root.name = "TownServicesRoot"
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
	var panel_sb: StyleBoxFlat = _make_panel_box(COL_PANEL_BG, COL_BORDER_GOLD, 2, 16, 20, 16)
	panel_sb.shadow_color = Color(0.22, 0.16, 0.10, 0.20)
	panel_sb.shadow_size = 14
	panel_sb.shadow_offset = Vector2(0, 6)
	_main_panel.add_theme_stylebox_override("panel", panel_sb)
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

	_header_icon = _make_icon_rect(_resolve_icon("ui_windbell"), 54)
	_header_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head_h.add_child(_header_icon)

	var title_v: VBoxContainer = VBoxContainer.new()
	title_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_v.add_theme_constant_override("separation", 2)
	head_h.add_child(title_v)

	_title_lbl = _make_label("晨风镇服务", 24, COL_R40_TITLE_INK, true, false)
	title_v.add_child(_title_lbl)
	_subtitle_lbl = _make_label("", 15, COL_R40_SUBTITLE_INK, false, false)
	_subtitle_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_v.add_child(_subtitle_lbl)

	var econ_v: VBoxContainer = VBoxContainer.new()
	econ_v.add_theme_constant_override("separation", 2)
	econ_v.alignment = BoxContainer.ALIGNMENT_CENTER
	head_h.add_child(econ_v)

	_gold_lbl = _make_label("金币 680 G", 21, COL_R40_GOLD_HEADER, true, false)
	_gold_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if _font_num_cjk != null:
		_gold_lbl.add_theme_font_override("font", _font_num_cjk)
	econ_v.add_child(_gold_lbl)

	_bonus_lbl = _make_label("宿营经验池 160 EXP", 15, COL_CELADON_INK, true, false)
	_bonus_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	econ_v.add_child(_bonus_lbl)

	var close_btn: Button = _make_action_button("离开 [Esc]", false, Vector2(128.0, 44.0), 15)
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

	var body_wrap: VBoxContainer = VBoxContainer.new()
	body_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_wrap.add_theme_constant_override("separation", 6)
	body_panel.add_child(body_wrap)

	_content_scroll = _make_scroll_container()
	_content_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content_scroll.resized.connect(_sync_scroll_state)
	body_wrap.add_child(_content_scroll)

	_content_vbox = VBoxContainer.new()
	_content_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_vbox.add_theme_constant_override("separation", 10)
	_content_scroll.add_child(_content_vbox)

	_scroll_hint_bar = HBoxContainer.new()
	_scroll_hint_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	_scroll_hint_bar.visible = false
	body_wrap.add_child(_scroll_hint_bar)

	_scroll_hint_lbl = _make_label("▼ 向下滚动查看更多商品", 14, COL_GOLD_TEXT, true, false)
	_scroll_hint_bar.add_child(_scroll_hint_lbl)

	# Bottom Feedback Bar
	var foot_panel: PanelContainer = PanelContainer.new()
	foot_panel.add_theme_stylebox_override("panel", _make_panel_box(COL_SUBCARD_BG, COL_BORDER_SKY, 1, 8, 12, 6))
	vbox.add_child(foot_panel)

	var foot_h: HBoxContainer = HBoxContainer.new()
	foot_h.add_theme_constant_override("separation", 12)
	foot_panel.add_child(foot_h)

	_feedback_lbl = _make_label(_last_feedback, 15, COL_INK_SEC, true, false)
	_feedback_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot_h.add_child(_feedback_lbl)
	foot_h.add_child(_make_label("按 [Esc] 退出当前设施", 14, COL_MUTED, false, false))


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
	_ensure_ui_theme()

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
	set_scroll_hint(false)

	if _rpg == null:
		_content_vbox.add_child(_make_label("正在初始化商铺与养成系统...", 16, COL_MUTED, true, false))
		_rebuilding = false
		return

	_populate_subtabs()
	_populate_hero_bar()

	match _active_service:
		"weapon_shop":
			if _subtab_id == "forge":
				_panels_helper.build_forge_enhance_panel(self)
			elif _subtab_id == "sell":
				_panels_helper.build_sell_recycle_panel(self)
			else:
				_panels_helper.build_shop_catalog_panel(self, "hawk_smithy", true)
		"item_shop", "alchemy":
			if _subtab_id == "alchemy":
				_panels_helper.build_alchemy_panel(self)
			elif _subtab_id == "sell":
				_panels_helper.build_sell_recycle_panel(self)
			else:
				_panels_helper.build_shop_catalog_panel(self, "alchemy_atelier", false)
		"bakery":
			if _subtab_id == "sell":
				_panels_helper.build_sell_recycle_panel(self)
			else:
				_panels_helper.build_bakery_panel(self)
		"harbor_market":
			if _subtab_id == "sell":
				_panels_helper.build_sell_recycle_panel(self)
			else:
				_panels_helper.build_harbor_market_panel(self)
		"caravan_trader":
			if _subtab_id == "sell":
				_panels_helper.build_sell_recycle_panel(self)
			else:
				_panels_helper.build_shop_catalog_panel(self, "caravan_trader", false)
		"south_bay_stall":
			if _subtab_id == "sell":
				_panels_helper.build_sell_recycle_panel(self)
			else:
				_panels_helper.build_shop_catalog_panel(self, "south_bay_stall", false)
		"inn_rest":
			_panels_helper.build_inn_rest_panel(self)
		"cathedral_bless":
			_panels_helper.build_cathedral_bless_panel(self)
		"guild_bounties":
			_panels_helper.build_guild_bounties_panel(self)
		_:
			_panels_helper.build_shop_catalog_panel(self, "alchemy_atelier", false)

	if _main_panel != null and is_instance_valid(_main_panel):
		_enforce_r40_font_floor(_main_panel)
	call_deferred("_sync_scroll_state")
	_rebuilding = false


func set_scroll_hint(visible_hint: bool, hint_text: String = "▼ 向下滚动查看更多商品") -> void:
	if _scroll_hint_bar != null and is_instance_valid(_scroll_hint_bar):
		_scroll_hint_bar.visible = visible_hint
	if _scroll_hint_lbl != null and is_instance_valid(_scroll_hint_lbl):
		_scroll_hint_lbl.text = hint_text
	if _content_scroll != null and is_instance_valid(_content_scroll):
		_content_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS if visible_hint else ScrollContainer.SCROLL_MODE_AUTO


func _sync_scroll_state() -> void:
	if _content_scroll == null or not is_instance_valid(_content_scroll) or _content_vbox == null or not is_instance_valid(_content_vbox):
		return
	var scroll_h: float = _content_scroll.size.y
	if scroll_h <= 20.0:
		return
	for ch: Node in _content_vbox.get_children():
		if ch is GridContainer:
			var grid: GridContainer = ch as GridContainer
			var child_cnt: int = grid.get_child_count()
			if child_cnt > 6 and grid.columns == 2:
				var vsep: float = float(grid.get_theme_constant("v_separation"))
				var row_h: float = floorf((scroll_h - vsep * 2.0 - 10.0) / 3.0)
				row_h = clampf(row_h, 192.0, 224.0)
				for card_n: Node in grid.get_children():
					if card_n is Control:
						(card_n as Control).custom_minimum_size.y = row_h
				set_scroll_hint(true)
				return
	var content_h: float = _content_vbox.get_combined_minimum_size().y
	set_scroll_hint(content_h > scroll_h + 6.0)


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
	_subtab_bar.alignment = BoxContainer.ALIGNMENT_BEGIN
	_subtab_bar.add_theme_constant_override("separation", 10)
	for t: Dictionary in tabs:
		var tid: String = str(t["id"])
		var is_active: bool = (_subtab_id == tid)
		var btn: Button = _make_action_button(str(t["label"]), false, Vector2(158.0, 42.0), 16)
		if is_active:
			var act_sb: StyleBoxFlat = _make_panel_box(Color("#FFF9E8"), COL_BORDER_GOLD, 2, 10, 22, 8)
			act_sb.border_width_bottom = 3
			act_sb.shadow_color = Color(0.847, 0.678, 0.353, 0.24)
			act_sb.shadow_size = 5
			act_sb.shadow_offset = Vector2(0, 2)
			var act_hov: StyleBoxFlat = _make_panel_box(Color("#FFF5D6"), Color("#E2BB6B"), 2, 10, 22, 8)
			act_hov.border_width_bottom = 3
			btn.add_theme_stylebox_override("normal", act_sb)
			btn.add_theme_stylebox_override("hover", act_hov)
			btn.add_theme_stylebox_override("pressed", act_sb)
			btn.add_theme_color_override("font_color", COL_INK)
			btn.add_theme_color_override("font_hover_color", COL_INK)
			btn.add_theme_color_override("font_pressed_color", COL_INK)
		else:
			var idle_sb: StyleBoxFlat = _make_panel_box(COL_CARD_BG, COL_BORDER_SKY, 1, 10, 22, 8)
			var idle_hov: StyleBoxFlat = _make_panel_box(Color("#FBF0D9"), COL_BORDER_GOLD, 1, 10, 22, 8)
			btn.add_theme_stylebox_override("normal", idle_sb)
			btn.add_theme_stylebox_override("hover", idle_hov)
			btn.add_theme_stylebox_override("pressed", idle_hov)
			btn.add_theme_color_override("font_color", COL_INK_SEC)
			btn.add_theme_color_override("font_hover_color", COL_INK)
			btn.add_theme_color_override("font_pressed_color", COL_INK)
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

	_hero_bar.alignment = BoxContainer.ALIGNMENT_BEGIN
	_hero_bar.add_theme_constant_override("separation", 10)

	var lbl: Label = _make_label("对比目标：", 15, COL_R40_TITLE_INK, true, false)
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hero_bar.add_child(lbl)

	var th: UITheme = _ensure_ui_theme()
	for hid: String in _rpg.get_hero_order():
		var st: Dictionary = _rpg.get_hero_stats(hid)
		var is_sel: bool = (hid == _selected_hero_id)
		var pill_panel: PanelContainer = PanelContainer.new()
		pill_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var p_bg: Color = COL_CELADON_BG if is_sel else COL_CARD_BG
		var p_bd: Color = COL_CELADON_BORDER if is_sel else COL_BORDER_SKY
		pill_panel.add_theme_stylebox_override("panel", _make_panel_box(p_bg, p_bd, 2 if is_sel else 1, 10, 10, 5))
		_hero_bar.add_child(pill_panel)

		var p_row: HBoxContainer = HBoxContainer.new()
		p_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p_row.add_theme_constant_override("separation", 8)
		pill_panel.add_child(p_row)

		var port_ic: TextureRect = _make_icon_rect(th.resolve_portrait(hid), 30)
		port_ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		p_row.add_child(port_ic)

		var h_lbl: Label = _make_label("%s  Lv.%d" % [str(st.get("name_zh", hid)), int(st.get("level", 1))], 15, COL_CELADON_INK if is_sel else COL_INK, true, false)
		h_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		p_row.add_child(h_lbl)

		var cap_hid: String = hid
		var click_btn: Button = Button.new()
		click_btn.text = ""
		click_btn.focus_mode = Control.FOCUS_NONE
		click_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		click_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		click_btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var empty_sb: StyleBoxFlat = StyleBoxFlat.new()
		empty_sb.bg_color = Color(0.0, 0.0, 0.0, 0.0)
		var hov_sb: StyleBoxFlat = StyleBoxFlat.new()
		hov_sb.bg_color = Color(0.847, 0.678, 0.353, 0.12)
		hov_sb.set_corner_radius_all(10)
		click_btn.add_theme_stylebox_override("normal", empty_sb)
		click_btn.add_theme_stylebox_override("hover", hov_sb)
		click_btn.add_theme_stylebox_override("pressed", hov_sb)
		click_btn.add_theme_stylebox_override("focus", empty_sb)
		click_btn.pressed.connect(func() -> void:
			_selected_hero_id = cap_hid
			_rebuild_service_content()
		)
		pill_panel.add_child(click_btn)
		p_row.move_to_front()

	var spacer: Control = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hero_bar.add_child(spacer)

	var cur_st: Dictionary = _rpg.get_hero_stats(_selected_hero_id)
	var stat_pill: PanelContainer = _make_r40_pill(
		"%s当前：攻 %d · 魔 %d · 防 %d" % [
			str(cur_st.get("name_zh", _selected_hero_id)),
			int(cur_st.get("atk", 0)),
			int(cur_st.get("mag", 0)),
			int(cur_st.get("def", 0)),
		],
		COL_SKY_STRIP,
		COL_BORDER_SKY,
		COL_INK_SEC,
		14
	)
	_hero_bar.add_child(stat_pill)


# ============================================================================
# Shared Card, Pill, Typography & Economy Helpers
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
	sb.shadow_color = Color(0.22, 0.16, 0.10, 0.09)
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
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 14)
	pad_m.add_child(row)

	var icon_box: PanelContainer = PanelContainer.new()
	icon_box.name = "R40SquareIconFrame"
	icon_box.custom_minimum_size = Vector2(70.0, 70.0)
	icon_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	icon_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon_box.add_theme_stylebox_override("panel", _make_panel_box(COL_SUBCARD_BG, accent_col, 2, 12, 5, 5))
	row.add_child(icon_box)

	var icon_rect: TextureRect = _make_icon_rect(icon_tex, 60)
	icon_rect.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	icon_rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon_box.add_child(icon_rect)

	var info_v: VBoxContainer = VBoxContainer.new()
	info_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_v.size_flags_vertical = Control.SIZE_EXPAND_FILL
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
	act_h.add_theme_constant_override("separation", 10)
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
	# Decluttered single horizontal colored delta line (zero stacked mini-pills)
	var line_h: HFlowContainer = HFlowContainer.new()
	line_h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line_h.add_theme_constant_override("h_separation", 12)
	line_h.add_theme_constant_override("v_separation", 4)
	info_v.add_child(line_h)

	if can_use:
		var cmp_lbl: Label = _make_label("对比 %s：" % target_name, 14, COL_R40_TITLE_INK, true, false)
		cmp_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		line_h.add_child(cmp_lbl)

		var eid: String = str(entry.get("id", ""))
		var delta: Dictionary = _rpg.preview_equip_delta(_selected_hero_id, eq_slot, eid)
		var labels: Dictionary = {"max_hp": "生", "atk": "攻", "mag": "魔", "def": "防", "agi": "敏", "crit": "暴"}
		var has_any_delta: bool = false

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
				has_any_delta = true
				var d_lbl: Label = _make_label(chip_txt, 14, COL_POS_GREEN if is_pos else COL_NEG_CORAL, true, false)
				if _font_num_cjk != null:
					d_lbl.add_theme_font_override("font", _font_num_cjk)
				line_h.add_child(d_lbl)

		if not has_any_delta:
			line_h.add_child(_make_label("属性持平", 14, COL_MUTED, false, false))
	else:
		var usable: Array = entry.get("usable_by", []) as Array
		var use_lbl: Label = _make_label("适用：%s" % _format_usable_heroes(usable), 14, COL_R40_DESC_INK, true, false)
		use_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		line_h.add_child(use_lbl)

	var lv_bad: bool = (target_lv < req_lv)
	var lv_lbl: Label = _make_label("需 Lv.%d" % req_lv, 14, COL_NEG_CORAL if lv_bad else COL_MUTED, lv_bad, false)
	if _font_num_cjk != null:
		lv_lbl.add_theme_font_override("font", _font_num_cjk)
	line_h.add_child(lv_lbl)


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
	var th: UITheme = _ensure_ui_theme()
	if etype == "equipment":
		return th.resolve_equipment_icon(def)
	if etype == "gem":
		return th.resolve_gem_icon(def)
	return th.resolve_item_icon(def)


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
	var th: UITheme = _ensure_ui_theme()
	var rew: Dictionary = qsnap.get("rewards", qsnap) as Dictionary
	var eqs: Array = rew.get("equips", rew.get("equipment", rew.get("reward_equips", []))) as Array
	if not eqs.is_empty():
		return th.resolve_equipment_icon(_rpg.get_equipment_def(str(eqs[0])))
	var gms: Array = rew.get("gems", rew.get("reward_gems", [])) as Array
	if not gms.is_empty():
		return th.resolve_gem_icon(_rpg.get_gem_def(str(gms[0])))
	var items: Array = rew.get("items", rew.get("reward_items", [])) as Array
	if not items.is_empty() and items[0] is Dictionary:
		var iid: String = str((items[0] as Dictionary).get("item_id", (items[0] as Dictionary).get("id", "")))
		return th.resolve_item_icon(_rpg.get_item_def(iid))
	return th.get_icon("ui_windbell" if bool(qsnap.get("is_main", false)) else "ui_shield_role")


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
	var th: UITheme = _ensure_ui_theme()
	var eqs: Array = bdef.get("reward_equips", []) as Array
	if not eqs.is_empty():
		return th.resolve_equipment_icon(_rpg.get_equipment_def(str(eqs[0])))
	var items: Array = bdef.get("reward_items", []) as Array
	if not items.is_empty():
		var iid: String = str((items[0] as Dictionary).get("item_id", ""))
		return th.resolve_item_icon(_rpg.get_item_def(iid))
	return th.get_icon("ui_shield_role")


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
	return _ensure_ui_theme().get_icon(icon_key)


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
		btn.add_theme_stylebox_override("normal", _make_panel_box(COL_CELADON_BG if primary else COL_CARD_BG, COL_CELADON_BORDER if primary else COL_BORDER_SKY, 1, 9, 10, 6))
		btn.add_theme_stylebox_override("hover", _make_panel_box(Color("#CBEAEF") if primary else Color("#FBF0D9"), COL_BORDER_GOLD, 1, 9, 10, 6))
		btn.add_theme_stylebox_override("pressed", _make_panel_box(Color("#B6E0E7") if primary else COL_SUBCARD_BG, COL_BORDER_GOLD, 1, 9, 10, 6))
	var dis_sb: StyleBoxFlat = _make_panel_box(Color(0.933, 0.902, 0.835, 0.65), Color(0.761, 0.651, 0.451, 0.45), 1, 9, 10, 6)
	btn.add_theme_stylebox_override("disabled", dis_sb)
	var ink_col: Color = COL_CELADON_INK if primary else COL_INK
	btn.add_theme_color_override("font_color", ink_col)
	btn.add_theme_color_override("font_hover_color", ink_col)
	btn.add_theme_color_override("font_pressed_color", ink_col)
	btn.add_theme_color_override("font_disabled_color", COL_MUTED)
	return btn


func _make_scroll_container() -> ScrollContainer:
	var sc: ScrollContainer = ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	sc.clip_contents = true
	var vbar: VScrollBar = sc.get_v_scroll_bar()
	if vbar != null:
		vbar.custom_minimum_size = Vector2(10.0, 0.0)
		var track_sb: StyleBoxFlat = StyleBoxFlat.new()
		track_sb.bg_color = Color(0.933, 0.898, 0.824, 0.80)
		track_sb.set_corner_radius_all(5)
		var grab_sb: StyleBoxFlat = StyleBoxFlat.new()
		grab_sb.bg_color = Color(0.761, 0.651, 0.451, 0.92)
		grab_sb.set_corner_radius_all(5)
		vbar.add_theme_stylebox_override("scroll", track_sb)
		vbar.add_theme_stylebox_override("grabber", grab_sb)
		vbar.add_theme_stylebox_override("grabber_highlight", grab_sb)
		vbar.add_theme_stylebox_override("grabber_pressed", grab_sb)
	return sc


func _clear_children(node: Node) -> void:
	for ch: Node in node.get_children():
		node.remove_child(ch)
		ch.queue_free()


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
